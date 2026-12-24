local T=...
local U={version=1,presentationVersion=3,compatibilityVersion=1,itemApiVersion=1,abilityApiVersion=1,states={}}
local function service()
local provider=T.mod
if type(T.findCBE)=="function" then
provider=T.findCBE()
elseif provider and not (provider.exports and provider.exports.doubles) and type(provider.find)=="function" then

local ok,found=pcall(provider.find,"COLOSSEUM_BATTLE_ENVIRONMENTS")
if not ok or not found then ok,found=pcall(provider.find,provider,"COLOSSEUM_BATTLE_ENVIRONMENTS") end
provider=ok and found or nil
end
local api=provider and provider.exports and provider.exports.doubles
return type(api)=='table' and api.version==1 and type(api.snapshot)=='function'
and type(api.submit)=='function' and api or nil
end

local function clamp(n,a,b) return math.max(a,math.min(b,n)) end
local function typeLabel(value,fallback)
if T.typeLabel then return T.typeLabel(value,fallback) end
if type(value)=='table' then value=value.name or value.id or value.type end
if value==nil then return fallback or '—' end
local label=tostring(value):gsub('_+',' '):gsub('%-+',' ')
:gsub('(%l)(%u)','%1 %2'):upper():gsub('%s+',' ')
:gsub('^%s+',''):gsub('%s+$','')
local previous
repeat
previous=label
label=label:gsub('^TYPE%s+',''):gsub('%s+TYPE$','')
:gsub('%s+',' '):gsub('^%s+',''):gsub('%s+$','')
until label==previous
return label~='' and label or (fallback or '—')
end
local function rowFor(s,id)
for _,row in ipairs(s.slots or {}) do if row.id==id then return row end end
end

function U.hudRow(row)
local position=row.position or 1
return row.side=='enemy' and 3-position or position
end
local function firstReserve(s)
for _,m in ipairs(s.party or {}) do if m.enabled then return m.index end end
return (s.party and s.party[1] and s.party[1].index) or 0
end
local function state(s)
local u=U.states[s.battleId]
if not u then U.states={};u={page='commands',index=1};U.states[s.battleId]=u end
if u.ticket~=s.ticket then
u.ticket=s.ticket;u.page=s.phase=='replace' and 'party' or 'commands'
u.index=u.page=='party' and firstReserve(s) or 1
u.move=nil;u.item=nil;u.itemPartyIndex=nil;u.bagIndex=nil;u.bagOffset=0
u.error=nil;u.reserveOffset=0;u.lastPartyIndex=nil
end
return u
end
local function request(s,kind)
return {battleId=s.battleId,ticket=s.ticket,turn=s.turn,slot=s.commandSlot,battlerId=s.battlerId,kind=kind}
end
local function send(api,s,u,req)
local ok,why=api.submit(req)
if not ok then u.error=why end
return ok
end
local function targets(s,u)
local m=u.move;local t=m and s.targets and s.targets[m.index]
return t and t.ids or {},t and t.mode
end

function U.defaultTargetIndex(s,ids)
local best,bestScore=1,nil
for i,id in ipairs(ids or {}) do
local row=rowFor(s,id)
if row then
local score=(row.side=="enemy" and 0 or 100)+U.hudRow(row)
if not bestScore or score<bestScore then best,bestScore=i,score end
end
end
return best
end

