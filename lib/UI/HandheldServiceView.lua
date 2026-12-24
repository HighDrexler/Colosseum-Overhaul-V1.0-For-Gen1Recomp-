-- Gen 1 and Gen 2 service screens, drawn with the pages Emerald uses.
--
-- One pass over the state stack decides what is on screen: the first service
-- state found is the page, and whatever sits above it (a text box, a YES/NO, a
-- quantity box, an action menu) is drawn inside that page. Anything unknown on
-- top means the service is not in front, and `render` leaves the frame alone.
local X=...
local Pages,Kit=X.pages,X.kit
local M={version=1}
local G=love.graphics
local current

-- ---------------------------------------------------------------- canvas
local function isEgg(mon) return mon and (mon.isEgg or mon.egg) and true or false end
local function clean(value)
value=tostring(value or '')
if value:find('[<#{\v\f\\@]') then value=X.clean(value):gsub('{%u[%u%d_]*}','') end
return value
end
M.clean=clean
local options={
decode=clean,
controls=function() return 'LEFT DRAG  ROTATE     RIGHT DRAG  ZOOM     MIDDLE CLICK  RESET' end,
portrait=function(c,mon,x,y,w,h)
if isEgg(mon) then c.text('EGG',x,y+h*.3,w,h*.4,4,Kit.muted,'center');return end
local px,py,pw,ph=c.rect(x,y,w,h)
local size=math.min(pw,ph)
G.setColor(1,1,1,1)
if X.portrait(current,mon,px+(pw-size)/2,py+(ph-size)/2,size,size) then return end
G.push('all');G.translate(px+(pw-size)/2,py+(ph-size)/2);G.scale(size/16,size/16)
pcall(X.icon,current,mon);G.pop()
end,
model=function(c,mon,x,y,w,h,owner)
if isEgg(mon) then return c.portrait(mon,x,y,w,h) end
local px,py,pw,ph=c.rect(x,y,w,h)
G.setColor(1,1,1,1)
local paint=owner=='dex' and X.dexModel or owner=='moves' and X.summaryModel or X.eventModels[owner or ''] and X.eventModel or X.pcModel
local ok,drew=pcall(paint,current,mon,px,py,pw,ph,owner)
if ok and drew then if X.modelsSelected(current) then c.modelOwner=owner end;return end
local size=math.min(w,h)*.7
c.portrait(mon,x+(w-size)/2,y+(h-size)/2,size,size)
end,
}
local cached
local function canvas(game)
current=game or current
local w,h=G.getDimensions()
local epoch=Kit.epoch()
if not cached or cached.w~=w or cached.h~=h or cached.epoch~=epoch then cached=Kit.canvas(w,h,options);cached.epoch=epoch end
cached.modelOwner=nil;cached.footerControls=nil
return cached
end
M.canvas=canvas
function M.paint(game,title,page,view)
current=game
G.push('all');G.origin();G.setScissor()
local ok,err=pcall(Pages.show,canvas(),title,page,view)
G.pop()
if not ok then error(err,0) end
return true
end

