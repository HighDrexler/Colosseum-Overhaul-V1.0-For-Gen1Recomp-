-- Runs source extraction on the engine's background jobs. Every caller keeps an inline path for hosts without them.
local V=...
local mod=V.mod
local Q={revision=1,slots=2}
local SCRIPT="extract/ExtractJob.lua"
local LAST={species="PokemonExtractor",movefx="MoveFXExtractor",lights="StageLights",layers="StageLayers",clips="TrainerExtractor",crowd="CrowdAmbience",skies="ArenaBuilder",surfaces="MoveFXExtractor",status="WazaSfxBuilder"}
local COMPAT={"lib/NativeLauncherCompat.lua","lib/CacheCodec.lua","lib/ModelCacheArchive.lua","extract/Suite.lua"}
local live={}
local serial=0
local supported
local sources={}
local stats={started=0,completed=0,failed=0,adopted=0}
local function now() return love.timer.getTime() end
local function jobs()
local ok,api=pcall(function() return mod.job end)
return ok and api or nil
end
local function moduleSources(last)
if not sources[last] then
local function read(path) return mod:read(path) end
local rows=V.Suite.sources(read,last)
for _,path in ipairs(COMPAT) do rows[path]=assert(read(path),"missing "..path) end
sources[last]=rows
end
return sources[last]
end
function Q.supported()
if supported==nil then
local api=jobs()
local ok,value=pcall(function() return api:available() end)
supported=ok and value==true and mod.imports~=nil and mod.cache~=nil
end
return supported
end
function Q.inflight()
local n=0
for _,t in pairs(live) do if not Q.poll(t) then n=n+1 end end
return n
end
local function settle(t,r)
jobs():release(t.handle);t.done=true
if r.status~="ok" or type(r.result)~="table" then
stats.failed=stats.failed+1;t.error=tostring(r.err or r.status)
-- A host that cannot give workers the source or cache fails every job the same way.
if t.kind=="species" and stats.completed==0 and stats.failed>=2 then supported=false end
return
end
stats.completed=stats.completed+1
local result=r.result;t.result=result
for _,path in ipairs(result.deleted or {}) do pcall(mod.cache.delete,mod.cache,path) end
if V.GeneratedAssets then
for _,path in ipairs(result.deleted or {}) do V.GeneratedAssets.forget(path) end
V.GeneratedAssets.adopt(result.written or {})
end
if mod.cache.forgetModels then mod.cache:forgetModels() end
if V.RuntimeMeshCache then
for path in pairs(result.written or {}) do if path:sub(-4)==".lua" then V.RuntimeMeshCache.invalidateLua(path) end end
end
if t.kind=="species" and V.PokemonActors and V.PokemonActors.forgetSource then V.PokemonActors.forgetSource(t.dex,t.variant) end
for _,row in ipairs(result.manifest or {}) do V.PokemonExtractor.recordManifest(mod,row.dex,row.stem,row.paths,row.variant,row.merge) end
end
function Q.poll(t)
if not t.done and now()-(t.polled or 0)>=.004 then
t.polled=now()
local r=jobs():poll(t.handle)
if r.status~="pending" then settle(t,r) end
end
return t.done,t.result,t.error
end
function Q.progress(t)
if t.done or not t.progressPath or now()-(t.progressAt or 0)<.25 then return t.label,t.current,t.total end
t.progressAt=now()
local ok,raw=pcall(mod.cache.read,mod.cache,t.progressPath)
if ok and type(raw)=="string" then
local owner,current,total,label=raw:match("^([^\t]*)\t([^\t]*)\t([^\t]*)\t(.*)$")
if label and owner==t.progressId then t.current,t.total,t.label=tonumber(current),tonumber(total),label end
end
return t.label,t.current,t.total
end
-- The same key always joins the running job, so an abandoned wait never extracts twice.
function Q.request(key,kind,args)
if not Q.supported() then return nil,"unavailable" end
for k,t in pairs(live) do if Q.poll(t) and k~=key then live[k]=nil end end
local t=live[key]
if t and not t.done then stats.adopted=stats.adopted+1;return t end
live[key]=nil
if Q.inflight()>=Q.slots or args and Q.locked(args.lock) then return nil,"busy" end
serial=serial+1
local task={id=mod.id,path=mod.path,kind=kind,last=LAST[kind],sources=moduleSources(LAST[kind]),
progressId=("%d-%.3f"):format(serial,now()),progressPath=kind=="movefx" and "build/extract_jobs_v1/movefx.txt" or nil}
for k,v in pairs(args or {}) do task[k]=v end
local ok,handle,why=pcall(function() return jobs():run(SCRIPT,task,{assetIO=true,maxSeconds=300}) end)
if not ok or not handle then return nil,tostring(why or handle) end
t={handle=handle,kind=kind,key=key,lock=task.lock,dex=task.dex,variant=task.opts and task.opts.variant,progressPath=task.progressPath,progressId=task.progressId,started=now()}
live[key]=t;stats.started=stats.started+1
return t
end
function Q.locked(lock)
if not lock then return nil end
for _,t in pairs(live) do if t.lock==lock and not Q.poll(t) then return t end end
return nil
end
function Q.finish(t) if live[t.key]==t and t.done then live[t.key]=nil end end
function Q.status()
local out={inflight=Q.inflight(),supported=supported}
for k,v in pairs(stats) do out[k]=v end
return out
end
return Q
