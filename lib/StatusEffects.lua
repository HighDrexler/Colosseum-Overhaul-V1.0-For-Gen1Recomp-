-- What the disc shows on a Pokemon outside of moves: conditions, changes of stats, berries, the weather's turn.
-- The battle's text waits for these the way it waits for a move.
local V=...
local S={version=1,live={},lasting={},serial=0,clock=0}
local LIMIT={frozen=1.6}

-- Attack red, defence green, speed blue, accuracy gray; several at once are gray as well.
local HUE={attack="red",atk="red",spatk="red",spattack="red",specialattack="red",
defense="green",def="green",spdef="green",spdefense="green",specialdefense="green",evasion="green",eva="green",
speed="blue",spd="blue",spe="blue",accuracy="gray",acc="gray",
-- Generation 1 has one Special for both.
special="red",spc="red"}
function S.statName(stat,change)
local hue=HUE[tostring(stat or ""):lower():gsub("[^%a]","")]
return hue and hue..((tonumber(change) or 0)<0 and "_down" or "_up") or nil
end
local CONDITION={psn="poison",poison="poison",poisoned="poison",tox="toxic",toxic="toxic",bad_poison="toxic",
brn="burn",burn="burn",burned="burn",par="paralysis",paralysis="paralysis",paralyze="paralysis",paralyzed="paralysis",
slp="sleep",sleep="sleep",asleep="sleep",frz="freeze",freeze="freeze",frozen="freeze",
confusion="confusion",confuse="confusion",confused="confusion",infatuation="attraction",attract="attraction",
curse="curse",cursed="curse",nightmare="nightmare",leech_seed="seed",ingrain="roots",
rain="rain",sun="sun",sunny="sun",hail="hail",sandstorm="sand"}
function S.conditionName(status) return CONDITION[tostring(status or ""):lower()] end

-- Several effects of the turn borrow a move: the trap that keeps squeezing, a wish coming true.
local function specFor(name)
local id=tonumber(name)
if id then
local spec=V.MoveFXExtractor and V.MoveFXExtractor.peek(id)
return spec and V.WazaPhasePolicy.select(spec,{moveId=id,phase="attack"}) or nil
end
local spec,why=V.MoveFXExtractor and V.MoveFXExtractor.peekStatus and V.MoveFXExtractor.peekStatus(name)
if not spec then return nil,why end
return V.WazaPhasePolicy.select(spec,{phase="attack"})
end

function S.has(name) return specFor(name)~=nil end

local function drop(f,reason)
local R=V.ReleasePresentation
local ctx,records=f.context,nil
if f.record then ctx,records=R.pairContext(f.session,f.record,f) end
if ctx then R.inWorld(f,ctx,records,function(c)
V.WazaSequenceRuntime:finish(c,reason or "status-effect-over")
V.CurrentSpriteModels:clearReleaseFx()
end) end
if f.actor and f.actor.sourceModulation==f.modulation then f.actor.sourceModulation=nil end
if f.world and V.WazaHandlers.sideWorlds then V.WazaHandlers.sideWorlds[f.world]=nil end
f.world=nil;f.instance=nil
end

