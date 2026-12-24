local V=... or {}
local Archetypes=V.MtBattleArchetypes
local AntiRepeat=V.MtBattleAntiRepeat
local RosterCore=V.MtBattleRosterCore
local Difficulty=V.MtBattleDifficulty
local ShinyRollManager=V.MtBattleShinyRollManager
local TrainerIdentityGenerator=V.MtBattleTrainerIdentityGenerator
local PlayerBehaviorTracker=V.MtBattlePlayerBehaviorTracker
local SpecialFights=V.MtBattleSpecialFights
local BattleData=V.MtBattleBattleData
local req=V.engineRequire or require
local G2={}

local TYPE_ITEM={NORMAL="PINK_BOW",FIGHTING="BLACKBELT_I",FLYING="SHARP_BEAK",POISON="POISON_BARB",GROUND="SOFT_SAND",ROCK="HARD_STONE",
BUG="SILVERPOWDER",GHOST="SPELL_TAG",FIRE="CHARCOAL",WATER="MYSTIC_WATER",GRASS="MIRACLE_SEED",ELECTRIC="MAGNET",PSYCHIC_TYPE="TWISTEDSPOON",
ICE="NEVERMELTICE",DRAGON="DRAGON_FANG",DARK="BLACKGLASSES",STEEL="METAL_COAT"}

local ROLE_ITEMS={
wall={LEFTOVERS=3,MIRACLEBERRY=1.2,BRIGHTPOWDER=.6},cleric={LEFTOVERS=2.4,MIRACLEBERRY=1.6},support={LEFTOVERS=1.5,MIRACLEBERRY=1.5,QUICK_CLAW=1,BRIGHTPOWDER=.7},
phazer={LEFTOVERS=2.4,MIRACLEBERRY=1,QUICK_CLAW=.7},pivot={LEFTOVERS=1.6,MIRACLEBERRY=1,QUICK_CLAW=.8,GOLD_BERRY=1},
bulky_attacker={LEFTOVERS=1.8,TYPE=1.6,QUICK_CLAW=1,GOLD_BERRY=.8},sweeper={TYPE=2.4,SCOPE_LENS=1.1,FOCUS_BAND=.7,KINGS_ROCK=.6,MIRACLEBERRY=.8},
setup_sweeper={MIRACLEBERRY=1.4,LEFTOVERS=1.2,FOCUS_BAND=.8,TYPE=1.2,GOLD_BERRY=.8},wallbreaker={TYPE=2.6,QUICK_CLAW=1.2,SCOPE_LENS=.8,GOLD_BERRY=.6},
revenge_killer={TYPE=2.2,SCOPE_LENS=1.2,KINGS_ROCK=.7,FOCUS_BAND=.8},suicide_lead={FOCUS_BAND=1.6,TYPE=1.2,QUICK_CLAW=.9,MIRACLEBERRY=.9},
speed_control={MIRACLEBERRY=1.3,TYPE=1.1,BRIGHTPOWDER=.9,LEFTOVERS=.9},
}

