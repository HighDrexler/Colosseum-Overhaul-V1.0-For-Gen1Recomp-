local V=... or {}
local Tactics=V.MoveTactics
local RC={}
function RC.streamDVs(stream,maxDv,minDv)
maxDv=maxDv or 15;minDv=math.max(0,math.min(maxDv,math.floor(minDv or 0)))
return {
attack=stream:nextInt(minDv,maxDv),defense=stream:nextInt(minDv,maxDv),
speed=stream:nextInt(minDv,maxDv),special=stream:nextInt(minDv,maxDv),
}
end

RC.ROLE_STAT_WEIGHTS={
sweeper={speed=2.0,attack=1.3,specialAttack=1.3,hp=0.3,defense=0.2,specialDefense=0.2},
setup_sweeper={speed=1.6,attack=1.4,specialAttack=1.4,hp=0.5,defense=0.3,specialDefense=0.3},
wallbreaker={attack=2.0,specialAttack=2.0,speed=0.6,hp=0.6,defense=0.2,specialDefense=0.2},
wall={hp=2.0,defense=1.6,specialDefense=1.6,speed=0.2,attack=0.2,specialAttack=0.2},
bulky_attacker={hp=1.2,defense=1.0,specialDefense=1.0,attack=1.3,specialAttack=1.3,speed=0.6},
support={hp=1.2,defense=1.0,specialDefense=1.0,speed=0.8,attack=0.4,specialAttack=0.4},
pivot={hp=1.0,defense=0.9,specialDefense=0.9,speed=1.0,attack=0.7,specialAttack=0.7},
cleric={hp=1.4,defense=1.0,specialDefense=1.0,speed=0.6,attack=0.2,specialAttack=0.2},
phazer={hp=1.6,defense=1.3,specialDefense=1.3,speed=0.6,attack=0.2,specialAttack=0.2},
revenge_killer={speed=1.8,attack=1.2,specialAttack=1.2,hp=0.5,defense=0.3,specialDefense=0.3},
suicide_lead={speed=1.8,attack=1.0,specialAttack=1.0,hp=0.3,defense=0.2,specialDefense=0.2},
speed_control={speed=2.2,hp=0.6,defense=0.4,specialDefense=0.4,attack=0.5,specialAttack=0.5},
}

local function unifiedStats(baseStats)
if not baseStats then return {hp=0,attack=0,defense=0,speed=0,specialAttack=0,specialDefense=0} end
if baseStats.specialAttack or baseStats.specialDefense then
return {hp=baseStats.hp or 0,attack=baseStats.attack or 0,defense=baseStats.defense or 0,
speed=baseStats.speed or 0,specialAttack=baseStats.specialAttack or 0,
specialDefense=baseStats.specialDefense or 0}
end
local sp=baseStats.special or 0
return {hp=baseStats.hp or 0,attack=baseStats.attack or 0,defense=baseStats.defense or 0,
speed=baseStats.speed or 0,specialAttack=sp,specialDefense=sp}
end
RC.unifiedStats=unifiedStats

function RC.roleScore(role,baseStats)
local weights=RC.ROLE_STAT_WEIGHTS[role] or RC.ROLE_STAT_WEIGHTS.support
local stats=unifiedStats(baseStats)
local score=0
for key,weight in pairs(weights) do score=score+(stats[key] or 0)*weight end
return score
end

function RC.powerIndex(baseStats)
local s=unifiedStats(baseStats)
return (s.hp or 0)+(s.attack or 0)+(s.defense or 0)+(s.speed or 0)
+((s.specialAttack or 0)+(s.specialDefense or 0))*.5
end

function RC.powerWeight(tier,baseStats)
local center=tonumber(tier and tier.powerCenter)
local spread=tonumber(tier and tier.powerSpread)
if not (center and spread and spread>0) then return 1 end
local delta=(RC.powerIndex(baseStats)-center)/spread
return math.max(.18,math.exp(-.5*delta*delta))
end

local function typeDiversityWeight(types,teamTypes)
if type(teamTypes)~="table" then return 1 end
local unseen=false
local penalty=1
for _,t in ipairs(types or {}) do
local count=tonumber(teamTypes[t]) or 0
if count==0 then unseen=true end
if count>=2 then penalty=penalty*(count>=3 and .48 or .70) end
end
if unseen then penalty=penalty*1.14 end
return math.max(.22,penalty)
end

