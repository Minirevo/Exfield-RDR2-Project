local _ENV=PropertyRuntime
function tick()
    local now=os.time(); local changed=false; local worked={}
    for src,w in pairs(workers) do
        local s=settlement(w.sid); local b=s and s.buildings[w.bid]
        local valid=b and siteRight(s,b,cid(src),'work') and cid(src)==w.actor and close(src,b)
        local stage=valid and b.stages[b.stage]
        if stage then
            for k,n in pairs(stage.materials) do if (b.delivered[k] or 0)<n then valid=false end end
            if valid then for _,tool in ipairs(stage.tools) do local ok,has=inv:HasTool(src,tool); if not ok or not has then valid=false; break end end end
        else valid=false end
        local clock=GetGameTimer()
        if not valid or clock-w.lastHit>30000 then stopConstruction(src,'Construction paused: tools, materials, access, distance or inactivity.')
        elseif not worked[b.id] then
            worked[b.id]=true
            if w.hit then
                w.hit=false;b.progress=math.min(stage.seconds,b.progress+R.constructionStrike(stage.seconds));changed=true
                if b.progress>=stage.seconds then
                    b.stage=b.stage+1;b.progress=0;b.delivered={}
                    if not b.stages[b.stage] then
                        b.complete=true;stopConstruction(src,'Building completed!')
                        local c=b.contract
                        if c and c.state=='active' then c.state='settling';queue({kind='constructionPay',sid=s.id,bid=b.id,account=c.bank,amount=c.amount});return end
                    else stopConstruction(src,'Stage completed. Deliver the next stage materials.') end
                end
            end
            if workers[src] and (not w.challenge or clock>w.challenge.started+2000) then
                w.seq=w.seq+1;w.challenge={seq=w.seq,target=math.random(30,75)/100,started=clock+500};w.hit=false
                TriggerClientEvent(E..'constructionChallenge',src,{seq=w.seq,target=w.challenge.target,lead=500,sweep=1600,width=.26,progress=b.progress,total=stage.seconds,label=stage.label})
            end
        end
    end
    for _,s in pairs(S.settlements) do if s.status=='active' then
        for _,b in pairs(s.buildings)do local c=b.contract
            if c and c.state=='active' and b.complete then c.state='settling';queue({kind='constructionPay',sid=s.id,bid=b.id,account=c.bank,amount=c.amount});return
            elseif c and (c.state=='offered' or c.state=='active') and (now>=c.expires or (c.state=='offered' and b.complete) or (s.debt>0 and s.overdue and now-s.overdue>=C.TaxGrace)) then
                c.state='refunding';queue({kind='constructionRefund',sid=s.id,bid=b.id,account=c.source,amount=c.amount});return
            end
        end
        if now>=s.nextTax then
            local periods=math.floor((now-s.nextTax)/C.TaxPeriod)+1
            if s.debt==0 then s.overdue=s.nextTax end
            s.debt=s.debt+periods*R.tax(s,C); s.nextTax=s.nextTax+periods*C.TaxPeriod; changed=true
        end
        if s.debt>0 and s.listing then s.listing=nil;changed=true end
        if s.debt>0 and s.overdue and now-s.overdue>=C.TaxGrace and not occupied(s.id) and not plotTransportBound(s) then
            local value=0
            for _,f in pairs(s.furniture or {}) do value=value+C.Furniture[f.item].value end
            for _,b in pairs(s.buildings) do if b.complete then
                value=value+b.value
                for _,f in pairs(b.furniture) do value=value+C.Furniture[f.item].value end
            end end
            local amount=R.foreclosure(value,s.debt,C); local payments=shares(s,amount)
            if payments then s.status='foreclosing'; queue({kind='foreclose',sid=s.id,payouts=payments}); return end
        end
    end end
    if changed then save() end
end
