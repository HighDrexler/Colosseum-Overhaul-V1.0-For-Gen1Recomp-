local V=...
local M={}

M.DENSE_STRIDE=48
M.DENSE_FORMAT={
{"VertexPosition","float",3},
{"VertexTexCoord","float",2},
{"SourceColor","float",4},
{"VertexNormal","float",3},
{"BreathPosition","float",3},
{"LookPosition","float",3},
{"Gesture1Position","float",3},
{"Gesture2Position","float",3},
{"Gesture3Position","float",3},
{"Gesture4Position","float",3},
{"Gesture5Position","float",3},
{"Reaction1Position","float",3},
{"Reaction2Position","float",3},
{"Reaction3Position","float",3},
{"Reaction4Position","float",3},
{"Reaction5Position","float",3},
}

M.COMPACT_STRIDE=24
M.COMPACT_FORMAT={
{"VertexPosition","float",3},
{"VertexTexCoord","float",2},
{"SourceColor","float",4},
{"VertexNormal","float",3},
{"BreathPosition","float",3},
{"LookPosition","float",3},
{"ActionAPosition","float",3},
{"ActionBPosition","float",3},
}

M.POSE_OFFSET={
breath=13,look=16,
gesture1=19,gesture2=22,gesture3=25,gesture4=28,gesture5=31,
reaction1=34,reaction2=37,reaction3=40,reaction4=43,reaction5=46,
}
M.ACTION_KEYS={
"gesture1","gesture2","gesture3","gesture4","gesture5",
"reaction1","reaction2","reaction3","reaction4","reaction5",
}

M.ATTRIBUTE={
gesture1="Gesture1Position",gesture2="Gesture2Position",gesture3="Gesture3Position",
gesture4="Gesture4Position",gesture5="Gesture5Position",
reaction1="Reaction1Position",reaction2="Reaction2Position",reaction3="Reaction3Position",
reaction4="Reaction4Position",reaction5="Reaction5Position",
}

M.VERTEX=[[
uniform mat4 vp; uniform mat4 model;
uniform float breathMix; uniform float lookMix;
uniform float actionAMix; uniform float actionBMix; uniform float sourcePoseGain;
uniform float nativeTrackMix; uniform float nativeTrackEnabled;
attribute vec3 VertexNormal;
attribute vec4 SourceColor;
attribute vec3 BreathPosition;
attribute vec3 LookPosition;
attribute vec3 ActionAPosition;
attribute vec3 ActionBPosition;
varying vec3 worldPos; varying vec3 worldNormal; varying vec3 restPos;
varying vec4 sourceColor;
vec4 position(mat4 transform_projection, vec4 vertex_position) {
  vec3 base=vertex_position.xyz;
  float a=max(actionAMix,0.0)*sourcePoseGain;
  float b=max(actionBMix,0.0)*sourcePoseGain;
  float sum=a+b;
  float action=clamp(sum,0.0,1.0);
  vec3 p=base;
  if (sum>0.0001) {
    vec3 target=(ActionAPosition*a+ActionBPosition*b)/sum;
    p=mix(base,target,action);
  }
  float secondary=1.0-action;
  p+=(BreathPosition-base)*breathMix*secondary*(1.0-nativeTrackEnabled);
  p+=(LookPosition-base)*lookMix*secondary*(1.0-nativeTrackEnabled);
  vec4 world=model*vec4(p,1.0); worldPos=world.xyz;
  restPos=(model*vec4(mix(base,p,nativeTrackEnabled),1.0)).xyz;
  sourceColor=SourceColor;
  vec3 n=mix(VertexNormal,mix(BreathPosition,LookPosition,nativeTrackMix),nativeTrackEnabled*action);
  worldNormal=normalize((model*vec4(normalize(n),0.0)).xyz);
  return vp*world;
}]]

