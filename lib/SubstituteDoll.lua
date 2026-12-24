-- The doll that stands in front of a Pokemon behind a substitute: the disc has a model for it, next to the Pokemon.
-- The Pokemon keeps its own actor, with everything that happens to it; while the doll is out, that actor only lends it
-- its place (`understudy`). To attack, the Pokemon steps out from behind it for as long as its move lasts.
local V=...
local D={version=1,DEX=900,MOVE=164}
local BODY={cbeModel=D.DEX,mon={species="SUBSTITUTE",moves={}}}
local CUE,PATIENCE=1.5,4

-- Whether the battle has a substitute standing for this fighter, in whichever way its engine keeps count.
function D.up(b)
if not b then return false end
if b.presentation then return b.presentation.substitute==true end
if b.substituteHP then return (tonumber(b.substituteHP) or 0)>0 and not b.substitutePending end
local state=b.volatile or b.mon and b.mon.volatile
return type(state)=="table" and (tonumber(state.substitute) or 0)>0
end
local function knows(b)
local moves=b.moves or b.mon and b.mon.moves
for _,slot in pairs(type(moves)=="table" and moves or {}) do
local id=type(slot)=="table" and (slot.id or slot.moveId or slot.index or slot.move) or slot
if id==D.MOVE or id=="SUBSTITUTE" then return true end
end
return false
end
function D.resident()
local A=V.PokemonActors
return A and A.peek and A.peek("battle-status",D.DEX,"normal").resident==true or false
end
function D.request(ctx,battle,side,priority)
pcall(V.PokemonActors.queueBattlePrewarm,battle and battle.game and battle or {game=ctx and ctx.game},side,BODY,priority)
end
local function acquire(s,ctx,battle,side)
local A=V.PokemonActors
local ok,doll=pcall(A.acquireCached,"cbe",D.DEX,"normal",
{context=ctx,battler=BODY,side=side,noSource=true,allowStorageBattleBody=true})
if ok and doll then
pcall(doll.spawn,doll,1);pcall(doll.idle,doll)
s.doll=doll;return
end
D.request(ctx,battle,side,s.up)
end
-- Once a frame for every Pokemon on the field. `cued`: its move is setting the doll up right now; `busy`: a move of its own is playing.
function D.step(ctx,battle,side,actor,b,dt,cued,busy)
if not (actor and b) then return end
local s=actor.dollState
local up=D.up(b)
if not s then
if not (up or cued) then
if actor.dollKnown==nil then actor.dollKnown=knows(b) end
if not actor.dollKnown then return end
end
-- One that comes in behind a substitute has had it all along.
s={up=up,cue=0,wait=0,retry=0};actor.dollState=s
end
dt=dt or 0
s.cue=cued and CUE or math.max(0,s.cue-dt)
if not up then s.up=false;s.wait=0
elseif not s.up then
-- Two of the engines keep count ahead of the pictures; the third says itself when the doll is to be seen.
s.wait=s.wait+(busy and 0 or dt)
if s.cue>0 or b.presentation or s.wait>=PATIENCE then s.up=true end
end
if not s.doll then
s.retry=s.retry-dt
if s.retry<=0 then s.retry=.2;acquire(s,ctx,battle,side) end
end
local doll=s.doll
if not doll then actor.understudy=nil;return end
local gone=actor.state=="faint" or actor.state=="recall" or actor.state=="removal" or actor.pendingFaint or actor.pendingRecall
local want=s.cue>0 or s.up and not (busy or actor.action or actor.pendingAttack)
-- The blow that breaks it is still to be seen on it.
if not up and actor.understudy and doll.hitAge then want=true end
actor.understudy=want and not gone and doll or nil
pcall(doll.update,doll,dt)
end
return D
