-- Skies. A stage's own dome comes from the disc; the authored wildlands get one of their own here.
local S={}
-- The dome of a stage that has one, told apart from everything else that shares its picture.
function S.shell(id,path,span)
if id=="orre_colosseum" then return path:find("/source/tex_055ec0_",1,true)~=nil end
if id=="realgam_colosseum" then return path:find("/source/tex_09ed60_",1,true)~=nil and span>9000 end
return false
end
S.shells={"orre_colosseum","realgam_colosseum"}
S.revision=1
local SOURCE=[[
#ifdef GL_ES
precision highp float;
#endif
uniform vec3 ahead;
uniform vec3 across;
uniform vec3 above;
uniform vec2 window;
uniform float clock;
uniform vec3 zenith;
uniform vec3 horizon;
uniform vec3 land;
uniform vec3 sun;
float grain(vec2 p) { vec3 q=fract(vec3(p.xyx)*.1031); q+=dot(q,q.yzx+33.33); return fract((q.x+q.y)*q.z); }
float soft(vec2 p) {
  vec2 i=floor(p); vec2 f=fract(p); f=f*f*f*(f*(f*6.0-15.0)+10.0);
  return mix(mix(grain(i),grain(i+vec2(1.0,0.0)),f.x),mix(grain(i+vec2(0.0,1.0)),grain(i+vec2(1.0,1.0)),f.x),f.y);
}
float heap(vec2 p) {
  float sum=0.0; float size=.5;
  for (int i=0;i<5;i++) { sum+=soft(p)*size; p=vec2(p.x*1.62+p.y*1.18,p.y*1.62-p.x*1.18)+7.3; size*=.5; }
  return sum;
}
vec4 effect(vec4 color,Image tex,vec2 uv,vec2 at) {
  vec2 s=vec2(at.x/window.x*2.0-1.0,1.0-at.y/window.y*2.0);
  vec3 d=normalize(ahead+across*s.x+above*s.y);
  float up=clamp(d.y,0.0,1.0);
  vec3 sky=mix(horizon,zenith,1.0-exp(-up*3.4));
  float near=max(dot(d,sun),0.0);
  sky+=vec3(1.0,.82,.54)*(pow(near,7.0)*.10+pow(near,90.0)*.22);
  sky=mix(sky,vec3(1.0,.97,.86),smoothstep(.9991,.9996,near));
  if (up>.015) {
    vec2 p=d.xz/(d.y+.13)*1.15+vec2(clock*.006,clock*.0025);
    float body=heap(p);
    float cover=smoothstep(.50,.74,body)*smoothstep(.015,.15,up);
    float lit=clamp(.5+(body-heap(p+sun.xz*.16))*3.4,0.0,1.0);
    vec3 cloud=mix(vec3(.70,.77,.84),vec3(1.0,.99,.96),lit);
    sky=mix(sky,mix(cloud,horizon,.42*(1.0-smoothstep(.05,.42,up))),cover*.88);
  }
  sky=mix(sky,land,smoothstep(.004,-.012,d.y));
  return vec4(sky,1.0);
}
]]
local LOOK={
outdoor={zenith={.085,.285,.585},horizon={.60,.775,.825},land={.225,.385,.180},sun={-210,118,145}},
}
local shader,broken
local function unit(x,y,z) local n=math.sqrt(x*x+y*y+z*z);if n<1e-6 then return 0,0,1 end return x/n,y/n,z/n end
-- Paints behind everything else; false means the caller keeps its flat backdrop.
function S.paint(profile,w,h,pose,clock)
local look=LOOK[profile]
if not (look and pose and pose.eye and pose.focus and pose.fov) or broken then return false end
if not shader then
local ok,made=pcall(love.graphics.newShader,SOURCE)
if not ok then broken=tostring(made);S.error=broken;return false end
shader=made
shader:send("zenith",look.zenith);shader:send("horizon",look.horizon);shader:send("land",look.land)
shader:send("sun",{unit(look.sun[1],look.sun[2],look.sun[3])})
end
local e,f=pose.eye,pose.focus
local ax,ay,az=unit(f[1]-e[1],f[2]-e[2],f[3]-e[3])
local rx,ry,rz=unit(-az,0,ax)
local ux,uy,uz=ry*az-rz*ay,rz*ax-rx*az,rx*ay-ry*ax
local tall=math.tan(pose.fov*.5);local wide=tall*w/h
shader:send("ahead",{ax,ay,az});shader:send("across",{rx*wide,ry*wide,rz*wide});shader:send("above",{ux*tall,uy*tall,uz*tall})
shader:send("window",{w,h});shader:send("clock",clock%4096)
love.graphics.setDepthMode();love.graphics.setBlendMode("alpha","alphamultiply");love.graphics.setColor(1,1,1,1)
love.graphics.setShader(shader);love.graphics.rectangle("fill",0,0,w,h);love.graphics.setShader()
return true
end
function S.reset() if shader then pcall(shader.release,shader) end shader,broken=nil,nil end
return S
