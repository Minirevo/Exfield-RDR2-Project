RegisterCommand('frontierdbstats',function(src,args)
 if src~=0 and not IsPlayerAceAllowed(src,'frontier.admin') then return end
 TriggerEvent('frontier:state:report',args[1]=='reset')
end,false)
