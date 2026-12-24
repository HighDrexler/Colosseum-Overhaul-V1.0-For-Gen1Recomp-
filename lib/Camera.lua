-- Colosseum films a battle with three cameras and nothing else: a slow circle around the whole floor,
-- short close-ups of whoever is standing out there while the player decides, and the camera a move brings along.
-- It always cuts between them. The circle runs on the wall clock, so faster battles never spin it.
local V=...
local Params,Lens=V.WazaCameraParams,V.WazaCameraFov
local UNIT=V.ArenaCatalog.UNIT
local C={}
local ASPECT=1.28
local CLOSE_UP_EVERY=200/60
local MOTIONS={3,0,1,2}
-- Below this a shot is only a flash, so faster battles stay on the circle instead.
local SHORTEST,SETTLE=.8,.7
local random=love.math and love.math.random or math.random
local atan2=math.atan2 or math.atan
local state
local function reset()
state={frame=0,timer=CLOSE_UP_EVERY,cutAt=-10,clock=0,speed=1,
known=setmetatable({},{__mode="k"}),verdict={},reveals={},opened=setmetatable({},{__mode="k"}),throws={},kind="orbit"}
end
reset()
local function clamp(v,a,b) if v<a then return a elseif v>b then return b end return v end
local function finite(v) return type(v)=="number" and v==v and v>-math.huge and v<math.huge end
local function call(object,method,...)
local f=object and object[method]
if type(f)~="function" then return nil end
local ok,a,b=pcall(f,object,...)
if ok then return a,b end
end
local function doubles(ctx)
local d=V.DoublesRuntime;local f=d and (d.presentation or d.combat)
return f and f(ctx.battle) or nil
end
local function emerald(ctx)
local s=V.Gen3Presentation and V.Gen3Presentation.session
return s and s.screen==ctx.battle and s or nil
end

