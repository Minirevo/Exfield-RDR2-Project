BusinessWorkplaceRules={}
local R=BusinessWorkplaceRules
local actions={field={'plant','water','fertilize','harvest','clearCrop','fertilizer'},livestock={'water','feed','collect','manure','trainHorse','slaughter'},chicken={'water','feed','collect','manure','slaughter'},well={'fill'},production={'produce'}}
function R.entry(kind,d)
 if type(d)~='table' or type(d.allowed)~='boolean' or not actions[kind] then return nil,'Invalid workplace' end
 if not d.allowed then return {allowed=false} end
 local mode=d.mode; if mode~='free' and mode~='auto' and mode~='manual' then return nil,'Invalid assignment mode' end
 local rights={};for _,a in ipairs(actions[kind])do if type(d.actions)=='table' and d.actions[a]==true then rights[a]=true end end
 if not next(rights) then return nil,'Select at least one permitted action' end
 local task=mode=='manual' and d.task or nil
 if mode=='manual' and not rights[task] then return nil,'Manual task must be permitted' end
 local crop=d.crop
 if crop=='' then crop=nil end
 if crop~=nil and (kind~='field' or type(crop)~='string' or #crop>32 or not crop:match('^[a-z_]+$')) then return nil,'Invalid crop instruction' end
 return {allowed=true,actions=rights,mode=mode,task=task,crop=crop}
end
function R.authorize(entry,op,crop,onDuty)
 if not entry or entry.allowed~=true then return false,'This workplace is not assigned to your rank' end
 if not op then return true end -- read-only state before entering duty
 if not onDuty then return false,'Enter company duty in My Jobs first' end
 if not entry.actions or entry.actions[op]~=true then return false,'Your rank cannot perform this action' end
 if entry.mode=='manual' and entry.task~=op then return false,'Follow the owner’s current work instruction' end
 if op=='plant' and entry.crop and entry.crop~=crop then return false,'Plant the crop specified by the owner' end
 return true
end
function R.suggest(f,a)
 if a.mode=='manual' then return a.task end
 if a.mode~='auto' then return nil end
 local candidates={}
 if f.kind=='field' then
  if f.dead then candidates={'clearCrop'} elseif not f.crop then candidates={'plant'} elseif (f.growth or 0)>=1 then candidates={'harvest'} else
   if (f.water or 0)<=3600 then candidates[#candidates+1]='water' end
   if not f.fertilized then candidates[#candidates+1]='fertilize' end
  end
 elseif f.kind=='well' then candidates={'fill'}
 else
  if (f.animals or 0)>0 then
   if (f.water or 0)<=3600 then candidates[#candidates+1]='water' end
   if (f.feed or 0)<=3600 then candidates[#candidates+1]='feed' end
  end
  if (f.products or 0)>=1 then candidates[#candidates+1]='collect' end
  if (f.manure or 0)>=1 then candidates[#candidates+1]='manure' end
 end
 for _,task in ipairs(candidates)do if a.actions[task] then return task end end
end
