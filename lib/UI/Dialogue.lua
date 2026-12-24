-- The message window of Pokémon Colosseum: a dark see-through plate with soft edges and no frame, the
-- words from its upper left corner on and a green arrow right behind the last of them. All sizes are those of the
-- original picture of 640x480. Drawn from scratch; nothing of it comes from the disc but the letters.
local V=...
local D={version=1}
local WIDTH,PITCH,SIZE,PADX,PADY=576,33,22,24,17
local function clamp(n,a,b) return math.max(a,math.min(b,n)) end
-- The original window takes a third of the picture. Here it is smaller and only as tall as its text needs, except in a
-- narrow window, where the letters would become too small.
local function scale(w,h) return math.min(w/640,h/480*.78) end
function D.enabled() return V.UIStyle.option('dialogueStyle')~='overhaul' end

-- Printed glyphs only: joining and wrapping rows moves the spaces around.
local function glyphs(s) return #(s:gsub('[%s\128-\191]','')) end
local function cut(row,count)
local seen=0
for at,char in row:gmatch('()([%z\1-\127\194-\244][\128-\191]*)') do
if not char:find('^%s') then
seen=seen+1
if seen>count then return row:sub(1,at-1) end
end
end
return row
end
local function clean(s) return (tostring(s or ''):gsub('\r',''):gsub('[\v\f]','\n'):gsub('#%f[M%z]','POKé')) end
-- The cartridges break a line where their narrow window ends. Such a break goes; one the writer wanted stays.
-- `columns` is the length of a line on the cartridge.
-- Words of the scripts that are written with a hyphen; any other one at the end of a line only splits a word.
local HYPHEN={type=true,like=true,than=true,fruit=true,kind=true,belly=true,de=true,well=true,self=true,half=true}
function D.flow(source,columns)
columns=columns or 18
local out={}
for row in (clean(source)..'\n'):gmatch('(.-)\n') do
row=row:gsub('^%s+',''):gsub('%s+$','')
local before=out[#out]
if row=='' then
-- An empty line carries nothing.
elseif before and (glyphs(before.last)+select(2,before.last:gsub('%s',''))+1+glyphs(row:match('^%S+'))>columns
or before.last:find('[%l,]$') or row:find('^%l') and not before.last:find('[%.!%?:]$')) then
local head,tail=before.last:match('(%l+)%-$'),row:match('^%l+')
if head and tail and not HYPHEN[head] and not HYPHEN[tail] then before.text=before.text:sub(1,-2)..row
else before.text=before.text..(before.last:find('%w%-$') and '' or ' ')..row end
before.last=row
else out[#out+1]={text=row,last=row} end
end
for i,row in ipairs(out) do out[i]=row.text end
return table.concat(out,'\n')
end

local plate,quads
local EDGE,CELL=20,24
local function edges()
if plate then return plate end
-- Alpha of a rounded rectangle whose rim fades out; one corner, mirrored for the others by the quads.
local n=CELL*2+2
local data=love.image.newImageData(n,n)
data:mapPixel(function(px,py)
local x=math.min(px,n-1-px)+.5;local y=math.min(py,n-1-py)+.5
local dx,dy=math.max(0,EDGE-x),math.max(0,EDGE-y)
local t=clamp((EDGE-math.sqrt(dx*dx+dy*dy))/11,0,1)
return 1,1,1,t*t*(3-2*t)
end)
plate=love.graphics.newImage(data);plate:setFilter('linear','linear')
quads={}
local at,size={0,CELL,CELL+2},{CELL,2,CELL}
for row=1,3 do for col=1,3 do
quads[#quads+1]=love.graphics.newQuad(at[col],at[row],size[col],size[row],n,n)
end end
return plate
end
function D.plate(x,y,w,h,u,alpha,glow)
local g=love.graphics;local image=edges()
local r,gr,b,a=V.UIStyle.color('surface',.035,.04,.035,alpha or .62)
glow=glow or 0;r,gr,b=r+glow,gr+glow,b+glow
g.setColor(r,gr,b,a)
local c=math.min(CELL*u*.8,w*.5,h*.5);local s=c/CELL
local xs,ys={x,x+c,x+w-c},{y,y+c,y+h-c}
local sx,sy={s,(w-c*2)/2,s},{s,(h-c*2)/2,s}
for row=1,3 do for col=1,3 do
g.draw(image,quads[(row-1)*3+col],xs[col],ys[row],0,sx[col],sy[row])
end end
end

-- opts: source, columns, bottom (room the caller keeps free below), whole (a battle message: the
-- whole text at once on a darker plate)
function D.layout(w,h,opts)
local St=V.UIStyle
local u=scale(w,h)
local box=St.boxScale()
local width=math.min(w-12*u,WIDTH*u*box)
local source0=opts.source or ''
local source=D.flow(source0,opts.columns)
local size,text,rows=SIZE*u,nil,nil
local bottom=opts.bottom or 0
local content=width-PADX*2*u
local height,shown
local _,breaks=clean(source0):gsub('%s+$',''):gsub('\n+','')
repeat
text=St.font(size)
local _;_,rows=text:getWrap(source,content-14*u)
local pitch=math.max(PITCH*u*size/(SIZE*u)*St.textScale(),St.lineHeight(text)*1.12)
-- A page of more than two lines waits for the player before each further one, so two at a time are enough.
shown=math.max(1,(opts.whole or breaks<2) and #rows or math.min(2,#rows))
height=shown*pitch+PADY*2*u
if height<=(h-bottom)*.5 or size<=8 or size<SIZE*u*.62 then
return {x=(w-width)*.5,y=math.max(4*u,h-bottom-height),w=width,h=height,u=u,
rows=rows,shown=shown,size=size,pitch=pitch,font=text,content=content,colosseum=true}
end
size=size-1
until false
end
-- opts, besides those of the layout: text (what is shown so far), waiting, frame, slide (0 to 1, out of the picture),
-- opaque (over a page of its own, where the picture behind must not show through)
-- A soft dark rim around the letters keeps them readable over light and busy backgrounds.
local RIM={{-1,0},{1,0},{0,-1},{0,1},{-.7,-.7},{.7,-.7},{-.7,.7},{.7,.7}}
local function halo(row,x,y,L)
local St=V.UIStyle;local far=math.max(1,L.size*St.textScale()/16)
for _,at in ipairs(RIM) do St.stamp(row,x+at[1]*far,y+at[2]*far,L.content,L.pitch,L.size,1.3,.34) end
end
function D.draw(w,h,opts)
local g=love.graphics;local St=V.UIStyle
local source=opts.source or opts.text or ''
opts.source=source
local L=D.layout(w,h,opts);local u=L.u
L.y=L.y+(h-L.y)*clamp(tonumber(opts.slide) or 0,0,1)
g.push('all')
-- Rooms often have nothing but black around them, where the plate of a battle would look solid.
if opts.opaque then D.plate(L.x,L.y,L.w,L.h,u,.85)
elseif opts.whole then D.plate(L.x,L.y,L.w,L.h,u)
else D.plate(L.x,L.y,L.w,L.h,u,.68,.06) end
local left=opts.text and glyphs(clean(opts.text)) or math.huge
local x,y=L.x+PADX*u,L.y+PADY*u
local endX,endY=x,y
local lines={}
for _,row in ipairs(L.rows) do
if left<=0 then break end
row=row:gsub('%s+$','')
lines[#lines+1]=cut(row,left);left=left-glyphs(row)
end
for i=math.max(1,#lines-L.shown+1),#lines do
local shown=lines[i]
halo((shown:gsub('%s+$','')),x,y,L)
endX=x+St.text((shown:gsub('%s+$','')),x,y,L.content,L.pitch,L.size,{.96,.96,.94,1},'left',1.3)
endY=y;y=y+L.pitch
end
if opts.waiting then
local bob=((tonumber(opts.frame) or 0)%40<20) and 0 or 2*u
local ax,ay=math.min(endX+5*u,L.x+L.w-20*u),endY+L.pitch*.5-5*u+bob
g.setColor(0,0,0,.6);g.polygon('fill',ax+u,ay+u,ax+13*u,ay+u,ax+7*u,ay+12*u)
g.setColor(.16,.80,.62,1);g.polygon('fill',ax,ay,ax+12*u,ay,ax+6*u,ay+11*u)
end
g.pop()
return L
end
-- People, signs and battles all speak through the same window at the same place.
function D.field(w,h,opts)
opts.bottom=opts.bottom or math.max(24*math.min(w/1280,h/720),V.UIPresentation.isMobile() and V.UIPresentation.bottomReserve(w,h) or 0)
return D.draw(w,h,opts)
end
return D
