local V=... or {}

-- How useful a move is in a doubles battle, by its Gen 3 move number, so every game picks teams the same way.
local T={}

local function rows(text,visit)
for n,rest in text:gmatch('(%d+)=([^%s]+)') do visit(tonumber(n),rest) end
end

-- What is left of an attack's power once charging, recharging, recoil, locking in or side effects are counted.
local WORTH={}
rows([[
2=1.1 8=1.02 9=1.02 7=1.02 13=.35 19=.62 26=.9 34=1.1 36=.78 37=.68 38=.85 53=1.03 58=1.03 63=.42 66=.82 71=1.2 72=1.2
75=1.12 76=.36 80=.68 85=1.03 89=.88 91=.6 94=1.05 99=.3 120=0 130=.4 136=.9 138=0 141=1.2 143=.42 152=1.1 153=0 157=1.15
163=1.12 165=0 168=.85 173=0 177=1.12 188=1.06 192=.95 196=1.3 200=.7 202=1.2 205=.9 206=0 209=1.06 210=.8 221=1.15 222=.8
223=1.15 225=1.08 238=1.12 242=1.05 247=1.05 248=.5 253=.72 255=0 257=1.06 264=.32 276=.8 283=0 284=.7 291=.62 299=1.1
301=.9 307=.5 308=.5 314=1.1 315=.78 317=1.18 323=.7 330=1.05 338=.5 340=.6 341=1.1 342=1.08 343=.85 344=.85 348=1.12 353=.5
354=.78 3=3 4=3 31=3 42=3 131=3 140=3 154=3 198=3 292=3 331=3 333=3 350=3 24=2 41=2.1 155=2 167=5.2 252=1.1
]],function(n,v) WORTH[n]=tonumber(v) end)

-- Attacks whose listed power is not what they do; false means never worth a slot here.
local POWER={[12]=false,[32]=false,[90]=false,[329]=false,[20]=false,[35]=false,[83]=false,[128]=false,[250]=false,
[68]=false,[117]=false,[243]=false,[251]=false,[218]=false,[237]=false,[222]=71,[217]=38,[149]=38,[162]=48,[175]=32,[179]=32,
[49]=18,[82]=42,[283]=false,[255]=false,[173]=false,[138]=false,[228]=false,[165]=false}

-- Fixed damage ignores the user's own strength, which makes it good on walls and poor on attackers.
local FIXED={[69]=true,[101]=true}

local HELP={}
rows([[
147=sleep:1 79=sleep:.8 142=sleep:.8 95=sleep:.62 281=sleep:.62 47=sleep:.5 320=sleep:.5
86=para:.95 78=para:.72 137=para:.72 261=burn:.8 92=toxic:.78 77=toxic:.3 139=toxic:.15
109=confuse:.62 186=confuse:.45 207=confuse:.3 260=confuse:.3 48=confuse:.25
105=heal:1 135=heal:1 208=heal:1 303=heal:1 234=heal:.85 235=heal:.85 236=heal:.85 273=heal:.7 156=heal:.36 73=seed:.72 275=seed:.35
14=attack:1 339=attack:.95 349=attack:1.1 174=curse:.7 187=attack:.35 336=attack:.4 96=attack:.3 159=attack:.3
347=special:1.05 294=special:1 74=special:.55 97=agility:.65 133=amnesia:.6
322=guard:.55 334=guard:.4 112=guard:.4 151=guard:.4 106=guard:.12 110=guard:.12 111=guard:.12
113=screen:.72 115=screen:.72 219=screen:.35 54=screen:.1 182=protect:.68 197=protect:.68
270=help:.6 266=help:.6 191=spikes:.6 269=taunt:.55 227=taunt:.5 50=taunt:.35 259=taunt:.28
204=weaken:.55 297=weaken:.6 45=weaken:.25 321=weaken:.42 103=weaken:.38 313=weaken:.4 319=weaken:.38 39=weaken:.12 43=weaken:.12
184=slow:.5 178=slow:.45 81=slow:.18 164=double:.5 114=haze:.25 215=bell:.72 312=bell:.72 220=heal:.3 116=double:.12
240=rain:.5 241=sun:.5 104=evade:.3 107=evade:.35 28=blind:.15 108=blind:.15 148=blind:.12 134=blind:.12
]],function(n,v) local kind,quality=v:match('^(%a+):([%d%.]+)$');HELP[n]={kind=kind,quality=tonumber(quality)} end)

