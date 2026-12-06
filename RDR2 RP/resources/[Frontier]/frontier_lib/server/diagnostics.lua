RegisterCommand('frontierdbstats',function(src,args)
 if src~=0 and not IsPlayerAceAllowed(src,'frontier.admin') then return end
 TriggerEvent('frontier:state:report',args[1]=='reset')
end,false)

RegisterCommand('frontierdbflush',function(src)
 if src~=0 and not IsPlayerAceAllowed(src,'frontier.admin') then return end
 TriggerEvent('frontier:state:flush')
end,false)
