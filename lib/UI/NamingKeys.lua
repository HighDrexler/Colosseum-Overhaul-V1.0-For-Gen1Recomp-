-- The naming keyboard every generation shares.
--
-- st: title, name | chars, maxLen, pages{{id,rows}}, page, row, col, btn, message
-- `pages` defaults to Emerald's three. With `actionRow` the PAGE / DELETE /
-- CONFIRM cards sit under the keys, where the Game Boy grids put them, so the
-- D-pad moves the way the screen reads.
local V=...
local N={version=1}
local ink={.88,.90,.82,1}
local muted={.65,.69,.62,1}
local accent={.96,.82,.49,1}
local PAGE_NAMES={UPPER='Uppercase',LOWER='Lowercase',OTHERS='Symbols'}
N.pages={
{id='UPPER',rows={{'A','B','C','D','E','F',' ','.'},{'G','H','I','J','K','L',' ',','},
{'M','N','O','P','Q','R','S'},{'T','U','V','W','X','Y','Z'}}},
{id='LOWER',rows={{'a','b','c','d','e','f',' ','.'},{'g','h','i','j','k','l',' ',','},
{'m','n','o','p','q','r','s'},{'t','u','v','w','x','y','z'}}},
{id='OTHERS',rows={{'0','1','2','3','4'},{'5','6','7','8','9'},
{'!','?','♂','♀','/','-'},{'…','“','”','‘',"'"}}},
}
local panelContext={setUIColor=function(...) V.UIStyle.setColor(...) end}
local function characters(value)
local out={}
for ch in tostring(value or ''):gmatch('[%z\1-\127\194-\244][\128-\191]*') do out[#out+1]=ch end
return out
end
N.characters=characters

function N.draw(st,w,h,rect,floating)
local G,St=love.graphics,V.UIStyle
G.push('all');G.origin();G.setShader();G.setDepthMode()
G.setScissor();G.setBlendMode('alpha');G.setLineStyle('smooth')
if not floating then G.clear(.035,.045,.041,1) end
rect=rect or {x=0,y=0,w=w,h=h}
local s=St.pageScale(math.min(rect.w/960,rect.h/640),0)
local ox=rect.x+(rect.w-960*s)/2;local oy=rect.y+(rect.h-640*s)/2
local function xy(x,y) return math.floor(ox+x*s+.5),math.floor(oy+y*s+.5) end
local function label(value,x,y,width,size,color,align)
value=tostring(value or '')
local f=St.font(size*s);local maxWidth=width*s
if f:getWidth(value)>maxWidth then f=St.font(size*s*maxWidth/f:getWidth(value)) end
local px,py=xy(x,y)
if align=='center' then px=px+(maxWidth-f:getWidth(value))/2
elseif align=='right' then px=px+maxWidth-f:getWidth(value) end
G.setFont(f);St.print(value,math.floor(px+.5),py,maxWidth*4,'left',color or ink)
end
local function card(x,y,cw,ch,selected,key)
local px,py=xy(x,y)
if not key then panelContext.g=G;V.UIPresentation.consolePanel(panelContext,px,py,cw*s,ch*s,s) end
if selected then V.BattleHUD.select(St.battleContext(),px+7*s,py+3*s,(cw-14)*s,(ch-6)*s,s) end
end
local function glyph(ch,x,y,cw,chh,size,color)
if ch=='♂' or ch=='♀' then
-- Drawn, not printed: half the fonts have no gender signs.
local cx,cy=xy(x+cw/2,y+chh*.42);local r=size*s*.21
G.setColor(color or ink);G.setLineWidth(math.max(1,size*s*.065))
G.circle('line',cx,cy,r,32)
if ch=='♀' then
G.line(cx,cy+r,cx,cy+r*2.3);G.line(cx-r*.6,cy+r*1.75,cx+r*.6,cy+r*1.75)
else
local ex,ey=cx+r*1.8,cy-r*1.8
G.line(cx+r*.7,cy-r*.7,ex,ey);G.line(ex-r,ey,ex,ey,ex,ey+r)
end
else
local f=St.font(size*s)
label(ch,x,y+(chh-f:getHeight()/s)/2,cw,size,color,'center')
end
end
card(40,20,880,58)
label(st.title or 'Name',64,34,832,26,ink)
card(40,90,880,122)
local chars=st.chars or characters(st.name)
local count=math.max(1,tonumber(st.maxLen) or 7)
label(#chars..' / '..count,770,104,126,14,muted,'right')
-- Mail is two lines of sixteen; a name is one.
local perLine=count>16 and math.ceil(count/2) or count
local lines=math.ceil(count/perLine)
local step=math.min(56,800/perLine)
local top,pitch,size=lines>1 and 112 or 128,46,lines>1 and 24 or 30
local tall=lines>1 and 38 or 60
for i=1,count do
local x=64+((i-1)%perLine)*step
local y=top+math.floor((i-1)/perLine)*pitch
local current=i==#chars+1
if current then card(x,y,step-9,tall,true,true) end
if chars[i] then glyph(chars[i],x,y,step-9,tall,size) end
local px,py=xy(x+5,y+tall+2)
G.setColor(current and accent or {.35,.39,.34,1})
G.rectangle('fill',px,py,(step-19)*s,math.max(1,2*s))
end
local pages=st.pages or N.pages
local pageIndex=(st.swapT and st.swapT>=64 and st.swapTo) or st.page or 1
local page=pages[pageIndex] or pages[1]
local rows=page.rows or {}
local keysWide=st.actionRow and 880 or 648
local keysTall=st.actionRow and 246 or 318
card(40,236,keysWide,keysTall)
label(PAGE_NAMES[page.id] or 'Keyboard',64,st.actionRow and 246 or 251,410,17,muted)
label(pageIndex..' / '..#pages,keysWide-58,st.actionRow and 246 or 251,74,15,muted,'right')
local columns=1
for _,row in ipairs(rows) do columns=math.max(columns,#row) end
local keyStep=(keysWide-40)/columns
local keyTop=st.actionRow and 272 or 286
local rowStep=math.min(62,(keysTall-(keyTop-236)-6)/math.max(1,#rows))
local keyTall=rowStep-(st.actionRow and 4 or 10)
for r,row in ipairs(rows) do
for col,ch in ipairs(row) do
local x=64+(col-1)*keyStep;local y=keyTop+(r-1)*rowStep
local selected=st.swapT==nil and st.row==r and st.col==col
card(x,y,keyStep-8,keyTall,selected,true)
local word=ch==' ' or ch:find('^%w%w')
glyph(ch==' ' and 'Space' or ch,x,y,keyStep-8,keyTall,word and 13 or 25,selected and accent or ink)
end
end
local nextPage=pages[pageIndex%#pages+1]
local hints=st.hints or {PAGE_NAMES[nextPage.id] or 'Next page','B button','START, then A'}
for i,value in ipairs({'Page','Delete','Confirm'}) do
local x,y,cw,ch=712,236+(i-1)*112,208,94
if st.actionRow then x,y,cw,ch=40+(i-1)*298,490,284,72 end
local selected
if st.actionRow then selected=st.btn==i else selected=st.col>(#(rows[st.row] or {})) and st.btn==i end
card(x,y,cw,ch,selected)
label(value,x+22,y+(st.actionRow and 9 or 18),cw-44,23,selected and accent or ink)
label(hints[i],x+22,y+(st.actionRow and 42 or 55),cw-44,13,muted)
end
card(40,574,880,38)
label(st.footer or 'D-pad  Move     A  Select     B  Delete     SELECT  Page',64,583,832,14,muted,'center')
if st.message then
G.setColor(0,0,0,.65);G.rectangle('fill',0,0,w,h)
card(70,220,820,190)
local px,py=xy(100,248)
G.setFont(St.font(24*s));St.print(st.message,px,py,760*s,'left',ink)
label('A  Continue',100,369,760,17,accent,'right')
end
G.pop();return true
end
return N
