local root='resources/[Frontier]/frontier_property/'
dofile(root..'config.lua');dofile(root..'shared/rules.lua')
local threads,events,server,targets={},{},{},{}
local V={};V.__sub=function(a,b)return setmetatable({x=a.x-b.x,y=a.y-b.y,z=a.z-b.z},V)end;V.__len=function(p)return math.sqrt(p.x*p.x+p.y*p.y+p.z*p.z)end
function vector3(x,y,z)return setmetatable({x=x,y=y,z=z},V)end
function RegisterCommand()end
function RegisterNetEvent()end
function RegisterNUICallback()end
function AddEventHandler(n,f)events[n]=f end
function CreateThread(f)threads[#threads+1]=f end
function PlayerPedId()return 999 end
function GetEntityCoords()return vector3(0,0,10)end
function IsNuiFocused()return false end
function DoesEntityExist()return true end
function GetResourceState()return 'started'end
function TriggerServerEvent(...)server[#server+1]={...}end
function Wait()error('END TICK')end
exports={frontier_interaction={Publish=function(_,v)targets=v end,Block=function()end,Exclusive=function()end}}
dofile(root..'client/main.lua')
local thread,objects
for _,f in ipairs(threads)do
 local i=1;local found,ob
 while true do local n,v=debug.getupvalue(f,i);if not n then break end;if n=='promptNames'then found=true elseif n=='objects'then ob=v end;i=i+1 end
 if found then thread,objects=f,ob;break end
end
assert(thread and objects)
local function obj(key,item,x,editable,action)
 objects[key]={handle=1,actual=vector3(x,0,10),data={key=key,sid='plot',bid=key,furnitureItem=item,editable=editable,action=action,label=PropertyConfig.Furniture[item].name,x=x,y=0,z=10}}
end
obj('decor','property_chair_bistro',2,true)
obj('storage','property_storage_trunk',3,true,'storageFixture')
obj('private','property_chair_bistro',1,false)
obj('far','property_chair_bistro',15,true)
local ok,err=pcall(thread);assert(not ok and tostring(err):find('END TICK',1,true),tostring(err))
local by={};for _,t in ipairs(targets)do by[t.id]=t end
assert(by['edit:decor'] and by['edit:storage'] and by.storage)
assert(by['edit:storage'].priority==-1 and not by['edit:private'] and not by['edit:far'])
events['frontier_interaction:property'](by['edit:decor'].data)
assert(server[#server][2]=='furnitureEdit' and server[#server][3].fid=='decor' and server[#server][3].sid=='plot')
print('0.9.6.1 normal G integration: decorative and functional edit targets, normal storage action preserved, no distant or unauthorized edit entries PASS')
