local V=... or {}

-- Chooses what an opponent does in a double battle. Skill runs from 0 (anything goes) to 1 (always the best it can see).
local C={}

local Tactics=V.MoveTactics

local charts=setmetatable({},{__mode="k"})

local function effectiveness(data,attack,types)
local matchups=type(data.type_chart)=="table" and data.type_chart.matchups
if type(matchups)~="table" then return Tactics.effectiveness(attack,types) end
local map=charts[matchups]
if not map then
map={};charts[matchups]=map
for _,row in ipairs(matchups) do map[row.attacker]=map[row.attacker] or {};map[row.attacker][row.defender]=(tonumber(row.multiplier) or 10)/10 end
end
local out,seen=1
for _,t in ipairs(types) do if t~=seen then out=out*(map[attack] and map[attack][t] or 1);seen=t end end
return out
end

local function typesOf(adapter,s)
local def=adapter.data.pokemon and adapter.data.pokemon[s.mon.species]
if V.Abilities and V.Abilities.types then
local ok,types=pcall(V.Abilities.types,adapter.k,adapter.generation==2 and s.mon or s.battler)
if ok and type(types)=="table" and types[1] then return types end
end
return s.battler and s.battler.types or def and def.types or {}
end

local function stage(s,...)
for _,key in ipairs({...}) do local v=tonumber(s.stages and s.stages[key]);if v and v~=0 then return v end end
return 0
end

local function staged(value,n) return n>=0 and value*(2+n)/2 or value*2/(2-n) end

local function stat(s,key,special)
local stats=s.mon.stats or {}
if key=="attack" then
return special and staged(tonumber(stats.specialAttack or stats.special) or 50,stage(s,"specialAttack","special"))
or staged(tonumber(stats.attack) or 50,stage(s,"attack"))
end
return special and staged(tonumber(stats.specialDefense or stats.special) or 50,stage(s,"specialDefense","special"))
or staged(tonumber(stats.defense) or 50,stage(s,"defense"))
end

local function volatile(adapter,s) return adapter.generation==2 and (s.mon.volatile or {}) or s.battler or {} end

local function substitute(v) return (tonumber(v.substitute or v.substituteHP) or 0)>0 end

local function confused(v) return v.confuseCount~=nil or v.confusedTurns~=nil end

local function seeded(v) return v.leechSeed~=nil and v.leechSeed~=false or v.seeded==true or v.leechSeeded==true end

local WALLED={LEVITATE={GROUND=true},VOLT_ABSORB={ELECTRIC=true},LIGHTNING_ROD={},WATER_ABSORB={WATER=true},FLASH_FIRE={FIRE=true}}

local LEVEL_DAMAGE={[69]=1,[101]=1,[149]=.75}

local SET_DAMAGE={[49]=20,[82]=40}

-- How much of the target's remaining health a move should take, 1 or more meaning a likely knock-out.
local function share(core,s,t,def,id,spread)
local adapter=core.adapter;local data=adapter.data
local types=typesOf(adapter,t)
local multiplier=effectiveness(data,def.type,types)
if multiplier<=0 then return 0 end
local ability=adapter:abilityInfo(t.mon)
if ability and WALLED[ability] and WALLED[ability][def.type] then return 0 end
if ability=="WONDER_GUARD" and multiplier<=1 then return 0 end
local n=Tactics.number(def,id) or 0
local hp=math.max(1,tonumber(t.mon.hp) or 1);local level=tonumber(s.mon.level) or 50
local accuracy=tonumber(def.accuracy) or 100;if accuracy<=0 or accuracy>100 then accuracy=100 end
if LEVEL_DAMAGE[n] then return level*LEVEL_DAMAGE[n]/hp end
if SET_DAMAGE[n] then return SET_DAMAGE[n]/hp*accuracy/100 end
if n==162 then return .5*accuracy/100 end
local power=Tactics.power(def,id,adapter.generation)
if not power then
local listed=tonumber(def.power) or 0
power=listed>1 and listed*.75*accuracy/100 or 35
end
local special=(def.category or Tactics.side(def))=="special"
local damage=(math.floor(2*level/5+2)*power*stat(s,"attack",special)/math.max(1,stat(t,"defense",special))/50+2)*.92*multiplier
for _,own in ipairs(typesOf(adapter,s)) do if own==def.type then damage=damage*1.5;break end end
if s.mon.status=="BRN" and not special then damage=damage*.5 end
local screens=adapter.screens and adapter.screens[t.side] or {}
local up=special and (screens.lightScreen or t.battler and t.battler.lightScreen) or not special and (screens.reflect or t.battler and t.battler.reflect)
if up and up~=0 then damage=damage*.5 end
if spread then damage=damage*.5 end
return damage/hp
end

