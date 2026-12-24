local V=...

local req=V.engineRequire or require

-- Generation 3 send-outs. The game's own sequence stays in charge; it waits at the moment its ball
-- would open until the ball thrown in the arena has, and carries on from there.

local G={}

-- Which side throws, and the last frame of the game's own animation before the Pokemon shows.
local SEND={opponent_sendout={"enemy",15},player_throw={"player",56},sendout_player={"player",24},sendout_enemy={"enemy",15}}

local SLOT={[0]="player-left",[1]="enemy-left",[2]="player-right",[3]="enemy-right"}

local PATIENCE=4

local function session()

local s=V.Gen3Presentation and V.Gen3Presentation.session

return s and s.context and s.context.battle and s or nil

end

local function staged(s)

local st=s and s.context.battle._model

if not (s and V.SingleSendout) or (st and (st.pokedude or st.oldManTutorial)) then return false end

local B=V.BattleSettings

return not B or (B.pokemonModelsEnabled(s.context.game) and B.prefs(s.context.game).arenasEnabled~=false)

end

local function idOf(key)

if type(key)=="number" then return SLOT[key] and key end

return key=="player" and 0 or (key=="enemy" and 1 or nil)

end

local function open(step,seq)

local d,ids=step.data or {},{}

local one=d.id

if one==nil then one=d.battler end

if one==nil then one=d.side or SEND[step.kind][1] end

for _,key in ipairs(d.ids or {one}) do

local id=idOf(key)

