-- Shared window kit for everything that is not the battle HUD: choices, field
-- dialogue, storage, shops, cards and dex pages. Screens are laid out on one
-- 240x160 design canvas so a page written once reads the same in every
-- generation, whatever the native resolution was.
local V=...
local K={version=1}
local function clamp(n,a,b) return math.max(a,math.min(b,n)) end
K.ink={.94,.94,.85,1};K.muted={.68,.73,.70,1};K.accent={.96,.79,.28,1}
K.good={.34,.85,.49,1};K.bad={1,.55,.38,1};K.dim={.47,.50,.46,1}
local function style() return V.UIStyle end
function K.epoch() return V.UIStyle.epoch end
local panelContext={setUIColor=function(...) V.UIStyle.setColor(...) end}

-- Printed glyphs only: wrapping moves spaces around, so they cannot be counted.
local function glyphs(value) return #(tostring(value):gsub('[%s\128-\191]','')) end
local function cut(line,count)
local seen=0
for at,char in line:gmatch('()([%z\1-\127\194-\244][\128-\191]*)') do
if not char:find('^%s') then
seen=seen+1
if seen>count then return line:sub(1,at-1) end
end
end
return line
end

-- opts.decode   turns engine text into printable UTF-8
-- opts.portrait paints a mon into a pixel rect; opts.model does the same live
-- opts.controls returns the footer line describing the live model's controls
function K.canvas(w,h,opts)
opts=opts or {}
local k=style().pageScale(math.min(w/268,h/192),math.min(w/244,h/180))
local c={k=k,x=(w-240*k)/2,y=math.max(13*k+1,math.min((h-160*k)/2,h-165*k)),w=w,h=h}
local G=love.graphics
function c.rect(x,y,cw,ch) return c.x+x*k,c.y+y*k,(cw or 0)*k,(ch or 0)*k end
function c.panel(x,y,cw,ch,selected,row)
panelContext.g=G
V.UIPresentation.consolePanel(panelContext,c.x+x*k,c.y+y*k,cw*k,ch*k,k*.24,row)
if selected then
local r,g,b=style().color('accent',.92,.73,.22,1)
G.setColor(r,g,b,.16);G.rectangle('fill',c.x+(x+1)*k,c.y+(y+1)*k,(cw-2)*k,(ch-2)*k,2*k)
style().setColor('accent',K.accent);G.rectangle('fill',c.x+(x+1)*k,c.y+(y+3)*k,k,(ch-6)*k)
end
end
function c.width(value,size) return style().font((size or 5)*k):getWidth(tostring(value or ''))/k end
-- `shown` is the part of a still-typing message that is visible. The whole
-- message is laid out, so its lines never shift while the words appear.
function c.text(value,x,y,cw,ch,size,color,align,shown)
value=tostring(value or '');if opts.decode then value=opts.decode(value) end
if value=='' then return end
if shown and opts.decode then shown=opts.decode(shown) end
local pxSize=(size or 5)*k;local f,lines
repeat
f=style().font(pxSize);local _;_,lines=f:getWrap(value,math.max(1,cw*k))
if #lines*f:getHeight()<=ch*k or pxSize<=8 then break end
pxSize=pxSize-1
until false
G.setFont(f)
local px,py=math.floor(c.x+x*k),math.floor(c.y+y*k+math.max(0,(ch*k-#lines*f:getHeight())/2))
if shown and shown~=value then
local left=glyphs(shown)
for i,line in ipairs(lines) do
if left<=0 then break end
local n=glyphs(line)
if n>left then line=cut(line,left) end
left=left-n
local yy=py+(i-1)*f:getHeight()
style().print(line,px,yy,cw*k*4,'left',color or K.ink)
end
return
end
style().print(value,px,py,cw*k,align,color or K.ink)
end
function c.line(value,x,y,cw,ch,size,color,align)
if opts.decode then value=opts.decode(tostring(value or '')) end
return style().text(value,c.x+x*k,c.y+y*k,cw*k,ch*k,(size or 5)*k,color or K.ink,align)/k
end
function c.bar(x,y,cw,ch,ratio,r,g,b)
G.setColor(.04,.05,.045,1);G.rectangle('fill',c.x+x*k,c.y+y*k,cw*k,ch*k)
G.setColor(r or .19,g or .78,b or .31,1);G.rectangle('fill',c.x+x*k,c.y+y*k,cw*k*clamp(ratio or 0,0,1),ch*k)
end
function c.hp(x,y,cw,ch,ratio)
ratio=clamp(ratio or 0,0,1)
if ratio>.5 then c.bar(x,y,cw,ch,ratio) elseif ratio>.2 then c.bar(x,y,cw,ch,ratio,.96,.7,.09)
else c.bar(x,y,cw,ch,ratio,.9,.22,.17) end
end
function c.chip(value,x,y,cw,ch)
local rgb=V.BattleHUD.TYPE_COLORS[value] or {.38,.50,.47}
G.setColor(rgb[1]*.46,rgb[2]*.46,rgb[3]*.46,.98);G.rectangle('fill',c.x+x*k,c.y+y*k,cw*k,ch*k,k,k)
G.setColor(rgb[1],rgb[2],rgb[3],.95);G.setLineWidth(math.max(1,.25*k));G.rectangle('line',c.x+x*k,c.y+y*k,cw*k,ch*k,k,k)
c.line(value,x+1,y,cw-2,ch,ch*.62,K.ink,'center')
end
function c.ball(x,y,r,state) V.BattleHUD.ball(G,c.x+x*k,c.y+y*k,r*k,state) end
function c.image(img,x,y,cw,ch,quad)
if not img then return end
local iw,ih=img:getDimensions();if quad then local _,_,qw,qh=quad:getViewport();iw,ih=qw,qh end
local scale=math.min(cw*k/iw,ch*k/ih)
G.setColor(1,1,1,1)
local px,py=c.x+(x+cw/2)*k-iw*scale/2,c.y+(y+ch/2)*k-ih*scale/2
if quad then G.draw(img,quad,px,py,0,scale,scale) else G.draw(img,px,py,0,scale,scale) end
end
function c.portrait(mon,x,y,cw,ch)
if mon and opts.portrait then return opts.portrait(c,mon,x,y,cw,ch) end
end
function c.model(mon,x,y,cw,ch,owner)
if mon and opts.model then return opts.model(c,mon,x,y,cw,ch,owner) end
return c.portrait(mon,x,y,cw,ch)
end
function c.header(title,detail)
c.panel(0,-13,240,17);c.text(title,6,-9,148,10,6)
c.text(detail or '',157,-8,77,9,4,K.muted,'right')
end
function c.footer(value)
c.panel(0,151,240,13)
local controls=c.modelOwner and opts.controls and opts.controls(c.modelOwner)
if controls then
c.text(value,6,152,228,5,3.5,K.muted)
c.text(controls,6,158,228,5,3.2,K.muted)
else c.text(value,6,154,228,7,3.7,K.muted) end
c.footerControls=controls
end
function c.rows(rows,cursor,x,y,cw,rh,first,count)
first=first or 1;count=count or #rows
for i=first,math.min(#rows,first+count-1) do
local yy=y+(i-first)*rh;c.panel(x,yy,cw,rh-1,i==cursor,true)
local row=rows[i];local tbl=type(row)=='table'
local color=tbl and row.enabled==false and K.dim or i==cursor and K.accent or K.ink
local detail=tbl and row.detail
c.text(tbl and row.label or row,x+5,yy+2,(detail and cw*.62 or cw-10),rh-4,5,color)
if detail then c.text(detail,x+cw*.62,yy+2,cw*.38-5,rh-4,4.5,color,'right') end
end
if #rows>count then
G.setColor(.20,.24,.22,1);G.rectangle('fill',c.x+(x+cw+1)*k,c.y+y*k,k,(count*rh-1)*k)
style().setColor('accent',K.accent)
G.rectangle('fill',c.x+(x+cw+1)*k,c.y+(y+(count*rh-1)*(first-1)/#rows)*k,k,(count*rh-1)*k*count/#rows)
end
end
-- First visible row for a list of `total` with `count` shown and `cursor` kept in view.
function c.window(cursor,total,count)
return clamp((cursor or 1)-math.floor(count/2),1,math.max(1,total-count+1))
end
return c
end
function K.levelUp(c,info)
c.panel(143,7,97,132);c.text(info.title or 'LEVEL UP',150,12,83,10,5.5,K.accent)
if info.name then c.line(info.name..(info.level and '   Lv '..info.level or ''),150,21,83,7,4,K.muted) end
for i,row in ipairs(info.rows or {}) do
local y=30+(i-1)*14
c.text(row.label,150,y,45,13,4.5)
if row.delta~=nil and row.value~=nil then
c.line(row.value,190,y,22,13,5,nil,'right')
c.line((row.delta>=0 and '+' or '')..row.delta,213,y,20,13,4.5,row.delta>0 and K.good or K.muted,'right')
else
local n=row.delta~=nil and ((row.delta>=0 and '+' or '')..row.delta) or row.value
c.line(n,206,y,27,13,5,nil,'right')
end
end
c.text(info.footer or 'A / B CONTINUE',150,120,83,12,3.9,K.muted)
end
-- The standard floating choice box. It docks to the dialogue it belongs to.
function K.choices(w,h,options,cursor,cols,opts)
if not options or #options==0 then return false end
opts=opts or {}
local g=love.graphics;local St=style();local u=clamp(math.min(w/1280,h/720),.72,1.75)
if w<=320 or h<=200 then u=math.min(w/1280,h/720)*1.25 end
u=u*St.boxScale()
panelContext.g=g
local ctx=panelContext
if opts.opaque then
ctx={g=g,setUIColor=function(role,r,gg,b,a)
local nr,ng,nb,na=St.color(role,r,gg,b,a);g.setColor(nr,ng,nb,role=='surface' and 1 or na)
end}
end
cols=math.max(1,cols or 1)
local size=23*u;local f=St.font(size);local cw=(opts.minWidth or 180)*u;local rows=math.ceil(#options/cols)
for _,label in ipairs(options) do cw=math.max(cw,f:getWidth(label)+46*u) end
cw=math.min(cw,(w-48*u)/cols)
-- Counted in whole rows first: divided back out of the height, two rows can come out as 1.9999 and lose the second answer.
local rowH=37*u;local visible=math.max(1,math.min(rows,math.floor((h*.65-24*u)/rowH+.001)))
local height=visible*rowH+24*u
local selectedRow=math.floor(((cursor or 1)-1)/cols)
local first=math.max(0,selectedRow-visible+1)
local dialog=opts.anchor
local width=cw*cols;local x=(dialog and dialog.x+dialog.w or w-24*u)-width
x=clamp(x,24*u,math.max(24*u,w-width-24*u))
local y=math.max(20*u,(dialog and dialog.y or h-24*u)-height-14*u)
-- Colosseum asks on the left, right above its message window.
if dialog and dialog.colosseum then x=math.max(12*u,dialog.x+4*dialog.u) end
if opts.center then x=(w-width)/2;if not dialog then y=(h-height)/2 end end
V.UIPresentation.consolePanel(ctx,x,y,width,height,u)
local hud=St.battleContext()
for i,label in ipairs(options) do
local row=math.floor((i-1)/cols)-first;local col=(i-1)%cols
if row>=0 and row<visible then
local xx,yy=x+col*cw+16*u,y+12*u+row*rowH
if i==cursor then V.BattleHUD.select(hud,xx,yy,cw-32*u,rowH,u) end
local off=opts.disabled and opts.disabled[i]
St.text(label,xx+18*u,yy,cw-52*u,rowH,size,off and K.dim or nil)
end
end
if first>0 or first+visible<rows then
St.text((selectedRow+1)..' / '..rows,x,y+height-13*u,width-14*u,12*u,10*u,nil,'right')
end
g.setColor(1,1,1,1)
return {x=x,y=y,w=width,h=height}
end
-- Field dialogue: the same box, size, lift and full-page wrapping everywhere.
function K.dialogue(w,h,shown,source,waiting,frame,opts)
local D=V.UIDialogue
if D.enabled() and type(shown)=='table' and #shown>0 then
return D.field(w,h,{text=table.concat(shown,'\n'),source=table.concat(source or shown,'\n'),waiting=waiting,frame=frame,
slide=opts and opts.slide,opaque=opts and opts.opaque,columns=opts and opts.columns})
end
local ctx=style().context(w,h)
ctx.dialogueLift=18*ctx.scale();ctx.dialogueTextScale=1.25
ctx.dialogueAllRows=true;ctx.dialogueSlide=opts and opts.slide
return V.UIPresentation.compactDialogue(ctx,shown,source,waiting,frame)
end
return K
