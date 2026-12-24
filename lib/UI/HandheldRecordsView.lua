-- Gen 1 and Gen 2 Pokédex and trainer card on the shared pages.
local X=...
local Pages,Kit,view=X.pages,X.kit,X.view
local M={version=1}
local G=love.graphics
local TABS={'INFO','AREA','MOVES','TM / HM'}
local previews=setmetatable({},{__mode='k'})
local memos=setmetatable({},{__mode='k'})
-- The live model pool keys on the mon table, so each species keeps one.
local function preview(def)
if not (def and def.id) then return nil end
local mon=previews[def]
if not mon then mon={species=def.id,nationalDex=def.dex,dex=def.dex};previews[def]=mon end
return mon
end
local function memo(game,def)
local epoch,ability=X.epoch(),X.abilitySetting(game)
local m=memos[def]
if m and m.epoch==epoch and m.ability==ability then return m end
m={epoch=epoch,ability=ability,types={}}
for i,value in ipairs(def.types or {}) do
local label=X.typeLabel(value)
if label and label~=m.types[1] then m.types[#m.types+1]=label end
end
local kind=def.dexEntry and def.dexEntry.kind
m.category=kind and (view.clean(kind):upper()..' POKéMON') or 'POKéMON'
m.facts={{'HEIGHT',X.height(def)},{'WEIGHT',X.weight(def)}}
m.hidden={{'HEIGHT','?????'},{'WEIGHT','?????'}}
if m.facts[1][2]=='N/A' and m.facts[2][2]=='N/A' then m.facts,m.hidden={},{} end
local name=X.ability(game,def)
-- Abilities only exist here when the player turned them on.
if name and not tostring(name):find('^NOT USED') then
local row={'ABILITY',name};m.facts[#m.facts+1]=row;m.hidden[#m.hidden+1]=row
end
memos[def]=m
return m
end
local function number(def) return ('%03d'):format(tonumber(def and def.dex) or 0) end

-- entries are {id,def,seen,caught,reference}
function M.list(game,o)
local entry=o.entries[o.index]
local known=entry and (entry.seen or entry.caught or entry.reference)
X.near(o.entries,o.index,function(at)
local e=o.entries[at];return e and (e.seen or e.caught or e.reference) and preview(e.def) or nil
end)
local hint=o.toggle and ('   SELECT '..(o.additions and 'POKéDEX' or 'COLOSSEUMDEX')) or ''
return view.paint(game,o.additions and 'COLOSSEUMDEX' or 'POKéDEX',Pages.dexList,{
rows=o.entries,index=o.index,counts='SEEN '..(o.seen or 0)..'  /  CAUGHT '..(o.caught or 0),
format=function(e)
local owned=e.caught and '● ' or ''
return number(e.def)..'  '..owned..((e.seen or e.caught or e.reference) and view.clean(e.def and e.def.name or e.id) or '-----')
end,
model=known and preview(entry.def) or nil,owner='dex',menu=o.menu,message=o.message,
footer='A DETAILS'..hint..(o.listMenu and '   START LIST MENU' or '')..'   B BACK'})
end
function M.entry(game,o)
local def=o.def;local m=memo(game,def)
return view.paint(game,o.title or 'POKéDEX',Pages.dexEntry,{
title=number(def)..'  '..view.clean(def.name or 'UNKNOWN'),category=m.category,facts=o.caught and m.facts or m.hidden,types=m.types,
model=preview(def),owner='dex',text=o.text,tabs=not o.plain and TABS or nil,tab=1,
footer=o.plain and (o.footer or 'A CONTINUE') or '← / → PAGE   ↑ / ↓ POKéMON   START CRY   A / B LIST'})
end
local FOOTER='← / → PAGE   ↑ / ↓ SCROLL   L / R POKéMON   A / B LIST'
local function first(rows,count,scroll) return math.max(1,math.min((scroll or 0)+1,math.max(1,#rows-count+1))) end
local function heading(def) return number(def)..'  '..view.clean(def and def.name or 'UNKNOWN') end
-- o.page is area, moves or machines; o.rows come from DexSources.
function M.data(game,o)
local moves=o.page~='area';local rows={}
for i,row in ipairs(o.rows or {}) do
rows[i]=moves and Pages.moveCells(row) or {view.clean(row.area),view.clean(row.method),row.levels,row.rate}
end
local count=moves and Pages.moveRows or Pages.habitatRows
return view.paint(game,o.title or 'POKéDEX',moves and Pages.dexMoves or Pages.dexHabitat,{
title=heading(o.def),rows=rows,first=first(rows,count,o.scroll),tabs=TABS,tab=o.page=='area' and 2 or o.page=='moves' and 3 or 4,
heading=o.page=='machines' and 'TM / HM COMPATIBILITY' or 'LEVEL-UP AND EGG MOVES',
empty=moves and (o.page=='machines' and 'It cannot use any TM or HM.' or 'No moves are recorded.')
or 'It cannot be found in this version. Trade for it, or bring it over from another game.',footer=FOOTER})
end
function M.dataRows(page) return page=='area' and Pages.habitatRows or Pages.moveRows end
-- Gen 2's listing order, type search and Unown pages.
function M.order(game,o)
return view.paint(game,'POKéDEX / ORDER',function(c)
c.panel(0,7,240,86);c.rows(o.rows,o.index,5,12,230,19)
c.panel(0,98,240,50);c.text(o.text or '',8,103,224,40,5.6,Kit.muted)
end,{footer='↑ / ↓ SELECT   A CONFIRM   B BACK'})
end
function M.search(game,o)
return view.paint(game,'POKéDEX / SEARCH',function(c)
c.panel(0,7,240,100)
for i,row in ipairs(o.rows) do
local y=13+(i-1)*22+(i>2 and 4 or 0)
c.panel(6,y,228,19,i==o.index)
c.line(row[1],14,y+2,90,15,5.5,i==o.index and Kit.accent or nil)
if row[2] then c.line('←  '..row[2]..'  →',104,y+2,124,15,5.5,nil,'center') end
end
c.panel(0,112,240,36);c.text(o.text or '',8,116,224,28,5,Kit.muted)
end,{footer='↑ / ↓ SELECT   ← / → TYPE   A CONFIRM   B BACK'})
end
function M.unown(game,o)
return view.paint(game,'POKéDEX / UNOWN',function(c)
c.panel(0,7,91,141);c.panel(96,7,144,141)
if o.picture then
G.push('all');G.translate(c.x+8*c.k,c.y+24*c.k);G.scale(c.k*75/56,c.k*75/56);o.picture();G.pop()
end
c.line(o.word or '',5,118,81,18,8,Kit.accent,'center')
for i=1,26 do
local letter=o.letters[i]
local x,y=101+((i-1)%6)*22.5,13+math.floor((i-1)/6)*26
c.panel(x,y,20.5,23,letter and i==o.index)
c.text(letter or '·',x,y+3,20.5,17,9,letter and (i==o.index and Kit.accent or Kit.ink) or Kit.dim,'center')
end
end,{footer='← / → LETTER   A / B BACK'})
end

-- ---------------------------------------------------------------- card
local function playTime(save)
local t=save.playTime
if type(t)=='table' then return ('%d:%02d'):format(t.hours or 0,t.minutes or 0) end
local s=math.floor(tonumber(t) or 0)
return ('%d:%02d'):format(math.floor(s/3600),math.floor(s/60)%60)
end
function M.card(card,gen2)
local career=X.career(card,gen2)
local save,player=career.save,career.player
local page=tonumber(gen2 and card.page or card.__colosseumPage) or 1
local groups=X.badgeGroups(card,gen2,career)
local o={name=tostring(player.name or save.name or (gen2 and 'GOLD' or 'RED')),
id=('ID %05d'):format(tonumber(player.id) or 0),footer='A TURN CARD   B CLOSE'}
if page==1 then
o.section='TRAINER RECORD';o.badges=groups;o.badgeNames=true
o.rows={{'MONEY','¥'..tostring(tonumber(gen2 and player.money or save.money) or 0)},
{'POKéDEX',career.caught},{'PLAY TIME',playTime(save)}}
o.portrait=function(c,x,y,w,h) X.trainerPortrait(card,gen2,c.x+x*c.k,c.y+y*c.k,w*c.k,h*c.k) end
else
o.section='BATTLE RECORD';o.footer='A CLOSE   B TURN CARD'
local function n(value) return value==nil and '--' or value end
o.rows={{'BATTLES WON',n(career.wins)},{'POKéMON FAINTED',n(career.fainted)},{'LEAGUE CLEARS',n(career.league)},
{'POKéMON CAUGHT',n(career.caught)},{'BADGES EARNED',n(career.badges)}}
end
return view.paint(card.game,'TRAINER CARD',Pages.card,o)
end
return M