-- Trainers stand under the same stage lights as the Pokémon, with their own disc materials.
M.PIXEL=[[
uniform vec3 cameraEye;
uniform vec4 tintColor;
uniform vec4 materialColor;
uniform vec3 materialAmbient;
uniform vec4 materialGloss;
uniform float useTexture;
uniform float unlit;
uniform float opacity;
uniform float castShadow;
uniform float sourceVertexColor;
uniform float sourceVertexAlpha;
uniform float alphaComp0; uniform float alphaRef0; uniform float alphaOp;
uniform float alphaComp1; uniform float alphaRef1;
varying vec3 worldPos;
varying vec3 restPos;
varying vec3 worldNormal;
varying vec4 sourceColor;
]]..V.StageLight.GLSL..V.StageLight.POSED..[[
bool sourceAlphaCompare(float value,float mode,float refValue) {
  float a=floor(clamp(value,0.0,1.0)*255.0+0.5);
  float r=floor(clamp(refValue,0.0,255.0)+0.5);
  if (mode<0.5) return false;
  if (mode<1.5) return a<r;
  if (mode<2.5) return a==r;
  if (mode<3.5) return a<=r;
  if (mode<4.5) return a>r;
  if (mode<5.5) return a!=r;
  if (mode<6.5) return a>=r;
  return true;
}
bool sourceAlphaPass(float value) {
  bool a=sourceAlphaCompare(value,alphaComp0,alphaRef0);
  bool b=sourceAlphaCompare(value,alphaComp1,alphaRef1);
  if (alphaOp<0.5) return a && b;
  if (alphaOp<1.5) return a || b;
  if (alphaOp<2.5) return a != b;
  return a == b;
}
vec4 effect(vec4 color, Image texture, vec2 uv, vec2 screen) {
  vec4 texel=Texel(texture,uv);
  float sourceA=mix(1.0,texel.a,useTexture)*materialColor.a*mix(1.0,sourceColor.a,sourceVertexAlpha);
  if (!sourceAlphaPass(sourceA)) discard;
  if (castShadow>0.5) return vec4(vec3(opacity),1.0);
  float a=sourceA*tintColor.a*opacity*color.a;
  vec3 rgb=mix(materialColor.rgb,texel.rgb*materialColor.rgb,useTexture)*mix(vec3(1.0),sourceColor.rgb,sourceVertexColor);
  if (unlit<0.5) {
    vec3 view=normalize(cameraEye-worldPos);
    vec3 n=posedNormal(normalize(worldNormal),restPos,worldPos);
    n=normalize(n-2.0*min(dot(n,view),0.0)*view);
    rgb*=stageChannel(n,worldPos,materialAmbient,vec3(1.0));
    rgb+=materialGloss.rgb*stageGloss(n,worldPos,view,materialGloss.a);
    rgb=min(rgb*(1.0+0.10*pow(1.0-clamp(dot(n,view),0.0,1.0),3.0)),vec3(1.0));
  }
  return vec4(rgb*tintColor.rgb,a);
}
]]
function M.cast(shader,groups)
shader:send("castShadow",1)
for _,grp in ipairs(groups) do
if grp.mesh and not grp.xlu then
shader:send("useTexture",grp.textured and 1 or 0)
love.graphics.draw(grp.mesh)
end
end
shader:send("castShadow",0)
love.graphics.setShader()
end
local HALF={.5,.5,.5}
local MATTE={0,0,0,50}
function M.sendSurface(shader,grp)
shader:send("unlit",grp.useDiffuseLighting==false and 1 or 0)
shader:send("materialAmbient",grp.ambient or HALF)
shader:send("materialGloss",grp.gloss or MATTE)
end

function M.densePose(row,key)
local i=M.POSE_OFFSET[key] or 1
return tonumber(row and row[i]) or tonumber(row and row[1]) or 0,
tonumber(row and row[i+1]) or tonumber(row and row[2]) or 0,
tonumber(row and row[i+2]) or tonumber(row and row[3]) or 0
end

function M.staticCompactVertex(x,y,z,u,v,nx,ny,nz)
nx,ny,nz=nx or 0,ny or 1,nz or 0
return {x,y,z,u,v,1,1,1,1,nx,ny,nz,x,y,z,x,y,z,x,y,z,x,y,z}
end

