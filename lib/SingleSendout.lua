local V=...

-- Sending out a Pokemon: the trainer throws, the ball lands and opens, the Pokemon grows out of the
-- light, and only then does the game carry on with its cry. Single battles keep one entry a side,
-- Generation 3 one for each battler.
local S={version=2,sides={}}
local ORDER={"player","enemy",0,1,2,3}

local REVEAL,GROW,DONE=50/60,.32,2.65
-- The next line or menu waits for a finished Pokemon, not a white outline.
local SETTLED=REVEAL+GROW+.3

-- Nothing here may keep a battle waiting: past this the game goes on without us.
local LIMIT=5

local function call(o,m,...)
if not (o and type(o[m])=="function") then return nil end
local ok,a,b=pcall(o[m],o,...)
if ok then return a,b end
end

local function trainer(side) return side=="player" and V.PlayerTrainer or V.Trainer end

local function actorOf(side)
local record=V.CurrentSpriteModels and V.CurrentSpriteModels.stadiumActors and V.CurrentSpriteModels.stadiumActors[side]
return record and record.actor or nil
end

local function drop(side)
local rec=S.sides[side]
if not rec then return end
S.sides[side]=nil
local throwing=false
for _,other in pairs(S.sides) do if other.trainer==rec.trainer and not other.openAge then throwing=true end end
if rec.trainer and not throwing then call(rec.trainer,"clearSendoutTarget") end
if rec.row.release and V.ReleasePresentation then
rec.row.actor=rec.row.actor or rec.actorOf()
pcall(V.ReleasePresentation.finish,rec.world,rec.row)
end
end

-- "own" lets a battle with its own actors say who throws, for which Pokemon, and where it will stand.
function S.begin(context,side,mon,own)
if not (context and (own or V.CurrentSpriteModels and V.CurrentSpriteModels.mode=="stadium")) then return false end
own=own or {key=side}
local key=own.key
local arena=context.arena or {}
local here,there=arena[side],arena[side=="player" and "enemy" or "player"]
if not (here and there and tonumber(here[1]) and tonumber(there[1])) then return false end
drop(key)
-- Single battles note where the Pokemon stand in model units; the trainers work in arena units.
local k=math.max(.08,tonumber(arena.figureScale) or .38)
local x,z=here[1]*k,here[2]*k
local dx,dz=there[1]*k-x,there[2]*k-z
if own.anchor then x,z,dx,dz=unpack(own.anchor) end
local who=own.trainer or trainer(side)
local actor=own.actor or function() return actorOf(side) end
local entry,lead
if V.ReleasePresentation then entry,lead=V.ReleasePresentation.entry(context,mon,actor(),{x,z,dx,dz},who) end
entry=entry or {x,(context.groundY or 0)+3.85,z}
entry.ball=V.ReleasePresentation and V.ReleasePresentation.ballKey(mon)
local duration=call(who,"beginSendout",entry,{dx,dz})
if not duration then return false end
S.sides[key]={side=side,trainer=who,age=0,lead=lead or 0,world={context=context},scale=0,
actorOf=actor,waiting=own.waiting,pinned=own.pinned,
row={slot=own.slot or (side=="player" and "player-left" or "enemy-left"),mon=mon,visible=true,anchor={x,z,dx,dz}}}
return true
end

-- True while the game should wait for the throw and the opening ball.
function S.holding(side)
local rec=S.sides[side]
return rec~=nil and not rec.revealed and rec.age<LIMIT
end

function S.opened(side)
local rec=S.sides[side]
return rec==nil or rec.openAge~=nil
end

function S.settling(side)
local rec=S.sides[side]
return rec~=nil and rec.age<LIMIT and (rec.openAge or 0)<SETTLED
end
function S.pending()
for _,rec in pairs(S.sides) do if not rec.openAge then return true end end
return false
end
-- The disc's own ball sound is playing for this one.
function S.sounding(side)
local rec=S.sides[side]
return rec~=nil and rec.row.release~=nil and not rec.row.release.error
end
-- In full colour, and looked at for a moment.
function S.shown(side)
local rec=S.sides[side]
return rec==nil or (rec.openAge or 0)>=1.65
end
function S.active(side) return S.sides[side]~=nil end

function S.scale(side)
local rec=S.sides[side]
return rec and rec.scale or nil
end

function S.update(context,dt)
for _,side in ipairs(ORDER) do
local rec=S.sides[side]
if rec then
local TP=V.TrainerPerformance
local step=TP and TP.presentationDt and TP.presentationDt(context,dt) or (tonumber(dt) or 0)
rec.world.context=context;rec.age=rec.age+step
local row=rec.row;row.actor=rec.actorOf()
if not rec.openAge then
local status=call(rec.trainer,"sendoutStatus")
if not (status and status.active) or status.ballLanded or rec.age>=LIMIT then
rec.openAge=rec.lead
call(rec.trainer,"markBallOpened")
if V.ReleasePresentation then
local ok=pcall(V.ReleasePresentation.begin,rec.world,row)
if ok and row.release then row.release.cryPlayed=true;row.release.age=rec.lead end
end
end
elseif rec.openAge+step>=REVEAL and not rec.revealed and rec.waiting and rec.age<LIMIT and rec.waiting() then
rec.openAge=math.max(rec.openAge,REVEAL-1e-3)
else rec.openAge=rec.openAge+step end
if rec.openAge then
rec.scale=math.max(0,math.min(1,(rec.openAge-REVEAL)/GROW))
rec.revealed=rec.openAge>=REVEAL
if V.ReleasePresentation and row.release then pcall(V.ReleasePresentation.update,rec.world,row,step) end
if rec.openAge>=DONE then
if not (rec.pinned and rec.pinned()) then drop(side)
elseif row.release then pcall(V.ReleasePresentation.finish,rec.world,row) end
end
end
end
end
end

function S.rows()
local list={}
for _,side in ipairs(ORDER) do
local rec=S.sides[side]
if rec and rec.row.release then list[#list+1]=rec.row end
end
return list
end

function S.draw(context)
local list=S.rows()
if list[1] and V.ReleasePresentation then pcall(V.ReleasePresentation.draw,{actorOrder=list},context) end
return list[1]~=nil
end

function S.finish() for _,side in ipairs(ORDER) do drop(side) end end

return S