local function worthOf(amount) return amount>=1 and 1.35+math.min(.1,(amount-1)*.05) or amount^.85 end

local IMMUNE={toxic={POISON=true,STEEL=true},burn={FIRE=true},seed={GRASS=true}}

local function physicalHitter(s)
local stats=s.mon.stats or {}
return (tonumber(stats.attack) or 0)>=(tonumber(stats.specialAttack or stats.special) or 0)
end

-- What a move that deals no damage is worth against one target, or for the user when it is aimed at itself.
local function trick(core,s,t,def,id,kind,quality)
local adapter=core.adapter;local own=volatile(adapter,s)
local health=(tonumber(s.mon.hp) or 0)/adapter:maxHP(s.mon)
local foes=core:aliveSlots(s.side=="player" and "enemy" or "player")
local allies=core:aliveSlots(s.side)
if t and t.side~=s.side then
local v=volatile(adapter,t)
if substitute(v) then return 0 end
local types=typesOf(adapter,t)
local immune=IMMUNE[kind];if immune then for _,x in ipairs(types) do if immune[x] then return 0 end end end
local left=(tonumber(t.mon.hp) or 0)/adapter:maxHP(t.mon)
if kind=="sleep" or kind=="para" or kind=="burn" or kind=="toxic" then
if t.mon.status then return 0 end
if def.type=="ELECTRIC" and effectiveness(adapter.data,def.type,types)<=0 then return 0 end
if kind=="sleep" then return quality*.85*(.4+.6*left) end
if kind=="para" then return quality*(adapter:speed(t)>adapter:speed(s) and .72 or .42)*(.4+.6*left) end
if kind=="burn" then return quality*(physicalHitter(t) and .72 or .4)*(.4+.6*left) end
return quality*.7*left
end
if kind=="confuse" then return confused(v) and 0 or quality*.6*left end
if kind=="seed" then return seeded(v) and 0 or quality*.7*left end
if kind=="weaken" then return math.min(stage(t,"attack"),stage(t,"specialAttack","special"))<=-2 and 0 or quality*.5*left end
if kind=="slow" then return stage(t,"speed")<=-2 and 0 or quality*.5*left end
if kind=="taunt" then return quality*.35*left end
if kind=="blind" then return stage(t,"accuracy")<=-2 and 0 or quality*.4 end
return .1
end
if kind=="heal" then return health<.6 and quality*(1.25-health) or 0 end
if kind=="attack" or kind=="curse" then return health>.55 and stage(s,"attack")<2 and .62*quality*health or 0 end
if kind=="special" then return health>.55 and stage(s,"specialAttack","special")<2 and .62*quality*health or 0 end
if kind=="agility" then
if stage(s,"speed")>=2 or health<.5 then return 0 end
for _,foe in ipairs(foes) do if adapter:speed(foe)>adapter:speed(s) then return .55*quality/.65 end end
return .05
end
if kind=="amnesia" then return health>.6 and stage(s,"specialDefense","special")<2 and .5*quality or 0 end
if kind=="guard" then return health>.6 and stage(s,"defense")<2 and .55*quality or 0 end
if kind=="evade" then return stage(s,"evasion")<2 and .4*quality or 0 end
if kind=="double" then return (own.focusEnergy or own.pumped) and 0 or health>.7 and .5*quality or 0 end
if kind=="screen" then
local screens=adapter.screens and adapter.screens[s.side] or {};local n=Tactics.number(def,id)
local up=n==115 and (screens.reflect or own.reflect) or n==113 and (screens.lightScreen or own.lightScreen) or n==219 and screens.safeguard or n==54 and (screens.mist or own.mist)
return (not up or up==0) and .68*quality or 0
end
if kind=="protect" then return s.aiGuarded==core.turn-1 and 0 or #allies>1 and .26 or .16 end
if kind=="rain" or kind=="sun" then
local weather=adapter.generation==2 and adapter.k.weather or ((V.AbilityWeather and V.AbilityWeather.get(adapter.k,1)) or {}).kind
return tostring(weather or ""):lower():find(kind,1,true) and 0 or .5*quality/.5
end
if kind=="bell" then
local ill=0;for _,mon in ipairs(core:party(s.side)) do if V.DoublesCore.healthy(mon) and mon.status then ill=ill+1 end end
return ill*.38*quality
end
if kind=="spikes" then
local laid=adapter.spikes and adapter.spikes[s.side=="player" and "enemy" or "player"]
return not laid and #core:bench(s.side=="player" and "enemy" or "player")>1 and .7*quality or 0
end
if kind=="help" then return #allies>1 and .5*quality or 0 end
return .1
end

local function random(core) return core.rng(0,1000)/1000 end

