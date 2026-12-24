local C={}
-- Colosseum's battle grid, in its own units: fighters 40 from the centre, trainers 65, partners 30 to either side.
local UNIT=6.90/16.101305
local SPREAD={[-2]=.875,[-1]=.875,[1]=1.4,[2]=1.8,[3]=2.75}
local FLOOR={[1]=1.1,[2]=1.2,[3]=1.4}
C.UNIT=UNIT
-- Big Pokemon push everyone further apart and the stage grows with them; `class` is the largest size class on the field.
function C.grid(class,double,from,t)
class=tonumber(class) or 0
local spread,floor=SPREAD[class] or 1,FLOOR[class] or 1
if from then spread=from.spread+(spread-from.spread)*t;floor=from.floor+(floor-from.floor)*t end
local r=UNIT*spread
local side=double and 0 or -8*r
return {class=class,double=double==true,floor=floor,spread=spread,lane=30*r,
pokemon={player={0,40*r},enemy={0,-40*r}},trainers={player={side,65*r},enemy={side,-65*r}}}
end

local runtimeSelected=nil

local pendingSelected=nil
local boundBattle=nil
local boundSelected=nil
local boundResolved=nil
local lastRandomResolved=nil
local primedRandom=nil

local DEFINITIONS={
cherry_blossom={
id="cherry_blossom",label="CHERRY BLOSSOM GROVE",cache="assets/cbe/cherry_blossom/scene.lua",ready=true,packaged=true,
stageScale=UNIT,stageYaw=math.pi*.5,sceneRadiusRaw=1300,maxGroupSpanRaw=2900,vertexRadiusRaw=1290,
figureScale=UNIT,
trainerScale={player=.425,enemy=.205},
camera={side=55,back=16,height=12.5,lookX=0,lookY=7.5,frameH=49,shotHeightScale=.72,
safe={minRadius=28,maxRadius=116.6,minY=7,maxY=32.57,maxPitch=20,minPitch=-9,minFov=31,maxFov=54}},
backdrop={top={.52,.72,.79},bottom={.89,.91,.86}},profile="cherry_blossom",crowd="none",
},
water={
id="water",label="WATER COLOSSEUM",cache="cache/M1_water_cache.lua",ready=true,
stageScale=UNIT,stageYaw=math.pi*.5,sceneRadiusRaw=1100,maxGroupSpanRaw=2600,vertexRadiusRaw=1050,
figureScale=UNIT,trainerScale={player=0.425,enemy=0.205},
camera={side=54,back=13,height=27,lookX=0,lookY=6.1,frameH=47,safe={minRadius=26,maxRadius=130.3,minY=6.5,maxY=66.85,maxPitch=31,minPitch=-10,minFov=31,maxFov=53}},
backdrop={top={0.025,0.075,0.145},bottom={0.13,0.25,0.34}},profile="water",crowd="source-hsd-exact",
},
open_water={
id="open_water",label="ORRE OPEN SEA",cache="cache/open_water_cache.lua",ready=true,

stageScale=UNIT,stageYaw=0,sceneRadiusRaw=6400,maxGroupSpanRaw=13200,vertexRadiusRaw=6300,
figureScale=UNIT,
trainerScale={player=0.425,enemy=0.205},
camera={side=61,back=18,height=25.5,lookX=0,lookY=5.7,frameH=50,
safe={minRadius=29,maxRadius=150.8,minY=7,maxY=66.85,maxPitch=29,minPitch=-10,minFov=31,maxFov=54}},
backdrop={top={0.008,0.026,0.082},bottom={0.145,0.245,0.335}},profile="open_water",crowd="none",
},
orre_colosseum={
id="orre_colosseum",label="ORRE COLOSSEUM",cache="cache/orre_colosseum_cache.lua",ready=true,
stageScale=UNIT,stageYaw=math.pi*.5,sceneRadiusRaw=3200,maxGroupSpanRaw=7200,vertexRadiusRaw=3100,
figureScale=UNIT,trainerScale={player=0.405,enemy=0.198},

camera={side=46,back=14,height=23,lookX=0,lookY=7.0,frameH=50,shotRadiusScale=0.82,
safe={minRadius=28,maxRadius=94.27,minY=7.0,maxY=61.7,maxPitch=29,minPitch=-9,minFov=31,maxFov=52}},
backdrop={top={0.10,0.31,0.63},bottom={0.72,0.84,0.93}},profile="orre",crowd="source-hsd-exact",preserveSourceShell=true,
},
cipher_lab_underground={
id="cipher_lab_underground",label="CIPHER LAB UNDERGROUND",cache="cache/D1_labo_B1_bf_cache.lua",ready=true,
stageScale=UNIT,stageYaw=math.pi*.5,sceneRadiusRaw=1800,maxGroupSpanRaw=4000,vertexRadiusRaw=1750,
figureScale=UNIT,
trainerScale={player=.415,enemy=.202},
camera={side=38,back=12,height=13,lookX=0,lookY=5.2,frameH=34,
safe={minRadius=24,maxRadius=73.7,minY=6,maxY=30.85,maxPitch=17,minPitch=-7,minFov=34,maxFov=50}},
backdrop={top={.025,.04,.055},bottom={.045,.06,.07}},profile="cipher_lab",crowd="none",
},
relic_chamber={
id="relic_chamber",label="RELIC CHAMBER",cache="cache/M3_shrine_1F_bf_cache.lua",ready=true,

stageScale=UNIT,stageYaw=math.pi*.5,sceneRadiusRaw=7800,maxGroupSpanRaw=20000,vertexRadiusRaw=7400,
figureScale=UNIT,trainerScale={player=0.415,enemy=0.202},
camera={side=34,back=8,height=10.8,lookX=0,lookY=5.15,frameH=29.5,shotRadiusScale=0.60,shotHeightScale=0.42,
safe={minRadius=23,maxRadius=61.7,minY=6.6,maxY=23.14,maxPitch=11.5,minPitch=-5.5,minFov=34,maxFov=48,minFocusY=4.5,maxFocusY=6.3}},

backdrop={top={0.16,0.36,0.62},bottom={0.70,0.78,0.58}},profile="relic",crowd="none",
preserveSourceShell=true,sourceShellOnly=true,worldShell="source",
},
relic_cave={
id="relic_cave",label="RELIC CAVE",cache="cache/M3_cave_1F_1_bf_cache.lua",ready=true,
stageScale=UNIT,stageYaw=math.pi*.5,sceneRadiusRaw=2800,maxGroupSpanRaw=6800,vertexRadiusRaw=2700,
figureScale=UNIT,trainerScale={player=0.415,enemy=0.202},
camera={side=52,back=15,height=23,lookX=0,lookY=5.7,frameH=47,safe={minRadius=26,maxRadius=123.4,minY=6.0,maxY=59.99,maxPitch=29,minPitch=-10,minFov=31,maxFov=51}},
backdrop={top={0.025,0.050,0.030},bottom={0.13,0.12,0.075}},profile="relic_cave",crowd="none",
},
outskirts={
id="outskirts",label="OUTSKIRTS",cache="cache/S1_out_bf_cache.lua",ready=true,

stageScale=UNIT,stageYaw=math.pi*.5,sceneRadiusRaw=16000,maxGroupSpanRaw=42000,vertexRadiusRaw=15000,
figureScale=UNIT,trainerScale={player=0.415,enemy=0.202},

camera={side=49,back=12,height=13.5,lookX=0,lookY=5.2,frameH=41,shotRadiusScale=0.82,shotHeightScale=0.62,
safe={minRadius=27,maxRadius=108,minY=6.4,maxY=35.99,maxPitch=16,minPitch=-8,minFov=32,maxFov=50}},

backdrop={top={0.11,0.30,0.58},bottom={0.93,0.77,0.48}},profile="outskirts",crowd="none",
preserveSourceShell=true,sourceShellOnly=true,worldShell="source",
},
pyrite_colosseum={
id="pyrite_colosseum",label="PYRITE COLOSSEUM",cache="cache/M2_earth_colo_cache.lua",ready=true,
stageScale=UNIT,stageYaw=math.pi*.5,sceneRadiusRaw=3600,maxGroupSpanRaw=8600,vertexRadiusRaw=3500,
figureScale=UNIT,trainerScale={player=0.405,enemy=0.198},

camera={side=39,back=12,height=15.5,lookX=0,lookY=5.8,frameH=30,shotRadiusScale=0.72,shotHeightScale=0.72,
safe={minRadius=24,maxRadius=73.7,maxEyeRadius=66.85,minY=6.5,maxY=38.56,maxPitch=19,minPitch=-9,minFov=31,maxFov=50}},
backdrop={top={0.14,0.35,0.61},bottom={0.73,0.69,0.53}},profile="pyrite",crowd="source-hsd-exact",
},
deep_colosseum={
id="deep_colosseum",label="DEEP COLOSSEUM",cache="cache/M4_bottom_colo_cache.lua",ready=true,

stageScale=UNIT,stageYaw=math.pi*.5,sceneRadiusRaw=12000,maxGroupSpanRaw=32000,vertexRadiusRaw=11500,
figureScale=UNIT,trainerScale={player=0.365,enemy=0.180},

camera={side=51,back=14,height=12.2,lookX=0,lookY=4.8,frameH=46,shotRadiusScale=0.84,shotHeightScale=0.60,
safe={minRadius=28,maxRadius=113.1,minY=5.8,maxY=32.57,maxPitch=14,minPitch=-8,minFov=32,maxFov=50}},
backdrop={top={0.005,0.006,0.006},bottom={0.018,0.020,0.019}},profile="deep",crowd="source-hsd-exact",worldShell="industrial",
},
realgam_colosseum={
id="realgam_colosseum",label="REALGAM COLOSSEUM",cache="cache/realgam_colosseum_cache.lua",ready=true,
stageScale=UNIT,stageYaw=math.pi*.5,sceneRadiusRaw=4400,maxGroupSpanRaw=9000,vertexRadiusRaw=4300,
figureScale=UNIT,trainerScale={player=0.405,enemy=0.198},
camera={side=58,back=17,height=27,lookX=0,lookY=6.6,frameH=51,safe={minRadius=29,maxRadius=140.5,minY=7.0,maxY=66.85,maxPitch=31,minPitch=-8,minFov=31,maxFov=53}},
backdrop={top={0.43,0.64,0.82},bottom={0.72,0.84,0.93}},profile="realgam",crowd="source-hsd-exact",
},
outdoor_wild={
id="outdoor_wild",label="ORRE WILDLANDS",cache="cache/outdoor_wild_cache.lua",ready=true,
stageScale=UNIT,stageYaw=math.pi*.5,sceneRadiusRaw=620,maxGroupSpanRaw=1350,vertexRadiusRaw=610,
figureScale=UNIT,trainerScale={player=0.425,enemy=0.205},
camera={side=59,back=18,height=29,lookX=0,lookY=6.0,frameH=51,safe={minRadius=29,maxRadius=149.1,minY=7.0,maxY=73.7,maxPitch=33,minPitch=-10,minFov=31,maxFov=54}},
backdrop={top={0.08,0.31,0.65},bottom={0.68,0.84,0.76}},profile="outdoor",crowd="none",
},
mt_battle_summit={
id="mt_battle_summit",label="MT. BATTLE SUMMIT",cache="cache/D2_mt_battle_platform100_cache.lua",ready=true,
stageScale=UNIT,stageYaw=math.pi*.5,sceneRadiusRaw=7000,maxGroupSpanRaw=15000,vertexRadiusRaw=6900,
figureScale=UNIT,trainerScale={player=0.445,enemy=0.215},
camera={side=61,back=19,height=31,lookX=0,lookY=6.6,frameH=53.5,safe={minRadius=31,maxRadius=156,minY=7.5,maxY=77.13,maxPitch=34,minPitch=-10,minFov=31,maxFov=54}},
backdrop={top={0.30,0.38,0.49},bottom={0.72,0.72,0.69}},profile="summit",crowd="source-hsd-exact",

preserveSourceShell=true,
},
}