local GROUP={sleep='status',para='status',burn='status',toxic='status',confuse='status',heal='stall',seed='stall',evade='evasion',blind='evasion'}

local SETUP={attack=true,special=true,agility=true,curse=true,amnesia=true}

-- Slots a role wants filled by attacks, how much a further attack is worth to it, and what else it looks for.
local ROLES={
sweeper={attacks=3,lean=1.15,wants={attack=.95,special=.95,agility=.7,sleep=.6,para=.45,protect=.6,double=.5,rain=.9,sun=.9,curse=.4,heal=.35,burn=.3,taunt=.4,confuse=.25}},
setup_sweeper={attacks=2,lean=1.05,must={'attack','special','curse','agility','amnesia'},wants={attack=1.7,special=1.7,curse=1.4,agility=1.2,amnesia=1,double=.7,heal=.6,sleep=.6,protect=.45,para=.4}},
wallbreaker={attacks=3,lean=1.3,wants={attack=.6,special=.6,protect=.5,double=.45,sleep=.5,para=.35,taunt=.35,rain=.8,sun=.8}},
wall={attacks=2,lean=.5,must={'heal','seed'},wants={heal=1.4,seed=1,toxic=.95,burn=1,para=.75,sleep=.85,screen=.75,protect=.65,guard=.8,curse=.8,weaken=.55,confuse=.45,amnesia=.7}},
bulky_attacker={attacks=3,lean=.95,wants={heal=1.05,curse=1,attack=.9,special=.9,burn=.7,para=.65,sleep=.7,protect=.55,guard=.4,seed=.5,screen=.4,toxic=.4,amnesia=.6}},
support={attacks=2,lean=.55,wants={sleep=1.15,para=1.1,screen=1.05,help=1.05,burn=1,heal=.75,seed=.7,confuse=.75,protect=.7,slow=.85,weaken=.75,taunt=.75,bell=.6,spikes=.55,toxic=.6}},
pivot={attacks=3,lean=.9,wants={heal=1,para=.85,sleep=.85,burn=.85,protect=.7,seed=.6,confuse=.55,screen=.6,taunt=.5,slow=.5,weaken=.45,toxic=.5}},
cleric={attacks=2,lean=.5,must={'bell','heal'},wants={bell=1.5,heal=1.35,screen=1,sleep=.75,para=.8,protect=.6,help=.7,burn=.7,seed=.7,toxic=.55,confuse=.5}},
phazer={attacks=2,lean=.6,wants={spikes=1.1,burn=1,para=.95,toxic=1,heal=1,haze=1.2,weaken=.8,guard=.75,sleep=.8,taunt=.6,confuse=.6,seed=.7}},
revenge_killer={attacks=3,lean=1.15,quick=1.45,wants={para=.55,double=.5,protect=.55,agility=.5,sleep=.55,taunt=.45,rain=.7,sun=.7,attack=.45,special=.45}},
suicide_lead={attacks=3,lean=.9,quick=1.15,boom=true,wants={spikes=1.25,sleep=1,para=.85,screen=.85,taunt=.85,slow=.6,weaken=.55,confuse=.5}},
speed_control={attacks=2,lean=.95,quick=1.25,slow=1.3,must={'para','slow','agility'},wants={para=1.55,slow=1.2,agility=1.05,sleep=.75,protect=.6,taunt=.5,confuse=.45,help=.5}},
}

local LIKES={
aggressive={lean=.2,quick=1.1},technical={para=.2,taunt=.15,sleep=.1,protect=.15,coverage=.3},
defensive={heal=.3,protect=.25,screen=.25,seed=.25,guard=.2,toxic=.15,lean=-.1},
disruptive={sleep=.25,para=.3,burn=.3,confuse=.35,taunt=.35,seed=.2,weaken=.25,slow=.25,toxic=.2,lean=-.1},
setup={attack=.45,special=.45,curse=.4,agility=.35,amnesia=.35,guard=.25},
}

local PRIORITY={[98]=true,[183]=true,[245]=true,[252]=true}

local SLOWS={[196]=true,[317]=true,[341]=true}

