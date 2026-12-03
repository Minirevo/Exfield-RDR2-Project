local C,R=FrontierBankConfig,FrontierBankRules
local E='frontier_bank:'
local core,eco,inv,biz=exports.frontier_core,exports.frontier_economy,exports.frontier_inventory,exports.frontier_business
local Q,S,U,V=MySQL.query.await,MySQL.single.await,MySQL.update.await,MySQL.scalar.await
local ready,busy=false,false
local views,duty,last={},{},{}
local function check(x,msg)if not x then error(msg or 'Denied',0)end;return x end
local function uid()return check(V("SELECT REPLACE(LOWER(UUID()),'-','')"),'Database unavailable')end
local function cid(src)return core:GetPlayerCharacterId(src)end
local function name(src)local p=core:GetPlayer(src);return p and p.name or 'Customer'end
local function notify(src,msg)if src and src>0 then TriggerClientEvent(E..'notice',src,tostring(msg))else print('[frontier_bank] '..tostring(msg))end end
local function nearby(src,branch)
 local b=C.branches[branch];local ped=GetPlayerPed(src)
 if not b or ped==0 or GetPlayerRoutingBucket(src)~=0 then return false end
 local p=GetEntityCoords(ped);return (p.x-b.x)^2+(p.y-b.y)^2+(p.z-b.z)^2<=C.reach^2
end
local function threatened(branch)
 if GetResourceState('frontier_outlaw')~='started' then return false end
 local ok,on=pcall(function()return exports.frontier_outlaw:IsNpcThreatened('bank_'..branch)end);return ok and on==true
end
local function branchAt(src)for k in pairs(C.branches)do if nearby(src,k) and not threatened(k) then return k end end end
local function capable(src)
 if not cid(src) then return false end
 if GetResourceState('frontier_medical')=='started' then
  local ok,a=pcall(function()return exports.frontier_medical:CanAct(src)end);if ok and a~=true then return false end
 end
 return true
end
local function run(src,fn)
 if not ready then return notify(src,'Bank registry is starting')end
 if busy then return notify(src,'Bank registry busy. Refresh and retry.')end
 if src and src>0 then local n=GetGameTimer();if last[src] and n-last[src]<180 then return end;last[src]=n end
 busy=true;local ok,e=pcall(fn);busy=false
 if not ok then notify(src,e);print('[frontier_bank] '..tostring(e))end
end
local function personal(src)
 local ok,a=eco:GetCharacterAccounts(src);check(ok and a.characterId==cid(src),'Account unavailable');return a
