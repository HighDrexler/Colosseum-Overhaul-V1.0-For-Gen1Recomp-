-- The service pages every generation shares: shops, storage, dex, card, save.
--
-- Emerald is the reference layout. A page takes a ServiceKit canvas and a plain
-- view table; whoever owns the engine state builds that table, so nothing here
-- knows which game it is drawing. Pages paint everything between the header and
-- footer bars; `P.show` adds both.
local V=...
local K=V.ServiceKit
local P={version=1}
local YES_NO={'YES','NO'}
local function clamp(n,a,b) return math.max(a,math.min(b,n)) end
local function flat(value) return (tostring(value or ''):gsub('[\r\n\v\f]+',' ')) end

function P.show(c,title,render,view)
c.header(title,view.detail)
render(c,view)
c.footer(view.footer or 'A SELECT   B BACK')
end

-- Plain cursor list on one panel, the way the cart's own menus float.
function P.menuRows(c,rows,index,x,y,w,pitch,color)
for i,row in ipairs(rows) do
local label,detail=row,nil
if type(row)=='table' then label,detail=row.label,row.detail end
local yy=y+(i-1)*pitch
if i==index then c.text('>',x,yy,7,pitch,6,K.accent) end
c.line(label,x+9,yy,detail and w*.6 or w-12,pitch,6,i==index and K.accent or color)
if detail then c.line(detail,x+w*.6,yy,w*.4-6,pitch,5,K.muted,'right') end
end
end
-- A message is a string, or {text,shown,waiting} while the engine is typing it.
function P.message(c,value,x,y,w,h,size)
c.panel(x,y,w,h)
if type(value)~='table' then c.text(flat(value),x+7,y+4,w-14,h-8,size or 5);return end
c.text(flat(value.text),x+7,y+4,w-14,h-8,size or 5,nil,nil,value.shown and flat(value.shown))
if value.waiting then c.text('▼',x+w-10,y+h-9,7,7,4,K.accent,'center') end
end
function P.confirm(c,index,x,y,w,rh)
rh=rh or 15
c.panel(x,y,w,rh*2+8);c.rows(YES_NO,index,x+4,y+4,w-8,rh)
end
function P.popup(c,rows,index,x,y,w,rh)
rh=rh or 15
c.panel(x,y,w,#rows*rh+7);c.rows(rows,index,x+4,y+4,w-8,rh)
end

-- view: rows, index, width, message, confirm
function P.pc(c,view)
local rows=view.rows or {}
local pitch=#rows>6 and math.floor(98/#rows) or 16
if #rows>0 then
c.panel(5,5,view.width or 118,#rows*pitch+8)
P.menuRows(c,rows,view.index,9,9,(view.width or 118)-8,pitch)
end
if view.facts then
local x=(view.width or 118)+12
c.panel(x,5,235-x,#view.facts*14+8)
for i,row in ipairs(view.facts) do
c.line(row[1],x+7,9+(i-1)*14,(228-x)*.6,14,4.6,K.muted)
c.line(row[2],x+7,9+(i-1)*14,221-x,14,5,nil,'right')
end
end
if view.message then P.message(c,view.message,5,112,230,36,6) end
if view.confirm then P.confirm(c,view.confirm,165,68,70) end
end

-- view: rows, index, message
function P.shopRoot(c,view)
c.rows(view.rows,view.index,0,7,91,18)
if view.money then
c.panel(149,7,91,24);c.text('MONEY',155,10,79,7,4,K.muted)
c.line(view.money,155,17,79,12,6.5,K.accent,'right')
end
if view.message then P.message(c,view.message,0,115,240,33,5) end
if view.confirm then P.confirm(c,view.confirm,154,73,86) end
end

-- view: money, icon(c,x,y,scale), rows{label,price,note,enabled}, index,
-- description, quantity{n,total,max}, confirm, message
function P.shop(c,view)
c.panel(0,7,91,141);c.text('MONEY',6,13,79,10,4.5,K.muted)
c.line(view.money,6,25,79,15,7,K.accent)
if view.icon then view.icon(c,27,55,1.2) end
local rows=view.rows or {}
local visible=view.quantity and 7 or 10
local first=c.window(view.index,#rows,visible)
for i=first,math.min(#rows,first+visible-1) do
local row=rows[i];local y=7+(i-first)*14
c.panel(97,y,143,13,i==view.index)
local color=row.enabled==false and K.dim or i==view.index and K.accent or K.ink
c.line(row.label,102,y+1,92,11,5,color)
if row.price then c.line(row.price,193,y+1,42,11,5,row.enabled==false and K.dim or K.muted,'right') end
end
if #rows>visible then
local h=visible*14-1
love.graphics.setColor(.20,.24,.22,1);love.graphics.rectangle('fill',c.rect(241,7,1,h))
V.UIStyle.setColor('accent',K.accent)
love.graphics.rectangle('fill',c.rect(241,7+h*(first-1)/#rows,1,h*visible/#rows))
end
if view.message then P.message(c,view.message,0,88,91,60,4.6)
else c.text(flat(view.description),7,90,77,54,4.6,K.muted) end
local q=view.quantity
if q then
c.panel(98,110,141,38)
c.text('QUANTITY  × '..q.n,104,114,129,13,5.5,K.accent)
c.line(q.total or '',104,131,129,12,5.5,nil,'right')
end
if view.confirm then P.confirm(c,view.confirm,153,68,86) end
end

-- view: name, money, icon, quantity{n,max,total}, confirm, message
function P.shopSell(c,view)
local q=view.quantity or {}
c.panel(0,7,104,104);c.text(view.name,7,12,90,16,6,K.accent)
c.text('MONEY  '..tostring(view.money or 0),7,33,90,13,4.5)
if view.icon then view.icon(c,39,72,1.5) end
c.panel(110,7,130,104)
c.text('QUANTITY  '..tostring(q.n or 1)..(q.max and ' / '..q.max or ''),117,15,116,16,6)
c.text('SALE VALUE  '..tostring(q.total or 0),117,39,116,16,5,K.accent)
if view.confirm then c.rows(YES_NO,view.confirm,116,65,118,19) end
if view.message then P.message(c,view.message,0,117,240,31,5.5) end
end

-- view: title, icon, description, rows, index, count, submenu{rows,index},
-- quantity{n}, confirm, message
function P.itemPc(c,view)
c.panel(0,7,91,141);c.text(view.title,6,12,79,13,5,K.accent)
if view.icon then view.icon(c,26,50,1.25) end
c.text(flat(view.description),7,85,77,53,5,K.muted)
local rows=view.rows or {};local count=view.count or 8
c.rows(rows,view.index,97,7,143,17,view.first or c.window(view.index,#rows,count),count)
if view.submenu then P.popup(c,view.submenu.rows,view.submenu.index,128,92,111)
elseif view.quantity then
c.panel(98,108,141,39);c.text('QUANTITY   × '..view.quantity.n,104,112,129,15,6,K.accent)
c.text('↑ / ↓ ADJUST   A CONFIRM   B CANCEL',104,132,129,10,3.8)
elseif view.confirm then P.confirm(c,view.confirm,151,80,85) end
if view.message then P.message(c,view.message,0,112,view.wide and 240 or 145,36,4.8) end
end

-- One storage canvas. `cols`/`rows` describe the box grid, so a 30-slot and a
-- 20-slot box are the same page with different cells.
-- view: mon, name, level, held, note, details{hp,max,stats,moves}, left/right tabs,
-- box{title,arrows,selected}, cells[], capacity, cols, index, drawer, popup, picker,
-- message, confirm
local function monPanel(c,view)
local mon=view.mon
c.panel(0,7,75,140);c.line(view.name or 'POKéMON STORAGE',5,11,65,11,6)
if not mon then
c.text(view.empty or 'Select a Pokémon\nto view its details.',7,58,61,32,5,K.muted);return
end
local d=view.details
c.model(mon,2,24,71,d and 50 or 81,view.owner)
if not d then
c.text(view.level,6,108,63,10,5,K.accent)
c.text(view.held or 'No held item',6,120,63,10,4,K.muted)
if view.note then c.text(view.note,6,133,63,8,3.6,K.muted) end
return
end
c.line(view.level,6,75,30,8,5,K.accent)
c.line(d.hp and (d.hp..' / '..d.max) or '',34,75,35,8,4.4,nil,'right')
c.hp(6,84,63,2.4,d.ratio)
local y=88
if view.held then c.line(view.held,6,y,63,7,4,K.muted);y=y+7 end
for i=1,4 do
local m=d.moves and d.moves[i]
c.line(m and m[1] or '-----',6,y+(i-1)*7,45,7,4,m and K.ink or K.dim)
if m then c.line(m[2],50,y+(i-1)*7,19,7,3.6,K.muted,'right') end
end
y=y+30
local n=#(d.stats or {});local per=n>4 and 3 or 2;local cw=63/per
for i,row in ipairs(d.stats or {}) do
local xx,yy=6+((i-1)%per)*cw,y+math.floor((i-1)/per)*8
c.line(row[1],xx,yy,cw*.5,8,3.4,K.muted);c.line(row[2],xx+cw*.45,yy,cw*.5,8,4,nil,'right')
end
end
P.monPanel=monPanel
local function cell(c,view,i,x,y,w,h)
local mon=view.cells[i]
c.panel(x,y,w,h,view.index==i and not view.drawer)
if not mon then return end
local size=math.min(h-2,19)
c.portrait(mon,x+(w>30 and 2 or (w-size)/2),y+1,size,h-2)
if w>30 then
c.line(view.cellLabel and view.cellLabel(mon) or '',x+size+3,y+2,w-size-5,h-4,4.4,view.index==i and K.accent or K.muted,'right')
end
if view.marked and view.marked(mon) then c.text('*',x+w-6,y+1,5,6,4,K.accent) end
end
function P.drawer(c,d)
c.panel(79,23,161,126)
for i=1,6 do
local x,y=i==1 and 82 or 145,i==1 and 39 or 27+(i-2)*20
local cw=i==1 and 60 or 91;c.panel(x,y,cw,19,d.index==i)
local mon=d.mons[i]
if mon then
c.portrait(mon,x+2,y+1,17,17);c.line(d.label(mon),x+21,y+3,cw-24,12,4.4,d.index==i and K.accent or nil)
else c.text('EMPTY',x+5,y+5,cw-10,9,4,K.muted) end
end
c.panel(145,129,91,16,d.index==(d.cancel or 7));c.text('CANCEL',150,133,81,9,4.5)
end
function P.storage(c,view)
monPanel(c,view)
local left,right=view.left,view.right
if left then c.panel(80,7,84,14,left.selected);c.text(left.label,85,10,74,8,4.5) end
if right then c.panel(167,7,73,14,right.selected);c.text(right.label,172,10,63,8,4.5,right.selected and K.accent or nil) end
local box=view.box or {}
c.panel(80,24,160,16,box.selected)
c.text(box.arrows==false and box.title or '←  '..tostring(box.title or '')..'  →',85,28,150,9,5,K.ink,'center')
local cols=view.cols or 6;local total=view.capacity or 30
local rows=math.ceil(total/cols)
local stepX,stepY=162/cols,105/rows
for i=1,total do
cell(c,view,i,80+((i-1)%cols)*stepX,43+math.floor((i-1)/cols)*stepY,stepX-2,stepY-1)
end
if view.insert then
local i=view.insert
local x,y=80+((i-1)%cols)*stepX,43+math.floor((i-1)/cols)*stepY
V.UIStyle.setColor('accent',K.accent);love.graphics.rectangle('fill',c.rect(x-2,y,1.4,stepY-1))
end
if view.drawer then P.drawer(c,view.drawer) end
if view.popup then
local p=view.popup
P.popup(c,p.rows,p.index,p.x or 131,p.y or 47,p.w or 105)
end
if view.picker then
local p=view.picker;local count=p.count or 6
c.panel(111,38,128,108);c.text(p.title,117,42,116,10,5)
c.rows(p.rows,p.index,116,57,118,14,clamp(p.index-2,1,math.max(1,#p.rows-count+1)),count)
c.text(p.hint or '↑ / ↓ SELECT   A CONFIRM   B BACK',116,135+(count-6)*0,118,8,3.2,K.muted)
end
if view.message then P.message(c,view.message,15,112,220,36,5) end
if view.confirm then P.confirm(c,view.confirm,166,70,69) end
end

-- view: place, rows{label,value}, message, confirm
function P.save(c,view)
local rows=view.rows or {}
c.panel(5,5,122,#rows*15+24)
c.line(view.place,13,9,106,13,6)
for i,row in ipairs(rows) do
local y=24+(i-1)*15
c.line(row[1],13,y,56,14,5.6);c.line(row[2],61,y,58,14,5.6,nil,'right')
end
if view.confirm then
c.panel(166,66,56,40);P.menuRows(c,YES_NO,view.confirm,171,70,48,16)
end
if view.message then P.message(c,view.message,5,112,230,36,6) end
end

-- view: name, id, side ('front'|'back'), section, rows{label,value}, portrait(c,x,y,w,h),
-- badges={ {title, owned count text, cells={ {owned,label,draw(c,x,y,w,h)} } } }
function P.card(c,view)
c.panel(0,7,240,140)
c.line(view.name,8,14,157,16,9)
c.line(view.id,169,16,64,12,5,K.accent,'right')
c.text(view.section or 'TRAINER RECORD',8,35,150,10,5,K.muted)
local rows=view.rows or {};local w=view.portrait and 160 or 225
local groups=view.badges or {}
local named=view.badgeNames;local gh=#groups>1 and (named and 35 or 30) or (named and 39 or 32)
local bottom=146-#groups*gh
local rh=math.min(18,(bottom-49)/math.max(1,#rows))
for i,row in ipairs(rows) do
local y=47+(i-1)*rh
c.panel(7,y,w,rh-1)
c.line(row[1],13,y+1,w*.55,rh-3,5,K.muted);c.line(row[2],7+w*.45,y+1,w*.55-6,rh-3,5,nil,'right')
end
if view.portrait then
c.panel(172,32,60,bottom-35);view.portrait(c,174,34,56,bottom-39)
end
for g,group in ipairs(groups) do
local y=bottom+(g-1)*gh
c.text(group.title,8,y+1,150,8,4.5,K.muted)
if group.count then c.line(group.count,169,y+1,64,8,4.5,K.muted,'right') end
local n=math.max(8,#group.cells);local step=224/n
for i,badge in ipairs(group.cells) do
local x=8+(i-1)*step
c.panel(x,y+10,step-3,17,badge.owned)
if badge.draw and (badge.owned or badge.always) then badge.draw(c,x+(step-3)/2-7,y+11,14,15)
else c.text(tostring(i),x+2,y+14,step-7,9,5,badge.owned and K.accent or K.muted,'center') end
if named then c.line(badge.label or '',x-1,y+27,step-1,6,3.2,badge.owned and K.ink or K.dim,'center') end
end
end
end

-- view: rows{number,name,owned,seen}, index, first, counts, model, owner, menu{rows,index}
function P.dexRow(row)
return string.format('%s  %s%s',row.number,row.owned and '● ' or '',row.seen and row.name or '-----')
end
function P.dexList(c,view)
c.panel(0,7,98,141);c.text(view.counts or '',6,12,86,20,4.5,K.muted)
if view.model then c.model(view.model,3,34,92,104,view.owner)
else c.text('NO DATA',8,68,82,13,7,K.muted,'center') end
local rows=view.rows or {}
local first=view.first or clamp((view.index or 1)-4,1,math.max(1,#rows-8))
local shown={}
-- Only the visible window is worth formatting; a merged dex can hold 300 rows.
for i=first,math.min(#rows,first+8) do shown[i-first+1]=view.format and view.format(rows[i]) or P.dexRow(rows[i]) end
for i,label in ipairs(shown) do
local y=7+(i-1)*15;local at=first+i-1
c.panel(103,y,137,14,at==view.index);c.line(label,108,y+1,127,12,5,at==view.index and K.accent or K.ink)
end
if #rows>9 then
love.graphics.setColor(.20,.24,.22,1);love.graphics.rectangle('fill',c.rect(241,7,1,134))
V.UIStyle.setColor('accent',K.accent)
love.graphics.rectangle('fill',c.rect(241,7+134*(first-1)/#rows,1,math.max(3,134*9/#rows)))
end
if view.menu then P.popup(c,view.menu.rows,view.menu.index,124,40,112,16) end
if view.message then P.message(c,view.message,0,115,240,33,5) end
end
function P.tabs(c,selected,labels)
local step=240/#labels
for i,name in ipairs(labels) do
local x=(i-1)*step;c.panel(x,134,step-2,14,selected==i)
c.line(name,x+3,136,step-8,10,4,selected==i and K.accent or K.ink,'center')
end
end
-- view: title, category, facts{label,value}, types, model, owner, text, tabs, tab
function P.dexEntry(c,view)
c.panel(0,7,91,88);c.model(view.model,1,9,89,85,view.owner)
c.panel(96,7,144,88)
c.line(view.title,103,11,131,14,6.4)
c.line(view.category or 'UNKNOWN',103,26,131,11,5,K.accent)
for i,row in ipairs(view.facts or {}) do
local y=40+(i-1)*12
c.line(row[1],103,y,50,11,5,K.muted);c.line(row[2],140,y,93,11,5,nil,'right')
end
local types=view.types or {}
for i,name in ipairs(types) do c.chip(name,103+(i-1)*40,80,37,10) end
c.panel(0,99,240,view.tabs and 33 or 49)
c.text(flat(view.text),7,102,226,view.tabs and 27 or 43,5)
if view.tabs then P.tabs(c,view.tab,view.tabs) end
end
-- view: title, rows{name,method}, first, count, empty, tabs, tab
-- A scrolling table: view.columns {x,width,align,size}, rows of cells, a chip
-- where the cell is {type}.
local function table_(c,view,top,step)
local rows,count,first=view.rows or {},view.count,view.first or 1
for i=1,math.min(count,#rows-first+1) do
local row,y=rows[first+i-1],top+(i-1)*step
c.panel(6,y,226,step-1)
for n,col in ipairs(view.columns) do
local cell=row[n]
if type(cell)=='table' then if cell[1] then c.chip(cell[1],col[1],y+(step-1-7.4)/2,col[2],7.4) end
elseif cell and cell~='' then c.line(cell,col[1],y+(step-11.6)/2,col[2],10.6,col[4] or 5,col[5] and K[col[5]] or nil,col[3]) end
end
end
if #rows>count then
local h=count*step-1
love.graphics.setColor(.20,.24,.22,1);love.graphics.rectangle('fill',c.rect(234,top,1,h))
V.UIStyle.setColor('accent',K.accent)
love.graphics.rectangle('fill',c.rect(234,top+h*(first-1)/#rows,1,h*count/#rows))
end
end
local function dexTable(c,view,heading,columns,top,step)
view.columns=columns
c.panel(0,7,240,view.tabs and 124 or 141)
c.line(view.title,8,11,120,12,6)
local total=#(view.rows or {});local last=math.min(total,(view.first or 1)+view.count-1)
c.line(heading..(total>view.count and ('   %d-%d / %d'):format(view.first or 1,last,total) or ''),118,12,115,10,4.4,K.accent,'right')
if total==0 then c.text(view.empty or '',20,60,200,40,5.4,K.muted,'center') end
table_(c,view,top,step)
if view.tabs then P.tabs(c,view.tab,view.tabs) end
end
P.habitatRows,P.moveRows=7,7
local function figure(value,floor) value=tonumber(value);return value and value>floor and tostring(value) or '---' end
function P.moveCells(row) return {row.tag,row.name,{row.type},figure(row.power,1),figure(row.accuracy,0),tostring(row.pp or '---')} end
-- rows are {place,method,levels,chance}
function P.dexHabitat(c,view)
view.count=P.habitatRows
dexTable(c,view,'WHERE TO FIND IT',{{12,92,nil,5},{106,62,nil,4.4,'muted'},{170,36,'right',4.4},{208,20,'right',4.4,'accent'}},26,14.6)
end
-- rows are {tag,name,{type},power,accuracy,pp}
function P.dexMoves(c,view)
view.count=P.moveRows
local x={150,176,204}
dexTable(c,view,view.heading or 'MOVES',{{11,20,nil,4.4,'accent'},{33,78,nil,5},{114,30},{150,24,'right',4.6},{176,24,'right',4.6},{204,24,'right',4.6}},31.5,13.9)
for i,label in ipairs({'POWER','ACC.','PP'}) do if #(view.rows or {})>0 then c.line(label,x[i],23.5,24,7.5,3.6,K.muted,'right') end end
end
-- ---------------------------------------------------------------- event pages
-- The MOVE REMINDER layout: a detail card, the list beside it, the question
-- underneath. Every "pick one of these" event screen is this page.
-- view: card{title,mon,icon,facts,text}, rows, index, message, confirm, popup
function P.reminder(c,view)
local d=view.card or {}
c.panel(0,7,106,105)
local y=12
if d.title then c.line(d.title,6,y,94,12,5.5,K.accent);y=y+16 end
if d.mon then c.model(d.mon,3,y,100,d.facts and 60 or 108-y,view.owner);y=y+62
elseif d.icon then d.icon(c,34,y+4,1.4);y=y+46 end
for _,row in ipairs(d.facts or {}) do
if y>100 then break end
c.line(row[1],6,y,50,11,4.4,K.muted);c.line(row[2],52,y,48,11,4.8,nil,'right');y=y+12
end
if d.text and y<104 then c.text(flat(d.text),6,y+2,94,106-y,5,K.muted) end
local rows,count=view.rows or {},7
if #rows>0 then c.rows(rows,view.index,111,7,#rows>count and 126 or 129,15,c.window(view.index,#rows,count),count) end
P.message(c,view.message or view.prompt or '',0,116,240,32,5.5)
if view.popup then P.popup(c,view.popup.rows,view.popup.index,150,103-#view.popup.rows*15,90)
elseif view.confirm then P.confirm(c,view.confirm,173,63,67,16) end
end

-- EVOLUTION and EGG HATCH: the subject alone on one wide card.
-- view: art(c,x,y,w,h), flash, message
function P.progress(c,view)
c.panel(0,7,240,103)
if view.art then view.art(c,66,9,108,99) end
if (view.flash or 0)>0 then
love.graphics.setColor(1,1,1,view.flash);love.graphics.rectangle('fill',c.rect(0,7,240,103))
end
P.message(c,view.message or '',0,115,240,33,5.7)
if view.confirm then P.confirm(c,view.confirm,173,63,67,16) end
end

-- One value being set. view: value, message, confirm
function P.clock(c,view)
local G=love.graphics
c.panel(0,7,240,103)
if view.value then
c.text(view.value,10,39,220,38,20,nil,'center')
V.UIStyle.setColor('accent',K.accent)
for _,tip in ipairs({{27,20},{89,96}}) do
local x,base=c.rect(120,tip[1]);local _,point=c.rect(120,tip[2])
G.polygon('fill',x-5*c.k,base,x+5*c.k,base,x,point)
end
elseif view.text then c.text(view.text,14,30,212,56,9,K.accent,'center') end
P.message(c,view.message or '',0,115,240,33,5.7)
if view.confirm then P.confirm(c,view.confirm,173,63,67,16) end
end

-- An amount entered digit by digit. view: facts, label, digits, position
function P.amount(c,view)
c.panel(0,7,104,104)
for i,row in ipairs(view.facts or {}) do
c.text(row[1],7,13+(i-1)*34,90,10,4.5,K.muted);c.line(row[2],7,25+(i-1)*34,90,14,6.5,K.accent)
end
c.panel(110,7,130,104);c.text(view.label,117,15,116,12,6)
local digits=view.digits or {};local step=math.min(18,116/math.max(1,#digits))
local x=175-#digits*step/2
for i,digit in ipairs(digits) do
local on=i==view.position
if on then c.panel(x+(i-1)*step,42,step-1,26,true) end
c.text(digit,x+(i-1)*step,44,step-1,22,11,on and K.accent or nil,'center')
end
c.text('← / → DIGIT     ↑ / ↓ CHANGE',117,84,116,12,4.2,K.muted,'center')
P.message(c,view.message or '',0,117,240,31,5.5)
end

-- Two Pokémon side by side. view: cards{label,mon,name,level,facts,owner}
function P.compare(c,view)
for i,card in ipairs(view.cards) do
local x=(i-1)*122
c.panel(x,7,118,104);c.line(card.label,x+7,11,104,10,4.6,K.muted)
c.model(card.mon,x+3,22,58,66,card.owner)
c.line(card.name,x+62,30,52,12,5.5,K.accent);c.line(card.level,x+62,44,52,10,5)
for r,row in ipairs(card.facts or {}) do
c.line(row[1],x+62,58+(r-1)*12,22,10,4.2,K.muted);c.line(row[2],x+82,58+(r-1)*12,30,10,5,nil,'right')
end
end
P.message(c,view.message or '',0,116,240,32,5.5)
if view.confirm then P.confirm(c,view.confirm,173,72,67,16) end
end

-- The game's own picture in the console frame, like the region map.
-- view: picture(c,x,y,w,h), side{title,text}
function P.frame(c,view)
c.panel(0,7,240,141)
if not view.side then view.picture(c,45,11,150,133);return end
view.picture(c,5,12,150,131)
local s=view.side
c.text(s.title or '',160,16,75,40,5.6,K.accent)
c.text(flat(s.text),160,60,75,60,4.6,K.muted)
end

-- view: mon | portrait, title, rows, index, facts, message
function P.hof(c,view)
c.panel(0,7,99,141)
if view.portrait then view.portrait(c,5,12,89,131)
elseif view.mon then c.model(view.mon,1,10,97,130,view.owner) end
c.panel(104,7,136,17);c.text(view.title,111,10,124,11,6,K.accent)
if view.rows then c.rows(view.rows,view.index,104,26,136,15) end
local facts=view.facts or {}
if #facts>0 then
local y=view.rows and 148-#facts*12-7 or 26
c.panel(104,y,136,#facts*12+7)
for i,row in ipairs(facts) do
c.line(row[1],111,y+3+(i-1)*12,56,12,4.6,K.muted);c.line(row[2],165,y+3+(i-1)*12,68,12,5,nil,'right')
end
end
if view.message then P.message(c,view.message,104,104,136,44,5) end
end

-- A letter. view: lines, author
function P.letter(c,view)
c.panel(0,7,240,141)
local G=love.graphics;V.UIStyle.setColor('trim',.77,.69,.39,.55)
for i=1,4 do local x,y,w=c.rect(24,46+i*18,192);G.rectangle('fill',x,y,w,math.max(1,c.k*.3)) end
for i,line in ipairs(view.lines or {}) do c.line(line,28,47+(i-1)*18,184,16,8) end
if view.icon then view.icon(c,16,14,1) end
if view.author then c.line(view.author,120,122,96,14,6.5,K.accent,'right') end
end

-- Plain scrolling text. view: title, lines, offset, visible
function P.report(c,view)
c.panel(0,7,240,141)
if view.title then c.text(view.title,8,11,224,12,6,K.accent) end
for i=1,view.visible or 11 do
local line=view.lines[(view.offset or 0)+i]
if line then c.line(line,10,24+(i-1)*11,220,11,5) end
end
end

-- One full-width list. view: title, rows, index, message, popup{title,text}
function P.list(c,view)
local rows=view.rows or {}
local count=view.message and 7 or 8
c.rows(rows,view.index,4,9,#rows>count and 228 or 232,17,view.first or c.window(view.index,#rows,count),count)
if view.message then P.message(c,view.message,0,128,240,21,5) end
if view.popup then
c.panel(46,44,148,58);c.text(view.popup.title,54,50,132,14,6.5,K.accent)
c.text(view.popup.text,54,68,132,28,5)
end
end
return P
