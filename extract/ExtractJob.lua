-- Background half of lib/ExtractQueue.lua: runs one source extraction in a worker.
local task=...
local api=job
if task.mode=="probe" then return {assetIO=api~=nil and api.imports~=nil and api.cache~=nil} end
local deleted={}
local written={}
local store={}
function store:write(path,bytes) deleted[path]=nil;return api.cache:write(path,bytes) end
function store:read(path) if deleted[path] then return nil,"missing" end;return api.cache:read(path) end
function store:info(path) if deleted[path] then return nil end;return api.cache:info(path) end
function store:exists(path) return self:info(path)~=nil end
function store:delete(path) deleted[path]=true;return true end
local mod={id=task.id,path=task.path,imports=api.imports,cache=store}
function mod:read(path) return task.sources[path] end
local function package(path,arg)
local chunk=assert(load(assert(task.sources[path],"missing "..path),"@"..path))
return chunk(arg)
end
package("lib/NativeLauncherCompat.lua").install(mod)
local Codec=package("lib/CacheCodec.lua");Codec.install(mod)
package("lib/ModelCacheArchive.lua",Codec).install(mod)
local inner=mod.cache
mod.cache=setmetatable({write=function(_,path,bytes)
local ok,why=inner:write(path,bytes)
if ok~=nil and ok~=false then written[path]=#bytes else written[path]=nil end
return ok,why
end,delete=function(_,path) written[path]=nil;return inner:delete(path) end},{__index=function(_,k)
local v=inner[k]
if type(v)~="function" then return v end
return function(_,...) return v(inner,...) end
end})
local V=package("extract/Suite.lua").load(package,{},task.last)
local disc=assert(V.GameCubeDisc.open(mod))
local timer=love.timer.getTime
local last=0
local function progress(label,current,total)
local now=timer()
if not task.progressPath or now-last<.2 then return end
last=now
api.cache:write(task.progressPath,("%s\t%s\t%s\t%s"):format(task.progressId,tonumber(current) or 0,tonumber(total) or 0,tostring(label)))
end
local out={}
if task.kind=="species" then
local P=V.PokemonExtractor;local opts=task.opts
out.manifest={};P.manifestSink=function(row) out.manifest[#out.manifest+1]=row end
opts.progress=progress
if task.actions then out.value,out.why=P.extractActions(mod,disc,task.dex,task.actions,opts)
else out.value,out.why=P.extractSpecies(mod,disc,task.dex,opts) end
if out.value then out.value.trail=nil end
elseif task.kind=="movefx" then
out.generated={}
out.value,out.why=V.MoveFXExtractor.extractAllMoves(mod,disc,progress,out.generated,task.opts)
elseif task.kind=="lights" then out.value,out.why=V.StageLights.run(mod,disc)
elseif task.kind=="layers" then out.value,out.why=V.StageLayers.run(mod,disc)
elseif task.kind=="clips" then out.value,out.why=V.TrainerExtractor.addClips(mod,disc)
elseif task.kind=="surfaces" then out.value,out.why=V.MoveFXExtractor.refreshSurfaces(mod,disc,progress)
elseif task.kind=="status" then
local FX,sounds=V.MoveFXExtractor
sounds,out.why=FX.buildStatus(mod,disc,progress)
if sounds then out.value,out.why=V.WazaSfxBuilder.add(mod,disc,sounds) end
if out.value then out.value=mod.cache:write(FX.statusMarkerPath,FX.statusMarkerValue)~=false end
elseif task.kind=="skies" then out.value=V.ArenaBuilder.refreshSkies(mod,disc)
elseif task.kind=="crowd" then out.value,out.why=V.CrowdAmbience.run(mod,disc)
else error("unknown extraction job: "..tostring(task.kind),0) end
out.written=written;out.deleted={}
for path in pairs(deleted) do out.deleted[#out.deleted+1]=path end
return out
