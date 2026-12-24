local BattleState = require("src.battle.BattleState")
local EngineFont = require("src.render.Font")
local Growth = require("src.pokemon.Growth")
local Menu = require("src.ui.Menu")
local StartMenu = require("src.ui.StartMenu")
local BagMenu = require("src.ui.BagMenu")
local ListMenu = require("src.ui.ListMenu")
local PartyMenu = require("src.ui.PartyMenu")
local MoveLearnMenu = require("src.ui.MoveLearnMenu")
local Strings = require("src.core.Strings")
local TextBox = require("src.render.TextBox")
local ChoiceBox = require("src.ui.ChoiceBox")
local NamingScreen = require("src.ui.NamingScreen")
local BoxMenu = require("src.ui.BoxMenu")
local Boxes = require("src.pokemon.Boxes")
local QuantityBox = require("src.ui.QuantityBox")
local ShopMenu = require("src.ui.ShopMenu")
local Evolution = require("src.pokemon.Evolution")
local BagInventory = require("src.inventory.Bag")
local ItemEffects = require("src.inventory.ItemEffects")

local State = {
activeBattle = nil,
activeParty = nil,
activeTMParty = nil,
activeItemTargetParty = nil,
activeMoveLearn = nil,
activeTMPromptFlow = nil,
activeStartMenu = nil,
activeBagMenu = nil,
activeBagActionMenu = nil,
activeDialogueBox = nil,
activeChoiceBox = nil,
activePCMenu = nil,
activePCList = nil,
activePCActionMenu = nil,
activePCAccessMenu = nil,
activeBattleMoveLearn = nil,
activeBattleMoveParty = nil,
activeGoldBattleMoveLearn = nil,
pendingGen2FieldLearn = nil,
activeBattleStatBox = nil,
activeShopMenu = nil,
activeShopList = nil,
activeShopQuantity = nil,
locationBannerLastMap = nil,
locationBannerName = nil,
locationBannerPending = nil,
locationBannerStarted = nil,
titleIntroShown = false,
titleMusicSession = false,
}

local modRef = nil
local GoldCompat = {
enabled = false,
game = nil,
adapter = nil,
generation = "gen1",
}

function GoldCompat.monIsShiny(mon)
if GoldCompat.__shinySupport then return GoldCompat.__shinySupport.isShiny(mon) end
if type(mon)~="table" then return false end
if mon.shiny==true or mon.isShiny==true then return true end
local dvs=mon.dvs or mon.DVs or mon.ivs
if type(dvs)=="table" then
local Stats=GoldCompat.__statsModule
if Stats==nil then
local okStats,value=pcall(require,"src.pokemon.Stats")
Stats=(okStats and value) or false
GoldCompat.__statsModule=Stats
end
if Stats and type(Stats.isShiny)=="function" then
local ok,value=pcall(Stats.isShiny,dvs)
if ok and value==true then return true end
end
end
local nested=mon.mon or mon.pokemon or mon.partyMon
if type(nested)=="table" and nested~=mon then
return GoldCompat.monIsShiny(nested)
end
return false
end

function GoldCompat.spriteResolutionMon(mon)
if type(mon)~="table" or not GoldCompat.monIsShiny(mon)
or mon.shiny==true then return mon end
local proxy={}
for key,value in pairs(mon) do proxy[key]=value end
proxy.shiny=true
proxy.isShiny=true
return proxy
end

function GoldCompat.resolvedSafariState(battle)
if not battle then return nil end
if type(battle.safari)=="table" then return battle.safari end
local source=battle.__gen3Source or battle
if source and type(source.safari)=="table" then return source.safari end
local game=battle.game or (source and source.game)
local safari=game and game.save and game.save.safari
if type(safari)=="table" then return safari end
return nil
end

function GoldCompat.humanizeIdentifier(value)
local text=tostring(value or "")
text=text:gsub("_+"," "):gsub("%-+"," ")
text=text:gsub("(%l)(%u)","%1 %2")
text=text:gsub("%s+"," "):gsub("^%s+",""):gsub("%s+$","")
return text
end

function GoldCompat.normalizeTypeLabel(value,fallback)
if type(value)=="table" then
value=value.name or value.id or value.type
end
if value==nil then return fallback or "—" end
local label=GoldCompat.humanizeIdentifier(value):upper()
local previous
repeat
previous=label
label=label:gsub("^TYPE%s+",""):gsub("%s+TYPE$","")
label=label:gsub("%s+"," "):gsub("^%s+",""):gsub("%s+$","")
until label==previous
if label=="" then return fallback or "—" end
return label
end

function GoldCompat.uiLog(level,message)
local logger=modRef and modRef.log
if type(logger)=="table" and type(logger[level])=="function" then
pcall(logger[level],logger,tostring(message or ""))
elseif type(logger)=="function" then
pcall(logger,level,tostring(message or ""))
end
end

function GoldCompat.experienceRatio(data,mon,generation,growthHint)
if not (data and mon and mon.species) then return 0 end
local def=data.pokemon and data.pokemon[mon.species]
if not def then return 0 end
local level=math.max(1,math.floor(tonumber(mon.level) or 1))
local cap=(data.constants and data.constants.levelCap) or 100
if level>=cap then return 1 end
local total=tonumber(mon.experience or mon.exp or mon.xp)
if not total then return 0 end

local dexEntry=data.gen2Pokedex and data.gen2Pokedex.entries
and data.gen2Pokedex.entries[mon.species]
local base=type(def.baseStats)=="table" and def.baseStats or {}
local rate=growthHint or def.growthRate or def.growth or def.growth_rate
or def.growthGroup or def.experienceRate or base.growthRate or base.growth
or (dexEntry and (dexEntry.growthRate or dexEntry.growth))
local cur,nxt
if generation=="gen2" or mon.experience~=nil then
local Mon=GoldCompat.__gen2MonModule
if Mon==nil then
local okMon,value=pcall(require,"src.battle.gen2.Mon")
Mon=(okMon and value) or false
GoldCompat.__gen2MonModule=Mon
end
if Mon and type(Mon.experienceForLevel)=="function" then

local growth=type(rate)=="table" and rate or nil
if not growth and type(Mon.growthFor)=="function" then
local okGrowth,value=pcall(Mon.growthFor,data,rate)
if okGrowth then growth=value end
end
if growth then
local okCur,a=pcall(Mon.experienceForLevel,growth,level)
local okNext,b=pcall(Mon.experienceForLevel,growth,level+1)
if okCur and okNext and type(a)=="number" and type(b)=="number"
and b>a then
cur,nxt=a,b
end
end
end
end
if not (cur and nxt) then
local okCur,a=pcall(Growth.expForLevel,rate,level,data.growth_rates)
local okNext,b=pcall(Growth.expForLevel,rate,level+1,data.growth_rates)
if okCur and okNext and type(a)=="number" and type(b)=="number" and b>a then
cur,nxt=a,b
end
end
if not (cur and nxt and nxt>cur) then return 0 end
return math.max(0,math.min(1,(total-cur)/(nxt-cur)))
end

local screenFeatureEnabled
local goldScreenEnabled
local callOriginal

GoldCompat.ColosseumUI = (function()

local BattleState = require("src.battle.BattleState")
local EngineFont = require("src.render.Font")
local PokemonSprites = require("src.pokemon.Sprites")
local Assets = require("src.render.Assets")
local PaletteFX = require("src.render.PaletteFX")
local Growth = require("src.pokemon.Growth")

local activeBattle = nil
local activeSourceBattle = nil
local modRef = nil

local fonts = {}
local portraitCache = {}
local colosseumIconCache = {}
local colosseumIconsEnabled = true

local function colosseumIconFrame(game,mon,still)

local catalog=State.portraitCatalog

local dex
if catalog and type(catalog.dexForMon)=="function" then
dex=catalog.dexForMon(game,mon)
elseif catalog and type(catalog.dexForSpecies)=="function" and mon then
dex=catalog.dexForSpecies(mon.species or mon.id)
or tonumber(mon.nationalDex or mon.speciesIndex or mon.dexNumber or mon.dex)
end
if not (catalog and catalog.supported and catalog.supported(dex)) then return nil end

local count=catalog.frameCount(dex)
if count<=0 then

return nil
end

local shiny=GoldCompat.monIsShiny(mon)

local now=love.timer and love.timer.getTime and love.timer.getTime() or 0
local frame=(not still and dex==44 and count>1) and ((math.floor(now/0.34)%count)+1) or 1
local key=("%d:%d:%d"):format(dex,frame,shiny and 1 or 0)

local cached=colosseumIconCache[key]
if cached~=nil then return cached or nil end
if not (modRef and type(modRef.read)=="function") then
colosseumIconCache[key]=false
return nil
end

local relative=catalog.assetPath(dex,frame,shiny)
if not relative then return nil end

if not (modRef.assets and type(modRef.assets.image)=="function") then
colosseumIconCache[key]=false
return nil
end

local okImg,img=pcall(modRef.assets.image,modRef.assets,relative)
if not (okImg and img) then
colosseumIconCache[key]=false
return nil
end
if img.setFilter then img:setFilter("linear","linear") end
colosseumIconCache[key]=img
if State.visualCache then State.visualCache.registerPortrait(img,relative) end
return img
end

local dramatic = {
V=nil,
OverworldBattle=nil,
Stadium=nil,
StadiumMon=nil,
Voxel3D=nil,
portraitCache={},
}

local function clamp(v,lo,hi)
if v<lo then return lo end
if v>hi then return hi end
return v
end

local function stateExists(game,wanted)
if not (game and game.stack and game.stack.states and wanted) then return false end
for _,state in ipairs(game.stack.states) do
if state==wanted then return true end
end
return false
end

local function resolvedSafariState(battle)
return GoldCompat.resolvedSafariState(battle)
end

local function supportedBattle(battle)

return battle and not resolvedSafariState(battle)
end

local function shownHP(b)
if not b then return 0 end
return math.max(0,math.floor(b.shownHP or (b.mon and b.mon.hp) or 0))
end

local function maxHP(b)
return math.max(1,math.floor(
(b and b.mon and b.mon.stats and b.mon.stats.hp) or 1
))
end

local function displayName(b)
local raw=b and (
b.name
or (b.mon and b.mon.nickname)
or (b.mon and b.mon.name)
or (b.mon and b.mon.species)
)
return tostring(raw or "POKéMON"):upper()
end

local function font(size)
local profile=GoldCompat.activeTextProfile()

size=math.max(7,math.floor(size*GoldCompat.userTextScale()+0.5))

local filter=(profile.filterMode=="context") and "nearest" or profile.filterMode
local cacheKey=profile.id..":"..filter..":"..size
if fonts[cacheKey] then return fonts[cacheKey] end

local ok,f
if profile.sourceFont=="colosseum" then
local service=modRef and modRef.exports and modRef.exports.colosseumFont
if service and type(service.font)=="function" then
ok,f=pcall(service.font,size,filter)
end

if not ok or not f then ok,f=pcall(love.graphics.newFont,EngineFont.PLAINPIXEL,size,"normal") end
elseif profile.fontPath then
ok,f=pcall(love.graphics.newFont,profile.fontPath,size,"normal")
if ok then GoldCompat.borrowSigns(f,size) end
else

ok,f=pcall(love.graphics.newFont,size)
end
if not ok or not f then f=love.graphics.getFont() end
if f and f.setFilter then pcall(f.setFilter,f,filter,filter) end
fonts[cacheKey]=f
return f
end

local function text(str,x,y,size,color,align,width)
local g=love.graphics
g.setFont(font(size))
local s=tostring(str or "")
local retailText=GoldCompat.activeTextProfile().sourceFont=="colosseum"

if color and (color[1]+color[2]+color[3])>1.55 then
g.setColor(0,0,0,retailText and ((color[4] or 1)*(0xC0/0xFF)) or 0.44)
if align and width then g.printf(s,x+1,y+1,width,align)
else g.print(s,x+1,y+1) end
end

g.setColor(
color and color[1] or 1,
color and color[2] or 1,
color and color[3] or 1,
color and (color[4] or 1) or 1
)
if align and width then g.printf(s,x,y,width,align)
else g.print(s,x,y) end
end

local function mobileBattleUIEnabled()
local read=GoldCompat and GoldCompat.optionValue
if type(read)=="function" then return read("mobileBattleUI")==true end
return false
end

local function paletteKey(data,species)
local colors=PaletteFX.monPal(data,species)
if not colors then return "none",nil end
local name=PaletteFX.monPalName(data,species) or "MON"
if PaletteFX.usesGbcPack and PaletteFX.usesGbcPack() then
name="redpp:"..name
end
return name,colors
end

local function enginePortrait(game,mon)
if not (game and game.data and mon and mon.species) then return nil end

local def=game.data.pokemon and game.data.pokemon[mon.species]
local vanillaPath=def and def.spriteFront
local path,trueColor=PokemonSprites.path(
game.data,mon.species,"front",{mon=GoldCompat.spriteResolutionMon(mon),kind="battle"}
)

path=path or vanillaPath
if not path then return nil end
if vanillaPath and path~=vanillaPath then trueColor=true end

local palName,colors
if game.data.gen2Palettes then
local okPal,Palettes=pcall(require,"src.world.gen2.Palettes")
colors=okPal and Palettes and Palettes.monColors
and Palettes.monColors(game.data.gen2Palettes,mon.species,GoldCompat.monIsShiny(mon)) or nil
palName="gen2:"..tostring(mon.species)..":"..tostring(GoldCompat.monIsShiny(mon))
else
palName,colors=paletteKey(game.data,mon.species)
end
local key=path..":"..(trueColor and "true" or palName)
local cached=portraitCache[key]
if cached~=nil then return cached or nil end

local image
if trueColor or not colors or not (love.image and love.image.newImageData) then
image=Assets.image(path)
else
local data=Assets.imageData(path)
if data then
data:mapPixel(function(_,_,r,g,b,a)
if a==0 then return r,g,b,a end
local col = r>0.83 and colors[1]
or r>0.5 and colors[2]
or r>0.17 and colors[3]
or colors[4]
return col[1]/255,col[2]/255,col[3]/255,a
end)
image=love.graphics.newImage(data)
end
end

if image and image.setFilter then image:setFilter("nearest","nearest") end
portraitCache[key]=image or false
return image
end

function dramatic.connect()
if dramatic.V then return true end
if not (modRef and modRef.find) then return false end

local handle=modRef.find("DRAMATIC_SHAPE")
local V=handle and handle.exports and handle.exports.lib
if not (V and type(V.require)=="function") then return false end

local okO,OverworldBattle=pcall(V.require,"OverworldBattle")
local okS,Stadium=pcall(V.require,"Stadium")
local okM,StadiumMon=pcall(V.require,"StadiumMon")
local okV,Voxel3D=pcall(V.require,"Voxel3D")
if not (okO and OverworldBattle) then return false end

dramatic.V=V
dramatic.OverworldBattle=OverworldBattle
dramatic.Stadium=(okS and Stadium) or nil
dramatic.StadiumMon=(okM and StadiumMon) or nil
dramatic.Voxel3D=(okV and Voxel3D) or nil
return true
end

local function drawStadiumPortrait(game,mon,x,y,w,h)
if not colosseumIconsEnabled then return false,false end
local img=colosseumIconFrame(game,mon)
if not img or not State.visualCache then return false,false end
return State.visualCache.drawPortrait(img,x,y,w,h)
end

local function visibleBounds(img)
if not img then return nil end
local ok,data=pcall(function() return img:newImageData() end)
if not (ok and data) then return nil end

local w,h=data:getDimensions()
local x0,y0,x1,y1=w,h,-1,-1
for yy=0,h-1 do
for xx=0,w-1 do
local _,_,_,a=data:getPixel(xx,yy)
if a and a>0.03 then
if xx<x0 then x0=xx end
if yy<y0 then y0=yy end
if xx>x1 then x1=xx end
if yy>y1 then y1=yy end
end
end
end
if x1<x0 or y1<y0 then return nil end
return x0,y0,x1-x0+1,y1-y0+1
end

local portraitBounds={}

local function drawSpritePortrait(game,mon,x,y,w,h)

local img=enginePortrait(game,mon)
if not img then return false end

local key=tostring(img)
local b=portraitBounds[key]
if b==nil then
local x0,y0,bw,bh=visibleBounds(img)
b=x0 and {x0,y0,bw,bh} or false
portraitBounds[key]=b
end

local iw,ih=img:getDimensions()
local sx0,sy0,sw,sh=0,0,iw,ih
if b then sx0,sy0,sw,sh=b[1],b[2],b[3],b[4] end

local scale=math.min((w*0.96)/sw,(h*0.96)/sh)
local dx=x+(w-sw*scale)/2
local verticalBias=math.max(2,math.floor(h*0.045+0.5))
local dy=y+(h-sh*scale)/2+verticalBias

local quad=love.graphics.newQuad(sx0,sy0,sw,sh,iw,ih)
love.graphics.setColor(1,1,1,1)
love.graphics.draw(img,quad,dx,dy,0,scale,scale)
return true
end

local function battleParty(battle,side)
if not battle then return nil end

local source=battle.__gen3Source or battle
local core=(source and source.battle) or battle.battle or battle
local function partyValue(...)
for i=1,select("#",...) do
local value=select(i,...)
if type(value)=="table" and #value>0 then return value end
end
end

if side=="enemy" then

local kind=battle.kind or (source and source.kind) or (core and core.kind)
if kind=="wild" or kind=="safari"
or (core and core.wild) or (source and source.wild) or battle.wild then
return nil
end
local enemyParty=partyValue(
battle.enemyParty,
source and source.enemyParty,
core and core.enemyParty,
battle.enemy and battle.enemy.party,
source and source.enemy and source.enemy.party,
core and core.enemy and core.enemy.party,
source and source.enemyTrainer and source.enemyTrainer.party,
core and core.enemyTrainer and core.enemyTrainer.party)
if enemyParty then return enemyParty end

return nil
end

local playerParty=partyValue(
battle.playerParty,battle.party,
source and source.playerParty,source and source.party,
core and core.playerParty,core and core.party,
battle.player and battle.player.party,
source and source.player and source.player.party)
if playerParty then return playerParty end
if battle.game and battle.game.player and type(battle.game.player.party)=="table" then
return battle.game.player.party
end
return nil
end

local function statusText(b)
local s=b and (b.shownStatus or (b.mon and b.mon.status))
if not s or s=="" or s=="OK" then return nil end
return tostring(s):upper()
end

local function colosseumBattleIsWild(battle)
if not battle then return false end
local src=battle.__gen3Source or battle
local core=(src and src.battle) or battle.battle or battle

local kind=battle.kind or (src and src.kind) or (core and core.kind)
if kind=="wild" or kind=="safari" then return true end
if battle.wild~=nil then return battle.wild==true end
if src and src.wild~=nil then return src.wild==true end
if core and core.wild~=nil then return core.wild==true end
return false
end

local function colosseumSpeciesCaught(game,battle,b)
if not colosseumBattleIsWild(battle) then return false end
local mon=b and (b.mon or b.live)
local species=mon and (mon.species or mon.id)
local dex=game and game.save and game.save.pokedex
if species==nil or type(dex)~="table" then return false end

local owned=type(dex.owned)=="table" and dex.owned or nil
local caught=type(dex.caught)=="table" and dex.caught or nil
return (owned and owned[species]) or (caught and caught[species]) or false
end

local function colosseumBattlerTypeNames(game,b)
local mon=b and (b.mon or b) or nil
if not mon then return {} end
local def=game and game.data and game.data.pokemon
and game.data.pokemon[mon.species] or nil
local raw=(b and b.types) or mon.types or (def and def.types)
if type(raw)~="table" or #raw==0 then
raw={
(b and (b.type1 or b.type)) or mon.type1 or (def and def.type1),
(b and b.type2) or mon.type2 or (def and def.type2),
}
end
local out={}
for _,value in ipairs(raw or {}) do
local label=value
if type(value)=="table" then label=value.name or value.id or value.type end
if label~=nil then
label=GoldCompat.normalizeTypeLabel(label,nil)
if label and label~="" and label~="NONE" and label~="NIL" then
local duplicate=false
for _,existing in ipairs(out) do if existing==label then duplicate=true break end end
if not duplicate then out[#out+1]=label end
if #out>=2 then break end
end
end
end
return out
end

local function moveDef(battle,mv)
return battle and battle.data and battle.data.moves and mv
and battle.data.moves[mv.id] or nil
end

local function moveName(battle,mv)
local d=moveDef(battle,mv)
local value=(d and d.name) or GoldCompat.humanizeIdentifier(mv and mv.id)
return tostring(value~="" and value or "—"):upper()
end

local function moveType(battle,mv)
local d=moveDef(battle,mv)
local t=d and (d.type or d.moveType or d.damageType)
return GoldCompat.normalizeTypeLabel(t,"—")
end

local function movePP(battle,mv)
local d=moveDef(battle,mv)
local pp=tonumber(mv and mv.pp) or 0
local max=tonumber(mv and (mv.maxPp or mv.maxPP))
if not max then
local base=tonumber(d and d.pp) or pp
max=base+(tonumber(mv and mv.ppUps) or 0)*math.min(7,math.floor(base/5))
end
return pp,math.max(pp,max)
end

function GoldCompat.cleanBattleText(value)
return (tostring(value or ""):gsub("{[Pp][Rr][Oo][Mm][Pp][Tt]}",""):gsub("{[Dd][Oo][Nn][Ee]}",""))
end

local function messageLinesForBattle(battle)
if not battle then return {} end

if GoldCompat and type(GoldCompat.messagePageFullLines)=="function" then
local ok,lines=pcall(GoldCompat.messagePageFullLines,battle)
if ok and type(lines)=="table" and #lines>0 then
local clean={} for i,line in ipairs(lines)do clean[i]=GoldCompat.cleanBattleText(line) end
return clean
end
end

local direct=battle.message
or (battle.current and battle.current.text)
if direct and tostring(direct)~="" then
local clean=GoldCompat.cleanBattleText(direct)
if TextBox and type(TextBox.strip)=="function" then
clean=TextBox.strip(clean)
else
clean=clean:gsub("{DONE}",""):gsub("{PROMPT}","")
end
local out={}
for line in clean:gmatch("[^\n\v]+") do
out[#out+1]=line
end
if #out==0 then out[1]=clean end
return out
end

local out={}
for _,line in ipairs(battle.shown or {}) do
if type(line)=="string" then
out[#out+1]=GoldCompat.cleanBattleText(line)
elseif type(line)=="table" then
local chars={}
for _,v in ipairs(line) do
if type(v)=="string" then chars[#chars+1]=v end
end
if #chars>0 then out[#out+1]=GoldCompat.cleanBattleText(table.concat(chars)) end
end
end
return out
end

-- Every painter below goes through the shared battle HUD, so a line of battle
-- text, a card or a command box is identical in all three generations.
local function hudContext(game)
return modRef.exports.uiStyle.battleContext(function(mon,x,y,size)
local drawn,owned=drawStadiumPortrait(game,mon,x,y,size,size)
if not drawn and not owned then drawSpritePortrait(game,mon,x,y,size,size) end
end)
end
local function joinLines(lines)
local out={}
for i,line in ipairs(lines or {}) do out[i]=GoldCompat.cleanBattleText(line):gsub("\v","") end
return table.concat(out,"\n")
end
local function drawConsoleMessageLines(lines,waiting,frame,sourceLines)
if type(lines)~="table" or #lines==0 then return false end
local HUD=modRef.exports.battleHUD
local ctx=hudContext(GoldCompat.game)
love.graphics.push("all");love.graphics.origin()
local w,h=love.graphics.getDimensions()
GoldCompat.dialogueRect=HUD.message(ctx,w,h,{text=joinLines(lines),
source=joinLines(type(sourceLines)=="table" and #sourceLines>0 and sourceLines or lines),
waiting=waiting and true or false},ctx.bottomPad(w,h,math.min(w/1280,h/720)))
love.graphics.pop()
return true
end
function GoldCompat.drawCompactGen2DialogueStable(lines,sourceLines,waiting,frame)
love.graphics.push("all");love.graphics.origin()
local w,h=love.graphics.getDimensions()
local ok,rect=pcall(modRef.exports.serviceKit.dialogue,w,h,lines,sourceLines,waiting,frame)
love.graphics.pop()
if not ok then error(rect,0) end
GoldCompat.dialogueRect=type(rect)=="table" and rect or nil
return rect and true or false
end
-- YES/NO and every other short choice docks to the dialogue that asked it.
function GoldCompat.drawSharedChoices(options,index,opts)
opts=opts or {}
if opts.anchor==nil then opts.anchor=GoldCompat.dialogueRect end
love.graphics.push("all");love.graphics.origin()
local w,h=love.graphics.getDimensions()
local ok,rect=pcall(modRef.exports.serviceKit.choices,w,h,options,index,opts.cols,opts)
love.graphics.pop()
if not ok then error(rect,0) end
return rect and true or false
end
function GoldCompat.drawSharedLevelUp(info)
love.graphics.push("all");love.graphics.origin()
local kit=modRef.exports.serviceKit
local w,h=love.graphics.getDimensions()
local ok,err=pcall(kit.levelUp,kit.canvas(w,h),info)
love.graphics.pop()
if not ok then error(err,0) end
return true
end

local function drawBattleView(game,battle,source)
local HUD,view=modRef.exports.battleHUD,GoldCompat.battleView.build(game,battle)
love.graphics.push("all");love.graphics.origin()
local w,h=love.graphics.getDimensions()
local ok,out=pcall(HUD.draw,hudContext(game),w,h,view)
love.graphics.pop()
if not ok then error(out,0) end
GoldCompat.dialogueRect=out.message
GoldCompat.battleView.owned(source,view.mode=="menu")
return true
end
local function drawBattlePresentation(game)
local battle=activeBattle
local source=activeSourceBattle or battle
if not supportedBattle(battle) or not stateExists(game,source) then
activeBattle=nil
activeSourceBattle=nil
return false
end
return drawBattleView(game,battle,source)
end
local function drawSafariPresentation(game,battle,source)
if not battle or not resolvedSafariState(battle) then return false end
return drawBattleView(game,battle,source)
end

local ColosseumUI = {}
ColosseumUI.portraitFrame=colosseumIconFrame

function ColosseumUI.install(mod)
modRef=mod
GoldCompat.battleView=assert(load(assert(mod:read("lib/UI/HandheldBattleView.lua"),
"Missing battle view module"),"@ColosseumUI/lib/UI/HandheldBattleView.lua"))({
name=displayName,status=statusText,shownHP=shownHP,maxHP=maxHP,
exp=function(game,b,battle)
if battle.__gen2 and type(battle.shownExp)=="number" then return clamp(battle.shownExp/64,0,1) end
return GoldCompat.experienceRatio(game and game.data,b.mon,GoldCompat.generation)
end,
types=colosseumBattlerTypeNames,caught=colosseumSpeciesCaught,party=battleParty,
moveName=moveName,moveType=moveType,movePP=movePP,safari=resolvedSafariState,
clean=function(line) return GoldCompat.cleanBattleText(line) end,
fullLines=messageLinesForBattle,
shownLines=function(battle) return GoldCompat.messageLines(battle) end,
})
mod.exports.battleView=GoldCompat.battleView
GoldCompat.installServiceViews(mod)
local doublesSource=assert(mod:read("lib/DoublesUI.lua"),"Missing doubles UI module")
ColosseumUI.doubles=assert(load(doublesSource,"@ColosseumUI/lib/DoublesUI.lua"))({
mod=mod,findCBE=function() return GoldCompat.findLoadedMod("COLOSSEUM_BATTLE_ENVIRONMENTS") end,
font=font,hud=function() return mod.exports.battleHUD end,context=hudContext,
setUIColor=GoldCompat.setUIColor,
displayCompat=assert(load(assert(mod:read("lib/DoublesDisplayCompat.lua"),
"Missing doubles display compatibility module"),"@ColosseumUI/lib/DoublesDisplayCompat.lua"))(),
mobile=mobileBattleUIEnabled,
typeLabel=GoldCompat.normalizeTypeLabel,
types=function(game,row) return colosseumBattlerTypeNames(game,{mon=row.portrait or row,types=row.types}) end,
experience=function(game,mon,generation)
return GoldCompat.experienceRatio(game and game.data,mon,generation or GoldCompat.generation)
end,

party=function(game,state) return GoldCompat.drawColosseumParty(game,state) end,
inkMetrics=function(f,str)

if GoldCompat.activeTextProfile().fontPath==EngineFont.PLAINPIXEL and f.getAscent then
local cap=f:getHeight()*(1501/3822)
local ink=cap+(tostring(str):find("[gjpqy]") and f:getHeight()*(546/3822) or 0)
return ink,f:getAscent()-cap
end
end,
ready=function(game) return GoldCompat.doublesPresentationEnabled() end,
})
mod.exports=mod.exports or {}
mod.exports.doublesUI=ColosseumUI.doubles
dramatic.connect()
if mod and mod.log then
mod.log:info("Colosseum battle UI renderer loaded")
end
end

function ColosseumUI.draw(game,presentationBattle,sourceBattle)
local provider=GoldCompat.findLoadedMod("COLOSSEUM_BATTLE_ENVIRONMENTS")
local boss=provider and provider.exports and provider.exports.bossIntro
if boss and boss.version==1 and boss.active(sourceBattle or presentationBattle) then return true end
if ColosseumUI.doubles and ColosseumUI.doubles.draw(game,sourceBattle or presentationBattle) then return true end
if not supportedBattle(presentationBattle) then return false end
activeBattle=presentationBattle
activeSourceBattle=sourceBattle or presentationBattle
return drawBattlePresentation(game) and true or false
end

function ColosseumUI.drawSafari(game,presentationBattle,sourceBattle)
if not GoldCompat.safariPresentationEnabled() then return false end
if not presentationBattle or not resolvedSafariState(presentationBattle) then
return false
end
local source=sourceBattle or presentationBattle
activeBattle=presentationBattle
activeSourceBattle=source
return drawSafariPresentation(game,presentationBattle,source) and true or false
end

function ColosseumUI.setIconsEnabled(enabled)
colosseumIconsEnabled=enabled~=false
end

function ColosseumUI.drawPortrait(game,mon,x,y,w,h)

return drawStadiumPortrait(game,mon,x,y,w,h)
end

function ColosseumUI.drawDialogue(lines,waiting,frame,sourceLines)
return drawConsoleMessageLines(lines,waiting,frame,sourceLines)
end

function ColosseumUI.supported(battle)
return supportedBattle(battle)
end

return ColosseumUI

end)()

local DexUI = { active=nil, action=nil, entry=nil }

function GoldCompat.isGen2Game(game)
if not game then return GoldCompat.generation=="gen2" end
local data=game.data
return GoldCompat.generation=="gen2"
or (data and (data.gen2MenuGfx or data.gen2Icons or data.gen2Sprites
or data.gen2Pokedex))
or game.generation==2
or tostring(game.version or ""):lower()=="gold"
end

function GoldCompat.isGen2BattleState(state)
return state and state.battle and state.game
and type(state.shownHp)=="table"
and type(state.shownMon)=="table"
end

function GoldCompat.sourceBattleState(battle)
return battle and (battle.__gen3Source or battle) or nil
end

function GoldCompat.goldBattlePhase(state)
local phase=state and state.phase or nil
if phase=="moves" or phase=="choose-forget" then return "moveSelect" end
if phase=="menu" then return "menu" end
if phase=="done" or phase=="submenu" then return phase end

return "messages"
end

function GoldCompat.goldStatus(mon)
if not mon then return nil end
if (mon.hp or 0)<=0 then return "FNT" end
local s=tostring(mon.status or ""):lower()
if s=="" or s=="nil" then return nil end
if s=="poison" or s=="toxic" or s=="psn" then return "PSN" end
if s=="burn" or s=="brn" then return "BRN" end
if s=="freeze" or s=="frz" then return "FRZ" end
if s=="paralyze" or s=="paralysis" or s=="par" then return "PAR" end
if s=="sleep" or s=="slp" then return "SLP" end
return tostring(mon.status):upper()
end

function GoldCompat.presentBattleState(state)
if not GoldCompat.isGen2BattleState(state) then return state end
local core=state.battle or {}
local data=state.game and state.game.data or {}
local shown=state.shownMon or {}
local shownHp=state.shownHp or {}

state.__gen3uiExpDisplayPixels=state.__gen3uiKoExpHold~=nil
and state.__gen3uiKoExpHold or (state.shownExp or 0)

local function side(name)
local live=core[name]
local mon=shown[name] or live
if not mon then return nil end

local gender=(mon and mon.gender) or (live and live.gender)
if gender~="male" and gender~="female" then
local source=live or mon
local def=source and source.species and data.pokemon
and data.pokemon[source.species]
if def and source and source.dvs then
local okMon,Mon=pcall(require,"src.battle.gen2.Mon")
if okMon and Mon and type(Mon.gender)=="function" then
local ok,value=pcall(Mon.gender,def,source.dvs,{
species=source.species, level=source.level,
})
if ok and (value=="male" or value=="female") then gender=value end
end
end
end

return {
mon=mon,
live=live,
gender=gender,
shownHP=shownHp[name] ~= nil and shownHp[name] or mon.hp,
shownStatus=GoldCompat.goldStatus(mon),
curMoves=mon.moves or {},
disabledSlot=state.disabledSlot or state.disabledMoveSlot,
fainted=(mon.hp or 0)<=0,
}
end

local phase=GoldCompat.goldBattlePhase(state)
local proxy={
__gen2=true,
__gen3Source=state,
game=state.game,
data=data,
player=side("player"),
enemy=side("enemy"),
party=core.party,
playerParty=core.party or state.playerParty,
enemyParty=core.enemyParty or state.enemyParty,
wild=core.wild==true,
phase=phase,
menuIndex=state.menuIndex or 1,
choosingForget=state.phase=="choose-forget",
moveIndex=(state.phase=="choose-forget" and state.forgetIndex)
or state.moveIndex or 1,
moveSwapIndex=state.moveSwapIndex,
safari=(type(state.safari)=="table" and state.safari)
or (state.game and state.game.save and type(state.game.save.safari)=="table"
and state.game.save.safari) or nil,
demo=state.tutorial,
frame=state.frame or 0,
showEnemyTrainer=state.showEnemyTrainer,
showPlayerBack=state.showPlayerTrainer,
enemySendingOut=false,
introBalls=false,
introSlide=0,
shownExp=state.__gen3uiExpDisplayPixels
or state.shownExp or 0,
shownLevel=state.shownLevel,
message=state.message,
messageTimer=state.messageTimer or 0,
messagePages=state.messagePages,
current=state.message and {
text=state.message,
done=(state.messageTimer or 0)<=0,
} or nil,
shown={},
msgWaiting=(state.message and (state.messageTimer or 0)<=0) or false,
msgPrompt=(state.phase=="ask-nickname" or state.phase=="ask-forget"
or state.phase=="stop-learning" or state.phase=="ask-shift"),
}
return proxy
end

function GoldCompat.openGoldUISettings(game)
if not (game and game.stack) then return end
local okChrome,Chrome=pcall(require,"src.ui.gen2.Chrome")
if not (okChrome and Chrome) then return end

local state={
game=game,
isOpaque=false,
index=1,
scroll=0,
rows=DexUI.rowsForGame(game),
__gen3uiGoldOverlayKind="ui-settings",
}

function state:update()
local input=self.game and self.game.input
if not input then return end
local count=#self.rows
if input:wasPressed("up") then
self.index=self.index>1 and self.index-1 or count
elseif input:wasPressed("down") then
self.index=self.index<count and self.index+1 or 1
elseif input:wasPressed("a") then
DexUI.activateUIRow(self.game,self.rows[self.index])
elseif input:wasPressed("b") or input:wasPressed("start") then
self.game.stack:pop()
return
end
local visible=7
if self.index<=self.scroll then self.scroll=self.index-1 end
if self.index>self.scroll+visible then self.scroll=self.index-visible end
self.scroll=math.max(0,math.min(self.scroll,math.max(0,count-visible)))
end

function state:draw()

return
end

function state:drawsWidescreen() return false end
function state:wantsFillScale() return false end
function state:drawWidescreen() return end

game.stack:push(state)
end
local spritePortraitResolver = (function()

local PokemonSprites_ = require("src.pokemon.Sprites")
local Assets_ = require("src.render.Assets")
local PaletteFX_ = require("src.render.PaletteFX")

local R = {
mod = nil,
cache = {},
cacheAge = {},
cacheClock = 0,
cacheLimit = 96,
ba = nil,
baV = nil,
baSets = {},
settingCache = setmetatable({}, {__mode="k"}),
}

local function cacheGet(key)
local value=R.cache[key]
if value~=nil then
R.cacheClock=R.cacheClock+1
R.cacheAge[key]=R.cacheClock
end
return value
end

local function cachePut(key,value)
R.cacheClock=R.cacheClock+1
R.cache[key]=value
R.cacheAge[key]=R.cacheClock
local count=0
for _ in pairs(R.cache) do count=count+1 end
while count>R.cacheLimit do
local oldestKey,oldestAge=nil,math.huge
for k,age in pairs(R.cacheAge) do
if age<oldestAge then oldestKey,oldestAge=k,age end
end
if not oldestKey then break end
R.cache[oldestKey]=nil;R.cacheAge[oldestKey]=nil;count=count-1
end
return value
end

local function settingValue(setting)
if not (setting and type(setting.get) == "function") then return nil end
local epoch=GoldCompat.__presentationProviderEpoch or 0
local cached=R.settingCache[setting]
if cached and cached.epoch==epoch then return cached.value end
local ok, value = pcall(setting.get, setting)
value=ok and value or nil
R.settingCache[setting]={epoch=epoch,value=value}
return value
end

local function battleArtsDisplayMode(BA)
local epoch=GoldCompat.__presentationProviderEpoch or 0
if R.displayModeEpoch==epoch and R.displayModeValue~=nil then
return R.displayModeValue
end
local displayMode="default"
if BA and type(BA.displayMode)=="function" then
local okMode,value=pcall(BA.displayMode)
if okMode and value then displayMode=tostring(value) end
end
R.displayModeEpoch=epoch
R.displayModeValue=displayMode
return displayMode
end

local BATTLE_ART_IDS = {
"BATTLE_ART_VOXEL_GEN2",
"BATTLE_ART_VOXEL_FORK",
"DRAMATIC_SHAPE",
}

local function connectBattleArts()
if R.ba and R.baV then return R.ba, R.baV end
local epoch=GoldCompat.__presentationProviderEpoch or 0
if R.baCheckedEpoch==epoch then return nil end
R.baCheckedEpoch=epoch

local mod = R.mod
if not (mod and mod.find) then return nil end

local handle,foundId
for _,id in ipairs(BATTLE_ART_IDS) do
local okHandle,value=pcall(mod.find,id)
if not okHandle then okHandle,value=pcall(mod.find,mod,id) end
if okHandle and value and type(value.exports)=="table" then
handle,foundId=value,id
break
end
end
if not handle then return nil end

local V = handle.exports.lib
local BA = handle.exports.battleArt
if type(BA) ~= "table" and type(V)=="table" and type(V.require)=="function" then
local okBA,value = pcall(V.require, "BattleArt")
if okBA and type(value)=="table" then BA=value end
end
if type(BA) ~= "table" then return nil end

if type(V) ~= "table" then V={} end

R.ba, R.baV, R.baId = BA, V, foundId
return BA, V
end

local function battleArtsSet(V, generation, shiny)
local setKey=tostring(generation)..(shiny and ":shiny" or ":normal")
local cached = R.baSets[setKey]
if cached ~= nil then return cached or nil end
if type(V.data) ~= "function" then
R.baSets[setKey] = false
return nil
end
local dataName="animated_battle_sprites_"..tostring(generation)
..(shiny and "_shiny" or "")
local ok, data = pcall(V.data, dataName)

R.baSets[setKey] = (ok and data) or false
return ok and data or nil
end

local function prepareBattleArtsFrame(BA, data)
if type(BA.prepareData) == "function" then
local displayMode=battleArtsDisplayMode(BA)
local ok, image = pcall(BA.prepareData, data, displayMode)
if ok and image then return image end
end

local ok, image = pcall(love.graphics.newImage, data)
if ok and image and image.setFilter then image:setFilter("nearest","nearest") end
return ok and image or nil
end

local function battleArtsImageData(V, relative)
local owner = V and V.mod
if not (owner and owner.assets and type(owner.assets.path) == "function") then
return nil
end

local okPath, full = pcall(owner.assets.path, owner.assets, relative)
if not (okPath and type(full) == "string") then return nil end
local okData, data = pcall(love.image.newImageData, full)
return okData and data or nil
end

local function battleArtsAnimatedFrame(BA, V, species, generation, mon)
local alias=species
if BA and type(BA.speciesAlias)=="function" then
local ok,value=pcall(BA.speciesAlias,species)
if ok and value~=nil then alias=value end
end
local shiny=false
if BA and type(BA.isShiny)=="function" then
local ok,value=pcall(BA.isShiny,mon)
shiny=ok and value==true or false
end
local set = battleArtsSet(V, generation, shiny)
local def = set and set[tostring(alias or ""):upper()]
def = def and def.front
if not (def and def.image) then return nil end

local displayMode=battleArtsDisplayMode(BA)
local key = "ba:read:" .. tostring(displayMode) .. ":" .. tostring(generation)
.. ":" .. (shiny and "shiny:" or "normal:") .. tostring(alias)
local cached = cacheGet(key)
if cached ~= nil then
return cached or nil
end

local image
local ok = pcall(function()

local sheet = battleArtsImageData(V, def.image)
if not sheet then return end

local sw, sh = sheet:getDimensions()
local x, y, width, height
local cells = def.cells
local autoColumns = tonumber(def.autoColumns)

if cells and cells[1] then
local c = cells[1]
x, y = tonumber(c.x) or 0, tonumber(c.y) or 0
width, height = tonumber(c.width), tonumber(c.height)
elseif autoColumns then
if autoColumns < 1 or autoColumns % 1 ~= 0 or sw % autoColumns ~= 0 then return end
x, y = 0, 0
width, height = sw / autoColumns, sh
else
x, y = 0, 0
width, height = tonumber(def.width), tonumber(def.height)
end

if not (width and height and width >= 1 and height >= 1) then return end
x, y = math.floor(x + 0.5), math.floor(y + 0.5)
width, height = math.floor(width + 0.5), math.floor(height + 0.5)
if x < 0 or y < 0 or x + width > sw or y + height > sh then return end

local frame = love.image.newImageData(width, height)
frame:paste(sheet, 0, 0, x, y, width, height)
image = prepareBattleArtsFrame(BA, frame)
end)

cachePut(key,(ok and image) or false)
return ok and image or nil
end

local function battleArtsPortrait(mon)
local BA, V = connectBattleArts()
if not (BA and mon and mon.species) then return nil end

local mode = settingValue(BA.setting)
if mode == "rom" then return nil end

local owns=true
if type(BA.ownsSpeciesArt)=="function" then
local ok,value=pcall(BA.ownsSpeciesArt)
if ok then owns=value~=false end
elseif type(BA.prefersModded)=="function" then
local ok,value=pcall(BA.prefersModded)
if ok and value then owns=false end
end
if not owns then return nil end

local species=mon.species
local alias=species
if type(BA.speciesAlias)=="function" then
local ok,value=pcall(BA.speciesAlias,species)
if ok and value~=nil then alias=value end
end

local function slug(value)
local name = tostring(value or ""):lower()
name = name:gsub("♀", "-f"):gsub("♂", "-m")
name = name:gsub("['’%.]", "")
name = name:gsub("[^%w]+", "-"):gsub("^-+", ""):gsub("-+$", "")
return name
end
local name = slug(alias)

local function preparedRelative(relative)
local displayMode=battleArtsDisplayMode(BA)
local key = "ba:file:" .. tostring(displayMode) .. ":" .. relative
local cached = cacheGet(key)
if cached ~= nil then return cached or nil end
local data = battleArtsImageData(V, relative)
local image = data and prepareBattleArtsFrame(BA, data) or nil
cachePut(key,image or false)
return image
end

if mode == "static" then

if type(BA.image)=="function" then
local ok,image=pcall(BA.image,species,"front",mon)
if ok and image then return image end
end
return preparedRelative("assets/battle/front-static/" .. name .. ".png")
end

if mode ~= "animated" then return nil end
local generation = settingValue(BA.frontAnimationSetting)
if not tostring(generation or ""):match("^gen[1-5]$") then return nil end

if generation == "gen1" and type(BA.generationFrontImage)=="function" then
local ok,image=pcall(BA.generationFrontImage,species,generation,mon)
if ok and image then return image end
end

local animated=battleArtsAnimatedFrame(BA,V,alias,generation,mon)
if animated then return animated end

if generation=="gen1" then
return preparedRelative("assets/battle/front-animated/gen1/" .. name .. ".png")
end
return nil
end

local function enginePalette(data, species, mon)

if GoldCompat.generation=="gen2" then
local Palettes=GoldCompat.__gen2PalettesModule
if Palettes==nil then
local okPal,value=pcall(require,"src.world.gen2.Palettes")
Palettes=(okPal and value) or false
GoldCompat.__gen2PalettesModule=Palettes
end

local paletteData=data and data.gen2Palettes
local colors=Palettes and type(Palettes.monColors)=="function"
and Palettes.monColors(paletteData,species,GoldCompat.monIsShiny(mon))
or nil
if colors then
return "gen2-native-pal:"..tostring(species)..":"..tostring(GoldCompat.monIsShiny(mon)),colors
end
end

local colors = PaletteFX_.monPal(data, species)
if not colors then return "none", nil end
local name = PaletteFX_.monPalName(data, species) or "MON"
if PaletteFX_.usesGbcPack() then name = "redpp:" .. name end
return name, colors
end

local function stripGen2NativeMatte(imageData)
if GoldCompat.generation ~= "gen2" or not imageData then return imageData end
local iw, ih = imageData:getDimensions()
if not (iw and ih and iw > 0 and ih > 0) then return imageData end

local qx, qy, seen = {}, {}, {}
local head, tail = 1, 0
local function removable(px, py)
local r,g,b,a = imageData:getPixel(px,py)
a = a or 0
if a < 0.08 then return true end
local hi = math.max(r or 0,g or 0,b or 0)
local lo = math.min(r or 0,g or 0,b or 0)

return a > 0.70 and lo > 0.82 and hi - lo < 0.12
end
local function enqueue(px,py)
if px < 0 or py < 0 or px >= iw or py >= ih then return end
local key = py * iw + px + 1
if seen[key] or not removable(px,py) then return end
seen[key] = true
tail = tail + 1
qx[tail], qy[tail] = px, py
end

for px=0,iw-1 do enqueue(px,0); enqueue(px,ih-1) end
for py=1,ih-2 do enqueue(0,py); enqueue(iw-1,py) end
while head <= tail do
local px,py = qx[head],qy[head]
head = head + 1
local r,g,b = imageData:getPixel(px,py)
imageData:setPixel(px,py,r,g,b,0)
enqueue(px-1,py); enqueue(px+1,py)
enqueue(px,py-1); enqueue(px,py+1)
end
return imageData
end

local function enginePortrait(game, mon, kind)
local data = game and game.data
local def = data and data.pokemon and data.pokemon[mon.species]
local vanillaPath = def and def.spriteFront
local path, trueColor = PokemonSprites_.path(
data, mon.species, "front", { mon=GoldCompat.spriteResolutionMon(mon), kind=kind or "battle" })
if not path then return nil end

if vanillaPath and path ~= vanillaPath then
trueColor = true
end

local palName, colors = enginePalette(data, mon.species, mon)
local key = "engine:" .. path .. ":" .. (trueColor and "truecolor" or palName)
local cached = cacheGet(key)
if cached ~= nil then
return cached or nil, trueColor and true or false
end

local image
local nativeGold = GoldCompat.generation == "gen2"
and vanillaPath and path == vanillaPath
and love.image and love.image.newImageData
if nativeGold then

local frame = Assets_.imageData(path)
if frame then
stripGen2NativeMatte(frame)
if not trueColor and colors then
frame:mapPixel(function(_,_,r,g,b,a)
if a == 0 then return r,g,b,a end
local col = r > 0.83 and colors[1]
or r > 0.5 and colors[2]
or r > 0.17 and colors[3]
or colors[4]
return col[1]/255, col[2]/255, col[3]/255, a
end)
end
image = love.graphics.newImage(frame)
end
elseif trueColor or not colors or not (love.image and love.image.newImageData) then
image = Assets_.image(path)
else
local data = Assets_.imageData(path)
if data then
data:mapPixel(function(_,_,r,g,b,a)
if a == 0 then return r,g,b,a end
local col = r > 0.83 and colors[1]
or r > 0.5 and colors[2]
or r > 0.17 and colors[3]
or colors[4]
return col[1]/255, col[2]/255, col[3]/255, a
end)
image = love.graphics.newImage(data)
end
end

if image and image.setFilter then image:setFilter("nearest","nearest") end
cachePut(key,image or false)
return image, trueColor and true or false
end

function R.install(mod)
R.mod = mod
connectBattleArts()
return true
end

function R.resolve(game, mon, kind)
if not (game and game.data and mon and mon.species) then return nil end

local BA = R.ba
local image = battleArtsPortrait(mon)
if image then

local meta
local mode = BA and settingValue(BA.setting)
local generation = BA and settingValue(BA.frontAnimationSetting)
if mode == "animated" and generation == "gen4"
and BA and type(BA.metrics) == "function" then
local okMetrics, metrics = pcall(BA.metrics, image)
if okMetrics and type(metrics) == "table"
and metrics.x0 and metrics.x1 and metrics.y0 and metrics.y1 then
meta = {
x0 = metrics.x0, x1 = metrics.x1,
y0 = metrics.y0, y1 = metrics.y1,
}
end
end
meta = meta or {}

meta.trueColor = true
return image, meta
end

local image,trueColor=enginePortrait(game,mon,kind)
return image, image and {trueColor=trueColor and true or false} or nil
end

return R
end)()

local function clearBattleUIState()
State.activeBattle=nil
State.activeBattleMoveLearn=nil
State.activeBattleMoveParty=nil
State.activeBattleStatBox=nil
end

local function clearPokemonUIState()
State.activeParty=nil
State.activeTMParty=nil
State.activeItemTargetParty=nil
State.activeMoveLearn=nil
State.activeTMPromptFlow=nil

if GoldCompat and type(GoldCompat.releaseStadiumUiActor)=="function" then
GoldCompat.releaseStadiumUiActor("summary")
GoldCompat.releaseStadiumUiActor("pokedex")
end
end

local function clearOverworldMenuState()
State.activeStartMenu=nil
State.activeBagMenu=nil
State.activeBagActionMenu=nil
end

local function clearPCUIState()
if GoldCompat and type(GoldCompat.releaseStadiumUiActor)=="function" then
GoldCompat.releaseStadiumUiActor("pc")
end
end

local UI_TEXT_SCALE = 1.08

local TEXT_PROFILES = {
colosseum = {
id="colosseum", label="COLOSSEUM (GC6E01)",
sourceFont="colosseum", filterMode="linear",
sizeMul=1.00,
},
og = {
id="og", label="OG STYLE",
fontPath=EngineFont.PLAINPIXEL, filterMode="context",
sizeMul=1.00,
},
crisp_large = {
id="crisp_large", label="CRISP & LARGE",
fontPath=EngineFont.PLAINPIXEL, filterMode="nearest",
sizeMul=1.20,
},
smooth_reader = {
id="smooth_reader", label="SMOOTH READER",
fontPath=EngineFont.PLAINPIXEL, filterMode="linear",
sizeMul=1.10,
},
bold_contrast = {
id="bold_contrast", label="BOLD HIGH-CONTRAST",
fontPath=EngineFont.PLAINPIXEL, filterMode="linear",
sizeMul=1.30,
},
system_sans = {
id="system_sans", label="SYSTEM SANS",
fontPath=false, filterMode="linear",
sizeMul=1.05,
},
}
local SCREEN_TOGGLE_SPECS = (...).exports.uiOptions.SCREENS

function GoldCompat.isUiPaletteOption(key)
return key=="uiPrimaryColor" or key=="uiSecondaryColor" or key=="uiBorderColor" or key=="uiBorderStyle"
end

local OPTION_DEFAULTS = (...).exports.uiOptions.defaults

GoldCompat.__strictUiFeatures=GoldCompat.__strictUiFeatures or {
colosseumPokemonMenu=true,
revampedOverworldMenus=true,
revampedPokeMartUI=true,
revampedPokemonPC=true,
revampedPokedex=true,
revampedDialogueBoxes=true,
}
for _,spec in ipairs(SCREEN_TOGGLE_SPECS) do
GoldCompat.__strictUiFeatures[spec.key]=true
end

GoldCompat.__optionValueCache=GoldCompat.__optionValueCache or {}
GoldCompat.__optionValueKnown=GoldCompat.__optionValueKnown or {}
GoldCompat.__optionValueEpoch=GoldCompat.__optionValueEpoch or 0

function GoldCompat.invalidateOptionValue(key,value,known)
if key~=nil then
GoldCompat.__optionValueCache[key]=value
GoldCompat.__optionValueKnown[key]=known~=false
else
GoldCompat.__optionValueCache={}
GoldCompat.__optionValueKnown={}
end
GoldCompat.__optionValueEpoch=(GoldCompat.__optionValueEpoch or 0)+1
if modRef and modRef.exports and modRef.exports.uiStyle then modRef.exports.uiStyle.invalidate() end
GoldCompat.__uiMetricCache=nil
GoldCompat.__finalCanvasCache=nil
GoldCompat.__safeFullCanvasCache=nil
end

local function optionValue(key)
local known=GoldCompat.__optionValueKnown
local cache=GoldCompat.__optionValueCache
if known[key] then return cache[key] end
local value=nil
if modRef and modRef.options and modRef.options.get then
local ok, resolved = pcall(modRef.options.get, modRef.options, key)
if ok and resolved ~= nil then value=resolved end
end
if value==nil then value=OPTION_DEFAULTS[key] end
cache[key]=value
known[key]=true
return value
end

local function featureEnabled(key)
if key~="hideNativeBattleUI"
and GoldCompat.__strictUiFeatures[key]
and optionValue("hideNativeBattleUI")~=false then
return true
end
return optionValue(key) ~= false
end

GoldCompat.optionValue=optionValue

GoldCompat.__fontWidthCache=GoldCompat.__fontWidthCache
or setmetatable({}, {__mode="k"})
function GoldCompat.measureFontWidth(fontObject,text)
if not (fontObject and type(fontObject.getWidth)=="function") then return 0 end
local value=tostring(text or "")
local bucket=GoldCompat.__fontWidthCache[fontObject]
if not bucket then
bucket={values={},count=0}
GoldCompat.__fontWidthCache[fontObject]=bucket
end
local cached=bucket.values[value]
if cached~=nil then return cached end
local width=fontObject:getWidth(value)
if (bucket.count or 0)>=384 then
local oldest=next(bucket.values)
if oldest~=nil then bucket.values[oldest]=nil; bucket.count=bucket.count-1 end
end
bucket.values[value]=width
bucket.count=(bucket.count or 0)+1
return width
end

function GoldCompat.uiColor(role,r,g,b,a)
if type(r)=="table" then a=r[4];b=r[3];g=r[2];r=r[1] end
if State.uiTheme then return State.uiTheme.color(role,r,g,b,a) end
return r,g,b,a==nil and 1 or a
end
function GoldCompat.setUIColor(role,r,g,b,a)
if type(r)=="table" then a=r[4];b=r[3];g=r[2];r=r[1] end
return love.graphics.setColor(GoldCompat.uiColor(role,r,g,b,a))
end

function GoldCompat.battlePresentationEnabled()

return featureEnabled("colosseumBattleUI")
or featureEnabled("hideNativeBattleUI")
end

function GoldCompat.doublesPresentationEnabled()
return featureEnabled("colosseumBattleUI")
end

function GoldCompat.pokemonPresentationEnabled()

return featureEnabled("colosseumPokemonMenu")
end

function GoldCompat.bagPresentationEnabled()
return featureEnabled("revampedOverworldMenus")
and featureEnabled("revampedBagUI")
end

function GoldCompat.strictNativeUiEnabled()

return featureEnabled("hideNativeBattleUI")
end

-- Any plain menu or list a script opens. The title screen keeps its own.
function GoldCompat.genericMenusEnabled(state)
if not (featureEnabled("revampedOverworldMenus") or GoldCompat.strictNativeUiEnabled()) then return false end
local ok,Title=pcall(require,"src.ui.TitleState")
local states=state.game and state.game.stack and state.game.stack.states or {}
for _,open in ipairs(states) do
if ok and getmetatable(open)==Title then return false end
end
return true
end

function GoldCompat.itemPcPresentationEnabled()
return featureEnabled("revampedPokemonPC")
and featureEnabled("revampedItemPCUI")
end

function GoldCompat.moveManagerPresentationEnabled()
return GoldCompat.pokemonPresentationEnabled()
and featureEnabled("revampedMoveManagerUI")
end

function GoldCompat.starterPresentationEnabled()
return GoldCompat.pokemonPresentationEnabled()
and featureEnabled("revampedStarterUI")
end

function GoldCompat.namingPresentationEnabled()
return featureEnabled("revampedNamingUI")
and (featureEnabled("revampedDialogueBoxes")
or featureEnabled("revampedOverworldMenus"))
end

function GoldCompat.evolutionPresentationEnabled()
return GoldCompat.pokemonPresentationEnabled()
and featureEnabled("revampedEvolutionUI")
end

function GoldCompat.heldItemPresentationEnabled()
return GoldCompat.pokemonPresentationEnabled()
and featureEnabled("revampedHeldItemUI")
end

function GoldCompat.serviceFlowPresentationEnabled()
return featureEnabled("revampedServiceMenusUI")
and (featureEnabled("revampedOverworldMenus")
or featureEnabled("revampedDialogueBoxes"))
end

function GoldCompat.clockPresentationEnabled()
return featureEnabled("revampedClockUI")
and (featureEnabled("revampedOverworldMenus")
or featureEnabled("revampedDialogueBoxes"))
end

function GoldCompat.safariPresentationEnabled()
return featureEnabled("revampedSafariUI")
end

function GoldCompat.locationBannerPresentationEnabled()
return featureEnabled("revampedOverworldMenus")
and featureEnabled("revampedLocationBannerUI")
end

function GoldCompat.battlePresentationEnabledFor(battle)
if battle and battle.__colosseumRenderFailed then return false end
local safari=battle and GoldCompat.resolvedSafariState(battle) or nil
if not safari then
local game=(battle and battle.game) or GoldCompat.game
safari=game and game.save and type(game.save.safari)=="table"
and game.save.safari or nil
end
if safari then
return GoldCompat.battlePresentationEnabled()
and GoldCompat.safariPresentationEnabled()
end
return GoldCompat.battlePresentationEnabled()
end

local function battleStateInStack(game)
if not (game and game.stack and game.stack.states) then return nil end
for i=#game.stack.states,1,-1 do
local state=game.stack.states[i]
if getmetatable(state)==BattleState
or state==State.activeBattle
or GoldCompat.isGen2BattleState(state) then
return state
end
end
return nil
end
function GoldCompat.ownsNativeBattleLayer(state)
if not state then return false end
local battle=state
if not (battle.player or battle.enemy or battle.phase) then
local game=state.game or (modRef and modRef.game) or GoldCompat.game
battle=game and battleStateInStack(game) or nil
end
if not battle or battle.__colosseumRenderFailed then return false end
return GoldCompat.battlePresentationEnabledFor(battle) or featureEnabled("hideNativeBattleUI") or false
end

GoldCompat.__shapeHudCompatCache=GoldCompat.__shapeHudCompatCache or {}
GoldCompat.__shapeHudCompatEpoch=GoldCompat.__shapeHudCompatEpoch or {}
function GoldCompat.patchShapeHudCompat(modId,patchFlag,logLabel)
if GoldCompat.generation~="gen1" then return end

local epoch=GoldCompat.__presentationProviderEpoch or 0
local cache=GoldCompat.__shapeHudCompatCache
local checked=GoldCompat.__shapeHudCompatEpoch
local OverworldBattle=cache[patchFlag]
if checked[patchFlag]~=epoch then
checked[patchFlag]=epoch
OverworldBattle=nil
if modRef and modRef.find then
local handle=modRef.find(modId)
local V=handle and handle.exports and handle.exports.lib
if V and type(V.require)=="function" then
local ok,value=pcall(V.require,"OverworldBattle")
if ok and value then OverworldBattle=value end
end
end
cache[patchFlag]=OverworldBattle
end
if not OverworldBattle then return end

local slot="__colosseumUiCompat_"..tostring(patchFlag)
local compat=OverworldBattle[slot]
if type(compat)~="table" then
compat={}
OverworldBattle[slot]=compat
end

local snap=OverworldBattle.snapHUDs
if type(snap)=="function" and snap~=compat.snapWrapper then
local inner=snap
local wrapper=function(battle,shot,...)
if GoldCompat.ownsNativeBattleLayer(battle) then return false end
return inner(battle,shot,...)
end
compat.snapWrapper=wrapper
OverworldBattle.snapHUDs=wrapper
end

local panels=OverworldBattle.drawHudPanels
if type(panels)=="function" and panels~=compat.panelWrapper then
local inner=panels
local wrapper=function(battle,...)
if GoldCompat.ownsNativeBattleLayer(battle) then return end
return inner(battle,...)
end
compat.panelWrapper=wrapper
OverworldBattle.drawHudPanels=wrapper
end

if not compat.logged and modRef.log then
compat.logged=true
modRef.log:info("Colosseum UI: "..logLabel.." battle-HUD compatibility active")
end
end

function GoldCompat.installBattlePredicateGuard(class,name,slot)
if not (type(class)=="table" and type(class[name])=="function") then return false end
local current=class[name]
if current==State[slot] then return false end
local inner=current
local wrapper=function(self,...)
if GoldCompat.ownsNativeBattleLayer(self) then return false end
return inner(self,...)
end
State[slot]=wrapper
class[name]=wrapper
return true
end

function GoldCompat.installGen1HudDrawGuard()
if type(BattleState.drawHUDs)~="function" then return false end
local current=BattleState.drawHUDs
if current==State.__colosseumGen1HudDrawGuard then return false end
local inner=current
local wrapper=function(self,...)
if GoldCompat.ownsNativeBattleLayer(self) then

local g=love.graphics
g.push("all")
g.setScissor(0,0,0,0)
local ok,result=pcall(inner,self,...)
g.pop()
if not ok then error(result) end
return result
end
return inner(self,...)
end
State.__colosseumGen1HudDrawGuard=wrapper
BattleState.drawHUDs=wrapper
return true
end

function GoldCompat.installBattleUiFirewall()

if GoldCompat.generation=="gen1" then
GoldCompat.installBattlePredicateGuard(BattleState,"bottomUIVisible",
"__colosseumGen1BottomPredicate")
GoldCompat.installBattlePredicateGuard(BattleState,"statusHUDVisible",
"__colosseumGen1StatusPredicate")
GoldCompat.installGen1HudDrawGuard()

GoldCompat.patchShapeHudCompat(
"DRAMALESS_SHAPE","dramaless","Dramaless Shape")
GoldCompat.patchShapeHudCompat(
"DRAMATIC_SHAPE","dramatic","Dramatic Shape 1.8")
else
local okGold,GoldBattleState=pcall(require,"src.ui.gen2.BattleState")
if okGold and type(GoldBattleState)=="table" then
GoldCompat.installBattlePredicateGuard(GoldBattleState,"bottomUIVisible",
"__colosseumGen2BottomPredicate")
GoldCompat.installBattlePredicateGuard(GoldBattleState,"statusHUDVisible",
"__colosseumGen2StatusPredicate")
end
end
end

function GoldCompat.colosseumPartyGridIndex(index,count,direction)
if count<1 then return 1 end
index=math.max(1,math.min(tonumber(index) or 1,count))
local row=math.floor((index-1)/2)
local col=(index-1)%2

if direction=="left" or direction=="right" then
local other=row*2+(1-col)+1
return other<=count and other or index
end

local step=direction=="up" and -1 or direction=="down" and 1
if not step then return index end
local rows=math.ceil(count/2)
for offset=1,rows do
local other=((row+step*offset)%rows)*2+col+1
if other<=count then return other end
end
return index
end

function GoldCompat.uiMetrics()
local epoch=GoldCompat.__optionValueEpoch or 0
local cached=GoldCompat.__uiMetricCache
if cached and cached.epoch==epoch then return cached end

local profileId=tostring(optionValue("uiTextProfile") or "colosseum")
local profile=TEXT_PROFILES[profileId] or TEXT_PROFILES.colosseum
local textSize=tostring(optionValue("uiTextSize") or "normal")
local textBase=1.00
if textSize=="small" then textBase=0.90
elseif textSize=="large" then textBase=1.12
elseif textSize=="x-large" then textBase=1.24 end

local style=modRef.exports.uiStyle
local weight,boxScale=style.textWeight(),style.boxScale()

cached={epoch=epoch,profile=profile,textScale=textBase*profile.sizeMul,
textWeight=weight,boxScale=boxScale}
GoldCompat.__uiMetricCache=cached
return cached
end

function GoldCompat.activeTextProfile()
return GoldCompat.uiMetrics().profile
end

function GoldCompat.userTextScale()
return GoldCompat.uiMetrics().textScale
end

function GoldCompat.userTextWeight()
return GoldCompat.uiMetrics().textWeight
end

function GoldCompat.userBoxScale()
return GoldCompat.uiMetrics().boxScale
end

function GoldCompat.dialogueLayoutScale()
local textScale=GoldCompat.userTextScale()
local boxScale=GoldCompat.userBoxScale()
local textGrowth=math.max(0,textScale-1)

local heightScale=math.max(boxScale,1+textGrowth*1.85)
local widthScale=math.max(1,boxScale)*(1+textGrowth*0.28)
return widthScale,heightScale
end

function DexUI.rowsForGame()
return modRef.exports.uiOptions.rows(GoldCompat.generation=="gen2" and 2 or 1)
end

local LEGACY_UI_MOD_ID="colosseum_ui_overhaul"
function GoldCompat.migrateLegacyModOptions(game)
if GoldCompat.__legacyOptionsMigrated then return end
game=game or (modRef and modRef.game)
local newId=modRef and modRef.id
local loader=game and game.mods
if not (newId and newId~=LEGACY_UI_MOD_ID and loader) then return end
GoldCompat.__legacyOptionsMigrated=true
pcall(function()
loader.modOptions=loader.modOptions or {}
local legacy=loader.modOptions[LEGACY_UI_MOD_ID]
if type(legacy)=="table" and next(legacy)~=nil and loader.modOptions[newId]==nil then
loader.modOptions[newId]=legacy
end
local SaveData=require("src.core.SaveData")
local fs=loader.fs
if not (fs and fs.write) then return end
local opts=SaveData.loadOptions(fs)
opts.modOptions=opts.modOptions or {}
local legacyOnDisk=opts.modOptions[LEGACY_UI_MOD_ID]
local currentOnDisk=opts.modOptions[newId]
if type(legacyOnDisk)=="table" and next(legacyOnDisk)~=nil
and (currentOnDisk==nil or next(currentOnDisk)==nil) then
opts.modOptions[newId]=legacyOnDisk
SaveData.saveOptions(opts,fs)
end
end)
end

function DexUI.setOption(game,key,value)
local loader=game and game.mods
if not loader then return false end
GoldCompat.migrateLegacyModOptions(game)

local modId=(modRef and modRef.id) or LEGACY_UI_MOD_ID
loader.modOptions=loader.modOptions or {}
local bucket=loader.modOptions[modId]
if not bucket then
bucket={}
loader.modOptions[modId]=bucket
end
bucket[key]=value
GoldCompat.invalidateOptionValue(key,value,true)

local okSave=pcall(function()
local SaveData=require("src.core.SaveData")
local fs=loader.fs
if not (fs and fs.write) then return end
local opts=SaveData.loadOptions(fs)
opts.modOptions=opts.modOptions or {}
opts.modOptions[modId]=opts.modOptions[modId] or {}
opts.modOptions[modId][key]=value
SaveData.saveOptions(opts,fs)
end)

pcall(function()
if loader.events and loader.events.emit then
loader.events:emit("mod.options_changed",
{mod=modId,key=key,value=value})
end
end)

return okSave or true
end

function DexUI.optionDisplay(row)
return modRef.exports.uiOptions.show(row,optionValue(row.key))
end

function DexUI.activateUIRow(game,row)
if not row then return end
DexUI.setOption(game,row.key,modRef.exports.uiOptions.next(row,optionValue(row.key)))
end

local function bagStateForMenu(game)
if not (game and game.stack and game.stack.states) then return nil end
for i=#game.stack.states,1,-1 do
local state = game.stack.states[i]
if state and state.__gen3uiBag then
return state
end
end
return nil
end

local function stateExistsInStack(game, target)
if not (game and game.stack and game.stack.states and target) then return false end
for _,state in ipairs(game.stack.states) do
if state == target then return true end
end
return false
end

function GoldCompat.dialoguePresentationEnabled(state)
if state and state.__colosseumRenderFailed then return false end
if featureEnabled("revampedDialogueBoxes") then return true end
local game=state and state.game
local battle=game and battleStateInStack(game)
return battle and GoldCompat.battlePresentationEnabledFor(battle) or false
end

function GoldCompat.inheritBattleSurfaceFlag(state,methodName)
local game=(state and state.game) or (modRef and modRef.game) or GoldCompat.game
local battle=battleStateInStack(game)
if not battle or battle==state then return nil end
local fn=battle[methodName]
if type(fn)=="function" then
local ok,value=pcall(fn,battle)
if ok then return value==true end
end

if GoldCompat.isGen2BattleState(battle) then return true end
return nil
end

function GoldCompat.drawBattleWidescreenUnderOverlay(state,winW,winH)
if GoldCompat.generation~="gen2" then return false end
local game=(state and state.game) or (modRef and modRef.game) or GoldCompat.game
local battle=battleStateInStack(game)
if not battle or battle==state or type(battle.drawWidescreen)~="function" then
return false
end
local ok,err=pcall(battle.drawWidescreen,battle,winW,winH)
if not ok then
if modRef and modRef.log then
pcall(function()
GoldCompat.uiLog("error","Colosseum UI: Gen II battle widescreen proxy failed: "
..tostring(err))
end)
end
return false
end
return true
end

function GoldCompat.uiOwnsBattleOverlayState(state)
if not state or state.__gen3uiDisableBattleSurfaceProxy then return false end

if state.__gen3uiBattleOverlay or state.__gen3uiGoldOverlayKind
or state.__colosseumFlowKind then return true end

if state.__gen3uiBag or state.__gen3uiBagAction
or state.__gen3uiColosseumParty or state.__gen3uiColosseumSummary
or state.__gen3uiItemTarget or state.__gen3uiKeepTMBackground
or state.__gen3uiPPMovePicker or state.__gen3uiBattleMoveParty
or state.__gen3uiGoldBattleMoveParty or state.__gen3uiPPMoveParty
or state.__gen3uiPPParty or state.__gen3uiLevelUpBox
or state.__colosseumCaughtNaming or state.__colosseumGiftNaming then
return true
end

if GoldCompat.isDialogueTextState and GoldCompat.isDialogueTextState(state)
and GoldCompat.dialoguePresentationEnabled(state) then return true end
if GoldCompat.isDialogueChoiceState
and GoldCompat.isDialogueChoiceState(state)
and GoldCompat.dialoguePresentationEnabled(state) then return true end

return state==State.activeBattleMoveLearn
or state==State.activeBattleMoveParty
or state==State.activeBattleStatBox
or state==State.activeItemTargetParty
or state==State.activeTMParty
end

function GoldCompat.isBattleWidescreenOverlay(state)
if GoldCompat.generation~="gen2" or not state then return false end
local game=state.game or (modRef and modRef.game) or GoldCompat.game
local battle=battleStateInStack(game)
if not battle or battle==state then return false end

return state.isOpaque~=true and GoldCompat.uiOwnsBattleOverlayState(state)
end

function GoldCompat.stateAboveBattle(state)
if GoldCompat.generation~="gen2" or not state then return false,nil end
local game=state.game or (modRef and modRef.game) or GoldCompat.game
local states=game and game.stack and game.stack.states
if type(states)~="table" then return false,nil end
local battleIndex,stateIndex,battle=nil,nil,nil
for i=#states,1,-1 do
local st=states[i]
if st==state and not stateIndex then stateIndex=i end
if not battleIndex and (getmetatable(st)==BattleState
or st==State.activeBattle or GoldCompat.isGen2BattleState(st)) then
battleIndex=i
battle=st
end
end
return battleIndex~=nil and stateIndex~=nil and stateIndex>battleIndex,battle
end

function GoldCompat.installBattleSurfaceProxy(state)
if GoldCompat.generation~="gen2" or type(state)~="table"
or state.__gen3uiBattleSurfaceProxy then return false end
local above,battle=GoldCompat.stateAboveBattle(state)
if not above or not battle or state.isOpaque==true
or not GoldCompat.uiOwnsBattleOverlayState(state) then return false end

local originalDraws=state.drawsWidescreen
local originalDrawWide=state.drawWidescreen
local originalFill=state.wantsFillScale
state.__gen3uiBattleSurfaceProxy=true
state.__gen3uiBattleSurfaceOriginalDraws=originalDraws
state.__gen3uiBattleSurfaceOriginalDrawWide=originalDrawWide
state.__gen3uiBattleSurfaceOriginalFill=originalFill

state.drawsWidescreen=function(self,...)
if GoldCompat.isBattleWidescreenOverlay(self) then return true end
if type(originalDraws)=="function" then return originalDraws(self,...) end
return false
end
state.wantsFillScale=function(self,...)
if GoldCompat.isBattleWidescreenOverlay(self) then
local inherited=GoldCompat.inheritBattleSurfaceFlag(self,"wantsFillScale")
if inherited~=nil then return inherited end
return true
end
if type(originalFill)=="function" then return originalFill(self,...) end
return false
end
state.drawWidescreen=function(self,winW,winH,...)
if GoldCompat.isBattleWidescreenOverlay(self) then
if GoldCompat.drawBattleWidescreenUnderOverlay(self,winW,winH) then return end
end
if type(originalDrawWide)=="function" then
return originalDrawWide(self,winW,winH,...)
end
end
return true
end

local function makeBattleMovePartyState(game,moveMenu)
if not (game and moveMenu and moveMenu.mon) then return nil end

local party=(game.save and game.save.party) or {}
local selected=1
for i,mon in ipairs(party) do
if mon==moveMenu.mon then
selected=i
break
end
end

local state={
game=game,
party=party,
index=selected,
selected=selected,
blink=0,
keepOpen=true,
__gen3uiBattleMoveParty=true,
}

function state:bottomMessage()
return "Choose a move to replace."
end

return state
end

local function makeGoldBattleMovePartyState(game,battleState)
local learn=battleState and battleState.pendingLearn
local battle=battleState and battleState.battle
local party=(battle and battle.party) or (game.save and game.save.party) or {}
local index=learn and tonumber(learn.index) or 1
index=math.max(1,math.min(index,math.max(1,#party)))
local mon=party[index]
if not (learn and mon) then return nil,nil end

local adapter={
game=game,
mon=mon,

newMoveId=type(learn.move)=="table"
and (learn.move.id or learn.move.moveId or learn.move.move)
or learn.move,
index=math.max(1,tonumber(battleState.forgetIndex) or 1),
selecting=true,
__goldBattleState=battleState,
}
local state={
game=game,party=party,index=index,selected=index,blink=0,keepOpen=true,
__gen3uiBattleMoveParty=true,
__gen3uiGoldBattleMoveParty=true,
}
function state:bottomMessage() return "Choose a move to replace." end
return state,adapter
end

local function drawBattleMoveLearnFinal(battle,moveMenu)
local partyState=State.activeBattleMoveParty
if not (partyState and partyState.game) then return false end
return GoldCompat.drawGoldPartyMenu(partyState,
love.graphics.getWidth(),love.graphics.getHeight())
end

local function shopMenuLabel(item)
return tostring(item and item.label or ""):upper()
end

local function shopMainItems(items)
if type(items)~="table" or #items~=3 then return false end
return shopMenuLabel(items[1])=="BUY"
and shopMenuLabel(items[2])=="SELL"
and shopMenuLabel(items[3])=="QUIT"
end

local function pcMenuLabel(item)
return tostring(item and item.label or ""):upper()
end

local function pcAccessItems(items)
if type(items)~="table" or #items<2 then return false end
local hits=0
for _,item in ipairs(items) do
local label=pcMenuLabel(item)
if label:find("PC",1,true) or label=="LOG OFF" then hits=hits+1 end
end
return hits>=2 and pcMenuLabel(items[#items])=="LOG OFF"
end

local function pcMainItems(items)
if type(items)~="table" or #items<4 then return false end
local labels={}
for i,item in ipairs(items) do labels[i]=pcMenuLabel(item) end
return labels[1]:find("WITHDRAW",1,true)
and labels[2]:find("DEPOSIT",1,true)
and labels[3]:find("RELEASE",1,true)
and labels[4]:find("CHANGE BOX",1,true)
end

local function pcActionItems(items)
if type(items)~="table" or #items<3 then return false end
local a=pcMenuLabel(items[1])
return (a=="WITHDRAW" or a=="DEPOSIT")
and pcMenuLabel(items[2])=="STATS"
and pcMenuLabel(items[3])=="CANCEL"
end

local function pcItemRootItems(items)
if type(items)~="table" or #items<4 then return false end
local labels={}
for i,item in ipairs(items) do labels[i]=pcMenuLabel(item) end
if labels[1]~="WITHDRAW ITEM" or labels[2]~="DEPOSIT ITEM"
or labels[3]~="TOSS ITEM" then return false end
local last=labels[#labels]
return last=="LOG OFF" or last=="TURN OFF"
end

function GoldCompat.pcItemListTitle(title)
local t=tostring(title or ""):upper()
return t=="WITHDRAW ITEM" or t=="DEPOSIT ITEM" or t=="TOSS ITEM"
end

function GoldCompat.pcListTitle(title)
local t=tostring(title or ""):upper()
if t=="PARTY (DEPOSIT)" or t=="CHANGE BOX" then return true end
if t:match("^BOX %d+ %(WITHDRAW%)$") then return true end
if t:match("^BOX %d+ %(RELEASE%)$") then return true end
return false
end

local function isPCOwnedState(state)
if not state then return false end

local goldKind=tostring(state.__gen3uiGoldOverlayKind or "")
return state.__gen3uiPCAccess
or state.__gen3uiPCMain
or state.__gen3uiPCList
or state.__gen3uiPCAction
or state.__gen3uiPCItemRoot
or state.__gen3uiPCItemList
or goldKind=="pc-root"
or goldKind=="pc-box"
or goldKind=="pc-item"
or goldKind=="centerpc"
end

function GoldCompat.supportedOverworldMenuState(state)
if not state then return false end

if state.__gen3uiStart then return true end
if state.__gen3uiHangingOptions then return true end
if state.__gen3uiHangingMods then return true end
if state.__gen3uiHangingTrainer then return true end
if getmetatable(state)==BagMenu then return true end
if getmetatable(state)==PartyMenu then return true end
if getmetatable(state)==MoveLearnMenu then return true end
if state.__gen3uiPokedex then return true end
if state.__gen3uiPokedexAction then return true end
if state.__gen3uiDexEntry then return true end

if state.__gen3uiBagAction or state.__gen3uiBag then return true end
if isPCOwnedState(state) then return true end
if state.__gen3uiShopMain or state.__gen3uiShopList
or state.__gen3uiShopQuantity then return true end

return false
end

local function canIntegrateMoveLearn(game, moveMenu)
if not GoldCompat.pokemonPresentationEnabled() then return false end
if not (State.activeTMParty and moveMenu and moveMenu.mon) then return false end
if not stateExistsInStack(game, State.activeTMParty) then return false end

local party = State.activeTMParty.party or (game.save and game.save.party) or {}
local selected = math.max(1, math.min(State.activeTMParty.index or 1, #party))
return party[selected] == moveMenu.mon
end

local function installVerifiedOptions(mod)
modRef = mod

mod.options:define(mod.exports.uiOptions.schema())

if mod.log then
mod.log:info("Colosseum Inspired UI Overhaul: options registered")
end
end

local fonts = {}
local vanillaTextPatched = false
local overworldUIPatched = false
local overworldFonts = {}
local partyRenderOX, partyRenderOY, partyRenderScale = 0, 0, 1

local function clamp(v, lo, hi)
if v < lo then return lo end
if v > hi then return hi end
return v
end

local function shownHP(b)
if not b then return 0 end
return math.max(0, math.floor(b.shownHP or (b.mon and b.mon.hp) or 0))
end

local function maxHP(b)
return math.max(1, math.floor(
(b and b.mon and (b.mon.maxHp
or (b.mon.stats and b.mon.stats.hp))) or 1
))
end

local function expRatio(battle, battler)
local mon = battler and battler.mon
if not (battle and battle.data and mon) then return 0 end

if battle.__gen2 and battler==battle.player
and type(battle.shownExp)=="number" then
return battle.shownExp/64
end
return GoldCompat.experienceRatio(battle.data,mon,
(battle.__gen2 or GoldCompat.generation=="gen2") and "gen2" or "gen1")
end

local function battleInStack(game, battle)
battle=GoldCompat.sourceBattleState(battle)
if not (game and game.stack and game.stack.states and battle) then return false end
for _, state in ipairs(game.stack.states) do
if state == battle then return true end
end
return false
end

local function topState(game)
if not (game and game.stack) then return nil end
if game.stack.top then
local ok,state=pcall(game.stack.top,game.stack)
if ok and state then return state end
end
local states=game.stack.states
return states and states[#states] or nil
end

function GoldCompat.namingScreenOwnsForeground(game)
local top=topState(game)
if not top then return false end

return getmetatable(top)==NamingScreen
or top.screenId=="NamingScreen"
or top.screenId=="naming"
end

local function battleOwnsForeground(game, battle)
battle=GoldCompat.sourceBattleState(battle)
if not (game and game.stack and battle) then return false end
local top = game.stack.top and game.stack:top()
or (game.stack.states and game.stack.states[#game.stack.states])
return top == battle
end

local function statusText(battle, battler)
if not battler or not battler.shownStatus then return nil end
if battle and battle.statusLabel then
local ok, label = pcall(battle.statusLabel, battle,
{ status = battler.shownStatus })
if ok and label and label ~= "" then return tostring(label):upper() end
end
return tostring(battler.shownStatus):upper()
end

local function hpColor(ratio)
if ratio > 0.50 then return 0.24, 0.79, 0.42, 1 end
if ratio > 0.20 then return 0.94, 0.68, 0.09, 1 end
return 0.88, 0.17, 0.12, 1
end

local function runDrawInvisible(fn, self, ...)

local g=love.graphics
g.push("all")
g.setScissor(0,0,0,0)
local ok,result=pcall(fn,self,...)
g.pop()
if not ok then error(result) end
return result
end

local function patchVanillaTextDrawing()

if vanillaTextPatched then return end
vanillaTextPatched=true
GoldCompat.installBattleUiFirewall()
end

local function font(size)
local profile=GoldCompat.activeTextProfile()
size = math.max(4, math.floor(size + 0.5))

local filter=(profile.filterMode=="context") and "linear" or profile.filterMode
local cacheKey=profile.id..":"..filter..":"..size
if fonts[cacheKey] then return fonts[cacheKey] end

local ok, f
if profile.sourceFont=="colosseum" then
local service=modRef and modRef.exports and modRef.exports.colosseumFont
if service and type(service.font)=="function" then
ok, f = pcall(service.font, size, filter)
end
if not ok or not f then
ok, f = pcall(love.graphics.newFont, EngineFont.PLAINPIXEL, size, "normal")
end
elseif profile.fontPath then
ok, f = pcall(love.graphics.newFont, profile.fontPath, size, "normal")
if ok then GoldCompat.borrowSigns(f,size) end
else

ok, f = pcall(love.graphics.newFont, size)
end
if not ok or not f then
local fallback = love.graphics.getFont()
fonts[cacheKey] = fallback
return fallback
end

if f.setFilter then pcall(f.setFilter, f, filter, filter) end
if not (profile.sourceFont=="colosseum" and ok and modRef.exports.colosseumFont) then modRef.exports.uiStyle.adopt(f,size) end
fonts[cacheKey] = f
return f
end

local function printText(text, x, y, size, color, align, width)
local g = love.graphics
local scaledSize=math.max(4,(tonumber(size) or 4)*UI_TEXT_SCALE*GoldCompat.userTextScale())
local f = font(scaledSize)
local old = g.getFont()
g.setFont(f)

text = tostring(text or "")
color = color or {0.11,0.12,0.11,1}
local retailText=GoldCompat.activeTextProfile().sourceFont=="colosseum"
local shadow = {0.14,0.16,0.13,0.24}
local bold,ink=modRef.exports.uiStyle.textWeight(scaledSize)

if retailText then
shadow={0,0,0,(color[4] or 1)*(0xC0/0xFF)}
end

if width then
g.setColor(shadow)
g.printf(text, x+1, y+1, width, align or "left")
g.setColor(color)
g.printf(text, x, y, width, align or "left")
if bold>0 then g.setColor(color[1],color[2],color[3],(color[4] or 1)*ink);g.printf(text, x+bold, y, width, align or "left") end
else
g.setColor(shadow)
g.print(text, x+1, y+1)
g.setColor(color)
g.print(text, x, y)
if bold>0 then g.setColor(color[1],color[2],color[3],(color[4] or 1)*ink);g.print(text, x+bold, y) end
end

if old then g.setFont(old) end
g.setColor(1,1,1,1)
end

local function fittedDialogueMetrics(lines, preferred, minimum, maxWidth, maxHeight)
local size=math.max(minimum or 4,preferred or 4)
local floorSize=math.max(4,minimum or 4)
local visible=math.max(1,#(lines or {}))

while size > floorSize do
local f=font(size*UI_TEXT_SCALE*GoldCompat.userTextScale())
local fitsWidth=true
for i=1,visible do
if GoldCompat.measureFontWidth(f,lines[i]) + 4 > maxWidth then
fitsWidth=false
break
end
end

local glyphH=f:getHeight()
local lineH=math.ceil(glyphH*1.10)
local blockH=glyphH + math.max(0,visible-1)*lineH

if fitsWidth and blockH <= maxHeight then
return size,glyphH,lineH,blockH
end
size=size-1
end

local f=font(floorSize*UI_TEXT_SCALE*GoldCompat.userTextScale())
local glyphH=f:getHeight()
local lineH=math.ceil(glyphH*1.08)
local blockH=glyphH + math.max(0,visible-1)*lineH
return floorSize,glyphH,lineH,blockH
end

local function splitBattleMessageText(text)
text=GoldCompat.cleanBattleText(text)

if TextBox and type(TextBox.strip)=="function" then
text=TextBox.strip(text)
else
text=text:gsub("{DONE}",""):gsub("{PROMPT}","")
end
local out={}
local pos=1
while true do
local s,e=text:find("[\n\v]",pos)
if not s then
out[#out+1]=text:sub(pos)
break
end
out[#out+1]=text:sub(pos,s-1)
pos=e+1
end
return out
end

function GoldCompat.revealedGlyphText(source, count)
source=tostring(source or "")
count=math.max(0,tonumber(count) or 0)
if count==0 then return "" end

local spans=EngineFont.split(source)
if count>=#spans then return source end
local last=spans[count]
return last and source:sub(1,last.to) or ""
end

local function messageLines(battle)
if battle and battle.__gen2 then
local msg=tostring(battle.message or
(battle.current and battle.current.text) or "")
msg=GoldCompat.cleanBattleText(msg)
if TextBox and type(TextBox.strip)=="function" then msg=TextBox.strip(msg) end
if msg=="" then return battle.__gen3VisibleMessageLines or {} end
local out={}
for line in msg:gmatch("[^\n\v]+") do out[#out+1]=line end
if #out==0 then out[1]=msg end
battle.__gen3VisibleMessageLines=out
battle.__gen3FullMessageLines=out
return out
end

local shown=battle and battle.shown or nil
local source=battle and battle.current and battle.current.text or nil

if shown and source and #shown>0 then
local sourceLines=splitBattleMessageText(source)
local lineIndex=math.max(1,tonumber(battle.lineIndex) or 1)
local firstSource=math.max(1,lineIndex-#shown+1)
local out={}

local pageComplete =
battle.msgWaiting
or battle.msgPrompt
or battle.msgHold
or (battle.current and battle.current.done)

for visibleIndex,codes in ipairs(shown) do
local sourceIndex=firstSource+visibleIndex-1
local full=sourceLines[sourceIndex] or ""

out[#out+1]=GoldCompat.revealedGlyphText(full,#(codes or {}))
end

battle.__gen3VisibleMessageLines=out
return out
end

return (battle and battle.__gen3VisibleMessageLines) or {}
end

GoldCompat.messageLines=messageLines
function GoldCompat.messagePageFullLines(battle)
if battle and battle.__gen2 then
return messageLines(battle)
end
local source=battle and battle.current and battle.current.text or nil
local shown=battle and battle.shown or nil
if not source or not shown or #shown==0 then
return battle and battle.__gen3FullMessageLines or {}
end

local sourceLines=splitBattleMessageText(source)
local lineIndex=math.max(1,tonumber(battle.lineIndex) or 1)
local firstSource=math.max(1,lineIndex-#shown+1)
local out={}
for i=1,#shown do
out[#out+1]=sourceLines[firstSource+i-1] or ""
end

battle.__gen3FullMessageLines=out
return out
end

local function wrapCompletedBattleLines(sourceLines,size,maxWidth)
local f=font(size*UI_TEXT_SCALE*GoldCompat.userTextScale())
local out={}

for _,line in ipairs(sourceLines or {}) do
line=tostring(line or "")
local _,wrapped=f:getWrap(line,math.max(1,maxWidth))
if type(wrapped)=="table" and #wrapped>0 then
for _,part in ipairs(wrapped) do
out[#out+1]=part
end
else
out[#out+1]=line
end
end

if #out==0 then out[1]="" end
return out
end

function GoldCompat.fittedCompletedDialogue(sourceLines,preferred,minimum,maxWidth,maxHeight)
local size=math.max(minimum or 4,preferred or 4)
local floorSize=math.max(4,(minimum or 4)*0.88)

while size>floorSize do
local wrapped=wrapCompletedBattleLines(sourceLines,size,maxWidth)
local f=font(size*UI_TEXT_SCALE*GoldCompat.userTextScale())
local glyphH=f:getHeight()
local lineH=math.ceil(glyphH*1.10)
local visible=math.min(2,#wrapped)
local blockH=glyphH + math.max(0,visible-1)*lineH

if #wrapped<=2 and blockH<=maxHeight then
return size,glyphH,lineH,blockH,wrapped
end
size=size-1
end

local wrapped=wrapCompletedBattleLines(sourceLines,floorSize,maxWidth)
local f=font(floorSize*UI_TEXT_SCALE*GoldCompat.userTextScale())
local glyphH=f:getHeight()
local lineH=math.ceil(glyphH*1.08)
local visible=math.min(2,#wrapped)
local blockH=glyphH + math.max(0,visible-1)*lineH
return floorSize,glyphH,lineH,blockH,wrapped
end

local function displayName(battler)
local raw = battler and (
battler.name
or (battler.mon and battler.mon.nickname)
or (battler.mon and battler.mon.name)
)
return tostring(raw or "POKEMON")
end

local function roundedRect(mode, x, y, w, h, r)
love.graphics.rectangle(mode, x, y, w, h, r, r)
end

local UI_BORDER_COLORS = {
gold = {0.72,0.58,0.30,1},
red = {0.78,0.18,0.16,1},
orange = {0.90,0.43,0.12,1},
yellow = {0.88,0.72,0.14,1},
green = {0.19,0.62,0.30,1},
cyan = {0.14,0.65,0.70,1},
blue = {0.18,0.42,0.78,1},
purple = {0.48,0.27,0.68,1},
pink = {0.82,0.37,0.57,1},
brown = {0.47,0.30,0.17,1},
gray = {0.46,0.47,0.45,1},
white = {0.91,0.91,0.87,1},
black = {0.08,0.08,0.07,1},
}

function GoldCompat.currentBorderColor()
return UI_BORDER_COLORS[optionValue("uiBorderColor")] or UI_BORDER_COLORS.gold
end

local function setCurrentBorderColor(alpha)
local c = GoldCompat.currentBorderColor()
love.graphics.setColor(c[1],c[2],c[3],alpha or 1)
end

function GoldCompat.currentBorderStyle()
return optionValue("uiBorderStyle") or "classic"
end

local function borderLine(x,y,w,h,r)
if r and r > 0 then
roundedRect("line",x,y,w,h,r)
else
love.graphics.rectangle("line",x,y,w,h)
end
end

local function drawUnifiedBorder(x,y,w,h,r)
local g = love.graphics
local style = GoldCompat.currentBorderStyle()
r = r or 0
setCurrentBorderColor(1)
g.setLineWidth(1)

if style == "minimal" then
g.line(x+3,y+h-3,x+w-3,y+h-3)

elseif style == "double" then
borderLine(x+2,y+2,w-4,h-4,math.max(0,r-1))
borderLine(x+4,y+4,w-8,h-8,math.max(0,r-2))

elseif style == "bold" then
g.setLineWidth(3)
borderLine(x+3,y+3,w-6,h-6,math.max(0,r-2))

elseif style == "dashed" then
for xx=x+3,x+w-5,6 do
g.line(xx,y+3,math.min(xx+3,x+w-3),y+3)
g.line(xx,y+h-3,math.min(xx+3,x+w-3),y+h-3)
end
for yy=y+3,y+h-5,6 do
g.line(x+3,yy,x+3,math.min(yy+3,y+h-3))
g.line(x+w-3,yy,x+w-3,math.min(yy+3,y+h-3))
end

elseif style == "dotted" then
for xx=x+3,x+w-3,5 do
g.points(xx,y+3)
g.points(xx,y+h-3)
end
for yy=y+3,y+h-3,5 do
g.points(x+3,yy)
g.points(x+w-3,yy)
end

elseif style == "striped" then
for xx=x+3,x+w-7,7 do
g.polygon("fill",xx,y+2,xx+3,y+2,xx+6,y+5,xx+3,y+5)
g.polygon("fill",xx,y+h-5,xx+3,y+h-5,xx+6,y+h-2,xx+3,y+h-2)
end
g.rectangle("fill",x+2,y+3,2,h-6)
g.rectangle("fill",x+w-4,y+3,2,h-6)

elseif style == "checker" then
for xx=x+3,x+w-5,5 do
if math.floor((xx-x)/5)%2 == 0 then
g.rectangle("fill",xx,y+2,3,3)
g.rectangle("fill",xx,y+h-5,3,3)
end
end
for yy=y+3,y+h-5,5 do
if math.floor((yy-y)/5)%2 == 1 then
g.rectangle("fill",x+2,yy,3,3)
g.rectangle("fill",x+w-5,yy,3,3)
end
end

else
borderLine(x+3,y+3,w-6,h-6,math.max(0,r-2))
end

g.setLineWidth(1)
g.setColor(1,1,1,1)
end

function GoldCompat.dialogueGeometry()
local sw, sh = love.graphics.getDimensions()

local mobile=featureEnabled("mobileBattleUI")
local portrait=sh>sw
local w
local h
local margin
if mobile then

w=clamp(sw*(portrait and 0.88 or 0.72),280,portrait and 720 or 960)
h=clamp(sh*(portrait and 0.15 or 0.18),86,190)
margin=clamp(sw*0.018,12,24)
else
w=clamp(sw*0.70,520,1280)
h=clamp(sh*0.19,94,200)
margin=clamp(sw*0.018,16,36)
end

local widthScale,heightScale=GoldCompat.dialogueLayoutScale()
w=math.min(sw-margin*2,w*widthScale)
h=math.min(sh-margin*2,h*heightScale)
local x=mobile and (sw-w)*0.5 or margin
local y=mobile and (sh-h)*0.5 or (sh-h-margin)
return { x=x, y=y, w=w, h=h }
end

local function drawPanelBase(rect)
local g = love.graphics

g.setColor(0.02,0.03,0.04,0.42)
roundedRect("fill", rect.x+8, rect.y+10, rect.w, rect.h, 17)

g.setColor(0.95,0.95,0.92,0.98)
roundedRect("fill", rect.x, rect.y, rect.w, rect.h, 15)

g.setLineWidth(2.5)
g.setColor(0.18,0.21,0.25,0.95)
roundedRect("line", rect.x+1.25, rect.y+1.25, rect.w-2.5, rect.h-2.5, 14)
end

local function drawDialogue(battle)
if not (battle and battle.phase == "messages") then return end
if battle.__gen2 then
if not battle.message or tostring(battle.message)=="" then return end
elseif not (battle.current or battle.animPlaying or battle.msgHold
or #(battle.shown or {}) > 0) then
return
end

local g = love.graphics
local sw,sh=g.getDimensions()
local lines = messageLines(battle)
local fullLines = GoldCompat.messagePageFullLines(battle)
local textColor = {0.12,0.14,0.16,1}
local pageComplete =
battle.msgWaiting
or battle.msgPrompt
or battle.msgHold
or (battle.current and battle.current.done)

local metricSource=(#fullLines>0 and fullLines or lines)
local rect = GoldCompat.dialogueGeometry()
local preferred = clamp(rect.h*0.32,22,50)
local minimum = math.max(18,preferred*0.62)

local preferredFont=font(preferred*UI_TEXT_SCALE*GoldCompat.userTextScale())
local preferredGlyphH=math.max(1,preferredFont:getHeight())
local preferredLineH=math.max(preferredGlyphH+3,math.ceil(preferredGlyphH*1.10))
local preferredMaxW=0
for i=1,math.min(2,#metricSource) do
preferredMaxW=math.max(preferredMaxW,
GoldCompat.measureFontWidth(preferredFont,metricSource[i]))
end
local measuredRows=math.max(1,math.min(2,#metricSource))
local preferredBlockH=preferredGlyphH+
math.max(0,measuredRows-1)*preferredLineH

local mobile=featureEnabled("mobileBattleUI")
local margin=mobile and clamp(sw*0.018,12,24)
or clamp(sw*0.018,16,36)
local maxRectW=math.max(220,sw-margin*2)
local maxRectH=math.min(sh-margin*2,
math.max(95,sh*(mobile and 0.28 or 0.40)))
local desiredW=math.max(rect.w,preferredMaxW+70)
local desiredH=math.max(rect.h,preferredBlockH+42)
rect.w=math.min(maxRectW,desiredW)
rect.h=math.min(maxRectH,desiredH)
if mobile then
rect.x=(sw-rect.w)*0.5
rect.y=(sh-rect.h)*0.5
else
rect.x=margin
rect.y=sh-rect.h-margin
end

local contentW = math.max(1, rect.w-60)
local innerTop = 12
local innerBottom = 22
local innerH = math.max(1,rect.h-innerTop-innerBottom)

local metricKey=tostring(battle.current and battle.current.text or "")
.."|"..table.concat(metricSource,"\n")
.."|"..tostring(pageComplete)
.."|profile="..tostring(optionValue("uiTextProfile"))
.."|text="..tostring(optionValue("uiTextSize"))
.."|weight="..tostring(optionValue("uiTextWeight"))
.."|box="..tostring(optionValue("uiBoxScale"))
.."|w="..tostring(math.floor(rect.w+0.5))
.."|h="..tostring(math.floor(rect.h+0.5))

if not battle.__gen3MetricCache
or battle.__gen3MetricCache.key~=metricKey then
local size,glyphH,lineH,blockH,wrapped
if pageComplete then
size,glyphH,lineH,blockH,wrapped=GoldCompat.fittedCompletedDialogue(
metricSource,preferred,minimum,contentW,innerH)
else
size,glyphH,lineH,blockH=fittedDialogueMetrics(
metricSource,preferred,minimum,contentW,innerH)
end
battle.__gen3MetricCache={
key=metricKey,size=size,glyphH=glyphH,lineH=lineH,blockH=blockH,
wrapped=wrapped,
}
end

local metrics=battle.__gen3MetricCache
local size,glyphH,lineH,blockH=
metrics.size,metrics.glyphH,metrics.lineH,metrics.blockH
if pageComplete and metrics.wrapped then lines=metrics.wrapped end
local visible=math.min(2,#lines)

local neededH=blockH+innerTop+innerBottom
if neededH>rect.h and neededH<=maxRectH then
rect.h=neededH
if mobile then rect.y=(sh-rect.h)*0.5
else rect.y=sh-rect.h-margin end
innerH=math.max(1,rect.h-innerTop-innerBottom)
end

drawPanelBase(rect)

local x = rect.x+24

local firstY=math.floor(rect.y+innerTop+
math.max(0,(innerH-blockH)*0.5)+0.5)

g.setScissor(
math.floor(rect.x+18),
math.floor(rect.y+8),
math.floor(rect.w-36),
math.floor(rect.h-18)
)
if visible >= 1 then
printText(lines[1],x,firstY,size,textColor,"left",contentW)
end
if visible >= 2 then
printText(lines[2],x,firstY+lineH,size,textColor,"left",contentW)
end
g.setScissor()

if (battle.msgWaiting or battle.msgPrompt)
and battle.frame % 60 < 30 then
g.setColor(0.20,0.31,0.42,1)
local cx = rect.x+rect.w-31
local cy = rect.y+rect.h-22
g.polygon("fill", cx,cy, cx+13,cy, cx+6.5,cy+9)
end
g.setColor(1,1,1,1)
end

function GoldCompat.moveTypeName(def)
if not def then return "—" end
local t = def.type or def.moveType or def.damageType
return GoldCompat.normalizeTypeLabel(t,"—")
end

-- The pixel font has no dots or dashes of its own; they come from the default font instead of showing as boxes.
function GoldCompat.borrowSigns(f,size)
if f and f.setFallbacks then pcall(f.setFallbacks,f,love.graphics.newFont(size,"normal")) end
end

function GoldCompat.owFont(size)
size = math.max(7, math.floor(size + 0.5))
if overworldFonts[size] then return overworldFonts[size] end
local ok, f = pcall(love.graphics.newFont,
EngineFont.PLAINPIXEL, size, "normal")
if not ok or not f then
local fallback = love.graphics.getFont()
overworldFonts[size] = fallback
return fallback
end
GoldCompat.borrowSigns(f,size)
if f.setFilter then pcall(f.setFilter, f, "nearest", "nearest") end
overworldFonts[size] = f
return f
end

function GoldCompat.owText(text, x, y, size, color, align, width)
local g = love.graphics
local f = GoldCompat.owFont(size)
local old = g.getFont()
g.setFont(f)

text = tostring(text or "")
color = color or {0.08,0.08,0.08,1}

x = math.floor(x + 0.5)
y = math.floor(y + 0.5)

if width then
g.setColor(color)
g.printf(text, x, y, math.floor(width + 0.5), align or "left")
else
g.setColor(color)
g.print(text, x, y)
end

if old then g.setFont(old) end
g.setColor(1,1,1,1)
end

local function owStatus(mon)
if (mon.hp or 0) <= 0 then return "FNT" end
if mon.status then return tostring(mon.status):upper() end
return nil
end

function GoldCompat.frlgMenuPanel(x, y, w, h)
local g = love.graphics

g.setColor(0.10,0.16,0.13,0.45)
g.rectangle("fill", x+2, y+2, w, h)

g.setColor(0.20,0.20,0.18,1)
g.rectangle("fill", x, y, w, h)

g.setColor(0.985,0.982,0.95,1)
g.rectangle("fill", x+2, y+2, w-4, h-4)

g.setColor(1.0,0.995,0.96,1)
g.rectangle("line", x+3, y+3, w-6, h-6)

g.setColor(1,1,1,1)
end

function GoldCompat.frlgSelection(x, y, w, h)
local g = love.graphics

g.setColor(0.13,0.13,0.12,1)
g.rectangle("fill", x, y, w, h)

g.setColor(0.86,0.86,0.82,1)
g.rectangle("line", x+0.5, y+0.5, w-1, h-1)

g.setColor(1,1,1,1)
end

local martUIPatched=false
GoldCompat.openGen1MartSellBag=GoldCompat.openGen1MartSellBag

local function installMartUI()
if martUIPatched then return end
martUIPatched=true

if ShopMenu and type(ShopMenu.new)=="function"
and not ShopMenu.__colosseumMartRootPatched then
ShopMenu.__colosseumMartRootPatched=true
local nativeShopNew=ShopMenu.new
ShopMenu.new=function(game,stock,onQuit,...)
local menu=nativeShopNew(game,stock,onQuit,...)
if menu then
menu.__gen3uiShopMain=true
if featureEnabled("revampedPokeMartUI") then menu.isOpaque=false end
if GoldCompat.generation=="gen1" and menu.items and menu.items[2] then
local sellRow=menu.items[2]
local nativeSellSelect=sellRow.onSelect
sellRow.keepOpen=true
sellRow.onSelect=function()
if featureEnabled("revampedPokeMartUI") and GoldCompat.openGen1MartSellBag then
return GoldCompat.openGen1MartSellBag(game)
end
if nativeSellSelect then return nativeSellSelect() end
end
end
end
return menu
end
end

QuantityBox.isOpaque=false

end

local GEN1_BAG_POCKETS={
{id="ITEM",label="ITEMS"},
{id="BALL",label="BALLS"},
{id="KEY_ITEM",label="KEY"},
{id="TM_HM",label="TM/HM"},
}

local function gen1BagPocketFor(game,id)
local def=game and game.data and game.data.items and game.data.items[id]
if def and def.machine then return "TM_HM" end
local okBall,isBall=pcall(ItemEffects.isBall,id)
if okBall and isBall then return "BALL" end
if def and def.keyItem then return "KEY_ITEM" end
return "ITEM"
end

GoldCompat.gen1BagPocketFor=gen1BagPocketFor
local function gen1BagRowsForPocket(list,pocketId)
local game=list and list.game
local save=game and game.save
local rows={}
if not (game and save) then return rows end

for _,id in ipairs(BagInventory.order(save) or {}) do
local count=save.inventory and save.inventory[id]
if count and count>0 and gen1BagPocketFor(game,id)==pocketId then
local def=game.data.items and game.data.items[id]
rows[#rows+1]={
value=id,
label=(def and def.name) or id,
right="x"..tostring(count),
}
end
end
return rows
end

local function gen1BagRefresh(list,preserveId)
if not list then return end
local pocket=GEN1_BAG_POCKETS[list.__gen3uiBagPocketIndex or 1]
or GEN1_BAG_POCKETS[1]
local rows=gen1BagRowsForPocket(list,pocket.id)

list.__gen3uiBagViewRows=rows

local oldIndex=list.__gen3uiBagViewIndex or 1
local nextIndex=nil
if preserveId then
for i,row in ipairs(rows) do
if row.value==preserveId then
nextIndex=i
break
end
end
end

if #rows==0 then
list.__gen3uiBagViewIndex=1
list.__gen3uiBagViewScroll=0
return
end

local index=nextIndex or math.max(1,math.min(oldIndex,#rows))
local visible=6
local scroll=math.max(0,math.min(
list.__gen3uiBagViewScroll or 0,
math.max(0,#rows-visible)))

if index-scroll<1 then
scroll=index-1
elseif index-scroll>visible then
scroll=index-visible
end

list.__gen3uiBagViewIndex=index
list.__gen3uiBagViewScroll=math.max(0,
math.min(scroll,math.max(0,#rows-visible)))
end

local function gen1BagViewSelected(list)
local rows=list and list.__gen3uiBagViewRows or nil
if not rows then return nil end
return rows[list.__gen3uiBagViewIndex or 1]
end

local function gen1BagNativeIndexForId(list,id)
if not (list and id) then return nil end
for i,row in ipairs(list.items or {}) do
if row and row.value==id then return i end
end
return nil
end

local function gen1BagMoveView(list,delta)
local rows=list.__gen3uiBagViewRows or {}
local count=#rows
if count==0 then return false end

local oldIndex=list.__gen3uiBagViewIndex or 1
local index=oldIndex+delta

index=math.max(1,math.min(count,index))
if index==oldIndex then return false end
list.__gen3uiBagViewIndex=index

local visible=6
local scroll=list.__gen3uiBagViewScroll or 0
if index-scroll<1 then
scroll=index-1
elseif index-scroll>visible then
scroll=index-visible
end
list.__gen3uiBagViewScroll=math.max(0,
math.min(scroll,math.max(0,count-visible)))
return true
end

local function gen1BagDescription(list)
local row=gen1BagViewSelected(list)
if not row then return "Choose an item." end
return GoldCompat.itemDescription(list.game,row.value)
end

function GoldCompat.gen1BagUseMachine(list,id)
local game=list and list.game
local def=game and game.data and game.data.items and game.data.items[id]
if not (game and def and def.machine) then return false end

local TextBox=require("src.render.TextBox")
local Screens=require("src.ui.Screens")
local Strings=require("src.core.Strings")
local moveDef=game.data.moves and game.data.moves[def.machine.move]
local moveName=(moveDef and moveDef.name)
or GoldCompat.humanizeIdentifier(def.machine.move)
local booted=def.machine.kind=="HM"
and "Booted up an HM!" or Strings("Booted up a TM!")

local function showMessages(msgs,onDone)
if not msgs or #msgs==0 then
if onDone then onDone() end
return
end
game.stack:push(TextBox.new(game,table.concat(msgs,"\f"),onDone))
end

local function teachTo(mon)
local result,payload=ItemEffects.use(
game.data,game.save,id,mon,nil,nil,game.overworld)

if result~="learn" and result~="learnkept" then
showMessages(payload)
return
end

local taughtMove=payload
local taughtDef=game.data.moves[taughtMove]
local function markTaught()
pcall(function()
local Follower=require("src.world.PikachuFollower")
local grow=Follower.modifyHappiness or nil
if grow then grow(game.save,"USEDTMHM",mon) end
end)
end
local function consumeTM()
if result=="learn" then BagInventory.remove(game.save,id,1) end
end

list:close()

if #mon.moves<4 then
table.insert(mon.moves,{id=taughtMove,pp=taughtDef.pp})
consumeTM()
markTaught()
local monDef=game.data.pokemon[mon.species]
showMessages({
Strings("%s learned\n%s!",
mon.nickname or (monDef and monDef.name) or mon.species,
taughtDef.name)
})
else
Screens.push(game,"MoveLearnMenu",mon,taughtMove,function(learned)
if learned then
consumeTM()
markTaught()
end
end)
end
end

showMessages({booted,Strings("It contained\n%s!",moveName)},function()
Screens.push(game,"PartyMenu",{
pickOnly=true,
tmhm={move=def.machine.move,kind=def.machine.kind},
onSwitch=function(mon) teachTo(mon) end,
})
end)
return true
end

local function gen1BagGoldAdapter(list)
local pocketIndex=list.__gen3uiBagPocketIndex or 1
local pocket=GEN1_BAG_POCKETS[pocketIndex] or GEN1_BAG_POCKETS[1]
local adapter={
index=list.__gen3uiBagViewIndex or 1,
scroll=list.__gen3uiBagViewScroll or 0,
rows={},
visibleRows=6,
}
function adapter:pocket() return pocket end
function adapter:description()
if list.__gen3uiShopSellBag then
return (list.__gen3uiShopSellMessage or "Choose an item to sell.")
.." You have ¥"..tostring(tonumber(list.game.save.money) or 0).."."
end
return gen1BagDescription(list)
end

for _,row in ipairs(list.__gen3uiBagViewRows or {}) do
local def=list.game.data.items and list.game.data.items[row.value]
local count=list.game.save.inventory
and list.game.save.inventory[row.value] or 1
local out={
id=row.value,
name=row.label or row.value,
count=count,
showCount=true,
}

if def and def.machine then

local move=list.game.data.moves and list.game.data.moves[def.machine.move]
out.teaches=(move and move.name)
or GoldCompat.humanizeIdentifier(def.machine.move)
out.showCount=tostring(row.value):sub(1,2)~="HM"
end

adapter.rows[#adapter.rows+1]=out
end
return adapter
end

GoldCompat.openGen1MartSellBag=function(game)
if not (game and game.stack and game.save) then return end

local list=BagMenu.new(game,{})
if not list then return end
list.__gen3uiShopSellBag=true
list.isOpaque=false
list.title="SELL"
list.__gen3uiShopSellMessage="Choose an item to sell."

local function rebuildFlatItems()
local rebuilt={}
for _,id in ipairs(BagInventory.order(game.save) or {}) do
local count=game.save.inventory and game.save.inventory[id]
if count and count>0 then
local def=game.data and game.data.items and game.data.items[id]
rebuilt[#rebuilt+1]={
value=id,
label=(def and def.name) or id,
right="x"..tostring(count),
}
end
end
list.items=rebuilt
list.index=math.max(1,math.min(list.index or 1,math.max(1,#rebuilt)))
end

list.onSelectKey=nil
list.onChoose=function(item)
if not item then return end
local id=item.value
local def=game.data and game.data.items and game.data.items[id]
if not def or def.keyItem or tostring(id):find("^HM_") then
list.__gen3uiShopSellMessage="I can't put a price on that."
return
end

local unit=math.floor((tonumber(def.price) or 0)/2)
local maxQty=(game.save.inventory and game.save.inventory[id]) or 1
local qbox
qbox=QuantityBox.new(game,{
max=maxQty,
unitPrice=unit,
onDone=function(qty)
if not qty then
list.__gen3uiShopSellMessage="Choose an item to sell."
return
end
local total=unit*qty
list.__gen3uiShopSellMessage=("I can pay you ¥%d for that."):format(total)
list.__gen3uiShopSellPending={n=qty,max=maxQty,unit=unit}
local choice
choice=ChoiceBox.new(game,function(yes)
list.__gen3uiShopSellPending=nil
if not yes then
list.__gen3uiShopSellMessage="Choose an item to sell."
return
end
game.save.money=(tonumber(game.save.money) or 0)+total
BagInventory.remove(game.save,id,qty)
rebuildFlatItems()
gen1BagRefresh(list,nil)
list.__gen3uiShopSellMessage="Thank you!"
end)
if choice then
choice.__gen3uiShopSellChoice=true
choice.isOpaque=false
game.stack:push(choice)
end
end,
})
if qbox then
qbox.__gen3uiShopSellQuantity=true
qbox.isOpaque=false
game.stack:push(qbox)
end
end

rebuildFlatItems()
gen1BagRefresh(list,nil)
game.stack:push(list)
return list
end

local function installOverworldUI(mod)
if overworldUIPatched then return end
overworldUIPatched = true

local originalStartNew = StartMenu.new
StartMenu.new = function(game,...)
local menu = originalStartNew(game,...)
menu.__gen3uiStart = true
menu.__gen3uiNativeOpaque=menu.isOpaque
if featureEnabled("revampedOverworldMenus") then menu.isOpaque=false end

local nativeStartInstanceDraw=rawget(menu,"draw")
if type(nativeStartInstanceDraw)=="function" then
menu.__colosseumNativeInstanceDraw=nativeStartInstanceDraw
menu.draw=function(self,...)
if featureEnabled("revampedOverworldMenus") then
self.isOpaque=false
State.activeStartMenu=self
return
end
self.isOpaque=self.__gen3uiNativeOpaque
return nativeStartInstanceDraw(self,...)
end
end

local normalItems=menu.items
local normalMaxVisible=menu.maxVisible
local normalRowStep=menu.rowStep
local normalIndex=menu.index
local normalScroll=menu.scroll
local baseUpdate=menu.update

local function enterUISettings()
menu.__gen3uiUISettings=true
menu.items={}
for _,row in ipairs(DexUI.rowsForGame(game)) do
local captured=row
menu.items[#menu.items+1]={
label=captured.label,
keepOpen=true,
__gen3uiUIRow=captured,
onSelect=function()
DexUI.activateUIRow(game,captured)
end,
}
end
menu.index=1
menu.scroll=0
menu.rowStep=1
menu.maxVisible=8
menu:clampScroll()
end

local function leaveUISettings()
menu.__gen3uiUISettings=nil
menu.items=normalItems
menu.rowStep=normalRowStep
menu.maxVisible=normalMaxVisible
menu.index=math.max(1,math.min(normalIndex or 1,#normalItems))
menu.scroll=normalScroll or 0
menu:clampScroll()
end

for _,entry in ipairs(normalItems) do
if entry.__gen3uiUIEntry or tostring(entry.label or ""):upper()=="UI" then
entry.keepOpen=true
entry.onSelect=enterUISettings
entry.__gen3uiUIEntry=true
end
end

menu.update=function(self,dt)
if self.__gen3uiUISettings then
local input=game.input
if input and (input:wasPressed("b") or input:wasPressed("start")) then
if input:wasPressed("b") then
pcall(function()
require("src.core.Sound").play(game.data,"Press_AB")
end)
end
leaveUISettings()
return
end

baseUpdate(self,dt)
return
end

baseUpdate(self,dt)
normalIndex=self.index
normalScroll=self.scroll
end

return menu
end

local originalMenuDraw = Menu.draw
Menu.draw = function(self)
if self.__gen3uiPokedexAction and featureEnabled("revampedPokedex")
and not self.__gen3uiPokedexActionRenderFailed then
DexUI.action=self
return
end

if self.__gen3uiBagAction and GoldCompat.bagPresentationEnabled() then
State.activeBagActionMenu=self
return
end

if self.__gen3uiStart then
if not featureEnabled("revampedOverworldMenus") then
self.isOpaque=self.__gen3uiNativeOpaque
State.activeStartMenu = nil
return originalMenuDraw(self)
end
State.activeStartMenu = self
return
end

if GoldCompat.bagPresentationEnabled() then
local bag = bagStateForMenu(self.game)
if bag then
State.activeBagActionMenu = self
return
end
end

State.activeBagActionMenu = nil
if GoldCompat.genericMenusEnabled(self) then
self.isOpaque=false
State.activeGenericMenu=self
return
end
if State.activeGenericMenu==self then State.activeGenericMenu=nil end
return originalMenuDraw(self)
end

local dexEntryOK,DexEntryMenu=pcall(require,"src.ui.DexEntryMenu")
if dexEntryOK and DexEntryMenu and DexEntryMenu.new
and not DexEntryMenu.__gen3uiWrapped then
DexEntryMenu.__gen3uiWrapped=true

local originalDexEntryNew=DexEntryMenu.new
DexEntryMenu.new=function(game,speciesOrOpts,onDone)
local entry=originalDexEntryNew(game,speciesOrOpts,onDone)
if entry then
entry.__gen3uiDexEntry=true
entry.isOpaque=false
DexUI.entry=entry
local species=type(speciesOrOpts)=="table"
and (speciesOrOpts.species or speciesOrOpts[1]) or speciesOrOpts
local forceOwned=type(speciesOrOpts)=="table"
and speciesOrOpts.forceOwned==true
local starter={BULBASAUR=true,CHARMANDER=true,SQUIRTLE=true,
CHIKORITA=true,CYNDAQUIL=true,TOTODILE=true,PIKACHU=true,EEVEE=true}
if forceOwned and starter[tostring(species or ""):upper()]
and GoldCompat.starterPresentationEnabled() then
entry.__colosseumStarterDexPreview=true
end
end
return entry
end

if DexEntryMenu.update and not DexEntryMenu.__colosseumStarterUpdateWrapped then
DexEntryMenu.__colosseumStarterUpdateWrapped=true
local originalDexEntryUpdate=DexEntryMenu.update
DexEntryMenu.update=function(self,dt,...)
if self.__colosseumStarterDexPreview and not self.__colosseumStarterDexDone
and GoldCompat.starterPresentationEnabled() then
self.__colosseumStarterDexDone=true
if DexUI.entry==self then DexUI.entry=nil end
if self.game and self.game.stack then self.game.stack:pop() end
if self.onDone then self.onDone() end
return
end
return originalDexEntryUpdate(self,dt,...)
end
end

if DexEntryMenu.draw then
local originalDexEntryDraw=DexEntryMenu.draw
DexEntryMenu.draw=function(self)
if featureEnabled("revampedPokedex")
and not self.__gen3uiDexEntryRenderFailed then
DexUI.entry=self
return
end
return originalDexEntryDraw(self)
end
end
end

local originalBagNew = BagMenu.new
BagMenu.new = function(game, opts)
local list = originalBagNew(game, opts)
list.__gen3uiBag = true

if GoldCompat.generation=="gen1" and GoldCompat.bagPresentationEnabled() then
list.isOpaque=false
list.__gen3uiCategorizedBag=true
list.__gen3uiBagPocketIndex=1
list.__gen3uiBagViewIndex=1
list.__gen3uiBagViewScroll=0

list.pageJump=false

list.__gen3uiBagRepeatDelay=list.repeatDelay or 16
list.__gen3uiBagRepeatRate=list.repeatRate or 4
list.__gen3uiBagViewHoldDir=nil
list.__gen3uiBagViewHoldFrames=0

local nativeUpdate=list.update

local function selectedViewId(self)
local row=gen1BagViewSelected(self)
return row and row.value or nil
end

local function syncNativeSelection(self)
local id=selectedViewId(self)
local nativeIndex=gen1BagNativeIndexForId(self,id)
if nativeIndex then
self.index=nativeIndex

local nativeRows=self.rows or 7
if self.index-(self.scroll or 0)>nativeRows then
self.scroll=self.index-nativeRows
elseif self.index-(self.scroll or 0)<1 then
self.scroll=self.index-1
end
end
return id,nativeIndex
end

local function moveView(self,dir)
local moved=gen1BagMoveView(self,dir=="up" and -1 or 1)
if moved then
pcall(function()
require("src.core.Sound").play(self.game.data,"Press_AB")
end)
end
return moved
end

list.update=function(self,dt)
if not GoldCompat.bagPresentationEnabled() then
return nativeUpdate(self,dt)
end

local input=self.game and self.game.input
local preserve=selectedViewId(self)
gen1BagRefresh(self,preserve)

if not input then return end

local leftEdge=input:wasPressed("left")
local rightEdge=input:wasPressed("right")
local leftDown=input:isDown("left")
local rightDown=input:isDown("right")

if not leftDown and not rightDown then
self.__gen3uiBagPocketHeld=nil
end

local pocketDir=nil
if leftEdge or (leftDown and self.__gen3uiBagPocketHeld~="left") then
pocketDir="left"
elseif rightEdge or (rightDown and self.__gen3uiBagPocketHeld~="right") then
pocketDir="right"
end

if pocketDir then
self.__gen3uiBagPocketHeld=pocketDir
if pocketDir=="left" then
self.__gen3uiBagPocketIndex=
((self.__gen3uiBagPocketIndex-2)%#GEN1_BAG_POCKETS)+1
else
self.__gen3uiBagPocketIndex=
(self.__gen3uiBagPocketIndex%#GEN1_BAG_POCKETS)+1
end

self.__gen3uiBagViewIndex=1
self.__gen3uiBagViewScroll=0
self.__gen3uiBagViewHoldDir=nil
self.__gen3uiBagViewHoldFrames=0
self.swapIndex=nil
gen1BagRefresh(self,nil)

pcall(function()
require("src.core.Sound").play(self.game.data,"Press_AB")
end)
return
end

local moved=false
if input:wasPressed("up") then
moved=moveView(self,"up")
self.__gen3uiBagViewHoldDir="up"
self.__gen3uiBagViewHoldFrames=0
elseif input:wasPressed("down") then
moved=moveView(self,"down")
self.__gen3uiBagViewHoldDir="down"
self.__gen3uiBagViewHoldFrames=0
elseif self.keyRepeat then

local dir=self.__gen3uiBagViewHoldDir
if dir and input:isDown(dir) then
self.__gen3uiBagViewHoldFrames=
(self.__gen3uiBagViewHoldFrames or 0)+1
local delay=self.repeatDelay or 16
local rate=self.repeatRate or 4
local after=self.__gen3uiBagViewHoldFrames-delay
if after>=0 and after%rate==0 then
moved=moveView(self,dir)
end
else
self.__gen3uiBagViewHoldDir=nil
self.__gen3uiBagViewHoldFrames=0
end
else
self.__gen3uiBagViewHoldDir=nil
self.__gen3uiBagViewHoldFrames=0
end
if moved then return end

if input:wasPressed("a") then
local visualRow=gen1BagViewSelected(self)
local selectedId=visualRow and visualRow.value or nil
local selectedDef=selectedId and self.game and self.game.data
and self.game.data.items and self.game.data.items[selectedId]

if selectedDef and selectedDef.machine and not self.__gen3uiShopSellBag then
if not self.noSound and self.game and self.game.data then
pcall(function()
require("src.core.Sound").play(self.game.data,"Press_AB")
end)
end
GoldCompat.gen1BagUseMachine(self,selectedId)
return
end

local _,nativeIndex=syncNativeSelection(self)
if type(self.onChoose)=="function" and selectedId then
if not self.noSound and self.game and self.game.data then
pcall(function()
require("src.core.Sound").play(self.game.data,"Press_AB")
end)
end
local def=self.game.data.items and self.game.data.items[selectedId]
self.onChoose({
value=selectedId,
label=(def and def.name) or selectedId,
right="x"..tostring(
(self.game.save.inventory and
self.game.save.inventory[selectedId]) or 1),
},self)
return
end

if nativeIndex then return nativeUpdate(self,dt) end
return
elseif input:wasPressed("select") then
local selectedId=selectedViewId(self)
syncNativeSelection(self)
local result=nativeUpdate(self,dt)
gen1BagRefresh(self,selectedId)
return result
elseif input:wasPressed("b") then

return nativeUpdate(self,dt)
end

end

gen1BagRefresh(list,nil)
end
return list
end

local originalListDraw = ListMenu.draw
ListMenu.draw = function(self)
if self.__gen3uiPPMovePicker then
if GoldCompat.pokemonPresentationEnabled() then
self.isOpaque=false
State.activePPMoveList=self
State.activeGenericList=nil
return
end
if State.activePPMoveList==self then State.activePPMoveList=nil end
return originalListDraw(self)
end

if self.__gen3uiPokedex then
if not featureEnabled("revampedPokedex")
or self.__gen3uiPokedexRenderFailed then
DexUI.active=nil
return originalListDraw(self)
end
DexUI.active=self
State.activeBagMenu=nil
return
end

if self.__gen3uiBag and GoldCompat.bagPresentationEnabled() then
State.activeBagMenu=self
return
end

State.activeBagMenu=nil
if not self.__gen3uiBag and GoldCompat.genericMenusEnabled(self) then
self.isOpaque=false
State.activeGenericList=self
return
end
if State.activeGenericList==self then State.activeGenericList=nil end
return originalListDraw(self)
end

local SummaryMenu = require("src.ui.SummaryMenu")
local originalSummaryNew = SummaryMenu.new
local originalSummaryDraw = SummaryMenu.draw
local originalSummaryUpdate = SummaryMenu.update
local originalSummaryOpaque = SummaryMenu.isOpaque

SummaryMenu.isOpaque=false
SummaryMenu.new = function(...)
local self=originalSummaryNew(...)
if self then
local enabled=GoldCompat.pokemonPresentationEnabled()
self.isOpaque=enabled and false or originalSummaryOpaque

self.__gen3uiColosseumSummary=enabled and true or nil
end
return self
end

SummaryMenu.draw = function(self)
if GoldCompat.pokemonPresentationEnabled() then
DexUI.summary=self
return
end
self.isOpaque=originalSummaryOpaque
if DexUI.summary==self then DexUI.summary=nil end
return originalSummaryDraw(self)
end

SummaryMenu.update = function(self,dt)

if GoldCompat.pokemonPresentationEnabled() then self.isOpaque=false end

if GoldCompat.pokemonPresentationEnabled()
and self.game and self.mon and self.game.input then
local input=self.game.input
if self.__colosseumMoveManager then
if GoldCompat.moveManagerPresentationEnabled() then
return GoldCompat.updateMoveManager(self,input)
end
self.__colosseumMoveManager=nil
end
if input:wasPressed("b") then
return originalSummaryUpdate(self,dt)
elseif input:wasPressed("left") then
self.page=((math.max(1,tonumber(self.page) or 1)+1)%3)+1
self.__colosseumTmPage=1
return
elseif input:wasPressed("right") then
self.page=(math.max(1,tonumber(self.page) or 1)%3)+1
self.__colosseumTmPage=1
return
elseif (input:wasPressed("a") or input:wasPressed("start")) and self.page==2
and GoldCompat.moveManagerPresentationEnabled() then
GoldCompat.openMoveManager(self)
return
elseif input:wasPressed("select") and self.page==2 then
self.__colosseumLearnPage=(tonumber(self.__colosseumLearnPage) or 0)+1
return
elseif input:wasPressed("select") and self.page==3 then
local pages=math.max(1,tonumber(self.__colosseumTmPages) or 1)
self.__colosseumTmPage=((tonumber(self.__colosseumTmPage) or 1)%pages)+1
return
end

local party=self.game.save and self.game.save.party
if type(party)=="table" and #party>1 then
local current=nil
for i,m in ipairs(party) do
if m==self.mon then
current=i
break
end
end

if current then
local delta=0
if input:wasPressed("up") then
delta=-1
elseif input:wasPressed("down") then
delta=1
end

if delta~=0 then
local nextIndex=((current-1+delta)%#party)+1
local nextMon=party[nextIndex]
if nextMon then
self.mon=nextMon
self.__colosseumTmPage=1

pcall(function()
require("src.core.Sound").playCry(self.game.data,nextMon.species)
end)
return
end
end
end
end

if input:wasPressed("a") then return end
end

return originalSummaryUpdate(self,dt)
end

local originalPartyNew = PartyMenu.new
local originalPartyUpdate = PartyMenu.update
PartyMenu.new = function(game, opts)
opts = opts or {}
if opts.tmhm then
opts.keepOpen = true
end

local party = originalPartyNew(game, opts)

if featureEnabled("colosseumPokemonMenu") then

party.isOpaque=false
party.__gen3uiColosseumParty=true
end

if opts.tmhm then
party.__gen3uiKeepTMBackground = true
party.__gen3uiCustomPartyOwned = true
party.isOpaque = false
State.activeTMParty = party
State.activeItemTargetParty = party
State.activeBagActionMenu = nil
State.activeBagMenu = nil
elseif opts.pickOnly and not opts.battle then
party.__gen3uiItemTarget = true
party.__gen3uiCustomPartyOwned = true
party.isOpaque = false

local bag=bagStateForMenu(game)
local row=bag and bag.items and bag.items[bag.index or 1]
party.__gen3uiTargetItem=row and row.value or nil

State.activeItemTargetParty = party
State.activeParty = party
State.activeBagActionMenu = nil
State.activeBagMenu = nil
end

return party
end

PartyMenu.update = function(self,dt)
if featureEnabled("colosseumPokemonMenu") then self.isOpaque=false end
if not featureEnabled("colosseumPokemonMenu") then
return originalPartyUpdate(self,dt)
end

local input=self.game and self.game.input
local party=self.party or (self.game and self.game.save
and self.game.save.party) or {}
if not input or self.submenu or self.heal or #party<1 then
return originalPartyUpdate(self,dt)
end

local direction=input:wasPressed("left") and "left"
or input:wasPressed("right") and "right"
or input:wasPressed("up") and "up"
or input:wasPressed("down") and "down"
if not direction then return originalPartyUpdate(self,dt) end

local pressed=input.pressed or {}
local saved={
left=pressed.left,right=pressed.right,
up=pressed.up,down=pressed.down,
}
pressed.left=nil; pressed.right=nil; pressed.up=nil; pressed.down=nil
local ok,result=pcall(originalPartyUpdate,self,dt)
pressed.left=saved.left; pressed.right=saved.right
pressed.up=saved.up; pressed.down=saved.down
if not ok then error(result) end

self.index=GoldCompat.colosseumPartyGridIndex(
self.index,#party,direction)
if self.game then self.game.partyMenuSavedIndex=self.index end
return result
end

local originalMoveLearnNew = MoveLearnMenu.new
MoveLearnMenu.new = function(game, mon, newMoveId, onDone)

local menu = originalMoveLearnNew(game, mon, newMoveId, onDone)
if State.activeTMParty and menu and menu.mon and canIntegrateMoveLearn(game, menu) then
State.activeTMPromptFlow = menu
end
return menu
end

local originalMoveLearnUpdate = MoveLearnMenu.update
MoveLearnMenu.update = function(self,dt)
local input=self.game and self.game.input
local pressed=input and input.pressed
if self.selecting and GoldCompat.pokemonPresentationEnabled()
and type(pressed)=="table" then
local savedUp,savedDown=pressed.up,pressed.down
if pressed.left and not pressed.up then pressed.up=pressed.left end
if pressed.right and not pressed.down then pressed.down=pressed.right end
local ok,result=pcall(originalMoveLearnUpdate,self,dt)
pressed.up,pressed.down=savedUp,savedDown
if not ok then error(result) end
return result
end
return originalMoveLearnUpdate(self,dt)
end

local originalMoveLearnDraw = MoveLearnMenu.draw
MoveLearnMenu.draw = function(self)
if canIntegrateMoveLearn(self.game, self) then
State.activeTMPromptFlow = self
if self.selecting then
State.activeMoveLearn = self
return
end
end

local battle=battleStateInStack(self.game)
if GoldCompat.battlePresentationEnabledFor(battle)
and GoldCompat.pokemonPresentationEnabled()
and battle
and self.selecting then
State.activeBattleMoveLearn=self
State.activeBattleMoveParty=makeBattleMovePartyState(self.game,self)
State.activeBattle=battle
return
end

if State.activeMoveLearn == self then State.activeMoveLearn = nil end
if State.activeBattleMoveLearn == self then
State.activeBattleMoveLearn=nil
State.activeBattleMoveParty=nil
end
return originalMoveLearnDraw(self)
end

local originalPartyDraw = PartyMenu.draw
PartyMenu.draw = function(self)
if not GoldCompat.pokemonPresentationEnabled() then
State.activeParty = nil
State.activeTMParty = nil
State.activeMoveLearn = nil
State.activeTMPromptFlow = nil
return originalPartyDraw(self)
end
if featureEnabled("colosseumPokemonMenu") then
self.isOpaque=false
self.__gen3uiColosseumParty=true
else
self.__gen3uiColosseumParty=nil
end
State.activeParty = self
if self.__gen3uiItemTarget or self.__gen3uiKeepTMBackground then
State.activeItemTargetParty = self
end
end
local StatBox=BattleState.StatBox or nil
if StatBox and StatBox.draw and not StatBox.__gen3uiWrapped then
StatBox.__gen3uiWrapped=true
local originalStatDraw=StatBox.draw
StatBox.draw=function(self)
local battle=battleStateInStack(self.game)
if not ((GoldCompat.battlePresentationEnabledFor(battle)
or featureEnabled("hideNativeBattleUI")) and battle and self.mon) then
if State.activeBattleStatBox==self then State.activeBattleStatBox=nil end
return originalStatDraw(self)
end

State.activeBattleStatBox=self
State.activeBattle=battle

local g=love.graphics
local s=self.mon.stats or {}
local def=battle.data and battle.data.pokemon
and battle.data.pokemon[self.mon.species]
local name=self.mon.nickname or (def and def.name) or "POKéMON"

local wide=false
if battle.wideLayout then
local ok,value=pcall(battle.wideLayout,battle)
wide=ok and value or false
end

local canvasW=wide and 304 or 160
local w,h=84,56
local x=canvasW-w-14
local y=144-h-14

g.push("all")

g.setColor(0.10,0.10,0.09,1)
g.rectangle("fill",x,y,w,h)

g.setColor(0.98,0.965,0.90,1)
g.rectangle("fill",x+2,y+2,w-4,h-4)

g.setColor(0.66,0.50,0.20,1)
g.rectangle("line",x+3,y+3,w-6,h-6)

g.setColor(0.08,0.08,0.07,1)

local title=tostring(name or "POKéMON")
local titleMaxW=w-12
local titleScale=math.min(1,titleMaxW/math.max(1,#title*8))

if titleScale<0.999 then
g.push()
g.translate(x+6,y+6)
g.scale(titleScale,titleScale)
EngineFont.draw(title,0,0)
g.pop()
else
EngineFont.draw(title,x+6,y+6)
end

local levelTag="Lv."..tostring(self.mon.level or "?")
local levelW=#levelTag*8 + 10
local levelX=x+w-levelW
local levelY=y-11

g.setColor(0.10,0.10,0.09,1)
g.rectangle("fill",levelX,levelY,levelW,12)
g.setColor(0.98,0.965,0.90,1)
g.rectangle("fill",levelX+2,levelY+2,levelW-4,8)
g.setColor(0.66,0.50,0.20,1)
g.rectangle("line",levelX+2,levelY+2,levelW-4,8)
g.setColor(0.08,0.08,0.07,1)
EngineFont.draw(levelTag,levelX+5,levelY+2)

g.setColor(0.66,0.50,0.20,1)
g.rectangle("fill",x+5,y+18,w-10,1)
g.setColor(0.08,0.08,0.07,1)

local rows={
{"ATK",s.attack or 0},
{"DEF",s.defense or 0},
{"SPD",s.speed or 0},
{"SPC",s.special or 0},
}

for i,row in ipairs(rows) do
local yy=y+22+(i-1)*8

if i%2==1 then
g.setColor(0.90,0.88,0.80,1)
g.rectangle("fill",x+4,yy-1,w-8,8)
end

g.setColor(0.08,0.08,0.07,1)
EngineFont.draw(row[1],x+7,yy)
local value=("%3d"):format(row[2])
EngineFont.draw(value,x+w-7-(#value*8),yy)
end

g.setColor(1,1,1,1)
g.pop()
end
end

for _,spec in ipairs({{"src.ui.TownMap","town-map"},{"src.ui.PicBox","pic-box"},{"src.ui.Diploma","diploma"},
{"src.ui.HallOfFame","hall-of-fame"},{"src.ui.LeaguePC","hall-of-fame"},{"src.ui.BindingsMenu","bindings"},{"src.ui.QuarantineReport","quarantine"}}) do
GoldCompat.patchFlowClass(spec[1],spec[2])
end

if mod and mod.log then
pcall(function()
GoldCompat.uiLog("info", "Colosseum Inspired UI Overhaul: overworld menu layer active")
end)
end
end

local function uiTopState(game, state)
if not (game and game.stack and game.stack.states and state) then return false end
local top = (game.stack.top and game.stack:top()) or game.stack.states[#game.stack.states]
return top == state
end

local function findBagStateInStack(game)
return bagStateForMenu(game)
end

local function finalCanvas()
local sw, sh = love.graphics.getDimensions()
local boxScale=GoldCompat.userBoxScale()
local key=tostring(sw)..":"..tostring(sh)..":"..tostring(boxScale)
local cached=GoldCompat.__finalCanvasCache
if cached and cached.key==key then return cached.ox,cached.oy,cached.scale end

local raw = math.min(sw / 160, sh / 144)
local scale = math.floor(raw)
if scale < 1 then scale = raw end

if boxScale>1 then
scale=math.min(scale*boxScale,raw*1.14)
else
scale=scale*boxScale
end

local ox = math.floor((sw - 160*scale) * 0.5 + 0.5)
local oy = math.floor((sh - 144*scale) * 0.5 + 0.5)
GoldCompat.__finalCanvasCache={key=key,ox=ox,oy=oy,scale=scale}
return ox, oy, scale
end

GoldCompat.__runoffContext={g=love.graphics,setUIColor=GoldCompat.setUIColor}
local function drawColosseumRunoffPanel(...)
return modRef.exports.uiPresentation.runoffPanel(GoldCompat.__runoffContext,...)
end

local function safeFullCanvas(marginPx)
local sw,sh=love.graphics.getDimensions()
local margin=marginPx or 4
local rail=GoldCompat.dexActionRailActive and 56 or 0
local boxScale=GoldCompat.userBoxScale()
local key=tostring(sw)..":"..tostring(sh)..":"..tostring(margin)..":"
..tostring(rail)..":"..tostring(boxScale)
local cached=GoldCompat.__safeFullCanvasCache
if cached and cached.key==key then return cached.ox,cached.oy,cached.scale end

local raw=math.min((sw-margin*2)/(160+rail*2),(sh-margin*2)/144)
local base=math.floor(math.min(sw/160,sh/144))
if base<1 then base=math.min(sw/160,sh/144) end
local requested=base*boxScale
local scale=math.min(requested,raw)
if scale<=0 then scale=raw end
local ox=math.floor((sw-160*scale)*0.5+0.5)
local oy=math.floor((sh-144*scale)*0.5+0.5)
GoldCompat.__safeFullCanvasCache={key=key,ox=ox,oy=oy,scale=scale}
return ox,oy,scale
end

local function finalText(text, lx, ly, logicalSize, color, ox, oy, sc, align, logicalWidth)
local sx = math.floor(ox + lx*sc + 0.5)
local sy = math.floor(oy + ly*sc + 0.5)
local pxSize = math.max(4, math.floor(logicalSize*sc + 0.5))
local pxWidth = logicalWidth and math.floor(logicalWidth*sc + 0.5) or nil
sy=sy+modRef.exports.uiStyle.lift(font(math.max(4,pxSize*UI_TEXT_SCALE*GoldCompat.userTextScale())),pxSize*UI_TEXT_SCALE)

love.graphics.push("all")
love.graphics.origin()
printText(text, sx, sy, pxSize, color, align, pxWidth)
if pxSize >= 10 and GoldCompat.userTextWeight()>=0.40 then
printText(text, sx+1, sy, pxSize, color, align, pxWidth)
end
love.graphics.pop()
end

local function finalTextWidth(text, logicalSize, sc)
local pxSize = math.max(4, math.floor(logicalSize*sc + 0.5))
return GoldCompat.measureFontWidth(font(pxSize*UI_TEXT_SCALE*GoldCompat.userTextScale()),text) / math.max(sc,0.001)
end

local function finalTextFitted(text,lx,ly,preferred,minSize,color,ox,oy,sc,align,width,maxHeight)
text=tostring(text or "")
local size=preferred
local function tooLarge(candidate)
if finalTextWidth(text,candidate,sc)>width-1 then return true end
if maxHeight then
local pxSize=math.max(4,math.floor(candidate*sc+0.5))
local logicalH=modRef.exports.uiStyle.lineHeight(font(pxSize*UI_TEXT_SCALE*GoldCompat.userTextScale()))
/ math.max(sc,0.001)
if logicalH>maxHeight then return true end
end
return false
end
while size>minSize and tooLarge(size) do
size=size-0.10
end
finalText(text,lx,ly,math.max(minSize,size),color,ox,oy,sc,align,width)
end

local function drawShopPanel(x,y,w,h,selected)
local g=love.graphics
g.setColor(0.14,0.14,0.13,1)
roundedRect("fill",x,y,w,h,3)
g.setColor(selected and {0.975,0.955,0.88,1}
or {0.99,0.985,0.955,1})
roundedRect("fill",x+2,y+2,w-4,h-4,2)
if selected then
g.setColor(0.72,0.58,0.28,1)
roundedRect("line",x+3,y+3,w-6,h-6,2)
end
end

local function shopMoney(game)
return tonumber(game and game.save and game.save.money) or 0
end

function GoldCompat.machineMoveName(game,itemId,itemDef)
local items=game and game.data and game.data.items
local def=itemDef or (items and items[itemId])
if type(def)~="table" then return nil end
local moveId=(type(def.machine)=="table" and def.machine.move) or def.teaches
if not moveId then return nil end
local move=game and game.data and game.data.moves and game.data.moves[moveId]
local name=(move and move.name) or GoldCompat.humanizeIdentifier(moveId)
name=tostring(name or "")
return name~="" and name or nil
end

function GoldCompat.cleanItemDescription(desc)
desc=tostring(desc or "")
desc=desc:gsub("\r\n","\n"):gsub("\r","\n")

desc=desc:gsub("([%a]+)%-<NEXT>%-?([%a]+)",function(a,b)
if b:lower()=="type" then return a.."-"..b end
return a..b
end)
desc=desc:gsub("<NEXT>"," ")
desc=desc:gsub("\n"," ")
desc=desc:gsub("%s+"," ")
desc=desc:gsub("%s+([%.,!%?;:])","%1")
desc=desc:gsub("^%s+",""):gsub("%s+$","")

if desc:match("%s*%(HOLD%)%s*$") then
desc=desc:gsub("%s*%(HOLD%)%s*$","")
desc=desc:gsub("[%s%.]+$","")
desc=desc.." when held."
end

return desc
end

function GoldCompat.drawStartFinal(game, state)
return GoldCompat.sharedMenus().start(game,state)
end

function GoldCompat.drawBagActionFinal(game, state)
GoldCompat.dialogueRect=nil
local labels={}
for i,item in ipairs(state.items or {}) do
labels[i]=type(item)=="table" and tostring(item.label or item.text or "") or tostring(item)
end
return GoldCompat.drawSharedChoices(labels,state.index or 1)
end

local function drawBagFinal(game, state)
if GoldCompat.generation=="gen1"
and state and state.__gen3uiCategorizedBag
and GoldCompat.drawGoldPack then
return GoldCompat.drawGoldPack(gen1BagGoldAdapter(state),
love.graphics.getWidth(),love.graphics.getHeight())
end

local g = love.graphics
local ox,oy,sc = finalCanvas()
local x,y,w,h = 5,5,150,134

g.push("all")
g.translate(ox,oy)
g.scale(sc,sc)
g.setColor(0.08,0.08,0.07,1)
g.rectangle("fill",x,y,w,h)
g.setColor(0.99,0.985,0.95,1)
g.rectangle("fill",x+2,y+2,w-4,h-4)
drawUnifiedBorder(x,y,w,h,0)
g.pop()

finalText(Strings("BAG"),x+9,y+5,6,
{0.04,0.04,0.04,1},ox,oy,sc)
end

local function partyTopState(game, party)
if not (game and game.stack and game.stack.states and party) then return false end
local top = (game.stack.top and game.stack:top()) or game.stack.states[#game.stack.states]
return top == party
end

local function partyInStack(game, party)
if not (game and game.stack and game.stack.states and party) then return false end
for _,state in ipairs(game.stack.states) do
if state == party then return true end
end
return false
end

local STONE_ITEM_IDS={
FIRE_STONE=true,
WATER_STONE=true,
THUNDER_STONE=true,
LEAF_STONE=true,
MOON_STONE=true,
}

local function itemTargetIsStone(state)
return state and STONE_ITEM_IDS[state.__gen3uiTargetItem] == true
end

function GoldCompat.stoneAllowedForMon(game,state,mon)
if not (game and state and mon and itemTargetIsStone(state)) then
return false
end

local ok,target=pcall(Evolution.pendingFor,game,mon,{
kind="item",
item=state.__gen3uiTargetItem,
})
return ok and target ~= nil
end

local function partyShouldRenderBehindTM(game, party)
if not party then return false end
if not party.keepOpen then return false end
if not (party.tmhm or party.__gen3uiKeepTMBackground) then return false end
return partyInStack(game, party)
end

local function partyLogicalCanvas()
local sw, sh = love.graphics.getDimensions()
local raw = math.min(sw / 160, sh / 144)

local scale = math.floor(raw)
if scale < 1 then scale = raw end

local ox = math.floor((sw - 160*scale) * 0.5 + 0.5)
local oy = math.floor((sh - 144*scale) * 0.5 + 0.5)
return ox, oy, scale
end

local partySlotPanel=drawShopPanel

local function partyHPBarFinal(x,y,w,mon)
local g = love.graphics
local maxhp = math.max(1, mon.stats and mon.stats.hp or 1)
local ratio = clamp((mon.hp or 0)/maxhp,0,1)
g.setColor(0.10,0.10,0.09,1)
roundedRect("fill",x,y,w,4,1.5)
g.setColor(0.78,0.76,0.63,1)
roundedRect("fill",x+1,y+1,w-2,2,1)
local fill = (w-2)*ratio
if (mon.hp or 0)>0 then fill = math.max(1,fill) end
if fill>0 then
local r,gg,b,a = hpColor(ratio)
g.setColor(r,gg,b,a)
roundedRect("fill",x+1,y+1,fill,2,1)
end
end

local function partyTextWidth(text, size)

local sc = math.max(0.001, partyRenderScale or 1)

local pxSize = math.max(4, math.floor(size * sc + 0.5))
return GoldCompat.measureFontWidth(font(pxSize*UI_TEXT_SCALE*GoldCompat.userTextScale()),text) / sc
end

local function partyText(text, x, y, size, color, align, width)

local g = love.graphics
local sc = math.max(0.001, partyRenderScale or 1)

local sx = math.floor((partyRenderOX or 0) + x * sc + 0.5)
local sy = math.floor((partyRenderOY or 0) + y * sc + 0.5)
local pxSize = math.max(4, math.floor(size * sc + 0.5))
local pxWidth = width and math.floor(width * sc + 0.5) or nil

g.push("all")
g.origin()
printText(text, sx, sy, pxSize, color, align, pxWidth)
g.pop()
end

function GoldCompat.partyTextFitted(text,x,y,maxSize,minSize,color,align,width,maxHeight)
text=tostring(text or "")
local sc=math.max(0.001,partyRenderScale or 1)
local size=math.max(minSize or 1,maxSize or 1)
local floorSize=math.max(0.75,minSize or 1)
local f,logicalW,logicalH
repeat
local pxSize=math.max(4,math.floor(size*sc+0.5))
f=font(pxSize*UI_TEXT_SCALE*GoldCompat.userTextScale())
logicalW=GoldCompat.measureFontWidth(f,text)/sc
logicalH=f:getHeight()/sc
if (not width or logicalW<=width)
and (not maxHeight or logicalH<=maxHeight) then break end
if size<=floorSize then break end
size=math.max(floorSize,size-0.10)
until false
local pxSize=math.max(4,math.floor(size*sc+0.5))
local k=1
if width then k=math.min(k,width*sc/math.max(1,logicalW*sc+1)) end
if maxHeight then k=math.min(k,maxHeight*sc/math.max(1,logicalH*sc+1)) end

if k<.999 then
local g=love.graphics;g.push("all");g.origin()
g.translate(math.floor((partyRenderOX or 0)+x*sc+0.5),
math.floor((partyRenderOY or 0)+y*sc+0.5));g.scale(k,k)
printText(text,0,0,pxSize,color,align,width and width*sc/k)
g.pop();return
end
return partyText(text,x,y,size,color,align,width)
end

local function partyExpRatio(game, mon)
if not (game and game.data and mon) then return 0 end
return GoldCompat.experienceRatio(game.data,mon,
GoldCompat.isGen2Game(game) and "gen2" or "gen1")
end

function GoldCompat.drawPartyExpBar(game, mon, x, y, w)
local g = love.graphics
local ratio = partyExpRatio(game, mon)

g.setColor(0.10,0.18,0.24,1)
roundedRect("fill", x, y, w, 4, 1.5)

g.setColor(0.14,0.28,0.38,1)
roundedRect("fill", x+1, y+1, w-2, 2, 1)

local fill = (w-2) * ratio
if fill > 0 then
g.setColor(0.08,0.48,0.96,1)
roundedRect("fill", x+1, y+1, fill, 2, 1)
end

g.setColor(1,1,1,1)
end

local function partyMoveName(game, move)
if not move then return "---" end

local id = move.id or move.move or move.name or move
if type(id) == "string" then
local def = game.data.moves and game.data.moves[id]
return (def and def.name) or GoldCompat.humanizeIdentifier(id)
end

local def = game.data.moves and game.data.moves[id]
return (def and def.name) or tostring(id or "---")
end

local function partyMovePP(game, move)
if not move then return "" end
local pp = move.pp
local maxpp = move.maxPP or move.ppMax

if maxpp == nil then
local id = move.id or move.move or move.name or move
local def = game.data.moves and game.data.moves[id]
maxpp = def and def.pp
end

if pp ~= nil and maxpp ~= nil then
return tostring(pp).."/"..tostring(maxpp)
elseif maxpp ~= nil then
return tostring(maxpp)
end
return ""
end

-- Imported Gen 2 box records omit party-only stats. Calculate a display copy
-- with the native rules; opening the PC must not rewrite the saved record.
function GoldCompat.pcInformationMon(game,mon)
if type(mon)~="table" or mon.isEgg or mon.egg then return mon end
local gen2=GoldCompat.isGen2Game(game)
local keys=gen2 and {"hp","attack","defense","speed","specialAttack","specialDefense"}
or {"hp","attack","defense","speed","special"}
local stats=type(mon.stats)=="table" and mon.stats or {}
local complete=true
for _,key in ipairs(keys) do if type(stats[key])~="number" then complete=false;break end end
if complete then return mon end
local def=game and game.data and game.data.pokemon and game.data.pokemon[mon.species]
if not (def and type(def.baseStats)=="table") then return mon end
GoldCompat.__pcStatProviders=GoldCompat.__pcStatProviders or {}
local generation=gen2 and 2 or 1
local provider=GoldCompat.__pcStatProviders[generation]
if provider==nil then
local ok,value=pcall(require,gen2 and "src.battle.gen2.Mon" or "src.pokemon.Stats")
provider=ok and value or false;GoldCompat.__pcStatProviders[generation]=provider
end
local calc=provider and (gen2 and provider.stats or provider.calc)
if type(calc)~="function" then return mon end
local ok,calculated
if gen2 then ok,calculated=pcall(calc,def.baseStats,mon.dvs or {},mon.level or 1,mon.statExp)
else ok,calculated=pcall(calc,def,mon.level or 1,mon.dvs or {},mon.statExp) end
if not ok or type(calculated)~="table" then return mon end
local view,displayStats={},{}
for key,value in pairs(mon) do view[key]=value end
for key,value in pairs(stats) do displayStats[key]=value end
for _,key in ipairs(keys) do
if type(displayStats[key])~="number" then displayStats[key]=calculated[key] end
end
view.stats=displayStats;view.maxHp=tonumber(mon.maxHp) or displayStats.hp
return view
end

local function partyStat(mon, ...)
local stats = mon and mon.stats or {}
local keys = {...}
for _,key in ipairs(keys) do
local v = stats[key]
if v ~= nil then return v end
end
return "-"
end

function GoldCompat.drawSelectedMenuModel(game,mon,x,y,w,h,kind)
if not (mon and not mon.isEgg and not mon.egg and GoldCompat.colosseumModelsSelected(game)) then return false end
local G=love.graphics
local px,py,pw,ph
if type(G.transformPoint)=="function" then
px,py=G.transformPoint(x,y)
local ex,ey=G.transformPoint(x+w,y+h);pw,ph=math.abs(ex-px),math.abs(ey-py)
px,py=math.min(px,ex),math.min(py,ey)
else
local ox,oy,sc=partyLogicalCanvas();px,py,pw,ph=ox+x*sc,oy+y*sc,w*sc,h*sc
end
local ok,drew=pcall(GoldCompat.drawCleanResolvedPortrait,game,mon,px,py,pw,ph,kind or "menu-cell")
if ok and drew==true then return true end
return GoldCompat.drawColosseumModelStatus(game,mon,px,py,pw,ph,kind or "menu-cell",
not ok and tostring(drew) or nil)
end

function GoldCompat.drawColosseumPortrait(game,mon,x,y,w,h)
local useIcons=featureEnabled("colosseumIcons")
if GoldCompat.ColosseumUI and GoldCompat.ColosseumUI.setIconsEnabled then
pcall(GoldCompat.ColosseumUI.setIconsEnabled,useIcons)
end
if useIcons and GoldCompat.ColosseumUI and GoldCompat.ColosseumUI.drawPortrait then
local ok,drew=pcall(GoldCompat.ColosseumUI.drawPortrait,game,mon,x,y,w,h)
if ok and drew then return true end
end
if GoldCompat.drawSelectedMenuModel(game,mon,x,y,w,h,"party-card") then return true end

local ox,oy,sc=partyLogicalCanvas()
local ok,drew=pcall(GoldCompat.drawCleanResolvedPortrait,
game,mon,ox+x*sc,oy+y*sc,w*sc,h*sc,"summary")
return ok and drew or false
end

function GoldCompat.drawColosseumParty(game, state)
return GoldCompat.sharedMenus().party(game,state)
end

function GoldCompat.drawPartyMoveReplace(game, mon, x, y, w, h, learn)
if not (mon and learn) then return end

local g = love.graphics
local moves = mon.moves or {}
local moveId = learn.newMoveId
local newDef = moveId and game.data.moves[moveId] or nil
local newName = (newDef and newDef.name)
or GoldCompat.humanizeIdentifier(moveId or "MOVE")

local areaX = x + 6
local areaY = y + 63
local areaW = w - 12
local areaH = h - 67

g.setColor(0.99,0.975,0.90,1)
g.rectangle("fill",areaX,areaY,areaW,areaH)

g.setColor(0.70,0.68,0.59,1)
g.rectangle("fill",x+7,y+64,w-14,1)

partyText("REPLACE MOVE",x+8,y+65,3,{0.16,0.16,0.14,1})

partyText("NEW",x+8,y+70,2,{0.46,0.34,0.10,1})
local incoming = newName
if #incoming > 12 then incoming = incoming:sub(1,11).."." end
partyText(incoming,x+20,y+69,3,{0.06,0.06,0.06,1})

local moveTop = y + 76
local rowH = 6
local rowX = x + 7
local rowW = w - 14
local ppRight = x + w - 7
local selected = math.max(1,math.min(learn.index or 1,#moves+1))

for i=1,4 do
local mv = moves[i]
local my = moveTop + (i-1)*rowH
local isSelected = (i == selected)

if isSelected then
g.setColor(0.10,0.10,0.09,1)
roundedRect("fill",rowX,my-1,rowW,6,1)
end

if mv then
local name = partyMoveName(game,mv)
if #name > 12 then name = name:sub(1,11).."." end
local col = isSelected and {1,1,1,1} or {0.06,0.06,0.06,1}
partyText(name,x+10,my,2,col)

local pp = partyMovePP(game,mv)
if pp ~= "" then
local pw = partyTextWidth(pp,2)
partyText(pp,ppRight-pw,my,2,
isSelected and {1,1,1,1} or {0.20,0.20,0.18,1})
end
else
partyText("---",x+10,my,2,
isSelected and {1,1,1,1} or {0.38,0.38,0.34,1})
end
end

g.setColor(1,1,1,1)
end

local function drawPartyDetails(game, mon, x, y, w, h)
if not mon then return end

local g = love.graphics
local moves = mon.moves or {}

local detailDividerY = y + 64
g.setColor(0.70,0.68,0.59,1)
g.rectangle("fill", x+7, detailDividerY, w-14, 1)

GoldCompat.partyTextFitted("MOVES",x+8,detailDividerY+1.5,2.15,1.55,
{0.16,0.16,0.14,1},"left",w-16,3.2)

local statsDividerY = y + h - 13
local moveTop = detailDividerY + 4.5
local moveBottom = statsDividerY - 1
local moveRowH = math.max(4.25,(moveBottom-moveTop)/4)
local rowX,rowW=x+7,w-14
local ppW=15
local nameW=rowW-ppW-3

for i=1,4 do
local m=moves[i]
local my=moveTop+(i-1)*moveRowH
local name=partyMoveName(game,m)
local pp=partyMovePP(game,m)

g.setColor(i%2==1 and {0.86,0.85,0.79,0.42} or {0.93,0.92,0.86,0.28})
roundedRect("fill",rowX,my-0.35,rowW,moveRowH-0.35,0.8)
if i<4 then
g.setColor(0.74,0.72,0.65,0.58)
g.rectangle("fill",rowX+1,my+moveRowH-0.55,rowW-2,0.35)
end

GoldCompat.partyTextFitted(name,rowX+2,my+0.25,2.15,1.35,
{0.06,0.06,0.06,1},"left",nameW,moveRowH-0.8)
if pp~="" then
GoldCompat.partyTextFitted(pp,rowX+rowW-ppW,my+0.25,1.85,1.20,
{0.20,0.20,0.18,1},"right",ppW-2,moveRowH-0.8)
end
end

g.setColor(0.74,0.72,0.64,1)
g.rectangle("fill", x+7, statsDividerY, w-14, 1)

local stats = {
{"ATK", partyStat(mon,"attack","atk")},
{"DEF", partyStat(mon,"defense","def")},
{"SPD", partyStat(mon,"speed","spd")},
{"SPC", partyStat(mon,"special","spc","specialAttack")},
}

local innerX = x + 7
local innerW = w - 14
local colW = innerW / 4
local labelY = statsDividerY + 1
local valueY = statsDividerY + 4

for i,s in ipairs(stats) do
local colX = innerX + (i-1)*colW
local label = s[1]
local value = tostring(s[2])

local lw = partyTextWidth(label, 2)
local vw = partyTextWidth(value, 3)

partyText(label, colX + (colW-lw)/2, labelY, 2, {0.25,0.25,0.22,1})
partyText(value, colX + (colW-vw)/2, valueY, 3, {0.06,0.06,0.06,1})
end
end

function GoldCompat.totalStoredPokemon(save)
if not save then return 0 end

local boxes=save.boxes
or save.pcBoxes
or save.storage
or save.pokemonBoxes

if type(boxes)=="table" then
local total=0
for _,box in pairs(boxes) do
if type(box)=="table" then

local entries=box.pokemon or box.mons or box.slots or box
if type(entries)=="table" then
for _,mon in pairs(entries) do
if type(mon)=="table" and (mon.species or mon.nickname or mon.level) then
total=total+1
end
end
end
end
end
return total
end

local ok,active=pcall(Boxes.active,save)
if ok and type(active)=="table" then return #active end

return 0
end

function GoldCompat.pcSelectedMon(game,state)
if not state then return nil end
if state.__colosseumPcSource then return state.__colosseumPcSource[state.index or 1] end

if state.__gen3uiPCList then
local title=tostring(state.title or ""):upper()
local source=nil
if title=="PARTY (DEPOSIT)" then
source=game.save and game.save.party or {}
elseif title:find("(WITHDRAW)",1,true) or title:find("(RELEASE)",1,true) then
source=Boxes.active(game.save)
end
if source then
local index=math.max(1,math.min(state.index or 1,#source))
return source[index]
end
end

return nil
end

local function drawPCBackground(game,title,subtitle)
local g=love.graphics

drawColosseumRunoffPanel(2,3,156,135,18)
GoldCompat.setUIColor("surface",0.006,0.028,0.031,0.84)
g.polygon("fill",7,24,162,24,162,126,11,126,7,122)
GoldCompat.setUIColor("trim",0.19,0.46,0.43,0.72)
g.line(8,24,159,24)
local headerTitle=title or "POKéMON PC"
local titleSize=4.2
local titleLimit=subtitle and 104 or 140
while titleSize>2.8 and partyTextWidth(headerTitle,titleSize)>titleLimit do
titleSize=titleSize-0.15
end
partyText(headerTitle,9,9,titleSize,{0.91,1.00,0.94,1},"left",titleLimit)

if subtitle and subtitle~="" then
local tw=partyTextWidth(subtitle,2.5)
partyText(subtitle,151-tw,11,2.5,{0.49,0.86,0.69,1})
end
end

local function drawPCGlassPanel(x,y,w,h,selected)
local g=love.graphics

GoldCompat.setUIColor(selected and "selection" or "surface",selected and {0.030,0.145,0.140,0.96}
or {0.008,0.047,0.051,0.84})
roundedRect("fill",x,y,w,h,2.3)
GoldCompat.setUIColor(selected and "accent" or "trim",selected and {0.36,0.73,0.67,0.98}
or {0.24,0.51,0.49,0.88})
if h>30 and modRef.exports.uiPresentation.border(g,"round",x,y,w,h,2.3,.28) then return end
g.setLineWidth(selected and 1.05 or 0.9)
roundedRect("line",x,y,w,h,2.3)

end

function GoldCompat.drawPCPortraitLocator(x,y,h)
local g=love.graphics
GoldCompat.setUIColor("accent",1.00,0.36,0.16,1)
roundedRect("fill",x,y,1.05,math.max(2,h),0.48)
end

function GoldCompat.drawPCSelectionRail(x,y,w,h)
local g=love.graphics

GoldCompat.setUIColor("selection",0.035,0.175,0.165,0.95)
roundedRect("fill",x,y,w,h,1.8)
GoldCompat.setUIColor("accent",0.34,0.68,0.64,0.90)
g.setLineWidth(0.9)
roundedRect("line",x,y,w,h,1.8)
GoldCompat.setUIColor("accent",1.00,0.36,0.16,1)
roundedRect("fill",x+2,y+1.6,1.1,math.max(1,h-3.2),0.45)
end

local function drawPCCompactIcon(game,mon,x,y,w,h,selected,blink)
local useColosseumIcons=featureEnabled("colosseumIcons")
if GoldCompat.ColosseumUI and GoldCompat.ColosseumUI.setIconsEnabled then
pcall(GoldCompat.ColosseumUI.setIconsEnabled,useColosseumIcons)
end
local iconDrew=false
if useColosseumIcons and GoldCompat.ColosseumUI
and GoldCompat.ColosseumUI.drawPortrait then

local ok,drew=pcall(GoldCompat.ColosseumUI.drawPortrait,game,mon,
x+1,y+0.75,w-2,h-1.5)
iconDrew=ok and drew==true
end
if not iconDrew then iconDrew=GoldCompat.drawSelectedMenuModel(game,mon,x,y,w,h,"pc-cell") end
if not iconDrew then GoldCompat.drawPartyIcon(game,mon,x,y,false,blink or 0) end
return iconDrew
end

local function pcItemName(game,id)
local def=game and game.data and game.data.items and game.data.items[id]
local name=(def and def.name) or id or "ITEM"
return GoldCompat.humanizeIdentifier(name):upper()
end

local function pcItemRowsFromNativeList(game,items,source)
local rows={}
for _,item in ipairs(items or {}) do
local id=item and (item.value or item.id)
if id then
local raw=source and source[id]
local count=tonumber(raw)
if not count and item.right then
count=tonumber(tostring(item.right):match("(%d+)$"))
end
count=count or tonumber(item.count) or 1
if count>0 then
local def=game and game.data and game.data.items and game.data.items[id]
rows[#rows+1]={
id=id,
name=pcItemName(game,id),
count=count,
order=(def and tonumber(def.index)) or math.huge,
description=def and def.description or nil,
}
end
end
end
return rows
end

local function pcItemRowsForState(game,state,mode,bagRows,pcRows,save)
if not state then return bagRows,pcRows,nil end

if state.__gen3uiPCItemList then
if mode=="DEPOSIT" then
bagRows=pcItemRowsFromNativeList(game,state.items,(save or {}).inventory)
elseif mode=="WITHDRAW" or mode=="TOSS" then
pcRows=pcItemRowsFromNativeList(game,state.items,(save or {}).pcItems)
end
end

local pocketLabel=nil
if mode=="DEPOSIT" and state.pack then
local pack=state.pack
local nativeRows={}
for _,row in ipairs(pack.rows or {}) do
local id=row and (row.id or row.value)
if id then
nativeRows[#nativeRows+1]={
id=id,
name=pcItemName(game,id),
count=tonumber(row.count) or tonumber((save or {}).inventory and (save or {}).inventory[id]) or 1,
description=row.description,
}
end
end
bagRows=nativeRows
if type(pack.pocket)=="function" then
local ok,pocket=pcall(pack.pocket,pack)
if ok and pocket then pocketLabel=tostring(pocket.label or pocket.id or "") end
end
end

return bagRows,pcRows,pocketLabel
end

local function pcItemRowIndex(rows,id)
if not id then return nil end
for i,row in ipairs(rows or {}) do
if row.id==id then return i end
end
return nil
end

local function pcItemStateMode(state)
local explicit=tostring(state and state.__gen3uiPCItemMode or ""):upper()
if explicit~="" then return explicit end
local phase=tostring(state and state.phase or "menu"):upper()
if phase=="WITHDRAW" or phase=="DEPOSIT" or phase=="TOSS" then return phase end
return "MENU"
end

local function pcItemSelectedId(state,mode)
if not state then return nil end
if state.__gen3uiPCItemList then
local item=state.items and state.items[state.index or 1]
return item and (item.value or item.id) or nil
end
if mode=="DEPOSIT" and state.pack then
local pack=state.pack
local row=pack.rows and pack.rows[pack.index or 1]
return row and (row.id or row.value) or nil
end
if (mode=="WITHDRAW" or mode=="TOSS") and state.rows then
local row=state.rows[state.listIndex or 1]
return row and (row.id or row.value) or nil
end
return nil
end

local function pcItemVisualKind(game,row)
local id=GoldCompat.humanizeIdentifier(row and row.id or ""):upper()
local def=game and game.data and game.data.items and row and game.data.items[row.id]
local pocket=def and tostring(def.pocket or ""):upper() or ""
if (def and (def.machine or def.teaches or def.tmNumber))
or id:match("^TM%d") or id:match("^HM%d") then
return "machine"
end
local okBall,isBall=pcall(ItemEffects.isBall,row and row.id)
if pocket=="BALL" or (okBall and isBall) or id:find("BALL",1,true) then
return "ball"
end
if id:find("BERRY",1,true) then return "berry" end
if id:find("POTION",1,true) or id:find("HEAL",1,true)
or id:find("ANTIDOTE",1,true) or id:find("AWAKEN",1,true)
or id:find("RESTORE",1,true) or id:find("REVIVE",1,true)
or id:find("PARLYZ",1,true) or id:find("PARALY",1,true) then
return "heal"
end
if id:find("X ATTACK",1,true) or id:find("X DEFEND",1,true)
or id:find("X SPEED",1,true) or id:find("X SPECIAL",1,true)
or id:find("DIRE HIT",1,true) or id:find("GUARD SPEC",1,true) then
return "battle"
end
if pocket=="KEY_ITEM" or (def and def.keyItem) then return "key" end
return "item"
end

local function drawPCItemIcon(game,row,cx,cy,r,selected)
local G=love.graphics
local kind=pcItemVisualKind(game,row)
local edge=selected and {1.00,0.48,0.20,1} or {0.34,0.78,0.70,1}
local face=selected and {0.98,0.74,0.31,0.96} or {0.31,0.62,0.58,0.96}
local dark={0.02,0.08,0.085,1}
G.setLineWidth(0.85)

if kind=="ball" then
G.setColor(face); G.circle("fill",cx,cy,r)
G.setColor(edge); G.circle("line",cx,cy,r)
G.line(cx-r,cy,cx+r,cy)
G.setColor(dark); G.circle("fill",cx,cy,math.max(0.8,r*0.30))
G.setColor(edge); G.circle("line",cx,cy,math.max(0.8,r*0.30))
elseif kind=="heal" then
G.setColor(face); roundedRect("fill",cx-r*0.68,cy-r*0.48,r*1.36,r*1.24,0.7)
G.setColor(edge); roundedRect("line",cx-r*0.68,cy-r*0.48,r*1.36,r*1.24,0.7)
G.rectangle("fill",cx-r*0.30,cy-r*0.85,r*0.60,r*0.35)
G.setColor(dark)
G.rectangle("fill",cx-0.40,cy-r*0.18,0.80,r*0.62)
G.rectangle("fill",cx-r*0.31,cy+0.02,r*0.62,0.80)
elseif kind=="berry" then
G.setColor(face); G.circle("fill",cx-0.8,cy+0.5,r*0.72)
G.circle("fill",cx+1.0,cy+0.7,r*0.62)
G.setColor(edge); G.circle("line",cx-0.8,cy+0.5,r*0.72)
G.setColor(face); G.polygon("fill",cx,cy-r*0.2,cx+r*0.75,cy-r*0.75,cx+r*0.15,cy-r*0.82)
elseif kind=="machine" then
G.setColor(face); roundedRect("fill",cx-r,cy-r*0.72,r*2,r*1.44,0.8)
G.setColor(edge); roundedRect("line",cx-r,cy-r*0.72,r*2,r*1.44,0.8)
G.setColor(dark); G.circle("fill",cx,cy,r*0.34)
G.setColor(edge); G.circle("line",cx,cy,r*0.34)
elseif kind=="key" then
G.setColor(face); G.circle("line",cx-r*0.35,cy-r*0.20,r*0.48)
G.setLineWidth(1.1); G.line(cx,cy,cx+r*0.90,cy+r*0.65)
G.line(cx+r*0.55,cy+r*0.40,cx+r*0.88,cy+r*0.12)
elseif kind=="battle" then
G.setColor(face)
G.polygon("fill",cx,cy-r,cx+r*0.82,cy-r*0.22,cx+r*0.52,cy+r,cx-r*0.52,cy+r,cx-r*0.82,cy-r*0.22)
G.setColor(edge)
G.polygon("line",cx,cy-r,cx+r*0.82,cy-r*0.22,cx+r*0.52,cy+r,cx-r*0.52,cy+r,cx-r*0.82,cy-r*0.22)
G.line(cx-r*0.34,cy,cx+r*0.34,cy)
G.line(cx,cy-r*0.34,cx,cy+r*0.34)
else
G.setColor(face); roundedRect("fill",cx-r*0.78,cy-r*0.78,r*1.56,r*1.56,0.8)
G.setColor(edge); roundedRect("line",cx-r*0.78,cy-r*0.78,r*1.56,r*1.56,0.8)
G.line(cx-r*0.46,cy,cx+r*0.46,cy)
end
G.setColor(1,1,1,1)
end

local function drawPCListFinal(game,state,suppressFooter)
local ox,oy,sc=partyLogicalCanvas()
local g=love.graphics
partyRenderOX,partyRenderOY,partyRenderScale=ox,oy,sc

g.push("all")
g.translate(ox,oy)
g.scale(sc,sc)

local title=tostring(state.__colosseumPcTitle or state.title or "POKéMON PC")
drawPCBackground(game,title,
("BOX %d"):format(game.save.currentBox or 1))

local mon=state.__colosseumPcSelected or GoldCompat.pcSelectedMon(game,state)
local lx,ly,lw,lh=4,23,69,101
partySlotPanel(lx,ly,lw,lh,true)

if mon then
local def=game.data.pokemon[mon.species]
local name=mon.nickname or (def and def.name) or "POKéMON"
partyText(name,lx+7,ly+5,6,{0.06,0.06,0.06,1})

local lv="Lv."..tostring(mon.level or "?")
local lvw=partyTextWidth(lv,5)
partyText(lv,lx+lw-7-lvw,ly+6,5,{0.06,0.06,0.06,1})

g.pop()
local drew=GoldCompat.drawPcInformationPortrait(game,mon,
ox+(lx+8)*sc,oy+(ly+16)*sc,30*sc,27*sc)
g.push("all"); g.translate(ox,oy); g.scale(sc,sc)
if not drew then
GoldCompat.drawPartyIcon(game,mon,lx+7,ly+19,true,state.blink or 0)
end

local maxhp=mon.stats and mon.stats.hp
if maxhp then
local hp=("%d/%d"):format(mon.hp or 0,math.max(1,maxhp))
local hpw=partyTextWidth(hp,4)
local hpX=lx+lw-7-hpw
partyText("HP",lx+9,ly+44,4,{0.08,0.08,0.08,1})
partyHPBarFinal(lx+21,ly+45,math.max(18,hpX-(lx+21)-3),mon)
partyText(hp,hpX,ly+44,4,{0.08,0.08,0.08,1})
else
partyText("STORED POKéMON",lx+9,ly+45,3,{0.28,0.28,0.24,1})
end

drawPartyDetails(game,mon,lx,ly,lw,lh)
else
partyText("NO POKéMON",lx+16,ly+46,5,{0.25,0.25,0.22,1})
end

local items=state.items or {}
local rx,rw=77,79
local selectedIndex=math.max(1,math.min(state.index or 1,math.max(1,#items)))

local firstVisible=1
if selectedIndex>6 then
firstVisible=selectedIndex-5
end
if #items>6 then
firstVisible=math.min(firstVisible,#items-5)
end
firstVisible=math.max(1,firstVisible)

for row=1,6 do
local itemIndex=firstVisible+row-1
local item=items[itemIndex]
local y=23+(row-1)*17
if item then
local selected=itemIndex==selectedIndex
partySlotPanel(rx,y,rw,16,selected)
local label=tostring(item.label or "")
partyText(label,rx+7,y+3,3,
{0.06,0.06,0.06,1},"left",rw-14)
else
partySlotPanel(rx,y,rw,16,false)
end
end

if not suppressFooter then
g.setColor(0.08,0.08,0.08,1)
g.rectangle("fill",4,127,152,13)
local up=tostring(state.__colosseumPcTitle or state.title or ""):upper()
local footer="Choose a POKéMON."
if up:find("WITHDRAW",1,true) then
footer="Withdraw which POKéMON?"
elseif up:find("DEPOSIT",1,true) then
footer="Deposit which POKéMON?"
elseif up:find("RELEASE",1,true) then
footer="Release which POKéMON?"
elseif up=="CHANGE BOX" then
footer="Choose a BOX."
end
partyText(footer,9,129,4,{0.98,0.98,0.96,1},"left",142)
end

g.pop()
end

local drawPCListFinalLegacy=drawPCListFinal

local function drawPCBadgeListFinal(game,state,suppressFooter)
local title=GoldCompat.cleanPcText(tostring(state.__colosseumPcTitle or state.title or "POKéMON PC"))
:gsub("<PK><MN>","POKéMON"):gsub("#MON","POKéMON")
if title:upper()=="CHANGE BOX" then
return drawPCListFinalLegacy(game,state,suppressFooter)
end
local ox,oy,sc=partyLogicalCanvas()
local g=love.graphics
partyRenderOX,partyRenderOY,partyRenderScale=ox,oy,sc

g.push("all")
g.translate(ox,oy)
g.scale(sc,sc)

drawPCBackground(game,title,state.__colosseumPcParty and "PARTY POKéMON"
or ("BOX %d"):format(state.__colosseumPcBoxIndex or game.save.currentBox or 1))

local mon=state.__colosseumPcSelected or GoldCompat.pcSelectedMon(game,state)
local lx,ly,lw,lh=6,25,51,100
drawPCGlassPanel(lx,ly,lw,lh,false)
if mon then
local statMon=GoldCompat.pcInformationMon(game,mon)
local def=game.data.pokemon and game.data.pokemon[mon.species]
local name=tostring(mon.nickname or (def and def.name) or "POKéMON")
local nameSize=3.2
while nameSize>2.0 and partyTextWidth(name,nameSize)>lw-27 do
nameSize=nameSize-0.15
end
partyText(name,lx+5,ly+4,nameSize,{0.97,0.99,1.00,1},"left",lw-27)
local lv="Lv."..tostring(mon.level or "?")
partyText(lv,lx+lw-4-partyTextWidth(lv,2.4),ly+5,2.4,{0.98,0.84,0.35,1})

g.setColor(0.01,0.04,0.07,0.72)
roundedRect("fill",lx+5,ly+13,lw-10,27,3)
g.setColor(0.34,0.69,0.78,0.86)
roundedRect("line",lx+5,ly+13,lw-10,27,3)

g.pop()
local drew=GoldCompat.drawPcInformationPortrait(game,mon,
ox+(lx+8)*sc,oy+(ly+14)*sc,(lw-16)*sc,25*sc)
g.push("all")
g.translate(ox,oy)
g.scale(sc,sc)
if not drew then
GoldCompat.drawPartyIcon(game,mon,lx+17,ly+18,true,state.blink or 0)
end

local maxhp=tonumber(statMon.maxHp) or (statMon.stats and tonumber(statMon.stats.hp))
if maxhp and maxhp>0 then
local hpNow=tonumber(mon.hp) or maxhp
local hp=("%d/%d"):format(hpNow,maxhp)
partyText("HP",lx+5,ly+43,2.2,{0.55,0.90,0.95,1})
g.setColor(0.01,0.04,0.05,0.88)
roundedRect("fill",lx+14,ly+44,lw-19,3,1.5)
local ratio=math.max(0,math.min(1,hpNow/maxhp))
local r,gg,b=hpColor(ratio)
g.setColor(r,gg,b,1)
roundedRect("fill",lx+15,ly+45,math.max(1,(lw-21)*ratio),1.2,0.6)
partyText(hp,lx+lw-5-partyTextWidth(hp,2.0),ly+48,2.0,
{0.90,0.97,0.98,1})
end

partyText("MOVES",lx+5,ly+54,2.0,{0.48,0.89,1.00,1})
local moveNameX=lx+6
local ppRight=lx+lw-5
local moveNameW=lw-23
for i=1,4 do
local move=mon.moves and mon.moves[i]
local moveName=partyMoveName(game,move)
local pp=partyMovePP(game,move)
local yy=ly+59+(i-1)*4.8
local size=2.05
while size>1.42 and partyTextWidth(moveName,size)>moveNameW do size=size-0.10 end
partyText(moveName,moveNameX,yy,size,{0.94,0.97,0.96,1},"left",moveNameW)
if pp~="" then
partyText(pp,ppRight-partyTextWidth(pp,1.48),yy+0.35,1.48,
{0.66,0.82,0.85,1},"left",16)
end
end

partyText("STATS",lx+5,ly+78.5,2.0,{0.40,0.96,0.60,1})
local gen2Stats=GoldCompat.isGen2Game(game)
or (mon.stats and mon.stats.specialDefense~=nil)
local statRows
if gen2Stats then
statRows={
{"ATK",partyStat(statMon,"attack","atk"),"DEF",partyStat(statMon,"defense","def")},
{"SPA",partyStat(statMon,"specialAttack","spAtk"),"SDF",partyStat(statMon,"specialDefense","spDef")},
{"SPD",partyStat(statMon,"speed","spd"),nil,nil},
}
else
statRows={
{"ATK",partyStat(statMon,"attack","atk"),"DEF",partyStat(statMon,"defense","def")},
{"SPD",partyStat(statMon,"speed","spd"),"SPC",partyStat(statMon,"special","spc","specialAttack")},
}
end
local statRowH=math.min(4.8,(lh-2-83.5)/#statRows)
local statColW=(lw-11)/2
for i,row in ipairs(statRows) do
local yy=ly+83.5+(i-1)*statRowH
GoldCompat.partyTextFitted(row[1].." "..tostring(row[2]),lx+6,yy,1.68,1.2,
{0.91,0.97,0.94,1},"left",statColW,statRowH)
if row[3] then
local right=row[3].." "..tostring(row[4])
GoldCompat.partyTextFitted(right,lx+lw-5-statColW,yy,1.68,1.2,
{0.91,0.97,0.94,1},"right",statColW,statRowH)
end
end
else
partyText("SELECT A",lx+12,ly+42,2.8,{0.72,0.90,0.94,1})
partyText("BADGE",lx+15,ly+50,3.4,{0.96,0.99,1.00,1})
end

local items=state.items or {}
local upperTitle=title:upper()
local pcMode=tostring(state.__colosseumPcMode or ""):upper()
local source=state.__colosseumPcSource or {}
if not state.__colosseumPcSource and upperTitle=="PARTY (DEPOSIT)" then
source=game.save and game.save.party or {}
elseif not state.__colosseumPcSource and (upperTitle:find("(WITHDRAW)",1,true)
or upperTitle:find("(RELEASE)",1,true)) then
source=Boxes.active(game.save)
end
local selectedIndex=math.max(1,math.min(state.index or 1,math.max(1,#items)))
local gridCount=math.min(20,#source)
local gx,gy,gw,gh=60,25,94,100
drawPCGlassPanel(gx,gy,gw,gh,false)
local partyDeposit=state.__colosseumPcParty or (pcMode=="DEPOSIT"
or upperTitle:find("DEPOSIT",1,true)~=nil) and #source<=6
if partyDeposit then

local rowH=13.8
local gap=1.55
for idx,badgeMon in ipairs(source) do
if idx>6 then break end
local bx=gx+3
local by=gy+3+(idx-1)*(rowH+gap)
local bw=gw-6
local selected=idx==selectedIndex
drawPCGlassPanel(bx,by,bw,rowH,selected)

if selected then GoldCompat.drawPCPortraitLocator(bx+1.0,by+2.2,rowH-4.4) end
drawPCCompactIcon(game,badgeMon,bx+3,by+1.2,12.5,11.2,
selected,state.blink or 0)

local badgeDef=game.data.pokemon and game.data.pokemon[badgeMon.species]
local badgeName=tostring(badgeMon.nickname or (badgeDef and badgeDef.name) or "POKéMON")
local nameSize=2.15
while nameSize>1.45 and partyTextWidth(badgeName,nameSize)>35 do
nameSize=nameSize-0.10
end
partyText(badgeName,bx+18,by+2,nameSize,{0.95,0.99,1.00,1},"left",35)
local badgeLevel="Lv"..tostring(badgeMon.level or "?")
partyText(badgeLevel,bx+56,by+2,1.75,{1.00,0.84,0.31,1})

local maxhp=tonumber(badgeMon.maxHp)
or (badgeMon.stats and tonumber(badgeMon.stats.hp))
if maxhp and maxhp>0 then
local hpNow=tonumber(badgeMon.hp) or maxhp
local ratio=math.max(0,math.min(1,hpNow/maxhp))
g.setColor(0.01,0.03,0.04,0.92)
roundedRect("fill",bx+18,by+9,bw-43,2.4,1.2)
local r,gg,b=hpColor(ratio)
g.setColor(r,gg,b,1)
roundedRect("fill",bx+18.5,by+9.5,math.max(1,(bw-44)*ratio),1.3,0.65)
local hp=("%d/%d"):format(hpNow,maxhp)
partyText(hp,bx+bw-3-partyTextWidth(hp,1.55),by+8.3,1.55,
{0.82,0.94,0.96,1})
end
end
else
local cols,rows=4,5
local gap=1.5
local cellW=(gw-6-gap*(cols-1))/cols
local cellH=(gh-6-gap*(rows-1))/rows
for idx=1,cols*rows do
local col=(idx-1)%cols
local row=math.floor((idx-1)/cols)
local bx=gx+3+col*(cellW+gap)
local by=gy+3+row*(cellH+gap)
local badgeMon=source[idx]
local selected=idx==selectedIndex and idx<=gridCount
drawPCGlassPanel(bx,by,cellW,cellH,selected)
if selected then

GoldCompat.drawPCPortraitLocator(bx+1.0,by+2.4,math.max(2,cellH-9.2))
end
if badgeMon then
local badgeDef=game.data.pokemon and game.data.pokemon[badgeMon.species]
local badgeName=tostring(badgeMon.nickname or (badgeDef and badgeDef.name) or "POKéMON")

local useColosseumIcons=featureEnabled("colosseumIcons")
if GoldCompat.ColosseumUI and GoldCompat.ColosseumUI.setIconsEnabled then
pcall(GoldCompat.ColosseumUI.setIconsEnabled,useColosseumIcons)
end
local iconDrew=false
if not iconDrew and useColosseumIcons and GoldCompat.ColosseumUI
and GoldCompat.ColosseumUI.drawPortrait then
local ok,drew=pcall(GoldCompat.ColosseumUI.drawPortrait,
game,badgeMon,bx+2,by+2,cellW-4,cellH-7)
iconDrew=ok and drew==true
end
if not iconDrew then
iconDrew=GoldCompat.drawSelectedMenuModel(game,badgeMon,bx+2,by+2,cellW-4,cellH-7,"pc-badge")
end
if not iconDrew then GoldCompat.drawPartyIcon(game,badgeMon,bx+3,by+2,false,state.blink or 0) end
local badgeLevel="Lv"..tostring(badgeMon.level or "?")
local levelSize=1.35
local levelW=partyTextWidth(badgeLevel,levelSize)
g.setColor(0.01,0.03,0.05,0.78)
roundedRect("fill",bx+cellW-levelW-2.2,by+1.3,levelW+1.5,3.5,1)
partyText(badgeLevel,bx+cellW-levelW-1.5,by+2,levelSize,
{1.00,0.84,0.31,1})
local badgeSize=1.65
while badgeSize>1.15 and partyTextWidth(badgeName,badgeSize)>cellW-3 do
badgeSize=badgeSize-0.10
end
partyText(badgeName,bx+1.5,by+cellH-4.2,badgeSize,
{0.95,0.99,1.00,1},"center",cellW-3)
else
partyText("-",bx+(cellW-partyTextWidth("-",2))/2,by+cellH/2-2,2,
{0.28,0.55,0.64,0.70})
end
end
end

local footer=state.__colosseumPcFooter or "Choose a POKéMON."
if not suppressFooter then
if pcMode=="WITHDRAW" or upperTitle:find("WITHDRAW",1,true) then
footer="Withdraw which POKéMON?"
elseif pcMode=="DEPOSIT" or upperTitle:find("DEPOSIT",1,true) then
footer="Deposit which POKéMON?"
elseif pcMode=="RELEASE" or upperTitle:find("RELEASE",1,true) then
footer="Release which POKéMON?"
elseif upperTitle=="CHANGE BOX" then
footer="Choose a BOX."
end
footer=GoldCompat.cleanPcText(footer)
:gsub("<PK><MN>","POKéMON"):gsub("#MON","POKéMON")
local cancelSelected=selectedIndex>gridCount
GoldCompat.setUIColor(cancelSelected and "selection" or "surface",cancelSelected and {0.055,0.27,0.24,0.96}
or {0.006,0.035,0.039,0.92})
roundedRect("fill",6,127,148,9,2.5)
GoldCompat.setUIColor(cancelSelected and "accent" or "trim",cancelSelected and {0.27,0.96,0.51,1}
or {0.25,0.57,0.54,0.9})
roundedRect("line",6,127,148,9,2.5)
partyText(footer,9,129,2.15,{0.96,0.99,1.00,1},"left",112)
partyText(cancelSelected and "A: BACK" or "B: BACK",130,129,1.9,
{0.77,0.92,0.96,1})
end

g.pop()
end

drawPCListFinal=drawPCBadgeListFinal

local function drawPartyFinal(game, state)
if featureEnabled("colosseumPokemonMenu") then
return GoldCompat.drawColosseumParty(game,state)
end

local party = state.party or (game.save and game.save.party) or {}
local ox,oy,sc = partyLogicalCanvas()
local g = love.graphics

partyRenderOX, partyRenderOY, partyRenderScale = ox, oy, sc

g.push("all")
g.translate(ox,oy)
g.scale(sc,sc)

g.setColor(0.94,0.93,0.87,1)
g.rectangle("fill",0,0,160,144)

g.setColor(0.08,0.08,0.08,1)
g.rectangle("fill",4,4,152,16)
g.setColor(0.99,0.985,0.955,1)
g.rectangle("fill",5,5,150,14)
partyText(Strings("POKéMON"),10,6,6,{0.06,0.06,0.06,1})

if #party == 0 then
GoldCompat.owText(Strings("No POKéMON!"),12,62,10,{0.06,0.06,0.06,1})
g.pop()
return
end

local selected = clamp(state.index or 1,1,#party)
local mon = party[selected]
local def = mon and game.data.pokemon[mon.species]

local lx,ly,lw,lh = 4,23,74,101
partySlotPanel(lx,ly,lw,lh,true)

if mon then

local drewBattlePortrait=false
g.push("all"); g.origin()
drewBattlePortrait=GoldCompat.drawStatsInformationPortrait(
game,mon,
ox+(lx+7)*sc,oy+(ly+15)*sc,
31*sc,27*sc)
g.pop()
if not drewBattlePortrait then
GoldCompat.drawPartyIcon(game,mon,lx+6,ly+18,true,state.blink or 0)
end

local name = mon.nickname or (def and def.name) or "POKéMON"
partyText(name,lx+7,ly+5,6,{0.06,0.06,0.06,1})

local lv = "Lv."..tostring(mon.level or "?")
local lvw = partyTextWidth(lv,5)
partyText(lv,lx+lw-7-lvw,ly+6,5,{0.06,0.06,0.06,1})

local hpY = ly + 43
local hpLabelX = lx + 9
local hpBarX = lx + 21

local hp = ("%d/%d"):format(mon.hp or 0,
math.max(1,mon.stats and mon.stats.hp or 1))
local hpw = partyTextWidth(hp,4)
local hpValueX = lx + lw - 7 - hpw
local hpBarW = math.max(18, hpValueX - hpBarX - 3)

partyText("HP",hpLabelX,hpY,4,{0.08,0.08,0.08,1})
partyHPBarFinal(hpBarX,hpY+1,hpBarW,mon)
partyText(hp,hpValueX,hpY,4,{0.08,0.08,0.08,1})

local st = owStatus(mon)
if st then
partyText(st,lx+9,ly+51,4,
st=="FNT" and {0.52,0.10,0.08,1} or {0.40,0.15,0.44,1})
end

partyText("EXP",lx+9,ly+58,3,{0.34,0.45,0.50,1})
GoldCompat.drawPartyExpBar(game,mon,lx+21,ly+59,lw-29)

local integratedLearn = State.activeMoveLearn
if state.__gen3uiGoldBattleMoveParty then
integratedLearn=State.activeGoldBattleMoveLearn
end
local goldIntegrated=state.__gen3uiGoldBattleMoveParty
and integratedLearn and integratedLearn.mon==mon
local battleIntegrated =
State.activeBattleMoveLearn
and State.activeBattleMoveLearn.selecting
and State.activeBattleMoveLearn.mon == mon
and state.__gen3uiBattleMoveParty

if battleIntegrated then
integratedLearn=State.activeBattleMoveLearn
end

if integratedLearn and integratedLearn.selecting
and integratedLearn.mon == mon
and (goldIntegrated or battleIntegrated
or canIntegrateMoveLearn(game, integratedLearn)) then
GoldCompat.drawPartyMoveReplace(game,mon,lx,ly,lw,lh,integratedLearn)
else
drawPartyDetails(game,mon,lx,ly,lw,lh)
end
end

local rx,rw = 80,76
local slotH,gap = 16,1
for i,m in ipairs(party) do
if i > 6 then break end
local y = 23 + (i-1)*(slotH+gap)
local isSelected = i == selected
local d = game.data.pokemon[m.species]

if isSelected then
g.setColor(0.10,0.10,0.10,1)
roundedRect("fill",rx,y,rw,slotH,3)
g.setColor(0.985,0.975,0.92,1)
roundedRect("fill",rx+2,y+2,rw-4,slotH-4,2)

g.setColor(0.62,0.48,0.20,1)
roundedRect("line",rx+3,y+3,rw-6,slotH-6,2)
g.setColor(1,1,1,1)
else
partySlotPanel(rx,y,rw,slotH,false)
end

if not GoldCompat.drawColosseumPortrait(game,m,rx+2,y,16,16) then GoldCompat.drawPartyIcon(game,m,rx+2,y,false,state.blink or 0) end

local name = m.nickname or (d and d.name) or "POKéMON"
partyText(name,rx+19,y+1,4,{0.06,0.06,0.06,1})

local lv = "Lv."..tostring(m.level or "?")
local lvw = partyTextWidth(lv,5)
partyText(lv,rx+rw-4-lvw,y+1,4,{0.06,0.06,0.06,1})

if state.tmhm then
local canLearn = false
local monDef = game.data.pokemon[m.species]
for _,moveId in ipairs((monDef and monDef.tmhm) or {}) do
if moveId == state.tmhm.move then
canLearn = true
break
end
end

local ableText = canLearn and "ABLE" or "NOT ABLE"
local ableW = partyTextWidth(ableText,3)
partyText(ableText,rx+rw-5-ableW,y+8,3,
canLearn and {0.16,0.42,0.20,1} or {0.46,0.14,0.12,1})

elseif state.__gen3uiItemTarget and itemTargetIsStone(state) then
local allowed=GoldCompat.stoneAllowedForMon(game,state,m)
local allowedText=allowed and "ALLOWED" or "NOT ALLOWED"
local allowedW=partyTextWidth(allowedText,3)
partyText(allowedText,rx+rw-5-allowedW,y+8,3,
allowed and {0.16,0.42,0.20,1} or {0.46,0.14,0.12,1})

else
partyText("HP",rx+19,y+8,3,{0.10,0.10,0.09,1})
partyHPBarFinal(rx+31,y+10,rw-35,m)
end
end

g.setColor(0.10,0.10,0.10,1)
g.rectangle("fill",4,127,152,13)
local prompt
local promptLearn=state.__gen3uiGoldBattleMoveParty
and State.activeGoldBattleMoveLearn or State.activeMoveLearn
local promptIntegrated=promptLearn and promptLearn.selecting
and canIntegrateMoveLearn(game,promptLearn)

if state.__gen3uiGoldBattleMoveParty and promptLearn then
promptIntegrated=true
elseif state.__gen3uiBattleMoveParty
and State.activeBattleMoveLearn
and State.activeBattleMoveLearn.selecting then
promptLearn=State.activeBattleMoveLearn
promptIntegrated=true
end

if state.__gen3uiPPMoveParty and State.activePPMoveList then
prompt = "Choose a move for the item."
elseif promptLearn and promptIntegrated then
local moveId = promptLearn.newMoveId
local nd = moveId and game.data.moves[moveId] or nil
local nn = (nd and nd.name)
or GoldCompat.humanizeIdentifier(moveId or "MOVE")
local moveCount = #(promptLearn.mon and promptLearn.mon.moves or {})
if (promptLearn.index or 1) > moveCount then
prompt = "CANCEL"
else
prompt = "Choose move to replace with "..nn.."."
end
elseif state.__gen3uiItemTarget and itemTargetIsStone(state) then
prompt = "Use stone on which POKéMON?"
elseif state.__gen3uiItemTarget then
prompt = "Use item on which POKéMON?"
else
prompt = tostring(state:bottomMessage() or ""):gsub("\n"," ")
end
partyText(prompt,9,129,6,{1,1,1,1})

if state.submenu and state.subItems then
local count=#state.subItems
local sw=62
local sh=math.min(66,6+count*12)
local sx=160-sw-5
local sy=math.max(5,124-sh)
GoldCompat.frlgMenuPanel(sx,sy,sw,sh)

for si,entry in ipairs(state.subItems) do
local yy=sy+4+(si-1)*12
if si==state.subIndex then
GoldCompat.frlgSelection(sx+3,yy,sw-6,11)
partyText(entry.label,sx+8,yy+1,6,{1,1,1,1})
else
partyText(entry.label,sx+8,yy+1,6,{0.06,0.06,0.06,1})
end
end
end

g.setColor(1,1,1,1)
g.pop()
end

function GoldCompat.dialogueVisibleText(box, shownIndex)
local shown = box.shown and box.shown[shownIndex]
if not shown then return "" end

local page = box.pages and box.pages[box.pageIndex]
if not page then return "" end

local sourceIndex = box.lineIndex - (#box.shown - shownIndex)
local source = page[sourceIndex] or ""
local spans = EngineFont.split(source)

local count = math.min(#shown, #spans)
if count <= 0 then return "" end
return source:sub(1, spans[count].to)
end

function GoldCompat.isGen1SavePromptBox(box)
if GoldCompat.generation~="gen1" or not box then return false end
local parts={}
for _,page in ipairs(box.pages or {}) do
for _,line in ipairs(page or {}) do parts[#parts+1]=tostring(line) end
end
local all=table.concat(parts," "):upper()
if not all:find("SAVE",1,true) then return false end

local markers=0
if all:find("BADGE",1,true) then markers=markers+1 end
if all:find("POK",1,true) then markers=markers+1 end
if all:find("TIME",1,true) then markers=markers+1 end
if all:find("PLAYER",1,true) or all:find("NAME",1,true) then markers=markers+1 end
return markers>=2
end

function GoldCompat.savePresentationStats(game,save,summary)
save=save or (game and game.save) or {}
local player=save.player or {}
local dex=save.pokedex or {}
local seen=GoldCompat.countTruthy and GoldCompat.countTruthy(dex.seen) or 0
local caughtSet=dex.caught or dex.owned or {}
local caught=summary and tonumber(summary.caught) or nil
if caught==nil then
caught=0
for _,owned in pairs(caughtSet) do if owned then caught=caught+1 end end
end
if seen<caught then seen=caught end

local badges=summary and tonumber(summary.badges) or nil
if badges==nil and GoldCompat.generation=="gen2" then
badges=GoldCompat.trainerBadgeCount and GoldCompat.trainerBadgeCount(player.badges)
or 0
elseif badges==nil then
badges=0
pcall(function()
badges=require("src.inventory.Badges").count(game.data,save)
end)
end

local play
if summary and summary.hours~=nil then
play=("%d:%02d"):format(summary.hours or 0,summary.minutes or 0)
elseif type(save.playTime)=="table" then
play=("%d:%02d"):format(save.playTime.hours or 0,save.playTime.minutes or 0)
else
local seconds=math.floor(tonumber(save.playTime) or 0)
play=("%d:%02d"):format(math.floor(seconds/3600),math.floor(seconds/60)%60)
end
return {
name=tostring((summary and summary.name) or player.name or save.name or "PLAYER"),
play=play,seen=seen,caught=caught,badges=badges or 0,
}
end

function GoldCompat.drawColosseumSavePanel(game,save,choice,summary,prompt)
local stats=GoldCompat.savePresentationStats(game,save,summary)
local ox,oy,sc=finalCanvas()
local G=love.graphics
local x,y,w,h=38,9,116,126

G.push("all"); G.translate(ox,oy); G.scale(sc,sc)

G.setColor(0.00,0.01,0.04,0.42); roundedRect("fill",x+2,y+3,w,h,6)
G.setColor(0.025,0.10,0.26,0.88); roundedRect("fill",x,y,w,h,6)
G.setColor(0.10,0.32,0.72,0.55); roundedRect("fill",x+2,y+2,w-4,h-4,5)
G.setColor(0.28,0.67,1.00,0.90); roundedRect("line",x,y,w,h,6)

G.setColor(0.01,0.04,0.11,0.94)
G.polygon("fill",x+4,y+4,x+72,y+4,x+78,y+10,x+72,y+17,x+4,y+17)
G.setColor(0.26,0.68,1.00,0.95); G.rectangle("fill",x+6,y+18,w-12,1)

G.setColor(0.015,0.055,0.20,0.82)
G.ellipse("fill",x+82,y+69,27,41)
G.setColor(0.18,0.40,0.82,0.84)
G.ellipse("line",x+82,y+69,27,41)

G.setColor(0.01,0.05,0.14,0.90); roundedRect("fill",x+7,y+61,39,38,4)
G.setColor(0.24,0.60,0.92,0.95); roundedRect("line",x+7,y+61,39,38,4)
for i=1,2 do
local yy=y+68+(i-1)*14
if tonumber(choice)==i then
G.setColor(0.14,0.42,0.72,0.95); roundedRect("fill",x+11,yy-2,30,10,2)
G.setColor(0.94,0.20,0.16,1)
G.polygon("fill",x+10,yy+3,x+7,yy,x+7,yy+6)
end
end
G.pop()

finalText("SAVE",x+9,y+8,4.1,{0.30,0.72,1.00,1},ox,oy,sc)
finalText(tostring(prompt or "Would you like to save your progress?"),
x+8,y+25,2.45,{0.70,0.90,1.00,1},ox,oy,sc,"left",100)
finalText("YES",x+17,y+69,3.1,tonumber(choice)==1 and {1,1,1,1}
or {0.66,0.84,0.95,1},ox,oy,sc)
finalText("NO",x+17,y+83,3.1,tonumber(choice)==2 and {1,1,1,1}
or {0.66,0.84,0.95,1},ox,oy,sc)

local rows={{"NAME",stats.name},{"PLAY TIME",stats.play},
{"POKéDEX",stats.seen},{"POKéMON CAUGHT",stats.caught},
{"BADGES",stats.badges}}
for i,row in ipairs(rows) do
local yy=y+38+(i-1)*13
finalText(row[1],x+58,yy,1.75,{0.98,0.85,0.31,1},ox,oy,sc,"left",31)
finalText(tostring(row[2]),x+88,yy,2.15,{0.54,0.82,1.00,1},
ox,oy,sc,"right",16)
end
finalText("A  CONFIRM     B  CANCEL",x+9,y+115,1.85,
{0.68,0.87,0.98,1},ox,oy,sc,"left",96)
return true
end

function GoldCompat.drawGen1SavePrompt(box)
local game=box and box.game
local save=game and game.save
if not save then return false end
GoldCompat.__activeSavePromptBox=box
return GoldCompat.drawColosseumSavePanel(game,save,nil,nil,
"Would you like to save your progress?")
end

function GoldCompat.drawDialogueThemeFinal(box)
if featureEnabled("revampedSaveUI") and GoldCompat.isGen1SavePromptBox(box) then
return GoldCompat.drawGen1SavePrompt(box)
end

local shown=box and box.shown or {}
local visible=math.min(2,#shown)
local page=box and box.pages and box.pages[box.pageIndex]
local complete=box and (box.waiting or box.done)
local lines={}
local sourceLines={}
for i=1,visible do
local revealed=GoldCompat.dialogueVisibleText(box,i)
local sourceIndex=(tonumber(box.lineIndex) or #shown)-(#shown-i)
local source=page and tostring(page[sourceIndex] or "") or revealed
source=source:gsub("\v","")
sourceLines[i]=source
lines[i]=complete and source or revealed
end
if #lines==0 then lines[1]="" end
if #sourceLines==0 then sourceLines[1]=lines[1] end
-- Colosseum's window holds the whole page, so nothing has to scroll out of it.
if page and visible>0 and modRef.exports.uiDialogue.enabled() then
local first=(tonumber(box.lineIndex) or #shown)-#shown
local all={}
for i=1,first do all[i]=tostring(page[i] or "") end
for i=1,visible do all[#all+1]=lines[i] end
lines=all;sourceLines={}
for i,row in ipairs(page) do sourceLines[i]=tostring(row) end
end

local waiting=box and (box.waiting
or (box.done and not box.choice and not box.auto and not box.stay))

if not battleStateInStack(box and box.game) then
return GoldCompat.drawCompactGen2DialogueStable(lines,sourceLines,waiting,
box and box.blink or 0)
end
return GoldCompat.ColosseumUI.drawDialogue(lines,waiting,box and box.blink or 0,sourceLines)
end

function DexUI.drawPartySummary(game, state)
if not (game and state and state.mon) then return end

if state.__colosseumMoveManager
and GoldCompat.moveManagerPresentationEnabled() then
return GoldCompat.drawGoldMoveManager(state)
end

if featureEnabled("colosseumPokemonMenu") then
return GoldCompat.drawColosseumSummary(game,state)
end

local mon = state.mon
local def = game.data and game.data.pokemon and game.data.pokemon[mon.species]
if not def then return end

local page = state.page or 1
local ox,oy,sc = safeFullCanvas()
local g = love.graphics

g.push("all")
g.translate(ox,oy)
g.scale(sc,sc)

g.setColor(0.94,0.93,0.87,1)
g.rectangle("fill",0,0,160,144)

g.setColor(0.08,0.08,0.08,1)
g.rectangle("fill",4,4,152,17)
g.setColor(0.99,0.985,0.955,1)
g.rectangle("fill",5,5,150,15)

g.setColor(0.12,0.12,0.11,1)
roundedRect("fill",4,25,65,103,3)
roundedRect("fill",72,25,84,103,3)
g.setColor(0.99,0.985,0.95,1)
roundedRect("fill",6,27,61,99,2)
roundedRect("fill",74,27,80,99,2)

setCurrentBorderColor(1)
roundedRect("line",7,28,59,97,2)
roundedRect("line",75,28,78,97,2)

g.setColor(0.08,0.08,0.08,1)
g.rectangle("fill",4,132,152,8)
g.pop()

finalText(page == 1 and "POKéMON STATS" or "POKéMON MOVES",
9,8,4.8,{0.06,0.06,0.06,1},ox,oy,sc)

local name = mon.nickname or def.name or "POKéMON"
finalText(name,10,31,4.4,{0.07,0.07,0.07,1},ox,oy,sc,"left",52)
finalText("Lv."..tostring(mon.level or "?"),10,39,3.2,
{0.20,0.20,0.18,1},ox,oy,sc)

g.push("all")
g.origin()
pcall(GoldCompat.drawStatsInformationPortrait,game,mon,
ox+13*sc,oy+48*sc,47*sc,39*sc)
g.pop()

finalText(("#%03d"):format(tonumber(def.dex) or 0),10,91,3.25,
{0.36,0.36,0.33,1},ox,oy,sc)

local TypeChart = require("src.battle.TypeChart")

local function evolutionRows()
local rows={}
local methods=(game.data and game.data.evolution_methods) or Evolution.METHODS or {}
for _,evo in ipairs(def.evolutions or {}) do
local target=game.data and game.data.pokemon and game.data.pokemon[evo.species]
local targetName=(target and target.name) or tostring(evo.species or "?")
local method=methods[evo.method]
local how

if method and type(method.describe)=="function" then
local ok,value=pcall(method.describe,evo,game.data)
if ok and value and tostring(value)~="" then
how=tostring(value)
end
end

if not how then
if evo.level then
how="Level "..tostring(evo.level)
elseif evo.item then
local item=game.data and game.data.items and game.data.items[evo.item]
how=(item and item.name) or tostring(evo.item)
elseif tostring(evo.method or ""):upper()=="TRADE" then
how="Trade"
else
how=tostring(evo.method or "Special")
end
end

rows[#rows+1]={name=targetName,how=how}
end
return rows
end

local types={}
for _,t in ipairs(def.types or {}) do
types[#types+1]=TypeChart.displayName(t)
end
finalText(#types>0 and table.concat(types," / ") or "N/A",
10,98,3.15,{0.12,0.12,0.11,1},ox,oy,sc,"left",52)

local status = mon.status or "OK"
finalText("STATUS",10,106,2.75,{0.40,0.40,0.37,1},ox,oy,sc)
finalText(tostring(status),10,111,3.25,
status=="OK" and {0.16,0.42,0.20,1} or {0.44,0.14,0.36,1},
ox,oy,sc)

if page == 1 then

local entry=def.dexEntry or {}
finalText("SPECIES",79,31,2.85,{0.40,0.40,0.37,1},ox,oy,sc)
finalText(tostring(entry.kind or "N/A"):upper(),79,36,3.25,
{0.08,0.08,0.08,1},ox,oy,sc,"left",35)

local evos=evolutionRows()
finalText("EVOLUTION",116,31,2.85,{0.40,0.40,0.37,1},ox,oy,sc)
if #evos==0 then
finalText("NONE",116,36,3.0,{0.28,0.28,0.26,1},ox,oy,sc)
else
local row=evos[1]
finalText(row.name,116,36,2.95,{0.08,0.08,0.08,1},ox,oy,sc,"left",34)
finalText(row.how,116,41,2.55,{0.30,0.30,0.28,1},ox,oy,sc,"left",34)
if #evos>1 then
finalText((" +%d BRANCH"):format(#evos-1),116,46,2.0,
{0.36,0.36,0.33,1},ox,oy,sc,"left",34)
end
end

if DexUI.heightLabel and DexUI.weightLabel then
finalText("HT",79,49,2.7,{0.40,0.40,0.37,1},ox,oy,sc)
finalText(DexUI.heightLabel(def),91,49,3.05,
{0.08,0.08,0.08,1},ox,oy,sc)
finalText("WT",116,49,2.7,{0.40,0.40,0.37,1},ox,oy,sc)
finalText(DexUI.weightLabel(def),128,49,3.05,
{0.08,0.08,0.08,1},ox,oy,sc,"left",23)
end

local stats=mon.stats or {}
finalText("STATS",79,59,2.75,{0.40,0.40,0.37,1},ox,oy,sc)

local statPairs={
{"HP",stats.hp or 0, "ATK",stats.attack or 0},
{"DEF",stats.defense or 0, "SPD",stats.speed or 0},
{"SPC",stats.special or 0, nil,nil},
}
for i,row in ipairs(statPairs) do
local yy=64+(i-1)*6
finalText(row[1],79,yy,2.55,{0.30,0.30,0.28,1},ox,oy,sc)
finalText(tostring(row[2]),93,yy,2.75,{0.08,0.08,0.08,1},ox,oy,sc)
if row[3] then
finalText(row[3],114,yy,2.55,{0.30,0.30,0.28,1},ox,oy,sc)
finalText(tostring(row[4]),132,yy,2.75,{0.08,0.08,0.08,1},ox,oy,sc)
end
end

finalText("LEVEL-UP MOVES",79,83,2.8,{0.40,0.40,0.37,1},ox,oy,sc)

local learned={}
local seenMoves={}
for _,moveId in ipairs(def.level1Moves or {}) do
if moveId and not seenMoves[moveId] then
learned[#learned+1]={level=1,move=moveId}
seenMoves[moveId]=true
end
end
for _,learn in ipairs(def.learnset or {}) do
if learn and learn.move and not seenMoves[learn.move] then
learned[#learned+1]={level=tonumber(learn.level) or 1,move=learn.move}
seenMoves[learn.move]=true
end
end
table.sort(learned,function(a,b)
if a.level==b.level then return tostring(a.move)<tostring(b.move) end
return a.level<b.level
end)

local rowsPerColumn=7
local maxShown=rowsPerColumn*2
for i=1,math.min(maxShown,#learned) do
local item=learned[i]
local col=(i-1)>=rowsPerColumn and 1 or 0
local row=(i-1)%rowsPerColumn
local xx=80+col*36
local yy=89+row*5.35
local md=game.data.moves and game.data.moves[item.move]
local moveName=(md and md.name) or GoldCompat.humanizeIdentifier(item.move)
finalText(("L%02d"):format(item.level),xx,yy,2.35,
{0.36,0.36,0.33,1},ox,oy,sc)
finalText(moveName,xx+11,yy,2.35,
{0.08,0.08,0.08,1},ox,oy,sc,"left",26)
end

if #learned>maxShown then
finalText((" +%d MORE"):format(#learned-maxShown),115,124,2.1,
{0.36,0.36,0.33,1},ox,oy,sc,"left",31)
end

finalText("A / B: MOVES",9,134,2.6,{0.96,0.95,0.90,1},ox,oy,sc)
else
finalText("CURRENT MOVES",80,31,3.0,{0.40,0.40,0.37,1},ox,oy,sc)

local moves=mon.moves or {}
if #moves==0 then
finalText("NO MOVES",79,43,3.4,{0.36,0.36,0.33,1},ox,oy,sc)
else
for i=1,math.min(4,#moves) do
local mv=moves[i]
local md=game.data.moves and game.data.moves[mv.id]
local y=38+(i-1)*21.5

g.push("all")
g.translate(ox,oy)
g.scale(sc,sc)
g.setColor(0.12,0.12,0.11,1)
roundedRect("fill",78,y,70,19,2)
g.setColor(0.985,0.975,0.93,1)
roundedRect("fill",79,y+1,68,17,2)
g.pop()

finalText(md and md.name or GoldCompat.humanizeIdentifier(mv.id or "MOVE"),
82,y+3,3.35,{0.07,0.07,0.07,1},ox,oy,sc,"left",40)

local pp=tonumber(mv.pp) or 0
local maxpp=tonumber(md and md.pp) or pp

finalText(("PP %d/%d"):format(pp,maxpp),
121,y+3,3.1,{0.20,0.20,0.18,1},ox,oy,sc,"right",23)

local typeName=GoldCompat.moveTypeName(md)
finalText(typeName,82,y+10,2.55,{0.34,0.34,0.31,1},ox,oy,sc,"left",22)

local power=md and tonumber(md.power)
local accuracy=md and tonumber(md.accuracy)
local powerText=(power and power>0) and ("PWR "..tostring(power)) or "STATUS"
local accText=(accuracy and accuracy>0) and ("ACC "..tostring(accuracy)) or ""
finalText(powerText,104,y+10,2.35,{0.34,0.34,0.31,1},
ox,oy,sc,"left",21)
finalText(accText,126,y+10,2.35,{0.34,0.34,0.31,1},
ox,oy,sc,"left",18)
end
end

local nextExp=0
if mon.level and mon.level<100 and mon.exp then
nextExp=math.max(0,Growth.expForLevel(def.growthRate,mon.level+1)-mon.exp)
end

local expRatio=0
if mon.level and mon.level<100 and mon.exp then
local curFloor=Growth.expForLevel(def.growthRate,mon.level)
local nextFloor=Growth.expForLevel(def.growthRate,mon.level+1)
local span=math.max(1,nextFloor-curFloor)
expRatio=math.max(0,math.min(1,(mon.exp-curFloor)/span))
elseif mon.level and mon.level>=100 then
expRatio=1
end

g.push("all")
g.origin()
local ex=ox+11*sc
local ey=oy+116.0*sc
local ew=50*sc
local eh=2.8*sc
g.setColor(0.10,0.16,0.18,1)
roundedRect("fill",ex,ey,ew,eh,eh*0.48)
local inset=0.65*sc
g.setColor(0.12,0.50,0.86,1)
roundedRect("fill",ex+inset,ey+inset,
math.max(0,(ew-inset*2)*expRatio),math.max(0,eh-inset*2),
math.max(0.5*sc,(eh-inset*2)*0.45))
g.pop()

finalText("EXP",11,120.5,2.65,{0.34,0.45,0.50,1},ox,oy,sc)
finalText(tostring(mon.exp or 0),25,120.5,2.85,{0.08,0.08,0.08,1},ox,oy,sc)
finalText("NEXT",43,120.5,2.65,{0.40,0.40,0.37,1},ox,oy,sc)
finalText(tostring(nextExp),59,120.5,2.85,{0.08,0.08,0.08,1},ox,oy,sc)

finalText("A / B: BACK",9,134,2.6,{0.96,0.95,0.90,1},ox,oy,sc)
end
end

function DexUI.buildIndex(game)
local out={}
for species,def in pairs((game and game.data and game.data.pokemon) or {}) do
local n=def and tonumber(def.dex)
if n then
out[n]={id=def.id or species,def=def}
end
end
return out
end

function GoldCompat.cbeDexBridge()

local bridge=modRef and modRef.exports and modRef.exports.colosseumDex
if type(bridge)=="table" and tonumber(bridge.version or 0)>=1
and tonumber(bridge.maxDex or 0)>=386 then return bridge end

local cbe=GoldCompat.findLoadedMod("COLOSSEUM_BATTLE_ENVIRONMENTS")
if not cbe then cbe=GoldCompat.findLoadedMod("colosseum_battle_environments") end
bridge=cbe and cbe.exports and cbe.exports.colosseumDex
if type(bridge)=="table" and tonumber(bridge.version or 0)>=1
and tonumber(bridge.maxDex or 0)>=386 then return bridge end
return nil
end

function DexUI.colosseumDexCatalog(game,mode,owner)
local generation=GoldCompat.isGen2Game(game) and 2 or 1
mode=tostring(mode or (generation==2 and "OLD" or "NATIONAL")):upper()

local expected=(generation==2 and (mode=="NEW" or mode=="A-Z")) and 251 or 386
local cacheKey=tostring(generation)..":"..mode
local cache=owner and owner.__colosseumDexCatalogCache
local cached=type(cache)=="table" and cache[cacheKey] or nil
if type(cached)=="table" and type(cached.rows)=="table" and #cached.rows==expected then
return cached
end

local bridge=GoldCompat.cbeDexBridge()
if not (bridge and type(bridge.catalog)=="function") then
return nil,"colosseum-dex-bridge-unavailable"
end
local ok,catalog,why=pcall(bridge.catalog,bridge,{
game=game,generation=generation,mode=mode,
})
if not ok then return nil,tostring(catalog) end
if type(catalog)~="table" or type(catalog.rows)~="table" then
return nil,tostring(why or "invalid-colosseum-dex-catalog")
end

if #catalog.rows~=expected then
return nil,("unexpected-colosseum-dex-row-count:%d/%d"):format(#catalog.rows,expected)
end
if owner then
cache=type(cache)=="table" and cache or {}
owner.__colosseumDexCatalogCache=cache
cache[cacheKey]=catalog
end
return catalog
end

function DexUI.colosseumDexDisplayDef(row)
if type(row)~="table" then return nil end
local registryRow=row.registryRow or {}
local source=registryRow.sourceDef
local def={}
if type(source)=="table" then

for k,v in pairs(source) do def[k]=v end
end
def.id=row.species or registryRow.id or def.id
def.name=row.name or registryRow.name or def.name or def.id
def.dex=tonumber(row.dex or registryRow.dex or def.dex)
def.nationalDex=def.dex
def.types=row.types or registryRow.types or def.types or {}
def.index=nil
def.__colosseumDexDisplay=true
def.__colosseumDexStorageClass=row.storageClass
def.__colosseumDexSourceKind=row.sourceKind or registryRow.sourceKind
return def
end

function DexUI.colosseumDexView(game,mode,owner)
local catalog,why=DexUI.colosseumDexCatalog(game,mode,owner)
if not catalog then return nil,why end
local items,index={},{}
local seenCount,caughtCount=0,0
for i,row in ipairs(catalog.rows) do
local def=DexUI.colosseumDexDisplayDef(row)
if not (def and def.id and def.dex) then
return nil,"invalid-colosseum-dex-display-row:"..tostring(i)
end
local extended=row.storageClass=="extended"
local seen=row.seen==true
local caught=row.caught==true
if caught then caughtCount=caughtCount+1 end
if seen then seenCount=seenCount+1 end
items[i]={
label=("%03d %s"):format(def.dex,seen and tostring(def.name) or "-----"),
ball=caught and true or nil,value=seen and def.id or nil,
__colosseumDex=true,__colosseumDexExtended=extended,
}
index[i]={
id=def.id,def=def,dex=def.dex,row=row,seen=seen,caught=caught,
storageClass=row.storageClass,

dataAvailable=true,
cryAvailable=not extended,
areaAvailable=true,
}
end
return {catalog=catalog,items=items,index=index,
counts={seen=seenCount,owned=caughtCount,overlay=true,index=index}}
end

function DexUI.rosterView(game,mode,additions,owner)
local gen=GoldCompat.isGen2Game(game) and 2 or 1
local full,why=DexUI.colosseumDexView(game,additions and "NATIONAL" or mode,owner)
if not full then return nil,why end
local limit=gen==2 and 251 or 151
local view={catalog=full.catalog,items={},index={},counts={seen=0,owned=0,overlay=true}}
for i,e in ipairs(full.index) do
if (e.dex>limit)==(additions==true) then
view.items[#view.items+1]=full.items[i];view.index[#view.index+1]=e

e.reference=additions==true
if e.reference then view.items[#view.items].label=("%03d %s"):format(e.dex,e.def.name) end
if e.seen then view.counts.seen=view.counts.seen+1 end
if e.caught then view.counts.owned=view.counts.owned+1 end
end
end
view.counts.index=view.index
return view
end
function DexUI.resetSubview(state)
state.__colosseumDexPage=nil;state.__colosseumDexMenu=nil;state.__colosseumDexScroll=0
state.__colosseumDexEntries=nil;state.__colosseumDexHabitatKey=nil
end
function DexUI.rememberCursor(state)
local key=state.__colosseumDexAdditions and "additions" or "native"
state.__colosseumDexCursors=state.__colosseumDexCursors or {}
state.__colosseumDexCursors[key]={index=state.index,scroll=state.scroll}
end
function DexUI.restoreCursor(state)
local key=state.__colosseumDexAdditions and "additions" or "native"
local cursor=(state.__colosseumDexCursors or {})[key] or {}
local count=type(state.rows)=="table" and #state.rows or #(state.items or {})
state.index=math.max(1,math.min(tonumber(cursor.index) or 1,math.max(1,count)))
state.scroll=math.max(0,tonumber(cursor.scroll) or 0)
if type(state.ensureVisible)=="function" then state:ensureVisible()
elseif type(state.syncScroll)=="function" then state:syncScroll() end
end
function DexUI.refreshColosseumDexGen1(game,list)
local view,why=DexUI.rosterView(game,"NATIONAL",list.__colosseumDexAdditions,list)
if not view then return false,why end
list.items=view.items;list.__gen3uiDexIndex=view.index
list.__colosseumDexView=true;list.__colosseumDexToggleInstalled=true
list.__colosseumDexCounts=view.counts;list.__gen3uiDexCounts=view.counts
list.seenCount=view.counts.seen;list.ownedCount=view.counts.owned
list.footer=("SEEN %3d  OWN %3d"):format(view.counts.seen,view.counts.owned)
list.index=math.max(1,math.min(tonumber(list.index) or 1,math.max(1,#view.items)))
local visible=type(list.rows)=="function" and list:rows() or tonumber(list.rows) or 7
list.scroll=math.max(0,math.min(tonumber(list.scroll) or 0,math.max(0,#view.items-visible)))
return true
end
function DexUI.applyColosseumDexGen1(game,list)
if not (game and list) then return false,"missing-gen1-dex-list" end
local ok,why=DexUI.refreshColosseumDexGen1(game,list)
if not ok then return false,why end
if not list.__colosseumDexChooseWrapped then
list.__colosseumDexChooseWrapped=true
list.__colosseumDexNativeOnChoose=list.onChoose
list.onChoose=function(item,self)
local e=self.__gen3uiDexIndex and self.__gen3uiDexIndex[self.index or 1]
if e and e.storageClass=="extended" then
self.__colosseumDexAction=true;self.__colosseumDexActionIndex=1
return
end
local native=self.__colosseumDexNativeOnChoose
if native then return native(item,self) end
end
end
return true
end
function DexUI.refreshColosseumDexGen2(menu)
if not (menu and menu.game) then return false,"missing-gen2-dex-menu" end
local mode=type(menu.mode)=="function" and menu:mode() or "NEW"
local view,why=DexUI.rosterView(menu.game,mode,menu.__colosseumDexAdditions,menu)
if not view then return false,why end
local rows,bySpecies,byDisplay={},{},{}
for i,e in ipairs(view.index) do
local native=menu.__colosseumDexNativeDex
local dexEntry=native and native.entries and native.entries[e.id]
if dexEntry and (tonumber(dexEntry.height) or 0)>0 then
e.def.dexEntry={kind=dexEntry.kind,gen2Height=dexEntry.height,
gen2Weight=dexEntry.weight,text=dexEntry.text,text2=dexEntry.text2}
end
local row={species=e.id,dex=e.dex,seen=e.seen,caught=e.caught,
reference=e.reference,storageClass=e.storageClass,dataAvailable=e.dataAvailable,
cryAvailable=e.cryAvailable,areaAvailable=e.areaAvailable,__colosseumDex=true}
rows[i]=row;bySpecies[e.id]=row;byDisplay[e.id]=e
end
menu.rows=rows;menu.__gen3uiDexIndex=view.index
menu.__colosseumDexView=true;menu.__colosseumDexToggleInstalled=true
menu.__colosseumDexCounts=view.counts;menu.__gen3uiDexCounts=view.counts
menu.__colosseumDexRowsBySpecies=bySpecies;menu.__colosseumDexDisplayBySpecies=byDisplay
menu.dex=menu.__colosseumDexAdditions and menu.__colosseumDexDexView or menu.__colosseumDexNativeDex
menu.pokemon=menu.__colosseumDexAdditions and menu.__colosseumDexPokemonView or menu.__colosseumDexNativePokemon
menu.index=math.max(1,math.min(tonumber(menu.index) or 1,math.max(1,#rows)))
if type(menu.ensureVisible)=="function" then menu:ensureVisible() end
return true
end
function DexUI.applyColosseumDexGen2(menu)
if not (menu and menu.game) then return false,"missing-gen2-dex-menu" end
if menu.newEntry then return true,"native-new-entry" end
local full,why=DexUI.colosseumDexView(menu.game,"NATIONAL",menu)
if not full then return false,why end
if not menu.__colosseumDexNativeDex then
menu.__colosseumDexNativeDex=menu.dex or (menu.game.data and menu.game.data.gen2Pokedex) or {}
menu.__colosseumDexNativePokemon=menu.pokemon or (menu.game.data and menu.game.data.pokemon) or {}
end
local dex={entries={},newOrder={},alphabeticalOrder={}}
local pokemon={}
for _,e in ipairs(full.index) do
if e.storageClass=="extended" then
dex.entries[e.id]={id=e.id,dex=e.dex,__colosseumDexDisplayOnly=true}
pokemon[e.id]=e.def
end
end
menu.__colosseumDexDexView=dex;menu.__colosseumDexPokemonView=pokemon
if not menu.__colosseumDexNativeRebuild then
menu.__colosseumDexNativeRebuild=menu.rebuild
menu.rebuild=function(self)
if goldScreenEnabled("revampedPokedex") then
local ok=DexUI.refreshColosseumDexGen2(self)
if ok then return end
end
self.dex=self.__colosseumDexNativeDex;self.pokemon=self.__colosseumDexNativePokemon
self.__colosseumDexView=nil;self.__colosseumDexAdditions=nil
self.__colosseumDexCounts=nil;self.__gen3uiDexCounts=nil
self.__colosseumDexRowsBySpecies=nil;self.__colosseumDexDisplayBySpecies=nil
DexUI.resetSubview(self)
return self.__colosseumDexNativeRebuild(self)
end
end
return DexUI.refreshColosseumDexGen2(menu)
end
function DexUI.toggleRoster(state,generation)
if state.newEntry or state.__colosseumDexStandalone then return false end
DexUI.rememberCursor(state)
local before=state.__colosseumDexAdditions
state.__colosseumDexAdditions=not before
local ok,why
if generation==2 then ok,why=DexUI.refreshColosseumDexGen2(state)
else ok,why=DexUI.refreshColosseumDexGen1(state.game,state) end
if not ok then
state.__colosseumDexAdditions=before
state.__colosseumDexError=tostring(why or "ColosseumDex unavailable")
if GoldCompat.uiLog then
GoldCompat.uiLog("warn","ColosseumDex roster toggle unavailable: "..state.__colosseumDexError)
end
return false,why
end
state.__colosseumDexError=nil
DexUI.resetSubview(state);DexUI.restoreCursor(state)
if generation==2 then state.view="list";state.searchResults=nil end

if state.hold then state.hold.dir=nil;state.hold.key=nil;state.hold.frames=0 end
return true
end
function DexUI.openColosseumDex(game)
if not (game and game.stack and featureEnabled("revampedPokedex")) then return false,"dex-ui-disabled" end
local gen=GoldCompat.isGen2Game(game) and 2 or 1
local ok,Menu=pcall(require,gen==2 and "src.ui.gen2.PokedexMenu" or "src.ui.PokedexMenu")
if not ok or type(Menu)~="table" or type(Menu.new)~="function" then return false,"dex-menu-unavailable" end
local previous=DexUI.active
local built,menu=pcall(Menu.new,game)
if not built or not menu then DexUI.active=previous;return false,tostring(menu or "dex-constructor-failed") end
menu.__colosseumDexStandalone=true;menu.__colosseumDexAdditions=true
menu.index=1;menu.scroll=0
local installed,why
if gen==2 then installed,why=DexUI.applyColosseumDexGen2(menu)
else installed,why=DexUI.applyColosseumDexGen1(game,menu) end
if not installed then DexUI.active=previous;return false,why end
if gen==2 then

menu.close=function(self)
if self.game.stack:top()==self then self.game.stack:pop() end
end
end
game.stack:push(menu)
return true,menu
end
function DexUI.addColosseumDexMenuEntry(game,items)
if type(items)~="table" or not featureEnabled("revampedPokedex") or not GoldCompat.cbeDexBridge() then return items end
local at
for i,row in ipairs(items) do
if row.__colosseumDexMenuEntry or row.id=="colosseum-dex" then return items end
local label=tostring(row.label or ""):upper()
if row.id=="pokedex" or row.value=="pokedex" or label=="POKéDEX" or label=="POKÉDEX" or label=="POKEDEX" then at=i+1 end
end

if at then
table.insert(items,at,{id="colosseum-dex",label="COLOSSEUMDEX",keepOpen=true,
desc={"Added POKéMON","data and locations."},__colosseumDexMenuEntry=true,
onSelect=function(g)
local ok,why=DexUI.openColosseumDex(g or game)
if not ok and GoldCompat.uiLog then GoldCompat.uiLog("warn","ColosseumDex unavailable: "..tostring(why)) end
end})
end
return items
end
-- A opens the selected entry; its INFO and AREA pages are one left/right apart.
function DexUI.turnPage(state,page)
state.__colosseumDexPage=page
state.__colosseumDexScroll=0
end
function DexUI.entryKnown(entry) return entry and (entry.seen or entry.caught or entry.reference) and true or false end
function DexUI.moveEntry(state,step)
local entries=DexUI.entries(state)
local index=tonumber(state.index) or 1
repeat index=index+step until not entries[index] or DexUI.entryKnown(entries[index])
if not entries[index] then return end
state.index=index;state.__colosseumDexScroll=0
if type(state.ensureVisible)=="function" then state:ensureVisible()
elseif type(state.syncScroll)=="function" then state:syncScroll()
else state.scroll=math.max(0,index-4) end
DexUI.cry(state,entries[index])
end
function DexUI.cry(state,entry)
if not entry or entry.cryAvailable==false then return end
pcall(function()
if type(state.playCry)=="function" then state:playCry(entry.id)
else require("src.core.Sound").playCry(state.game.data,entry.id) end
end)
end
DexUI.LIST_MENU={"SEARCH BY TYPE","LISTING ORDER"}
function DexUI.handleInput(state,generation)
local input=state.game and state.game.input
if not input or state.newEntry then return false end
if generation==2 and state.view~="list" then return false end
local entry=DexUI.entries(state)[tonumber(state.index) or 1]
local page,menu=state.__colosseumDexPage,state.__colosseumDexMenu
if menu then
if input:wasPressed("up") or input:wasPressed("down") then state.__colosseumDexMenu=3-menu
elseif input:wasPressed("b") or input:wasPressed("start") then state.__colosseumDexMenu=nil
elseif input:wasPressed("a") then
state.__colosseumDexMenu=nil
if menu==1 then state.view="search";state.searchIndex=1;state.searchType=state.searchType or {1,0};state.searchResults=nil
else state.view="option";state.optionIndex=state.modeIndex end
end
return true
elseif page then
local rows=DexUI.pageRows(state,entry,page)
if input:wasPressed("left") or input:wasPressed("right") then
local at=1
for i,name in ipairs(DexUI.PAGES) do if name==page then at=i end end
DexUI.turnPage(state,DexUI.PAGES[(at-1+(input:wasPressed("left") and -1 or 1))%#DexUI.PAGES+1])
elseif input:wasPressed("up") or input:wasPressed("down") then
local step=input:wasPressed("up") and -1 or 1
if page=="info" then DexUI.moveEntry(state,step)
else
local last=math.max(0,#rows-GoldCompat.recordsView.dataRows(page))
state.__colosseumDexScroll=math.max(0,math.min(last,(state.__colosseumDexScroll or 0)+step))
end
elseif input:wasPressed("l") then DexUI.moveEntry(state,-1)
elseif input:wasPressed("r") then DexUI.moveEntry(state,1)
elseif input:wasPressed("start") then DexUI.cry(state,entry)
elseif input:wasPressed("a") or input:wasPressed("b") then DexUI.turnPage(state,nil) end
return true
end
if input:wasPressed("select") then DexUI.toggleRoster(state,generation);return true end
if input:wasPressed("start") then
if generation==2 and not state.__colosseumDexAdditions then state.__colosseumDexMenu=1 end
return true
end
if input:wasPressed("a") then
if DexUI.entryKnown(entry) then DexUI.turnPage(state,"info");DexUI.cry(state,entry) end
return true
end
return false
end
DexUI.PAGES={"info","area","moves","machines"}
-- The rows behind the open page; worked out once per species and page.
function DexUI.pageRows(state,entry,page)
if not (entry and entry.id) or page=="info" then return {} end
local key=page.."|"..tostring(entry.id)
if state.__colosseumDexHabitatKey==key then return state.__colosseumDexHabitats end
local game=state.game
local gen=GoldCompat.isGen2Game(game) and 2 or 1
local sources=modRef.exports.dexSources
sources.typeLabel=GoldCompat.normalizeTypeLabel
local rows
if page=="area" then
local extra={}
for _,row in ipairs(DexUI.addedHabitats(game,entry.id) or {}) do
extra[#extra+1]={area=sources.place(game,gen,row.map),
method=tostring(row.label or row.method or "WILD")..(row.timeLabel and " "..row.timeLabel or ""),
levels=row.minLevel and ("Lv."..row.minLevel..(row.maxLevel~=row.minLevel and "-"..row.maxLevel or "")) or "",rate=""}
end
for _,slot in ipairs(gen==2 and game.save and game.save.roamers or {}) do
if slot and slot.species==entry.id and slot.map then
extra[#extra+1]={area=sources.place(game,gen,slot.map),method="ROAMING NOW",levels=slot.level and "Lv."..slot.level or "",rate=""}
end
end
rows=sources.rows(game,gen,entry.id,extra[1] and extra or nil)
else rows=sources.moves(game,gen,entry.id,page=="moves" and "level" or "machine",entry.def) end
state.__colosseumDexHabitatKey=key;state.__colosseumDexHabitats=rows
return rows
end
-- The rows on screen as {id,def,seen,caught,reference}, whichever dex owns them.
function DexUI.entries(state)
local rows=state.__colosseumDexGen2 and state.rows or state.items
if state.__colosseumDexEntryRows==rows and state.__colosseumDexEntries then return state.__colosseumDexEntries end
local out={}
if state.__colosseumDexGen2 then
local display=state.__colosseumDexDisplayBySpecies or {}
for i,row in ipairs(rows or {}) do
local entry=display[row.species]
if not entry then
local source=state.pokemon and state.pokemon[row.species] or {}
local dex=state.dex and state.dex.entries and state.dex.entries[row.species] or {}
local def={}
for key,value in pairs(source) do def[key]=value end
def.id=row.species;def.name=source.name or row.species;def.dex=dex.dex or row.dex
def.dexEntry={kind=dex.kind,gen2Height=dex.height,gen2Weight=dex.weight,text=dex.text,text2=dex.text2}
entry={id=row.species,def=def,seen=row.seen,caught=row.caught,reference=row.reference}
end
out[i]=entry
end
elseif state.__colosseumDexView then out=state.__gen3uiDexIndex or out
else
local dex=state.game.save and state.game.save.pokedex or {}
local seen,owned=dex.seen or {},dex.caught or dex.owned or {}
for i,entry in pairs(DexUI.buildIndex(state.game)) do
out[i]={id=entry.id,def=entry.def,seen=seen[entry.id] and true,caught=owned[entry.id] and true}
end
end
state.__colosseumDexEntryRows=rows;state.__colosseumDexEntries=out
return out
end
function DexUI.memoText(game,def,caught,page)
local extended=def.__colosseumDexStorageClass=="extended"
if not (caught or extended) then return "Catch this POKéMON to record its full entry." end
local e=def.dexEntry or {}
local text=game.data and game.data.text or {}
local first=e.text and tostring(text[e.text] or e.text) or nil
local second=e.text2 and tostring(text[e.text2] or e.text2) or nil
if page==2 and second then first,second=second,nil elseif page==1 then second=nil end
if not first then
return extended and "Added by the COLOSSEUMDEX. The AREA page lists where it can be found."
or "No description has been recorded."
end
local whole=GoldCompat.cleanWrappedText((first:gsub("{DONE}$",""))..(second and " "..second or ""))
return whole:find("[%.!%?]%s*$") and whole or whole.."."
end
function DexUI.draw(game,state,menu)
local view=GoldCompat.recordsView
local entries=DexUI.entries(state)
local index=clamp(tonumber(state.index) or 1,1,math.max(1,#entries))
local entry=entries[index]
local title=state.__colosseumDexAdditions and "COLOSSEUMDEX" or "POKéDEX"
local page=entry and state.__colosseumDexPage
if page and page~="info" then
return view.data(game,{def=entry.def,title=title,page=page,rows=DexUI.pageRows(state,entry,page),scroll=state.__colosseumDexScroll})
elseif page then
return view.entry(game,{def=entry.def,title=title,caught=entry.caught or entry.reference,
text=DexUI.memoText(game,entry.def,entry.caught)})
end
local counts=state.__gen3uiDexCounts
if not (counts and counts.entries==entries) then
local seen,owned=0,0
for _,e in ipairs(entries) do
if e.caught then owned=owned+1 end
if e.caught or e.seen then seen=seen+1 end
end
counts={entries=entries,seen=seen,owned=owned};state.__gen3uiDexCounts=counts
end
if state.__colosseumDexMenu then menu={rows=DexUI.LIST_MENU,index=state.__colosseumDexMenu} end
return view.list(game,{entries=entries,index=index,seen=counts.seen,caught=counts.owned,menu=menu,
additions=state.__colosseumDexAdditions,toggle=not state.__colosseumDexStandalone,
listMenu=state.__colosseumDexGen2 and not state.__colosseumDexAdditions,
message=state.__colosseumDexError and "The COLOSSEUMDEX is not available right now." or nil})
end
function DexUI.drawAction(game,menu)
if not DexUI.active then return end
local rows={}
for i,item in ipairs(menu.items or {}) do rows[i]=GoldCompat.cleanPcText(tostring(item.label or "")) end
return DexUI.draw(game,DexUI.active,{rows=rows,index=menu.index or 1})
end
-- The page a new catch opens; the engine turns its pages.
function DexUI.drawEntry(game,state)
local dex=game.save and game.save.pokedex or {}
local owned=state.forceOwned or (dex.owned or dex.caught or {})[state.def.id]
return GoldCompat.recordsView.entry(game,{def=state.def,plain=true,caught=owned,
text=DexUI.memoText(game,state.def,owned)})
end

function DexUI.locationName(game,mapId)
local maps=game and game.data and (game.data.gen2Maps or game.data.maps)
local def=maps and maps[mapId]
if type(def)=="table" then
local name=def.name or def.label or def.displayName
if name and tostring(name)~="" then return tostring(name) end
end

local field=game and game.data and game.data.field
local townMap=field and field.townMap
if type(townMap)=="table" then
local locations=townMap.locations or townMap
local e=type(locations)=="table" and locations[mapId]
if type(e)=="table" then
local name=e.name or e.label
if name and tostring(name)~="" then return tostring(name) end
end
end

return tostring(mapId or "N/A"):gsub("_"," ")
end

function DexUI.speciesLabel(def)
local e=def and def.dexEntry
local value=e and e.kind
if value and tostring(value)~="" then
return tostring(value):upper()
end
return "N/A"
end

function DexUI.heightLabel(def)
local e=def and def.dexEntry
if not e then return "N/A" end

if e.heightM then
return ("%.1f m"):format(e.heightM)
end

if e.heightFt then
return ("%d' %02d\""):format(e.heightFt,e.heightIn or 0)
end

if e.gen2Height~=nil then
local raw=math.max(0,tonumber(e.gen2Height) or 0)
local feet=math.floor(raw/100)
local inches=raw%100
return ("%d' %02d\""):format(feet,inches)
end

return "N/A"
end

function DexUI.weightLabel(def)
local e=def and def.dexEntry
if not e then return "N/A" end

if e.heightM then
return ("%.1f kg"):format(e.weightKg or 0)
end

if e.weight~=nil then
return ("%.1f lb"):format((e.weight or 0)/10)
end

if e.gen2Weight~=nil then
return ("%.1f lb"):format((tonumber(e.gen2Weight) or 0)/10)
end

return "N/A"
end

function DexUI.addedHabitats(game,speciesId)
local bridge=GoldCompat.cbeDexBridge()
if not (bridge and type(bridge.habitats)=="function") then return nil end
local ok,rows,why=pcall(bridge.habitats,bridge,{game=game,species=speciesId,
generation=GoldCompat.isGen2Game(game) and 2 or 1})
if not ok or type(rows)~="table" then return {},tostring(why or rows or "Habitat source unavailable") end
for _,row in ipairs(rows) do
row.area=DexUI.locationName(game,row.map)
row.name=row.area
end
return rows
end

function GoldCompat.cbeAbilitiesBridge()

local cbe=GoldCompat.findLoadedMod("COLOSSEUM_BATTLE_ENVIRONMENTS")
if not cbe then cbe=GoldCompat.findLoadedMod("colosseum_battle_environments") end
local bridge=cbe and cbe.exports and cbe.exports.abilities
if type(bridge)=="table" and bridge.version==1 then return bridge end
return nil
end

function GoldCompat.cbeAbilitySetting(game)
local p=game and game.save and game.save.colosseumBattle
return p and p.abilitiesEnabled==true or false
end

function GoldCompat.abilityLabel(game,mon,def)
local raw=mon and (mon.abilityName or mon.ability or mon.abilityId)
or def and (def.ability or def.ability1 or def.abilities)
if type(raw)=="table" then
raw=raw.name or raw.id or raw[1]
end
if type(raw)=="number" and def and type(def.abilities)=="table" then
raw=def.abilities[raw] or raw
end
if type(raw)=="table" then raw=raw.name or raw.id or raw[1] end
local abilityDefs=game and game.data and game.data.abilities
if raw~=nil and abilityDefs then
local record=abilityDefs[raw] or abilityDefs[tonumber(raw)]
if type(record)=="table" then raw=record.name or record.id or raw end
end

if raw==nil then
local bridge=GoldCompat.cbeAbilitiesBridge()
local enabledOK,isEnabled=false,false
if bridge and type(bridge.enabled)=="function" then enabledOK,isEnabled=pcall(bridge.enabled) end
if enabledOK and isEnabled==true then
if mon and type(bridge.resolve)=="function" then
local ok,id=pcall(bridge.resolve,mon,def)
if ok and id and type(bridge.nameFor)=="function" then
local nameOK,label=pcall(bridge.nameFor,id)
if nameOK and type(label)=="string" and label~="" then raw=label end
end
elseif def and type(bridge.speciesLabel)=="function" then
local dex=def.dex or def.index or def.number
local ok,label=pcall(bridge.speciesLabel,dex)
if ok and type(label)=="string" and label~="" then raw=label end
end
end
end
if raw~=nil and tostring(raw)~="" then return tostring(raw):upper() end

return GoldCompat.generation=="gen2" and "NOT USED IN GEN II"
or "NOT USED IN GEN I"
end

function DexUI.memoAbilityLabel(game,def)
return GoldCompat.abilityLabel(game,nil,def)
end

function DexUI.hudLayer(game,viewport)

if not featureEnabled("revampedPokedex") then
DexUI.active=nil
DexUI.action=nil
DexUI.entry=nil
return
end

local top=topState(game)
if DexUI.entry
and stateExistsInStack(game,DexUI.entry)
and top==DexUI.entry then
local ok,err=pcall(DexUI.drawEntry,game,DexUI.entry)
if not ok then
DexUI.entry.__gen3uiDexEntryRenderFailed=true
GoldCompat.uiLog("error","Gen 3 UI Pokédex DATA renderer failed: "
..tostring(err))
end
return
elseif DexUI.entry and not stateExistsInStack(game,DexUI.entry) then
DexUI.entry=nil
end

local state=DexUI.active
if not state then
DexUI.action=nil
return
end

if not stateExistsInStack(game,state) then
DexUI.active=nil
DexUI.action=nil
return
end

if DexUI.action
and stateExistsInStack(game,DexUI.action)
and top==DexUI.action then
local ok,err=pcall(DexUI.drawAction,game,DexUI.action)
if not ok then
DexUI.action.__gen3uiPokedexActionRenderFailed=true
GoldCompat.uiLog("error","Gen 3 UI Pokédex action overlay failed: "
..tostring(err))
end
return
elseif DexUI.action and not stateExistsInStack(game,DexUI.action) then
DexUI.action=nil
end

if top~=state then return end

local ok,err=pcall(DexUI.draw,game,state)
if not ok then
state.__gen3uiPokedexRenderFailed=true
DexUI.active=nil
GoldCompat.uiLog("error","Gen 3 UI Pokédex renderer failed; native fallback: "
..tostring(err))
end
end

function DexUI.hud(next,game,viewport)

next(game,viewport)
return DexUI.hudLayer(game,viewport)
end

function GoldCompat.starterSpeciesFromTextBox(box)
if not box then return nil end
local chunks={}
for _,page in ipairs(box.pages or {}) do
for _,line in ipairs(page or {}) do chunks[#chunks+1]=tostring(line or "") end
end
local all=table.concat(chunks," "):upper()
local classifier=GoldCompat.__starterChoiceClassifier
if not (classifier and type(classifier.classify)=="function") then return nil end
return classifier.classify(all,GoldCompat.isGen2Game(box.game) and 2 or 1)
end

function GoldCompat.isNicknamePromptBox(box)
if not box then return false end
local chunks={}
for _,page in ipairs(box.pages or {}) do
for _,line in ipairs(page or {}) do chunks[#chunks+1]=tostring(line or "") end
end
local all=table.concat(chunks," "):upper()

return all:find("NICK",1,true)~=nil
and (all:find("GIVE",1,true)~=nil or all:find("NICKNAME",1,true)~=nil)
end

function GoldCompat.drawStarterChoiceFinal(box)
local game=box and box.game
local species=box and box.__colosseumStarterSpecies
if not (game and species) then return false end
if DexUI then DexUI.entry=nil end
local world=game.world or game.overworld
if world then world.pokePic,world.pokePicName,world.pokePicColors=nil,nil,nil end
local def=game.data and game.data.pokemon and game.data.pokemon[species] or {}
local types={}
for _,value in ipairs(def.types or {}) do
local label=GoldCompat.normalizeTypeLabel(value)
if label and label~=types[1] then types[#types+1]=label end
end
GoldCompat.fieldView.starter(game,{species=species,level=5},
tostring(def.name or GoldCompat.humanizeIdentifier(species)):upper(),types)
return GoldCompat.drawSharedChoices({Strings("YES"),Strings("NO")},box.index or 1)
end

function GoldCompat.safariContext(game)
if not game then return false end
if game.save and game.save.safari then return true end
local ow=game.overworld or game.world
local mapId=ow and ow.map and (ow.map.id or ow.map.name)
return tostring(mapId or ""):upper():find("SAFARI_ZONE",1,true)~=nil
end

function GoldCompat.drawChoiceThemeFinal(box)
local saveBox=box and box.__colosseumSavePrompt
or GoldCompat.__activeSavePromptBox
if saveBox and featureEnabled("revampedSaveUI") then
if box then box.__colosseumSavePrompt=saveBox end
GoldCompat.__activeSavePromptBox=nil
return GoldCompat.drawColosseumSavePanel(saveBox.game,
saveBox.game and saveBox.game.save,box and box.index or 1,nil,
"Would you like to save your progress?")
end
if box and box.__colosseumStarterSpecies
and GoldCompat.pokemonPresentationEnabled() then
return GoldCompat.drawStarterChoiceFinal(box)
end
return GoldCompat.drawSharedChoices({Strings("YES"),Strings("NO")},box and box.index or 1)
end
function GoldCompat.clonePaletteZones(zones)
if type(zones)~="table" then return zones end
local out={}
for i,zone in ipairs(zones) do
if type(zone)=="table" then
local copy={}
for key,value in pairs(zone) do
if key=="colors" and type(value)=="table" then
local colors={}
for ci,color in ipairs(value) do
if type(color)=="table" then
colors[ci]={color[1],color[2],color[3],color[4]}
else
colors[ci]=color
end
end
copy[key]=colors
else
copy[key]=value
end
end
out[i]=copy
else
out[i]=zone
end
end
return out
end

function GoldCompat.isDialogueTextState(state)
if not state then return false end
if state.isTextBox or getmetatable(state)==TextBox then return true end

return type(state.pages)=="table" and type(state.shown)=="table"
and state.boxTx~=nil and state.boxTy~=nil and state.game~=nil
end

function GoldCompat.isDialogueChoiceState(state,owner)
if not state then return false end
if getmetatable(state)==ChoiceBox then return true end
local battleChoice=owner and owner.current
and type(owner.current.choice)=="function" and owner.current.choiceOpen
and owner.waitingUI and owner.game==state.game
and (owner.isBattle or getmetatable(owner)==BattleState)
return (GoldCompat.isDialogueTextState(owner) or battleChoice) and type(state.onChoose)=="function"
and state.index~=nil and state.tx~=nil and state.ty~=nil and state.game~=nil
end

function GoldCompat.dialoguePaletteLockActive(game)
local states=game and game.stack and game.stack.states
local top=type(states)=="table" and states[#states] or nil
local owner=type(states)=="table" and states[#states-1] or nil
local latched=GoldCompat.__gen1DialoguePaletteOwner
if latched and not stateExistsInStack(game,latched) then
GoldCompat.__gen1DialoguePaletteOwner=nil
latched=nil
end
local structuralOwner=GoldCompat.isDialogueTextState(top) and top
or (GoldCompat.isDialogueChoiceState(top,owner) and top) or nil
if structuralOwner then
GoldCompat.__gen1DialoguePaletteOwner=structuralOwner
latched=structuralOwner
end
return latched~=nil or State.activeDialogueBox~=nil
or State.activeChoiceBox~=nil or GoldCompat.isDialogueTextState(top)
or GoldCompat.isDialogueChoiceState(top,owner)
end

function GoldCompat.repairGen1TransientZones(game,zones)
if GoldCompat.generation~="gen1" or type(zones)~="table" then return zones end
if not featureEnabled("revampedDialogueBoxes") then
GoldCompat.__lastStableGen1Zones=GoldCompat.clonePaletteZones(zones)
return zones
end

if GoldCompat.dialoguePaletteLockActive(game) then
local stable=GoldCompat.__lastStableGen1Zones
if type(stable)=="table" and #stable>0 then
return GoldCompat.clonePaletteZones(stable)
end

return zones
end

GoldCompat.__lastStableGen1Zones=GoldCompat.clonePaletteZones(zones)
return zones
end

function GoldCompat.installGen1WorldZoneSafety()
if GoldCompat.__gen1WorldZoneSafetyInstalled then return end
local ok,Renderer=pcall(require,"src.render.Renderer")
if not (ok and Renderer and type(Renderer.endFrame)=="function") then return end
GoldCompat.__gen1WorldZoneSafetyInstalled=true
local originalEndFrame=Renderer.endFrame
Renderer.endFrame=function(renderer,zones,worldZones,...)
local game=GoldCompat.game
if GoldCompat.generation=="gen1" and game
and featureEnabled("revampedDialogueBoxes") then
local locked=GoldCompat.dialoguePaletteLockActive(game)
if locked then
if type(GoldCompat.__lastStableGen1WorldZones)=="table" then
if type(worldZones)~="table"
and not GoldCompat.__loggedWorldZoneSafety then
GoldCompat.__loggedWorldZoneSafety=true
if modRef and modRef.log then
modRef.log:info("Colosseum UI 2.2.3: blocked missing Gen I dialogue worldZones fallback")
end
end
worldZones=GoldCompat.clonePaletteZones(
GoldCompat.__lastStableGen1WorldZones)
elseif type(worldZones)=="table" then

GoldCompat.__lastStableGen1WorldZones=
GoldCompat.clonePaletteZones(worldZones)
end
elseif type(worldZones)=="table" then
GoldCompat.__lastStableGen1WorldZones=
GoldCompat.clonePaletteZones(worldZones)
end
end
return originalEndFrame(renderer,zones,worldZones,...)
end
end

-- Replaces a method only where this generation's module has it.
function GoldCompat.wrapMethod(target,name,make)
local native=type(target)=="table" and target[name]
if type(native)~="function" then return false end
target[name]=make(native)
return true
end
function GoldCompat.installGen1TransientPaletteGuard()
if GoldCompat.__gen1TransientPaletteGuard then return end
GoldCompat.__gen1TransientPaletteGuard=true
local ok,OverworldState=pcall(require,"src.world.OverworldController")
GoldCompat.wrapMethod(ok and OverworldState,"stepHealAnim",function(native)
return function(ha,...)
local result=native(ha,...)
if GoldCompat.generation=="gen1" and ha then ha.visible=true end
return result
end
end)
end
function GoldCompat.drawPartyIcon(...)
local draw=PartyMenu.drawIcon or nil
if draw then return draw(...) end
end

local function installDialogueThemeDirect(mod)
GoldCompat.installGen1TransientPaletteGuard()
GoldCompat.installGen1WorldZoneSafety()

TextBox.isOpaque=false
ChoiceBox.isOpaque=false
local originalTextDrawsWidescreen=TextBox.drawsWidescreen
local originalTextWantsFillScale=TextBox.wantsFillScale
local originalChoiceDrawsWidescreen=ChoiceBox.drawsWidescreen
local originalChoiceWantsFillScale=ChoiceBox.wantsFillScale
local originalTextDrawWidescreen=TextBox.drawWidescreen
local originalChoiceDrawWidescreen=ChoiceBox.drawWidescreen
TextBox.drawWidescreen=function(self,...)
if GoldCompat.dialoguePresentationEnabled(self) then
local inherited=GoldCompat.inheritBattleSurfaceFlag(self,"drawsWidescreen")
if inherited~=nil then return inherited end
end
if type(originalTextDrawsWidescreen)=="function" then
return originalTextDrawsWidescreen(self,...)
end
return false
end
TextBox.wantsFillScale=function(self,...)
if GoldCompat.dialoguePresentationEnabled(self) then
local inherited=GoldCompat.inheritBattleSurfaceFlag(self,"wantsFillScale")
if inherited~=nil then return inherited end
end
if type(originalTextWantsFillScale)=="function" then
return originalTextWantsFillScale(self,...)
end
return false
end
ChoiceBox.drawsWidescreen=function(self,...)
if GoldCompat.dialoguePresentationEnabled(self) then
local inherited=GoldCompat.inheritBattleSurfaceFlag(self,"drawsWidescreen")
if inherited~=nil then return inherited end
end
if type(originalChoiceDrawsWidescreen)=="function" then
return originalChoiceDrawsWidescreen(self,...)
end
return false
end
ChoiceBox.wantsFillScale=function(self,...)
if GoldCompat.dialoguePresentationEnabled(self) then
local inherited=GoldCompat.inheritBattleSurfaceFlag(self,"wantsFillScale")
if inherited~=nil then return inherited end
end
if type(originalChoiceWantsFillScale)=="function" then
return originalChoiceWantsFillScale(self,...)
end
return false
end
TextBox.drawWidescreen=function(self,winW,winH,...)
if GoldCompat.generation=="gen2" and GoldCompat.dialoguePresentationEnabled(self)
and GoldCompat.drawBattleWidescreenUnderOverlay(self,winW,winH) then
return
end
if type(originalTextDrawWidescreen)=="function" then
return originalTextDrawWidescreen(self,winW,winH,...)
end
end
ChoiceBox.drawWidescreen=function(self,winW,winH,...)
if GoldCompat.generation=="gen2" and GoldCompat.dialoguePresentationEnabled(self)
and GoldCompat.drawBattleWidescreenUnderOverlay(self,winW,winH) then
return
end
if type(originalChoiceDrawWidescreen)=="function" then
return originalChoiceDrawWidescreen(self,winW,winH,...)
end
end
local originalTextUpdate=TextBox.update
TextBox.update=function(self,dt)

if GoldCompat.generation=="gen1" and GoldCompat.dialoguePresentationEnabled(self) then
self.isOpaque=false
State.activeDialogueBox=self
GoldCompat.__gen1DialoguePaletteOwner=self
end
if featureEnabled("revampedSaveUI")
and GoldCompat.isGen1SavePromptBox(self) then
GoldCompat.__activeSavePromptBox=self
if not self.__colosseumSaveAuto then
self.__colosseumSaveAuto=true

local page=self.pages and self.pages[#self.pages] or {""}
self.pageIndex=math.max(1,#(self.pages or {}))
self.lineIndex=math.max(1,#page)
self.shown={}
for i=math.max(1,#page-1),#page do
self.shown[#self.shown+1]=EngineFont.encode(tostring(page[i] or ""))
end
self.codes=self.shown[#self.shown] or {}
self.charIndex=#self.codes
self.waiting=false
self.done=true
self.auto=nil
end
end

return originalTextUpdate(self,dt)
end

local originalChoiceNew=ChoiceBox.new
ChoiceBox.new=function(game,onChoose,opts)
local choice=originalChoiceNew(game,onChoose,opts)

if choice and GoldCompat.dialoguePresentationEnabled(choice) then
choice.isOpaque=false
end
if GoldCompat.__activeSavePromptBox then
choice.__colosseumSavePrompt=GoldCompat.__activeSavePromptBox
end
local stackStates=game and game.stack and game.stack.states
local owner=type(stackStates)=="table" and stackStates[#stackStates] or nil
if owner and (owner.__colosseumNicknamePrompt
or GoldCompat.isNicknamePromptBox(owner)) then
owner.__colosseumNicknamePrompt=true
choice.__colosseumNicknameChoice=true
end

local starterBox,starterSpecies=nil,nil
if not choice.__colosseumNicknameChoice and owner
and (owner.isTextBox or getmetatable(owner)==TextBox) then
starterSpecies=GoldCompat.starterSpeciesFromTextBox(owner)
if starterSpecies then starterBox=owner end
end
if starterSpecies and GoldCompat.starterPresentationEnabled() then
choice.__colosseumStarterSpecies=starterSpecies
choice.__colosseumStarterTextBox=starterBox
starterBox.__colosseumStarterChoiceOpen=true

if DexUI then DexUI.entry=nil end
local world=game and (game.world or game.overworld)
if world and world.pokePic~=nil then
world.pokePic=nil
world.pokePicName=nil
world.pokePicColors=nil
end
if type(stackStates)=="table" then
for i=#stackStates,1,-1 do
local state=stackStates[i]
if state and state.__colosseumStarterDexPreview then
state.__colosseumStarterDexDone=true
end
end
end
elseif GoldCompat.safariContext(game)
and GoldCompat.dialoguePresentationEnabled(choice)
and GoldCompat.safariPresentationEnabled() then
choice.__colosseumSafariChoice=true
end
return choice
end

local originalChoiceUpdate=ChoiceBox.update
ChoiceBox.update=function(self,dt)
if GoldCompat.generation=="gen1" and GoldCompat.dialoguePresentationEnabled(self) then
self.isOpaque=false
State.activeChoiceBox=self
GoldCompat.__gen1DialoguePaletteOwner=self
end
if self.pending==nil then
local input=self.game and self.game.input
if self.__colosseumStarterSpecies
and GoldCompat.starterPresentationEnabled() and input then

if input:wasPressed("left") or input:wasPressed("up") then
self.index=1
return
elseif input:wasPressed("right") or input:wasPressed("down") then
self.index=2
return
end
elseif self.__colosseumNicknameChoice
and GoldCompat.flowPresentationEnabled("naming") and input then

if input:wasPressed("left") or input:wasPressed("up") then
self.index=1
return
elseif input:wasPressed("right") or input:wasPressed("down") then
self.index=2
return
end
end
end
return originalChoiceUpdate(self,dt)
end

local originalTextBoxDraw = TextBox.draw
TextBox.draw = function(self)
if self.__colosseumStarterChoiceOpen and GoldCompat.starterPresentationEnabled() then

State.activeDialogueBox=self
return
end
if not GoldCompat.dialoguePresentationEnabled(self) then
State.activeDialogueBox = nil
return originalTextBoxDraw(self)
end

State.activeDialogueBox = self
if GoldCompat.generation=="gen1" then
GoldCompat.__gen1DialoguePaletteOwner=self
end

if self.scrollPx and self.scrollPx > 0 then
self.scrollPx = self.scrollPx - 2
if self.scrollPx <= 0 then self.scrollPx = nil end
end

local r = self.game and self.game.renderer
if r and r.setUIAnchor then
r:setUIAnchor(self.boxTx * 8, self.boxTy * 8,
self.boxTw * 8, self.boxTh * 8, "bottom")
end
end

local originalChoiceDraw = ChoiceBox.draw
ChoiceBox.draw = function(self)
if self.__colosseumStarterSpecies and GoldCompat.starterPresentationEnabled() then
State.activeChoiceBox=self
return
end
if self.__colosseumNicknameChoice
and GoldCompat.flowPresentationEnabled("naming") then
State.activeChoiceBox=self
return
end
if not GoldCompat.dialoguePresentationEnabled(self) then
State.activeChoiceBox = nil
return originalChoiceDraw(self)
end

State.activeChoiceBox = self
if GoldCompat.generation=="gen1" then
GoldCompat.__gen1DialoguePaletteOwner=self
end
end

if mod.log then
mod.log:info("Colosseum Inspired UI Overhaul: dialogue overlay installed")
end
end

local function installPCIntegration()

local originalBoxMenuNew=BoxMenu.new
BoxMenu.new=function(game,...)
local menu=originalBoxMenuNew(game,...)
if menu then
menu.__gen3uiPCMain=true
if featureEnabled("revampedPokemonPC") then menu.isOpaque=false end

end
return menu
end

local originalMenuNew=Menu.new
Menu.new=function(game,items,opts,...)
local menu=originalMenuNew(game,items,opts,...)
if menu then
local first=shopMenuLabel(items and items[1])
local second=shopMenuLabel(items and items[2])

if type(items)=="table" and #items==2
and first=="USE" and second=="TOSS" then
menu.__gen3uiBagAction=true
if GoldCompat.bagPresentationEnabled() then menu.isOpaque=false end
elseif type(items)=="table" and DexUI.active then
local activeDex=DexUI.active
local dexHits=0
for _,entry in ipairs(items) do
local label=shopMenuLabel(entry)
if label=="DATA" or label=="CRY" or label=="AREA"
or label=="QUIT" or label=="CANCEL" then
dexHits=dexHits+1
end

if GoldCompat.generation=="gen1" and label=="AREA"
and not entry.__gen3uiLocationListPatched then
entry.__gen3uiLocationListPatched=true
local nativeArea=entry.onSelect
entry.onSelect=function(...)
local dex=DexUI.active or activeDex
if featureEnabled("revampedPokedex") and dex then
DexUI.turnPage(dex,"area")
return
end
if nativeArea then return nativeArea(...) end
end
end
end
if dexHits>=2 then
menu.__gen3uiPokedexAction=true
if featureEnabled("revampedPokedex") then menu.isOpaque=false end
DexUI.action=menu
elseif shopMainItems(items) then
menu.__gen3uiShopMain=true
if featureEnabled("revampedPokeMartUI") then menu.isOpaque=false end
elseif pcAccessItems(items) then
menu.__gen3uiPCAccess=true
if featureEnabled("revampedPokemonPC") then menu.isOpaque=false end
elseif pcMainItems(items) then
menu.__gen3uiPCMain=true
if featureEnabled("revampedPokemonPC") then menu.isOpaque=false end
elseif pcActionItems(items) then
menu.__gen3uiPCAction=true
if featureEnabled("revampedPokemonPC") then menu.isOpaque=false end
end
elseif shopMainItems(items) then
menu.__gen3uiShopMain=true
if featureEnabled("revampedPokeMartUI") then menu.isOpaque=false end
elseif pcItemRootItems(items) then
menu.__gen3uiPCItemRoot=true
if GoldCompat.itemPcPresentationEnabled() then menu.isOpaque=false end

local nativePCItemRootUpdate=menu.update
menu.update=function(self,dt)
if GoldCompat.itemPcPresentationEnabled() then
local input=self.game and self.game.input
local left=input and input:wasPressed("left")
local right=input and input:wasPressed("right")
if left or right then
local count=#(self.items or {})
if count>0 then
local previous=math.max(1,math.min(count,tonumber(self.index) or 1))
if left then
self.index=(previous>1) and previous-1 or count
else
self.index=(previous<count) and previous+1 or 1
end
if self.clampScroll then self:clampScroll() end
end
return
end
end
return nativePCItemRootUpdate(self,dt)
end
elseif pcAccessItems(items) then
menu.__gen3uiPCAccess=true
if featureEnabled("revampedPokemonPC") then menu.isOpaque=false end
elseif pcMainItems(items) then
menu.__gen3uiPCMain=true
if featureEnabled("revampedPokemonPC") then menu.isOpaque=false end
elseif pcActionItems(items) then
menu.__gen3uiPCAction=true
if featureEnabled("revampedPokemonPC") then menu.isOpaque=false end
end
end
return menu
end

do
local okPokedex,PokedexMenu=pcall(require,"src.ui.PokedexMenu")
if okPokedex and PokedexMenu and type(PokedexMenu.new)=="function"
and not PokedexMenu.__colosseumGen1Wrapped then
PokedexMenu.__colosseumGen1Wrapped=true
local nativePokedexNew=PokedexMenu.new
local nativePokedexDraw=PokedexMenu.draw
State.visualCache.wrapDexChoose(PokedexMenu)

PokedexMenu.new=function(game,opts,...)
local list=nativePokedexNew(game,opts,...)
if list then
list.__gen3uiPokedex=true
if featureEnabled("revampedPokedex") then list.isOpaque=false end
if featureEnabled("revampedPokedex") then
local okDex,installed,why=pcall(DexUI.applyColosseumDexGen1,game,list)
if not okDex or installed~=true then
GoldCompat.uiLog("warn","ColosseumDex Gen I overlay unavailable; native Pokédex retained: "
..tostring(okDex and why or installed))
end
end
DexUI.active=list
list.__gen3uiDexLocationPage=0
list.__gen3uiDexLastIndex=list.index

if type(list.update)=="function" and not list.__gen3uiDexUpdateWrapped then
list.__gen3uiDexUpdateWrapped=true
local nativeDexUpdate=list.update
list.update=function(self,dt,...)
if featureEnabled("revampedPokedex") and DexUI.handleInput(self,1) then return end
return nativeDexUpdate(self,dt,...)
end
end
end
return list
end

if type(nativePokedexDraw)=="function" then
PokedexMenu.draw=function(self,...)
if self.__gen3uiPokedex and featureEnabled("revampedPokedex")
and not self.__gen3uiPokedexRenderFailed then
self.isOpaque=false
DexUI.active=self
State.activeBagMenu=nil
return
end
if DexUI.active==self then DexUI.active=nil end
return nativePokedexDraw(self,...)
end
end
end
end

local originalListMenuNew=ListMenu.new
ListMenu.new=function(game,title,items,opts,...)
local list=originalListMenuNew(game,title,items,opts,...)
local upperTitle=tostring(title or ""):upper()

if list and GoldCompat.generation=="gen1" and upperTitle=="WHICH MOVE?"
and GoldCompat.pokemonPresentationEnabled() then
list.__gen3uiPPMovePicker=true
list.isOpaque=false
local party=State.activeItemTargetParty or State.activeParty
list.__gen3uiPPParty=party
if party then
party.__gen3uiPPMoveParty=true
party.isOpaque=false
end
local nativePPUpdate=list.update
list.update=function(self,dt)
self.isOpaque=false
local input=self.game and self.game.input
local pressed=input and input.pressed
if type(pressed)=="table" then
local savedUp,savedDown=pressed.up,pressed.down
if pressed.left and not pressed.up then pressed.up=pressed.left end
if pressed.right and not pressed.down then pressed.down=pressed.right end
local ok,result=pcall(nativePPUpdate,self,dt)
pressed.up,pressed.down=savedUp,savedDown
if not ok then error(result) end
return result
end
return nativePPUpdate(self,dt)
end
elseif list and (upperTitle=="POKéDEX" or upperTitle=="POKEDEX") then
list.__gen3uiPokedex=true
if featureEnabled("revampedPokedex") then list.isOpaque=false end
if GoldCompat.generation=="gen1" and featureEnabled("revampedPokedex") then
pcall(DexUI.applyColosseumDexGen1,game,list)
end
DexUI.active=list

if GoldCompat.generation=="gen1" then
local nativeDexUpdate=list.update
list.update=function(self,dt,...)
if featureEnabled("revampedPokedex") and DexUI.handleInput(self,1) then return end
return nativeDexUpdate(self,dt,...)
end
end
elseif list and opts and opts.dialogue
and (upperTitle=="BUY" or upperTitle=="SELL" or opts.itemBox and opts.money and not opts.kind) then
list.__gen3uiShopList=true
list.__gen3uiShopSell=upperTitle=="SELL" or (type(items)=="table" and items[1]~=nil and items[1].count~=nil)
if featureEnabled("revampedPokeMartUI") then list.isOpaque=false end
elseif list and (GoldCompat.pcItemListTitle(title) or (opts and opts.kind
and opts.kind:match("^pc_item_"))) then
list.__gen3uiPCItemList=true
list.__gen3uiPCItemMode=opts and opts.kind and opts.kind:match("^pc_item_(.+)$")
and opts.kind:match("^pc_item_(.+)$"):upper() or upperTitle:gsub(" ITEM$","")
if GoldCompat.itemPcPresentationEnabled() then list.isOpaque=false end
elseif list and (GoldCompat.pcListTitle(title) or (opts and
(opts.kind=="pc_box_deposit" or opts.kind=="pc_box_withdraw" or opts.kind=="pc_box_release"))) then
list.__gen3uiPCList=true
if opts and opts.kind and opts.kind:match("^pc_box_") then
local mode=opts.kind:match("^pc_box_(.+)$")
list.__colosseumPcMode=mode
list.__colosseumPcSource=mode=="deposit" and game.save.party or Boxes.active(game.save)
list.__colosseumPcTitle=mode=="deposit" and "PARTY (DEPOSIT)"
or ("BOX %d (%s)"):format(game.save.currentBox or 1,mode:upper())
upperTitle=list.__colosseumPcTitle
end
if featureEnabled("revampedPokemonPC") then list.isOpaque=false end
local nativePCUpdate=list.update
list.update=function(self,dt)
if not featureEnabled("revampedPokemonPC") then
return nativePCUpdate(self,dt)
end
if upperTitle=="CHANGE BOX" then
return nativePCUpdate(self,dt)
end
if upperTitle:find("DEPOSIT",1,true) then

return nativePCUpdate(self,dt)
end
local input=self.game and self.game.input
if not input then return nativePCUpdate(self,dt) end
local left=input:wasPressed("left")
local right=input:wasPressed("right")
local up=input:wasPressed("up")
local down=input:wasPressed("down")
if left or right or up or down then
local count=#(self.items or {})
local cancelIndex=nil
if count>0 then
local last=self.items[count]
local label=tostring(last and last.label or ""):upper()
if label:find("CANCEL",1,true) or label:find("BACK",1,true) then
cancelIndex=count
end
end
local gridCount=cancelIndex and cancelIndex-1 or count
local index=math.max(1,math.min(tonumber(self.index) or 1,math.max(1,count)))
local nextIndex=index
if cancelIndex and index==cancelIndex then
if up then nextIndex=math.max(1,math.min(gridCount,self.__colosseumPcLastBadge or math.max(1,gridCount-3))) end
else
self.__colosseumPcLastBadge=index
local col=(index-1)%4
if left and col>0 then
nextIndex=index-1
elseif right and col<3 and index<gridCount then
nextIndex=index+1
elseif up and index>4 then
nextIndex=index-4
elseif down then
if index+4<=gridCount then
nextIndex=index+4
elseif cancelIndex then
self.__colosseumPcLastBadge=index
nextIndex=cancelIndex
end
end
end
if nextIndex~=index then
self.index=nextIndex
self.scroll=0
pcall(function()
require("src.core.Sound").play(self.game.data,"Press_AB")
end)
end
return
end
return nativePCUpdate(self,dt)
end
end
return list
end
end

local function handleModOptionChanged(mod,payload)
if not payload or payload.mod ~= mod.id then return end

if payload.key == "colosseumBattleUI" and payload.value == false then
clearBattleUIState()
elseif payload.key == "colosseumPokemonMenu" and payload.value == false then
clearPokemonUIState()
DexUI.summary=nil
elseif payload.key == "revampedOverworldMenus" and payload.value == false then
clearOverworldMenuState()
elseif payload.key == "revampedPokemonPC" and payload.value == false then
clearPCUIState()
elseif payload.key == "revampedEvolutionUI" and payload.value == false then
if GoldCompat and type(GoldCompat.releaseStadiumUiActor)=="function" then
GoldCompat.releaseStadiumUiActor("evolution")
GoldCompat.releaseStadiumUiActor("evolution:new")
GoldCompat.releaseStadiumUiActor("hatch")
end
elseif payload.key == "revampedPokedex" and payload.value == false then
DexUI.active=nil
DexUI.action=nil
DexUI.entry=nil
if GoldCompat and type(GoldCompat.releaseStadiumUiActor)=="function" then
GoldCompat.releaseStadiumUiActor("pokedex")
end
elseif payload.key == "revampedDialogueBoxes" and payload.value == false then
State.activeDialogueBox=nil
State.activeChoiceBox=nil
elseif payload.key == "revampedBagUI" and payload.value == false then
State.activeBagMenu=nil
State.activeBagActionMenu=nil
elseif payload.key == "revampedItemPCUI" and payload.value == false then
clearPCUIState()
elseif payload.key == "revampedMoveManagerUI" and payload.value == false then
if DexUI.summary then DexUI.summary.__colosseumMoveManager=nil end
elseif payload.key == "revampedStarterUI" and payload.value == false then
if State.activeChoiceBox then
State.activeChoiceBox.__colosseumStarterSpecies=nil
State.activeChoiceBox.__colosseumStarterTextBox=nil
end
elseif payload.key == "revampedSafariUI" and payload.value == false then
if State.activeChoiceBox then State.activeChoiceBox.__colosseumSafariChoice=nil end
if State.activeBattle and GoldCompat.resolvedSafariState(State.activeBattle) then
State.activeBattle=nil
end
elseif payload.key == "revampedLocationBannerUI" and payload.value == false then
State.locationBannerName=nil
State.locationBannerPending=nil
State.locationBannerStarted=nil
end
end

local goldBattleScrubInstalled=false

GoldCompat.__cleanPortraitCache=GoldCompat.__cleanPortraitCache
or setmetatable({}, {__mode="k"})

function GoldCompat.prepareCleanResolvedPortrait(image,sourceMeta)
if not image then return nil,nil end
local cached=GoldCompat.__cleanPortraitCache[image]
if cached then return cached.image,cached.meta end

local meta={}
for k,v in pairs(type(sourceMeta)=="table" and sourceMeta or {}) do meta[k]=v end
local result=image
local ok,data=pcall(function() return image:newImageData() end)
if ok and data then
local iw,ih=data:getDimensions()
local function borderColor(px,py)
local r,g,b,a=data:getPixel(px,py)
local hi=math.max(r or 0,g or 0,b or 0)
local lo=math.min(r or 0,g or 0,b or 0)
return r,g,b,a,(a or 0)>0.80 and lo>0.86 and hi-lo<0.13
end
local br,bg,bb,ba,light=borderColor(0,0)
if not light then
local hi=math.max(br or 0,bg or 0,bb or 0)
local lo=math.min(br or 0,bg or 0,bb or 0)
light=(ba or 0)>0.80 and hi>0.52 and hi-lo<0.20
end
local matchingCorners=0
for _,corner in ipairs({{0,0},{iw-1,0},{0,ih-1},{iw-1,ih-1}}) do
local r,g,b,a,isLight=borderColor(corner[1],corner[2])
local hi=math.max(r or 0,g or 0,b or 0)
local lo=math.min(r or 0,g or 0,b or 0)
local matte=isLight or ((a or 0)>0.80 and hi>0.52 and hi-lo<0.20)
if matte and math.abs(r-br)<=0.18 and math.abs(g-bg)<=0.18
and math.abs(b-bb)<=0.18 and math.abs(a-ba)<=0.20 then
matchingCorners=matchingCorners+1
end
end

do
local queueX,queueY,seen={},{},{}
local head,tail=1,0
local removed=false
local function removable(r,g,b,a)
a=a or 0
if a<0.10 then return true end
local hi=math.max(r or 0,g or 0,b or 0)
local lo=math.min(r or 0,g or 0,b or 0)
return a>0.68 and lo>0.70 and hi-lo<0.24
end
local function enqueue(px,py)
if px<0 or py<0 or px>=iw or py>=ih then return end
local key=py*iw+px+1
if seen[key] then return end
local r,g,b,a=data:getPixel(px,py)
if removable(r,g,b,a) then
seen[key]=true
tail=tail+1; queueX[tail]=px; queueY[tail]=py
end
end
for px=0,iw-1 do enqueue(px,0); enqueue(px,ih-1) end
for py=1,ih-2 do enqueue(0,py); enqueue(iw-1,py) end
while head<=tail do
local px,py=queueX[head],queueY[head]; head=head+1
local r,g,b,a=data:getPixel(px,py)
if (a or 0)>0.03 then removed=true end
data:setPixel(px,py,r,g,b,0)
enqueue(px-1,py); enqueue(px+1,py)
enqueue(px,py-1); enqueue(px,py+1)
end
if removed then
local made,newImage=pcall(love.graphics.newImage,data)
if made and newImage then
result=newImage
if result.setFilter then pcall(result.setFilter,result,"nearest","nearest") end
end
end
end

do
local seen={}
local function light(px,py)
local r,g,b,a=data:getPixel(px,py)
if (a or 0)<0.55 then return false end
local hi=math.max(r or 0,g or 0,b or 0)
local lo=math.min(r or 0,g or 0,b or 0)
return lo>0.72 and hi-lo<0.22
end
local minComponent=math.max(64,math.floor(iw*ih*0.16))
for sy=0,ih-1 do for sx=0,iw-1 do
local sk=sy*iw+sx+1
if not seen[sk] and light(sx,sy) then
local qx,qy={sx},{sy}; seen[sk]=true
local head=1
while head<=#qx do
local px,py=qx[head],qy[head]; head=head+1
for _,d in ipairs({{-1,0},{1,0},{0,-1},{0,1}}) do
local nx,ny=px+d[1],py+d[2]
if nx>=0 and ny>=0 and nx<iw and ny<ih then
local nk=ny*iw+nx+1
if not seen[nk] and light(nx,ny) then
seen[nk]=true; qx[#qx+1]=nx; qy[#qy+1]=ny
end
end
end
end
if #qx>=minComponent then
for i=1,#qx do
local px,py=qx[i],qy[i]
local r,g,b=data:getPixel(px,py)
data:setPixel(px,py,r,g,b,0)
end
local made,newImage=pcall(love.graphics.newImage,data)
if made and newImage then
result=newImage
if result.setFilter then pcall(result.setFilter,result,"nearest","nearest") end
end
end
end
end end
end

local x0,y0,x1,y1=iw,ih,-1,-1
local boundsData=data
for py=0,ih-1 do
for px=0,iw-1 do
local _,_,_,a=boundsData:getPixel(px,py)
if (a or 0)>0.03 then
if px<x0 then x0=px end; if px>x1 then x1=px end
if py<y0 then y0=py end; if py>y1 then y1=py end
end
end
end
if x1>=x0 and y1>=y0 then
meta.x0,meta.x1,meta.y0,meta.y1=x0,x1,y0,y1
end
end

local prepared={image=result,meta=meta}
GoldCompat.__cleanPortraitCache[image]=prepared
return prepared.image,prepared.meta
end

GoldCompat.__stadiumUiActors=GoldCompat.__stadiumUiActors or {}
GoldCompat.__stadiumUiActorCache=GoldCompat.__stadiumUiActorCache or {}
GoldCompat.__stadiumUiPending=GoldCompat.__stadiumUiPending or {}
GoldCompat.__presentationProviderEpoch=GoldCompat.__presentationProviderEpoch or 0
GoldCompat.__loadedModCache=GoldCompat.__loadedModCache or {}
GoldCompat.__stadiumUiDexCache=GoldCompat.__stadiumUiDexCache
or setmetatable({}, {__mode="k"})
GoldCompat.__informationHostOS=GoldCompat.__informationHostOS
GoldCompat.__informationWarmRequests=GoldCompat.__informationWarmRequests or {}
GoldCompat.__informationViewerTouchAt=GoldCompat.__informationViewerTouchAt or 0

function GoldCompat.informationHostOS()
if GoldCompat.__informationHostOS then return GoldCompat.__informationHostOS end
local host="Unknown"
if love and love.system and type(love.system.getOS)=="function" then
local ok,value=pcall(love.system.getOS)
if ok and value then host=tostring(value) end
end
GoldCompat.__informationHostOS=host
return host
end

function GoldCompat.invalidatePresentationProviders(clearHandles)
GoldCompat.__presentationProviderEpoch=(GoldCompat.__presentationProviderEpoch or 0)+1
GoldCompat.__stableInformationProvider=nil
GoldCompat.__informationWarmRequests={}
if clearHandles~=false then GoldCompat.__loadedModCache={} end
end

function GoldCompat.stadiumUiClock()
if love and love.timer and type(love.timer.getTime)=="function" then
local value=love.timer.getTime()
if tonumber(value) then return tonumber(value) end
end
return os.clock and os.clock() or 0
end

function GoldCompat.releaseStadiumUiEntry(entry)
if not entry then return end
if entry.actor and type(entry.actor.release)=="function" then
pcall(entry.actor.release,entry.actor)
end
if entry.canvas and not entry.sharedCanvas and type(entry.canvas.release)=="function" then
pcall(entry.canvas.release,entry.canvas)
end
entry.actor=nil
entry.canvas=nil
end

function GoldCompat.releaseStadiumUiActor(kind)
local slots=GoldCompat.__stadiumUiActors
local cacheRoot=GoldCompat.__stadiumUiActorCache
local released={}
local function releaseOne(entry)
if entry and not released[entry] then
released[entry]=true
GoldCompat.releaseStadiumUiEntry(entry)
end
end
releaseOne(slots and slots[kind])
local cache=cacheRoot and cacheRoot[kind]
if cache and type(cache.entries)=="table" then
for _,entry in pairs(cache.entries) do releaseOne(entry) end
end
if slots then slots[kind]=nil end
if cacheRoot then cacheRoot[kind]=nil end
if GoldCompat.__stadiumUiPending then GoldCompat.__stadiumUiPending[kind]=nil end
end

GoldCompat.__stadiumUiCacheLimits=GoldCompat.__stadiumUiCacheLimits or (function()

local android=GoldCompat.informationHostOS()=="Android"
if android then return {pokedex=4,summary=3,pc=4,evolution=2,hatch=1} end
return {pokedex=6,summary=4,pc=6,evolution=2,hatch=1}
end)()

function GoldCompat.stadiumUiCache(kind)

local limit=GoldCompat.__stadiumUiCacheLimits[kind]
if not limit then return nil end
local root=GoldCompat.__stadiumUiActorCache
local cache=root[kind]
if not cache then
cache={entries={},limit=limit}
root[kind]=cache
else
cache.limit=limit
end
return cache
end

function GoldCompat.stadiumUiRememberActor(kind,entry)
local cache=GoldCompat.stadiumUiCache(kind)
if not (cache and entry and entry.modelKey) then return end

if tostring(entry.providerId or "")=="cbe:colosseum-pokemon" then

return
end
entry.lastUsed=GoldCompat.stadiumUiClock()
cache.entries[entry.modelKey]=entry

local count=0
for _ in pairs(cache.entries) do count=count+1 end
while count>(cache.limit or 12) do
local oldestKey,oldestEntry,oldestTime=nil,nil,math.huge
local current=GoldCompat.__stadiumUiActors and GoldCompat.__stadiumUiActors[kind]
for key,candidate in pairs(cache.entries) do
if candidate~=current then
local used=tonumber(candidate.lastUsed) or 0
if used<oldestTime then
oldestKey,oldestEntry,oldestTime=key,candidate,used
end
end
end
if not oldestKey then break end
cache.entries[oldestKey]=nil
GoldCompat.releaseStadiumUiEntry(oldestEntry)
count=count-1
end
end

function GoldCompat.stadiumUiCachedActor(kind,modelKey)
local cache=GoldCompat.stadiumUiCache(kind)
local entry=cache and cache.entries and cache.entries[modelKey]
if not (entry and entry.actor and entry.api) then return nil end
entry.lastUsed=GoldCompat.stadiumUiClock()
return entry
end

function GoldCompat.stadiumUiSelectionSettled(kind,modelKey)

-- Just long enough that holding a direction does not start a load for every row passed.
local delay=GoldCompat.informationHostOS()=="Android" and .12 or .045
if not delay then return true end
local pendingRoot=GoldCompat.__stadiumUiPending
local now=GoldCompat.stadiumUiClock()
local pending=pendingRoot[kind]
if not pending or pending.modelKey~=modelKey then
pendingRoot[kind]={modelKey=modelKey,since=now}
return false
end

return (now-(tonumber(pending.since) or now))>=delay
end

function GoldCompat.findLoadedMod(id)

if modRef
and (id=="COLOSSEUM_BATTLE_ENVIRONMENTS" or id=="colosseum_battle_environments")
and ((modRef.id=="COLOSSEUM_OVERHAUL")
or (modRef.exports and (modRef.exports.colosseumDex
or modRef.exports.informationModels or modRef.exports.battleCompatibility))) then
return modRef
end
if not (modRef and type(modRef.find)=="function") then return nil end
local cache=GoldCompat.__loadedModCache
local cached=cache[id]
if cached~=nil then return cached~=false and cached or nil end
local ok,handle=pcall(modRef.find,id)
if not ok or not handle then ok,handle=pcall(modRef.find,modRef,id) end
handle=(ok and handle) or nil
cache[id]=handle or false
return handle
end

function GoldCompat.colosseumModelsSelected(game)
local provider=GoldCompat.findLoadedMod("COLOSSEUM_BATTLE_ENVIRONMENTS")
if not provider then return false end
game=game or GoldCompat.game or (modRef and modRef.game)
local options=game and game.save and game.save.colosseumBattle
if options and options.pokemonModelsEnabled==false then return false end
local bridge=provider.exports and provider.exports.informationModels
if bridge and bridge.selected then
local ok,value=pcall(bridge.selected,bridge,{game=game})
if ok then return value~=false end
end
return true
end

function GoldCompat.expireCompactModelSlots()
local now=GoldCompat.stadiumUiClock()
if now-(GoldCompat.__compactSweepAt or 0)<.5 then return end
GoldCompat.__compactSweepAt=now
for kind,entry in pairs(GoldCompat.__stadiumUiActors or {}) do
if tostring(kind):match("^portrait:") and now-(entry.lastUsed or 0)>1 then
GoldCompat.releaseStadiumUiActor(kind)
local stage=GoldCompat.modelStage()
if stage then stage.release("information:"..tostring(kind)) end
end
end
end

function GoldCompat.drawColosseumModelStatus(game,mon,x,y,w,h,kind,why)
local UI=GoldCompat.ColosseumUI
local img=UI and UI.portraitFrame and UI.portraitFrame(game,mon,true)
if not (img and State.visualCache) then return false end
-- Large panels hold a small, dim portrait until the model is ready.
local room=math.min(w,h)
local loading=room>120
if loading then
-- Most models arrive before the eye would register anything in their place.
local since=GoldCompat.__statusSince or {}
GoldCompat.__statusSince=since
local key=GoldCompat.stadiumUiMonKey(mon)
local now=GoldCompat.stadiumUiClock()
local row=since[kind]
if not row or row.key~=key or now-row.seen>.3 then row={key=key,at=now};since[kind]=row end
row.seen=now
if now-row.at<.18 then return true end
local side=math.min(room*.36,150)
x,y,w,h=x+(w-side)/2,y+(h-side)/2,side,side
end
local G=love.graphics
G.push("all");G.origin();G.setShader()
local sx,sy,sw,sh=G.getScissor()
local cx,cy,cw,ch=x,y,w,h
if sx then
cx=math.max(x,sx);cy=math.max(y,sy)
cw=math.max(0,math.min(x+w,sx+sw)-cx);ch=math.max(0,math.min(y+h,sy+sh)-cy)
end
G.setScissor(cx,cy,cw,ch)
local ok,drew=pcall(State.visualCache.drawPortrait,img,x,y,w,h,loading and .45 or nil)
G.pop()
return ok and drew==true
end

GoldCompat.INFORMATION_SURFACES={summary=true,pokedex=true,pc=true,evolution=true,hatch=true,event=true,portrait=true}
function GoldCompat.cbeInformationModelService(game,mon,kind)
if not GoldCompat.INFORMATION_SURFACES[tostring(kind):match("^[^:]+")] then return nil,"not-information-surface" end

local request={game=game,mon=mon,kind=kind}
local cbeOnly=GoldCompat.colosseumModelsSelected(game) or (kind=="pc" or kind=="evolution" or kind=="hatch")
local providerEpoch=GoldCompat.__presentationProviderEpoch or 0
local stable=GoldCompat.__stableInformationProvider
if stable and stable.epoch==providerEpoch and stable.game==game
and stable.providerId=="cbe:colosseum-pokemon"
and stable.api and stable.context and GoldCompat.colosseumModelsSelected(game) then
local context=stable.context
context.game=game
context.sides=context.sides or {}
context.sides.player=context.sides.player or {}
local battler=context.sides.player.battler
if type(battler)~="table" then battler={};context.sides.player.battler=battler end
battler.mon=mon
return stable.api,stable.providerId,context,stable.owner
end

local provider=GoldCompat.findLoadedMod("COLOSSEUM_BATTLE_ENVIRONMENTS")
local bridge=provider and provider.exports and provider.exports.informationModels
local bridgeVersion=type(bridge)=="table" and tonumber(bridge.version or 0) or 0

if bridgeVersion>=1 then
local candidates={}
if cbeOnly then

if type(bridge.resolveColosseum)=="function" then
candidates[1]=bridge.resolveColosseum
end
elseif bridgeVersion>=4 and type(bridge.resolveSelected)=="function" then
candidates[1]=bridge.resolveSelected
elseif type(bridge.resolve)=="function" then
candidates[1]=bridge.resolve
end
local lastReason=cbeOnly and "cbe-models-disabled-or-unavailable"
or "resolved-presentation-is-2d"
for _,resolver in ipairs(candidates) do
local ok,api,providerId,context,owner=pcall(resolver,bridge,request)
if not ok or not api then
local ok2,a2,p2,c2,o2=pcall(resolver,request)
if ok2 and a2 then ok,api,providerId,context,owner=true,a2,p2,c2,o2
elseif ok then lastReason=tostring(providerId or lastReason)
else lastReason=tostring(api or a2 or lastReason) end
end
if ok and type(api)=="table"
and tonumber(api.version or 0)>=1
and type(api.acquire)=="function"
and type(api.withRenderer)=="function" then
providerId=tostring(providerId or "selected-portable-actors")
if providerId=="cbe:colosseum-pokemon" and type(context)=="table" then
GoldCompat.__stableInformationProvider={epoch=providerEpoch,game=game,
providerId=providerId,api=api,context=context,owner=owner}
end
return api,providerId,context,owner
end
end

return nil,lastReason
end

if cbeOnly then return nil,"cbe-information-bridge-unavailable" end

local stadium=GoldCompat.findLoadedMod("STADIUM_BATTLE_FX")
local exports=stadium and stadium.exports
local api=exports and exports.models
if type(api)=="table" and tonumber(api.version or 0)>=1
and type(api.acquire)=="function" and type(api.withRenderer)=="function" then
local context={apiVersion=1,game=game,battle=nil,
sides={player={battler={mon=mon}},enemy={battler=nil}},
phase="information",progress=1,groundY=0,
services={informationSurface=true,showroom=true}}
local registry=exports and exports.battles
if type(registry)=="table" and tonumber(registry.version or 0)>=1
and type(registry.selectedId)=="function" and type(registry.resolve)=="function" then
local okSelected,selectedId=pcall(registry.selectedId,registry,"models")
selectedId=okSelected and tostring(selectedId or "stadium:default") or "off"
if selectedId=="off" then return nil,"stadium-models-off" end
local okResolve,provider,entry=pcall(registry.resolve,registry,"models",context)
if okResolve then
local resolvedId=(type(entry)=="table" and entry.id) or selectedId
local builtin=exports and exports.modelProvider
if provider==builtin or resolvedId=="stadium:default" then
return api,tostring(resolvedId),context,stadium.id
end

if type(provider)=="table" and tonumber(provider.version or 0)>=1
and type(provider.acquire)=="function" and type(provider.withRenderer)=="function"
and provider.hostRender~=true then
return provider,tostring(resolvedId),context,stadium.id
end

return nil,"stadium-selected-provider-is-not-portable-3d"
end
return nil,"stadium-provider-resolution-failed"
end

if type(api.selected)=="function" then
local ok,value=pcall(api.selected,context)
if ok and value==false then return nil,"stadium-models-off" end
end
return api,"stadium:legacy-selected",context,stadium.id
end
return nil,"information-model-provider-unavailable"
end

function GoldCompat.cbeInformationBridge()
local provider=GoldCompat.findLoadedMod("COLOSSEUM_BATTLE_ENVIRONMENTS")
local bridge=provider and provider.exports and provider.exports.informationModels
if type(bridge)=="table" then return bridge end
return nil
end

function GoldCompat.touchCbeInformationViewer(kind)
local bridge=GoldCompat.cbeInformationBridge()
if not (bridge and tonumber(bridge.version or 0)>=5 and type(bridge.touchViewer)=="function") then return false end
local now=GoldCompat.stadiumUiClock()

if now-(tonumber(GoldCompat.__informationViewerTouchAt) or 0)<0.08 then return true end
GoldCompat.__informationViewerTouchAt=now
local ok,value=pcall(bridge.touchViewer,bridge,0.42,"colosseum-ui:"..tostring(kind or "information"))
if not ok then ok,value=pcall(bridge.touchViewer,0.42,"colosseum-ui:"..tostring(kind or "information")) end
return ok and value~=false
end

function GoldCompat.requestCbeInformationResident(game,mon,kind,modelKey)
local bridge=GoldCompat.cbeInformationBridge()
if not (bridge and tonumber(bridge.version or 0)>=5 and type(bridge.requestResident)=="function") then
return false,"unsupported"
end
local key=tostring(kind or "information").."|"..tostring(modelKey or GoldCompat.stadiumUiMonKey(mon))
local now=GoldCompat.stadiumUiClock()
local prior=GoldCompat.__informationWarmRequests[key]

if prior and now-(tonumber(prior.at) or 0)<8.0 then return true,prior.status or "queued" end
local request={game=game,mon=mon,kind=kind}
local ok,a,b,c=pcall(bridge.requestResident,bridge,request)
if not ok then ok,a,b,c=pcall(bridge.requestResident,request) end
if not ok then return true,"request-error" end
local accepted=a~=false
if accepted then
GoldCompat.__informationWarmRequests[key]={at=now,status=tostring(b or "queued")}
return true,tostring(b or "queued"),c
end
return true,tostring(b or "declined"),c
end

function GoldCompat.stadiumUiDexNumber(game,mon)
local species=mon and (mon.species or mon.id)

local explicit=tonumber(mon and (mon.nationalDex or mon.dex or mon.dexNumber))
if explicit and explicit%1==0 and explicit>=1 and explicit<=386 then
return math.floor(explicit)
end
local defs=game and game.data and game.data.pokemon
if not (defs and species~=nil) then return nil end

local cache=GoldCompat.__stadiumUiDexCache[defs]
if not cache then
cache={}
GoldCompat.__stadiumUiDexCache[defs]=cache
end
local speciesKey=tostring(species)
local cached=cache[speciesKey]
if cached~=nil then return cached~=false and cached or nil end

local def=defs[species]
local dex=def and tonumber(def.dex or def.index or def.number)
if not dex and tonumber(species) then dex=tonumber(species) end

if not dex then
local wanted=speciesKey:upper()
for _,candidate in pairs(defs) do
if type(candidate)=="table" then
local cid=tostring(candidate.id or ""):upper()
local cname=tostring(candidate.name or ""):upper()
if cid==wanted or cname==wanted then
dex=tonumber(candidate.dex or candidate.index or candidate.number)
if dex then break end
end
end
end
end
if dex then dex=math.floor(dex) end
cache[speciesKey]=dex or false
return dex
end

function GoldCompat.stadiumUiVariant(mon)
return GoldCompat.monIsShiny(mon) and "shiny" or "normal"
end

function GoldCompat.informationAnimationDwell(kind)

return GoldCompat.informationHostOS()=="Android" and .45 or .05
end

function GoldCompat.setCbeInformationAnimation(entry,enabled)
if not (entry and entry.actor) then return false end
local bridge=GoldCompat.cbeInformationBridge()
if bridge and tonumber(bridge.version or 0)>=6 and type(bridge.setAnimation)=="function" then
local ok,value=pcall(bridge.setAnimation,bridge,entry.actor,enabled==true)
if not ok then ok,value=pcall(bridge.setAnimation,entry.actor,enabled==true) end
if ok then return value~=false end
end

if type(entry.actor)=="table" then
entry.actor.informationAnimation=enabled==true
return true
end
return false
end

function GoldCompat.armCbeStaticInformationActor(entry,kind,now)
if not entry then return end
now=tonumber(now) or GoldCompat.stadiumUiClock()
entry.animationPromoted=false
entry.animationEligibleAt=now+GoldCompat.informationAnimationDwell(kind)
entry.lastActorUpdate=now
GoldCompat.setCbeInformationAnimation(entry,false)
end

function GoldCompat.stadiumUiMonKey(mon)
if type(mon)~="table" then return tostring(mon or "?") end

local species=mon.species or mon.id or mon.dex or mon.number or mon.index or "?"
return tostring(species)..":"..GoldCompat.stadiumUiVariant(mon)
end

function GoldCompat.updateStadiumUiInteraction(entry,x,y,w,h)

if not entry then return end
local function inside(px,py)
return px>=x and py>=y and px<=x+w and py<=y+h
end

local mouse=love and love.mouse
if mouse and type(mouse.getPosition)=="function" and type(mouse.isDown)=="function" then
local mx,my=mouse.getPosition()
local left,right,middle=mouse.isDown(1),mouse.isDown(2),mouse.isDown(3)
if entry.dragButton==1 and not left then entry.dragButton=nil end
if entry.dragButton==2 and not right then entry.dragButton=nil end
if not entry.dragButton and inside(mx,my) then
if left then entry.dragButton=1;entry.lastMouseX=mx;entry.lastMouseY=my
elseif right then entry.dragButton=2;entry.lastMouseX=mx;entry.lastMouseY=my end
end
if entry.dragButton then
local dx=mx-(entry.lastMouseX or mx)
local dy=my-(entry.lastMouseY or my)
entry.lastMouseX,entry.lastMouseY=mx,my
if entry.dragButton==1 then
entry.orbitYaw=(entry.orbitYaw or 0)+dx*0.012
entry.orbitPitch=math.max(-0.48,math.min(0.48,(entry.orbitPitch or 0)+dy*0.006))
elseif entry.dragButton==2 then
entry.zoom=math.max(0.62,math.min(1.70,(entry.zoom or 1)*math.exp(-dy*0.010)))
end
end
if inside(mx,my) and middle and not entry.middleWasDown then
entry.orbitYaw,entry.orbitPitch,entry.zoom=0,0,1
end
entry.middleWasDown=middle
end

local touch=love and love.touch
if touch and type(touch.getTouches)=="function" and type(touch.getPosition)=="function" then
local ids=touch.getTouches() or {}
local active=false
for _,id in ipairs(ids) do
if entry.touchId==nil or entry.touchId==id then
local tx,ty=touch.getPosition(id)
if entry.touchId==id or inside(tx,ty) then
if entry.touchId==nil then
entry.touchId=id;entry.lastTouchX=tx;entry.lastTouchY=ty
else
local dx=tx-(entry.lastTouchX or tx)
local dy=ty-(entry.lastTouchY or ty)
entry.orbitYaw=(entry.orbitYaw or 0)+dx*0.012
entry.orbitPitch=math.max(-0.48,math.min(0.48,(entry.orbitPitch or 0)+dy*0.006))
entry.lastTouchX,entry.lastTouchY=tx,ty
end
active=true
break
end
end
end
if entry.touchId and not active then
entry.touchId=nil;entry.lastTouchX=nil;entry.lastTouchY=nil
end
end
end

function GoldCompat.drawStadiumUiModel(game,mon,x,y,w,h,kind,serviceKind)
if not GoldCompat.INFORMATION_SURFACES[tostring(kind):match("^[^:]+")] then return false end
if not (game and mon and love and love.graphics) then return false end

GoldCompat.expireCompactModelSlots()
local compact=tostring(kind):match("^portrait:")~=nil
local slots=GoldCompat.__stadiumUiActors
local entry=slots[kind]
local strict=GoldCompat.colosseumModelsSelected(game)
if entry and ((strict and entry.providerId~="cbe:colosseum-pokemon")
or (not strict and entry.providerId=="cbe:colosseum-pokemon")) then
GoldCompat.releaseStadiumUiActor(kind);entry=nil
end
local visualKey=GoldCompat.stadiumUiMonKey(mon)
local now=GoldCompat.stadiumUiClock()
local providerEpoch=GoldCompat.__presentationProviderEpoch or 0
local api,providerId,context,dex,variant,modelKey,source

if entry and entry.actor and entry.api and entry.visualKey==visualKey
and entry.providerEpoch==providerEpoch then
api=entry.api
providerId=entry.providerId
context=entry.context
dex=entry.dex
variant=entry.variant
modelKey=entry.modelKey
source=entry.source or api.SELECTED or "selected"
entry.monRef=mon
entry.lastUsed=now
local battler=context and context.sides and context.sides.player
and context.sides.player.battler
if type(battler)=="table" then battler.mon=mon end
else
api,providerId,context=GoldCompat.cbeInformationModelService(game,mon,serviceKind or kind)
if not api then
if entry then GoldCompat.releaseStadiumUiActor(kind) end
return false
end

dex=GoldCompat.stadiumUiDexNumber(game,mon)
if not dex or dex<1 then return false end
variant=GoldCompat.stadiumUiVariant(mon)
local providerKey=tostring(providerId or "portable-actors")
modelKey=providerKey.."|"..visualKey
source=api.SELECTED or "selected"

if entry and entry.modelKey==modelKey and entry.actor and entry.api==api then
entry.monRef=mon
entry.providerEpoch=providerEpoch
entry.providerId=providerId
entry.context=context or entry.context
entry.source=source
entry.lastUsed=now
context=entry.context
local battler=context and context.sides and context.sides.player
and context.sides.player.battler
if type(battler)=="table" then battler.mon=mon end
else
if entry and tostring(entry.providerId or "")=="cbe:colosseum-pokemon" then

GoldCompat.releaseStadiumUiEntry(entry)
slots[kind]=nil
entry=nil
elseif GoldCompat.stadiumUiCache(kind) and entry then
GoldCompat.stadiumUiRememberActor(kind,entry)
slots[kind]=nil
entry=nil
elseif entry then
GoldCompat.releaseStadiumUiActor(kind)
entry=nil
end

entry=GoldCompat.stadiumUiCachedActor(kind,modelKey)
if entry and entry.api==api then
slots[kind]=entry
entry.monRef=mon
entry.providerEpoch=providerEpoch
entry.providerId=providerId
entry.source=source
entry.context=context or entry.context
GoldCompat.__stadiumUiPending[kind]=nil
context=entry.context
local battler=context and context.sides and context.sides.player
and context.sides.player.battler
if type(battler)=="table" then battler.mon=mon end

if type(entry.actor.idle)=="function" then pcall(entry.actor.idle,entry.actor) end
entry.lastActorUpdate=now
else
entry=nil
local peek
if type(api.peek)=="function" then
local ok,value=pcall(api.peek,source,dex,variant)
if ok and type(value)=="table" then peek=value end
end

local cbeProvider=tostring(providerId or "")=="cbe:colosseum-pokemon"
if cbeProvider then GoldCompat.touchCbeInformationViewer(kind) end
if cbeProvider and variant=="shiny" and (tonumber(api.shinySupportVersion) or 0)<1 then

return false
end

if cbeProvider and not (peek and peek.resident==true) then
if GoldCompat.stadiumUiSelectionSettled(kind,modelKey) then
GoldCompat.requestCbeInformationResident(game,mon,serviceKind or kind,modelKey)
end
return false
elseif peek and peek.resident~=true and not GoldCompat.stadiumUiSelectionSettled(kind,modelKey) then

return "pending"
end

local battler={mon=mon}
if type(context)=="table" then
context.sides=context.sides or {}
context.sides.player=context.sides.player or {}
context.sides.player.battler=battler
end

local acquireOk,actor=false,nil
if peek and peek.resident==true and type(api.acquireCached)=="function" then
acquireOk,actor=pcall(api.acquireCached,source,dex,variant,{
side="player",context=context,battler=battler,
})
end
if not (acquireOk and actor) then
acquireOk,actor=pcall(api.acquire,source,dex,variant,{
side="player",context=context,battler=battler,
})
end
if not (acquireOk and actor) then return false end

entry={actor=actor,dex=dex,variant=variant,modelKey=modelKey,
visualKey=visualKey,monRef=mon,providerId=providerId,api=api,
providerEpoch=providerEpoch,source=source,context=context,
canvas=nil,canvasW=0,canvasH=0,canvasReady=false,
lastActorUpdate=nil,lastRenderTime=nil,
orbitYaw=0,orbitPitch=0,zoom=1,dragButton=nil,
lastMouseX=nil,lastMouseY=nil,lastUsed=now}
slots[kind]=entry
if cbeProvider then GoldCompat.armCbeStaticInformationActor(entry,kind,now) end
GoldCompat.__stadiumUiPending[kind]=nil
if GoldCompat.stadiumUiCache(kind) then
GoldCompat.stadiumUiRememberActor(kind,entry)
end

if type(actor.spawn)=="function" then pcall(actor.spawn,actor,1) end
if type(actor.idle)=="function" then pcall(actor.idle,actor)
elseif type(actor.play)=="function" then pcall(actor.play,actor,"idle") end
end
end
end

local cbeActive=tostring(providerId or (entry and entry.providerId) or "")=="cbe:colosseum-pokemon"
if cbeActive then
GoldCompat.touchCbeInformationViewer(kind)

if entry and entry.animationEligibleAt==nil then
GoldCompat.armCbeStaticInformationActor(entry,kind,now)
end
if entry and not compact and not entry.animationPromoted and now>=(tonumber(entry.animationEligibleAt) or math.huge) then
entry.animationPromoted=true
entry.lastActorUpdate=now
GoldCompat.setCbeInformationAnimation(entry,true)
if not entry.__cbeIdlePrepRequested then
entry.__cbeIdlePrepRequested=true
GoldCompat.requestCbeInformationResident(game,mon,serviceKind or kind,entry.modelKey.."|idle")
end
end
end

local actor=entry and entry.actor
if not actor then return "pending" end

entry.hitRect={x=x,y=y,w=w,h=h}
entry.hitSeenAt=now
local oldYaw,oldPitch,oldZoom=entry.orbitYaw,entry.orbitPitch,entry.zoom
GoldCompat.updateStadiumUiInteraction(entry,x,y,w,h)
local interactionDirty=oldYaw~=entry.orbitYaw or oldPitch~=entry.orbitPitch
or oldZoom~=entry.zoom
entry.lastUsed=now

local stage=GoldCompat.modelStage()
if not stage then return false end
local android=GoldCompat.informationHostOS()=="Android"
local interacting=entry.dragButton~=nil or entry.touchId~=nil or interactionDirty
local moving=entry.animationPromoted==true or not cbeActive
local interval=android and 1/(compact and 12 or interacting and 30 or 24) or compact and 1/30 or 0
local size=math.floor(w+.5).."x"..math.floor(h+.5)
local due=not entry.canvas or entry.canvasSize~=size or GoldCompat.__stageOwner[kind]~=entry
or interactionDirty or moving and now-(entry.lastRenderTime or 0)>=interval
if due then
local dt=entry.lastActorUpdate and math.max(0,math.min(.12,now-entry.lastActorUpdate)) or 0
entry.lastActorUpdate=now
if moving and dt>0 and type(actor.update)=="function" then pcall(actor.update,actor,dt) end
local canvas,why=stage.paint("information:"..tostring(kind),actor,math.min(w,1400),math.min(h,1400),{
api=entry.api,yaw=entry.orbitYaw,pitch=entry.orbitPitch,zoom=1/math.max(.5,tonumber(entry.zoom) or 1),shadow=not compact})
if not canvas then entry.renderError=why;return false end
entry.renderError=nil;entry.canvas=canvas;entry.canvasSize=size;entry.sharedCanvas=true
entry.canvasReady=true;entry.lastRenderTime=now
GoldCompat.__stageOwner[kind]=entry
end
entry.shownAt=entry.shownAt or now
local fade=compact and 1 or math.min(1,(now-entry.shownAt)/.16)
-- The place is given in pixels, whatever the page around it is drawn with.
love.graphics.push("all");love.graphics.origin()
stage.present(entry.canvas,x,y,w,h,fade*fade*(3-2*fade))
love.graphics.pop()
if cbeActive and not compact and entry.animationPromoted then
stage.ahead(game,mon,game.save and game.save.party)
end
return true
end
GoldCompat.__stageOwner=setmetatable({},{__mode="v"})
function GoldCompat.modelStage()
if GoldCompat.__modelStage==nil then
local provider=GoldCompat.findLoadedMod("COLOSSEUM_BATTLE_ENVIRONMENTS")
GoldCompat.__modelStage=provider and provider.exports and provider.exports.modelStage or false
end
return GoldCompat.__modelStage or nil
end

function GoldCompat.drawInformationPortrait(game,mon,x,y,w,h,modelKind,spriteKind,serviceKind)

game=game or GoldCompat.game or (modRef and modRef.game)
local modelOk,modelDrew=pcall(
GoldCompat.drawStadiumUiModel,game,mon,x,y,w,h,modelKind,serviceKind)
if modelOk and modelDrew==true then return true end

if GoldCompat.colosseumModelsSelected(game) then
return GoldCompat.drawColosseumModelStatus(game,mon,x,y,w,h,modelKind,
modelOk and nil or tostring(modelDrew))
end
return GoldCompat.drawCleanResolvedPortrait(game,mon,x,y,w,h,spriteKind)
end

function GoldCompat.drawStatsInformationPortrait(game,mon,x,y,w,h)
return GoldCompat.drawInformationPortrait(
game,mon,x,y,w,h,"summary","summary")
end

function GoldCompat.drawPokedexInformationPortrait(game,mon,x,y,w,h)

local result=GoldCompat.drawInformationPortrait(
game,mon,x,y,w,h,"pokedex","dex")
if result then return result end

if mon and tonumber(mon.nationalDex or mon.dex)
and GoldCompat.ColosseumUI and type(GoldCompat.ColosseumUI.drawPortrait)=="function" then
local ok,drew=pcall(GoldCompat.ColosseumUI.drawPortrait,game,mon,x,y,w,h)
if ok and drew then return drew end
end
return false
end

function GoldCompat.drawPcInformationPortrait(game,mon,x,y,w,h)

return GoldCompat.drawInformationPortrait(
game,mon,x,y,w,h,"pc","pc","pc")
end

function GoldCompat.drawCleanResolvedPortrait(game,mon,x,y,w,h,kind)
if GoldCompat.colosseumModelsSelected(game) and mon and not mon.isEgg and not mon.egg then
local slot=("portrait:%s:%d:%d:%d:%d"):format(tostring(kind or "menu"),math.floor(x+.5),math.floor(y+.5),math.floor(w+.5),math.floor(h+.5))
return GoldCompat.drawInformationPortrait(game,mon,x,y,w,h,slot,kind,slot)
end

local ok,image,meta=pcall(spritePortraitResolver.resolve,game,mon,kind)
if not (ok and image) then return false end
image,meta=GoldCompat.prepareCleanResolvedPortrait(image,meta)
if not image then return false end

local iw,ih=image:getDimensions()
if not iw or not ih or iw<=0 or ih<=0 then return false end
local x0,y0,x1,y1=0,0,iw-1,ih-1
if type(meta)=="table" and meta.x0 and meta.x1 and meta.y0 and meta.y1 then
x0,y0,x1,y1=meta.x0,meta.y0,meta.x1,meta.y1
end
local vw,vh=math.max(1,x1-x0+1),math.max(1,y1-y0+1)
local scale=math.min((w*0.88)/vw,(h*0.88)/vh)
local visibleCX=(x0+x1+1)*0.5
local visibleCY=(y0+y1+1)*0.5
local dx=x+w*0.5-visibleCX*scale
local dy=y+h*0.5-visibleCY*scale

local G=love.graphics
G.push("all"); G.origin(); G.setColor(1,1,1,1)

local sx,sy,sw,sh=G.getScissor()
local clipX,clipY,clipW,clipH=x,y,w,h
if sx then
local rx=math.max(clipX,sx)
local ry=math.max(clipY,sy)
local rr=math.min(clipX+clipW,sx+sw)
local rb=math.min(clipY+clipH,sy+sh)
clipX,clipY,clipW,clipH=rx,ry,math.max(0,rr-rx),math.max(0,rb-ry)
end
G.setScissor(clipX,clipY,clipW,clipH)
G.draw(image,dx,dy,0,scale,scale)
if type(meta)=="table" and meta.trueColor then
local PaletteFX=GoldCompat.__paletteFxModule
if PaletteFX==nil then
local okPalette,value=pcall(require,"src.render.PaletteFX")
PaletteFX=(okPalette and value) or false
GoldCompat.__paletteFxModule=PaletteFX
end
if PaletteFX and type(PaletteFX.markTrueColor)=="function" then
local mx=math.max(x,dx)
local my=math.max(y,dy)
local mr=math.min(x+w,dx+iw*scale)
local mb=math.min(y+h,dy+ih*scale)
if mr>mx and mb>my then
pcall(PaletteFX.markTrueColor,mx,my,mr-mx,mb-my)
end
end
end
G.pop()
return true
end

function GoldCompat.genderSymbol(mon)
local gender=mon and mon.gender
if gender=="male" or gender=="female" then return gender end
return nil
end

function GoldCompat.drawGenderIcon(x,y,size,gender)
if gender~="male" and gender~="female" then return false end
local G=love.graphics

size=math.max(8,math.min(22,size or 11))
local line=math.max(1.4,size*0.16)
local r=size*0.25
local cx=x+r+1
local cy=y+r+1

G.push("all")
G.origin()
if G.setLineStyle then G.setLineStyle("smooth") end
G.setLineWidth(line)

if gender=="female" then
G.setColor(0.95,0.20,0.52,1)
G.circle("line",cx,cy,r)
local stemTop=cy+r
local stemBottom=cy+r+size*0.34
G.line(cx,stemTop,cx,stemBottom)
local crossY=cy+r+size*0.22
G.line(cx-size*0.17,crossY,cx+size*0.17,crossY)
else
G.setColor(0.02,0.63,0.84,1)
G.circle("line",cx,cy,r)

local x1=cx+r*0.68
local y1=cy-r*0.68
local x2=cx+r+size*0.30
local y2=cy-r-size*0.30
G.line(x1,y1,x2,y2)

local arm=size*0.19
G.line(x2-arm,y2,x2,y2)
G.line(x2,y2,x2,y2+arm)
end

G.setColor(1,1,1,1)
G.pop()
return true
end

function GoldCompat.prepareGoldStartMenu(self)

if not self.__gen3uiDisplayItems then
self.__gen3uiDisplayItems={}
end
for i,item in ipairs(self.items or {}) do
local copy={}
for k,v in pairs(item) do copy[k]=v end
local label=tostring(copy.label or copy.value or "")
if label:find("GEAR") or label:find("<PO>") or label:find("<KE>") then
copy.label="PokéGear"
end
self.__gen3uiDisplayItems[i]=copy
end

self.__gen3uiOriginalItems=self.items
self.items=self.__gen3uiDisplayItems

local count=#(self.items or {})
self.index=(self.list and self.list.index) or self.index or 1
self.maxVisible=math.min(8,count)
self.scroll=0
if count>self.maxVisible then
self.scroll=math.max(0,math.min(
self.index-math.ceil(self.maxVisible/2),
count-self.maxVisible))
end
State.activeStartMenu=self
end

function GoldCompat.drawGoldStartConfirm(self)
if self.phase~="confirm" then return end
local ox,oy,sc=finalCanvas()
local G=love.graphics
local x,y,w,h=26,48,108,50

G.push("all")
G.translate(ox,oy)
G.scale(sc,sc)
G.setColor(0.05,0.05,0.05,0.35)
G.rectangle("fill",x+2,y+2,w,h)
G.setColor(0.08,0.08,0.07,1)
G.rectangle("fill",x,y,w,h)
G.setColor(0.99,0.985,0.95,1)
G.rectangle("fill",x+2,y+2,w-4,h-4)
drawUnifiedBorder(x,y,w,h,0)

for i=1,2 do
local yy=y+24+(i-1)*11
if self.confirmChoice==i then
G.setColor(0.10,0.10,0.09,1)
roundedRect("fill",x+65,yy-1,32,9,2)
end
end
G.pop()

finalText("Return to title screen?",x+8,y+8,3.8,
{0.06,0.06,0.06,1},ox,oy,sc)

finalText("YES",x+71,y+24,3.2,
self.confirmChoice==1 and {1,1,1,1} or {0.06,0.06,0.06,1},
ox,oy,sc)
finalText("NO",x+71,y+35,3.2,
self.confirmChoice==2 and {1,1,1,1} or {0.06,0.06,0.06,1},
ox,oy,sc)
end

function GoldCompat.drawGoldPartyMenu(self,winW,winH)
if featureEnabled("colosseumPokemonMenu") then
self.isOpaque=false
self.__gen3uiColosseumParty=true
return GoldCompat.drawColosseumParty(self.game,self)
end

self.__gen3uiColosseumParty=nil
local party=self.party or {}
local G=love.graphics
local ox,oy,sc=partyLogicalCanvas()

partyRenderOX,partyRenderOY,partyRenderScale=ox,oy,sc

G.push("all")
G.translate(ox,oy)
G.scale(sc,sc)

G.setColor(0.94,0.93,0.87,1)
G.rectangle("fill",0,0,160,144)

G.setColor(0.08,0.08,0.08,1)
G.rectangle("fill",4,4,152,16)
G.setColor(0.99,0.985,0.955,1)
G.rectangle("fill",5,5,150,14)
G.pop()

partyText("POKéMON",10,6,6,{0.06,0.06,0.06,1})

if #party==0 then
partyText("No POKéMON!",12,62,6,{0.06,0.06,0.06,1})
return
end

local selected=math.max(1,math.min(self.index or 1,#party))
local mon=party[selected]
local def=mon and self.pokemon and self.pokemon[mon.species]

local lx,ly,lw,lh=4,23,74,101
G.push("all")
G.translate(ox,oy)
G.scale(sc,sc)
partySlotPanel(lx,ly,lw,lh,true)

if mon then
G.pop()
local drewResolved=false
G.push("all")
G.origin()
drewResolved=GoldCompat.drawStatsInformationPortrait(
self.game,mon,
ox+(lx+7)*sc,oy+(ly+14)*sc,31*sc,28*sc)
G.pop()
G.push("all")
G.translate(ox,oy)
G.scale(sc,sc)
if not drewResolved then
G.push("all")
G.translate(lx+9,ly+15)
G.scale(1.8,1.8)
self:drawIcon(mon,0,0)
G.pop()
end
end
G.pop()

if mon then
local name=mon.isEgg and "EGG"
or tostring(mon.nickname or (def and def.name) or mon.species or "POKéMON")
partyText(name,lx+7,ly+5,5.2,{0.06,0.06,0.06,1})
local gender=GoldCompat.genderSymbol(mon)

if not mon.isEgg then
local lv="Lv."..tostring(mon.level or "?")
partyText(lv,lx+lw-7-partyTextWidth(lv,4),ly+6,4,
{0.06,0.06,0.06,1})

local hpMax=math.max(1,mon.maxHp or (mon.stats and mon.stats.hp) or 1)
local hpNow=mon.hp or 0
local hpText=tostring(hpNow).."/"..tostring(hpMax)
local hpY=ly+44
local hpValueX=lx+lw-7-partyTextWidth(hpText,3)
local hpBarX=lx+21
local hpBarW=math.max(17,hpValueX-hpBarX-3)

partyText("HP",lx+9,hpY,3,{0.08,0.08,0.08,1})

G.push("all")
G.translate(ox,oy)
G.scale(sc,sc)
local ratio=math.max(0,math.min(1,hpNow/hpMax))
G.setColor(0.10,0.10,0.09,1)
roundedRect("fill",hpBarX,hpY+1,hpBarW,4,1.5)
G.setColor(0.78,0.76,0.63,1)
roundedRect("fill",hpBarX+1,hpY+2,hpBarW-2,2,1)
if hpNow>0 then
local r,gg,b,a=hpColor(ratio)
G.setColor(r,gg,b,a)
roundedRect("fill",hpBarX+1,hpY+2,
math.max(1,(hpBarW-2)*ratio),2,1)
end
G.pop()

partyText(hpText,hpValueX,hpY,3,{0.08,0.08,0.08,1})

if gender then
pcall(GoldCompat.drawGenderIcon,
ox+(lx+14)*sc,oy+(ly+52)*sc,12,gender)
end

local rowData=self.rowFor and self.rowFor(mon) or nil
if rowData and rowData.status then
partyText(rowData.status,lx+9,ly+49,2.8,{0.44,0.14,0.14,1})
end

partyText("EXP",lx+9,ly+56,2.5,{0.34,0.45,0.50,1})
G.push("all")
G.translate(ox,oy)
G.scale(sc,sc)
local expRatio=partyExpRatio(self.game,mon)
G.setColor(0.10,0.18,0.24,1)
roundedRect("fill",lx+21,ly+57,lw-29,4,1.5)
G.setColor(0.14,0.28,0.38,1)
roundedRect("fill",lx+22,ly+58,lw-31,2,1)
if expRatio>0 then
G.setColor(0.08,0.48,0.96,1)
roundedRect("fill",lx+22,ly+58,(lw-31)*expRatio,2,1)
end
G.pop()

local moves=mon.moves or {}
local stripX=lx+6
local stripY=ly+62
local stripW=lw-12
local moveGap=1
local moveW=(stripW-moveGap*3)/4
local moveH=20

G.push("all")
G.translate(ox,oy)
G.scale(sc,sc)
G.setColor(0.70,0.68,0.59,1)
G.rectangle("fill",lx+7,ly+61,lw-14,1)

for i=1,4 do
local cx=stripX+(i-1)*(moveW+moveGap)
G.setColor(0.965,0.95,0.88,1)
roundedRect("fill",cx,stripY,moveW,moveH,1.2)
G.setColor(0.74,0.71,0.61,1)
roundedRect("line",cx,stripY,moveW,moveH,1.2)
end
G.pop()

for i=1,4 do
local entry=moves[i]
local cx=stripX+(i-1)*(moveW+moveGap)
local moveName=partyMoveName(self.game,entry)
local pp=partyMovePP(self.game,entry)

local nameSize=2.35
while nameSize>1.45 and partyTextWidth(moveName,nameSize)>moveW-3 do
nameSize=nameSize-0.12
end

partyText(moveName,cx+1.5,stripY+4,nameSize,
{0.06,0.06,0.06,1},"center",moveW-3)
if pp~="" then
partyText(pp,cx+1.5,stripY+13,1.8,
{0.24,0.24,0.21,1},"center",moveW-3)
end
end

local stats={
{"ATK",partyStat(mon,"attack","atk")},
{"DEF",partyStat(mon,"defense","def")},
{"SPD",partyStat(mon,"speed","spd")},
{"SPA",partyStat(mon,"specialAttack","spAtk","special")},
{"SPD",partyStat(mon,"specialDefense","spDef","special")},
}
local statY=ly+lh-15
local innerX=lx+6
local innerW=lw-12
local colW=innerW/5

G.push("all")
G.translate(ox,oy)
G.scale(sc,sc)
G.setColor(0.74,0.72,0.64,1)
G.rectangle("fill",lx+7,statY-1,lw-14,1)
G.pop()

for i,s in ipairs(stats) do
local cx=innerX+(i-1)*colW
local label=s[1]
local value=tostring(s[2])
partyText(label,cx+(colW-partyTextWidth(label,1.7))/2,statY,1.7,
{0.25,0.25,0.22,1})
partyText(value,cx+(colW-partyTextWidth(value,2.4))/2,statY+4,2.4,
{0.06,0.06,0.06,1})
end

if mon.item and mon.item~=0 and mon.item~="" then
local itemName=tostring(mon.item)
local idef=self.items and self.items[mon.item]
if idef and idef.name then itemName=idef.name end
if #itemName>13 then itemName=itemName:sub(1,12).."." end
partyText("HELD "..itemName,lx+31,ly+50,1.9,{0.34,0.34,0.30,1})
end
else
partyText("EGG",lx+9,ly+49,4,{0.18,0.18,0.16,1})
end
end

local rx,rw=80,76
local slotH,gap=16,1

for i,m in ipairs(party) do
if i>6 then break end
local yy=23+(i-1)*(slotH+gap)
local isSelected=i==selected
local d=self.pokemon and self.pokemon[m.species]

G.push("all")
G.translate(ox,oy)
G.scale(sc,sc)

if isSelected then
G.setColor(0.10,0.10,0.10,1)
roundedRect("fill",rx,yy,rw,slotH,3)
G.setColor(0.985,0.975,0.92,1)
roundedRect("fill",rx+2,yy+2,rw-4,slotH-4,2)
G.setColor(0.62,0.48,0.20,1)
roundedRect("line",rx+3,yy+3,rw-6,slotH-6,2)
else
partySlotPanel(rx,yy,rw,slotH,false)
end

G.push("all")
G.translate(rx+2,yy)
if not GoldCompat.drawColosseumPortrait(self.game,m,0,0,16,16) then self:drawIcon(m,0,0) end
G.pop()
G.pop()

local n=m.isEgg and "EGG"
or tostring(m.nickname or (d and d.name) or m.species or "POKéMON")
if #n>10 then n=n:sub(1,9).."." end
partyText(n,rx+19,yy+1,3.3,{0.06,0.06,0.06,1})
local rowGender=GoldCompat.genderSymbol(m)
if rowGender and not m.isEgg then
local gx=math.min(rx+20+partyTextWidth(n,3.3),rx+rw-27)
pcall(GoldCompat.drawGenderIcon,
ox+gx*sc,oy+(yy+2.7)*sc,8,rowGender)
end

if not m.isEgg then
local lv="Lv."..tostring(m.level or "?")
partyText(lv,rx+rw-4-partyTextWidth(lv,3),yy+1,3,
{0.06,0.06,0.06,1})

local mhp=math.max(1,m.maxHp or (m.stats and m.stats.hp) or 1)
local ratio=math.max(0,math.min(1,(m.hp or 0)/mhp))

G.push("all")
G.translate(ox,oy)
G.scale(sc,sc)
G.setColor(0.10,0.10,0.09,1)
roundedRect("fill",rx+19,yy+9,39,4,1.5)
G.setColor(0.78,0.76,0.63,1)
roundedRect("fill",rx+20,yy+10,37,2,1)
if (m.hp or 0)>0 then
local r,gg,b,a=hpColor(ratio)
G.setColor(r,gg,b,a)
roundedRect("fill",rx+20,yy+10,math.max(1,37*ratio),2,1)
end
G.pop()

local hp=tostring(m.hp or 0).."/"..tostring(mhp)
partyText(hp,rx+rw-4-partyTextWidth(hp,2.4),yy+9,2.4,
{0.18,0.18,0.16,1})
end
end

G.push("all")
G.translate(ox,oy)
G.scale(sc,sc)
local fy=127
G.setColor(0.08,0.08,0.07,1)
G.rectangle("fill",4,fy,152,13)
G.pop()

local prompt=self.switchFrom and "Move to where?"
or tostring(self.prompt or "Choose a POKéMON.")
prompt=prompt:gsub("<PK><MN>","POKéMON")
if #prompt>34 then prompt=prompt:sub(1,33).."." end
partyText(prompt,8,130,3.6,{1,1,1,1})

if self.submenu and self.submenu.items then
local count=#self.submenu.items
local w=48
local h=count*10+6
local x=108
local y=math.max(24,124-h)

G.push("all")
G.translate(ox,oy)
G.scale(sc,sc)
G.setColor(0.08,0.08,0.07,1)
G.rectangle("fill",x,y,w,h)
G.setColor(0.99,0.985,0.95,1)
G.rectangle("fill",x+2,y+2,w-4,h-4)
drawUnifiedBorder(x,y,w,h,0)

for i=1,count do
local yy=y+3+(i-1)*10
if i==self.submenu.index then
G.setColor(0.10,0.10,0.09,1)
G.rectangle("fill",x+4,yy,w-8,9)
end
end
G.pop()

for i,item in ipairs(self.submenu.items) do
local yy=y+3+(i-1)*10
partyText(item.label,x+8,yy+1,3,
i==self.submenu.index and {1,1,1,1} or {0.06,0.06,0.06,1})
end
end
end

function GoldCompat.dexMapLabel(data,mapId)
local map=data and data.gen2Maps and data.gen2Maps[mapId]
if map then
if map.name and tostring(map.name)~="" then return tostring(map.name) end
local landmarkIndex=map.landmark
if landmarkIndex then
local ok,Nests=pcall(require,"src.core.gen2.Nests")
if ok and Nests then
local landmark=Nests.landmark(data,landmarkIndex)
if landmark then
local name=landmark.name or landmark.label or landmark.title
if not name and type(landmark.lines)=="table" then
name=table.concat(landmark.lines," ")
end
if name and tostring(name)~="" then return tostring(name) end
end
end
end
end
return tostring(mapId or "UNKNOWN")
:gsub("^MAP_",""):gsub("_"," "):gsub("%s+"," ")
end

function GoldCompat.locationBannerMapId(game)
local world=game and (game.overworld or game.world)
local map=world and world.map
local mapId=map and (map.id or map.name)
if mapId==nil or tostring(mapId)=="" then return nil end
return tostring(mapId)
end

GoldCompat.LOCATION_BANNER_WORDS=GoldCompat.LOCATION_BANNER_WORDS or {

KANTO=true,JOHTO=true,PALLET=true,VIRIDIAN=true,PEWTER=true,CERULEAN=true,
LAVENDER=true,VERMILION=true,CELADON=true,FUCHSIA=true,FUSCHIA=true,
CINNABAR=true,SAFFRON=true,INDIGO=true,PLATEAU=true,
NEW=true,BARK=true,CHERRYGROVE=true,VIOLET=true,AZALEA=true,GOLDENROD=true,
ECRUTEAK=true,OLIVINE=true,CIANWOOD=true,MAHOGANY=true,BLACKTHORN=true,
SILVER=true,

ROUTE=true,TOWN=true,CITY=true,ISLAND=true,ISLANDS=true,ROAD=true,PATH=true,
FOREST=true,CAVE=true,CAVES=true,TUNNEL=true,MOUNTAIN=true,MT=true,MOON=true,
SEAFOAM=true,VICTORY=true,DIGLETT=true,DIGLETTS=true,ROCK=true,POWER=true,
PLANT=true,SAFARI=true,ZONE=true,SECRET=true,HOUSE=true,ENTRANCE=true,EXIT=true,
GATE=true,PORT=true,DOCK=true,HARBOR=true,BRIDGE=true,LAKE=true,RAGE=true,
NATIONAL=true,PARK=true,RUINS=true,ALPH=true,UNION=true,SLOWPOKE=true,WELL=true,
ILEX=true,BURNED=true,SPROUT=true,TIN=true,BELL=true,WHIRL=true,ICE=true,
DRAGON=true,DRAGONS=true,DEN=true,MORTAR=true,TOHJO=true,FALLS=true,
DARK=true,ROCK=true,RECEIVING=true,

CENTER=true,CENTRE=true,POKE=true,POKEMON=true,MART=true,GYM=true,LAB=true,
TOWER=true,LIGHTHOUSE=true,MANSION=true,DEPT=true,STORE=true,SHOP=true,
UNDERGROUND=true,BASEMENT=true,FLOOR=true,ROOF=true,ROOM=true,HALL=true,
OFFICE=true,CLUB=true,HOTEL=true,MUSEUM=true,SCHOOL=true,ACADEMY=true,
DAY=true,CARE=true,BIKE=true,TRAIN=true,STATION=true,RADIO=true,
GAME=true,CORNER=true,PRIZE=true,THEATER=true,THEATRE=true,DANCE=true,
RESTAURANT=true,CAFE=true,WARDEN=true,HEADQUARTERS=true,HQ=true,
ELEVATOR=true,LIFT=true,LOBBY=true,RECEPTION=true,

OAK=true,OAKS=true,ELM=true,ELMS=true,BILL=true,BILLS=true,FUJI=true,FUJIS=true,
MR=true,PSYCHIC=true,NAME=true,RATER=true,MOVE=true,DELETER=true,RELEARNER=true,
FAN=true,ROCKET=true,HIDEOUT=true,SILPH=true,CO=true,ANNE=true,SS=true,
COPYCAT=true,FIGHTING=true,DOJO=true,TRADE=true,BADGE=true,FISHING=true,
GOOD=true,ROD=true,OLD=true,MAN=true,REDS=true,BLUES=true,PLAYERS=true,
MOMS=true,KURTS=true,EARLS=true,KENYAS=true,KIMONO=true,CHARCOAL=true,KILN=true,
BATTLE=true,FRONTIER=true,TRAINER=true,HOUSE=true,

POKEGEAR=true,BUG=true,CONTEST=true,HAIRCUT=true,BROTHERS=true,COM=true,SEER=true,SEERS=true,
GOLDENROD=true,DEPARTMENT=true,STORE=true,UNDERGROUND=true,
RADIO=true,LIGHTHOUSE=true,AQUA=true,FAST=true,SHIP=true,OUTSIDE=true,INSIDE=true,
DRAGON=true,SHRINE=true,WHIRLPOOL=true,MAZE=true,FOREST=true,
COTTAGE=true,KITCHEN=true,PHARMACY=true,OBSERVATORY=true,
LOCKER=true,WAREHOUSE=true,TERMINAL=true,LOUNGE=true,
}

GoldCompat.LOCATION_BANNER_ALIASES=GoldCompat.LOCATION_BANNER_ALIASES or {
OAKSLAB="OAK'S LAB", ELMSLAB="ELM'S LAB", BILLSHOUSE="BILL'S HOUSE",
MRFUJISHOUSE="MR. FUJI'S HOUSE", SAFARIZONE="SAFARI ZONE",
SAFARIZONEGATE="SAFARI ZONE GATE",
}

function GoldCompat.locationBannerSplitWord(word)
word=tostring(word or "")
if word=="" or word:find("%d") or GoldCompat.LOCATION_BANNER_WORDS[word] then
return word
end

local n=#word
local best={[1]={text="",unknownChars=0,unknownRuns=0,parts=0,score=0}}

local function better(a,b)
if not b then return true end
if a.unknownChars~=b.unknownChars then return a.unknownChars<b.unknownChars end
if a.unknownRuns~=b.unknownRuns then return a.unknownRuns<b.unknownRuns end
if a.parts~=b.parts then return a.parts<b.parts end
return a.score>b.score
end

local function append(state,token,isUnknown)
local row={
text=state.text=="" and token or (state.text.." "..token),
unknownChars=state.unknownChars+(isUnknown and #token or 0),
unknownRuns=state.unknownRuns+(isUnknown and 1 or 0),
parts=state.parts+1,
score=state.score+(isUnknown and 0 or (#token*#token)),
}
return row
end

local function knownStartsAt(pos)
for finish=pos,n do
if GoldCompat.LOCATION_BANNER_WORDS[word:sub(pos,finish)] then return true end
end
return false
end

for i=1,n do
local state=best[i]
if state then
for j=i,n do
local token=word:sub(i,j)
if GoldCompat.LOCATION_BANNER_WORDS[token] then
local row=append(state,token,false)
if better(row,best[j+1]) then best[j+1]=row end
end
end

for j=i,n do
if j==n or knownStartsAt(j+1) then
local token=word:sub(i,j)
local row=append(state,token,true)
if better(row,best[j+1]) then best[j+1]=row end
end
end
end
end
return best[n+1] and best[n+1].text or word
end

function GoldCompat.locationBannerFormatRaw(label)
label=tostring(label or ""):upper()
:gsub("^MAP_",""):gsub("_+"," "):gsub("%-+"," ")
:gsub("%s+"," "):gsub("^%s+",""):gsub("%s+$","")
if label=="" then return label end

local aliasKey=label:gsub("[^A-Z0-9]","")
local alias=GoldCompat.LOCATION_BANNER_ALIASES[aliasKey]
if alias then return alias end

label=label:gsub("(%a)(%d)","%1 %2"):gsub("(%d)(%a)","%1 %2")
label=label:gsub("([A-Z])B%s+(%d+)%s+F","%1 B%2F")
label=label:gsub("(%d+)%s+F","%1F")

local parts={}
for chunk in label:gmatch("%S+") do
parts[#parts+1]=GoldCompat.locationBannerSplitWord(chunk)
end
label=table.concat(parts," ")
:gsub("%s+"," "):gsub("^%s+",""):gsub("%s+$","")

if label:find("GATE",1,true) then label=label:gsub("%s+1F$","") end
return label
end

function GoldCompat.locationBannerArea(game,mapId)
if not (game and game.data and mapId) then return nil,nil end

if GoldCompat.isGen2Game(game) then
local map=game.data.gen2Maps and game.data.gen2Maps[mapId]
if not map then return nil,nil end
local key=map.landmark~=nil and ("g2-landmark:"..tostring(map.landmark))
or ("g2-map:"..tostring(mapId))
local label=GoldCompat.locationBannerFormatRaw(
GoldCompat.dexMapLabel(game.data,mapId))
if label=="" or label=="UNKNOWN" or label=="N/A" then label=nil end
return key,label
end

local field=game.data.field or {}
local townMap=field.townMap
if type(townMap)=="table" and type(townMap.locations)=="table" then
townMap=townMap.locations
end
local entry=type(townMap)=="table" and townMap[mapId] or nil
if type(entry)=="table" then
local coords=entry.coords or entry
local x=tonumber(coords.x or coords.col)
local y=tonumber(coords.y or coords.row)
local raw=entry.name or entry.label
local label=GoldCompat.locationBannerFormatRaw(raw or DexUI.locationName(game,mapId))
local key
if x~=nil and y~=nil then
key=("g1-townmap:%s:%s:%s"):format(tostring(raw or label or ""),tostring(x),tostring(y))
else
key="g1-townmap:"..tostring(raw or label or mapId)
end
if label=="" or label=="UNKNOWN" or label=="N/A" then label=nil end
return key,label
end

local label=GoldCompat.locationBannerFormatRaw(DexUI.locationName(game,mapId))
if label=="" or label=="UNKNOWN" or label=="N/A" then label=nil end
return "g1-map:"..tostring(mapId),label
end

GoldCompat.LOCATION_BANNER_GEN1_SURFACES=GoldCompat.LOCATION_BANNER_GEN1_SURFACES or {

OVERWORLD=true, PLATEAU=true, FOREST=true, CAVERN=true, UNDERGROUND=true,
}

function GoldCompat.locationBannerMapVisible(game,mapId)
if not (game and game.data and mapId) then return false end
if GoldCompat.isGen2Game(game) then
local map=game.data.gen2Maps and game.data.gen2Maps[mapId]
if not map then return false end
local env=tostring(map.environment or ""):upper()

if env:find("INDOOR",1,true) or env:find("GATE",1,true) then return false end
if env~="" then return true end

local id=tostring(mapId):upper()
for _,word in ipairs({"_HOUSE","HOUSE_","_MART","MART_","CENTER","_GYM","GYM_",
"_LAB","LAB_","_ROOM","ROOM_","_GATE","GATE_","ELEVATOR","OFFICE","SHOP"}) do
if id:find(word,1,true) then return false end
end
return true
end

local def=game.data.maps and game.data.maps[mapId]
if not def then return false end
if def.outdoor==true then return true end
local tileset=tostring(def.tileset or ""):upper()
return GoldCompat.LOCATION_BANNER_GEN1_SURFACES[tileset] and true or false
end

function GoldCompat.locationBannerForeground(game)

if battleStateInStack(game) then return false end
local top=topState(game)
if not top then

return GoldCompat.isGen2Game(game) and game.world~=nil
end
if top.isOverworld then return true end
if top.isTextBox or getmetatable(top)==TextBox or getmetatable(top)==ChoiceBox then
return true
end
return false
end

function GoldCompat.drawLocationBanner(name,alpha)
return modRef.exports.uiPresentation.locationBanner({g=love.graphics,
dimensions=love.graphics.getDimensions,font=font,text=printText,
textScale=function() return UI_TEXT_SCALE*GoldCompat.userTextScale() end,
textWeight=GoldCompat.userTextWeight,measure=GoldCompat.measureFontWidth,
roundedRect=roundedRect,setUIColor=GoldCompat.setUIColor},name,alpha)
end

function GoldCompat.installNativeLocationBannerSuppression()

local ok,MapNameSign=pcall(require,"src.world.gen2.MapNameSign")
if not (ok and type(MapNameSign)=="table" and type(MapNameSign.draw)=="function") then
return false
end
MapNameSign.__colosseumUiSuppress=function()
return GoldCompat.locationBannerPresentationEnabled()
end
if not MapNameSign.__colosseumUiDrawWrapped then
local nativeDraw=MapNameSign.draw
MapNameSign.__colosseumUiNativeDraw=nativeDraw
MapNameSign.draw=function(world,...)
local suppress=MapNameSign.__colosseumUiSuppress
if type(suppress)=="function" then
local suppressOk,value=pcall(suppress,world)
if suppressOk and value==true then return end
end
return nativeDraw(world,...)
end
MapNameSign.__colosseumUiDrawWrapped=true
end
return true
end

function GoldCompat.locationBannerHud(next,game,viewport)
next(game,viewport)

local mapId=GoldCompat.locationBannerMapId(game)
if not mapId then
State.locationBannerLastMap=nil
State.locationBannerName=nil
State.locationBannerPending=nil
State.locationBannerStarted=nil
return
end

local areaKey,areaName=GoldCompat.locationBannerArea(game,mapId)
local visibleMap=GoldCompat.locationBannerMapVisible(game,mapId)

if not GoldCompat.locationBannerPresentationEnabled() then

if visibleMap and areaKey then State.locationBannerLastMap=areaKey end
State.locationBannerName=nil
State.locationBannerPending=nil
State.locationBannerStarted=nil
return
end

if not visibleMap then

State.locationBannerName=nil
State.locationBannerPending=nil
State.locationBannerStarted=nil
return
end

if areaKey and areaKey~=State.locationBannerLastMap then
State.locationBannerLastMap=areaKey
State.locationBannerName=areaName
State.locationBannerPending=State.locationBannerName~=nil
State.locationBannerStarted=nil
end
if not State.locationBannerName or not GoldCompat.locationBannerForeground(game) then
return
end

local now=(love.timer and love.timer.getTime and love.timer.getTime()) or os.clock()
if State.locationBannerPending then
State.locationBannerPending=nil
State.locationBannerStarted=now
end
local elapsed=now-(State.locationBannerStarted or now)
local duration=2.65
if elapsed>=duration then
State.locationBannerName=nil
State.locationBannerStarted=nil
return
end

local alpha=1
if elapsed<0.18 then
alpha=elapsed/0.18
elseif elapsed>2.05 then
alpha=(duration-elapsed)/(duration-2.05)
end
GoldCompat.drawLocationBanner(State.locationBannerName,alpha)
end

function GoldCompat.drawGoldPokedex(self)
local view,game=GoldCompat.recordsView,self.game
self.__colosseumDexGen2=true
local function lines(label)
local list=label and self:romLines(label) or {}
return GoldCompat.cleanWrappedText(table.concat(list," "))
end
if self.newEntry then
local entry=DexUI.entries(self)[tonumber(self.index) or 1]
local def=entry and entry.def
if not def then return false end
return view.entry(game,{def=def,title="NEW POKéDEX ENTRY",plain=true,caught=true,
text=DexUI.memoText(game,def,true,self.page or 1)})
elseif self.view=="option" then
local rows={}
local list=self:optionRows()
for i,row in ipairs(list) do rows[i]=GoldCompat.cleanPcText(self:romLines(row.label)[row.line] or row.mode or "") end
local current=list[self.optionIndex or 1]
return view.order(game,{rows=rows,index=self.optionIndex or 1,text=current and lines(current.description)})
elseif self.view=="search" then
local names={}
for slot=1,2 do names[slot]=GoldCompat.cleanPcText(self:searchTypeName(slot)):gsub("%s+$","") end
return view.search(game,{index=self.searchIndex or 1,
rows={{"TYPE 1",names[1]},{"TYPE 2",names[2]},{"BEGIN SEARCH"},{"CANCEL"}},
text=self.searchMessage and lines(self.searchMessage) or "Find the POKéMON you have seen by type."})
elseif self.view=="unown" then
local Unown=require("src.core.gen2.Unown")
local list,letters=self:unownDex(),{}
for i,value in ipairs(list) do letters[i]=GoldCompat.cleanPcText(Unown.name(value) or "?") end
local index=math.min((self.unownIndex or 0)+1,math.max(1,#list))
local letter=list[index]
return view.unown(game,{letters=letters,index=index,word=letter and Unown.word(letter),
picture=letter and function() self:drawUnownPic(letter,0,0) end})
end
return DexUI.draw(game,self)
end

function GoldCompat.cleanWrappedText(text)
local clean=tostring(text or "")
:gsub("<NEXT>"," ")
:gsub("\\v"," ")
:gsub("\\f"," ")
:gsub("%s+"," ")
:gsub("^%s+","")
:gsub("%s+$","")

local previous
repeat
previous=clean
clean=clean:gsub("(%a)%-%s+(%a)","%1%2")
until clean==previous

return clean
end

function GoldCompat.summaryDexEntry(summary)
local mon=summary and summary.mon
local dex=summary and summary.game and summary.game.data
and summary.game.data.gen2Pokedex
return mon and dex and dex.entries and dex.entries[mon.species] or nil
end

function GoldCompat.summaryTypeNames(summary)
if summary and type(summary.typeNames)=="function" then
local ok,a,b=pcall(summary.typeNames,summary)
if ok then return a,b end
end
local mon=summary and summary.mon
local def=summary and summary.pokemon and mon
and summary.pokemon[mon.species]
local types=(mon and mon.types) or (def and def.types) or {}
local function clean(value)
if value==nil then return nil end
return GoldCompat.normalizeTypeLabel(value,nil)
end
return clean(types[1] or "N/A"),clean(types[2])
end

function GoldCompat.summaryMoveDef(summary,entry)
if not entry then return nil end
local id=type(entry)=="table" and (entry.id or entry.move) or entry
return summary and summary.moves and summary.moves[id] or nil
end

function GoldCompat.summaryMoveName(summary,entry)
local def=GoldCompat.summaryMoveDef(summary,entry)
local id=type(entry)=="table" and (entry.id or entry.move) or entry
local fallback=GoldCompat.humanizeIdentifier(id)
return tostring((def and def.name) or (fallback~="" and fallback) or "---")
end

function GoldCompat.summaryExpRatio(summary)
local mon=summary and summary.mon
local def=summary and summary.pokemon and mon
and summary.pokemon[mon.species]
if not (mon and def and mon.level and mon.experience) then return 0 end
if mon.level>=100 then return 1 end

local ok,Mon=pcall(require,"src.battle.gen2.Mon")
if not ok or not Mon then return 0 end
local growth=summary.growth and summary:growth()
if not growth then return 0 end

local floor=Mon.experienceForLevel(growth,mon.level)
local nextFloor=Mon.experienceForLevel(growth,mon.level+1)
return math.max(0,math.min(1,
(mon.experience-floor)/math.max(1,nextFloor-floor)))
end

function GoldCompat.drawGoldSummaryBase(summary,title)
local G=love.graphics
local ox,oy,sc=safeFullCanvas()

G.push("all")
G.translate(ox,oy)
G.scale(sc,sc)

G.setColor(0.94,0.93,0.87,1)
G.rectangle("fill",0,0,160,144)

G.setColor(0.08,0.08,0.08,1)
G.rectangle("fill",4,4,152,17)
G.setColor(0.99,0.985,0.955,1)
G.rectangle("fill",5,5,150,15)

G.setColor(0.12,0.12,0.11,1)
roundedRect("fill",4,33,65,95,3)
roundedRect("fill",72,33,84,95,3)
G.setColor(0.99,0.985,0.95,1)
roundedRect("fill",6,35,61,91,2)
roundedRect("fill",74,35,80,91,2)

setCurrentBorderColor(1)
roundedRect("line",7,36,59,89,2)
roundedRect("line",75,36,78,89,2)

G.setColor(0.08,0.08,0.08,1)
G.rectangle("fill",4,132,152,8)

local tabs={"INFO","MOVES","STATS"}
local page=math.max(1,math.min(3,summary.page or 1))
local tx=75
local tw=25
for i,label in ipairs(tabs) do
local x=tx+(i-1)*26
if i==page then
GoldCompat.setUIColor("selection",0.11,0.28,0.38,1)
roundedRect("fill",x,23,tw,8,1.5)
else
G.setColor(0.84,0.82,0.74,1)
roundedRect("fill",x,23,tw,8,1.5)
end
end
G.pop()

finalText(title or "POKéMON SUMMARY",
9,8,4.8,{0.06,0.06,0.06,1},ox,oy,sc)

for i,label in ipairs({"INFO","MOVES","STATS"}) do
finalText(label,75+(i-1)*26,24.7,2.45,
i==(summary.page or 1) and {0.98,0.97,0.92,1}
or {0.24,0.24,0.22,1},
ox,oy,sc,"center",25)
end

return ox,oy,sc
end

function GoldCompat.summaryEvolutionRows(summary)
local mon=summary and summary.mon
local def=summary and summary.pokemon and mon
and summary.pokemon[mon.species]
local rows={}
if not def then return rows end

for _,evo in ipairs(def.evolutions or {}) do
local into=evo.into or evo.species
local target=summary.pokemon and summary.pokemon[into]
local targetName=tostring((target and target.name) or into or "?")
local method=tostring(evo.method or ""):upper()
local how

if method=="EVOLVE_LEVEL" or method=="LEVEL" then
how="Lv. "..tostring(evo.level or "?")
elseif method=="EVOLVE_ITEM" or method=="ITEM" then
local item=summary.items and summary.items[evo.item]
how=tostring((item and item.name) or evo.item or "ITEM")
elseif method=="EVOLVE_TRADE" or method=="TRADE" then
if evo.item then
local item=summary.items and summary.items[evo.item]
how="Trade + "..tostring((item and item.name) or evo.item)
else
how="Trade"
end
elseif evo.level then
how="Lv. "..tostring(evo.level)
elseif evo.item then
local item=summary.items and summary.items[evo.item]
how=tostring((item and item.name) or evo.item)
else
how=(method~="" and method:gsub("^EVOLVE_","")) or "Special"
end

rows[#rows+1]={name=targetName,how=how}
end
return rows
end

function GoldCompat.drawGoldSummaryIdentity(summary,ox,oy,sc)
local mon=summary.mon
local def=summary.pokemon and summary.pokemon[mon.species]
if not (mon and def) then return end

local name=mon.nickname or mon.name or def.name or mon.species or "POKéMON"
finalText(name,10,39,4.2,{0.07,0.07,0.07,1},ox,oy,sc,"left",47)
finalText("Lv."..tostring(mon.level or "?"),10,46,3.0,
{0.20,0.20,0.18,1},ox,oy,sc)

local G=love.graphics
G.push("all")
G.origin()
pcall(GoldCompat.drawStatsInformationPortrait,summary.game,mon,
ox+13*sc,oy+54*sc,47*sc,39*sc)
G.pop()

local gender=GoldCompat.genderSymbol(mon)
if gender then
pcall(GoldCompat.drawGenderIcon,
ox+53*sc,oy+42*sc,10,gender)
end

finalText(("#%03d"):format(tonumber(def.dex) or 0),10,96,3.0,
{0.36,0.36,0.33,1},ox,oy,sc)

local type1,type2=GoldCompat.summaryTypeNames(summary)
local types=type1 or "N/A"
if type2 and type2~=type1 then types=types.." / "..type2 end
finalText(types,10,102,2.9,{0.12,0.12,0.11,1},
ox,oy,sc,"left",53)

local status=owStatus(mon) or "OK"
finalText("STATUS",10,110,2.25,{0.40,0.40,0.37,1},ox,oy,sc)
finalText(status,10,116,2.85,
status=="OK" and {0.16,0.42,0.20,1} or {0.44,0.14,0.36,1},
ox,oy,sc)

local evos=GoldCompat.summaryEvolutionRows(summary)
finalText("EVOLUTION",36,110,2.15,{0.40,0.40,0.37,1},ox,oy,sc,"left",26)
if #evos==0 then
finalText("NONE",36,116,2.35,{0.28,0.28,0.26,1},ox,oy,sc,"left",26)
else
local first=evos[1]
finalText(first.name,36,116,2.30,{0.08,0.08,0.08,1},
ox,oy,sc,"left",26)
finalText(first.how,36,121,2.00,{0.30,0.30,0.28,1},
ox,oy,sc,"left",26)
if #evos>1 then
finalText((" +%d"):format(#evos-1),56,121,1.65,
{0.36,0.36,0.33,1},ox,oy,sc,"right",7)
end
end
end

function GoldCompat.drawGoldSummaryFooter(ox,oy,sc)
finalText("SELECT: MOVE MANAGER",9,134,2.00,
{0.96,0.95,0.90,1},ox,oy,sc,"left",58)
finalText("←/→ PAGE  ↑/↓ POKéMON",63,134,1.62,
{0.74,0.74,0.70,1},ox,oy,sc,"center",60)
local backLabel="B: BACK"
local backSize=2.00
local backX=151-finalTextWidth(backLabel,backSize,sc)
finalText(backLabel,backX,134,backSize,
{0.96,0.95,0.90,1},ox,oy,sc)
end

function GoldCompat.drawGoldSummaryInfo(summary,ox,oy,sc)
local mon=summary.mon
local def=summary.pokemon and summary.pokemon[mon.species]
local dex=GoldCompat.summaryDexEntry(summary)
local stats=mon.stats or {}

finalText("SPECIES",79,39,2.5,{0.40,0.40,0.37,1},ox,oy,sc)
finalText(tostring((dex and dex.kind) or "N/A"):upper(),
79,44,3.0,{0.08,0.08,0.08,1},ox,oy,sc,"left",34)

local pseudo={dexEntry={
gen2Height=dex and dex.height,
gen2Weight=dex and dex.weight,
}}
finalText("HT",116,39,2.5,{0.40,0.40,0.37,1},ox,oy,sc)
finalText(DexUI.heightLabel(pseudo),126,39,2.8,
{0.08,0.08,0.08,1},ox,oy,sc,"left",24)
finalText("WT",116,46,2.5,{0.40,0.40,0.37,1},ox,oy,sc)
finalText(DexUI.weightLabel(pseudo),126,46,2.8,
{0.08,0.08,0.08,1},ox,oy,sc,"left",24)

local hpMax=math.max(1,mon.maxHp or stats.hp or 1)
finalText("HP",79,57,2.6,{0.40,0.40,0.37,1},ox,oy,sc)
local G=love.graphics
G.push("all")
G.origin()
local hx=ox+91*sc
local hy=oy+58*sc
local hw=52*sc
local hh=3.0*sc
local ratio=math.max(0,math.min(1,(mon.hp or 0)/hpMax))
G.setColor(0.10,0.10,0.09,1)
roundedRect("fill",hx,hy,hw,hh,hh*0.45)
local r,gg,b,a=hpColor(ratio)
G.setColor(r,gg,b,a)
roundedRect("fill",hx+0.7*sc,hy+0.7*sc,
math.max(0,(hw-1.4*sc)*ratio),math.max(1,hh-1.4*sc),hh*0.35)
G.pop()
finalText(("%d/%d"):format(mon.hp or 0,hpMax),
116,64,2.65,{0.08,0.08,0.08,1},ox,oy,sc,"right",28)

finalText("EXP POINTS",79,74,2.45,{0.40,0.40,0.37,1},ox,oy,sc)
finalText(tostring(mon.experience or 0),119,74,2.8,
{0.08,0.08,0.08,1},ox,oy,sc,"right",28)
local nextExp=summary.expToNext and summary:expToNext() or 0
finalText("NEXT LEVEL",79,81,2.45,{0.40,0.40,0.37,1},ox,oy,sc)
finalText(tostring(nextExp),119,81,2.8,
{0.08,0.08,0.08,1},ox,oy,sc,"right",28)

G.push("all")
G.origin()
local ex=ox+80*sc
local ey=oy+90*sc
local ew=67*sc
local eh=3.0*sc
G.setColor(0.10,0.16,0.18,1)
roundedRect("fill",ex,ey,ew,eh,eh*0.45)
G.setColor(0.12,0.50,0.86,1)
roundedRect("fill",ex+0.7*sc,ey+0.7*sc,
math.max(0,(ew-1.4*sc)*GoldCompat.summaryExpRatio(summary)),
math.max(1,eh-1.4*sc),eh*0.35)
G.pop()

local held=summary.itemName and summary:itemName() or nil
finalText("HELD ITEM",79,100,2.45,{0.40,0.40,0.37,1},ox,oy,sc)
finalText(held or "NONE",79,106,3.0,{0.08,0.08,0.08,1},
ox,oy,sc,"left",31)

finalText("POKéMON FAINTED",116,100,1.80,{0.40,0.40,0.37,1},
ox,oy,sc,"left",33)
finalText(tostring(tonumber(mon.gen3uiFainted) or 0),126,106,3.0,
{0.08,0.08,0.08,1},ox,oy,sc,"right",20)

GoldCompat.drawGoldSummaryFooter(ox,oy,sc)
end

function GoldCompat.summaryCompatibleMachines(summary)
local mon=summary and summary.mon
local def=summary and summary.pokemon and mon
and summary.pokemon[mon.species]
local compatible={}
if not def then return compatible end

for _,moveId in ipairs(def.tmhm or {}) do
local md=summary.moves and summary.moves[moveId]
compatible[#compatible+1]={
id=moveId,
name=tostring((md and md.name)
or GoldCompat.humanizeIdentifier(moveId) or "---"),
typeName=GoldCompat.moveTypeName(md),
power=md and tonumber(md.power) or nil,
accuracy=md and tonumber(md.accuracy) or nil,
}
end
table.sort(compatible,function(a,b)
return a.name<b.name
end)
return compatible
end

function GoldCompat.summaryLevelUpLearnset(summary)
local mon=summary and summary.mon
local def=summary and summary.pokemon and mon
and summary.pokemon[mon.species]
local learned={}
if not def then return learned end

for _,entry in ipairs(def.levelMoves or {}) do
local level=tonumber(entry and entry.level)
local moveId=entry and entry.move
if level and moveId then
local md=summary.moves and summary.moves[moveId]
learned[#learned+1]={
level=level,
id=moveId,
name=tostring((md and md.name)
or GoldCompat.humanizeIdentifier(moveId) or "---")
}
end
end

table.sort(learned,function(a,b)
if a.level==b.level then return a.name<b.name end
return a.level<b.level
end)
return learned
end

function GoldCompat.drawGoldSummaryMoves(summary,ox,oy,sc)

finalText("TM / HM COMPATIBILITY",79,38,2.65,{0.40,0.40,0.37,1},ox,oy,sc)

local machines=GoldCompat.summaryCompatibleMachines(summary)
if #machines==0 then
finalText("NONE",80,46,2.4,{0.34,0.34,0.31,1},ox,oy,sc)
else
local rows=7
local shown=math.min(#machines,rows*2)
for i=1,shown do
local item=machines[i]
local col=(i-1)>=rows and 1 or 0
local row=(i-1)%rows
local x=80+col*34
local y=46+row*5.2
finalText(item.name,x,y,2.15,{0.08,0.08,0.08,1},
ox,oy,sc,"left",31)
end
if #machines>shown then
finalText((" +%d MORE"):format(#machines-shown),115,82,1.95,
{0.36,0.36,0.33,1},ox,oy,sc,"left",31)
end
end

finalText("LEVEL-UP LEARNSET",79,87,2.65,{0.40,0.40,0.37,1},ox,oy,sc)
local learnset=GoldCompat.summaryLevelUpLearnset(summary)
if #learnset==0 then
finalText("NO LEVEL-UP DATA",80,95,2.25,{0.34,0.34,0.31,1},ox,oy,sc)
else

local rows=5
local shown=math.min(#learnset,rows*2)
for i=1,shown do
local item=learnset[i]
local col=(i-1)>=rows and 1 or 0
local row=(i-1)%rows
local x=80+col*34
local y=95+row*5.5
finalText(("Lv.%d  %s"):format(item.level,item.name),
x,y,2.1,{0.08,0.08,0.08,1},ox,oy,sc,"left",32)
end
if #learnset>shown then
finalText((" +%d MORE"):format(#learnset-shown),115,123,1.9,
{0.36,0.36,0.33,1},ox,oy,sc,"left",31)
end
end

finalText("TM/HM: BAG TO TEACH",79,128,1.95,
{0.30,0.30,0.28,1},ox,oy,sc)
GoldCompat.drawGoldSummaryFooter(ox,oy,sc)
end

function GoldCompat.drawGoldSummaryStats(summary,ox,oy,sc)
local mon=summary.mon
local stats=mon.stats or {}

finalText("TRAINER",79,39,2.5,{0.40,0.40,0.37,1},ox,oy,sc)
finalText("OT",79,46,2.4,{0.34,0.34,0.31,1},ox,oy,sc)
finalText(summary.otName and summary:otName() or "—",
94,46,2.8,{0.08,0.08,0.08,1},ox,oy,sc,"left",52)
finalText("ID",79,52,2.4,{0.34,0.34,0.31,1},ox,oy,sc)
finalText(("%05d"):format(summary.otId and summary:otId() or 0),
94,52,2.8,{0.08,0.08,0.08,1},ox,oy,sc)

finalText("BATTLE STATS",79,62,2.6,{0.40,0.40,0.37,1},ox,oy,sc)

local rows={
{"HP",stats.hp or mon.maxHp or 0},
{"ATTACK",stats.attack or 0},
{"DEFENSE",stats.defense or 0},
{"SP. ATK",stats.specialAttack or stats.special or 0},
{"SP. DEF",stats.specialDefense or stats.special or 0},
{"SPEED",stats.speed or 0},
}

for i,row in ipairs(rows) do
local y=69+(i-1)*8.1
finalText(row[1],81,y,2.6,{0.30,0.30,0.28,1},ox,oy,sc)
finalText(tostring(row[2]),126,y,3.0,{0.08,0.08,0.08,1},
ox,oy,sc,"right",20)
end

GoldCompat.drawGoldSummaryFooter(ox,oy,sc)
end

function GoldCompat.moveManagerMoveId(entry)
if type(entry)=="table" then
return entry.id or entry.move or entry.moveId
end
return entry
end

function GoldCompat.moveManagerMoveDef(summary,entry)
local id=GoldCompat.moveManagerMoveId(entry)
if not id then return nil end
local game=summary and summary.game
local moves=(summary and summary.moves)
or (game and game.data and game.data.moves)
return moves and moves[id] or nil
end

function GoldCompat.moveManagerMoveName(summary,entry)
local id=GoldCompat.moveManagerMoveId(entry)
local def=GoldCompat.moveManagerMoveDef(summary,entry)
local fallback=GoldCompat.humanizeIdentifier(id)
return tostring((def and def.name) or (fallback~="" and fallback) or "---")
end

function GoldCompat.moveManagerRememberId(mon,id)
if not (type(mon)=="table" and id) then return end
mon.__colosseumMoveHistory=mon.__colosseumMoveHistory or {}
for _,known in ipairs(mon.__colosseumMoveHistory) do
if known==id then return end
end
mon.__colosseumMoveHistory[#mon.__colosseumMoveHistory+1]=id
end

function GoldCompat.moveManagerRemembered(summary)
local mon=summary and summary.mon
if not mon then return {} end
local game=summary.game
local mtBattlePrep=game and game.__cbeMtBattlePrep==true
local defs=(summary.pokemon)
or (game and game.data and game.data.pokemon) or {}
local level=math.max(1,tonumber(mon.level) or 1)
local current={}
for _,mv in ipairs(mon.moves or {}) do
local id=GoldCompat.moveManagerMoveId(mv)
if id then current[id]=true end
end

local rows,byId={},{}
local function add(id,learnLevel,source,recorded)
if not id or current[id] or byId[id] then return end
local row={id=id,level=tonumber(learnLevel),source=source,recorded=recorded==true}
row.name=GoldCompat.moveManagerMoveName(summary,id)
rows[#rows+1]=row
byId[id]=row
end

local visited={}
local function collect(species)
if not species or visited[species] then return end
visited[species]=true
for candidateId,candidate in pairs(defs) do
if type(candidate)=="table" then
for _,evo in ipairs(candidate.evolutions or {}) do
local into=evo and (evo.into or evo.species or evo.target)
if into==species then collect(candidateId) end
end
end
end
local def=defs[species]
if type(def)~="table" then return end
for _,id in ipairs(def.level1Moves or {}) do add(id,1,species,false) end
for _,entry in ipairs(def.learnset or {}) do
local at=tonumber(entry and entry.level) or 1
if (mtBattlePrep and at<=100) or at<=level then add(entry and entry.move,at,species,false) end
end
for _,entry in ipairs(def.levelMoves or {}) do
local at=tonumber(entry and entry.level) or 1
if (mtBattlePrep and at<=100) or at<=level then add(entry and entry.move,at,species,false) end
end
end
collect(mon.species)

if mtBattlePrep then

local currentDef=defs[mon.species]
for _,id in ipairs((currentDef and currentDef.tmhm) or {}) do
add(id,nil,"TM/HM",false)
end
end

for _,id in ipairs(mon.__colosseumMoveHistory or {}) do
add(id,nil,"HISTORY",true)
end

table.sort(rows,function(a,b)
if a.recorded~=b.recorded then return a.recorded end
if (a.source=="TM/HM")~=(b.source=="TM/HM") then return a.source~="TM/HM" end
local al,bl=a.level or 999,b.level or 999
if al~=bl then return al<bl end
return a.name<b.name
end)
return rows
end

local function moveManagerSourceBadge(entry)
if entry and entry.recorded then return "PAST" end
if entry and entry.source=="TM/HM" then return "TM/HM" end
return "Lv."..tostring(entry and entry.level or "--")
end

local function moveManagerMaxPp(summary,mv)
if not mv then return 0 end
local def=GoldCompat.moveManagerMoveDef(summary,mv)
local stored=type(mv)=="table" and (mv.maxPp or mv.maxPP or mv.pp) or nil
local base=tonumber(def and def.pp) or tonumber(stored) or 0
if type(mv)=="table" and mv.maxPp then return mv.maxPp end
if type(mv)=="table" and mv.maxPP then return mv.maxPP end
local ups=type(mv)=="table" and tonumber(mv.ppUps) or 0
return base+(ups or 0)*math.floor(base/5)
end

local function moveManagerNewMove(summary,id)
local def=GoldCompat.moveManagerMoveDef(summary,id)
local pp=math.max(0,tonumber(def and def.pp) or 0)
local entry={id=id,pp=pp,ppUps=0}
if GoldCompat.generation=="gen2" or (summary and summary.pokemon) then
entry.maxPp=pp
end
return entry
end

-- "TM06 TOXIC" lines for the profile page, built once per species.
function GoldCompat.machineList(game,summary)
local species=summary.mon and summary.mon.species
if summary.__colosseumMachinesFor~=species then
local out={}
for i,row in ipairs(modRef.exports.dexSources.moves(game,GoldCompat.isGen2Game(game) and 2 or 1,species,"machine")) do out[i]=row.tag.." "..row.name end
summary.__colosseumMachinesFor,summary.__colosseumMachines=species,out
end
return summary.__colosseumMachines
end
function GoldCompat.moveManagerHost(summary)
local mon=summary.mon
local game=summary.game
local defs=summary.pokemon or (game and game.data and game.data.pokemon) or {}
local def=defs[mon.species] or {}
local function row(entry,badge)
local md=GoldCompat.moveManagerMoveDef(summary,entry) or {}
local maxPp=moveManagerMaxPp(summary,entry)
return {id=GoldCompat.moveManagerMoveId(entry),name=GoldCompat.cleanPcText(GoldCompat.moveManagerMoveName(summary,entry)),
type=GoldCompat.moveTypeName(md),pp=not badge and tonumber(entry.pp) or nil,maxPp=maxPp,
power=md.power,accuracy=md.accuracy,text=GoldCompat.cleanWrappedText(md.description),badge=badge}
end
local host={mon=mon,owner="moves",name=GoldCompat.monDisplayName(game,mon),level=mon.level,types={}}
for _,value in ipairs(def.types or {}) do
local label=GoldCompat.normalizeTypeLabel(value)
if label and label~=host.types[1] then host.types[#host.types+1]=label end
end
function host.moves()
local rows={}
for i,entry in ipairs(mon.moves or {}) do
if type(entry)~="table" then entry={id=entry};mon.moves[i]=entry end
rows[i]=row(entry)
end
return rows
end
function host.pool()
local rows={}
for i,entry in ipairs(GoldCompat.moveManagerRemembered(summary)) do rows[i]=row(entry,moveManagerSourceBadge(entry)) end
return rows
end
function host.learn(slot,choice)
local old=mon.moves[slot]
if old then GoldCompat.moveManagerRememberId(mon,GoldCompat.moveManagerMoveId(old)) end
GoldCompat.moveManagerRememberId(mon,choice.id)
mon.moves[slot]=moveManagerNewMove(summary,choice.id)
pcall(function()
require("src.mods.Runtime").emit("pokemon.move_learned",{mon=mon,pokemon=mon,moveId=choice.id,
move=choice.id,source="colosseum_move_manager"})
end)
return true
end
function host.forget(slot)
if #mon.moves<=1 then return false,"A POKéMON has to know at least one move." end
GoldCompat.moveManagerRememberId(mon,GoldCompat.moveManagerMoveId(mon.moves[slot]))
table.remove(mon.moves,slot)
return true
end
function host.swap(a,b) mon.moves[a],mon.moves[b]=mon.moves[b],mon.moves[a] end
return host
end
function GoldCompat.openMoveManager(summary,direct)
local mon=summary and summary.mon
if not mon or mon.isEgg or mon.egg then return false end
mon.moves=mon.moves or {}
for _,mv in ipairs(mon.moves) do
GoldCompat.moveManagerRememberId(mon,GoldCompat.moveManagerMoveId(mv))
end
local state=modRef.exports.moveManager.new(GoldCompat.moveManagerHost(summary))
state.slot=math.max(1,math.min(math.max(1,#mon.moves),tonumber(summary.moveIndex) or 1))
state.direct=direct
summary.__colosseumMoveManager=state
return true
end
-- Opened from the party menu there is no summary to fall back to.
function GoldCompat.updateMoveManager(summary,input)
local state=summary and summary.__colosseumMoveManager
if not (state and input) then return end
local done=modRef.exports.moveManager.update(state,input)
summary.moveIndex=state.slot
if not done then return end
summary.__colosseumMoveManager=nil
if state.direct then
if type(summary.close)=="function" and summary.onClose then summary:close()
elseif summary.game.stack:top()==summary then summary.game.stack:pop() end
end
end
function GoldCompat.drawGoldMoveManager(summary)
local state=summary and summary.__colosseumMoveManager
if not (state and GoldCompat.moveManagerPresentationEnabled()) then return false end
local manager=modRef.exports.moveManager
return GoldCompat.serviceView.paint(summary.game,manager.title,manager.page,manager.view(state))
end
-- "REMEMBER MOVES" on the party's own action list, as in the Gen 3 games.
function GoldCompat.addRememberMoves(game,items,mon,ctx)
if (ctx and ctx.battle) or type(items)~="table" or not GoldCompat.moveManagerPresentationEnabled()
or not mon or mon.isEgg or mon.egg then return items end
local at
for i,entry in ipairs(items) do
if entry.__colosseumRemember then return items end
local label=tostring(entry.label or ""):upper()
if entry.id=="STATS" or entry.action=="stats" or label=="STATS" then at=i+1 end
end
table.insert(items,at or #items+1,{label="REMEMBER MOVES",__colosseumRemember=true,onSelect=function(target,owner)
owner=owner or game
local summary
if GoldCompat.isGen2Game(owner) then
summary=require("src.ui.gen2.SummaryMenu").new(owner,{party=owner.save.party,mon=target,
index=GoldCompat.partyIndexOf(owner.save.party,target),onClose=function() owner.stack:pop() end})
else summary=require("src.ui.SummaryMenu").new(owner,target) end
summary.page=2
owner.stack:push(summary)
if not GoldCompat.openMoveManager(summary,true) then owner.stack:pop() end
end})
return items
end
function GoldCompat.partyIndexOf(party,mon)
for i,member in ipairs(party or {}) do if member==mon then return i end end
return 1
end
function GoldCompat.summaryAbilityName(game,mon,def)
return GoldCompat.abilityLabel(game,mon,def)
end

function GoldCompat.sharedSummary()
if not GoldCompat.__sharedSummary then
GoldCompat.__sharedSummary=modRef.exports.summaryPresentation.bind({
graphics=love.graphics,timer=love.timer,compat=GoldCompat,finalCanvas=safeFullCanvas,
roundedRect=roundedRect,finalText=finalText,status=owStatus,hpColor=hpColor,
growth=Growth,dexUI=DexUI,expRatio=partyExpRatio,
})
end
return GoldCompat.__sharedSummary
end
function GoldCompat.drawColosseumSummaryTabs(page,ox,oy,sc)
return GoldCompat.sharedSummary().tabs(page,ox,oy,sc)
end
function GoldCompat.drawColosseumStatusPage(game,summary,mon,def,gen2)
return GoldCompat.sharedSummary().status(game,summary,mon,def,gen2)
end
function GoldCompat.drawColosseumEggSummary(summary)
return GoldCompat.sharedSummary().egg(summary)
end
function GoldCompat.drawColosseumSummary(game,summary)
return GoldCompat.sharedSummary().summary(game,summary)
end

function GoldCompat.drawGoldSummary(summary,winW,winH)
if not (summary and summary.mon) then return end

if summary.mon.isEgg then
return GoldCompat.drawColosseumEggSummary(summary)
end

if featureEnabled("colosseumPokemonMenu") then
return GoldCompat.drawColosseumSummary(summary.game,summary)
end

if summary.__colosseumMoveManager
and GoldCompat.moveManagerPresentationEnabled() then
return GoldCompat.drawGoldMoveManager(summary)
end

if summary.moveDetail or summary.moveScreen then
return GoldCompat.drawGoldMoveManager(summary)
end

local title=(summary.page==1 and "POKéMON INFO")
or (summary.page==2 and "POKéMON MOVES")
or "POKéMON STATS"

local ox,oy,sc=GoldCompat.drawGoldSummaryBase(summary,title)
GoldCompat.drawGoldSummaryIdentity(summary,ox,oy,sc)

if summary.page==2 then
GoldCompat.drawGoldSummaryMoves(summary,ox,oy,sc)
elseif summary.page==3 then
GoldCompat.drawGoldSummaryStats(summary,ox,oy,sc)
else
GoldCompat.drawGoldSummaryInfo(summary,ox,oy,sc)
end
end

function GoldCompat.panelText(text,x,y,size,color,align,width)
local ox,oy,sc=finalCanvas()
return finalText(tostring(text or ""),x,y,size,color,ox,oy,sc,align,width)
end

function GoldCompat.drawGoldPack(pack,winW,winH)
return GoldCompat.sharedMenus().bag(pack,winW,winH)
end

function GoldCompat.sharedMenus()
if not GoldCompat.__sharedMenus then
GoldCompat.__sharedMenus=modRef.exports.menuPresentation.bind({
graphics=love.graphics,presentation=modRef.exports.uiPresentation,style=modRef.exports.uiStyle,compat=GoldCompat,state=State,partyMenu=PartyMenu,dexUI=DexUI,
roundedRect=roundedRect,finalCanvas=finalCanvas,font=font,
finalText=finalText,finalTextFitted=finalTextFitted,finalTextWidth=finalTextWidth,
partyCanvas=partyLogicalCanvas,partyText=partyText,partyTextWidth=partyTextWidth,
itemTargetIsStone=itemTargetIsStone,status=owStatus,hpBar=partyHPBarFinal,
moveName=partyMoveName,movePP=partyMovePP,stat=partyStat,textScale=UI_TEXT_SCALE,
setPartyTransform=function(x,y,scale) partyRenderOX,partyRenderOY,partyRenderScale=x,y,scale end,
})
end
return GoldCompat.__sharedMenus
end

function GoldCompat.flowRows(flow)
if not flow then return {} end

for _,key in ipairs({"rows","entries","items","categories","prizes",
"team","party"}) do
local rows=flow[key]
if type(rows)=="table" and #rows>0 then return rows end
end
if type(flow.list)=="table" then
if type(flow.list.items)=="table" and #flow.list.items>0 then
return flow.list.items
end
if #flow.list>0 then return flow.list end
end
if type(flow.moves)=="table" and #flow.moves>0 then return flow.moves end
return {}
end

function GoldCompat.flowSelectedIndex(flow)
return math.max(1,tonumber(flow and (flow.index or flow.listIndex or
flow.cursor or flow.row or flow.cursorY or flow.optionIndex or
flow.modeIndex)) or 1)
end

function GoldCompat.flowStateBelow(game,flow,kind)
local states=game and game.stack and game.stack.states or {}
for i=#states,1,-1 do
local state=states[i]
if state~=flow and (not kind or state.__gen3uiGoldOverlayKind==kind
or state.__colosseumFlowKind==kind) then return state end
end
return nil
end

function GoldCompat.drawMoveDeleterFlow(flow)
local game=flow.game
local party=(game and game.save and game.save.party) or {}
local selected=1
for i,mon in ipairs(party) do
if mon==flow.mon then selected=i break end
end
local pending=State.pendingGen2FieldLearn
local adapter={
game=game,mon=flow.mon,
newMoveId=(pending and pending.mon==flow.mon and pending.moveId) or "MOVE",
forgetOnly=not (pending and pending.mon==flow.mon) or nil,
index=math.max(1,tonumber(flow.row) or 1),selecting=true,
__gen2FieldMoveLearn=true,
}
local partyState={
game=game,party=party,index=selected,selected=selected,blink=0,
keepOpen=true,__gen3uiFieldMoveParty=true,
}
function partyState:bottomMessage() return pending and "Choose a move to replace." or "Choose a move to forget." end
State.activeMoveLearn=adapter
return GoldCompat.drawColosseumParty(game,partyState)
end

function GoldCompat.clockDisplay12(hour,minute)
local h=math.floor(tonumber(hour) or 0)%24
local m=math.floor(tonumber(minute) or 0)%60
local suffix=h>=12 and "PM" or "AM"
local shown=h%12
if shown==0 then shown=12 end
return ("%d:%02d %s"):format(shown,m,suffix)
end

function GoldCompat.cleanClockQuestion(flow,question)
local phase=tostring(flow and flow.phase or "")
local hour=flow and flow.hour or 0
local minute=flow and flow.minute or 0
local human=GoldCompat.clockDisplay12(hour,minute)
if phase=="confirm-hour" then
return "Is "..GoldCompat.clockDisplay12(hour,0).." correct?"
elseif phase=="confirm-minute" then
return "Is "..human.." correct?"
elseif phase=="response" then
local suffix=""
local raw=tostring(question or "")
if raw:find("dark",1,true) or raw:find("DARK",1,true) then
suffix="  It's so dark!"
elseif raw:find("overslept",1,true) or raw:find("OVERSLEPT",1,true) then
suffix="  I overslept!"
elseif raw:find("Yikes",1,true) or raw:find("YIKES",1,true) then
suffix="  Yikes!"
end
return human..suffix
end
return question
end

function GoldCompat.flowPresentationEnabled(kind)
if kind=="evolution" or kind=="egg-hatch" then
return GoldCompat.evolutionPresentationEnabled()
end
if kind=="held-item" then
return GoldCompat.heldItemPresentationEnabled()
end
if kind=="naming" or kind=="name-pick" then
return GoldCompat.namingPresentationEnabled()
end
if kind=="clock" then
return GoldCompat.clockPresentationEnabled()
end
if kind=="bindings" then return featureEnabled("revampedOptionsUI") end
if kind=="pokegear" then return goldScreenEnabled("revampedPokegearUI") end
if kind=="town-map" or kind=="pic-box" or kind=="quarantine" then
return featureEnabled("revampedOverworldMenus")
end

if not GoldCompat.serviceFlowPresentationEnabled() then return false end
if kind=="mail-compose" or kind=="mail" or kind=="mail-read"
or kind=="mailbox" then
return featureEnabled("revampedMailUI")
end
if kind=="bank" then return featureEnabled("revampedBankUI") end
if kind=="daycare" then return featureEnabled("revampedDayCareUI") end
if kind=="elevator" then return featureEnabled("revampedElevatorUI") end
if kind=="decoration" then return featureEnabled("revampedDecorationUI") end
if kind=="password" then return featureEnabled("revampedPrizeUI") end
if kind=="contest" then return featureEnabled("revampedContestUI") end
if kind=="move-deleter" then return featureEnabled("revampedMoveDeleterUI") end
if kind=="script-menu" then return featureEnabled("revampedScriptMenuUI") end
if kind=="trade" or kind=="trade-animation" then
return featureEnabled("revampedTradeUI")
end
if kind=="photo" then return featureEnabled("revampedPhotoStudioUI") end
if kind=="unown" then return featureEnabled("revampedUnownPrinterUI") end
if kind=="hall-of-fame" then return featureEnabled("revampedHallOfFameUI") end
if kind=="diploma" then return featureEnabled("revampedDiplomaUI") end
if kind=="map-radio" then return featureEnabled("revampedMapRadioUI") end
return true
end

function GoldCompat.remapHorizontalConfirmInput(owner)
local confirm=owner and type(owner.confirm)=='table' and owner.confirm
local input=owner and owner.game and owner.game.input
if not (confirm and input) then return false end
local pages=confirm.pages or {}
if confirm.page and #pages>0 and confirm.page<#pages then return false end

local left=input:wasPressed("left")
local right=input:wasPressed("right")
local up=input:wasPressed("up")
local down=input:wasPressed("down")
if not (left or right or up or down) then return false end

local previous=math.max(1,math.min(2,tonumber(confirm.choice) or 1))
local nextChoice=previous
if left or up then
nextChoice=1
elseif right or down then
nextChoice=2
end
confirm.choice=nextChoice
if nextChoice~=previous then
pcall(function()
require("src.core.Sound").play(owner.game.data,"Press_AB")
end)
end
return true
end

function GoldCompat.remapVerticalListInput(owner,items,indexKey)
local input=owner and owner.game and owner.game.input
local count=type(items)=="number" and items or #(items or {})
if not input or count<1 then return false end
local up=input:wasPressed("up")
local down=input:wasPressed("down")
local left=input:wasPressed("left")
local right=input:wasPressed("right")
if not (up or down or left or right) then return false end

indexKey=indexKey or "index"
local previous=math.max(1,math.min(count,tonumber(owner[indexKey]) or 1))
local nextIndex=previous
if up or left then
nextIndex=(previous>1) and (previous-1) or count
elseif down or right then
nextIndex=(previous<count) and (previous+1) or 1
end
owner[indexKey]=nextIndex
if nextIndex~=previous then
pcall(function()
require("src.core.Sound").play(owner.game.data,"Press_AB")
end)
end
return true
end

local SAFE_INTRO_GRID_UPPER={
{"A","B","C","D","E","F","G","H","I"},
{"J","K","L","M","N","O","P","Q","R"},
{"S","T","U","V","W","X","Y","Z"," "},
{"×","(",")",":",";","[","]","<PK>","<MN>"},
{"-","?","!","♂","♀","/",".",",","ED"},
{"lower case"},
}
local SAFE_INTRO_GRID_LOWER={
{"a","b","c","d","e","f","g","h","i"},
{"j","k","l","m","n","o","p","q","r"},
{"s","t","u","v","w","x","y","z"," "},
{"×","(",")",":",";","[","]","<PK>","<MN>"},
{"-","?","!","♂","♀","/",".",",","ED"},
{"UPPER CASE"},
}

local SafeIntroNaming={}
SafeIntroNaming.__index=SafeIntroNaming
SafeIntroNaming.isOpaque=false

function SafeIntroNaming.new(game,opts)
opts=opts or {}
local self=setmetatable({},SafeIntroNaming)
self.game=game
self.title=opts.title or Strings("YOUR NAME?")
self.presets=type(opts.presets)=="table" and opts.presets or nil
self.maxLen=math.max(1,tonumber(opts.maxLen) or 7)
self.default=opts.default
self.onDone=opts.onDone
self.glyphs={}
self.row,self.col=1,1
self.lower=false

self.phase=(self.presets and #self.presets>0) and "choose" or "input"
self.choiceIndex=1
self.__colosseumFlowKind="naming"
self.__gen3uiBattleOverlay=true
self.__colosseumIntroSafe=true
self.screenId="NamingScreen"
return self
end

function SafeIntroNaming:grid()
return self.lower and SAFE_INTRO_GRID_LOWER or SAFE_INTRO_GRID_UPPER
end

function SafeIntroNaming:confirm()
local name=table.concat(self.glyphs or {})
if name=="" then
name=(type(self.presets)=="table" and self.presets[1]) or self.default or ""
end
pcall(function()
local data=self.game and self.game.data
if data then require("src.core.Sound").play(data,"Press_AB") end
end)
if self.game and self.game.stack then self.game.stack:pop() end

if self.onDone then self.onDone(name,true) end
end

function SafeIntroNaming:jumpToEnd()
self.row,self.col=5,9
end

function SafeIntroNaming:update(_dt)
local input=self.game and self.game.input
if not input then return end

if self.phase=="choose" then
local count=1+((self.presets and #self.presets) or 0)
if input:wasPressed("up") or input:wasPressed("left") then
self.choiceIndex=self.choiceIndex>1 and self.choiceIndex-1 or count
return
elseif input:wasPressed("down") or input:wasPressed("right") then
self.choiceIndex=self.choiceIndex<count and self.choiceIndex+1 or 1
return
elseif input:wasPressed("a") or input:wasPressed("start") then
if self.choiceIndex==1 then

self.phase="input"
self.row,self.col=1,1
self.lower=false
self.glyphs={}
return
end
local value=tostring(self.presets[self.choiceIndex-1] or "")
if value=="" then return end
if self.game and self.game.stack then self.game.stack:pop() end
if self.onDone then self.onDone(value,false) end
return
end

return
end

local grid=self:grid()
local caseRow=#grid

if input:wasPressed("start") then
self:confirm(); return
elseif input:wasPressed("select") then
self.lower=not self.lower; return
elseif input:wasPressed("up") then
self.row=self.row>1 and self.row-1 or caseRow
self.col=math.min(self.col,#grid[self.row]); return
elseif input:wasPressed("down") then
self.row=self.row<#grid and self.row+1 or 1
self.col=math.min(self.col,#grid[self.row]); return
elseif input:wasPressed("left") then
if self.row~=caseRow then
self.col=self.col>1 and self.col-1 or #grid[self.row]
end
return
elseif input:wasPressed("right") then
if self.row~=caseRow then
self.col=self.col<#grid[self.row] and self.col+1 or 1
end
return
end

local a=input:wasPressed("a")
local b=input:wasPressed("b")
if a and b then b=false end
if b then
table.remove(self.glyphs)
return
end
if not a then return end
if self.row==5 and self.col==9 then
self:confirm(); return
end
if self.row==caseRow then
self.lower=not self.lower; return
end
if #self.glyphs>=self.maxLen then return end

local cell=grid[self.row] and grid[self.row][self.col]
if cell==nil then return end
pcall(function()
local data=self.game and self.game.data
if data then require("src.core.Sound").play(data,"Press_AB") end
end)
self.glyphs[#self.glyphs+1]=cell
if #self.glyphs>=self.maxLen then self:jumpToEnd() end
end

function SafeIntroNaming:draw() end
function SafeIntroNaming:drawWidescreen() end
function SafeIntroNaming:drawsWidescreen() return false end
function SafeIntroNaming:wantsFillScale() return false end

function GoldCompat.installSafeGen1IntroNaming()
if GoldCompat.generation~="gen1" or GoldCompat.safeIntroNamingInstalled then return end
local ok,OakSpeech=pcall(require,"src.ui.OakSpeech")
if not (ok and type(OakSpeech)=="table" and type(OakSpeech.runStep)=="function") then
return
end
GoldCompat.safeIntroNamingInstalled=true
OakSpeech.__colosseumOriginalRunStep=OakSpeech.__colosseumOriginalRunStep or OakSpeech.runStep
local original=OakSpeech.__colosseumOriginalRunStep

OakSpeech.runStep=function(self,step)
local kind=step and (step.kind or "say")
if kind~="name" or not GoldCompat.flowPresentationEnabled("naming") then
return original(self,step)
end

local game=self.game
if not (game and game.stack) then return original(self,step) end

if type(game.save)~="table" then game.save={} end
if type(game.save.player)~="table" then game.save.player={} end

local who=step.who or "player"
local presetKey=step.presetsWho or who
local boot=game.data and game.data.field and game.data.field.boot
local bootPresets=boot and boot.namePresets and boot.namePresets[presetKey]
local presets=step.presets
if type(presets)~="table" or #presets==0 then
if type(bootPresets)=="table" and #bootPresets>0 then
presets=bootPresets
else
presets=step.presetsFallback or (who=="rival"
and {"BLUE","GARY","JOHN"} or {"RED","ASH","JACK"})
end
end

local function openNaming()
local state=SafeIntroNaming.new(game,{
title=step.title or (who=="rival" and Strings("HIS NAME?") or Strings("YOUR NAME?")),
presets=presets,
maxLen=step.maxLen or self.nameLen or 7,
onDone=function(name,custom)

if not name or name=="" then name=tostring(presets[1] or (who=="rival" and "BLUE" or "RED")) end
if type(game.save)~="table" then game.save={} end
if type(game.save.player)~="table" then game.save.player={} end
if who=="rival" then game.save.player.rival=name
else game.save.player.name=name end
if type(self.recordAnswer)=="function" then
self:recordAnswer(step,1,name,name)
end

if type(self.closeHoldBox)=="function" then
self:closeHoldBox()
elseif self.holdBox and game.stack and game.stack.top
and game.stack:top()==self.holdBox then
game.stack:pop()
self.holdBox=nil
end

if custom==true then

self.picSlide=0
self:advance()
elseif type(self.slidePic)=="function" then

self:slidePic(-1,function() self:advance() end,13)
else
self.picSlide=0
self:advance()
end
end,
})
game.stack:push(state)
end

if type(self.slidePic)=="function" then
self:slidePic(1,openNaming)
else
openNaming()
end
end
end

function GoldCompat.patchFlowClass(moduleName,kind,captureOldSpecies)
local ok,class=pcall(require,moduleName)
if not ok or type(class)~="table" or class.__colosseumFlowPatched then
return false
end
class.__colosseumFlowPatched=true
class.__colosseumOriginalOpaque=class.isOpaque
class.__colosseumOriginalNew=class.new
class.__colosseumOriginalUpdate=class.update
class.__colosseumOriginalDraw=class.draw
class.__colosseumOriginalDrawWidescreen=class.drawWidescreen
class.__colosseumOriginalDrawsWidescreen=class.drawsWidescreen
class.__colosseumOriginalWantsFillScale=class.wantsFillScale
class.__colosseumOriginalPalettes=class.sgbPalettes
if type(class.sgbPalettes)=="function" then
-- The field keeps its own colours under a page.
class.sgbPalettes=function(self,game)
if not GoldCompat.flowPresentationEnabled(kind) or self.__colosseumRenderFailed then
return class.__colosseumOriginalPalettes(self,game)
end
local states=game and game.stack and game.stack.states or {}
local under=false
for i=#states,1,-1 do
if under and states[i].sgbPalettes then return states[i]:sgbPalettes(game) end
under=under or states[i]==self
end
return nil
end
end

if kind=="naming" then class.isOpaque=false end

if type(class.__colosseumOriginalNew)=="function" then
class.new=function(...)
local args={...}
local self=class.__colosseumOriginalNew(...)
if type(self)=="table" then
self.__colosseumFlowKind=kind
self.__gen3uiBattleOverlay=GoldCompat.flowPresentationEnabled(kind) and true or nil
if captureOldSpecies then
local mon
if type(args[2])=="table" and args[2].species then
mon=args[2]
elseif type(args[2])=="table" and type(args[2].mon)=="table" then
mon=args[2].mon
end
self.__colosseumOldSpecies=self.__colosseumOldSpecies
or self.oldSpecies or (mon and mon.species)
end
self.isOpaque=not GoldCompat.flowPresentationEnabled(kind)
and class.__colosseumOriginalOpaque or false
end
return self
end
end

if type(class.__colosseumOriginalUpdate)=="function" then
class.update=function(self,dt,...)
if kind=="clock" and GoldCompat.flowPresentationEnabled(kind) then
local input=self.game and self.game.input
if input then
local confirming=false
if type(self.confirming)=="function" then
local ok,value=pcall(self.confirming,self)
confirming=ok and value==true
end
local more=false
if type(self.morePages)=="function" then
local ok,value=pcall(self.morePages,self)
more=ok and value==true
end
if confirming and not more then
if input:wasPressed("left") then
self.yesNo=1
return
elseif input:wasPressed("right") then
self.yesNo=2
return
end
elseif self.phase=="hour" or self.phase=="minute" or self.phase=="day" then
if input:wasPressed("left") and type(self.step)=="function" then
self:step(-1)
return
elseif input:wasPressed("right") and type(self.step)=="function" then
self:step(1)
return
end
end
end
end
if kind=="move-deleter" and GoldCompat.flowPresentationEnabled(kind) then
local input=self.game and self.game.input
local direction=input and (input:wasPressed("left") and "left"
or input:wasPressed("right") and "right"
or input:wasPressed("up") and "up"
or input:wasPressed("down") and "down")
if direction then
local pressed=input.pressed or {}
local saved={left=pressed.left,right=pressed.right,
up=pressed.up,down=pressed.down}
pressed.left=nil; pressed.right=nil
pressed.up=nil; pressed.down=nil
local result=callOriginal(class.__colosseumOriginalUpdate,self,dt,...)
pressed.left=saved.left; pressed.right=saved.right
pressed.up=saved.up; pressed.down=saved.down
local count=math.max(1,#(self.list or {}))
local index=math.max(1,math.min(count,tonumber(self.row) or 1))
if direction=="left" or direction=="up" then
self.row=index>1 and index-1 or count
else
self.row=index<count and index+1 or 1
end
return result
end
end
if GoldCompat.flowPresentationEnabled(kind)
and GoldCompat.remapHorizontalConfirmInput(self) then
return
end
return callOriginal(class.__colosseumOriginalUpdate,self,dt,...)
end
end

class.drawsWidescreen=function(self,...)
if GoldCompat.flowPresentationEnabled(kind) then
local inherited=GoldCompat.inheritBattleSurfaceFlag(self,"drawsWidescreen")
if inherited~=nil then return inherited end
return false
end
return callOriginal(class.__colosseumOriginalDrawsWidescreen,self,...)
end
class.wantsFillScale=function(self,...)
if GoldCompat.flowPresentationEnabled(kind) then
local inherited=GoldCompat.inheritBattleSurfaceFlag(self,"wantsFillScale")
if inherited~=nil then return inherited end
return false
end
return callOriginal(class.__colosseumOriginalWantsFillScale,self,...)
end
class.draw=function(self,...)
if self.__colosseumRenderFailed then
self.isOpaque=class.__colosseumOriginalOpaque
return callOriginal(class.__colosseumOriginalDraw,self,...)
end
if GoldCompat.flowPresentationEnabled(kind) then
self.__colosseumFlowKind=kind
if self.phase=="intro" and kind=="hall-of-fame" then
return callOriginal(class.__colosseumOriginalDraw,self,...)
end
self.isOpaque=false
return
end
self.isOpaque=class.__colosseumOriginalOpaque
return callOriginal(class.__colosseumOriginalDraw,self,...)
end
class.drawWidescreen=function(self,winW,winH,...)
if self.__colosseumRenderFailed then
self.isOpaque=class.__colosseumOriginalOpaque
return callOriginal(class.__colosseumOriginalDrawWidescreen,self,winW,winH,...)
end
if GoldCompat.flowPresentationEnabled(kind) then
self.__colosseumFlowKind=kind
self.isOpaque=false
if GoldCompat.generation=="gen2"
and GoldCompat.drawBattleWidescreenUnderOverlay(self,winW,winH) then
return
end
return
end
self.isOpaque=class.__colosseumOriginalOpaque
return callOriginal(class.__colosseumOriginalDrawWidescreen,self,winW,winH,...)
end
return true
end

function GoldCompat.installCrossgenFlowUI()
if GoldCompat.crossgenFlowUiInstalled then return end
GoldCompat.crossgenFlowUiInstalled=true

if GoldCompat.generation=="gen1" then
GoldCompat.installSafeGen1IntroNaming()

if NamingScreen and type(NamingScreen.new)=="function"
and not NamingScreen.__colosseumGiftNamingPatched then
NamingScreen.__colosseumGiftNamingPatched=true
local originalNamingNew=NamingScreen.new
NamingScreen.new=function(game,opts)
opts=opts or {}
local title=tostring(opts.title or ""):upper()
local scriptedNickname=(tonumber(opts.maxLen)==10)
and (title:find("NICK",1,true)~=nil)
if scriptedNickname and GoldCompat.namingPresentationEnabled() then
local state=SafeIntroNaming.new(game,opts)
state.__colosseumGiftNaming=true
return state
end
return originalNamingNew(game,opts)
end
end

if BattleState and type(BattleState.askNicknameUI)=="function"
and not BattleState.__colosseumCaughtNamingPatched then
BattleState.__colosseumCaughtNamingPatched=true
BattleState.__colosseumOriginalAskNicknameUI=BattleState.askNicknameUI
BattleState.askNicknameUI=function(self,mon,displayName)
if not GoldCompat.flowPresentationEnabled("naming") then
return BattleState.__colosseumOriginalAskNicknameUI(self,mon,displayName)
end
local game=self.game
if not (game and game.stack and mon) then
return BattleState.__colosseumOriginalAskNicknameUI(self,mon,displayName)
end

self.lockedBall=nil

self.blankForAskName=false
local text=self:romLine("_DoYouWantToNicknameText",displayName):gsub("\t","\n")

local prompt=TextBox.new(game,text,nil,{

instant=true,
choice=function(yes)
self.blankForAskName=false
if not yes then return end
local state=SafeIntroNaming.new(game,{
title=self:romLine("NicknameTextString"),
maxLen=10,mon=mon,
onDone=function(name)
if name and #name>0 then mon.nickname=name end
end,
})
state.monName=tostring(displayName or "")
state.__colosseumCaughtNaming=true
game.stack:push(state)
end,
})

prompt.__colosseumNicknamePrompt=true
return prompt
end
end

GoldCompat.patchFlowClass("src.ui.EvolutionState","evolution",true)
GoldCompat.patchFlowClass("src.ui.NamingScreen","naming",false)
return
end

local okGame2,Game2=pcall(require,"src.core.Game2")
if okGame2 and Game2 and type(Game2.learnMoveOn)=="function"
and not Game2.__gen3uiLearnMoveWrapped then
Game2.__gen3uiLearnMoveWrapped=true
Game2.__gen3uiOriginalLearnMoveOn=Game2.learnMoveOn
Game2.learnMoveOn=function(self,mon,moveId,onDone)
local pending={mon=mon,moveId=moveId}
State.pendingGen2FieldLearn=pending
local function finished(...)
if State.pendingGen2FieldLearn==pending then
State.pendingGen2FieldLearn=nil
end
if State.activeMoveLearn
and State.activeMoveLearn.__gen2FieldMoveLearn then
State.activeMoveLearn=nil
end
if onDone then return onDone(...) end
end
return Game2.__gen3uiOriginalLearnMoveOn(self,mon,moveId,finished)
end
end

local okNaming2,Naming2=pcall(require,"src.ui.gen2.NamingScreen")
if okNaming2 and Naming2 and type(Naming2.characterAt)=="function"
and not Naming2.__colosseumGenderCellsPatched then
Naming2.__colosseumGenderCellsPatched=true
Naming2.__colosseumOriginalCharacterAt=Naming2.characterAt
Naming2.characterAt=function(self,col,row)
if GoldCompat.flowPresentationEnabled("naming")
and not self.isBox and not self.lower and row==3 then
if col==7 then return "♂" end
if col==8 then return "♀" end
end
return Naming2.__colosseumOriginalCharacterAt(self,col,row)
end
end

local flows={
{"src.ui.gen2.HeldItemMenu","held-item"},
{"src.ui.gen2.MailMenu","mail"},
{"src.ui.gen2.MailboxMenu","mailbox"},
{"src.ui.gen2.MailRead","mail-read"},
{"src.ui.gen2.MailCompose","mail-compose"},
{"src.ui.gen2.BankOfMom","bank"},
{"src.ui.gen2.DayCareMenu","daycare"},
{"src.ui.gen2.ElevatorMenu","elevator"},
{"src.ui.gen2.DecorationMenu","decoration"},
{"src.ui.gen2.BattleTowerMenu","battle-tower"},
{"src.ui.gen2.BuenaPassword","password"},
{"src.ui.gen2.MoveTutor","move-tutor"},
{"src.ui.gen2.GenderSelect","gender"},
{"src.ui.gen2.ContestMenu","contest"},
{"src.ui.gen2.MoveDeleter","move-deleter"},
{"src.ui.gen2.ScriptMenu","script-menu"},
{"src.ui.gen2.TradeMenu","trade"},
{"src.ui.gen2.TradeAnim","trade-animation"},
{"src.ui.gen2.PhotoStudio","photo"},
{"src.ui.gen2.UnownPrinter","unown"},
{"src.ui.gen2.HallOfFame","hall-of-fame"},
{"src.ui.gen2.Diploma","diploma"},
{"src.ui.gen2.InitClock","clock"},
{"src.ui.gen2.NamePick","name-pick"},
{"src.ui.gen2.MapRadio","map-radio"},
{"src.ui.gen2.NamingScreen","naming"},
{"src.ui.gen2.EvolutionAnim","evolution",true},
{"src.ui.gen2.EggHatchAnim","egg-hatch",true},
{"src.ui.BindingsMenu","bindings"},
{"src.ui.QuarantineReport","quarantine"},
}
for _,entry in ipairs(flows) do
GoldCompat.patchFlowClass(entry[1],entry[2],entry[3])
end
end

function GoldCompat.cleanPcText(value,playerName)
local text=tostring(value or "")
text=text:gsub("{PLAYER}",playerName or "GOLD")
text=text:gsub("#MON","POKéMON")
text=text:gsub("#DEX","POKéDEX")
text=text:gsub("<PK><MN>","POKéMON")
return text
end

function GoldCompat.drawGoldBoxMenu(box)
local ox,oy,sc=finalCanvas()
local G=love.graphics
partyRenderOX,partyRenderOY,partyRenderScale=ox,oy,sc

G.push("all"); G.translate(ox,oy); G.scale(sc,sc)
G.setColor(0.94,0.93,0.87,1); G.rectangle("fill",0,0,160,144)
G.setColor(0.08,0.08,0.08,1); G.rectangle("fill",4,4,152,16)
G.setColor(0.99,0.985,0.955,1); G.rectangle("fill",5,5,150,14)
G.setColor(0.08,0.08,0.07,1); G.rectangle("fill",4,127,152,13)
G.pop()

local title=box.title and box:title() or "POKéMON PC"
partyText(tostring(title):gsub("<PK><MN>","POKéMON"),10,6,6,{0.06,0.06,0.06,1})

local mon=box.panelMon and box:panelMon() or (box.selected and box:selected())
local pokemon=box.pokemon or (box.game and box.game.data and box.game.data.pokemon) or {}

local lx,ly,lw,lh=4,23,74,101
G.push("all"); G.translate(ox,oy); G.scale(sc,sc)
partySlotPanel(lx,ly,lw,lh,true)
G.pop()

if mon and not mon.isEgg then
local def=pokemon[mon.species]
local name=tostring(mon.nickname or mon.name or (def and def.name) or mon.species or "POKéMON")
local stats=mon.stats or {}

partyText(name,lx+7,ly+5,5.2,{0.06,0.06,0.06,1})
local lv="Lv."..tostring(mon.level or "?")
partyText(lv,lx+lw-7-partyTextWidth(lv,4),ly+6,4,{0.06,0.06,0.06,1})

local gender=GoldCompat.genderSymbol(mon)

pcall(GoldCompat.drawPcInformationPortrait,box.game,mon,
ox+(lx+14)*sc,oy+(ly+19)*sc,31*sc,24*sc)

local hpMax=math.max(1,mon.maxHp or stats.hp or stats.maxHp or 1)
local hpNow=tonumber(mon.hp) or 0
local hpText=tostring(hpNow).."/"..tostring(hpMax)
local hpY=ly+43
local hpValueX=lx+lw-7-partyTextWidth(hpText,3)
local hpBarX=lx+21
local hpBarW=math.max(17,hpValueX-hpBarX-3)
partyText("HP",lx+9,hpY,3,{0.08,0.08,0.08,1})
G.push("all"); G.translate(ox,oy); G.scale(sc,sc)
local ratio=math.max(0,math.min(1,hpNow/hpMax))
G.setColor(0.10,0.10,0.09,1); roundedRect("fill",hpBarX,hpY+1,hpBarW,4,1.5)
G.setColor(0.78,0.76,0.63,1); roundedRect("fill",hpBarX+1,hpY+2,hpBarW-2,2,1)
if hpNow>0 then
local r,gg,b,a=hpColor(ratio); G.setColor(r,gg,b,a)
roundedRect("fill",hpBarX+1,hpY+2,math.max(1,(hpBarW-2)*ratio),2,1)
end
G.pop()
partyText(hpText,hpValueX,hpY,3,{0.08,0.08,0.08,1})

if gender then
pcall(GoldCompat.drawGenderIcon,
ox+(lx+14)*sc,oy+(ly+51.5)*sc,12,gender)
end

partyText("EXP",lx+9,ly+55,2.5,{0.34,0.45,0.50,1})
G.push("all"); G.translate(ox,oy); G.scale(sc,sc)
local expRatio=partyExpRatio(box.game,mon)
G.setColor(0.10,0.18,0.24,1); roundedRect("fill",lx+21,ly+56,lw-29,4,1.5)
G.setColor(0.14,0.28,0.38,1); roundedRect("fill",lx+22,ly+57,lw-31,2,1)
if expRatio>0 then
G.setColor(0.08,0.48,0.96,1)
roundedRect("fill",lx+22,ly+57,(lw-31)*expRatio,2,1)
end
G.pop()

local moves=mon.moves or {}
local stripX,stripY=lx+6,ly+63
local stripW=lw-12
local gap=1
local moveW=(stripW-gap*3)/4
local moveH=20
G.push("all"); G.translate(ox,oy); G.scale(sc,sc)
G.setColor(0.70,0.68,0.59,1); G.rectangle("fill",lx+7,ly+60,lw-14,1)
for i=1,4 do
local cx=stripX+(i-1)*(moveW+gap)
G.setColor(0.965,0.95,0.88,1); roundedRect("fill",cx,stripY,moveW,moveH,1.2)
G.setColor(0.74,0.71,0.61,1); roundedRect("line",cx,stripY,moveW,moveH,1.2)
end
G.pop()
for i=1,4 do
local entry=moves[i]
local cx=stripX+(i-1)*(moveW+gap)
local moveName=partyMoveName(box.game,entry)
local pp=partyMovePP(box.game,entry)
local nameSize=2.35
while nameSize>1.45 and partyTextWidth(moveName,nameSize)>moveW-3 do nameSize=nameSize-0.12 end
partyText(moveName,cx+1.5,stripY+4,nameSize,{0.06,0.06,0.06,1},"center",moveW-3)
if pp~="" then partyText(pp,cx+1.5,stripY+13,1.8,{0.24,0.24,0.21,1},"center",moveW-3) end
end

local statDefs={
{"ATK",partyStat(mon,"attack","atk")},
{"DEF",partyStat(mon,"defense","def")},
{"SPD",partyStat(mon,"speed","spd")},
{"SPA",partyStat(mon,"specialAttack","spAtk","special")},
{"SPD",partyStat(mon,"specialDefense","spDef","special")},
}
local statY=ly+lh-15
local innerX,innerW=lx+6,lw-12
local colW=innerW/5
G.push("all"); G.translate(ox,oy); G.scale(sc,sc)
G.setColor(0.74,0.72,0.64,1); G.rectangle("fill",lx+7,statY-1,lw-14,1)
G.pop()
for i,st in ipairs(statDefs) do
local cx=innerX+(i-1)*colW
partyText(st[1],cx+(colW-partyTextWidth(st[1],1.7))/2,statY,1.7,{0.25,0.25,0.22,1})
local value=tostring(st[2])
partyText(value,cx+(colW-partyTextWidth(value,2.4))/2,statY+4,2.4,{0.06,0.06,0.06,1})
end
else
partyText(mon and "EGG" or "NO POKéMON",lx+20,ly+45,4,{0.28,0.28,0.25,1})
end

local list=box.list and box:list() or {}
local first=(box.scroll or 0)+1
for r=1,5 do
local idx=first+r-1
local yy=27+(r-1)*18
local m=list[idx]
local selected=idx==(box.index or 1)

G.push("all"); G.translate(ox,oy); G.scale(sc,sc)
partySlotPanel(82,yy,71,16,selected)
G.pop()

if m then
local def=pokemon[m.species]
local name=m.nickname or m.name or (def and def.name) or m.species or "POKéMON"
GoldCompat.panelText(name,88,yy+3,2.8,{0.06,0.06,0.06,1},"left",41)
GoldCompat.panelText("Lv."..tostring(m.level or "?"),131,yy+3,2.35,
{0.22,0.22,0.20,1},"right",16)
local g=GoldCompat.genderSymbol(m)
if g then pcall(GoldCompat.drawGenderIcon,ox+146*sc,oy+(yy+3)*sc,6,g) end
elseif idx==#list+1 and not (box.phase=="insert") then
GoldCompat.panelText("CANCEL",88,yy+3,2.8,{0.06,0.06,0.06,1})
end
end

GoldCompat.panelText(box.prompt and box:prompt() or "Choose a POKéMON.",
9,130,3.3,{0.98,0.98,0.96,1},"left",142)

if box.phase=="submenu" then
local labels={"MOVE","STATS","CANCEL"}
local ix=box.submenuIndex or 1
G.push("all"); G.translate(ox,oy); G.scale(sc,sc)
partySlotPanel(109,87,44,36,true)
for i=1,3 do
if i==ix then
G.setColor(0.10,0.10,0.09,1)
roundedRect("fill",113,90+(i-1)*10,36,9,1)
end
end
G.pop()
for i,label in ipairs(labels) do
GoldCompat.panelText(label,117,91+(i-1)*10,2.7,
i==ix and {1,1,1,1} or {0.06,0.06,0.06,1})
end
end
end

local drawGoldBoxMenuLegacy=GoldCompat.drawGoldBoxMenu

function GoldCompat.drawGoldBoxBadges(box)
local game=box.game
if not game then return drawGoldBoxMenuLegacy(box) end
local list=box.list and box:list() or {}
local items={}
for i,mon in ipairs(list) do
local def=game.data and game.data.pokemon and game.data.pokemon[mon.species]
items[i]={label=mon.nickname or mon.name or (def and def.name) or "POKéMON"}
end
items[#items+1]={label="CANCEL"}
local selected=box.panelMon and box:panelMon() or (box.selected and box:selected())
local title=box.title and box:title() or "POKéMON PC"
local prompt=box.prompt and box:prompt() or "Choose a POKéMON."
drawPCBadgeListFinal(game,{
title=title,
items=items,
index=box.index or 1,
blink=box.blink or 0,
__colosseumPcSource=list,
__colosseumPcSelected=selected,
__colosseumPcFooter=prompt,
__colosseumPcMode=box.mode,
__colosseumPcParty=box.mode=="deposit" or (box.isParty and box:isParty()),
__colosseumPcBoxIndex=box.boxIndex,
})

if box.phase=="submenu" then
local ox,oy,sc=finalCanvas()
local G=love.graphics
local labels=box.submenuRows and box:submenuRows() or {"MOVE","STATS","CANCEL"}
local ix=box.submenuIndex or 1
G.push("all"); G.translate(ox,oy); G.scale(sc,sc)
local menuY=math.max(69,124-(#labels*10+5))
drawPCGlassPanel(111,menuY,43,#labels*10+5,false)
for i=1,#labels do
if i==ix then
GoldCompat.drawPCSelectionRail(113,menuY+3+(i-1)*10,38,9)
end
end
G.pop()
for i,label in ipairs(labels) do
finalText(label,118,menuY+5+(i-1)*10,2.4,
i==ix and {1,1,1,1} or {0.73,0.90,0.91,1},ox,oy,sc)
end
end
end

GoldCompat.drawGoldBoxMenu=GoldCompat.drawGoldBoxBadges

function GoldCompat.installGoldServiceUI()
if GoldCompat.generation~="gen2" or GoldCompat.serviceUiInstalled then return end

local okPack,PackMenu=pcall(require,"src.ui.gen2.PackMenu")
if okPack and type(PackMenu)=="table" and not PackMenu.__gen3uiVisualPatched then
PackMenu.__gen3uiVisualPatched=true
PackMenu.__gen3uiOriginalOpaque=PackMenu.isOpaque
PackMenu.__gen3uiOriginalNew=PackMenu.new
PackMenu.__gen3uiOriginalUpdate=PackMenu.update
PackMenu.__gen3uiOriginalDraw=PackMenu.draw
PackMenu.__gen3uiOriginalDrawWidescreen=PackMenu.drawWidescreen
PackMenu.__gen3uiOriginalDrawsWidescreen=PackMenu.drawsWidescreen
PackMenu.__gen3uiOriginalWantsFillScale=PackMenu.wantsFillScale
PackMenu.isOpaque=false
PackMenu.wantsFillScale=function(self,...)
if GoldCompat.bagPresentationEnabled() then
local inherited=GoldCompat.inheritBattleSurfaceFlag(self,"wantsFillScale")
if inherited~=nil then return inherited end
return false
end
return callOriginal(PackMenu.__gen3uiOriginalWantsFillScale,self,...)
end
PackMenu.drawsWidescreen=function(self,...)
if GoldCompat.bagPresentationEnabled() then
local inherited=GoldCompat.inheritBattleSurfaceFlag(self,"drawsWidescreen")
if inherited~=nil then return inherited end
return false
end
return callOriginal(PackMenu.__gen3uiOriginalDrawsWidescreen,self,...)
end
PackMenu.new=function(...)
local self=PackMenu.__gen3uiOriginalNew(...)
if GoldCompat.bagPresentationEnabled() then
self.isOpaque=false
self.__gen3uiGoldOverlayKind="pack"
else
self.isOpaque=PackMenu.__gen3uiOriginalOpaque
self.__gen3uiGoldOverlayKind=nil
end
return self
end
if type(PackMenu.__gen3uiOriginalUpdate)=="function" then
PackMenu.update=function(self,dt,...)
if GoldCompat.bagPresentationEnabled()
and GoldCompat.remapHorizontalConfirmInput(self) then
return
end
return callOriginal(PackMenu.__gen3uiOriginalUpdate,self,dt,...)
end
end
PackMenu.draw=function(self,...)
if GoldCompat.bagPresentationEnabled() then
self.isOpaque=false
self.__gen3uiGoldOverlayKind="pack"
return
end
self.isOpaque=PackMenu.__gen3uiOriginalOpaque
self.__gen3uiGoldOverlayKind=nil
return callOriginal(PackMenu.__gen3uiOriginalDraw,self,...)
end
PackMenu.drawWidescreen=function(self,winW,winH,...)
if GoldCompat.bagPresentationEnabled() then
self.isOpaque=false
self.__gen3uiGoldOverlayKind="pack"

GoldCompat.drawBattleWidescreenUnderOverlay(self,winW,winH)
return
end
self.isOpaque=PackMenu.__gen3uiOriginalOpaque
self.__gen3uiGoldOverlayKind=nil
return callOriginal(PackMenu.__gen3uiOriginalDrawWidescreen,
self,winW,winH,...)
end
end

local okMart,MartMenu=pcall(require,"src.ui.gen2.MartMenu")
if okMart and type(MartMenu)=="table" and not MartMenu.__gen3uiVisualPatched then
MartMenu.__gen3uiVisualPatched=true
MartMenu.__gen3uiOriginalOpaque=MartMenu.isOpaque
MartMenu.__gen3uiOriginalNew=MartMenu.new
MartMenu.__gen3uiOriginalUpdate=MartMenu.update
MartMenu.__gen3uiOriginalDraw=MartMenu.draw
MartMenu.__gen3uiOriginalDrawWidescreen=MartMenu.drawWidescreen
MartMenu.__gen3uiOriginalDrawsWidescreen=MartMenu.drawsWidescreen
MartMenu.__gen3uiOriginalWantsFillScale=MartMenu.wantsFillScale
MartMenu.isOpaque=false
MartMenu.wantsFillScale=function(self,...)
if goldScreenEnabled("revampedPokeMartUI") then return false end
return callOriginal(MartMenu.__gen3uiOriginalWantsFillScale,self,...)
end
MartMenu.drawsWidescreen=function(self,...)
if goldScreenEnabled("revampedPokeMartUI") then return false end
return callOriginal(MartMenu.__gen3uiOriginalDrawsWidescreen,self,...)
end
MartMenu.new=function(...)
local self=MartMenu.__gen3uiOriginalNew(...)
if goldScreenEnabled("revampedPokeMartUI") then
self.isOpaque=false
self.__gen3uiGoldOverlayKind="mart"
else
self.isOpaque=MartMenu.__gen3uiOriginalOpaque
self.__gen3uiGoldOverlayKind=nil
end
return self
end
if type(MartMenu.__gen3uiOriginalUpdate)=="function" then
MartMenu.update=function(self,dt,...)
if goldScreenEnabled("revampedPokeMartUI")
and GoldCompat.remapHorizontalConfirmInput(self) then
return
end
return callOriginal(MartMenu.__gen3uiOriginalUpdate,self,dt,...)
end
end
MartMenu.draw=function(self,...)
if goldScreenEnabled("revampedPokeMartUI") then
self.isOpaque=false
self.__gen3uiGoldOverlayKind="mart"
return
end
self.isOpaque=MartMenu.__gen3uiOriginalOpaque
self.__gen3uiGoldOverlayKind=nil
return callOriginal(MartMenu.__gen3uiOriginalDraw,self,...)
end
MartMenu.drawWidescreen=function(self,winW,winH,...)
if goldScreenEnabled("revampedPokeMartUI") then
self.isOpaque=false
self.__gen3uiGoldOverlayKind="mart"
return
end
self.isOpaque=MartMenu.__gen3uiOriginalOpaque
self.__gen3uiGoldOverlayKind=nil
return callOriginal(MartMenu.__gen3uiOriginalDrawWidescreen,
self,winW,winH,...)
end
end

local okCenter,CenterPcMenu=pcall(require,"src.ui.gen2.CenterPcMenu")
if okCenter and type(CenterPcMenu)=="table"
and not CenterPcMenu.__gen3uiVisualPatched then
CenterPcMenu.__gen3uiVisualPatched=true
CenterPcMenu.__gen3uiOriginalOpaque=CenterPcMenu.isOpaque
CenterPcMenu.__gen3uiOriginalNew=CenterPcMenu.new
CenterPcMenu.__gen3uiOriginalUpdate=CenterPcMenu.update
CenterPcMenu.__gen3uiOriginalDraw=CenterPcMenu.draw
CenterPcMenu.__gen3uiOriginalDrawWidescreen=CenterPcMenu.drawWidescreen
CenterPcMenu.__gen3uiOriginalDrawsWidescreen=CenterPcMenu.drawsWidescreen
CenterPcMenu.__gen3uiOriginalWantsFillScale=CenterPcMenu.wantsFillScale
CenterPcMenu.isOpaque=false
CenterPcMenu.wantsFillScale=function(self,...)
if goldScreenEnabled("revampedPokemonPC") then return false end
return callOriginal(CenterPcMenu.__gen3uiOriginalWantsFillScale,self,...)
end
CenterPcMenu.drawsWidescreen=function(self,...)
if goldScreenEnabled("revampedPokemonPC") then return false end
return callOriginal(CenterPcMenu.__gen3uiOriginalDrawsWidescreen,self,...)
end
CenterPcMenu.new=function(...)
local self=CenterPcMenu.__gen3uiOriginalNew(...)
if goldScreenEnabled("revampedPokemonPC") then
self.isOpaque=false
self.__gen3uiGoldOverlayKind="centerpc"
else
self.isOpaque=CenterPcMenu.__gen3uiOriginalOpaque
self.__gen3uiGoldOverlayKind=nil
end
return self
end
if type(CenterPcMenu.__gen3uiOriginalUpdate)=="function" then
CenterPcMenu.update=function(self,dt,...)
if goldScreenEnabled("revampedPokemonPC") then
self.isOpaque=false
self.__gen3uiGoldOverlayKind="centerpc"
end
if goldScreenEnabled("revampedPokemonPC") and self.confirm then
local input=self.game and self.game.input
local previous=math.max(1,math.min(2,
tonumber(self.confirm.choice) or 1))
local nextChoice=previous
if input and (input:wasPressed("left") or input:wasPressed("up")) then
nextChoice=math.max(1,previous-1)
elseif input and (input:wasPressed("right") or input:wasPressed("down")) then
nextChoice=math.min(2,previous+1)
end
if nextChoice~=previous then
self.confirm.choice=nextChoice
pcall(function()
require("src.core.Sound").play(self.game.data,"Press_AB")
end)
return
end
elseif goldScreenEnabled("revampedPokemonPC") and not self.message
and GoldCompat.remapVerticalListInput(self,self.entries,"index") then
return
end
return callOriginal(CenterPcMenu.__gen3uiOriginalUpdate,self,dt,...)
end
end
CenterPcMenu.draw=function(self,...)
if goldScreenEnabled("revampedPokemonPC") then
self.isOpaque=false
self.__gen3uiGoldOverlayKind="centerpc"
return
end
self.isOpaque=CenterPcMenu.__gen3uiOriginalOpaque
self.__gen3uiGoldOverlayKind=nil
return callOriginal(CenterPcMenu.__gen3uiOriginalDraw,self,...)
end
CenterPcMenu.drawWidescreen=function(self,winW,winH,...)
if goldScreenEnabled("revampedPokemonPC") then
self.isOpaque=false
self.__gen3uiGoldOverlayKind="centerpc"
return
end
self.isOpaque=CenterPcMenu.__gen3uiOriginalOpaque
self.__gen3uiGoldOverlayKind=nil
return callOriginal(CenterPcMenu.__gen3uiOriginalDrawWidescreen,
self,winW,winH,...)
end
end

local okPc,PcMenu=pcall(require,"src.ui.gen2.PcMenu")
if okPc and type(PcMenu)=="table" and not PcMenu.__gen3uiVisualPatched then
PcMenu.__gen3uiVisualPatched=true
PcMenu.__gen3uiOriginalOpaque=PcMenu.isOpaque
PcMenu.__gen3uiOriginalNew=PcMenu.new
PcMenu.isOpaque=false
PcMenu.__gen3uiOriginalUpdate=PcMenu.update
PcMenu.__gen3uiOriginalDraw=PcMenu.draw
PcMenu.__gen3uiOriginalDrawWidescreen=PcMenu.drawWidescreen
PcMenu.__gen3uiOriginalDrawsWidescreen=PcMenu.drawsWidescreen
PcMenu.__gen3uiOriginalWantsFillScale=PcMenu.wantsFillScale
PcMenu.drawsWidescreen=function(self)
if goldScreenEnabled("revampedPokemonPC") then return false end
return callOriginal(PcMenu.__gen3uiOriginalDrawsWidescreen,self)
end
PcMenu.wantsFillScale=function(self)
if goldScreenEnabled("revampedPokemonPC") then return false end
return callOriginal(PcMenu.__gen3uiOriginalWantsFillScale,self)
end
if type(PcMenu.__gen3uiOriginalNew)=="function" then
PcMenu.new=function(...)
local self=PcMenu.__gen3uiOriginalNew(...)
if type(self)=="table" then
local enabled=goldScreenEnabled("revampedPokemonPC")
self.isOpaque=enabled and false or PcMenu.__gen3uiOriginalOpaque
self.__gen3uiGoldOverlayKind=enabled and "pc-root" or nil
end
return self
end
end
if type(PcMenu.__gen3uiOriginalUpdate)=="function" then
PcMenu.update=function(self,dt,...)
if goldScreenEnabled("revampedPokemonPC") then
self.isOpaque=false
self.__gen3uiGoldOverlayKind="pc-root"
end
if goldScreenEnabled("revampedPokemonPC") and not self.message then
local count=self.picking and 14 or (self.entries or {})
local key=self.picking and "pickIndex" or "index"
if GoldCompat.remapVerticalListInput(self,count,key) then return end
end
return callOriginal(PcMenu.__gen3uiOriginalUpdate,self,dt,...)
end
end
PcMenu.draw=function(self,...)
if goldScreenEnabled("revampedPokemonPC") then
self.isOpaque=false
self.__gen3uiGoldOverlayKind="pc-root"
return
end
self.isOpaque=PcMenu.__gen3uiOriginalOpaque
self.__gen3uiGoldOverlayKind=nil
return callOriginal(PcMenu.__gen3uiOriginalDraw,self,...)
end
PcMenu.drawWidescreen=function(self,winW,winH)
if goldScreenEnabled("revampedPokemonPC") then
self.isOpaque=false
self.__gen3uiGoldOverlayKind="pc-root"
return
end
self.isOpaque=PcMenu.__gen3uiOriginalOpaque
self.__gen3uiGoldOverlayKind=nil
return callOriginal(PcMenu.__gen3uiOriginalDrawWidescreen,self,winW,winH)
end
end

local okBox,BoxMenu=pcall(require,"src.ui.gen2.BoxMenu")
if okBox and type(BoxMenu)=="table" and not BoxMenu.__gen3uiVisualPatched then
BoxMenu.__gen3uiVisualPatched=true
BoxMenu.__gen3uiOriginalOpaque=BoxMenu.isOpaque
BoxMenu.__gen3uiOriginalNew=BoxMenu.new
BoxMenu.isOpaque=false
BoxMenu.__gen3uiOriginalUpdate=BoxMenu.update
BoxMenu.__gen3uiOriginalDraw=BoxMenu.draw
BoxMenu.__gen3uiOriginalDrawWidescreen=BoxMenu.drawWidescreen
BoxMenu.__gen3uiOriginalDrawsWidescreen=BoxMenu.drawsWidescreen
BoxMenu.__gen3uiOriginalWantsFillScale=BoxMenu.wantsFillScale
BoxMenu.drawsWidescreen=function(self)
if goldScreenEnabled("revampedPokemonPC") then return false end
return callOriginal(BoxMenu.__gen3uiOriginalDrawsWidescreen,self)
end
BoxMenu.wantsFillScale=function(self)
if goldScreenEnabled("revampedPokemonPC") then return false end
return callOriginal(BoxMenu.__gen3uiOriginalWantsFillScale,self)
end
if type(BoxMenu.__gen3uiOriginalNew)=="function" then
BoxMenu.new=function(...)
local self=BoxMenu.__gen3uiOriginalNew(...)
if type(self)=="table" then
local enabled=goldScreenEnabled("revampedPokemonPC")
self.isOpaque=enabled and false or BoxMenu.__gen3uiOriginalOpaque
self.__gen3uiGoldOverlayKind=enabled and "pc-box" or nil
end
return self
end
end
if type(BoxMenu.__gen3uiOriginalUpdate)=="function" then
BoxMenu.update=function(self,dt,...)
if goldScreenEnabled("revampedPokemonPC") then
self.isOpaque=false
self.__gen3uiGoldOverlayKind="pc-box"
end
if goldScreenEnabled("revampedPokemonPC") and self.phase~="submenu"
and not self.cryWait and not self.messageFrames and not self.message then
local input=self.game and self.game.input
local left=input and input:wasPressed("left")
local right=input and input:wasPressed("right")
local up=input and input:wasPressed("up")
local down=input and input:wasPressed("down")
if left or right or up or down then

local party=self.mode=="deposit" or (self.isParty and self:isParty())
local insert=self.phase=="insert"
local rawIndex=tonumber(self.index) or 1
local col=(rawIndex-1)%4
if self.mode=="move" and (left or right)
and (insert or party or (left and col==0)
or (right and (col==3 or rawIndex>=#self:list()))) then
self:stepBox(left and -1 or 1)
return
end
local list=self.list and self:list() or {}
local gridCount=#list
local cancelIndex=insert and math.max(1,gridCount) or gridCount+1
local index=math.max(1,math.min(tonumber(self.index) or 1,cancelIndex))
local nextIndex=index
local mode=tostring(self.mode or ""):lower()
local verticalParty=(mode=="deposit")
if not verticalParty and type(self.isParty)=="function" then
local ok,isParty=pcall(self.isParty,self)
verticalParty=ok and isParty==true
end
if verticalParty then

if up or left then
nextIndex=(index>1) and (index-1) or cancelIndex
elseif down or right then
nextIndex=(index<cancelIndex) and (index+1) or 1
end
if nextIndex<=gridCount then
self.__colosseumPcLastBadge=nextIndex
end
elseif index==cancelIndex and not insert then
if up then nextIndex=math.max(1,math.min(gridCount,self.__colosseumPcLastBadge or math.max(1,gridCount-3))) end
else
self.__colosseumPcLastBadge=index
local col=(index-1)%4
if left and col>0 then
nextIndex=index-1
elseif right and col<3 and index<gridCount then
nextIndex=index+1
elseif up and index>4 then
nextIndex=index-4
elseif down then
if index+4<=gridCount then
nextIndex=index+4
else
self.__colosseumPcLastBadge=index
nextIndex=insert and 1 or cancelIndex
end
end
end
if nextIndex~=index then
self.index=nextIndex
self.scroll=0
pcall(function()
require("src.core.Sound").play(self.game.data,"Press_AB")
end)
end
return
end
end
return callOriginal(BoxMenu.__gen3uiOriginalUpdate,self,dt,...)
end
end
BoxMenu.draw=function(self,...)
if goldScreenEnabled("revampedPokemonPC") then
self.isOpaque=false
self.__gen3uiGoldOverlayKind="pc-box"
return
end
self.isOpaque=BoxMenu.__gen3uiOriginalOpaque
self.__gen3uiGoldOverlayKind=nil
return callOriginal(BoxMenu.__gen3uiOriginalDraw,self,...)
end
BoxMenu.drawWidescreen=function(self,winW,winH)
if goldScreenEnabled("revampedPokemonPC") then
self.isOpaque=false
self.__gen3uiGoldOverlayKind="pc-box"
return
end
self.isOpaque=BoxMenu.__gen3uiOriginalOpaque
self.__gen3uiGoldOverlayKind=nil
return callOriginal(BoxMenu.__gen3uiOriginalDrawWidescreen,self,winW,winH)
end
end

local okItem,ItemPcMenu=pcall(require,"src.ui.gen2.ItemPcMenu")
if okItem and type(ItemPcMenu)=="table" and not ItemPcMenu.__gen3uiVisualPatched then
ItemPcMenu.__gen3uiVisualPatched=true
ItemPcMenu.__gen3uiOriginalOpaque=ItemPcMenu.isOpaque
ItemPcMenu.__gen3uiOriginalNew=ItemPcMenu.new
ItemPcMenu.isOpaque=false
ItemPcMenu.__gen3uiOriginalUpdate=ItemPcMenu.update
ItemPcMenu.__gen3uiOriginalDraw=ItemPcMenu.draw
ItemPcMenu.__gen3uiOriginalDrawWidescreen=ItemPcMenu.drawWidescreen
ItemPcMenu.__gen3uiOriginalDrawsWidescreen=ItemPcMenu.drawsWidescreen
ItemPcMenu.__gen3uiOriginalWantsFillScale=ItemPcMenu.wantsFillScale
ItemPcMenu.drawsWidescreen=function(self)
if GoldCompat.itemPcPresentationEnabled() then return false end
return callOriginal(ItemPcMenu.__gen3uiOriginalDrawsWidescreen,self)
end
ItemPcMenu.wantsFillScale=function(self)
if GoldCompat.itemPcPresentationEnabled() then return false end
return callOriginal(ItemPcMenu.__gen3uiOriginalWantsFillScale,self)
end
if type(ItemPcMenu.__gen3uiOriginalNew)=="function" then
ItemPcMenu.new=function(...)
local self=ItemPcMenu.__gen3uiOriginalNew(...)
if type(self)=="table" then
local enabled=GoldCompat.itemPcPresentationEnabled()
self.isOpaque=enabled and false or ItemPcMenu.__gen3uiOriginalOpaque
self.__gen3uiGoldOverlayKind=enabled and "pc-item" or nil
end
return self
end
end
if type(ItemPcMenu.__gen3uiOriginalUpdate)=="function" then
ItemPcMenu.update=function(self,dt,...)
if GoldCompat.itemPcPresentationEnabled() then
self.isOpaque=false
self.__gen3uiGoldOverlayKind="pc-item"
end
if GoldCompat.itemPcPresentationEnabled()
and self.phase=="menu" and not self.message
and not self.qtyState and not self.confirm then
local input=self.game and self.game.input
local left=input and input:wasPressed("left")
local right=input and input:wasPressed("right")
if left or right then
local count=#(self.entries or {})
if count>0 then
local previous=math.max(1,math.min(count,tonumber(self.index) or 1))
if left then
self.index=(previous>1) and previous-1 or count
else
self.index=(previous<count) and previous+1 or 1
end
end
return
end
end
return callOriginal(ItemPcMenu.__gen3uiOriginalUpdate,self,dt,...)
end
end
ItemPcMenu.draw=function(self,...)
if GoldCompat.itemPcPresentationEnabled() then
self.isOpaque=false
self.__gen3uiGoldOverlayKind="pc-item"
return
end
self.isOpaque=ItemPcMenu.__gen3uiOriginalOpaque
self.__gen3uiGoldOverlayKind=nil
return callOriginal(ItemPcMenu.__gen3uiOriginalDraw,self,...)
end
ItemPcMenu.drawWidescreen=function(self,winW,winH)
if GoldCompat.itemPcPresentationEnabled() then
self.isOpaque=false
self.__gen3uiGoldOverlayKind="pc-item"
return
end
self.isOpaque=ItemPcMenu.__gen3uiOriginalOpaque
self.__gen3uiGoldOverlayKind=nil
return callOriginal(ItemPcMenu.__gen3uiOriginalDrawWidescreen,self,winW,winH)
end
end

GoldCompat.serviceUiInstalled=true
end

function GoldCompat.countTruthy(t)
local n=0
for _,v in pairs(t or {}) do if v then n=n+1 end end
return n
end

function GoldCompat.goldOptionValue(menu,row)
if type(row)~="table" then return "" end
local options=menu and menu.options
if type(options)~="table" then
local game=menu and menu.game
options=(game and game.save and game.save.options)
or (game and game.options) or {}
end
if row.frame then return "TYPE "..tostring(options.frame or 1) end
if row.text then
local ok,v=pcall(row.text,options)
if ok then return tostring(v) end
end
if row.values then
local v=options[row.key]
return tostring((row.display and row.display[v]) or v or "")
end
if type(row.value)=="function" then
local ok,v=pcall(row.value,menu and menu.game)
if ok then return tostring(v) end
end
return ""
end

function GoldCompat.optionsPresentationRows(menu)
local rows=nil
if menu and type(menu.visible)=="function" then
local ok,value=pcall(menu.visible,menu)
if ok and type(value)=="table" then rows=value end
end
if type(rows)~="table" and menu and type(menu.view)=="table" then
rows=menu.view
end
if type(rows)~="table" then rows=(menu and menu.rows) or {} end

local out={}
local hasBack=false
for i,row in ipairs(rows) do
out[i]=row
if type(row)=="table" and
(row.cancel==true or row.id=="cancel" or row.__gen3uiSyntheticBack) then
hasBack=true
end
end
if not hasBack then
out[#out+1]={
id="__gen3ui_back",
label="BACK",
cancel=true,
__gen3uiSyntheticBack=true,
}
end
return out
end

function GoldCompat.trainerPortraitShader()
if GoldCompat.__trainerPortraitShader~=nil then
return GoldCompat.__trainerPortraitShader or nil
end
local ok,shader=pcall(love.graphics.newShader,[[
    vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
      vec4 px=Texel(tex,tc)*color;
      if (px.r>0.965 && px.g>0.965 && px.b>0.965) px.a=0.0;
      if (px.b>0.80 && px.b>px.r*1.35 && px.b>px.g*1.25) px.a=0.0;
      return px;
    }
  ]])
GoldCompat.__trainerPortraitShader=ok and shader or false
return GoldCompat.__trainerPortraitShader or nil
end

function GoldCompat.drawNativeTrainerCanvas(card,forcedPage)
local G=love.graphics
local canvasKey=forcedPage and ("page"..tostring(forcedPage)) or "current"
card.__gen3uiNativeCanvases=card.__gen3uiNativeCanvases or {}
if not card.__gen3uiNativeCanvases[canvasKey] then
local ok,c=pcall(G.newCanvas,160,144)
if ok then
card.__gen3uiNativeCanvases[canvasKey]=c
if c.setFilter then pcall(c.setFilter,c,"nearest","nearest") end
end
end
local canvas=card.__gen3uiNativeCanvases[canvasKey]
if not canvas then return nil end

local old=G.getCanvas()
G.push("all")
G.setCanvas(canvas)
G.clear(1,1,1,1)
G.origin()
local Trainer=require("src.ui.gen2.TrainerCard")
local savedPage=card.page
if forcedPage then card.page=forcedPage end
if Trainer.__gen3uiOriginalDrawPanel then
pcall(Trainer.__gen3uiOriginalDrawPanel,card)
end
card.page=savedPage
G.setCanvas(old)
G.pop()
return canvas
end

-- Every settings list is the one panel the start menu's own options use.
function GoldCompat.drawSettingsList(game,title,rows,index,footer)
local count=#rows
if count==0 then return end
index=math.max(1,math.min(count,tonumber(index) or 1))
local visible=math.min(7,count)
GoldCompat.sharedMenus().start(game,{__gen3uiUISettings=true,title=title,items=rows,index=index,
maxVisible=visible,scroll=math.max(0,math.min(index-4,count-visible)),footer=footer})
end

function GoldCompat.drawGoldUISettings(state)
local rows={}
for i,row in ipairs(state.rows or {}) do
rows[i]={label=tostring(row.label or row.name or ""),value=tostring(DexUI.optionDisplay(row) or "")}
end
GoldCompat.drawSettingsList(state.game,"UI OPTIONS",rows,state.index,"A: CHANGE   B: BACK")
end

screenFeatureEnabled=function(key)
return featureEnabled(key)
end

goldScreenEnabled=function(key)
return GoldCompat.generation=="gen2" and screenFeatureEnabled(key)
end

callOriginal=function(method,self,...)
if type(method)=="function" then
return method(self,...)
end
end

function GoldCompat.drawGen1OptionsHanging(menu)
local rows={}
for i,row in ipairs(GoldCompat.optionsPresentationRows(menu)) do
local back=row.cancel==true or row.id=="cancel"
local label=type(row.label)=="function" and row.label() or row.label
rows[i]={label=back and "BACK" or tostring(label or ""),
value=back and "" or tostring(GoldCompat.goldOptionValue(menu,row) or "")}
end
-- A group's page takes the name of the row that opened it.
local title="OPTION"
local states=menu.sub and menu.game.stack.states or {}
for i=2,#states do
if states[i]==menu then
local parent=states[i-1]
local opener=(parent.view or parent.rows or {})[parent.index or 0]
if opener and opener.group then title=tostring(opener.label) end
end
end
GoldCompat.drawSettingsList(menu.game,title,rows,menu.index,"LEFT / RIGHT: CHANGE   A: SELECT   B: BACK")
end

function GoldCompat.drawGen1ModManagerHanging(manager)
local G=love.graphics
G.push("all");G.origin();G.setScissor();G.setShader()
local ok,err=pcall(modRef.exports.modManagerView.draw,manager,G.getDimensions())
G.pop()
if not ok then error(err,0) end
end

function GoldCompat.trainerMetric(root,...)
for i=1,select("#",...) do
local value=root
for key in tostring(select(i,...)):gmatch("[^.]+") do
value=type(value)=="table" and value[key] or nil
if value==nil then break end
end
value=tonumber(value)
if value then return math.max(0,math.floor(value)) end
end
return nil
end

function GoldCompat.trainerCareer(card,gen2)
local game=card and card.game
local save=(card and (card.save or (game and game.save))) or {}
local player=save.player or {}
local dex=save.pokedex or {}
local ownedDex=dex.caught or dex.owned or {}
local caught=gen2 and card and card.caughtCount and card:caughtCount()
or GoldCompat.countTruthy(ownedDex)
local badges=gen2 and GoldCompat.trainerBadgeCount(player.badges) or 0
if not gen2 then
pcall(function()
badges=require("src.inventory.Badges").count(game.data,save)
end)
end
save.colosseumUI=save.colosseumUI or {}
save.colosseumUI.records=save.colosseumUI.records or {}
local records=save.colosseumUI.records
records.battlesWon=tonumber(records.battlesWon) or 0
records.pokemonFainted=tonumber(records.pokemonFainted) or 0
if records.trackedFrom==nil then
local t=save.playTime
records.trackedFrom=type(t)=="table"
and ((tonumber(t.hours) or 0)*3600+(tonumber(t.minutes) or 0)*60)
or (tonumber(t) or 0)
end
local fainted=GoldCompat.trainerMetric(save,
"colosseumUI.records.pokemonFainted",
"stats.pokemonFainted","battleStats.pokemonFainted",
"records.pokemonFainted","player.pokemonFainted",
"player.faints")
local hall=save.hallOfFame
local league=GoldCompat.trainerMetric(save,"hallOfFame.count",
"stats.leagueClears","records.leagueClears","player.leagueClears",
"colosseumUI.records.leagueClears")
if league==nil and type(hall)=="table" and #hall>0 then league=#hall end
return {
save=save,player=player,caught=caught or 0,badges=badges,
wins=GoldCompat.trainerMetric(save,"colosseumUI.records.battlesWon",
"stats.battlesWon",
"stats.battleWins","battleStats.wins","records.battlesWon",
"player.battlesWon","player.battleWins"),
fainted=fainted,
league=league or 0,
trackedFrom=records.trackedFrom,
}
end

function GoldCompat.resolvedTrainerCardPic(card)
if not card then return nil end
if card.__colosseumResolvedPlayerPic~=nil then
return card.__colosseumResolvedPlayerPic or nil
end

local game=card.game
local ok,img,trueColor=pcall(function()
local Sprites=require("src.pokemon.Sprites")
local Assets=require("src.render.Assets")
local player=game and game.save and game.save.player or {}
local path,isTrueColor=Sprites.playerPath(game.data,"front",{
kind="trainer_card",gender=player.gender or player.sex,
})
local image=path and Assets.image(path) or nil
if image and image.setFilter then pcall(image.setFilter,image,"nearest","nearest") end
return image,isTrueColor and true or false
end)
if ok and img then
card.__colosseumResolvedPlayerPic=img
card.__colosseumResolvedPlayerPicTrueColor=trueColor
return img
end

local direct=card.customPic or card.playerPic
card.__colosseumResolvedPlayerPic=
(direct and type(direct.getDimensions)=="function") and direct or false
card.__colosseumResolvedPlayerPicTrueColor=card.picTrueColor==true
return card.__colosseumResolvedPlayerPic or nil
end

function GoldCompat.goldTrainerPortraitShader()
if GoldCompat.__goldTrainerPortraitShader~=nil then
return GoldCompat.__goldTrainerPortraitShader or nil
end
local ok,shader=pcall(love.graphics.newShader,[[
    extern vec3 lightTone;
    extern vec3 midTone;
    extern vec3 darkTone;
    vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
      vec4 px=Texel(tex,tc);
      // Gold's trainer-card sheet is four opaque grayscale shades. The white
      // shade doubles as the portrait matte, so discard it before palette
      // mapping instead of carrying the card's dotted backing into our UI.
      if (px.r>0.94) return vec4(0.0);
      vec3 mapped=px.r>0.50 ? lightTone : (px.r>0.17 ? midTone : darkTone);
      return vec4(mapped,px.a)*color;
    }
  ]])
GoldCompat.__goldTrainerPortraitShader=ok and shader or false
return GoldCompat.__goldTrainerPortraitShader or nil
end

function GoldCompat.drawGoldTrainerPortraitTiles(card,ox,oy,sc,x,y,w,h)
local sheet=card and card.card
local image=sheet and sheet.image and sheet:image()
local shader=GoldCompat.goldTrainerPortraitShader()
if not (image and shader and sheet.quad) then return false end

local colors=card.palette and card:palette(1) or nil
local okPalette,GbcPalette=pcall(require,"src.render.GbcPalette")
local function tone(index,fallback)
local value
if okPalette and GbcPalette and type(GbcPalette.color)=="function" then
local ok,v=pcall(GbcPalette.color,colors,index)
if ok then value=v end
end
value=value or fallback
local r,g,b=tonumber(value[1]) or 0,tonumber(value[2]) or 0,
tonumber(value[3]) or 0
if math.max(r,g,b)>1 then r,g,b=r/255,g/255,b/255 end
return {r,g,b}
end
pcall(shader.send,shader,"lightTone",tone(2,{218,154,112}))
pcall(shader.send,shader,"midTone",tone(3,{126,76,62}))
pcall(shader.send,shader,"darkTone",tone(4,{15,20,18}))

local scale=math.min(w*0.94/40,h*0.94/56)*sc
local dx=ox+(x+w*0.5)*sc-20*scale
local dy=oy+(y+h*0.97)*sc-56*scale
local G=love.graphics
G.push("all"); G.origin(); G.setColor(1,1,1,1); G.setShader(shader)
for index=0,34 do
local quad=sheet:quad(index)
if quad then
local col=index%5
local row=math.floor(index/5)
G.draw(image,quad,dx+col*8*scale,dy+row*8*scale,0,scale,scale)
end
end
G.setShader(); G.pop()
return true
end

-- A Game Boy trainer picture is grey until the game's own player palette is on it.
function GoldCompat.withPlayerColors(card,gen2,draw)
local game=card.game
if card.__colosseumResolvedPlayerPicTrueColor or not (game and game.data) then return draw() end
if gen2 then
local okP,Palettes=pcall(require,"src.world.gen2.Palettes")
local okG,GbcPalette=pcall(require,"src.render.GbcPalette")
local player=game.save and game.save.player or {}
local ok,colors=false,nil
if okP and okG and GbcPalette.available() then
ok,colors=pcall(Palettes.trainerColors,game.data.gen2Palettes,player.gender=="female" and "FALKNER" or "CAL")
end
if ok and colors then return GbcPalette.with(colors,draw) end
return draw()
end
local FX=require("src.render.PaletteFX")
local ok,zones=pcall(FX.wholeNamed,game.data,"MEWMON")
local colors=ok and zones and zones[1] and zones[1].colors
local shader=colors and FX.shader()
if not shader then return draw() end
love.graphics.setShader(shader);FX.sendColors(shader,colors);draw();love.graphics.setShader()
end

function GoldCompat.drawColosseumTrainerPortrait(card,gen2,ox,oy,sc,x,y,w,h)
local G=love.graphics

local resolvedPic=GoldCompat.resolvedTrainerCardPic(card)
if resolvedPic and type(resolvedPic.getDimensions)=="function" then
local cleaned,meta=GoldCompat.prepareCleanResolvedPortrait(resolvedPic,{
trueColor=card.__colosseumResolvedPlayerPicTrueColor==true,
})
resolvedPic=cleaned or resolvedPic
G.push("all"); G.origin(); G.setColor(1,1,1,1)
local iw,ih=resolvedPic:getDimensions()
local x0,y0,x1,y1=0,0,iw-1,ih-1
if meta and meta.x0 and meta.x1 and meta.y0 and meta.y1 then
x0,y0,x1,y1=meta.x0,meta.y0,meta.x1,meta.y1
end
local vw,vh=math.max(1,x1-x0+1),math.max(1,y1-y0+1)
local scale=math.min(w*0.94*sc/vw,h*0.94*sc/vh)
local dx=ox+(x+w*0.5)*sc-(x0+x1+1)*0.5*scale
local dy=oy+(y+h*0.97)*sc-(y1+1)*scale
GoldCompat.withPlayerColors(card,gen2,function() G.draw(resolvedPic,dx,dy,0,scale,scale) end)
if card.__colosseumResolvedPlayerPicTrueColor then pcall(function()
require("src.render.PaletteFX").markTrueColor(dx,dy,iw*scale,ih*scale)
end) end
G.pop()
elseif gen2 then
if GoldCompat.drawGoldTrainerPortraitTiles(card,ox,oy,sc,x,y,w,h) then
return
end
local canvas=GoldCompat.drawNativeTrainerCanvas(card)
if not canvas then return end
G.push("all"); G.origin(); G.setColor(1,1,1,1)
local q=G.newQuad(108,5,48,62,160,144)
local shader=GoldCompat.trainerPortraitShader()
if shader then G.setShader(shader) end
G.draw(canvas,q,ox+x*sc,oy+y*sc,0,w*sc/48,h*sc/62)
G.setShader(); G.pop()
end
end

function GoldCompat.trainerBadgeOwned(set,index,name)
if type(set)=="number" then
return math.floor(set/(2^(index-1)))%2==1
end
if type(set)~="table" then return false end
local key=tostring(name or "")
local compact=key:lower():gsub("[^%w]","")
local value=set[index] or set[key] or set[key:upper()] or set[key:lower()]
or set[compact]
return value~=nil and value~=false and value~=0
end

function GoldCompat.trainerBadgeCount(set)
if type(set)=="number" then
local count=0
for i=1,16 do
if math.floor(set/(2^(i-1)))%2==1 then count=count+1 end
end
return count
end
return type(set)=="table" and GoldCompat.countTruthy(set) or 0
end

function GoldCompat.drawTrainerBadgeMedal(cx,cy,r,owned,color)
local G=love.graphics
local c=color or {0.50,0.70,0.55}
G.setColor(0.01,0.03,0.02,0.92)
G.circle("fill",cx+1,cy+1,r+1)
G.setColor(owned and {c[1],c[2],c[3],1} or {0.12,0.19,0.16,0.95})
G.circle("fill",cx,cy,r)
G.setColor(owned and {0.85,1.00,0.86,0.95} or {0.28,0.39,0.33,0.85})
G.setLineWidth(1)
G.circle("line",cx,cy,r)
G.circle("line",cx,cy,math.max(1,r-2))
end

GoldCompat.GEN2_JOHTO_BADGE_OAM_ORDER=GoldCompat.GEN2_JOHTO_BADGE_OAM_ORDER or {
"ZEPHYR","HIVE","PLAIN","FOG","MINERAL","STORM","GLACIER","RISING",
}
GoldCompat.GEN2_JOHTO_BADGE_DISPLAY=GoldCompat.GEN2_JOHTO_BADGE_DISPLAY or {
"ZEPHYR","HIVE","PLAIN","FOG","STORM","MINERAL","GLACIER","RISING",
}
GoldCompat.GEN2_KANTO_BADGE_DISPLAY=GoldCompat.GEN2_KANTO_BADGE_DISPLAY or {
"BOULDER","CASCADE","THUNDER","RAINBOW","SOUL","MARSH","VOLCANO","EARTH",
}

function GoldCompat.drawJohtoBadgeRender(card,name,x,y,size,owned)
local list=card and card.gfx and card.gfx.badgeOam
local sheet=card and card.badges
if not (list and sheet and sheet.available and sheet:available()) then return false end
local obj
for i,badgeName in ipairs(GoldCompat.GEN2_JOHTO_BADGE_OAM_ORDER) do
if badgeName==name then obj=list[i]; break end
end
if not (obj and obj.frames) then return false end
local frame=math.floor((tonumber(card.frames) or 0)/8)%8
local tile=obj.frames[frame+1] or obj.frames[1]
if tile==nil then return false end
local flip=tile>=0x80
local base=flip and (tile-0x80) or tile
local sx=flip and -1 or 1
local scale=(size or 12)/16
local G=love.graphics
local function body()
G.setColor(owned and {1,1,1,1} or {0.30,0.36,0.33,0.48})
for _,cell in ipairs({{0,0,0},{1,0,1},{0,1,2},{1,1,3}}) do
local quad=sheet:quad(base+cell[3])
if quad then
local px=(flip and (1-cell[1]) or cell[1])*8
G.draw(sheet:image(),quad,
x+(px+(flip and 8 or 0))*scale,y+cell[2]*8*scale,0,sx*scale,scale)
end
end
end
local okPal,GbcPalette=pcall(require,"src.render.GbcPalette")
if card.gfx.badgePalette and okPal and GbcPalette
and GbcPalette.available and GbcPalette.available() then
local ok=pcall(GbcPalette.with,card.gfx.badgePalette,body)
if ok then return true end
end
body()
return true
end

function GoldCompat.drawKantoBadgeGlyph(index,x,y,size,owned,locked)
local G=love.graphics
local s=size or 12
local cx,cy=x+s*0.5,y+s*0.5
local alpha=locked and 0.28 or (owned and 1 or 0.48)
local colors={
{0.63,0.56,0.45},{0.30,0.72,0.96},{0.96,0.82,0.20},{0.76,0.42,0.92},
{0.88,0.35,0.55},{0.75,0.46,0.78},{0.96,0.42,0.18},{0.28,0.72,0.42},
}
local c=colors[index] or {0.72,0.78,0.72}
if locked then c={0.30,0.38,0.34} end
G.setColor(c[1],c[2],c[3],alpha)
G.setLineWidth(math.max(1,s*0.08))
if index==1 then
G.polygon("fill",cx-s*.27,cy-s*.18,cx-s*.08,cy-s*.32,cx+s*.22,cy-s*.22,
cx+s*.31,cy+s*.05,cx+s*.10,cy+s*.29,cx-s*.22,cy+s*.22,cx-s*.31,cy)
elseif index==2 then
G.polygon("fill",cx,cy-s*.35,cx+s*.25,cy,cx+s*.18,cy+s*.25,
cx,cy+s*.34,cx-s*.18,cy+s*.25,cx-s*.25,cy)
elseif index==3 then
G.polygon("fill",cx+s*.02,cy-s*.36,cx-s*.24,cy+s*.02,cx-s*.03,cy+s*.02,
cx-s*.13,cy+s*.36,cx+s*.28,cy-s*.08,cx+s*.06,cy-s*.08)
elseif index==4 then
G.circle("line",cx,cy,s*.31); G.circle("line",cx,cy,s*.21); G.circle("fill",cx,cy,s*.08)
elseif index==5 then
G.circle("fill",cx-s*.13,cy-s*.08,s*.15); G.circle("fill",cx+s*.13,cy-s*.08,s*.15)
G.polygon("fill",cx-s*.27,cy-s*.05,cx+s*.27,cy-s*.05,cx,cy+s*.34)
elseif index==6 then
G.ellipse("line",cx,cy,s*.34,s*.23); G.circle("fill",cx,cy,s*.09); G.circle("line",cx,cy,s*.17)
elseif index==7 then
G.polygon("fill",cx,cy-s*.36,cx+s*.11,cy-s*.08,cx+s*.27,cy+s*.06,
cx+s*.15,cy+s*.30,cx-s*.18,cy+s*.30,cx-s*.28,cy+s*.05,cx-s*.08,cy-s*.10)
else
G.polygon("fill",cx,cy-s*.35,cx+s*.29,cy-s*.10,cx+s*.22,cy+s*.24,
cx,cy+s*.34,cx-s*.22,cy+s*.24,cx-s*.29,cy-s*.10)
G.setColor(0.82,1.00,0.84,alpha*.75); G.line(cx,cy-s*.30,cx,cy+s*.28)
end
G.setColor(0.02,0.07,0.05,math.min(0.95,alpha+0.25))
G.rectangle("line",x+s*.06,y+s*.06,s*.88,s*.88,1.5,1.5)
end

function GoldCompat.drawKantoBadgeRender(card,index,x,y,size,owned,locked)
local img=type(card)=="table" and type(card.badges)=="table" and card.badges.img
if not img then
GoldCompat.drawKantoBadgeGlyph(index,x,y,size,owned,locked)
return true
end
local iw,ih=img:getDimensions()
local sy=16+(math.max(1,math.min(8,index))-1)*32
if sy+16>ih then
GoldCompat.drawKantoBadgeGlyph(index,x,y,size,owned,locked)
return true
end
local q=love.graphics.newQuad(0,sy,16,16,iw,ih)
local scale=(size or 12)/16
local G=love.graphics
if locked then
G.setColor(0.24,0.32,0.29,0.30)
elseif owned then
G.setColor(0.96,0.96,0.88,1)
else
G.setColor(0.36,0.44,0.40,0.48)
end
G.draw(img,q,x,y,0,scale,scale)
return true
end

GoldCompat.GEN1_BADGES={"BOULDER","CASCADE","THUNDER","RAINBOW","SOUL","MARSH","VOLCANO","EARTH"}
function GoldCompat.trainerBadgeGroups(card,gen2,career)
local groups={}
local function group(title,names,ownedAt,paint,count)
local cells={}
for i,name in ipairs(names) do
local owned=ownedAt(i,name)
cells[i]={owned=owned,label=name,always=true,draw=function(c,x,y,w,h)
local px,py,pw,ph=c.rect(x,y,w,h);local size=math.min(pw,ph)
love.graphics.push("all")
paint(i,name,px+(pw-size)/2,py+(ph-size)/2,size,owned)
love.graphics.pop()
end}
end
groups[#groups+1]={title=title,count=count,cells=cells}
end
local player=career.player
if gen2 then
local johto,kanto=player.badges or {},player.kantoBadges or {}
local function medal(x,y,size,owned,color)
GoldCompat.drawTrainerBadgeMedal(x+size/2,y+size/2,size*.4,owned,color)
end
group("JOHTO BADGES",GoldCompat.GEN2_JOHTO_BADGE_DISPLAY,
function(i,name) return GoldCompat.trainerBadgeOwned(johto,i,name) end,
function(i,name,x,y,size,owned)
if not GoldCompat.drawJohtoBadgeRender(card,name,x,y,size,owned) then medal(x,y,size,owned,{0.30,0.85,0.52}) end
end,GoldCompat.trainerBadgeCount(johto).." / 8")
local kantoCount=GoldCompat.trainerBadgeCount(kanto)
local locked=not ((career.save.flags or {}).HALL_OF_FAME==true or kantoCount>0)
group("KANTO BADGES",GoldCompat.GEN2_KANTO_BADGE_DISPLAY,
function(i,name) return GoldCompat.trainerBadgeOwned(kanto,i,name) end,
function(i,_,x,y,size,owned) GoldCompat.drawKantoBadgeRender(card,i,x,y,size,owned,locked) end,
locked and "LOCKED" or kantoCount.." / 8")
return groups
end
local ok,Badges=pcall(require,"src.inventory.Badges")
local listed,defs=false,{}
if ok then listed,defs=pcall(Badges.list,card.game.data) end
defs=listed and defs or {}
local names={}
for i=1,8 do names[i]=tostring(defs[i] and defs[i].name or GoldCompat.GEN1_BADGES[i]):upper():gsub("%s*BADGE$","") end
local inventory=career.save.inventory or {}
group("KANTO BADGES",names,function(i)
if not defs[i] then return false end
local found,item=pcall(Badges.itemFor,defs[i])
local value=found and inventory[item] or nil
return value~=nil and value~=false and value~=0
end,function(i,_,x,y,size,owned)
local sheet=owned and card.badges or card.faces
local quad=sheet and sheet.quads and sheet.quads[i-1]
if not (sheet and sheet.img and quad) then
return GoldCompat.drawTrainerBadgeMedal(x+size/2,y+size/2,size*.4,owned,{0.82,0.64,0.22})
end
local _,_,qw,qh=quad:getViewport()
love.graphics.setColor(1,1,1,owned and 1 or .55)
love.graphics.draw(sheet.img,quad,x,y,0,size/qw,size/qh)
end,tostring(career.badges).." / 8")
return groups
end
-- The card turns over like Emerald's: A turns it, B closes the front.
function GoldCompat.trainerCardInput(card,key)
local input=card.game and card.game.input
if not input then return false end
local page=tonumber(card[key]) or 1
local turn=input:wasPressed("left") or input:wasPressed("right") or input:wasPressed("up") or input:wasPressed("down")
if page==1 then turn=turn or input:wasPressed("a") else turn=turn or input:wasPressed("b") end
if not turn then return false end
card[key]=page==1 and 2 or 1
pcall(function() require("src.core.Sound").play(card.game.data,"Press_AB") end)
return true
end
function GoldCompat.drawGen1TrainerCardHanging(card) return GoldCompat.recordsView.card(card,false) end
function GoldCompat.drawGen2TrainerCardHanging(card) return GoldCompat.recordsView.card(card,true) end

function GoldCompat.drawGen1LevelUpBox(box)
if not featureEnabled("revampedLevelUpUI") then return false end
local mon=box and box.mon
local game=box and box.game
if not (mon and game and mon.stats) then return false end

local level=tonumber(mon.level) or 1
local def=game.data and game.data.pokemon and game.data.pokemon[mon.species]
local old={}
local okStats,Stats=pcall(require,"src.pokemon.Stats")
if okStats and Stats and type(Stats.calc)=="function" and def then
local ok,v=pcall(Stats.calc,def,math.max(1,level-1),
mon.dvs or {},mon.statExp or {})
if ok and type(v)=="table" then old=v end
end

local name=mon.nickname or (def and def.name) or tostring(mon.species)
local rows={}
for i,row in ipairs({{"HP","hp"},{"ATTACK","attack"},{"DEFENSE","defense"},
{"SPEED","speed"},{"SPECIAL","special"}}) do
local value=tonumber(mon.stats[row[2]]) or 0
rows[i]={label=row[1],value=value,delta=value-(tonumber(old[row[2]]) or value)}
end
return GoldCompat.drawSharedLevelUp({name=name,level=level,rows=rows})
end

function GoldCompat.installGen1ModernScreens()
if GoldCompat.generation~="gen1" or GoldCompat.gen1ModernScreensInstalled then return end

local okOptions,OptionsMenu=pcall(require,"src.ui.OptionsMenu")
if okOptions and type(OptionsMenu)=="table"
and not OptionsMenu.__gen3uiModernPatched then
OptionsMenu.__gen3uiModernPatched=true
OptionsMenu.__gen3uiOriginalNew=OptionsMenu.new
OptionsMenu.__gen3uiOriginalDraw=OptionsMenu.draw
OptionsMenu.__gen3uiOriginalUpdate=OptionsMenu.update
OptionsMenu.__gen3uiOriginalOpaque=OptionsMenu.isOpaque
OptionsMenu.isOpaque=false
if type(OptionsMenu.__gen3uiOriginalNew)=="function" then
OptionsMenu.new=function(...)
local self=OptionsMenu.__gen3uiOriginalNew(...)
if screenFeatureEnabled("revampedOptionsUI") then
self.isOpaque=false
self.__gen3uiHangingOptions=true
State.activeGen1Options=self
else
self.isOpaque=OptionsMenu.__gen3uiOriginalOpaque
self.__gen3uiHangingOptions=nil
end
return self
end
end
if type(OptionsMenu.__gen3uiOriginalUpdate)=="function" then
OptionsMenu.update=function(self,...)
if screenFeatureEnabled("revampedOptionsUI") then
self.isOpaque=false
self.__gen3uiHangingOptions=true
end
return callOriginal(OptionsMenu.__gen3uiOriginalUpdate,self,...)
end
end

OptionsMenu.draw=function(self,...)
if screenFeatureEnabled("revampedOptionsUI") then
self.__gen3uiHangingOptions=true
self.isOpaque=false
State.activeGen1Options=self
return
end
self.isOpaque=OptionsMenu.__gen3uiOriginalOpaque
self.__gen3uiHangingOptions=nil
State.activeGen1Options=nil
return callOriginal(OptionsMenu.__gen3uiOriginalDraw,self,...)
end
end

local okManager,ManagerState=pcall(require,"src.mods.ManagerState")
if okManager and type(ManagerState)=="table"
and not ManagerState.__gen3uiGoldVisualPatched then
ManagerState.__gen3uiGoldVisualPatched=true
ManagerState.__gen3uiOriginalNew=ManagerState.new
ManagerState.__gen3uiOriginalDraw=ManagerState.draw
ManagerState.__gen3uiOriginalOpaque=ManagerState.isOpaque
ManagerState.isOpaque=false
if type(ManagerState.__gen3uiOriginalNew)=="function" then
ManagerState.new=function(...)
local self=ManagerState.__gen3uiOriginalNew(...)
if screenFeatureEnabled("revampedModsUI") then
self.isOpaque=false
self.__gen3uiHangingMods=true
State.activeGen1Mods=self
else
self.isOpaque=ManagerState.__gen3uiOriginalOpaque
self.__gen3uiHangingMods=nil
end
return self
end
end
ManagerState.draw=function(self,...)
if screenFeatureEnabled("revampedModsUI") then
self.__gen3uiHangingMods=true
self.isOpaque=false
State.activeGen1Mods=self
return
end
self.isOpaque=ManagerState.__gen3uiOriginalOpaque
self.__gen3uiHangingMods=nil
State.activeGen1Mods=nil
return callOriginal(ManagerState.__gen3uiOriginalDraw,self,...)
end
end

local okTrainer,TrainerCard=pcall(require,"src.ui.TrainerCard")
if okTrainer and type(TrainerCard)=="table"
and not TrainerCard.__gen3uiModernPatched then
TrainerCard.__gen3uiModernPatched=true
TrainerCard.__gen3uiOriginalNew=TrainerCard.new
TrainerCard.__gen3uiOriginalDraw=TrainerCard.draw
TrainerCard.__gen3uiOriginalUpdate=TrainerCard.update
TrainerCard.__gen3uiOriginalOpaque=TrainerCard.isOpaque

TrainerCard.isOpaque=false
if type(TrainerCard.__gen3uiOriginalNew)=="function" then
TrainerCard.new=function(...)
local self=TrainerCard.__gen3uiOriginalNew(...)
if screenFeatureEnabled("revampedTrainerCardUI") then
self.isOpaque=false
self.__gen3uiHangingTrainer=true
else
self.isOpaque=TrainerCard.__gen3uiOriginalOpaque
self.__gen3uiHangingTrainer=nil
end
return self
end
end
if type(TrainerCard.__gen3uiOriginalUpdate)=="function" then
TrainerCard.update=function(self,...)
if screenFeatureEnabled("revampedTrainerCardUI") then
self.isOpaque=false
self.__gen3uiHangingTrainer=true
if GoldCompat.trainerCardInput(self,"__colosseumPage") then return end
end
return callOriginal(TrainerCard.__gen3uiOriginalUpdate,self,...)
end
end

TrainerCard.draw=function(self,...)
if screenFeatureEnabled("revampedTrainerCardUI") then
self.__gen3uiHangingTrainer=true
self.isOpaque=false
State.activeGen1TrainerCard=self
return
end
self.isOpaque=TrainerCard.__gen3uiOriginalOpaque
self.__gen3uiHangingTrainer=nil
State.activeGen1TrainerCard=nil
return callOriginal(TrainerCard.__gen3uiOriginalDraw,self,...)
end
end

local okBattle,BattleState=pcall(require,"src.battle.BattleState")
local StatBox=okBattle and BattleState and BattleState.StatBox
if StatBox and not StatBox.__gen3uiModernPatched then
StatBox.__gen3uiModernPatched=true
StatBox.__gen3uiOriginalDraw=StatBox.draw
StatBox.__gen3uiOriginalNew=StatBox.new

StatBox.draw=function(self,...)
if screenFeatureEnabled("revampedLevelUpUI") then
self.__gen3uiLevelUpBox=true
State.activeGen1LevelUpBox=self
return
end
if featureEnabled("hideNativeBattleUI") then
self.__gen3uiLevelUpBox=nil
if State.activeGen1LevelUpBox==self then
State.activeGen1LevelUpBox=nil
end
return runDrawInvisible(StatBox.__gen3uiOriginalDraw,self,...)
end
self.__gen3uiLevelUpBox=nil
if State.activeGen1LevelUpBox==self then
State.activeGen1LevelUpBox=nil
end
return callOriginal(StatBox.__gen3uiOriginalDraw,self,...)
end

if type(StatBox.__gen3uiOriginalNew)=="function" then
StatBox.new=function(...)
local box=StatBox.__gen3uiOriginalNew(...)
box.__gen3uiLevelUpBox=true
return box
end
end
end

GoldCompat.gen1ModernScreensInstalled=true
end

function GoldCompat.gen2CustomMenuOwnsFade(id)
id=tostring(id or ""):lower()
if id=="pokemon" then return featureEnabled("colosseumPokemonMenu") end
if id=="pack" then return GoldCompat.bagPresentationEnabled() end
if id=="pokegear" then return goldScreenEnabled("revampedPokegearUI") end
if id=="status" then return goldScreenEnabled("revampedTrainerCardUI") end
if id=="pokedex" then return goldScreenEnabled("revampedPokedex") end
if id=="option" then return goldScreenEnabled("revampedOptionsUI") end
return false
end

function GoldCompat.installGen2MenuFadeCompatibility()
if GoldCompat.generation~="gen2" then return end
local ok,MenuFade=pcall(require,"src.ui.gen2.MenuFade")
if not (ok and type(MenuFade)=="table") or MenuFade.__colosseumUiFadePatched then return end
MenuFade.__colosseumUiFadePatched=true
MenuFade.__colosseumUiOriginalOpenWhite=MenuFade.openWhite
MenuFade.__colosseumUiOriginalCloseWhite=MenuFade.closeWhite

MenuFade.openWhite=function(id,partySize)
if GoldCompat.gen2CustomMenuOwnsFade(id) then return nil end
return MenuFade.__colosseumUiOriginalOpenWhite(id,partySize)
end
MenuFade.closeWhite=function(id)
if GoldCompat.gen2CustomMenuOwnsFade(id) then return nil end
return MenuFade.__colosseumUiOriginalCloseWhite(id)
end
end

function GoldCompat.installCoreMenuUI()
if GoldCompat.generation~="gen2" or GoldCompat.coreMenusInstalled then return end
GoldCompat.installGen2MenuFadeCompatibility()

local okStart,StartMenu=pcall(require,"src.ui.gen2.StartMenu")
if okStart and type(StartMenu)=="table" and not StartMenu.__gen3uiVisualPatched then
StartMenu.__gen3uiVisualPatched=true
StartMenu.__gen3uiOriginalNew=StartMenu.new
StartMenu.__gen3uiOriginalDraw=StartMenu.draw

if type(StartMenu.__gen3uiOriginalNew)=="function" then
StartMenu.new=function(...)
local self=StartMenu.__gen3uiOriginalNew(...)
if featureEnabled("revampedOverworldMenus") then

self.__gen3uiStart=true
State.activeStartMenu=self
end
return self
end
end

StartMenu.draw=function(self,...)
if not featureEnabled("revampedOverworldMenus") then
self.__gen3uiStart=nil
if State.activeStartMenu==self then State.activeStartMenu=nil end
return callOriginal(StartMenu.__gen3uiOriginalDraw,self,...)
end

self.__gen3uiStart=true
GoldCompat.prepareGoldStartMenu(self)
return
end
end

local okSave,SaveMenu=pcall(require,"src.ui.gen2.SaveMenu")
if okSave and type(SaveMenu)=="table" and not SaveMenu.__gen3uiVisualPatched then
SaveMenu.__gen3uiVisualPatched=true
SaveMenu.__gen3uiOriginalNew=SaveMenu.new
SaveMenu.__gen3uiOriginalDraw=SaveMenu.draw
SaveMenu.__gen3uiOriginalDrawWidescreen=SaveMenu.drawWidescreen
SaveMenu.__gen3uiOriginalDrawsWidescreen=SaveMenu.drawsWidescreen
SaveMenu.__gen3uiOriginalWantsFillScale=SaveMenu.wantsFillScale
SaveMenu.__gen3uiOriginalIsOpaque=SaveMenu.isOpaque

SaveMenu.drawsWidescreen=function(self,...)
if goldScreenEnabled("revampedSaveUI") then return false end
return callOriginal(SaveMenu.__gen3uiOriginalDrawsWidescreen,self,...)
end
SaveMenu.wantsFillScale=function(self,...)
if goldScreenEnabled("revampedSaveUI") then return false end
return callOriginal(SaveMenu.__gen3uiOriginalWantsFillScale,self,...)
end
SaveMenu.new=function(...)
local self=SaveMenu.__gen3uiOriginalNew(...)
if goldScreenEnabled("revampedSaveUI") then
self.isOpaque=false
self.__gen3uiGoldOverlayKind="save"

if self.phase~="confirm" and self.phase~="overwrite" then
self.phase="confirm"
self.choice=self.choice or 1
end
else
self.isOpaque=SaveMenu.__gen3uiOriginalIsOpaque
self.__gen3uiGoldOverlayKind=nil
end
return self
end
SaveMenu.draw=function(self,...)
if goldScreenEnabled("revampedSaveUI") then
self.__gen3uiGoldOverlayKind="save"
return
end
self.__gen3uiGoldOverlayKind=nil
return callOriginal(SaveMenu.__gen3uiOriginalDraw,self,...)
end
SaveMenu.drawWidescreen=function(self,...)
if goldScreenEnabled("revampedSaveUI") then
self.__gen3uiGoldOverlayKind="save"
return
end
self.__gen3uiGoldOverlayKind=nil
return callOriginal(SaveMenu.__gen3uiOriginalDrawWidescreen,self,...)
end
end

local okOptions,OptionsMenu=pcall(require,"src.ui.gen2.OptionsMenu")
if okOptions and type(OptionsMenu)=="table"
and not OptionsMenu.__gen3uiVisualPatched then
OptionsMenu.__gen3uiVisualPatched=true
OptionsMenu.__gen3uiOriginalNew=OptionsMenu.new
OptionsMenu.__gen3uiOriginalUpdate=OptionsMenu.update
OptionsMenu.__gen3uiOriginalDraw=OptionsMenu.draw
OptionsMenu.__gen3uiOriginalDrawWidescreen=OptionsMenu.drawWidescreen
OptionsMenu.__gen3uiOriginalDrawsWidescreen=OptionsMenu.drawsWidescreen
OptionsMenu.__gen3uiOriginalWantsFillScale=OptionsMenu.wantsFillScale
OptionsMenu.__gen3uiOriginalOpaque=OptionsMenu.isOpaque

OptionsMenu.isOpaque=false
OptionsMenu.drawsWidescreen=function(self,...)
if goldScreenEnabled("revampedOptionsUI") then return false end
return callOriginal(OptionsMenu.__gen3uiOriginalDrawsWidescreen,self,...)
end
OptionsMenu.wantsFillScale=function(self,...)
if goldScreenEnabled("revampedOptionsUI") then return false end
return callOriginal(OptionsMenu.__gen3uiOriginalWantsFillScale,self,...)
end

if type(OptionsMenu.new)=="function" then
OptionsMenu.new=function(...)
local self=OptionsMenu.__gen3uiOriginalNew(...)
if goldScreenEnabled("revampedOptionsUI") then
self.isOpaque=false
self.__gen3uiGoldOverlayKind="options"
else
self.isOpaque=OptionsMenu.__gen3uiOriginalOpaque
self.__gen3uiGoldOverlayKind=nil
end
return self
end
end

if type(OptionsMenu.__gen3uiOriginalUpdate)=="function" then
OptionsMenu.update=function(self,...)
if goldScreenEnabled("revampedOptionsUI") then
self.isOpaque=false
self.__gen3uiGoldOverlayKind="options"
end
return callOriginal(OptionsMenu.__gen3uiOriginalUpdate,self,...)
end
end

OptionsMenu.draw=function(self,...)
if goldScreenEnabled("revampedOptionsUI") then
self.isOpaque=false
self.__gen3uiGoldOverlayKind="options"
return
end
self.isOpaque=OptionsMenu.__gen3uiOriginalOpaque
self.__gen3uiGoldOverlayKind=nil
return callOriginal(OptionsMenu.__gen3uiOriginalDraw,self,...)
end

OptionsMenu.drawWidescreen=function(self,...)
if goldScreenEnabled("revampedOptionsUI") then
self.isOpaque=false
self.__gen3uiGoldOverlayKind="options"
return
end
self.isOpaque=OptionsMenu.__gen3uiOriginalOpaque
self.__gen3uiGoldOverlayKind=nil
return callOriginal(
OptionsMenu.__gen3uiOriginalDrawWidescreen,self,...)
end
end

local okTrainer,TrainerCard=pcall(require,"src.ui.gen2.TrainerCard")
if okTrainer and type(TrainerCard)=="table"
and not TrainerCard.__gen3uiVisualPatched then
TrainerCard.__gen3uiVisualPatched=true
TrainerCard.__gen3uiOriginalNew=TrainerCard.new
TrainerCard.__gen3uiOriginalDraw=TrainerCard.draw
TrainerCard.__gen3uiOriginalUpdate=TrainerCard.update
TrainerCard.__gen3uiOriginalDrawPanel=TrainerCard.drawPanel
TrainerCard.__gen3uiOriginalDrawWidescreen=TrainerCard.drawWidescreen
TrainerCard.__gen3uiOriginalDrawsWidescreen=TrainerCard.drawsWidescreen
TrainerCard.__gen3uiOriginalWantsFillScale=TrainerCard.wantsFillScale
TrainerCard.__gen3uiOriginalOpaque=TrainerCard.isOpaque

TrainerCard.isOpaque=false
TrainerCard.drawsWidescreen=function(self,...)
if goldScreenEnabled("revampedTrainerCardUI") then return false end
return callOriginal(TrainerCard.__gen3uiOriginalDrawsWidescreen,self,...)
end
TrainerCard.wantsFillScale=function(self,...)
if goldScreenEnabled("revampedTrainerCardUI") then return false end
return callOriginal(TrainerCard.__gen3uiOriginalWantsFillScale,self,...)
end

if type(TrainerCard.__gen3uiOriginalUpdate)=="function" then
TrainerCard.update=function(self,...)
if goldScreenEnabled("revampedTrainerCardUI") then
if GoldCompat.trainerCardInput(self,"page") then return end
end
return callOriginal(TrainerCard.__gen3uiOriginalUpdate,self,...)
end
end

if type(TrainerCard.new)=="function" then
TrainerCard.new=function(...)
local self=TrainerCard.__gen3uiOriginalNew(...)
if goldScreenEnabled("revampedTrainerCardUI") then
self.isOpaque=false
self.__gen3uiGoldOverlayKind="trainer"
else
self.isOpaque=TrainerCard.__gen3uiOriginalOpaque
self.__gen3uiGoldOverlayKind=nil
end
return self
end
end

TrainerCard.draw=function(self,...)
if goldScreenEnabled("revampedTrainerCardUI") then
self.isOpaque=false
self.__gen3uiGoldOverlayKind="trainer"
return
end
self.isOpaque=TrainerCard.__gen3uiOriginalOpaque
self.__gen3uiGoldOverlayKind=nil
return callOriginal(TrainerCard.__gen3uiOriginalDraw,self,...)
end

TrainerCard.drawWidescreen=function(self,...)
if goldScreenEnabled("revampedTrainerCardUI") then
self.isOpaque=false
self.__gen3uiGoldOverlayKind="trainer"
return
end
self.isOpaque=TrainerCard.__gen3uiOriginalOpaque
self.__gen3uiGoldOverlayKind=nil
return callOriginal(
TrainerCard.__gen3uiOriginalDrawWidescreen,self,...)
end
end

local okManager,ManagerState=pcall(require,"src.mods.ManagerState")
if okManager and type(ManagerState)=="table"
and not ManagerState.__gen3uiGoldVisualPatched then
ManagerState.__gen3uiGoldVisualPatched=true
ManagerState.__gen3uiOriginalNew=ManagerState.new
ManagerState.__gen3uiOriginalDraw=ManagerState.draw
ManagerState.__gen3uiOriginalDrawWidescreen=ManagerState.drawWidescreen
ManagerState.__gen3uiOriginalDrawsWidescreen=ManagerState.drawsWidescreen
ManagerState.__gen3uiOriginalWantsFillScale=ManagerState.wantsFillScale
ManagerState.__gen3uiOriginalOpaque=ManagerState.isOpaque

ManagerState.isOpaque=false
ManagerState.drawsWidescreen=function(self,...)
if goldScreenEnabled("revampedModsUI") then return false end
return callOriginal(ManagerState.__gen3uiOriginalDrawsWidescreen,self,...)
end
ManagerState.wantsFillScale=function(self,...)
if goldScreenEnabled("revampedModsUI") then return false end
return callOriginal(ManagerState.__gen3uiOriginalWantsFillScale,self,...)
end

if type(ManagerState.new)=="function" then
ManagerState.new=function(...)
local self=ManagerState.__gen3uiOriginalNew(...)
if goldScreenEnabled("revampedModsUI") then
self.isOpaque=false
self.__gen3uiGoldOverlayKind="mods"
else
self.isOpaque=ManagerState.__gen3uiOriginalOpaque
self.__gen3uiGoldOverlayKind=nil
end
return self
end
end

ManagerState.draw=function(self,...)
if goldScreenEnabled("revampedModsUI") then
self.isOpaque=false
self.__gen3uiGoldOverlayKind="mods"
return
end
self.isOpaque=ManagerState.__gen3uiOriginalOpaque
self.__gen3uiGoldOverlayKind=nil
return callOriginal(ManagerState.__gen3uiOriginalDraw,self,...)
end

ManagerState.drawWidescreen=function(self,...)
if goldScreenEnabled("revampedModsUI") then
self.isOpaque=false
self.__gen3uiGoldOverlayKind="mods"
return
end
self.isOpaque=ManagerState.__gen3uiOriginalOpaque
self.__gen3uiGoldOverlayKind=nil
return callOriginal(
ManagerState.__gen3uiOriginalDrawWidescreen,self,...)
end
end

local okParty,PartyMenu=pcall(require,"src.ui.gen2.PartyMenu")
if okParty and type(PartyMenu)=="table" and not PartyMenu.__gen3uiVisualPatched then
PartyMenu.__gen3uiVisualPatched=true
PartyMenu.__gen3uiOriginalNew=PartyMenu.new
PartyMenu.__gen3uiOriginalUpdate=PartyMenu.update
PartyMenu.__gen3uiOriginalDraw=PartyMenu.draw
PartyMenu.__gen3uiOriginalDrawWidescreen=PartyMenu.drawWidescreen
PartyMenu.__gen3uiOriginalDrawsWidescreen=PartyMenu.drawsWidescreen
PartyMenu.__gen3uiOriginalWantsFillScale=PartyMenu.wantsFillScale
PartyMenu.drawsWidescreen=function(self)
if featureEnabled("colosseumPokemonMenu") then
local inherited=GoldCompat.inheritBattleSurfaceFlag(self,"drawsWidescreen")
if inherited~=nil then return inherited end
return false
end
return callOriginal(PartyMenu.__gen3uiOriginalDrawsWidescreen,self)
end
PartyMenu.wantsFillScale=function(self)
if featureEnabled("colosseumPokemonMenu") then
local inherited=GoldCompat.inheritBattleSurfaceFlag(self,"wantsFillScale")
if inherited~=nil then return inherited end
return false
end
return callOriginal(PartyMenu.__gen3uiOriginalWantsFillScale,self)
end
if type(PartyMenu.new)=="function" then
PartyMenu.new=function(...)
local self=PartyMenu.__gen3uiOriginalNew(...)
if featureEnabled("colosseumPokemonMenu") then
self.isOpaque=false
self.__gen3uiColosseumParty=true

self.__gen3uiGoldOverlayKind="party"
else
self.__gen3uiGoldOverlayKind=nil
end
return self
end
end
PartyMenu.update=function(self,dt)
if featureEnabled("colosseumPokemonMenu") then self.isOpaque=false end
if not featureEnabled("colosseumPokemonMenu") then
return PartyMenu.__gen3uiOriginalUpdate(self,dt)
end

local input=self.game and self.game.input
local party=self.party or {}
if not input or self.submenu or #party<1 then
return PartyMenu.__gen3uiOriginalUpdate(self,dt)
end

local direction=input:wasPressed("left") and "left"
or input:wasPressed("right") and "right"
or input:wasPressed("up") and "up"
or input:wasPressed("down") and "down"
if not direction then
return PartyMenu.__gen3uiOriginalUpdate(self,dt)
end

local pressed=input.pressed or {}
local saved={
left=pressed.left,right=pressed.right,
up=pressed.up,down=pressed.down,
}
pressed.left=nil; pressed.right=nil; pressed.up=nil; pressed.down=nil
local ok,result=pcall(PartyMenu.__gen3uiOriginalUpdate,self,dt)
pressed.left=saved.left; pressed.right=saved.right
pressed.up=saved.up; pressed.down=saved.down
if not ok then error(result) end

self.index=GoldCompat.colosseumPartyGridIndex(
self.index,#party,direction)
if type(self.storeCursor)=="function" then pcall(self.storeCursor,self) end
return result
end
PartyMenu.draw=function(self,...)
if featureEnabled("colosseumPokemonMenu") then
self.isOpaque=false
self.__gen3uiGoldOverlayKind="party"
return
end
self.__gen3uiGoldOverlayKind=nil
return callOriginal(PartyMenu.__gen3uiOriginalDraw,self,...)
end
PartyMenu.drawWidescreen=function(self,winW,winH)
if featureEnabled("colosseumPokemonMenu") then
self.isOpaque=false
self.__gen3uiGoldOverlayKind="party"
GoldCompat.drawBattleWidescreenUnderOverlay(self,winW,winH)
return
end
self.__gen3uiGoldOverlayKind=nil
return callOriginal(PartyMenu.__gen3uiOriginalDrawWidescreen,self,winW,winH)
end
end

local okSummary,SummaryMenu=pcall(require,"src.ui.gen2.SummaryMenu")
if okSummary and type(SummaryMenu)=="table"
and not SummaryMenu.__gen3uiVisualPatched then
SummaryMenu.__gen3uiVisualPatched=true
SummaryMenu.__gen3uiOriginalOpaque=SummaryMenu.isOpaque
SummaryMenu.__gen3uiOriginalNew=SummaryMenu.new
SummaryMenu.isOpaque=false
SummaryMenu.__gen3uiOriginalUpdate=SummaryMenu.update
SummaryMenu.__gen3uiOriginalDraw=SummaryMenu.draw
SummaryMenu.__gen3uiOriginalDrawWidescreen=SummaryMenu.drawWidescreen
SummaryMenu.__gen3uiOriginalDrawsWidescreen=SummaryMenu.drawsWidescreen
SummaryMenu.__gen3uiOriginalWantsFillScale=SummaryMenu.wantsFillScale
SummaryMenu.drawsWidescreen=function(self)
if GoldCompat.pokemonPresentationEnabled() then
local inherited=GoldCompat.inheritBattleSurfaceFlag(self,"drawsWidescreen")
if inherited~=nil then return inherited end
return false
end
return callOriginal(SummaryMenu.__gen3uiOriginalDrawsWidescreen,self)
end
SummaryMenu.wantsFillScale=function(self)
if GoldCompat.pokemonPresentationEnabled() then
local inherited=GoldCompat.inheritBattleSurfaceFlag(self,"wantsFillScale")
if inherited~=nil then return inherited end
return false
end
return callOriginal(SummaryMenu.__gen3uiOriginalWantsFillScale,self)
end
if type(SummaryMenu.__gen3uiOriginalNew)=="function" then
SummaryMenu.new=function(...)
local self=SummaryMenu.__gen3uiOriginalNew(...)
if type(self)=="table" then
local enabled=GoldCompat.pokemonPresentationEnabled()
self.isOpaque=enabled and false or SummaryMenu.__gen3uiOriginalOpaque

self.__gen3uiGoldOverlayKind=enabled and "summary" or nil
end
return self
end
end

SummaryMenu.update=function(self,dt)
if GoldCompat.pokemonPresentationEnabled() then self.isOpaque=false end
local input=self.game and self.game.input
if GoldCompat.pokemonPresentationEnabled() and input
and self.__colosseumMoveManager then
if GoldCompat.moveManagerPresentationEnabled() then
return GoldCompat.updateMoveManager(self,input)
end
self.__colosseumMoveManager=nil
end
if not GoldCompat.pokemonPresentationEnabled() or not input
or not self.mon or self.mon.isEgg or self.moveDetail then
return SummaryMenu.__gen3uiOriginalUpdate(self,dt)
end

if input:wasPressed("b") then
if type(self.close)=="function" then self:close() end
return
elseif input:wasPressed("left") then
if type(self.turnPage)=="function" then self:turnPage(-1) end
self.__colosseumTmPage=1
return
elseif input:wasPressed("right") then
if type(self.turnPage)=="function" then self:turnPage(1) end
self.__colosseumTmPage=1
return
elseif input:wasPressed("up") then
if type(self.switchMon)=="function" then self:switchMon(-1) end
self.__colosseumTmPage=1
return
elseif input:wasPressed("down") then
if type(self.switchMon)=="function" then self:switchMon(1) end
self.__colosseumTmPage=1
return
elseif (input:wasPressed("a") or input:wasPressed("start"))
and self.page==(SummaryMenu.GREEN_PAGE or 2)
and GoldCompat.moveManagerPresentationEnabled() then
GoldCompat.openMoveManager(self)
return
elseif input:wasPressed("select") and self.page==(SummaryMenu.GREEN_PAGE or 2) then
self.__colosseumLearnPage=(tonumber(self.__colosseumLearnPage) or 0)+1
return
elseif input:wasPressed("select") and self.page==3 then
local pages=math.max(1,tonumber(self.__colosseumTmPages) or 1)
self.__colosseumTmPage=((tonumber(self.__colosseumTmPage) or 1)%pages)+1
return
elseif input:wasPressed("a") then
return
end
end

SummaryMenu.draw=function(self,...)
if GoldCompat.pokemonPresentationEnabled() then
self.isOpaque=false
self.__gen3uiGoldOverlayKind="summary"
return
end
self.isOpaque=SummaryMenu.__gen3uiOriginalOpaque
self.__gen3uiGoldOverlayKind=nil
return callOriginal(SummaryMenu.__gen3uiOriginalDraw,self,...)
end
SummaryMenu.drawWidescreen=function(self,winW,winH)
if GoldCompat.pokemonPresentationEnabled() then
self.isOpaque=false
self.__gen3uiGoldOverlayKind="summary"
GoldCompat.drawBattleWidescreenUnderOverlay(self,winW,winH)
return
end
self.isOpaque=SummaryMenu.__gen3uiOriginalOpaque
self.__gen3uiGoldOverlayKind=nil
return callOriginal(SummaryMenu.__gen3uiOriginalDrawWidescreen,self,winW,winH)
end
end

local okDex,PokedexMenu=pcall(require,"src.ui.gen2.PokedexMenu")
if okDex and type(PokedexMenu)=="table" and not PokedexMenu.__gen3uiVisualPatched then
PokedexMenu.__gen3uiVisualPatched=true
PokedexMenu.__gen3uiOriginalOpaque=PokedexMenu.isOpaque
PokedexMenu.isOpaque=false
PokedexMenu.__gen3uiOriginalNew=PokedexMenu.new
PokedexMenu.__gen3uiOriginalUpdate=PokedexMenu.update
PokedexMenu.__gen3uiOriginalDraw=PokedexMenu.draw
PokedexMenu.__gen3uiOriginalDrawPanel=PokedexMenu.drawPanel
PokedexMenu.__gen3uiOriginalDrawWidescreen=PokedexMenu.drawWidescreen
PokedexMenu.__gen3uiOriginalDrawsWidescreen=PokedexMenu.drawsWidescreen
PokedexMenu.__gen3uiOriginalWantsFillScale=PokedexMenu.wantsFillScale
PokedexMenu.drawsWidescreen=function(self)
if goldScreenEnabled("revampedPokedex") then
local inherited=GoldCompat.inheritBattleSurfaceFlag(self,"drawsWidescreen")
if inherited~=nil then return inherited end
return false
end
return callOriginal(PokedexMenu.__gen3uiOriginalDrawsWidescreen,self)
end
PokedexMenu.wantsFillScale=function(self)
if goldScreenEnabled("revampedPokedex") then
local inherited=GoldCompat.inheritBattleSurfaceFlag(self,"wantsFillScale")
if inherited~=nil then return inherited end
return false
end
return callOriginal(PokedexMenu.__gen3uiOriginalWantsFillScale,self)
end

PokedexMenu.update=function(self,dt)
self.__colosseumDexGen2=true
if goldScreenEnabled("revampedPokedex") and DexUI.handleInput(self,2) then return end
return PokedexMenu.__gen3uiOriginalUpdate(self,dt)
end

PokedexMenu.draw=function(self,...)
if goldScreenEnabled("revampedPokedex") then
self.isOpaque=false
self.__gen3uiGoldOverlayKind="pokedex"
self.__gen3uiBattleOverlay=true
return
end
self.isOpaque=PokedexMenu.__gen3uiOriginalOpaque
self.__gen3uiGoldOverlayKind=nil
return callOriginal(PokedexMenu.__gen3uiOriginalDraw,self,...)
end
PokedexMenu.drawWidescreen=function(self,winW,winH)
if goldScreenEnabled("revampedPokedex") then
self.isOpaque=false
self.__gen3uiGoldOverlayKind="pokedex"
if GoldCompat.drawBattleWidescreenUnderOverlay(self,winW,winH) then return end
return
end
self.isOpaque=PokedexMenu.__gen3uiOriginalOpaque
self.__gen3uiGoldOverlayKind=nil
return callOriginal(PokedexMenu.__gen3uiOriginalDrawWidescreen,self,winW,winH)
end

PokedexMenu.new=function(...)
local self=PokedexMenu.__gen3uiOriginalNew(...)
if not goldScreenEnabled("revampedPokedex") then
self.isOpaque=PokedexMenu.__gen3uiOriginalOpaque
return self
end
self.isOpaque=false
self.__gen3uiGoldOverlayKind="pokedex"
self.__gen3uiBattleOverlay=true
local okDex,installed,why=pcall(DexUI.applyColosseumDexGen2,self)
if not okDex or installed~=true then
GoldCompat.uiLog("warn","ColosseumDex Gen II overlay unavailable; native Pokédex retained: "
..tostring(okDex and why or installed))
end
self.draw=function(inst)
inst.isOpaque=false
inst.__gen3uiGoldOverlayKind="pokedex"
end
self.drawWidescreen=function(inst,winW,winH)
inst.isOpaque=false
inst.__gen3uiGoldOverlayKind="pokedex"
GoldCompat.drawBattleWidescreenUnderOverlay(inst,winW,winH)
end
self.update=PokedexMenu.update
self.drawsWidescreen=function(inst)
local inherited=GoldCompat.inheritBattleSurfaceFlag(inst,"drawsWidescreen")
return inherited~=nil and inherited or false
end
self.wantsFillScale=function(inst)
local inherited=GoldCompat.inheritBattleSurfaceFlag(inst,"wantsFillScale")
return inherited~=nil and inherited or false
end
return self
end
end

GoldCompat.coreMenusInstalled=true
end

function GoldCompat.incomingCallerBox(game)
local states=game and game.stack and game.stack.states or {}
for i=#states,1,-1 do
local state=states[i]
if state and (state.gen2CallerBox or state.__colosseumIncomingCall) then
return state
end
end
return nil
end

function GoldCompat.installPokegearUI()
if GoldCompat.generation~="gen2" or GoldCompat.pokegearInstalled then return end
if not GoldCompat.patchFlowClass("src.ui.gen2.Pokegear","pokegear") then return end
GoldCompat.pokegearInstalled=true
local Pokegear=require("src.ui.gen2.Pokegear")
local update=Pokegear.update
-- The clock card joins the others: left wraps to the last card, A steps back.
Pokegear.update=function(self,dt,...)
local card=self.mode=="card" and not self.fly and self.card and self:card()
local input=self.game and self.game.input
if card and card.id=="clock" and input and GoldCompat.flowPresentationEnabled("pokegear") then
if input:wasPressed("left") then self:switchCard("radio","phone","map") return end
if input:wasPressed("a") then self.mode="strip" return end
end
return update(self,dt,...)
end
local okCaller,CallerBox=pcall(require,"src.ui.gen2.CallerBox")
if okCaller and type(CallerBox)=="table" and type(CallerBox.draw)=="function" then
local draw=CallerBox.draw
CallerBox.draw=function(self,...)
self.__colosseumIncomingCall=goldScreenEnabled("revampedPokegearUI") or nil
if not self.__colosseumIncomingCall then return callOriginal(draw,self,...) end
end
end
end

function GoldCompat.buildLevelUpPopup(state,event)
local battle=state and state.battle
local mon=battle and battle.party and event and event.index
and battle.party[event.index]
if not mon then return nil end

local okMon,Mon=pcall(require,"src.battle.gen2.Mon")
local def=state.pokemon and mon.species and state.pokemon[mon.species]
local newStats=mon.stats or {}
local oldStats={}
if okMon and Mon and def and type(Mon.stats)=="function" then
local ok,stats=pcall(Mon.stats,def.baseStats,mon.dvs,
math.max(1,(event.level or mon.level or 1)-1),mon.statExp)
if ok and type(stats)=="table" then oldStats=stats end
end

local function row(label,key)
local now=tonumber(newStats[key]) or 0
local old=tonumber(oldStats[key]) or now
return {label=label,value=now,delta=now-old}
end

return {
mon=mon,
name=mon.nickname or mon.name or mon.species or "POKéMON",
level=event.level or mon.level or 1,
rows={
row("HP","hp"),
row("ATTACK","attack"),
row("DEFENSE","defense"),
row("SP. ATK","specialAttack"),
row("SP. DEF","specialDefense"),
row("SPEED","speed"),
},
}
end

function GoldCompat.drawGoldBattleLevelUp(state)
if not featureEnabled("revampedLevelUpUI") then
if state then state.__gen3uiLevelPopup=nil end
return false
end
local pop=state and state.__gen3uiLevelPopup
if not pop then return false end
return GoldCompat.drawSharedLevelUp(pop)
end

function GoldCompat.enemyBallsRemaining(state)
local party=state and state.battle and state.battle.enemyParty or {}
local n=0
for _,mon in ipairs(party) do
if mon and not mon.isEgg and (mon.hp or 0)>0 then n=n+1 end
end
return n,#party
end

function GoldCompat.cbeBattleOwnership(state)
if not (state and state.battle) then
return {world=false,trainer=false}
end

local cached=rawget(state,"__gen3uiCbeOwnership")
if cached and cached.battle==state.battle and type(cached.live)=="function" then

local ok,own=pcall(cached.live,state.battle)
if ok and type(own)=="table" then
cached.world=own.world==true
cached.trainer=not state.battle.wild and own.trainer==true
end
return cached
elseif cached and cached.battle==state.battle and cached.final==true then
return cached
end

local ownership={battle=state.battle,world=false,trainer=false}
local provider=GoldCompat.findLoadedMod("COLOSSEUM_BATTLE_ENVIRONMENTS")
if provider then
local exports=provider.exports
if type(exports)=="table" then
if type(exports.presentationOwnership)=="function" then
ownership.live=exports.presentationOwnership
local ownOk,own=pcall(ownership.live,state.battle)
if ownOk and type(own)=="table" then
ownership.world=own.world==true
ownership.trainer=not state.battle.wild and own.trainer==true
end
elseif type(exports.status)=="function" then

local statusOk,status=pcall(exports.status)
if statusOk and type(status)=="table" then
local host=status.standaloneHost
local runtime=status.runtime
ownership.world=(type(host)=="table" and host.active==true)
or (type(runtime)=="table" and runtime.active==true)
if not state.battle.wild then
local trainer=status.trainer
ownership.trainer=(type(host)=="table" and host.active==true)
or (type(trainer)=="table" and trainer.active==true)
end
end
ownership.final=true
else
ownership.final=true
end
else
ownership.final=true
end
else
ownership.final=true
end
state.__gen3uiCbeOwnership=ownership
return ownership
end

function GoldCompat.cbeOwnsBattleWorld(state)
return GoldCompat.cbeBattleOwnership(state).world==true
end

function GoldCompat.cbeOwnsEnemyTrainer(state)
if not (state and state.battle and not state.battle.wild) then return false end
return GoldCompat.cbeBattleOwnership(state).trainer==true
end

function GoldCompat.drawGoldTrainerSwitchOverlay(state)

if GoldCompat.cbeOwnsEnemyTrainer(state) then
if state then state.__gen3uiTrainerSwitch=nil end
return false
end
local tr=state and state.__gen3uiTrainerSwitch
if not (tr and state.enemyTrainerImage) then return false end

local G=love.graphics
local ox,oy,sc=finalCanvas()
local frames=12
local phase=math.min(1,(tr.frame or 0)/frames)
local t=(tr.mode=="out") and (1-phase) or phase
t=math.max(0,math.min(1,t))

local img=state.enemyTrainerImage
local iw,ih=img:getDimensions()

local boxX,boxY,boxSize=96,0,56
local scale=1
if type(state.picScale)=="function" then
local ok,value=pcall(state.picScale,state,state.enemyTrainerPath,nil,false)
if ok and tonumber(value) then scale=tonumber(value) end
end

local px=boxX+(boxSize-iw*scale)/2
local py=boxY+(boxSize-ih*scale)

px=px+(1-t)*boxSize

G.push("all")
G.translate(ox,oy)
G.scale(sc,sc)
G.setColor(1,1,1,1)

local drew=false
local okPal,Palettes=pcall(require,"src.world.gen2.Palettes")
local okGbc,GbcPalette=pcall(require,"src.render.GbcPalette")
local colors=okPal and state.palettes and
Palettes.trainerColors(state.palettes,state.enemyTrainerClass) or nil

local function body()
G.draw(img,px,py,0,scale,scale)
end
if colors and okGbc and GbcPalette and GbcPalette.available
and GbcPalette.available() then
local ok=pcall(GbcPalette.with,colors,body)
drew=ok
end
if not drew then body() end

G.pop()
return true
end

function GoldCompat.drawEnemyTrainerPartyIndicator(state)

if not (state and state.battle and not state.battle.wild
and state.enemyTrainerImage and state.showEnemyTrainer
and state.phase=="intro" and not state.__gen3uiTrainerSwitch) then
return false
end

local remaining,total=GoldCompat.enemyBallsRemaining(state)
if total<=0 then return false end

local G=love.graphics
local ox,oy,sc=finalCanvas()
G.push("all")
G.translate(ox,oy)
G.scale(sc,sc)

local ballY=12
local ballX=10
for i=1,total do
local alive=i<=remaining
local cx=ballX+(i-1)*7
local r=2.35

if alive then
G.setColor(0.90,0.18,0.14,1)
G.arc("fill","pie",cx,ballY,r,math.pi,math.pi*2)
G.setColor(0.98,0.98,0.94,1)
G.arc("fill","pie",cx,ballY,r,0,math.pi)
G.setColor(0.08,0.08,0.07,1)
G.setLineWidth(0.7)
G.circle("line",cx,ballY,r)
G.line(cx-r,ballY,cx+r,ballY)
G.setColor(0.98,0.98,0.94,1)
G.circle("fill",cx,ballY,r*0.28)
else
G.setColor(0.38,0.39,0.37,0.52)
G.setLineWidth(0.7)
G.circle("line",cx,ballY,r)
G.line(cx-r,ballY,cx+r,ballY)
end
end

G.pop()
return true
end

function GoldCompat.drawGoldBattleChoice(state)
if not state then return false end
local asking=state.phase=="ask-shift"
or state.phase=="ask-nickname"
or state.phase=="ask-forget"
or state.phase=="stop-learning"
if not asking or (state.messageTimer or 0)>0 then return false end

local index=state.phase=="ask-shift" and (state.shiftIndex or 1)
or state.phase=="ask-nickname" and (state.nicknameIndex or 1)
or (state.forgetChoice or 1)

return GoldCompat.drawSharedChoices({Strings("YES"),Strings("NO")},index)
end

function GoldCompat.installGoldBattlePresentation()
if GoldCompat.generation~="gen2" or goldBattleScrubInstalled then return end
goldBattleScrubInstalled=true

local ok,GoldBattleState=pcall(require,"src.ui.gen2.BattleState")
if not (ok and GoldBattleState and type(GoldBattleState.drawPanel)=="function")
then return end
if GoldBattleState.__gen3uiPanelScrubbed then return end
GoldBattleState.__gen3uiPanelScrubbed=true

local original=GoldBattleState.drawPanel
GoldBattleState.__gen3uiOriginalAdvanceQueue=GoldBattleState.advanceQueue
GoldBattleState.__gen3uiOriginalOfferShiftSwitch=GoldBattleState.offerShiftSwitch
GoldBattleState.__gen3uiOriginalUpdate=GoldBattleState.update

if type(GoldBattleState.drawPic)=="function"
and not GoldBattleState.__gen3uiCbeKoPicScrubbed then
GoldBattleState.__gen3uiCbeKoPicScrubbed=true
GoldBattleState.__gen3uiOriginalDrawPic=GoldBattleState.drawPic
GoldBattleState.drawPic=function(self,mon,back,...)
if not back and GoldCompat.cbeOwnsBattleWorld(self) then

local shown=self.shownMon and self.shownMon.enemy or mon
local shownHp=shown and tonumber(shown.hp)
local fainting=self.faintSlide and self.faintSlide.side=="enemy"
local hidden=self.picHidden and self.picHidden.enemy
if (shownHp and shownHp<=0) or fainting or hidden then return end
end

return GoldBattleState.__gen3uiOriginalDrawPic(
self,GoldCompat.spriteResolutionMon(mon),back,...)
end
end

if type(GoldBattleState.drawStatsBox)=="function"
and not GoldBattleState.__gen3uiStatsScrubbed then
GoldBattleState.__gen3uiStatsScrubbed=true
local originalStatsBox=GoldBattleState.drawStatsBox
GoldBattleState.drawStatsBox=function(self,...)
if GoldCompat.battlePresentationEnabledFor(self)
or featureEnabled("hideNativeBattleUI") then
return runDrawInvisible(originalStatsBox,self,...)
end
return originalStatsBox(self,...)
end
end

GoldBattleState.advanceQueue=function(self,...)

local event=self.queue and self.queue[1]

if event and event.kind=="damage" and event.side=="enemy"
and tonumber(event.hp or 1)<=0
and self.__gen3uiKoExpHold==nil then
self.__gen3uiKoExpHold=self.shownExp or 0
elseif event and event.kind=="experience" then
self.__gen3uiKoExpHold=nil
elseif event and event.kind=="send" and event.side=="enemy" then
self.__gen3uiKoExpHold=nil
end
if self.__gen3uiLevelPopup and (not event or event.kind~="level") then
self.__gen3uiLevelPopup=nil
end
if event and event.kind=="level" and featureEnabled("revampedLevelUpUI") then
self.__gen3uiLevelPopup=GoldCompat.buildLevelUpPopup(self,event)
elseif event and event.kind=="level" then
self.__gen3uiLevelPopup=nil
end
return GoldBattleState.__gen3uiOriginalAdvanceQueue(self,...)
end

GoldBattleState.offerShiftSwitch=function(self,mon,...)

if GoldCompat.cbeOwnsEnemyTrainer(self) then
self.__gen3uiTrainerSwitch=nil
else
self.__gen3uiTrainerSwitch={mode="in",frame=0}
end
return GoldBattleState.__gen3uiOriginalOfferShiftSwitch(self,mon,...)
end

GoldBattleState.update=function(self,...)
if GoldCompat.cbeOwnsEnemyTrainer(self) then
self.__gen3uiTrainerSwitch=nil
end

if self.__gen3uiLevelPopup then
local input=self.game and self.game.input
if input and (input:wasPressed("a") or input:wasPressed("b")) then
self.__gen3uiLevelPopup=nil
self.messageTimer=0

return GoldBattleState.__gen3uiOriginalUpdate(self,...)
end
return
end

local input=self.game and self.game.input
local gridField
local gridCount=4
if GoldCompat.battlePresentationEnabledFor(self) then
if self.phase=="menu" then
gridField="menuIndex"
elseif self.phase=="moves" then
gridField="moveIndex"
local shown=self.shownMon and self.shownMon.player
local live=self.battle and self.battle.player
local moves=(shown and shown.moves) or (live and live.moves) or {}
gridCount=math.max(1,math.min(4,#moves))
elseif self.phase=="choose-forget" then
gridField="forgetIndex"
end
end

if gridField and input then
local direction=input:wasPressed("left") and "left"
or input:wasPressed("right") and "right"
or input:wasPressed("up") and "up"
or input:wasPressed("down") and "down"
if direction and self.phase=="menu" and GoldCompat.battleView
and GoldCompat.battleView.owners[self] and not GoldCompat.resolvedSafariState(self) then
direction=GoldCompat.battleView.AXES[direction]
end
if direction then
local index=math.max(1,math.min(gridCount,tonumber(self[gridField]) or 1))
local nextIndex=index
if self.phase=="choose-forget" then
if direction=="left" or direction=="up" then
nextIndex=index>1 and index-1 or gridCount
else
nextIndex=index<gridCount and index+1 or 1
end
else
local col=(index-1)%2
if direction=="left" and col==1 then
nextIndex=index-1
elseif direction=="right" and col==0 and index+1<=gridCount then
nextIndex=index+1
elseif direction=="up" and index>2 then
nextIndex=index-2
elseif direction=="down" and index+2<=gridCount then
nextIndex=index+2
end
end
self[gridField]=nextIndex

if self.phase=="choose-forget" then
if nextIndex~=index then
pcall(function()
require("src.core.Sound").play(self.game.data,"Press_AB")
end)
end
return
end

local pressed=input.pressed or {}
local saved={left=pressed.left,right=pressed.right,
up=pressed.up,down=pressed.down}
pressed.left=nil; pressed.right=nil
pressed.up=nil; pressed.down=nil
local okUpdate,result=pcall(GoldBattleState.__gen3uiOriginalUpdate,self,...)
pressed.left=saved.left; pressed.right=saved.right
pressed.up=saved.up; pressed.down=saved.down
if not okUpdate then error(result) end
return result
end
end

local before=self.phase
local result=GoldBattleState.__gen3uiOriginalUpdate(self,...)

if self.__gen3uiShiftPicHidden~=nil then
if self.picHidden and self.enemy and self.enemy.mon
and self.phase~="enemy-faint" and self.phase~="enemy-sendout" then
self.picHidden.enemy=false
end
self.__gen3uiShiftPicHidden=nil
end
local tr=self.__gen3uiTrainerSwitch
if tr then
if before=="ask-shift" and self.phase~="ask-shift" and tr.mode=="in" then
tr.mode="out"
tr.frame=0
else
tr.frame=(tr.frame or 0)+1
end
if tr.mode=="out" and tr.frame>=12 then
self.__gen3uiTrainerSwitch=nil
end
end
return result
end

end

local function battleOverlayHook(next,battle)

next(battle)
State.activeBattle=battle
end

local function clearStaleOverworldOwnership(game)
local topNow=topState(game)

local dexActor=GoldCompat.__stadiumUiActors and GoldCompat.__stadiumUiActors.pokedex
local dexCache=GoldCompat.__stadiumUiActorCache and GoldCompat.__stadiumUiActorCache.pokedex
local dexCached=dexCache and dexCache.entries and next(dexCache.entries)~=nil
local dexPending=GoldCompat.__stadiumUiPending and GoldCompat.__stadiumUiPending.pokedex
local summaryActor=GoldCompat.__stadiumUiActors and GoldCompat.__stadiumUiActors.summary
local summaryCache=GoldCompat.__stadiumUiActorCache and GoldCompat.__stadiumUiActorCache.summary
local summaryCached=summaryCache and summaryCache.entries and next(summaryCache.entries)~=nil
local summaryPending=GoldCompat.__stadiumUiPending and GoldCompat.__stadiumUiPending.summary
if summaryActor or summaryCached or summaryPending then
local summaryOwned=false
local stack=game and game.stack and game.stack.states
if type(stack)=="table" then
for _,state in ipairs(stack) do
local flowKind=state and state.__colosseumFlowKind
if state and (state==State.activeParty or state==State.activeTMParty
or state==State.activeItemTargetParty
or state.__gen3uiColosseumParty
or state.__gen3uiGoldOverlayKind=="party"
or state.__gen3uiGoldOverlayKind=="summary"
or flowKind=="evolution" or flowKind=="egg-hatch") then
summaryOwned=true
break
end
end
end
if not summaryOwned and type(GoldCompat.releaseStadiumUiActor)=="function" then
GoldCompat.releaseStadiumUiActor("summary")
end
end

local pcActor=GoldCompat.__stadiumUiActors and GoldCompat.__stadiumUiActors.pc
local pcCache=GoldCompat.__stadiumUiActorCache and GoldCompat.__stadiumUiActorCache.pc
local pcCached=pcCache and pcCache.entries and next(pcCache.entries)~=nil
if pcActor or pcCached then
local pcOwned=false
local stack=game and game.stack and game.stack.states
if type(stack)=="table" then
for _,state in ipairs(stack) do
if isPCOwnedState(state) then
pcOwned=true; break
end
end
end
if not pcOwned and type(GoldCompat.releaseStadiumUiActor)=="function" then
GoldCompat.releaseStadiumUiActor("pc")
end
end

for _,flowSlot in ipairs({{"evolution","evolution"},{"evolution:new","evolution"},{"hatch","egg-hatch"},
{"event","hall-of-fame","pic-box"}}) do
local slotName,flowKind=flowSlot[1],flowSlot[2]
local flowActor=GoldCompat.__stadiumUiActors and GoldCompat.__stadiumUiActors[slotName]
local flowCache=GoldCompat.__stadiumUiActorCache and GoldCompat.__stadiumUiActorCache[slotName]
local flowCached=flowCache and flowCache.entries and next(flowCache.entries)~=nil
if flowActor or flowCached then
local flowOwned=false
local stack=game and game.stack and game.stack.states
if type(stack)=="table" then
for _,state in ipairs(stack) do
local kind=state and state.__colosseumFlowKind
if kind and (kind==flowKind or kind==flowSlot[3])
or slotName=="event" and state and state.__colosseumStarterSpecies then flowOwned=true; break end
end
end
if not flowOwned and type(GoldCompat.releaseStadiumUiActor)=="function" then
GoldCompat.releaseStadiumUiActor(slotName)
end
end
end

if dexActor or dexCached or dexPending then
local dexOwned=false
local stack=game and game.stack and game.stack.states
if type(stack)=="table" then
for _,state in ipairs(stack) do

if state and (state.__gen3uiPokedex or state.__gen3uiPokedexAction
or state.__gen3uiDexEntry or state.__gen3uiGoldOverlayKind=="pokedex"
or isPCOwnedState(state)) then
dexOwned=true
break
end
end
end
if not dexOwned and type(GoldCompat.releaseStadiumUiActor)=="function" then
GoldCompat.releaseStadiumUiActor("pokedex")
end
end
if topNow and not GoldCompat.supportedOverworldMenuState(topNow)
and not topNow.__gen3uiStart
and getmetatable(topNow)~=TextBox
and getmetatable(topNow)~=ChoiceBox
and getmetatable(topNow)~=NamingScreen
and topNow~=State.activeBattle then
State.activeStartMenu=nil
State.activeBagMenu=nil
State.activeBagActionMenu=nil
end
end

function GoldCompat.drawSafariZoneHud(game)
if not GoldCompat.safariPresentationEnabled() then return false end
if not (game and game.save and game.save.safari) then return false end
if battleStateInStack(game) then return false end
local st=game.save.safari
return GoldCompat.fieldView.safari(game,math.max(0,math.floor(tonumber(st.balls) or 0)),
math.max(0,math.floor(tonumber(st.steps) or 0)))
end

function GoldCompat.recoverGen2OverlayOwnership(state)
if GoldCompat.generation~="gen2" or type(state)~="table" then return state end
if state.__gen3uiGoldOverlayKind or state.__gen3uiStart then return state end

local mt=getmetatable(state)
local classes=GoldCompat.__gen2OverlayClassMap
if not classes then
classes={}
local function load(key,name)
local ok,value=pcall(require,name)
if ok and type(value)=="table" then classes[key]=value end
end
load("start","src.ui.gen2.StartMenu")
load("party","src.ui.gen2.PartyMenu")
load("summary","src.ui.gen2.SummaryMenu")
load("pokedex","src.ui.gen2.PokedexMenu")
GoldCompat.__gen2OverlayClassMap=classes
end

if mt==classes.start and featureEnabled("revampedOverworldMenus") then
state.__gen3uiStart=true
state.isOpaque=false
State.activeStartMenu=state
elseif mt==classes.party and featureEnabled("colosseumPokemonMenu") then
state.__gen3uiColosseumParty=true
state.__gen3uiGoldOverlayKind="party"
state.isOpaque=false
elseif mt==classes.summary and GoldCompat.pokemonPresentationEnabled() then
state.__gen3uiGoldOverlayKind="summary"
state.isOpaque=false
elseif mt==classes.pokedex and goldScreenEnabled("revampedPokedex") then
state.__gen3uiGoldOverlayKind="pokedex"
state.__gen3uiBattleOverlay=true
state.isOpaque=false
end
return state
end

function GoldCompat.nativeOverlayRenderHidden(state)
if not state then return false end
local game=state.game or (modRef and modRef.game) or GoldCompat.game
if not game then return false end
local stack=game.stack and game.stack.states
local top=type(stack)=="table" and stack[#stack] or nil
if GoldCompat.serviceView.hides(game,state) then return true end

if state==top then
local kind=state.__gen3uiGoldOverlayKind
if GoldCompat.generation=="gen2" and kind then
local enabled=(kind=="pack" and GoldCompat.bagPresentationEnabled())
or (kind=="party" and featureEnabled("colosseumPokemonMenu"))
or (kind=="summary" and GoldCompat.pokemonPresentationEnabled())
or (kind=="pokedex" and goldScreenEnabled("revampedPokedex"))
or (kind=="options" and goldScreenEnabled("revampedOptionsUI"))
or (kind=="mods" and goldScreenEnabled("revampedModsUI"))
or (kind=="trainer" and goldScreenEnabled("revampedTrainerCardUI"))
or kind=="ui-settings"
if enabled then

if GoldCompat.isBattleWidescreenOverlay(state) then return false end
return true
end
elseif GoldCompat.generation=="gen1" then
if (state.__gen3uiBag or state.__gen3uiBagAction)
and GoldCompat.bagPresentationEnabled() then return true end
if (state.__gen3uiColosseumParty or state.__gen3uiItemTarget
or state.__gen3uiKeepTMBackground or state.__gen3uiPPMovePicker)
and GoldCompat.pokemonPresentationEnabled() then return true end
if state.__gen3uiColosseumSummary
and GoldCompat.pokemonPresentationEnabled() then return true end
end
end

if GoldCompat.generation=="gen1"
and GoldCompat.dialoguePresentationEnabled(state) and state==top then
if GoldCompat.isDialogueTextState(state)
or GoldCompat.isDialogueChoiceState(state,
type(stack)=="table" and stack[#stack-1] or nil) then
return true
end
end

local dialogueTop=top and (GoldCompat.isDialogueTextState(top)
or GoldCompat.isDialogueChoiceState(top,
type(stack)=="table" and stack[#stack-1] or nil))
if dialogueTop then
if state==State.activeParty and GoldCompat.pokemonPresentationEnabled() then
return true
end
if (state.__gen3uiBag or state.__gen3uiBagAction)
and GoldCompat.bagPresentationEnabled() then
return true
end
end
return false
end

function GoldCompat.renderHudUnderlays(mod,game)
clearStaleOverworldOwnership(game)

local foregroundTop=topState(game)

if foregroundTop and foregroundTop.__colosseumFlowKind=="naming"
and GoldCompat.flowPresentationEnabled("naming") then
State.activeDialogueBox=nil
State.activeChoiceBox=nil
clearOverworldMenuState()
clearPokemonUIState()
State.activeBattleMoveLearn=nil
State.activeBattleMoveParty=nil
State.activeBattleStatBox=nil
clearPCUIState()
return false
end

if GoldCompat.namingScreenOwnsForeground(game)
and not (foregroundTop and foregroundTop.__colosseumFlowKind) then
State.activeDialogueBox=nil
State.activeChoiceBox=nil
clearOverworldMenuState()
clearPokemonUIState()
State.activeBattleMoveLearn=nil
State.activeBattleMoveParty=nil
State.activeBattleStatBox=nil
clearPCUIState()
return true
end

if GoldCompat.isGen2Game(game) then
State.activeParty=nil
State.activeTMParty=nil
State.activeItemTargetParty=nil
State.activeMoveLearn=nil
State.activeTMPromptFlow=nil
State.activeBagMenu=nil
State.activeBagActionMenu=nil

local goldTop=topState(game)
if goldTop and (goldTop.__gen3uiGoldOverlayKind
or goldTop.__colosseumFlowKind) then
return false
end
if State.activeStartMenu and uiTopState(game,State.activeStartMenu) then
return false
end

local goldBattle=battleStateInStack(game)
goldBattle=GoldCompat.sourceBattleState(goldBattle) or goldBattle
if goldBattle and goldBattle.phase=="choose-forget"
and goldBattle.pendingLearn
and GoldCompat.pokemonPresentationEnabled() then
local partyState,learnAdapter=makeGoldBattleMovePartyState(game,goldBattle)
if partyState and learnAdapter then
State.activeGoldBattleMoveLearn=learnAdapter
State.activeBattleMoveParty=partyState
local okForget,errForget=pcall(GoldCompat.drawGoldPartyMenu,partyState,
love.graphics.getWidth(),love.graphics.getHeight())
if okForget then return true end
if mod.log then
GoldCompat.uiLog("error","Colosseum Gold choose-forget Party failed: "..
tostring(errForget))
end
end
else
State.activeGoldBattleMoveLearn=nil
if State.activeBattleMoveParty
and State.activeBattleMoveParty.__gen3uiGoldBattleMoveParty then
State.activeBattleMoveParty=nil
end
end

if State.activeDialogueBox or State.activeChoiceBox then
return false
end

local goldMoveLearn=State.activeBattleMoveLearn
local goldMoveTop=topState(game)
if goldMoveLearn and goldMoveTop==goldMoveLearn
and stateExistsInStack(game,goldMoveLearn)
and GoldCompat.pokemonPresentationEnabled() then
if not State.activeBattleMoveParty
or State.activeBattleMoveParty.__moveLearnOwner~=goldMoveLearn then
State.activeBattleMoveParty=makeBattleMovePartyState(game,goldMoveLearn)
if State.activeBattleMoveParty then
State.activeBattleMoveParty.__moveLearnOwner=goldMoveLearn
end
end
if State.activeBattleMoveParty then
local okLearn,errLearn=pcall(drawPartyFinal,game,State.activeBattleMoveParty)
if okLearn then return true end
State.activeBattleMoveParty=nil
if mod.log then
GoldCompat.uiLog("error","Colosseum Gold battle MoveLearn Party failed: "..
tostring(errLearn))
end
end
elseif goldMoveLearn and not stateExistsInStack(game,goldMoveLearn) then
State.activeBattleMoveLearn=nil
State.activeBattleMoveParty=nil
end

local battle=State.activeBattle

if not battle then
local stackedBattle=battleStateInStack(game)
local stackedVisual=GoldCompat.presentBattleState(stackedBattle)
if stackedBattle and GoldCompat.resolvedSafariState(stackedVisual or stackedBattle) then
battle=stackedBattle
State.activeBattle=stackedBattle
end
end
if not GoldCompat.battlePresentationEnabledFor(battle) then
State.activeBattle=nil
return true
end
if not battleInStack(game,battle) or not battleOwnsForeground(game,battle) then
return true
end

GoldCompat.drawSharedBattleHud(game,battle)
return true
end

local pushedBattle=battleStateInStack(game)
local topForBattle=topState(game)

if State.activeBattleMoveLearn
and topForBattle==State.activeBattleMoveLearn
and pushedBattle
and GoldCompat.battlePresentationEnabledFor(pushedBattle)
and GoldCompat.pokemonPresentationEnabled() then
State.activeBattle=pushedBattle

if not State.activeBattleMoveParty then
State.activeBattleMoveParty=makeBattleMovePartyState(game,State.activeBattleMoveLearn)
end

if State.activeBattleMoveParty then
local okParty,errParty=pcall(drawPartyFinal,game,State.activeBattleMoveParty)
if not okParty then
State.activeBattleMoveParty=nil
if mod.log then
GoldCompat.uiLog("error","Gen 3 UI battle MoveLearn Party failed; native fallback: "
..tostring(errParty))
end

else
return true
end
end
elseif State.activeBattleMoveLearn
and not stateExistsInStack(game,State.activeBattleMoveLearn) then
State.activeBattleMoveLearn=nil
State.activeBattleMoveParty=nil
end

if State.activeMoveLearn and not stateExistsInStack(game, State.activeMoveLearn) then
State.activeMoveLearn = nil
end
if State.activeTMPromptFlow and not stateExistsInStack(game, State.activeTMPromptFlow) then
State.activeTMPromptFlow = nil
end

local itemPartyTop=topState(game)
if itemPartyTop
and (itemPartyTop.__gen3uiItemTarget
or itemPartyTop.__gen3uiKeepTMBackground)
and GoldCompat.pokemonPresentationEnabled() then
State.activeItemTargetParty=itemPartyTop
State.activeParty=itemPartyTop
State.activeBagActionMenu=nil
State.activeBagMenu=nil

local okItemParty,errItemParty=pcall(drawPartyFinal,game,itemPartyTop)
if not okItemParty then
if mod.log then
GoldCompat.uiLog("error","Gen 3 UI item-target Party renderer failed: "
..tostring(errItemParty))
end
else
return true
end
elseif State.activeItemTargetParty
and not stateExistsInStack(game,State.activeItemTargetParty) then
State.activeItemTargetParty=nil
end

local bagActionTop=topState(game)
if bagActionTop
and bagActionTop.__gen3uiBagAction
and GoldCompat.bagPresentationEnabled() then
State.activeBagActionMenu=bagActionTop
local bag=bagStateForMenu(game)

if bag then
local okBagBg,errBagBg=pcall(drawBagFinal,game,bag)
if (not okBagBg) and mod.log then
GoldCompat.uiLog("error","Gen 3 UI Bag action background failed: "..tostring(errBagBg))
end

local okAction,errAction=pcall(GoldCompat.drawBagActionFinal,game,bagActionTop)
if (not okAction) and mod.log then
GoldCompat.uiLog("error","Gen 3 UI Bag action overlay failed: "..tostring(errAction))
end
return true
end
elseif State.activeBagActionMenu
and not stateExistsInStack(game,State.activeBagActionMenu) then
State.activeBagActionMenu=nil
end

if State.activeDialogueBox
and GoldCompat.bagPresentationEnabled()
and not (State.activeParty and partyTopState(game,State.activeParty)) then
local bagUnderDialogue = findBagStateInStack(game)
if bagUnderDialogue then
local okBagBg, errBagBg = pcall(drawBagFinal, game, bagUnderDialogue)
if (not okBagBg) and mod.log then
GoldCompat.uiLog("error","Gen 3 UI live Bag underlay failed: "..tostring(errBagBg))
end
end
end

if State.activeTMParty then
local tmBackgroundWanted =
partyShouldRenderBehindTM(game, State.activeTMParty)
or (State.activeTMPromptFlow and stateExistsInStack(game, State.activeTMParty))

if GoldCompat.pokemonPresentationEnabled() and tmBackgroundWanted then
local okTMParty, errTMParty = pcall(drawPartyFinal, game, State.activeTMParty)
if (not okTMParty) and mod.log then
GoldCompat.uiLog("error", "Colosseum UI TM Party background failed: "..tostring(errTMParty))
end
elseif not partyInStack(game, State.activeTMParty) then
State.activeTMParty = nil
end
end

local partyStack=game and game.stack and game.stack.states
local partyTop=type(partyStack)=="table" and partyStack[#partyStack] or nil
local partyUnder=type(partyStack)=="table" and partyStack[#partyStack-1] or nil
if GoldCompat.generation=="gen1" and GoldCompat.isDialogueTextState(partyTop)
and partyUnder and partyUnder.__gen3uiColosseumParty
and not partyUnder.__gen3uiKeepTMBackground
and GoldCompat.pokemonPresentationEnabled() then
State.activeParty=partyUnder
local ok,err=pcall(drawPartyFinal,game,partyUnder)
if not ok and mod.log then GoldCompat.uiLog("error","Colosseum party prompt underlay failed: "..tostring(err)) end
end

if featureEnabled("revampedDialogueBoxes")
and GoldCompat.safariPresentationEnabled() then
pcall(GoldCompat.drawSafariZoneHud,game)
end

return false
end

-- One battle HUD for every generation. If it ever fails, that battle goes back
-- to the game's own screen instead of being left without controls.
function GoldCompat.drawSharedBattleHud(game,battle)
local visual=GoldCompat.presentBattleState(battle)
if not visual then return false end
local UI=GoldCompat.ColosseumUI
local source=GoldCompat.sourceBattleState(visual) or battle
UI.setIconsEnabled(featureEnabled("colosseumIcons"))
local safari=GoldCompat.resolvedSafariState(visual)
local ok,drew=pcall(safari and UI.drawSafari or UI.draw,game,visual,source)
if not ok then
battle.__colosseumRenderFailed=true;source.__colosseumRenderFailed=true
GoldCompat.uiLog("error","battle HUD failed: "..tostring(drew))
return false
end
if drew and GoldCompat.isGen2BattleState(source) then
local okExtra,errExtra=pcall(function()
GoldCompat.drawEnemyTrainerPartyIndicator(source)
GoldCompat.drawGoldTrainerSwitchOverlay(source)
GoldCompat.drawGoldBattleChoice(source)
GoldCompat.drawGoldBattleLevelUp(source)
end)
if not okExtra then GoldCompat.uiLog("error","battle extras failed: "..tostring(errExtra)) end
end
return drew
end
function GoldCompat.guardedChoiceDraw(fn,...)
local g=love.graphics
local depth=type(g.getStackDepth)=="function" and g.getStackDepth() or nil
g.push("all"); g.origin(); g.setScissor()
local ok,result=pcall(fn,...)
if depth then
while g.getStackDepth()>depth do g.pop() end
else
g.pop()
end
return ok,result
end

function GoldCompat.drawChoiceFallback(choice,battle)
local g=love.graphics
local sw,sh=g.getDimensions()
local margin=math.max(4,math.floor(math.min(sw,sh)*0.025))
local size=math.max(8,math.min(24,math.floor(math.min(sw,sh)/32)))
GoldCompat.__choiceFallbackFonts=GoldCompat.__choiceFallbackFonts or {}
local f=GoldCompat.__choiceFallbackFonts[size]
if not f then
local ok,value=pcall(g.newFont,size)
f=ok and value or g.getFont()
GoldCompat.__choiceFallbackFonts[size]=f
end
g.setFont(f)
local row=math.max(size+4,f:getHeight()+4)
local w=math.max(1,math.min(sw-margin*2,math.max(96,size*13)))
local h=row*3+margin*2
local x=math.max(0,sw-margin-w)
local y=math.max(margin,sh-margin-h)
local text=battle and battle.current and battle.current.text
if text then
text=tostring(text):gsub("\v","\n")
local tw=math.max(1,sw-margin*2)
local _,wrapped=f:getWrap(text,math.max(1,tw-margin*2))
local th=math.min(sh*0.45,math.max(row*2,row*#wrapped)+margin*2)
local ty=math.max(0,y-margin-th)
g.setColor(0.015,0.035,0.040,0.98);g.rectangle("fill",margin,ty,tw,th)
g.setColor(1,1,1,1);g.printf(text,margin*2,ty+margin,math.max(1,tw-margin*2),"left")
end
g.setColor(0.015,0.035,0.040,0.98);g.rectangle("fill",x,y,w,h)
for i,label in ipairs({choice.yes or "YES",choice.no or "NO"}) do
local ry=y+margin+(i-1)*row
if (tonumber(choice.index) or 1)==i then
g.setColor(0.18,0.36,0.38,1);g.rectangle("fill",x+4,ry,w-8,row)
end
g.setColor(1,1,1,1);g.printf(label,x+margin,ry,math.max(1,w-margin*2),"left")
end
g.setColor(0.8,0.9,0.9,1)
g.printf("A: CONFIRM   B: NO",x+margin,y+margin+row*2,math.max(1,w-margin*2),"left")
return true
end

function GoldCompat.renderHudDialogueLayer(mod,game)

local stack=game and game.stack and game.stack.states
local top=type(stack)=="table" and stack[#stack] or nil
if State.activeDialogueBox
and not stateExistsInStack(game,State.activeDialogueBox) then
State.activeDialogueBox=nil
end
if State.activeChoiceBox
and not stateExistsInStack(game,State.activeChoiceBox) then
State.activeChoiceBox=nil
end

if State.activeChoiceBox~=top then State.activeChoiceBox=nil end
if State.activeDialogueBox~=top
and not (top and GoldCompat.isDialogueChoiceState(top,stack[#stack-1])
and State.activeDialogueBox==stack[#stack-1]) then
State.activeDialogueBox=nil
end
if top and GoldCompat.dialoguePresentationEnabled(top) then
if GoldCompat.isDialogueTextState(top) then
State.activeDialogueBox=top
elseif GoldCompat.isDialogueChoiceState(top,stack[#stack-1]) then
State.activeChoiceBox=top
local owner=stack[#stack-1]
if GoldCompat.isDialogueTextState(owner) then
State.activeDialogueBox=owner
end
end
end

if not State.activeChoiceBox and GoldCompat.flowPresentationEnabled("naming") then
local topChoice=topState(game)
if topChoice and getmetatable(topChoice)==ChoiceBox then
local states=game and game.stack and game.stack.states
local under=type(states)=="table" and states[#states-1] or nil
if under and under.__colosseumNicknamePrompt then
topChoice.__colosseumNicknameChoice=true
State.activeChoiceBox=topChoice
end
end
end
local drewDialogue = false
if State.activeDialogueBox
and (GoldCompat.dialoguePresentationEnabled(State.activeDialogueBox)
or State.activeDialogueBox.__colosseumStarterChoiceOpen and GoldCompat.starterPresentationEnabled()) then
local box = State.activeDialogueBox
State.activeDialogueBox = nil

local okDialogue, dialogueResult = pcall(GoldCompat.drawDialogueThemeFinal, box)
if not okDialogue or dialogueResult==false then
if mod.log then
GoldCompat.uiLog("error","Gen 3 UI final dialogue overlay failed: "..tostring(dialogueResult))
end

box.__colosseumRenderFailed=true
else
drewDialogue=true
end
else
State.activeDialogueBox = nil
end

if State.activeChoiceBox and (GoldCompat.dialoguePresentationEnabled(State.activeChoiceBox)
or (State.activeChoiceBox.__colosseumStarterSpecies
and GoldCompat.starterPresentationEnabled())
or (State.activeChoiceBox.__colosseumNicknameChoice
and GoldCompat.flowPresentationEnabled("naming"))) then
local choice = State.activeChoiceBox
State.activeChoiceBox = nil

local battleUnderChoice=stack and stack[#stack-1]

if battleUnderChoice~=battleStateInStack(game) then battleUnderChoice=nil end
local promptOK=true
if battleInStack(game,battleUnderChoice)
and battleUnderChoice.phase=="messages"
and battleUnderChoice.current then
local promptLines=GoldCompat.messagePageFullLines(battleUnderChoice) or {}
if #promptLines==0 and battleUnderChoice.current.text then
for line in tostring(battleUnderChoice.current.text):gmatch("[^\n\v]+") do
promptLines[#promptLines+1]=line
end
end
local okPrompt,errPrompt=true,true
if #promptLines>0 then
okPrompt,errPrompt=GoldCompat.guardedChoiceDraw(GoldCompat.ColosseumUI.drawDialogue,promptLines,true,
battleUnderChoice.frame or 0,promptLines)
end
promptOK=okPrompt and errPrompt~=false
if not promptOK and mod.log then
GoldCompat.uiLog("error","Colosseum battle choice prompt failed: "..tostring(errPrompt))
end
end

local okChoice, errChoice = GoldCompat.guardedChoiceDraw(GoldCompat.drawChoiceThemeFinal, choice)
if (not okChoice or errChoice==false) and mod.log then
GoldCompat.uiLog("error","Gen 3 UI final choice overlay failed: "..tostring(errChoice))
end
if not promptOK or not okChoice or errChoice==false then

local okFallback,result=GoldCompat.guardedChoiceDraw(
GoldCompat.drawChoiceFallback,choice,battleUnderChoice)
if not okFallback and mod.log then
GoldCompat.uiLog("error","Colosseum choice fallback failed: "..tostring(result))
end
return okFallback and result~=false
end
return true
else
State.activeChoiceBox = nil
end

if drewDialogue then
return true
end

return false
end

function GoldCompat.renderGoldServiceOverlay(mod,game)
if GoldCompat.generation~="gen2" then return false end
local top=topState(game)
if not top or not top.__gen3uiGoldOverlayKind then return false end

local kind=top.__gen3uiGoldOverlayKind
local ok,err
if kind=="pack" then
if not GoldCompat.bagPresentationEnabled() then return false end
ok,err=pcall(GoldCompat.drawGoldPack,top,
love.graphics.getWidth(),love.graphics.getHeight(),false)
elseif kind=="options" then
if not goldScreenEnabled("revampedOptionsUI") then return false end
ok,err=pcall(GoldCompat.drawGen1OptionsHanging,top)
elseif kind=="mods" then
if not goldScreenEnabled("revampedModsUI") then return false end
ok,err=pcall(GoldCompat.drawGen1ModManagerHanging,top)
elseif kind=="trainer" then
if not goldScreenEnabled("revampedTrainerCardUI") then return false end
ok,err=pcall(GoldCompat.drawGen2TrainerCardHanging,top)
elseif kind=="ui-settings" then
ok,err=pcall(GoldCompat.drawGoldUISettings,top)
elseif kind=="party" then
if not featureEnabled("colosseumPokemonMenu") then return false end
ok,err=pcall(GoldCompat.drawGoldPartyMenu,top,
love.graphics.getWidth(),love.graphics.getHeight())
elseif kind=="summary" then
if not GoldCompat.pokemonPresentationEnabled() then return false end
ok,err=pcall(GoldCompat.drawGoldSummary,top,
love.graphics.getWidth(),love.graphics.getHeight())
elseif kind=="pokedex" then
if not goldScreenEnabled("revampedPokedex") then return false end
ok,err=pcall(GoldCompat.drawGoldPokedex,top,
love.graphics.getWidth(),love.graphics.getHeight())
else
return false
end

if not ok and mod.log then
GoldCompat.uiLog("error","Gen 3 UI Gold overlay failed ("..tostring(kind).."): "..tostring(err))
end
return ok and true or false
end

function GoldCompat.renderHudMenuLayer(mod,game)

local strictTop=topState(game)
if GoldCompat.generation=="gen2" and strictTop then
GoldCompat.recoverGen2OverlayOwnership(strictTop)
end

if GoldCompat.generation=="gen1" and strictTop then
if strictTop.__gen3uiBag and GoldCompat.bagPresentationEnabled() then
State.activeBagMenu=strictTop
local okBag,errBag=pcall(drawBagFinal,game,strictTop)
if (not okBag) and mod.log then
GoldCompat.uiLog("error","Colosseum direct Bag overlay failed: "..tostring(errBag))
end
return okBag
end
if strictTop.__gen3uiColosseumSummary
and GoldCompat.pokemonPresentationEnabled() then
DexUI.summary=strictTop
local okSummary,errSummary=pcall(DexUI.drawPartySummary,game,strictTop)
if (not okSummary) and mod.log then
GoldCompat.uiLog("error","Colosseum direct Summary overlay failed: "..tostring(errSummary))
end
return okSummary
end
if strictTop.__gen3uiColosseumParty
and GoldCompat.pokemonPresentationEnabled()
and not strictTop.__gen3uiPPMoveParty then
State.activeParty=strictTop
local okParty,errParty=pcall(drawPartyFinal,game,strictTop)
if (not okParty) and mod.log then
GoldCompat.uiLog("error","Colosseum direct Party overlay failed: "..tostring(errParty))
end
return okParty
end
if strictTop.__gen3uiPPMovePicker
and GoldCompat.pokemonPresentationEnabled() then
State.activePPMoveList=strictTop
end
end

if State.activePPMoveList then
local pp=State.activePPMoveList
if topState(game)==pp and GoldCompat.pokemonPresentationEnabled() then
local party=pp.__gen3uiPPParty or State.activeItemTargetParty
if party then
party.__gen3uiPPMoveParty=true
party.isOpaque=false
local okPP,errPP=pcall(GoldCompat.drawColosseumParty,game,party)
if not okPP and mod.log then
GoldCompat.uiLog("error","Colosseum PP-item move picker failed: "..tostring(errPP))
end
return okPP
end
elseif not stateExistsInStack(game,pp) then
local party=pp.__gen3uiPPParty
if party then party.__gen3uiPPMoveParty=nil end
State.activePPMoveList=nil
end
end

local strictStates=GoldCompat.__strictStateRenderers
if not strictStates then
strictStates={
{"activeGenericMenu",GoldCompat.flowView.menu},
{"activeGenericList",GoldCompat.flowView.list},
}
GoldCompat.__strictStateRenderers=strictStates
end
for _,entry in ipairs(strictStates) do
local st=State[entry[1]]
if st then
if st==strictTop then
local okStrict,errStrict=pcall(entry[2],game,st)
if not okStrict and mod.log then GoldCompat.uiLog("error","Colosseum strict UI fallback failed: "..tostring(errStrict)) end
return okStrict
elseif not stateExistsInStack(game,st) then
State[entry[1]]=nil
end
end
end

if GoldCompat.generation=="gen1" and State.activeGen1LevelUpBox then
if strictTop==State.activeGen1LevelUpBox
and featureEnabled("revampedLevelUpUI") then
local ok,err=pcall(GoldCompat.drawGen1LevelUpBox,
State.activeGen1LevelUpBox)
if not ok and mod.log then
GoldCompat.uiLog("error","Gen 1 level-up box failed: "..tostring(err))
end
return ok
else
State.activeGen1LevelUpBox=nil
end
end

if GoldCompat.generation=="gen1" then
local top=strictTop

if State.activeGen1Options then
if top==State.activeGen1Options
and featureEnabled("revampedOptionsUI") then
local ok,err=pcall(GoldCompat.drawGen1OptionsHanging,
State.activeGen1Options)
if not ok and mod.log then
GoldCompat.uiLog("error","Gen 1 hanging Options failed: "..tostring(err))
end
return ok
else
State.activeGen1Options=nil
end
end

if State.activeGen1Mods then
if top==State.activeGen1Mods
and featureEnabled("revampedModsUI") then
local ok,err=pcall(GoldCompat.drawGen1ModManagerHanging,
State.activeGen1Mods)
if not ok and mod.log then
GoldCompat.uiLog("error","Gen 1 hanging Mod Manager failed: "..tostring(err))
end
return ok
else
State.activeGen1Mods=nil
end
end

if State.activeGen1TrainerCard then
if top==State.activeGen1TrainerCard
and featureEnabled("revampedTrainerCardUI") then
local ok,err=pcall(GoldCompat.drawGen1TrainerCardHanging,
State.activeGen1TrainerCard)
if not ok and mod.log then
GoldCompat.uiLog("error","Gen 1 hanging Trainer Card failed: "..tostring(err))
end
return ok
else
State.activeGen1TrainerCard=nil
end
end
end

if GoldCompat.renderGoldServiceOverlay(mod,game) then return true end

if State.activeStartMenu and uiTopState(game, State.activeStartMenu) then
local okStart, errStart = pcall(GoldCompat.drawStartFinal, game, State.activeStartMenu)

if GoldCompat.generation=="gen2"
and State.activeStartMenu.__gen3uiOriginalItems then
State.activeStartMenu.items=State.activeStartMenu.__gen3uiOriginalItems
end

if okStart and GoldCompat.generation=="gen2"
and State.activeStartMenu.phase=="confirm" then
pcall(GoldCompat.drawGoldStartConfirm,State.activeStartMenu)
end
if (not okStart) and mod.log then
GoldCompat.uiLog("error","Colosseum UI START renderer failed: "..tostring(errStart))
end
return true
elseif State.activeStartMenu then

if not stateExistsInStack(game,State.activeStartMenu) then
State.activeStartMenu=nil
end
end

if State.activeBagMenu and uiTopState(game, State.activeBagMenu) then
local okBag, errBag = pcall(drawBagFinal, game, State.activeBagMenu)
if (not okBag) and mod.log then
GoldCompat.uiLog("error","Colosseum UI Bag renderer failed: "..tostring(errBag))
end
return true
elseif State.activeBagMenu then
State.activeBagMenu = nil
end

if DexUI.summary then
if topState(game)==DexUI.summary
and GoldCompat.pokemonPresentationEnabled() then
local okSummary,errSummary=pcall(DexUI.drawPartySummary,game,DexUI.summary)
if not okSummary and mod.log then
GoldCompat.uiLog("error","Gen 3 UI Summary renderer failed: "..tostring(errSummary))
end
return true
elseif not stateExistsInStack(game,DexUI.summary) then
DexUI.summary=nil
end
end

if State.activeParty and partyTopState(game, State.activeParty) then
local okParty, errParty = pcall(drawPartyFinal, game, State.activeParty)
if (not okParty) and mod.log then
GoldCompat.uiLog("error", "Colosseum UI Party renderer failed: "..tostring(errParty))
end
return true
elseif State.activeParty and partyShouldRenderBehindTM(game, State.activeParty) then

State.activeTMParty = State.activeParty
elseif State.activeParty then
if State.activeItemTargetParty==State.activeParty
and not partyInStack(game,State.activeParty) then
State.activeItemTargetParty=nil
end
State.activeParty = nil
end

return false
end

function GoldCompat.drawOpeningTrainerPartyIndicator(battle)
if not (battle and battle.introBalls and type(battle.enemyParty)=="table"
and #battle.enemyParty>0 and GoldCompat.battlePresentationEnabledFor(battle)) then
return false
end
local ox,oy,sc=finalCanvas()
local wide=false
if battle.wideLayout then
local ok,value=pcall(battle.wideLayout,battle)
wide=ok and value or false
end
local x0=wide and 88 or 64
local y0=wide and 40 or 16
local gap=-8
local r=3.2
local g=love.graphics
g.push("all")
g.translate(ox,oy)
g.scale(sc,sc)
g.setColor(0.10,0.10,0.10,0.95)
g.rectangle("fill",wide and 41 or 17,wide and 46 or 22,54,2)
for i=1,6 do
local mon=battle.enemyParty[i]
local cx=x0+(i-1)*gap
if mon then
local alive=(mon.hp or 0)>0
g.setColor(alive and {0.92,0.18,0.14,1}
or {0.42,0.42,0.40,0.85})
g.arc("fill","pie",cx,y0,r,math.pi,math.pi*2)
g.setColor(0.96,0.96,0.92,1)
g.arc("fill","pie",cx,y0,r,0,math.pi)
g.setColor(0.08,0.08,0.08,1)
g.setLineWidth(0.8)
g.circle("line",cx,y0,r)
g.line(cx-r,y0,cx+r,y0)
g.setColor(0.98,0.98,0.95,1)
g.circle("fill",cx,y0,0.9)
g.setColor(0.08,0.08,0.08,1)
g.circle("line",cx,y0,0.9)
else
g.setColor(0.32,0.32,0.30,0.55)
g.setLineWidth(0.8)
g.circle("line",cx,y0,r)
end
end
g.pop()
return true
end

function GoldCompat.renderHudBattleLayer(mod,game)

if battleStateInStack(game) then GoldCompat.installBattleUiFirewall() end

local pushedBattle=battleStateInStack(game)
local topForBattle=topState(game)

if State.activeBattleMoveLearn
and topForBattle==State.activeBattleMoveLearn
and pushedBattle
and GoldCompat.battlePresentationEnabledFor(pushedBattle) then
local ok,err=pcall(drawBattleMoveLearnFinal,pushedBattle,State.activeBattleMoveLearn)
if (not ok) and mod.log then
GoldCompat.uiLog("error","Gen 3 UI battle MoveLearn renderer failed: "..tostring(err))
end
return true
elseif State.activeBattleMoveLearn and not stateExistsInStack(game,State.activeBattleMoveLearn) then
State.activeBattleMoveLearn=nil
end

local battle = State.activeBattle

if not battle then
local stackedBattle=battleStateInStack(game)
local stackedVisual=GoldCompat.presentBattleState(stackedBattle)
if stackedBattle and GoldCompat.resolvedSafariState(stackedVisual or stackedBattle) then
battle=stackedBattle
State.activeBattle=stackedBattle
end
end
if not GoldCompat.battlePresentationEnabledFor(battle) then
State.activeBattle = nil
return true
end
if not battleInStack(game, battle) then
State.activeBattle = nil
return true
end

if not battleOwnsForeground(game, battle) then
return true
end

pcall(GoldCompat.drawOpeningTrainerPartyIndicator,battle)
GoldCompat.drawSharedBattleHud(game,battle)
return false
end

function GoldCompat.careerRecordsForBattle(battle)
local source=GoldCompat.sourceBattleState(battle) or battle
local activeSource=GoldCompat.sourceBattleState(State.activeBattle)
or State.activeBattle
local game=(source and source.game) or (battle and battle.game)
or (activeSource and activeSource.game) or GoldCompat.game
local save=game and game.save
if type(save)~="table" then return nil end
save.colosseumUI=save.colosseumUI or {}
save.colosseumUI.records=save.colosseumUI.records or {}
local records=save.colosseumUI.records
if records.trackedFrom==nil then
local t=save.playTime
records.trackedFrom=type(t)=="table"
and ((tonumber(t.hours) or 0)*3600+(tonumber(t.minutes) or 0)*60)
or (tonumber(t) or 0)
end
records.battlesWon=tonumber(records.battlesWon) or 0
records.pokemonFainted=tonumber(records.pokemonFainted) or 0
return records
end

function GoldCompat.enemyPartyDefeated(battle)
if not battle then return false end
local party=battle.enemyParty
if type(party)=="table" and #party>0 then
for _,entry in ipairs(party) do
local mon=type(entry)=="table" and (entry.mon or entry) or nil
if mon and (tonumber(mon.hp) or 0)>0 then return false end
end
return true
end
local enemy=battle.enemy
local mon=type(enemy)=="table" and (enemy.mon or enemy) or nil
return mon and (tonumber(mon.hp) or 0)<=0 or false
end

function GoldCompat.recordBattleFaint(payload)
local battle=payload and payload.battle
local side=payload and payload.side
local battler=payload and payload.battler
if not battle then return end
local records=GoldCompat.careerRecordsForBattle(battle)
if not records then return end

local sideIndex=side and tonumber(side.index)
local enemyFainted=sideIndex==2 or side==battle.enemy
or battler==battle.enemy or (type(battler)=="table" and battler.isPlayer==false)

if enemyFainted then
records.pokemonFainted=records.pokemonFainted+1
if not battle.__colosseumWinCounted
and GoldCompat.enemyPartyDefeated(battle) then
battle.__colosseumWinCounted=true
records.battlesWon=records.battlesWon+1
end
end
end

function GoldCompat.monDisplayName(game,mon)
if mon.isEgg or mon.egg then return "EGG" end
local def=game and game.data and game.data.pokemon and game.data.pokemon[mon.species]
local name=mon.nickname
if name==nil or name=="" then name=def and def.name or mon.name or mon.species end
return GoldCompat.cleanPcText(tostring(name or "?"))
end
function GoldCompat.itemDescription(game,id,state,row)
local data=game and game.data or {}
local def=data.items and data.items[id] or {}
local text=row and row.description
local moveId=(type(def.machine)=="table" and def.machine.move) or def.teaches
if not text and moveId then
local move=data.moves and data.moves[moveId]
text=move and move.description
or ("Teaches %s."):format(GoldCompat.machineMoveName(game,id,def) or "a move")
end
text=text or def.description or def.desc
if text and tostring(text)~="" then return GoldCompat.cleanItemDescription(text) end
text=GoldCompat.generation=="gen1" and modRef.exports.gen1ItemText[id]
if text then return text end
return def.keyItem and "An important item." or "No description available."
end
-- Everything the shared service pages need from this file, in one table.
function GoldCompat.serviceBindings(mod)
local ok,gen2Boxes=pcall(require,"src.core.gen2.Boxes")
if not ok then gen2Boxes=nil end
local function boxAt(save,index)
if GoldCompat.generation=="gen2" then return gen2Boxes.box(save,index) end
if index==(save.currentBox or 1) then return Boxes.active(save) end
local box=save.boxes and save.boxes[index]
return type(box)=="table" and (box.mons or box.pokemon or box) or {}
end
return {
pages=mod.exports.servicePages,kit=mod.exports.serviceKit,feature=featureEnabled,
restoreNative=function(state)
local class=getmetatable(state);class=class and class.__index
if type(class)~="table" or not class.__gen3uiVisualPatched then return end
state.__gen3uiGoldOverlayKind=nil
state.isOpaque=class.__gen3uiOriginalOpaque
if class.__gen3uiOriginalOpaque==nil then state.isOpaque=class.__gen3uiOriginalIsOpaque end
for key,name in pairs({draw="Draw",drawWidescreen="DrawWidescreen",
drawsWidescreen="DrawsWidescreen",wantsFillScale="WantsFillScale"}) do
state[key]=class["__gen3uiOriginal"..name]
end
end,
itemPcEnabled=GoldCompat.itemPcPresentationEnabled,isGen2=GoldCompat.isGen2Game,
clean=function(value)
local save=GoldCompat.game and GoldCompat.game.save or {}
return GoldCompat.cleanPcText(value,save.player and save.player.name or save.playerName or save.name)
end,
log=function(message) GoldCompat.uiLog("error",message) end,
isText=GoldCompat.isDialogueTextState,isChoice=GoldCompat.isDialogueChoiceState,
isQuantity=function(state) return getmetatable(state)==QuantityBox end,
visibleText=GoldCompat.dialogueVisibleText,
textPages=function(text)
local found,Common=pcall(require,"src.core.gen2.CommonText")
return found and Common.pages(text) or {text}
end,
portrait=GoldCompat.drawColosseumPortrait,icon=PartyMenu.drawIcon,
near=function(...) local stage=GoldCompat.modelStage();if stage then stage.near(...) end end,
pcModel=GoldCompat.drawPcInformationPortrait,summaryModel=GoldCompat.drawStatsInformationPortrait,dexModel=GoldCompat.drawPokedexInformationPortrait,
modelsSelected=GoldCompat.colosseumModelsSelected,
itemIcon=drawPCItemIcon,itemDescription=GoldCompat.itemDescription,machineMove=GoldCompat.machineMoveName,
itemRows=function(game,state)
local save=state.save or game.save or {}
local mode=pcItemStateMode(state)
local bag,stored,pocket=pcItemRowsForState(game,state,mode,{},{},save)
local rows=mode=="DEPOSIT" and bag or stored
if mode~="DEPOSIT" and not state.__gen3uiPCItemList then
rows={}
for i,row in ipairs(state.rows or {}) do
rows[i]={id=row.id,name=pcItemName(game,row.id),count=row.count}
end
end
return rows,pcItemRowIndex(rows,pcItemSelectedId(state,mode)),mode,pocket
end,
money=function(game)
local save=game and game.save or {}
return tonumber(save.player and save.player.money) or shopMoney(game)
end,
sellPrice=function(unit,count) return math.floor((unit or 0)*(count or 1)/2) end,
drawPack=function(pack)
return GoldCompat.drawGoldPack(pack,love.graphics.getWidth(),love.graphics.getHeight())
end,
monView=GoldCompat.pcInformationMon,monName=GoldCompat.monDisplayName,
moveName=partyMoveName,movePP=partyMovePP,stat=partyStat,
heldItem=function(game,mon)
local id=mon.item or mon.heldItem
if not id or id=="" or id=="NO_ITEM" then return nil end
return pcItemName(game,id)
end,
boxAt=boxAt,activeBox=function(save) return Boxes.active(save) end,
boxName=function(save,index,data) return gen2Boxes and gen2Boxes.name(save,index,data) or "BOX "..index end,
boxCount=function() return gen2Boxes and gen2Boxes.NUM_BOXES or 12 end,
boxSummary=function(save)
local index=save.currentBox or 1
if GoldCompat.generation=="gen2" then
return gen2Boxes.name(save,index,GoldCompat.game and GoldCompat.game.data),gen2Boxes.count(save,index),20
end
return "BOX "..index,#Boxes.active(save),20
end,
totalStored=GoldCompat.totalStoredPokemon,
dexCounts=function(game,save)
local stats=GoldCompat.savePresentationStats(game,save)
return stats.seen,stats.caught
end,
saveStats=GoldCompat.savePresentationStats,
saveSummary=function(save)
local found,Save=pcall(require,"src.core.gen2.Save")
return found and Save.summary(save) or nil
end,
place=function(game)
local id=GoldCompat.locationBannerMapId(game)
local _,name=GoldCompat.locationBannerArea(game,id)
return name or (id and DexUI.locationName(game,id)) or ""
end,
eventModels={evolution=true,["evolution:new"]=true,hatch=true,event=true,
["portrait:contest1"]=true,["portrait:contest2"]=true},
eventModel=function(game,mon,x,y,w,h,kind)
return GoldCompat.drawInformationPortrait(game,mon,x,y,w,h,kind,"flow")
end,
require=require,gen2=GoldCompat.generation=="gen2",naming=mod.exports.namingKeys,
dialogue=GoldCompat.drawCompactGen2DialogueStable,choices=GoldCompat.drawSharedChoices,
dropDialogue=function() GoldCompat.dialogueRect=nil end,
partyBelow=function(game,flow) return GoldCompat.flowStateBelow(game,flow,"party") end,
drawParty=function(party)
return GoldCompat.drawGoldPartyMenu(party,love.graphics.getWidth(),love.graphics.getHeight())
end,
clockLabel=GoldCompat.clockDisplay12,clockQuestion=GoldCompat.cleanClockQuestion,
partyMoves=function(flow) return flow.mon and GoldCompat.pokemonPresentationEnabled() end,
drawPartyMoves=GoldCompat.drawMoveDeleterFlow,
flowRows=GoldCompat.flowRows,flowIndex=GoldCompat.flowSelectedIndex,flowEnabled=GoldCompat.flowPresentationEnabled,
flowTitle=function(kind) return tostring(kind or "MENU"):gsub("-"," "):upper() end,
epoch=function() return GoldCompat.__optionValueEpoch or 0 end,
abilitySetting=GoldCompat.cbeAbilitySetting,typeLabel=GoldCompat.normalizeTypeLabel,
height=DexUI.heightLabel,weight=DexUI.weightLabel,ability=DexUI.memoAbilityLabel,
career=GoldCompat.trainerCareer,badgeGroups=GoldCompat.trainerBadgeGroups,
trainerPortrait=function(card,gen2,x,y,w,h)
return GoldCompat.drawColosseumTrainerPortrait(card,gen2,0,0,1,x,y,w,h)
end,
}
end
function GoldCompat.installServiceViews(mod)
local bindings=GoldCompat.serviceBindings(mod)
local function view(name)
local path="lib/UI/"..name..".lua"
return assert(load(assert(mod:read(path),"Missing "..name),"@ColosseumUI/"..path))(bindings)
end
GoldCompat.serviceView=view("HandheldServiceView")
bindings.view=GoldCompat.serviceView
GoldCompat.recordsView=view("HandheldRecordsView")
GoldCompat.flowView=view("HandheldFlowView")
bindings.flowView=GoldCompat.flowView
GoldCompat.fieldView=view("HandheldFieldView")
mod.exports.serviceView=GoldCompat.serviceView
end

function GoldCompat.renderHudHook(mod,next,game,viewport)
GoldCompat.game=game or GoldCompat.game
next(game,viewport)
if not (love and love.graphics) then return end

local hudTop=topState(game)
if hudTop and hudTop.__cbeBattleCache then return false end
if GoldCompat.serviceView.render(game) then return true end

if GoldCompat.generation~="gen2"
and featureEnabled("revampedPokedex") and hudTop
and (hudTop==DexUI.active or hudTop==DexUI.action or hudTop==DexUI.entry
or hudTop.__gen3uiPokedex or hudTop.__gen3uiPokedexAction
or hudTop.__gen3uiDexEntry) then
return false
end

if GoldCompat.generation=="gen2" and goldScreenEnabled("revampedPokegearUI") then
local caller=GoldCompat.incomingCallerBox(game)
if caller then pcall(GoldCompat.fieldView.caller,game,caller) end
end
if GoldCompat.renderHudUnderlays(mod,game) then return true end

if GoldCompat.flowView.render(game) then return true end
if GoldCompat.renderHudDialogueLayer(mod,game) then return true end

local menuOwnsFrame=GoldCompat.renderHudMenuLayer(mod,game)
if menuOwnsFrame then return true end

return GoldCompat.renderHudBattleLayer(mod,game)
end

State.Installers = State.Installers or {}
State.Installers.installVerifiedOptions = installVerifiedOptions
State.Installers.installPCIntegration = installPCIntegration
State.Installers.installMartUI = installMartUI
State.Installers.installDialogueThemeDirect = installDialogueThemeDirect
State.Installers.handleModOptionChanged = handleModOptionChanged
State.Installers.patchVanillaTextDrawing = patchVanillaTextDrawing
State.Installers.installOverworldUI = installOverworldUI
State.Installers.installGoldBattlePresentation = GoldCompat.installGoldBattlePresentation

-- The title song made from the disc, or nothing as long as there is none.
function GoldCompat.titleSong(game)
local music=modRef and modRef.exports.music
return music and music.titleSong(game or GoldCompat.game) or nil
end

function GoldCompat.titleExperienceEnabled()
return featureEnabled("colosseumTitleIntro")
end

function GoldCompat.drawTitleIntroOverlay(state)
if not (state and state.__colosseumTitleIntro) then return end
local elapsed=tonumber(state.__colosseumTitleIntroTime) or 0
local duration=2.85
if elapsed>=duration then
state.__colosseumTitleIntro=false
return
end

local G=love and love.graphics
if not G then return end
local okPush=pcall(G.push,"all")
if not okPush then G.push() end
pcall(G.origin)

local w,h
local activeCanvas=nil
if type(G.getCanvas)=="function" then
local okCanvas,canvas=pcall(G.getCanvas)
if okCanvas then activeCanvas=canvas end
end
local function canvasDimensions(canvas)
if canvas and type(canvas.getDimensions)=="function" then
local ok,cw,ch=pcall(canvas.getDimensions,canvas)
if ok and tonumber(cw) and tonumber(ch) and cw>0 and ch>0 then
return cw,ch
end
end
return nil,nil
end
w,h=canvasDimensions(activeCanvas)
if not w and type(activeCanvas)=="table" then
w,h=canvasDimensions(activeCanvas[1] or activeCanvas.canvas)
end
if not w then w,h=G.getDimensions() end

local fadeOut=1
if elapsed>1.65 then fadeOut=math.max(0,1-(elapsed-1.65)/(duration-1.65)) end
local ballIn=math.max(0,math.min(1,(elapsed-0.10)/0.55))
local ballOut=1
if elapsed>1.72 then ballOut=math.max(0,1-(elapsed-1.72)/0.70) end
local ballAlpha=ballIn*ballOut
local bgAlpha=0.985*fadeOut

G.setColor(0.008,0.020,0.026,bgAlpha)
G.rectangle("fill",0,0,w,h)

if ballAlpha>0 then
local cx,cy=w*0.5,h*0.49
local base=math.min(w,h)*0.145
local ease=1-math.pow(1-ballIn,3)
local r=base*(0.82+0.18*ease)
local pulse=0.5+0.5*math.sin(elapsed*5.8)

G.setColor(0.18,0.64,0.65,0.10*ballAlpha)
G.circle("fill",cx,cy,r*1.18)

G.setColor(0.055,0.075,0.080,0.98*ballAlpha)
G.circle("fill",cx,cy,r)
G.setScissor(math.floor(cx-r-3),math.floor(cy-r-3),
math.ceil(r*2+6),math.ceil(r+3))
G.setColor(0.20,0.045,0.050,0.94*ballAlpha)
G.circle("fill",cx,cy,r)
G.setScissor()

G.setLineWidth(math.max(2,r*0.045))
G.setColor(0.25,0.66,0.66,0.92*ballAlpha)
G.circle("line",cx,cy,r)

local band=math.max(4,r*0.13)
G.setColor(0.010,0.018,0.020,0.98*ballAlpha)
G.rectangle("fill",cx-r,cy-band*0.5,r*2,band)

local buttonR=r*0.235
G.setColor(0.015,0.028,0.030,0.98*ballAlpha)
G.circle("fill",cx,cy,buttonR*1.25)
G.setColor(0.30,0.72,0.69,(0.72+0.18*pulse)*ballAlpha)
G.circle("line",cx,cy,buttonR*1.25)
G.setColor(0.70,0.88,0.82,(0.72+0.20*pulse)*ballAlpha)
G.circle("fill",cx,cy,buttonR*0.58)
end

G.setColor(1,1,1,1)
G.setLineWidth(1)
G.setScissor()
G.pop()
end

function GoldCompat.startTitleMusicSession(state)
local song=GoldCompat.titleExperienceEnabled() and GoldCompat.titleSong(state and state.game)
if not song then
State.titleMusicSession=false
return
end
State.titleMusicSession=true
local okMusic,Music=pcall(require,"src.core.Music")
local data=(state and state.game and state.game.data)
or (GoldCompat.game and GoldCompat.game.data)
if okMusic and Music and type(Music.play)=="function" and data then

pcall(Music.play,data,song,true,{reason="title"})
end
end

function GoldCompat.endTitleMusicSession()
if not State.titleMusicSession then return end
State.titleMusicSession=false
local okMusic,Music=pcall(require,"src.core.Music")
if okMusic and Music and type(Music.stop)=="function" then
pcall(Music.stop)
end
end

function GoldCompat.wrapTitleLoadCallback(state,key)
if not (state and type(state[key])=="function") then return end
local native=state[key]
state[key]=function(...)
GoldCompat.endTitleMusicSession()
return native(...)
end
end

function GoldCompat.patchTitleClass(TitleClass,generation)
if not (TitleClass and type(TitleClass)=="table") then return end
if TitleClass.__colosseumTitleExperiencePatched then return end
TitleClass.__colosseumTitleExperiencePatched=true

if type(TitleClass.new)=="function" then
local nativeNew=TitleClass.new
TitleClass.new=function(...)
local state=nativeNew(...)
if state and GoldCompat.titleExperienceEnabled() and not State.titleIntroShown then
State.titleIntroShown=true
state.__colosseumTitleIntro=true
state.__colosseumTitleIntroTime=0
end

if generation=="gen1" then
GoldCompat.wrapTitleLoadCallback(state,"onNewGame")
GoldCompat.wrapTitleLoadCallback(state,"onContinue")
end
return state
end
end

if type(TitleClass.enter)=="function" then
local nativeEnter=TitleClass.enter
TitleClass.enter=function(self,...)
local result={nativeEnter(self,...)}
GoldCompat.startTitleMusicSession(self)
return unpack(result)
end
end

if type(TitleClass.update)=="function" then
local nativeUpdate=TitleClass.update
TitleClass.update=function(self,dt,...)
if self and self.__colosseumTitleIntro then
self.__colosseumTitleIntroTime=(tonumber(self.__colosseumTitleIntroTime) or 0)
+(tonumber(dt) or 1/60)
if self.__colosseumTitleIntroTime>=2.85 then
self.__colosseumTitleIntro=false
end
end
return nativeUpdate(self,dt,...)
end
end

if type(TitleClass.drawWidescreen)=="function" then
local nativeWide=TitleClass.drawWidescreen
TitleClass.drawWidescreen=function(self,...)
local result={nativeWide(self,...)}
GoldCompat.drawTitleIntroOverlay(self)
return unpack(result)
end
elseif type(TitleClass.draw)=="function" then
local nativeDraw=TitleClass.draw
TitleClass.draw=function(self,...)
local result={nativeDraw(self,...)}
GoldCompat.drawTitleIntroOverlay(self)
return unpack(result)
end
end
end

function GoldCompat.patchGen2MainMenu(MainMenu)
if not (MainMenu and type(MainMenu)=="table" and type(MainMenu.new)=="function") then
return
end
if MainMenu.__colosseumTitleMusicSessionPatched then return end
MainMenu.__colosseumTitleMusicSessionPatched=true
local nativeNew=MainMenu.new
MainMenu.new=function(...)
local state=nativeNew(...)

GoldCompat.wrapTitleLoadCallback(state,"onNewGame")
GoldCompat.wrapTitleLoadCallback(state,"onContinue")
return state
end
end

function GoldCompat.installTitleExperience(mod)
if not mod then return end
if mod.hooks and type(mod.hooks.wrap)=="function" then
mod.hooks:wrap("music.select",function(next,song,ctx)
local selected=next(song,ctx)
if GoldCompat.titleExperienceEnabled()
and (State.titleMusicSession
or (type(ctx)=="table" and ctx.reason=="title")
or selected=="Music_TitleScreen" or song=="Music_TitleScreen") then
return GoldCompat.titleSong() or selected
end
return selected
end,900)
end

local ok1,Title1=pcall(require,"src.ui.TitleState")
if ok1 then GoldCompat.patchTitleClass(Title1,"gen1") end
local ok2,Title2=pcall(require,"src.ui.gen2.TitleState")
if ok2 then GoldCompat.patchTitleClass(Title2,"gen2") end

local okMenu,MainMenu=pcall(require,"src.ui.gen2.MainMenu")
if okMenu then GoldCompat.patchGen2MainMenu(MainMenu) end
end

return function(mod)

modRef=mod
GoldCompat.__starterChoiceClassifier=assert(load(assert(mod:read("lib/StarterChoiceClassifier.lua"),
"Missing starter-choice classifier"),"@ColosseumUI/lib/StarterChoiceClassifier.lua"))()
State.portraitNames=assert(load(assert(mod:read("lib/ColosseumDexNames.lua"),
"Missing ColosseumDex portrait identities"),"@ColosseumUI/lib/ColosseumDexNames.lua"))()
State.portraitIndex=assert(load(assert(mod:read("lib/ColosseumPortraitIndex.lua"),
"Missing Colosseum portrait source index"),"@ColosseumUI/lib/ColosseumPortraitIndex.lua"))()
State.portraitCatalog=assert(load(assert(mod:read("lib/ColosseumPortraitCatalog.lua"),
"Missing Colosseum portrait catalog"),"@ColosseumUI/lib/ColosseumPortraitCatalog.lua"))({
names=State.portraitNames,portraitIndex=State.portraitIndex})
State.uiTheme=assert(load(assert(mod:read("lib/UITheme.lua"),
"Missing UI color theme"),"@ColosseumUI/lib/UITheme.lua"))({
get=optionValue,epoch=function() return GoldCompat.__optionValueEpoch or 0 end,
})
GoldCompat.__shinySupport=assert(load(assert(mod:read("lib/ShinySupport.lua"),
"Missing shiny identity support"),"@ColosseumUI/lib/ShinySupport.lua"))()
State.visualCache=assert(load(assert(mod:read("lib/UIVisualCache.lua"),
"Missing UI visual cache"),"@ColosseumUI/lib/UIVisualCache.lua"))({
bounds=assert(load(assert(mod:read("assets/portrait_bounds.lua"),
"Missing portrait bounds"),"@ColosseumUI/assets/portrait_bounds.lua"))(),
hideDexAction=function(state)
return state.__gen3uiPokedexAction and featureEnabled("revampedPokedex")
and not state.__gen3uiPokedexActionRenderFailed
end,
})
local liveGame=mod and mod.game or nil
GoldCompat.game=liveGame
GoldCompat.generation=GoldCompat.isGen2Game(liveGame) and "gen2" or "gen1"
if mod.log then
mod.log:info("Colosseum UI runtime compatibility: "..tostring(GoldCompat.generation))
end

State.Installers.installVerifiedOptions(mod)

GoldCompat.invalidateOptionValue(nil)
GoldCompat.invalidatePresentationProviders(true)
GoldCompat.installTitleExperience(mod)

if GoldCompat.generation=="gen1" and not BagInventory.__colosseumUnlimited then
BagInventory.__colosseumUnlimited=true
BagInventory.__colosseumOriginalCapacity=BagInventory.capacity
BagInventory.capacity=function(data,pocket)
return 2147483647
end
end
spritePortraitResolver.install(mod)
GoldCompat.ColosseumUI.install(mod)

if GoldCompat.generation=="gen1" then
State.Installers.installPCIntegration()
State.Installers.installMartUI()
end

if GoldCompat.generation=="gen1" and not BattleState.__colosseumMenuAxes then
BattleState.__colosseumMenuAxes=true
GoldCompat.wrapMethod(BattleState,"update",function(native)
return function(self,...) return GoldCompat.battleView.withMenuInput(self,native,...) end
end)
end
if GoldCompat.generation=="gen1"
and BattleState.moveGridNavigation
and not BattleState.__gen3uiColosseumGridPatched then
BattleState.__gen3uiColosseumGridPatched=true
local nativeMoveGridNavigation=BattleState.moveGridNavigation
BattleState.moveGridNavigation=function(self,...)
if GoldCompat.battlePresentationEnabledFor(self)
and self.phase=="moveSelect"
and not GoldCompat.resolvedSafariState(self) and not self.demo then
return true
end
return nativeMoveGridNavigation(self,...)
end
end

State.Installers.installDialogueThemeDirect(mod)
if mod.events and mod.events.on then
mod.events:on("mod.options_changed", function(payload)

if payload and payload.mod==mod.id and payload.key~=nil then
GoldCompat.invalidateOptionValue(payload.key,payload.value,true)
end
if payload and payload.mod==mod.id
and GoldCompat.isUiPaletteOption(payload.key) then
return
end
GoldCompat.invalidatePresentationProviders(true)
State.Installers.handleModOptionChanged(mod,payload)
end)

mod.events:on("screen.pushed", function()
GoldCompat.migrateLegacyModOptions(mod.game)
end)

mod.events:on("screen.pushed", function(payload)
local state=type(payload)=="table" and payload.state or nil
if state and GoldCompat.generation=="gen1" and state.kind=="pc_box_change"
and type(state.items)=="table" then
state.__gen3uiPCList=true
state.__colosseumPcBoxPicker=true
state.__colosseumPcTitle="CHANGE BOX"
if featureEnabled("revampedPokemonPC") then state.isOpaque=false end
end
if State.visualCache then State.visualCache.bindDexAction(state) end
if state and GoldCompat.generation=="gen1"
and type(state)=="table" and type(state.openPrompt)=="function"
and type(state.update)=="function" and type(state.draw)=="function" then
local states=mod.game and mod.game.stack and mod.game.stack.states
local below=type(states)=="table" and states[#states-1] or nil

if below and below.__gen3uiStart then
state.__gen3uiGen1SavePanel=true
if featureEnabled("revampedSaveUI") then state.isOpaque=false end
end
end
if state then GoldCompat.installBattleSurfaceProxy(state) end
end,25000)

mod.events:on("battle.fainted", GoldCompat.recordBattleFaint)

mod.events:on("pokemon.move_learned", function(payload)
payload=type(payload)=="table" and payload or {}
local mon=payload.mon or payload.pokemon
if not mon and payload.partyIndex and mod.game and mod.game.save
and type(mod.game.save.party)=="table" then
mon=mod.game.save.party[tonumber(payload.partyIndex)]
end
local move=payload.moveId or payload.move or payload.id
if type(move)=="table" then move=move.id or move.moveId or move.move end
if mon and move then GoldCompat.moveManagerRememberId(mon,move) end
end)
end

mod.exports=mod.exports or {}

local function hangingBattleOverlay(game)
game=game or (mod and mod.game)
local states=game and game.stack and game.stack.states
if type(states)~="table" or #states<2 then return nil end

local battleIndex=nil
for i=#states,1,-1 do
local st=states[i]
if st==State.activeBattle or getmetatable(st)==BattleState
or GoldCompat.isGen2BattleState(st) then
battleIndex=i
break
end
end
if not battleIndex or battleIndex>=#states then return nil end

for i=#states,battleIndex+1,-1 do
local st=states[i]
if st and st.isOpaque~=true and GoldCompat.uiOwnsBattleOverlayState(st) then
return st.__gen3uiGoldOverlayKind or st.__colosseumFlowKind or "overlay"
end
end
return nil
end

mod.exports.uiOwnership={
apiVersion=2,
ownsBattleUi=function(state) return GoldCompat.ownsNativeBattleLayer(state) end,
nativeBattleUiVisible=function(state) return not GoldCompat.ownsNativeBattleLayer(state) end,
hangingBattleOverlay=function(battle)
local game=(type(battle)=="table" and (battle.game
or (battle.battle and battle.battle.game))) or (mod and mod.game)
local kind=hangingBattleOverlay(game)
if not kind then return {active=false} end
return {
active=true,kind=kind,worldThrough=true,
suppressContainedBattleWorld=true,
}
end,
presentation="final-ui-layer",
}

local baHandle = GoldCompat.findLoadedMod("BATTLE_ART_VOXEL_GEN2")
or GoldCompat.findLoadedMod("BATTLE_ART_VOXEL_FORK")
or GoldCompat.findLoadedMod("DRAMATIC_SHAPE")
local baPresentation = baHandle and baHandle.exports
and baHandle.exports.battlePresentation or nil
local baNativeContract = baPresentation
and tonumber(baPresentation.apiVersion or 0) >= 1

if baNativeContract and type(baPresentation.suppressHook)=="string"
and mod.hooks and type(mod.hooks.wrap)=="function" then
mod.hooks:wrap(baPresentation.suppressHook,function(next,request)
local battle=type(request)=="table"
and (request.battle or request.state or request.source) or nil
if GoldCompat.battlePresentationEnabledFor(battle) then return true end
return next(request)
end,1000)
end

if mod.hooks and type(mod.hooks.wrap)=="function" then
mod.hooks:wrap("battle.bottom_ui_visible",function(next,state)
if GoldCompat.ownsNativeBattleLayer(state) then return false end
return next(state)
end,12000)
mod.hooks:wrap("battle.status_hud_visible",function(next,state)
if GoldCompat.ownsNativeBattleLayer(state) then return false end
return next(state)
end,12000)

mod.hooks:wrap("screen.render_visible",function(next,state)

if GoldCompat.generation=="gen2" then

GoldCompat.recoverGen2OverlayOwnership(state)
GoldCompat.installBattleSurfaceProxy(state)
end
local visible=next(state)
if visible==false then return false end
if GoldCompat.nativeOverlayRenderHidden(state) then return false end
return visible
end,20000)
end

State.Installers.patchVanillaTextDrawing()

if mod.events and type(mod.events.on)=="function" then

mod.events:on("mods.loaded",function()
GoldCompat.invalidatePresentationProviders(true)
GoldCompat.installBattleUiFirewall()
end,-20000)
mod.events:on("battle.started",function(payload)
local battle=payload and (payload.battle or payload.state)
if battle then State.activeBattle=battle end
GoldCompat.installBattleUiFirewall()
local states=mod.game and mod.game.stack and mod.game.stack.states or {}
for _,state in ipairs(states) do
if state~=battle then GoldCompat.installBattleSurfaceProxy(state) end
end
end,-20000)
end
if baNativeContract and mod.log then
mod.log:info("Colosseum UI: using Battle Arts 1.8 native presentation contract")
end

GoldCompat.installBattleUiFirewall()

if GoldCompat.generation=="gen1" then
State.Installers.installOverworldUI(mod)
GoldCompat.installGen1ModernScreens()
else
GoldCompat.installCoreMenuUI()
GoldCompat.installGoldServiceUI()
GoldCompat.installPokegearUI()
State.Installers.installGoldBattlePresentation()
end
GoldCompat.installCrossgenFlowUI()

mod.hooks:wrap("ui.start_menu.items", function(next,game,items)
local out=next(game,items)
if type(out)~="table" then return items end

DexUI.addColosseumDexMenuEntry(game,out)
for _,entry in ipairs(out) do
if tostring(entry.label or ""):upper()=="UI" then return out end
end

local at=#out+1
for i,entry in ipairs(out) do
if tostring(entry.label or ""):upper()=="OPTION" then
at=i
break
end
end
local row={
label="UI",
keepOpen=true,
__gen3uiUIEntry=true,
}
if GoldCompat.isGen2Game(game) then
row.onSelect=function(g) GoldCompat.openGoldUISettings(g or game) end
end
table.insert(out,at,row)
return out
end,500)

mod.hooks:wrap("ui.party.submenu",function(next,game,items,mon,ctx)
return GoldCompat.addRememberMoves(game,next(game,items,mon,ctx),mon,ctx)
end,500)

mod.hooks:wrap("render.zones", function(next,game,zones)
local out=next(game,zones)
if out==nil then out=zones end
return GoldCompat.repairGen1TransientZones(game,out)
end, 12000)
if mod.log then
mod.log:info("Colosseum Overhaul: version-1 doubles bridge with UI-only native-display compatibility active")
end

GoldCompat.installNativeLocationBannerSuppression()

mod.hooks:wrap("battle.overlay", battleOverlayHook, 9000)
mod.hooks:wrap("render.hud", function(next,game,viewport)
return GoldCompat.renderHudHook(mod,next,game,viewport)
end, 10000)

mod.hooks:wrap("render.hud", GoldCompat.locationBannerHud, 10900)
mod.hooks:wrap("render.hud", DexUI.hud, 11000)

end
