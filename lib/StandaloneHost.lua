local V=...
local Arena=V.Arena
local Camera=V.Camera
local CurrentSprites=V.CurrentSpriteModels
local Catalog=V.ArenaCatalog
local Compat=V.GenerationCompat
local BattleDirector=V.BattleDirector
local MoveFXOwnership=V.MoveFXOwnership
local BattleSides=V.BattleSides
local PlayerTrainer=V.PlayerTrainer
local Trainer=V.Trainer
local H={session=nil,installed=false,drawWrapper=nil,wideWrapper=nil,picsWrapper=nil,queueWrapper=nil,updateQueueWrapper=nil,textWrapper=nil,bottomWrapper=nil,statusWrapper=nil,panelWrapper=nil,
drawEpoch=0,wideEpoch=0,picsEpoch=0,queueEpoch=0,updateQueueEpoch=0,textEpoch=0,bottomEpoch=0,statusEpoch=0,panelEpoch=0,
lastError=nil,lastUpdateError=nil,frames=0,externalFrames=0,presentationMoveEvents=0,presentationDamageEvents=0,presentationFaintEvents=0,
captureQueueHolds=0,captureRowsStripped=0,captureUiSuppressed=0}

local function log(level,fmt,...)
local m=V.mod
local l=m and m.log
if l and type(l[level])=="function" then pcall(l[level],l,fmt,...) end
end

local function enabled(game)
if Catalog and type(Catalog.enabled)=="function" then
local ok,v=pcall(Catalog.enabled,game)
if ok then return v~=false end
end
return true
end

local function cameraWanted(s)
local settings=V.BattleSettings
local game=s and s.context and s.context.game or (s and s.battle and s.battle.game)
if settings and type(settings.cameraEnabled)=="function" then
local ok,v=pcall(settings.cameraEnabled,game)
if ok then return v~=false end
end
return true
end

local function syncCameraOwnership(s)
if not (s and Camera) then return false end
local want=cameraWanted(s)
if want and not s.cameraActive then
pcall(Camera.begin,Camera,s.context)
s.cameraActive=true
elseif not want and s.cameraActive then
pcall(Camera.finish,Camera,s.context,"camera.disabled")
s.cameraActive=false
end
return s.cameraActive==true
end

local function contextFor(battle)
battle=Compat and Compat.prepare(battle) or battle
return {
apiVersion=1,
battle=battle,
game=battle and battle.game,
encounter={
kind=battle and battle.kind,
trainerId=battle and (battle.oppClass or (battle.trainer and battle.trainer.id)),
mapId=battle and battle.currentMapId and battle:currentMapId() or nil,
partyIndex=battle and battle.partyIndex,
},
sides={
player={battler=battle and battle.player},
enemy={battler=battle and battle.enemy},
},
phase="intro",progress=0,groundY=0,services={cbeStandalone=true},
}
end

local function cameraPose(s)
local ctx=s.context
local free=V.FreeLookCamera
if s.battle and s.battle.__mtbHub==true then
local mid=(ctx.arena and ctx.arena.mid) or {0,0}
local pose={eye={mid[1],8.2,mid[2]-30.0},focus={mid[1],4.4,mid[2]},fov=math.rad(31.5),curve=0}
return free and free.pose(ctx,pose) or pose
end
local moving=syncCameraOwnership(s)
local intro=V.BossIntro and V.BossIntro.active(ctx.battle)
if intro and moving then
if free then free.reset() end
return Camera:opening(ctx,intro.elapsed/math.max(.1,intro.duration))
end
local pose=moving and Camera:pose(ctx) or Camera:still(ctx)
return free and free.pose(ctx,pose) or pose
end
local function project(vp,w,h,x,y,z)
local cx=vp[1]*x+vp[2]*y+vp[3]*z+vp[4]
local cy=vp[5]*x+vp[6]*y+vp[7]*z+vp[8]
local cw=vp[13]*x+vp[14]*y+vp[15]*z+vp[16]
if not cw or cw<=1e-6 then return nil end
return (cx/cw*.5+.5)*w,(cy/cw*.5+.5)*h
end

local function syncBattlers(s)
local battle=s and s.battle
if Compat then battle=Compat.sync(battle);if s then s.battle=battle;s.context.battle=battle;s.context.game=battle and battle.game or s.context.game end end
local sides=s and s.context and s.context.sides
if not (battle and sides) then return end
sides.player=sides.player or {}
sides.enemy=sides.enemy or {}
sides.player.battler=battle.player
sides.enemy.battler=battle.enemy
end

local function beginProviders(s)
local arena=Arena and Arena:arena(s.context)
if not arena then return false,"arena definition unavailable" end
s.context.arena=arena
local ok,accepted=pcall(Arena.begin,Arena,s.context,arena)
if not ok then return false,accepted end
if accepted==false or accepted==V.FALLBACK then
local okStatus,status=pcall(Arena.status,Arena)
return false,okStatus and status and status.error or "arena declined"
end
s.cameraActive=false
syncCameraOwnership(s)
if CurrentSprites then pcall(CurrentSprites.begin,CurrentSprites,s.context) end
return true
end

local function queueSync(s,on)
if not s.battle then return end
s.battle.__cbePresentationQueueSync=on
s.battle.__cbeQueuedMoves=on and s.context.services.gen1CameraQueueSync==true
and s.battle.__cbeGeneration~=2 and s.battle.__cbeGeneration~=3 or nil
end
function H.begin(battle)
H.finish("replaced")
battle=Compat and Compat.prepare(battle) or battle
if not battle or not enabled(battle.game) then return false end
local s={battle=battle,context=contextFor(battle),presented=false,started=false,
pendingSemantics={move={player={},enemy={}},damage={player={},enemy={}},faint={player={},enemy={}}}}
s.context.services.gen1CameraQueueSync=H.gen1CameraQueueInstalled==true
H.session=s
local ok,why=beginProviders(s)
if not ok then
queueSync(s,nil)

s.started=false
s.ownershipOnly=false
s.failOpen=true
s.retryBegin=true
s.beginError=tostring(why)
H.lastError=tostring(why)
local m=V.mod
if m and m.cache and type(m.cache.write)=="function" then
pcall(m.cache.write,m.cache,"build/android_battle_render_error.txt",("stage=Arena.begin\nerror=%s\ngeneration=%s\n"):format(tostring(why),tostring(battle and battle.__cbeGeneration or "?")))
end
local level=(why=="arena definition unavailable" or why=="arena declined") and "warn" or "error"
log(level,"standalone arena begin failed; retaining safe retry host: %s",tostring(why))
return false
end
s.started=true
queueSync(s,true)
H.lastError=nil;H.lastUpdateError=nil
log("info","standalone arena host began: arena=%s actor=current-sprites",tostring(s.context.arena and s.context.arena.id))
return true
end

local releaseGen1PresentationFaints

function H.updateCamera(dt)
local s=H.session
if not (s and s.started and tonumber(dt)) then return end
if syncCameraOwnership(s) then
s.context.services=s.context.services or {}
s.context.services.cameraFrameClock=true
pcall(Camera.update,Camera,s.context,math.max(0,math.min(.05,dt)))
end
end

