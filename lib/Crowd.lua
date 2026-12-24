-- The people in the stands: how lively they are, how they sound and how sharp they look.
-- Everything here runs on real time, so a faster battle does not turn them into a blur.
local V=...
local req=V.engineRequire or require
local C={mood=0,energy=0,clock=0,gain=0,roar=0}
local QUIET,LOUD=.14,.34
local ROAR=.29
local floor,exp,min,max=math.floor,math.exp,math.min,math.max
local marks=setmetatable({},{__mode="k"})
local voice
local battle,age,speed=nil,0,1
local last

local failed={}
local function now() return love.timer.getTime() end
local function game() return V.Gen3Runtime and V.Gen3Runtime.game or V.mod.game end
local function session()
local s=V.StandaloneHost and V.StandaloneHost.session
return s and s.started and s.context and s or nil
end
function C.enabled(g)
g=g or game()
local p=g and V.BattleSettings and V.BattleSettings.prefs(g)
return not (p and p.crowdNoiseEnabled==false)
end
-- What the fighters do -----------------------------------------------------------
function C.excite(amount)
C.energy=min(1,C.energy+amount/speed^.6*(1-C.energy*.5))
end
local function sense(ctx)
for actor in pairs(V.GroundShadow and V.GroundShadow.drawn or {}) do
local row=marks[actor]
if not row then
row={};marks[actor]=row
C.excite(.4)
end
local hit=tonumber(actor.hitAge)
if hit and (not row.hit or hit<row.hit) then C.excite(.55) end
row.hit=hit
if actor.state=="attack" and row.state~="attack" then C.excite(.2) end
row.state=actor.state
if actor.faintAge and not row.faint then row.faint=true;C.excite(1) end
end
local result=tostring(ctx.battle and ctx.battle.result or ""):lower()
if result=="win" or result=="victory" then C.energy=max(C.energy,.8) end
end
-- How they sound -------------------------------------------------------------------
local function level(g)
local ok,A=pcall(req,"src.core.game3.audio")
if ok and type(A)=="table" and V.Gen3Runtime and V.Gen3Runtime.active then return tonumber(A._sfxVolume) or 1 end
local o=g and (g.save and g.save.options or g.options)
return max(0,min(7,tonumber(o and o.sfxVol) or 7))/7
end
-- The player's own effects volume, 0..1, in whichever game this is.
function C.effectsLevel(g) return level(g) end
local function hush()
if voice then
for _,s in ipairs({voice.base,voice.roar}) do pcall(s.stop,s);pcall(s.release,s) end
end
voice=nil
end
local function speak(arena)
local A=V.CrowdAmbience
local path=A and A.path(arena)
if not path or failed[path] then return nil end
if voice and voice.path==path then return voice end
hush()
local ok,made=pcall(function()
local bytes=assert(V.GeneratedAssets.fileData(path,arena.."_crowd.wav"))
local data=love.sound.newSoundData(bytes)
local base=love.audio.newSource(data,"static")
local roar=love.audio.newSource(data,"static")
base:setLooping(true);roar:setLooping(true)
-- A second, brighter copy out of step with the first hides the short loop, and is what swells when they cheer.
roar:setPitch(1.13);roar:seek(data:getDuration()*.43)
pcall(base.setFilter,base,{type="lowpass",volume=1,highgain=.55})
return {path=path,base=base,roar=roar}
end)
if not ok then failed[path]=true;C.error=tostring(made);return nil end
voice=made
return voice
end
local function set(source,gain)
source:setVolume(gain)
if not source:isPlaying() then source:play() end
end
local function sound(dt,s,g)
local arena=s and s.context.arena and s.context.arena._cbeArenaId
local people=arena and V.Arena and V.Arena:audience(arena) or 0
C.people=people
-- No one in the stands, no sound. A thin crowd, like Orre Colosseum's, does not make a full one's noise.
local want=people>0 and C.enabled(g) and love.audio and speak(arena) and level(g)*min(1,(people/200)^.6) or 0
local loud=want*(QUIET+(LOUD-QUIET)*C.mood)
C.gain=C.gain+(loud-C.gain)*(1-exp(-dt/(want>0 and .35 or .22)))
C.roar=C.roar+(want*ROAR*C.mood^1.4-C.roar)*(1-exp(-dt/(want>0 and .2 or .22)))
if not voice then return end
if want<=0 and C.gain<.004 then hush();C.gain,C.roar=0,0;return end
local ok,why=pcall(function() set(voice.base,C.gain);set(voice.roar,C.roar) end)
if not ok then C.error=tostring(why);hush() end
end
-- The sounds were just made for a cache that had none.
function C.refresh() failed={} end
-- Once a drawn frame, in and out of battle.
function C.tick()
local at=now()
local dt=max(0,min(.1,at-(last or at)));last=at
if V.CacheTopUp then V.CacheTopUp.tick(at) end
local s,g=session(),game()
local now_=s and s.battle or nil
if now_~=battle then
battle,age=now_,0
if battle then C.energy,C.mood=.45,.2 end
end
if s then
age=age+dt
speed=max(1,V.BattleTempo and V.BattleTempo.presentationRate(s.context.game or g) or 1)
sense(s.context)
end
C.energy=C.energy*exp(-dt/1.7)
C.mood=C.mood+(C.energy-C.mood)*(1-exp(-dt/(C.energy>C.mood and .13 or .7)))
C.clock=(C.clock+dt*(.5+2.4*C.mood))%4096
sound(dt,s,g)
end
-- How they move ---------------------------------------------------------------------
-- Every card shows one of four poses from its picture. The original flips the whole stand at once; here each card keeps its own time.
C.vertex=[[
uniform vec4 crowdMotion;
uniform vec2 crowdCell;
vec4 moveCrowd(vec4 p,float phase) {
  if (crowdMotion.w<.5) return p;
  phase=floor(phase*255.0+.5)/255.0;
  float beat=crowdMotion.x*(.8+.4*phase)+phase*61.0;
  float n=floor(beat);
  float pick=fract(sin(n*12.9898+phase*78.233)*43758.5453);
  vec2 cell=vec2(step(.5,fract(pick*7.0)),step(.5,fract(pick*3.0)));
  VaryingTexCoord.xy+=cell*.5-crowdCell;
  p.y+=crowdMotion.z*step(fract(pick*11.0+.13),crowdMotion.y)*sin(3.14159265*(beat-n));
  return p;
}
]]
local STILL={0,0,0,0}
local motion={0,0,0,1}
function C.pose(g)
local cell=g.crowdCell
if cell==nil then
cell=false
local mesh=g.mesh
local u0,u1,v0,v1=9,-9,9,-9
for i=1,mesh:getVertexCount() do
local _,_,_,u,v=mesh:getVertex(i)
u0,u1,v0,v1=min(u0,u),max(u1,u),min(v0,v),max(v1,v)
end
if u0>-.02 and u1<1.02 and v0>-.02 and v1<1.02 and u1-u0<.53 and v1-v0<.53 then
local low,high=math.huge,-math.huge
for i=1,min(3,mesh:getVertexCount()) do local _,y=mesh:getVertex(i);low,high=min(low,y),max(high,y) end
cell={floor(u0*2+.1)*.5,floor(v0*2+.1)*.5,height=high-low}
end
g.crowdCell=cell
end
if not cell then return STILL,STILL end
motion[1],motion[2],motion[3]=C.clock,C.mood,cell.height*(.02+.05*C.mood)
return motion,cell
end
-- The pictures are 64 pixels a person. Rounding their stair-steps off once keeps faces and hands readable up close.
local DOUBLE=[[
uniform vec2 size;
bool same(vec4 a,vec4 b) { return abs(a.a-b.a)<.5 && dot(abs(a.rgb*a.a-b.rgb*b.a),vec3(1.0))<.22; }
vec4 effect(vec4 c,Image t,vec2 uv,vec2 px) {
  vec2 at=uv*size,cell=(floor(at)+.5)/size,d=1.0/size;
  vec4 p=Texel(t,cell),up=Texel(t,cell-vec2(0.0,d.y)),down=Texel(t,cell+vec2(0.0,d.y)),left=Texel(t,cell-vec2(d.x,0.0)),right=Texel(t,cell+vec2(d.x,0.0));
  vec2 f=fract(at);
  vec4 h=f.x<.5?left:right,o=f.x<.5?right:left,v=f.y<.5?up:down,w=f.y<.5?down:up;
  return same(h,v)&&!same(h,w)&&!same(v,o)?mix(h,v,.5):p;
}
]]
local SOFTEN=[[
uniform vec2 size;
vec4 effect(vec4 c,Image t,vec2 uv,vec2 px) {
  vec2 d=1.0/size;vec3 rgb=vec3(0.0),near=vec3(0.0);float a=0.0,n=0.0;
  for (int y=-1;y<=1;y++) for (int x=-1;x<=1;x++) {
    float w=(x==0?2.0:1.0)*(y==0?2.0:1.0)/16.0;
    vec4 s=Texel(t,uv+vec2(float(x),float(y))*d);
    rgb+=s.rgb*s.a*w;a+=s.a*w;
  }
  for (int y=-2;y<=2;y++) for (int x=-2;x<=2;x++) {
    vec4 s=Texel(t,uv+vec2(float(x),float(y))*d*2.0);near+=s.rgb*s.a;n+=s.a;
  }
  /* Colour runs a little past the outline so smaller copies do not pick up a dark rim. */
  return vec4(a>.001?rgb/a:near/max(n,.001),clamp((a-.5)*2.2+.34,0.0,1.0));
}
]]
local shaders
function C.picture(data)
local ok,out=pcall(function()
local G=love.graphics
local w,h=data:getDimensions()
if max(w,h)>256 then return data end
shaders=shaders or {double=G.newShader(DOUBLE),soften=G.newShader(SOFTEN)}
local source=G.newImage(data);source:setFilter("nearest","nearest")
local held={source}
local function pass(shader,from,scale)
local fw,fh=from:getDimensions()
local canvas=G.newCanvas(fw*scale,fh*scale,{dpiscale=1});canvas:setFilter("nearest","nearest");held[#held+1]=canvas
shader:send("size",{fw,fh})
G.push("all");G.reset();G.setCanvas(canvas);G.clear(0,0,0,0);G.setBlendMode("replace","premultiplied");G.setShader(shader)
G.draw(from,0,0,0,scale,scale);G.pop()
return canvas
end
local at=source
repeat at=pass(shaders.double,at,2) until at:getWidth()>=512 or at:getWidth()>=w*4
at=pass(shaders.soften,at,1)
local result=at:newImageData()
for _,x in ipairs(held) do x:release() end
return result
end)
if not ok then C.pictureError=tostring(out);return data end
return out
end
function C.status()
return {people=C.people,mood=C.mood,energy=C.energy,gain=C.gain,roar=C.roar,topUp=V.CacheTopUp and V.CacheTopUp.status(),enabled=C.enabled(),
playing=voice~=nil,path=voice and voice.path,error=C.error,pictureError=C.pictureError}
end
return C
