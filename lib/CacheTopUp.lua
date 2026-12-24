-- Caches made by an earlier version gain what is new quietly in the background, one job at a time.
local V=...
local T={errors={}}
local request,current,again
local rows={
{kind="crowd",ready=function() local A=V.CrowdAmbience;return not A or A.ready(V.mod) end,done=function() if V.Crowd then V.Crowd.refresh() end end},
{kind="layers",ready=function() local A=V.ArenaLayers;return not A or A.ready() end,done=function() V.ArenaLayers.refresh() end},
{kind="clips",ready=function() return V.TrainerMorph==nil or V.GeneratedAssets.exists("cache/trainers/generic/clips_v2.lua") end,
done=function() V.TrainerMorph.generation=V.TrainerMorph.generation+1 end},
{kind="skies",ready=function() return V.Arena==nil or V.Arena.skiesReady() end,done=function() V.Arena.forgetSkies() end},
{kind="status",ready=function() return V.MoveFXExtractor==nil or V.MoveFXExtractor.statusReady(V.mod) end,done=function()
V.MoveFXExtractor.statusMemory={};V.WazaAudioRuntime.refresh()
end},
{kind="surfaces",ready=function() return V.MoveFXExtractor==nil or V.MoveFXExtractor.surfacesReady(V.mod) end,done=function()
V.mod.cache:forgetModels();V.MoveFXExtractor.clear();V.WazaHandlers.forgetModels()
end},
}
function T.tick(at)
local Q=V.ExtractQueue
if not Q or at<(again or 0) then return end
if request then
local done,result,why=Q.poll(request)
if not done then return end
request=nil
if result and result.value then current.finished=true;pcall(current.done)
else
current.tries=(current.tries or 0)+1;T.errors[current.kind]=tostring(why or result and result.why)
if current.tries>=3 then current.finished=true end
again=at+20
end
return
end
again=at+3
for _,row in ipairs(rows) do
if not row.finished then
local ok,ready=pcall(row.ready)
if ok and ready then row.finished=true
else current=row;request=Q.request(row.kind,row.kind,{});return end
end
end
again=math.huge
end
function T.status()
local out={running=request and current.kind or nil,errors=T.errors}
for _,row in ipairs(rows) do out[row.kind]=row.finished==true end
return out
end
return T
