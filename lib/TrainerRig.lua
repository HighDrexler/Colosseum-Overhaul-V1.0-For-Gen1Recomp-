local V=...
local R={version=16}

local PROFILES={
red={shoulder=0.763,halfWidth=0.95,shoulderRadius=0.191},
leaf={shoulder=0.744,halfWidth=0.92,shoulderRadius=0.188},
wes={shoulder=0.732,halfWidth=0.82,shoulderRadius=0.208},
brendan={shoulder=0.740,halfWidth=0.92,shoulderRadius=0.176},
may={shoulder=0.770,halfWidth=0.92,shoulderRadius=0.168},
cooltrainer_m={shoulder=0.747,halfWidth=0.86,shoulderRadius=0.193},
cooltrainer_f={shoulder=0.766,halfWidth=0.90,shoulderRadius=0.188},
dakim={shoulder=0.650,halfWidth=0.78,shoulderRadius=0.337},
nascour={shoulder=0.728,halfWidth=0.74,shoulderRadius=0.261},
miror_b={shoulder=0.633,halfWidth=0.76,shoulderRadius=0.174},
}

function R.profile(name,bounds)
local p=PROFILES[tostring(name or ""):lower()] or PROFILES.dakim
local min=bounds and bounds.min or nil
local max=bounds and bounds.max or nil
local center=bounds and bounds.center or nil
local minY=min and tonumber(min[2]) or 0
local maxY=max and tonumber(max[2]) or 20
local minX=min and tonumber(min[1]) or -5
local maxX=max and tonumber(max[1]) or 5
local centerX=center and tonumber(center[1]) or ((minX+maxX)*.5)
local centerZ=center and tonumber(center[3]) or 0
local halfWidth=math.max(math.abs(minX-centerX),math.abs(maxX-centerX))*p.halfWidth
return {
minY=minY,height=math.max(.01,maxY-minY),halfWidth=halfWidth,
centerX=centerX,centerZ=centerZ,shoulder=p.shoulder,shoulderRadius=p.shoulderRadius,
}
end

function R.status()
return {
version=16,mode="native-hsd-landmark-metadata",proceduralDeformation=false,
purpose="trainer throw/release anchoring",
profiles={"red","leaf","wes","brendan","may","cooltrainer_m","cooltrainer_f","dakim","nascour","miror_b"},
}
end

local function clamp(v,a,b) return math.max(a,math.min(b,v)) end

function R.mixJointPoint(base,poses,index,motion)
local p=base and base[index];if type(p)~="table" then return nil end
motion=motion or {}
local x,y,z=tonumber(p[1]) or 0,tonumber(p[2]) or 0,tonumber(p[3]) or 0
local weights={}
local sum=0
for i=1,5 do
local gw=math.max(tonumber(motion["gesture"..i]) or 0,0)
local rw=math.max(tonumber(motion["reaction"..i]) or 0,0)
weights[#weights+1]={"gesture"..i,gw};sum=sum+gw
weights[#weights+1]={"reaction"..i,rw};sum=sum+rw
end
local action=clamp(sum,0,1)
if sum>.0001 then
local tx,ty,tz,tw=0,0,0,0
for _,row in ipairs(weights) do
local name,w=row[1],row[2]
local q=poses and poses[name] and poses[name][index]
if q and w>0 then
tx=tx+(tonumber(q[1]) or x)*w
ty=ty+(tonumber(q[2]) or y)*w
tz=tz+(tonumber(q[3]) or z)*w
tw=tw+w
end
end
if tw>.0001 then
x=x+(tx/tw-x)*action;y=y+(ty/tw-y)*action;z=z+(tz/tw-z)*action
end
else

local legacy={{"arm",motion.arm},{"shift",motion.shift},{"settle",motion.settle},{"command",motion.command},{"brace",motion.brace}}
local tx,ty,tz,tw=0,0,0,0
for _,row in ipairs(legacy) do
local q=poses and poses[row[1]] and poses[row[1]][index];local w=math.max(tonumber(row[2]) or 0,0)
if q and w>0 then tx=tx+(tonumber(q[1]) or x)*w;ty=ty+(tonumber(q[2]) or y)*w;tz=tz+(tonumber(q[3]) or z)*w;tw=tw+w end
end
if tw>.0001 then
action=clamp(tw,0,1);x=x+(tx/tw-x)*action;y=y+(ty/tw-y)*action;z=z+(tz/tw-z)*action
end
end
local secondary=1-action
local function secondaryPose(name,w)
local q=poses and poses[name] and poses[name][index]
if q and w~=0 then
x=x+((tonumber(q[1]) or x)-(tonumber(p[1]) or x))*w*secondary
y=y+((tonumber(q[2]) or y)-(tonumber(p[2]) or y))*w*secondary
z=z+((tonumber(q[3]) or z)-(tonumber(p[3]) or z))*w*secondary
end
end
secondaryPose("breath",tonumber(motion.breath) or 0)
secondaryPose("look",tonumber(motion.look) or 0)
return {x,y,z}
end

-- Some move shots film a Pokemon from behind, right where its trainer stands. A trainer whose head
-- would fill the picture steps out of it. 1 is fully there, 0 is gone.
function R.clearOfView(pose,x,z,tall)
local e,f=pose and pose.eye,pose and pose.focus
local free=V.FreeLookCamera and V.FreeLookCamera.state.active
if not (e and f and x and z) or free then return 1 end
local dx,dz=f[1]-e[1],f[3]-e[3]
local far=math.sqrt(dx*dx+dz*dz)
if far<1e-3 then return 1 end
dx,dz=dx/far,dz/far
local ax,az=x-e[1],z-e[3]
local along=ax*dx+az*dz
-- A move's own camera often gives no more than a direction to look in, so a very short aim says nothing.
if along<-.2*tall or (far>.5*tall and along>far*.8) then return 1 end
local near=math.max(along,.05*tall)
if e[2]+(f[2]-e[2])*along/far>tall*1.35 then return 1 end
local aside=math.max(0,math.abs(ax*dz-az*dx)-.2*tall)/near
local close=math.max(0,math.min(1,(near/tall-1.15)/.45))
local beside=math.max(0,math.min(1,(aside-.3)/.15))
return math.max(close,beside)
end
return R
