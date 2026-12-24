local V=...
local req=V.engineRequire or require
local C={version=2}

local function pack(...) return {n=select('#',...),...} end
local unpack=table.unpack or unpack
function C.scoped(fn,...)
C.depth=(C.depth or 0)+1
local result=pack(pcall(fn,...))
C.depth=C.depth-1
if not result[1] then error(result[2],0) end
return unpack(result,2,result.n)
end
function C.release() C.battleSession=nil;C.liveSession=nil end
function C.markBattle(st,number)
if st then st.cbeMtBattleChallenge=true;st.cbeMtBattleNumber=number end
end

local function data() return V.Gen3Runtime.data(V.Gen3Runtime.game or V.mod.game) end
local function nativeSession() return V.Gen3Runtime.session(V.Gen3Runtime.game or V.mod.game) end
local function wallet() return V.MtBattleBattlePoints.state(V.Gen3MtBattle.owner()) end
local function persist() return V.Gen3MtBattle.persist() end
local function footer(text) if V.Gen3UI.menu then V.Gen3UI.menu.footer=text end end

function C.open(back) return V.Gen3MtBattleHub.open(back) end
-- From a page of its own back to the hub page underneath, or to wherever the player came from.
local function leave()
if V.Gen3MtBattleHub.active() then return V.Gen3UI.close(true) end
return (C.after or V.Gen3UI.close)()
end

