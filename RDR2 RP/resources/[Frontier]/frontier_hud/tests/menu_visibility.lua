-- Drive real HUD menu-focus coroutine with mock natives.
local focused,wheel,radarHidden,hudHidden=false,false,false,false
local now=1000
local threads,events,messages={},{},{}
local callbacks,commands,icons={},{},{}
Citizen={InvokeNative=function(hash,id,state)assert(hash==0xC116E6DF68DCE667);assert(id==0 or id==1 or id==4 or id==5);icons[id]=state end}
LocalPlayer={state={IsInSession=true}}
IsNuiFocused=function()return focused end
IsRadarHidden=function()return radarHidden end
IsHudHidden=function()return hudHidden end
DisplayRadar=function(show)radarHidden=not show end
DisplayHud=function(show)hudHidden=not show end
GetResourceState=function(r)return r=='frontier_wheel' and 'started' or 'missing' end
GetGameTimer=function()return now end
exports=setmetatable({frontier_wheel={IsWheelOpen=function()return wheel end}},{__call=function()end})
CreateThread=function(f)threads[#threads+1]=coroutine.create(f)end
Wait=function()coroutine.yield()end
SendNUIMessage=function(m)messages[#messages+1]=m end
RegisterNUICallback=function(n,f)callbacks[n]=f end
RegisterNetEvent=function()end
RegisterCommand=function(n,f)commands[n]=f end
AddEventHandler=function(e,f)events[e]=f end
GetCurrentResourceName=function()return 'frontier_hud'end
TriggerEvent=function()end
dofile('client.lua')
local function tick(ms)now=now+(ms or 50);local ok,e=coroutine.resume(threads[1]);assert(ok,e)end
tick();assert(not radarHidden and not hudHidden)
focused=true;tick();assert(radarHidden and hudHidden and messages[#messages].type=='hide')
focused=false;tick(100);assert(radarHidden and hudHidden,'handoff debounce')
focused=true;tick(100);assert(radarHidden and hudHidden)
focused=false;tick(201);assert(not radarHidden and not hudHidden,'restore after menu closes')
wheel=true;tick();assert(radarHidden and hudHidden,'unfocused wheel hides HUD')
wheel=false;tick(201);assert(not radarHidden and not hudHidden)
radarHidden=true;hudHidden=true;focused=true;tick();focused=false;tick(201);assert(radarHidden and hudHidden,'do not reveal an already hidden HUD')
radarHidden=false;hudHidden=false;focused=true;tick();events.onClientResourceStop('frontier_hud');assert(not radarHidden and not hudHidden)
print('HUD focus, wheel, handoff and prior visibility passed')

local function coreTick()local ok,e=coroutine.resume(threads[2]);assert(ok,e)end
local function expect(state)for _,id in ipairs({0,1,4,5})do assert(icons[id]==state)end end
coreTick();assert(next(icons)==nil,'not before NUI ready')
callbacks.ready(nil,function()end);coreTick();expect(2)
commands.frontierhud();coreTick();expect(0)
commands.frontierhud();coreTick();expect(2)
LocalPlayer.state.IsInSession=false;coreTick();expect(0)
LocalPlayer.state.IsInSession=true;coreTick();expect(2)
events.onClientResourceStop('frontier_hud');expect(0)
print('Player native health/stamina suppression and restoration passed')
