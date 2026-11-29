-- Read-only recipe adapter for the market NPC simulation.
exports('MarketRecipe',function(id)
 if GetInvokingResource()~='frontier_market' then return false,'forbidden' end
 local station=id:match('^v3_(.+)
 if not r or not r.npc then return false,'unknown_recipe' end
 return true,{inputs=r.inputs,output=r.output,quantity=r.quantity,seconds=r.seconds}
end)

exports('MarketCommodityRecipes',function()
 if GetInvokingResource()~='frontier_market' then return false,'forbidden' end
 local out={}
 for id,r in pairs(StationConfig.recipes) do
  if r.npc and not r.quality and not r.manualOnly then
   out[id]={inputs=r.inputs,output=r.output,quantity=r.quantity,seconds=r.npc,station=r.station}
  end
 end
 return true,out
end)
)
 if station then local r=StationConfig.recipes[station];if not r or not r.npc or r.quality or r.manualOnly then return false,'unknown_recipe' end;return true,{inputs=r.inputs,output=r.output,quantity=r.quantity,seconds=r.npc} end
 local r=ProductionConfig.Recipes[id]
 if not r or not r.npc then return false,'unknown_recipe' end
 return true,{inputs=r.inputs,output=r.output,quantity=r.quantity,seconds=r.seconds}
end)

exports('MarketCommodityRecipes',function()
 if GetInvokingResource()~='frontier_market' then return false,'forbidden' end
 local out={}
 for id,r in pairs(StationConfig.recipes) do
  if r.npc and not r.quality and not r.manualOnly then
   out[id]={inputs=r.inputs,output=r.output,quantity=r.quantity,seconds=r.npc,station=r.station}
  end
 end
 return true,out
end)
