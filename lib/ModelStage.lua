-- The one way a Pokémon model is shown inside a menu: framing, light, floor shadow and edge smoothing.
local V=...
local Mat4=V.Mat4
local S={yaw=.42,fov=math.rad(30)}
local canvases={}
local shadow
function S.canvas(slot,w,h)
w,h=math.max(16,math.ceil(w)),math.max(16,math.ceil(h))
local row=canvases[slot]
if row and row.w==w and row.h==h and row.samples==V.RenderQuality.samples("menu") then return row end
if row then row.canvas:release() end
local canvas,samples=V.RenderQuality.canvas(w,h,"menu")
row={canvas=canvas,w=w,h=h,samples=samples}
canvases[slot]=row
return row
end
function S.release(slot)
local row=canvases[slot]
if row then row.canvas:release();canvases[slot]=nil end
end
-- Directions spread evenly over a ball; the furthest point each way outlines the whole model.
local DIRECTIONS={}
for i=0,63 do
local y=1-(i+.5)/32;local r=math.sqrt(1-y*y);local a=i*2.39996323
DIRECTIONS[i+1]={math.cos(a)*r,y,math.sin(a)*r}
end
local function measure(actor)
local scene=actor.scene
local points={}
for _,grp in ipairs(scene and scene.groups or {}) do
local mesh=not grp.shadow and grp.mesh
local n=mesh and mesh.getVertexCount and mesh:getVertexCount() or 0
for i=1,n,math.max(1,math.floor(n/90)) do
local v={mesh:getVertex(i)}
points[#points+1]={v[1],v[2],v[3]}
for f=9,#v-2,3 do points[#points+1]={v[f],v[f+1],v[f+2]} end
end
end
if #points==0 then
local function metric(name,fallback)
local owner=type(actor[name])=="function" and actor or actor.mon
local ok,value=pcall(function() return owner[name](owner) end)
return ok and tonumber(value) or fallback
end
local size=actor.worldScale or 1
local h=metric("worldHeight",(actor.height or 16)*size)/size
local r=metric("worldRadius",h*size*.35)/size
for i=0,7 do points[#points+1]={i%2==0 and -r or r,math.floor(i/2)%2==0 and 0 or h,i<4 and -r or r} end
end
local outline,seen={},{}
for _,d in ipairs(DIRECTIONS) do
local best,far=nil,-math.huge
for _,q in ipairs(points) do
local k=q[1]*d[1]+q[2]*d[2]+q[3]*d[3]
if k>far then best,far=q,k end
end
if not seen[best] then seen[best]=true;outline[#outline+1]=best end
end
local lo,hi={math.huge,math.huge,math.huge},{-math.huge,-math.huge,-math.huge}
for _,q in ipairs(outline) do for k=1,3 do lo[k]=math.min(lo[k],q[k]);hi[k]=math.max(hi[k],q[k]) end end
return {points=outline,lo=lo,hi=hi,lift=scene and math.max(0,-(tonumber(scene.floorMinY) or lo[2])) or 0}
end
local shapes=setmetatable({},{__mode="k"})
local function shapeOf(actor)
local key=actor.scene or actor
if not shapes[key] then shapes[key]=measure(actor) end
return shapes[key]
end
-- The distance at which the turned model just fills the panel, and the point it turns about.
local function fit(shape,scale,yaw,pitch,aspect,margin)
local ty=math.tan(S.fov*.5);local tx=ty*aspect
local cs,sn,cp,sp=math.cos(yaw),math.sin(yaw),math.cos(pitch),math.sin(pitch)
local lo,hi=shape.lo,shape.hi
local cx,cy,cz=(lo[1]+hi[1])*.5,(lo[2]+hi[2])*.5,(lo[3]+hi[3])*.5
-- Settle on the middle of what is seen rather than the middle of the box around it.
local fx,fy,distance=0,0,0
for _=1,3 do
local left,right,low,high=-math.huge,-math.huge,-math.huge,-math.huge
for _,q in ipairs(shape.points) do
local x,y,z=(q[1]-cx)*scale,(q[2]-cy)*scale,(q[3]-cz)*scale
local across,back=x*cs+z*sn,z*cs-x*sn
local above,near=y*cp-back*sp,y*sp+back*cp
right=math.max(right,(across-fx)/tx+near);left=math.max(left,(fx-across)/tx+near)
high=math.max(high,(above-fy)/ty+near);low=math.max(low,(fy-above)/ty+near)
end
fx=fx+(right-left)*.5*tx;fy=fy+(high-low)*.5*ty
distance=math.max((left+right)*.5,(low+high)*.5)
end
local wx,wz=cx*scale,cz*scale
return distance*margin,wx*cs+wz*sn+fx,(cy+shape.lift)*scale+fy*cp,wz*cs-wx*sn-fy*sp
end
local function floorShadow()
if shadow then return shadow end
local data=love.image.newImageData(64,64)
data:mapPixel(function(x,y)
local d=math.sqrt(((x-31.5)/31.5)^2+((y-31.5)/31.5)^2)
local a=math.max(0,1-d);return 0,0,0,a*a*(3-2*a)
end)
shadow=love.graphics.newImage(data);shadow:setFilter("linear","linear")
return shadow
end
local function project(vp,x,y,z,w,h)
local cw=vp[13]*x+vp[14]*y+vp[15]*z+vp[16]
if cw<=1e-4 then return nil end
return ((vp[1]*x+vp[2]*y+vp[3]*z+vp[4])/cw*.5+.5)*w,((vp[5]*x+vp[6]*y+vp[7]*z+vp[8])/cw*.5+.5)*h
end
-- view: yaw, pitch, zoom, panX, panY, scale, margin, shadow, api, context
function S.paint(slot,actor,w,h,view)
local row=S.canvas(slot,w,h)
w,h=row.w,row.h
local yaw=(view.yaw or 0)+S.yaw
local pitch=(view.pitch or 0)+.10
local shape=shapeOf(actor)
local scale=view.scale or actor.worldScale or 1
local distance,fx,fy,fz=fit(shape,scale,yaw,pitch,w/h,view.margin or 1.1)
local back=distance*(view.zoom or 1)
fx,fy=fx+(view.panX or 0),fy+(view.panY or 0)
local focus={fx,fy,fz}
local eye={fx,fy+math.sin(pitch)*back,fz+math.cos(pitch)*back}
local span=math.max(shape.hi[1]-shape.lo[1],shape.hi[2]-shape.lo[2],shape.hi[3]-shape.lo[3])*scale
local vp=Mat4.mul(Mat4.perspective(S.fov,w/h,math.max(.1,back*.05),back+span*3),Mat4.lookAt(eye,focus,{0,1,0}))
vp=Mat4.mul(Mat4.scale(1,-1,1),vp)
local g=love.graphics
local target=g.getCanvas()
g.push("all")
local ok,why=pcall(function()
g.setCanvas({row.canvas,depth=true});g.origin();g.setScissor();g.setShader();g.clear(0,0,0,0,true,true)
if view.shadow~=false then
local px=project(vp,0,0,0,w,h)
local r=math.min(shape.hi[1]-shape.lo[1],shape.hi[3]-shape.lo[3])*.5*scale
local ex=project(vp,r,0,0,w,h);local _,ny=project(vp,0,0,r,w,h);local _,ty=project(vp,0,0,-r,w,h)
if px and ex and ny and ty then
g.setDepthMode("always",false);g.setColor(1,1,1,.55)
g.draw(floorShadow(),px,(ny+ty)*.5,0,(ex-px)/32,math.max(3,math.abs(ny-ty)*.5)/32,32,32)
end
end
g.setColor(1,1,1,1)
local drawn,err=(view.api or V.PokemonActors.service).withRenderer(vp,function()
local matrix=actor:matrix(0,0,0,math.sin(yaw),math.cos(yaw))
if actor.build and actor:build()==false then error("model build failed") end
if actor:draw(matrix)==false then error("model draw failed") end
return true
end,{eye=eye,focus=focus,width=w,height=h,context=view.context or {services={informationSurface=true}}})
if drawn==false then error(tostring(err)) end
end)
g.setCanvas(target);g.pop()
if not ok then return nil,tostring(why) end
return row.canvas,w,h
end
-- The canvas holds colour already weighted by coverage, so it must be laid down that way.
function S.present(canvas,x,y,w,h,alpha,shader)
local g=love.graphics
g.push("all")
g.setBlendMode("alpha","premultiplied")
alpha=alpha or 1
g.setColor(alpha,alpha,alpha,alpha)
if shader then g.setShader(shader) end
g.draw(canvas,x,y,0,w/canvas:getWidth(),h/canvas:getHeight())
g.pop()
end
-- While one Pokémon is on show, the ones a single press away are made ready.
local near={}
local ORDER={1,-1,2,-2}
function S.near(list,index,get,steps)
near.touched=love.timer.getTime()
if near.list==list and near.index==index then return end
near.list,near.index,near.mons=list,index,{}
for _,step in ipairs(steps or ORDER) do
local ok,mon=pcall(get,index+step,list)
if ok and type(mon)=="table" then near.mons[#near.mons+1]=mon end
end
end
local function party(game,mon,list)
if type(list)~="table" then return end
for i,member in ipairs(list) do
if member==mon then S.near(list,i,function(at) return list[at] end,{1,-1,2,-2,3,-3});return end
end
end
function S.ahead(game,mon,members)
local A=V.PokemonActors
if not A.pumpAhead then return end
if love.timer.getTime()-(near.touched or -1)>.25 or near.members then
party(game,mon,members);near.members=near.list==members and members or nil
if not near.members then return end
end
local mons=near.mons
while mons and mons[1] do
if not A.pumpAhead(game,{mon=mons[1]}) then return end
table.remove(mons,1)
end
end
function S.reset()
near={}
for slot in pairs(canvases) do S.release(slot) end
if shadow then shadow:release();shadow=nil end
end
return S