function H.update(dt)
local s=H.session
if not (s and s.started) then return end
dt=tonumber(dt) or 0
s.context.progress=(s.context.progress or 0)+dt
syncBattlers(s)

if releaseGen1PresentationFaints then releaseGen1PresentationFaints(s) end
local out=s.gen2Sendout
if out and not out.early and not (V.SingleSendout and V.SingleSendout.holding(out.side)) then
s.gen2Sendout=nil
-- The same way out the game takes when its own send-out animation ends: shiny sparkle, cry, HUD.
out.view.afterSendOut=out.after
pcall(out.view.endSendOutAnim,out.view)
s.gen2Settle=out.side
end
local frame=V.FrameWork
if not (s.context.services and s.context.services.presentationFrameClock)
and not (frame and frame.active and frame.active(s.context.game)) then
s.context.services.cameraFrameClock=nil
if syncCameraOwnership(s) then pcall(Camera.update,Camera,s.context,dt) end
end
if Arena then
local ok,err=pcall(Arena.update,Arena,s.context,dt,s.context.arena)
if ok then
H.lastUpdateError=nil
else
local msg=tostring(err)
if H.lastUpdateError~=msg then
H.lastUpdateError=msg
H.lastError=msg
log("error","standalone arena update failed: %s",msg)
end
end
end
if V.SingleSendout then V.SingleSendout.update(s.context,dt) end
if V.StatusEffects then V.StatusEffects.update(s.context,dt) end
if CurrentSprites then pcall(CurrentSprites.update,CurrentSprites,s.context,dt) end
end

local function semanticSide(s,name,payload)
if not (s and BattleSides and type(BattleSides.payload)=="function") then return nil end
if name=="battle.move_used" then
return BattleSides.payload(s.context,payload,{"user","attacker","source","battler","side"})
elseif name=="battle.damage_dealt" then
local target=BattleSides.payload(s.context,payload,{"target","defender","targetSide","defenderSide","battler"})
if target then return target end
local actor=BattleSides.payload(s.context,payload,{"user","attacker","source","side"})
return actor and BattleSides.other(actor) or nil
elseif name=="battle.fainted" then
return BattleSides.payload(s.context,payload,{"battler","target","side","faintedSide","targetSide"})
end
end

