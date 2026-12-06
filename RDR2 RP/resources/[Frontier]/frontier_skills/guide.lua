-- Player-facing documentation of actual gameplay consumers, not generic stats.
local R=SkillsRules
local guide={}
local function entry(id,category,description,training,xp,effects,note,status)
 guide[id]={category=category,description=description,training=training,xpSource=xp,effects=effects,note=note,status=status or 'active'}
end
local gather={'yield','wear','window'}
entry('logging','Gathering','Harvest timber for building and manufacturing.','Equip an axe, fell a valid tree and complete the gathering stages.','10–20 XP per completed harvest, based on performance.',gather,'Actual wood counts are rounded and also depend on tool quality and performance.')
entry('mining','Gathering','Extract ore, coal and stone from mineral deposits.','Equip a pickaxe and complete the mining stages at a valid rock.','10–20 XP per completed harvest, based on performance.',{'yield','wear','rare','window'},'Rare finds are more likely relative to their base chance; gold ore still yields one unit.')
entry('prospecting','Gathering','Search approved waterways for gold dust, flakes and nuggets.','Equip a pan at an approved river reach and complete the panning stages.','10–20 XP per completed attempt, including attempts with no gold.',{'wear','rare','window'},'Gold rewards are one unit; region, pan quality and performance also influence the capped chance multiplier.')
entry('clay','Gathering','Collect clay for bricks, pottery and construction supplies.','Equip a shovel at an approved clay location and finish the digging stages.','10–20 XP per completed harvest.',gather,'Actual clay counts depend on tool quality, performance and rounding.')
entry('sand','Gathering','Gather sand for glassmaking and other materials.','Equip a shovel at an approved sand location and finish the digging stages.','10–20 XP per completed harvest.',gather,'Actual sand counts depend on tool quality, performance and rounding.')
entry('herbalism','Gathering','Harvest plants and herbs for medicine and trade.','Equip a sickle and harvest eligible plants.','10–20 XP per completed harvest, based on the recorded score.',{'yield','wear'},'Plant harvesting does not currently use the multi-stage timing bonus.')
entry('hunting','Gathering','Process hunted animals into meat and pelts.','Skin eligible animals with a working Frontier knife.','20 XP per completed skinning reward.',{'yield','wear'},'The yield multiplier applies to meat; the pelt reward stays fixed.')
entry('fishing','Gathering','Catch fish for food, preservation and trade.','Complete a valid fishing catch using a working rod.','20 XP per completed catch.',{'wear'},'Each catch still yields one fish; no increased catch rate or yield is currently applied.')
local function production(id,description,training,quality,note)
 local effects={'window'}
 if quality then effects[#effects+1]='quality';effects[#effects+1]='npcQuality' end
 entry(id,'Manufacturing',description,training,'20 XP per manually completed production batch.',effects,note or (quality and 'Quality applies only to recipes with quality-enabled outputs. NPC work uses the station grantor’s level and does not award XP.' or 'Output quantities are fixed by recipes. These recipes do not currently produce quality-rated items. NPC work does not award XP.'))
end
production('blacksmithing','Forge metal components and durable tools.','Work at a forge or anvil; craft metal parts or tools. The gathering workshop also supports tool crafting and repair.',true,'Quality applies to quality-enabled tools and components, not ordinary bulk goods. Gathering workshop forging or repair gives 25 XP; NPC work gives no XP.')
guide.blacksmithing.xpSource='20 XP per manual production batch; 25 XP per gathering-workshop craft or repair.'
production('gunsmithing','Manufacture firearms and custom components.','Complete manual gunsmith production orders.',true,'Quality applies to quality-enabled outputs. Firearms are manual-only. Existing designs and recipes determine weapon properties; no automatic recipe unlocks are tied to level.')
guide.gunsmithing.effects={'window','quality'}
production('carpentry','Process wood and build furniture, tools and wagon components.','Saw planks and manually craft at carpentry stations.',true)
production('cooking','Prepare food, preserved fish and bread.','Complete manual stove or oven recipes.',false)
production('metallurgy','Refine ores and precious metals into usable materials.','Manually smelt or refine materials at a smeltery.',false)
production('leatherworking','Tan hides and manufacture leather goods.','Complete manual tanning or leatherwork recipes.',true)
production('milling','Turn harvested wheat into flour.','Complete manual grain-mill recipes.',false)
production('ceramics','Shape clay and fire bricks and pottery.','Complete manual pottery or kiln recipes.',true)
production('glassmaking','Make glass and bottles from sand and fuel.','Complete manual glassmaking recipes.',false)
production('medicine','Manufacture medicinal preparations and tonics.','Complete manual apothecary recipes.',false,'This is medicine production, not patient treatment. See Medical practice for surgery.')
production('jewellery','Create precious-metal jewellery.','Complete manual jewellery recipes.',true)
entry('doctoring','Medicine','Perform medical procedures and treat injuries through the medical system.','Successfully complete medical procedure timing stages.','8–36 base XP depending on procedure; acceptable outcomes award half (rounded down); failures award none.',{'perfect','acceptable'},'Timing windows are rounded to whole milliseconds. Medical permissions and equipment requirements do not change with skill level.')
entry('transportation','Logistics','Complete freight work and deliver goods.','Complete paid player or market freight contracts as the carrier.','10–1,000 XP per completed contract, based on cargo weight (1 XP per 10 kg, bounded).',{},'XP is implemented, but there is no level-based freight capacity, payout or speed bonus yet.','xp_only')
entry('farming','Agriculture','Work as a general farmhand at NPC farms.','Sign a farm contract and complete rotating crop and livestock tasks.','20 XP per completed NPC farm task.',{},'Skill levels unlock employment promotions and slightly wider farm minigame timing tolerances. Player-owned farming is unchanged.')
entry('husbandry','Agriculture','Raise and care for livestock.','Animal care and breeding are available, but do not yet award this skill XP.','No XP source implemented.',{},'No level bonus is connected to livestock yet.','unlinked')
entry('construction','Construction','Build and expand settlements.','Construction gameplay is available, but does not yet award this skill XP.','No XP source implemented.',{},'No level bonus is connected to construction yet.','unlinked')
for _,id in ipairs({'bootlegging','smuggling','thievery','forgery'}) do
 entry(id,'Kriminalität',R.names[id],'Kriminelle Aktivitäten abschließen.','Erfahrung gemäß bestätigter Aktivität.',{},'Nur tatsächlich implementierte Spielvorteile gelten.','xp_only')
end
local function effects(level)
 local t=(level-1)/99
 -- Read common gathering coefficients from the same rules as gameplay.
 local s=R.stats(R.threshold(level))
 return {
  yield=(s.yield-1)*100,wear=(1-s.wear)*100,rare=(s.rare-1)*100,window=(s.window-1)*100,
  quality=level*.4,npcQuality=level,perfect=60*t,acceptable=50*t
 }
end
local definitions={
 yield={'Resource yield','%','bonus','Multiplier before rounding and tool/performance adjustments.'},
 wear={'Tool wear reduction','%','bonus','Less tool durability consumed per completed action.'},
 rare={'Rare find chance multiplier','%','bonus','Relative increase to base rare-find chances, not percentage points.'},
 window={'Timing window width','%','bonus','Wider target zone on timed actions.'},
 quality={'Manual quality contribution',' pts','absolute','Level contribution before performance, equipment, rounding and caps.'},
 npcQuality={'NPC quality ceiling',' / 100','absolute','Quality range is 0 to this ceiling for eligible recipes, using station grantor skill.'},
 perfect={'Perfect timing tolerance','%','bonus','Wider perfect surgical timing tolerance before rounding.'},
 acceptable={'Acceptable timing tolerance','%','bonus','Wider acceptable surgical timing tolerance before rounding.'}
}
function R.describe(id,xp)
 local s=R.stats(xp);local g=guide[id] or {category='Sonstige',description='Keine Detailbeschreibung verfügbar.',training='Noch nicht dokumentiert.',xpSource='Noch nicht dokumentiert.',effects={},note='Keine zusätzlichen Boni dokumentiert.',status='unlinked'}
 local current,next,max=effects(s.level),effects(math.min(s.level+1,100)),effects(100)
 s.id=id;s.name=R.names[id];s.category=g.category;s.description=g.description;s.training=g.training;s.xpSource=g.xpSource;s.note=g.note;s.status=g.status
 s.nextLevel=s.level<100 and s.level+1 or nil
 s.levelStart=R.threshold(s.level);s.nextThreshold=s.nextLevel and R.threshold(s.nextLevel) or nil
 s.remaining=s.nextThreshold and math.max(0,s.nextThreshold-s.xp) or 0
 s.benefits={}
 for _,key in ipairs(g.effects) do
  local d=definitions[key]
  s.benefits[#s.benefits+1]={id=key,label=d[1],unit=d[2],kind=d[3],description=d[4],current=current[key],next=next[key],maximum=max[key]}
 end
 return s
end
