-- Gen 1 and Gen 2 event screens, drawn with the pages Emerald uses.
--
-- A flow is one engine state with a `__colosseumFlowKind`. Its builder answers
-- with a page (title, page, view) or with a painter for the ones Emerald floats
-- over the field: a dialogue box and a short choice, nothing else. A text box
-- the engine opened above a page is shown in the page's own message panel.
local X=...
local Pages,Kit,view=X.pages,X.kit,X.view
local M={version=1}
local G=love.graphics
local clean,join=view.clean,view.join
local B={}
local function clamp(n,a,b) return math.max(a,math.min(b,n)) end
local function call(flow,method,...)
if type(flow[method])~='function' then return nil end
local ok,value=pcall(flow[method],flow,...)
if ok then return value end
return nil
end
local function engine(name)
local ok,module=pcall(X.require,name)
return ok and type(module)=='table' and module or nil
end
local function yen(value) return ('¥%d'):format(math.max(0,math.floor(tonumber(value) or 0))) end
local function rom(game,key)
local RomText=X.gen2 and select(2,pcall(X.require,'src.core.RomText'))
if not RomText then return nil end
local ok,value=pcall(RomText,game and game.data,key)
return ok and value and value~='' and join(value) or nil
end

-- ---------------------------------------------------------------- messages
-- What the screen is saying, and the YES/NO it is waiting on.
local function said(flow)
local message=view.record(flow,flow.message)
if message then return message end
local confirm=flow.confirm
if type(confirm)=='table' and confirm.pages then
local text=view.record(flow,confirm)
local ready=(confirm.page or 1)>=#confirm.pages and not (text and text.shown)
return text,ready and clamp(tonumber(confirm.choice) or 1,1,2) or nil
end
return nil
end
local function speak(value)
if not value then X.dropDialogue();return end
if type(value)=='string' then value={text=value} end
X.dialogue({value.shown or value.text},{value.text},value.waiting and true or false)
end
-- opts: rows, index, cols, message, choice
local function float(opts)
return function()
speak(opts.message)
if opts.choice then X.choices({'YES','NO'},opts.choice)
elseif opts.rows and #opts.rows>0 then X.choices(opts.rows,opts.index or 1,{cols=opts.cols}) end
return true
end
end
local function labels(game,entries)
local out={}
for i,entry in ipairs(entries or {}) do
local label=type(entry)=='table' and (entry.rom and rom(game,entry.rom) or entry.label or entry.name or entry.text or entry.id) or entry
if type(label)=='function' then local ok,value=pcall(label,entry);label=ok and value or '' end
out[i]=clean(label)
end
return out
end

