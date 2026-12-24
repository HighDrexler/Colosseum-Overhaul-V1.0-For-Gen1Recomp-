-- Colosseum's own battle openings, one picked at random for every battle in every generation.
-- Motion, timing and sound numbers follow GC6E01's opening table (0x80375980) and its draw
-- routines; the pictures and sounds come from the player's disc. The game holds an opening
-- for 2.5 seconds while the battle loads, then dissolves into the arena over one second.
local V=...
local GeneratedAssets=V.GeneratedAssets
local T={}

local STYLE_ID="colosseum_pokeball"
local BALL="assets/transition/wipe_ball00.rgba"
local OUTLINE="assets/transition/wipe_ball01.rgba"
local HOLD,DISSOLVE,RATE=2.5,1.0,60
local MAX_WAIT=8
local WHOOSH,ROLL=1162,1127
local GEN1_STYLES={doublecircle=true,spiralin=true,circle=true,spiralout=true,hstripes=true,shrink=true,vstripes=true,split=true}

local installed,hudInstalled=false,false
local patched={}
local run,lastKind,forcedKind
local pictures,sounds={},{}
local lens
local floor,min,max=math.floor,math.min,math.max

local function log(mod,level,...)
local l=mod and mod.log
if l and type(l[level])=="function" then pcall(l[level],l,...) end
end
local function req(path)
local ok,module=pcall((V and V.engineRequire) or require,path)
if not ok then ok,module=pcall(require,path) end
return ok and type(module)=="table" and module or nil
end
local function now() return love.timer.getTime() end
local function owns(game)
if not (GeneratedAssets.exists(BALL) and GeneratedAssets.exists(OUTLINE)) then return false end
local catalog=V.ArenaCatalog
if catalog and type(catalog.enabled)=="function" then
local ok,on=pcall(catalog.enabled,game)
if ok and not on then return false end
end
return true
end

local function picture(path)
if pictures[path]==nil then
pictures[path]=false
local bytes=GeneratedAssets.read(path)
local ok,image=pcall(function()
local made=love.graphics.newImage(love.image.newImageData(256,256,"rgba8",bytes))
made:setFilter("linear","linear");return made
end)
if ok then pictures[path]=image end
end
return pictures[path] or nil
end
local function play(id,game)
if sounds[id]==nil then
sounds[id]=false
local path=("assets/transition/opening_%04d.wav"):format(id)
local ok,source=pcall(function()
return love.audio.newSource(love.filesystem.newFileData(assert(GeneratedAssets.read(path)),path),"static")
end)
if ok then sounds[id]=source end
end
local source=sounds[id]
if not source then return end
local volume=V.Crowd and V.Crowd.effectsLevel and V.Crowd.effectsLevel(game) or 1
pcall(function() source:stop();source:setLooping(false);source:setVolume(volume);source:play() end)
end

-- Screen space is 480 units high like the original; W follows the window's shape.
local function snapshot(o,alpha,x,y,degrees)
if alpha<=0 then return end
local image=o.image
love.graphics.setColor(1,1,1,alpha)
love.graphics.draw(image,x,y,math.rad(degrees or 0),o.W/image:getWidth(),480/image:getHeight(),image:getWidth()/2,image:getHeight()/2)
end
-- The value drifts at its own speed until the battle is ready, then runs away.
local function drift(o)
local old=o.speed
o.value=o.value+old
if old>=0 then
o.speed=old+.5*o.out;if o.value>=o.limit then o.value=o.limit end
else
o.speed=old-.5*o.out;if o.value<=o.limit then o.value=o.limit end
end
end

local function slide(axisX)
return {sound=WHOOSH,start=function(o)
local sign=love.math.random(2)==1 and 1 or -1
o.speed,o.value,o.limit=.1*sign,0,128/3*sign
end,step=drift,draw=function(o)
local shown=1-o.out
local turn=o.n/(1+45*shown)
local cx=o.W/2
local ax,ay=axisX and o.value or 0,axisX and 0 or o.value
snapshot(o,shown,cx,240)
snapshot(o,.6*shown,cx+ax,240+ay,turn)
snapshot(o,.6*shown,cx+1.5*ax,240+1.5*ay,-1.5*turn)
end}
end

