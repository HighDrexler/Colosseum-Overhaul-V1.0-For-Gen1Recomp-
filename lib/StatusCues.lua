-- When a condition or a change of stats shows in the older games' battles: a change just before the line that
-- tells of it, a turn's suffering just after.
local V=...
local req=V.engineRequire or require
local C={version=1,said=setmetatable({},{__mode="k"})}
local function side(value) return V.BattleSides and V.BattleSides.value and V.BattleSides.value(value) or value end
local function play(s,who,name)
local S=V.StatusEffects
s.cue=name and S and S.play(s.context,who,name) or nil
return s.cue~=nil
end
local function holding(s)
if s.cue then
if V.StatusEffects.holding(s.cue) then return true end
s.cue=nil
end
local after=s.cueAfter
if after then s.cueAfter=nil;return play(s,after.side,after.name) end
return false
end
local function mixed(changes)
local hue,up
for name in pairs(changes) do
local h,direction=name:match("^(%a+)_(%a+)$")
if hue and h~=hue then h="gray" end
hue=h;up=up or direction
end
return hue and hue.."_"..up or nil
end

local LINES={
BecameConfusedText={name="confusion",before=true,target=true},
FastAsleepText={name="sleep"},FrozenSolidText={name="freeze"},FullyParalyzedText={name="paralysis"},
IsConfusedText={name="confusion"},InLoveWithText={name="attraction"},
HurtByCurseText={hurt="curse"},HasANightmareText={hurt="nightmare"},
}
local HURT={ANIM_PSN="poison",ANIM_BRN="burn",ANIM_SAP="seed",ANIM_IN_NIGHTMARE="nightmare",ANIM_HIT_CONFUSION="hurt"}
-- The condition the battle has told of so far, which can be behind the one it has already worked out.
function C.shown(s,view,who)
if view.shownStatus then return view.shownStatus[who] or nil end
local b=view[who]
if type(b)~="table" then return nil end
local seen=s and s.cueSeen and s.cueSeen[b]
if seen then return seen.status end
return b.shownStatus or nil
end
function C.install()
local ok,B=pcall(req,"src.battle.gen2.Battle")
if not ok or type(B)~="table" or type(B.romText)~="function" or B.romText==C.romText then return end
local inner=B.romText
C.romText=function(self,label,user,target,...)
local text=inner(self,label,user,target,...)
local line=LINES[label]
if line and type(text)=="string" then
local rows=C.said[self];if not rows then rows={};C.said[self]=rows end
rows[text]={line=line,side=self:sideOf(line.target and target or user or target)}
end
return text
end
B.romText=C.romText
end
local function weatherOf(s,battle,text)
if not s.weatherLines then
s.weatherLines={}
local ok,E=pcall(req,"src.battle.gen2.Effects")
for _,weather in ipairs({"rain","sun","sandstorm"}) do
local good,line=pcall(function() return ok and E.weatherText(battle.data,"turn",weather) end)
if good and line then s.weatherLines[line]=weather end
end
end
return s.weatherLines[text] or V.AbilityWeather and V.AbilityWeather.told[text]
end
local function sceneOff(view)
local options=view.game and view.game.options
return options and options.battleScene==false
end
function C.gen2(s,view)
if holding(s) then return true end
local event=view.queue and view.queue[1]
if type(event)~="table" or event.__cbeCue or sceneOff(view) then return false end
event.__cbeCue=true
local S=V.StatusEffects
local battle=view.battle or view
local who=side(event.side)
if event.kind=="stage" then
-- One move that changes several stats shows one effect for them all.
local up=(tonumber(event.stages) or 0)>0;local changes={}
for _,e in ipairs(view.queue) do
if e.kind=="stage" then
if side(e.side)~=who or ((tonumber(e.stages) or 0)>0)~=up then break end
local name=S.statName(e.stat,e.stages);if name then changes[name]=true end
e.__cbeCue=true
elseif e.kind~="text-pause" and e.kind~="message" then break end
end
return play(s,who,mixed(changes))
elseif event.kind=="status" then return event.status and play(s,who,S.conditionName(event.status)) or false
elseif event.kind=="damage" then
local name=HURT[event.anim]
if name=="poison" then
local mon=view.activeMon and view:activeMon(who)
if mon and mon.status=="toxic" then name="toxic" end
elseif name=="nightmare" then name=s.cueHurt or name
elseif event.animMove then
local def=battle.data and battle.data.moves and battle.data.moves[event.animMove]
name=def and tonumber(def.index)
end
s.cueHurt=nil
if name and play(s,who,name) then event.anim=false;event.animMove=nil;return true end
return false
end
local said=event.text and C.said[battle] and C.said[battle][event.text]
if said then
if said.line.hurt then s.cueHurt=said.line.hurt
elseif said.line.before then return play(s,said.side,said.line.name)
else s.cueAfter={side=said.side,name=said.line.name} end
elseif event.kind=="message" and event.text then
local weather=weatherOf(s,battle,event.text)
if weather then s.cueAfter={side="player",name=S.conditionName(weather)} end
end
return false
end

