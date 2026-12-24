local V=...
local req=V.engineRequire or require
local S=V.Gen3Services
local M={}
local function pokemon() return req('src.core.game3.pokemon') end
local function list(c,rows,cursor,first,model,owner,counts)
c.panel(0,7,98,141);c.text(counts or '',6,12,86,20,4.5,S.muted)
if model then c.model(model,3,34,92,104,owner) else c.text('NO DATA',8,68,82,13,7,S.muted,'center') end
c.rows(rows,cursor,103,7,137,15,first,9)
end
local function tabs(c,selected,labels) V.ServicePages.tabs(c,selected,labels) end
-- The mod's own pages beside the game's: where to find it, its moves, its TMs.
-- They sit over whichever native page is open, which waits underneath.
local PAGES={area={'WHERE TO FIND IT','It cannot be found in this version. Trade for it, or bring it over from another game.'},
moves={'LEVEL-UP AND EGG MOVES','No moves are recorded.'},machines={'TM / HM COMPATIBILITY','It cannot use any TM or HM.'}}
local function rows(page,species)
if M.rowsFor==species and M.rowsPage==page then return M.rowsList end
local game=V.Gen3Runtime.game or V.mod.game;local out={}
if page=='area' then
for i,r in ipairs(V.DexSources.rows(game,3,species)) do out[i]={r.area,r.method,r.levels,r.rate} end
else for i,r in ipairs(V.DexSources.moves(game,3,species,page=='moves' and 'level' or 'machine')) do out[i]=V.ServicePages.moveCells(r) end end
M.rowsFor,M.rowsPage,M.rowsList=species,page,out
return out
end
local function count(page) return page=='area' and V.ServicePages.habitatRows or V.ServicePages.moveRows end
local function scroll(d,species,step) d.scroll=math.max(0,math.min((d.scroll or 0)+step,#rows(d.page,species)-count(d.page))) end
local function sound(name)
pcall(function() req('src.core.game3.audio').playSe(req('src.core.game3.se_ids').resolve(name)) end)
end
local function data(c,d,species,labels,selected,footer,number)
local P=pokemon();local list=rows(d.page,species);local names=PAGES[d.page]
V.ServicePages[d.page=='area' and 'dexHabitat' or 'dexMoves'](c,{title=string.format('%03d  %s',number or P.national(species) or species,P.name(species)),
rows=list,first=(d.scroll or 0)+1,heading=names[1],empty=names[2],tabs=labels,tab=selected})
c.footer(footer)
end
local EMERALD={'AREA','CRY','SIZE','MOVES','TM / HM','BACK'}
local RUBY={'INFO','AREA','CRY','SIZE','MOVES','TM / HM'}
local function ruby() return req('src.ui.game3.rse.pokedex_gfx').manifest().assetLayout=='rs' end
local OWN={'moves','machines'}
local function info(c,texts,mon,owner)
c.panel(0,7,91,88);c.model(mon,1,9,89,85,owner);c.panel(96,7,144,88);c.panel(0,99,240,32)
for _,row in ipairs(texts or {}) do
if row.y>=90 then c.text(row.text,7,105,226,23,5)
elseif row.y>0 then c.text(row.text,math.max(103,row.x+7),row.y-9,math.max(1,233-row.x),14,5.7) end
end
end
function M.emerald(c,N,events,s)
s=s or N.active();if not s then return end
local P=pokemon();local page=s.page
local rs=ruby();local labels,shift=rs and RUBY or EMERALD,rs and 2 or 1
local species=s.list and s.list.items[s.selected] and N.speciesOf(s.list.items[s.selected].dexNum)
local d=s.__cbeData
if d and species then
data(c,d,species,labels,d.page=='area' and shift or d.page=='moves' and shift+3 or shift+4,
d.page=='area' and '↑ / ↓ SCROLL   A / B MAP' or '↑ / ↓ SCROLL   ← / → PAGE   A / B ENTRY',
s.dexMode==0 and N.hoennNumber(s.list.items[s.selected].dexNum) or nil)
M.last={page=d.page,owner=N.Host};return
end
if page==0 or page==3 then
local rows={};for i=0,s.list.count-1 do
local it=s.list.items[i];rows[i+1]=string.format('%03d  %s%s',s.dexMode==0 and (N.hoennNumber(it.dexNum) or it.dexNum) or it.dexNum,it.owned and '● ' or '',it.seen and P.name(N.speciesOf(it.dexNum)) or '-----')
end
local it=s.list.items[s.selected];local mon=it and it.seen and S.mon(N.speciesOf(it.dexNum),s.dex) or nil
V.ModelStage.near(s.list,s.selected,function(at)
local near=s.list.items[at];return near and near.seen and S.mon(N.speciesOf(near.dexNum),s.dex) or nil
end)
list(c,rows,s.selected+1,math.max(1,math.min(s.selected-3,#rows-8)),mon,N.Host,'SEEN '..(s.seenCount or 0)..'  /  CAUGHT '..(s.ownCount or 0))
c.footer('A DETAILS   SELECT SEARCH / SORT   START LIST MENU   B BACK')
if s.menuIsOpen or s.menuY~=0 then
local rows={'CANCEL','FIRST ENTRY','LAST ENTRY'};if page==3 then rows[#rows+1]='BACK TO LIST' end;rows[#rows+1]='CLOSE POKéDEX'
c.panel(124,40,112,#rows*16+8);c.rows(rows,s.menuCursorPos+1,128,44,104,16)
end
elseif page==1 or page==8 then
local data=page==8 and s.caught or s.info
if data then info(c,data.text,S.mon(N.speciesOf(data.dexNum),s.dex),N.Host) end
if page==1 then tabs(c,s.__cbeSlot and shift+2+s.__cbeSlot or not rs and s.selectedScreen==3 and 6 or s.selectedScreen+1,labels);c.footer('← / → SELECT   A OPEN   ↑ / ↓ POKéMON   B LIST')
else c.footer('NEW POKéDEX ENTRY   A CONTINUE') end
elseif page==2 then
c.panel(0,7,240,141);local q=s.searchState or {};local names={'SEARCH','ORDER','CANCEL'}
for i,name in ipairs(names) do c.panel((i-1)*80,7,78,14,q.phase=='topbar' and q.topBar==i-1);c.text(name,(i-1)*80+4,10,70,9,4.5) end
local labels={'NAME','COLOR','TYPE','ORDER','DEX MODE','SEARCH'}
local ys={27,43,59,75,91,107};local positions={[0]={0,27,140},[1]={0,43,140},[2]={0,59,86},[3]={86,59,54},[4]={0,75,140},[5]={0,91,140},[6]={0,107,140}}
local p=positions[q.menuItem or 0];if q.phase~='topbar' and p then c.panel(p[1]+1,p[2]-1,p[3]-2,16,true) end
for i,label in ipairs(labels) do if i~=5 or s.nationalEnabled then c.text(label,5,ys[i]+1,38,12,4,S.muted) end end
if q.phase=='param' then c.panel(141,23,98,103) end
for _,row in ipairs(s.searchText or {}) do
local yy=row.y>=120 and row.y+6 or row.y+12
c.text(row.text,row.x,yy,math.min(row.x<140 and 139-row.x or 238-row.x,230),13,5)
end
c.footer('D-PAD SELECT   A CONFIRM   B BACK')
elseif page==5 then
c.panel(0,7,240,124);local a=s.area
if a and a.map then
local G=love.graphics;G.push('all');G.setScissor(c.x+3*c.k,c.y+10*c.k,175*c.k,117*c.k)
G.translate(c.x,c.y+9*c.k);G.scale(c.k*.76,c.k*.76)
G.setColor(1,1,1,1);G.draw(a.map,0,0)
if a.glow then G.setColor(1,.8,.25,.6);G.draw(a.glow,0,0) end
G.setColor(1,.8,.2,1);for _,m in ipairs(a.markers or {}) do G.circle('fill',m.x,m.y-8,3) end
if a.player and not a.player.hidden then G.setColor(1,1,1,1);G.circle('line',a.player.x,a.player.y-8,4) end
G.pop()
end
c.line('FOUND IN',180,12,56,9,4.6,S.accent)
local found,seen,y=species and rows('area',species) or {},{},23
for _,row in ipairs(found) do
if not seen[row[1]] then
seen[row[1]]=true
if y>112 then c.line('MORE...',180,y,56,9,4,S.muted);break end
c.line(row[1],180,y,56,9,4.2);y=y+9
end
end
if #found==0 then c.text('NOT IN THIS VERSION',180,24,54,30,4.4,S.muted) end
tabs(c,shift,labels);c.footer('← / → PAGE   A DETAILS   B ENTRY')
elseif page==6 then
c.panel(0,7,240,124);c.text('VOICE ANALYSIS',8,13,210,12,6)
if s.cry and s.cry.pixels then
local G=love.graphics;G.setColor(.68,.73,.7,.16);G.setLineWidth(math.max(1,c.k*.2))
for x=0,224,16 do G.line(c.x+(8+x)*c.k,c.y+31*c.k,c.x+(8+x)*c.k,c.y+87*c.k) end
for y=0,56,8 do G.line(c.x+8*c.k,c.y+(31+y)*c.k,c.x+232*c.k,c.y+(31+y)*c.k) end
G.setColor(S.accent)
for x=0,223 do for y=0,55 do
local v=s.cry.pixels[y*256+(x+(s.cry.playhead or 0))%256] or 0
if v>=8 then G.rectangle('fill',c.x+(8+x)*c.k,c.y+(31+y)*c.k,c.k,c.k) end
end end
end
c.text('A  PLAY CRY',8,109,224,12,5,S.accent);tabs(c,shift+1,labels);c.footer('A PLAY   ← / → PAGE   B ENTRY')
elseif page==7 then
c.panel(0,7,240,124);c.text(s.sizeText and s.sizeText.text or 'SIZE COMPARISON',8,13,224,15,6)
local G=love.graphics;G.push('all');G.translate(c.x,c.y);G.scale(c.k,c.k);G.setColor(.83,.84,.76,1)
for _,t in ipairs({s.sizeTrainer,s.sizeMon}) do if t and t.img then local k=256/math.max(1,t.scale);G.draw(t.img,t.x,t.y+t.y2,0,k,k,32,32) end end
G.pop();tabs(c,shift+2,labels);c.footer('← / → PAGE   B ENTRY')
else c.panel(0,7,240,141) end
M.last={page=page,selected=s.selected,owner=N.Host}
end
function M.frlg(c,N,events)
local P=pokemon();local D=req('src.core.game3.dex');local Data=req('src.core.game3.pokedex_data')
if N.screen=='ordered_list' then
local order=Data.getOrderList(N.currentOrder,N._dex);local rows={}
for i,sp in ipairs(order) do rows[i]=string.format('%03d  %s%s',P.national(sp) or sp,D.isCaught(N._dex,sp) and '● ' or '',D.isSeen(N._dex,sp) and P.name(sp) or '-----') end
local sp=order[N.listCursor];local mon=sp and D.isSeen(N._dex,sp) and S.mon(sp,N._dex) or nil
V.ModelStage.near(order,N.listCursor,function(at)
local near=order[at];return near and D.isSeen(N._dex,near) and S.mon(near,N._dex) or nil
end)
list(c,rows,N.listCursor,N.listScroll+1,mon,N,'SEEN '..D.countSeen(N._dex,N.mode)..' / CAUGHT '..D.countCaught(N._dex,N.mode))
c.footer('↑ / ↓ SELECT   A DETAILS   B CONTENTS')
elseif N.screen=='mode_select' then
c.panel(0,7,240,141)
for i=N.modeScroll+1,math.min(#N.MODES,N.modeScroll+9) do
local row=N.MODES[i];local y=8+(i-N.modeScroll-1)*15
c.panel(0,y,157,14,N.modeCursor==i);c.text(row.label,6,y+2,145,10,5,row.unlocked==false and S.muted or row.isHeader and S.accent or S.ink)
end
c.text('SEEN\n'..D.countSeen(N._dex,'national')..'\n\nCAUGHT\n'..D.countCaught(N._dex,'national'),169,31,60,100,6)
c.footer('↑ / ↓ SELECT   A OPEN   B BACK')
elseif N.screen=='category_grid' then
local pages=Data.getUnlockedCategoryPages(N.currentCategory,N._dex);local mons=pages[N.categoryPage] and pages[N.categoryPage].mons or {}
c.panel(0,7,240,141);c.text(tostring(N.currentCategory):upper():gsub('_',' '),7,11,180,12,6)

local width=228/math.max(1,#mons)
for i,sp in ipairs(mons) do
local x=6+(i-1)*width;c.panel(x,32,width-3,103,N.categorySlot==i)
if D.isSeen(N._dex,sp) then c.portrait(S.mon(sp,N._dex),x+2,38,width-7,66);c.text(P.name(sp),x+4,111,width-11,15,5)
else c.text('-----',x+4,70,width-11,20,5) end
end
c.footer('D-PAD SELECT / PAGE   A DETAILS   B CONTENTS')
else
local sp=N._regSpecies or N.selectedSpecies;if not sp then return end
local d=N.screen=='data' and N.__cbeData
if d then
data(c,d,sp,M.kanto,d.page=='area' and 3 or d.page=='moves' and 4 or 5,'← / → PAGE   ↑ / ↓ SCROLL   START CRY   B BACK')
M.last={page=d.page,owner=N};return
end
local caught=D.isCaught(N._dex,sp);local C=req('src.ui.game3.pokedex_chrome');local entry=C.getEntry(sp)
c.panel(0,7,91,123);c.model(S.mon(sp,N._dex),1,12,89,110,N);c.panel(96,7,144,123)
c.text(string.format('%03d  %s',P.national(sp) or sp,P.name(sp)),103,13,131,16,6)
if N.dataPage~=2 then
c.text(caught and entry.categoryName or 'UNKNOWN',103,34,131,12,5,S.accent)
c.text(caught and ('HEIGHT  '..entry.heightFormatted..'\nWEIGHT  '..entry.weightFormatted) or 'HEIGHT  ???\nWEIGHT  ???',103,51,131,29,5)
c.text(caught and entry.description or 'Catch this Pokémon to record its research data.',103,87,131,36,4.5,S.muted)
else

local G=love.graphics;G.push('all');G.translate(c.x+99*c.k,c.y+33*c.k);G.scale(c.k*.57,c.k*.57)
C.drawMap('kanto',132,52)
local areas=0;for _,key in ipairs(Data.getWildAreasForSpecies(sp)) do if Data.getAreaMapKey(key)=='kanto' then local m=Data.getAreaMarker(key);if m then C.drawAreaMarker(m.shape,132+m.x-32,52+m.y);areas=areas+1 end end end
if caught then
local pic=P.dexFrontPic(sp,D.defaultPersonality(N._dex,sp));local trainer=C.getTrainerPic(N.playerGender())
if pic then C.drawSilhouette(pic.image,37,108+(entry.pokemonOffset or 0),N.silhouetteScale(entry.pokemonScale),N.silhouetteScale(entry.pokemonScale),32,32) end
if trainer then C.drawSilhouette(trainer,80,108+(entry.trainerOffset or 0),N.silhouetteScale(entry.trainerScale),N.silhouetteScale(entry.trainerScale),32,32) end
end
G.pop();c.text('SIZE / HABITAT',103,34,131,12,5,S.accent);if areas==0 then c.text('AREA UNKNOWN',169,101,66,20,4,S.muted) end
end
if N.screen=='registration' then c.footer('NEW POKéDEX ENTRY   A CONTINUE')
else tabs(c,N.dataPage or 1,M.kanto);c.footer('← / → PAGE   ↑ / ↓ POKéMON   START CRY   B '..(N.dataPage==2 and 'BACK' or 'LIST')) end
end
M.last={page=N.screen,owner=N}
end
M.kanto={'ENTRY','SIZE / AREA','LOCATIONS','MOVES','TM / HM'}
-- Hands the game one press of its own choosing.
local function press(key) return {wasPressed=function(_,k) return k==key end,isDown=function() return false end} end
function M.emeraldInput(N,original,input)
local s=N.active()
if not s or not S.alive(N.Host) then return original(input) end
local function hit(key) return input:wasPressed(key) end
local d,item=s.__cbeData,s.list and s.list.items[s.selected]
if d and item then
local species=N.speciesOf(item.dexNum)
if hit('up') then scroll(d,species,-1) elseif hit('down') then scroll(d,species,1)
elseif d.page~='area' and hit('right') and d.page=='moves' then s.__cbeData={page='machines'};sound('SE_DEX_PAGE')
elseif d.page~='area' and hit('left') then
s.__cbeData=d.page=='machines' and {page='moves'} or nil;s.__cbeSlot=s.__cbeData and 1 or nil;sound('SE_DEX_PAGE')
elseif hit('a') or hit('b') then
s.__cbeData=nil;sound('SE_PC_OFF')
if s.page==7 then return original(press('b')) end
end
return
end
local last=2;if ruby() then last=3 end
if s.page==1 and s.fn=='infoInput' then
local slot=s.__cbeSlot
if slot then
if hit('left') then s.__cbeSlot=slot>1 and slot-1 or nil;s.selectedScreen=last;sound('SE_DEX_PAGE');return end
if hit('right') then
if slot<#OWN then s.__cbeSlot=slot+1;sound('SE_DEX_PAGE')
elseif not ruby() then s.__cbeSlot=nil;s.selectedScreen=3;sound('SE_DEX_PAGE') end
return
end
if hit('a') then s.__cbeData={page=OWN[slot]};sound('SE_PIN');return end
elseif hit('right') and s.selectedScreen==last then s.__cbeSlot=1;sound('SE_DEX_PAGE');return
elseif hit('left') and s.selectedScreen==3 and last==2 then s.__cbeSlot=#OWN;sound('SE_DEX_PAGE');return end
elseif s.page==5 and s.fn=='areaInput' and hit('a') then s.__cbeData={page='area'};sound('SE_PIN');return
elseif s.page==7 and s.fn=='sizeInput' and hit('right') then s.__cbeData={page='moves'};s.__cbeSlot=1;sound('SE_DEX_PAGE');return
elseif s.page==0 or s.page==3 then s.__cbeSlot=nil end
return original(input)
end
function M.kantoInput(N,original,input)
if not input or N.screen~='data' or not S.alive(N) then N.__cbeData=nil;return original(input) end
local function hit(key) return input:wasPressed(key) end
local d=N.__cbeData;local at=d and (d.page=='area' and 3 or d.page=='moves' and 4 or 5) or N.dataPage or 1
local function go(page)
sound('SE_SELECT')
N.__cbeData=page>2 and {page=page==3 and 'area' or OWN[page-3]} or nil
N.dataPage=math.min(2,page)
end
if hit('left') then if at>1 then go(at-1) end;return end
if hit('right') or hit('a') then if at<#M.kanto then go(at+1) end;return end
if hit('b') and at>1 then return go(at-1) end
if d then
local species=N._regSpecies or N.selectedSpecies
if hit('up') then scroll(d,species,-1) elseif hit('down') then scroll(d,species,1)

elseif hit('start') or hit('select') then original(press('start')) end
return
end
return original(input)
end
function M.install()
if M.installed then return end
local Kanto=req('src.ui.game3.pokedex');local kanto=Kanto.handleInput
Kanto.handleInput=function(input)
if not V.UIStyle.feature('revampedPokedex') then return kanto(input) end
return M.kantoInput(Kanto,kanto,input)
end
local okHost,Hoenn=pcall(req,'src.ui.game3.rse.pokedex')
if okHost and Hoenn.Host then
local native=Hoenn.Host.handleInput
Hoenn.Host.handleInput=function(input)
if not V.UIStyle.feature('revampedPokedex') then return native(input) end
return M.emeraldInput(Hoenn,native,input)
end
end
S.wrap(req('src.ui.game3.pokedex'),'POKéDEX',M.frlg)
local ok,N=pcall(req,'src.ui.game3.rse.pokedex');if ok then S.wrap(N,'POKéDEX / HOENN',M.emerald,N.Host) end
M.installed=true
end
return M
