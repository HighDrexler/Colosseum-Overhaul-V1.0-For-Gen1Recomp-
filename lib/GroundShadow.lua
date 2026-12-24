-- Everyone in the arena throws a soft shadow of their own current pose onto the battle floor.
local V=...
local Mat4=V.Mat4
local S={reach=44,strength=.46,sights={},drawn={}}
local canvas,mesh,shader
local laid
local rows,count={},0
local ready=false
local SHADE=[[
uniform vec2 texel;
uniform float strength;
vec4 effect(vec4 color, Image texture, vec2 uv, vec2 screen) {
  float sum=Texel(texture,uv).r*0.20;
  sum+=(Texel(texture,uv+vec2(texel.x,0.0)).r+Texel(texture,uv-vec2(texel.x,0.0)).r
    +Texel(texture,uv+vec2(0.0,texel.y)).r+Texel(texture,uv-vec2(0.0,texel.y)).r)*0.125;
  sum+=(Texel(texture,uv+texel).r+Texel(texture,uv-texel).r
    +Texel(texture,uv+vec2(texel.x,-texel.y)).r+Texel(texture,uv+vec2(-texel.x,texel.y)).r)*0.075;
  vec2 edge=min(uv,1.0-uv);
  return vec4(0.0,0.0,0.012,sum*strength*smoothstep(0.0,0.04,min(edge.x,edge.y)));
}
]]
local PLACE=[[
uniform mat4 vp;
vec4 position(mat4 transform_projection, vec4 vertex_position) {
  vec4 p=vp*vec4(vertex_position.xyz,1.0);
  p.z-=0.0007*p.w;
  return p;
}
]]
function S.available()
local os=love.system and love.system.getOS()
return os~="Android" and os~="iOS" and V.RenderQuality.samples("battle")>0
end
-- Called by every fighter as it is drawn; the next frame lays these down before the fighters themselves.
function S.note(actor,matrix)
count=count+1
local row=rows[count]
if not row then row={matrix={}};rows[count]=row end
row.actor=actor
for i=1,16 do row.matrix[i]=matrix[i] end
end
local function direction()
local lit=V.StageLight.current()
local best,x,y,z=0,0,1,0
for i=1,lit.count do
local at,c=lit.at[i],lit.color[i]
local power=(c[1]+c[2]+c[3])*math.max(0,at[2])
if at[4]==0 and at[2]>.25 and power>best then best,x,y,z=power,at[1],at[2],at[3] end
end
-- A light near the horizon would drag shadows across the whole floor.
local flat=math.sqrt(x*x+z*z)
local limit=.85*y
if flat>limit then x,z=x*limit/flat,z*limit/flat end
return x/y,z/y
end
function S.render(figureScale,casters)
ready=false
local n=count;count=0
local sights,drawn={},{}
for i=1,math.min(n,4) do
local actor,at=rows[i].actor,rows[i].matrix
local h=(tonumber(actor.height) or 16)*(tonumber(actor.worldScale) or 1)*figureScale
sights[i]={at[4]*figureScale,at[8]*figureScale+h*.5,at[12]*figureScale,math.max(2.5,math.min(8,h*.75))}
drawn[actor]=true
end
S.sights,S.drawn=sights,drawn
if not S.available() then return end
if not canvas then
local ok,made=pcall(love.graphics.newCanvas,1024,1024,{dpiscale=1,format="r8",mipmaps="none"})
if not ok then made=love.graphics.newCanvas(1024,1024,{dpiscale=1}) end
canvas=made;canvas:setFilter("linear","linear")
end
local dx,dz=direction()
local r=1/S.reach
local onto={r,-dx*r,0,0, 0,-dz*r,r,0, 0,0,0,0, 0,0,0,1}
local g=love.graphics
g.push("all")
g.setCanvas(canvas);g.origin();g.setScissor();g.clear(0,0,0,1)
g.setDepthMode();g.setBlendMode("lighten","premultiplied")
if g.setMeshCullMode then g.setMeshCullMode("none") end
g.setColor(1,1,1,1)
local drawn=0
if n>0 then
local vp=Mat4.mul(onto,Mat4.scale(figureScale,figureScale,figureScale))
drawn=drawn+V.PokemonActors.castShadows(vp,rows,n)
end
for _,caster in ipairs(casters) do
if caster and caster.castShadow then
local ok,did=pcall(caster.castShadow,caster,onto)
if ok and did then drawn=drawn+1 end
end
end
for i=1,n do rows[i].actor=nil end
g.pop()
ready=drawn>0
end
function S.draw(vp)
if not ready then return false end
local g=love.graphics
-- Big Pokemon stand further apart, and the sheet has to grow with them.
if mesh and laid~=S.reach then mesh:release();mesh=nil end
if not mesh then
local R,y=S.reach,.045
laid=R
mesh=g.newMesh({{"VertexPosition","float",3},{"VertexTexCoord","float",2}},
{{-R,y,-R,0,0},{R,y,-R,1,0},{R,y,R,1,1},{-R,y,R,0,1}},"fan","static")
shader=shader or g.newShader(PLACE,SHADE)
end
mesh:setTexture(canvas)
g.setShader(shader)
shader:send("vp","row",vp);shader:send("strength",S.strength);shader:send("texel",{1.6/1024,1.6/1024})
g.setDepthMode("lequal",false);g.setBlendMode("alpha","alphamultiply");g.setColor(1,1,1,1)
g.draw(mesh)
g.setShader();g.setDepthMode("lequal",true)
return true
end
function S.reset()
for _,o in ipairs({canvas or false,mesh or false,shader or false}) do if o then o:release() end end
canvas,mesh,shader=nil,nil,nil;rows,count={},0;ready=false;S.drawn={}
end
return S
