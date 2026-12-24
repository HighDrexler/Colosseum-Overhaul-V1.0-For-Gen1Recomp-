local V=...
local S=V.BattleSides
local MoveFX=V.MoveFXExtractor
local WazaSequence=V.WazaSequenceRuntime

local D={}

local state={
battle=nil,time=0,serial=0,moves={player=nil,enemy=nil},faint={},lastEvent=nil,
prefetch={requested=0,ready=0,queued=0,completed=0,failed=0},
seen=setmetatable({},{__mode="k"}),
}

local function battleOf(ctx)
if type(ctx)~="table" then return nil end
return ctx.battle or (ctx.kind and ctx) or nil
end

local function sideFrom(ctx,payload,fields)
if S and type(S.payload)=="function" then return S.payload(ctx,payload,fields) end
return nil
end

local function other(side)
if S and type(S.other)=="function" then return S.other(side) end
return side=="player" and "enemy" or (side=="enemy" and "player" or nil)
end

local function reset(battle)
state.battle=battle
state.time=0
state.serial=0
state.moves={player=nil,enemy=nil}
state.faint={}
state.lastEvent=nil
state.prefetch={requested=0,ready=0,queued=0,completed=0,failed=0}
state.seen=setmetatable({},{__mode="k"})
end

local function ensure(ctx)
local b=battleOf(ctx)
if b~=state.battle then reset(b) end
return b
end

local function phaseFor(seq)
if not seq then return nil end
local age=math.max(0,state.time-(seq.startedAt or state.time))
local d=math.max(.05,tonumber(seq.attackDuration) or .9)
if seq.impactAt and state.time>=seq.impactAt then
local ia=state.time-seq.impactAt
if ia<math.max(.18,d*.14) then return "impact" end
if age<d then return "recovery" end
end
if age<d*.16 then return "anticipation" end
if age<d*.72 then return "action" end
if age<d then return "recovery" end
return "done"
end

local function fxCueTime(seq)
if not seq then return nil end
local d=math.max(.05,tonumber(seq.attackDuration) or .9)
local style=tostring(seq.fxStyle or "impact")
if style=="impact" then return seq.impactAt end
if style=="projectile" then return (seq.startedAt or state.time)+d*.22 end
if style=="contact" then return (seq.startedAt or state.time)+d*.10 end
if style=="target" then return (seq.startedAt or state.time)+d*.40 end
if style=="wave" then return (seq.startedAt or state.time)+d*.20 end
if style=="aura" or style=="self" then return (seq.startedAt or state.time)+d*.14 end
return (seq.startedAt or state.time)+d*.26
end

function D:begin(ctx)
local b=battleOf(ctx)
reset(b)
if WazaSequence and type(WazaSequence.finish)=="function" then pcall(WazaSequence.finish,WazaSequence,ctx,"battle-begin-reset") end
if MoveFX and type(MoveFX.prefetchBattle)=="function" and b then
local ok,result=pcall(MoveFX.prefetchBattle,b)
if ok and type(result)=="table" then
state.prefetch.requested=tonumber(result.requested) or 0
state.prefetch.ready=tonumber(result.ready) or 0
state.prefetch.queued=tonumber(result.queued) or 0
state.prefetch.failed=tonumber(result.failed) or 0

if state.prefetch.queued>0 and type(MoveFX.pumpPrefetch)=="function"
and not (MoveFX.runtime and MoveFX.runtime.WorkBudget) then
local okPump,pumped=pcall(MoveFX.pumpPrefetch,math.min(b and b.__cbeGeneration==3 and 16 or 8,state.prefetch.queued))
if okPump and type(pumped)=="table" then
state.prefetch.completed=tonumber(pumped.ready) or 0
state.prefetch.ready=state.prefetch.ready+state.prefetch.completed
state.prefetch.failed=state.prefetch.failed+(tonumber(pumped.failed) or 0)
end
end
end
end
return true
end