-- The circle ---------------------------------------------------------------
local function circle(frame)
local path=V.StageLight and V.StageLight.orbit()
if not path then
local a=-frame/1200*2*math.pi
return a,156.9,70,-.391,clamp(33+6*math.sin(a),27,39)
end
local rows=path.rows
local at=frame/path.step
local i=math.floor(at);local t=at-i
local p,q=rows[i%#rows+1],rows[math.min(i%#rows+2,#rows)]
return p[1]+(q[1]-p[1])*t,p[2]+(q[2]-p[2])*t,p[3]+(q[3]-p[3])*t,p[4]+(q[4]-p[4])*t,p[5]+(q[5]-p[5])*t
end
local function orbit(arena,frame)
local angle,radius,height,slope,fov=circle(frame)
local k=UNIT*(arena and arena.grid and arena.grid.floor or 1)
return {eye={math.cos(angle)*radius*k,height*k,-math.sin(angle)*radius*k},
focus={0,(height+slope*radius)*k,0},fov=math.rad(fov),curve=0}
end
local function orbitLength()
local path=V.StageLight and V.StageLight.orbit()
return path and (#path.rows-1)*path.step or 1200
end

-- Who can be filmed ----------------------------------------------------------
local function chest(actor)
local joint=call(actor,"attachment","chest")
local p=type(joint)=="table" and joint.position
if p and finite(p[1]) and finite(p[2]) and finite(p[3]) then return {p[1]*UNIT,p[2]*UNIT,p[3]*UNIT} end
end
local function belly(actor)
local m=actor.worldMatrix
if not m then return nil end
return {m[4]*UNIT,(m[8]+(tonumber(actor.height) or 16)*(tonumber(actor.worldScale) or 1)*.6)*UNIT,m[12]*UNIT}
end
-- Fliers leave the spot they appeared on, so a reveal looks where the body is and keeps the head in the picture.
local function figure(actor)
local at,body=belly(actor),chest(actor)
if at and body then at[2]=math.max(at[2],body[2]) end
return at
end
local function crown(actor)
local body=chest(actor)
if body then body[2]=body[2]+(tonumber(actor.height) or 16)*(tonumber(actor.worldScale) or 1)*.4*UNIT end
return body
end
local function sizeClass(actor)
local m=actor.sourceMetadata
return m and tonumber(m.sequenceKind~=nil and m.sequenceKind or m.scaleSelector) or 0
end
local function pokemon(actor)
local m=actor.worldMatrix
if not (m and finite(m[12])) then return nil end
return {key=actor,side=m[12]>0 and "player" or "enemy",yaw=tonumber(actor.worldYaw) or (m[12]>0 and math.pi or 0),
class=sizeClass(actor),bound=call(actor,"retailWazaOwnerBound"),timing=call(actor,"wazaCameraTiming"),
aim=function() return chest(actor) or belly(actor) end}
end
local function trainer(actor,side)
if not (actor and actor.anchor) then return nil end
local tall=tonumber(call(actor,"battleHeight")) or 6.9
local h=tall/UNIT
return {key=actor,trainer=true,side=side,yaw=side=="player" and math.pi or 0,class=0,
bound={exact=true,selectorExact=true,source={min={-.24*h,0,-.17*h},max={.24*h,h,.17*h},extent={.48*h,h,.34*h}}},
aim=function() return call(actor,"cameraCenter",tall*.68) or call(actor,"anchor",tall*.68) end}
end
local function trainers(ctx)
local out={}
if call(V.PlayerTrainer,"shouldRender",ctx) then out[#out+1]=trainer(V.PlayerTrainer,"player") end
if call(V.Trainer,"shouldRender",ctx) then
out[#out+1]=trainer(V.Trainer,"enemy")
local partner=call(V.Trainer,"forBattler",3)
if partner and partner~=V.Trainer then out[#out+1]=trainer(partner,"enemy") end
end
return out
end

-- Balls that have just burst open. The camera is already there when the Pokemon takes shape.
local function openings(ctx)
local out=V.SingleSendout and V.SingleSendout.rows() or {}
local session=emerald(ctx) or doubles(ctx)
for _,r in ipairs(session and session.actorOrder or {}) do
if r.visible and r.release then out[#out+1]=r end
end
return out
end

-- Another ball is on its way: not worth a glance at the circle in between.
local function expecting(ctx)
if V.SingleSendout and V.SingleSendout.pending() then return true end
local session=doubles(ctx)
for _,r in ipairs(session and session.actorOrder or {}) do
if r.visible and r.sendout and r.sendout.started and not r.sendout.releaseStarted then return true end
end
return false
end
local function ball(row)
local actor,at=row.actor,row.release and row.release.origin
if not (actor and at) then return nil end
local side=at[3]>0 and "player" or "enemy"
local y=(tonumber(actor.height) or 16)*(tonumber(actor.worldScale) or 1)*.6*UNIT
return {key=actor,side=side,yaw=side=="player" and math.pi or 0,class=sizeClass(actor),
bound=call(actor,"retailWazaOwnerBound"),timing=call(actor,"wazaCameraTiming"),
keep=function()
local b=V.ReleasePresentation.ballAt(row)
if b then return b,9 end
local r=row.release
if r and r.age<1.1 then return at,17 end
return crown(actor),8
end,
aim=function()
local r=row.release
if V.GroundShadow.drawn[actor] and not (r and r.age<.95) then return figure(actor) end
local b=V.ReleasePresentation.ballAt(row) or at
return {at[1],(y+b[2])*.5,at[3]}
end}
end

-- Close-ups ------------------------------------------------------------------
local function lensPlan(retail,sample,timing,flags)
local function pick(mix,index)
local r=sample.fovRange;local range=index==1 and r.near or (index==2 and r.mid or r.far)
local lo,hi=retail.scaleMin,retail.scaleMax
if index>=3 then lo,hi=hi,retail.rotationMin end
local span=math.max(.75*lo,hi)
local a=clamp(math.deg(2*math.atan(.5*span/range)),15,85)
local b=clamp(math.deg(2*math.atan(2*span/range)),15,85)
if b<a then a,b=b,a end
local m0,m1=Lens.mixBand(mix)
return a+(b-a)*(m0+(m1-m0)*random())
end
if not Lens.usesPattern(sample.mode) then return {start=pick(Lens.staticChoice(flags),1)} end
local row=Lens.selectPattern(timing.sequenceKind,flags,random,function(n) return random(0,n-1) end)
local now=pick(row.descriptors[1].initialFlags,1)
local plan={start=now,frame=timing.frames[1] or 0}
local from=plan.frame
for i=1,2 do
local d,to=row.descriptors[i],timing.frames[i+1]
if not to then break end
if d and to>from and d.mode>=3 and d.mode<5 then
local length=Lens.selectDuration(d.durationMode,d.thresholds,to-from,random)
local begin=d.timingMode==2 and to-length or from
local target=pick(d.flags or 0,i+1)
plan[#plan+1]={begin,begin+length,now,target}
now=target
end
from=to
end
return plan
end
local function lensAt(plan,age)
local value,frame=plan.start,(plan.frame or 0)+age*60
for _,k in ipairs(plan) do
if frame<k[1] then break end
value=k[3]+(k[4]-k[3])*clamp((frame-k[1])/math.max(1,k[2]-k[1]),0,1)
end
return math.rad(value)
end
local function closeUp(owner,flags,motions,seconds)
if not owner then return nil end
local retail=Params.calculate(flags,owner.class,owner.bound,owner.yaw)
local aim=owner.aim()
if not (retail and aim) then return nil end
local mode
repeat mode=motions[random(#motions)] until #motions<2 or mode~=state.lastMode
state.lastMode=mode
local sample=Params.sampleMotion(mode,retail,function() return random() end,{rotationBase=owner.yaw,reverse=owner.side=="player"})
if not sample then return nil end
local t=owner.timing
local natural=t and t.motionDurationExact and t.motionDurationFrames
seconds=seconds or clamp((natural or 200)/60,1.6,6)
if not (t and t.frames and t.frames[1] and t.sequenceKind) then
t={sequenceKind=0,frames={0,seconds*30,seconds*60}}
end
return {owner=owner,sample=sample,lens=lensPlan(retail,sample,t,flags),seconds=seconds,age=0,from=aim,look={aim[1],aim[2],aim[3]}}
end
local function closePose(shot)
local s,k=shot.sample,UNIT
local u=clamp(shot.age/shot.seconds,0,1)
local from,look=shot.from,shot.look
local eye
if s.mode==1 then
local side=(s.lateral0+(s.lateral1-s.lateral0)*u)*(shot.owner.side=="player" and -1 or 1)
eye={from[1]+s.distance0*k,from[2]+s.height*k,from[3]+side*k}
else
local a=s.worldRotation0+(s.worldRotation1-s.worldRotation0)*u
local d=s.distance0+(s.distance1-s.distance0)*u
eye={from[1]+math.sin(a)*d*k,from[2]+s.height*k,from[3]+math.cos(a)*d*k}
end
local fov=lensAt(shot.lens,shot.age)
if shot.owner.keep then
-- Whatever this shot has to show stays in it: open the lens for it, then ease back.
local p,room=shot.owner.keep()
local need=0
if p then
local ax,ay,az=look[1]-eye[1],look[2]-eye[2],look[3]-eye[3]
local bx,by,bz=p[1]-eye[1],p[2]-eye[2],p[3]-eye[3]
local n=math.sqrt((ax*ax+ay*ay+az*az)*(bx*bx+by*by+bz*bz))
if n>1e-6 then need=2*math.acos(clamp((ax*bx+ay*by+az*bz)/n,-1,1))+math.rad(room or 9) end
end
local dt=math.max(0,state.clock-(shot.wideAt or state.clock));shot.wideAt=state.clock
local wide=shot.wide or 0
shot.wide=need>wide and need or wide+(need-wide)*(1-math.exp(-dt*state.speed/.3))
fov=math.max(fov,math.min(shot.wide,math.rad(80)))
end
return {eye=eye,focus={look[1],look[2],look[3]},fov=fov,curve=0}
end
-- How much of a Pokemon standing nearer than the trainer gets into the trainer's picture.
local function crowded(shot)
local worst=0
local length=shot.seconds
for _,u in ipairs({0,.35,.7}) do
shot.age=u*length
local pose=closePose(shot)
local e,f=pose.eye,pose.focus
local ax,ay,az=f[1]-e[1],f[2]-e[2],f[3]-e[3]
local far=math.max(1e-6,math.sqrt(ax*ax+ay*ay+az*az))
for actor in pairs(V.GroundShadow and V.GroundShadow.drawn or {}) do
local p=belly(actor)
if p then
local bx,by,bz=p[1]-e[1],p[2]-e[2],p[3]-e[3]
local near=math.max(1e-6,math.sqrt(bx*bx+by*by+bz*bz))
local along=(ax*bx+ay*by+az*bz)/far
if along<far then
local half=(tonumber(actor.height) or 16)*(tonumber(actor.worldScale) or 1)*.6*UNIT
local off=math.acos(clamp(along/near,-1,1))-math.atan(half/near)
worst=math.max(worst,pose.fov*.8-off)
end
end
end
end
shot.age=0
return worst
end
-- Of a few takes of a trainer, the first with nobody in the way, or else the least crowded.
local function portrait(owner,flags,motions,seconds)
local best,least
for _=1,8 do
local shot=closeUp(owner,flags,motions,seconds)
if not shot then break end
local n=crowded(shot)
if not best or n<least then best,least=shot,n end
if n<=0 then break end
end
return best
end
local function follow(shot,dt)
shot.age=shot.age+dt
local aim=shot.owner.aim()
if aim then
local t=1-math.exp(-dt/.2)
for i=1,3 do shot.look[i]=shot.look[i]+(aim[i]-shot.look[i])*t end
end
end

-- The camera a move brings along ---------------------------------------------
local function movePose(ctx)
local session=emerald(ctx) or doubles(ctx)
local ok,p
if session and V.DoublesMovePresentation then ok,p=pcall(V.DoublesMovePresentation.sourceCameraPose,session)
elseif V.WazaHandlers then ok,p=pcall(V.WazaHandlers.cameraPose,ctx) end
if not (ok and type(p)=="table" and p.eye and p.focus and finite(p.fov)) then return nil end
if p.sourceCameraEmbeddedTransformUnsupported~=nil then return nil end
local authored=p.sourceCameraEmbeddedDecoded==true and p.sourceCameraRetailFrameExact==true
local formula=p.sourceCameraEmbedded~=true and p.sourceCameraMotionScalarExact==true and p.sourceCameraTargetResolved==true
if not (authored or formula) then return nil end
local length=0
for i=1,3 do
if not (finite(p.eye[i]) and finite(p.focus[i])) then return nil end
length=length+(p.eye[i]-p.focus[i])^2
end
if length<1e-6 then return nil end
return p,math.max(0,(tonumber(p.sourceTotal) or 60)-(tonumber(p.sourceFrame) or 0))/60
end

-- Throwing a ball at a wild Pokemon --------------------------------------------
local FILM={charge="throw",throw="throw",impact="hit",absorb="hit",fall="floor",settle="floor",shake="floor",caught="floor",breakout="out"}
local function capturePose(ctx,status)
local a=V.PlayerTrainer and call(V.PlayerTrainer,"anchor",7)
local target=ctx.arena.visualEnemy;target={target[1],6,target[2]}
a=a or {0,7,ctx.arena.visualPlayer[2]}
local ball=call(V.PlayerTrainer,"captureBallPosition",ctx)
if not (type(ball)=="table" and finite(ball[1]) and finite(ball[2]) and finite(ball[3])) then ball=target end
local dx,dz=target[1]-a[1],target[3]-a[3]
local n=math.max(.001,math.sqrt(dx*dx+dz*dz));dx,dz=dx/n,dz/n
local function eye(p,back,side,y) return {p[1]-dx*back-dz*side,y,p[3]-dz*back+dx*side} end
local film=FILM[status.phase] or "floor"
-- What is being caught, while there is something to see of it.
local prey
for actor in pairs(V.GroundShadow and V.GroundShadow.drawn or {}) do
local p=belly(actor)
if p and p[3]<0 then prey=p end
end
local u=clamp(tonumber(status.progress) or 0,0,1)
local ground={target[1],.3,target[3]}
if state.speed>2.05 then return "still",{eye=eye(ground,15,9,7),focus={ground[1],2.2,ground[3]},fov=math.rad(33)} end
if film=="throw" then
if status.phase=="charge" then return film,{eye=eye(a,5.9,7.8,8.4),focus={ball[1],ball[2],ball[3]},fov=math.rad(31)} end
return film,{eye=eye(a,7.9-n*.3*u,10,8.4),focus={ball[1]+dx*1.6,ball[2],ball[3]+dz*1.6},fov=math.rad(34)}
elseif film=="hit" then
return film,{eye=eye(target,13,-8,8.4),focus={ball[1],prey and math.min(ball[2],(ball[2]+prey[2])*.5) or ball[2],ball[3]},fov=math.rad(29)}
elseif film=="out" then
return film,{eye=eye(target,12.5,-7.5,6.9),focus={ground[1],.6+((prey and math.min(5.2,prey[2]) or 5.2)-.6)*math.min(1,u*1.6),ground[3]},fov=math.rad(31)}
end
return film,{eye=eye(ground,6.6,5.6,2.9),focus={ball[1],ball[2]+.06,ball[3]},fov=math.rad(24)}
end

-- Editing ----------------------------------------------------------------------
-- Slow battles take every cut. Fast ones only take those that will stay on screen long enough to read.
local function worthCutting(id,seconds)
if state.shot and state.shot.id==id then return true end
local known=state.verdict[id]
if known~=nil then return known end
local real=seconds/state.speed
if state.speed>1.05 then
if real<SHORTEST then state.verdict[id]=false;return false end
if state.clock-state.cutAt<SETTLE then return false end
end
state.verdict[id]=true
return true
end
local cuts=0
local function cut(shot,id,kind)
if not shot then state.verdict[id]=false;return nil end
shot.id,shot.kind=id,kind
state.shot=shot;state.kind=kind;state.cutAt=state.clock;cuts=cuts+1
return shot
end
local function toOrbit()
if state.shot then cuts=cuts+1;state.shot=nil;state.cutAt=state.clock;state.timer=CLOSE_UP_EVERY end
state.kind="orbit"
end
local function watch(ctx)
local seen=V.GroundShadow and V.GroundShadow.drawn or {}
local fainted,recalled
local opening={}
for _,row in ipairs(openings(ctx)) do
if row.actor and row.release.origin and state.opened[row]~=row.release then
state.opened[row]=row.release
if row.release.age<.4 then
state.serial=(state.serial or 0)+1
state.reveals[#state.reveals+1]={actor=row.actor,row=row,release=row.release,id="reveal:"..state.serial}
end
end
end
for _,r in ipairs(state.reveals) do if r.row then opening[r.actor]=true end end
for actor in pairs(seen) do
local was=state.known[actor]
local leaving=actor.recallAge or V.ReleasePresentation and V.ReleasePresentation.recalled[actor]
if actor.faintAge or leaving then
if type(was)~="table" then
state.serial=(state.serial or 0)+1
was={id=(actor.faintAge and "faint:" or "recall:")..state.serial};state.known[actor]=was
end
if actor.faintAge then fainted=fainted or actor else recalled=recalled or actor end
elseif was~=true then
state.known[actor]=true
if (was or state.age>.6) and not opening[actor] then
state.serial=(state.serial or 0)+1
state.reveals[#state.reveals+1]={actor=actor,id="reveal:"..state.serial}
end
end
end
for i=#state.reveals,1,-1 do
local r=state.reveals[i]
if not seen[r.actor] and not (r.row and r.row.release==r.release and r.release.age<1.2) then table.remove(state.reveals,i) end
end
return fainted,recalled
end
local function throwing()
local list={{V.PlayerTrainer,"player"},{V.Trainer,"enemy"}}
local partner=call(V.Trainer,"forBattler",3)
if partner and partner~=V.Trainer then list[3]={partner,"enemy"} end
local best
for i,row in ipairs(list) do
local s=call(row[1],"sendoutStatus")
local t=state.throws[i] or {n=0,age=math.huge};state.throws[i]=t
if s and s.active and not s.ballLanded then
if s.age<t.age then t.n=t.n+1 end
t.age=s.age
if not best or s.age<best.age then best={actor=row[1],side=row[2],age=s.age,left=math.max(0,s.duration-s.age),id="throw:"..i..":"..t.n} end
else t.age=math.huge end
end
return best
end
local function choosing(ctx)
local d=doubles(ctx)
if d then
local phase=d.core and d.core.phase
return not d.progressing and (phase=="command" or phase=="replace")
end
local b=ctx.battle
if emerald(ctx) then return ctx.choosing==true end
local screen=b and (b._view or b)
return screen and (screen.phase=="menu" or screen.phase=="moves") or false
end
-- An attack can throw a Pokemon further than its shot is wide. The camera then turns after it, only as far as it must.
local function keepInside(shot,eye,focus,fov,actor,dt)
local want=0
local p=actor and not actor.carried and (chest(actor) or belly(actor))
if p then
local ax,ay,az=focus[1]-eye[1],focus[2]-eye[2],focus[3]-eye[3]
local bx,by,bz=p[1]-eye[1],p[2]-eye[2],p[3]-eye[3]
local n=math.sqrt((ax*ax+ay*ay+az*az)*(bx*bx+by*by+bz*bz))
local angle=n>1e-6 and math.acos(clamp((ax*bx+ay*by+az*bz)/n,-1,1)) or 0
local room=fov*.3
if angle>room then want=1-room/angle end
end
local lean=shot.lean or 0
lean=lean+(want-lean)*(1-math.exp(-dt/(want>lean and .1 or .35)));shot.lean=lean
if not p or lean<.002 then return focus end
return {focus[1]+(p[1]-focus[1])*lean,focus[2]+(p[2]-focus[2])*lean,focus[3]+(p[3]-focus[3])*lean}
end
-- The battle is decided: the other trainer has the last word, beaten or not.
local LOST={lose=true,loss=true,defeat=true}
local function lastWord(ctx)
local b=ctx.battle
local result=tostring(b and b.result or ""):lower()
if result~="win" and result~="victory" and not LOST[result] then return nil end
if not call(V.Trainer,"shouldRender",ctx) then return nil end
return b.trainerSpeechIndex==2 and call(V.Trainer,"forBattler",3) or V.Trainer
end
-- The Pokemon a condition or a change of stats is showing on. The weather is everybody's.
local WEATHER={rain=true,sun=true,hail=true,sand=true}
local function affected()
local S=V.StatusEffects
local f=S and S.live[#S.live]
return f and f.actor and not WEATHER[f.name] and V.GroundShadow.drawn[f.actor] and f or nil
end
local function direct(ctx,dt)
local game=dt*state.speed
local fainted,recalled=watch(ctx)
local shot=state.shot
local catching=call(V.PlayerTrainer,"captureStatus",ctx)
if catching and catching.active then
local film,pose=capturePose(ctx,catching)
if not shot or shot.id~="capture:"..film then shot=cut({pose=pose},"capture:"..film,"capture") end
local t=1-math.exp(-game/.14);local p=shot.pose
for i=1,3 do p.eye[i]=p.eye[i]+(pose.eye[i]-p.eye[i])*t;p.focus[i]=p.focus[i]+(pose.focus[i]-p.focus[i])*t end
p.fov=p.fov+(pose.fov-p.fov)*t
return p
end
if shot and shot.kind=="capture" then toOrbit();shot=nil end
local move,left=movePose(ctx)
local id=move and "move:"..tostring(move.sourceShotId or move.sourceSerial)
-- A move's last picture stands until something else happens, and a condition taking hold is something else.
if move and left<=0 and affected(ctx) then move=nil;if shot and shot.kind=="move" then shot.hold=0 end end
if move and worthCutting(id,left) then
if not shot or shot.id~=id then shot=cut({},id,"move");state.reveals={} end
local focus=move.focus
-- A sequence may cut to its next picture without ending the shot: nothing eases across that.
local at,was=move.eye,shot.stood
if was and (at[1]-was[1])^2+(at[2]-was[2])^2+(at[3]-was[3])^2>1 then shot.look=nil;shot.lean=0 end
shot.stood={at[1],at[2],at[3]}
if move.sourceCameraEmbedded~=true then
-- These shots look at a joint, so they lean after it the way the close-ups do instead of jerking with it.
local look=shot.look or {focus[1],focus[2],focus[3]};shot.look=look
local t=1-math.exp(-game/.2)
for i=1,3 do look[i]=look[i]+(focus[i]-look[i])*t end
focus=keepInside(shot,move.eye,look,move.fov,move.sourceCameraSubject,game)
end
shot.pose={eye=move.eye,focus=focus,fov=move.fov,curve=0};shot.hold=.4
return shot.pose
elseif shot and shot.kind=="move" then
-- The hit usually follows a few frames after the attack ends; hold rather than flash the circle.
shot.hold=shot.hold-game
if shot.hold>0 and not fainted and not affected(ctx) then return shot.pose end
toOrbit();shot=nil
end
if fainted then
local id=state.known[fainted].id
local length=tonumber(call(fainted,"terminalDuration","faint")) or 1.5
if worthCutting(id,length-(tonumber(fainted.faintAge) or 0)) then
if not shot or shot.id~=id then shot=cut(closeUp(pokemon(fainted),0x40,{3,2},length),id,"faint") end
end
elseif not (shot and (shot.kind=="faint" and (shot.linger or 0)<=.35 or shot.kind=="recall" and shot.age<shot.seconds)) or lastWord(ctx) then
local throw=throwing()
if throw then
if worthCutting(throw.id,throw.left) and (not shot or shot.id~=throw.id) then
shot=cut(portrait(trainer(throw.actor,throw.side),doubles(ctx) and 0x41 or 0x50,{3,2},math.max(.5,throw.left)),throw.id,"throw")
if shot then shot.wait=.35;state.reveals={} end
end
elseif state.reveals[1] then
local r=state.reveals[1]
if not (shot and shot.id==r.id) then
if worthCutting(r.id,1.4) then
local who=r.row and ball(r.row) or pokemon(r.actor)
if who and not r.row then who.aim=function() return figure(r.actor) end;who.keep=function() return crown(r.actor),8 end end
shot=cut(closeUp(who,0x44,{3,2,0},r.row and 2.2 or 1.4),r.id,"reveal")
end
if not shot or shot.id~=r.id then
r.age=(r.age or 0)+game
if state.verdict[r.id]==false or r.age>1 then table.remove(state.reveals,1) end
end
elseif shot.age>=((state.reveals[2] or affected(ctx)) and (r.row and 1.3 or .72) or shot.seconds) then table.remove(state.reveals,1) end
elseif not recalled and affected(ctx) then
local f=affected(ctx)
if worthCutting(f.serial,2) and (not shot or shot.id~=f.serial) then
local who=pokemon(f.actor)
-- What takes a Pokemon down a notch gathers well above its head.
if who and f.name:match("_down$") then
local C=V.CurrentSpriteModels
local unit=C and C.sourceOwnerUnit and C:sourceOwnerUnit(f.actor,{positionType=1,flags=0}) or 1
who.keep=function()
local r=f.actor.rootPosition
if r then return {r[1]*UNIT,(r[2]+22*unit)*UNIT,r[3]*UNIT},14 end
end
end
shot=cut(closeUp(who,0x40,{3,2},3),f.serial,"status")
end
elseif recalled and worthCutting(state.known[recalled].id,1.4) then
if not shot or shot.id~=state.known[recalled].id then
shot=cut(closeUp(pokemon(recalled),0x40,{3},1.5),state.known[recalled].id,"recall")
end
else
local loser=lastWord(ctx)
if loser and not (shot and shot.id=="speech:"..tostring(loser)) then
local who=trainer(loser,"enemy")
-- Beaten trainers bend over, so look at them a little lower.
if who and not LOST[tostring(ctx.battle.result):lower()] then
local tall=tonumber(call(loser,"battleHeight")) or 6.9
who.aim=function() return call(loser,"cameraCenter",tall*.54) or call(loser,"anchor",tall*.54) end
end
shot=cut(portrait(who,0x44,{3,2},6),"speech:"..tostring(loser),"speech")
end
end
end
shot=state.shot
if shot then
follow(shot,shot.kind=="waiting" and dt or game)
local over=shot.age>=shot.seconds
if shot.kind=="throw" then over=shot.age>=shot.seconds+shot.wait
elseif shot.kind=="speech" then over=not lastWord(ctx)
elseif shot.kind=="faint" then
-- Nothing left to see once it is gone but the floor it stood on.
if fainted then over=false else shot.linger=(shot.linger or 0)+game;over=shot.linger>.6 end
elseif shot.kind=="status" then
local f=affected(ctx)
if f and f.serial==shot.id then over=false else shot.linger=(shot.linger or 0)+game;over=shot.linger>.35 end
elseif shot.kind=="reveal" then
over=not (state.reveals[1] and state.reveals[1].id==shot.id)
if over and (shot.linger or 0)<1.2 and expecting(ctx) then shot.linger=(shot.linger or 0)+game;over=false end
elseif shot.kind=="waiting" then over=over or not choosing(ctx) end
-- With the battle under way the next cut is seldom far off: better straight to it than a blink of the circle between.
if over and not choosing(ctx) and (shot.rest or 0)<.5 then shot.rest=(shot.rest or 0)+dt;over=false end
if not over then return closePose(shot) end
toOrbit()
end
-- Every three seconds or so of waiting, a coin toss decides whether to look at someone.
local free=V.FreeLookCamera and V.FreeLookCamera.state.active
if choosing(ctx) and not free then
state.timer=state.timer-dt
if state.timer<=0 then
state.timer=CLOSE_UP_EVERY
if random()<=.5 then
local cast=trainers(ctx)
for actor in pairs(V.GroundShadow.drawn) do cast[#cast+1]=pokemon(actor) end
local who;local tries=0
repeat who=cast[random(math.max(1,#cast))];tries=tries+1 until not who or #cast<2 or who.key~=state.lastOwner or tries>12
if who then
state.lastOwner=who.key
state.serial=(state.serial or 0)+1
if cut((who.trainer and portrait or closeUp)(who,4,MOTIONS),"waiting:"..state.serial,"waiting") then return closePose(state.shot) end
end
end
end
else state.timer=CLOSE_UP_EVERY end
if not free then
if state.speed>2.05 and not choosing(ctx) then
-- A fast turn is over before a cut is worth it, so it is watched from where everybody fits in.
if state.frame>90 and state.frame<orbitLength()-90 then state.frame=0 end
else state.frame=(state.frame+dt*30)%orbitLength() end
end
return orbit(ctx.arena,state.frame)
end

-- Colosseum's picture is 1.28 wide. Wider windows show more to the sides; narrower ones keep that width.
local function fit(ctx,pose)
local size=ctx.services and ctx.services.renderSize
local w,h=size and tonumber(size.width),size and tonumber(size.height)
if not (w and h and h>0) then w,h=love.graphics.getDimensions() end
local aspect=w/math.max(1,h)
if aspect<ASPECT then pose.fov=math.min(2.4,2*math.atan(math.tan(pose.fov*.5)*ASPECT/aspect)) end
return pose
end
local function copy(p) return {eye={p.eye[1],p.eye[2],p.eye[3]},focus={p.focus[1],p.focus[2],p.focus[3]},fov=p.fov,curve=0} end
function C:still(ctx) return fit(ctx,orbit(ctx and ctx.arena,0)) end
function C:begin(ctx)
reset();state.battle=ctx and ctx.battle
end
function C:pose(ctx)
local now=love.timer.getTime()
local dt=clamp(now-(state.at or now),0,.1)
state.at=now;state.clock=state.clock+dt;state.age=(state.age or 0)+dt
state.speed=math.max(1,V.BattleTempo and V.BattleTempo.presentationRate(ctx.game) or 1)
if not ctx.arena then return nil end
local ok,pose=pcall(direct,ctx,dt)
if not ok then
if state.error~=pose then state.error=pose;V.mod.log.warn("battle camera: %s",tostring(pose)) end
state.shot=nil;state.kind="orbit";pose=orbit(ctx.arena,state.frame)
end
return fit(ctx,copy(pose))
end
-- The opening of a boss battle: once round the floor, then both trainers in turn.
function C:opening(ctx,progress)
local now=love.timer.getTime()
local dt=clamp(now-(state.at or now),0,.1)
state.at=now;state.clock=state.clock+dt
local side=progress>=.34 and progress<.90 and (progress<.63 and "enemy" or "player") or nil
local id=side and "opening:"..side
if id and not (state.shot and state.shot.id==id) then
cut(closeUp(trainer(side=="enemy" and V.Trainer or V.PlayerTrainer,side),0x44,{2,0,3},4),id,"opening")
elseif not id then toOrbit() end
if state.shot then follow(state.shot,dt);return fit(ctx,closePose(state.shot)) end
state.frame=(state.frame+dt*30)%orbitLength()
return fit(ctx,orbit(ctx.arena,state.frame))
end
-- Free look may go anywhere above the floor and inside the stage.
function C:guardFree(pose,arena)
local safe=arena and arena.camera and arena.camera.safe or {}
local grid=arena and arena.grid
local reach=math.min(tonumber(safe.maxEyeRadius) or math.huge,160*UNIT*(grid and grid.floor or 1)*1.15)
local e,f=pose.eye,pose.focus
f[2]=clamp(f[2],.75,30);e[2]=clamp(e[2],1.6,75*UNIT*(grid and grid.floor or 1)*1.4)
local r=math.sqrt(e[1]^2+e[3]^2)
if r>reach then e[1],e[3]=e[1]*reach/r,e[3]*reach/r end
return pose
end
function C:finish() reset() end
function C:cuts() return cuts end
function C:status()
return {director="colosseum",shot=state.kind,id=state.shot and state.shot.id or nil,frame=state.frame,
speed=state.speed,authoredCircle=V.StageLight and V.StageLight.orbit()~=nil,error=state.error}
end
-- The camera provider contract other mods call us through.
function C:shot(ctx,_,_,base,arena)
if not (ctx and (ctx.arena or arena)) then return base end
ctx.arena=ctx.arena or arena
return self:pose(ctx) or base
end
function C:update() end
function C:event() end
return C