function RC.pickArchetype(stream,Archetypes,AntiRepeat,save,fightIndex,tier)
local list=Archetypes and Archetypes.ARCHETYPES or {}
if #list==0 then return nil end
return AntiRepeat.weightedPick(stream,list,function(a)
local w=AntiRepeat.archetypeWeight(save,a.id,fightIndex)
local tw=tier and tier.archetypeWeights and tier.archetypeWeights[a.id]
if tonumber(tw) then w=w*tw end

if tier and tier.leaderArchetype then
w=w*(a.id==tier.leaderArchetype and 3.35 or .72)
end
local fp=save and save.fingerprint
if type(fp)=="table" then
local progress=math.max(0,math.min(1,(fightIndex-1)/99))
local nudge=1
local attacks=(tonumber(fp.physical) or 0)+(tonumber(fp.special) or 0)
local status=tonumber(fp.status) or 0
if attacks>status*2 and (a.id=="balanced" or a.id=="bulky_offense") then nudge=nudge+.10*progress end
if (tonumber(fp.hasSetup) or 0)>=2 and a.id=="speed_control" then nudge=nudge+.12*progress end
if ((tonumber(fp.hasRecovery) or 0)+(tonumber(fp.hasStatus) or 0))>=3
and (a.id=="balanced" or a.id=="hyper_offense") then nudge=nudge+.08*progress end
w=w*nudge
end
return w
end)
end

local function coverageFreshnessWeight(AntiRepeat,save,fightIndex,id,baseStats,tier)
if not (AntiRepeat and type(AntiRepeat.useCount)=="function") then return 1 end
if AntiRepeat.useCount(save,id)>0 then return 1 end

-- Those about to be left behind by the climb go first.
local floor=tonumber(tier and tier.powerFloor)
local spare=floor and RC.powerIndex(baseStats)-floor or 99
return spare<35 and 2.6 or spare<70 and 1.8 or 1.35
end

local fighters=setmetatable({},{__mode="k"})

-- Whether a species knows enough real attacks to stand in an opponent's team.
local function fights(data,id,movePool,generation)
if not (Tactics and movePool) then return true end
local known=fighters[data];if not known then known={};fighters[data]=known end
if known[id]==nil then
local def=data.pokemon[id]
known[id]=Tactics.canFight(data,def,movePool(data,def),generation)==true
end
return known[id]
end

