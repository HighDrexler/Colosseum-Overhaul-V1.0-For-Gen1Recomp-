-- Where every species comes from and what it can learn, for all three generations.
--
-- Everything is read from the running game's own tables: wild slots, gifts and
-- set battles found by walking each map's scripts, in-game trades, evolutions
-- and breeding. Only what the cartridge builds in code, with no table to read,
-- is listed by hand below.
--
-- D.rows(game,gen,species) -> {area,method,levels,rate}, wild places in walking
-- order. D.moves(game,gen,species,'level'|'machine') -> {tag,id,name,type,...}.
local V=... or {}
local req=V.engineRequire or require
local D={version=1}
local cache=setmetatable({},{__mode='k'})
local function clean(text)
return (tostring(text or ''):gsub('\\n',' '):gsub('[\r\n_]+',' '):gsub('%s+',' '):gsub('^%s+',''):gsub('%s+$',''))
end
local function upper(text) return (clean(text):upper():gsub('é','é')) end
-- "ROUTE 9" before "ROUTE 10".
local function natural(text) return (text:gsub('%d+',function(n) return ('%04d'):format(tonumber(n)) end)) end
local WILD,OTHER,MADE=1,2,3
-- One species' rows, gathered per place and method.
local function book()
local out={}
local function row(species,area,method,order)
local list=out[species];if not list then list={byKey={}};out[species]=list end
local key=area..'\1'..method;local r=list.byKey[key]
if not r then r={area=area,method=method,order=order,rates={}};list.byKey[key]=r;list[#list+1]=r end
return r
end
local function level(r,lo,hi)
lo,hi=tonumber(lo),tonumber(hi or lo)
if lo and lo>0 then r.lo=math.min(r.lo or lo,lo);r.hi=math.max(r.hi or hi,hi) end
end
local function wild(species,area,method,lo,hi,chance,time,places)
if not species or species==0 or species=='NO_ITEM' then return end
local r=row(species,area,method,WILD);level(r,lo,hi)
-- Several floors can share one name, so the best floor's chance is the one shown.
time=time or 'ANY';local place=r.rates[time] or {};r.rates[time]=place
place[places or 1]=(place[places or 1] or 0)+(chance or 0)
end
local function other(species,area,method,lo,hi)
if not species or species==0 then return end
local r=row(species,area,method,OTHER);level(r,lo,hi)
end
local function made(species,area,method) row(species,area,method,MADE) end
return out,wild,other,made
end
local TIMES={'MORN','DAY','NITE'}
-- One place's rods read as one line.
local function mergeRods(list)
local out,at={},{}
for _,r in ipairs(list or {}) do
local rod=r.order==WILD and r.method:match('^(%u+) ROD$')
local have=rod and at[r.area]
if have then
have.rods[rod]=true;have.lo,have.hi=math.min(have.lo,r.lo),math.max(have.hi,r.hi)
for time,places in pairs(r.rates) do
local mine=have.rates[time] or {};have.rates[time]=mine
for key,chance in pairs(places) do mine[tostring(key)..rod]=chance end
end
elseif rod then
local copy={area=r.area,order=WILD,rods={[rod]=true},lo=r.lo,hi=r.hi,rates={}}
for time,places in pairs(r.rates) do copy.rates[time]={};for key,chance in pairs(places) do copy.rates[time][tostring(key)..rod]=chance end end
at[r.area]=copy;out[#out+1]=copy
else out[#out+1]=r end
end
for _,r in pairs(at) do
local names={};for _,rod in ipairs({'OLD','GOOD','SUPER','ANY'}) do if r.rods[rod] then names[#names+1]=rod end end
r.method=table.concat(names,'/')..' ROD'
end
return out
end
local function finish(list)
local rows={}
for _,r in ipairs(mergeRods(list)) do
local best,times=0,{}
for time,places in pairs(r.rates) do
for _,chance in pairs(places) do best=math.max(best,chance) end
if time~='ANY' then times[time]=true end
end
local label=r.method
if next(times) and not (times.MORN and times.DAY and times.NITE) and not r.rates.ANY then
local names={};for _,t in ipairs(TIMES) do if times[t] then names[#names+1]=t end end
label=label..' '..table.concat(names,'/')
end
rows[#rows+1]={area=r.area,method=label,order=r.order,
levels=r.lo and (r.lo==r.hi and 'Lv.'..r.lo or 'Lv.'..r.lo..'-'..r.hi) or '',
rate=best>0 and (best<1 and '<1%' or math.floor(math.min(100,best)+.5)..'%') or ''}
end
table.sort(rows,function(a,b)
if a.order~=b.order then return a.order<b.order end
local x,y=natural(a.area),natural(b.area);if x~=y then return x<y end
return a.method<b.method
end)
return rows
end
-- ------------------------------------------------- scripts reachable per map
local function leaves(t,visit,depth)
for _,v in pairs(t) do
if type(v)=='string' then visit(v) elseif type(v)=='table' and depth<8 then leaves(v,visit,depth+1) end
end
end
-- visit(map,ops) once for every script a map can reach, following calls and jumps.
local function reach(scripts,maps,wanted,visit)
local follow,hit={},{}
for key,ops in pairs(scripts) do
if type(ops)=='table' then
for _,op in ipairs(ops) do if type(op)=='table' and wanted(op) then hit[key]=true;break end end
end
end
local function nextOf(key)
local list=follow[key];if list then return list end
list={};follow[key]=list
for _,op in ipairs(type(scripts[key])=='table' and scripts[key] or {}) do
if type(op)=='table' then
for field,v in pairs(op) do if field~='op' and type(v)=='string' and scripts[v]~=nil then list[#list+1]=v end end
end
end
return list
end
for id,map in pairs(maps) do
if type(map)=='table' then
local seen,queue={},{}
local function push(key) if scripts[key]~=nil and not seen[key] then seen[key]=true;queue[#queue+1]=key end end
leaves(map,push,0)
local at=1
while queue[at] do for _,key in ipairs(nextOf(queue[at])) do push(key) end;at=at+1 end
for _,key in ipairs(queue) do if hit[key] then visit(id,scripts[key]) end end
end
end
end
-- ---------------------------------------------------------------- Generation 1
local G1={slots={20,20,15,10,10,10,5,5,4,1}}
local FIELD={CAVERN='CAVE',CEMETERY='INSIDE',FACILITY='INSIDE'}
-- Handed over by the program itself, so no table lists them.
local GIFTS1={
{'EEVEE','CELADON MANSION','GIFT',25},{'LAPRAS','SILPH CO. 7F','GIFT',15},
{'HITMONLEE','FIGHTING DOJO','GIFT',30},{'HITMONCHAN','FIGHTING DOJO','GIFT',30},
{'MAGIKARP','ROUTE 4 POKéMON CENTER','GIFT',5},
{'OMANYTE','CINNABAR LAB','HELIX FOSSIL',30},{'KABUTO','CINNABAR LAB','DOME FOSSIL',30},
{'AERODACTYL','CINNABAR LAB','OLD AMBER',30},
{'SNORLAX','ROUTE 12','POKé FLUTE',30},{'SNORLAX','ROUTE 16','POKé FLUTE',30}}
local STARTERS1={{'BULBASAUR',"OAK'S LAB",'STARTER',5},{'CHARMANDER',"OAK'S LAB",'STARTER',5},{'SQUIRTLE',"OAK'S LAB",'STARTER',5}}
local YELLOW={{'PIKACHU',"OAK'S LAB",'STARTER',5},{'BULBASAUR','CERULEAN CITY','GIFT',10},
{'CHARMANDER','ROUTE 24','GIFT',10},{'SQUIRTLE','VERMILION CITY','GIFT',10}}
local PRIZES1={red={ABRA=9,CLEFAIRY=8,NIDORINA=17,DRATINI=18,SCYTHER=25,PORYGON=26},
blue={ABRA=6,CLEFAIRY=12,NIDORINO=17,PINSIR=20,DRATINI=24,PORYGON=18},
yellow={ABRA=15,VULPIX=18,WIGGLYTUFF=22,SCYTHER=30,PINSIR=30,PORYGON=26}}
local TRADES1={'ROUTE 11','ROUTE 2',nil,'CINNABAR LAB','VERMILION CITY','ROUTE 18','CERULEAN CITY',
'CINNABAR LAB','CINNABAR LAB','ROUTE 5'}
TRADES1[3]=nil
local function version1(data)
local field=data.field or {}
if type(data.version)=='string' and PRIZES1[data.version:lower()] then return data.version:lower() end
local ok,Version=pcall(req,'src.core.GameVersion')
local id=ok and tostring(Version.get()):lower()
if id and PRIZES1[id] then return id end
-- The first in-game trade is a different one in each cartridge family.
local t=field.trades and field.trades[1]
return t and t.get=='DUGTRIO' and 'yellow' or 'red'
end
local function build1(game)
local data=game.data or {};local out,wild,other,made=book()
local maps,field=data.maps or {},data.field or {}
local towns=field.townMap and (field.townMap.locations or field.townMap) or {}
-- The town map's own name first: every floor of a building reads as one place.
local function place(id)
local def=maps[id];local town=towns[id]
if type(town)=='table' and (town.name or town.label) then return upper(town.name or town.label) end
local name=type(def)=='table' and (def.name or def.label or def.displayName) or id
return upper(tostring(name):gsub('(%l)(%u)','%1 %2'):gsub('(%l)(%d)','%1 %2'))
end
out.place=place
for id,tables in pairs(data.encounters or {}) do
if type(tables)=='table' then
local tileset=type(maps[id])=='table' and maps[id].tileset
for kind,method in pairs({grass=FIELD[tileset] or 'GRASS',water='SURF'}) do
local t=tables[kind]
for i,slot in ipairs(type(t)=='table' and (t.slots or t) or {}) do
if type(slot)=='table' then wild(slot.species,place(id),method,slot.level,nil,G1.slots[i],nil,id) end
end
end
end
end
for id,slots in pairs(field.superRod or {}) do
for _,slot in ipairs(slots) do wild(slot.species,place(id),'SUPER ROD',slot.level,nil,100/#slots,nil,id) end
end
wild('MAGIKARP','ANY WATER','OLD ROD',5,nil,100)
wild('GOLDEEN','ANY WATER','GOOD ROD',10,nil,50);wild('POLIWAG','ANY WATER','GOOD ROD',10,nil,50)
for id,map in pairs(maps) do
for _,object in ipairs(type(map)=='table' and map.objects or {}) do
local species=object.pokemon or object.species
if species and object.level and data.pokemon and data.pokemon[species] then other(species,place(id),'STANDING',object.level) end
end
end
for i,trade in pairs(field.trades or {}) do
if type(trade)=='table' and TRADES1[i] and trade.give~=trade.get then
local def=data.pokemon and data.pokemon[trade.give]
other(trade.get,TRADES1[i],'TRADE '..upper(def and def.name or trade.give))
end
end
local version=version1(data)
for _,g in ipairs(GIFTS1) do other(g[1],g[2],g[3],g[4]) end
for _,g in ipairs(version=='yellow' and YELLOW or STARTERS1) do other(g[1],g[2],g[3],g[4]) end
for species,level in pairs(PRIZES1[version]) do other(species,'CELADON GAME CORNER','PRIZE',level) end
return out,made
end
local function branch(e) return 'LEVEL '..tostring(e.level) end
local HOW1={LEVEL=branch,CBE_LEVEL_FIRST=branch,CBE_LEVEL_SECOND=branch,
ITEM=function(e,item) return item(e.item) end,TRADE=function() return 'TRADE' end}
-- ---------------------------------------------------------------- Generation 2
local GRASS2,WATER2={30,30,20,10,5,4,1},{60,30,10}
local AREA2={CAVE='CAVE',DUNGEON='INSIDE',INDOOR='INSIDE',GATE='INSIDE'}
local function build2(game)
local data=game.data or {};local out,wild,other=book()
local maps=data.gen2Maps or data.maps or {};local enc=data.gen2Encounters or data.encounters or {}
local okNests,Nests=pcall(req,'src.core.gen2.Nests')
local function place(id)
local map=maps[id];if type(map)~='table' then return upper(id) end
local mark=okNests and map.landmark and Nests.landmark and Nests.landmark(data,map.landmark)
return upper(mark and mark.name or map.label or map.name or id)
end
out.place=place
local function method(id) return AREA2[type(maps[id])=='table' and maps[id].environment] or 'GRASS' end
local function grass(tables,label)
for id,t in pairs(tables or {}) do
for time,slots in pairs(type(t)=='table' and t.slots or {}) do
for i,slot in ipairs(slots) do wild(slot.species,place(id),label or method(id),slot.level,nil,GRASS2[i],time,id) end
end
end
end
grass(enc.grass);grass(enc.swarmGrass,'SWARM')
for _,row in ipairs({{enc.water,'SURF'},{enc.swarmWater,'SWARM'}}) do
for id,t in pairs(row[1] or {}) do
for i,slot in ipairs(type(t)=='table' and t.slots or {}) do wild(slot.species,place(id),row[2],slot.level,nil,WATER2[i],nil,id) end
end
end
for id,map in pairs(maps) do
local base=type(map)=='table' and map.fishGroup
for _,swarm in ipairs(enc.fishGroups and base and {'','_SWARM'} or {}) do
local group=enc.fishGroups[base..swarm]
-- Every map names a fishing group, but only the ones with a surfing table have water.
local wet=group and enc.water and enc.water[id]
for _,rod in ipairs(wet and {'old','good','super'} or {}) do
local label=(swarm~='' and 'SWARM ' or '')..rod:upper()..' ROD'
local before=0
for _,slot in ipairs(group[rod] or {}) do
local chance=((tonumber(slot.chance) or 0)-before)*100/256;before=tonumber(slot.chance) or before
local timed=slot.timeGroup and (slot.day and slot or enc.timeFishGroups and enc.timeFishGroups[slot.timeGroup])
if timed and timed.day then
for time,key in pairs({MORN='day',DAY='day',NITE='nite'}) do
local s=timed[key];if s then wild(s.species,place(id),label,s.level,nil,chance,time,id) end
end
else for _,time in ipairs(TIMES) do wild(slot.species,place(id),label,slot.level,nil,chance,time,id) end end
end
end
end
end
for _,row in ipairs({{enc.trees,'HEADBUTT'},{enc.rocks,'ROCK SMASH'}}) do
for id,name in pairs(row[1] or {}) do
for kind,slots in pairs(enc.treeSets and enc.treeSets[name] or {}) do
for _,slot in ipairs(type(slots)=='table' and slots or {}) do
wild(slot.species,place(id),row[2],slot.level,nil,tonumber(slot.chance),nil,id..tostring(kind))
end
end
end
end
for _,slot in ipairs(enc.bugContest or {}) do
if (tonumber(slot.chance) or 0)<=100 then wild(slot.species,'NATIONAL PARK','BUG CONTEST',slot.min,slot.max,tonumber(slot.chance)) end
end
for _,r in ipairs(enc.roamMons or {}) do other(r.species,'JOHTO ROUTES','ROAMING',r.level) end
local byIndex={}
for id,def in pairs(data.pokemon or {}) do if type(def)=='table' then byIndex[tonumber(def.index) or tonumber(def.dex) or 0]=id end end
local function species(value) return type(value)=='number' and byIndex[value] or data.pokemon and data.pokemon[value] and value or nil end
local events=data.gen2EventTables or data.events or {}
local ok,why=pcall(reach,data.gen2Scripts or {},maps,function(op)
return op.op=='givepoke' or op.op=='loadwildmon' or op.op=='giveegg' or op.op=='trade'
end,function(id,ops)
for _,op in ipairs(ops) do
local args=type(op)=='table' and op.args or {}
if type(op)~='table' then
elseif op.op=='givepoke' then other(species(op.species or args[1]),place(id),id:find('GAME_CORNER') and 'PRIZE' or id:find('ELMS_LAB') and 'STARTER' or 'GIFT',op.level or args[2])
elseif op.op=='giveegg' then other(species(op.species or args[1]),place(id),'EGG GIFT')
elseif op.op=='loadwildmon' then
local s=species(op.species or args[1])
-- Route 29's is the catching lesson, not a meeting.
if s and id~='ROUTE_29' then other(s,place(id),'STANDING',op.level or args[2]) end
elseif op.op=='trade' then
local t=events.trades and events.trades[(tonumber(op.trade or args[1]) or 0)+1]
if t then local give=data.pokemon[t.give];other(t.get,place(id),'TRADE '..upper(give and give.name or t.give)) end
end
end
end)
if not ok then D.lastError=why end
for _,row in pairs(events.oddEggs and events.oddEggs.rows or {}) do
if type(row)=='table' and row.species then other(row.species,'ROUTE 34 DAY-CARE','ODD EGG') end
end
other('SHUCKLE','CIANWOOD CITY','GIFT',15)
return out
end
local HOW2={CBE_LEVEL_FIRST=branch,CBE_LEVEL_SECOND=branch,
EVOLVE_LEVEL=function(e) return 'LEVEL '..tostring(e.level or e.param) end,
EVOLVE_ITEM=function(e,item) return item(e.item) end,
EVOLVE_TRADE=function(e,item) return e.item and e.item~='NO_ITEM' and 'TRADE '..item(e.item) or 'TRADE' end,
EVOLVE_HAPPINESS=function(e) return tostring(e.time or ''):find('NITE') and 'FRIENDSHIP NITE' or tostring(e.time or ''):find('DAY') and 'FRIENDSHIP DAY' or 'FRIENDSHIP' end,
EVOLVE_STAT=function(e)
local sign=({ATK_LT_DEF='<',ATK_GT_DEF='>',ATK_EQ_DEF='='})[e.comparison]
return 'LEVEL '..tostring(e.level or 20)..(sign and '  ATK'..sign..'DEF' or '')
end}
-- ---------------------------------------------------------------- Generation 3
local LAND3,WATER3={20,20,10,10,10,10,5,5,4,4,1,1},{60,30,5,4,1}
local FISH3={{'OLD ROD',70},{'OLD ROD',30},{'GOOD ROD',60},{'GOOD ROD',20},{'GOOD ROD',20},
{'SUPER ROD',40},{'SUPER ROD',40},{'SUPER ROD',15},{'SUPER ROD',4},{'SUPER ROD',1}}
local KANTO3={{63,'CELADON GAME CORNER','PRIZE',9,7},{35,'CELADON GAME CORNER','PRIZE',8,12},{147,'CELADON GAME CORNER','PRIZE',18,24},
{123,'CELADON GAME CORNER','PRIZE',25},{127,'CELADON GAME CORNER','PRIZE',nil,18},{137,'CELADON GAME CORNER','PRIZE',26,18},
{106,'FIGHTING DOJO','GIFT',25,25},{107,'FIGHTING DOJO','GIFT',25,25},
{1,"OAK'S LAB",'STARTER',5,5},{4,"OAK'S LAB",'STARTER',5,5},{7,"OAK'S LAB",'STARTER',5,5},
{243,'KANTO ROUTES','ROAMING',50,50},{244,'KANTO ROUTES','ROAMING',50,50},{245,'KANTO ROUTES','ROAMING',50,50}}
local VAR_SPECIES,VAR_LEVEL,VAR_TRADE=0x8004,0x8005,0x8008
local EVENT3={[151]=true,[249]=true,[250]=true,[380]=true,[381]=true,[386]=true}
local function build3(game)
local out,wild,other=book()
local P=req('src.core.game3.pokemon');local Space=req('src.core.game3.scripting.space')
local bundle=Space.ensureBundle(V.mod) or {};local events,scripts=bundle.events or {},bundle.scripts or {}
local maps=game.data and game.data.maps or {}
local version=tostring(req('src.core.GameVersion').get()):lower()
local kanto=version:find('fire') or version:find('leaf')
local function sectionName(id)
local def=maps[id];local sec=def and tonumber(def.regionMapSectionId)
if sec then
local ok,name=pcall(function()
if not kanto then return req('src.ui.game3.rse.mapsec').name(sec) end
local info=req('src.import.gba.map_sections_extract').getInfo(sec,id,0)
return info and info.resolved~=false and info.name or nil
end)
if name=='HIDEOUT' then return (version:find('ruby') and 'MAGMA' or 'AQUA')..' HIDEOUT' end
if ok and type(name)=='string' and name~='' and name~='???' then return name end
end
return tostring(id):gsub('^%u%u_',''):gsub('(%l)(%u)','%1 %2'):gsub('(%a)(%d)','%1 %2')
end
local names={}
local function place(id) local n=names[id];if not n then n=upper(sectionName(id));names[id]=n end;return n end
out.place=place
local Encounters=req('src.core.game3.encounters');Encounters.ensureLoaded()
for id,t in pairs(Encounters._tables or {}) do
-- The table also answers to map numbers and older names for the same map.
if maps[id] and type(t)=='table' then
t=t.variants and t.variants[1] or t
local kind=tonumber(maps[id] and maps[id].mapType)
local land=kind==4 and 'CAVE' or kind==8 and 'INSIDE' or kind==5 and 'DIVE' or 'GRASS'
for _,row in ipairs({{t.land or t.grass,land,LAND3},{t.water,kind==5 and 'DIVE' or 'SURF',WATER3},{t.rocks,'ROCK SMASH',WATER3}}) do
for i,slot in ipairs(type(row[1])=='table' and (row[1].slots or row[1].mons or row[1]) or {}) do
wild(tonumber(slot.species),place(id),row[2],slot.minLevel or slot.level,slot.maxLevel or slot.level,row[3][i],nil,id)
end
end
for i,slot in ipairs(type(t.fishing)=='table' and (t.fishing.slots or t.fishing.mons or t.fishing) or {}) do
local rod=FISH3[i];if rod then wild(tonumber(slot.species),place(id),rod[1],slot.minLevel,slot.maxLevel,rod[2],nil,id) end
end
end
end
local trades=req('src.core.game3.scripting.natives_trade').TRADES
-- A trade script names its trade, then copies that number for the shared routine.
local function tradesHere(ops,i)
local function copies(op) return type(op)=='table' and op.op=='copyvar' and op[1]==VAR_SPECIES and op[2]==VAR_TRADE end
local after=ops[i+1];if type(after)~='table' then return false end
local target=after.op=='call' and (after.target or after[1])
return copies(after) or type(target)=='string' and type(scripts[target])=='table' and copies(scripts[target][1])
end
local ok,why=pcall(reach,scripts,events,function(op)
return op.op=='givemon' or op.op=='giveegg' or op.op=='setwildbattle' or op.op=='setvar' and (op.var==VAR_TRADE or op.var==VAR_SPECIES)
end,function(id,ops)
for i,op in ipairs(ops) do
local species=tonumber(op.species or op[1])
if species and species>0 and species<0x1000 then
if op.op=='givemon' then other(species,place(id),'GIFT',op.level or op[2])
elseif op.op=='giveegg' then other(species,place(id),'EGG GIFT')
elseif op.op=='setwildbattle' then other(species,place(id),'STANDING',op.level or op[2]) end
end
if op.op=='setvar' and op.var==VAR_TRADE and tradesHere(ops,i) then
local t=trades[op.value]
if t then other(t.species,place(id),'TRADE '..upper(P.name(t.requestedSpecies))) end
elseif op.op=='setvar' and op.var==VAR_SPECIES then
-- The ticket-island legendaries go through one routine that takes species,
-- level and item; other scripts reuse those same variables for anything.
local lv,item,call=ops[i+1],ops[i+2],ops[i+3]
if type(lv)=='table' and lv.op=='setvar' and lv.var==VAR_LEVEL and lv.value>=30 and lv.value<=100
and type(item)=='table' and item.op=='setvar' and type(call)=='table' and call.op=='special' and EVENT3[P.national(op.value) or 0] then
other(op.value,place(id),'EVENT BATTLE',lv.value)
end
end
end
end)
if not ok then D.lastError=why end
if kanto then
for _,g in ipairs(KANTO3) do local level=g[version:find('leaf') and 5 or 4];if level then other(g[1],g[2],g[3],level) end end
else
for _,n in ipairs({252,255,258}) do other(P.speciesFromNational(n),'ROUTE 101','STARTER',5) end
other(P.speciesFromNational(version:find('sapphire') and 380 or 381),'HOENN ROUTES','ROAMING',40)
if version:find('emerald') then other(P.speciesFromNational(380),'HOENN ROUTES','ROAMING',40) end
wild(P.speciesFromNational(349),'ROUTE 119','ANY ROD',20,25,50)
end
return out
end
local FRIEND3={'FRIENDSHIP','FRIENDSHIP DAY','FRIENDSHIP NITE'}
local function how3(e,item)
local m=tonumber(e.method) or 0
if FRIEND3[m] then return FRIEND3[m] end
if m==4 or m>=8 and m<=14 then return 'LEVEL '..tostring(e.param) end
if m==5 then return 'TRADE' elseif m==6 then return 'TRADE '..item(e.param)
elseif m==7 then return item(e.param) elseif m==15 then return 'BEAUTY' end
return 'SPECIAL'
end
-- -------------------------------------------------------------- shared surface
local function species(game,gen)
local list={}
if gen==3 then
local P=req('src.core.game3.pokemon');local Items=req('src.core.game3.items_data')
local function item(id) return upper(Items.displayName(id)) end
for n=1,386 do
local sp=P.speciesFromNational(n)
if sp then
local evolutions={}
for _,e in ipairs(P.evolutions(sp) or {}) do
local into=tonumber(e.target or e[3]);if into and into>0 then evolutions[#evolutions+1]={into=into,how=how3(e,item)} end
end
list[#list+1]={id=sp,name=upper(P.name(sp)),evolutions=evolutions}
end
end
else
local data=game.data or {};local how=gen==2 and HOW2 or HOW1
local function item(id) local def=data.items and data.items[id];return upper(type(def)=='table' and def.name or id or 'STONE') end
for id,def in pairs(data.pokemon or {}) do
if type(def)=='table' and def.dex then
local evolutions={}
for _,e in ipairs(def.evolutions or {}) do
local into=e.into or e.species
if into then local f=how[e.method];evolutions[#evolutions+1]={into=into,how=f and f(e,item) or upper(e.method or 'SPECIAL')} end
end
list[#list+1]={id=id,name=upper(def.name or id),evolutions=evolutions}
end
end
end
return list
end
local function index(game,gen)
local key=gen==3 and req('src.core.game3.pokemon') or (game.data or game)
local have=cache[key];if have and have.gen==gen then return have end
local out=(gen==1 and build1 or gen==2 and build2 or build3)(game)
have={gen=gen,out=out,rows={},from={},names={},into={}}
for _,s in ipairs(species(game,gen)) do
have.names[s.id]=s.name;have.into[s.id]=s.evolutions
for _,e in ipairs(s.evolutions) do
local list=have.from[e.into] or {};have.from[e.into]=list
list[#list+1]={id=s.id,name=s.name,how=e.how}
end
end
cache[key]=have
return have
end
-- extra: rows the caller already knows (the added species' planned habitats).
function D.rows(game,gen,id,extra)
local have=index(game,gen)
local rows=not extra and have.rows[id];if rows then return rows end
rows=finish(have.out[id])
for _,r in ipairs(extra or {}) do rows[#rows+1]=r end
for _,e in ipairs(have.from[id] or {}) do rows[#rows+1]={area='EVOLVE '..e.name,method=e.how,levels='',rate='',order=MADE} end
if #rows==0 and gen>1 then
for _,e in ipairs(have.into[id] or {}) do
local grown=have.out[e.into];local further=have.into[e.into] or {}
if grown or further[1] and have.out[further[1].into] then
rows[#rows+1]={area='BREED '..(have.names[e.into] or tostring(e.into)),method='EGG',levels='Lv.5',rate='',order=MADE};break
end
end
end
if not extra then have.rows[id]=rows end
return rows
end
local machines=setmetatable({},{__mode='k'})
local function machineTags(data,gen)
local have=machines[data.items or data];if have then return have end
have={};machines[data.items or data]=have
for _,item in pairs(data.items or {}) do
if type(item)=='table' then
local m=item.machine;local move=type(m)=='table' and m.move or item.teaches
if move then
local tag=type(m)=='table' and m.kind and m.number and ('%s%02d'):format(m.kind,m.number) or item.tmLabel or item.name
have[move]=clean(tag)
end
end
end
return have
end
local function tagOrder(tag) return (tag:find('^HM') and '2' or tag:find('^TM') and '1' or '3')..natural(tag) end
-- which: 'level' (level-up moves, then egg moves) or 'machine'.
function D.moves(game,gen,id,which,known)
local rows={}
if gen==3 then
local P=req('src.core.game3.pokemon')
local function add(tag,move)
local def=P.battleMove(move)
if def then rows[#rows+1]={tag=tag,id=move,name=upper(P.moveName(move)),type=V.Gen3Summary.typeName(def.type),power=def.power,accuracy=def.accuracy,pp=def.pp} end
end
if which=='level' then
for _,row in ipairs(P.learnset(id) or {}) do add('Lv.'..tostring(row.level or row[1]),tonumber(row.move or row.moveId or row[2])) end
for _,move in ipairs(P.eggMoves(id) or {}) do add('EGG',tonumber(move)) end
else
for item=289,346 do
if P.canLearnTmItem(id,item) then add(item<339 and ('TM%02d'):format(item-288) or ('HM%02d'):format(item-338),P.moveFromTmItem(item)) end
end
end
return rows
end
local data=game.data or {};local def=data.pokemon and data.pokemon[id] or known or {}
local function add(tag,move)
local m=data.moves and data.moves[move]
if m then rows[#rows+1]={tag=tag,id=move,name=upper(m.name or move),type=D.typeLabel and D.typeLabel(m.type) or upper(m.type),
power=m.power,accuracy=m.accuracy,pp=m.pp} end
end
if which=='level' then
local learned={}
for i,move in ipairs(def.level1Moves or {}) do learned[#learned+1]={1,move,i} end
for i,e in ipairs(def.levelMoves or def.learnset or {}) do
if type(e)=='table' and e.move then learned[#learned+1]={tonumber(e.level) or 1,e.move,100+i} end
end
table.sort(learned,function(a,b) if a[1]~=b[1] then return a[1]<b[1] end;return a[3]<b[3] end)
for _,e in ipairs(learned) do add('Lv.'..e[1],e[2]) end
for _,move in ipairs(def.eggMoves or {}) do add('EGG',move) end
else
local tags,tutor=machineTags(data,gen),{}
for _,move in ipairs(data.pokemon and data.pokemon.tutorMoves or {}) do tutor[move]='TUTOR' end
-- An added species can list a later game's machine; this game has no way to use it.
for _,move in ipairs(def.tmhm or {}) do if tags[move] or tutor[move] then add(tags[move] or tutor[move],move) end end
table.sort(rows,function(a,b) return tagOrder(a.tag)<tagOrder(b.tag) end)
end
return rows
end
-- The name the location pages use for a map.
function D.place(game,gen,id) return index(game,gen).out.place(id) end
function D.reset() cache=setmetatable({},{__mode='k'});machines=setmetatable({},{__mode='k'}) end
return D
