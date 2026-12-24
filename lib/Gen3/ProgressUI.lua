local V=...
local req=V.engineRequire or require
local S=V.Gen3Services
local M={}
local function badges(N)
if N._rse or N._man and N._man.cardType=='rs' then
local K=req('src.ui.game3.rse.scene_kit');local man=K.manifest('rse/trainer_card')
return man and K.image(man.badges.png)
end
if M.badgeImage==nil then
local raw=req('src.core.game3.dataset').cache():read(req('src.core.game3.cache_paths').CACHE_ROOT..'/trainer_card/badges.rgba')
M.badgeImage=raw and love.graphics.newImage(love.image.newImageData(128,16,'rgba8',raw)) or false
end
return M.badgeImage or nil
end
local BADGES={
kanto={'BOULDER','CASCADE','THUNDER','RAINBOW','SOUL','MARSH','VOLCANO','EARTH'},
hoenn={'STONE','KNUCKLE','DYNAMO','HEAT','BALANCE','FEATHER','MIND','RAIN'}}
-- The picture the cartridge puts on its own card.
local function trainerPicture(N,data)
local female=data.female or data.gender==1 or data.gender=='female' or data.gender=='F'
local key=tostring(N)..(female and 'f' or 'm')
if M.pictureKey==key then return M.picture or nil end
M.pictureKey=key;M.picture=false
local ok,image=pcall(function()
local K=req('src.ui.game3.rse.scene_kit')
if N._man then return K.image(N._man.pics[female and 'female' or 'male'].png) end
local pics
if N._rse then pics=K.manifest('rse/trainer_card').pics
else
local src=req('src.core.game3.dataset').cache():read(req('src.core.game3.cache_paths').CACHE_ROOT..'/trainer_card/manifest.lua')
pics=src and load(src,'@trainer_card','t',{})().pics
end
local row=pics and req('src.core.game3.trainer_pic').front(female and pics.female or pics.male)
return row and row.image
end)
M.picture=ok and image or false
return M.picture or nil
end
local function star(G,x,y,r)
local points={}
for i=0,9 do
local a=-math.pi/2+i*math.pi/5;local d=i%2==0 and r or r*.42
points[#points+1]={x+math.cos(a)*d,y+math.sin(a)*d}
end
for i=1,10 do local a,b=points[i],points[i%10+1];G.polygon('fill',x,y,a[1],a[2],b[1],b[2]) end
end
local function records(N,d)
local function n(value) value=tonumber(value) or 0;return value~=0 and tostring(value) or '--' end
local h,mi,s=tonumber(d.hofDebutHours) or 0,tonumber(d.hofDebutMinutes) or 0,tonumber(d.hofDebutSeconds) or 0
local won,lost=tonumber(d.linkBattleWins) or 0,tonumber(d.linkBattleLosses) or 0
local rows={{'HALL OF FAME DEBUT',h+mi+s>0 and ('%d:%02d:%02d'):format(h,mi,s) or '--'},
{'LINK BATTLES',won+lost>0 and ('%d WON   %d LOST'):format(won,lost) or '--'},
{'POKéMON TRADES',n(d.pokemonTrades)}}
if N._rse or N._man then
rows[#rows+1]={'POKéBLOCKS WITH FRIENDS',n(d.pokeblocksWithFriends)}
rows[#rows+1]={'CONTESTS WITH FRIENDS',n(d.contestsWithFriends)}
if N._man then
local wins,best=tonumber(d.battleTowerWins) or 0,tonumber(d.battleTowerLosses) or 0
rows[#rows+1]={'BATTLE TOWER',wins+best>0 and ('%d WON   BEST %d'):format(wins,best) or '--'}
else rows[#rows+1]={'BATTLE POINTS WON',n(d.frontierBP)} end
else
rows[#rows+1]={'UNION ROOM',n(d.unionRoomNum)}
rows[#rows+1]={'BERRY CRUSH',n(d.berryCrushPoints)}
end
return rows
end
local function badgeQuad(art,i)
if M.quadArt~=art then M.quadArt=art;M.quads={} end
local quad=M.quads[i]
if not quad then quad=love.graphics.newQuad((i-1)*16,0,16,16,art:getDimensions());M.quads[i]=quad end
return quad
end
function M.trainer(c,N,events)
local data=N._card or {};local G=love.graphics
G.push('all')
if N._flip then
local scale=math.max(.02,(160-2*N._flip.top)/160)
G.translate(0,c.y+80*c.k);G.scale(1,scale);G.translate(0,-c.y-80*c.k)
end
local view={name=data.playerName or data.name or '',id=('ID %05d'):format(data.trainerId or 0)}
if N.side=='front' then
local link=N._link and true or false
view.section='TRAINER RECORD'
view.rows={{'MONEY','¥'..tostring(data.money or 0)},
{'POKéDEX',data.hasPokedex and tostring(data.pokedexSeen or data.caughtMonsCount or 0) or '--'},
{'PLAY TIME',('%d:%02d'):format(data.playTimeHours or 0,data.playTimeMinutes or 0)}}
local picture=trainerPicture(N,data)
if picture then view.portrait=function(_,x,y,w,h) c.image(picture,x,y,w,h) end end
if not link then
local art=badges(N)
local names=(N._rse or N._man) and BADGES.hoenn or BADGES.kanto
local group={title=((N._rse or N._man) and 'HOENN' or 'KANTO')..' BADGES',cells={}};local count=0
for i=1,8 do
local owned=data.badges and data.badges[i] and true or false
if owned then count=count+1 end
group.cells[i]={owned=owned,label=names[i],always=true,draw=art and function(_,x,y,w,h)
local k=math.min(w,h)*c.k/16
G.setColor(1,1,1,owned and 1 or .13)
G.draw(art,badgeQuad(art,i),c.x+(x+w/2)*c.k-8*k,c.y+(y+h/2)*c.k-8*k,0,k,k)
end or nil}
end
group.count=count..' / 8';view.badges={group};view.badgeNames=true
end
else view.section='BATTLE RECORD';view.rows=records(N,data) end
V.ServicePages.card(c,view)
if N.side=='front' then
G.setColor(S.accent or V.ServiceKit.accent)
for i=1,math.min(4,tonumber(data.stars) or 0) do star(G,c.x+(163-(i-1)*8)*c.k,c.y+40*c.k,3.2*c.k) end
end
G.pop();c.footer(N.side=='front' and 'A TURN CARD   B CLOSE' or 'A CLOSE   B TURN CARD')
end
local function facade(N,species)
if not N._cbeMon or N._cbeMonSource~=N._mon or N._cbeMon.species~=species then
local m={};for k,v in pairs(N._mon or {}) do m[k]=v end
m.species=species;m.speciesNumbering='internal';m.isEgg=false;m.egg=false
N._cbeMon=m;N._cbeMonSource=N._mon
end
return N._cbeMon
end
function M.progress(c,N,events,egg)
c.panel(0,7,240,103)
local G=love.graphics
if egg and N._eggShown then

local eggs=N._sheets and N._sheets.hatch
if eggs then c.image(eggs.image,101+(N._eggOffset or 0),39,38,38,eggs.quads[N._eggFrame or 0] or eggs.quads[0])
else local pic=req('src.core.game3.pokemon').frontPic(req('src.core.game3.pokemon').SPECIES_EGG)
if pic then c.image(pic.image,95+(N._eggOffset or 0),25,50,73) end
end
elseif not (not egg and V.Gen3EvolutionModels and V.Gen3EvolutionModels.draw(c,N)) then
local species=egg and N._species or N._preSpecies
if not egg then
local pre={fade_in=true,intro_msg=true,intro_cry=true,intro_sound=true,start_music=true,cycle=true,cancel=true}
if not pre[N._state] then species=N._postSpecies end
end
if species then c.model(facade(N,species),66,9,108,99,N) end
end
if egg then
local art=N._sheets and N._sheets.shard
if art then for _,shard in ipairs(N._shards or {}) do
c.image(art.image,116+shard.ax/256,46+shard.ay/256,8,8,art.quads[shard.frame] or art.quads[0])
end end
else
for _,p in ipairs(N._particles or {}) do
G.setColor(1,.89,.51,math.min(1,(p.maxT-p.t)/10));G.circle('fill',c.x+p.x*c.k,c.y+(p.y*.83+7)*c.k,(p.size or 2)*c.k)
end
end
local flash=N._flashAlpha or 0
if flash>0 then G.setColor(1,1,1,flash);G.rectangle('fill',c.x,c.y+7*c.k,240*c.k,103*c.k) end
c.panel(0,115,240,33)
local Message=req('src.ui.game3.message')
if Message.isOpen() then c.text(V.Gen3Screens.messageText(Message):gsub('\n',' '),7,119,226,25,5.7) end
S.replay(c,events,function(e)return e.kind=='cursor' or ((e.kind=='panel' or e.kind=='text') and e.y<115 and e.x>130) end)
c.footer(egg and 'A CONTINUE' or (N._canStop and 'B CANCEL DURING EVOLUTION   A CONTINUE' or 'A CONTINUE'))
M.last={owner=N,state=N._state,species=N._cbeMon and N._cbeMon.species}
end
function M.install()
if M.installed then return end
local Stats=req('src.ui.game3.stat_growth');local statsDraw=Stats.draw
Stats.draw=function(...)
if not Stats.isOpen() or not V.Gen3Overlay.wanted('revampedLevelUpUI') then return V.Gen3Overlay.native('revampedLevelUpUI',statsDraw,...) end
return V.Gen3Overlay.paint(function(w,h)
local gains=Stats._page==1
local old,new=Stats._oldStats or {},Stats._newStats or {}
local labels={'HP','ATTACK','DEFENSE','SP. ATK','SP. DEF','SPEED'};local rows={}
for i,key in ipairs({'maxHp','atk','def','spa','spd','spe'}) do
rows[i]={label=labels[i]}
if gains then rows[i].delta=(new[key] or 0)-(old[key] or 0) else rows[i].value=new[key] or 0 end
end
V.ServiceKit.levelUp(S.canvas(w,h),{title=gains and 'LEVEL UP' or 'TOTAL STATS',rows=rows})
end)
end
S.wrap(req('src.ui.game3.trainer_card'),'TRAINER CARD',M.trainer)
local okRs,RsCard=pcall(req,'src.ui.game3.rs.trainer_card')
if okRs then S.wrap(RsCard,'TRAINER CARD',M.trainer) end
S.wrap(req('src.ui.game3.evolution_scene'),'EVOLUTION',function(c,N,e) M.progress(c,N,e,false) end)
if V.Gen3EvolutionModels then V.Gen3EvolutionModels.install() end
S.wrap(req('src.ui.game3.egg_hatch'),'EGG HATCH',function(c,N,e) M.progress(c,N,e,true) end)
local found,RsHatch=pcall(req,'src.ui.game3.rs.egg_hatch')
if found then
V.Gen3MenuScene.register(RsHatch,nil,'revampedEvolutionUI')
local native=RsHatch.draw
RsHatch.draw=function(...)
local scene=RsHatch._scene
if not scene or scene.headless or not V.Gen3Overlay.wanted('revampedEvolutionUI') then return V.Gen3Overlay.native('revampedEvolutionUI',native,...) end
local sprites=scene:sp();local shown=sprites.oamShown;local filtered={};local frontVisible=false

for _,entry in ipairs(shown or {}) do
if scene.frontSheet and entry.sheet==scene.frontSheet then frontVisible=true
else filtered[#filtered+1]=entry end
end
local models=V.Gen3Runtime.prefs().menuModels~=false
if models then sprites.oamShown=filtered end
local result={pcall(S.capture,native,...)};sprites.oamShown=shown
if not result[1] then error(result[2],0) end
local events=result[2];local image=V.Gen3Menus.scratch
return V.Gen3Overlay.paint(function(w,h)
local c=S.canvas(w,h);c.header('EGG HATCH');c.panel(0,7,240,103)
c.image(image,0,7,240,103,love.graphics.newQuad(0,0,240,110,image:getDimensions()))
if frontVisible and models then
if scene._cbeSourceMon~=scene.mon then
local mon={};for k,v in pairs(scene.mon) do mon[k]=v end
mon.isEgg=false;mon.egg=false;scene._cbeMon=mon;scene._cbeSourceMon=scene.mon
end
c.model(scene._cbeMon,66,9,108,99,RsHatch)
end
c.panel(0,115,240,33)
S.replay(c,events,function(e)return e.kind=='text' and e.y>=115 end)
if scene.choice~=nil then c.rows({'YES','NO'},scene.choice+1,172,65,68,18) end
c.footer(scene.choice~=nil and 'UP / DOWN SELECT   A CONFIRM   B SKIP' or 'A CONTINUE')
M.last={owner=RsHatch,state=scene.state,species=frontVisible and scene.species,rs=true}
end)
end
end

local B=req('src.ui.game3.bag_menu');local old=B.draw
local function switch() return B.mode=='sell' and 'revampedPokeMartUI' or 'revampedBagUI' end
V.Gen3MenuScene.register(B,function() return V.UIStyle.feature(switch()) end)
local function drawService(native,...)
if not B.open or (B.mode~='sell' and B.mode~='party') then return native(...) end
if not V.Gen3Overlay.wanted(switch()) then return V.Gen3Overlay.native(switch(),native,...) end
local events=S.capture(native,...)
return V.Gen3Overlay.paint(function(w,h)
local c=S.canvas(w,h);c.header(B.mode=='sell' and 'SELL ITEMS' or 'CHOOSE POKéMON')
local flow=B.mode=='sell' and B._sell
if flow then
c.panel(0,7,104,104);c.text(flow.name,7,12,90,16,6,S.accent)
c.text('MONEY  '..tostring(flow.session.money or 0),7,33,90,13,4.5)
for _,e in ipairs(events) do if e.kind=='item' then
local G=love.graphics;G.push('all');G.translate(c.x+39*c.k,c.y+59*c.k);G.scale(c.k,c.k);e.draw(e.id,0,0);G.pop();break
end end
c.panel(110,7,130,104)
c.text('QUANTITY  '..tostring(flow.qty)..' / '..tostring(req('src.core.game3.bag').get(B._bag,flow.itemId)),117,15,116,16,6)
c.text('SALE VALUE  '..tostring(flow:total()),117,39,116,16,5,S.accent)
if flow.state=='confirm' then c.rows({'YES','NO'},flow.yesNo,116,65,118,19) end
c.panel(0,117,240,31);c.text(tostring(flow.text or ''):gsub('\n',' '),7,122,226,21,5.5)
c.footer('D-PAD QUANTITY / SELECT   A CONFIRM   B CANCEL')
else c.panel(0,7,240,141);S.replay(c,events) end
S.lastDraw={module=B,title='BAG SERVICE'}
end)
end
B.draw=function(...) return drawService(old,...) end
for _,path in ipairs({'src.ui.game3.rse.bag_menu','src.ui.game3.rs.bag_menu'}) do
local ok,Skin=pcall(req,path)
if ok then local draw=Skin.draw;Skin.draw=function(...) return drawService(draw,...) end end
end
M.installed=true
end
return M