local function stashSemantic(s,name,payload)
local kind=name=="battle.move_used" and "move"
or (name=="battle.damage_dealt" and "damage")
or (name=="battle.fainted" and "faint") or nil
if not kind then return false end
local side=semanticSide(s,name,payload)
local buckets=s.pendingSemantics and s.pendingSemantics[kind]
local bucket=buckets and side and buckets[side]
if bucket then bucket[#bucket+1]=payload;return true end
return false
end

local function takeSemantic(s,kind,side)
local buckets=s and s.pendingSemantics and s.pendingSemantics[kind]
local bucket=buckets and side and buckets[side]
if type(bucket)=="table" and #bucket>0 then return table.remove(bucket,1) end
end

local function visiblePayload(s,battle,kind,side,event)
local source=takeSemantic(s,kind,side)
local out={}
if type(source)=="table" then for k,v in pairs(source) do out[k]=v end end
if type(event)=="table" then
for k,v in pairs(event) do

if not (kind=="move" and k=="move" and type(out.move)=="table") then out[k]=v end
end
end
out.battle=battle
out.side=side or out.side
if kind=="move" then out.moveId=(event and event.move) or out.moveId end
out.presentationBoundary=true
return out
end

releaseGen1PresentationFaints=function(s)
local battle=s and s.battle
if not battle then return end
local gen2=Compat and Compat.isGen2Battle and Compat.isGen2Battle(battle)
if gen2 or battle.__cbePresentationQueueSync~=true then return end
for _,side in ipairs({"player","enemy"}) do
local bucket=s.pendingSemantics and s.pendingSemantics.faint and s.pendingSemantics.faint[side]
if type(bucket)=="table" and #bucket>0 then
local battler=battle[side]
local active=false
if battler and type(battle.fxFaintActive)=="function" then
local ok,value=pcall(battle.fxFaintActive,battle,battler)
active=ok and value==true
end

if not active and battler and battler.fainted==true then active=true end
if active then
H.presentationFaintEvents=(H.presentationFaintEvents or 0)+1
H.gen1PresentationFaintEvents=(H.gen1PresentationFaintEvents or 0)+1
H.event("battle.presentation_faint",visiblePayload(s,battle,"faint",side,{
side=side,presentationBoundary="gen1-faint-slide",
}))
end
end
end
end

local CAPTURE_ANIMS={
TOSS_ANIM=true,GREATTOSS_ANIM=true,ULTRATOSS_ANIM=true,BLOCKBALL_ANIM=true,
POOF_ANIM=true,HIDEPIC_ANIM=true,SHAKE_ANIM=true,SHOWPIC_ANIM=true,
}

local function ownsSessionBattle(s,battle)
if not (s and battle) then return false end
local prepared=Compat and Compat.prepare(battle) or battle
return (Compat and Compat.matches and Compat.matches(s.battle,prepared)) or s.battle==prepared or s.battle==battle
end

-- What the queue is showing right now -------------------------------------------------------
-- A hit waits for the attack to land, and the next action waits for the last one to play out.
local LONGEST,AFTER_HIT=8,3
-- The second blow of a flurry does not wait for the first one to finish hurting.
local NEXT_BLOW=.5
local function stageMove(s,side)
s.acting={side=side,at=s.context.progress or 0}
end
local function landed(s,side)
return not (BattleDirector and BattleDirector.landed) or BattleDirector:landed(s.context,side)
end
local function heldFor(s,kind,attacker)
local a=s.acting
if not a then return false end
local now=s.context.progress or 0
if now-a.at>LONGEST or (a.hitAt and now-a.hitAt>AFTER_HIT) then s.acting=nil;return false end
if kind=="hit" then return not landed(s,attacker or a.side) end
if kind=="text" and a.hitAt then return false end
if BattleDirector and BattleDirector.playing and BattleDirector:playing(s.context) then return true end
if now-a.at>.1 then s.acting=nil end
return false
end
local function gen1Hit(s,hit)
if type(hit)~="table" then return end
local t=tonumber(hit.animType)
local row=s.gen1Row
if t==3 or t==6 then return end
local target=hit.blink
local side=target and target.isPlayer~=nil and (target.isPlayer and "player" or "enemy")
or (row and (row.attackerIsPlayer and "enemy" or "player")) or (t and (t<=3 and "player" or "enemy"))
if not side then return end
local payload=takeSemantic(s,"damage",side)
if not payload then
-- A held-down victim is hurt again without a new announcement; the second flash of an explosion hurts nobody.
if not (row and row.__cbeStaged) then return end
local user=s.battle and s.battle[side=="player" and "enemy" or "player"]
payload={damage=user and user.trapDamage}
end
local out={};for k,v in pairs(payload) do out[k]=v end
out.battle=s.battle;out.side=side;out.target=out.target or (s.battle and s.battle[side]);out.presentationBoundary=true
if s.acting then s.acting.hitAt=s.context.progress or 0 end
H.presentationDamageEvents=(H.presentationDamageEvents or 0)+1
H.event("battle.presentation_damage",out)
end
local CHARGES={XSTATITEM_ANIM=true,XSTATITEM_DUPLICATE_ANIM=true,SLIDE_DOWN_ANIM=true,TELEPORT=true}
local function gen1Announced(s,row)
local payloads=s.gen1Payloads
local own=payloads and payloads[row]
if own then return own end
local last=s.gen1Moves and s.gen1Moves[row.attackerIsPlayer and "player" or "enemy"]
local move=last and last.move
if not move then return nil end
if tostring(move.id)==tostring(row.anim) then return last end
if CHARGES[row.anim] and last.user and last.user.charging then return last,true end
end
local function gen1Stage(s,row)
s.gen1Row=row
if row.__cbeStaged~=nil then return end
local payload,charging=gen1Announced(s,row)
row.__cbeStaged=payload~=nil
if not payload then return end
local out={};for k,v in pairs(payload) do out[k]=v end
out.side=row.attackerIsPlayer and "player" or "enemy"
out.moveId=out.move and (out.move.index or out.move.id) or row.anim
out.user=out.user or (s.battle and s.battle[out.side]);out.battle=s.battle
out.charging=charging;out.presentationBoundary=true
stageMove(s,out.side)
H.presentationMoveEvents=(H.presentationMoveEvents or 0)+1
H.event("battle.presentation_move",out)
end
local function gen1Due(self,row)
if self.waitingUI or (self.waitFrames or 0)>0 or self.waitingSound or self.draining or self.animPlaying then return false end
if not row.animDelayed then return false end
return row.animOffDelayed or CAPTURE_ANIMS[row.anim] or (self.animationsOn and self:animationsOn())
end
-- Which side's ball is due, once the line announcing it is the one on screen.
local function gen1Sendout(self)
local q=self.queue or {}
local a,b=q[1],q[2]
if type(a)~="table" then return nil end
if self.enemySendingOut and a.fn then return "enemy" end
if self.sendingOut and (a.anim=="POOF_ANIM" or (a.wait and type(b)=="table" and b.anim=="POOF_ANIM")) then return "player" end
end

local function recalling(side)
local C=V.CurrentSpriteModels
return C and C.recalling and C:recalling(side) or false
end
local function gen1Throw(s,self)
local stage=V.SingleSendout
if not stage then return false end
if self.shrinkOut and s.recalled~=self.shrinkOut then
s.recalled=self.shrinkOut
V.CurrentSpriteModels:recall(s.context,"player")
end
if recalling("player") and not self.current then return true end
if s.sendout and not stage.active(s.sendout) then s.sendout=nil end
local side=not s.sendout and gen1Sendout(self)
if side and recalling(side) then return true end
if side and s.sendoutTried~=self.queue[1] then
s.sendoutTried=self.queue[1]
if stage.begin(s.context,side,self[side] and self[side].mon) then s.sendout=side end
end
side=s.sendout
if not side or self.current then return false end
local row=self.queue and self.queue[1]
local sending=side=="player" and self.sendingOut or side=="enemy" and self.enemySendingOut
if not sending then return stage.opened(side) and stage.settling(side) end
if type(row)~="table" or row.text then return false end
if row.anim=="POOF_ANIM" and side=="player" and self.sendingOut then
if not stage.opened(side) then return true end
-- The ball opens in the arena; the handheld puff of smoke would only repeat it.
table.remove(self.queue,1)
return true
end
if row.fn then return stage.holding(side) end
return false
end

local function runGen1Queue(inner,self,...)
local s=H.session
if not (s and ownsSessionBattle(s,self) and s.battle and s.battle.__cbeQueuedMoves) then
return inner(self,...)
end
local held=s.gen1Hit
if held then
if heldFor(s,"hit",held.side) then return true end
s.gen1Hit=nil
self:applyHitFx(held.hit)
return true
end
if gen1Throw(s,self) then return true end
local row=not self.current and self.queue and self.queue[1]
-- The handheld shows the blast of an Explosion a second time on its target.
if type(row)=="table" and row.anim=="MEGA_PUNCH" and s.gen1Row and s.gen1Row.__cbeStaged
and (s.gen1Row.anim=="EXPLOSION" or s.gen1Row.anim=="SELFDESTRUCT") then table.remove(self.queue,1);return true end
local idle=not (self.waitingUI or (self.waitFrames or 0)>0 or self.waitingSound or self.draining or self.animPlaying)
if type(row)=="table" and idle and s.acting then
local kind=(row.fn or row.ui or row.anim or row.mimicSelect) and "act" or (row.text and "text")
local was=s.gen1Row
if row.anim and was and was~=row and was.__cbeStaged and was.anim==row.anim and was.attackerIsPlayer==row.attackerIsPlayer
and s.acting.hitAt and (s.context.progress or 0)-s.acting.hitAt>=NEXT_BLOW then s.acting=nil;kind=nil end
if kind and heldFor(s,kind) then return true end
end
if idle and s.started and V.StatusCues and V.StatusCues.gen1(s,self) then return true end
local anim=type(row)=="table" and row.anim and not (CAPTURE_ANIMS[row.anim] and not CHARGES[row.anim])
if anim and gen1Due(self,row) then gen1Stage(s,row) end
if type(row)=="table" and idle and row.hitRow then s.gen1Row=row end
local result=inner(self,...)
if anim and self.queue and self.queue[1]~=row then gen1Stage(s,row) end
-- The original animation has landed: the hidden handheld one underneath has nothing left to say.
if self.animPlaying and s.gen1Row and s.gen1Row.__cbeStaged and s.acting and landed(s,s.acting.side)
and MoveFXOwnership and MoveFXOwnership.ownsNativeAudio and MoveFXOwnership:ownsNativeAudio(self) then
for _=1,900 do
if not self.animPlaying or (self.animPlayer and self.animPlayer.isDone and self.animPlayer:isDone()) then break end
inner(self,...)
end
end
return result
end
function H.moveLanded(battle)
local s=H.session
return s~=nil and s.acting~=nil and ownsSessionBattle(s,battle) and landed(s,s.acting.side)
end
local FREE={["text-pause"]=true,experience=true,level=true,money=true,["win-text"]=true}
function H.queueHeld(battle)
local s=H.session
if not (s and s.acting and ownsSessionBattle(s,battle)) then return false end
local event=battle.queue and battle.queue[1]
if type(event)~="table" or FREE[event.kind] then return false end
local side=BattleSides and BattleSides.value and BattleSides.value(event.side) or event.side
if event.kind=="damage" then
return not s.acting.hitAt and heldFor(s,"hit",s.acting.side) or false
end
return heldFor(s,event.kind=="message" and "text" or "act")
end
local function captureStatus(s)
if not (s and PlayerTrainer and type(PlayerTrainer.captureStatus)=="function") then return nil end
local ok,st=pcall(PlayerTrainer.captureStatus,PlayerTrainer,s.context)
return ok and type(st)=="table" and st or nil
end

local function captureAnimationActive(s)
local st=captureStatus(s)
return st and st.active==true
end

local function stripNativeCapturePrefix(battle,s)
if not (type(battle)=="table" and type(battle.queue)=="table" and s and s.captureHold and not s.captureHold.stripped) then return 0 end
local q=battle.queue;local removed=0;local sawCapture=false;local i=1;local guard=0
while i<=#q and guard<40 do
guard=guard+1
local row=q[i]
if type(row)~="table" then break end
if row.text or row.ui or row.mimicSelect or row.drain or row.waitSound then break end
if row.anim and CAPTURE_ANIMS[tostring(row.anim)] then
sawCapture=true;table.remove(q,i);removed=removed+1
elseif row.wait and tonumber(row.wait) and tonumber(row.wait)<=30 and (i==1 or sawCapture) then

table.remove(q,i);removed=removed+1
elseif row.hitRow or row.hit then
break
elseif row.fn then

break
else
i=i+1
end
end
s.captureHold.stripped=true
s.captureHold.strippedRows=removed
H.captureRowsStripped=(H.captureRowsStripped or 0)+removed
return removed
end

local function captureUiOwned(s,battle)
if not (s and s.captureHold and ownsSessionBattle(s,battle)) then return false end
if captureAnimationActive(s) then return true end
return s.captureHold.hideUI==true
end

function H.event(name,payload)
local s=H.session
if not s then return end
if name=="battle.turn_started" and s.pendingSemantics then
s.pendingSemantics.move={player={},enemy={}};s.pendingSemantics.damage={player={},enemy={}}
end
if s.battle and s.battle.__cbeQueuedMoves then
if name=="battle.move_used" then
local side=semanticSide(s,name,payload)
s.gen1Moves=s.gen1Moves or {};if side then s.gen1Moves[side]=payload end
local row=s.battle.moveAnimRow
if type(row)=="table" then
s.gen1Payloads=s.gen1Payloads or setmetatable({},{__mode="k"})
s.gen1Payloads[row]=payload
end
return
elseif name=="battle.damage_dealt" then
if (tonumber(payload and payload.damage) or 0)>0 then stashSemantic(s,name,payload) end
return
end
end
if name=="battle.ball_thrown" then
s.captureHold={active=true,stripped=false,hideUI=true,released=false,caught=type(payload)=="table" and payload.caught or nil}
H.captureQueueHolds=(H.captureQueueHolds or 0)+1
end

local gen2=Compat and Compat.isGen2Battle and Compat.isGen2Battle(s.battle)
local rawQueueSemantic=name=="battle.move_used" or name=="battle.damage_dealt" or name=="battle.fainted"
local deferGen1Faint=(not gen2) and name=="battle.fainted"
and s.battle and s.battle.__cbePresentationQueueSync==true
if ((gen2 and rawQueueSemantic) or deferGen1Faint) and stashSemantic(s,name,payload) then
return
end

syncBattlers(s)
if BattleDirector and type(BattleDirector.event)=="function" then
pcall(BattleDirector.event,BattleDirector,s.context,name,payload)
end
if MoveFXOwnership and type(MoveFXOwnership.event)=="function" then
pcall(MoveFXOwnership.event,MoveFXOwnership,s.context,name,payload)
end
if name=="battle.turn_started" or name=="battle.turn_ended" then s.context.phase="passive"
elseif name=="battle.move_used" or name=="battle.presentation_move" then s.context.phase="attack"
elseif name=="battle.damage_dealt" or name=="battle.presentation_damage" then s.context.phase="damage"
elseif name=="battle.status_inflicted" then s.context.phase="reaction"
elseif name=="battle.ball_thrown" then s.context.phase="capture"
elseif name=="battle.fainted" or name=="battle.presentation_faint" then s.context.phase="faint"
elseif name=="battle.battler_switched" then s.context.phase="switch"
elseif name=="battle.ended" then s.context.phase="exit" end

if CurrentSprites and type(CurrentSprites.event)=="function" then
pcall(CurrentSprites.event,CurrentSprites,s.context,name,payload)
end

if name=="battle.presentation_move" or name=="battle.presentation_damage" or name=="battle.presentation_faint" then
if PlayerTrainer and type(PlayerTrainer.event)=="function" then pcall(PlayerTrainer.event,PlayerTrainer,s.context,name,payload) end
if Trainer and type(Trainer.event)=="function" then pcall(Trainer.event,Trainer,s.context,name,payload) end
end
end

local function persistRenderError(stage,err)
local msg=("stage=%s\nerror=%s\nframes=%s\ngeneration=%s\n"):format(tostring(stage),tostring(err),tostring(H.frames or 0),tostring(H.session and H.session.battle and H.session.battle.__cbeGeneration or "?"))
local m=V.mod
if m and m.cache and type(m.cache.write)=="function" then pcall(m.cache.write,m.cache,"build/android_battle_render_error.txt",msg) end
end

local function render(s)
local battle=Compat and Compat.sync(s.battle) or s.battle
s.battle=battle;s.context.battle=battle;s.context.game=(battle and battle.game) or s.context.game
syncBattlers(s)
if not (battle and Arena) then return false end

if not s.started then
local okBegin,whyBegin=beginProviders(s)
if not okBegin then
s.presented=false;s.failOpen=true;s.retryBegin=true
H.lastError=tostring(whyBegin);persistRenderError("Arena.begin.retry",whyBegin)
return nil
end
s.started=true;s.retryBegin=false;s.beginError=nil
queueSync(s,true)
end
s.context.services.camera={pose=cameraPose(s)}
local ok,surface=pcall(Arena.render,Arena,s.context,s.context.arena,function(world)
world=world or {}
local vp=world.vp
local w,h=tonumber(world.width),tonumber(world.height)
if tonumber(world.groundY) then s.context.groundY=world.groundY end
s.context.services.renderSize={width=w,height=h}
s.context.services.vp=vp
s.context.services.stageVP=world.stageVP or vp
s.context.services.figureScale=world.figureScale
if type(world.project)=="function" then
s.context.services.project=world.project
elseif vp and w and h then
s.context.services.project=function(x,y,z) return project(vp,w,h,x,y,z) end
end
if CurrentSprites then CurrentSprites:drawWorld(s.context) end
end)
if not ok then
s.presented=false;s.failOpen=true
H.lastError=tostring(surface);persistRenderError("Arena.render",surface);log("error","standalone arena render failed open: %s",tostring(surface));return nil
end
if not surface or surface==true or surface==V.FALLBACK then
s.presented=false;s.failOpen=true
persistRenderError("Arena.render.return",surface)
return nil
end
s.failOpen=false;s.retryBegin=false;s.started=true
local gen2=(battle and battle.__mtbHub==true and tonumber(battle.__cbeGeneration)==2)
or (Compat and Compat.isGen2Battle(battle))
local renderer=battle.game and battle.game.renderer
if not gen2 and battle.__cbeGeneration~=3 then
if not (renderer and type(renderer.setWorldOverride)=="function") then return nil end
renderer:setWorldOverride(surface)
end
s.presented=true;H.frames=H.frames+1
return surface
end

function H.renderHubFrame()
local s=H.session
local battle=s and s.battle
if not (battle and battle.__mtbHub==true) then return nil end
return render(s)
end

function H.renderGen3Frame(battle)
local s=H.session
if not (s and s.battle==battle and battle.__cbeGeneration==3) then return nil end
return render(s)
end

function H.coversSide(battle,side)
local s=H.session
local same=s and ((Compat and Compat.matches(s.battle,battle)) or s.battle==battle)
if not (same and CurrentSprites) or s.failOpen==true then return false end

local ownsBeforeDraw=s.started and CurrentSprites.mode=="stadium"
and CurrentSprites.modeId=="cbe:colosseum-pokemon"
if not (s.presented or ownsBeforeDraw) then return false end
local ok,v=pcall(CurrentSprites.covers,CurrentSprites,s.context,side)
return ok and v==true
end

local function cbeWorldOwns(battle)
local s=H.session
local same=s and ((Compat and Compat.matches(s.battle,battle)) or s.battle==battle)
if same and s.failOpen==true then return false end
if same and s.started then return true end
local bridge=V.StadiumBridge
if bridge and type(bridge.ownsArena)=="function" then
local ok,value=pcall(bridge.ownsArena,battle)
if ok and value==true then return true end
end
return false
end

local function captureHidesNativeEnemy(battle)
if not PlayerTrainer then return false end
local ctx={battle=battle,game=battle and battle.game}

if type(PlayerTrainer.captureHidesEnemy)=="function" then
local ok,hidden=pcall(PlayerTrainer.captureHidesEnemy,PlayerTrainer,ctx)
if ok then return hidden==true end
end

if type(PlayerTrainer.captureStatus)~="function" then return false end
local ok,status=pcall(PlayerTrainer.captureStatus,PlayerTrainer,ctx)
return ok and type(status)=="table" and status.active==true
end

function H.suppressesNativeSide(battle,side)
if not cbeWorldOwns(battle) then return H.coversSide(battle,side) end
if side=="enemy" and captureHidesNativeEnemy(battle) then return true end

return H.coversSide(battle,side)
end

local function drawGen2Surface(surface,targetW,targetH)
if not (surface and love and love.graphics) then return false end
local ok,w,h=pcall(surface.getDimensions,surface)
if not ok or not (tonumber(w) and tonumber(h)) or w<=0 or h<=0 then return false end
targetW=tonumber(targetW) or 160
targetH=tonumber(targetH) or 144
love.graphics.setColor(1,1,1,1)
love.graphics.draw(surface,0,0,0,targetW/w,targetH/h)
return true
end

local function withoutGen2Field(view,battle,fn,fieldW,fieldH)
local g=love.graphics
local rectangle=g.rectangle
local skippedPaper=false
fieldW=tonumber(fieldW) or 160
fieldH=tonumber(fieldH) or 144

local req=V.engineRequire or require
local okChrome,Chrome=pcall(req,"src.ui.gen2.Chrome")
local chromeClear=okChrome and type(Chrome)=="table" and Chrome.clear or nil
if type(chromeClear)=="function" then
Chrome.clear=function()

g.setColor(0,0,0,1)
end
end
local okAnim,AnimView=pcall(req,"src.ui.gen2.BattleAnimView")
local animFill=okAnim and type(AnimView)=="table" and AnimView.fillBackground or nil
if type(animFill)=="function" then AnimView.fillBackground=function() end end

g.rectangle=function(mode,x,y,w,h,...)
if not skippedPaper and mode=="fill" and x==0 and y==0 and w==fieldW and h==fieldH then
skippedPaper=true
return
end

if not chromeClear and mode=="fill" and x==0 and y==0 and w==160 and h==144 then return end
return rectangle(mode,x,y,w,h,...)
end

local ownDrawPic=rawget(view,"drawPic")
local inheritedDrawPic=view.drawPic
if type(inheritedDrawPic)=="function" then
view.drawPic=function(self,mon,back,...)
local side=back and "player" or "enemy"
local trainerHidden=V.NativeTrainerSprites and type(V.NativeTrainerSprites.hides)=="function"
and V.NativeTrainerSprites:hides(battle,side)

local trainerCall=(back and battle and battle.showPlayerBack==true)
or ((not back) and battle and battle.showEnemyTrainer==true)
if trainerCall then
if trainerHidden then return end
elseif H.suppressesNativeSide(battle,side) then
return
end
return inheritedDrawPic(self,mon,back,...)
end
end
local ok,res=pcall(fn)
g.rectangle=rectangle
if type(chromeClear)=="function" then Chrome.clear=chromeClear end
if type(animFill)=="function" then AnimView.fillBackground=animFill end
if ownDrawPic~=nil then view.drawPic=ownDrawPic else view.drawPic=nil end
if not ok then error(res,0) end
return res
end

local function withoutBattleField(battle,fn)
local g=love.graphics
local rectangle=g.rectangle
local fieldSuppressed=false
local shakeZoneFills={
["0:0:160:144"]=true,["8:0:80:32"]=true,["80:56:80:32"]=true,
["0:32:72:64"]=true,["88:0:72:56"]=true,["0:96:160:48"]=true,
}
local fx=battle and battle.fx
local shaking=fx and (((tonumber(fx.shakeX) or 0)~=0) or ((tonumber(fx.shakeY) or 0)~=0) or ((tonumber(fx.shake) or 0)>0))
g.rectangle=function(mode,x,y,w,h,...)
local r,gg,b,a=g.getColor()
local full=mode=="fill" and x==0 and y==0 and h==144 and (w==160 or w==304)
if not fieldSuppressed and full and (a or 1)>.99 then
fieldSuppressed=true
local target=g.getCanvas()
if target~=nil and (target==battle.bgCanvas or target==battle.waveCanvas) then g.clear(0,0,0,0) end
return
end
local zone=mode=="fill" and shaking and shakeZoneFills[table.concat({x,y,w,h},":")]
if fieldSuppressed and zone and (r or 1)>.99 and (gg or 1)>.99 and (b or 1)>.99 and (a or 1)>.99 then return end
return rectangle(mode,x,y,w,h,...)
end
local ok,res=pcall(fn)
g.rectangle=rectangle
if not ok then error(res,0) end
return res
end

local function drawSafeFailureBase()
local g=love and love.graphics
if not g then return false end
local pushed=false
local ok=pcall(function()
g.push("all");pushed=true
if g.origin then g.origin() end
if g.setScissor then g.setScissor() end
if g.setShader then g.setShader() end
if g.setDepthMode then g.setDepthMode() end

g.clear(0.025,0.075,0.145,1)
g.pop();pushed=false
end)
if pushed then pcall(g.pop) end
return ok
end

local function installGen1FrameIsolation(req)

local okRenderer,Renderer=pcall(req,"src.render.Renderer")
if not okRenderer or type(Renderer)~="table" or type(Renderer.endFrame)~="function" then return false end
if Renderer.endFrame==H.frameWrapper then return true end
local inner=Renderer.endFrame
H.frameEpoch=(H.frameEpoch or 0)+1
local epoch=H.frameEpoch
H.frameWrapper=function(self,...)
if epoch~=H.frameEpoch then return inner(self,...) end
local args={...}
local session=H.session
local battle=session and session.battle
local gen2=Compat and Compat.isGen2Battle and Compat.isGen2Battle(battle)
local override=session and session.started and not gen2 and self.worldOverride or nil
local g=love and love.graphics
local originalDraw=g and g.draw
local patchedDraw=false

if override and g then

if g.origin then g.origin() end
if g.setScissor then g.setScissor() end
H.gen1FrameResets=(H.gen1FrameResets or 0)+1

local rx,ry,rw,rh
if type(self.frameRects)=="function" then
local okR,R=pcall(self.frameRects,self)
if okR and type(R)=="table" then
rx,ry,rw,rh=tonumber(R.vux),tonumber(R.vuy),tonumber(R.vuw),tonumber(R.vuh)
end
end
if not (rx and ry and rw and rh and rw>0 and rh>0) and type(self.playfieldRect)=="function" then
local okR,x,y,w,h=pcall(self.playfieldRect,self)
if okR then rx,ry,rw,rh=tonumber(x),tonumber(y),tonumber(w),tonumber(h) end
end

if originalDraw and rx and ry and rw and rh and rw>0 and rh>0 then
g.draw=function(drawable,x,y,r,sx,sy,...)
if drawable==override then
local okD,sw,sh=pcall(drawable.getDimensions,drawable)
sw,sh=tonumber(sw),tonumber(sh)
if okD and sw and sh and sw>0 and sh>0 then
local flipY=(tonumber(sy) or 1)<0
x=rx
y=flipY and (ry+rh) or ry
sx=rw/sw
sy=(flipY and -1 or 1)*(rh/sh)
H.gen1ViewportRescales=(H.gen1ViewportRescales or 0)+1
H.gen1ViewportLast={sourceW=sw,sourceH=sh,targetW=rw,targetH=rh,scaleX=sx,scaleY=sy}
end
end
return originalDraw(drawable,x,y,r,sx,sy,...)
end
patchedDraw=true
end
end

local results={pcall(inner,self,unpack(args))}
if patchedDraw and g then g.draw=originalDraw end
if not results[1] then error(results[2],0) end
return unpack(results,2)
end
Renderer.endFrame=H.frameWrapper
return true
end

function H.install(force)
local req=V.engineRequire or require
local ok,BattleState=pcall(req,"src.battle.BattleState")
if not ok or type(BattleState)~="table" then H.lastError=tostring(BattleState);return false end
installGen1FrameIsolation(req)
H.gen1CameraQueueInstalled=(not Compat or not Compat.current or Compat.current()==1)
and type(BattleState.updateQueue)=="function" and type(BattleState.applyHitFx)=="function"
if H.session then H.session.context.services.gen1CameraQueueSync=H.gen1CameraQueueInstalled==true end
if H.gen1CameraQueueInstalled and BattleState.applyHitFx~=H.hitCameraWrapper then
local innerHit=BattleState.applyHitFx
H.hitCameraEpoch=(H.hitCameraEpoch or 0)+1
local epoch=H.hitCameraEpoch
H.hitCameraWrapper=function(self,hit,...)
if epoch~=H.hitCameraEpoch then return innerHit(self,hit,...) end
local s=H.session
if s and ownsSessionBattle(s,self) and s.battle and s.battle.__cbeQueuedMoves then
local side=s.acting and s.acting.side
if side and not s.acting.hitAt and heldFor(s,"hit",side) then s.gen1Hit={hit=hit,side=side};return end
gen1Hit(s,hit)
end
return innerHit(self,hit,...)
end
BattleState.applyHitFx=H.hitCameraWrapper
end

if type(BattleState.drawPicsLayer)=="function" and BattleState.drawPicsLayer~=H.picsWrapper then
local inner=BattleState.drawPicsLayer
H.picsEpoch=(H.picsEpoch or 0)+1
local epoch=H.picsEpoch
H.picsWrapper=function(self,slide,sx,sy,onlySide,skipMenuClip)

if epoch~=H.picsEpoch then
return inner(self,slide,sx,sy,onlySide,skipMenuClip)
end
if onlySide=="player" or onlySide=="enemy" then
if H.suppressesNativeSide(self,onlySide) then return end
return inner(self,slide,sx,sy,onlySide,skipMenuClip)
end
local pc=H.suppressesNativeSide(self,"player")
local ec=H.suppressesNativeSide(self,"enemy")
if pc and ec then return end
if pc then onlySide="enemy" elseif ec then onlySide="player" end
return inner(self,slide,sx,sy,onlySide,skipMenuClip)
end
BattleState.drawPicsLayer=H.picsWrapper
end

if type(BattleState.updateQueue)=="function" and BattleState.updateQueue~=H.updateQueueWrapper then
local inner=BattleState.updateQueue
H.updateQueueEpoch=(H.updateQueueEpoch or 0)+1
local epoch=H.updateQueueEpoch
H.updateQueueWrapper=function(self,...)
if epoch~=H.updateQueueEpoch then return inner(self,...) end
local s=H.session
if s and ownsSessionBattle(s,self) and s.captureHold then
stripNativeCapturePrefix(self,s)
if captureAnimationActive(s) then
return true
end
if not s.captureHold.released then
s.captureHold.released=true

if type(self.shown)=="table" then self.shown={} end
self.msgHold=nil;self.msgPrompt=nil
end
local result=inner(self,...)

if self.current or self.waitingUI or self.waitingSound or not result then
s.captureHold.hideUI=false
s.captureHold=nil
end
return result
end
if s and ownsSessionBattle(s,self) and s.started
and not (Compat and Compat.isGen2Battle and Compat.isGen2Battle(s.battle))
and CurrentSprites and type(CurrentSprites.faintPresentationBusy)=="function" then
local ok,busy=pcall(CurrentSprites.faintPresentationBusy,CurrentSprites,s.context)
if ok and busy then
H.gen1FaintQueueHolds=(H.gen1FaintQueueHolds or 0)+1
return true
end
end
return runGen1Queue(inner,self,...)
end
BattleState.updateQueue=H.updateQueueWrapper
if V.StatusCues then V.StatusCues.installGen1(BattleState) end
end

if type(BattleState.drawTextArea)=="function" and BattleState.drawTextArea~=H.textWrapper then
local inner=BattleState.drawTextArea
H.textEpoch=(H.textEpoch or 0)+1;local epoch=H.textEpoch
H.textWrapper=function(self,...)
if epoch~=H.textEpoch then return inner(self,...) end
local s=H.session
if captureUiOwned(s,self) then H.captureUiSuppressed=(H.captureUiSuppressed or 0)+1;return end
return inner(self,...)
end
BattleState.drawTextArea=H.textWrapper
end

if type(BattleState.bottomUIVisible)=="function" and BattleState.bottomUIVisible~=H.bottomWrapper then
local inner=BattleState.bottomUIVisible
H.bottomEpoch=(H.bottomEpoch or 0)+1;local epoch=H.bottomEpoch
H.bottomWrapper=function(self,...)
if epoch~=H.bottomEpoch then return inner(self,...) end
local s=H.session
if captureUiOwned(s,self) then return false end
return inner(self,...)
end
BattleState.bottomUIVisible=H.bottomWrapper
end

if type(BattleState.statusHUDVisible)=="function" and BattleState.statusHUDVisible~=H.statusWrapper then
local inner=BattleState.statusHUDVisible
H.statusEpoch=(H.statusEpoch or 0)+1;local epoch=H.statusEpoch
H.statusWrapper=function(self,...)
if epoch~=H.statusEpoch then return inner(self,...) end
local s=H.session
if captureUiOwned(s,self) then return false end
return inner(self,...)
end
BattleState.statusHUDVisible=H.statusWrapper
end

if type(BattleState.drawPanel)=="function" and BattleState.drawPanel~=H.panelWrapper then
local inner=BattleState.drawPanel
H.panelEpoch=(H.panelEpoch or 0)+1;local epoch=H.panelEpoch
H.panelWrapper=function(self,...)
if epoch~=H.panelEpoch then return inner(self,...) end
local s=H.session
if captureUiOwned(s,self) then H.captureUiSuppressed=(H.captureUiSuppressed or 0)+1;return end
return inner(self,...)
end
BattleState.drawPanel=H.panelWrapper
end

if Compat and Compat.current and Compat.current()==2
and type(BattleState.advanceQueue)=="function"
and BattleState.advanceQueue~=H.queueWrapper then
local inner=BattleState.advanceQueue
H.queueEpoch=(H.queueEpoch or 0)+1
local epoch=H.queueEpoch
H.queueWrapper=function(self,...)
if epoch~=H.queueEpoch then return inner(self,...) end
local s=H.session
local out=s and s.gen2Sendout
if out and out.view==self then
if out.early and self.pendingSendOut then self.pendingSendOut=nil;self:startSendOut(out.side,out.after.mon) end
if not out.early then return true end
end
local leaving=s and s.started and not (out and out.view==self) and ownsSessionBattle(s,self) and self.queue and self.queue[1]
if leaving and type(leaving)=="table" and (leaving.kind=="send" or leaving.kind=="sendout") and not leaving.__cbeRecall then
leaving.__cbeRecall=true
local side=leaving.kind=="sendout" and "player" or (BattleSides and BattleSides.value and BattleSides.value(leaving.side) or leaving.side)
local standing=self.activeMon and self:activeMon(side)
if standing and standing~=leaving.mon and (tonumber(standing.hp) or 0)>0 then V.CurrentSpriteModels:recall(s.context,side) end
end
if leaving and (V.CurrentSpriteModels:recalling("player") or V.CurrentSpriteModels:recalling("enemy")) then return true end
if s and s.started and CurrentSprites and ownsSessionBattle(s,self) then
local falling=self.queue and self.queue[1]
if type(falling)=="table" and falling.kind=="faint" and not falling.slid
and CurrentSprites:reacting(BattleSides and BattleSides.value and BattleSides.value(falling.side) or falling.side) then return true end
if CurrentSprites:faintPresentationBusy(s.context) then return true end
end
if s and s.gen2Settle then
if V.SingleSendout and V.SingleSendout.settling(s.gen2Settle) and ownsSessionBattle(s,self) then return true end
s.gen2Settle=nil
end
if s and ownsSessionBattle(s,self) and s.captureHold then
if captureAnimationActive(s) then return true end
if not s.captureHold.released then s.captureHold.released=true end
s.captureHold.hideUI=false;s.captureHold=nil
end
if H.queueHeld(self) then return true end
if s and s.started and V.StatusCues and ownsSessionBattle(s,self) and V.StatusCues.gen2(s,self) then return true end
local event=self.queue and self.queue[1]
if s and type(event)=="table" then
local battle=Compat and Compat.prepare(self) or self
local owns=(Compat and Compat.matches(s.battle,battle)) or s.battle==battle
if owns then
local liveBattle=self.battle or self
local side=BattleSides and BattleSides.value and BattleSides.value(event.side) or event.side
if event.kind=="move" and not event.missed and not event.__cbePortableActorMove then
event.__cbePortableActorMove=true
H.presentationMoveEvents=H.presentationMoveEvents+1
s.blast=(event.move=="EXPLOSION" or event.move=="SELFDESTRUCT") and side or nil
stageMove(s,side)
H.event("battle.presentation_move",visiblePayload(s,liveBattle,"move",side,event))
elseif event.kind=="damage" and side and not event.__cbePortableActorDamage then
event.__cbePortableActorDamage=true
H.presentationDamageEvents=H.presentationDamageEvents+1
if s.acting then s.acting.hitAt=s.context.progress or 0 end
-- Whoever blows itself up goes down with the blast, not with a flinch of its own.
if side~=s.blast then H.event("battle.presentation_damage",visiblePayload(s,liveBattle,"damage",side,event)) end
elseif event.kind=="faint" and side and not event.__cbePortableActorFaint then

event.__cbePortableActorFaint=true
H.presentationFaintEvents=H.presentationFaintEvents+1
H.event("battle.presentation_faint",visiblePayload(s,liveBattle,"faint",side,event))
end
end
end
local result=inner(self,...)
-- A long "sent out" line turns a page first. The throw belongs to the line, not to its last page.
local pending=self.pendingSendOut
if pending and s and s.started and H.session==s and not s.gen2Sendout and ownsSessionBattle(s,self)
and V.SingleSendout and V.SingleSendout.begin(s.context,pending.side,pending.mon) then
self.picHidden[pending.side]=true
s.gen2Sendout={view=self,side=pending.side,early=true,after={side=pending.side,mon=pending.mon,shiny=pending.mon and pending.mon.shiny and true}}
end
return result
end
BattleState.advanceQueue=H.queueWrapper
if V.StatusCues then V.StatusCues.install() end
end
if Compat and Compat.current and Compat.current()==2
and type(BattleState.startSendOut)=="function" and type(BattleState.finishSendOut)=="function"
and BattleState.startSendOut~=H.sendOutWrapper then
local inner=BattleState.startSendOut
H.sendOutEpoch=(H.sendOutEpoch or 0)+1
local epoch=H.sendOutEpoch
H.sendOutWrapper=function(self,side,mon,...)
local s=H.session
if epoch~=H.sendOutEpoch or not (s and s.started and ownsSessionBattle(s,self)) then return inner(self,side,mon,...) end
local early=s.gen2Sendout
if early and early.early and early.side==side and early.view==self then early.early=nil
elseif not (V.SingleSendout and V.SingleSendout.begin(s.context,side,mon)) then return inner(self,side,mon,...)
else early=nil end
self.picHidden[side]=true
self.faintSlide=nil
self.ballRows.player=false;self.ballRows.enemy=false
s.gen2Sendout=early or {view=self,side=side,after={side=side,mon=mon,shiny=mon and mon.shiny and true}}
return true
end
BattleState.startSendOut=H.sendOutWrapper
end

if BattleState.draw~=H.drawWrapper then
local inner=BattleState.draw
H.drawEpoch=(H.drawEpoch or 0)+1
local epoch=H.drawEpoch
H.drawWrapper=function(self,...)
local args={...}
if epoch~=H.drawEpoch then return inner(self,unpack(args)) end
local s=H.session
local battle=Compat and Compat.prepare(self) or self
local owns=s and ((Compat and Compat.matches(s.battle,battle)) or s.battle==battle)
and enabled((battle and battle.game) or self.game)
if owns and Compat then
s.battle=Compat.sync(battle);s.context.battle=s.battle;s.context.game=s.battle.game or s.context.game
end
if owns then s.externalPresentation=nil end
local surface=owns and render(s) or nil
if surface then
if Compat and Compat.isGen2Battle(battle) then
drawGen2Surface(surface)
return withoutGen2Field(self,battle,function() return inner(self,unpack(args)) end)
end
self.letterboxWhite=false
H.blackout(battle,surface)
love.graphics.clear(0,0,0,0)
local results={withoutBattleField(self,function() return inner(self,unpack(args)) end)}

local renderer=(battle and battle.game and battle.game.renderer) or (self.game and self.game.renderer)
if renderer and type(renderer.setWorldOverride)=="function" then
renderer:setWorldOverride(surface)
end
return unpack(results)
end
if owns then

local renderer=(battle and battle.game and battle.game.renderer) or (self.game and self.game.renderer)
if renderer and type(renderer.setWorldOverride)=="function" then renderer:setWorldOverride(nil) end
self.letterboxWhite=false
drawSafeFailureBase()
if Compat and Compat.isGen2Battle(battle) then
return withoutGen2Field(self,battle,function() return inner(self,unpack(args)) end)
end
local results={withoutBattleField(self,function() return inner(self,unpack(args)) end)}
return unpack(results)
end
self.letterboxWhite=nil
return inner(self,unpack(args))
end
BattleState.draw=H.drawWrapper
-- The game darkens its own small picture after a loss; the arena around it has to go dark with it.
function H.blackout(battle,surface)
local stack=battle and battle.blackoutBlank and battle.game and battle.game.stack
local veil=stack and stack.top and stack:top()
if type(veil)~="table" or veil==battle or veil.phase~="out" or not tonumber(veil.t) or not tonumber(veil.frames) then return end
veil.draw=function() end
local steps=math.max(2,math.floor(veil.frames/8))
local alpha=math.min(1,math.floor(veil.t/(veil.frames/steps))/(steps-1))
local g=love.graphics
local before=g.getCanvas()
g.push("all");g.reset();g.setCanvas(surface);g.setColor(0,0,0,alpha)
g.rectangle("fill",0,0,surface:getDimensions())
g.pop();g.setCanvas(before)
end
end

if type(BattleState.drawWidescreen)=="function" and BattleState.drawWidescreen~=H.wideWrapper then
local inner=BattleState.drawWidescreen
H.wideEpoch=(H.wideEpoch or 0)+1
local epoch=H.wideEpoch
H.wideWrapper=function(self,w,h,...)
local args={...}
if epoch~=H.wideEpoch then return inner(self,w,h,unpack(args)) end
local s=H.session
local battle=Compat and Compat.prepare(self) or self
local owns=s and ((Compat and Compat.matches(s.battle,battle)) or s.battle==battle)
and enabled((battle and battle.game) or self.game)
if owns and Compat then
s.battle=Compat.sync(battle);s.context.battle=s.battle;s.context.game=s.battle.game or s.context.game
end
if owns then s.externalPresentation=nil end
local surface=owns and render(s) or nil
if surface and Compat and Compat.isGen2Battle(battle) then
drawGen2Surface(surface,w,h)
return withoutGen2Field(self,battle,function() return inner(self,w,h,unpack(args)) end,w,h)
end
if owns and Compat and Compat.isGen2Battle(battle) then

drawSafeFailureBase()
return withoutGen2Field(self,battle,function() return inner(self,w,h,unpack(args)) end,w,h)
end
return inner(self,w,h,unpack(args))
end
BattleState.drawWidescreen=H.wideWrapper
end
BattleState.cbeStandaloneHostHook=true
H.installed=true
return true
end

function H.finish(reason)
if V.BossIntro then V.BossIntro.finish(reason or "arena closed") end
local s=H.session
if not s then return end
local out=s.gen2Sendout
if out then
s.gen2Sendout=nil
if not out.early then
out.view.afterSendOut=out.after
pcall(out.view.endSendOutAnim,out.view)
end
end
if V.SingleSendout then V.SingleSendout.finish() end
if V.StatusEffects then V.StatusEffects.finish() end
if CurrentSprites then pcall(CurrentSprites.finish,CurrentSprites,s.context,reason) end
if Camera and s.cameraActive then pcall(Camera.finish,Camera,s.context,reason) end
if Arena then pcall(Arena.finish,Arena,s.context,reason) end
queueSync(s,nil)
if Compat then Compat.release(s.battle) end
H.session=nil
if V.FreeLookCamera then V.FreeLookCamera.reset() end
if V.MoveFXExtractor and V.MoveFXExtractor.trim then pcall(V.MoveFXExtractor.trim) end
end

function H.status()
local s=H.session
local ps=s and s.context and s.context.sides and s.context.sides.player and s.context.sides.player.battler
local es=s and s.context and s.context.sides and s.context.sides.enemy and s.context.sides.enemy.battler
return {installed=H.installed,active=s~=nil,started=s and s.started==true,presented=s and s.presented==true,failOpen=s and s.failOpen==true,ownershipOnly=s and s.ownershipOnly==true,generation=(s and s.battle and s.battle.__cbeGeneration) or 1,arena=s and s.context.arena and s.context.arena.id or nil,
actor="current-sprites",playerSpecies=ps and ps.mon and ps.mon.species or nil,enemySpecies=es and es.mon and es.mon.species or nil,
cameraActive=s and s.cameraActive==true,cameraMode=not s and "inactive" or (s.cameraActive and "cinematic" or "neutral-static"),frames=H.frames,
externalPresentation=s and s.externalPresentation or nil,externalFrames=H.externalFrames,presentationMoveEvents=H.presentationMoveEvents,presentationDamageEvents=H.presentationDamageEvents,presentationFaintEvents=H.presentationFaintEvents,gen1PresentationFaintEvents=H.gen1PresentationFaintEvents or 0,
captureQueueHolds=H.captureQueueHolds or 0,captureRowsStripped=H.captureRowsStripped or 0,captureUiSuppressed=H.captureUiSuppressed or 0,
captureFlow=s and s.captureHold and "cbe-wall-clock-hold" or nil,gen1FrameResets=H.gen1FrameResets or 0,gen1ViewportRescales=H.gen1ViewportRescales or 0,gen1ViewportLast=H.gen1ViewportLast,
error=H.lastError,updateError=H.lastUpdateError,contract="CBE owns the stage while rendering successfully; renderer failure fails open to the authoritative engine field and retries on later frames"}
end
return H