function D:update(ctx,dt)
ensure(ctx)
local step=math.max(0,tonumber(dt) or 0)
state.time=state.time+step
if not (V.DoublesRuntime and V.DoublesRuntime.combat(ctx and ctx.battle)) and WazaSequence and type(WazaSequence.update)=="function" then
pcall(WazaSequence.update,WazaSequence,ctx,step)
end
for _,side in ipairs({"player","enemy"}) do
local seq=state.moves[side]
if seq then
seq.phase=phaseFor(seq)
if seq.onLanding and self:landed(ctx,side) then
local call=seq.onLanding;seq.onLanding=nil;pcall(call)
end
local d=math.max(.05,tonumber(seq.attackDuration) or .9)
-- An original animation runs on its own clock, so its move stays open until the hit has been shown.
local tail=seq.impactAt and .42 or (type(seq.fxSpec)=="table" and 12 or .18)
if state.time-(seq.startedAt or state.time)>d+tail and (not seq.fxSpec or seq.fxStarted or tail==12) then
state.moves[side]=nil
end
end
end
end

function D:event(ctx,name,payload)
ensure(ctx)
payload=type(payload)=="table" and payload or {}
if type(payload)=="table" then
local prev=state.seen[payload]
if prev==name then return end
state.seen[payload]=name
end
local b=battleOf(ctx)
if S and S.awaitsPresentation(b,name) then return end
local semantic=name
if name=="battle.presentation_damage" then semantic="battle.damage_dealt"
elseif name=="battle.presentation_faint" then semantic="battle.fainted" end
state.lastEvent=name

if semantic=="battle.move_used" or name=="battle.presentation_move" then
local side=sideFrom(ctx,payload,{"user","attacker","source","battler","side"})
if not side and S and type(S.value)=="function" then side=S.value(payload.side) end
if side then
state.serial=state.serial+1
state.moves[side]={serial=state.serial,side=side,target=other(side),startedAt=state.time,
attackDuration=.9,phase="anticipation",moveId=payload.moveId,
sourceEvent=name,fxStarted=false,impactAt=nil,damage=nil}
end
elseif semantic=="battle.damage_dealt" then
local target=sideFrom(ctx,payload,{"target","defender","targetSide","defenderSide","battler"})
if not target then
local attacker=sideFrom(ctx,payload,{"user","attacker","source","side"})
target=other(attacker)
end
local attacker=other(target)
local seq=attacker and state.moves[attacker]
if seq then
seq.target=target or seq.target
seq.impactAt=state.time
seq.damage=tonumber(payload.damage or payload.amount or payload.hpDamage)
seq.phase="impact"
if seq.fxStyle=="impact" then seq.fxAt=state.time end
end
elseif semantic=="battle.fainted" then
local target=sideFrom(ctx,payload,{"battler","target","side","faintedSide","targetSide"})
local attacker=other(target)
local seq=attacker and state.moves[attacker]
if seq then seq.faintedSide=target;seq.faintAt=state.time end
elseif name=="battle.battler_switched" then
local side=sideFrom(ctx,payload,{"side","battler","target","switchedSide","replacement"})
if side then state.moves[side]=nil end
if MoveFX and type(MoveFX.prefetchBattler)=="function" and b and side then
local battler=b[side]
if battler then
local ok,r=pcall(MoveFX.prefetchBattler,b,battler)
if ok and type(r)=="table" then
local queued=tonumber(r.queued) or 0
state.prefetch.requested=state.prefetch.requested+(tonumber(r.requested) or 0)
state.prefetch.ready=state.prefetch.ready+(tonumber(r.ready) or 0)
state.prefetch.queued=state.prefetch.queued+queued
state.prefetch.failed=state.prefetch.failed+(tonumber(r.failed) or 0)

if queued>0 and type(MoveFX.pumpPrefetch)=="function"
and not (MoveFX.runtime and MoveFX.runtime.WorkBudget) then
local okPump,pumped=pcall(MoveFX.pumpPrefetch,math.min(4,queued))
if okPump and type(pumped)=="table" then
local ready=tonumber(pumped.ready) or 0
state.prefetch.completed=state.prefetch.completed+ready
state.prefetch.ready=state.prefetch.ready+ready
state.prefetch.failed=state.prefetch.failed+(tonumber(pumped.failed) or 0)
end
end
end
end
end
elseif name=="battle.ended" then
state.moves={player=nil,enemy=nil}
end
end