-- ---------------------------------------------------------------- text
local function join(lines,first,last)
if type(lines)=='string' then lines={lines} end
local out={}
for i=first or 1,last or #(lines or {}) do
local line=clean(lines[i]):gsub('%s+',' '):gsub('^ ',''):gsub(' $','')
if line~='' then out[#out+1]=line end
end
return table.concat(out,' ')
end
-- Gen 1: a TextBox shows a two-line window that scrolls through the page.
local function boxMessage(box)
local page=box.pages and box.pages[box.pageIndex]
if not page then return nil end
local n=math.max(1,#(box.shown or {}))
local first=math.max(1,(tonumber(box.lineIndex) or n)-n+1)
local shown={}
for i=1,#(box.shown or {}) do shown[i]=X.visibleText(box,i) end
return {text=join(page,first,math.min(#page,math.max(first+n-1,first+1))),shown=join(shown),
waiting=box.waiting or (box.done and not box.choice and not box.auto and not box.stay)}
end
-- Gen 2: the screen owns its pages and types them itself.
local function typed(state,page,waiting)
if page==nil then return nil end
local typer=state.typer
local shown=typer and type(typer.lines)=='function' and not typer:done() and join(typer:lines()) or nil
return {text=join(page),shown=shown,waiting=waiting and not shown}
end
local function record(state,r)
if not (r and r.pages) then return nil end
local at=r.page or 1
return typed(state,r.pages[at],r==state.message or at<#r.pages)
end
local function yen(value) return ('¥%d'):format(math.max(0,math.floor(tonumber(value) or 0))) end
local function itemIcon(game,id)
if not id then return nil end
return function(c,x,y,scale)
G.push('all');G.translate(c.x+(x+12*scale)*c.k,c.y+(y+12*scale)*c.k);G.scale(c.k*scale,c.k*scale)
pcall(X.itemIcon,game,{id=id},0,0,9,true);G.pop()
end
end
local function itemLabel(game,id,name)
local move=X.machineMove(game,id)
return move and (tostring(name)..'  '..move) or tostring(name)
end

-- ---------------------------------------------------------------- marts
local MART='POKé MART'
local MART_FOOTER='A CONFIRM   B BACK   D-PAD SELECT / CHANGE QUANTITY'
local QTY_FOOTER='D-PAD QUANTITY / SELECT   A CONFIRM   B CANCEL'
local function shopRoot(game,rows,index,message,confirm)
return MART,Pages.shopRoot,{rows=rows,index=index,money=yen(X.money(game)),message=message,confirm=confirm,
footer='↑ / ↓ SELECT   A CONFIRM   B BACK'}
end
local function labels(items,key)
local rows={};for i,item in ipairs(items or {}) do rows[i]=clean(item[key or 'label']) end
return rows
end
local gen1,gen2={},{}
function gen1.martRoot(game,menu,over)
return shopRoot(game,labels(menu.items),menu.index,over.message or menu.footer and join(menu.footer),over.choice)
end
function gen1.martBuy(game,list,over)
local rows={}
for i,item in ipairs(list.items or {}) do
rows[i]={label=item.cancel and clean(item.label) or itemLabel(game,item.value,clean(item.label)),price=item.price}
end
local item=list.items and list.items[list.index or 1] or {}
local q=over.quantity
return MART,Pages.shop,{money=yen(X.money(game)),rows=rows,index=list.index or 1,
icon=itemIcon(game,item.value),
description=item.value and X.itemDescription(game,item.value) or 'Return to the counter.',
quantity=q and {n=q.qty or 1,total=q.unitPrice and yen((q.qty or 1)*q.unitPrice)},
message=over.message,confirm=over.choice,footer=MART_FOOTER}
end
-- The sell list is the bag itself; only the price question leaves it.
function gen1.martSell(game,bag,over)
local q=over.quantity;local pending=bag.__gen3uiShopSellPending
if not (q or over.choice and pending) then return nil end
local item=bag.items and bag.items[bag.index or 1] or {}
local n=q and q.qty or pending.n
local unit=q and q.unitPrice or pending.unit
return 'SELL ITEMS',Pages.shopSell,{name=itemLabel(game,item.value,clean(item.label)),money=yen(X.money(game)),
icon=itemIcon(game,item.value),quantity={n=n,max=q and q.max or pending.max,total=yen(n*(unit or 0))},
message=over.message or join(q and 'How many would you like to sell?' or bag.__gen3uiShopSellMessage or ''),
confirm=over.choice,footer=QTY_FOOTER}
end
function gen2.mart(game,mart,over)
local phase=mart.phase
local message=record(mart,mart.message) or record(mart,mart.confirm)
local asking=mart.confirm and (mart.confirm.page or 1)>=#(mart.confirm.pages or {})
and not (mart.typer and not mart.typer:done())
local confirm=over.choice or (asking and (mart.confirm.choice or 1)) or nil
if phase=='top' or phase=='intro' or phase=='outro' then
if not message and mart.topLines then message=join(mart.topLines) end
return shopRoot(game,phase=='top' and {'BUY','SELL','QUIT'} or {},mart.topIndex or 1,over.message or message,confirm)
end
local item=mart.qtyItem or {}
if phase=='sell' or phase=='sellQuantity' then
if phase=='sell' and not (mart.confirm and item.id) then
return MART,function(c)
X.drawPack(mart.pack)
if message then Pages.message(c,message,0,115,240,33,5) end
end,{bare=not message}
end
local n=mart.qty or 1
return 'SELL ITEMS',Pages.shopSell,{name=itemLabel(game,item.id,clean(item.name)),money=yen(X.money(game)),
icon=itemIcon(game,item.id),quantity={n=n,max=mart.qtyMax,total=yen(X.sellPrice(item.price or 0,n))},
message=message or 'How many would you like to sell?',confirm=confirm,footer=QTY_FOOTER}
end
local rows={}
for i,entry in ipairs(mart.entries or {}) do
rows[i]={label=itemLabel(game,entry.id,clean(entry.name or entry.id)),enabled=not entry.soldOut,
price=entry.soldOut and 'SOLD OUT' or yen(entry.price)}
end
rows[#rows+1]={label='CANCEL'}
local row=mart.entries and mart.entries[mart.index or 1]
local asked=phase=='buyQuantity' or mart.confirm
return MART,Pages.shop,{money=yen(X.money(game)),rows=rows,index=mart.index or 1,icon=itemIcon(game,row and row.id),
description=row and X.itemDescription(game,row.id,mart) or 'Return to the counter.',
quantity=asked and item.price and {n=mart.qty or 1,total=yen(item.price*(mart.qty or 1))} or nil,
message=over.message or message,confirm=confirm,footer=MART_FOOTER}
end

-- ---------------------------------------------------------------- pc menus
local PC='PC / STORAGE'
local PC_FOOTER='↑ / ↓ SELECT   A CONFIRM   B BACK'
local function boxFacts(game,save)
local seen,owned=X.dexCounts(game,save)
local box,count,capacity=X.boxSummary(save)
return {{'CURRENT BOX',box},{'STORED HERE',count..' / '..capacity},{'PARTY',#(save.party or {})..' / 6'},
{'TOTAL STORED',X.totalStored(save)},{'SEEN',seen},{'CAUGHT',owned}}
end
function gen1.pcAccess(game,menu,over)
return PC,Pages.pc,{rows=labels(menu.items),index=menu.index,message=over.message or join(menu.prompt or 'Access whose PC?'),
confirm=over.choice,footer=PC_FOOTER}
end
function gen1.pcRoot(game,menu,over)
return PC,Pages.pc,{rows=labels(menu.items),index=menu.index,facts=boxFacts(game,game.save),
message=over.message or 'What would you like to do?',confirm=over.choice,footer=PC_FOOTER}
end
function gen2.pcAccess(game,pc,over)
local confirm=pc.confirm
return PC,Pages.pc,{rows=labels(pc.entries),index=pc.index,
message=over.message or record(pc,pc.message) or confirm and join(confirm.prompt) or 'Access whose PC?',
confirm=over.choice or confirm and (confirm.choice or 1) or nil,footer=PC_FOOTER}
end
local function itemFacts(save,game)
local stored,bag=0,0
for _,n in pairs(save.pcItems or {}) do if type(n)=='table' or (tonumber(n) or 0)>0 then stored=stored+1 end end
for _,n in pairs(save.inventory or {}) do if type(n)=='table' or (tonumber(n) or 0)>0 then bag=bag+1 end end
return {{'STORED ITEMS',stored},{'BAG ITEMS',bag}}
end
function gen1.itemRoot(game,menu,over)
return 'ITEM STORAGE',Pages.pc,{rows=labels(menu.items),index=menu.index,facts=itemFacts(game.save,game),
message=over.message or 'What would you like to do?',confirm=over.choice,footer=PC_FOOTER}
end

-- ---------------------------------------------------------------- item pc
local MODES={WITHDRAW='WITHDRAW ITEM',DEPOSIT='DEPOSIT ITEM',TOSS='TOSS ITEM'}
local function itemPage(game,state,view)
local rows,selected,mode,pocket=X.itemRows(game,state)
local shown={}
for i,row in ipairs(rows) do
shown[i]={label=itemLabel(game,row.id,row.name),detail=row.key~=true and row.count and ('× '..row.count) or nil}
end
shown[#shown+1]='CANCEL'
view.title=pocket and pocket~='' and pocket:upper() or MODES[mode] or 'ITEM STORAGE'
view.rows=shown;view.index=selected or #shown
local row=rows[view.index]
view.icon=itemIcon(game,row and row.id)
view.description=row and X.itemDescription(game,row.id,state,row) or 'Return to the PC.'
view.footer=(pocket and '← / → POCKET   ' or '')..'A SELECT   B BACK'
return 'ITEM STORAGE'..(MODES[mode] and ' / '..mode or ''),Pages.itemPc,view
end
function gen1.itemList(game,list,over)
local q=over.quantity
local footer=list.footer and join(list.footer)
-- The prompt is the page title; only a result or a refusal is news.
local news=(list.pcCompletion or list.footer~=list.pcPrompt) and not q and footer or nil
return itemPage(game,list,{quantity=q and {n=q.qty or 1},confirm=over.choice,
message=over.message or news and {text=news,waiting=list.pcCompletion}})
end
function gen2.itemPc(game,pc,over)
local confirm=pc.confirm
local message=over.message or record(pc,pc.message)
local choice=over.choice or confirm and (confirm.choice or 1) or nil
if pc.phase=='menu' or not pc.phase then
local rows={}
for i,entry in ipairs(pc.entries or {}) do
rows[i]=clean(entry.label or entry.romLabel and join(pc:romLines(entry.romLabel)) or entry.id)
end
return 'ITEM STORAGE',Pages.pc,{rows=rows,index=pc.index,facts=itemFacts(pc.save or game.save,game),
message=message or confirm and join(confirm.prompt) or 'What would you like to do?',confirm=choice,footer=PC_FOOTER}
end
return itemPage(game,pc,{quantity=pc.qtyState and {n=pc.qtyState.qty or 1},confirm=choice,
message=message or confirm and join(confirm.prompt)})
end

-- ---------------------------------------------------------------- boxes
local STORAGE='POKéMON STORAGE'
local function level(mon) return isEgg(mon) and 'EGG' or 'Lv '..tostring(mon.level or '?') end
local function details(game,mon)
if not mon or isEgg(mon) then return nil end
local view=X.monView(game,mon)
local max=tonumber(view.maxHp) or view.stats and tonumber(view.stats.hp)
local hp=math.min(tonumber(mon.hp) or max or 0,max or math.huge)
local out={hp=max and math.floor(hp),max=max,ratio=max and max>0 and hp/max or 0,moves={},stats={}}
for i=1,4 do
local move=mon.moves and mon.moves[i]
if move then out.moves[i]={X.moveName(game,move),X.movePP(game,move)} end
end
local stat=function(label,...) out.stats[#out.stats+1]={label,X.stat(view,...)} end
stat('ATK','attack','atk');stat('DEF','defense','def')
if X.isGen2(game) then
stat('SPA','specialAttack','spAtk');stat('SDF','specialDefense','spDef');stat('SPD','speed','spd')
else stat('SPD','speed','spd');stat('SPC','special','spc','specialAttack') end
return out
end
local function monFields(game,view,mon)
view.mon=mon;view.owner='pc'
if mon then
view.name=X.monName(game,mon);view.level=level(mon);view.details=details(game,mon)
if X.isGen2(game) then view.held=X.heldItem(game,mon) or 'No held item' end
end
return view
end
local BOX_FOOTER='A ACTIONS   B BACK   D-PAD SELECT'
local function boxPage(game,view)
view.cols=4;view.capacity=20;view.cellLabel=level
local cells,at=view.cells,view.index
if cells and at then
X.near(cells,at,function(i) local cell=cells[i];return type(cell)=='table' and not isEgg(cell) and cell or nil end,{1,-1,4,-4})
end
return STORAGE,Pages.storage,view
end
local function boxTitle(name,cells,capacity) return clean(name)..'   '..#cells..' / '..(capacity or 20) end
function gen1.box(game,list,over)
local mode=tostring(list.__colosseumPcMode or ''):lower()
local source=list.__colosseumPcSource or {}
local index=list.index or 1
local mon=source[index]
local active=X.activeBox(game.save)
local view=monFields(game,{cells=active,
left={label=mode=='deposit' and 'DEPOSIT POKéMON' or mode=='release' and 'RELEASE POKéMON' or 'WITHDRAW POKéMON'},
right={label='CLOSE BOX',selected=index>#source},
box={title=boxTitle('BOX '..(game.save.currentBox or 1),active),arrows=false},
index=mode~='deposit' and index or nil,message=over.message,confirm=over.choice,footer=BOX_FOOTER},mon)
if mode=='deposit' then
view.drawer={mons=source,index=index>#source and 7 or index,label=function(m) return X.monName(game,m)..'  '..level(m) end}
end
if over.action and not over.message then
view.popup={rows=labels(over.action.items),index=over.action.index}
elseif not view.message and list.footer and join(list.footer)~='' and list.footer~=list.__colosseumPcPrompt then
view.message=join(list.footer)
end
return boxPage(game,view)
end
local function picker(game,save,names,index,over,view)
local cells=X.boxAt(save,index)
view.cells=cells;view.box={title=boxTitle(names[index] or 'BOX '..index,cells),arrows=false}
view.left={label='SWITCH BOX'};view.right={label='CLOSE BOX'};view.empty='Choose the box to open next.'
local rows={}
for i,name in ipairs(names) do rows[i]={label=clean(name),detail=#X.boxAt(save,i)..' / 20'} end
view.picker={title='SWITCH BOX',rows=rows,index=index}
view.footer='↑ / ↓ SELECT   A CONFIRM   B BACK'
return boxPage(game,view)
end
function gen1.boxPicker(game,menu,over)
local names=labels(menu.items)
for i,name in ipairs(names) do names[i]=name:gsub('%s+',' ') end
return picker(game,game.save,names,menu.index or 1,over,{message=over.message,confirm=over.choice})
end
function gen2.pcRoot(game,pc,over)
local save=pc.save or game.save
local message=over.message
local confirm=over.choice
if pc.savePhase and pc.savePages then
local pages=pc:savePages();local at=pc.savePage or 1
message=typed(pc,pages[at] or pages[1],at<#pages)
if pc:saveYesNoVisible(pages) then confirm=pc.saveChoice or 1 end
elseif pc.message then message=message or {text=join(pc.message),waiting=true} end
if pc.picking then
local names={};for i=1,X.boxCount(save) do names[i]=X.boxName(save,i,game.data) end
return picker(game,save,names,pc.pickIndex or 1,over,{message=message,confirm=confirm})
end
local rows={}
for i,e in ipairs(pc.entries or {}) do
rows[i]=clean(e.romLabel and pc.rom and pc:rom(e.romLabel) or e.label or e.id)
end
return PC,Pages.pc,{rows=rows,index=pc.index,facts=boxFacts(game,save),message=message or 'What would you like to do?',
confirm=confirm,footer=PC_FOOTER}
end
function gen2.box(game,box,over)
local save=box.save or game.save
local list=box:list();local index=box.index or 1
local party=box.mode=='deposit' or box:isParty()
local insert=box.phase=='insert'
local held=insert and box.moveFrom and box:listAt(box.moveFrom.box)[box.moveFrom.slot] or nil
local crying=box.cryWait
local mon=held or crying and crying.mon or not box.panelCleared and list[index] or nil
local shown=party and X.boxAt(save,save.currentBox or 1) or list
local modes={withdraw='WITHDRAW POKéMON',deposit='DEPOSIT POKéMON',move='MOVE POKéMON'}
local view=monFields(game,{cells=shown,left={label=modes[box.mode] or 'POKéMON'},
right={label='CLOSE BOX',selected=not insert and index>#list},
box={title=box:isParty() and 'PARTY POKéMON'
or boxTitle(X.boxName(save,party and (save.currentBox or 1) or box.boxIndex,game.data),shown),arrows=box.mode=='move'},
index=not party and index or nil,insert=insert and not party and index or nil,confirm=over.choice,
footer=insert and ('MOVING '..(held and X.monName(game,held) or 'POKéMON')..'   A PLACE   B CANCEL')
or BOX_FOOTER..(box.mode=='move' and '   ← / → SWITCH BOX AT GRID EDGES' or '')},mon)
if party then
view.drawer={mons=list,index=not insert and index>#list and 7 or index,
label=function(m) return X.monName(game,m)..'  '..level(m) end}
end
local said=box.message or crying and crying.text
if said then
local pages=X.textPages(said);local at=box.messagePage or 1
view.message={text=join(pages[at] or pages[1] or said),waiting=not crying and not box.messageFrames and not over.choice}
elseif box.phase=='submenu' then
local rows={}
for i,row in ipairs(box:submenuRows()) do rows[i]=clean(row.label and box:rom(row.label) or row.id) end
view.popup={rows=rows,index=box.submenuIndex or 1}
end
return boxPage(game,view)
end

-- ---------------------------------------------------------------- save
local function savePage(game,save,summary,message,confirm)
local stats=X.saveStats(game,save,summary)
return 'SAVE GAME',Pages.save,{place=X.place(game),rows={{'PLAYER',stats.name},{'BADGES',stats.badges},
{'POKéDEX',stats.caught},{'TIME',stats.play}},message=message,confirm=confirm,footer='A CONFIRM   B CANCEL'}
end
function gen1.save(game,panel,over) return savePage(game,game.save,nil,over.message,over.choice) end
function gen2.save(game,menu)
local pages=menu.pages;local at=menu.page or 1
local live=menu.typedPhase==menu.phase and pages
local message=live and typed(menu,pages[at] or pages[1],at<#pages) or {text=join(menu:prompt())}
return savePage(game,menu.save or game.save,X.saveSummary(menu.save or game.save),message,
menu:yesNoVisible() and (menu.choice or 1) or nil)
end

-- ---------------------------------------------------------------- dispatch
-- True while this state's screen is ours, so its own drawing must stay quiet.
function M.owns(state) return not state.__colosseumServiceFailed and M.resolve(state) and true or false end
local function feature(key) return X.feature(key) end
function M.resolve(state)
local kind=state.__gen3uiGoldOverlayKind
if kind then
if kind=='mart' then return feature('revampedPokeMartUI') and gen2.mart end
if kind=='save' then return feature('revampedSaveUI') and gen2.save end
if kind=='pc-item' then return X.itemPcEnabled() and gen2.itemPc end
if not feature('revampedPokemonPC') then return nil end
return kind=='centerpc' and gen2.pcAccess or kind=='pc-root' and gen2.pcRoot or kind=='pc-box' and gen2.box or nil
end
if state.__gen3uiShopMain then return feature('revampedPokeMartUI') and gen1.martRoot end
if state.__gen3uiShopList then return feature('revampedPokeMartUI') and not state.__gen3uiShopSell and gen1.martBuy end
if state.__gen3uiShopSellBag then return feature('revampedPokeMartUI') and gen1.martSell end
if state.__gen3uiGen1SavePanel then return feature('revampedSaveUI') and gen1.save end
if state.__gen3uiPCItemRoot then return X.itemPcEnabled() and gen1.itemRoot end
if state.__gen3uiPCItemList then return X.itemPcEnabled() and gen1.itemList end
if not feature('revampedPokemonPC') then return nil end
if state.__colosseumPcBoxPicker then return gen1.boxPicker end
if state.__gen3uiPCList then return gen1.box end
if state.__gen3uiPCAccess then return gen1.pcAccess end
if state.__gen3uiPCMain then return gen1.pcRoot end
return nil
end
-- The service in front, its place in the stack, and what is open above it.
function M.find(game)
local states=game and game.stack and game.stack.states
if type(states)~='table' then return nil end
local top=#states;local over={}
for i=top,1,-1 do
local state=states[i]
if type(state)~='table' then return nil end
local build=not state.__colosseumServiceFailed and M.resolve(state)
if build then
if state.hidden then return nil end
return state,i,over,build
end
if i==top and X.isChoice(state,states[i-1]) then over.choice=math.max(1,tonumber(state.index) or 1)
elseif X.isText(state) then over.text=over.text or state
elseif X.isQuantity(state) then over.quantity=over.quantity or state
elseif state.__gen3uiPCAction then over.action=over.action or state
else return nil end
end
return nil
end
-- True when `state` is drawn by the page, so the engine must not draw it too.
function M.hides(game,state)
local found,at=M.find(game)
if not found then return state.hidden and M.owns(state) end
local states=game.stack.states
for i=at,#states do if states[i]==state then return true end end
return M.owns(state)
end
function M.render(game)
local state,_,over,build=M.find(game)
if not state then return false end
if over.text then over.message=boxMessage(over.text) end
local ok,title,page,view=pcall(build,game,state,over)
if ok and not title then return false end
if ok and view.bare then
local drew,err=pcall(page,canvas());ok,title=drew,err
elseif ok then
local drew,err=pcall(M.paint,game,title,page,view);ok,title=drew,err
end
if not ok then
-- One failure hands this state back to the game's own screen for good.
state.__colosseumServiceFailed=true
X.restoreNative(state)
X.log('service page failed: '..tostring(title))
return false
end
return true
end
M.gen1,M.gen2,M.join,M.boxMessage,M.itemIcon,M.typed,M.record=gen1,gen2,join,boxMessage,itemIcon,typed,record
return M