-- who is "player" or "enemy" in a single battle, else the record of a Pokemon in that session.
local function start(context,who,name,session)
local R=V.ReleasePresentation
local spec=R and V.WazaSequenceRuntime and V.WazaHandlers and specFor(name)
if not (spec and context) then return nil end
S.serial=S.serial+1
local f={serial="status-"..S.serial,name=name,spec=spec,age=0,context=context,session=session,who=who}
local owner,target,records=who,who=="player" and "enemy" or "player",nil
local ctx=context
if session then
f.record=who;f.actor=who.actor;owner,target="player","enemy"
ctx,records=R.pairContext(session,who,f)
else
local held=V.CurrentSpriteModels.stadiumActors[who]
f.actor=held and held.actor
end
if not (ctx and f.actor) then return nil end
if tonumber(name) then target=owner end
local ok,inst=R.inWorld(f,ctx,records,function(c)
return V.WazaSequenceRuntime:start(c,owner,spec,{role="attack",target=target,allowPartial=true,
globalTimingPoints={0,0,0,0},presentationSerial=f.serial})
end)
if not (ok and inst) then S.lastError=tostring(inst);drop(f);return nil end
f.instance=inst
if V.WazaHandlers.sideWorlds then V.WazaHandlers.sideWorlds[f.world]=true end
return f
end
function S.play(context,who,name,session)
local f=start(context,who,name,session)
if not f then return nil end
S.live[#S.live+1]=f
-- Falling asleep and freezing are heard; what is seen belongs to the condition itself.
if name=="freeze" then
local ice=start(context,who,"frozen",session)
if ice then table.insert(S.live,#S.live,ice) end
elseif name=="sleep" and not S.lasting[f.actor] then
S.lasting[f.actor]={name="sleep",seen=S.clock,grace=S.clock+6,effect=start(context,who,"asleep",session)}
end
return f
end
local function forget(actor)
local row=S.lasting[actor]
if row then S.lasting[actor]=nil;if row.effect then drop(row.effect) end end
end
-- Asked every frame for a Pokemon on the field: a sleeper keeps breathing its Zs, a frozen one stands still.
-- Gives back how far its own motion goes on.
function S.condition(context,who,actor,status,dt,session)
if not actor then return dt end
local name=S.conditionName(status)
local row=S.lasting[actor]
if actor.faintAge or actor.recallAge or actor.pendingFaint or actor.pendingRecall or actor.state=="faint" or actor.state=="removal" then
forget(actor);return dt
end
if name=="sleep" then
if not row then row={name=name};S.lasting[actor]=row end
row.seen=S.clock;row.grace=nil
if not row.effect and not row.failed and (actor.spawnScale or 1)>=1 then
row.effect=start(context,who,"asleep",session);row.failed=not row.effect
end
elseif row and row.grace and S.clock<row.grace then row.seen=S.clock
elseif row then forget(actor) end
return name=="freeze" and (actor.state==nil or actor.state=="idle") and 0 or dt
end

-- True once it is over.
local function advance(f,context,step)
local R=V.ReleasePresentation
f.age=f.age+step
local ctx,records=context,nil
if f.record then ctx,records=R.pairContext(f.session,f.record,f) else f.context=context end
local ok=ctx and R.inWorld(f,ctx,records,function(c)
V.WazaSequenceRuntime:update(c,step)
V.CurrentSpriteModels:updateReleaseFx(c,step)
R.tint(f)
end)
return not ok or f.instance.done
end
function S.update(context,dt)
local TP=V.TrainerPerformance
local step=TP and TP.presentationDt and TP.presentationDt(context,dt) or (tonumber(dt) or 0)
S.clock=S.clock+step
for i=#S.live,1,-1 do
local f=S.live[i]
if advance(f,context,step) or f.age>=(LIMIT[f.name] or 6) then
table.remove(S.live,i);S.last={name=f.name,age=f.age,done=f.instance and f.instance.done==true};drop(f)
end
end
for actor,row in pairs(S.lasting) do
if S.clock-(row.seen or 0)>.3 then forget(actor)
elseif row.effect and advance(row.effect,context,step) then drop(row.effect);row.effect=nil end
end
end

function S.draw(context)
local R=V.ReleasePresentation
local any=false
local list={}
for _,f in ipairs(S.live) do list[#list+1]=f end
for _,row in pairs(S.lasting) do if row.effect then list[#list+1]=row.effect end end
for _,f in ipairs(list) do
local ctx,records=context,nil
if f.record then
ctx,records=R.pairContext(f.session,f.record,f)
if ctx then ctx.services=context and context.services or ctx.services end
end
if ctx then
local ok,drew=R.inWorld(f,ctx,records,function(c)
local a=V.WazaHandlers.drawWorld(c)==true
return V.CurrentSpriteModels:drawReleaseFx(c)==true or a
end)
any=ok and drew==true or any
end
end
return any
end

function S.busy() return S.live[1]~=nil end
-- The battle's next line waits for what can be seen; the tail of a sound may run on under it.
local SEEN={particle=true,model=true,type4=true}
function S.holding(f)
if not (f and f.instance) then return false end
local now=love.timer.getTime();f.heldSince=f.heldSince or now
if f.age>2.7 or now-f.heldSince>8 then return false end
if f.age<.9 then return true end
for _,e in ipairs(f.instance.entries or {}) do
if e.entry and SEEN[e.entry.kind] and not e.closed then return true end
end
return false
end
-- Generation 3 numbers its stat animations: stat by stat in fours of up, down, sharply up, sharply down.
local STATS={"attack","defense","speed","spatk","spdef","accuracy","evasion"}
function S.statArg(arg)
arg=tonumber(arg) or 0
if arg==55 or arg==56 then return "gray_up" elseif arg==57 or arg==58 then return "gray_down" end
for base,change in pairs({[15]=1,[22]=-1,[39]=2,[46]=-2}) do
if arg>=base and arg<base+7 then return S.statName(STATS[arg-base+1],change) end
end
end
function S.finish()
for actor in pairs(S.lasting) do forget(actor) end
for i=#S.live,1,-1 do drop(S.live[i],"battle-over");S.live[i]=nil end
end

return S
