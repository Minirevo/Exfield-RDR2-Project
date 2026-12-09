FrontierWheelLayout={}
local function entry(name,kind,target,resource)
 return {name=name,kind=kind,target=target,resource=resource}
end
function FrontierWheelLayout.main(guns)
 return {
  guns and guns[2] or entry('Primary','disabled'),
  guns and guns[1] or entry('Sidearm','disabled'),
  entry('Tools','page','tools'),entry('Food','page','food'),
  entry('Drinks','page','drink'),entry('Medical chart','menu','medical','frontier_medical'),
  entry('Surrender','surrender','surrender'),entry('Unarmed','holster'),
  entry('Character','menu','frontier_character','frontier_character')
 }
end
function FrontierWheelLayout.character()
 return {
  entry('Inventory','menu','inventar','frontier_inventory'),
  entry('Documents','documents'),
  entry('Skills','menu','skills','frontier_skills'),
  entry('Business','menu','business','frontier_business'),
  entry('Property','menu','propertymenu','frontier_property'),
  entry('Finances','menu','frontier_bank','frontier_economy'),
  entry('Trade','menu','handel','frontier_trade'),
  entry('Character','profile'),
  entry('Back','page','main')
 }
end
function FrontierWheelLayout.tools(belt,onDuty)
 local slots={}
 for i=1,6 do
  local row=belt and belt[i]
  if row and row.kind then
   slots[i]={name=row.name,kind='tool',quality=row.quality,uses=row.uses,maxUses=row.maxUses,equipped=row.equipped,target=i}
  else slots[i]=entry(row and row.name or 'Empty','disabled') end
 end
 slots[7]=entry('Put away','toolHolster')
 slots[8]=entry('Back','page','main')
 if onDuty then slots[9]=entry('Duty lasso','menu','lawlasso','frontier_sheriff') end
 return slots
end

function FrontierWheelLayout.consumables(rows)
 local slots={}
 for i=1,7 do
  local item=rows and rows[i]
  slots[i]=item and {name=item.name,kind='consume',target=item.item,quantity=item.quantity} or entry('Empty','disabled')
 end
 slots[8]=entry('Back','page','main')
 return slots
end
