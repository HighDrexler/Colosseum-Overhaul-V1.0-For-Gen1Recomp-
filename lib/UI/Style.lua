-- Shared UI style: the one place that turns the player's text, size and colour
-- options into fonts and colours, for every generation. Screens ask for a role
-- ("surface", "trim", "accent", "selection") and a size; nothing downstream
-- needs to know which engine or option screen the value came from.
local V=...
local S={version=1,epoch=0,fonts={}}
local GLYPHS={}
for code=32,126 do GLYPHS[#GLYPHS+1]=string.char(code) end
GLYPHS=table.concat(GLYPHS)..'éÉ…—–←→↑↓♂♀×'
local defaults=V.UIOptions.defaults
-- `plain` is the engine's bundled TTF; every other profile resolves through it
-- when the disc font is unavailable, so text can never disappear.
S.profiles={
colosseum={label='COLOSSEUM (GC6E01)',retail=true,filter='linear',scale=1},
og={label='OG STYLE',plain=true,filter='nearest',scale=1},
crisp_large={label='CRISP & LARGE',plain=true,filter='nearest',scale=1.20},
smooth_reader={label='SMOOTH READER',plain=true,filter='linear',scale=1.10},
bold_contrast={label='BOLD HIGH-CONTRAST',plain=true,filter='linear',scale=1.30,weight=1.35},
system_sans={label='SYSTEM SANS',filter='linear',scale=1.05},
}
S.profileOrder={'colosseum','og','crisp_large','smooth_reader','bold_contrast','system_sans'}
local SIZES={small=.90,normal=1,large=1.12,['x-large']=1.24}
local BOXES={compact=.86,normal=1,large=1.08,['x-large']=1.14}

local values={}
function S.invalidate() S.epoch=S.epoch+1;values={} end
function S.option(key)
local v=values[key]
if v~=nil then return v end
local options=V.mod and V.mod.options
if options and options.get then
local ok,got=pcall(options.get,options,key)
if ok then v=got end
end
if v==nil then v=defaults[key] end
if v==nil then v=false end
values[key]=v
return v
end
-- Whether a screen is to be the mod's own. The strict block keeps every one of them, whatever its own switch says.
function S.feature(key)
return S.option(key)~=false or S.option('hideNativeBattleUI')==true
end
-- Stores a choice the way the mod manager does: for this session, for the next one, and for everybody listening.
function S.set(key,value)
local mod=V.mod;local loader=mod and mod.game and mod.game.mods
if not loader then return false end
loader.modOptions=loader.modOptions or {}
loader.modOptions[mod.id]=loader.modOptions[mod.id] or {}
loader.modOptions[mod.id][key]=value
S.invalidate()
pcall(function()
local Save=(V.engineRequire or require)('src.core.SaveData')
local fs=loader.fs
if not (fs and fs.write) then return end
local all=Save.loadOptions(fs)
all.modOptions=all.modOptions or {}
all.modOptions[mod.id]=all.modOptions[mod.id] or {}
all.modOptions[mod.id][key]=value
Save.saveOptions(all,fs)
end)
pcall(function() loader.events:emit('mod.options_changed',{mod=mod.id,key=key,value=value}) end)
return true
end
local theme
function S.theme()
if theme==nil then
theme=V.UITheme and V.UITheme({get=S.option,epoch=function() return S.epoch end}) or false
end
return theme or nil
end
function S.color(role,r,g,b,a)
if type(r)=='table' then r,g,b,a=r[1],r[2],r[3],r[4] end
local t=S.theme()
if t then return t.color(role,r,g,b,a) end
return r,g,b,a==nil and 1 or a
end
function S.setColor(role,...) love.graphics.setColor(S.color(role,...)) end
function S.textScale()
local p=S.profiles[S.option('uiTextProfile')] or S.profiles.colosseum
return p.scale*(SIZES[S.option('uiTextSize')] or 1)
end
function S.boxScale() return BOXES[S.option('uiBoxScale')] or 1 end
-- A page that fills the picture by itself can shrink freely, but grow only up to the edges.
function S.pageScale(k,most) return math.min(k*S.boxScale(),math.max(k,most)) end
-- How far the second print of a letter lies beside the first, in pixels. The disc's own font is drawn once unless the
-- player asks for bold letters.
function S.textWeight(size)
local p=S.profiles[S.option('uiTextProfile')] or S.profiles.colosseum
local mode=S.option('uiTextWeight')
local w=p.weight or mode=='bold' and .9 or (mode=='thin' or p.retail) and 0 or .45
size=tonumber(size)
if not size then return w end
-- Any further and the strokes of small letters close up; in the pixel fonts they would even so, but for a fainter print.
return math.min(w*math.max(1,size/26),size*.032),p.retail and 1 or .45
end
local function plainPath()
if S.plain==nil then
local ok,Font=pcall(V.engineRequire or require,'src.render.Font')
S.plain=ok and type(Font)=='table' and Font.PLAINPIXEL or false
end
return S.plain or nil
end
-- A line of the disc's font is as tall as its size and the letters stand on its lower edge. The other fonts have far
-- taller lines; `line` is what they would be if set like the disc's, `base` where their letters stand.
local em=setmetatable({},{__mode='k'})
function S.font(size) return S.face(size*S.textScale()) end
-- The chosen font at exactly this size.
function S.face(size)
local id=S.option('uiTextProfile')
local p=S.profiles[id] or S.profiles.colosseum
size=math.max(7,math.floor(size+.5))
local key=tostring(id)..':'..size
local f=S.fonts[key]
if f then return f end
if p.retail and V.ColosseumFont then
local ok,made=pcall(V.ColosseumFont.font,size,p.filter)
if ok then f=made end
end
local other=not f
if not f and (p.plain or p.retail) and plainPath() then
local ok,made=pcall(love.graphics.newFont,plainPath(),size,'normal')
if ok then
f=made
-- It has no dots or dashes of its own; those come from the default font instead of showing as boxes.
pcall(f.setFallbacks,f,love.graphics.newFont(size,'normal'))
f:setFilter(p.filter,p.filter)
end
end
if not f then f=love.graphics.newFont(size,'normal',1);f:setFilter('linear','linear') end
-- Upload the common glyphs now; a first-use upload mid-battle is a visible hitch.
local ok,warm=pcall(love.graphics.newText,f,GLYPHS)
if ok and warm and warm.release then warm:release() end
if other then em[f]={line=size*1.1,base=f:getBaseline()} end
S.fonts[key]=f
return f
end
-- The height of a line that is set like the disc's font.
function S.lineHeight(f) local e=em[f];return e and e.line or f:getHeight() end
-- A font made elsewhere, so that its lines are measured and placed like those made here.
function S.adopt(f,size) if f and not em[f] then em[f]={line=size*1.1,base=f:getBaseline()} end end
-- How far down a line has to move so that its letters lie where those of the disc's font at `size` would.
function S.lift(f,size)
local e=em[f]
return math.floor((e and .667*size-e.base+e.line/3 or .667*(size-f:getHeight()))+.5)
end
local function fitted(value,x,y,w,h,size,align,grow)
local f=S.font(size);local e=em[f];local tw,th=f:getWidth(value),e and e.line or f:getHeight()
local k=math.min(1,w/math.max(1,tw),h*(grow or 1)/math.max(1,th))
if e and k<1 then
-- Drawn smaller, a pixel font would lose whole columns; it is set in the size that fits instead.
f=S.face(math.floor(size*S.textScale()*k));e=em[f] or e;tw,th=f:getWidth(value),e.line
k=math.min(1,w/math.max(1,tw))
end
if align=='right' then x=x+w-tw*k elseif align=='center' then x=x+(w-tw*k)/2 end
y=y+(h-th*k)/2
if e then y=y+(th*.9-e.base)*k end
return f,k,tw,th,x,y
end
-- The shape of a line of S.text in plain black.
function S.stamp(value,x,y,w,h,size,grow,alpha)
if value=='' then return end
local f,k,_,_,left,top=fitted(value,x,y,w,h,size,nil,grow)
love.graphics.setFont(f);love.graphics.setColor(0,0,0,alpha);love.graphics.print(value,left,top,0,k,k)
end
-- Single-line text fitted into a box. Returns the width actually inked.
function S.text(value,x,y,w,h,size,color,align,grow)
local g=love.graphics;value=tostring(value or '')
if value=='' then return 0 end
local f,k,tw,th;f,k,tw,th,x,y=fitted(value,x,y,w,h,size,align,grow)
g.setFont(f);g.setColor(0,0,0,.75*(color and color[4] or 1));g.print(value,math.floor(x+1),math.floor(y+1),0,k,k)
g.setColor(color or {.94,.94,.85,1});g.print(value,math.floor(x),math.floor(y),0,k,k)
local bold,ink=S.textWeight(th*k)
if bold>0 then
local r,gr,b,a=g.getColor();g.setColor(r,gr,b,a*ink)
g.print(value,math.floor(x)+bold,math.floor(y),0,k,k)
end
return tw*k
end
-- Drawn, not printed: half the fonts have no gender signs. The ring starts at x, y.
function S.genderSign(x,y,size,gender)
local g=love.graphics;local r=size*.25;local cx,cy=x+r+1,y+r+1
g.push('all');g.origin();g.setLineStyle('smooth');g.setLineWidth(math.max(1.4,size*.14))
if gender=='female' then
g.setColor(.95,.20,.52,1);g.circle('line',cx,cy,r)
g.line(cx,cy+r,cx,cy+r+size*.34);g.line(cx-size*.17,cy+r+size*.2,cx+size*.17,cy+r+size*.2)
else
g.setColor(.02,.63,.84,1);g.circle('line',cx,cy,r)
local ex,ey,arm=cx+r+size*.25,cy-r-size*.25,size*.22
g.line(cx+r*.7,cy-r*.7,ex,ey);g.line(ex-arm,ey,ex,ey,ex,ey+arm)
end
g.pop();return true
end
function S.mobile()
return S.option('mobileBattleUI')==true or (V.UIPresentation and V.UIPresentation.isMobile and V.UIPresentation.isMobile()) or false
end
-- Context for the free-form pages in UI/Presentation.
function S.context(w,h)
local g=love.graphics
local ctx=S.pageContext
if not ctx then
ctx={scale=function() return math.max(.72,math.min(math.min(S.pageW/1280,S.pageH/720),1.75)) end,
dimensions=function() return S.pageW,S.pageH end,
textScale=function() return 1.08 end,textWeight=function() return S.textWeight() end,
boxScale=S.boxScale,
font=S.font,setUIColor=S.setColor,
measure=function(font,s) return font:getWidth(s) end,
roundedRect=function(mode,x,y,cw,ch,r) return love.graphics.rectangle(mode,x,y,cw,ch,r,r) end,
text=function(value,x,y,size,color,align,width)
local G=love.graphics
G.setFont(S.font(size));G.setColor(0,0,0,(color[4] or 1)*.753)
if width then G.printf(value,x+1,y+1,width,align or 'left') else G.print(value,x+1,y+1) end
G.setColor(color)
if width then G.printf(value,x,y,width,align or 'left') else G.print(value,x,y) end
local bold,ink=S.textWeight(G.getFont():getHeight())
if bold>0 then G.setColor(color[1],color[2],color[3],(color[4] or 1)*ink);if width then G.printf(value,x+bold,y,width,align or 'left') else G.print(value,x+bold,y) end end
end}
S.pageContext=ctx
end
ctx.g=g;S.pageW,S.pageH=w,h
ctx.dialogueLift,ctx.dialogueTextScale,ctx.dialogueAllRows,ctx.dialogueSlide=nil,nil,nil,nil
return ctx
end
-- The battle HUD leaves some room above and below its lines, which larger letters may use.
local function hudText(value,x,y,w,h,size,color,align)
return S.text(value,x,y,w,h,size,color,align,math.min(1.2,math.max(1,S.textScale())))
end
-- Everything BattleHUD needs, minus the generation-specific portrait painter.
function S.battleContext(portrait)
local ctx=S.hudContext
if not ctx then
ctx={options={},presentation=V.UIPresentation,setUIColor=S.setColor,font=S.font,text=hudText,print=S.print,boxScale=S.boxScale,
bottomPad=function(w,h,u)
if not S.mobile() then return 24*u end
local P=V.UIPresentation
local reserve=P.isMobile() and P.bottomReserve(w,h,nil,'battle') or 0
if h>w then reserve=math.max(reserve,h*.24)
elseif not P.isMobile() then reserve=math.max(reserve,h*.10) end
return reserve+math.max(3,4*u)
end}
S.hudContext=ctx
end
ctx.g=love.graphics;ctx.portrait=portrait
ctx.portraits=S.option('battlePortraits')~=false
ctx.showTypes=true
ctx.options.width=S.option('battleHudWidth')
ctx.options.height=S.option('battleHudHeight')
ctx.options.portrait=S.option('battleHudPortrait')
return ctx
end
-- A block of lines set by a window itself, in the thickness the player chose.
function S.print(value,x,y,width,align,color)
local g=love.graphics
g.setColor(0,0,0,.75*(color[4] or 1));g.printf(value,x+1,y+1,width,align or 'left')
g.setColor(color);g.printf(value,x,y,width,align or 'left')
local bold,ink=S.textWeight(g.getFont():getHeight())
if bold>0 then g.setColor(color[1],color[2],color[3],(color[4] or 1)*ink);g.printf(value,x+bold,y,width,align or 'left') end
end
if V.UIPresentation then V.UIPresentation.borderStyle=function() return S.option('uiBorderStyle') end end
function S.install(mod)
if S.installed or not (mod and mod.events and mod.events.on) then return end
S.installed=true
pcall(function() mod.events:on('mod.options_changed',function() S.invalidate() end) end)
end
return S