-- Generation 1 applies a change the moment before it writes about it, so what differs from the last line is new.
local STATS={attack=1,defense=2,speed=3,special=4,accuracy=5,evasion=6}
local function plain(text) return (tostring(text or ""):gsub("{.-}",""):gsub("%s+$","")) end
local function snapshot(b)
local stages={};for stat in pairs(STATS) do stages[stat]=tonumber((b.stages or {})[stat]) or 0 end
return {stages=stages,status=b.mon and b.mon.status or nil,confused=b.confusedTurns~=nil,def=b.def}
end
local function displayName(view,b)
local ok,R=pcall(req,"src.battle.EffectRegistry")
return ok and R.displayName and R.displayName(view.data,b) or b.name
end
local function told(s,view,b,text)
local seen=s.cueSeen[b];local now=snapshot(b)
-- Haze and Transform rewrite the stages without a line for each.
if now.def~=seen.def or text==view:romLine("_StatusChangesEliminatedText") then seen.def,seen.stages=now.def,now.stages end
local name=b.name and text:find(b.name,1,true) and b.name
if now.status and now.status~=seen.status and name then
seen.status=now.status
return V.StatusEffects.conditionName(b.toxicCounter and now.status=="PSN" and "toxic" or now.status)
end
if not now.status then seen.status=nil end
if now.confused~=seen.confused then
if not now.confused then seen.confused=false
elseif text==view:romLine("_BecameConfusedText",displayName(view,b)) then seen.confused=true;return "confusion" end
end
local changes,any={},false
for stat,index in pairs(STATS) do
local change=now.stages[stat]-seen.stages[stat]
if change~=0 and name and text:find(plain(view:romLine("StatModTextStrings."..index)),1,true) then
seen.stages[stat]=now.stages[stat]
local effect=V.StatusEffects.statName(stat,change);if effect then changes[effect]=true;any=true end
end
end
return any and mixed(changes) or nil
end
-- Double battles write all their lines at once, so the effects are written in among them.
local D={};D.__index=D
function C.doubles(adapter)
return setmetatable({adapter=adapter,cueSeen=setmetatable({},{__mode="k"})},D)
end
function D:cue(slot,name,up)
local core=self.adapter.core
if not (core and slot and slot.mon and name) or sceneOff(self.adapter.screen or {}) then return end
if up~=nil then
local last=self.stat
if last and last.serial==core.eventSerial and last.event.battlerId==slot.battlerId and last.up==up then
last.changes[name]=true;last.event.name=mixed(last.changes);return
end
end
local event={kind="cue",slot=slot.id,battlerId=slot.battlerId,mon=slot.mon,name=name,duration=0,automatic=true,continued=true}
core:enqueue(event)
self.stat=up~=nil and {event=event,up=up,changes={[name]=true}} or nil
end
-- Generation 2 tells what happens event by event.
function D:event(event)
local A=self.adapter;local core,k=A.core,A.k
if not core then return end
local S=V.StatusEffects
local slot=core.slots[event.side]
local kind=event.kind
if kind=="stage" then
self:cue(slot,S.statName(event.stat,event.stages),(tonumber(event.stages) or 0)>0)
A:message(event.text)
if self.stat then self.stat.serial=core.eventSerial end
elseif kind=="status" then
if event.status then self:cue(slot,S.conditionName(event.status)) end
core:showStatus(slot);A:message(event.text)
elseif kind=="heal" then core:settle()
elseif kind=="damage" then
local name=HURT[event.anim]
if name=="poison" and slot and slot.mon and slot.mon.status=="toxic" then name="toxic"
elseif name=="nightmare" then name=self.hurt or name
elseif event.animMove then
local def=A:moveDef(event.animMove);name=def and tonumber(def.index)
end
self.hurt=nil
self:cue(slot,name);core:settle()
elseif kind=="message" or kind=="weather" then
local said=event.text and C.said[k] and C.said[k][event.text]
local line=said and said.line
if line and line.before then self:cue(core.slots[said.side],line.name) end
A:message(event.text)
if line then
if line.hurt then self.hurt=line.hurt elseif not line.before then self:cue(core.slots[said.side],line.name) end
elseif kind=="message" and event.text then
local weather=weatherOf(self,k,event.text)
if weather then self:cue(core:aliveSlots("player")[1] or core:aliveSlots()[1],S.conditionName(weather)) end
end
end
end
-- Generation 1 only writes lines.
function D:line(text)
local A=self.adapter;local core,k=A.core,A.k
local active=core:aliveSlots()
for _,slot in ipairs(active) do
local b=slot.battler
if b and not self.cueSeen[b] then self.cueSeen[b]=snapshot(b)
elseif b then
local name=told(self,k,b,text)
if name then core:showStatus(slot);self:cue(slot,name) end
end
end
core:message(text)
local after=self.after
if after then self.after=nil;self:cue(after.slot,after.name) end
local weather=V.AbilityWeather and V.AbilityWeather.told[text]
if weather then self:cue(active[1],V.StatusEffects.conditionName(weather)) end
for _,slot in ipairs(active) do
local status=slot.mon.status
if status=="PAR" and text==k:romLine("_FullyParalyzedText",displayName(k,slot.battler)) then self:cue(slot,"paralysis")
elseif status=="FRZ" and text==k:romLine("_IsFrozenText",displayName(k,slot.battler)) then self:cue(slot,"freeze") end
end
end
function D:meet(battler) if type(battler)=="table" then self.cueSeen[battler]=snapshot(battler) end end
local PINNED={SLP_ANIM="sleep",SLP_PLAYER_ANIM="sleep",CONF_ANIM="confusion",CONF_PLAYER_ANIM="confusion"}
-- The rules ask for a sleeper's effect just before its line on one side and just after it on the other.
function D:row(name)
local slot=self.adapter.acting
local effect=PINNED[name] or name=="POUND" and "hurt"
if not effect or not slot then return end
if name=="SLP_PLAYER_ANIM" then self.after={slot=slot,name=effect} else self:cue(slot,effect) end
end
function C.gen1(s,view)
s.cueSeen=s.cueSeen or setmetatable({},{__mode="k"})
local pair={player=view.player,enemy=view.enemy}
for _,b in pairs(pair) do if type(b)=="table" and not s.cueSeen[b] then s.cueSeen[b]=snapshot(b) end end
if view.current then return false end
if holding(s) then return true end
local row=view.queue and view.queue[1]
if type(row)~="table" or row.__cbeCue then return false end
if view.animationsOn and not view:animationsOn() then return false end
if row.anim then
local who=row.attackerIsPlayer and "player" or "enemy"
local foe=who=="player" and "enemy" or "player"
local name=PINNED[row.anim]
if row.anim=="SLP_PLAYER_ANIM" and type(view.queue[2])=="table" and view.queue[2].text and not view.queue[2].__cbeCue then
view.queue[1],view.queue[2]=view.queue[2],row
return false
elseif row.anim=="BURN_PSN_ANIM" then
local b=pair[who];local status=b and b.mon and b.mon.status
name=V.StatusEffects.conditionName(b and b.toxicCounter and "toxic" or status)
elseif row.anim=="ABSORB" and row.__cbeSeed then name="seed";who=foe
elseif row.anim=="POUND" and s.cueHurt then name="hurt";who=foe end
row.__cbeCue=true;s.cueHurt=nil
if name and play(s,who,name) then table.remove(view.queue,1);return true end
return false
end
if not row.text then return false end
row.__cbeCue=true
local weather=V.AbilityWeather and V.AbilityWeather.told[row.text]
if weather then s.cueAfter={side="player",name=V.StatusEffects.conditionName(weather)};return false end
s.cueHurt=row.text==view:romLine("_HurtItselfText") or nil
for who,b in pairs(pair) do
if type(b)=="table" and b.mon and s.cueSeen[b] then
local name=told(s,view,b,row.text)
if name then return play(s,who,name) end
local status=b.mon.status
if status=="PAR" and row.text==view:romLine("_FullyParalyzedText",displayName(view,b)) then s.cueAfter={side=who,name="paralysis"}
elseif status=="FRZ" and row.text==view:romLine("_IsFrozenText",displayName(view,b)) then s.cueAfter={side=who,name="freeze"} end
end
end
return false
end
function C.installGen1(BattleState)
if type(BattleState.residualSeedFor)~="function" or BattleState.residualSeedFor==C.seedFor then return end
local inner=BattleState.residualSeedFor
C.seedFor=function(self,...)
local known={};for _,row in ipairs(self.queue or {}) do known[row]=true end
local result=inner(self,...)
for _,row in ipairs(self.queue or {}) do if row.anim=="ABSORB" and not known[row] then row.__cbeSeed=true end end
return result
end
BattleState.residualSeedFor=C.seedFor
end
return C
