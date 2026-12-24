local V=...
local req=V.engineRequire or require
local M={LEVEL=50}

-- Mt. Battle is one set of rules for every game. This is the FireRed, LeafGreen, Ruby, Sapphire and Emerald side of it:
-- it hands the shared rules a party, boxes, species and moves in the shape they know, and plays their fights natively.
local STORED={mtBattleChallenge=true,mtBattleRecords=true,mtBattleBP=true,mtBattleCustomTeams=true}
local BAG={FULL_RESTORE=19,HYPER_POTION=21,FULL_HEAL=23,REVIVE=24,ETHER=34,ELIXER=36}

local function P() return req('src.core.game3.pokemon') end
local function battle() return req('src.core.game3.battle.init') end
local function host() return V.Gen3Runtime.game or V.mod.game end
local function store() return V.Gen3Runtime.data(host()) end

local function copy(value,seen)
if type(value)~='table' then return value end
seen=seen or {};if seen[value] then return seen[value] end
local out={};seen[value]=out
for k,v in pairs(value) do out[k]=copy(v,seen) end
return out
end

local function log(text)
local out=V.mod and V.mod.log
if out and type(out.warn)=='function' then pcall(out.warn,out,'%s','Mt. Battle: '..tostring(text)) end
end

-- Species under the names every game shares, moves under their own numbers, both from the cartridge.
local view
function M.data()
local native=P()
if view and view.names==native._names and native._names then return view.data end
if not native._names then native.install(native._cache) end
local T=V.MtBattleBattleData.types;local Names=V.ColosseumDexNames
local moves,machines,items={},{},{}
for id=1,354 do
local row=native.battleMove(id);local kind=row and T.TYPE_NAMES[tonumber(row.type)]
if kind then
moves[id]={id=id,index=id,name=native.moveName(id),type=kind,category=T.TYPE_CATEGORY[kind],
power=tonumber(row.power) or 0,accuracy=tonumber(row.accuracy) or 0,pp=tonumber(row.pp) or 5,colosseumMoveId=id}
end
end
for index=0,57 do
local item=289+index;local move=native.moveFromTmItem(item);local hidden=index>=50
machines[index]=move
if move then
local number=hidden and index-49 or index+1;local kind=hidden and 'HM' or 'TM'
items[item]={id=item,name=('%s%02d'):format(kind,number),machine={move=move,kind=kind,number=number}}
end
end
local pokemon,ids={},{}
for dex=1,386 do
local id,species=Names[dex],native.speciesFromNational(dex)
local base=species and native.stats(species)
if type(id)=='string' and base then
local kinds,seen={},{}
for _,raw in ipairs(native.types(species)) do
local kind=T.TYPE_NAMES[tonumber(raw)]
if kind and not seen[kind] then seen[kind]=true;kinds[#kinds+1]=kind end
end
local first,learnset,tmhm={},{},{}
for _,entry in ipairs(native.learnset(species)) do
local level,move=tonumber(entry.level or entry[1]) or 1,tonumber(entry.move or entry[2])
if move and moves[move] then
learnset[#learnset+1]={level=level,move=move}
if level<=1 then first[#first+1]=move end
end
end
for index=0,57 do
if machines[index] and native.canLearnTmIndex(species,index) then tmhm[#tmhm+1]=machines[index] end
end
local meta=native.speciesMeta(species) or {}
pokemon[id]={id=id,name=native.name(species),dex=dex,nationalDex=dex,native=species,types=kinds,
baseStats={hp=base.hp,attack=base.atk or base.attack,defense=base.def or base.defense,speed=base.spe or base.speed,
specialAttack=base.spa or base.spAtk,specialDefense=base.spd or base.spDef,special=base.spa or base.spAtk},
level1Moves=first,learnset=learnset,levelMoves=learnset,tmhm=tmhm,evolutions={},
catchRate=meta.catchRate,baseExp=meta.expYield,__cbeMtBattleSource=true,__cbeMtBattleDex=dex}
ids[#ids+1]=id
end
end
local types={}
for kind,category in pairs(T.TYPE_CATEGORY) do types[kind]={id=kind,name=kind=='PSYCHIC_TYPE' and 'PSYCHIC' or kind,category=category} end
local data={pokemon=pokemon,moves=moves,items=items,types=types,trainers={},
type_chart={generation=3,types=types,matchups=T.TYPE_ROWS}}
view={names=native._names,data=data,eligible=ids}
return data
end
function M.eligible() M.data();return view.eligible end
function M.itemName(id)
local ok,info=pcall(req('src.core.game3.items_data').info,id)
return ok and info and info.name or nil
end

function M.speciesId(mon)
local native=P();local species=native.speciesOf(mon);local dex=species and native.national(species)
return dex and V.ColosseumDexNames[dex] or nil
end

local function ppUps(mon,slot,base)
if type(mon.ppBonusesPacked)=='number' then return math.floor(mon.ppBonusesPacked/4^(slot-1))%4 end
local cap=tonumber(mon.maxPp and mon.maxPp[slot]) or base
local step=math.floor(base/5)
return step>0 and math.max(0,math.min(3,math.floor((cap-base)/step))) or 0
end

-- One Pokemon as the shared rules see it; `native` stays the cartridge's own record.
function M.wrap(mon)
if type(mon)~='table' then return nil end
local native=P();local id=M.speciesId(mon)
if not id then return nil end
local moves={}
for slot=1,4 do
local move=tonumber(native.moveIdAt(mon,slot))
if move and move>0 and native.battleMove(move) then
local base=native.movePp(move);local ups=ppUps(mon,slot,base);local cap=base+ups*math.floor(base/5)
moves[#moves+1]={id=move,pp=math.max(0,math.min(cap,tonumber(mon.pp and mon.pp[slot]) or cap)),ppUps=ups,maxPp=cap,maxPP=cap}
end
end
local own=native.name(native.speciesOf(mon));local shown=native.displayMonName(mon)
return {species=id,name=shown,nickname=shown~=own and shown or nil,level=tonumber(mon.level) or 1,moves=moves,
isEgg=native.isEgg(mon) and true or nil,shiny=native.isShiny(mon) or nil,
hp=tonumber(mon.hp),maxHp=tonumber(mon.maxHp),status=mon.status~=0 and mon.status or nil,
stats={hp=mon.maxHp,attack=mon.attack,defense=mon.defense,speed=mon.speed,specialAttack=mon.spAtk,specialDefense=mon.spDef},native=mon}
end

-- A level 50 copy that never touches the Pokemon it came from.
function M.clone(row,level)
local source=row and row.native
if type(source)~='table' then return nil end
local native=P();local mon=copy(source)
mon.species=native.speciesOf(mon);mon.speciesId=mon.species;mon.speciesNumbering='internal'
mon.level=level or M.LEVEL;mon.exp=req('src.core.game3.battle.experience').expForLevel(mon,mon.level)
mon.hp=nil;mon.status=nil;mon.sleep=nil;mon.sleepTurns=nil
native.applyStats(mon);mon.hp=mon.maxHp
return M.wrap(mon)
end

local function hash(...)
local out=5381
for _,value in ipairs({...}) do
local key=tostring(value)
for i=1,#key do out=(out*131+key:byte(i))%2147483647 end
end
return out
end

-- A rental or an opponent, made from its species, its individual values and four moves.
function M.build(id,level,dvs,moves,opts)
opts=opts or {};dvs=dvs or {}
local def=M.data().pokemon[id];if not def then return nil end
local native=P();local species=def.native
local seed=hash(id,dvs.attack,dvs.defense,dvs.speed,dvs.special,opts.slot)
local pid=(seed%80000000)*25+(tonumber(opts.nature) or math.floor(seed/7)%25)
local function iv(n) return math.max(0,math.min(31,math.floor(tonumber(n) or 7)*2+1)) end
local hp=dvs.hp or ((dvs.attack or 0)%2)*8+((dvs.defense or 0)%2)*4+((dvs.speed or 0)%2)*2+(dvs.special or 0)%2
local mon={species=species,speciesId=species,speciesNumbering='internal',level=level or M.LEVEL,
personality=pid,otId=47231,otSecretId=121,friendship=255,happiness=255,
ivs={hp=iv(hp),atk=iv(dvs.attack),def=iv(dvs.defense),spe=iv(dvs.speed),spa=iv(dvs.special),spd=iv(dvs.special)},
evs={hp=0,atk=0,def=0,spa=0,spd=0,spe=0},ability=native.abilityId(species,pid),gender=native.gender(species,pid),
nature=native.natureId(pid),isShiny=opts.shiny==true,moves={},pp={},maxPp={}}
for _,row in ipairs(moves or {}) do
local move=tonumber(type(row)=='table' and row.id or row)
if move and native.battleMove(move) and #mon.moves<4 then
local n=#mon.moves+1;mon.moves[n]=move;mon.pp[n]=native.movePp(move);mon.maxPp[n]=mon.pp[n]
end
end
if #mon.moves==0 then return nil end
mon.exp=req('src.core.game3.battle.experience').expForLevel(mon,mon.level)
native.applyStats(mon);mon.hp=mon.maxHp
if opts.item then mon.item=opts.item;mon.heldItem=opts.item end
return M.wrap(mon)
end

-- Writes what the shared rules decided (moves, PP, health, status) into the cartridge's record.
local function bake(row)
local mon=row.native;local packed=0
mon.moves={};mon.pp={};mon.maxPp={}
for slot,move in ipairs(row.moves) do
local cap=math.max(0,math.floor(tonumber(move.maxPp) or P().movePp(move.id)))
mon.moves[slot]=move.id;mon.maxPp[slot]=cap
mon.pp[slot]=math.max(0,math.min(cap,math.floor(tonumber(move.pp) or cap)))
packed=packed+math.max(0,math.min(3,math.floor(tonumber(move.ppUps) or 0)))*4^(slot-1)
end
mon.ppBonusesPacked=packed;mon.ppBonuses=nil;mon.ppBonus=nil;mon.ppUp=nil
mon.hp=math.max(0,math.min(mon.maxHp,math.floor(tonumber(row.hp) or mon.maxHp)))
mon.status=row.status
return mon
end

-- One stand-in game per loaded save. The four stored tables live in the mod's own save data.
local owners=setmetatable({},{__mode='k'})
function M.owner()
local game=host();local session=V.Gen3Runtime.session(game)
if not (game and session and store()) then return nil end
local owner=owners[session]
if owner and owner.cbeHost==game then return owner end
V.Gen3Runtime.prefs(game)
local prefs=setmetatable({arena='mt_battle_summit',doubleBattlesEnabled=true,arenasEnabled=true},
{__index=function(_,key) return store().prefs[key] end,__newindex=function(_,key,value) store().prefs[key]=value end})
local save=setmetatable({generation=3,party={},boxes={},colosseumBattle=prefs},{
__index=function(_,key) if STORED[key] then return store()[key] end end,
__newindex=function(self,key,value) if STORED[key] then store()[key]=value else rawset(self,key,value) end end})
owner=setmetatable({cbeHost=game,cbeSession=session,save=save,stack=V.Gen3MtBattleHub.stack(),
writeSave=M.persist,cbeShowInfo=function(text,done) return V.Gen3MtBattleHub.info(owner,text,done) end,
cbeLobbyMusic=function() return V.Gen3Audio.lobby() end,cbeRewards=function() return V.Gen3Challenge.shop() end,cbeFieldMusic=function(reason) return M.left(reason) end},
{__index=function(self,key) if key=='data' then return M.data() end;return self.cbeHost[key] end})
owner.stack.owner=owner;owners[session]=owner
M.migrate(owner)
return owner
end

-- The party and boxes as they are now. Called whenever a hub page is about to look at them.
function M.refresh(owner)
local session=V.Gen3Runtime.session(host());local save=owner.save
save.party={};save.boxes={}
for i,mon in ipairs(session.party or {}) do save.party[i]=M.wrap(mon) or {isEgg=true,moves={}} end
local boxes=session.storage and session.storage.boxes
for box=1,14 do
local rows={};local mons=boxes and boxes[box] and boxes[box].mons
for slot=1,30 do if mons and mons[slot] then rows[slot]=M.wrap(mons[slot]) end end
save.boxes[box]=rows
end
return owner
end

function M.persist()
local game=host()
if not (game and game.saveGame) or battle().isActive() then return false end
local ok,written=pcall(game.saveGame,game)
V.Gen3Challenge.saveError=not ok and tostring(written) or (written==false and 'Host save unavailable' or nil)
return ok and written~=false
end

-- The mod's hub has closed and the player is back in the field.
function M.left(reason)
V.Gen3Audio.leaveLobby()
if reason=='challenge-complete' and #(store().pendingXP or {})>0 then V.Gen3Challenge.rewardChoices(V.Gen3UI.close) end
return true
end

local AI={{'CHECK_BAD_MOVE',1},{'TRY_TO_FAINT',10},{'CHECK_VIABILITY',30},{'HP_AWARE',60}}
local HABITS={aggressive={'TRY_TO_FAINT','PREFER_STRONGEST_MOVE'},technical={'CHECK_VIABILITY','HP_AWARE'},
defensive={'CHECK_VIABILITY'},disruptive={'CHECK_VIABILITY'},setup={'SETUP_FIRST_TURN'},unpredictable={'RISKY'}}
function M.aiFlags(encounter,session)
local Profile=req('src.core.game3.battle.profile');local profile=Profile.get(session)
local index=tonumber(encounter.difficultyFightIndex or encounter.fightIndex) or 1
local names,seen={},{}
local function add(name)
if not seen[name] and profile.aiFlagBits[name] then seen[name]=true;names[#names+1]=name end
end
for _,row in ipairs(AI) do if encounter.isAreaLeader or index>=row[2] then add(row[1]) end end
if index>=10 then for _,name in ipairs(HABITS[encounter.personality] or {}) do add(name) end end
return Profile.aiFlags(profile,names)
end

local function challengeSession(live,party,run)
local out={}
for key,value in pairs(live) do if key~='party' and key~='bag' and key~='modData' then out[key]=copy(value) end end
local Bag=req('src.core.game3.bag');local bag=Bag.new()
for id,item in pairs(BAG) do
local count=math.floor(tonumber(run.bag[id]) or 0)
if count>0 then Bag.add(bag,item,count) end
end
out.party=party;out.bag=bag;out.money=0;out.modData={}
return out,bag
end

-- Watches one fight for what the records, the no-faint bonus and the adapting opponents need.
local function observe(current)
local Events=req('src.mods.Runtime').events;local T=V.MoveTactics;local moves=M.data().moves
local record,summary=current.record,{moveTypes={},switches=0,statusMovesUsed=0,setupMovesUsed=0}
record.__cbeMtBattleKOTracking=true
record.__cbeMtBattlePlayerKnockouts={};record.__cbeMtBattleEnemyKnockouts={}
current.summary=summary;current.stops={}
local function on(name,run)
current.stops[#current.stops+1]=Events:on(name,function(event)
if M.current==current and type(event)=='table' and (current.state==nil or event.battle==current.state) then run(event) end
end,0,'mtbattle-gen3')
end
on('battle.fainted',function(event)
local mon=event.battler and event.battler.mon;local row=mon and M.wrap(mon)
if not row then return end
local mine=event.sideName=='player'
local list=mine and record.__cbeMtBattlePlayerKnockouts or record.__cbeMtBattleEnemyKnockouts
list[#list+1]={species=row.species,nickname=mine and row.nickname or nil,partyIndex=event.battler.partyIndex}
end)
on('battle.move_used',function(event)
if event.side~='player' or event.isCalled then return end
local def=moves[tonumber(event.moveNum)];if not def then return end
if not summary.leadSpecies and event.user and event.user.mon then summary.leadSpecies=M.speciesId(event.user.mon) end
summary.moveTypes[def.type]=(summary.moveTypes[def.type] or 0)+1
if T.group(def,def.id) then summary.statusMovesUsed=summary.statusMovesUsed+1 end
if T.isSetup(def,def.id) then summary.setupMovesUsed=summary.setupMovesUsed+1 end
end)
on('battle.battler_switched',function(event) if event.sideName=='player' then summary.switches=summary.switches+1 end end)
end
local function stopObserving(current)
for _,stop in ipairs(current.stops or {}) do pcall(stop) end
current.stops=nil
end

local function finished(current,result,state)
if M.current~=current then return end
M.current=nil;M.confirm=nil;stopObserving(current)
V.Gen3Challenge.release();V.Gen3Runtime.finish('challenge completed')
local Fade=req('src.ui.game3.fade');Fade.begin(Fade.MODE.FROM_BLACK,1)
if current.suspended then return end
local owner,record,run=current.owner,current.record,current.run
local Bag=req('src.core.game3.bag')
for id,item in pairs(BAG) do run.bag[id]=Bag.get(current.bag,item) end
local party=state and state.playerParty or current.party
for i=1,6 do record.playerParty[i]=party[i] and M.wrap(party[i]) or nil end
local won=result=='win'
local rows=current.encounter.rows
if won then current.summary.winConditionSpecies=rows[#rows] and rows[#rows].species end
V.MtBattlePlayerBehaviorTracker.recordFight(run,current.summary)
M.refresh(owner)
local flow=V.MtBattlePostBattleFlow
local ok,why=flow.onBattleEnded({battle=record,result=won and 'win' or 'lose'})
if not ok then log('result not recorded: '..tostring(why)) end
local shown,detail=flow.pump(owner)
if not shown then
log('no page after the fight: '..tostring(detail));V.Gen3UI.close();req('src.core.game3.audio').restoreMapSong()
end
end

function M.launch(owner,run,encounter,restoreFinale)
local B=battle();if B.isActive() then return nil,'Battle already active' end
local data=M.data()
local clones,why=V.MtBattleLevelClone.playerParty(owner,3,M.LEVEL,data,run.rosterSource,run.rosterSnapshot)
if not clones then return nil,why end
V.MtBattleBattleLauncher.applyPersistentTeamState(owner,clones,data)
local party,able={},false
for i,row in ipairs(clones) do party[i]=bake(row);able=able or party[i].hp>0 end
if not able then return nil,'No Pokemon is able to battle' end
local foes={}
for i,row in ipairs(encounter.rows) do
local built=M.build(row.species,M.LEVEL,row.dvs,row.moves,{nature=row.nature,item=row.item,shiny=row.shiny,slot=i})
if not built then return nil,'opponent slot '..i..' is unavailable' end
foes[i]=built.native
end
local live=V.Gen3Runtime.session(host())
local session,bag=challengeSession(live,party,run)
local identity=encounter.identity or {}
local trainer={class=0,className=identity.title or 'MT. BATTLE TRAINER',name=identity.name or 'MT. BATTLE',pic=0}
local GameVersion=req('src.core.GameVersion')
local hoenn=GameVersion.layout and GameVersion.layout(GameVersion.get())=='rse'
local facility
if not hoenn then
local tower=req('src.core.game3.trainer_tower').pack()
for id in pairs(tower and tower.facilityClassTrainerClass or {}) do if not facility or id<facility then facility=id end end
if facility==nil then return nil,'Native trainer tower data unavailable' end
end
local number=encounter.fightIndex
local record={cbeMtBattleLevelLock=true,cbeMtBattleChallenge=true,game=owner,data=data,playerParty={},
__cbeMtBattleRestoreFinalePrefs=restoreFinale}
V.MtBattleBattlePoints.bindBattle(owner,record,encounter)
local current={owner=owner,run=run,encounter=encounter,record=record,party=party,bag=bag}
V.MtBattleHubStage.endSession('battle-launch');V.Gen3UI.close();req('src.ui.game3.start_menu').close(true)
M.current=current;observe(current)
V.Gen3Challenge.liveSession=live;V.Gen3Challenge.battleSession=session
local called,ok,detail=pcall(B.start,{playerParty=party,foeParty=foes,foe={party=foes,trainerClass=facility},session=session,
double=true,wild=false,trainerTower=not hoenn,battleTower=true,frontierTrainer=hoenn and trainer or nil,
trainerName=trainer.name,trainerClassName=trainer.className,trainerPicId=0,aiFlags=M.aiFlags(encounter,live),
cbeMtBattleNumber=number,cbeKeepFormat=true,
onDone=function(result,state) finished(current,result,state) end})
if not called or not ok then
M.current=nil;stopObserving(current)
B._onDone=nil;B.reset();V.Gen3Challenge.release()
return nil,not called and ok or detail
end
current.state=B.getState()
if current.state then
V.Gen3Challenge.markBattle(current.state,number)
current.state.cbeMtBattleSummitVariation=encounter.summitVariation
current.state.cbeAiSkill=1
end
return record
end

-- START while choosing a move offers to put the climb down, exactly as in the other games.
local function choosing()
local B=battle();local U=req('src.core.game3.battle.ui')
return B._phase=='command' and U._mode=='menu' and not B._pendingEnd and not (U.dialogPending and U.dialogPending())
end
local function suspend(current)
local owner,run=current.owner,current.run;local S=V.MtBattleSaveState
S.restoreBag(owner);current.suspended=true
local restore=current.record.__cbeMtBattleRestoreFinalePrefs
if type(restore)=='function' then pcall(restore) end
battle().abort('run')
req('src.core.game3.audio').restoreMapSong()
if not S.pauseSession(owner,M.persist) then
run.suspended=true
V.Gen3MtBattleHub.info(owner,'YOUR RUN IS PAUSED BUT THE GAME COULD NOT BE SAVED.\nSAVE FROM THE MENU BEFORE YOU QUIT.')
end
return true
end
-- True while the question is on screen, so the fight underneath waits for the answer.
function M.pumpBattle(input)
local current=M.current;if not current then return false end
if M.confirm then
local top=current.owner.stack:top()
if top and input then current.owner.input=input;top:update(0) end
if current.owner.stack:top()==nil then M.confirm=nil end
return true
end
if not (input and input.wasPressed and input:wasPressed('start') and choosing()) then return false end
current.owner.stack.quiet=true
M.confirm=V.MtBattleHubScreens.pushSuspendRunConfirm(current.owner,{fight=current.run.currentFight,totalFights=current.run.totalFights,
onConfirm=function() current.owner.stack.quiet=nil;M.confirm=nil;return suspend(current) end,
onCancel=function() current.owner.stack.quiet=nil;M.confirm=nil end})
return true
end
function M.drawBattle()
if not (M.current and M.confirm) then return false end
return V.Gen3MtBattleHub.drawTop(M.current.owner)
end

function M.previewXP(row,amount)
local native=copy(row.native)
local reward=req('src.core.game3.battle.experience').apply(native,amount)
local after=M.wrap(native)
return {fromLevel=row.level,toLevel=reward.toLevel or native.level,fromStats=row.stats,toStats=after and after.stats or row.stats}
end
function M.commitXP(row,amount)
local mon=row.native;local native=P();local session=V.Gen3Runtime.session(host())
local reward=req('src.core.game3.battle.experience').apply(mon,amount)
for _=1,#reward.levels do
native.adjustFriendship(mon,native.FRIENDSHIP_EVENT_GROW_LEVEL,{mapSec=native.currentMapSec(session)})
end
if #reward.levels>0 then
local d=store();if type(d.pendingXP)~='table' or d.pendingXP.personality then d.pendingXP={d.pendingXP} end
d.pendingXP[#d.pendingXP+1]={personality=mon.personality,otId=mon.otId,index=1,levels=reward.levels,
moves=req('src.core.game3.battle.learn_move').movesForLevels(mon,reward.levels)}
end
for key,value in pairs(M.wrap(mon) or {}) do row[key]=value end
return reward
end
function M.experience(def)
local id=def and def.native
return id and req('src.core.game3.battle.experience').gainFor(id,M.LEVEL,{trainer=true}) or 0
end

-- Progress from the earlier Gen 3 challenge, which kept its own format: carried over once.
function M.migrate(owner)
local d=store();if d.mtbSchema==1 then return end
d.mtbSchema=1
local S=V.MtBattleSaveState
if type(d.pendingXP)=='table' and d.pendingXP.personality then d.pendingXP={d.pendingXP} end
local points=math.floor(tonumber(d.bp) or 0)
if points>0 then
local wallet=V.MtBattleBattlePoints.state(owner)
wallet.balance=wallet.balance+points;wallet.lifetimeEarned=wallet.lifetimeEarned+points
end
d.bp=nil
local function rows(team)
local out={}
for i=1,6 do
local row=type(team)=='table' and M.wrap(team[i])
if not row or #row.moves==0 then return nil end
out[i]={source='custom',species=row.species,moves=row.moves,mon=row}
end
return out
end
for _,team in ipairs(type(d.customTeams)=='table' and d.customTeams or {}) do
local six=rows(team);if six then S.saveCustomTeam(owner,six) end
end
d.customTeams=nil
local old=type(d.records)=='table' and d.records or {}
local records=V.MtBattleRecordsManager.state(owner)
records.clears=math.max(records.clears or 0,tonumber(old.clears) or 0)
records.bestStreak=math.max(records.bestStreak or 0,tonumber(old.best) or 0)
d.records=nil
local run=d.challenge;d.challenge=nil
local six=type(run)=='table' and (run.status=='ready' or run.status=='in_battle' or run.status=='lost' and (run.continues or 0)>0) and rows(run.team)
if six then
local ok,why=pcall(function()
local state=V.MtBattleRunController.beginChallenge(owner,3,six,nil,nil,{totalFights=run.total==10 and 10 or 100})
state.masterSeed=tonumber(run.seed) or state.masterSeed
state.currentFight=math.max(1,math.min(state.totalFights,math.floor(tonumber(run.floor) or 1)))
state.fightsWon=state.currentFight-1;state.bpAwardedThrough=state.fightsWon
state.continuesUsed=math.max(0,math.min(1,1-(tonumber(run.continues) or 1)))
state.suspended=true
end)
if not ok then S.reset(owner);log('old run could not be carried over: '..tostring(why)) end
end
end
M.copy=copy
return M
