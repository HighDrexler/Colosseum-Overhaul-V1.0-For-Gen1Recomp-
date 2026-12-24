-- The battle HUD every generation draws.
--
-- Emerald's presentation is the reference: two status cards per side with an
-- outer portrait pod, a centred command box, a centred move box with one info
-- column, and a centred message box. Gen 1, Gen 2, Gen 3 and the promoted
-- doubles controller each translate their own battle state into the plain view
-- described below; nothing in this file knows which engine it is drawing for.
--
-- view = {
--   double = bool,
--   cards = { { side="player"|"enemy", row=0|1, name=, gender="male"|"female"|nil,
--     level=, hp=, max=, ratio=, exp=, status=, types={}, caught=bool,
--     mon=, owner=bool, targeted=bool, committed=bool } },
--   party = { player={...}, enemy={...} },      -- 1=ready, 0=fainted, false=empty
--   mode = "menu"|"moves"|"target"|"list"|"message"|nil,
--   menu = { labels={}, enabled={}, index= },
--   moves = { rows={ {name=,type=,pp=,max=,enabled=} }, index=, label=, target= },
--   list = { rows={ {label=,detail=,enabled=} }, index=, empty= },
--   message = { text=, source=, waiting=bool },
--   notice = string, status = { left=, right= },
-- }
local V=...
local HUD={version=1}
local function clamp(n,a,b) return math.max(a,math.min(b,n)) end
local INK={.94,.94,.85,1}
local GOLD={.88,.75,.35,1}
local BLUE={.56,.76,.92,1}
local AMBER={1,.72,.3,1}
local SELECTED={.97,.94,.76,1}
local IDLE={.76,.79,.72,1}
local DIM={.47,.50,.46,1}
HUD.TYPE_COLORS={
NORMAL={.56,.56,.48},FIRE={.88,.28,.16},WATER={.20,.48,.88},
ELECTRIC={.92,.72,.12},GRASS={.30,.68,.22},ICE={.32,.72,.76},
FIGHTING={.70,.20,.17},FIGHT={.70,.20,.17},POISON={.56,.28,.62},GROUND={.72,.57,.28},
FLYING={.45,.55,.82},PSYCHIC={.86,.27,.49},PSYCHC={.86,.27,.49},BUG={.57,.64,.16},
ROCK={.62,.53,.25},GHOST={.38,.32,.56},DRAGON={.39,.27,.77},
DARK={.36,.29,.25},STEEL={.56,.58,.66},FAIRY={.80,.46,.63},
}
HUD.COMMANDS={'FIGHT','BAG','POKéMON','RUN'}

-- One multiplier table for the size options, so "large" means the same thing
-- whichever game asked for it.
local WIDTH={compact=.86,normal=1,wide=1.10,['x-wide']=1.20}
local HEIGHT={compact=.90,normal=1,tall=1.08,['x-tall']=1.18}
local PORTRAIT={small=.84,normal=1,large=1.12,['x-large']=1.22}

local function status(ctx,role,...)
if role=='trim' then ctx.setUIColor('trim',.77,.69,.39,.95) else ctx.setUIColor(role,...) end
end
local function presentation(ctx) return ctx.presentation end
local function panelContext(ctx,card)
local key=card and '__card' or '__panel'
local out=ctx[key]
if not out then
out={setUIColor=card and function(role,...) status(ctx,role,...) end or function(...) ctx.setUIColor(...) end}
ctx[key]=out
end
out.g=ctx.g
return out
end
function HUD.panel(ctx,x,y,w,h,u,card)
presentation(ctx).consolePanel(panelContext(ctx,card),x,y,w,h,u)
end
function HUD.select(ctx,x,y,w,h,u)
local g=ctx.g
ctx.setUIColor('selection',.33,.35,.32,.85)
g.polygon('fill',x+8*u,y,x+w-5*u,y,x+w,y+h,x+8*u,y+h)
ctx.setUIColor('accent',.90,.23,.13,1)
g.polygon('fill',x-4*u,y+h*.28,x+4*u,y+h*.5,x-4*u,y+h*.72)
end
local function setHP(g,ratio)
if ratio>.5 then g.setColor(.19,.78,.31,1)
elseif ratio>.2 then g.setColor(.96,.7,.09,1)
else g.setColor(.9,.22,.17,1) end
end
function HUD.ball(g,cx,cy,r,state)
if state==false or state==nil then
g.setColor(.34,.35,.33,.62);g.setLineWidth(math.max(1,r*.20))
g.circle('line',cx,cy,r);g.line(cx-r,cy,cx+r,cy);return
end
if state==0 then g.setColor(.34,.35,.33,.95);g.circle('fill',cx,cy,r)
else
g.setColor(.91,.19,.14,1);g.arc('fill','pie',cx,cy,r,math.pi,math.pi*2)
g.setColor(.98,.98,.94,1);g.arc('fill','pie',cx,cy,r,0,math.pi)
end
g.setColor(.055,.065,.060,1);g.setLineWidth(math.max(.8,r*.18))
g.circle('line',cx,cy,r)
if r<4.5 then return end
g.line(cx-r,cy,cx+r,cy)
if state~=0 then
g.setColor(.98,.98,.94,1);g.circle('fill',cx,cy,r*.30)
g.setColor(.055,.065,.060,1);g.circle('line',cx,cy,r*.30)
end
end
local function chip(ctx,value,x,y,w,h,u)
local g=ctx.g;local rgb=HUD.TYPE_COLORS[value] or {.38,.50,.47}
g.setColor(rgb[1]*.46,rgb[2]*.46,rgb[3]*.46,.98);g.rectangle('fill',x,y,w,h,2*u,2*u)
g.setColor(rgb[1],rgb[2],rgb[3],.95);g.setLineWidth(math.max(1,.7*u));g.rectangle('line',x,y,w,h,2*u,2*u)
ctx.text(value,x+2*u,y,w-4*u,h,8*u,INK,'center')
end