function D:bindAttack(ctx,side,moveId,move,duration,fxSpec,wazaTimingPoints,presentationFrames,animationSlot,animationName)
ensure(ctx)
if not side then return nil end
local seq=state.moves[side]
if not seq then
state.serial=state.serial+1
seq={serial=state.serial,side=side,target=other(side),startedAt=state.time,phase="anticipation",fxStarted=false}
state.moves[side]=seq
end
seq.moveId=moveId or seq.moveId
seq.move=move or seq.move
seq.attackDuration=math.max(.05,tonumber(duration) or tonumber(seq.attackDuration) or .9)
seq.wazaTimingPoints=type(wazaTimingPoints)=="table" and wazaTimingPoints or seq.wazaTimingPoints
seq.presentationFrames=tonumber(presentationFrames) or math.floor(seq.attackDuration*60+.5)
seq.animationSlot=animationSlot or seq.animationSlot
seq.animationName=animationName or seq.animationName
if type(fxSpec)=="table" then
seq.fxSpec=fxSpec
seq.fxStyle=fxSpec.style or "impact"
seq.fxDuration=tonumber(fxSpec.duration)
if WazaSequence and type(WazaSequence.hasTimeline)=="function" and type(WazaSequence.start)=="function" then
local okHas,has=pcall(WazaSequence.hasTimeline,WazaSequence,fxSpec,"attack")
if okHas and has and not seq.wazaAttackSerial then

local okStart,inst=pcall(WazaSequence.start,WazaSequence,ctx,side,fxSpec,{
role="attack",target=seq.target,moveId=seq.moveId,move=seq.move,startedAt=seq.startedAt,
globalTimingPoints=seq.wazaTimingPoints,presentationFrames=seq.presentationFrames,
animationSlot=seq.animationSlot,animationName=seq.animationName,presentationSerial=seq.serial})
if okStart and type(inst)=="table" then seq.wazaAttackSerial=inst.serial end
end
end
end
seq.fxAt=fxCueTime(seq)
seq.phase=phaseFor(seq)
seq.boundAt=state.time
seq.impactTime=D.impactTime(seq.wazaTimingPoints,seq.attackDuration)
seq.awaitTransit=seq.wazaAttackSerial and D.sourceTransit(seq.fxSpec,tonumber(seq.fxSpec.moveId)) or false
return seq
end
-- When an attack lands: the hit frame of the attacker's own animation, or the arrival of what it threw.
function D.impactTime(points,body)
points=type(points)=="table" and points or {}
body=math.max(.05,tonumber(body) or .95)
local frame=tonumber(points[2])
if not frame or frame<=0 then frame=tonumber(points[1]) end
local fallback=not frame or frame<=0 or frame/60>body
if fallback then frame=body*60*.58 end
return math.max(.08,frame/60),fallback
end
function D.sourceTransit(spec,moveId)
local C=V.CurrentSpriteModels
if not (type(spec)=="table" and C and C.particleTransitSpan) then return false end
for _,phase in ipairs(spec.wazaPhases or {}) do
local name=tostring(phase.name or ""):lower()
if not name:match("^damage") and name~="status" then
for _,entry in ipairs(phase.entries or {}) do
if entry.kind=="particle" and C:particleTransitSpan(moveId,"attack",entry)~=100 then return true end
end
end
end
return false
end
function D.arrived(particles,moveId,serial)
local C=V.CurrentSpriteModels
if not (C and C.particleTransitSpan) then return false end
for _,fx in ipairs(particles or {}) do
if not fx.modelLinked and (serial==nil or fx.wazaSerial==serial) then
local span=C:particleTransitSpan(moveId,"attack",fx.wazaEntry)
if span~=100 then
for _,p in ipairs(fx.vm and fx.vm.particles or {}) do
local progress=C.particleTransitProgress and C:particleTransitProgress(fx,p)
local there=(progress~=nil and progress>=.90) or (progress==nil and p.position and (tonumber(p.position[3]) or 0)>=span*.90)
if p.alive~=false and there then return true end
end
end
end
end
return false
end
local function sequence(serial)
for _,inst in ipairs(serial and WazaSequence and WazaSequence.active or {}) do
if inst.serial==serial and not inst.done then return inst end
end
end
function D:landed(ctx,side)
ensure(ctx)
local seq=side and state.moves[side]
if not seq or seq.impactAt then return true end
if not seq.boundAt then return state.time-(seq.startedAt or state.time)>1.5 end
if not seq.wazaAttackSerial then return true end
if state.time-seq.boundAt<(seq.impactTime or .5) then return false end
if not seq.awaitTransit or not sequence(seq.wazaAttackSerial) then return true end
local C=V.CurrentSpriteModels
return D.arrived(C and C.moveFxActive,tonumber(seq.fxSpec and seq.fxSpec.moveId),seq.wazaAttackSerial)
end
-- What a move does to its target is seen when it gets there, also when it does no harm.
function D:whenLanded(ctx,side,call)
ensure(ctx)
local seq=side and state.moves[side]
if not seq or self:landed(ctx,side) then return false end
seq.onLanding=call
return true
end
-- Something of the move can still be seen; the echo of its sound holds nobody up.
function D:playing(ctx)
ensure(ctx)
for _,seq in pairs(state.moves) do if seq.onLanding then return true end end
for _,inst in ipairs(WazaSequence and WazaSequence.active or {}) do
if not inst.done then
if inst.frame<(inst.sourceEndFrame or 0) then return true end
for _,row in ipairs(inst.entries) do
if row.entry.kind~="sound" and (not row.started or (row.hasUpdate and not row.finished)) then return true end
end
end
end
local C=V.CurrentSpriteModels
for _,fx in ipairs(C and C.moveFxActive or {}) do
if fx.wazaSerial and fx.vm and not fx.vm.done then return true end
end
return false
end

