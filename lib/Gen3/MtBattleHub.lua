local V=...
local req=V.engineRequire or require
local H={serial=0}

-- Shows the shared Mt. Battle pages on the game's own menu stack.
local function native() return req('src.ui.game3.stack') end
local LISTS={customTeams='CUSTOM TEAMS',customTeamActions='SAVED TEAM'}
local function drawState(state,w,h)
local title=LISTS[state.kind];local mobile=V.MtBattleMobileHubUI
if title and not (mobile and mobile.active({width=w,height=h})) then
V.BattleMenuUI.mark(state,title,state.items,10,'CHALLENGE COPIES ONLY')
V.BattleMenuUI.draw(nil,state,{width=w,height=h});return
end
local _,why=V.MtBattleHubScreens.draw(state,{width=w,height=h})
if why then error(why,0) end
end
function H.stack()
local stack={states={}}
function stack:top() return self.states[#self.states] end
function stack:pop()
local state=table.remove(self.states)
if state and state.__gen3HubId then native().pop(state.__gen3HubId) end
return state
end
-- `quiet` pages are drawn and driven by the battle they sit on.
function stack:push(state)
self.states[#self.states+1]=state
if self.quiet then return state end
H.owner=self.owner;H.serial=H.serial+1;state.__gen3HubId='cbe-mtb-'..H.serial
local layer,step={},0
function layer.update(dt) step=tonumber(dt) or 0 end
function layer.handleInput(input) state.game.input=input;state:update(step) end
function layer.draw() H.present(function(w,h) drawState(state,w,h) end) end
native().push(state.__gen3HubId,layer,{fullscreen=true})
return state
end
return stack
end

function H.active() return H.owner~=nil and #H.owner.stack.states>0 and not H.owner.stack.quiet end
function H.close(reason)
local owner=H.owner;if not owner then return end
H.owner=nil
local states=owner.stack.states;owner.stack.states={};owner.stack.quiet=nil
for _,state in ipairs(states) do if state.__gen3HubId then native().pop(state.__gen3HubId) end end
owner.__cbeMtBattleIntermissionOpen=nil;owner.__cbeMtBattleFinaleOpen=nil;owner.__cbeMtBattleXPScreen=nil
local xp=owner.__cbeMtBattleXPState;if xp and not xp.__cbeMtBattleAppliedReceipt then owner.__cbeMtBattleXPState=nil end
local session=V.StandaloneHost.session
if session and session.battle and session.battle.__mtbHub then V.MtBattleHubStage.endSession(reason or 'hub-closed') end
end
function H.present(draw) return V.Gen3Screens.present('mt-battle-hub',draw,V.StandaloneHost.renderHubFrame()) end
-- The page on top, over the fight that is still standing behind it.
function H.drawTop(owner)
local state,facade=owner.stack:top(),V.Gen3Runtime.active
if not (state and facade) then return false end
V.Gen3Screens.present('mt-battle-hub',function(w,h) drawState(state,w,h) end,V.StandaloneHost.renderGen3Frame(facade))
return true
end
function H.pump(dt) if H.active() then V.StandaloneHost.update(dt) end end

local function wrapped(text)
local rows={}
for line in (tostring(text or '')..'\n'):gmatch('(.-)\n') do
local row=''
for word in line:gmatch('%S+') do
if #row+#word>46 then rows[#rows+1]={label=row};row=word else row=row=='' and word or row..' '..word end
end
if row~='' then rows[#rows+1]={label=row} end
end
return rows
end
function H.info(owner,text,done)
local state={game=owner,kind='message',items=wrapped((tostring(text or ''):gsub(': ',' - '))),index=0}
state.__cbeMtBattleHubDraw=function(self,viewport)
V.BattleMenuUI.mark(self,'MT. BATTLE',self.items,10,'A: CONTINUE');self.__cbeSubtitle='';self.__cbeFooter='A: CONTINUE'
V.BattleMenuUI.draw(nil,self,viewport)
end
function state:update()
local input=self.game.input
if input and (input:wasPressed('a') or input:wasPressed('b')) then
if self.game.stack:top()==self then self.game.stack:pop() end
if done then done() end
if #self.game.stack.states==0 and not V.Gen3UI.menu and not req('src.core.game3.battle').isActive() then V.Gen3UI.close() end
end
end
owner.stack:push(state)
return true
end

function H.open(back)
if req('src.core.game3.battle').isActive() then return false,'Finish the current battle first' end
V.Gen3UI.close(true);H.close('setup-reopened');V.Gen3Audio.lobby()
back=back or V.Gen3UI.home
local owner=V.Gen3MtBattle.owner()
if not owner then return false,'No active save' end
V.Gen3MtBattle.refresh(owner)
owner.stack.states={};owner.stack.quiet=nil;H.owner=owner
local ok,why=V.MtBattleEntryFlow.start(owner,'wes',back)
if ok then return true end
H.close('setup-failed')
V.Gen3UI.show('MT. BATTLE PREPARATION',{{label='RETRY',run=function() H.open(back) end},{label='BACK',run=back}},
tostring(why or V.StandaloneHost.lastError or 'Summit assets unavailable'),back)
return false,why
end
return H