function C.skill(host,generation)
local set=tonumber(host and host.cbeAiSkill)
if set then return math.max(0,math.min(1,set)) end
local trainer=host and host.trainer
if not trainer then return 0 end
if generation==2 then
local attributes=trainer.attributes;if type(attributes)~="table" then return .5 end
local n,word=0,(tonumber(attributes[4]) or 0)+(tonumber(attributes[5]) or 0)*256
while word>0 do n=n+word%2;word=math.floor(word/2) end
return math.min(.9,.35+n*.07)
end
return math.min(.85,.4+#(type(host.enemyAIMods or trainer.aiMods)=="table" and (host.enemyAIMods or trainer.aiMods) or {})*.15)
end

function C.choose(core,s,options,skill)
local adapter=core.adapter
if core.aiTurn~=core.turn then core.aiTurn=core.turn;core.aiDoomed={} end
local best,score,doom
for _,option in ipairs(options) do
local def=adapter:moveDef(option.id);local targets,mode=core:targets(s,def)
local n=Tactics.number(def,option.id)
local kind,quality=Tactics.kind(def,option.id)
local function consider(target,value,kills)
value=value+(random(core)-.5)*(1-skill)*1.1+random(core)*.03
if not score or value>score then best,score,doom={option=option,target=target,mode=mode},value,kills end
end
if (tonumber(def.power) or 0)>0 then
local spread=mode=="foes" or mode=="all-other"
local gone=n==120 or n==153
local function value(id)
local t=core.slots[id];local amount=share(core,s,t,def,option.id,spread and #targets>1)
if substitute(volatile(adapter,t)) then amount=math.min(amount,.45) end
return amount
end
if spread then
local sum,kills=0,{}
for _,id in ipairs(targets) do
local amount=value(id)
if core.slots[id].side~=s.side then
sum=sum+worthOf(amount)*(core.aiDoomed[id] and .35 or 1)
if amount>=1 then kills[#kills+1]=id end
else sum=sum-worthOf(amount)*1.15 end
end
if gone then sum=sum*.8-(tonumber(s.mon.hp) or 0)/adapter:maxHP(s.mon)*.9 end
consider(targets[1],sum,kills)
else
for _,id in ipairs(targets) do
if core.slots[id].side~=s.side then
local amount=value(id);local worth=worthOf(amount)*(core.aiDoomed[id] and .35 or 1)
if n==138 and core.slots[id].mon.status~="SLP" then worth=0 end
if (n==173 or n==214) and s.mon.status~="SLP" then worth=0 end
if Tactics.isPriority(def,option.id) and amount>=1 then worth=worth+.12 end
consider(id,worth,amount>=1 and {id} or nil)
end
end
end
elseif mode=="self" or mode=="side" or mode=="field" then
consider(targets[1],kind and trick(core,s,nil,def,option.id,kind,quality) or .06)
elseif mode=="foes" or mode=="all-other" then
local sum=0
for _,id in ipairs(targets) do local t=core.slots[id];if t.side~=s.side then sum=sum+(kind and trick(core,s,t,def,option.id,kind,quality) or .06) end end
consider(targets[1],sum*.8)
else
for _,id in ipairs(targets) do
local t=core.slots[id]
if t.side~=s.side then consider(id,(kind and trick(core,s,t,def,option.id,kind,quality) or .06)*(core.aiDoomed[id] and .2 or 1)) end
end
end
end
if best then
for _,id in ipairs(doom or {}) do core.aiDoomed[id]=true end
if Tactics.kind(adapter:moveDef(best.option.id),best.option.id)=="protect" then s.aiGuarded=core.turn end
end
return best
end

-- The bench member that hits the Pokemon now facing it hardest while taking the least back.
function C.replacement(core,side,bench)
local adapter=core.adapter;local best,score
local foes=core:aliveSlots(side=="player" and "enemy" or "player")
for _,index in ipairs(bench) do
local mon=core:party(side)[index];local def=adapter.data.pokemon and adapter.data.pokemon[mon.species]
local types=def and def.types or {};local value=0
for _,foe in ipairs(foes) do
local top=0
for _,mv in ipairs(mon.moves or {}) do
local move=adapter:moveDef(mv.id or mv.move)
if move and (tonumber(move.power) or 0)>0 then
local hit=effectiveness(adapter.data,move.type,typesOf(adapter,foe))*(Tactics.power(move,mv.id,adapter.generation) or 30)
for _,t in ipairs(types) do if t==move.type then hit=hit*1.5;break end end
if hit>top then top=hit end
end
end
local taken=0
for _,t in ipairs(typesOf(adapter,foe)) do taken=math.max(taken,effectiveness(adapter.data,t,types)) end
value=value+top/100-taken*.5
end
value=value+(tonumber(mon.hp) or 0)/adapter:maxHP(mon)*.4
if not score or value>score then best,score=index,value end
end
return best
end

return C