local LENS=[[
extern Image field;
extern vec2 span;
vec4 effect(vec4 color,Image outline,vec2 uv,vec2 pixel){
float a=Texel(outline,uv).a;
return vec4(a>0.5 ? Texel(field,vec2(0.5)+(uv-vec2(0.5))*span).rgb : vec3(0.0),a*color.a);
}]]

local COLS,ROWS=40,30
local ROW=COLS+1
-- Damped wave equation: speed .7, viscosity .001, one step per frame.
local K1=(4-8*.49)/2.001
local K2=(.001-2)/2.001
local K3=2*.49/2.001
local EYE=240/math.tan(math.rad(15))

local openings={
sideways=slide(true),
upright=slide(false),
ballLens={sound=WHOOSH,start=function(o) o.speed,o.value,o.limit=.1/3,0,16/3 end,step=drift,draw=function(o)
local shown=1-o.out
local cx=o.W/2
snapshot(o,shown,cx,240)
snapshot(o,.5*shown,cx+o.value,240)
snapshot(o,.5*shown,cx-o.value,240)
local outline=picture(OUTLINE)
if lens==nil then local ok,shader=pcall(love.graphics.newShader,LENS);lens=ok and shader or false end
if not (outline and lens) then return end
local size=1+o.n/150
lens:send("field",o.image);lens:send("span",{256*size/o.W,256*size/480})
love.graphics.setShader(lens);love.graphics.setColor(1,1,1,shown)
love.graphics.draw(outline,cx,240,0,size,size,128,128)
love.graphics.setShader()
end},
rollingBalls={sound=ROLL,start=function(o)
o.speed,o.value,o.limit=4/3,0,16
o.balls={}
for i,at in ipairs({{-128,364,1},{o.W+128,116,-1}}) do
local trail={y=at[2],way=at[3]}
for j=1,12 do trail[j]={at[1],0} end
o.balls[i]=trail
end
end,step=function(o)
o.value=min(o.limit,o.value+o.speed)
for _,trail in ipairs(o.balls) do
if o.n%4==0 then for j=12,2,-1 do trail[j][1],trail[j][2]=trail[j-1][1],trail[j-1][2] end end
local head=trail[1]
head[1]=max(-256,min(o.W+256,head[1]+trail.way*o.value))
head[2]=(head[2]+trail.way*360*o.value/804.248)%360
end
end,draw=function(o)
local shown=1-o.out
snapshot(o,(1-o.fade)*shown,o.W/2,240)
local ball=picture(BALL);if not ball then return end
for _,trail in ipairs(o.balls) do
for j=12,1,-1 do
love.graphics.setColor(1,1,1,(255-21*(j-1))/255*shown)
love.graphics.draw(ball,trail[j][1],trail.y,math.rad(trail[j][2]),1,1,128,128)
end
end
end},
ripple={sound=WHOOSH,start=function(o)
local z,old={}, {}
for i=1,ROW*(ROWS+1) do z[i],old[i]=0,0 end
local function press(x,y,depth) local i=y*ROW+x+1;z[i]=z[i]-depth end
for _,drop in ipairs({{20,15,16},{6,6,8},{33,23,8},{33,6,8},{6,23,8}}) do
for dy=-1,1 do for dx=-1,1 do press(drop[1]+dx,drop[2]+dy,(dx==0 and dy==0) and drop[3] or drop[3]/2) end end
end
o.z,o.old=z,old
o.points={}
for y=0,ROWS do for x=0,COLS do o.points[#o.points+1]={0,0,x/COLS,y/ROWS} end end
local map={}
for y=0,ROWS-1 do for x=0,COLS-1 do
local a=y*ROW+x+1
local n=#map
map[n+1],map[n+2],map[n+3],map[n+4],map[n+5],map[n+6]=a,a+1,a+ROW,a+1,a+ROW+1,a+ROW
end end
o.mesh=love.graphics.newMesh(o.points,"triangles","stream")
o.mesh:setVertexMap(map)
end,step=function(o)
local z,old=o.z,o.old
for y=1,ROWS-1 do
for i=y*ROW+2,y*ROW+COLS do old[i]=K1*z[i]+K2*old[i]+K3*(z[i+1]+z[i-1]+z[i+ROW]+z[i-ROW]) end
end
o.z,o.old=old,z
end,draw=function(o)
local alpha=(1-o.fade)*(1-o.out)
if alpha<=0 then return end
local z,i=o.z,0
for y=0,ROWS do for x=0,COLS do
i=i+1
local near=EYE/max(60,EYE-16*z[i])
local p=o.points[i]
p[1],p[2]=o.W*(.5+(x/COLS-.5)*near),240+(y*16-240)*near
end end
o.mesh:setVertices(o.points);o.mesh:setTexture(o.image)
love.graphics.setColor(1,1,1,alpha)
love.graphics.draw(o.mesh)
end},
}
local NAMES={"sideways","upright","ballLens","rollingBalls","ripple"}

local function begin(game)
local forced=forcedKind
local kind=forced
while not kind do
local pick=NAMES[love.math.random(#NAMES)]
if pick~=lastKind then kind=pick end
end
lastKind=kind
run={kind=kind,game=game,clock=0,realStart=now(),n=0,out=0,fade=0}
play(openings[kind].sound,game)
return run
end
-- The hold is over when it has been watched, or when nothing is drawing it.
local function held(o) return run~=o or o.failed or o.clock>=HOLD or now()-o.realStart>=HOLD*2 end
local function hand(o) if run==o and not o.handedAt then o.handedAt=now();o.handedFrames=0 end end

local view
local function targetSize()
if view==nil then view=req("src.render.GameViewport") or false end
local w,h=love.graphics.getDimensions()
if view and view.dimensions then w,h=view.dimensions() end
if view and view.setTarget then view.setTarget() end
return w,h
end
local function capture(o)
local source=love.graphics.getCanvas()
if type(source)=="table" then source=source[1] and source[1][1] or source[1] end
if source then
local copy=love.graphics.newCanvas(source:getPixelWidth(),source:getPixelHeight(),{dpiscale=1})
copy:setFilter("linear","linear")
love.graphics.push("all")
love.graphics.origin();love.graphics.setScissor();love.graphics.setShader()
love.graphics.setCanvas(copy);love.graphics.clear(0,0,0,1)
love.graphics.setBlendMode("alpha","premultiplied");love.graphics.setColor(1,1,1,1)
love.graphics.draw(source,0,0,0,copy:getWidth()/source:getWidth(),copy:getHeight()/source:getHeight())
love.graphics.pop()
o.image=copy
elseif not o.asked then
o.asked=true
love.graphics.captureScreenshot(function(data)
local image=love.graphics.newImage(data);image:setFilter("linear","linear");o.image=image
end)
end
end
local function battleReady(o)
if not o.handedAt then return false end
o.handedFrames=o.handedFrames+1
if now()-o.handedAt>MAX_WAIT then return true end
if o.handedFrames<3 then return false end
local cache=V.BattleCache
local status=cache and cache.runtimeStatus and cache.runtimeStatus(o.game)
return not (status and status.waitingForModels and not status.error)
end
local function paint(o)
local w,h=targetSize()
local graphics=love.graphics
if not o.image then capture(o);o.last=now();if not o.image then return end end
local t=now()
local dt=min(.1,max(0,t-(o.last or t)));o.last=t
local opening=openings[o.kind]
o.clock=o.clock+dt
if o.dissolveAt then o.out=min(1,(o.clock-o.dissolveAt)/DISSOLVE)
elseif battleReady(o) then o.dissolveAt=o.clock end
if o.out>=1 then run=nil;return end
o.fade=min(1,o.clock/HOLD)
if not o.W then o.W=480*w/h;opening.start(o) end
o.due=(o.due or 0)+dt*RATE
while o.due>=1 do o.due=o.due-1;o.n=o.n+1;opening.step(o) end
graphics.origin();graphics.setShader();graphics.setScissor();graphics.setBlendMode("alpha")
graphics.scale(h/480)
graphics.setColor(0,0,0,1-o.out);graphics.rectangle("fill",0,0,o.W,480)
opening.draw(o)
end
local function hud(next,game,viewport)
local result=next(game,viewport)
local o=run
if not (o and love and love.graphics) then return result end
if V.BattleCache and V.BattleCache.busy and V.BattleCache.busy() then run=nil;return result end
love.graphics.push("all")
local ok,why=pcall(paint,o)
love.graphics.pop()
if not ok then
o.failed=true;run=nil
log(V.mod,"warn","Battle opening stopped: %s",tostring(why))
end
return result
end

-- Generation 1: the style draws nothing itself, the window overlay does.
local function patchGen1()
local Host=req("src.render.BattleTransition")
if not Host or type(Host.update)~="function" then return false end
if patched[Host] then return true end
patched[Host]=true
local original=Host.update
Host.update=function(self,dt)
if self.style~=STYLE_ID then return original(self,dt) end
local o=self.__colosseumOpening
if not o then o=begin(self.game);self.__colosseumOpening=o end
if held(o) and not self.__colosseumDone then
self.__colosseumDone=true
self.game.stack:pop()
if self.onDone then self.onDone() end
hand(o)
end
end
return true
end

local function patchGen2()
local Host=req("src.ui.gen2.BattleTransition")
if not Host or type(Host.new)~="function" or type(Host.finish)~="function" then return false end
if patched[Host] then return true end
patched[Host]=true
local original=Host.new
Host.new=function(game,opts)
local state=original(game,opts)
-- Another mod's registered style stays in charge.
if type(state)~="table" or state.modDef or not owns(state.game or game) then return state end
if state.world then state.world.bgOverlay=nil end
state.isOpaque=false
local function world(self) if self.world and type(self.world.draw)=="function" then self.world:draw() end end
state.draw=function() end
state.drawWidescreen=world
state.drawsWidescreen=function() return true end
state.wantsFillScale=function() return true end
state.update=function(self)
local o=self.__colosseumOpening
if not o then o=begin(self.game or game);self.__colosseumOpening=o end
if held(o) and not self.finished then self:finish();hand(o) end
end
return state
end
return true
end

local function patchGen3()
local Host=req("src.core.game3.battle_transition")
if not Host or type(Host.tick)~="function" or type(Host.finish)~="function" then return false end
if patched[Host] then return true end
patched[Host]=true
local start,tick,draw,drawWorld,abort=Host.start,Host.tick,Host.draw,Host.drawWorld,Host.abort
local mine
local function current() return mine and Host._active end
Host.start=function(id,opts,done)
mine=nil
local game=V.mod and V.mod.game
if not (opts and opts.headless) and owns(game) then mine={game=game} end
return start(id,opts,done)
end
Host.tick=function(...)
if not current() then return tick(...) end
-- The engine's first tick waits for a poison flash to end.
if (Host._frame or 0)==0 then return tick(...) end
local token=mine
if not token.opening then token.opening=begin(token.game) end
if held(token.opening) then mine=nil;Host.finish();hand(token.opening) end
return true
end
Host.draw=function(...) if not current() then return draw(...) end end
Host.drawWorld=function(...) if not current() then return drawWorld(...) end;return false end
Host.abort=function(...) if mine and mine.opening==run then run=nil end;mine=nil;return abort(...) end
return true
end

function T.install(mod)
local generation=V.GenerationCompat and V.GenerationCompat.current and V.GenerationCompat.current() or 1
if generation==3 then patchGen3() elseif generation==2 then patchGen2() else patchGen1() end
if installed then return true end
if generation==1 and mod.content and mod.content.transitions then
local ok,why=pcall(mod.content.transitions.register,mod.content.transitions,STYLE_ID,{frames=60,draw=function() end})
if not ok then log(mod,"warn","Battle opening registration failed: %s",tostring(why)) end
mod.hooks:wrap("transition.style",function(next,ctx)
local prior=next(ctx)
-- A style picked by another mod wins.
if not GEN1_STYLES[prior] or not owns(ctx and ctx.game or mod.game) then return prior end
return STYLE_ID
end,1200)
end
if not hudInstalled then hudInstalled=true;mod.hooks:wrap("render.hud",hud,30000) end
installed=true
log(mod,"info","Colosseum battle openings active for Generation %d",generation)
return true
end
function T.resetRuntime()
run=nil;pictures={};sounds={}
return true
end
-- Pins one opening by name; nil goes back to random.
function T.force(kind) forcedKind=openings[kind] and kind or nil;return forcedKind end
function T.status()
return {installed=installed,openings=NAMES,active=run and run.kind or false,last=lastKind or false,
dissolving=run and run.dissolveAt~=nil or false,frame=run and run.n or 0,holdSeconds=HOLD,dissolveSeconds=DISSOLVE}
end
return T
