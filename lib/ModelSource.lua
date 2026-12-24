-- Decodes Pokemon models from the disc, on a worker when the caller can wait and inline when it cannot.
local V=...
local Queue,WorkBudget=V.ExtractQueue,V.WorkBudget
local S={revision=1}
local extractor,opener
local busy=false
function S.install(value,openDisc) extractor,opener=value,openDisc end
-- Stands in for the disc until an inline decode needs it; workers open their own.
local LAZY={}
function S.disc() return LAZY end
function S.busy() return busy end
function S.cancel() busy=false end
local function log(fmt,...)
local l=V.mod and V.mod.log
if l and l.warn then pcall(l.warn,l,fmt,...) end
end
local function jobKey(dex,actions,opts)
local names={}
for name,value in pairs(actions or opts.wantedActions or {}) do
names[#names+1]=tostring(name).."="..(type(value)=="table" and table.concat(value,",") or tostring(value))
end
table.sort(names)
return table.concat({"species",tostring(dex),tostring(opts.variant or "normal"),actions and "actions" or tostring(opts.actionProfile or "full"),
tostring(opts.decodeMode),tostring(opts.skinFix),table.concat(names,";")},"|")
end
function S.request(dex,actions,opts)
if not (Queue and Queue.supported()) then return nil,"unavailable" end
local plain={}
for k,v in pairs(opts) do if type(v)~="function" then plain[k]=v end end
return Queue.request(jobKey(dex,actions,opts),"species",{dex=dex,actions=actions,opts=plain,lock="species:"..tostring(dex)})
end
local function onWorker(dex,actions,opts)
if not (Queue and Queue.supported()) then return false end
local wait
if WorkBudget and WorkBudget.canWait() then wait=WorkBudget.wait
elseif S.hardTask and coroutine.running()==S.hardTask then
wait=function(label) if opts.progress then opts.progress(label) end;coroutine.yield("cpu-slice") end
else
-- This caller must block; let a running job for the same model finish before touching its files.
local running=Queue.locked("species:"..tostring(dex))
while running and not Queue.poll(running) do love.timer.sleep(.002) end
return false
end
local label="Preparing model "..tostring(dex)
local ticket,why
repeat
ticket,why=S.request(dex,actions,opts)
if not ticket then
if why~="busy" then return false end
wait(label)
end
until ticket
while not Queue.poll(ticket) do wait(Queue.progress(ticket) or label) end
local result=ticket.result;Queue.finish(ticket)
if not result then log("model worker for dex %s failed; decoding inline: %s",tostring(dex),tostring(ticket.error));return false end
return true,result.value,result.why
end
local function run(work,owner,disc,dex,actions,opts)
local done,value,why=onWorker(dex,actions,opts)
if done then return value,why end
if busy then return nil,"source extraction in progress" end
if disc==LAZY then
local opened,value=pcall(opener)
if not opened or not value then return nil,"source disc could not be opened: "..tostring(value) end
disc=value
end
busy=true
local committed=WorkBudget and WorkBudget.onCancel(S.cancel) or function() end
local ok
if actions then ok,value,why=pcall(work,owner,disc,dex,actions,opts) else ok,value,why=pcall(work,owner,disc,dex,opts) end
busy=false;committed()
if not ok then return nil,tostring(value) end
return value,why
end
function S.species(owner,disc,dex,opts) return run(extractor.extractSpecies,owner,disc,dex,nil,opts) end
function S.actions(owner,disc,dex,actions,opts)
if not (extractor and type(extractor.extractActions)=="function") then return nil,"selective source-action extractor unavailable" end
return run(extractor.extractActions,owner,disc,dex,actions,opts)
end
return S
