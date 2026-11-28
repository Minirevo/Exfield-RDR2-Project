-- Read-only recipe adapter for the market NPC simulation.
exports('MarketRecipe',function(id)
 if GetInvokingResource()~='frontier_market' then return false,'forbidden' end
 local r=ProductionConfig.Recipes[id]
 if not r or not r.npc then return false,'unknown_recipe' end
 return true,{inputs=r.inputs,output=r.output,quantity=r.quantity,seconds=r.seconds}
end)