-- The species strong enough, and not too strong, for this point of the climb.
local function inBand(data,ids,tier,wanted)
local floor,ceiling=tonumber(tier and tier.powerFloor),tonumber(tier and tier.powerCeiling)
if not floor then return ids end
local out
for slack=0,300,15 do
out={}
for _,id in ipairs(ids) do
local power=RC.powerIndex(data.pokemon[id].baseStats)
if power>=floor-slack and (not ceiling or power<=ceiling+slack) then out[#out+1]=id end
end
if #out>=wanted then break end
end
return out
end

function RC.behaviorLean(save,fightIndex,speciesTypes,PlayerBehaviorTracker,TypeChart)
if not (PlayerBehaviorTracker and TypeChart and save) then return 1.0 end
local dominant=PlayerBehaviorTracker.dominantMoveType(save)
if not dominant then return 1.0 end
local row=TypeChart.rows(dominant,speciesTypes or {})
local effectiveness=row and row[1]
if effectiveness and effectiveness<10 then
return PlayerBehaviorTracker.typeLean(save,fightIndex,dominant)
end
return 1.0
end

function RC.pickSpecies(stream,AntiRepeat,save,fightIndex,data,role,eligibleSpeciesIds,behaviorCtx,tier,teamTypes)
local candidates={}
local scores={}
for _,id in ipairs(eligibleSpeciesIds or {}) do
local def=data.pokemon and data.pokemon[id]
if def and def.baseStats and def.types then
candidates[#candidates+1]=id
local lean=behaviorCtx and RC.behaviorLean(save,fightIndex,def.types,
behaviorCtx.PlayerBehaviorTracker,behaviorCtx.TypeChart) or 1.0
scores[id]=math.max(1,RC.roleScore(role,def.baseStats)*lean
*RC.powerWeight(tier,def.baseStats)*typeDiversityWeight(def.types,teamTypes)
*coverageFreshnessWeight(AntiRepeat,save,fightIndex,id,def.baseStats,tier))
end
end
if #candidates==0 then return nil end
return AntiRepeat.weightedPick(stream,candidates,function(id)
return scores[id]*AntiRepeat.speciesWeight(save,id,fightIndex)
end)
end

function RC.pickRosterSpecies(stream,AntiRepeat,save,fightIndex,data,archetype,rosterSize,eligibleSpeciesIds,behaviorCtx,tier,movePool,generation)
local able,fresh={},{}
for _,id in ipairs(eligibleSpeciesIds or {}) do
local def=data.pokemon and data.pokemon[id]
if def and def.baseStats and def.types and fights(data,id,movePool,generation) then
able[#able+1]=id
if AntiRepeat.canUse(save,id) then fresh[#fresh+1]=id end
end
end
if #able==0 then able=eligibleSpeciesIds or {} end
local pool=inBand(data,fresh,tier,rosterSize*5)
if #pool<rosterSize then pool=inBand(data,able,tier,rosterSize*5) end
local teamTypes,species,taken={},{},{}
local Special=V.MtBattleSpecialFights;local legends=Special and Special.legendaryLimit(tier) or 6
for i=1,rosterSize do
local role=archetype.roles[((i-1)%#archetype.roles)+1]
local open={}
for _,id in ipairs(pool) do
if not taken[id] and (legends>0 or not Special.isLegendary(id)) then open[#open+1]=id end
end
local pick=RC.pickSpecies(stream,AntiRepeat,save,fightIndex,data,role,#open>0 and open or able,behaviorCtx,tier,teamTypes)
if pick then
species[i]=pick
taken[pick]=true
if Special and Special.isLegendary(pick) then legends=legends-1 end
local def=data.pokemon[pick]
for _,t in ipairs((def and def.types) or {}) do teamTypes[t]=(teamTypes[t] or 0)+1 end
end
end
return species
end

local GROUPS={"status","evasion","stall"}

-- How many wearing-down moves a team carries, counting only those that do nothing else.
function RC.frustrationCounts(data,rows)
local out={status=0,evasion=0,stall=0}
for _,row in ipairs(rows or {}) do
for _,mv in ipairs(row.moves or {}) do
local id=type(mv)=="table" and mv.id or mv
local group=Tactics.group(data.moves and data.moves[id],id)
if group then out[group]=(out[group] or 0)+1 end
end
end
return out
end

function RC.withinFrustrationCaps(counts,caps)
for _,key in ipairs(GROUPS) do
if (counts[key] or 0)>(tonumber(caps and caps[key.."MovesPerTeam"]) or 24) then return false end
end
return true
end

function RC.newTeam(caps)
return {covered={},counts={status=0,evasion=0,stall=0,sleep=0},
caps={status=caps.statusMovesPerTeam,evasion=caps.evasionMovesPerTeam,stall=caps.stallMovesPerTeam,sleep=caps.sleepMovesPerTeam,protect=caps.protectMovesPerTeam}}
end

function RC.pickMoveset(stream,data,def,ids,role,generation,personality,team,tier)
local chosen=Tactics.moveset(stream,data,def,ids,{role=role,generation=generation,team=team,
personality=type(personality)=="table" and personality.id or personality,
cap=tonumber(tier and tier.movePowerTarget),spread=tonumber(tier and tier.moveSearchJitter)})
if #chosen==0 then chosen={generation==3 and 33 or "TACKLE"} end
return chosen
end

local function typeMultiplier(data,attackType,defenderTypes)
local chart=data and data.type_chart
if type(chart)~="table" or type(chart.matchups)~="table" then
return Tactics and math.floor(Tactics.effectiveness(attackType,defenderTypes)*10) or nil
end
local mult=10
for _,row in ipairs(chart.matchups) do
if row.attacker==attackType then
for _,defType in ipairs(defenderTypes or {}) do
if row.defender==defType then
mult=math.floor(mult*(tonumber(row.multiplier) or 10)/10)
break
end
end
end
end
return mult
end

local function moveProfile(data,row,def)
local p={damage=0,strong=0,stab=0,support=0,status=0,stall=0,setup=0,speedControl=0,priority=0}
local ownTypes={};for _,t in ipairs((def and def.types) or {}) do ownTypes[t]=true end
for _,mv in ipairs(row.moves or {}) do
local id=type(mv)=="table" and mv.id or mv
local m=data and data.moves and data.moves[id]
if m then
local power=tonumber(m.power) or 0
if power>0 then
p.damage=p.damage+1
if power>=70 then p.strong=p.strong+1 end
if m.type and ownTypes[m.type] then p.stab=p.stab+1 end
else p.support=p.support+1 end
if Tactics.isSetup(m,id) then p.setup=p.setup+1 end
if Tactics.controlsSpeed(m,id) then p.speedControl=p.speedControl+1 end
if Tactics.isPriority(m,id) then p.priority=p.priority+1 end
local group=Tactics.group(m,id)
if group=="status" or group=="stall" then p[group]=p[group]+1 end
end
end
return p
end

local function roleRealizationScore(role,p)
if role=="sweeper" then return (p.damage>=2 and 1.3 or -.7)+(p.stab>0 and .6 or -.2)+(p.strong>0 and .4 or 0) end
if role=="setup_sweeper" then return (p.setup>0 and 1.6 or -1.2)+(p.damage>0 and .8 or -1.0) end
if role=="wallbreaker" then return (p.damage>=2 and 1.0 or -.7)+(p.strong>0 and 1.1 or -.6) end
if role=="bulky_attacker" then return (p.damage>=2 and 1.1 or -.6)+(p.stab>0 and .5 or 0) end
if role=="revenge_killer" then return (p.damage>=2 and .8 or -.6)+(p.priority>0 and 1.0 or 0) end
if role=="speed_control" then return (p.speedControl>0 and 1.7 or -1.1)+(p.damage>0 and .5 or -.5) end
if role=="suicide_lead" then return (p.damage>0 and .6 or -.8)+(p.support>0 and .7 or 0) end
if role=="wall" or role=="cleric" or role=="support" or role=="phazer" or role=="pivot" then
return (p.damage>0 and .45 or -.8)+(p.support>0 and .85 or -.45)
end
return p.damage>0 and .4 or -.5
end

local function defensiveSynergy(data,members)
local attackTypes={}
local chart=data and data.type_chart
for _,row in ipairs(type(chart)=="table" and chart.matchups or {}) do attackTypes[row.attacker]=true end
local exposed,covered,maxWeak=0,0,0
for attackType in pairs(attackTypes) do
local weak,resist=0,0
for _,member in ipairs(members or {}) do
local def=data and data.pokemon and data.pokemon[member.species]
local mult=def and typeMultiplier(data,attackType,def.types)
if mult and mult>10 then weak=weak+1 elseif mult and mult<10 then resist=resist+1 end
end
if weak>maxWeak then maxWeak=weak end
if weak>=3 then
if resist>0 then covered=covered+1 else exposed=exposed+1 end
end
end
return {exposed=exposed,covered=covered,maxWeak=maxWeak}
end

function RC.teamQuality(data,members,roles,tier,opts)
opts=opts or {}

local archetype=opts.archetype
local score=0
local typeCounts,attackTypes={},{}
local teamProfile={damage=0,strong=0,stab=0,support=0,status=0,stall=0,setup=0,speedControl=0,priority=0}
local itemCounts={}
for i,row in ipairs(members or {}) do
local def=data and data.pokemon and data.pokemon[row.species]
if def then
score=score+RC.powerWeight(tier,def.baseStats)*4
score=score+RC.roleScore((roles and roles[i]) or "support",def.baseStats)/120
local floor=tonumber(tier and tier.powerFloor)
if floor then
local deficit=math.max(0,floor-RC.powerIndex(def.baseStats))
score=score-math.min(3.2,deficit/42)
end
for _,t in ipairs(def.types or {}) do typeCounts[t]=(typeCounts[t] or 0)+1 end
end
local damaging=0
for _,mv in ipairs(row.moves or {}) do
local id=type(mv)=="table" and mv.id or mv
local m=data and data.moves and data.moves[id]
if m and (m.power or 0)>0 then
damaging=damaging+1
if m.type then attackTypes[m.type]=true end
score=score+math.min(1.2,(tonumber(m.power) or 0)/100)
end
end
score=score+(damaging>0 and 1.8 or -5)
local profile=moveProfile(data,row,def)
for key in pairs(teamProfile) do teamProfile[key]=teamProfile[key]+(profile[key] or 0) end
score=score+roleRealizationScore((roles and roles[i]) or "support",profile)
if row.item then itemCounts[row.item]=(itemCounts[row.item] or 0)+1 end

end
local distinctTypes=0
for _,count in pairs(typeCounts) do
distinctTypes=distinctTypes+1
if count>3 then score=score-(count-3)*1.4 end
end
local distinctAttacks=0;for _ in pairs(attackTypes) do distinctAttacks=distinctAttacks+1 end
score=score+distinctTypes*1.0+distinctAttacks*1.15

score=score+math.min(6,distinctAttacks)*.25
score=score+math.min(6,teamProfile.stab)*.35+math.min(6,teamProfile.strong)*.22

local defense=defensiveSynergy(data,members)
score=score-defense.exposed*1.8-math.max(0,defense.maxWeak-3)*.9+defense.covered*.35

if archetype=="balanced" then
score=score+(teamProfile.support>=2 and 1.0 or -.8)+(teamProfile.damage>=8 and .7 or -.4)
elseif archetype=="hyper_offense" then
score=score+(teamProfile.strong>=4 and 1.4 or -.7)+(teamProfile.damage>=10 and .9 or -.5)
elseif archetype=="bulky_offense" then
score=score+(teamProfile.damage>=8 and .8 or -.4)+(teamProfile.support>=1 and .5 or 0)
elseif archetype=="stall" then
score=score+(teamProfile.support>=3 and 1.2 or -.8)+(teamProfile.damage>=4 and .5 or -.5)
elseif archetype=="setup_sweep" then
score=score+(teamProfile.setup>=1 and 1.8 or -1.2)+(teamProfile.damage>=7 and .5 or -.4)
elseif archetype=="speed_control" then
score=score+(teamProfile.speedControl>=1 and 1.8 or -1.2)+(teamProfile.damage>=7 and .5 or -.4)
end
for _,count in pairs(itemCounts) do if count>1 then score=score-(count-1)*.35 end end
return score
end

return RC
