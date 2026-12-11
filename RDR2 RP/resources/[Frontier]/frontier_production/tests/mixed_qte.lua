dofile('config.lua');dofile('stations.lua')
local R=ProductionStationRules or StationRules
-- Locate the actual exported rule table without changing existing tests.
R=R or FrontierProductionStationRules
if not R then for _,v in pairs(_G)do if type(v)=='table' and type(v.qteChallenges)=='function'then R=v;break end end end
assert(R)
local q=R.qteChallenges({station='anvil'},{.5,.5,.5,.5},.16,nil,true)
assert(q[1].mode=='rhythm' and q[2].mode=='precision' and q[3].mode=='hold' and q[4].mode=='rhythm')