function D:bindDamage(ctx,attacker,target,fxSpec,moveId,move,wazaTimingPoints,presentationFrames)
ensure(ctx)
if not (attacker and target and type(fxSpec)=="table") then return nil,"damage binding incomplete" end
if not (WazaSequence and type(WazaSequence.hasTimeline)=="function" and type(WazaSequence.start)=="function") then
return nil,"WazaSequence unavailable"
end
local okHas,has=pcall(WazaSequence.hasTimeline,WazaSequence,fxSpec,"damage")
if not okHas or not has then return nil,"no damage Waza timeline" end

local seq=state.moves[attacker]
local okStart,inst,why=pcall(WazaSequence.start,WazaSequence,ctx,attacker,fxSpec,{
role="damage",target=target,moveId=moveId,move=move,globalTimingPoints=wazaTimingPoints,
presentationFrames=tonumber(presentationFrames) or 0,
presentationSerial=seq and seq.serial or nil,parentAttackSerial=seq and seq.wazaAttackSerial or nil})
if not okStart or type(inst)~="table" then return nil,tostring(okStart and why or inst) end
if seq then seq.wazaDamageSerial=inst.serial end
return inst
end

function D:bindFaint(ctx,side,duration)
ensure(ctx)
state.faint=state.faint or {}
state.faint[side]={startedAt=state.time,duration=math.max(.05,tonumber(duration) or 1.0)}
end

function D:consumeFxCue(ctx,side)
ensure(ctx)
local seq=side and state.moves[side]
if not (seq and seq.fxSpec) or seq.fxStarted then return nil end
local at=seq.fxAt or fxCueTime(seq)
if not at or state.time<at then return nil end
seq.fxStarted=true
return {serial=seq.serial,side=side,target=seq.target,moveId=seq.moveId,move=seq.move,spec=seq.fxSpec,
phase=seq.phase,attackDuration=seq.attackDuration,impactAt=seq.impactAt}
end

function D:move(ctx,side)
ensure(ctx)
local seq=state.moves[side]
if not seq then return nil end
seq.phase=phaseFor(seq)
return seq
end

function D:attackDuration(ctx,side)
local seq=self:move(ctx,side)
return seq and seq.attackDuration or nil
end

function D:faintDuration(ctx,side)
ensure(ctx)
local f=state.faint and state.faint[side]
return f and f.duration or nil
end

function D:finish(ctx,reason)
if WazaSequence and type(WazaSequence.finish)=="function" then pcall(WazaSequence.finish,WazaSequence,ctx,reason or "battle-finish") end
reset(nil)
end

function D:status()
local function brief(seq)
if not seq then return nil end
return {serial=seq.serial,moveId=seq.moveId,phase=phaseFor(seq),duration=seq.attackDuration,
fxStyle=seq.fxStyle,fxStarted=seq.fxStarted,wazaAttackSerial=seq.wazaAttackSerial,wazaDamageSerial=seq.wazaDamageSerial,impactAt=seq.impactAt and (seq.impactAt-state.time) or nil}
end
return {version=2,clock="game-time",time=state.time,lastEvent=state.lastEvent,
player=brief(state.moves.player),enemy=brief(state.moves.enemy),prefetch=state.prefetch}
end

return D
