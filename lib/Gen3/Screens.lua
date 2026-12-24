local V=...
local req=V.engineRequire or require
local S={canvases={},portraits={}}
local function G() return love.graphics end
-- Fonts, colours and the text painter come from the style every generation shares.
function S.font(size) return V.UIStyle.font(size) end
function S.text(...) return V.UIStyle.text(...) end

local panelContext={}
local statusContext={}
panelContext.setUIColor=V.UIStyle.setColor
function statusContext.setUIColor(role,...)
if role=='trim' then V.UIStyle.setColor('trim',.77,.69,.39,.95) else V.UIStyle.setColor(role,...) end
end
local function hudContext()
panelContext.g=G()
return panelContext
end
function S.panel(x,y,w,h,u,status)
local ctx=status and statusContext or panelContext;ctx.g=G()
V.UIPresentation.consolePanel(ctx,x,y,w,h,u)
end
function S.select(x,y,w,h,u)
V.BattleHUD.select(V.UIStyle.battleContext(),x,y,w,h,u)
end
function S.present(key,draw,background)
if V.Gen3Overlay then V.Gen3Overlay.reset() end
local g=G();local R=req('src.render.Renderer');local D=req('src.core.game3.display')
local target=g.getCanvas()
local high=not D.planesBroken and target and target==R.canvas and type(R.frameRects)=='function'
local r=high and R:frameRects() or nil
local w,h=high and math.max(1,math.floor(r.pw)) or 240,high and math.max(1,math.floor(r.ph)) or 160
local c=S.canvases[key]
if high and (not c or c:getWidth()~=w or c:getHeight()~=h) then
if c then c:release() end
c=key=='starter' and V.RenderQuality.canvas(w,h,'menu') or g.newCanvas(w,h,{dpiscale=1});c:setFilter('linear','linear');S.canvases[key]=c
end
g.push('all')
if high then g.setCanvas({c,depth=true}) end
g.origin();g.setShader();g.setDepthMode();g.setScissor();g.setBlendMode('alpha')
g.clear(.025,.038,.044,1,0,1)
if background then
g.setColor(1,1,1,1);g.draw(background,0,0,0,w/background:getWidth(),h/background:getHeight())
end
draw(w,h)
g.pop()
if high then R:setWorldOverride(c);g.clear(0,0,0,0) end
return true,high
end
function S.portraitPath(mon)
local dex,variant=V.ModelIdentity.resolve(V.mod.game,mon)
return dex and V.ColosseumPortraitCatalog.assetPath(dex,1,variant=='shiny') or nil
end
local function portrait(mon,x,y,w)
local path=S.portraitPath(mon)
if not path then return false end
local image=S.portraits[path]
if image==nil then
local bytes=V.mod.read and V.mod:read(path)
if bytes then
local ok,result=pcall(function()
local fd=love.filesystem.newFileData(bytes,path)
local img=G().newImage(love.image.newImageData(fd));img:setFilter('linear','linear');return img
end)
image=ok and result or false
else image=false end
S.portraits[path]=image
end
if image then local g=G();g.setColor(1,1,1,1);g.draw(image,x,y,0,w/image:getWidth(),w/image:getHeight()) end
return image and true or false
end
-- In lists and on pages; the battle window has a switch of its own.
function S.drawPortrait(...) return V.UIStyle.option('colosseumIcons')~=false and portrait(...) end
function S.portraitPod(mon,x,y,size,u)
local ctx=hudContext()
V.UIPresentation.portraitPod(ctx,x,y,size,u)
portrait(mon,x+1.8*u,y+1.8*u,size-3.6*u)