end
local function account(src,company,perm)
 local a=personal(src)
 if not company or company=='' then return {type='character',id=a.characterId,bank=a.bank.id,name=name(src)},a end
 check(type(company)=='string' and #company<=64,'Invalid company')
 for _,b in ipairs(biz:BankCompanies(a.characterId))do
  if b.id==company then
   check(perm=='view' or b[perm]==true,'Company permission required')
   check(b.status=='active' or perm=='view' or perm=='repay','Company is not active')
   return {type='business',id=b.id,bank=b.account,name=b.name},a
  end
 end
 error('Company unavailable',0)
end
local function recipient(number)
 local id=check(R.parseNumber(number),'Enter a valid FN account number')
 local a=check(S("SELECT id,owner_type,owner_id FROM frontier_economy_accounts WHERE id=? AND account_type='bank' AND owner_type IN ('character','business') AND currency='USD'",{id}),'Account not found')
 if a.owner_type=='business' then a.name=V("SELECT name FROM fb_companies WHERE id=? AND status='active'",{a.owner_id})
 else a.name=V('SELECT full_name FROM frontier_character_data WHERE character_id=?',{a.owner_id}) end
 check(a.name,'Account unavailable');return {number=R.number(id),name=a.name,id=id,type=a.owner_type}
end
local function paymentSql(id,actor,owner,kind,debit,credit,amount,ref,reason)
 return {query='INSERT INTO fbank_payments(id,actor,owner_type,owner_id,kind,debit_id,credit_id,amount,reference_id,reason,created) VALUES(?,?,?,?,?,?,?,?,?,?,?)',
 values={id,actor,owner.type,owner.id,kind,debit,credit,amount,ref or '',reason,os.time()}}
end
local function tx(rows)check(MySQL.transaction.await(rows),'Database transaction failed')end
local function settle(id)
 local j=check(S('SELECT * FROM fbank_payments WHERE id=?',{id}),'Payment unavailable')
 if j.state~='pending' then return j.state=='paid',j.state end
 local ok,r=eco:BankPayment(id)
 if not ok and r~='insufficient_funds' and r~='insufficient_balance' and r~='balance_limit' then return false,'pending' end
 local state=ok and 'paid' or 'failed';local now=os.time()
 local rows={{query="UPDATE fbank_payments SET state=?,receipt=? WHERE id=? AND state='pending'",values={state,ok and r.operationId or '',id}}}
 if j.kind=='loan' then
  rows[#rows+1]={query="UPDATE fbank_loans SET state=?,started=?,active_account=IF(?='active',account_id,NULL),payment_id=NULL WHERE id=? AND payment_id=? AND state='funding'",values={ok and 'active' or 'declined',ok and now or 0,ok and 'active' or 'declined',j.reference_id,id}}
 elseif j.kind=='repay' then
  if ok then rows[#rows+1]={query="UPDATE fbank_loans SET state=IF(paid+?>=total,'paid','active'),active_account=IF(paid+?>=total,NULL,account_id),paid=paid+?,payment_id=NULL WHERE id=? AND payment_id=? AND state='active'",values={j.amount,j.amount,j.amount,j.reference_id,id}}
  else rows[#rows+1]={query='UPDATE fbank_loans SET payment_id=NULL WHERE id=? AND payment_id=?',values={j.reference_id,id}}end
 elseif j.kind=='rent' then
  rows[#rows+1]={query="UPDATE fbank_boxes SET paid_until=IF(?='paid',GREATEST(paid_until,?)+?,paid_until),state=IF(?='paid','active',IF(paid_until>0,'active','pending')),payment_id=NULL WHERE id=? AND payment_id=?",values={state,now,C.week,state,j.reference_id,id}}
 end
 tx(rows);return ok,state
end
local function queued(actor)
 return V("SELECT id FROM fbank_payments WHERE actor=? AND state='pending' LIMIT 1",{actor})
end
local function submit(src,owner,kind,debit,credit,amount,ref,reason,extra,id)
 local who=check(cid(src),'Character unavailable');check(not queued(who),'Previous payment is pending; refresh before retrying')
 id=id or uid();local rows=extra or {};rows[#rows+1]=paymentSql(id,who,owner,kind,debit,credit,amount,ref,reason);tx(rows)
 local ok,status=settle(id);notify(src,ok and 'Transaction booked.' or status=='failed' and 'Payment declined. Check your balance.' or 'Payment pending. Check the transaction register.')
 return ok,status
end
local function credit(owner)
 local r=S("SELECT COALESCE(SUM(state='paid' AND late=0),0) AS good,COALESCE(SUM(state='active' AND late=1),0) AS bad FROM fbank_loans WHERE owner_type=? AND owner_id=?",{owner.type,owner.id})
 return R.credit(tonumber(r.good),tonumber(r.bad))
end
local function loanView(owner)
 local rows=Q('SELECT * FROM fbank_loans WHERE owner_type=? AND owner_id=? ORDER BY created DESC LIMIT 25',{owner.type,owner.id})
 for _,l in ipairs(rows)do l.display,l.due=R.status(l,os.time())end
 return rows
end
local function bankStaff(src)
 local d=duty[src];return d and d.id==cid(src) and d or nil
end
exports('IsOnDuty',function(src)return bankStaff(src)~=nil end)
local function sendView(src,branch,company)
 local owner,a=account(src,company,'view');local who=a.characterId;local staff=S('SELECT * FROM fbank_staff WHERE character_id=? AND active=1',{who})
 local ok,bank=eco:GetAccountBalance(owner.bank);check(ok,'Bank account unavailable')
 local loaded,hist=eco:GetAccountTransactions(owner.bank,50);check(loaded,'Statement unavailable')
 local history={};for _,h in ipairs(hist)do history[#history+1]={date=h.created_at,kind=h.kind,direction=h.entry_type,amount=h.amount_minor,balance=h.balance_after,reason=h.reason}end
 local companies=biz:BankCompanies(who)
 for _,b in ipairs(companies)do b.number=R.number(b.account)end
 local rating,factor=credit(owner)
 local v={ticket=uid(),actor=who,branch=branch,company=company or ''};views[src]=v
 local data={ticket=v.ticket,branch=branch,branchName=branch and C.branches[branch].name or 'Account ledger',name=owner.name,company=v.company,companies=companies,number=R.number(owner.bank),cash=a.cash.balance_minor,bank=bank.balance_minor,history=history,loans=loanView(owner),loanTypes=C.loans,credit=rating,creditFactor=factor,boxTypes=C.boxes,now=os.time(),staff=staff or false,duty=bankStaff(src) or false}
 data.payments=Q('SELECT kind,amount,state,receipt,created FROM fbank_payments WHERE actor=? ORDER BY created DESC LIMIT 20',{who})
 data.boxes=Q('SELECT id,branch,tier,paid_until,state,payment_id FROM fbank_boxes WHERE character_id=? ORDER BY branch',{who})
 if branch and data.duty and data.duty.branch==branch and data.duty.rank>=2 then data.applications=Q("SELECT l.id,l.applicant_name,l.owner_type,l.owner_id,l.principal,l.total,l.days,l.reason,l.created,COALESCE(c.name,l.applicant_name) AS borrower_name FROM fbank_loans l LEFT JOIN fb_companies c ON l.owner_type='business' AND c.id=l.owner_id WHERE l.state='review' AND l.branch=? ORDER BY l.created LIMIT 50",{branch})end
 TriggerClientEvent(E..'view',src,data)
end
exports('CanAccessBox',function(src,id)
 if not ready or type(id)~='string' or not id:match('^bankbox_[a-f0-9]+$') or #id~=40 then return false end
 local who=cid(src);if not who then return false end
 local b=S("SELECT branch,paid_until FROM fbank_boxes WHERE id=? AND character_id=? AND state='active'",{id:sub(9),who})
 return b~=nil and tonumber(b.paid_until)>os.time() and nearby(src,b.branch) and not threatened(b.branch)
end)
exports('CompanyHasLoan',function(id)
 if GetInvokingResource()~='frontier_business' then return true end
 return not ready or V("SELECT id FROM fbank_loans WHERE owner_type='business' AND owner_id=? AND active_account IS NOT NULL LIMIT 1",{id})~=nil
end)
RegisterNetEvent(E..'open',function()
 local src=source;run(src,function()sendView(src,branchAt(src),'')end)
end)
RegisterNetEvent(E..'close',function(ticket)local v=views[source];if v and v.ticket==ticket then views[source]=nil end end)
RegisterNetEvent(E..'action',function(ticket,req)
 local src=source;run(src,function()
  local v=views[src];check(v and v.ticket==ticket and v.actor==cid(src) and type(req)=='table','Session expired')
  local op=req.op
  if op=='refresh' then return sendView(src,branchAt(src),v.company)end
  if op=='account' then return sendView(src,branchAt(src),req.company)end
  check(v.branch and nearby(src,v.branch) and capable(src),'Visit a bank branch')
  check(not threatened(v.branch),'Bank clerk is frightened; service suspended.')
  if op=='lookup' then local target=recipient(req.number);v.recipient=target;TriggerClientEvent(E..'recipient',src,target);return
  elseif op=='deposit' or op=='withdraw' or op=='transfer' then
   local owner,a=account(src,v.company,op=='deposit' and 'deposit' or 'withdraw')
   local amount=check(R.amount(req.amount),'Invalid amount');check(amount<=C.maxTransfer,'Transaction limit exceeded')
   if op=='deposit' then submit(src,owner,op,a.cash.id,owner.bank,amount,'','Cash deposit')
   elseif op=='withdraw' then submit(src,owner,op,owner.bank,a.cash.id,amount,'','Cash withdrawal')
   else
    local target=check(v.recipient,'Look up and confirm the recipient first')
    check(req.number==target.number,'Recipient changed; look up again')
    local current=recipient(target.number);check(current.id==target.id and current.name==target.name and current.id~=owner.bank,'Recipient changed or same account')
    local reason=type(req.reason)=='string' and req.reason or ''
    check(#reason<=150 and utf8.len(reason) and not reason:find('%c'),'Invalid transfer note')
    submit(src,owner,op,owner.bank,target.id,amount,target.number,reason~='' and reason or 'Account transfer')
   end
  elseif op=='apply' then
   local owner=account(src,v.company,'borrow');local t=C.loans[owner.type=='character' and 'personal' or 'commercial']
   local amount=check(R.amount(req.amount),'Invalid principal');local rating,factor=credit(owner)
   check(amount>=100 and amount<=math.floor(t.max*factor),'Amount exceeds credit limit: '..rating)
   check(not V('SELECT id FROM fbank_loans WHERE active_account=?',{owner.bank}),'Existing application or unpaid loan')
   check(type(req.reason)=='string' and #req.reason>=3 and #req.reason<=255 and utf8.len(req.reason) and not req.reason:find('%c'),'Loan purpose required')
   local total,installment=R.quote(amount,t.rate,t.days);local id=uid();local automatic=amount<=t.automatic

   local values={id,owner.type,owner.id,owner.bank,owner.bank,v.actor,name(src),v.branch,amount,total,t.days,installment,t.rate,automatic and 'funding' or 'review',req.reason,os.time()}
   local q={query='INSERT INTO fbank_loans(id,owner_type,owner_id,account_id,active_account,applicant,applicant_name,branch,principal,total,days,installment,rate,state,reason,created,payment_id) VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,NULL)',values=values}
   if automatic then
    q.query='INSERT INTO fbank_loans(id,owner_type,owner_id,account_id,active_account,applicant,applicant_name,branch,principal,total,days,installment,rate,state,reason,created,payment_id) VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)'
    values[17]=id
    submit(src,owner,'loan',0,owner.bank,amount,id,'Loan disbursement',{q},id)
   else tx({q});notify(src,'Application submitted for manager approval.')end
  elseif op=='repay' then
   local owner=account(src,v.company,'repay');local l=check(S("SELECT * FROM fbank_loans WHERE id=? AND owner_type=? AND owner_id=? AND state='active' AND payment_id IS NULL",{req.id,owner.type,owner.id}),'Loan unavailable or payment pending')
   local amount=check(R.amount(req.amount),'Invalid repayment');check(amount<=tonumber(l.total)-tonumber(l.paid),'Amount exceeds outstanding balance')
   local _,due=R.status(l,os.time());if due and due>0 then U('UPDATE fbank_loans SET late=1 WHERE id=?',{l.id})end
   local id=uid();submit(src,owner,'repay',owner.bank,0,amount,l.id,'Loan repayment',{{query='UPDATE fbank_loans SET payment_id=? WHERE id=? AND payment_id IS NULL',values={id,l.id}}},id)
  elseif op=='cancelApplication' then
   local owner=account(src,v.company,'repay');U("UPDATE fbank_loans SET state='cancelled',active_account=NULL WHERE id=? AND owner_type=? AND owner_id=? AND state='review'",{req.id,owner.type,owner.id})
  elseif op=='rentBox' or op=='renewBox' then
   local owner,a=account(src,'','view');local b=S('SELECT * FROM fbank_boxes WHERE character_id=? AND branch=?',{v.actor,v.branch})
   local tier=check(C.boxes[b and b.tier or req.tier],'Invalid box size')
   check(not b or not b.payment_id,'Rent payment pending')
   local id=uid();local box=b and b.id or uid()
   local rows={b and {query='UPDATE fbank_boxes SET payment_id=? WHERE id=? AND payment_id IS NULL',values={id,box}} or {query='INSERT INTO fbank_boxes(id,character_id,branch,tier,payment_id) VALUES(?,?,?,?,?)',values={box,v.actor,v.branch,req.tier,id}}}
   submit(src,owner,'rent',a.bank.id,0,tier.rent,box,'Safe deposit box rent',rows,id)
  elseif op=='openBox' then
   local b=check(S("SELECT * FROM fbank_boxes WHERE character_id=? AND branch=? AND state='active' AND paid_until>?",{v.actor,v.branch,os.time()}),'Rent must be current')
   local t=C.boxes[b.tier];local site=C.branches[v.branch];local storage='bankbox_'..b.id
   local ok,why=inv:CreateStorage({id=storage,name='Bank safe deposit box',slots=t.slots,grams=t.grams,ace='',x=site.x,y=site.y,z=site.z,distance=C.reach});check(ok,why)
   views[src]=nil;TriggerClientEvent(E..'close',src);Wait(150)
   check(cid(src)==v.actor and nearby(src,v.branch),'Character or position changed')
   local opened,err=inv:OpenStorage(src,storage);check(opened,err);return
  elseif op=='duty' then
   local d=bankStaff(src)
   if d then duty[src]=nil;notify(src,'Off duty.')
   else local staff=check(S('SELECT * FROM fbank_staff WHERE character_id=? AND active=1 AND branch=?',{v.actor,v.branch}),'Not employed at this branch');local a=personal(src);duty[src]={id=v.actor,branch=v.branch,rank=tonumber(staff.rank_no),cash=a.cash.id,nextPay=os.time()+C.salarySeconds};notify(src,'On duty.')end
  elseif op=='approve' or op=='decline' then
   local d=check(bankStaff(src),'Enter duty');check(d.rank>=2 and d.branch==v.branch,'Manager required')
   local l=check(S("SELECT * FROM fbank_loans WHERE id=? AND branch=? AND state='review'",{req.id,v.branch}),'Application unavailable')
   check(l.applicant~=v.actor and l.owner_id~=v.actor,'Cannot review your own application')
   if l.owner_type=='business' then
    check(not biz:HasCompanyPermission(l.owner_id,v.actor,'finance') and not biz:HasCompanyPermission(l.owner_id,v.actor,'withdraw'),'Cannot review an affiliated company')
    check(V("SELECT id FROM fb_companies WHERE id=? AND status='active'",{l.owner_id}),'Company no longer active')
   end
   if op=='decline' then U("UPDATE fbank_loans SET state='declined',active_account=NULL,reviewer=? WHERE id=? AND state='review'",{v.actor,l.id})
   else
    local owner={type=l.owner_type,id=l.owner_id,bank=tonumber(l.account_id)}
    local id=uid();submit(src,owner,'loan',0,owner.bank,tonumber(l.principal),l.id,'Approved commercial loan',{{query="UPDATE fbank_loans SET state='funding',reviewer=?,payment_id=? WHERE id=? AND state='review'",values={v.actor,id,l.id}}},id)
   end
  else error('Unknown action',0)end
  if cid(src)==v.actor then sendView(src,branchAt(src),v.company)end
 end)
end)
RegisterCommand('bankappoint',function(src,args)
 if src~=0 and not IsPlayerAceAllowed(src,C.adminAce) then return end
 run(src,function()
  local t=tonumber(args[1]);local branch=args[2];local rank=tonumber(args[3]);check(t and C.branches[branch] and C.ranks[rank],'Usage: bankappoint serverID branch 1|2 (clerk|manager)')
  local who=check(cid(t),'Character unavailable');duty[t]=nil
  U([[INSERT INTO fbank_staff(character_id,name,branch,rank_no) VALUES(?,?,?,?) ON DUPLICATE KEY UPDATE name=VALUES(name),branch=VALUES(branch),rank_no=VALUES(rank_no),active=1]],{who,name(t),branch,rank});notify(t,'Appointed '..C.ranks[rank].name..' at '..C.branches[branch].name);notify(src,'Bank staff appointed.')
 end)
end,false)
RegisterCommand('bankdismiss',function(src,args)
 if src~=0 and not IsPlayerAceAllowed(src,C.adminAce) then return end
 run(src,function()local t=tonumber(args[1]);local who=check(t and cid(t),'Target required');duty[t]=nil;U('UPDATE fbank_staff SET active=0 WHERE character_id=?',{who});notify(t,'Bank employment ended.')end)
end,false)
local function disconnect(src)views[src]=nil;duty[src]=nil;last[src]=nil end
AddEventHandler('playerDropped',function()disconnect(source)end)
AddEventHandler('frontier:playerUnloaded',function(p)disconnect(p.source)end)
MySQL.ready(function()
 while not ready do
  local ok,e=pcall(function()Q('SELECT id FROM fbank_payments LIMIT 0');Q('SELECT id FROM fbank_loans LIMIT 0');Q('SELECT id FROM fbank_boxes LIMIT 0');Q('SELECT character_id FROM fbank_staff LIMIT 0');ready=true end)
  if not ok then print('[frontier_bank] Apply 001_bank.sql: '..tostring(e));Wait(5000)end
 end
 print('[frontier_bank] Ready')
 local nextLate=0
 while true do Wait(5000);if not busy then run(nil,function()
  local now=os.time()
  for _,j in ipairs(Q("SELECT id FROM fbank_payments WHERE state='pending' ORDER BY created LIMIT 30"))do settle(j.id)end
  if now>=nextLate then
   nextLate=now+60
   U([[UPDATE fbank_loans l JOIN fb_companies c ON c.id=l.owner_id SET l.state='cancelled',l.active_account=NULL WHERE l.owner_type='business' AND l.state='review' AND c.status<>'active']])
   U([[UPDATE fbank_loans SET late=1 WHERE state='active' AND late=0 AND paid<LEAST(total,FLOOR(GREATEST(0,CAST(? AS SIGNED)-CAST(started AS SIGNED))/86400)*installment)]],{now})
  end
  for src,d in pairs(duty)do
   if cid(src)~=d.id or not nearby(src,d.branch) then duty[src]=nil;if cid(src)==d.id then notify(src,'Left bank branch; off duty.')end
   elseif now>=d.nextPay then
    d.nextPay=now+C.salarySeconds
    local id=uid();tx({paymentSql(id,d.id,{type='character',id=d.id},'salary',0,d.cash,C.ranks[d.rank].salary,'','Bank duty salary')});settle(id)
   end
  end
 end)end end
end)