function U.partyColumns(s)
local left={{id='player-left'},{id='player-right'}};local active={};local right={}
for i,entry in ipairs(left) do
local slot=rowFor(s,entry.id)
if slot and not slot.empty and slot.partyIndex then
entry.index=slot.partyIndex;active[slot.partyIndex]=true
end
end
for _,m in ipairs(s.party or {}) do if not active[m.index] then right[#right+1]={index=m.index} end end
return left,right
end
function U.partyCards(s,u)
local left,right=U.partyColumns(s)
local selectedRight
for i,r in ipairs(right) do if r.index==u.index then selectedRight=i end end
local offset=clamp(u.reserveOffset or 0,0,math.max(0,#right-4))
if selectedRight then
if selectedRight<=offset then offset=selectedRight-1 end
if selectedRight>offset+4 then offset=selectedRight-4 end
end
u.reserveOffset=offset
local cards={}
for i,r in ipairs(left) do
cards[#cards+1]={index=r.index,x=5,y=(i==1 and 13 or 49),w=74,h=28,
active=true,slot=r.id,placeholder=(r.id==s.commandSlot and s.phase=='replace') and 'REPLACEMENT' or 'EMPTY POSITION'}
end
for i=1,4 do
local entry=right[offset+i]
cards[#cards+1]={index=entry and entry.index,x=81,y=3+(i-1)*20,w=74,h=18,
active=false,placeholder='EMPTY'}
end
return cards,#right,offset
end
local function partyNavigate(s,u,p)
local left,right=U.partyColumns(s)
local lists={{},{}};local column,at
for _,entry in ipairs(left) do if entry.index then lists[1][#lists[1]+1]=entry.index end end
for _,entry in ipairs(right) do lists[2][#lists[2]+1]=entry.index end
for col,list in ipairs(lists) do for i,index in ipairs(list) do if index==u.index then column,at=col,i end end end
if u.index==0 then
if p.up or p.left or p.right then
local list=#lists[2]>0 and lists[2] or lists[1];u.index=list[#list] or 0
elseif p.down then u.index=firstReserve(s) end
return
end
if not column then u.index=firstReserve(s);return end
if p.left or p.right then
local other=p.left and 1 or 2;local dest=lists[other]
if other==column then return end
if #dest>0 then

local y=column==1 and (at==1 and .25 or .75) or ((at-.5)/math.max(1,#lists[2]))
local i=clamp(math.floor(y*#dest)+1,1,#dest);u.index=dest[i]
end
elseif p.up then
if at>1 then u.index=lists[column][at-1] else u.index=0 end
elseif p.down then
if at<#lists[column] then u.index=lists[column][at+1] else u.index=0 end
end
end

function U.targetNavigate(s,u,p)
local ids=targets(s,u);if #ids==0 then return end
u.index=clamp(u.index or 1,1,#ids)
local current=rowFor(s,ids[u.index]);if not current then return end
local cross=p.left or p.right;local vertical=p.up or p.down
if not cross and not vertical then return end
local best,bestScore
for i,id in ipairs(ids) do
local row=rowFor(s,id)
if row and i~=u.index then
local dy=U.hudRow(row)-U.hudRow(current)
local wantedSide=p.left and 'player' or 'enemy'
local allowed=cross and row.side~=current.side and row.side==wantedSide or (vertical and row.side==current.side)
if allowed then
local score=math.abs(dy)
if vertical and ((p.up and dy>=0) or (p.down and dy<=0)) then score=score+10 end
if not bestScore or score<bestScore then best,bestScore=i,score end
end
end
end
if best then u.index=best end
end
local function bagEnabled(s)
return s.itemApiVersion==1 and s.limitations and s.limitations.bag==true
and type(s.items)=='table'
end
local function itemFor(s,u)
for _,item in ipairs(s.items or {}) do if item.id==u.item then return item end end
end
local function partyFor(s,index)
for _,mon in ipairs(s.party or {}) do if mon.index==index then return mon end end
end
local function itemTargetAllowed(item,mon)
return item and mon and not mon.egg and not mon.isEgg
and (item.target~='active-player' or (mon.active and (mon.hp or 0)>0))
end
local function firstItemTarget(s,item)
local active=rowFor(s,s.commandSlot)
local mon=active and partyFor(s,active.partyIndex)
if itemTargetAllowed(item,mon) then return mon.index end
for _,m in ipairs(s.party or {}) do if itemTargetAllowed(item,m) then return m.index end end
return 0
end
local function submitItem(api,s,u,moveIndex)
local item=itemFor(s,u)
if not bagEnabled(s) or not item or (tonumber(item.available) or 0)<1 then
u.error='No unreserved copies of this item remain.';return false
end
local r=request(s,'item');r.item=item.id;r.partyIndex=u.itemPartyIndex;r.moveIndex=moveIndex
return send(api,s,u,r)
end
function U.bagWindow(s,u)
local count=#(s.items or {});local visible=6
local offset=clamp(u.bagOffset or 0,0,math.max(0,count-visible))
if u.index<=offset then offset=math.max(0,u.index-1) end
if u.index>offset+visible then offset=u.index-visible end
u.bagOffset=offset
return offset,math.min(visible,count-offset),count
end
function U.input(api,s,p,game)
local u=state(s)
if s.phase~='command' and s.phase~='replace' then return end
if u.page=='party' or u.page=='item-party' then partyNavigate(s,u,p)
elseif u.page=='bag' then
local n=#(s.items or {})
if n>0 then
local delta=p.up and -1 or p.down and 1 or p.left and -6 or p.right and 6 or 0
u.index=clamp((u.index or 1)+delta,1,n)
U.bagWindow(s,u)
end
elseif u.page=='targets' then U.targetNavigate(s,u,p)
else
local itemMon=u.page=='item-moves' and partyFor(s,u.itemPartyIndex)
local size=itemMon and #(itemMon.moves or {}) or u.page=='moves' and #(s.moves or {}) or 4
local col=(u.index-1)%2;local row=math.floor((u.index-1)/2)
if p.left or p.right then col=1-col end
if p.up then row=(row-1)%math.max(1,math.ceil(size/2)) end
if p.down then row=(row+1)%math.max(1,math.ceil(size/2)) end
u.index=math.max(1,math.min(size,row*2+col+1))
end
if p.up or p.down or p.left or p.right then u.error=nil end
if p.b then
u.error=nil
if u.page=='item-moves' then u.page='item-party';u.index=u.itemPartyIndex or 0
elseif u.page=='item-party' then u.page='bag';u.index=u.bagIndex or 1
elseif u.page=='bag' then u.page='commands';u.index=2;u.item=nil
elseif u.page=='targets' then u.page='moves';u.index=u.move.index>0 and u.move.index or 1
elseif u.page=='party' and s.phase=='replace' then u.error='Choose a replacement before continuing.'
elseif u.page~='commands' then u.index=u.page=='party' and 3 or 1;u.page='commands'
else send(api,s,u,request(s,'cancel')) end
return
end
if not p.a then return end
if u.page=='commands' then
if u.index==1 then u.page='moves';u.index=1
elseif u.index==2 then
if not bagEnabled(s) then u.error='The Bag cannot be used in this battle.'
else u.page='bag';u.index=1;u.bagOffset=0 end
elseif u.index==3 then
if s.switchLocked then u.error='This Pokemon cannot switch.'
else u.page='party';u.index=firstReserve(s);u.reserveOffset=0 end
else u.error='No running from a trainer battle.' end
elseif u.page=='bag' then
local item=s.items and s.items[u.index]
if not item then u.error='No usable battle items in the Bag.';return end
if (tonumber(item.available) or 0)<1 then u.error='Reserved for your other Pokemon.';return end
u.item=item.id;u.bagIndex=u.index;u.page='item-party'
u.index=firstItemTarget(s,item);u.reserveOffset=0
elseif u.page=='item-party' then
if u.index==0 then u.page='bag';u.index=u.bagIndex or 1;return end
local item=itemFor(s,u);local mon=partyFor(s,u.index)
if not itemTargetAllowed(item,mon) then
u.error=mon and (mon.egg or mon.isEgg) and 'An Egg cannot use this item.' or 'Choose an active Pokemon.';return
end
u.itemPartyIndex=mon.index
if item.moveRequired then
if #(mon.moves or {})==0 then u.error='No move can receive this item.';return end
u.page='item-moves';u.index=1
for i,m in ipairs(mon.moves) do if (m.pp or 0)<(m.maxPP or m.maxPp or 0) then u.index=i;break end end
else submitItem(api,s,u) end
elseif u.page=='item-moves' then
local mon=partyFor(s,u.itemPartyIndex);local move=mon and mon.moves and mon.moves[u.index]
if not move then u.error='Choose a move to restore.';return end
submitItem(api,s,u,move.index or u.index)
elseif u.page=='moves' then
local m=s.moves and s.moves[u.index]
if not (m and m.enabled) then u.error=(m and m.reason) or 'Move unavailable';return end
u.move=m
local ids,mode=targets(s,u)
if mode=='selected' or mode=='foe' or mode=='ally' then
if #ids==0 then u.error='No legal target is available.';return end
u.page='targets';u.index=U.defaultTargetIndex(s,ids)
else local r=request(s,'move');r.moveIndex=m.index;send(api,s,u,r) end
elseif u.page=='targets' then
local ids=targets(s,u)
if not ids[u.index] then u.error='Choose an available target.';return end
local r=request(s,'move');r.moveIndex=u.move.index;r.target=ids[u.index];send(api,s,u,r)
elseif u.page=='party' then
if u.index==0 then
if s.phase=='replace' then u.error='Choose a replacement before continuing.' else u.page='commands';u.index=3 end
return
end
local mon
for _,m in ipairs(s.party or {}) do if m.index==u.index then mon=m;break end end
if not mon then u.error='That position is empty.';return end
if not mon.enabled then
u.error=mon.active and 'That Pokemon is already in battle.' or mon.reserved and 'Reserved for your other Pokemon.'
or mon.egg and 'An Egg cannot battle.' or 'That Pokemon has fainted.';return
end
local r=request(s,'switch');r.partyIndex=mon.index;send(api,s,u,r)
end
end
function U.ready(game) return T.ready and T.ready(game)~=false end
local function clean(t)
return (tostring(t or ''):gsub('{[Pp][Rr][Oo][Mm][Pp][Tt]}',''):gsub('{[Dd][Oo][Nn][Ee]}','')
:gsub('[\1-\31]',' '):gsub(' +',' '))
end
local ivory={.94,.94,.85,1}
local metricFonts=setmetatable({}, {__mode='k'})
local metricStats={hits=0,misses=0,resets=0}
local function textMetrics(f,str)
local cache=metricFonts[f]
if not cache then cache={count=0,rows={}};metricFonts[f]=cache end
local row=cache.rows[str]
if row then metricStats.hits=metricStats.hits+1;return row[1],row[2],row[3] end
local width,height,top=f:getWidth(str),f:getHeight(),0
if T.inkMetrics then
local ink,offset=T.inkMetrics(f,str)
if ink and ink>0 then height=ink;top=offset or 0 end
end
if cache.count>=512 then cache.rows={};cache.count=0;metricStats.resets=metricStats.resets+1 end
cache.rows[str]={width,height,top};cache.count=cache.count+1;metricStats.misses=metricStats.misses+1
return width,height,top
end
local function label(g,value,x,y,w,h,size,color,align)
local str=clean(value);local f=T.font(math.max(11,size));local fw,fh,top=textMetrics(f,str)
local scale=math.min(1,math.max(0,w)/math.max(1,fw),math.max(0,h)/math.max(1,fh))
g.setFont(f);g.setColor(color or ivory)
if align=='right' then x=x+w-fw*scale elseif align=='center' then x=x+(w-fw*scale)/2 end
g.print(str,math.floor(x+.5),math.floor(y+(h-fh*scale)/2-top*scale+.5),0,scale,scale)
end

local function partyMetrics(value,size,sc)
local height=math.max(7,(tonumber(size) or 2)*sc*1.15)
local fontSize=height*2.6
local f=T.font(fontSize);local width,fh=textMetrics(f,clean(value))
local scale=math.min(1,height/math.max(1,fh))
return fontSize,height,width*scale
end
function U.partyTextWidth(value,size,sc)
local _,_,width=partyMetrics(value,size,sc);return width/math.max(.001,sc)
end
function U.partyText(value,x,y,size,color,align,width,ox,oy,sc)
local fontSize,height=partyMetrics(value,size,sc)
local g=love.graphics;g.push('all');g.origin()
label(g,value,ox+x*sc,oy+y*sc,(width or 160)*sc,height,fontSize,color,align)
g.pop()
end
local statusNames={POISON='PSN',POISONED='PSN',TOXIC='TOX',BURN='BRN',BURNED='BRN',PARALYZE='PAR',PARALYSIS='PAR',PARALYZED='PAR',SLEEP='SLP',ASLEEP='SLP',FREEZE='FRZ',FROZEN='FRZ',FAINTED='FNT'}
function U.status(row)
if not row.egg and not row.empty and (tonumber(row.hp) or 1)<=0 then return 'FNT' end
local value=row.status
if not value or value==0 or value=='' or value=='OK' then return nil end
value=tostring(value):upper();return statusNames[value] or value
end
function U.expRatio(game,row,generation)
if T.experience then
local ratio=T.experience(game,row.portrait or row.display or {},generation)
if type(ratio)=='number' and ratio==ratio then return clamp(ratio,0,1) end
end
return 0
end
function U.displayHP(row,event)
local hp=tonumber(row.hp) or 0
if event and event.kind=='move' then
for _,impact in ipairs(event.impacts or {}) do
if impact.battlerId==row.battlerId then event=impact;break end
end
end
if event and event.previousHP and not event.presentationConsumed and (event.kind=='damage' or event.kind=='heal') then
local t=clamp((event.elapsed or 0)/math.max(.05,(event.duration or .38)*.8),0,1)
hp=event.previousHP+(hp-event.previousHP)*t
end
return hp
end
-- A battler has a panel from the moment it lands until it has fainted, exactly
-- like a native double battle. Slots whose replacement is still queued stay empty.
function U.cardVisible(s,row)
if row.empty or row.unsent then return false end
if (tonumber(row.hp) or 0)>0 then return true end
local e=s.presentation
if not e then return false end
if e.slot==row.id and (e.kind=='damage' or e.kind=='faint') then return true end
for _,impact in ipairs(e.impacts or {}) do if impact.battlerId==row.battlerId then return true end end
return false
end
local function balls(party)
if not party or #party==0 then return nil end
local out={}
for i=1,6 do
local m=party[i]
out[i]=m and not m.egg and ((tonumber(m.hp) or 0)>0 and 1 or 0) or false
end
return out
end
local function moveRow(name,kind,pp,max,enabled)
return {name=clean(name),type=typeLabel(kind,''),pp=pp or 0,max=max or 0,enabled=enabled}
end
-- Emerald prints text a glyph at a time; the doubles queue already knows how
-- long each line has been up, so reveal from that instead of keeping a timer.
local function reveal(text,elapsed)
local n=math.floor((tonumber(elapsed) or 99)*70)+1;local out={}
for ch in text:gmatch('[%z\1-\127\194-\244][\128-\191]*') do
if n<=0 then break end
out[#out+1]=ch;n=n-1
end
return table.concat(out)
end
function U.view(game,s,u)
local choosing=s.phase=='command' or s.phase=='replace'
local ids=targets(s,u);local selected=choosing and u.page=='targets' and ids[u.index]
local view={double=true,cards={},party=s.partyBalls and {player=balls(s.partyBalls.player),enemy=balls(s.partyBalls.enemy)} or nil}
for _,row in ipairs(s.slots or {}) do
if U.cardVisible(s,row) then
local id,committed=row.id,row.committed;local event=not choosing and s.presentation or nil
if event and event.subject and event.slot==id then row=event.subject end
local hp=U.displayHP(row,event);local max=row.maxHP or 1
local names=row.types
if (not names or #names==0) and T.types then names=T.types(game,row) end
local types={}
for i=1,math.min(2,#(names or {})) do types[i]=typeLabel(names[i],'') end
view.cards[#view.cards+1]={side=row.side,row=U.hudRow(row)-1,name=clean(row.name),
gender=row.gender,level=row.level,hp=hp,max=max,ratio=hp/math.max(1,max),
exp=row.side=='player' and U.expRatio(game,row,s.nativeRules) or nil,
status=U.status{hp=hp,status=row.status,empty=row.empty},types=types,
mon=row.portrait or {species=row.species,level=row.level},
owner=choosing and u.page~='targets' and id==s.commandSlot,targeted=id==selected,committed=committed}
end
end
if not choosing then
local text=clean(s.presentation and s.presentation.text or (s.phase=='fault' and s.message) or '')
if s.phase=='fault' then view.notice='B: restore the encounter as a single battle' end
if text~='' then
view.mode='message'
view.message={text=reveal(text,s.presentation and s.presentation.elapsed),source=text}
end
return view
end
view.notice=u.error
if u.page=='commands' then
view.mode='menu'
view.menu={labels=T.hud().COMMANDS,index=u.index,enabled={true,bagEnabled(s),not s.switchLocked,false}}
elseif u.page=='moves' or u.page=='targets' then
view.mode=u.page=='targets' and 'target' or 'moves'
local rows={}
for i,m in ipairs(s.moves or {}) do rows[i]=moveRow(m.name,m.type,m.pp,m.maxPP or m.maxPp,m.enabled) end
view.moves={rows=rows,index=u.page=='targets' and u.move and u.move.index or u.index}
if selected then
local target=rowFor(s,selected)
view.moves.target=target and clean(target.name) or nil
view.moves.ally=target and target.side=='player'
end
elseif u.page=='item-moves' then
local mon=partyFor(s,u.itemPartyIndex);local item=itemFor(s,u);local rows={}
for i,m in ipairs(mon and mon.moves or {}) do
rows[i]=moveRow(m.name or m.id,'',m.pp,m.maxPP or m.maxPp,(m.pp or 0)<(m.maxPP or m.maxPp or math.huge))
end
view.mode='moves';view.moves={rows=rows,index=u.index,label='RESTORE'}
view.notice=u.error or clean(item and (item.name or item.id))..' / '..clean(mon and mon.name)
elseif u.page=='bag' then
local offset,_,total=U.bagWindow(s,u);local rows={}
for i,item in ipairs(s.items or {}) do
local n=tonumber(item.available) or 0
rows[i]={label=clean(item.name or item.id),detail=n>0 and 'x '..n or 'RESERVED',enabled=n>0}
end
view.mode='list'
view.list={rows=rows,index=u.index,first=offset,visible=6,empty='No usable battle items.',
footer='A  Choose     B  Commands'..(total>0 and '     '..u.index..' / '..total or '')}
end
return view
end
function U.partyState(s,u)
local cards,total,offset=U.partyCards(s,u)
local party={};local labels={}
for _,m in ipairs(s.party or {}) do

party[m.index]=m.display or {species=m.species,nickname=m.name,level=m.level,hp=m.hp,maxHp=m.maxHP,
stats={hp=m.maxHP},status=m.status,isEgg=m.egg,moves={}}
labels[m.index]=m.active and 'IN BATTLE' or m.reserved and 'RESERVED' or m.egg and 'EGG'
or (m.hp or 0)<=0 and 'FAINTED' or nil
end
if u.index>0 then u.lastPartyIndex=u.index end
local active=rowFor(s,s.commandSlot)
local item=u.page=='item-party' and itemFor(s,u)
local prompt=item and ('Use '..clean(item.name or item.id)..': choose a POKéMON.')
or ((s.phase=='replace' and 'Replace ' or 'Switch ')..(active and not active.empty and active.name or (s.commandSlot=='player-left' and 'ALLY LEFT' or 'ALLY RIGHT'))..': choose a POKéMON.')
return {party=party,index=u.index>0 and u.index or u.lastPartyIndex or 1,
__cbeDoublesParty=true,doublesCards=cards,doublesLabels=labels,doublesExit=u.index==0,
doublesRequired=s.phase=='replace',doublesReserveCount=total,doublesReserveOffset=offset,
doublesError=u.error,doublesCommandSlot=s.commandSlot,
prompt=u.error or prompt,
isOpaque=false}
end
function U.draw(game,battle)
local api=service()
local previous=U.activeBattleId and U.states[U.activeBattleId]
local options=api and api.snapshotOptionsVersion==1 and {view='render',page=previous and previous.page or 'commands'} or nil
local s=api and api.snapshot(battle,options)
if not s then return false end
U.activeBattleId=s.battleId
local u=state(s)
if T.displayCompat then s=T.displayCompat.enrich(game,battle,s,u.page) end
local g=love.graphics;local w,h=g.getDimensions()
local choosing=s.phase=='command' or s.phase=='replace'
g.push('all');g.origin();g.setShader();g.setScissor()
if choosing and (u.page=='party' or u.page=='item-party') and T.party then
g.setColor(0,.015,.02,.28);g.rectangle('fill',0,0,w,h)
T.party(game,U.partyState(s,u))
g.pop();return true
end
local ok,out=pcall(function() return T.hud().draw(T.context(game),w,h,U.view(game,s,u)) end)
g.pop()
if not ok then error(out,0) end
U.lastLayout=out
return true
end
return U
