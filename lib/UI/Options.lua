-- Every option of the interface, declared once. The settings page of the launcher and the mod manager, the lists inside
-- the games and the values a new player starts with are all read from here.
-- `gens` names the generations an option means something in; without it, it holds for all of them.
local O={version=1}
O.COLORS={"default","gold","red","orange","yellow","green","cyan","blue","purple","pink","brown","gray","white","black"}
O.BORDERS={"classic","double","bold","dashed","dotted","striped","checker","minimal"}
local G2,G12={2},{1,2}
local function toggle(key,label,gens,off,label3)
return {key=key,type="toggle",label=label,default=not off,gens=gens,label3=label3}
end
local function choice(key,label,default,values)
local choices={}
for i,value in ipairs(values) do
choices[i]=type(value)=="table" and value or {value:upper(),value}
end
return {key=key,type="choice",label=label,default=default,choices=choices}
end
O.defs={
toggle("colosseumBattleUI","BATTLE UI",G12),
toggle("battlePortraits","BATTLE PORTRAITS"),
toggle("colosseumPokemonMenu","POKéMON MENU"),
toggle("colosseumIcons","COLOSSEUM ICONS"),
toggle("colosseumTitleIntro","MENU INTRO",G12),
toggle("colosseumPokemonCenterMusic","COLOSSEUM POKéMON CENTER MUSIC"),
toggle("revampedOverworldMenus","OVERWORLD MENUS"),
toggle("revampedPokeMartUI","POKéMART UI"),
toggle("revampedPokemonPC","POKéMON PC UI"),
toggle("revampedPokedex","POKéDEX UI"),
toggle("revampedDialogueBoxes","DIALOGUE / TEXT BOXES"),
toggle("hideNativeBattleUI","STRICT NATIVE UI BLOCK",nil,true),
toggle("mobileBattleUI","MOBILE BATTLE UI",nil,true),
choice("dialogueStyle","DIALOGUE STYLE","colosseum",{{"COLOSSEUM","colosseum"},{"FRAMED","overhaul"}}),
choice("battleHudWidth","BATTLE HUD WIDTH","normal",{"compact","normal","wide","x-wide"}),
choice("battleHudHeight","BATTLE HUD HEIGHT","normal",{"compact","normal","tall","x-tall"}),
choice("battleHudPortrait","BATTLE PORTRAIT SIZE","normal",{"small","normal","large","x-large"}),
choice("uiTextProfile","TEXT PROFILE","colosseum",{{"COLOSSEUM (GC6E01)","colosseum"},{"OG STYLE","og"},
{"CRISP & LARGE","crisp_large"},{"SMOOTH READER","smooth_reader"},{"BOLD HIGH-CONTRAST","bold_contrast"},
{"SYSTEM SANS","system_sans"}}),
choice("uiTextSize","TEXT SIZE","normal",{"small","normal","large","x-large"}),
choice("uiTextWeight","TEXT THICKNESS","normal",{"thin","normal","bold"}),
choice("uiBoxScale","UI BOX SIZE","normal",{"compact","normal","large","x-large"}),
choice("uiPrimaryColor","PRIMARY COLOR","default",O.COLORS),
choice("uiSecondaryColor","SECONDARY COLOR","default",O.COLORS),
choice("uiBorderColor","BORDER COLOR","default",O.COLORS),
choice("uiBorderStyle","BORDER STYLE","classic",O.BORDERS),
}
-- One switch per screen.
O.SCREENS={
toggle("revampedTrainerCardUI","TRAINER CARD UI"),
toggle("revampedSaveUI","SAVE SCREEN UI"),
toggle("revampedOptionsUI","OPTIONS SCREEN UI"),
toggle("revampedModsUI","MOD MANAGER UI"),
toggle("revampedPokegearUI","POKéGEAR UI",{2,3},nil,"POKéNAV UI"),
toggle("revampedLevelUpUI","LEVEL-UP STATS UI"),
toggle("revampedBagUI","BAG UI"),
toggle("revampedItemPCUI","ITEM STORAGE PC UI"),
toggle("revampedMoveManagerUI","MOVE MANAGER UI"),
toggle("revampedStarterUI","STARTER SELECTION UI"),
toggle("revampedNamingUI","NAMING SCREEN UI"),
toggle("revampedSafariUI","SAFARI ZONE UI",G12),
toggle("revampedEvolutionUI","EVOLUTION / EGG UI"),
toggle("revampedHeldItemUI","HELD ITEM UI",G12),
toggle("revampedLocationBannerUI","AREA BANNER UI"),
toggle("revampedClockUI","CLOCK SETUP UI",G2),
toggle("revampedServiceMenusUI","SERVICE / EVENT MENUS",G2),
toggle("revampedMailUI","MAIL UI",{2,3}),
toggle("revampedBankUI","MOM'S BANK UI",G2),
toggle("revampedDayCareUI","DAY CARE UI",G2),
toggle("revampedElevatorUI","ELEVATOR UI",G2),
toggle("revampedDecorationUI","DECORATION UI",G2),
toggle("revampedPrizeUI","PRIZE MENU UI",G2),
toggle("revampedContestUI","CONTEST UI",G2),
toggle("revampedMoveDeleterUI","MOVE DELETER UI",G2),
toggle("revampedScriptMenuUI","SCRIPT CHOICE UI",G2),
toggle("revampedTradeUI","TRADE UI",G2),
toggle("revampedPhotoStudioUI","PHOTO STUDIO UI",G2),
toggle("revampedUnownPrinterUI","UNOWN PRINTER UI",G2),
toggle("revampedHallOfFameUI","HALL OF FAME UI",{2,3}),
toggle("revampedDiplomaUI","DIPLOMA UI",G2),
toggle("revampedMapRadioUI","MAP / RADIO UI",{2,3},nil,"REGION MAP UI"),
}
O.defaults={}
O.byKey={}
for _,def in ipairs(O.SCREENS) do O.defs[#O.defs+1]=def end
for _,def in ipairs(O.defs) do O.defaults[def.key]=def.default;O.byKey[def.key]=def end
function O.applies(def,generation)
if not def.gens or not generation then return true end
for _,n in ipairs(def.gens) do if n==generation then return true end end
return false
end
-- What the settings page is given. Red to Crystal always declared every row; the third generation lists its own.
function O.schema(generation)
local rows={}
for _,def in ipairs(O.defs) do
if generation~=3 or O.applies(def,3) then
rows[#rows+1]={key=def.key,type=def.type,label=generation==3 and def.label3 or def.label,
default=def.default,choices=def.choices}
end
end
return rows
end
-- The same options as rows of the lists inside a game.
function O.rows(generation)
local rows={}
for _,def in ipairs(O.defs) do if O.applies(def,generation) then
local row={key=def.key,label=generation==3 and def.label3 or def.label,kind=def.type}
if def.choices then
row.values,row.display={},{}
for i,pair in ipairs(def.choices) do row.values[i]=pair[2];row.display[pair[2]]=pair[1] end
end
rows[#rows+1]=row
end end
return rows
end
-- The value after the one that is set now; an unknown one starts over.
function O.next(row,value)
if row.kind=="toggle" then return value==false end
local at=0
for i,v in ipairs(row.values) do if v==value then at=i;break end end
return row.values[at%#row.values+1]
end
function O.show(row,value)
if row.kind=="toggle" then return value~=false and "ON" or "OFF" end
return row.display[value] or tostring(value or ""):upper()
end
return O