local function rewarded(pending)
local s=nativeSession()
local function match(mon) return type(mon)=='table' and mon.personality==pending.personality and mon.otId==pending.otId end
for _,mon in ipairs(s.party or {}) do if match(mon) then return mon end end
for _,box in pairs(s.storage and s.storage.boxes or {}) do
for _,mon in pairs(type(box)=='table' and box.mons or {}) do if match(mon) then return mon end end
end
end
-- Moves and evolutions that came with bank XP, one Pokemon after the other. Unanswered ones wait in the save.
function C.rewardChoices(after)
if after then C.after=after end
local queue=data().pendingXP
local pending=type(queue)=='table' and queue[1]
if not pending then return leave() end
local P=req('src.core.game3.pokemon');local mon=rewarded(pending)
local function settled() table.remove(queue,1);persist();return C.rewardChoices() end
if not mon then return settled() end
local row=pending.moves and pending.moves[pending.index]
if row then
local function nextMove() pending.index=pending.index+1;persist();C.rewardChoices() end
if P.knowsMove(mon,row.moveId) then return nextMove() end
if P.moveSlotCount(mon)<4 then P.teachMove(mon,row.moveId);return nextMove() end
local choices={}
for slot=1,4 do
if not P.isHmMove(mon.moves[slot]) then
choices[#choices+1]={label='REPLACE '..P.moveName(mon.moves[slot]),run=function() P.replaceMove(mon,slot,row.moveId);nextMove() end}
end
end
choices[#choices+1]={label='DO NOT LEARN',run=nextMove}
return V.Gen3UI.show(P.displayMonName(mon)..' / LEARN '..P.moveName(row.moveId)..'?',choices,'B: DECIDE LATER',leave)
end
local target=#(pending.levels or {})>0 and req('src.core.game3.evolution').levelTarget(mon,nativeSession())
if not target then return settled() end
V.Gen3UI.show('EVOLVE '..P.displayMonName(mon)..'?',{
{label='BEGIN EVOLUTION',run=function()
local s=nativeSession()
V.Gen3UI.close();req('src.ui.game3.start_menu').close(true)
req('src.ui.game3.evolution_scene').start(mon,target,{session=s,bag=s.bag,canStop=true,isBattle=false,
onDone=function() table.remove(queue,1);persist();C.after=nil;C.rewardChoices() end})
end},
{label='KEEP CURRENT FORM',run=settled},
},'B: DECIDE LATER',leave)
end

-- XP left in the bank of the earlier Gen 3 challenge stays spendable here.
function C.xp()
local d=data();if #(d.pendingXP or {})>0 then return C.rewardChoices() end
local rows={};local P=req('src.core.game3.pokemon');local owner=V.Gen3MtBattle.owner();V.Gen3MtBattle.refresh(owner)
for _,row in ipairs(owner.save.party) do
if not row.isEgg and row.level<100 then
rows[#rows+1]={label=row.name..' L'..row.level,run=function()
local choices={}
for _,amount in ipairs({1000,5000,d.xpBank or 0}) do
amount=math.min(amount,d.xpBank or 0)
if amount>0 then choices[#choices+1]={label='GIVE '..amount..' XP',run=function()
local reward=V.Gen3MtBattle.commitXP(row,amount)
d.xpBank=math.max(0,(d.xpBank or 0)-(reward.gained or 0));persist();C.xp()
end} end
end
choices[#choices+1]={label='BACK',run=C.xp}
V.Gen3UI.show('XP / '..P.displayMonName(row.native),choices,'BANKED BEFORE THE LAST UPDATE',C.xp)
end}
end
end
rows[#rows+1]={label='BACK',run=C.shop}
V.Gen3UI.show('XP BANK / '..tostring(d.xpBank or 0),rows,'CHOOSE A PARTY POKEMON',C.shop)
end

local OFFERS={{id=68,cost=10},{id=69,cost=8},{id=200,cost=24}}
function C.shop()
local rows={};local d=data();local Items=req('src.core.game3.items_data')
rows[1]={label='CHALLENGE BAG REWARDS',run=function() V.MtBattleHubScreens.pushBPScreen(V.Gen3MtBattle.owner());V.Gen3UI.close(true) end}
for _,offer in ipairs(OFFERS) do
rows[#rows+1]={label=tostring(Items.displayName(offer.id)):upper()..'  '..offer.cost..' BP',run=function()
local s=nativeSession();local Bag=req('src.core.game3.bag');local w=wallet()
if w.balance<offer.cost then return footer('NOT ENOUGH BP') end
if not Bag.canAdd(s.bag,offer.id,1) then return footer('BAG IS FULL') end
if not Bag.add(s.bag,offer.id,1) then return footer('BAG IS FULL') end
w.balance=w.balance-offer.cost;w.lifetimeSpent=w.lifetimeSpent+offer.cost
if not persist() then
w.balance=w.balance+offer.cost;w.lifetimeSpent=w.lifetimeSpent-offer.cost;Bag.remove(s.bag,offer.id,1)
return footer('SAVE FAILED - NOTHING SPENT')
end
C.shop()
end}
end
if (d.xpBank or 0)>0 then rows[#rows+1]={label='DISTRIBUTE OLD XP BANK  '..d.xpBank,run=C.xp} end
if #(d.pendingXP or {})>0 then rows[#rows+1]={label='UNDECIDED MOVES / EVOLUTIONS  '..#d.pendingXP,run=function() C.rewardChoices() end} end
rows[#rows+1]={label='BACK',run=leave}
V.Gen3UI.show('BP REWARDS / '..tostring(wallet().balance)..' BP',rows,'ITEMS GO TO YOUR OWN BAG',leave)
end

function C.install()
if C.installed then return true end
local Runtime=req('src.core.game3.runtime');local original=Runtime.getSession
Runtime.getSession=function()
if C.battleSession and (C.depth or 0)>0 then return C.battleSession end
return original()
end
local Engine=req('src.core.game3.battle.engine')
local nativeBadge=Engine.hasBadge
Engine.hasBadge=function(st,n,...)
if st and st.cbeMtBattleChallenge==true and C.battleSession then
if n==8 then return true end
if n==3 then return false end
end
return nativeBadge(st,n,...)
end
C.installed=true;return true
end
function C.status()
local d=data();local run=d and d.mtBattleChallenge
return {active=type(run)=='table' and run.active==true or false,fight=type(run)=='table' and run.currentFight or nil,
total=type(run)=='table' and run.totalFights or nil,inBattle=V.Gen3MtBattle.current~=nil,saveError=C.saveError}
end
return C
