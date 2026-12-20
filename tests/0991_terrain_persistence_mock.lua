local snapshots,serial={},0
local function clone(x)if type(x)~='table'then return x end;local out={};for k,v in pairs(x)do out[k]=clone(v)end;return out end
json={encode=function(v) if type(v)=='string'then return string.format('%q',v)end;if type(v)=='table'then serial=serial+1;snapshots[tostring(serial)]=clone(v);return tostring(serial)end;return tostring(v)end,decode=function(v)return clone(snapshots[v])or {}end}
local fixtures={fp_settlements={{id='plot',name='Test',x=0,y=0,z=0,radius=100,primary_owner='owner',status='active',map_public=0}},fp_owners={{settlement_id='plot',character_id='owner'}},fp_taxes={{settlement_id='plot',debt=0,next_tax=1234}},fp_buildings={{id='b',settlement_id='plot',exterior='workers_pair',x=30,y=0,z=10,heading=0,radius=24,complete=1,locked=1,asset_value=500}},fp_construction={{building_id='b',stage_no=1,progress_seconds=5}}}
local calls={}
MySQL={query={await=function(q)if q:match('CREATE TABLE')then return {}end;return fixtures[q:match('SELECT %* FROM (.+)')]or {}end},single={await=function()return {revision=1,next_bucket=2}end},transaction={await=function(q)calls=q;return true end}}
dofile('resources/[Frontier]/frontier_property/server/database.lua')
local S,revision=PropertyDB.load();local b=S.settlements.plot.buildings.b
assert(not b.partHeights and not b.supports)
b.partHeights={['1']=0,['2']=1.8};b.supports={{model='alp_rock_01',x=2,y=1,z=-.4,heading=0}}
b.foundationFootprints={['1']={width=4,depth=3,x=.2,y=0}}
b.partTilts={['1']={pitch=2,roll=-3}}
S.settlements.plot.furniture.wall={item='property_wall_stone',x=1,y=2,z=3,heading=45,pitch=4,roll=-1}
PropertyDB.save(S,revision)
local entry,pose;for _,q in ipairs(calls)do if q.query:match('INSERT INTO fp_building_terrain')then entry=q elseif q.query:match('INSERT INTO fp_furniture_pose')then pose=q end end
assert(pose and pose.values[1]=='wall' and pose.values[2]==4 and pose.values[3]==-1)
fixtures.fp_plot_furniture={{id='wall',settlement_id='plot',item_id='property_wall_stone',x=1,y=2,z=3,heading=45}}
fixtures.fp_furniture_pose={{furniture_id='wall',pitch=4,roll=-1}}
assert(entry and entry.values[1]=='b')
fixtures.fp_building_terrain={{building_id='b',settings_json=entry.values[2]}}
S,revision=PropertyDB.load();b=S.settlements.plot.buildings.b
assert(b.partTilts['1'].pitch==2 and b.partTilts['1'].roll==-3)
assert(S.settlements.plot.furniture.wall.pitch==4 and S.settlements.plot.furniture.wall.roll==-1)
assert(b.foundationFootprints['1'].width==4 and b.foundationFootprints['1'].x==.2)
assert(b.partHeights['2']==1.8 and b.supports[1].model=='alp_rock_01' and b.supports[1].z==-.4)
S.settlements.plot.buildings.b=nil;S.settlements.plot.furniture.wall=nil;PropertyDB.save(S,revision)
local deleted,poseDeleted=false,false;for _,q in ipairs(calls)do if q.query:match('DELETE FROM fp_building_terrain')then deleted=true elseif q.query:match('DELETE FROM fp_furniture_pose')then poseDeleted=true end end
assert(deleted and poseDeleted)
print('PASS: new terrain row persists across reload, legacy buildings remain unchanged, deletion removes support data')
