local root='resources/[Frontier]/frontier_outlaw/'
dofile(root..'config.lua');dofile(root..'rules.lua');dofile(root..'underworld_rules.lua')
local plot=string.rep('a',32);local fixture=string.rep('b',32);local workshop={order_id=string.rep('c',32),actor='operator',plot=plot,fixture=fixture}
local onDuty=false;local nearby=true;local reports=0;local executed=false;local warrant=0;local stamp=os.time()
local case={plot=plot,plot_name='Old name',x=10,y=20,z=30,warrant_until=0,state='open'}
local function sql(q,v)return {query=q,values=v}end
MySQL={query={await=function(q)
 if q:find('fo_workshops w JOIN fo_orders') then return {workshop}end
 if q:find('fo_property_cases WHERE state=') then local c={};for k,v in pairs(case)do c[k]=v end;c.warrant_until=warrant;return {c}end
 return {}end},single={await=function(q)
 if q:find('w.fixture FROM fo_property_evidence')then return {fixture=fixture}end
 if q:find('fo_property_cases') then local c={};for k,v in pairs(case)do c[k]=v end;c.warrant_until=warrant;return c end
 end},scalar={await=function(q)if q:find('DISTINCT witness')then return reports end;return 0 end},
 update={await=function(q,v)if q:find('SET warrant_until=')then warrant=v[1]end;return 1 end}}
OutlawWorld={sql=sql,uid=function()return string.rep('d',32)end,tx=function(rows)
 for _,r in ipairs(rows)do if r.query:find('INSERT IGNORE INTO fo_property_evidence')then reports=reports+1 end;if r.query:find("SET state='failed'")then executed=true end end
end}
GlobalState={};function GetResourceState()return 'started'end
exports={
 frontier_property={
  GetProperty=function(_,id)assert(id==plot);return {name='Workshop ranch',x=10,y=20,z=30}end,
  UnderworldCasePoint=function(_,id,f)assert(id==plot and f==fixture);return {x=14,y=25,z=31}end,
  UnderworldProperty=function(_,src,id)return nearby and {id=id}or nil end,
  UnderworldStation=function(_,src,id,f,observe)if src==2 or nearby and observe then return {plot=plot,fixture=fixture,plotName='Workshop ranch',name='Brewing station',kind='brewery',x=14,y=25,z=31}end end
 },
 frontier_sheriff={IsOnDuty=function(_,src)return src==1 and onDuty end,IsRestrained=function()return false end,RecordVerifiedOffence=function()return true end},
 frontier_medical={CanAct=function()return true end}
}
dofile(root..'server/underworld.lua')
local H=Underworld
H.init({check=function(x,m)assert(x,m);return x end,cid=function(src)return src==2 and 'operator' or 'witness' end,capable=function(src)return src==2 or not onDuty end,
 online=function(who)return who=='operator' and 2 or nil end,position=function()return {x=14,y=25,z=31}end,closestTown=function()return 'valentine'end,tell=function()end})
assert(H.cases(1)==nil,'civilian must not get case registry')
assert(H.observation(1).name=='Workshop ranch')
nearby=false;assert(H.observation(1)==nil);assert(not pcall(H.caseAction,1,{op='witness'}))
nearby=true
H.caseAction(1,{op='witness'});assert(reports==1)
onDuty=true
local c=H.cases(1)[1];assert(c.x==14 and c.y==25 and c.plot_name=='Workshop ranch' and c.suspicion==25 and c.near)
local mark=H.caseAction(1,{op='mark',id=plot});assert(mark.propertyCase and mark.x==14 and mark.y==25)
assert(not pcall(H.caseAction,1,{op='warrant',id=plot}))
reports=3;H.caseAction(1,{op='warrant',id=plot});assert(warrant>stamp)
H.caseAction(1,{op='search',id=plot});assert(executed)
print('0.9.5.1 property: private registry, nearby report, exact fixture route, warrant gate and search PASS')