local ORDER={"auto","random","cherry_blossom","open_water","water","orre_colosseum","relic_chamber","relic_cave","outskirts","pyrite_colosseum","deep_colosseum","realgam_colosseum","outdoor_wild","mt_battle_summit","cipher_lab_underground"}
local VALID={auto=true,random=true,cherry_blossom=true,open_water=true,water=true,orre_colosseum=true,relic_chamber=true,relic_cave=true,outskirts=true,pyrite_colosseum=true,deep_colosseum=true,realgam_colosseum=true,outdoor_wild=true,mt_battle_summit=true,cipher_lab_underground=true}

local function randomDefinition()
local pool={}
for _,id in ipairs(ORDER) do
if id~="auto" and id~="random" then
local def=DEFINITIONS[id]
if def and def.ready then pool[#pool+1]=def end
end
end
if #pool==0 then return DEFINITIONS.water end
if #pool==1 then return pool[1] end
local candidates={}
for _,def in ipairs(pool) do
if def.id~=lastRandomResolved then candidates[#candidates+1]=def end
end
if #candidates==0 then candidates=pool end
local chosen=candidates[math.random(1,#candidates)]
lastRandomResolved=chosen.id
return chosen
end

local function saved(game)
local save=game and game.save
local p=save and save.colosseumBattle
local id=p and p.arena or "auto"
if not VALID[id] then id="auto" end
return id
end

local function ensurePrefs(game)
if not (game and game.save) then return nil end
local p=game.save.colosseumBattle
if type(p)~="table" then p={};game.save.colosseumBattle=p end
return p
end

function C.primeRandom(game)
local selected=pendingSelected or (game and saved(game)) or runtimeSelected or "auto"
if selected~="random" or boundBattle then return nil end
if not primedRandom then primedRandom=randomDefinition() end
return primedRandom
end

function C.enabled(game)
local save=game and game.save
local p=save and save.colosseumBattle
if not p then return true end
if p.arenasEnabled==nil then p.arenasEnabled=true end
return p.arenasEnabled and true or false
end

function C.setEnabled(game,value)
local p=ensurePrefs(game)
if p then p.arenasEnabled=value and true or false end
return value and true or false
end

for _,def in pairs(DEFINITIONS) do
local grid=C.grid(0)
def.pokemon,def.trainers=grid.pokemon,grid.trainers
end
function C.definition(id) return DEFINITIONS[id] end
function C.order() return ORDER end
function C.options()
return {
{id="auto",label="AUTO"},
{id="random",label="RANDOM"},
{id="cherry_blossom",label="CHERRY BLOSSOM GROVE"},
{id="open_water",label="ORRE OPEN SEA"},
{id="water",label="WATER COLOSSEUM"},
{id="orre_colosseum",label="ORRE COLOSSEUM"},
{id="relic_chamber",label="RELIC CHAMBER"},
{id="relic_cave",label="RELIC CAVE"},
{id="outskirts",label="OUTSKIRTS"},
{id="pyrite_colosseum",label="PYRITE COLOSSEUM"},
{id="deep_colosseum",label="DEEP COLOSSEUM"},
{id="realgam_colosseum",label="REALGAM COLOSSEUM"},
{id="outdoor_wild",label="ORRE WILDLANDS"},
{id="mt_battle_summit",label="MT. BATTLE SUMMIT"},
{id="cipher_lab_underground",label="CIPHER LAB UNDERGROUND"},
}
end

local function waterWildEncounter(game,battle)
if not battle then return false end
local wild=(battle.kind=="wild") or battle.wild==true
if not wild then return false end

local bt=tostring(battle.battleType or ""):lower()
if bt=="fish" or bt=="fishing" then return true end
local world=game and (game.world or game.overworld)
local player=world and world.player
if player and player.surfing==true then return true end

player=game and game.player
return player and player.surfing==true or false
end

function C.setSelected(game,id)
if not VALID[id] then id="auto" end
runtimeSelected=id
pendingSelected=id
if id~="random" then primedRandom=nil end
local p=ensurePrefs(game)
if p then p.arena=id end
if id=="random" then C.primeRandom(game) end

return id
end

function C.sync(game)

if game and game.save and pendingSelected==nil then runtimeSelected=saved(game) end
return pendingSelected or runtimeSelected or "auto"
end

function C.selected(game)
if pendingSelected~=nil then return pendingSelected end
if game and game.save then
runtimeSelected=saved(game)
return runtimeSelected
end
return runtimeSelected or "auto"
end

local function mtBattleOwned(value)
if type(value)~="table" then return false end
if value.__mtbHub==true or value.cbeMtBattleChallenge==true then return true end
local nested=value._model or value.battle or value.model
return type(nested)=="table" and nested~=value
and (nested.__mtbHub==true or nested.cbeMtBattleChallenge==true) or false
end

function C.resolve(game,battle)

if mtBattleOwned(battle) then
local summit=DEFINITIONS.mt_battle_summit or DEFINITIONS.water
return summit,"mt_battle_challenge"
end
local selected
if battle then

if boundBattle~=battle then
boundBattle=battle

boundSelected=pendingSelected or C.selected(game)
runtimeSelected=boundSelected
pendingSelected=nil
if boundSelected=="random" then
boundResolved=primedRandom or randomDefinition()
primedRandom=nil
else
boundResolved=nil
end
end
selected=boundSelected or "auto"
else
selected=C.selected(game)
end
if selected=="random" then

local def
if battle then def=boundResolved
else def=primedRandom or (lastRandomResolved and DEFINITIONS[lastRandomResolved]) or DEFINITIONS.water end
if not def or not def.ready then def=DEFINITIONS.water end
return def,selected
end
local wanted=selected
if selected=="auto" then
if waterWildEncounter(game,battle) then
wanted="open_water"
else
wanted=(battle and (battle.kind=="wild" or battle.kind=="safari" or battle.wild==true)) and "outdoor_wild" or "water"
end
end
local def=DEFINITIONS[wanted] or DEFINITIONS.water
if not def.ready then def=DEFINITIONS.water end
return def,selected
end

function C.releaseBattle(battle)
if not battle or boundBattle==battle then
boundBattle=nil
boundSelected=nil
boundResolved=nil
end
end

function C.status(game,battle)
local def,selected=C.resolve(game,battle)
return {enabled=C.enabled(game),selected=selected,resolved=def.id,cache=def.cache,runtimeSelected=runtimeSelected,pendingSelected=pendingSelected,boundSelected=boundSelected,boundResolved=boundResolved and boundResolved.id or nil,lastRandomResolved=lastRandomResolved,primedRandom=primedRandom and primedRandom.id or nil,boundBattle=boundBattle~=nil,definitions=DEFINITIONS}
end

return C