function T.number(def,id)
if type(def)~='table' then return tonumber(id) end
return tonumber(def.colosseumMoveId) or tonumber(def.index) or tonumber(id)
end

function T.kind(def,id)
local row=HELP[T.number(def,id) or 0]
if row and (tonumber(def and def.power) or 0)<=1 then return row.kind,row.quality end
end

-- "status", "stall" or "evasion" for the moves a team may only carry a few of.
function T.group(def,id) return GROUP[T.kind(def,id) or ''] end

function T.isSetup(def,id) return SETUP[T.kind(def,id) or '']==true end

function T.controlsSpeed(def,id)
local n=T.number(def,id);local kind=T.kind(def,id)
return kind=='para' or kind=='slow' or kind=='agility' or SLOWS[n]==true or PRIORITY[n]==true
end

function T.isPriority(def,id) return PRIORITY[T.number(def,id) or 0]==true end

-- Power per use before the user's types and stats are counted, or nil when the move is not an attack worth using.
function T.power(def,id,generation)
if type(def)~='table' then return nil end
local n=T.number(def,id) or 0;local listed=tonumber(def.power) or 0
if listed<=0 or POWER[n]==false then return nil end
local power=POWER[n] or listed
if n==67 then power=listed>1 and listed or 55
elseif n==216 then if generation~=3 then return nil end;power=100
elseif n==311 then power=48 end
if power<=1 and not FIXED[n] then return nil end
local accuracy=tonumber(def.accuracy) or 100
if def.colosseumAlwaysHit or accuracy<=0 or accuracy>100 then accuracy=100 end
-- A miss costs more than its share: it also gives the turn away.
local hit=accuracy/100;if hit<.85 then hit=hit*(.7+.3*hit/.85) end
local worth=WORTH[n];if worth==nil then worth=1 end
if worth<=0 then return nil end
return power*hit*worth,FIXED[n]
end

local TYPES={{'NORMAL',.9},{'FIGHTING',.7},{'FLYING',1.2},{'POISON',.9},{'GROUND',.95},{'ROCK',.9},{'BUG',.8},{'GHOST',.6},{'STEEL',.85},
{'FIRE',.8},{'WATER',1.4},{'GRASS',1},{'ELECTRIC',.75},{'PSYCHIC_TYPE',.95},{'ICE',.65},{'DRAGON',.6},{'DARK',.75}}

local chart

local function matchup(attack)
if not chart then
chart={}
local Data=V.MtBattleBattleData
for _,row in ipairs(Data and Data.types and Data.types.TYPE_ROWS or {}) do
chart[row.attacker]=chart[row.attacker] or {};chart[row.attacker][row.defender]=row.multiplier/10
end
end
return chart[attack] or {}
end

function T.effectiveness(attack,types)
local row=matchup(attack);local out=1
local seen
for _,t in ipairs(types or {}) do if t~=seen then out=out*(row[t] or 1);seen=t end end
return out
end

local CATEGORY={FIRE=true,WATER=true,GRASS=true,ELECTRIC=true,PSYCHIC_TYPE=true,ICE=true,DRAGON=true,DARK=true}

local function side(def) return CATEGORY[def.type] and 'special' or 'physical' end

T.side=side

local function strength(def,id,ctx)
local power,fixed=T.power(def,id,ctx.generation)
if not power then return nil end
local best=math.max(1,ctx.attack,ctx.special)
if fixed then return 47*1.5*100/best end
local special=side(def)=='special'
local own=special and ctx.special or ctx.attack
local value=power*(own/best)^1.35
if ctx.types[def.type] then value=value*1.5 end
if ctx.cap then
local cap=ctx.cap*1.5
if value>cap then value=cap+(value-cap)*.3 end
end
if ctx.role.quick and T.isPriority(def,id) then value=value*1.9*ctx.role.quick end
if ctx.role.slow and SLOWS[T.number(def,id)] then value=value*ctx.role.slow end
return value
end