V.UIPresentation.portraitPodOverlay(ctx,x,y,size,u)
end
function S.battleGender(mon)
local P=req('src.core.game3.pokemon')
if not mon or P.isEgg(mon) then return nil end
local gender=P.gender(P.speciesOf(mon),mon.personality or 0)
return gender=='M' and 'male' or gender=='F' and 'female' or nil
end
function S.moveTypeName(mon,slot)
local move=mon and mon.moves and mon.moves[slot]
if not move or move==0 then return '—' end
local def=req('src.core.game3.battle.moves').get(move)
local name=def and req('src.core.game3.battle.types').name(def.type)
return name and S.decodeText(name) or '—'
end
local symbols={[0x53]='POKé',[0x54]='MON',[0x55]='POKé',[0x56]='B',
[0x57]='L',[0x58]='O',[0x59]='CK',[0x34]='Lv',[0x2c]='er',
[0x84]='e',[0xa0]='re',[0x77]=' ',[0x79]='↑',[0x7a]='↓',[0x7b]='←',[0x7c]='→'}
local labels={[0]='A',[1]='B',[2]='L',[3]='R',[4]='START',[5]='SELECT',
[6]='UP',[7]='DOWN',[8]='LEFT',[9]='RIGHT',[10]='UP/DOWN',[11]='LEFT/RIGHT',[12]='D-PAD'}
function S.decodeText(value,limit)
local F=req('src.ui.game3.frlg_font');local out={};local n=0
for kind,value in F.scanTokens(value or '') do
if n>=(limit or math.huge) then break end
if kind=='char' then out[#out+1]=value;n=n+1
elseif kind=='nl' then out[#out+1]='\n';n=n+1
elseif kind=='glyph' then

out[#out+1]=symbols[value] or (F.LATIN_GLYPHS and F.LATIN_GLYPHS[value]) or '?';n=n+1
elseif kind=='icon' then

out[#out+1]='['..(labels[value] or '?')..']';n=n+1
end
end
return table.concat(out)
end
function S.messageText(Message)
return S.decodeText(Message.currentPage(),Message._revealed or 0)
end
function S.ownsBattleMessage(Message)
local painted=S.battleMessagePainted
if not painted or not Message.open or painted.pages~=Message._pages
or painted.page~=Message._page or painted.revealed~=Message._revealed
or painted.waiting~=Message._waiting or painted.held~=Message._held then return false end
local R=req('src.render.Renderer')
if painted.high then return R.worldOverride==painted.canvas end
return G().getCanvas()==painted.canvas and R.worldOverride==nil
end
function S.battleDialogueLayout(w,h,source,padBottom)
return V.BattleHUD.dialogueLayout(V.UIStyle.battleContext(),w,h,source,padBottom)
end
function S.releaseBattleBackdrop()
if S.battleBackdrop then S.battleBackdrop:release();S.battleBackdrop=nil end
S.battleFrameReady=false
end
function S.captureBattleBackdrop()
S.releaseBattleBackdrop()
if not (love and love.graphics and love.graphics.newCanvas) then return end
local source=req('src.render.GameViewport').canvas
if not source then return end
local g=G();local w,h=source:getDimensions()
S.battleBackdrop=g.newCanvas(w,h,{dpiscale=1})
g.push('all');g.setCanvas(S.battleBackdrop);g.origin();g.setShader();g.setScissor();g.setDepthMode()
g.clear(0,0,0,1);g.setColor(1,1,1,1);g.setBlendMode('alpha','premultiplied');g.draw(source);g.pop()
end
function S.waitForBattleModels()
S.battleMessagePainted=nil
local R=V.Gen3Runtime
local source=S.battleFrameReady and S.canvases.battle or S.battleBackdrop
local _,high=S.present('battle-ready',function(w,h)
if R.modelError or (R.holdSeconds or 0)>.75 then
local u=math.min(w/1280,h/720);local mw=760*u;local x,y=(w-mw)/2,h-122*u
S.panel(x,y,mw,94*u,u)
S.text(R.modelError and 'MODEL PREPARATION FAILED' or 'PREPARING BATTLE MODELS',x+22*u,y+13*u,mw-44*u,24*u,20*u)
S.text(R.modelError or 'Preparing '..tostring(R.missingModels or 0)..' source models before the battle begins.',
x+22*u,y+43*u,mw-44*u,19*u,14*u)
if R.modelError then S.text('A  Retry     B  Use native artwork for this battle',x+22*u,y+67*u,mw-44*u,17*u,13*u) end
end
end,source)
S.battlePainted=high and S.canvases['battle-ready'] or nil
return true
end
function S.battleStatus(mon)
local value=mon and mon.status
if type(value)=='string' then return value~='' and value~='NONE' and value:upper() or nil end
value=tonumber(value) or 0
if value%8>0 then return 'SLP' end
if math.floor(value/8)%2==1 or math.floor(value/128)%2==1 then return 'PSN' end
if math.floor(value/16)%2==1 then return 'BRN' end
if math.floor(value/32)%2==1 then return 'FRZ' end
if math.floor(value/64)%2==1 then return 'PAR' end
end
local function hudPortrait(mon,x,y,size) return portrait(mon,x,y,size) end
local COMMANDS={'FIGHT','BAG','POKéMON','RUN'}
-- National species whose Dex entry is already caught get the ball marker on a
-- wild encounter, the same as the cart's own healthbox.
local function caught(f,b)
if not f.wild then return false end
local ok,result=pcall(function()
local session=V.Gen3Runtime.session(V.mod.game)
return req('src.core.game3.dex').isCaught(session.dex,req('src.core.game3.pokemon').speciesOf(b.mon))
end)
return ok and result==true
end
local function partyBalls(party)
if type(party)~='table' or #party==0 then return nil end
local P=req('src.core.game3.pokemon');local out={}
for i=1,6 do
local mon=party[i]
if mon and not P.isEgg(mon) then out[i]=(tonumber(mon.hp) or 0)>0 and 1 or 0 else out[i]=false end
end
return out
end
local function typeNames(b)
local out={}
local native=b.native
if not native then return out end
for _,id in ipairs({native.type1,native.type2}) do
local ok,name=pcall(function() return S.decodeText(req('src.core.game3.battle.types').name(id)) end)
if ok and name and name~='' and name~='???' and name~=out[1] then out[#out+1]=name end
end
return out
end
-- FireRed throws bait and rocks; Hoenn has POKéBLOCK and GO NEAR. The game's own
-- strings say which, so read them instead of guessing from the version.
function S.safariLabels()
if S.safariMenu then return S.safariMenu end
local out={'SNAG','BAIT','ROCK','RUN'}
pcall(function()
local row={};local found={}
local function flush() if #row>0 then found[#found+1]=S.decodeText(table.concat(row));row={} end end
for _,seg in ipairs(req('src.core.game3.rom_text').ir('gText_SafariZoneMenu')) do
if seg.t=='text' then row[#row+1]=seg.s elseif seg.t=='tag' and seg.tag then row[#row+1]=seg.tag
elseif seg.t=='nl' or (seg.t=='ext' and seg.cmd==19) then flush() end
end
flush()
for i=2,4 do if found[i] then out[i]=found[i] end end
end)
S.safariMenu=out
return out
end
-- Translates the live Gen 3 battle into the generation-neutral HUD view.
function S.battleView(f,ui)
local P=req('src.core.game3.pokemon');local Anim=req('src.core.game3.battle.anim')
local M=req('src.ui.game3.message')
local view={double=f.double and true or false,cards={}}
local st=f._model or {}
view.party={player=not st.safari and partyBalls(f.playerParty) or nil,enemy=not f.wild and partyBalls(f.enemyParty) or nil}
local stage=Anim.stage()
for id=0,(f.double and 3 or 1) do
local b=f.battlers[id];local hb=stage and stage.healthbox and stage.healthbox[id]
if b and not b.absent and (not hb or hb.visible~=false) and not (st.safari and id==0)
and not (V.Gen3Capture and V.Gen3Capture.captured(id)) then
local player=id%2==0
local ratio,hp,max=Anim.displayHpRatio(id,b.native)
local exp,level
if player then exp,level=Anim.displayExpRatio(id,b.native) end
view.cards[#view.cards+1]={side=player and 'player' or 'enemy',
row=f.double and (player and math.floor(id/2) or (id==1 and 1 or 0)) or 0,
name=P.displayMonName(b.mon),gender=S.battleGender(b.mon),level=level or b.mon.level,
hp=hp,max=max,ratio=ratio,exp=exp,status=S.battleStatus(b.mon),mon=b.mon,types=typeNames(b),
caught=not player and caught(f,b),
targeted=ui._mode=='target' and ui._target and ui._target.cursor==id}
end
end
local mode=ui._mode
-- A prompt that is waiting on the player always wins over a menu behind it.
if M.isOpen() and (not M._held or req('src.ui.game3.choice').active) then mode='message' end
if mode=='menu' then
view.mode='menu';view.menu={labels=COMMANDS,index=ui._menuIndex}
if st.safari then
view.menu.labels=S.safariLabels()
view.status={left='SAFARI ZONE',right='SAFARI BALLS  '..math.max(0,math.floor(tonumber(st.safariState and st.safariState.balls) or 0))}
end
elseif mode=='moves' or mode=='target' then
local active=f.battlers[ui._active or 0] or f.player;local mon=active.mon;local rows={}
for i=1,4 do
local move=mon.moves and mon.moves[i]
if move and move~=0 then
rows[i]={name=P.moveName(move),type=S.moveTypeName(mon,i),pp=mon.pp and mon.pp[i] or 0,max=mon.maxPp and mon.maxPp[i] or 0}
end
end
view.mode=mode;view.moves={rows=rows,index=ui._swap and ui._swap.cursor+1 or ui._moveIndex or 1,
swap=ui._swap and (ui._moveIndex or 1) or nil,label=ui._swap and 'SWAP' or nil}
local target=mode=='target' and ui._target and f.battlers[ui._target.cursor]
if target and target.mon then
view.moves.target=P.displayMonName(target.mon);view.moves.ally=ui._target.cursor%2==0
end
elseif M.isOpen() then
view.mode='message'
view.message={text=S.messageText(M),source=S.decodeText(M.currentPage() or ''),frame=M._arrowTicks,waiting=M._waiting and not M._held}
end
return view
end
function S.battle(f,ui,background)
S.battleMessagePainted=nil
local painted
local _,high=S.present('battle',function(w,h)
local M=req('src.ui.game3.message')
local out=V.BattleHUD.draw(V.UIStyle.battleContext(hudPortrait),w,h,S.battleView(f,ui))
if out.message then
painted={pages=M._pages,page=M._page,revealed=M._revealed,waiting=M._waiting,held=M._held}
if V.Gen3Overlay then V.Gen3Overlay.dialogueRect=out.message end
end
end,background)
S.battlePainted=high and S.canvases.battle or nil
if painted then
painted.high=high;painted.canvas=high and S.canvases.battle or G().getCanvas()
S.battleMessagePainted=painted
end
S.battleFrameReady=true
return true
end
function S.releaseStarter()
if S.starter then for _,r in ipairs(S.starter.rows) do if r.actor then r.actor:release() end end end
if V.PokemonActors.cancelInformation then V.PokemonActors.cancelInformation() end
S.starter=nil
end
function S.prepareStarter(screen,dt)
if S.starter and S.starter.preview then
S.starter.screen=screen;S.starter.preview=screen==S.starterPrefetch
elseif not S.starter or S.starter.screen~=screen then
S.releaseStarter()
local rows={}
for _,sp in ipairs(screen.man.species) do
rows[#rows+1]={mon={species=sp,speciesNumbering='internal',isShiny=false}}
end
S.starter={screen=screen,rows=rows,clock=0}
end
local state=S.starter;state.clock=state.clock+(dt or 1/60)
if V.ResidentPrewarm and V.ResidentPrewarm.touchViewer then V.ResidentPrewarm.touchViewer(.2,'starter-models') end

local pending=state.pending
if not pending then
if not state.rows[screen.selection+1].actor then pending=screen.selection+1 end
if not pending then for i,r in ipairs(state.rows) do if not r.actor then pending=i;break end end end
end
if pending then
state.pending=pending;local r=state.rows[pending]
local ready,why,busy=V.PokemonActors.pumpInformation(V.mod.game,{mon=r.mon},'body')
r.error=not busy and not ready and why or nil
if ready then
local dex,variant=V.ModelIdentity.resolve(V.mod.game,r.mon)
r.actor,r.error=V.PokemonActors.acquireCached('cbe-gen3-starter',dex,variant,
{context={game=V.mod.game,arena={figureScale=1},services={informationSurface=true}},battler={mon=r.mon},noSource=true})
if r.actor then r.actor.worldScale=12/math.max(.1,r.actor.height or 16);r.actor:spawn(1);r.actor:idle() end
state.pending=nil
elseif not busy then state.pending=nil end
end
for _,r in ipairs(state.rows) do if r.actor then r.actor:update(dt or 1/60) end end
end
local function stageMesh()
if S.stageMesh then return end
local verts={}
local function v(x,y,z,c) return {x,y,z,c[1]/255,c[2]/255,c[3]/255,1} end
for _,cx in ipairs({-17,0,17}) do
for i=0,63 do
local a,b=i*math.pi/32,(i+1)*math.pi/32
local x,z=cx+7*math.cos(a),7*math.sin(a)
local nx,nz=cx+7*math.cos(b),7*math.sin(b)
local top={57,72,72};local side={24,34,36}
for _,p in ipairs({v(cx,0,0,top),v(x,0,z,top),v(nx,0,nz,top),
v(x,0,z,side),v(x,-1.5,z,side),v(nx,0,nz,side),
v(nx,0,nz,side),v(x,-1.5,z,side),v(nx,-1.5,nz,side)}) do verts[#verts+1]=p end
end
end
S.stageMesh=G().newMesh({{'VertexPosition','float',3},{'VertexColor','byte',4}},verts,'triangles','static')
S.stageShader=G().newShader([[vec4 effect(vec4 c,Image t,vec2 uv,vec2 p){return c;}]],
[[uniform mat4 vp; vec4 position(mat4 t,vec4 p){return vp*p;}]])
end
function S.starterDraw(screen)
return S.present('starter',function(w,h)
local g=G();local u=math.min(w/1280,h/720)
local state=S.starter;local P=req('src.core.game3.pokemon')
local eye,focus={0,18,63},{0,5,0}
local vp=V.Mat4.mul(V.Mat4.perspective(math.rad(42),w/h,.1,300),V.Mat4.lookAt(eye,focus,{0,1,0}))
vp=V.Mat4.mul(V.Mat4.scale(1,-1,1),vp)
stageMesh();g.setShader(S.stageShader);S.stageShader:send('vp','row',vp)
g.setDepthMode('lequal',true);g.setMeshCullMode('none');g.setColor(1,1,1,1);g.draw(S.stageMesh)
g.setShader();g.setDepthMode()
if state then
V.PokemonActors.service.withRenderer(vp,function()
for i,r in ipairs(state.rows) do if r.actor then
r.actor:draw(r.actor:matrix((i-2)*17,0,0,math.sin(.25),math.cos(.25)))
end end
return true
end,{eye=eye,focus=focus,width=w,height=h,context={services={informationSurface=true}}})
end
S.text('Choose your Pokémon',40*u,24*u,w-80*u,44*u,32*u,nil,'center')
for i,sp in ipairs(screen.man.species) do
local x=w/2+(i-2)*w*.232-110*u;local y=h*.67
S.panel(x,y,220*u,48*u,u,i==screen.selection+1)
if i==screen.selection+1 then S.select(x+10*u,y+9*u,200*u,30*u,u) end
S.text(P.name(sp),x+20*u,y+8*u,180*u,32*u,24*u,nil,'center')
if state and not state.rows[i].actor then
S.text(state.rows[i].error and 'Model unavailable' or 'Preparing model…',x,y-45*u,220*u,25*u,16*u,nil,'center')
end
end
local x,mw,mh=w*.12,w*.76,96*u;local y=h-mh-24*u
S.panel(x,y,mw,mh,u)
local prompt=screen.confirm and ('Choose '..P.name(screen.mon.species)..'?')
or 'Prof. Birch needs help. Choose a Pokémon to rescue him.'
S.text(prompt,x+24*u,y+14*u,mw-(screen.confirm and 230*u or 48*u),36*u,23*u)
if screen.confirm then
for i,value in ipairs({'YES','NO'}) do
local cx=x+mw-200*u+(i-1)*90*u
if screen.confirm.cursor==i-1 then S.select(cx,y+20*u,80*u,34*u,u) end
S.text(value,cx+10*u,y+20*u,65*u,34*u,23*u)
end
end
S.text(screen.confirm and 'A  Confirm     B  Back' or 'LEFT / RIGHT  Choose     A  View',
x+24*u,y+57*u,mw-48*u,23*u,16*u,{.64,.71,.69,1})
req('src.ui.game3.rse.scene_kit').drawFade(screen.pal,0,w,h)
end)
end
function S.pump(dt)
if S.starter and not S.starter.preview then

S.prepareStarter(S.starter.screen,math.max(0,math.min(.1,tonumber(dt) or 0)))
return
end
if S.starterPrefetch and not (S.starter and not S.starter.preview) then
S.prepareStarter(S.starterPrefetch,dt)
S.starter.preview=true
local ready=true
for _,row in ipairs(S.starter.rows) do if not row.actor then ready=false;break end end

if ready then S.starterPrefetch=nil end
end
end
function S.cancelPrefetch()
S.starterPrefetch=nil
if S.starter and S.starter.preview then S.releaseStarter() end
end
function S.install()
local ok,Starter=pcall(req,'src.ui.game3.rse.starter_choose')
if ok and Starter then
local new,frame,reset,native=Starter.new,Starter.frame,Starter.reset,Starter.draw
local function wanted() return V.UIStyle.feature('revampedStarterUI') end
Starter.new=function(opts)
local screen=new(opts);if wanted() then S.prepareStarter(screen,0) end;S.starterPrefetch=nil
return screen
end
Starter.frame=function(self,...)
local result=frame(self,...)
if result then S.releaseStarter()
elseif wanted() and not (V.FrameWork and V.FrameWork.active(V.Gen3Runtime and V.Gen3Runtime.game or V.mod.game)) then
S.prepareStarter(self,1/60)
end
return result
end
Starter.draw=function(self,...)
if wanted() then return S.starterDraw(self) end
return V.Gen3Overlay.native('revampedStarterUI',native,self,...)
end
Starter.reset=function(...) S.releaseStarter();return reset(...) end

for _,path in ipairs({'src.ui.game3.rse.birch_speech','src.ui.game3.rs.birch_speech'}) do
local found,Birch=pcall(req,path)
if found then local birchNew=Birch.new
Birch.new=function(...)
local result=birchNew(...)
local P=req('src.core.game3.pokemon')
S.starterPrefetch=wanted() and {selection=1,man={species={P.speciesFromNational(252),P.speciesFromNational(255),P.speciesFromNational(258)}}} or nil
return result
end
end
end
end
end
return S