-- ---------------------------------------------------------------- native art
-- The game's own 160x144 screen, coloured the way the engine would, for the few
-- places where that picture is the content.
local screen
local function classOf(flow) local class=getmetatable(flow);return class and class.__index or {} end
local function nativeScreen(flow)
local draw=classOf(flow).__colosseumOriginalDraw
if not draw then return nil end
if not screen then screen=G.newCanvas(160,144,{dpiscale=1});screen:setFilter('nearest','nearest') end
G.push('all');G.setCanvas({screen,stencil=true});G.origin();G.setScissor();G.setShader()
G.setBlendMode('alpha');G.clear(1,1,1,1);G.setColor(1,1,1,1)
local ok,err=pcall(draw,flow);G.pop()
if not ok then error(err,0) end
return screen
end
-- `top` drops that many rows, for screens whose first line is already the title.
local function native(flow,top)
top=top or 0
return function(c,x,y,w,h)
local image=nativeScreen(flow);if not image then return end
local px,py,pw,ph=c.rect(x,y,w,h);local k=math.min(pw/160,ph/(144-top))
px,py=math.floor(px+(pw-160*k)/2),math.floor(py+(ph-(144-top)*k)/2)
local clip={px,py,160*k,(144-top)*k};py=py-top*k
-- Game Boy screens are drawn in greys and coloured by zone afterwards.
local FX=not X.gen2 and engine('src.render.PaletteFX')
local palettes=FX and classOf(flow).__colosseumOriginalPalettes
local zones=palettes and FX.ensureZones(palettes(flow,flow.game))
local shader=zones and zones[1] and FX.shader()
G.setColor(1,1,1,1)
G.push('all');G.setScissor(unpack(clip))
if not shader then G.draw(image,px,py,0,k,k);G.pop();return end
for _,zone in ipairs(zones) do
if zone.colors then G.setShader(shader);FX.sendColors(shader,zone.colors) else G.setShader() end
G.setScissor(unpack(clip));G.intersectScissor(px+zone.x*k,py+zone.y*k,zone.w*k,zone.h*k)
G.draw(image,px,py,0,k,k)
end
G.pop()
end
end
-- A picture lifted off its white card, so it can sit on a console panel.
local lifted={}
local function lift(path)
local image=lifted[path]
if image~=nil then return image or nil end
lifted[path]=false
local Assets=engine('src.render.Assets')
local ok,data=pcall(love.image.newImageData,Assets and Assets.resolve and Assets.resolve(path) or path)
if not ok then return nil end
local w,h=data:getDimensions();local queue={}
for x=0,w-1 do queue[#queue+1]={x,0};queue[#queue+1]={x,h-1} end
for y=0,h-1 do queue[#queue+1]={0,y};queue[#queue+1]={w-1,y} end
while #queue>0 do
local at=table.remove(queue);local x,y=at[1],at[2]
if x>=0 and y>=0 and x<w and y<h then
local r,g,b,a=data:getPixel(x,y)
if a>0 and r>.83 and g>.83 and b>.83 then
data:setPixel(x,y,r,g,b,0)
queue[#queue+1]={x+1,y};queue[#queue+1]={x-1,y};queue[#queue+1]={x,y+1};queue[#queue+1]={x,y-1}
end
end
end
image=G.newImage(data);image:setFilter('nearest','nearest')
lifted[path]=image
return image
end
local function eggArt(flow,c,x,y,w,h)
local image=lift(flow.eggPath);if not image then return end
local px,py,pw,ph=c.rect(x,y,w,h);local k=math.min(pw/72,ph/72)
G.push('all');G.translate(px+(pw-72*k)/2,py+(ph-72*k)/2);G.scale(k,k)
-- The cart keeps the egg at 64,48; the window shows 48..120 by 32..104.
G.translate(-48-(flow.shakeX or 0),-32)
local colors,Palette=call(flow,'picColors'),engine('src.render.GbcPalette')
local function body() G.setColor(1,1,1,1);G.draw(image,64,48) end
if colors and Palette and Palette.available() then Palette.with(colors,body) else body() end
call(flow,'drawSprites');G.pop()
end

-- ---------------------------------------------------------------- floating
local function overParty(game,flow,rows)
local party=X.partyBelow(game,flow)
local message,choice=said(flow)
local paint=float({message=message,choice=choice,rows=not message and rows or nil,index=flow.index})
return nil,function()
if party then X.drawParty(party) end
return paint()
end
end
B['held-item']=function(game,flow)
return overParty(game,flow,{rom(game,'GiveTakeItemMenuData.Items#1') or 'GIVE',rom(game,'GiveTakeItemMenuData.Items#2') or 'TAKE'})
end
B['mail']=function(game,flow)
return overParty(game,flow,{rom(game,'MonMailAction.MenuData#1') or 'READ',
rom(game,'MonMailAction.MenuData#2') or 'TAKE',rom(game,'MonMailAction.MenuData#3') or 'QUIT'})
end
B['daycare']=function(_,flow)
local message,choice=said(flow)
return nil,float({message=message,choice=choice})
end
B['trade']=B['daycare']
B['map-radio']=function(_,flow)
local radio=flow.radio or {}
local name=clean(call(flow,'name') or '')
local text=join({radio.top or '',radio.bottom or ''})
return nil,float({message={text=text~='' and text or '“'..name..'”',shown=nil}})
end
B['elevator']=function(game,flow)
local rows={}
local Elevator=engine('src.ui.gen2.ElevatorMenu')
for i,row in ipairs(flow.floors or {}) do
local ok,name=pcall(Elevator.floorName,flow.floorNames,row.floorId)
rows[i]=ok and clean(name) or '?'
end
local origin=flow.origin and rows[flow.origin]
return nil,float({rows=rows,index=flow.index,
message=origin and {text=(rom(game,'Elevator_CurrentFloorText') or 'Now on:')..'  '..origin} or nil})
end
-- The script's own text box stays open under its menu.
local function below(game,flow)
local states=game.stack.states
for i=#states,2,-1 do
if states[i]==flow then
local message=X.isText(states[i-1]) and view.boxMessage(states[i-1])
if message then message.shown,message.waiting=nil,nil end
return message or nil
end
end
return nil
end
local function balance(flow)
local player=flow.save and flow.save.player or {}
local Case=engine('src.core.gen2.CoinCase')
local coins={'COINS',Case and tostring(Case.coins(flow.save)) or '0'}
local money={'MONEY','¥'..tostring(player.money or 0)}
if flow.balance=='coins' then return {coins} elseif flow.balance=='moneycoins' then return {money,coins} end
return {money}
end
B['script-menu']=function(game,flow)
local rows=labels(game,flow.items)
local cols=math.max(1,tonumber(flow.cols) or 1)
local paint=float({rows=rows,cols=cols,index=((flow.row or 1)-1)*cols+(flow.col or 1),message=below(game,flow)})
return nil,function()
local purse=flow.balance and balance(flow)
paint()
if purse then
local c=view.canvas()
c.panel(158,-13,82,#purse*13+6)
for i,row in ipairs(purse) do
c.line(row[1],164,-10+(i-1)*13,30,12,4.6,Kit.muted);c.line(row[2],186,-10+(i-1)*13,48,12,5.5,Kit.accent,'right')
end
end
return true
end
end
-- Battle Tower: UP raises the level, so the list runs from the top down.
B['battle-tower']=function(_,flow)
local count=call(flow,'rowCount') or 1
local message=join(flow.message or '')
if flow.phase=='quit' then return nil,float({message=message,choice=flow.yes and 1 or 2}) end
local rows={}
for i=count,1,-1 do rows[#rows+1]=clean(call(flow,'rowLabel',i) or '') end
return nil,float({message=message,rows=flow.phase=='pick' and rows or nil,index=count-(flow.cursor or 1)+1})
end
B['password']=function(_,flow)
if flow.mode~='prize' then return nil,float({rows=labels(nil,flow.words),index=flow.index}) end
local rows={}
for i,prize in ipairs(flow.prizes or {}) do
rows[i]={label=clean(prize.name),detail=prize.cost and tostring(prize.cost)..' PTS' or nil,enabled=(prize.cost or 0)<=(flow.balance or 0)}
end
return 'BLUE CARD',Pages.list,{rows=rows,index=flow.index,detail='POINTS  '..tostring(flow.balance or 0),footer='A CHOOSE   B BACK'}
end
B['move-tutor']=function(_,flow)
return nil,function() return X.drawParty(flow.list) end
end
B['gender']=function(game,flow)
return nil,function()
local Class,Fade=engine('src.ui.gen2.GenderSelect'),engine('src.ui.gen2.IntroFade')
local ground=Class and Class.GROUND or {74,247,255}
local r,g,b=ground[1]/255,ground[2]/255,ground[3]/255
if Fade then local ok,fr,fg,fb=pcall(Fade.surround,flow,Class.PALETTE,r,g,b,2);if ok and fr then r,g,b=fr,fg,fb end end
G.push('all');G.origin();G.setColor(r,g,b,1);G.rectangle('fill',0,0,G.getDimensions());G.pop()
if flow.fade then X.dropDialogue();return true end
local rows={}
for i,option in ipairs(Class and Class.OPTIONS or {}) do rows[i]=rom(game,option.label) or option.gender:upper() end
local open=call(flow,'menuOpen')
return float({message=view.typed(flow,flow.text,true) or join(flow.text),rows=open and rows or nil,index=flow.cursor})()
end
end
-- The list of ready-made names the new-game speech offers.
B['name-pick']=function(_,flow)
return nil,function()
if flow.slide=='in' then return true end
if flow.title then speak(join(flow.title)) else X.dropDialogue() end
X.choices(labels(nil,flow.items),flow.cursor or 1)
return true
end
end

-- ---------------------------------------------------------------- naming
local CELLS={['ED']='End',['<PK>']='PK',['<MN>']='MN',['<PO>']='PO',['<KE>']='KE',['<DOT>']='.'}
local function cells(rows,gen2,flow)
local out={}
for r,row in ipairs(rows) do
local line={}
for i,cell in ipairs(row) do
local value=tostring(cell)
if gen2 then value=tostring(call(flow,'characterAt',i-1,r-1) or value) end
line[i]=CELLS[value] or value
end
out[r]=line
end
return out
end
local function keyboard(flow,mail)
if flow.phase=='choose' and type(flow.presets)=='table' and #flow.presets>0 then
local rows={'NEW NAME'}
for _,name in ipairs(flow.presets) do rows[#rows+1]=clean(name) end
return nil,float({message=clean(flow.title or 'YOUR NAME?'),rows=rows,index=flow.choiceIndex})
end
local gen2=type(flow.glyphs)~='table'
local st={title=clean(flow.title or flow.prompt or (mail and 'Write your message.') or 'Name'),actionRow=true,
maxLen=tonumber(flow.maxLen or flow.maxLength) or mail and 32 or 7,page=flow.lower and 2 or 1,
footer='D-pad  Move     A  Select     B  Delete     SELECT  Page     START  Finish'}
if flow.monName and tostring(flow.monName)~='' and not st.title:upper():find(tostring(flow.monName):upper(),1,true) then
st.title=clean(flow.monName)..'   '..st.title
end
local rows={}
if gen2 then
rows=cells(call(flow,'rows') or {},true,flow)
st.name=flow.text or ''
local row,col=tonumber(flow.row) or 0,tonumber(flow.col) or 0
if row>=#rows then st.btn=col<3 and 1 or col<6 and 2 or 3 else st.row,st.col=row+1,col+1 end
st.hints={flow.lower and 'Uppercase' or 'Lowercase','B button','START'}
else
local grid=call(flow,'grid') or {}
for r,row in ipairs(grid) do
if #row==1 then if flow.row==r then st.btn=1 end else rows[#rows+1]=row end
end
rows=cells(rows)
st.chars={}
for i,cell in ipairs(flow.glyphs) do st.chars[i]=CELLS[cell] or cell end
st.row,st.col=flow.row,flow.col
if st.btn then st.row=nil end
st.hints={flow.lower and 'Uppercase' or 'Lowercase','B button','START'}
end
st.pages={{id='UPPER',rows=rows},{id='LOWER',rows=rows}}
return nil,function()
G.push('all')
local w,h=G.getDimensions()
local ok,err=pcall(X.naming.draw,st,w,h,nil,true)
G.pop();X.dropDialogue()
if not ok then error(err,0) end
return true
end
end
B['naming']=function(_,flow) return keyboard(flow,false) end
B['mail-compose']=function(_,flow) return keyboard(flow,true) end

-- ---------------------------------------------------------------- pages
local function proxy(mon,species,shown)
local out={}
for k,v in pairs(mon or {}) do out[k]=v end
out.species=species
if shown then out.isEgg,out.egg=nil,nil end
return out
end
local function speciesName(game,id)
local def=game and game.data and game.data.pokemon and game.data.pokemon[id]
return clean(def and def.name or id or 'POKéMON')
end
B['evolution']=function(game,flow,over)
local before=flow.__colosseumOldSpecies or flow.oldSpecies or flow.mon and flow.mon.species
local after=flow.newSpecies or flow.evolved and flow.evolved.species
local shown=flow.showNew
if shown==nil then
local t=(tonumber(flow.t) or 0)
shown=not flow.loading and t>0 and math.floor(t/math.max(4,28-math.floor(t/40)*6))%2==1
end
if flow.done then shown=not flow.canceled end
local name=clean(flow.nick or flow.oldName or flow.mon and flow.mon.nickname or speciesName(game,before))
local message=over.message
if not message and type(flow.lines)=='table' and #flow.lines>0 then message=join(flow.lines) end
local evolved=type(message)=='string' and message:find('^evolved into')
if not over.message and not flow.canceled and (evolved or flow.done and not message) then
message=name..' evolved into '..speciesName(game,after)..'!'
end
message=message or (flow.done and '' or 'What? '..name..' is evolving!')
local cancel=not flow.force and flow.cancelable~=false and not flow.done and not evolved
return 'EVOLUTION',Pages.progress,{message=message,confirm=over.choice,
footer=cancel and 'B CANCEL DURING EVOLUTION   A CONTINUE' or 'A CONTINUE',
art=function(c,x,y,w,h)
-- Both bodies stay loaded so the change never waits on the disc.
for _,side in ipairs({{false,before,flow.mon,'evolution'},{true,after,flow.evolved or flow.mon,'evolution:new'}}) do
if side[2] then
G.push('all')
if side[1]~=(shown and true or false) then G.setScissor(0,0,1,1) end
c.model(proxy(side[3],side[2],true),x,y,w,h,side[4]);G.pop()
end
end
end}
end
B['egg-hatch']=function(game,flow,over)
local shown=flow.showMon==true
local species=flow.species or flow.mon and flow.mon.species
return 'EGG HATCH',Pages.progress,{message=over.message or (shown and speciesName(game,species)..' hatched from the egg!' or 'Oh?'),
confirm=over.choice,footer='A CONTINUE',
art=function(c,x,y,w,h)
G.push('all')
if not shown then G.setScissor(0,0,1,1) end
c.model(proxy(flow.mon,species,true),x,y,w,h,'hatch');G.pop()
if not shown then eggArt(flow,c,x,y,w,h) end
end}
end
B['clock']=function(_,flow,over)
local phase=tostring(flow.phase or '')
local value=call(flow,'display')
if phase=='hour' then value=X.clockLabel(flow.hour,0) elseif phase=='minute' then value=X.clockLabel(flow.hour,flow.minute) end
local typing=flow.typer and type(flow.typer.done)=='function' and not flow.typer:done()
-- The cart opens with two lines of dots before anyone speaks.
local spoken={}
for line in (clean(call(flow,'question') or '')..'\n'):gmatch('(.-)\n') do
if line:gsub('[%s%.·…]','')~='' then spoken[#spoken+1]=line end
end
local question=table.concat(spoken,'\n')
question=X.clockQuestion(flow,join(question)) or ''
local confirm=call(flow,'confirming') and clamp(tonumber(flow.yesNo) or 1,1,2) or nil
return flow.mode=='day' and 'SET THE DAY' or 'SET THE CLOCK',Pages.clock,{value=value and clean(value),
text=not value and (phase=='confirm-hour' and X.clockLabel(flow.hour,0)
or (phase=='confirm-minute' or phase=='response') and X.clockLabel(flow.hour,flow.minute)) or nil,
message=over.message or {text=question,waiting=not value and not confirm and not typing},confirm=confirm,
footer=value and '↑ / ↓ CHANGE   A SELECT' or confirm and 'A CONFIRM   B BACK' or 'A CONTINUE'}
end
B['bank']=function(_,flow,over)
local digits={}
for digit in ('%06d'):format(math.max(0,math.floor(tonumber(flow.amount) or 0))):gmatch('%d') do digits[#digits+1]=digit end
local out=flow.kind=='withdraw'
return "MOM'S BANK",Pages.amount,{facts={{'SAVED',yen(flow.saved)},{'HELD',yen(flow.held)}},
label=out and 'WITHDRAW' or 'DEPOSIT',digits=digits,position=(tonumber(flow.position) or 5)+1,
message=over.message or (out and 'How much do you want to take?' or 'How much do you want to save?'),
footer='A CONFIRM   B CANCEL'}
end
B['contest']=function(game,flow)
local cards={}
for i,row in ipairs({{flow.TEXT and flow.TEXT.stock or 'STOCK',flow.stock},{flow.TEXT and flow.TEXT.this or 'THIS',flow.caught}}) do
local mon=row[2]
cards[i]={label=join(row[1]),mon=mon and proxy(mon,mon.species,true),name=mon and X.monName(game,mon) or '---',
level=mon and 'Lv '..tostring(mon.level or 1) or '',owner='portrait:contest'..i,
facts={{'HP',tostring(mon and (mon.maxHp or mon.stats and mon.stats.hp) or '--')}}}
end
return 'BUG-CATCHING CONTEST',Pages.compare,{cards=cards,message=join(flow.TEXT and flow.TEXT.askSwitch or 'Switch Pokémon?'),
confirm=flow.choice or 1,footer='A CONFIRM   B KEEP STOCK'}
end
local function categoryName(game,id)
local Menu=engine('src.ui.gen2.DecorationMenu')
local key=Menu and Menu.CATEGORY_LABELS[id]
return key and rom(game,key) or 'DECORATION'
end
B['decoration']=function(game,flow)
local rows,index,title={},flow.index or 1,'DECORATION'
if flow.mode=='items' or flow.mode=='side' then
for i,id in ipairs(flow.rows or {}) do rows[i]=join(call(flow,'rowName',id) or id) end
title=categoryName(game,flow.category)
else
for i,category in ipairs(flow.categories or {}) do rows[i]=categoryName(game,category.id) end
rows[#rows+1]='EXIT'
end
local message=flow.pages and view.typed(flow,flow.pages[flow.pageIndex or 1],true)
local item=(flow.mode=='items' or flow.mode=='side') and flow.rows and flow.rows[index]
local popup
if flow.mode=='side' then popup={rows={rom(game,'DecoSideMenuHeader.MenuData#1') or 'RIGHT SIDE',rom(game,'DecoSideMenuHeader.MenuData#2') or 'LEFT SIDE',
rom(game,'DecoSideMenuHeader.MenuData#3') or 'CANCEL'},index=flow.sideIndex or 1} end
return 'DECORATION',Pages.reminder,{rows=rows,index=index,popup=popup,message=message,
prompt=popup and 'Which side?' or item and 'Put it out, or put it away?' or 'What would you like to decorate?',
card={title=title,text=item and join(call(flow,'rowName',item) or item) or 'Choose what to set up in your room.'}}
end
local function letter(entry)
local Mail=engine('src.core.gen2.Mail')
local ok,top,bottom=pcall(Mail.lines,entry or {})
top,bottom=ok and clean(top or '') or '',ok and clean(bottom or '') or ''
return join({top,bottom}),top,bottom
end
B['mailbox']=function(game,flow)
local box=call(flow,'box') or {};local rows={}
for i,entry in ipairs(box) do local name=clean(entry.author or '');rows[i]=name~='' and name or 'MAIL '..i end
local message,choice=said(flow)
local entry=box[flow.index or 1]
local sub=flow.submenu
return 'MAILBOX',Pages.reminder,{rows=rows,index=flow.index,confirm=choice,message=message,
prompt=#rows==0 and 'There is no mail.' or sub and 'What would you like to do?' or 'Choose a letter.',
popup=sub and not message and not choice and {rows={rom(game,'MailboxPC.SubMenuData#1') or 'READ MAIL',
rom(game,'MailboxPC.SubMenuData#2') or 'PUT IN PACK',rom(game,'MailboxPC.SubMenuData#3') or 'ATTACH MAIL',
rom(game,'MailboxPC.SubMenuData#4') or 'CANCEL'},index=sub.index or 1} or nil,
card={title=#rows..' LETTERS',icon=entry and view.itemIcon(game,entry.type),text=entry and letter(entry) or ''}}
end
B['mail-read']=function(game,flow)
local _,top,bottom=letter(flow.entry)
local author=clean(flow.entry and flow.entry.author or '')
return 'MAIL',Pages.letter,{lines={top,bottom},author=author~='' and author or nil,
icon=flow.entry and view.itemIcon(game,flow.entry.type),footer='A / B CLOSE'}
end
B['move-deleter']=function(game,flow)
if X.partyMoves(flow) then return nil,function() return X.drawPartyMoves(flow) end end
local rows={}
for i,entry in ipairs(flow.list or {}) do rows[i]=clean(call(flow,'moveName',entry) or entry.id) end
local entry=(flow.list or {})[flow.row or 1]
local move=entry and game.data.moves and game.data.moves[entry.id] or {}
return 'MOVE DELETER',Pages.reminder,{rows=rows,index=flow.row,prompt='Which move should be forgotten?',
card={title=X.typeLabel(move.type) or 'MOVE',facts={{'POWER',(move.power or 0)>1 and move.power or '---'},
{'ACCURACY',move.accuracy or '---'},{'PP',entry and entry.pp or '--'}}}}
end

-- ---------------------------------------------------------------- pictures
local function trainerArt(flow,c,x,y,w,h)
-- Gen 2 names the picture itself instead of answering through Sprites.
if flow.trainerPicPath and flow.__colosseumResolvedPlayerPic==nil then
flow.__colosseumResolvedPlayerPic=lift(flow.trainerPicPath) or false
end
local px,py,pw,ph=c.rect(x,y,w,h)
X.trainerPortrait(flow,X.gen2,px,py,pw,ph)
end
B['hall-of-fame']=function(game,flow,over)
local phase=tostring(flow.phase or '')
if phase=='intro' then return nil,function() return 'pass' end end
-- Gen 1's PC record is a class of its own with the teams on it.
local record=flow.teams and flow.teams[flow.teamIndex]
local team=flow.teams and (record or {}) or flow.entry and flow.entry.mons or game.save.party or {}
local index=flow.teams and flow.monIndex or flow.index or 1
local mon=team[index]
if flow.teams and not mon then
return 'HALL OF FAME',Pages.report,{title='HALL OF FAME',lines={'No champions are recorded yet.'},footer='B BACK'}
end
if not mon or phase:find('^player') then
local time=game.save.playTime
if type(time)=='table' then time=('%d:%02d'):format(time.hours or 0,time.minutes or 0)
else time=math.floor(tonumber(time) or 0);time=('%d:%02d'):format(math.floor(time/3600),math.floor(time/60)%60) end
local player=game.save.player or {}
return 'HALL OF FAME',Pages.hof,{portrait=function(c,x,y,w,h) trainerArt(flow,c,x,y,w,h) end,
title='CHAMPION',message=over.message,facts={{'NAME',clean(player.name or 'RED')},{'PLAY TIME',time},
{'MONEY',yen(player.money or game.save.money)}},footer='CONGRATULATIONS!'}
end
local rows={}
for i,member in ipairs(team) do rows[i]={label=X.monName(game,member),detail='Lv '..tostring(member.level or 1)} end
local seen=flow.mode=='view' or flow.teams~=nil
return 'HALL OF FAME',Pages.hof,{mon=proxy(mon,mon.species),owner='event',rows=rows,index=index,
title=seen and 'HALL OF FAME  '..tostring(flow.teamIndex or flow.entry and flow.entry.winCount or flow.team or '') or 'NEW CHAMPION',
facts={{'ID',('%05d'):format(tonumber(mon.otId) or game.save.player and tonumber(game.save.player.id) or 0)}},
footer=flow.teams and 'A NEXT   B BACK' or seen and 'A NEXT POKéMON   START NEXT TEAM   B BACK' or 'CONGRATULATIONS!'}
end
local function picture(title,footer)
return function(_,flow) return title,Pages.frame,{picture=native(flow),footer=footer} end
end
B['diploma']=picture('DIPLOMA','A / B CLOSE')
B['photo']=picture('PHOTO STUDIO','A / B CLOSE')
B['unown']=picture('UNOWN REPORT','← / → LETTER   B BACK')
B['trade-animation']=picture('POKéMON TRADE','PLEASE WAIT')
B['town-map']=function(game,flow)
local at=(flow.locs or {})[tonumber(flow.sel) or 1]
local place=flow.nestSpecies and speciesName(game,flow.nestSpecies) or at and clean(call(flow,'bannerText',at) or at.name) or ''
local unknown=flow.nestSpecies and #(flow.nests or {})==0
return flow.nestSpecies and 'REGION MAP / AREA' or 'REGION MAP',Pages.frame,{picture=native(flow,8),
side={title=place,text=flow.nestSpecies and (unknown and 'This Pokémon has not been seen in the wild.' or 'Marked places are where it lives.')
or flow.playerLoc and flow.playerLoc.name and 'You are at '..clean(flow.playerLoc.name)..'.' or ''},
footer=flow.fly and '↑ / ↓ DESTINATION   A FLY   B CANCEL' or flow.nestSpecies and 'A / B CLOSE' or '↑ / ↓ PLACE   B CLOSE'}
end
B['pic-box']=function(_,flow)
return nil,function()
X.dropDialogue()
local c=view.canvas();c.panel(76,18,88,96)
if flow.species then c.model({species=flow.species,level=5},79,21,82,90,'event')
elseif flow.image then
local FX=not X.gen2 and engine('src.render.PaletteFX')
local zones=FX and FX.ensureZones(classOf(flow).__colosseumOriginalPalettes(flow,flow.game))
local shader=zones and zones[#zones] and zones[#zones].colors and FX.shader()
G.setColor(.94,.94,.88,1);G.rectangle('fill',c.rect(82,24,76,84))
G.push('all')
if shader then G.setShader(shader);FX.sendColors(shader,zones[#zones].colors) end
c.image(flow.image,84,26,72,80);G.pop()
end
return true
end
end

-- ---------------------------------------------------------------- lists
local function listRows(list)
local rows={}
for i,item in ipairs(list.items or {}) do
rows[i]={label=clean(item.label or item.value or '---'),detail=item.right~=nil and clean(item.right) or nil}
end
return rows
end
B['bindings']=function(_,flow)
local waiting=flow.capture
return 'CONTROLS',Pages.list,{rows=listRows(flow),index=flow.index,footer='A CHANGE   SELECT DEFAULT   START RESET ALL   B BACK',
popup=waiting and {title=clean(waiting.label or 'BUTTON'),text='Press the key or button to use.\nIt is set when you let go.'} or nil}
end
B['quarantine']=function(_,flow)
local lines={}
for i,line in ipairs(flow.lines or {}) do lines[i]=clean(line) end
return 'LOAD REPORT',Pages.report,{lines=lines,offset=flow.offset,visible=11,footer='↑ / ↓ SCROLL   A CONTINUE'}
end
function M.list(game,list)
local rows=listRows(list)
local footer=list.footer and join(list.footer) or nil
return view.paint(game,clean(list.title or list.kind or 'MENU'),Pages.list,{rows=rows,index=list.index,message=footer~='' and footer or nil,
footer='A SELECT   B BACK'})
end
function M.menu(game,menu)
-- The name presets sit on a keyboard that has not opened yet.
local states=game.stack.states
local owner=states[#states-1]
if owner and owner.__colosseumFlowKind=='naming' then
speak(clean(owner.title or 'YOUR NAME?'))
return X.choices(labels(game,menu.items),tonumber(menu.index) or 1)
end
local rows,shown=labels(game,menu.items),{}
for i,label in ipairs(rows) do shown[i]=label end
speak(below(game,menu))
return X.choices(shown,tonumber(menu.index) or 1)
end
-- Anything the engine adds later still gets a readable page.
local function generic(kind)
return function(game,flow)
local rows=labels(game,X.flowRows(flow))
local message,choice=said(flow)
return X.flowTitle(kind),Pages.reminder,{rows=rows,index=X.flowIndex(flow),message=message,confirm=choice,
card={mon=flow.mon or flow.pokemon},owner='event'}
end
end

-- ---------------------------------------------------------------- dispatch
local fallback={}
function M.builder(kind)
local build=B[kind] or fallback[kind]
if not build then build=generic(kind);fallback[kind]=build end
return build
end
-- The flow in front and what is open above it.
function M.find(game)
local states=game and game.stack and game.stack.states
if type(states)~='table' then return nil end
local over={}
for i=#states,1,-1 do
local state=states[i]
if type(state)~='table' then return nil end
if state.__colosseumFlowKind then return state,over,i==#states end
if i==#states and X.isChoice(state,states[i-1]) then over.choice=clamp(tonumber(state.index) or 1,1,2)
elseif X.isText(state) then over.text=over.text or state
else return nil end
end
return nil
end
-- True when the frame is finished; false leaves the layers above to the caller.
function M.render(game)
local flow,over,front=M.find(game)
if not flow or flow.__colosseumRenderFailed or not X.flowEnabled(flow.__colosseumFlowKind) then return false end
if over.text then over.message=view.boxMessage(over.text) end
local ok,title,page,data=pcall(M.builder(flow.__colosseumFlowKind),game,flow,over)
local owned=front
if ok and not title then
ok,title=pcall(page)
if ok and title=='pass' then return false end
elseif ok then
-- Pages without a message panel leave the text box to the dialogue layer.
if not front and page~=Pages.frame and page~=Pages.letter then owned=true
if data.message==nil then data.message=over.message end
if data.confirm==nil then data.confirm=over.choice end
end
if front then X.dropDialogue() end
ok,title=pcall(view.paint,game,title,page,data)
end
if not ok then
flow.__colosseumRenderFailed=true
X.log('event screen failed ('..tostring(flow.__colosseumFlowKind)..'): '..tostring(title))
return false
end
return owned
end
M.builders=B;M.native=native
return M
