-- Gen 1 / Gen 2 battle -> BattleHUD view.
--
-- `battle` is either the native Gen 1 BattleState or the Gen 2 presentation
-- proxy; both expose the same fields by the time they reach this file. The
-- services in T own the engine lookups, so this stays a pure translation.
local T=...
local A={version=1}
-- The handheld menus are stored column-first (FIGHT, PKMN / ITEM, RUN). The
-- shared box follows Emerald (FIGHT, BAG / POKéMON, RUN): the same grid with
-- the two middle cells exchanged.
local SLOT={1,3,2,4}
local LABELS={'FIGHT','BAG','POKéMON','RUN'}
local SAFARI={'SNAG','BAIT','ROCK','RUN'}
A.owners=setmetatable({}, {__mode='k'})
function A.commandSlot(index) return SLOT[index or 1] or 1 end

local function card(game,battle,b,side)
local mon=b.mon or {}
local hp,max=T.shownHP(b),T.maxHP(b)
local gender=b.gender or mon.gender
local level=side=='player' and battle.shownLevel or mon.level
return {side=side,row=0,name=T.name(b),gender=gender,level=level or mon.level or '?',
hp=hp,max=max,ratio=hp/max,exp=side=='player' and T.exp(game,b,battle) or nil,
status=T.status(b),types=T.types(game,b),mon=mon,
caught=side=='enemy' and T.caught(game,battle,b) and true or false}
end
function A.balls(party)
if type(party)~='table' or #party==0 then return nil end
local out={}
for i=1,6 do
local mon=party[i];if type(mon)=='table' and mon.mon then mon=mon.mon end
out[i]=mon and not mon.isEgg and ((tonumber(mon.hp) or 0)>0 and 1 or 0) or false
end
return out
end
local function join(lines)
local out={}
for _,line in ipairs(lines or {}) do out[#out+1]=T.clean(line) end
return table.concat(out,'\n')
end
function A.message(battle)
local shown,full=join(T.shownLines(battle)),join(T.fullLines(battle))
if full=='' then full=shown end
if full=='' then return nil end
return {text=shown,source=full,
waiting=(battle.msgWaiting or battle.msgPrompt or (battle.current and battle.current.done)) and true or false}
end
function A.moves(battle)
local b=battle.player;local rows={}
for i=1,4 do
local mv=b.curMoves[i]
if mv then
local pp,max=T.movePP(battle,mv)
rows[i]={name=T.moveName(battle,mv),type=T.moveType(battle,mv),pp=pp,max=max,
enabled=pp>0 and b.disabledSlot~=i}
end
end
return {rows=rows,index=battle.moveIndex or 1,swap=battle.moveSwapIndex,
label=battle.choosingForget and 'FORGET' or battle.moveSwapIndex and 'SWAP' or nil}
end
function A.build(game,battle)
local safari=T.safari(battle)
local view={cards={},party={player=not safari and A.balls(T.party(battle,'player')) or nil,
enemy=A.balls(T.party(battle,'enemy'))}}
if battle.player and not safari and not battle.showPlayerBack then
view.cards[#view.cards+1]=card(game,battle,battle.player,'player')
end
if battle.enemy and not battle.showEnemyTrainer and not battle.enemySendingOut then
view.cards[#view.cards+1]=card(game,battle,battle.enemy,'enemy')
end
if safari then
view.status={left='SAFARI ZONE',right=('SAFARI BALLS  %d     STEPS  %d'):format(
math.max(0,tonumber(safari.balls) or 0),math.max(0,tonumber(safari.steps) or 0))}
end
if battle.phase=='menu' then
view.mode='menu'
view.menu=safari and {labels=SAFARI,index=battle.menuIndex or 1}
or {labels=LABELS,index=SLOT[battle.menuIndex or 1]}
elseif battle.phase=='moveSelect' and battle.player and battle.player.curMoves then
view.mode='moves';view.moves=A.moves(battle)
elseif battle.phase=='messages' then
view.message=A.message(battle)
view.mode=view.message and 'message' or nil
end
return view
end

-- The shared box is the transpose of the handheld one, so while it is on
-- screen the D-pad axes are exchanged before the engine reads them. The swap
-- lives for exactly one native update and never touches A/B/START/SELECT.
local AXES={up='left',left='up',down='right',right='down'}
function A.owned(state,on) A.owners[state]=on and true or nil end
function A.withMenuInput(state,update,...)
local input=state and state.game and state.game.input
local pressed=input and input.pressed
if not (A.owners[state] and state.phase=='menu' and type(pressed)=='table')
or T.safari(state) then return update(state,...) end
local up,down,left,right=pressed.up,pressed.down,pressed.left,pressed.right
if not (up or down or left or right) then return update(state,...) end
pressed.up,pressed.left,pressed.down,pressed.right=left,up,right,down
local result={pcall(update,state,...)}
-- A handler may have consumed the frame's input; only put back what is still there.
if input.pressed==pressed then pressed.up,pressed.down,pressed.left,pressed.right=up,down,left,right end
if not result[1] then error(result[2],0) end
return unpack(result,2)
end
A.AXES=AXES
return A
