dofile('config.lua')
dofile('regional.lua')
local R=FrontierRegionalEvents
local count,seen=0,{}
for _,t in ipairs(FrontierEvents.templates)do
 assert(not seen[t.id] and #t.id<=32);seen[t.id]=true
 if t.item then
  count=count+1
  assert(t.kind=='market' or FrontierEvents.towns[t.town])
  local e={id='12345678901234567890123456789012',format_version=4,town=t.town or 'valentine'}
  local duration=R.duration(e,t);assert(duration>=t.duration*.8 and duration<=t.duration*1.2)
  e.expires=1000+duration
  for i,f in ipairs({0,.3,.6,.85,1})do
   local phase,strength=R.phase(e,t,1000+math.floor(duration*f))
   assert(phase==i)
   assert(R.scale(e,t.ask,strength)>=.4 and R.scale(e,t.ask,strength)<=2)
   local a=R.article(e,t,phase,t.bundle or {t.item},'Test town')
   assert(#a.key<96 and #a.headline<160 and not a.body:find('%%'))
  end
 end
end
assert(count==30)
print('30 regional economic templates and all lifecycle phases passed')