-- An item that suits the job, or none: how often teams hold anything rises with the tier.
function G2.pickHeldItem(stream,data,def,moves,role,tier,held)
local chance=tonumber(tier and tier.itemChance) or 0
if stream:nextFloat()>=chance then return nil end
local first=data.moves and data.moves[moves and moves[1]]
local choices,weights={},{}
for name,weight in pairs(ROLE_ITEMS[role] or ROLE_ITEMS.pivot) do
local id=name=="TYPE" and first and TYPE_ITEM[first.type] or name
if data.items and data.items[id] and not held[id] then choices[#choices+1]=id;weights[id]=weight end
end
table.sort(choices)
local item=AntiRepeat.weightedPick(stream,choices,function(id) return weights[id] end)
if item then held[item]=true end
return item
end

local function behaviorCtx()
if not PlayerBehaviorTracker then return nil end
local ok,TypeChart=pcall(req,"src.battle.TypeChart")
if not ok then return nil end
return {PlayerBehaviorTracker=PlayerBehaviorTracker,TypeChart=TypeChart}
end

local Mon
local function mon() Mon=Mon or (V.engineRequire or require)("src.battle.gen2.Mon");return Mon end

function G2.movePool(data,speciesDef,adapter)
local seen,out={},{}
local function add(id)
if id and not seen[id] then
local mdef=data.moves and data.moves[id]
if mdef and Archetypes.isMoveAllowed(id,mdef,adapter) then
seen[id]=true;out[#out+1]=id
end
end
end
for _,entry in ipairs((speciesDef and speciesDef.levelMoves) or {}) do
if not tonumber(entry.level) or tonumber(entry.level)<=100 then add(entry.move) end
end
for _,id in ipairs((speciesDef and speciesDef.tmhm) or {}) do add(id) end
if #out==0 then
local fallback=BattleData and BattleData.fallbackMove and BattleData.fallbackMove(data,speciesDef)
out={fallback or "TACKLE"}
end
return out
end

local function moveRows(data,ids)
local rows={}
for _,id in ipairs(ids) do
local mdef=data.moves and data.moves[id]
rows[#rows+1]={id=id,pp=mdef and mdef.pp or 0,maxPp=mdef and mdef.pp or 0}
end
return rows
end

function G2.buildRoster(stream,data,save,fightIndex,tier,archetype,eligibleSpeciesIds,adapter,personality)
local rosterSize=6
local gated=SpecialFights and SpecialFights.gateEligible(eligibleSpeciesIds,tier) or eligibleSpeciesIds

local speciesPerSlot
if SpecialFights and SpecialFights.isEeveelutionFight(tier) then
speciesPerSlot=SpecialFights.eeveelutionSpeciesList(data,rosterSize,stream,eligibleSpeciesIds)
end
if not speciesPerSlot or #speciesPerSlot==0 then
speciesPerSlot=RosterCore.pickRosterSpecies(stream,AntiRepeat,save,fightIndex,data,archetype,rosterSize,gated,
behaviorCtx(),tier,function(from,def) return G2.movePool(from,def,adapter) end,2)
end

local mons,speciesUsed,roles={},{},{}
local team=RosterCore.newTeam(Archetypes.FRUSTRATION_CAPS)
local M=mon()
local held={}
for i=1,rosterSize do
local role=archetype.roles[((i-1)%#archetype.roles)+1]
local species=speciesPerSlot[i]
if species then
local def=data.pokemon[species]
local pool=G2.movePool(data,def,adapter)

local moveIds=RosterCore.pickMoveset(stream,data,def,pool,role,2,personality,team,tier)
local item=G2.pickHeldItem(stream,data,def,moveIds,role,tier,held)

local built=M.new(data,species,50,{moves=moveRows(data,moveIds),item=item,dvs=RosterCore.streamDVs(stream,15,tier and tier.geneFloor)})
if built then
mons[#mons+1]=built
speciesUsed[#speciesUsed+1]=species
roles[#mons]=role
end
end
end
return {mons=mons,speciesUsed=speciesUsed,roles=roles,frustrationCounts=team.counts}
end

function G2.generate(stream,data,save,fightIndex,tier,eligibleSpeciesIds,adapter,maxAttempts,isAreaLeader)
local archetype=(RosterCore and RosterCore.pickArchetype)
and RosterCore.pickArchetype(stream,Archetypes,AntiRepeat,save,fightIndex,tier)
or Archetypes.pickArchetype(stream)
local personality=Difficulty and Difficulty.personalityFor(stream:nextInt(1,#Difficulty.PERSONALITIES)) or nil
local identity=(TrainerIdentityGenerator and personality)
and TrainerIdentityGenerator.generate(stream,fightIndex,isAreaLeader,personality) or nil
local result,bestScore
local attempts=maxAttempts or (tier and tier.optimizationAttempts) or 5
for _=1,attempts do
local candidate=G2.buildRoster(stream,data,save,fightIndex,tier,archetype,eligibleSpeciesIds,adapter,personality)
local counts=RosterCore.frustrationCounts(data,candidate.mons)
if #candidate.mons==6 and RosterCore.withinFrustrationCaps(counts,Archetypes.FRUSTRATION_CAPS) then
local quality=(RosterCore and RosterCore.teamQuality)
and RosterCore.teamQuality(data,candidate.mons,candidate.roles,tier,
{archetype=archetype.id}) or 0
if not result or quality>bestScore then result,bestScore=candidate,quality end
end
end
if not result or #result.mons~=6 then
error(("Mt. Battle Gen 2 fight %d failed to build a legal six-Pokemon roster after %d attempts")
:format(fightIndex,attempts),0)
end
result.qualityScore=bestScore
result.archetype=archetype.id
result.personality=personality and personality.id
result.identity=identity
result.isAreaLeader=isAreaLeader and true or false
if ShinyRollManager then

local aceCount=0
if isAreaLeader then
aceCount=(SpecialFights and SpecialFights.aceCountFor(fightIndex)) or 1
end
local shiny,aceSlot,aceSlots=ShinyRollManager.assign(stream,#result.mons,aceCount,archetype,
function(i) return result.roles[i] end)
for i,m in ipairs(result.mons) do m.shiny=shiny[i] and true or false end
result.aceSlot=aceSlot
result.aceSlots=aceSlots
end
return result
end

return G2
