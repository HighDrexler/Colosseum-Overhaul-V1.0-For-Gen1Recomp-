local V=...
local req=V.engineRequire or require
local S={rows={},installed=false}
local DEX={ [1]=true,[4]=true,[7]=true }
local ORDER={1,4,7}
local function G() return love.graphics end
local function game() return V.Gen3Runtime.game or V.mod.game end
local function lab()
local g=game();local session=g and V.Gen3Runtime.session(g)
local map=session and session.map
return map=='FR_OAKS_LAB' or map=='PalletTown_ProfessorOaksLab'
end
local function release()
for _,row in pairs(S.rows) do if row.actor then row.actor:release() end end
S.rows={};S.pending=nil
if S.canvas then S.canvas:release();S.canvas=nil end
end
local function rowFor(dex)
local row=S.rows[dex]
if row then return row end
local P=req('src.core.game3.pokemon')
row={dex=dex,mon={species=P.speciesFromNational(dex),speciesNumbering='internal',isShiny=false}}
S.rows[dex]=row
return row
end
function S.pump(dt)
if not lab() then
if next(S.rows) then release() end
return
end
if V.Gen3UI.viewer then return end
local A=V.PokemonActors
if not (A and A.pumpInformation and A.acquireCached) then return end
local Pic=req('src.ui.game3.mon_pic')
local selected=Pic.active and DEX[Pic.species] and Pic.species or nil
local session=V.Gen3Runtime.session(game())
if not selected and session and session.party and #session.party>0 then
if next(S.rows) then release() end
return
end
local pending=S.pending
if not pending then
if selected then
local row=rowFor(selected)
if not row.actor and (row.retryAt or 0)<=(S.clock or 0) then pending=selected end
end
if not pending then
for _,dex in ipairs(ORDER) do
local row=rowFor(dex)
if not row.actor and (row.retryAt or 0)<=(S.clock or 0) then pending=dex;break end
end
end
end
if pending then
if V.ResidentPrewarm and V.ResidentPrewarm.touchViewer then
V.ResidentPrewarm.touchViewer(.2,'frlg-starter-models')
end
S.pending=pending
local row=rowFor(pending)
local ready,why,busy=A.pumpInformation(game(),{mon=row.mon},'body')
row.error=not busy and not ready and why or nil
if ready then
local dex,variant=V.ModelIdentity.resolve(game(),row.mon)
row.actor,row.error=A.acquireCached('cbe-frlg-starter',dex,variant,
{context={game=game(),arena={figureScale=1},services={informationSurface=true}},
battler={mon=row.mon},noSource=true})
if row.actor then
row.actor.worldScale=18/math.max(.1,row.actor.height or 16)
row.actor:spawn(1);row.actor:idle()
else
row.retryAt=(S.clock or 0)+2
end
S.pending=nil
elseif not busy then
S.pending=nil;row.retryAt=(S.clock or 0)+2
end
end
for _,row in pairs(S.rows) do if row.actor then row.actor:update(dt or 1/60) end end
end
local function drawModel(row,x,y,w,h)
if not row.actor then return false end
local canvas,err=V.ModelStage.paint('frlg:starter',row.actor,w,h,{})
if not canvas then row.error=err;return false end
V.ModelStage.present(canvas,x,y,w,h)
G().setColor(1,1,1,1)
return true
end
function S.draw(Pic)
local O=V.Gen3Overlay
local S3=V.Gen3Screens
local row=rowFor(Pic.species)
return O.paint(function(w,h)
local u=math.min(w/1280,h/720)
local width=math.min(w*.37,440*u)
local height=math.min(h*.56,405*u)
local x=math.max(16*u,math.min(w-width-16*u,(Pic.left or 10)*8*w/240))
local y=math.max(16*u,math.min(h-height-16*u,(Pic.top or 3)*8*h/160))
S3.panel(x,y,width,height,u)
local pad=15*u;local artH=height-66*u
if not drawModel(row,x+pad,y+pad,width-2*pad,artH) then
S3.text((row.error or S.error) and 'MODEL UNAVAILABLE' or 'PREPARING 3D MODEL',
x+pad,y+height*.42,width-2*pad,32*u,18*u,{.75,.82,.79,1},'center')
end
local P=req('src.core.game3.pokemon')
S3.text(P.name(row.mon.species),x+pad,y+height-47*u,width-2*pad,31*u,23*u,nil,'center')
end)
end
function S.install()
if S.installed then return end
local Pic=req('src.ui.game3.mon_pic')
local nativeDraw=Pic.draw
Pic.draw=function(...)
if not (Pic.active and DEX[Pic.species] and lab() and V.Gen3Overlay.wanted('revampedStarterUI')) then
return nativeDraw(...)
end
return S.draw(Pic)
end
local U=V.Gen3UI;local pump=U.pump
U.pump=function(dt,...)
S.clock=(S.clock or 0)+(dt or 1/60)
local result={pump(dt,...)}
local ok,err=pcall(S.pump,dt)
S.error=not ok and tostring(err) or nil
return unpack(result)
end
S.installed=true
end
return S
