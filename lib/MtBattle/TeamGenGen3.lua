local V=... or {}
local Archetypes=V.MtBattleArchetypes
local AntiRepeat=V.MtBattleAntiRepeat
local RosterCore=V.MtBattleRosterCore
local Difficulty=V.MtBattleDifficulty
local ShinyRollManager=V.MtBattleShinyRollManager
local TrainerIdentityGenerator=V.MtBattleTrainerIdentityGenerator
local PlayerBehaviorTracker=V.MtBattlePlayerBehaviorTracker
local SpecialFights=V.MtBattleSpecialFights
local Tactics=V.MoveTactics
local G3={}

local TYPE_ITEM={NORMAL=217,FIGHTING=207,FLYING=210,POISON=211,GROUND=203,ROCK=204,BUG=188,GHOST=213,FIRE=215,WATER=209,GRASS=205,
ELECTRIC=208,PSYCHIC_TYPE=214,ICE=212,DRAGON=216,DARK=206,STEEL=199}
local ITEM={LEFTOVERS=200,LUM=141,SITRUS=142,BRIGHTPOWDER=179,QUICK_CLAW=183,KINGS_ROCK=187,FOCUS_BAND=196,SCOPE_LENS=198,SHELL_BELL=219}
local ROLE_ITEMS={
wall={LEFTOVERS=3,LUM=1.2,BRIGHTPOWDER=.6},cleric={LEFTOVERS=2.4,LUM=1.6},support={LEFTOVERS=1.5,LUM=1.5,QUICK_CLAW=1,BRIGHTPOWDER=.7,SITRUS=.8},
phazer={LEFTOVERS=2.4,LUM=1,QUICK_CLAW=.7},pivot={LEFTOVERS=1.6,LUM=1,QUICK_CLAW=.8,SITRUS=1},
bulky_attacker={LEFTOVERS=1.8,TYPE=1.6,QUICK_CLAW=1,SITRUS=.8,SHELL_BELL=.6},sweeper={TYPE=2.4,SCOPE_LENS=1.1,FOCUS_BAND=.7,KINGS_ROCK=.6,LUM=.8},
setup_sweeper={LUM=1.4,LEFTOVERS=1.2,FOCUS_BAND=.8,TYPE=1.2,SITRUS=.8},wallbreaker={TYPE=2.6,QUICK_CLAW=1.2,SCOPE_LENS=.8,SITRUS=.6},
revenge_killer={TYPE=2.2,SCOPE_LENS=1.2,KINGS_ROCK=.7,FOCUS_BAND=.8},suicide_lead={FOCUS_BAND=1.6,TYPE=1.2,QUICK_CLAW=.9,LUM=.9},
speed_control={LUM=1.3,TYPE=1.1,BRIGHTPOWDER=.9,LEFTOVERS=.9},
}
-- An item that suits the job, or none: how often teams hold anything rises with the tier.
function G3.pickHeldItem(stream,data,moves,role,tier,held)
if stream:nextFloat()>=(tonumber(tier and tier.itemChance) or 0) then return nil end
local first=data.moves[moves[1]]
local choices,weights={},{}
for name,weight in pairs(ROLE_ITEMS[role] or ROLE_ITEMS.pivot) do
local id=name=='TYPE' and first and TYPE_ITEM[first.type] or ITEM[name]
if id and not held[id] then choices[#choices+1]=id;weights[id]=weight end
end
table.sort(choices)
local item=AntiRepeat.weightedPick(stream,choices,function(id) return weights[id] end)
if item then held[item]=true end
return item
end

-- Natures raise one stat and lower another: row and column of 1 attack, 2 defense, 3 speed, 4 special attack, 5 special defense.
local function nature(up,down) return (up-1)*5+down-1 end
local BULKY={wall=true,cleric=true,support=true,phazer=true,pivot=true}
function G3.pickNature(stream,data,def,moves,role,tier)
local any=stream:nextInt(0,24)
local chance=math.min(.9,.1+.8*((tonumber(tier and tier.index) or 1)-1)/99)
if stream:nextFloat()>=chance then return any end
local physical,special=0,0
for _,id in ipairs(moves) do
local move=data.moves[id];local power=move and Tactics.power(move,id,3)
if power then if Tactics.side(move)=='special' then special=special+power else physical=physical+power end end
end
local b=def.baseStats
local own=physical*b.attack>=special*b.specialAttack and 1 or 4
local unused=(own==1 and special==0 or own==4 and physical==0) and (own==1 and 4 or 1)
if BULKY[role] then return nature(b.defense<=b.specialDefense and 2 or 5,unused or 3) end
local up=(role=='speed_control' or role=='revenge_killer' or b.speed>=90 and role~='wallbreaker' and role~='bulky_attacker') and 3 or own
return nature(up,unused or (up==3 and (b.defense<=b.specialDefense and 2 or 5) or 3))
end

function G3.movePool(data,def,adapter)
local seen,out={},{}
local function add(id)
local move=id and not seen[id] and data.moves[id]
if move and Archetypes.isMoveAllowed(id,move,adapter) then seen[id]=true;out[#out+1]=id end
end
for _,entry in ipairs(def and def.levelMoves or {}) do add(entry.move) end
for _,id in ipairs(def and def.tmhm or {}) do add(id) end
if #out==0 then for _,entry in ipairs(def and def.levelMoves or {}) do out[#out+1]=entry.move end end
if #out==0 then out[1]=33 end
return out
end

local CHART={rows=function(attack,types) return {Tactics.effectiveness(attack,types)*10} end}
function G3.buildRoster(stream,data,save,fightIndex,tier,archetype,eligible,adapter,personality)
local gated=SpecialFights.gateEligible(eligible,tier);local species
if SpecialFights.isEeveelutionFight(tier) then species=SpecialFights.eeveelutionSpeciesList(data,6,stream,eligible) end
if not species or #species==0 then
species=RosterCore.pickRosterSpecies(stream,AntiRepeat,save,fightIndex,data,archetype,6,gated,
{PlayerBehaviorTracker=PlayerBehaviorTracker,TypeChart=CHART},tier,function(from,def) return G3.movePool(from,def,adapter) end,3)
end
local rows,used,roles,held={},{},{},{}
local team=RosterCore.newTeam(Archetypes.FRUSTRATION_CAPS);local floor=tonumber(tier and tier.geneFloor) or 0
for i=1,6 do
local id=species[i];local def=id and data.pokemon[id]
if def then
local role=archetype.roles[((i-1)%#archetype.roles)+1]
local moves=RosterCore.pickMoveset(stream,data,def,G3.movePool(data,def,adapter),role,3,personality,team,tier)
local dvs=RosterCore.streamDVs(stream,15,floor);dvs.hp=stream:nextInt(floor,15)
rows[#rows+1]={species=id,level=50,moves=moves,dvs=dvs,nature=G3.pickNature(stream,data,def,moves,role,tier),
item=G3.pickHeldItem(stream,data,moves,role,tier,held)}
used[#used+1]=id;roles[#rows]=role
end
end
return {rows=rows,speciesUsed=used,roles=roles,frustrationCounts=team.counts}
end

function G3.generate(stream,data,save,fightIndex,tier,eligible,adapter,maxAttempts,isAreaLeader)
local archetype=RosterCore.pickArchetype(stream,Archetypes,AntiRepeat,save,fightIndex,tier)
local personality=Difficulty.personalityFor(stream:nextInt(1,#Difficulty.PERSONALITIES))
local identity=TrainerIdentityGenerator.generate(stream,fightIndex,isAreaLeader,personality)
local result,best
local attempts=maxAttempts or tier and tier.optimizationAttempts or 5
for _=1,attempts do
local candidate=G3.buildRoster(stream,data,save,fightIndex,tier,archetype,eligible,adapter,personality)
if #candidate.rows==6 and RosterCore.withinFrustrationCaps(RosterCore.frustrationCounts(data,candidate.rows),Archetypes.FRUSTRATION_CAPS) then
local quality=RosterCore.teamQuality(data,candidate.rows,candidate.roles,tier,{archetype=archetype.id})
if not result or quality>best then result,best=candidate,quality end
end
end
if not result then
error(('Mt. Battle Gen 3 fight %d failed to build a legal six-Pokemon roster after %d attempts'):format(fightIndex,attempts),0)
end
result.qualityScore=best;result.archetype=archetype.id;result.personality=personality.id
result.identity=identity;result.isAreaLeader=isAreaLeader and true or false
local shiny,aceSlot,aceSlots=ShinyRollManager.assign(stream,#result.rows,isAreaLeader and SpecialFights.aceCountFor(fightIndex) or 0,archetype,
function(i) return result.roles[i] end)
for i,row in ipairs(result.rows) do row.shiny=shiny[i] and true or false end
result.aceSlot=aceSlot;result.aceSlots=aceSlots
return result
end
return G3