function M.staticDenseVertex(x,y,z,u,v,nx,ny,nz)
nx,ny,nz=nx or 0,ny or 1,nz or 0
local row={x,y,z,u,v,1,1,1,1,nx,ny,nz}
for _=1,12 do row[#row+1]=x;row[#row+1]=y;row[#row+1]=z end
return row
end

function M.compactVertex(row,keyA,keyB)
local bx,by,bz=M.densePose(row,nil)
local brx,bry,brz=M.densePose(row,"breath")
local lx,ly,lz=M.densePose(row,"look")
local ax,ay,az=M.densePose(row,keyA)
local bx2,by2,bz2=M.densePose(row,keyB)
return {bx,by,bz,tonumber(row[4]) or 0,tonumber(row[5]) or 0,
tonumber(row[6]) or 1,tonumber(row[7]) or 1,tonumber(row[8]) or 1,tonumber(row[9]) or 1,
tonumber(row[10]) or 0,tonumber(row[11]) or 1,tonumber(row[12]) or 0,
brx,bry,brz,lx,ly,lz,ax,ay,az,bx2,by2,bz2}
end

function M.actionPair(motion)
motion=motion or {}
local keyA,keyB,wA,wB=nil,nil,0,0
for _,key in ipairs(M.ACTION_KEYS) do
local w=math.max(0,tonumber(motion[key]) or 0)
if w>wA then keyB,wB=keyA,wA;keyA,wA=key,w
elseif w>wB then keyB,wB=key,w end
end
return keyA,wA,keyB,wB
end

local attachStyle=nil
local probed=false

local function probeAttach()
if probed then return attachStyle end
probed=true;attachStyle=false
if not (love and love.graphics and type(love.graphics.newMesh)=="function") then return attachStyle end
local ok,m=pcall(love.graphics.newMesh,M.DENSE_FORMAT,3,"triangles","static")
if not ok or not m or type(m.attachAttribute)~="function" then return attachStyle end

if pcall(m.attachAttribute,m,"ActionAPosition",m,"pervertex","Gesture1Position") then attachStyle="step4"

elseif pcall(m.attachAttribute,m,"ActionAPosition",m,"Gesture1Position") then attachStyle="name3" end
pcall(function() if m.release then m:release() end end)
return attachStyle
end

function M.mode()
return probeAttach() and "attached" or "dynamic"
end
function M.attachStyle() return probeAttach() end
function M.dense() return M.mode()=="attached" end

local function attachOne(mesh,sourceAttr,slot)
if attachStyle=="step4" then
return pcall(mesh.attachAttribute,mesh,slot,mesh,"pervertex",sourceAttr)
end
return pcall(mesh.attachAttribute,mesh,slot,mesh,sourceAttr)
end

M.rebinds=0
M.rewrites=0

function M.materialOrder(groups)
local order={}
for pass=1,2 do
for _,g in ipairs(groups or {}) do
if (g.xlu and 2 or 1)==pass then order[#order+1]=g end
end
end
return order
end

function M.textureWrap(spec,group,id)
local s,t=spec.wrapS,spec.wrapT

if s==nil and t==nil and id=="nascour" and spec.w==16 and spec.h==8
and tonumber(group and group.renderFlags)==0x60006013 then s,t=1,1 end
local function wrap(v)
if tonumber(v)==1 then return "repeat" end
if tonumber(v)==2 then return "mirroredrepeat" end
return "clamp"
end
return wrap(s),wrap(t)
end

local GX_COMPARE={
[0]="never",[1]="less",[2]="equal",[3]="lequal",
[4]="greater",[5]="notequal",[6]="gequal",[7]="always",
}
local function flag(v,bit) return math.floor((tonumber(v) or 0)/bit)%2==1 end

function M.materialChannels(group,animated)
group=group or {}
local flags=tonumber(group.renderFlags)
local diffuseMode=flags and flags%4 or (group.useVertexColor and 3 or 1)
if diffuseMode==0 then diffuseMode=1 end
local alphaMode=flags and math.floor(flags/0x2000)%4 or (group.useVertexAlpha and 3 or 1)
if alphaMode==0 then alphaMode=diffuseMode end
local d=animated and animated.diffuse or group.diffuse or {1,1,1}
local alpha=tonumber(animated and animated.alpha) or tonumber(group.alpha) or 1
return {
color={diffuseMode==2 and 1 or (d[1] or 1),
diffuseMode==2 and 1 or (d[2] or 1),
diffuseMode==2 and 1 or (d[3] or 1),alphaMode==2 and 1 or alpha},
vertexColor=diffuseMode>=2 and 1 or 0,
vertexAlpha=alphaMode>=2 and 1 or 0,
}
end

function M.materialState(group,animated)
group=group or {}
local p=type(group.pe)=="table" and group.pe or nil
local state={exact=true}
if p then
local f=tonumber(p.flags) or 0
state.depthCompare=flag(f,0x10) and (GX_COMPARE[tonumber(p.zComp) or 3] or "lequal") or "always"
state.depthWrite=flag(f,0x20)
state.alphaComp0=tonumber(p.alphaComp0) or 7;state.alphaRef0=tonumber(animated and animated.ref0) or tonumber(p.ref0) or 0
state.alphaOp=tonumber(p.alphaOp) or 0
state.alphaComp1=tonumber(p.alphaComp1) or 7;state.alphaRef1=tonumber(animated and animated.ref1) or tonumber(p.ref1) or 0
state.blendType=tonumber(p.type) or 0;state.srcFactor=tonumber(p.srcFactor) or 4;state.dstFactor=tonumber(p.dstFactor) or 5
else
local f=tonumber(group.renderFlags) or 0
state.depthCompare=flag(f,0x08000000) and "always" or "lequal"
state.depthWrite=not flag(f,0x20000000)
if flag(f,0x40000000) and not flag(f,0x20000000) then
state.alphaComp0=4;state.alphaRef0=0;state.alphaOp=0;state.alphaComp1=4;state.alphaRef1=0
else
state.alphaComp0=7;state.alphaRef0=0;state.alphaOp=0;state.alphaComp1=7;state.alphaRef1=0
end
state.blendType=flag(f,0x40000000) and 1 or 0;state.srcFactor=4;state.dstFactor=5
end
if state.blendType==0 then state.blendMode="replace"
elseif state.blendType==1 and state.srcFactor==4 and state.dstFactor==5 then state.blendMode="alpha"
else state.blendMode="alpha";state.exact=false end
return state
end

function M.applyMaterialState(group,animated,opacity)
local s=M.materialState(group,animated)
-- A solid material overwrites the picture, alpha and all, so a trainer that is part faded needs blending or it turns black.
if s.blendMode=="replace" and (opacity or 1)<1 then s.blendMode="alpha" end
if love and love.graphics then
if love.graphics.setDepthMode then pcall(love.graphics.setDepthMode,s.depthCompare,s.depthWrite) end
if love.graphics.setBlendMode then
local ok=pcall(love.graphics.setBlendMode,s.blendMode,"alphamultiply")
if not ok then pcall(love.graphics.setBlendMode,s.blendMode) end
end
end
return s
end

function M.textureImage(spec,bytes,wrapS,wrapT)
local ok,image=pcall(function()
local data=love.image.newImageData(spec.w,spec.h,"rgba8",bytes)
local img=love.graphics.newImage(data,{mipmaps=true})
data:release()
local minFilt=tonumber(spec.effectiveMinFilt)
if minFilt==nil then local raw=tonumber(spec.minFilt) or 5;minFilt=spec.mipmap and raw or raw%2 end
local magName=(tonumber(spec.magFilt) or 1)==0 and "nearest" or "linear"
img:setFilter(minFilt%2==0 and "nearest" or "linear",magName,minFilt%2==0 and 1 or 8)
img:setMipmapFilter("linear",.35)
img:setWrap(wrapS or "clamp",wrapT or "clamp")
return img
end)
if ok then return image end
return nil,tostring(image)
end
local POSE_NAMES={"breath","look","gesture1","gesture2","gesture3","gesture4","gesture5",
"reaction1","reaction2","reaction3","reaction4","reaction5"}
local function color(v,default) v=type(v)=="table" and v or {};return {tonumber(v[1]) or default,tonumber(v[2]) or default,tonumber(v[3]) or default} end
function M.renderGroup(g,mesh,image)
local renderFlags=tonumber(g.renderFlags) or 0
local alphaMode=math.floor(renderFlags/0x2000)%4
local shine=color(g.specular,0)
if math.floor(renderFlags/8)%2==0 then shine={0,0,0} end
shine[4]=tonumber(g.shininess) or 50
if image then mesh:setTexture(image) end
return {mesh=mesh,material=g.material,image=image,textured=image~=nil,
diffuse=color(g.diffuse,1),ambient=color(g.ambient,.5),gloss=shine,specular=color(g.specular,0),shininess=tonumber(g.shininess) or 0,
alpha=tonumber(g.alpha) or 1,xlu=g.xlu==true,noz=g.noz==true,
pe=g.pe,useConstant=g.useConstant==true,useVertexColor=g.useVertexColor==true,
useVertexAlpha=alphaMode==2 or alphaMode==3,useDiffuseLighting=g.useDiffuseLighting~=false,
renderFlags=renderFlags,shadow=g.shadow==true,effect=g.effect==true}
end
function M.loadPacked(cache,id)
if not M.dense() then return nil,"mesh attribute API unavailable" end
local runtime=V.RuntimeMeshCache
local data,why=runtime.readPack(cache.bodyPack);if not data then return nil,why end
local groups,textures={},{}
local function fail(err)
for _,g in ipairs(groups) do g.mesh:release() end
for _,image in pairs(textures) do image:release() end
data:release()
return nil,err
end
for i,g in ipairs(cache.groups) do
local image
local t=g.texture
if t then
local wrapS,wrapT=M.textureWrap(t,g,id)
local key=t.offset..wrapS..wrapT
image=textures[key]
if not image then
local view=love.data.newDataView(data,t.offset,t.w*t.h*4)
image,why=M.textureImage(t,view,wrapS,wrapT)
view:release()
if not image then return fail(why) end
textures[key]=image
end
end
local mesh;mesh,why=runtime.meshFromPack(M.DENSE_FORMAT,data,g,M.DENSE_STRIDE,"static")
if not mesh then return fail(("mesh %d: %s"):format(i,tostring(why))) end
groups[i]=M.renderGroup(g,mesh,image)
end
local function joints(slot)
local out={}
for i=1,cache.joints.count do out[i]={love.data.unpack("fff",data,cache.joints.offset+(slot*cache.joints.count+i-1)*12+1)} end
return out
end
local base,poses={},{}
if cache.joints then
base=joints(0);for slot,name in ipairs(POSE_NAMES) do poses[name]=joints(slot) end
end
data:release()
return {groups=groups,textures=textures,bounds=cache.bounds,source=cache.source,jointPositions=base,jointParents=cache.jointParents,
poseJointPositions=poses,releaseJoint=tonumber(cache.releaseJoint),releaseSide=tonumber(cache.releaseSide),
releaseJointScore=tonumber(cache.releaseJointScore),runtimeSidecar=true}
end
local TRACK_FORMAT={{"NativePosition","float",3},{"NativeNormal","float",3}}
local function nativeRole(kind)
if not kind then return "idle" end
if kind=="brace" or kind=="concern" or kind=="frustration" or kind=="defeat" then return "reaction" end
return "gesture"
end

function M.sourceFps(track)
local fps=tonumber(track and track.fps) or 30
if track and tonumber(track.version)==1 and fps==60 then return 30 end
return fps>0 and fps or 30
end
-- A held pose repeats, so how long it stands is ours to say.
local HOLD={opening=.9,command=1.15,recall=1.15,brace=1.0,concern=1.4,approval=1.5,frustration=2.4,defeat=2.4,victory=2.4}
local function rate(track,clip) return tonumber(clip.fps) or M.sourceFps(track) end
function M.loops(track,kind)
local clip=track and track.roles and track.roles[kind]
return clip and clip.loop==true or false
end
function M.sourceDuration(track,kind)
local role=(kind and track and track.roles and track.roles[kind]) and kind or nativeRole(kind)
local clip=track and track.roles and track.roles[role]
local finish=clip and tonumber(clip.endFrame)
if not finish or finish<=0 then return nil end
return clip.loop and HOLD[kind] or finish/rate(track,clip),clip,role
end
-- Only the clips a battle opens with are read with the model; the rest follow one at a time.
local function fetch(clip,groups)
if clip.data then return true end
clip.data=V.RuntimeMeshCache.readPack(clip.pack)
if clip.data then
for gi,g in ipairs(clip.groups) do
if not groups[gi].mesh or groups[gi].mesh:getVertexCount()~=g.vertices or g.offset+g.vertices*24*clip.count>clip.data:getSize() then clip.data=nil;break end
end
end
return clip.data~=nil
end
M.generation=0
-- A model already standing by takes on clips that arrived since.
function M.renew(entry,id)
if not entry or entry.generation==M.generation then return end
entry.generation=M.generation
if entry.nativeTrack and entry.nativeTrack.version==2 then return end
M.releaseTracks(entry.groups)
entry.nativeTrack=M.loadTracks(id,entry.groups)
end
function M.loadTracks(id,groups)
if not probeAttach() then return nil end
local runtime=V.RuntimeMeshCache
if not (runtime and runtime.readLua and V.GeneratedAssets) then return nil end
local fresh=("cache/trainers/%s/native_v1/clips.lua"):format(id)
local track=V.GeneratedAssets.exists(fresh) and runtime.readLua(fresh)
runtime.invalidateLua(fresh)
if type(track)=="table" and track.version==2 and track.roles and track.roles.idle then
track.waiting={}
for role,clip in pairs(track.roles) do
if not (clip.pack and clip.count>=2 and clip.endFrame>0 and #clip.groups==#groups) then return nil end
if role=="idle" or role=="throw" then if not fetch(clip,groups) then return nil end
elseif not clip.data and not track.waiting[clip] then track.waiting[clip]=true end
end
track.groups=groups
for gi,g in ipairs(groups) do g.nativeTrack=track;g.nativeGroupIndex=gi end
return track
end
local path=("cache/trainers/%s/native_v1/index.lua"):format(id)
track=runtime.readLua(path)
runtime.invalidateLua(path)
if type(track)~="table" or track.version~=1 or not track.roles then return nil end
local loaded={}
for role,clip in pairs(track.roles) do
if not (clip.count and clip.count>=2 and clip.endFrame and clip.endFrame>0 and type(clip.groups)=="table" and #clip.groups==#groups) then return nil end
local bytes={}
if clip.pack then
if not clip.data then
clip.data=runtime.readPack(clip.pack)
if not clip.data then return nil end
for gi,g in ipairs(clip.groups) do
if not groups[gi].mesh or groups[gi].mesh:getVertexCount()~=g.vertices or g.offset+g.vertices*24*clip.count>clip.data:getSize() then return nil end
end
end
else for gi,g in ipairs(clip.groups) do
if not groups[gi].mesh then return nil end
local data=loaded[g.path] or (clip.bytes and clip.bytes[gi]) or V.GeneratedAssets.read(g.path)
if type(data)~="string" or #data~=g.vertices*24*clip.count then return nil end
loaded[g.path]=data;bytes[gi]=data
end
clip.bytes=bytes
end
end
for gi,g in ipairs(groups) do g.nativeTrack=track;g.nativeGroupIndex=gi end
return track
end
local function jointAt(clip,frame,index)
if not clip then return nil end
if clip.jointOffset then
if frame<1 or frame>clip.count or index<1 or index>clip.jointCount then return nil end
local x,y,z=love.data.unpack("fff",clip.data,clip.jointOffset+((frame-1)*clip.jointCount+index-1)*12+1)
return {x,y,z}
end
local row=clip.joints and clip.joints[frame]
return row and row[index]
end
local function throwMatrix(clip,frame)
local part=clip and clip.throwPart
if not part then return nil end
if part.offset then
if frame<1 or frame>clip.count then return nil end
local row={love.data.unpack("ffffffffffff",clip.data,part.offset+(frame-1)*48+1)}
row[13]=nil
return row
end
return part.matrices and part.matrices[frame]
end
local function frameData(clip,gi,frame)
local g=clip.groups[gi];local stride=g.vertices*24
if clip.data then return love.data.newDataView(clip.data,g.offset+(frame-1)*stride,stride),g.vertices end
return love.data.newByteData(clip.bytes[gi]:sub((frame-1)*stride+1,frame*stride)),g.vertices
end
function M.resultHoldFrame(track,kind)
if kind~='defeat' then return nil end
local role=track and track.roles and (track.roles[kind] and kind or 'reaction')
local clip=role and track.roles[role]
if not clip then return nil end
if clip.defeatHoldFrame then return clip.defeatHoldFrame end
local ref={};for ji=5,22 do ref[ji]=jointAt(track.roles.idle,1,ji) end
local hold=clip.endFrame
if ref[5] and clip.count>1 then
local peak,peakFrame,last=0,0,0
for fi=1,clip.count do
local score=0;local root=jointAt(clip,fi,5)
if root then
for ji=5,22 do
local joint=ref[ji] and jointAt(clip,fi,ji);if not joint then break end
for axis=1,3 do
local delta=(joint[axis]-root[axis])-(ref[ji][axis]-ref[5][axis])
score=score+delta*delta
end
end
end
if score>peak then peak=score;peakFrame=fi-1 end
last=score
end

if peak>1e-8 and last<peak*.55 then hold=peakFrame end
end
clip.defeatHoldFrame=hold
return hold
end
function M.trackSample(track,kind,age,actionAge,duration)
local role=(kind and track and track.roles[kind]) and kind or nativeRole(kind);local clip=track and track.roles[role]
if not clip then return nil end
if not clip.data and track.waiting and not fetch(clip,track.groups) then clip=track.roles.idle;track.roles[role]=clip end
local fps=rate(track,clip)
local frame
if not kind or clip.loop then frame=(math.max(0,kind and actionAge or age or 0)*fps)%clip.endFrame
else

local sourceDuration=clip.endFrame/fps
frame=math.min(1,math.max(0,(actionAge or 0)/math.max(.001,sourceDuration)))*clip.endFrame
local hold=M.resultHoldFrame(track,kind)
if hold then frame=math.min(frame,hold) end
end
local a=math.min(math.floor(frame),clip.count-2)
local b=a+1;local span=math.min(b,clip.endFrame)-a
return clip,a+1,b+1,span>0 and (frame-a)/span or 0,role
end

function M.materialSample(group,motion)
if type(group)~="table" or type(motion)~="table" then return nil end
local track=group.nativeTrack;local gi=tonumber(group.nativeGroupIndex)
if not track or not gi then return nil end
local clip,a,b,u=M.trackSample(track,motion.nativeKind,motion.nativeAge,
motion.nativeActionAge,motion.nativeDuration)
local frames=clip and clip.materials and clip.materials[gi]
local p=frames and (frames[a] or frames[1]);local q=frames and (frames[b] or frames[1])
if type(p)~="table" or type(q)~="table" then return nil end
local function mix(i,default)
local x=tonumber(p[i]);local y=tonumber(q[i])
if x==nil then x=default end;if y==nil then y=x end
return x+(y-x)*(tonumber(u) or 0)
end
return {diffuse={mix(1,1),mix(2,1),mix(3,1)},alpha=mix(4,1),ref0=mix(5,0),ref1=mix(6,0)}
end

function M.nativeTrackOwnsRoot(track,motion)
if not (track and type(motion)=="table") then return false end
local clip=M.trackSample(track,motion.nativeKind,motion.nativeAge,
motion.nativeActionAge,motion.nativeDuration)
return clip~=nil
end
local function smoothUnit(x)
x=math.max(0,math.min(1,x));return x*x*(3-2*x)
end
-- Where a frame has the body standing, whatever its arms are doing.
local function standing(clip,frame)
local ball=(tonumber(clip.throwPart and clip.throwPart.partIndex) or -1)+1
local x,z={},{}
for ji=1,clip.jointCount or 400 do
local p=jointAt(clip,frame,ji)
if not p then break end
if ji~=ball then x[#x+1]=p[1];z[#z+1]=p[3] end
end
if #x==0 then return 0,0 end
table.sort(x);table.sort(z)
return x[math.ceil(#x/2)],z[math.ceil(#z/2)]
end
-- A throw ends a stride ahead. The trainer stays there until the picture cuts, and walks back only when it never does.
function M.ahead(state)
local a=state and state.ahead
if not a then return 0,0 end
if V.Camera and V.Camera:cuts()~=a.cuts then state.ahead=nil;return 0,0 end
local t=smoothUnit(a.age/.34)*(1-smoothUnit((a.age-4)/.9))
return a.x*t,a.z*t
end
-- Called once a tick. A pose that is cut short, or a throw that ends a stride ahead, hands over from where the body was.
function M.follow(state,track,motion,dt)
if track and track.waiting then
local clip=next(track.waiting)
if clip then track.waiting[clip]=nil;fetch(clip,track.groups) end
end
local clip,a,b,u=M.trackSample(track,motion.nativeKind,motion.nativeAge,motion.nativeActionAge)
if not clip then state.last=nil;state.from=nil;return end
local kind,age=motion.nativeKind,motion.nativeActionAge or 0
local last=state.last
if last and (last.kind~=kind or kind and age+1e-4<last.age) then
state.from=last.kind and last.track==track and last.weight>.35 and last or nil
state.since=0;state.whole=state.from~=nil
if state.from and not last.clip.loop then
local x,z=standing(last.clip,last.frame)
local ox,oz=standing(track.roles.idle,1)
state.ahead={x=x-ox,z=z-oz,age=0,cuts=V.Camera and V.Camera:cuts()}
elseif kind=="throw" or kind=="sendout" then state.ahead=nil end
end
if state.from then
state.since=state.since+(tonumber(dt) or 0)
local t=state.since/(kind and .18 or .34)
if t<1 then motion.nativeFrom=state.from;motion.nativeFade=smoothUnit(t) else state.from=nil end
end
if state.whole then motion.nativeStrength=1 end
local ahead=state.ahead
if ahead then ahead.age=ahead.age+(tonumber(dt) or 0);if ahead.age>5 then state.ahead=nil end end
state.last={kind=kind,age=age,track=track,clip=clip,frame=u>=.5 and b or a,weight=M.actionWeight(motion,track)}
end
function M.actionWeight(motion,track)
if motion.nativeFrom then return motion.nativeFade end
local kind=motion.nativeKind
if not kind then return 1 end
local age=math.max(0,motion.nativeActionAge or 0)
local duration=math.max(.001,M.sourceDuration(track,kind) or motion.nativeDuration or 1)
local held=M.loops(track,kind)
local weight=smoothUnit(age/math.min(held and .18 or .12,duration*.2))
if kind~="victory" and kind~="defeat" and kind~="throw" and kind~="sendout" and kind~="recall" then
weight=weight*smoothUnit((duration-age)/math.min(held and .30 or .20,duration*.3))
end
if kind=="brace" or kind=="concern" then weight=weight*math.max(0,math.min(1,motion.nativeStrength or 1)) end
return weight
end
local function idleReference(track,motion)
if motion.nativeFrom then return motion.nativeFrom.clip,motion.nativeFrom.frame end
local clip,a,b,u=M.trackSample(track,nil,motion.nativeAge)
return clip,u and u>=.5 and b or a
end
-- The disc parks a marker where the ball will leave the hand and moves it off with the ball. Until
-- then the ball belongs to the hand, so find the joint and the frame at which the two meet.
local function release(clip)
if not clip then return nil end
if clip.handRelease~=nil then return clip.handRelease or nil end
clip.handRelease=false
local n=tonumber(clip.count) or 0
local skip=(tonumber(clip.throwPart and clip.throwPart.partIndex) or -1)+1
local rest=throwMatrix(clip,1) and n>8 and 1 or nil
if not rest then return nil end
local best
for f=math.ceil(n*.45),math.floor(n*.75) do
local m=throwMatrix(clip,f)
local x,y,z=tonumber(m and m[4]),tonumber(m and m[8]),tonumber(m and m[12])
for ji=1,x and 400 or 0 do
local p=jointAt(clip,f,ji)
if not p then break end
if ji~=skip then
local dx,dy,dz=x-p[1],y-p[2],z-p[3]
local d=dx*dx+dy*dy+dz*dz
if not best or d<best.d-1e-4 then
local a,b=jointAt(clip,math.max(1,f-6),ji),jointAt(clip,math.max(1,f-3),ji)
local swing=math.abs(p[1]-a[1])+math.abs(p[2]-a[2])+math.abs(p[3]-a[3])+math.abs(b[1]-a[1])+math.abs(b[2]-a[2])+math.abs(b[3]-a[3])
if swing>1 then best={d=d,joint=ji,frame=f,offset={dx,dy,dz}} end
end
end
end
end
if not best then return nil end
if best.d>4 then best.offset={0,0,0} end
clip.handRelease=best
return best
end

function M.trackJoint(track,index,motion)
local c,a,b,u=M.trackSample(track,motion.nativeKind,motion.nativeAge,motion.nativeActionAge,motion.nativeDuration)
local p,q=jointAt(c,a,index),jointAt(c,b,index)
if not p or not q then return nil end
local point={p[1]+(q[1]-p[1])*u,p[2]+(q[2]-p[2])*u,p[3]+(q[3]-p[3])*u}
if motion.nativeKind or motion.nativeFrom then
local idle,frame=idleReference(track,motion)
local base=jointAt(idle,frame,index)
if base then local w=M.actionWeight(motion,track);for k=1,3 do point[k]=base[k]+(point[k]-base[k])*w end end
end
return point
end

function M.trackThrowPartBracket(track,motion)
local c,a,b,u=M.trackSample(track,motion and motion.nativeKind,motion and motion.nativeAge,
motion and motion.nativeActionAge,motion and motion.nativeDuration)
local part=c and c.throwPart
local ma,mb=throwMatrix(c,a),throwMatrix(c,b)
if type(ma)~="table" or type(mb)~="table" then return nil end
return ma,mb,u,tonumber(part.selector),tonumber(part.partIndex)
end

function M.throwHandPoint(track,motion)
if not (track and motion and (motion.nativeKind=="throw" or motion.nativeKind=="sendout")) then return nil end
local clip,at,_,part=M.trackSample(track,motion.nativeKind,motion.nativeAge,motion.nativeActionAge,motion.nativeDuration)
local hold=release(clip)
if hold then
local point=M.trackJoint(track,hold.joint,motion)
if point then
-- The last few frames carry the ball from the fingers to where the disc lets go of it.
local w=smoothUnit((at+part-hold.frame+4)/4)
for k=1,3 do point[k]=point[k]+hold.offset[k]*w end
return point
end
end
local ma,mb,u,_,partIndex=M.trackThrowPartBracket(track,motion)
if not (ma and mb) then return nil end
local point={ma[4]+(mb[4]-ma[4])*u,ma[8]+(mb[8]-ma[8])*u,ma[12]+(mb[12]-ma[12])*u}
local idle,frame=idleReference(track,motion)
local base=partIndex and jointAt(idle,frame,partIndex+1)
if base then local w=M.actionWeight(motion,track);for k=1,3 do point[k]=base[k]+(point[k]-base[k])*w end end
return point
end

function M.releaseFraction(track,kind,jointIndex)
local role=(kind and track and track.roles and track.roles[kind]) and kind or nativeRole(kind)
local clip=track and track.roles and track.roles[role]
if not clip then return nil end
track.__cbeRelease=track.__cbeRelease or {}
local key=tostring(role)..":"..tostring(jointIndex)
local cached=track.__cbeRelease[key]
if cached~=nil then return cached or nil end
local hold=release(clip)
if hold then
local frac=(hold.frame-1)/math.max(1,tonumber(clip.endFrame) or (clip.count-1))
track.__cbeRelease[key]=frac
return frac
end
local pts={}
local n=tonumber(clip.count) or 0
for i=1,n do
local m=throwMatrix(clip,i)
if type(m)=="table" and tonumber(m[4]) then pts[i]={m[4],m[8],m[12]}
else
local j=jointIndex and jointAt(clip,i,jointIndex)
if j then pts[i]={j[1],j[2],j[3]} end
end
end
local lo,hi=math.max(1,math.floor(n*.15)),math.min(n-1,math.ceil(n*.85))
local best,bestSpeed=nil,0
for i=lo,hi do
local a,b=pts[i],pts[i+1]
if a and b then
local dx,dy,dz=b[1]-a[1],b[2]-a[2],b[3]-a[3]
local v=dx*dx+dy*dy+dz*dz
if v>bestSpeed then best,bestSpeed=i,v end
end
end
local frac=nil
if best and bestSpeed>1e-8 then
local finish=math.max(1,tonumber(clip.endFrame) or (n-1))
frac=math.max(.15,math.min(.80,best/finish))
end
track.__cbeRelease[key]=frac or false
return frac
end

M.BALL_SPEED=46
M.BALL_MIN_FLIGHT=.28
M.BALL_MAX_FLIGHT=.52
function M.ballFlightTime(start,target)
if target.hop then
-- Only as far as the point where the ball's own path takes over, at the pace it is thrown.
local dx,dy,dz=target[1]-start[1],target[2]-start[2],target[3]-start[3]
local dist=math.sqrt(dx*dx+dy*dy+dz*dz)
return math.max(.06,math.min(.6,dist/19)),dist
end
local dx,dz=target[1]-start[1],target[3]-start[3]
local dist=math.sqrt(dx*dx+dz*dz)
return math.max(M.BALL_MIN_FLIGHT,math.min(M.BALL_MAX_FLIGHT,dist/M.BALL_SPEED)),dist
end
function M.ballFlight(start,target,t)
local T,dist=M.ballFlightTime(start,target)
local q=math.max(0,math.min(1,(tonumber(t) or 0)/T))
local arc=target.hop and dist*.03 or math.max(1.1,math.min(3.2,.85+dist*.075))
local x=start[1]+(target[1]-start[1])*q
local z=start[3]+(target[3]-start[3])*q
local y=start[2]+(target[2]-start[2])*q+4*arc*q*(1-q)
return {x,y,z},q,T
end
function M.releaseTracks(groups)
for _,g in ipairs(groups or {}) do
for _,mesh in ipairs(g.nativeBuffers or {}) do pcall(mesh.release,mesh) end
g.nativeBuffers=nil;g.nativeTrack=nil;g.nativePair=nil;g.nativeIdleFrame=nil;g.nativeIdleClip=nil;g.nativeClip=nil;g.nativeFrames=nil
end
end
local function bindNative(groups,motion)
local track=groups and groups[1] and groups[1].nativeTrack
local clip,a,b,u,role=M.trackSample(track,motion.nativeKind,motion.nativeAge,motion.nativeActionAge,motion.nativeDuration)
if not clip or not probeAttach() then return false end
local idle,idleFrame=idleReference(track,motion)
local weight=M.actionWeight(motion,track)
local pair=role..":"..a..":"..b
for gi,g in ipairs(groups) do
if g.nativePair~=pair then
g.nativeBuffers=g.nativeBuffers or {}
g.nativeFrames=g.nativeFrames or {}

if g.nativeClip==clip and g.nativeFrames[2]==a then
g.nativeBuffers[1],g.nativeBuffers[2]=g.nativeBuffers[2],g.nativeBuffers[1]
g.nativeFrames[1],g.nativeFrames[2]=g.nativeFrames[2],g.nativeFrames[1]
end
for slot,frame in ipairs({a,b}) do
if g.nativeClip~=clip or g.nativeFrames[slot]~=frame then
local data,n=frameData(clip,gi,frame)
if not g.nativeBuffers[slot] then
g.nativeBuffers[slot]=assert(love.graphics.newMesh(TRACK_FORMAT,n,"triangles","stream"))
end
g.nativeBuffers[slot]:setVertices(data)
data:release()
g.nativeFrames[slot]=frame
end
end
g.nativeClip=clip;g.nativePair=pair
end
local function attach(slot,buffer,name)
if attachStyle=="step4" then g.mesh:attachAttribute(slot,buffer,"pervertex",name)
else g.mesh:attachAttribute(slot,buffer,name) end
end
if idle and (weight<1 or not g.nativeBuffers[3]) then
if g.nativeIdleFrame~=idleFrame or g.nativeIdleClip~=idle then
local data,n=frameData(idle,gi,idleFrame)
g.nativeBuffers[3]=g.nativeBuffers[3] or assert(love.graphics.newMesh(TRACK_FORMAT,n,"triangles","stream"))
g.nativeBuffers[3]:setVertices(data);data:release()
g.nativeIdleFrame=idleFrame;g.nativeIdleClip=idle
end
attach("VertexPosition",g.nativeBuffers[3],"NativePosition")
attach("VertexNormal",g.nativeBuffers[3],"NativeNormal")
end
attach("ActionAPosition",g.nativeBuffers[1],"NativePosition")
attach("ActionBPosition",g.nativeBuffers[2],"NativePosition")

attach("BreathPosition",g.nativeBuffers[1],"NativeNormal")
attach("LookPosition",g.nativeBuffers[2],"NativeNormal")
g.posePair=nil;g.nativeAttached=true
end
motion.nativeMix=u;motion.nativeWeight=idle and M.actionWeight(motion,track) or 1;motion.nativeBound=true
return true
end

function M.bindPair(groups,motion)
motion=motion or {}
motion.nativeBound=false
if bindNative(groups,motion) then return end
for _,g in ipairs(groups or {}) do
if g.nativeAttached then
for _,name in ipairs({"VertexPosition","VertexNormal","BreathPosition","LookPosition"}) do g.mesh:detachAttribute(name) end
g.nativeAttached=nil;g.posePair=nil
end
end
local keyA,_,keyB=M.actionPair(motion)
local pair=tostring(keyA or "base").."|"..tostring(keyB or "base")
local dense=M.dense()
for _,grp in ipairs(groups or {}) do
if grp.mesh and grp.posePair~=pair then
if dense then

local a=M.ATTRIBUTE[keyA] or "VertexPosition"
local b=M.ATTRIBUTE[keyB] or "VertexPosition"
local okA=attachOne(grp.mesh,a,"ActionAPosition")
local okB=attachOne(grp.mesh,b,"ActionBPosition")
if okA and okB then grp.posePair=pair;M.rebinds=M.rebinds+1 end
else
local source=grp.poseSourceRows
if type(source)=="table" then
local rows={}
for i,row in ipairs(source) do rows[i]=M.compactVertex(row,keyA,keyB) end
if pcall(grp.mesh.setVertices,grp.mesh,rows) then
grp.posePair=pair;M.rewrites=M.rewrites+1
end
end
end
end
end
end

function M.sendMixes(shader,motion)
motion=motion or {}
local _,wA,_,wB=M.actionPair(motion)
if motion.nativeBound then local w=motion.nativeWeight or 1;wA=(1-motion.nativeMix)*w;wB=motion.nativeMix*w end
shader:send("nativeTrackEnabled",motion.nativeBound and 1 or 0)
shader:send("nativeTrackMix",motion.nativeMix or 0)
shader:send("breathMix",motion.breath or 0)
shader:send("lookMix",motion.look or 0)
shader:send("actionAMix",wA or 0)
shader:send("actionBMix",wB or 0)
shader:send("sourcePoseGain",1)
end

function M.status()
return {version=1,mode=M.mode(),attachStyle=probeAttach() or "unavailable",
shaderAttributes=7,previousAttributes={nonWindows=15,windows=7},
sourcePoses=10,rebinds=M.rebinds,rewrites=M.rewrites,
denseStride=M.DENSE_STRIDE,unifiedAcrossPlatforms=true}
end

return M