-- Card geometry is exported because the doubles target picker, free look and
-- touch input all need to know where a battler's panel sits.
function HUD.cardLayout(ctx,w,h,view)
local o=ctx.options or {}
local u=math.min(w/1280,h/720)*1.2
local narrow=w<h
if narrow then u=math.min(u*1.35,w/560) end
local wide=WIDTH[o.width] or 1
local cardW=248*u*wide
local pod=44*u*(PORTRAIT[o.portrait] or 1)
local margin=24*u
local room=(w-margin*2-12*u)/2-pod-5*u
if ctx.portraits==false then pod=0 end
if cardW>room then cardW=math.max(120*u,room) end
return {u=u,margin=margin,cardW=cardW,pod=pod,rowH=76*u*(HEIGHT[o.height] or 1),
tall=HEIGHT[o.height] or 1}
end
function HUD.cardRect(L,card)
local u=L.u;local player=card.side=='player'
local h=(player and 62 or 52)*u*L.tall
local pod=L.pod>0 and L.pod+5*u or 0
return player and L.margin or L.w-L.margin-L.cardW-pod,
L.margin+(card.row or 0)*L.rowH,L.cardW,h
end
function HUD.targetRing(g,x,y,w,h,u,ally)
local r,gg,b=1,.40,.17
if ally then r,gg,b=.23,.81,1 end
g.setLineWidth(math.max(4,5*u));g.setColor(r,gg,b,.22);g.rectangle('line',x-2*u,y-2*u,w+4*u,h+4*u)
g.setLineWidth(math.max(1.5,2*u));g.setColor(r,gg,b,1);g.rectangle('line',x-2*u,y-2*u,w+4*u,h+4*u)
end
function HUD.card(ctx,L,card)
local g=ctx.g;local u=L.u;local k=L.tall
local player=card.side=='player'
local x,y,w,h=HUD.cardRect(L,card)
local pod=L.pod
HUD.panel(ctx,x,y,w,h,u,true)
if pod>0 then
local px,py=x+w+5*u,y+(h-pod)/2
local P=presentation(ctx);local pc=panelContext(ctx)
P.portraitPod(pc,px,py,pod,u)
if ctx.portrait then ctx.portrait(card.mon,px+1.8*u,py+1.8*u,pod-3.6*u,card) end
P.portraitPodOverlay(pc,px,py,pod,u)
if card.committed then
ctx.text('OK',px+pod*.42,py+pod*.68,pod*.5,pod*.28,9*u,{.50,1,.64,1},'right')
end
end
if card.targeted then HUD.targetRing(g,x,y,w+(pod>0 and pod+5*u or 0),h,u,player) end
if card.owner and not card.targeted then
ctx.setUIColor('accent',.90,.23,.13,1)
g.polygon('fill',x-9*u,y+h*.5-5*u,x-2*u,y+h*.5,x-9*u,y+h*.5+5*u)
end
local gender=card.gender
if gender~='male' and gender~='female' then gender=nil end
local name=tostring(card.name or '')
local nameW=w-(gender and 101 or 79)*u
local nameH=21*u*k
local ink=ctx.text(name,x+12*u,y+6*u,nameW,nameH,19*u*math.min(1.08,k))
if gender then
presentation(ctx).genderGlyph(panelContext(ctx),x+12*u+(ink or nameW)+6*u,y+12*u,11*u,gender)
end
ctx.text('Lv '..tostring(card.level or '?'),x+w-66*u,y+6*u,52*u,nameH,16*u,nil,'right')
local barY=y+32*u*k
ctx.text('HP',x+12*u,barY-4*u,23*u,12*u,11*u,GOLD)
local ratio=clamp(tonumber(card.ratio) or 0,0,1)
local bx,bw=x+39*u,w-53*u
if card.caught then
HUD.ball(g,x+w-18*u,barY+2.5*u,4.6*u,1);bw=bw-14*u
end
g.setColor(.04,.05,.045,1);g.rectangle('fill',bx-1,barY-1,bw+2,7*u)
setHP(g,ratio);g.rectangle('fill',bx,barY,bw*ratio,5*u)
local detailY=y+40*u*k
local statusW=0
if card.status then
statusW=ctx.text(card.status,x+12*u,detailY,40*u,11*u,10*u,AMBER) or 26*u
end
if ctx.showTypes and card.types then
local tx=math.max(bx,x+12*u+statusW+7*u)
local limit=x+w-(player and 101 or 14)*u
local n=math.min(2,#card.types)
local cw=n>0 and math.min(47*u,(limit-tx-(n-1)*4*u)/n) or 0
if cw>18*u then for i=1,n do
chip(ctx,card.types[i],tx+(i-1)*(cw+4*u),detailY+.5*u,cw,10*u,u)
end end
end
if player then
ctx.text(math.floor((tonumber(card.hp) or 0)+.5)..' / '..tostring(card.max or 1),
x+w-97*u,detailY,83*u,11*u,10*u,nil,'right')
local expY=y+(h-8*u)
ctx.text('EXP',x+12*u,expY-4*u,23*u,9*u,8*u,BLUE)
g.setColor(.11,.18,.23,1);g.rectangle('fill',x+39*u,expY,w-53*u,3*u)
g.setColor(.32,.67,.94,1);g.rectangle('fill',x+39*u,expY,(w-53*u)*clamp(tonumber(card.exp) or 0,0,1),3*u)
end
return x,y,w,h
end
local function partyBalls(ctx,L,view,side)
local list=view.party and view.party[side]
if not list then return end
local bottom,found=0,false
for _,card in ipairs(view.cards or {}) do if card.side==side then
local x,y,w,h=HUD.cardRect(L,card)
if y+h>bottom then bottom=y+h;found=x end
end end
local g=ctx.g;local u=L.u;local r=4.2*u;local gap=11.5*u
-- Before anyone is on the field the party is all there is to show, so it takes
-- the card's place the way the cart's own party summary does.
if not found then
if view.mode~='message' or not (view.party.player and view.party.enemy) then return end
local w,h=190*u,34*u;local x=side=='player' and L.margin or L.w-L.margin-w
local R=9*u;local step=27*u
HUD.panel(ctx,x,L.margin,w,h,u*.7,true)
for i=1,6 do HUD.ball(g,x+w/2+(i-3.5)*step,L.margin+h/2,R,list[i]) end
return
end
local width=gap*5+r*2
local x=side=='player' and found+12*u or found+L.cardW-12*u-width
local y=bottom+10*u
g.setColor(.03,.04,.04,.62);g.rectangle('fill',x-5*u,y-r-2*u,width+10*u,r*2+4*u,4*u,4*u)
for i=1,6 do HUD.ball(g,x+r+(i-1)*gap,y,r,list[i]) end
end

-- Command, move, target and item boxes share one frame so the HUD never jumps
-- sideways between pages.
function HUD.boxLayout(ctx,w,h,mode)
local u=math.min(w/1280,h/720)
if w<h then u=math.min(u*1.45,w/880) end
local wide=mode~='menu'
local mh=(mode=='list' and 226 or wide and 132 or 100)*u
local mw=math.min((wide and 820 or 690)*u,w-16*u)
local bottom=ctx.bottomPad and ctx.bottomPad(w,h,u) or 24*u
return (w-mw)/2,h-mh-bottom,mw,mh,u,bottom
end
local function grid(ctx,x,y,w,h,u,info,count,index,draw)
local pad=25*u;local cw=(w-pad*2-info)/2;local rows=math.max(2,math.ceil(count/2))
local rh=(h-22*u)/rows
for i=1,math.max(4,count) do
local cx=x+pad+((i-1)%2)*cw;local cy=y+11*u+math.floor((i-1)/2)*rh
if i==index then HUD.select(ctx,cx,cy,cw-10*u,rh-3*u,u) end
draw(i,cx,cy,cw,rh,i==index)
end
end
function HUD.menu(ctx,w,h,view)
local x,y,mw,mh,u=HUD.boxLayout(ctx,w,h,'menu')
local menu=view.menu or {}
HUD.panel(ctx,x,y,mw,mh,u)
grid(ctx,x,y,mw,mh,u,0,4,menu.index,function(i,cx,cy,cw,rh,selected)
local enabled=not menu.enabled or menu.enabled[i]~=false
ctx.text((menu.labels or HUD.COMMANDS)[i] or '',cx+14*u,cy+4*u,cw-32*u,rh-10*u,24*u,
not enabled and DIM or selected and SELECTED or IDLE)
end)
return x,y,mw,mh,u
end
function HUD.moves(ctx,w,h,view)
local x,y,mw,mh,u=HUD.boxLayout(ctx,w,h,'moves')
local moves=view.moves or {};local rows=moves.rows or {}
local info=180*u
HUD.panel(ctx,x,y,mw,mh,u)
grid(ctx,x,y,mw,mh,u,info,4,moves.index,function(i,cx,cy,cw,rh,selected)
local row=rows[i]
ctx.text(row and row.name or '—',cx+14*u,cy+4*u,cw-32*u,rh-10*u,24*u,
(not row or row.enabled==false or row.pp==0) and DIM or selected and SELECTED or IDLE)
if moves.swap==i then
ctx.g.setColor(GOLD);ctx.g.setLineWidth(math.max(1,1.5*u))
ctx.g.rectangle('line',cx+8*u,cy+1*u,cw-18*u,rh-5*u)
end
end)
local row=rows[moves.index or 1]
local label=view.mode=='target' and 'TARGET' or moves.label or 'PP'
local ix=x+mw-info
local lw=ctx.text(label,ix,y+25*u,84*u,24*u,20*u) or 40*u
if row then
ctx.text(row.type or '—',ix+lw+12*u,y+25*u,info-36*u-lw,24*u,16*u,GOLD,'right')
if view.mode=='target' and moves.target then
ctx.text(moves.target,ix,y+64*u,info-24*u,25*u,20*u,
moves.ally and {.45,.86,1,1} or {1,.62,.42,1})
else
ctx.text(tostring(row.pp or 0)..' / '..tostring(row.max or 0),ix,y+64*u,info-24*u,25*u,23*u)
end
end
return x,y,mw,mh,u
end
function HUD.list(ctx,w,h,view)
local x,y,mw,mh,u=HUD.boxLayout(ctx,w,h,'list')
local list=view.list or {};local rows=list.rows or {};local index=list.index or 1
local visible=list.visible or 6
HUD.panel(ctx,x,y,mw,mh,u)
local first=list.first or clamp(index-3,0,math.max(0,#rows-visible))
local pad=25*u;local top=y+11*u;local footer=20*u;local rh=(mh-22*u-footer)/visible
for i=1,visible do
local at=first+i;local row=rows[at];if not row then break end
local cy=top+(i-1)*rh;local cw=mw-pad*2
if at==index then HUD.select(ctx,x+pad,cy,cw,rh-2*u,u) end
local color=row.enabled==false and DIM or at==index and SELECTED or IDLE
ctx.text(row.label,x+pad+14*u,cy,cw*.62,rh-2*u,20*u,color)
ctx.text(row.detail or '',x+pad+cw*.66,cy,cw*.34-14*u,rh-2*u,16*u,color,'right')
end
if #rows==0 then ctx.text(list.empty or '—',x+pad,top,mw-pad*2,mh-22*u-footer,20*u,DIM,'center') end
if #rows>visible then
local g=ctx.g;local tx=x+mw-14*u;local th=rh*visible
g.setColor(.20,.24,.22,1);g.rectangle('fill',tx,top,3*u,th)
g.setColor(GOLD);g.rectangle('fill',tx,top+th*first/#rows,3*u,th*visible/#rows)
end
ctx.text(list.footer or 'A  Choose     B  Back',x+pad,y+mh-footer-6*u,mw-pad*2,footer,13*u,DIM)
return x,y,mw,mh,u
end

function HUD.dialogueLayout(ctx,w,h,source,padBottom)
local raw=math.min(w/1280,h/720)
-- A handheld-sized canvas scales down with the picture instead of holding the
-- desktop minimums, which would otherwise cover the arena.
local tiny=w<=320 or h<=200
local box=ctx.boxScale and ctx.boxScale() or 1
local u=(tiny and raw or clamp(raw,.72,1.75))*box
local margin=clamp(20*u,10,42)
local width=math.min(w-margin*2,clamp(940*u,400*math.min(1,box),1540*box))
local inset=clamp(32*u,12,56)
local contentW=math.max(1,width-inset*2-clamp(28*u,14,46))
local size=clamp(30*u/box,tiny and 8 or 20,46)
local font=ctx.font(size)
local _,rows=font:getWrap(source or '',contentW)
local minH=clamp(130*u,(tiny and 25 or 88)*math.min(1,box),220*box)
local gap=clamp(44*u,22,72)
local height=math.max(minH,#rows*font:getHeight()+gap)
local bottom=padBottom or clamp(24*u,12,42)
local available=math.max(1,h-bottom-margin)
while height>available and size>8 do
size=size-1;font=ctx.font(size)
_,rows=font:getWrap(source or '',contentW)
height=math.max(minH,#rows*font:getHeight()+gap)
end
height=math.min(height,available)
return {x=(w-width)*.5,y=h-height-bottom,w=width,h=height,
u=u,font=font,fontSize=size,inset=inset,contentW=contentW}
end
function HUD.arrow(ctx,x,y,u)
ctx.setUIColor('accent',.90,.23,.13,1)
ctx.g.polygon('fill',x,y,x+12*u,y,x+6*u,y+8*u)
end
function HUD.message(ctx,w,h,message,padBottom)
local D=V and V.UIDialogue
if D and D.enabled() then
return D.field(w,h,{text=message.text or '',source=message.source,waiting=message.waiting,frame=message.frame,
columns=1,whole=true,bottom=padBottom})
end
local g=ctx.g
local rect=HUD.dialogueLayout(ctx,w,h,message.source or message.text or '',padBottom)
local u=rect.u
HUD.panel(ctx,rect.x,rect.y,rect.w,rect.h,u)
g.setFont(rect.font)
g.setScissor(rect.x+rect.inset,rect.y+8*u,rect.contentW,rect.h-16*u)
local tx,ty=rect.x+rect.inset,rect.y+20*u
ctx.print(message.text or '',tx,ty,rect.contentW,'left',INK)
g.setScissor()
if message.waiting then HUD.arrow(ctx,rect.x+rect.w-30*u,rect.y+rect.h-27*u,u) end
return rect
end
local function strip(ctx,x,y,w,u,left,right,color)
local h=30*u
HUD.panel(ctx,x,y-h-8*u,w,h,u*.55)
ctx.text(left or '',x+18*u,y-h-8*u+3*u,w*(right and .5 or 1)-30*u,h-6*u,16*u,color or GOLD)
if right then ctx.text(right,x+w*.5,y-h-8*u+3*u,w*.5-18*u,h-6*u,15*u,nil,'right') end
return y-h-8*u
end

-- Draws the whole view and returns where each part landed.
function HUD.draw(ctx,w,h,view)
local g=ctx.g
local out={}
local L=HUD.cardLayout(ctx,w,h,view);L.w=w;L.h=h;out.cards=L
for _,card in ipairs(view.cards or {}) do HUD.card(ctx,L,card) end
partyBalls(ctx,L,view,'player');partyBalls(ctx,L,view,'enemy')
local x,y,mw,mh,u
if view.mode=='menu' then x,y,mw,mh,u=HUD.menu(ctx,w,h,view)
elseif view.mode=='moves' or view.mode=='target' then x,y,mw,mh,u=HUD.moves(ctx,w,h,view)
elseif view.mode=='list' then x,y,mw,mh,u=HUD.list(ctx,w,h,view)
elseif view.message and (view.message.source or view.message.text or '')~='' then
local pad=ctx.bottomPad and ctx.bottomPad(w,h,math.min(w/1280,h/720)) or nil
out.message=HUD.message(ctx,w,h,view.message,pad)
x,y,mw,mh,u=out.message.x,out.message.y,out.message.w,out.message.h,out.message.u
end
if x then
out.box={x=x,y=y,w=mw,h=mh,u=u}
if view.status then y=strip(ctx,x,y,mw,u,view.status.left,view.status.right) end
if view.notice then strip(ctx,x,y,mw,u,view.notice,nil,AMBER) end
end
g.setColor(1,1,1,1)
return out
end
return HUD
