dofile('config.lua')
dofile('employment_rules.lua')
dofile('../frontier_production/stations.lua')
dofile('../frontier_market/catalog_v3.lua')
local recipes={}
for _,r in ipairs(MarketCatalogV3.recipes)do recipes[r[1]]=r end
local count=0
local sql=assert(io.open('sql/004_industrial_employment.sql')):read('*a')
for id,p in pairs(JobsConfig.industry)do
 count=count+1
 assert(id=='ind_'..p.merchant and #id<=48 and JobsConfig.employers[id])
 local r=assert(StationConfig.recipes[p.recipe],p.recipe)
 assert(r.skill==p.profession and r.output==p.output and r.quantity==p.quantity)
 assert(EmploymentRules.industrialRounds(p.recipe)==r.rounds,'Pay complexity differs from actual QTE for '..p.recipe)
 assert(r.npc and not r.quality and not r.manualOnly and r.skill~='jewellery')
 assert(p.quota==p.quantity*10 and p.reward>0)
 local m=assert(recipes[p.merchant],p.merchant)
 assert(m[3]==p.recipe and m[4]==p.output)
 assert(sql:find("p_merchant='"..p.merchant.."'",1,true))
 for item,n in pairs(r.inputs)do assert(sql:find("JSON_EXTRACT(p_inputs,'$."..item.."')="..n,1,true)) end
end
assert(count==13)
print('Industrial employment: 13 matching commodity recipes and merchant profiles')