if id then ids[#ids+1]=id end

end

G.show={step=step,seq=seq,ids=ids,n=1,wait=0}

return G.show

end

-- Called back: the game shrinks its picture in a moment; the ball takes its own time.
local function recall(s,step)
local d=step.data or {}
local id=idOf(d.id~=nil and d.id or d.side or "player")
local r=id and V.Gen3Presentation.records[id]
local R=V.ReleasePresentation
if not (r and r.actor and r.visible and r.modelsRequired and not r.faintReturn and not r.pendingFaint and R) then return nil end
if not R.beginFaint(s,r,true) then return nil end
G.back={id=id,r=r}
return G.back
end
local function away(back)
local f=back.r.faintReturn
return not f or V.ReleasePresentation.faintComplete(f)
end
-- The throw starts with the line that announces it.
local function due(seq)

local steps,i=seq._steps,seq._i or 1

local step=steps and steps[i]

if not step then return nil end

if SEND[step.kind] then return step end

local following=steps[i+1]

if seq._waitingMsg and following and SEND[following.kind] then return following end

end

local function holding(show)

if show.n<=#show.ids then return true end

for _,id in ipairs(show.ids) do if V.SingleSendout.holding(id) then return true end end

return false

end

local function throw(s,ctx,id)

local records=V.Gen3Presentation.records

local r=records[id]

if not (r and r.mon and r.battler and r.battler.mon==r.mon) then return nil end

local x,z,dx,dz=V.Gen3Presentation.anchor(ctx,id)

if not x or not r.modelsRequired then return false end

local k=tonumber(ctx.arena and ctx.arena.figureScale) or tonumber((ctx.services or {}).figureScale) or .38

local side=id%2==0 and "player" or "enemy"

local who=side=="player" and V.PlayerTrainer or V.Trainer

if side=="enemy" and who and who.forBattler then who=who:forBattler(id) end

local function live() local now=records[id];return now and now.mon==r.mon and now or nil end

return V.SingleSendout.begin(ctx,side,r.mon,{key=id,slot=SLOT[id],trainer=who,anchor={x*k,z*k,dx*k,dz*k},

actor=function() local now=live();return now and now.actor or nil end,

waiting=function() local now=live();return now~=nil and now.modelsRequired and not now.actor end,

-- Until the game itself shows the Pokemon at full size, ours is the only word on whether it is out.
pinned=function()
local now=live();local p=now and now.presentation
return p~=nil and not (p.visible and (tonumber(p.scale) or 1)>=1) and not (now.pendingFaint or now.faintedVisual)
end})

end

function G.update(ctx,dt)

local s,stage=session(),V.SingleSendout

if not (s and stage) then return end

if staged(s) then

for _,name in ipairs({"intro_seq","switch_seq"}) do

local seq=req("src.core.game3.battle."..name)

local step=due(seq)

if step and not (G.show and G.show.step==step) then open(step,seq) end

end

end

local show=G.show

if show then

local id=show.ids[show.n]

if id then

show.wait=show.wait+(tonumber(dt) or 0)

if show.thrown then

local status=show.trainer and show.trainer.sendoutStatus and show.trainer:sendoutStatus()

if stage.shown(id) and not (status and status.active) then show.n=show.n+1;show.thrown=nil;show.wait=0 end

else

local ok=throw(s,ctx,id)

if ok then

show.thrown=true

show.trainer=id%2==0 and V.PlayerTrainer or (V.Trainer.forBattler and V.Trainer:forBattler(id) or V.Trainer)

elseif ok==false or show.wait>PATIENCE then show.n=show.n+1;show.wait=0 end

end

elseif not show.seq._steps then G.show=nil end

end

local back=G.back
if back then
local R,r,MP=V.ReleasePresentation,back.r,V.DoublesMovePresentation
local gone=V.Gen3Presentation.records[back.id]~=r or not r.faintReturn or (away(back) and not (r.presentation and r.presentation.visible))
if gone or not R.updateFaint(s,r,MP and MP.presentationDt and MP.presentationDt(s,dt) or dt) then
if r.faintReturn then R.finishFaint(r.faintReturn,r.faintReturn.context,{player=r},"recalled");r.faintReturn=nil end
G.back=nil
end
end
stage.update(ctx,dt)
local C=V.CurrentSpriteModels

if C.moveFxActive and C.moveFxActive[1] and C.updateReleaseFx then

local MP=V.DoublesMovePresentation

C:updateReleaseFx(ctx,MP and MP.presentationDt and MP.presentationDt(s,dt) or dt)

end

end

-- nil when the game's own idea of the Pokemon stands.
function G.scale(id)
if G.back and G.back.id==id then return 1 end
return V.SingleSendout and V.SingleSendout.scale(id) or nil end

function G.draw(ctx)

local C=V.CurrentSpriteModels

if V.SingleSendout then V.SingleSendout.draw(ctx) end

if C.moveFxActive and C.moveFxActive[1] and C.drawReleaseFx then C:drawReleaseFx(ctx) end

end

function G.finish()

G.show=nil;G.back=nil
if V.SingleSendout then V.SingleSendout.finish() end

end

local function hushed(when,fn,...)
local Audio,SE=req("src.core.game3.audio"),req("src.core.game3.se_ids")
local play=Audio.playSe
if type(play)~="function" then return fn(...) end
Audio.playSe=function(id,...) if id~=SE.SE_BALL_OPEN or not when() then return play(id,...) end end
local ok,result=pcall(fn,...)
Audio.playSe=play
if not ok then error(result,0) end
return result
end
-- The disc's ball sound has already been heard by the time the game reaches its own.
local function quiet(show,fn,...)
if not fn then return end
return hushed(function()
for _,id in ipairs(show.ids) do if V.SingleSendout.sounding(id) then return true end end
end,fn,...)
end
local function launch(frames,onStep,onComplete,hold,waiting,run)
local Anim,Task=req("src.core.game3.battle.anim"),req("src.core.game3.task")
local s,frame,t=session(),0,nil
Anim._introTweening=(Anim._introTweening or 0)+1
t=Task.spawn(function(task)
if frame<hold or session()~=s or not waiting() then
frame=math.min(frames,frame+1);task.frames=frame
if onStep then run(onStep,frame/frames,task) end
end
return frame>=frames
end,{onDone=function()
Anim._stageTasks[t.id]=nil
Anim._introTweening=math.max(0,(Anim._introTweening or 1)-1)
if onComplete then run(onComplete) end
end})
Anim._stageTasks[t.id]=true
return t
end

function G.install()

if G.installed then return end

local Anim=req("src.core.game3.battle.anim")
for _,name in ipairs({"intro_seq","switch_seq"}) do

local seq=req("src.core.game3.battle."..name)

local update=seq.update

seq.update=function(...)

local previous=G.current;G.current=seq

local function withdrawing()
local step=seq._steps and seq._steps[seq._i or 1]
return step~=nil and step.kind=="withdraw" and staged(session())
end
local ok,result=pcall(hushed,withdrawing,update,...)
G.current=previous

if not ok then error(result,0) end

return result

end

end

local tween=Anim.tweenStage

Anim.tweenStage=function(frames,onStep,onComplete)

local seq,s=G.current,session()

local step=seq and seq._steps and seq._steps[seq._i or 1]

local send=step and SEND[step.kind]
if step and step.kind=="withdraw" and not Anim._headless and staged(s) then
local back=recall(s,step)
if back then return launch(frames,onStep,onComplete,0,function() return G.back==back and not away(back) end,function(fn,...) return fn(...) end) end
end
if Anim._headless or not send or not staged(s) then return tween(frames,onStep,onComplete) end

local show=G.show and G.show.step==step and G.show or open(step,seq)

if show.tweened then return tween(frames,onStep,onComplete) end

show.tweened=true
return launch(frames,onStep,onComplete,send[2],function() return holding(show) end,function(fn,...) return quiet(show,fn,...) end)

end

G.installed=true

end

return G
