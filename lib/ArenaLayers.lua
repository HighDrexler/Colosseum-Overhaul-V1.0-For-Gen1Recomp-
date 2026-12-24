-- Puts back what extract/StageLayers.lua read: see-through water, light on the floor, shadows cast from above, sliding second pictures.
local V=...
local L={}
-- Light through Pyrite's roof brightens the floor by what the floor already is. No blend here can read that, so its usual tone stands in.
local FLOOR={.29,.27,.24}
local MODES={add={"add","premultiplied"},glow={"add","alphamultiply"},light={"add","premultiplied"},shade={"subtract","premultiplied"}}
local stages
local function known()
if stages then return stages end
local S,R=V.StageLayers,V.RuntimeMeshCache
local cache=S and R and R.readLua(S.path)
if type(cache)=="table" and cache.version==S.version and type(cache.stages)=="table" then stages=cache.stages end
return stages
end
function L.ready() return known()~=nil end
function L.refresh()
if V.RuntimeMeshCache then V.RuntimeMeshCache.invalidateLua(V.StageLayers.path) end
stages=nil
if known() then V.Arena.renewScenes() end
end
local function find(rows,g,path)
local picture=path:match("tex_(%x%x%x%x%x%x)_")
if not picture then return nil end
local sign=V.StageLayers.signature(g.sourceTextureAnimation)
local at=g.boundsCenter or g.center
local height=at and tonumber(at[2]) or 0
local near,far
for _,row in ipairs(rows) do
if row.picture==picture and math.abs(row.flags-g.renderFlags)<2000 then
local miss=math.abs((row.height or 0)-height)+(row.sign==sign and 0 or 1e6)
if not far or miss<far then near,far=row,miss end
end
end
return near
end
-- `picture` loads an image for the scene, which then owns it.
function L.dress(id,g,path,picture)
local rows=known() and stages[id]
local row=rows and type(path)=="string" and find(rows,g,path)
if not row then return end
local layer=row.layer
if layer then
local image=picture(layer.image)
if not image then return end
g.layer={image=image.image,op=layer.op,thin=layer.thin and 1 or 0,sourceTextureAnimation=layer.motion}
end
if row.base then
local image=picture(row.base)
if image then g.mesh:setTexture(image.image) end
end
g.mix=row.mix;g.reflect=row.reflect
if row.mix and row.mix~="glow" then g.alpha=1 end
if row.mix=="light" then g.diffuse=FLOOR end
end
function L.blend(mix)
local mode=MODES[mix]
if mode then love.graphics.setBlendMode(mode[1],mode[2]) end
end
L.uniforms=[[
uniform Image layerImage;
uniform vec4 layerRow0;
uniform vec2 layerRow1;
uniform float layerOp;
uniform float layerLight;
uniform float layerThin;
uniform float layerReflect;
/* The GameCube looks a reflection up by which way the surface faces the lens. */
vec2 reflected(vec3 n,vec3 ray) {
  vec3 f=normalize(ray),r=normalize(cross(f,vec3(0.0,1.0,0.0))+vec3(1e-5,0.0,0.0)),u=cross(r,f);
  n=normalize(n);
  return vec2(dot(n,r)*.5+.5,.5-dot(n,u)*.5);
}
vec4 withLayer(vec4 first,vec2 uv,vec3 base) {
  if (layerOp<.5) return first;
  vec4 second=Texel(layerImage,vec2(layerRow0.x*uv.x+layerRow0.y*uv.y+layerRow0.z,layerRow0.w*uv.x+layerRow1.x*uv.y+layerRow1.y));
  return vec4(layerOp<1.5 ? first.rgb*second.rgb : first.rgb+second.rgb/max(base,vec3(.04)),first.a*mix(1.0,second.a,layerThin));
}
/* Light has no colour of its own to lose, so a darkened scene dims it instead of cutting into it. */
vec4 asLight(vec3 rgb,float a,vec3 scene) { return vec4(clamp(rgb*clamp(scene*2.0,vec3(0.0),vec3(1.0)),vec3(0.0),vec3(1.0)),a); }
]]
return L
