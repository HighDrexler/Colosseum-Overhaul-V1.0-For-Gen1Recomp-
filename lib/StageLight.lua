-- The light a stage throws on whoever stands in it. Colosseum lights fighters, trainers and scenery from one list.
local V=...
local L={max=6}
local COUNT=L.max
L.GLSL=([[
uniform vec3 stageAmbient;
uniform vec4 stageLightAt[COUNT];
uniform vec4 stageLightColor[COUNT];
uniform float stageLightCount;
/* HSD material channel: ambient plus every light, clamped like the GX rasterizer clamps it. */
vec3 stageChannel(vec3 n,vec3 p,vec3 ambient,vec3 diffuse) {
  vec3 sum=ambient*stageAmbient;
  for (int i=0;i<COUNT;i++) {
    if (float(i)>=stageLightCount) break;
    vec3 toward=stageLightAt[i].xyz-p*stageLightAt[i].w;
    float fall=1.0/(1.0+stageLightColor[i].a*dot(toward,toward));
    sum+=diffuse*stageLightColor[i].rgb*(max(dot(n,normalize(toward)),0.0)*mix(1.0,fall,stageLightAt[i].w));
  }
  return clamp(sum,0.0,1.0);
}
float stageGloss(vec3 n,vec3 p,vec3 view,float shininess) {
  float sum=0.0;
  for (int i=0;i<COUNT;i++) {
    if (float(i)>=stageLightCount) break;
    vec3 l=normalize(stageLightAt[i].xyz-p*stageLightAt[i].w);
    sum+=pow(max(dot(n,normalize(l+view)),0.0),max(shininess,1.0))*dot(stageLightColor[i].rgb,vec3(0.3333))*step(0.0,dot(n,l));
  }
  return min(sum,1.0);
}
]]):gsub("COUNT",tostring(COUNT))
-- Turns a rest-pose normal with the triangle it sits on, so a raised wing or a bowed head is lit where it is now.
L.POSED=[[
#ifdef GL_ES
vec3 posedNormal(vec3 n,vec3 rest,vec3 now) { return n; }
#else
vec3 posedNormal(vec3 n,vec3 rest,vec3 now) {
  vec3 a=cross(dFdx(rest),dFdy(rest)),b=cross(dFdx(now),dFdy(now));
  float la=length(a),lb=length(b);
  if (la<1e-12 || lb<1e-12) return n;
  a/=la;b/=lb;
  float c=dot(a,b);
  if (c>0.99999 || c<-0.98) return n;
  vec3 axis=cross(a,b);
  return normalize(n*c+cross(axis,n)+axis*(dot(axis,n)/(1.0+c)));
}
#endif
]]
local function rig(ambient,...)
local lights={}
for i,row in ipairs({...}) do lights[i]={kind="sun",pos=row[1],color=row[2],falloff=0} end
return {ambient=ambient,lights=lights}
end
-- Places Colosseum has no stage for.
local RIGS={
day=rig({.62,.64,.68},{{-.42,.82,.38},{.96,.93,.86}},{{.55,.35,-.75},{.34,.38,.46}},{{.1,-1,.2},{.20,.22,.17}},{{-.8,.2,-.5},{.20,.21,.24}}),
sea=rig({.60,.65,.72},{{-.42,.82,.38},{.94,.94,.92}},{{.55,.35,-.75},{.34,.40,.50}},{{.1,-1,.2},{.18,.24,.28}}),
menu=rig({.86,.87,.92},{{-.55,.70,.85},{.74,.72,.69}},{{.90,.15,.55},{.22,.24,.29}},{{.35,.55,-1},{.38,.42,.50}},{{0,-1,.3},{.12,.12,.14}}),
}
local OWN={open_water="sea",outdoor_wild="day"}
local stages,orbit
local requested
local function load()
if stages then return stages end
local S=V.StageLights
local cache=V.RuntimeMeshCache and V.RuntimeMeshCache.readLua(S.path)
if type(cache)=="table" and cache.version==S.version and type(cache.stages)=="table" then stages,orbit=cache.stages,cache.orbit;return stages end
-- Caches made before the lights were read gain them quietly in the background.
if requested==nil and V.ExtractQueue then requested=V.ExtractQueue.request("stage-lights","lights",{}) end
if requested then
local done,result=V.ExtractQueue.poll(requested)
if done then
requested=false
if V.RuntimeMeshCache then V.RuntimeMeshCache.invalidateLua(S.path) end
if result and result.value then stages,orbit=result.value.stages,result.value.orbit end
end
end
return stages
end
local active,placed,placedKey
function L.known() return load()~=nil end
function L.orbit() load();return orbit end
local function place(source,scale,yaw)
local c,s=math.cos(yaw),math.sin(yaw)
local out={ambient=source.ambient,at={},color={},count=math.min(COUNT,#source.lights),source=source}
for i=1,COUNT do
local row=source.lights[i]
if row then
local x,y,z=row.pos[1],row.pos[2],row.pos[3]
x,z=c*x+s*z,-s*x+c*z
local at=row.kind=="point" and 1 or 0
if at==1 then x,y,z=x*scale,y*scale,z*scale
else local len=math.max(1e-6,math.sqrt(x*x+y*y+z*z));x,y,z=x/len,y/len,z/len end
out.at[i]={x,y,z,at};out.color[i]={row.color[1],row.color[2],row.color[3],(row.falloff or 0)/(scale*scale)}
else out.at[i]={0,1,0,0};out.color[i]={0,0,0,0} end
end
return out
end
function L.stage(id,scale,yaw)
local known=load()
local source=known and known[id]
local own=OWN[id] or not (V.StageLights and V.StageLights.stages[id]) and "day"
source=source or RIGS[own or "day"]
local key=tostring(id).."|"..tostring(scale).."|"..tostring(yaw)
if placedKey~=key or placed.source~=source then placed=place(source,scale or .25,yaw or 0);placedKey=key end
active=placed
return active
end
local menu
function L.studio()
menu=menu or place(RIGS.menu,1,0)
return menu
end
function L.current() return active or L.studio() end
function L.send(shader,lit)
lit=lit or L.current()
shader:send("stageAmbient",lit.ambient)
shader:send("stageLightAt",unpack(lit.at))
shader:send("stageLightColor",unpack(lit.color))
shader:send("stageLightCount",lit.count)
end
return L