-- Every attack a Pokemon could use here, strongest first: {id=,def=,value=}.
function T.attacks(data,ids,ctx)
local out={}
for _,id in ipairs(ids or {}) do
local def=data.moves and data.moves[id];local value=def and strength(def,id,ctx)
if value and value>0 then out[#out+1]={id=id,def=def,value=value} end
end
table.sort(out,function(a,b) if a.value~=b.value then return a.value>b.value end;return tostring(a.id)<tostring(b.id) end)
return out
end

function T.context(def,role,opts)
opts=opts or {}
local b=def and def.baseStats or {};local types={}
for _,t in ipairs(def and def.types or {}) do types[t]=true end
return {types=types,attack=tonumber(b.attack) or 1,special=tonumber(b.specialAttack or b.special) or 1,
speed=tonumber(b.speed) or 1,bulk=(tonumber(b.hp) or 1)+(tonumber(b.defense) or 1)+(tonumber(b.specialDefense or b.special) or 1),
role=ROLES[role] or ROLES.pivot,generation=opts.generation,cap=opts.cap}
end

local function coverage(best,row,gain)
local sum=0;local against=matchup(row.def.type);local fixed=FIXED[T.number(row.def,row.id)]
for i,entry in ipairs(TYPES) do
local multiplier=against[entry[1]] or 1
if fixed and multiplier>0 then multiplier=1 end
local value=row.value*multiplier
if value>best[i] then sum=sum+(value-best[i])*entry[2];if gain then best[i]=value end end
end
return sum
end

-- The role whose job this Pokemon's own stats suit best.
function T.naturalRole(def)
local c=T.context(def,'pivot');local offence=math.max(c.attack,c.special)
if c.bulk>=300 and offence<75 then return 'wall' end
if c.speed>=95 and offence>=85 then return 'sweeper' end
if offence>=110 then return c.bulk>=250 and 'bulky_attacker' or 'wallbreaker' end
if c.bulk>=260 then return offence>=80 and 'bulky_attacker' or 'support' end
if c.speed>=85 then return 'revenge_killer' end
return offence<60 and 'support' or 'pivot'
end

-- True when a Pokemon has at least two attacks that can carry a fight.
function T.canFight(data,def,ids,generation)
local strong=0
for _,row in ipairs(T.attacks(data,ids,T.context(def,'pivot',{generation=generation}))) do if row.value>=38 then strong=strong+1 end end
return strong>=2
end

-- Four moves for one Pokemon. opts: role, generation, personality, cap (power a tier aims for), spread (0 exact to 1.5 loose),
-- team={covered={},counts={},caps={}} shared by the six so they do not all bring the same tricks.
function T.moveset(stream,data,def,ids,opts)
local ctx=T.context(def,opts.role,opts);local role=ctx.role
local likes=LIKES[opts.personality or ''] or {}
local loose=opts.personality=='unpredictable' and math.max(.65,opts.spread or 0) or opts.spread or 0
local function roll() return stream and 1+(stream:nextFloat()-.5)*.36*loose or 1 end
local team=opts.team or {};local counts=team.counts or {};local caps=team.caps or {};local covered=team.covered or {}
local added={}
local attacks=T.attacks(data,ids,ctx)
for _,row in ipairs(attacks) do
row.value=row.value*roll()
if not covered[row.def.type] then row.value=row.value*1.05 end
end
local best={};for i in ipairs(TYPES) do best[i]=0 end
local chosen,taken,utilities={},{},0
local function has(kind) return added[kind]~=nil end
local function take(row,kind)
chosen[#chosen+1]=row;taken[row.id]=true
if kind then
added[kind]=true;utilities=utilities+1
local group=GROUP[kind];if group then counts[group]=(counts[group] or 0)+1 end
if kind=='sleep' or kind=='protect' then counts[kind]=(counts[kind] or 0)+1 end
else coverage(best,row,true);covered[row.def.type]=true end
end
local physical,special=0,0
local typed={}
for _,row in ipairs(attacks) do
if side(row.def)=='special' then special=math.max(special,row.value) else physical=math.max(physical,row.value) end
typed[row.def.type]=math.max(typed[row.def.type] or 0,row.value)
end
local peak=math.max(physical,special)
local helpers={}
for _,id in ipairs(ids or {}) do
local move=data.moves and data.moves[id];local kind,quality=T.kind(move,id)
if kind then
local want=(role.wants[kind] or 0)+(likes[kind] or 0)
if kind=='attack' or kind=='curse' then
if physical<special*.9 then want=0 end
if kind=='curse' and (ctx.speed>75 or ctx.types.GHOST) then want=0 end
elseif kind=='amnesia' then
if opts.generation==1 then if special>=physical*.9 and role.wants.special then want,quality=role.wants.special,.95 end
elseif role.must and role.must[1]=='attack' then want=0 end
elseif kind=='special' then if special<physical*.9 then want=0 end
elseif kind=='agility' then if ctx.speed<45 or ctx.speed>115 then want=want*.5 end
elseif kind=='rain' then if (typed.WATER or 0)<peak*.85 then want=0 end
elseif kind=='sun' then if (typed.FIRE or 0)<peak*.85 then want=0 end
elseif kind=='heal' or kind=='seed' or kind=='guard' then want=want*math.max(.45,math.min(1.2,ctx.bulk/250)) end
if want>0 then helpers[#helpers+1]={id=id,def=move,kind=kind,value=want*quality*roll()} end
end
end
table.sort(helpers,function(a,b) if a.value~=b.value then return a.value>b.value end;return tostring(a.id)<tostring(b.id) end)
local function helper(only)
for _,row in ipairs(helpers) do
local group=GROUP[row.kind]
local room=not group or not caps[group] or (counts[group] or 0)<caps[group]
if (row.kind=='sleep' or row.kind=='protect') and caps[row.kind] and (counts[row.kind] or 0)>=caps[row.kind] then room=false end
if not taken[row.id] and not has(row.kind) and room and (not only or only[row.kind]) then
-- One way to boost, one way to heal and one lasting ailment are enough for one Pokemon.
local clash=SETUP[row.kind] and (has('attack') or has('special') or has('curse') or has('agility') or has('amnesia'))
or (row.kind=='toxic' or row.kind=='burn' or row.kind=='para' or row.kind=='sleep') and (has('toxic') or has('burn') or has('para') or has('sleep'))
or row.kind=='seed' and has('heal') or row.kind=='heal' and has('seed') or row.kind=='evade' and utilities>0
if not clash then return row end
end
end
end
local function attack()
local top,gain
for _,row in ipairs(attacks) do
if not taken[row.id] then
local value=coverage(best,row)
if not gain or value>gain then top,gain=row,value end
end
end
local held=0;for i,entry in ipairs(TYPES) do held=held+best[i]*entry[2] end
return top,held>0 and gain and gain/held or 1
end
if role.must then
local only={};for _,kind in ipairs(role.must) do only[kind]=true end
local row=helper(only)
if row and row.value>=.42 then take(row,row.kind) end
end
if role.boom and #attacks>1 and ctx.speed<100 then
for _,id in ipairs(ids or {}) do
local move=data.moves[id];local n=T.number(move,id)
if (n==153 or n==120) and utilities==0 then take({id=id,def=move,value=0},'boom');break end
end
end
-- One attack of its own type comes first whenever it has a decent one.
for _,row in ipairs(attacks) do
if ctx.types[row.def.type] and row.value>=peak*.6 then
local rival=attack()
if not ctx.types[rival.def.type] then take(row) end
break
end
end
for n=#chosen,3 do
local row,gain=attack();local hits=#chosen-utilities
if n>3 or not row or hits>=role.attacks or hits>1 and gain<.035 then break end
take(row)
end
while #chosen<4 do
local row,gain=attack();local other=helper()
local worth=row and math.min(1.15,gain*(4.2+(likes.coverage or 0)*4))*(role.lean+(likes.lean or 0)) or -1
if other and other.value>=.24 and other.value>worth then take(other,other.kind)
elseif row and (gain>.004 or not other) then take(row)
elseif other then take(other,other.kind)
elseif row then take(row)
else break end
end
-- Pokemon with almost nothing to learn still bring whatever they know.
for _,id in ipairs(ids or {}) do
if #chosen>=4 then break end
if not taken[id] and data.moves and data.moves[id] then take({id=id,def=data.moves[id],value=0},'filler') end
end
table.sort(chosen,function(a,b)
if (a.value>=20)~=(b.value>=20) then return a.value>=20 end
if a.value~=b.value then return a.value>b.value end
return tostring(a.id)<tostring(b.id)
end)
local out={};for i,row in ipairs(chosen) do out[i]=row.id end
return out
end

T.ROLES=ROLES

return T
