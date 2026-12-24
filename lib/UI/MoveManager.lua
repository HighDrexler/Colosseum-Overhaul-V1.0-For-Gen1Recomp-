-- The move manager and relearner, one screen for every generation.
--
-- The owner hands over a host that knows its own save format; everything here
-- works on plain rows {id,name,type,pp,maxPp,power,accuracy,text,badge}.
-- host: mon, owner, name, level, types, moves(), pool(), learn(slot,row),
-- forget(slot), swap(a,b). The last three return ok and an optional reason.
local V=...
local K,Pages=V.ServiceKit,V.ServicePages
local M={version=1,visible=8}
local ink,muted,accent=K.ink,K.muted,K.accent
function M.new(host)
local s={host=host,phase='moves',slot=1,index=1,moves=host.moves()}
s.pool=host.pool()
return s
end
local function refresh(s)
s.moves=s.host.moves();s.pool=s.host.pool()
s.slot=math.max(1,math.min(s.slot,math.min(4,#s.moves+1)))
end
-- Slot 4 is reachable only when it is filled or the next free one.
local function slots(s) return math.min(4,#s.moves+1) end
function M.rows(s)
local rows={}
for i,row in ipairs(s.pool) do rows[i]=row end
if s.moves[s.slot] and #s.moves>1 then rows[#rows+1]={forget=true,name='FORGET THIS MOVE'} end
return rows
end
local function step(at,count,by) return (at-1+by)%math.max(1,count)+1 end
-- Returns true when the screen should close.
function M.update(s,input)
local function hit(key) return input:wasPressed(key) end
if s.phase=='moves' then
if hit('b') or hit('start') then
if s.held then s.held=nil;return false end
return true
end
local count=s.held and #s.moves or slots(s)
if hit('up') then s.slot=step(s.slot,count,-1);s.message=nil
elseif hit('down') then s.slot=step(s.slot,count,1);s.message=nil
elseif hit('select') and s.host.swap and #s.moves>1 and s.moves[s.slot] then
if not s.held then s.held=s.slot;s.message=nil
else
if s.held~=s.slot then s.host.swap(s.held,s.slot);refresh(s) end
s.held=nil
end
elseif hit('a') then
if s.held then
if s.held~=s.slot then s.host.swap(s.held,s.slot);refresh(s) end
s.held=nil;return false
end
if #M.rows(s)==0 then s.message='There is nothing to remember yet.';s.bad=true;return false end
s.phase,s.index,s.message='pool',1,nil
end
return false
end
local rows=M.rows(s)
if hit('b') or hit('start') then s.phase,s.message='moves',nil;return false end
if hit('up') then s.index=step(s.index,#rows,-1);s.message=nil
elseif hit('down') then s.index=step(s.index,#rows,1);s.message=nil
elseif hit('left') then s.index=math.max(1,s.index-M.visible);s.message=nil
elseif hit('right') then s.index=math.min(#rows,s.index+M.visible);s.message=nil
elseif hit('a') then
local row,old=rows[s.index],s.moves[s.slot]
if not row then return false end
local ok,why
if row.forget then ok,why=s.host.forget(s.slot) else ok,why=s.host.learn(s.slot,row) end
if ok==false then s.message,s.bad=why or 'That move cannot be changed.',true;return false end
refresh(s);s.phase='moves';s.bad=false
s.message=row.forget and (s.host.name..' forgot '..old.name..'.')
or old and (s.host.name..' forgot '..old.name..' and remembered '..row.name..'!')
or (s.host.name..' remembered '..row.name..'!')
end
return false
end
local function number(value,floor) value=tonumber(value);return value and value>floor and tostring(value) or '---' end
local function facts(c,row,x,y)
c.chip(row.type or '???',x,y+1,30,8)
c.line('POWER',x+38,y,24,10,4.2,muted);c.line(number(row.power,1),x+61,y,16,10,4.8)
c.line('ACC.',x+82,y,18,10,4.2,muted);c.line(number(row.accuracy,0),x+98,y,16,10,4.8)
c.line('PP',x+119,y,10,10,4.2,muted);c.line(row.pp and (row.pp..' / '..row.maxPp) or tostring(row.maxPp or '---'),x+128,y,28,10,4.8)
end
function M.page(c,s)
local host,choosing=s.host,s.phase=='pool'
c.panel(0,7,104,97);c.line('CURRENT MOVES',7,10,90,9,4.6,accent)
for i=1,4 do
local row,y=s.moves[i],20+(i-1)*20.6
if row or i==slots(s) then
c.panel(4,y,96,19.6,i==s.slot or i==s.held)
c.line(row and row.name or 'EMPTY SLOT',11,y+1.6,84,9,5.4,not row and muted or i==s.held and K.good or i==s.slot and accent or ink)
if row then
c.chip(row.type or '???',11,y+11,26,6.4);c.line('PP '..tostring(row.pp)..' / '..tostring(row.maxPp),58,y+10,37,8,4.2,muted,'right')
else c.line('LEARN A MOVE HERE',11,y+10,84,8,4,muted) end
end
end
local rows=M.rows(s)
local shown
c.panel(108,7,132,97)
if choosing then
local first=c.window(s.index,#rows,M.visible)
for i=first,math.min(#rows,first+M.visible-1) do
local row,y,on=rows[i],8+(i-first)*11.9,i==s.index
if on then c.panel(109,y,#rows>M.visible and 128 or 130,11.4,true) end
if row.forget then c.line(row.name,114,y+.8,118,10,4.9,on and accent or K.bad)
else
c.line(row.badge or '',114,y+.8,19,10,4,muted)
c.line(row.name,134,y+.8,66,10,5,on and accent or ink);c.chip(row.type or '???',203,y+2.4,28,6.8)
end
end
if #rows>M.visible then
local h=M.visible*11.9-1
love.graphics.setColor(.20,.24,.22,1);love.graphics.rectangle('fill',c.rect(237.4,8,1.2,h))
V.UIStyle.setColor('accent',accent)
love.graphics.rectangle('fill',c.rect(237.4,8+h*(first-1)/#rows,1.2,h*M.visible/#rows))
end
shown=rows[s.index]
else
c.model(host.mon,110,9,84,93,host.owner)
c.line(host.name,186,12,49,11,5.6,accent,'right');c.line('Lv. '..tostring(host.level or '?'),186,24,49,9,4.8,nil,'right')
for i,name in ipairs(host.types or {}) do c.chip(name,205,36+(i-1)*10,30,8) end
c.line(tostring(#s.pool),186,74,49,12,8,ink,'right');c.line(#s.pool==1 and 'MOVE TO' or 'MOVES TO',186,85,49,7,3.8,muted,'right')
c.line('REMEMBER',186,92,49,7,3.8,muted,'right')
shown=s.moves[s.slot]
end
c.panel(0,107,240,41)
if s.message then c.text(s.message,9,111,222,33,6,s.bad and K.bad or K.good)
elseif shown and shown.forget then
local old=s.moves[s.slot]
c.line('FORGET '..old.name,9,111,222,11,5.6,K.bad)
c.text('It stays in the list, so it can be remembered again at any time.',9,123,222,20,4.8,muted)
elseif shown then
c.line(shown.name,9,110,64,11,5.6,accent);facts(c,shown,76,110.5)
local old=choosing and s.moves[s.slot]
if old then c.line('REPLACES  '..old.name,9,138,222,8,4,muted) end
c.text(shown.text or '',9,122,222,old and 16 or 23,4.8,ink)
elseif not s.moves[s.slot] then c.text('This slot is free. Press A to pick a move for it.',9,111,222,33,5.2,muted) end
end
function M.footer(s)
if s.phase=='pool' then return '↑ / ↓ MOVE   ← / → PAGE   A CONFIRM   B BACK' end
if s.held then return '↑ / ↓ NEW POSITION   A PLACE   B CANCEL' end
return '↑ / ↓ MOVE   A CHANGE'..(s.host.swap and #s.moves>1 and '   SELECT REORDER' or '')..'   B BACK'
end
M.title='MOVE MANAGER'
-- The state with the frame's own two lines added, ready for Pages.show.
function M.view(s)
s.footer=M.footer(s);s.detail=s.host.name..'   Lv. '..tostring(s.host.level or '?')
return s
end
function M.draw(c,s) Pages.show(c,M.title,M.page,M.view(s)) end
return M
