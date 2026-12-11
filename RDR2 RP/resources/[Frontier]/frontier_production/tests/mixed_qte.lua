dofile('../frontier_gathering/config.lua');dofile('../frontier_gathering/rules.lua');json={encode=function(v)return string.format('%q',v)end};dofile('stations.lua')
local R=StationRules
local q=R.qteChallenges({station='anvil'},{.5,.5,.5,.5},.16,function(lo,hi)return lo end,true)
assert(q[1].mode=='rhythm' and q[2].mode=='precision' and q[3].mode=='hold' and q[4].mode=='rhythm')
