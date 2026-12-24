-- The Pokégear, and the small cards that float over the field: an incoming call
-- and the partner a player is about to choose. The Pokégear follows Emerald's
-- PokéNav: pages on the left, what is selected on the right, tabs along the top
-- because the cartridge turns its cards with left and right.
local X=...
local K,Pages,view,flow=X.kit,X.pages,X.view,X.flowView
local M={version=1}
local G=love.graphics
local join=view.join
local DAYS={'SUNDAY','MONDAY','TUESDAY','WEDNESDAY','THURSDAY','FRIDAY','SATURDAY'}
local TABS={clock='CLOCK',map='MAP',phone='PHONE',radio='RADIO'}
local function try(fn,...)
if type(fn)~='function' then return nil end
local ok,a,b=pcall(fn,...)
if ok then return a,b end
end
local function facts(c,rows,x,y,w)
c.panel(x,y,w,#rows*22+8)
for i,row in ipairs(rows) do
c.line(row[1],x+7,y+5+(i-1)*22,w-14,8,4.2,K.muted)
c.line(row[2],x+7,y+13+(i-1)*22,w-14,11,5.5)
end
end

local card={}
function card.clock(gear)
local hour,minute,weekday=gear:clockParts()
hour,minute=tonumber(hour) or 0,tonumber(minute) or 0
local here=gear:playerLandmark()
local rows={{'TIME OF DAY',hour>=4 and hour<10 and 'MORNING' or hour>=10 and hour<18 and 'DAY' or 'NIGHT'},
{'REGION',tostring(gear:region()):upper()},{'YOU ARE AT',here and join(here.name) or '---'}}
return function(c)
c.panel(0,25,138,123)
c.text(DAYS[((tonumber(weekday) or 1)-1)%7+1],7,46,124,14,8,K.accent,'center')
c.text(X.clockLabel(hour,minute),7,62,124,40,19,nil,'center')
facts(c,rows,143,25,97)
end,'← / → CARD'
end
function card.map(gear)
local at,here=gear:mapLandmark(),gear:playerLandmark()
local picture=flow.native(gear,24)
return function(c)
c.panel(0,25,168,123);c.panel(173,25,67,123)
-- The mode arrow belongs to the cartridge's own card strip.
gear.drawModeArrow=function() end
local ok,err=pcall(picture,c,4,27,160,119)
gear.drawModeArrow=nil
if not ok then error(err,0) end
c.text(at and join(at.name) or '---',179,30,55,34,5.6,K.accent)
c.text(gear.fly and 'Fly to this town.' or at==here and 'You are here.'
or here and 'You are at '..join(here.name)..'.' or '',179,70,55,50,4.6,K.muted)
end,gear.fly and '↑ / ↓ DESTINATION   A FLY   B CANCEL' or '↑ / ↓ PLACE'
end
function card.phone(gear)
local list=gear:phoneList()
local index=(gear.phoneScroll or 0)+(gear.phoneCursor or 0)+1
local rows,used={},0
for i=1,#list do
local id=list[i] or 0
local name=gear:contactRow(id)
rows[i]={label=id~=0 and join(name):gsub(':$','') or '- - -',enabled=id~=0}
if id~=0 then used=used+1 end
end
local id=gear:phoneSelection()
local name,class=gear:contactRow(id)
local Phone=select(2,pcall(X.require,'src.core.gen2.Phone'))
local service=type(Phone)=='table' and try(Phone.mapHasService,gear:phoneContext())
local call=gear.call
local spoken=call and join(call.text or '') or id==0 and 'No number is stored here.' or join(gear:phoneText('AskWhoCall'))
local menu=(gear.PHONE_SUBMENUS or {})[gear.phoneSubmenu or '']
return function(c,v)
local first=c.window(index,#rows,8)
c.rows(rows,index,0,25,104,15.5,first,8)
c.panel(110,25,130,52)
c.text(id~=0 and join(name):gsub(':$','') or 'EMPTY',117,30,116,15,7,K.accent)
c.line(id~=0 and join(class or 'CONTACT') or used..' OF '..#rows..' NUMBERS STORED',117,45,116,11,4.8,K.muted)
c.line(call and 'CALLING' or service and 'IN SERVICE' or 'NO SERVICE',117,59,116,11,4.6,
call and K.accent or service and K.good or K.bad)
-- A connected call talks through text boxes the engine opens above the card.
Pages.message(c,v.message or spoken,110,82,130,66,5.2)
if v.confirm then Pages.confirm(c,v.confirm,180,110,60,15) end
if menu then Pages.popup(c,menu.entries,(gear.phoneSubmenuCursor or 0)+1,168,82+66-#menu.entries*15-7,72) end
end,call and 'A / B HANG UP' or menu and '↑ / ↓ SELECT   A CONFIRM   B BACK' or '↑ / ↓ CONTACT   A CALL   ← / → CARD   B CLOSE'
end
function card.radio(gear)
try(gear.ensureTuned,gear)
local tuned=gear:currentStation() or {}
local rows,index={},nil
for i,row in ipairs(gear:stations()) do
rows[i]={label=row.station and row.name and join(row.name) or '- - -',detail=row.frequency,enabled=row.station~=nil}
if row.knob==tuned.knob then index=i end
end
local radio=gear.radio
local live=tuned.station and radio
local name=live and (radio.stationName or tuned.name)
return function(c)
local count=math.min(#rows,6)
c.rows(rows,index,0,25,104,15.5,c.window(index or 1,#rows,count),count)
c.panel(0,121,104,27)
local x,y,w=c.rect(7,137,90,1)
G.setColor(K.muted);G.setLineWidth(math.max(1,.4*c.k));G.line(x,y,x+w,y)
for _,row in ipairs(gear:stations()) do
local at=x+w*row.knob/80;G.line(at,y-3*c.k,at,y)
end
local at=x+w*(tonumber(tuned.knob) or 0)/80
G.setColor(K.accent);G.polygon('fill',at,y+1*c.k,at-2.4*c.k,y+5*c.k,at+2.4*c.k,y+5*c.k)
c.line(tostring(tuned.frequency or ''),7,123,90,9,5,K.accent,'center')
c.panel(110,25,130,41)
c.text(name and join(name) or 'NO SIGNAL',117,30,116,17,7,K.accent)
c.line(live and 'ON AIR' or 'Turn the dial to find a station.',117,50,116,11,4.6,live and K.good or K.muted)
Pages.message(c,live and join({radio.top or '',radio.bottom or ''}) or '',110,71,130,77,5.6)
end,'↑ / ↓ TUNE'
end

local function gearPage(c,v)
if v.tabs then
local w=(240-(#v.tabs-1)*3)/#v.tabs
for i,label in ipairs(v.tabs) do
local x=(i-1)*(w+3)
c.panel(x,7,w,14,i==v.tab)
c.line(label,x,7,w,14,5,i==v.tab and (v.browsing and K.accent or K.ink) or K.muted,'center')
end
end
v.body(c,v)
if v.message and not v.speaks then Pages.message(c,v.message,0,115,240,33,5.7) end
end
flow.builders['pokegear']=function(_,gear)
local current=gear:card() or {}
local body,help=(card[current.id] or card.clock)(gear)
local alone=gear.fly or gear.townMap
local data={body=body,footer=help,speaks=current.id=='phone'}
if alone then
if gear.townMap then data.footer=help..'   B CLOSE' end
return gear.fly and 'FLY / '..tostring(gear.flyRegion or gear:region()):upper()
or 'REGION MAP / '..tostring(gear:region()):upper(),gearPage,data
end
data.tabs={};data.tab=gear.cardIndex or 1
for i,entry in ipairs(gear.cards or {}) do data.tabs[i]=TABS[entry.id] or tostring(entry.id):upper() end
data.browsing=gear.mode~='card'
if data.browsing then data.footer='← / → CARD   A OPEN   B CLOSE'
elseif current.id~='phone' then data.footer=(current.id=='clock' and help or help..'   ← / → CARD')..'   B BACK' end
return 'POKéGEAR',gearPage,data
end

-- ---------------------------------------------------------------- field cards
local function float(game,draw)
G.push('all');G.origin();G.setScissor()
local ok,err=pcall(draw,view.canvas(game));G.pop()
if not ok then error(err,0) end
return true
end
function M.caller(game,box)
return float(game,function(c)
c.panel(0,-13,112,33)
-- A handset, tilted the way the cartridge draws its phone icon.
local x,y=c.rect(14,3)
G.push();G.translate(x,y);G.scale(c.k,c.k);G.rotate(-.7)
G.setColor(K.good);G.rectangle('fill',-7,-3.2,14,2.6,1.2,1.2)
G.rectangle('fill',-7,-3.2,4,6,1.2,1.2);G.rectangle('fill',3,-3.2,4,6,1.2,1.2);G.pop()
c.line('INCOMING CALL',26,-10,80,8,4.2,K.good)
c.line(join(box.name or 'UNKNOWN'):gsub(':$',''),26,-2,80,11,6.4,K.accent)
c.line(box.className and box.className~='' and join(box.className) or 'POKéGEAR',26,9,80,8,4.2,K.muted)
end)
end
-- Same words as the battle status strip, while walking the zone.
function M.safari(game,balls,steps)
return float(game,function(c)
c.panel(0,-13,92,25)
c.line('SAFARI ZONE',5,-11,82,9,5,K.accent)
c.line('SAFARI BALLS  '..balls,5,-1,48,9,4.5,K.ink)
c.line('STEPS  '..steps,46,-1,41,9,4.5,K.muted,'right')
end)
end
-- The dialogue and its YES/NO stay in their usual place underneath.
function M.starter(game,mon,name,types)
return float(game,function(c)
c.panel(66,-9,108,113)
c.model(mon,69,-6,102,80,'event')
c.text(name,72,76,96,13,8,K.accent,'center')
local width=#types*39-2
for i,label in ipairs(types) do c.chip(label,120-width/2+(i-1)*39,91,37,9) end
end)
end
return M
