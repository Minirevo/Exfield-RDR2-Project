-- Drive real HUD menu-focus coroutine with mock natives.
local focused,wheel,radarHidden,hudHidden=false,false,false,false
local now=1000
local threads,events,messages={},{},{}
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
RegisterNUICallback=function()end
RegisterNetEvent=function()end
RegisterCommand=function()end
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
