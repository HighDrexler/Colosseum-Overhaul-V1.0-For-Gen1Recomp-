local V=...
local GX=V.GXTexture
local H={cameraRevision=2}
local floor,abs,sqrt=math.floor,math.abs,math.sqrt
local RETAIL_SCALE_MIN=0.0010000000474974513
local function u16(s,p)local a,b=s:byte(p,p+1);if not b then return nil end;return a*256+b end
local function s16(s,p)local v=u16(s,p);if not v then return nil end;return v>=32768 and v-65536 or v end
local function u32(s,p)local a,b,c,d=s:byte(p,p+3);if not d then return nil end;return ((a*256+b)*256+c)*256+d end
local function f32(s,p)
local v=u32(s,p);if not v then return nil end
local sign=v>=2147483648 and -1 or 1;if sign<0 then v=v-2147483648 end
local e=floor(v/8388608);local m=v%8388608
if e==255 then return 0/0 end
if e==0 then return sign*(m/8388608)*2^-126 end
return sign*(1+m/8388608)*2^(e-127)
end
local function finite(x)return type(x)=="number" and x==x and abs(x)<1e12 end
local function cstr(s,p)local e=s:find("\0",p,true) or (#s+1);return s:sub(p,e-1) end
local function ident()return {1,0,0,0,0,1,0,0,0,0,1,0,0,0,0,1} end
local function mul(a,b)
local a1,a2,a3,a4,a5,a6,a7,a8=a[1],a[2],a[3],a[4],a[5],a[6],a[7],a[8]
local a9,a10,a11,a12,a13,a14,a15,a16=a[9],a[10],a[11],a[12],a[13],a[14],a[15],a[16]
local b1,b2,b3,b4,b5,b6,b7,b8=b[1],b[2],b[3],b[4],b[5],b[6],b[7],b[8]
local b9,b10,b11,b12,b13,b14,b15,b16=b[9],b[10],b[11],b[12],b[13],b[14],b[15],b[16]
return {
a1*b1+a2*b5+a3*b9+a4*b13,a1*b2+a2*b6+a3*b10+a4*b14,a1*b3+a2*b7+a3*b11+a4*b15,a1*b4+a2*b8+a3*b12+a4*b16,
a5*b1+a6*b5+a7*b9+a8*b13,a5*b2+a6*b6+a7*b10+a8*b14,a5*b3+a6*b7+a7*b11+a8*b15,a5*b4+a6*b8+a7*b12+a8*b16,
a9*b1+a10*b5+a11*b9+a12*b13,a9*b2+a10*b6+a11*b10+a12*b14,a9*b3+a10*b7+a11*b11+a12*b15,a9*b4+a10*b8+a11*b12+a12*b16,
a13*b1+a14*b5+a15*b9+a16*b13,a13*b2+a14*b6+a15*b10+a16*b14,a13*b3+a14*b7+a15*b11+a16*b15,a13*b4+a14*b8+a15*b12+a16*b16}
end
local function localM(rx,ry,rz,sx,sy,sz,tx,ty,tz,parentScale)
local cx,snx=math.cos(rx),math.sin(rx);local cy,sny=math.cos(ry),math.sin(ry);local cz,snz=math.cos(rz),math.sin(rz)
local matrix={
cz*cy*sx,(cz*sny*snx-snz*cx)*sy,(cz*sny*cx+snz*snx)*sz,tx,
snz*cy*sx,(snz*sny*snx+cz*cx)*sy,(snz*sny*cx-cz*snx)*sz,ty,
-sny*sx,cy*snx*sy,cy*cx*sz,tz,
0,0,0,1,
}
if parentScale then
for row=1,3 do
local divisor=parentScale[row]
if abs(divisor)<1e-8 then divisor=divisor<0 and -1e-8 or 1e-8 end
for column=1,3 do
local index=(row-1)*4+column
matrix[index]=matrix[index]*parentScale[column]/divisor
end
end
end
return matrix
end
local function inheritedScale(parentScale,sx,sy,sz,classical)
if classical then return parentScale end
return {sx*(parentScale and parentScale[1] or 1),sy*(parentScale and parentScale[2] or 1),sz*(parentScale and parentScale[3] or 1)}
end

local function invertAffine(m)
local a,b,c,tx=m[1],m[2],m[3],m[4]
local d,e,f,ty=m[5],m[6],m[7],m[8]
local g,h,i,tz=m[9],m[10],m[11],m[12]
local det=a*(e*i-f*h)-b*(d*i-f*g)+c*(d*h-e*g)
if abs(det)<1e-12 then return ident() end
local id=1/det
local A,B,C=(e*i-f*h)*id,(c*h-b*i)*id,(b*f-c*e)*id
local D,E,F=(f*g-d*i)*id,(a*i-c*g)*id,(c*d-a*f)*id
local G,H,I=(d*h-e*g)*id,(b*g-a*h)*id,(a*e-b*d)*id
return {A,B,C,-(A*tx+B*ty+C*tz), D,E,F,-(D*tx+E*ty+F*tz), G,H,I,-(G*tx+H*ty+I*tz), 0,0,0,1}
end
local function point(m,x,y,z)return m[1]*x+m[2]*y+m[3]*z+m[4],m[5]*x+m[6]*y+m[7]*z+m[8],m[9]*x+m[10]*y+m[11]*z+m[12] end

local function worldScaleTrans(m)
local sx=sqrt(m[1]*m[1]+m[5]*m[5]+m[9]*m[9])
local sy=sqrt(m[2]*m[2]+m[6]*m[6]+m[10]*m[10])
local sz=sqrt(m[3]*m[3]+m[7]*m[7]+m[11]*m[11])
local scale=(sx*sy*sz)^(1/3)
local trans=sqrt(m[4]*m[4]+m[8]*m[8]+m[12]*m[12])
return scale,trans,sx,sy,sz
end
local function normal(m,x,y,z)local a,b,c=m[1]*x+m[2]*y+m[3]*z,m[5]*x+m[6]*y+m[7]*z,m[9]*x+m[10]*y+m[11]*z;local l=sqrt(a*a+b*b+c*c);if l<1e-9 then return 0,1,0 end;return a/l,b/l,c/l end
local function hasFlag(v,bit) return (tonumber(v) or 0)%(bit*2)>=bit end
local function hsdMatrix4x3(a,p)
if not p or p+0x30>a.base+a.fileSize then return nil end
local b=a.blob;local m={}
for i=0,11 do
local v=f32(b,p+i*4+1);if not finite(v) then return nil end;m[i+1]=v
end
return {m[1],m[2],m[3],m[4], m[5],m[6],m[7],m[8], m[9],m[10],m[11],m[12], 0,0,0,1}
end
local function align32(n)return n+((0x20-(n%0x20))%0x20) end

local function le16(s,p)local a,b=s:byte(p,p+1);if not b then return nil end;return a+b*256 end
local function les16(s,p)local v=le16(s,p);if not v then return nil end;return v>=32768 and v-65536 or v end
local function lef32(s,p)
local a,b,c,d=s:byte(p,p+3);if not d then return nil end
local v=a+b*256+c*65536+d*16777216
local sign=v>=2147483648 and -1 or 1;if sign<0 then v=v-2147483648 end
local e=floor(v/8388608);local m=v%8388608
if e==255 then return 0/0 end
if e==0 then return sign*(m/8388608)*2^-126 end
return sign*(1+m/8388608)*2^(e-127)
end
local function packed(s,p,limit)
local result,shift=0,0
for _=1,5 do
if p>(limit or #s) then return nil,p end
local b=s:byte(p);p=p+1;if not b then return nil,p end
result=result+(b%128)*(2^shift)
if b<128 then return result,p end
shift=shift+7
end
return nil,p
end
local function animScalar(blob,p,fmt,scale,limit)
scale=scale or 1
if fmt==0 then local v=lef32(blob,p);return v and v/scale or nil,p+4 end
if fmt==0x20 then local v=les16(blob,p);return v and v/scale or nil,p+2 end
if fmt==0x40 then local v=le16(blob,p);return v and v/scale or nil,p+2 end
local b=blob:byte(p);if not b then return nil,p+1 end
if fmt==0x60 and b>=128 then b=b-256 end
return b/scale,p+1
end
local function decodeFobj(a,fd)
local cached=a._fobjCache and a._fobjCache[fd]
if cached then return cached.track,cached.keys end
local blob=a.blob;local len=u32(blob,fd+0x04+1) or 0;local start=f32(blob,fd+0x08+1) or 0
local track=blob:byte(fd+0x0C+1) or 0;local vf=blob:byte(fd+0x0D+1) or 0;local tf=blob:byte(fd+0x0E+1) or 0
local data=a:ptr(fd+0x10);if not data or len<=0 or len>16*1024*1024 then return track,{} end
local p,limit=data+1,math.min(data+len,#blob);local clock=0;local keys={}
local vfmt=vf-(vf%0x20);local tfmt=tf-(tf%0x20);local vscale=2^(vf%0x20);local tscale=2^(tf%0x20)
while p<=limit do
local code;code,p=packed(blob,p,limit);if not code then break end
local op=code%16;local count=floor(code/16)+1;if op==0 or op>6 then break end
for _=1,count do
if p>limit+1 then break end
local value,tan,time=0,0,0
if op==1 or op==2 or op==3 then value,p=animScalar(blob,p,vfmt,vscale,limit);time,p=packed(blob,p,limit)
elseif op==4 then value,p=animScalar(blob,p,vfmt,vscale,limit);tan,p=animScalar(blob,p,tfmt,tscale,limit);time,p=packed(blob,p,limit)
elseif op==5 then tan,p=animScalar(blob,p,tfmt,tscale,limit)
elseif op==6 then value,p=animScalar(blob,p,vfmt,vscale,limit);time,p=packed(blob,p,limit) end
if value==nil or tan==nil then break end
keys[#keys+1]={frame=clock,value=value,tan=tan or 0,op=op};clock=clock+(time or 0)
end
end
if start~=0 then

for _,k in ipairs(keys) do k.frame=k.frame-start end
end
a._fobjCache=a._fobjCache or {}
a._fobjCache[fd]={track=track,keys=keys}
return track,keys
end
local segmentsByKeys=setmetatable({},{__mode="k"})
local function fobjSegments(keys)
local seg={};local n=0
local p0,p1,d0,d1,t0,t1=0,0,0,0,0,0;local opPrev,op=1,1
for i=1,#keys do
local k=keys[i]
opPrev=op;op=k.op
if op==1 or op==2 then p0=p1;p1=k.value;if opPrev~=5 then d0=d1;d1=0 end;t0=t1;t1=k.frame
elseif op==3 then p0=p1;d0=d1;p1=k.value;d1=0;t0=t1;t1=k.frame
elseif op==4 then p0=p1;p1=k.value;d0=d1;d1=k.tan;t0=t1;t1=k.frame
elseif op==5 then d0=d1;d1=k.tan
elseif op==6 then p0=p1;p1=k.value;t0=t1;t1=k.frame end
if op~=5 then n=n+1;seg[n]={p0,p1,d0,d1,t0,t1,opPrev} end
end
segmentsByKeys[keys]=seg
return seg
end
local function fobjValue(keys,frame)
if not keys or #keys==0 then return nil end

if frame<keys[1].frame then return nil end
if frame>=keys[#keys].frame then
for i=#keys,1,-1 do if keys[i].op~=5 then return keys[i].value end end
return nil
end
local seg=segmentsByKeys[keys] or fobjSegments(keys)
local lo,hi=1,#seg
if hi==0 then return 0 end
while lo<hi do
local mid=floor((lo+hi)/2)
if seg[mid][6]>frame then hi=mid else lo=mid+1 end
end
local s=seg[lo]
local p0,p1,d0,d1,t0,t1,opPrev=s[1],s[2],s[3],s[4],s[5],s[6],s[7]
if frame<=t0 then return p0 end;if frame>=t1 then return p1 end
if t0==t1 or opPrev==1 or opPrev==6 then return p0 end
local time=frame-t0;local span=t1-t0
if opPrev==2 then return p0+(p1-p0)*(time/span) end
if opPrev==3 or opPrev==4 or opPrev==5 then
local inv=1/span;local f1=time*time;local f2=inv*inv*f1*time;local f3=3*f1*inv*inv;local f4=f2-f1*inv;local f2b=2*f2*inv
return d1*f4+d0*(time+(f4-f1*inv))+p0*(1+(f2b-f3))+p1*(-f2b+f3)
end
return p0
end
local function findModelSet(a,root)
local scene=a:publicSymbol("scene_data");local sets=scene and a:ptr(scene) or nil;if not sets then return nil end
for i=0,127 do local ms=a:ptr(sets+i*4);if not ms then break end;if a:ptr(ms)==root then return ms end end
end
local function nativeAnimations(a,root)
local ms=findModelSet(a,root);local arr=ms and a:ptr(ms+0x04) or nil;local out={};if not arr then return out end
for i=0,63 do local r=a:ptr(arr+i*4);if not r then break end;out[#out+1]=r end
return out
end

local function nativeMaterialAnimations(a,root)
local ms=findModelSet(a,root);local arr=ms and a:ptr(ms+0x08) or nil;local out={};if not arr then return out end
for i=0,63 do local r=a:ptr(arr+i*4);if not r then break end;out[#out+1]=r end
return out
end
local function nativeClipInfo(a,root,clipIndex)
local clips=nativeAnimations(a,root)
local ci=math.max(0,math.floor(tonumber(clipIndex) or 0))
local ar=clips[ci+1]
if not ar then return nil,#clips end
local maxEnd=0
local aobjs=0
local seen={}
local function walk(aj,depth)
if not aj or seen[aj] or depth>256 then return end
seen[aj]=true
local aobj=a:ptr(aj+0x08)
if aobj then
aobjs=aobjs+1
local ef=f32(a.blob,aobj+0x04+1)
if finite(ef) and ef>=0 and ef<100000 and ef>maxEnd then maxEnd=ef end
end
walk(a:ptr(aj),depth+1)
walk(a:ptr(aj+0x04),depth+1)
end
walk(ar,0)
return {clip=ci,endFrame=maxEnd,frameCount=math.max(1,math.floor(maxEnd+.5)+1),aobjCount=aobjs,clipCount=#clips},#clips
end

local function compileClip(a,root,ar)
local plan={};local seenJ,seenA={},{};local b=a.blob
local function pair(j,aj,depth)
if not j or not aj or seenJ[j] or seenA[aj] or depth>256 then return end
seenJ[j]=true;seenA[aj]=true
local rest={
f32(b,j+0x14+1) or 0,f32(b,j+0x18+1) or 0,f32(b,j+0x1C+1) or 0,
f32(b,j+0x20+1) or 1,f32(b,j+0x24+1) or 1,f32(b,j+0x28+1) or 1,
f32(b,j+0x2C+1) or 0,f32(b,j+0x30+1) or 0,f32(b,j+0x34+1) or 0}
local tracks={}
local aobj=a:ptr(aj+0x08);local fd=aobj and a:ptr(aobj+0x08) or nil;local guard=0
while fd and guard<64 do guard=guard+1;local track,keys=decodeFobj(a,fd)
local slot=(track>=1 and track<=3 and track) or (track>=5 and track<=7 and track+2) or (track>=8 and track<=10 and track-4) or nil
if slot and #keys>0 then tracks[#tracks+1]={slot=slot,keys=keys} end
fd=a:ptr(fd)
end
plan[#plan+1]={j=j,rest=rest,tracks=tracks,classical=(u32(b,aj+0x10+1) or 0)%2==1}
pair(a:ptr(j+0x08),a:ptr(aj),depth+1);pair(a:ptr(j+0x0C),a:ptr(aj+0x04),depth+1)
end
pair(root,ar,0)
return plan
end
local function nativePose(a,root,clipIndex,frame)

local clips=nativeAnimations(a,root)
local ci=math.max(0,math.floor(tonumber(clipIndex) or 0))
local ar=clips[ci+1];if not ar then return nil,#clips end
a._clipPlans=a._clipPlans or {}
local byRoot=a._clipPlans[root];if not byRoot then byRoot={};a._clipPlans[root]=byRoot end
local plan=byRoot[ci]
if not plan then plan=compileClip(a,root,ar);byRoot[ci]=plan end
local pose={};local at=frame or 0
for i=1,#plan do
local e=plan[i];local r=e.rest
local s={r[1],r[2],r[3],r[4],r[5],r[6],r[7],r[8],r[9]}
local tracks=e.tracks
for k=1,#tracks do
local t=tracks[k];local v=fobjValue(t.keys,at)
if v~=nil then s[t.slot]=v end
end
s.classicalScale=e.classical
pose[e.j]=s
end
return pose,#clips
end

local function nativeRetailBoundPose(a,root,clipIndex)
local pose,clipCount=nativePose(a,root,clipIndex,0)
if not pose then return nil,clipCount end
local clips=nativeAnimations(a,root)
local ci=math.max(0,math.floor(tonumber(clipIndex) or 0))
local ar=clips[ci+1]
if not ar then return nil,#clips end
local seenJ,seenA={},{}
local blocker=nil
local function pair(j,aj,depth)
if blocker or not j or not aj or seenJ[j] or seenA[aj] or depth>256 then return end
seenJ[j]=true;seenA[aj]=true
local aobj=a:ptr(aj+0x08)
if aobj then
local aflags=u32(a.blob,aobj+1) or 0
if hasFlag(aflags,0x10000000) then blocker="retail-bound frame-0 AObj NO_UPDATE unsupported";return end
local objId=u32(a.blob,aobj+0x0C+1) or 0

if objId~=0 or a:ptr(aobj+0x0C) then blocker="retail-bound frame-0 AObj obj_id transform unsupported";return end
local fd=a:ptr(aobj+0x08);local guard=0
while fd and guard<64 do
guard=guard+1
local track,keys=decodeFobj(a,fd)
if not ((track>=1 and track<=3) or (track>=5 and track<=10)) then
blocker=("retail-bound frame-0 JObj animation track %d unsupported"):format(track or -1);return
end
local value=fobjValue(keys,0)
if value~=nil and track>=8 and track<=10 and abs(value)<RETAIL_SCALE_MIN then

local s=pose[j]
if not s then blocker="retail-bound frame-0 animated JObj pose unavailable";return end
s[track-4]=RETAIL_SCALE_MIN
end
fd=a:ptr(fd)
end
if fd then blocker="retail-bound frame-0 FObj chain exceeds audit budget";return end
end
pair(a:ptr(j+0x08),a:ptr(aj),depth+1)
pair(a:ptr(j+0x0C),a:ptr(aj+0x04),depth+1)
end
pair(root,ar,0)
if blocker then return nil,clipCount,blocker end
return pose,clipCount
end

local function archiveAt(blob,base)
local fileSize,dataSize,relocs,pubs,ext=u32(blob,base+1),u32(blob,base+5),u32(blob,base+9),u32(blob,base+13),u32(blob,base+17)
if not (fileSize and dataSize and relocs and pubs and ext) then return nil end
if fileSize<0x20 or base+fileSize>#blob or dataSize>=fileSize or relocs>200000 or pubs>8192 or ext>8192 then return nil end
local data=base+0x20;local reloc=data+dataSize;local public=reloc+relocs*4;local external=public+pubs*8;local strings=external+ext*8
if strings>base+fileSize then return nil end
local a={blob=blob,base=base,fileSize=fileSize,dataSize=dataSize,data=data,reloc=reloc,relocCount=relocs,public=public,publicCount=pubs,external=external,externalCount=ext,strings=strings}
function a:ptr(field)
local raw=u32(blob,field+1);if not raw then return nil end
if raw==0 then

if not self._relocatedFields then
local fields={}
for i=0,self.relocCount-1 do
local offset=u32(blob,self.reloc+i*4+1)
if offset and offset>=0 and offset+4<=self.dataSize then fields[self.data+offset]=true end
end
self._relocatedFields=fields
end
if not self._relocatedFields[field] then return nil end
end
local p=self.data+raw;if p<self.data or p>=self.data+self.dataSize then return nil end;return p
end
function a:publicSymbol(name)
for i=0,self.publicCount-1 do local p=self.public+i*8;local ro,no=u32(blob,p+1),u32(blob,p+5);if ro and no then local npos=self.strings+no;if npos<self.base+self.fileSize then local n=cstr(blob,npos+1);if n==name then return self.data+ro end end end end
end
function a:publicSymbols()
local out={}
for i=0,self.publicCount-1 do
local p=self.public+i*8;local ro,no=u32(blob,p+1),u32(blob,p+5)
if ro and no then
local npos=self.strings+no
if npos<self.base+self.fileSize then out[#out+1]={name=cstr(blob,npos+1),ptr=self.data+ro} end
end
end
return out
end
return a
end

local function knownArchiveOffsets(blob)
local out,seen={},{}
local function add(v)if type(v)=="number" and v>=0 and v<=#blob-0x20 and not seen[v] then seen[v]=true;out[#out+1]=v end end
add(0);add(0x20);add(0x40)

if #blob>=0x84 then
local first=u32(blob,1);local at40=u32(blob,0x41)
if first and at40 and first~=at40 then
local gpt=u32(blob,9) or 0;local anim=u32(blob,0x11) or 17
if anim>0 and anim<128 then add(align32(0x84+anim*0xD0)+align32(gpt)) end
add(0xE60+align32(gpt))
elseif first and at40 and first==at40 then add(0x40) end
end
return out,seen
end

function H.findArchives(blob)
local out={};local offsets,seen=knownArchiveOffsets(blob)
local function add(base)
if not seen["a"..base] then
local a=archiveAt(blob,base)
if a then seen["a"..base]=true;out[#out+1]=a end
end
end
for _,base in ipairs(offsets) do add(base) end

if #out==0 then

local max=math.min(0x10000,#blob-0x20)
for base=0,max,4 do add(base) end
end
table.sort(out,function(a,b)return a.base<b.base end)
return out
end

function H.findArchivesDeep(blob,maxBytes)
if type(blob)~="string" then return {} end
local out,seen={},{}
local limit=math.min(tonumber(maxBytes) or #blob,#blob)-0x20
if limit<0 then return out end
for base=0,limit,4 do
local a=archiveAt(blob,base)
if a and not seen[base] then seen[base]=true;out[#out+1]=a end
end
table.sort(out,function(a,b)return a.base<b.base end)
return out
end

function H.findArchive(blob)
local archives=H.findArchives(blob)
for _,a in ipairs(archives) do if a:publicSymbol("scene_data") then return a end end
return archives[1]
end

local function readComp(blob,p,ctype,frac)
frac=frac or 0
if ctype==4 then return f32(blob,p),4 end
if ctype==0 then return (blob:byte(p) or 0)/(2^frac),1 end
if ctype==1 then local v=blob:byte(p) or 0;if v>=128 then v=v-256 end;return v/(2^frac),1 end
if ctype==2 then return (u16(blob,p) or 0)/(2^frac),2 end
if ctype==3 then return (s16(blob,p) or 0)/(2^frac),2 end
return 0,1
end
local function componentCount(attr,cnt,directMode)
if attr==9 then return cnt==0 and 2 or 3 end

if attr==10 then
if cnt==0 then return 3 end
if cnt==1 then return 9 end
if cnt==2 then return directMode and 9 or 3 end
return 3
end

if attr==25 then return (cnt==2 and not directMode) and 3 or 9 end
if attr>=13 and attr<=20 then return cnt==0 and 1 or 2 end
if attr==11 or attr==12 then return 4 end
return 1
end
local function colorDirectBytes(ctype)

if ctype==0 or ctype==3 then return 2 end
if ctype==1 or ctype==4 then return 3 end
if ctype==2 or ctype==5 then return 4 end
return 4
end

local function packedVertexColor(blob,p,ctype)
local width=colorDirectBytes(ctype)
if ctype<0 or ctype>5 or p<1 or p+width-1>#blob then return nil,p end
local b1,b2,b3,b4=blob:byte(p,p+width-1)
local r,g,b,a
if ctype==0 then
local n=b1*256+b2
local r5=floor(n/2048);local g6=floor(n/32)%64;local b5=n%32
r=r5*8+floor(r5/4);g=g6*4+floor(g6/16);b=b5*8+floor(b5/4);a=255
elseif ctype==1 or ctype==2 then r,g,b,a=b1,b2,b3,255
elseif ctype==3 then
r=floor(b1/16)*17;g=(b1%16)*17;b=floor(b2/16)*17;a=(b2%16)*17
elseif ctype==4 then
local n=b1*65536+b2*256+b3
local r6=floor(n/262144)%64;local g6=floor(n/4096)%64
local b6=floor(n/64)%64;local a6=n%64
r=r6*4+floor(r6/16);g=g6*4+floor(g6/16)
b=b6*4+floor(b6/16);a=a6*4+floor(a6/16)
else r,g,b,a=b1,b2,b3,b4 end
return {r/255,g/255,b/255,a/255},p+width
end
local function parseDescs(a,p)
local out={};local blob=a.blob
for _=0,31 do
if not p or p+0x17>=a.base+a.fileSize then break end
local attr=u32(blob,p+1);if not attr or attr==255 then break end
local typ,cnt,ctype=u32(blob,p+5),u32(blob,p+9),u32(blob,p+13)
local scale=blob:byte(p+0x10+1) or 0;local stride=u16(blob,p+0x12+1) or 0

local rawBase=u32(blob,p+0x14+1)
local arr=(rawBase and rawBase<a.dataSize) and (a.data+rawBase) or nil
out[#out+1]={attr=attr,type=typ,count=cnt,ctype=ctype,frac=scale,stride=stride,array=arr}
p=p+0x18
end
return out
end
local function indexed(desc,idx,blob,preserveColors)
if preserveColors and (desc.attr==11 or desc.attr==12) then
if not desc.array then return nil end
local stride=desc.stride>0 and desc.stride or colorDirectBytes(desc.ctype)
return packedVertexColor(blob,desc.array+idx*stride+1,desc.ctype)
end
if not desc.array then return nil end
local n=componentCount(desc.attr,desc.count,false);local sz=(desc.ctype==4 and 4) or ((desc.ctype==2 or desc.ctype==3) and 2 or 1);local stride=desc.stride>0 and desc.stride or n*sz
local p=desc.array+idx*stride+1;local v={};for i=1,n do local q,d=readComp(blob,p,desc.ctype,desc.frac);v[i]=q;p=p+d end;return v
end
local function direct(desc,blob,p)
local n=componentCount(desc.attr,desc.count,true);local v={};for i=1,n do local q,d=readComp(blob,p,desc.ctype,desc.frac);v[i]=q;p=p+d end;return v,p
end
local function readVertex(descs,blob,p,posMap,preserveColors)
local out={}
for _,d in ipairs(descs) do
if d.attr<=8 then

local idx
if d.type==1 or d.type==2 then idx=blob:byte(p) or 0;p=p+1
elseif d.type==3 then idx=u16(blob,p) or 0;p=p+2 end

if d.attr==0 and idx~=nil then out[0]={idx} end
elseif d.type==0 then
elseif d.type==1 then
if d.attr==11 or d.attr==12 then

if preserveColors then out[d.attr],p=packedVertexColor(blob,p,d.ctype)
else p=p+colorDirectBytes(d.ctype) end
else
local v;v,p=direct(d,blob,p);out[d.attr]=v
end
elseif d.type==2 then
local idx=blob:byte(p) or 0;p=p+1
local dataIdx=(d.attr==9 and posMap and posMap[idx]) or idx
out[d.attr]=indexed(d,dataIdx,blob,preserveColors)

if (d.attr==10 or d.attr==25) and d.count==2 then p=p+2 end
elseif d.type==3 then
local idx=u16(blob,p) or 0;p=p+2
local dataIdx=(d.attr==9 and posMap and posMap[idx]) or idx
out[d.attr]=indexed(d,dataIdx,blob,preserveColors)
if (d.attr==10 or d.attr==25) and d.count==2 then p=p+4 end
else return nil,p end
end
return out,p
end

local PLACEHOLDER_MAX_VERT_FRACTION=0.15
local PLACEHOLDER_MIN_DISTANCE_RATIO=1.5
local function groupBounds(verts)
local min,max={1e30,1e30,1e30},{-1e30,-1e30,-1e30}
for _,v in ipairs(verts) do
for k=1,3 do if v[k]<min[k] then min[k]=v[k] end;if v[k]>max[k] then max[k]=v[k] end end
end
return min,max
end
local function filterPlaceholderGroups(groups)
if #groups<2 then return groups,{} end
local totalVerts=0
for _,g in ipairs(groups) do totalVerts=totalVerts+#g.vertices end
if totalVerts==0 then return groups,{} end

local mainIdx,mainCount=1,#groups[1].vertices
for i,g in ipairs(groups) do if #g.vertices>mainCount then mainIdx,mainCount=i,#g.vertices end end
local mainMin,mainMax=groupBounds(groups[mainIdx].vertices)
local mainCenter={(mainMin[1]+mainMax[1])/2,(mainMin[2]+mainMax[2])/2,(mainMin[3]+mainMax[3])/2}
local mainExtent=sqrt((mainMax[1]-mainMin[1])^2+(mainMax[2]-mainMin[2])^2+(mainMax[3]-mainMin[3])^2)
if mainExtent<1e-6 then return groups,{} end
local kept,removed={},{}
for i,g in ipairs(groups) do
local isPlaceholder=false
if i~=mainIdx and not g.texture then
local frac=#g.vertices/totalVerts
if frac<PLACEHOLDER_MAX_VERT_FRACTION then
local gmin,gmax=groupBounds(g.vertices)
local gcenter={(gmin[1]+gmax[1])/2,(gmin[2]+gmax[2])/2,(gmin[3]+gmax[3])/2}
local d=sqrt((gcenter[1]-mainCenter[1])^2+(gcenter[2]-mainCenter[2])^2+(gcenter[3]-mainCenter[3])^2)
if d>mainExtent*PLACEHOLDER_MIN_DISTANCE_RATIO then isPlaceholder=true end
end
end
if isPlaceholder then
removed[#removed+1]={index=i,vertices=#g.vertices}
else
kept[#kept+1]=g
end
end
return kept,removed
end

local MAX_ENVELOPE_BONES=24
local JOBJ_SKELETON=0x00000001
local JOBJ_SKELETON_ROOT=0x00000002

local function inverseBindFor(budget,jobj)
local cached=budget.inverseBindResolved[jobj]
if cached~=nil then return cached or ident() end
local j=jobj
while j do
local m=budget.inverseBindByJobj[j]
if m then budget.inverseBindResolved[jobj]=m;return m end
j=budget.parentByJobj[j]
end
budget.inverseBindMissing=(budget.inverseBindMissing or 0)+1

local m=ident()
budget.inverseBindResolved[jobj]=m
return m
end

local function findSkeletonOwner(budget,jobj)
local j=jobj
while j do
local flags=budget.flagsByJobj[j] or 0
if hasFlag(flags,JOBJ_SKELETON_ROOT) or hasFlag(flags,JOBJ_SKELETON) then return j end
j=budget.parentByJobj[j]
end
end

local function envelopeCoordSystem(budget,ownerJobj)
if not ownerJobj then return nil end
local cached=budget.envelopeCoordCache[ownerJobj]
if cached~=nil then return cached or nil end
local ownerFlags=budget.flagsByJobj[ownerJobj] or 0
if hasFlag(ownerFlags,JOBJ_SKELETON_ROOT) then budget.envelopeCoordCache[ownerJobj]=false;return nil end
local skel=findSkeletonOwner(budget,ownerJobj)
if not skel then budget.envelopeCoordCache[ownerJobj]=false;return nil end
local ownerWorld=budget.worldByJobj[ownerJobj] or ident()
local ownerInvBind=inverseBindFor(budget,ownerJobj)
local coord
if skel==ownerJobj then
coord=invertAffine(ownerInvBind)
elseif hasFlag(budget.flagsByJobj[skel] or 0,JOBJ_SKELETON_ROOT) then
coord=mul(invertAffine(budget.worldByJobj[skel] or ident()),ownerWorld)
else
local skelWorld=budget.worldByJobj[skel] or ident()
coord=mul(invertAffine(mul(skelWorld,ownerInvBind)),ownerWorld)
end
budget.envelopeCoordCache[ownerJobj]=coord
return coord
end

local function envelopeEntries(a,pobj,index)
local cache=a._envelopeEntries;if not cache then cache={};a._envelopeEntries=cache end
local byPobj=cache[pobj];if not byPobj then byPobj={};cache[pobj]=byPobj end
local entries=byPobj[index]
if entries~=nil then return entries or nil end
local tablePtr=a:ptr(pobj+0x14)
local p=tablePtr and a:ptr(tablePtr+index*4) or nil
if not p then byPobj[index]=false;return nil end
entries={}
for _=1,MAX_ENVELOPE_BONES do
local bone=a:ptr(p);if not bone then break end
local w=f32(a.blob,p+4+1)
if w and w>0 then entries[#entries+1]={bone=bone,w=w} end
p=p+8
end
byPobj[index]=entries
return entries
end
local function legacyEnvelopeWorld(a,pobj,index,defaultWorld,budget)
local tablePtr=a:ptr(pobj+0x14);local envelope=tablePtr and a:ptr(tablePtr+index*4) or nil
if not envelope then return defaultWorld end
local bones={};local p=envelope
for _=1,MAX_ENVELOPE_BONES do
local bone=a:ptr(p);if not bone then break end
local w=f32(a.blob,p+4+1);local bw=budget.worldByJobj[bone]
if bw and w and w>0 then bones[#bones+1]={bone=bone,bw=bw,w=w} end;p=p+8
end
if #bones==0 then return defaultWorld end
if #bones==1 then return bones[1].bw end
local acc,total={0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0},0
for _,e in ipairs(bones) do for k=1,16 do acc[k]=acc[k]+e.bw[k]*e.w end;total=total+e.w end
if total>1e-6 and abs(total-1)>1e-4 then for k=1,16 do acc[k]=acc[k]/total end end
return acc
end

local function boneSkin(budget,bone)
local cache=budget.skinByBone;if not cache then cache={};budget.skinByBone=cache end
local m=cache[bone]
if not m then m=mul(budget.worldByJobj[bone],inverseBindFor(budget,bone));cache[bone]=m end
return m
end
local function envelopeWorld(a,pobj,index,defaultWorld,budget,ownerJobj)
if budget.skinFix==false then return legacyEnvelopeWorld(a,pobj,index,defaultWorld,budget) end
local byPobj=budget.envelopeWorldCache[pobj]
if not byPobj then byPobj={};budget.envelopeWorldCache[pobj]=byPobj end
local cached=byPobj[index]
if cached~=nil then return cached or defaultWorld end
local source=envelopeEntries(a,pobj,index)
if not source then byPobj[index]=false;return defaultWorld end
local entries=source
for i=1,#source do
if not budget.worldByJobj[source[i].bone] then
entries={}
for _,e in ipairs(source) do if budget.worldByJobj[e.bone] then entries[#entries+1]=e end end
break
end
end
if #entries==0 then byPobj[index]=false;return defaultWorld end

local coord=envelopeCoordSystem(budget,ownerJobj)
local matrix

if entries[1].w>=1 then
local e=entries[1];matrix=e and budget.worldByJobj[e.bone]
if coord then
matrix=mul(boneSkin(budget,e.bone),coord)
budget.singleEnvelopeCoord=(budget.singleEnvelopeCoord or 0)+1
else
budget.singleEnvelopeNoCoord=(budget.singleEnvelopeNoCoord or 0)+1
end
else
local acc={0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0}
for i=1,#entries do
local e=entries[i];local contribution=boneSkin(budget,e.bone);local w=e.w
for k=1,16 do acc[k]=acc[k]+contribution[k]*w end
end
matrix=coord and mul(acc,coord) or acc
budget.envelopeBlendsMulti=(budget.envelopeBlendsMulti or 0)+1
end
budget.envelopeBlends=(budget.envelopeBlends or 0)+1
if coord then budget.envelopeCoordEntries=(budget.envelopeCoordEntries or 0)+1 end
byPobj[index]=matrix
return matrix
end
local function triangles(kind,verts,out)
if kind==0x90 then for i=1,#verts-2,3 do out[#out+1]={verts[i],verts[i+1],verts[i+2]} end
elseif kind==0x80 then for i=1,#verts-3,4 do out[#out+1]={verts[i],verts[i+1],verts[i+2]};out[#out+1]={verts[i],verts[i+2],verts[i+3]} end
elseif kind==0x98 then for i=3,#verts do if i%2==1 then out[#out+1]={verts[i-2],verts[i-1],verts[i]} else out[#out+1]={verts[i-1],verts[i-2],verts[i]} end end
elseif kind==0xA0 then for i=3,#verts do out[#out+1]={verts[1],verts[i-1],verts[i]} end end
end
local POBJ_SHAPEANIM=0x1000
local function appendDescs(dst,src)

local seen={};for _,d in ipairs(dst) do seen[d.attr]=true end
for _,d in ipairs(src or {}) do
if not seen[d.attr] then dst[#dst+1]=d;seen[d.attr]=true end
end
table.sort(dst,function(a,b) return a.attr<b.attr end)
end
local function shapeVertexMap(a,shape)
if not shape then return nil end
local count=u32(a.blob,shape+0x04+1) or 0
if count<=0 or count>200000 then return nil end
local tables=a:ptr(shape+0x0C);if not tables then return nil end
local first=a:ptr(tables);if not first then return nil end
local map={}
for i=0,count-1 do
local v=s16(a.blob,first+i*2+1);if v==nil then break end
map[i]=v>=0 and v or 0
end
return map
end
local function parsePobjDescs(a,pobj)
local basePtr=a:ptr(pobj+0x08);if not basePtr then return {},nil end
local out=parseDescs(a,basePtr)
local flags=u16(a.blob,pobj+0x0C+1) or 0
local map=nil
if flags%0x2000>=POBJ_SHAPEANIM then
local shape=a:ptr(pobj+0x14)
if shape then

local vertexPtr=a:ptr(shape+0x08)
if vertexPtr and vertexPtr~=basePtr then appendDescs(out,parseDescs(a,vertexPtr)) end
local normalPtr=a:ptr(shape+0x14)
if normalPtr then appendDescs(out,parseDescs(a,normalPtr)) end
map=shapeVertexMap(a,shape)
end
end
return out,map
end
local function uniqueTable(limit)
local byEnv={};local x1,y1,z1,e1={},{},{},{};local n=0
return {x=x1,y=y1,z=z1,e=e1,add=function(x,y,z,e)
if x~=x or y~=y or z~=z then n=n+1;x1[n],y1[n],z1[n],e1[n]=x,y,z,e;return n end
local a=byEnv[e];if not a then a={};byEnv[e]=a end
local b=a[x];if not b then b={};a[x]=b end
local c=b[y];if not c then c={};b[y]=c end
local d=c[z];if not d then n=n+1;d=n;c[z]=d;x1[n],y1[n],z1[n],e1[n]=x,y,z,e end
return d
end}
end
local function compileTriangles(tris,enveloped,budget)
local P,N=uniqueTable(),uniqueTable()
local pi,ni,u,v={},{},{},{};local colors
local envs,envSeen={},{};local n,incomplete,total=0,0,0;local split=false
for ti=1,#tris do
if budget.checkpoint and ti%64==0 then budget.checkpoint() end
local tri=tris[ti];local ok=true
for k=1,#tri do
total=total+1
local pos=tri[k][9];if not (pos and #pos>=2) then ok=false end
end
if ok and #tri==3 then
for k=1,3 do
local vtx=tri[k];local pos=vtx[9];local e=0
if enveloped then
e=floor((vtx[0] and tonumber(vtx[0][1]) or 0)/3)
if not envSeen[e] then envSeen[e]=true;envs[#envs+1]=e end
end
n=n+1
pi[n]=P.add(pos[1] or 0,pos[2] or 0,pos[3] or 0,e)
local nr=vtx[10] or vtx[25]
if nr then ni[n]=N.add(nr[1] or 0,nr[2] or 1,nr[3] or 0,e) else ni[n]=N.add(0,1,0,e) end
local uv=vtx[13];u[n]=uv and uv[1] or 0;v[n]=uv and uv[2] or 0
local other=vtx[14]
if other and (abs(other[1]-u[n])>1e-3 or abs(other[2]-v[n])>1e-3) then split=true end
local color=budget.preserveVertexColors and vtx[11]
if color then colors=colors or {};colors[n]=color end
end
else incomplete=incomplete+1;for k=1,#tri do local pos=tri[k][9];if not (pos and #pos>=2) then total=total-1 end end end
end
P.add,N.add=nil,nil
return {split=split,n=n,pi=pi,ni=ni,u=u,v=v,color=colors,P=P,N=N,enveloped=enveloped,envs=envs,incomplete=incomplete,total=total}
end
local function displayPalette(a,c,pobj,owner,world,budget)
local palette={}
if c.enveloped then
for i=1,#c.envs do local e=c.envs[i];palette[e]=envelopeWorld(a,pobj,e,world,budget,owner) end
else palette[0]=world end
return palette
end
local function skinPositions(c,palette,scale,cx,cy,cz)
local P=c.P;local X,Y,Z,E=P.x,P.y,P.z,P.e;local ox,oy,oz={},{},{}
local last,m=-1,nil
if scale then
for i=1,#X do
local e=E[i];if e~=last then m=palette[e];last=e end
local x,y,z=X[i],Y[i],Z[i]
ox[i]=(m[1]*x+m[2]*y+m[3]*z+m[4]-cx)*scale
oy[i]=(m[5]*x+m[6]*y+m[7]*z+m[8]-cy)*scale
oz[i]=(m[9]*x+m[10]*y+m[11]*z+m[12]-cz)*scale
end
return ox,oy,oz
end
for i=1,#X do
local e=E[i];if e~=last then m=palette[e];last=e end
local x,y,z=X[i],Y[i],Z[i]
ox[i]=m[1]*x+m[2]*y+m[3]*z+m[4]
oy[i]=m[5]*x+m[6]*y+m[7]*z+m[8]
oz[i]=m[9]*x+m[10]*y+m[11]*z+m[12]
end
return ox,oy,oz
end
local function skinNormals(c,palette)
local N=c.N;local X,Y,Z,E=N.x,N.y,N.z,N.e;local ox,oy,oz={},{},{}
for i=1,#X do ox[i],oy[i],oz[i]=normal(palette[E[i]],X[i],Y[i],Z[i]) end
return ox,oy,oz
end
local function parseDisplay(a,pobj,world,budget,ownerJobj)
budget=budget or {displayOps=0,vertices=0,maxDisplayOps=80000,maxVertices=30000}
local blob=a.blob;local pobjFlags=u16(blob,pobj+0x0C+1) or 0
if pobjFlags%0x2000>=POBJ_SHAPEANIM then budget.shapePobjs=(budget.shapePobjs or 0)+1 end
if pobjFlags%0x4000>=0x2000 then budget.envelopePobjs=(budget.envelopePobjs or 0)+1 end
local nDisplay=u16(blob,pobj+0x0E+1) or 0;local dl=a:ptr(pobj+0x10)
if not dl or nDisplay==0 then return {} end
local descs,posMap=parsePobjDescs(a,pobj);if budget.shapeIndexMap==false then posMap=nil end;if #descs==0 then return {} end
local byteLen=nDisplay*32
if byteLen<=0 or byteLen>8*1024*1024 then budget.exhausted="display-list byte budget";return {} end
local pend=math.min(a.base+a.fileSize,dl+byteLen);local p=dl+1;local tris={};local guard=0

local memoKey=tostring(pobj)..":"..tostring(budget.shapeIndexMap)..":"..tostring(budget.preserveVertexColors)
local memo=budget.cacheDisplayLists and a._displayLists and a._displayLists[memoKey]
local firstOps=budget.displayOps
if memo then
tris=memo.tris;budget.displayOps=budget.displayOps+memo.ops
if budget.displayOps>(budget.maxDisplayOps or 80000) then budget.exhausted="display decode operation budget";return {} end
budget.displayMemoHits=(budget.displayMemoHits or 0)+1
end
while not memo and p+2<=pend and guard<8192 and not budget.exhausted do
guard=guard+1;local op=blob:byte(p) or 0;p=p+1
if op~=0 then
local kind=floor(op/8)*8;local n=u16(blob,p) or 0;p=p+2
if n>20000 then budget.exhausted="primitive vertex count";break end
local vs={}
for _=1,n do
if p>pend then break end
budget.displayOps=budget.displayOps+1
if budget.checkpoint and budget.displayOps%128==0 then budget.checkpoint() end
if budget.displayOps>(budget.maxDisplayOps or 80000) then budget.exhausted="display decode operation budget";break end
local v;v,p=readVertex(descs,blob,p,posMap,budget.preserveVertexColors);if not v then break end;vs[#vs+1]=v
end
if budget.exhausted then break end
triangles(kind,vs,tris)
if #tris>20000 then budget.exhausted="triangle budget";break end
end
end
if guard>=8192 then budget.exhausted="display command budget" end
if not memo and not budget.exhausted and budget.cacheDisplayLists then
a._displayLists=a._displayLists or {}
a._displayLists[memoKey]={tris=tris,ops=budget.displayOps-firstOps}
end
local c=memo and memo.compiled
if not c then
c=compileTriangles(tris,pobjFlags%0x4000>=0x2000,budget)
if budget.cacheDisplayLists and a._displayLists[memoKey] then
a._displayLists[memoKey].compiled=c;a._displayLists[memoKey].tris={}
end
end
if c.incomplete>0 then budget.incompleteTriangles=(budget.incompleteTriangles or 0)+c.incomplete end
if budget.vertices+c.total>(budget.maxVertices or 30000) then budget.exhausted="mesh vertex budget";return {} end
local palette=displayPalette(a,c,pobj,ownerJobj,world,budget)
local sx,sy,sz=skinPositions(c,palette)
local nx,ny,nz=skinNormals(c,palette)
local rows={};local pi,ni,cu,cv,colors=c.pi,c.ni,c.u,c.v,c.color
if budget.checkpoint then budget.checkpoint() end
for i=1,c.n do
local p,q=pi[i],ni[i];local color=colors and colors[i]
if color then
rows[i]={sx[p],sy[p],sz[p],cu[i],cv[i],color[1],color[2],color[3],color[4],nx[q],ny[q],nz[q]}
else
rows[i]={sx[p],sy[p],sz[p],cu[i],cv[i],nx[q],ny[q],nz[q]}
end
end
if budget.checkpoint then budget.checkpoint() end
return rows,c
end

local RETAIL_POBJ_SKIP=0x0800
local RETAIL_POBJ_SHAPE=0x1000
local RETAIL_POBJ_ENVELOPE=0x2000
local function retailStrictInverse(m)
if type(m)~="table" then return nil end
local a,b,c,tx=m[1],m[2],m[3],m[4]
local d,e,f,ty=m[5],m[6],m[7],m[8]
local g,h,i,tz=m[9],m[10],m[11],m[12]
if not (finite(a) and finite(b) and finite(c) and finite(tx) and finite(d) and finite(e) and finite(f)
and finite(ty) and finite(g) and finite(h) and finite(i) and finite(tz)) then return nil end
local det=a*(e*i-f*h)-b*(d*i-f*g)+c*(d*h-e*g)

if not finite(det) or abs(det)<1e-12 then return nil end
local id=1/det
local A,B,C=(e*i-f*h)*id,(c*h-b*i)*id,(b*f-c*e)*id
local D,E,F=(f*g-d*i)*id,(a*i-c*g)*id,(c*d-a*f)*id
local G,H,I=(d*h-e*g)*id,(b*g-a*h)*id,(a*e-b*d)*id
return {A,B,C,-(A*tx+B*ty+C*tz),D,E,F,-(D*tx+E*ty+F*tz),G,H,I,-(G*tx+H*ty+I*tz),0,0,0,1}
end
local function retailEnvelopeNodeMatrix(budget,ownerJobj)
if not ownerJobj then return nil,"retail-bound envelope owner JObj unavailable" end
local ownerFlags=budget.flagsByJobj[ownerJobj] or 0

if hasFlag(ownerFlags,JOBJ_SKELETON_ROOT) then return false end
local skeleton=findSkeletonOwner(budget,ownerJobj)
if not skeleton then return nil,"retail-bound envelope skeleton owner unavailable" end
local ownerWorld=budget.worldByJobj[ownerJobj]
local skeletonWorld=budget.worldByJobj[skeleton]
if not (ownerWorld and skeletonWorld) then return nil,"retail-bound envelope skeleton matrix unavailable" end
local base
if skeleton==ownerJobj then
base=budget.inverseBindByJobj[skeleton]
if not base then return nil,"retail-bound envelope model-node matrix unavailable" end
elseif hasFlag(budget.flagsByJobj[skeleton] or 0,JOBJ_SKELETON_ROOT) then
base=skeletonWorld
else
local envelopeMtx=budget.inverseBindByJobj[skeleton]
if not envelopeMtx then return nil,"retail-bound envelope skeleton bind matrix unavailable" end
base=mul(skeletonWorld,envelopeMtx)
end
local inv=retailStrictInverse(base)
if not inv then return nil,"retail-bound envelope model-node matrix singular" end
if skeleton==ownerJobj then return inv end
return mul(inv,ownerWorld)
end
local function retailEnvelopePalette(a,pobj,budget,ownerJobj)
budget.retailEnvelopePalettes=budget.retailEnvelopePalettes or {}
local cached=budget.retailEnvelopePalettes[pobj]
if cached then return cached end
local tablePtr=a:ptr(pobj+0x14)
if not tablePtr then return nil,"retail-bound envelope descriptor palette unavailable" end
local node,nodeWhy=retailEnvelopeNodeMatrix(budget,ownerJobj)
if node==nil and nodeWhy then return nil,nodeWhy end
local palette={}
for slot=0,9 do
local desc=a:ptr(tablePtr+slot*4)
if not desc then break end
local firstBone=a:ptr(desc)
local firstWeight=f32(a.blob,desc+4+1)
if not firstBone then return nil,"retail-bound envelope palette entry is empty" end
if not finite(firstWeight) then return nil,"retail-bound envelope weight invalid" end
local source
if firstWeight>=1 then
local world=budget.worldByJobj[firstBone]
if not world then return nil,"retail-bound envelope joint reference unresolved" end
source=world
if node then
local envelopeMtx=budget.inverseBindByJobj[firstBone]
if not envelopeMtx then return nil,"retail-bound envelope joint bind matrix unavailable" end
source=mul(world,envelopeMtx)
end
else

local acc={0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1}
local p=desc;local count=0
while count<256 do
local bone=a:ptr(p)
if not bone then break end
local weight=f32(a.blob,p+4+1)
local world=budget.worldByJobj[bone]
local envelopeMtx=budget.inverseBindByJobj[bone]
if not finite(weight) then return nil,"retail-bound envelope weight invalid" end
if not world then return nil,"retail-bound envelope joint reference unresolved" end
if not envelopeMtx then return nil,"retail-bound envelope joint bind matrix unavailable" end
local contribution=mul(world,envelopeMtx)
for k=1,12 do acc[k]=acc[k]+contribution[k]*weight end
count=count+1;p=p+8
end
if count==0 then return nil,"retail-bound envelope palette entry is empty" end
if count>=256 and a:ptr(p) then return nil,"retail-bound envelope entry exceeds audit budget" end
source=acc
budget.retailEnvelopeMulti=(budget.retailEnvelopeMulti or 0)+1
end
if node then source=mul(source,node) end

palette[slot]=source
end
if not palette[0] then return nil,"retail-bound envelope palette contains no matrices" end
budget.retailEnvelopePalettes[pobj]=palette
budget.retailEnvelopePaletteCount=(budget.retailEnvelopePaletteCount or 0)+1
return palette
end
local function retailScalarWidth(ctype)
if ctype==0 or ctype==1 then return 1 end
if ctype==2 or ctype==3 then return 2 end
if ctype==4 then return 4 end
return -1
end
local function retailDirectWidth(d)

if d.attr==11 or d.attr==12 then
if d.ctype<0 or d.ctype>5 then return -1 end
return colorDirectBytes(d.ctype)
end
local sz=retailScalarWidth(d.ctype)
if sz<0 then return -1 end
if d.attr==9 then return sz*(d.count==0 and 2 or 3) end
if d.attr==10 then return sz*(d.count==0 and 3 or 1) end
if d.attr==25 then return sz*(d.count==1 and 3 or 1) end
if d.attr>=13 and d.attr<=20 then return sz*(d.count==0 and 1 or 2) end
return -1
end
local function retailDobjPassFlag(renderFlags)

local bit29=hasFlag(renderFlags,0x20000000)
local bit30=hasFlag(renderFlags,0x40000000)
if bit30 and bit29 then return 0x04,"xlu" end
if bit30 then return 0x08,"texedge" end
if bit29 then return nil,"unsupported-rendermode-class-0x20000000" end
return 0x02,"opa"
end
local function retailJobjHasPass(flags,dobjPass)
if dobjPass==0x02 then return hasFlag(flags,0x00040000) end
if dobjPass==0x04 then return hasFlag(flags,0x00080000) end
if dobjPass==0x08 then return hasFlag(flags,0x00100000) end
return false
end
local function retailBoundDisplay(a,pobj,world,budget,ownerJobj)
local blob=a.blob
local pobjFlags=u16(blob,pobj+0x0C+1) or 0
if hasFlag(pobjFlags,RETAIL_POBJ_SKIP) then
budget.skippedPobj800=(budget.skippedPobj800 or 0)+1
return true
end

local mode=hasFlag(pobjFlags,0x2000) and (hasFlag(pobjFlags,0x1000) and 0x3000 or 0x2000)
or (hasFlag(pobjFlags,0x1000) and 0x1000 or 0)
if mode~=0 and mode~=RETAIL_POBJ_SHAPE and mode~=RETAIL_POBJ_ENVELOPE then
budget.exhausted="retail-bound unsupported PObj matrix mode"
return false
end
if mode==RETAIL_POBJ_SHAPE then budget.shapePobjs=(budget.shapePobjs or 0)+1 end
if mode==RETAIL_POBJ_ENVELOPE then budget.envelopePobjs=(budget.envelopePobjs or 0)+1 end

local nDisplay=u16(blob,pobj+0x0E+1) or 0
local dl=a:ptr(pobj+0x10)
if not dl or nDisplay==0 then return true end
local basePtr=a:ptr(pobj+0x08)
local descs=basePtr and parseDescs(a,basePtr) or {}
if #descs==0 then budget.exhausted="retail-bound vertex descriptors unavailable";return false end
local envelopePalette=nil
if mode==RETAIL_POBJ_ENVELOPE then

local why
envelopePalette,why=retailEnvelopePalette(a,pobj,budget,ownerJobj)
if not envelopePalette then budget.exhausted=why or "retail-bound envelope palette unavailable";return false end
end
local byteLen=nDisplay*32
if byteLen<=0 or byteLen>8*1024*1024 then budget.exhausted="retail-bound display-list byte budget";return false end
local pend=math.min(a.base+a.fileSize,dl+byteLen)
local p=dl+1
local commandGuard=0
local primitive={ [0x80]=true,[0x90]=true,[0x98]=true,[0xA0]=true,[0xA8]=true,[0xB0]=true,[0xB8]=true }
while p<=pend and not budget.exhausted do
commandGuard=commandGuard+1
if commandGuard>(budget.maxCommands or 8192) then budget.exhausted="retail-bound display command budget";break end
local raw=blob:byte(p);if raw==nil then break end;p=p+1
if raw==0 then

elseif raw==0x61 then

if p+3>pend then budget.exhausted="retail-bound truncated BP command";break end
p=p+4
else
local kind=floor(raw/8)*8
if not primitive[kind] then
budget.exhausted=("retail-bound unsupported display command 0x%02X"):format(raw)
break
end
if p+1>pend then budget.exhausted="retail-bound truncated primitive header";break end
local count=u16(blob,p) or 0;p=p+2
if count>20000 then budget.exhausted="retail-bound primitive vertex count";break end
for _=1,count do
budget.displayOps=(budget.displayOps or 0)+1
if budget.checkpoint and budget.displayOps%128==0 then budget.checkpoint() end
if budget.displayOps>(budget.maxDisplayOps or 80000) then budget.exhausted="retail-bound display decode operation budget";break end
local matrixByte=nil
local pos=nil
local hasPnMtx=false
for _,d in ipairs(descs) do
local dataPtr=nil
if d.attr>=0 and d.attr<=8 then

local v=blob:byte(p)
if v==nil or p>pend then budget.exhausted="retail-bound truncated matrix index";break end
if d.attr==0 then matrixByte=v;hasPnMtx=true end
p=p+1
elseif d.type==1 then
dataPtr=p
local width=retailDirectWidth(d)
if width<0 or p+width-1>pend then budget.exhausted="retail-bound truncated direct vertex attribute";break end
p=p+width
else

local index
if d.type==2 then
index=blob:byte(p);if index==nil or p>pend then budget.exhausted="retail-bound truncated index8";break end;p=p+1
else
if p+1>pend then budget.exhausted="retail-bound truncated index16";break end
index=u16(blob,p);p=p+2
end
if d.array and index then dataPtr=d.array+index*(d.stride or 0)+1 end
end
if d.attr==9 then
if not dataPtr then budget.exhausted="retail-bound position array unavailable";break end

local x,y,z=f32(blob,dataPtr),f32(blob,dataPtr+4),f32(blob,dataPtr+8)
if not (finite(x) and finite(y) and finite(z)) then budget.exhausted="retail-bound non-float position";break end
pos={x,y,z}
end
end
if budget.exhausted then break end
if mode==RETAIL_POBJ_SHAPE and hasPnMtx then

budget.exhausted="retail-bound shape PNMTXIDX unsupported"
break
end
if pos then
local vertexWorld=world
if mode==RETAIL_POBJ_ENVELOPE and hasPnMtx then
local slot=floor((matrixByte or 0)/3)
vertexWorld=envelopePalette[slot]
if not vertexWorld then budget.exhausted="retail-bound envelope PNMTXIDX references unbuilt palette slot";break end
elseif mode==0 and hasPnMtx then

local slot=floor((matrixByte or 0)/3)
if slot==0 then
vertexWorld=world
elseif slot==1 then
local ref=a:ptr(pobj+0x14)
vertexWorld=ref and budget.worldByJobj[ref] or nil
if not vertexWorld then budget.exhausted="retail-bound rigid PNMTXIDX slot 1 source JObj unavailable";break end
else
budget.exhausted="retail-bound rigid PNMTXIDX exceeds two-matrix palette";break
end
end
local x,y,z=point(vertexWorld,pos[1],pos[2],pos[3])
if not (finite(x) and finite(y) and finite(z)) then budget.exhausted="retail-bound transformed position invalid";break end
for k,v in ipairs({x,y,z}) do
if v<budget.min[k] then budget.min[k]=v end
if v>budget.max[k] then budget.max[k]=v end
end
budget.vertices=(budget.vertices or 0)+1
if budget.vertices>(budget.maxVertices or 200000) then budget.exhausted="retail-bound vertex budget";break end
end
end
end
end
return not budget.exhausted
end
local function decodeTextureObject(a,tobj,slot,sourceTextureState,metadataOnly)
if not tobj then return nil end
local img=a:ptr(tobj+0x4C);if not img then return nil end
local b=a.blob;local data=a:ptr(img);local w,h=u16(b,img+5),u16(b,img+7);local fmt=u32(b,img+9)
if not data or not w or not h or not fmt or w==0 or h==0 or w>2048 or h>2048 then return nil end
local n
if not metadataOnly then
n=GX.dataSize(w,h,fmt);if data+n>a.base+a.fileSize then return nil end
end
local palette,palFmt,pp=nil,nil,nil;local tlut=a:ptr(tobj+0x50)
if tlut then pp=a:ptr(tlut);palFmt=u32(b,tlut+5);local count=u16(b,tlut+0x0C+1) or 0;if pp and count>0 and pp+count*2<=a.base+a.fileSize then palette=b:sub(pp+1,pp+count*2) end end

local rgba
if not metadataOnly then
a._decodedTextures=a._decodedTextures or {}
local key=("%d:%d:%d:%d:%d"):format(data,w,h,fmt,pp or -1)
rgba=a._decodedTextures[key]
if not rgba then
local ok,decoded=pcall(GX.decode,b:sub(data+1,data+n),w,h,fmt,palette,palFmt)
if not ok then return nil end
rgba=decoded;a._decodedTextures[key]=rgba
end
end

local wrapS=u32(b,tobj+0x34+1)
local wrapT=u32(b,tobj+0x38+1)
local flags=u32(b,tobj+0x40+1) or 0
local texture={
w=w,h=h,format=fmt,rgba=rgba,dataOffset=data-a.data,
wrapS=wrapS,wrapT=wrapT,slot=slot or 0,
texgen=u32(b,tobj+0x0C+1) or 0,flags=flags,
}
local function vector(off,default)
local v={}
for k=1,3 do local n=f32(b,tobj+off+(k-1)*4+1);v[k]=finite(n) and n or default end
return v
end

texture.coordinateMode=flags%16
texture.rotation=vector(0x10,0);texture.scale=vector(0x1C,1);texture.translation=vector(0x28,0)
texture.repeatS=b:byte(tobj+0x3C+1) or 1;texture.repeatT=b:byte(tobj+0x3D+1) or 1

if sourceTextureState~=true then return texture end
local blending=f32(b,tobj+0x44+1)
texture.colorMap=floor(flags/0x10000)%16;texture.alphaMap=floor(flags/0x100000)%16
texture.blending=finite(blending) and blending or 1

local tev=a:ptr(tobj+0x58)
if tev and tev+31<a.base+a.fileSize then
texture.tev={bytes={b:byte(tev+1,tev+28)},active=u32(b,tev+29) or 0}
end

texture.magFilt=u32(b,tobj+0x48+1)
texture.mipmap=(u32(b,img+0x0C+1) or 0)~=0
texture.minLOD=f32(b,img+0x10+1);texture.maxLOD=f32(b,img+0x14+1)
local lod=a:ptr(tobj+0x54)
if lod and lod+0x0F<a.base+a.fileSize then
texture.minFilt=u32(b,lod+1)
texture.lodBias=f32(b,lod+0x04+1)
texture.biasClamp=(b:byte(lod+0x08+1) or 0)~=0
texture.edgeLOD=(b:byte(lod+0x09+1) or 0)~=0
texture.maxAnisotropy=u32(b,lod+0x0C+1)
else

texture.minFilt=5;texture.lodBias=0;texture.biasClamp=false;texture.edgeLOD=false;texture.maxAnisotropy=0
end
texture.effectiveMinFilt=texture.mipmap and texture.minFilt or ((tonumber(texture.minFilt) or 5)%2)
return texture
end

local function textureBaseMatrix(t)
if not t or t.texgen~=4 then return nil end
local s,r,p=t.scale or {1,1,1},t.rotation or {0,0,0},t.translation or {0,0,0}
local rs,rt=tonumber(t.repeatS) or 1,tonumber(t.repeatT) or 1
if rs<=0 or rt<=0 then return nil end
local sx=abs(s[1])<1e-10 and 0 or rs/s[1]
local sy=abs(s[2])<1e-10 and 0 or rt/s[2]
local tm=localM(0,0,0,1,1,1,-p[1],-(p[2]+(t.wrapT==2 and s[2]/rt or 0)),p[3])
local rm=localM(r[1],r[2],-r[3],1,1,1,0,0,0)
local sm=localM(0,0,0,sx,sy,s[3],0,0,0)
return mul(sm,mul(rm,tm))
end
local function sourceTextureMatrix(t)
if not t or t.coordinateMode~=0 then return nil end
return textureBaseMatrix(t)
end

local function reflectionTextureMatrix(t)
if not t or tonumber(t.coordinateMode)~=1 then return nil end
local m=textureBaseMatrix(t);if not m then return nil end
local out={0,0,0,0, 0,0,0,0, 0,0,0,0, 0,0,0,1}
for row=0,2 do
local at=row*4+1
out[at]=.5*m[at]
out[at+1]=-.5*m[at+1]
out[at+2]=0
out[at+3]=.5*m[at]+.5*m[at+1]+m[at+2]+m[at+3]
end
return out
end
local function applySourceTextureState(rows,t,enabled)
if not enabled then return false end
local m=sourceTextureMatrix(t)

if not m or abs(m[9])>1e-10 or abs(m[10])>1e-10 then return false end
local q=m[11]+m[12]
if abs(q)<1e-10 then return false end
for _,v in ipairs(rows) do
local u,w=v[4],v[5]
v[4]=(m[1]*u+m[2]*w+m[3]+m[4])/q
v[5]=(m[5]*u+m[6]*w+m[7]+m[8])/q
end
return true
end

local function firstEnabledTexture(a,mobj,sourceTextureState,metadataOnly)
if not mobj then return nil end
local b=a.blob
local renderFlags=u32(b,mobj+0x04+1) or 0
local tobj=a:ptr(mobj+0x08)
local slot=0
while tobj and slot<8 do
local enabled=(math.floor(renderFlags/(2^(slot+4)))%2)==1
if enabled then
local tex=decodeTextureObject(a,tobj,slot,sourceTextureState,metadataOnly)
if tex then return tex,tobj end
end
tobj=a:ptr(tobj+0x04)
slot=slot+1
end
return nil
end

-- A surface's second picture, when it uses the first one's coordinates and lies on the same unlit colour.
local function furtherTextures(a,mobj,first)
if not (mobj and first) or tonumber(first.coordinateMode)~=0 then return nil,nil end
local b=a.blob
local renderFlags=u32(b,mobj+0x04+1) or 0
local tobj,slot=a:ptr(mobj+0x08),0
local out,ramp={},nil
local function shaded(t,at)
-- A custom stage that runs the picture between two fixed colours.
local tev=a:ptr(at+0x58)
if tev and (u32(b,tev+29) or 0)>=0x40000000 and b:byte(tev+9)==0x85 and b:byte(tev+10)==0x80 and b:byte(tev+11)==8 and b:byte(tev+12)==15 then
t.ramp={{b:byte(tev+21,tev+23)},{b:byte(tev+17,tev+19)}}
end
return t
end
while tobj and slot<8 do
if math.floor(renderFlags/(2^(slot+4)))%2==1 then
local flags=u32(b,tobj+0x41) or 0
local op=math.floor(flags/0x10000)%16
if slot==first.slot then
local t=shaded({},tobj)
if t.ramp then ramp=decodeTextureObject(a,tobj,slot,true);if ramp then ramp.ramp=t.ramp end end
elseif flags%16==0 and math.floor(flags/16)%2==1 and (op==4 or op==7) then
local t=decodeTextureObject(a,tobj,slot,true)
if t then t.texgen=first.texgen;out[#out+1]={texture=shaded(t,tobj),tobj=tobj} end
end
end
tobj=a:ptr(tobj+0x04);slot=slot+1
end
return out[1] and out or nil,ramp
end
local function materialInfo(a,mobj)
if not mobj then return nil end
local b=a.blob
local flags=u32(b,mobj+0x04+1) or 0
local mat=a:ptr(mobj+0x0C)
local info={

renderFlags=flags,
xlu=(math.floor(flags/0x40000000)%2)==1,
noz=(math.floor(flags/0x20000000)%2)==1,
shadow=(math.floor(flags/0x04000000)%2)==1,
effect=(math.floor(flags/0x02000000)%2)==1,
useConstant=(math.floor(flags/0x1)%2)==1,
useVertexColor=(math.floor(flags/0x2)%2)==1,
useDiffuseLighting=(math.floor(flags/0x4)%2)==1,
textureMask=math.floor(flags/0x10)%256,
}
if mat and mat+0x13<a.base+a.fileSize then
local function color(off)
return {(b:byte(mat+off+1) or 255)/255,(b:byte(mat+off+2) or 255)/255,(b:byte(mat+off+3) or 255)/255}
end
info.ambient=color(0x00)
info.diffuse=color(0x04)
info.specular=color(0x08)
local alpha=f32(b,mat+0x0C+1);if finite(alpha) then info.alpha=math.max(0,math.min(1,alpha)) end
local shine=f32(b,mat+0x10+1);if finite(shine) then info.shininess=math.max(0,shine) end
end

local pe=a:ptr(mobj+0x14)
if pe and pe+11<a.base+a.fileSize then
info.pe={
flags=b:byte(pe+1) or 0,ref0=b:byte(pe+2) or 0,ref1=b:byte(pe+3) or 0,
dstAlpha=b:byte(pe+4) or 0,type=b:byte(pe+5) or 0,
srcFactor=b:byte(pe+6) or 0,dstFactor=b:byte(pe+7) or 0,logicOp=b:byte(pe+8) or 0,
zComp=b:byte(pe+9) or 0,alphaComp0=b:byte(pe+10) or 0,
alphaOp=b:byte(pe+11) or 0,alphaComp1=b:byte(pe+12) or 0,
}
end
return info
end

local function animClamp01(v)
v=tonumber(v) or 0
if v<=0 then return 0 elseif v>=1 then return 1 end
return v
end
local function animColor8(v)return math.floor(255*animClamp01(v))/255 end
local function animRef8(v)return math.floor(255*animClamp01(v)) end

local function nativeMaterialPoseRoot(a,root,clipIndex,frame,options)
local clips=nativeMaterialAnimations(a,root)
local ci=math.max(0,math.floor(tonumber(clipIndex) or 0))
local maroot=clips[ci+1]
if not maroot then return nil,#clips,("native material animation index %d unavailable (%d source clips)"):format(ci,#clips) end
local byDobj={};local animated=false;local blocker=nil;local seenJ={}
local function evalMaterial(dobj,ma)
local mobj=a:ptr(dobj+0x08)
local state=materialInfo(a,mobj)
byDobj[dobj]=state
if not ma or not state then return end
if a:ptr(ma+0x08) and not (options and options.separateTextureAnimation) then
blocker="native material animation carries unsupported HSD_TexAnim";return
end
if a:ptr(ma+0x0C) then blocker="native material animation carries unsupported renderanim";return end
local aobj=a:ptr(ma+0x04);local fd=aobj and a:ptr(aobj+0x08) or nil;local guard=0
while fd and guard<64 and not blocker do
guard=guard+1
local track,keys=decodeFobj(a,fd);local v=fobjValue(keys,frame or 0)
local affectsMat=(track>=1 and track<=10) and state.diffuse~=nil
local affectsPe=(track>=11 and track<=13) and state.pe~=nil
if v~=nil then
if track>=1 and track<=3 and state.ambient then
state.ambient[track]=animColor8(v);animated=true
elseif track>=4 and track<=6 and state.diffuse then
state.diffuse[track-3]=animColor8(v);animated=true
elseif track>=7 and track<=9 and state.specular then
state.specular[track-6]=animColor8(v);animated=true
elseif track==10 and state.diffuse then
state.alpha=animClamp01(1-v);animated=true
elseif track==11 and state.pe then
state.pe.ref0=animRef8(v);animated=true
elseif track==12 and state.pe then
state.pe.ref1=animRef8(v);animated=true
elseif affectsMat or affectsPe then
blocker=("native material animation track %d unsupported by trainer renderer"):format(track or -1)
elseif track<1 or track>13 then
blocker=("native material animation track %d unknown"):format(track or -1)
end
elseif (track>=4 and track<=6 and state.diffuse) or (track==10 and state.diffuse) or ((track==11 or track==12) and state.pe) then

animated=true
elseif (affectsMat or affectsPe) and not (track==4 or track==5 or track==6 or track==10 or track==11 or track==12) then
blocker=("native material animation track %d unsupported by trainer renderer"):format(track or -1)
elseif track<1 or track>13 then
blocker=("native material animation track %d unknown"):format(track or -1)
end
fd=a:ptr(fd)
end
if fd and not blocker then blocker="native material animation FObj chain exceeds audit budget" end
end
local function pair(j,mj,depth)
if blocker or not j or seenJ[j] or depth>256 then return end
seenJ[j]=true
local dobj=a:ptr(j+0x10);local ma=mj and a:ptr(mj+0x08) or nil;local guard=0
while dobj and guard<256 and not blocker do
guard=guard+1;evalMaterial(dobj,ma)
dobj=a:ptr(dobj+0x04);ma=ma and a:ptr(ma) or nil
end
if dobj and not blocker then blocker="native material animation DObj chain exceeds audit budget";return end
local child=a:ptr(j+0x08);local childMat=mj and a:ptr(mj) or nil;local childGuard=0
while child and childGuard<256 and not blocker do
childGuard=childGuard+1;pair(child,childMat,depth+1)
child=a:ptr(child+0x0C);childMat=childMat and a:ptr(childMat+0x04) or nil
end
if child and not blocker then blocker="native material animation JObj sibling chain exceeds audit budget" end
end
pair(root,maroot,0)
if blocker then return nil,#clips,blocker end
return {byDobj=byDobj,animated=animated,clip=ci,clipCount=#clips},#clips
end

local function textureAffine(t)
local m=sourceTextureMatrix(t)
if not m or abs(m[9])>1e-10 or abs(m[10])>1e-10 then return nil,"non-affine source texture matrix" end
local q=m[11]+m[12]
if abs(q)<1e-10 then return nil,"degenerate source texture matrix" end
return {m[1]/q,m[2]/q,(m[3]+m[4])/q,m[5]/q,m[6]/q,(m[7]+m[8])/q}
end

local function textureAffineInverse(m)
if type(m)~="table" then return nil,"source texture affine unavailable" end
local det=(tonumber(m[1]) or 0)*(tonumber(m[5]) or 0)-(tonumber(m[2]) or 0)*(tonumber(m[4]) or 0)
if abs(det)<1e-12 then return nil,"singular source texture affine" end
local a,b,c,d,e,f=m[1],m[2],m[3],m[4],m[5],m[6]
return {e/det,-b/det,(b*f-e*c)/det,-d/det,a/det,(d*c-a*f)/det}
end
local function textureAnimKeysConstant(keys,value)
value=tonumber(value) or 0
for _,k in ipairs(keys or {}) do

if k.op~=5 and (not finite(k.value) or abs((tonumber(k.value) or 0)-value)>1e-8) then return false end
if (k.op==4 or k.op==5) and abs(tonumber(k.tan) or 0)>1e-8 then return false end
end
return true
end
local function textureAnimBase(state,baseInverse)
local s,r,p=state.scale or {1,1,1},state.rotation or {0,0,0},state.translation or {0,0,0}
return {scale={s[1] or 1,s[2] or 1},rotationZ=r[3] or 0,translation={p[1] or 0,p[2] or 0},
repeatS=tonumber(state.repeatS) or 1,repeatT=tonumber(state.repeatT) or 1,wrapT=tonumber(state.wrapT) or 0,baseInverse=baseInverse}
end

local function nativeTexturePoseRoot(a,root,clipIndex,frame,sourceStates)
local clips=nativeMaterialAnimations(a,root)
local ci=math.max(0,math.floor(tonumber(clipIndex) or 0))
local maroot=clips[ci+1]
if not maroot then return nil,#clips,("native texture animation index %d unavailable (%d source clips)"):format(ci,#clips) end
local byDobj={};local animated=false;local blocker=nil;local seenJ={};local maxEnd=0
local function noteAObj(aobj)
if not aobj then return end
local e=f32(a.blob,aobj+0x04+1)
if not finite(e) or e<0 then blocker="native HSD_TexAnim AObj end frame invalid";return end
if e>maxEnd then maxEnd=e end
end
local function evalTexture(dobj,ma)
if blocker then return end
local mobj=a:ptr(dobj+0x08)
local supplied=sourceStates and sourceStates[dobj]
local state,tobj
if supplied and supplied.state and supplied.tobj then
local s,r,p=supplied.state.scale or {1,1,1},supplied.state.rotation or {0,0,0},supplied.state.translation or {0,0,0}
state={coordinateMode=supplied.state.coordinateMode,texgen=supplied.state.texgen,blending=supplied.state.blending,
wrapT=supplied.state.wrapT,repeatS=supplied.state.repeatS,repeatT=supplied.state.repeatT,
scale={s[1],s[2],s[3]},rotation={r[1],r[2],r[3]},translation={p[1],p[2],p[3]}}
tobj=supplied.tobj
elseif not sourceStates then
state,tobj=firstEnabledTexture(a,mobj,true)
end
if ma then noteAObj(a:ptr(ma+0x04)) end
local texanim=ma and a:ptr(ma+0x08) or nil

local scan,scanGuard=texanim,0
while scan and scanGuard<64 and not blocker do
scanGuard=scanGuard+1;noteAObj(a:ptr(scan+0x08));scan=a:ptr(scan)
end
if scan and not blocker then blocker="native HSD_TexAnim chain exceeds audit budget";return end
if not (state and tobj) then return end
if not texanim then return end
local authoredId=u32(a.blob,tobj+0x08+1)
local ta,guard=texanim,0
while ta and guard<64 do
guard=guard+1
if u32(a.blob,ta+0x04+1)==authoredId then break end
ta=a:ptr(ta)
end
if ta and guard>=64 and u32(a.blob,ta+0x04+1)~=authoredId then blocker="native HSD_TexAnim chain exceeds audit budget";return end
if not ta then return end
local nImage=u16(a.blob,ta+0x14+1) or 0
local nTlut=u16(a.blob,ta+0x16+1) or 0
if a:ptr(ta+0x0C) or nImage~=0 then blocker="native HSD_TexAnim image switching unsupported by Waza renderer";return end
if a:ptr(ta+0x10) or nTlut~=0 then blocker="native HSD_TexAnim TLUT switching unsupported by Waza renderer";return end
local aobj=a:ptr(ta+0x08);local fd=aobj and a:ptr(aobj+0x08) or nil;guard=0
local baseBlend=tonumber(state.blending) or 1
local baseAffine,baseWhy=textureAffine(state)
if not baseAffine then blocker=baseWhy;return end
local baseInverse,invWhy=textureAffineInverse(baseAffine)
if not baseInverse then blocker=invWhy;return end

local baseState=textureAnimBase(state,baseInverse)
local tracks={}
local ends
while fd and guard<64 and not blocker do
guard=guard+1
local track,keys=decodeFobj(a,fd)
if type(track)~="number" then blocker="native HSD_TexAnim track id unavailable";break end
local v=fobjValue(keys,frame or 0)
if track==2 or track==3 or track==4 or track==5 or track==8 then
for _,k in ipairs(keys) do
if not finite(k.frame) or not finite(k.value) or not finite(k.tan) then
blocker=("native HSD_TexAnim track %d contains non-finite source keys"):format(track);break
end
end
if blocker then break end
animated=true
tracks[track]=keys
if v~=nil then
if not finite(v) then blocker=("native HSD_TexAnim track %d is non-finite"):format(track);break end
if track==2 then state.translation[1]=v
elseif track==3 then state.translation[2]=v
elseif track==4 then state.scale[1]=v
elseif track==5 then state.scale[2]=v
else state.rotation[3]=v end
end
elseif track==6 or track==7 then

if not textureAnimKeysConstant(keys,0) then blocker=("native HSD_TexAnim track %d requires projective UVs"):format(track);break end
elseif track==9 then
if not textureAnimKeysConstant(keys,baseBlend) then blocker="native HSD_TexAnim animated blend unsupported by Waza renderer";break end
elseif track==1 then
blocker="native HSD_TexAnim image-index track unsupported by Waza renderer"
elseif track>=12 and track<=23 then
-- 12-15 and 16-19 move the bright and the dark end of the texture's gradient; no texture on the disc reads the third colour.
if track<20 and v~=nil then
if not finite(v) then blocker=("native HSD_TexAnim track %d is non-finite"):format(track);break end
ends=ends or {};ends[track-11]=animColor8(v)
end
if track<20 then animated=true end
elseif track>=10 and track<=24 then
blocker=("native HSD_TexAnim track %d unsupported by Waza renderer"):format(track)
else
blocker=("native HSD_TexAnim track %d unknown"):format(track)
end
fd=a:ptr(fd)
end
if fd and not blocker then blocker="native HSD_TexAnim FObj chain exceeds audit budget";return end
if blocker then return end
local affine,why=textureAffine(state)
if not affine then blocker=why;return end
byDobj[dobj]={affine=affine,ends=ends,sourceTextureId=authoredId,
animation={revision=1,base=baseState,tracks=tracks}}
end
local function pair(j,mj,depth)
if blocker or not j or seenJ[j] or depth>256 then return end
seenJ[j]=true
local dobj=a:ptr(j+0x10);local ma=mj and a:ptr(mj+0x08) or nil;local guard=0
while dobj and guard<256 and not blocker do
guard=guard+1;evalTexture(dobj,ma)
dobj=a:ptr(dobj+0x04);ma=ma and a:ptr(ma) or nil
end
if dobj and not blocker then blocker="native texture animation DObj chain exceeds audit budget";return end
local child=a:ptr(j+0x08);local childMat=mj and a:ptr(mj) or nil;local childGuard=0
while child and childGuard<256 and not blocker do
childGuard=childGuard+1;pair(child,childMat,depth+1)
child=a:ptr(child+0x0C);childMat=childMat and a:ptr(childMat+0x04) or nil
end
if child and not blocker then blocker="native texture animation JObj sibling chain exceeds audit budget" end
end
pair(root,maroot,0)
if blocker then return nil,#clips,blocker end
return {byDobj=byDobj,animated=animated,clip=ci,clipCount=#clips,endFrame=maxEnd},#clips
end

local function nativeArenaMaterialAnimationRoot(a,root,clipIndex)
local clips=nativeMaterialAnimations(a,root)
local ci=math.max(0,math.floor(tonumber(clipIndex) or 0))
local maroot=clips[ci+1]
if not maroot then return nil,#clips,("native arena material animation index %d unavailable (%d source clips)"):format(ci,#clips) end
local byDobj={};local maxEnd=0;local fatal=nil;local seenJ={}
local function noteAObj(aobj)
if not aobj then return end
local e=f32(a.blob,aobj+0x04+1)
if not finite(e) or e<0 then fatal="native arena material AObj end frame invalid";return end
if e>maxEnd then maxEnd=e end
end
local function evalMaterial(dobj,ma)
if fatal then return end
local aobj=ma and a:ptr(ma+0x04) or nil;noteAObj(aobj)
local ta=ma and a:ptr(ma+0x08) or nil;local tg=0
while ta and tg<64 and not fatal do tg=tg+1;noteAObj(a:ptr(ta+0x08));ta=a:ptr(ta) end
if ta and not fatal then fatal="native arena material TexAnim chain exceeds audit budget";return end
if not aobj then byDobj[dobj]={revision=1,state="static"};return end
local tracks={};local animated=false;local blocked=false;local fd=a:ptr(aobj+0x08);local guard=0
while fd and guard<64 do
guard=guard+1
local track,keys=decodeFobj(a,fd)
if type(track)~="number" then blocked=true;break end
if track>=1 and track<=10 then
for _,k in ipairs(keys) do
if not finite(k.frame) or not finite(k.value) or not finite(k.tan) then blocked=true;break end
end
if blocked then break end
if #keys>0 then tracks[track]=keys;animated=true end
elseif track>=11 and track<=13 then
blocked=true
else
blocked=true
end
fd=a:ptr(fd)
end
if fd then blocked=true end
if blocked then byDobj[dobj]={revision=1,state="blocked"}
elseif animated then byDobj[dobj]={revision=1,state="animated",tracks=tracks}
else byDobj[dobj]={revision=1,state="static"} end
end
local function pair(j,mj,depth)
if fatal or not j or seenJ[j] or depth>256 then return end
seenJ[j]=true
local dobj=a:ptr(j+0x10);local ma=mj and a:ptr(mj+0x08) or nil;local guard=0
while dobj and guard<256 and not fatal do
guard=guard+1;evalMaterial(dobj,ma);dobj=a:ptr(dobj+0x04);ma=ma and a:ptr(ma) or nil
end
if dobj and not fatal then fatal="native arena material DObj chain exceeds audit budget";return end
local child=a:ptr(j+0x08);local childMat=mj and a:ptr(mj) or nil;local childGuard=0
while child and childGuard<256 and not fatal do
childGuard=childGuard+1;pair(child,childMat,depth+1);child=a:ptr(child+0x0C);childMat=childMat and a:ptr(childMat+0x04) or nil
end
if child and not fatal then fatal="native arena material JObj sibling chain exceeds audit budget" end
end
pair(root,maroot,0)
if fatal then return nil,#clips,fatal end
return {byDobj=byDobj,clip=ci,clipCount=#clips,endFrame=maxEnd},#clips
end

local function plausibleJobj(a,p)
if not p or p<a.data or p+0x3F>=a.data+a.dataSize then return false end
local b=a.blob;local flags=u32(b,p+0x04+1) or 0
local sx,sy,sz=f32(b,p+0x20+1),f32(b,p+0x24+1),f32(b,p+0x28+1)
local tx,ty,tz=f32(b,p+0x2C+1),f32(b,p+0x30+1),f32(b,p+0x34+1)

return finite(sx) and finite(sy) and finite(sz) and finite(tx) and finite(ty) and finite(tz)
and abs(sx)<10000 and abs(sy)<10000 and abs(sz)<10000
and abs(tx)<1e8 and abs(ty)<1e8 and abs(tz)<1e8
end

local function semanticModelRoots(a,maxRoots)
maxRoots=tonumber(maxRoots) or 192
local roots,seen={},{}
local scene=a:publicSymbol("scene_data")
local sets=scene and a:ptr(scene) or nil
if not sets then return roots end
for i=0,maxRoots-1 do
local modelSet=a:ptr(sets+i*4)
if not modelSet then break end
local root=a:ptr(modelSet)
if root and plausibleJobj(a,root) and not seen[root] then
seen[root]=true
roots[#roots+1]=root
end
end
return roots
end

local function candidateRoots(a,maxRoots)
maxRoots=tonumber(maxRoots) or 192
local raw,rawSeen,roots,rootSeen={}, {},{},{}
local function full()return #roots>=maxRoots end
local function addRaw(p)if p and not rawSeen[p] then rawSeen[p]=true;raw[#raw+1]=p end end
local function addRoot(p)
if not full() and plausibleJobj(a,p) and not rootSeen[p] then rootSeen[p]=true;roots[#roots+1]=p end
end
local scene=a:publicSymbol("scene_data")
if scene then
addRaw(scene)

local sets=a:ptr(scene)
if sets then
for i=0,127 do
if full() then break end
local modelSet=a:ptr(sets+i*4)
if not modelSet then break end
addRoot(a:ptr(modelSet))
end
end

for off=4,0x0C,4 do addRaw(a:ptr(scene+off)) end
end

for _,sym in ipairs(a:publicSymbols()) do addRaw(sym.ptr);addRoot(sym.ptr);if full() then break end end
for _,p in ipairs(raw) do
if full() then break end
addRoot(p);for off=0,0x40,4 do if full() then break end;addRoot(a:ptr(p+off)) end
end

if not full() then
local relocLimit=math.min(a.relocCount,20000)
for i=0,relocLimit-1 do
local fieldOff=u32(a.blob,a.reloc+i*4+1)
if fieldOff and fieldOff<a.dataSize then addRoot(a:ptr(a.data+fieldOff)) end
if full() then break end
end
end
return roots
end

local function extractRetailBoundRoot(a,root,animationIndex,opts)
opts=opts or {}
animationIndex=tonumber(animationIndex)
if animationIndex==nil or animationIndex<0 or animationIndex~=floor(animationIndex) then
return nil,"retail-bound exact animation index required"
end
local pose,clipCount,poseBlocker=nativeRetailBoundPose(a,root,animationIndex)
if not pose then
if poseBlocker then return nil,poseBlocker end
return nil,("retail-bound animation index %d unavailable (%d source clips)"):format(animationIndex,clipCount or 0)
end

local worldByJobj,parentByJobj,flagsByJobj,inverseBindByJobj,scaleByJobj={},{},{},{},{}
local mapSeen={}
local blocker=nil
local function jobjSRT(j)
local v=pose[j]
if v then return v[1],v[2],v[3],v[4],v[5],v[6],v[7],v[8],v[9],v.classicalScale end
local b=a.blob
local flags=u32(b,j+0x04+1) or 0
return f32(b,j+0x14+1) or 0,f32(b,j+0x18+1) or 0,f32(b,j+0x1C+1) or 0,
f32(b,j+0x20+1) or 1,f32(b,j+0x24+1) or 1,f32(b,j+0x28+1) or 1,
f32(b,j+0x2C+1) or 0,f32(b,j+0x30+1) or 0,f32(b,j+0x34+1) or 0,hasFlag(flags,0x8)
end
local function unsupportedTransform(flags,j)
if hasFlag(flags,0x1000) then return "retail-bound JObj instance transform unsupported" end
if hasFlag(flags,0x20000) then return "retail-bound quaternion JObj transform unsupported" end
if hasFlag(flags,0x800000) then return "retail-bound user-defined JObj matrix unsupported" end
if hasFlag(flags,0x1000000) then return "retail-bound independent-parent JObj matrix unsupported" end
if hasFlag(flags,0x2000000) then return "retail-bound independent-SRT JObj matrix unsupported" end
if floor(flags/0x200000)%4~=0 then return "retail-bound IK JObj transform unsupported" end
if a:ptr(j+0x3C) then return "retail-bound constrained RObj transform unsupported" end
end
local function mapWorld(j,parent,parentJobj,depth)
if blocker or not j or mapSeen[j] or depth>256 then return end
if not plausibleJobj(a,j) then blocker="retail-bound invalid JObj descriptor";return end
mapSeen[j]=true
local flags=u32(a.blob,j+0x04+1) or 0
flagsByJobj[j]=flags;parentByJobj[j]=parentJobj
blocker=unsupportedTransform(flags,j) or blocker
if blocker then return end
local ibp=a:ptr(j+0x38);if ibp then inverseBindByJobj[j]=hsdMatrix4x3(a,ibp) end
local rx,ry,rz,sx,sy,sz,tx,ty,tz,classical=jobjSRT(j)
if not (finite(rx) and finite(ry) and finite(rz) and finite(sx) and finite(sy) and finite(sz)
and finite(tx) and finite(ty) and finite(tz)) then blocker="retail-bound invalid JObj frame-0 SRT";return end
local parentScale=parentJobj and scaleByJobj[parentJobj] or nil
scaleByJobj[j]=inheritedScale(parentScale,sx,sy,sz,classical)
worldByJobj[j]=mul(parent,localM(rx,ry,rz,sx,sy,sz,tx,ty,tz,parentScale))
mapWorld(a:ptr(j+0x08),worldByJobj[j],j,depth+1)
mapWorld(a:ptr(j+0x0C),parent,parentJobj,depth+1)
end
mapWorld(root,ident(),nil,0)
if blocker then return nil,blocker end

local budget={
checkpoint=opts.checkpoint,displayOps=0,vertices=0,maxDisplayOps=opts.maxDisplayOps or 600000,
maxVertices=opts.maxVertices or 200000,maxCommands=opts.maxCommands or 8192,
jobjs=0,dobjs=0,pobjs=0,min={1e30,1e30,1e30},max={-1e30,-1e30,-1e30},
worldByJobj=worldByJobj,parentByJobj=parentByJobj,flagsByJobj=flagsByJobj,
inverseBindByJobj=inverseBindByJobj,inverseBindResolved={},envelopeCoordCache={},
envelopeWorldCache={},retailEnvelopePalettes={},skinFix=true,
}
local maxJobjs=opts.maxJobjs or 8192
local maxDobjs=opts.maxDobjs or 24576
local maxPobjs=opts.maxPobjs or 49152
local seen={}
local function walk(j,depth)
if budget.exhausted or not j or seen[j] or depth>256 then return end
if not plausibleJobj(a,j) then budget.exhausted="retail-bound invalid traversal JObj";return end
seen[j]=true
budget.jobjs=budget.jobjs+1
if budget.jobjs>maxJobjs then budget.exhausted="retail-bound JObj traversal budget";return end
local flags=flagsByJobj[j] or (u32(a.blob,j+0x04+1) or 0)
if hasFlag(flags,0x1000) then budget.exhausted="retail-bound JObj instance transform unsupported";return end
local isHidden=hasFlag(flags,0x10)
local isParticle=hasFlag(flags,0x20)
local isSpline=hasFlag(flags,0x4000)
local hasGeometryPass=hasFlag(flags,0x00040000) or hasFlag(flags,0x00080000) or hasFlag(flags,0x00100000)
if hasGeometryPass and not isHidden and not isParticle and not isSpline then
if flags%0x1000>=0x200 then
budget.exhausted="retail-bound billboard position matrix unsupported";return
end
local dobj=a:ptr(j+0x10)
local localD=0
while dobj and localD<256 and not budget.exhausted do
localD=localD+1;budget.dobjs=budget.dobjs+1
if budget.dobjs>maxDobjs then budget.exhausted="retail-bound DObj traversal budget";break end
local mobj=a:ptr(dobj+0x08)
local pobj=a:ptr(dobj+0x0C)
local renderFlags=mobj and (u32(a.blob,mobj+0x04+1) or 0) or nil
local passFlag,passName=nil,nil
if renderFlags then passFlag,passName=retailDobjPassFlag(renderFlags) end
if renderFlags and not passFlag then budget.exhausted=passName or "retail-bound DObj pass unavailable";break end
local passOK=passFlag and retailJobjHasPass(flags,passFlag) or false
if passOK then
if passName=="opa" then budget.opaDobjs=(budget.opaDobjs or 0)+1
elseif passName=="xlu" then budget.xluDobjs=(budget.xluDobjs or 0)+1
elseif passName=="texedge" then budget.texedgeDobjs=(budget.texedgeDobjs or 0)+1 end
if renderFlags and hasFlag(renderFlags,0x04000000) then budget.shadowDobjs=(budget.shadowDobjs or 0)+1 end
local localP=0
while pobj and localP<1024 and not budget.exhausted do
localP=localP+1;budget.pobjs=budget.pobjs+1
if budget.pobjs>maxPobjs then budget.exhausted="retail-bound PObj traversal budget";break end
retailBoundDisplay(a,pobj,worldByJobj[j],budget,j)
pobj=a:ptr(pobj+0x04)
end
else
budget.nonRenderDobjs=(budget.nonRenderDobjs or 0)+1
end
dobj=a:ptr(dobj+0x04)
end
elseif isHidden then budget.hiddenJobjs=(budget.hiddenJobjs or 0)+1 end

if hasFlag(flags,0x10000000) or hasFlag(flags,0x20000000) or hasFlag(flags,0x40000000) then
local child=a:ptr(j+0x08);local guard=0
while child and guard<1024 and not budget.exhausted do
guard=guard+1;walk(child,depth+1);child=a:ptr(child+0x0C)
end
if guard>=1024 then budget.exhausted="retail-bound child traversal budget" end
end
end
walk(root,0)
if budget.exhausted then return nil,budget.exhausted,budget end
if budget.vertices<=0 then return nil,"retail-bound no submitted source positions",budget end
local mn,mx=budget.min,budget.max
local extent={mx[1]-mn[1],mx[2]-mn[2],mx[3]-mn[3]}
local center={(mn[1]+mx[1])*.5,(mn[2]+mx[2])*.5,(mn[3]+mx[3])*.5}
return {
min={mn[1],mn[2],mn[3]},max={mx[1],mx[2],mx[3]},extent=extent,center=center,
animationIndex=animationIndex,frame=0,exact=true,format="gc6e01-gsmodel-bound-v1",
stats={vertices=budget.vertices,jobjs=budget.jobjs,dobjs=budget.dobjs,pobjs=budget.pobjs,
skippedPobj800=budget.skippedPobj800 or 0,shapePobjs=budget.shapePobjs or 0,
envelopePobjs=budget.envelopePobjs or 0,shadowDobjs=budget.shadowDobjs or 0,
opaDobjs=budget.opaDobjs or 0,xluDobjs=budget.xluDobjs or 0,texedgeDobjs=budget.texedgeDobjs or 0,
nonRenderDobjs=budget.nonRenderDobjs or 0,envelopeBlends=budget.envelopeBlends or 0,
inverseBindMissing=budget.inverseBindMissing or 0,retailEnvelopePalettes=budget.retailEnvelopePaletteCount or 0,
retailEnvelopeMulti=budget.retailEnvelopeMulti or 0},
},nil,budget
end

local IDENTITY=ident()
local function restSRT(a,j)
local cache=a._restSRT;if not cache then cache={};a._restSRT=cache end
local r=cache[j]
if not r then
local b=a.blob
r={f32(b,j+0x14+1) or 0,f32(b,j+0x18+1) or 0,f32(b,j+0x1C+1) or 0,
f32(b,j+0x20+1) or 1,f32(b,j+0x24+1) or 1,f32(b,j+0x28+1) or 1,
f32(b,j+0x2C+1) or 0,f32(b,j+0x30+1) or 0,f32(b,j+0x34+1) or 0}
cache[j]=r
end
return r[1],r[2],r[3],r[4],r[5],r[6],r[7],r[8],r[9]
end
local function solveTrainerIK(a,jobjSRT,scaleCompensation,worldByJobj,scaleByJobj,parentByJobj,flagsByJobj,jointIndexByJobj,jointWorlds,ikDiagnostics)
local function sub(x,y)return {x[1]-y[1],x[2]-y[2],x[3]-y[3]} end
local function dot(x,y)return x[1]*y[1]+x[2]*y[2]+x[3]*y[3] end
local function cross(x,y)return {x[2]*y[3]-x[3]*y[2],x[3]*y[1]-x[1]*y[3],x[1]*y[2]-x[2]*y[1]} end
local function unit(x)local d=sqrt(dot(x,x));if d<1e-8 then return nil end;return {x[1]/d,x[2]/d,x[3]/d},d end
local function pos(m)return {m[4],m[8],m[12]} end
local function constraint(j,kind,subtype)
local r=a:ptr(j+0x3c);local guard=0
while r and guard<64 do
local f=u32(a.blob,r+4+1) or 0
if hasFlag(f,0x80000000) and floor(f/0x10000000)%8==kind and (not subtype or f%0x10000000==subtype) then return a:ptr(r+8),f end
r=a:ptr(r);guard=guard+1
end
end
local function basis(x,z,origin,sc)
local y=unit(cross(z,x));if not y then return nil end
z=unit(cross(x,y));sc=sc or {1,1,1}
return {x[1]*sc[1],y[1]*sc[2],z[1]*sc[3],origin[1],x[2]*sc[1],y[2]*sc[2],z[2]*sc[3],origin[2],x[3]*sc[1],y[3]*sc[2],z[3]*sc[3],origin[3],0,0,0,1}
end
local function childWorld(j,parent)
local rx,ry,rz,sx,sy,sz,tx,ty,tz=jobjSRT(j)
return mul(parent,localM(rx,ry,rz,sx,sy,sz,tx,ty,tz,scaleCompensation and scaleByJobj[parentByJobj[j]] or nil))
end
local function rebuild(j,p,skip)
local visited={}
local function descend(k,q,depth)
if not k or visited[k] or depth>256 then return end;visited[k]=true
if not (skip and skip[k]) then worldByJobj[k]=childWorld(k,q) end
descend(a:ptr(k+8),worldByJobj[k],depth+1);descend(a:ptr(k+12),q,depth+1)
end
descend(j,p,0)
end
-- Some joints ride on another one: a stick in a hand, a whole body on its mover. Bare markers stay where the clip puts them.
local riders={}
for j,flags in pairs(flagsByJobj) do
if floor(flags/0x200000)%4==0 and (a:ptr(j+8) or a:ptr(j+0x10)) then
local host=constraint(j,1,1)
if host and worldByJobj[host] then riders[#riders+1]={j=j,host=host} end
end
end
table.sort(riders,function(x,y) return jointIndexByJobj[x.j]<jointIndexByJobj[y.j] end)
local function ride()
for _,r in ipairs(riders) do
local w,h=worldByJobj[r.j],worldByJobj[r.host]
if abs(w[4]-h[4])+abs(w[8]-h[8])+abs(w[12]-h[12])>1e-6 then
w[4],w[8],w[12]=h[4],h[8],h[12]
rebuild(a:ptr(r.j+8),w)
end
end
end
ride()
for upper,flags in pairs(flagsByJobj) do
if floor(flags/0x200000)%4==1 then
local lower=a:ptr(upper+8);local eff=lower and a:ptr(lower+8)
local h1=constraint(upper,4);local h2,flip=lower and constraint(lower,4)

if lower then h2,flip=constraint(lower,4) end
local target=eff and constraint(eff,1,1)
local parent=parentByJobj[upper]
if h1 and h2 and target and worldByJobj[target] and parent and worldByJobj[parent]
and floor((flagsByJobj[lower] or 0)/0x200000)%4==2 and floor((flagsByJobj[eff] or 0)/0x200000)%4==3 then
local hip=pos(worldByJobj[parent]);local goal=pos(worldByJobj[target]);local delta=sub(goal,hip)
local dir,d=unit(delta);local sc1=scaleByJobj[upper] or {1,1,1};local sc2=scaleByJobj[lower] or sc1
local l1=(f32(a.blob,h1+1) or 0)*sc1[1];local l2=(f32(a.blob,h2+1) or 0)*sc2[1]
local old=worldByJobj[upper];local z={old[3],old[7],old[11]}
local bend=dir and unit(cross(z,dir))
if dir and bend and l1>1e-6 and l2>1e-6 then
z=unit(cross(dir,bend))
local along=(d*d+l1*l1-l2*l2)/(2*d)
along=math.max(-l1,math.min(l1,along))
local height=sqrt(math.max(0,l1*l1-along*along))*(hasFlag(flip or 0,4) and -1 or 1)
local knee={hip[1]+dir[1]*along+bend[1]*height,hip[2]+dir[2]*along+bend[2]*height,hip[3]+dir[3]*along+bend[3]*height}
local x1=unit(sub(knee,hip));local x2=unit(sub(goal,knee))
if x1 and x2 then
worldByJobj[upper]=basis(x1,z,hip,sc1);worldByJobj[lower]=basis(x2,z,knee,sc2)
local ew=childWorld(eff,worldByJobj[lower])
ew[4]=knee[1]+x2[1]*l2;ew[8]=knee[2]+x2[2]*l2;ew[12]=knee[3]+x2[3]*l2;worldByJobj[eff]=ew
rebuild(a:ptr(upper+8),worldByJobj[upper],{[lower]=true,[eff]=true})
if ikDiagnostics then
ikDiagnostics[#ikDiagnostics+1]={upper=jointIndexByJobj[upper]+1,
lower=jointIndexByJobj[lower]+1,effector=jointIndexByJobj[eff]+1,
target=jointIndexByJobj[target]+1,length1=l1,length2=l2}
end
end
end
end
end
end
ride()
for j,index in pairs(jointIndexByJobj) do jointWorlds[index+1]=pos(worldByJobj[j]) end
end
local function extractRoot(a,root,opts)
opts=opts or {}
if opts.checkpoint then opts.checkpoint("Decoding source geometry") end
local groups={};local seen={};local min={1e30,1e30,1e30};local max={-1e30,-1e30,-1e30};local vertices=0
local pose,clipCount=nil,0
if opts.nativePose then pose,clipCount=nativePose(a,root,tonumber(opts.nativePose.clip) or 0,tonumber(opts.nativePose.frame) or 0) end
local worldByJobj={};local mapSeen={};local jointWorlds={};local jointIndexByJobj={};local jointParents={}
local parentByJobj={};local flagsByJobj={};local inverseBindByJobj={};local scaleByJobj={}
local jointOrder={};local planGroups=opts.decodeSession~=nil and {} or nil
local function jobjSRT(j)
local v=pose and pose[j]
if v then return v[1],v[2],v[3],v[4],v[5],v[6],v[7],v[8],v[9] end
return restSRT(a,j)
end
local function mapWorld(j,parent,parentJobj,depth)
if not j or mapSeen[j] or depth>256 or not plausibleJobj(a,j) then return end
if opts.checkpoint then opts.checkpoint() end
mapSeen[j]=true;jointOrder[#jointOrder+1]=j
parentByJobj[j]=parentJobj
flagsByJobj[j]=u32(a.blob,j+0x04+1) or 0
local ibp=a:ptr(j+0x38);if ibp then inverseBindByJobj[j]=hsdMatrix4x3(a,ibp) end

local rx,ry,rz,sx,sy,sz,tx,ty,tz=jobjSRT(j)
local parentScale=opts.nativeScaleCompensation and parentJobj and scaleByJobj[parentJobj] or nil
local classical=hasFlag(flagsByJobj[j],0x8)
if pose and pose[j] then classical=pose[j].classicalScale end
if opts.nativeScaleCompensation then scaleByJobj[j]=inheritedScale(parentScale,sx,sy,sz,classical) end
local world=mul(parent,localM(rx,ry,rz,sx,sy,sz,tx,ty,tz,parentScale));worldByJobj[j]=world

local ji=#jointWorlds
jointIndexByJobj[j]=ji
jointWorlds[ji+1]={world[4] or 0,world[8] or 0,world[12] or 0}

local parentIndex=parentJobj and jointIndexByJobj[parentJobj] or nil
jointParents[ji+1]=parentIndex and (parentIndex+1) or 0

if not (opts.nativeSceneInstances and hasFlag(flagsByJobj[j],0x1000)) then mapWorld(a:ptr(j+0x08),world,j,depth+1) end
mapWorld(a:ptr(j+0x0C),parent,parentJobj,depth+1)
end
mapWorld(root,ident(),nil,0)

local ikDiagnostics=opts.nativeIKDiagnostics and {} or nil
if opts.nativeTrainerIK then
solveTrainerIK(a,jobjSRT,opts.nativeScaleCompensation,worldByJobj,scaleByJobj,parentByJobj,flagsByJobj,jointIndexByJobj,jointWorlds,ikDiagnostics)
end

local budget={cacheDisplayLists=opts.decodeSession~=nil,checkpoint=opts.checkpoint,preserveVertexColors=opts.preserveVertexColors==true,displayOps=0,vertices=0,maxDisplayOps=opts.maxDisplayOps or 80000,maxVertices=opts.maxVertices or 30000,jobjs=0,dobjs=0,pobjs=0,shapeIndexMap=opts.shapeIndexMap~=false,worldByJobj=worldByJobj,parentByJobj=parentByJobj,flagsByJobj=flagsByJobj,inverseBindByJobj=inverseBindByJobj,inverseBindResolved={},envelopeCoordCache={},envelopeWorldCache={},skinFix=opts.skinFix~=false,honorRenderPass=opts.honorRenderPass==true,skipShadowMaterials=opts.skipShadowMaterials==true,filterPlaceholders=opts.filterPlaceholders==true}
local maxJobjs=opts.maxJobjs or 1024;local maxDobjs=opts.maxDobjs or 4096;local maxPobjs=opts.maxPobjs or 8192

local jointSeen={};local jointStats={}
local function noteJointWorld(j,world)
if jointSeen[j] then return end
jointSeen[j]=true
local scale,trans=worldScaleTrans(world)
jointStats[#jointStats+1]={jobj=j,scale=scale,trans=trans}
end
local activeInstances={}
local function walk(j,parent,depth,instanceMatrix,singleRoot)
if budget.exhausted or not j or (not instanceMatrix and seen[j]) or activeInstances[j] or depth>256 or not plausibleJobj(a,j) then return end
budget.jobjs=budget.jobjs+1;if budget.jobjs>maxJobjs then budget.exhausted="JOBJ traversal budget";return end
if not instanceMatrix then seen[j]=true end
activeInstances[j]=true
local b=a.blob;local rx,ry,rz,sx,sy,sz,tx,ty,tz=jobjSRT(j)
local world=worldByJobj[j]
local flags=u32(b,j+0x04+1) or 0
if opts.nativeSceneInstances and hasFlag(flags,0x1000) then

local target=a:ptr(j+8)
if not hasFlag(flags,0x10) and target then
local targetWorld=worldByJobj[target]
if not targetWorld then budget.exhausted="unresolved scene instance target" else
local delta=mul(world,invertAffine(targetWorld))
budget.sceneInstances=(budget.sceneInstances or 0)+1
walk(target,world,depth+1,delta,true)
end
end
if not singleRoot then walk(a:ptr(j+12),parent,depth+1,instanceMatrix) end
activeInstances[j]=nil
return
end

local isSpline=hasFlag(flags,0x00004000)
local isParticle=hasFlag(flags,0x00000020)
local isHidden=hasFlag(flags,0x00000010)

local noRenderPass=not (hasFlag(flags,0x00040000) or hasFlag(flags,0x00080000) or hasFlag(flags,0x00100000))
if isHidden then budget.hiddenJobjs=(budget.hiddenJobjs or 0)+1 end
if budget.honorRenderPass and noRenderPass then budget.nonRenderJobjs=(budget.nonRenderJobjs or 0)+1 end

if flags%0x40000>=0x20000 then budget.quatJobjs=(budget.quatJobjs or 0)+1 end
local skipJobjGeometry=isSpline or isParticle or isHidden or (budget.honorRenderPass and noRenderPass)
local dobj=nil
if not skipJobjGeometry then dobj=a:ptr(j+0x10) end
local localD=0
while dobj and localD<256 and not budget.exhausted do
localD=localD+1;budget.dobjs=budget.dobjs+1;if budget.dobjs>maxDobjs then budget.exhausted="DOBJ traversal budget";break end
local mobj=a:ptr(dobj+0x08);local pobj=a:ptr(dobj+0x0C)
local tex,sourceTobj,texLoaded,layers,ramp=nil,nil,false,nil,nil
local mat=materialInfo(a,mobj);local localP=0

local dobjPassOK=true
if budget.honorRenderPass and mat then
if mat.xlu then
dobjPassOK=hasFlag(flags,0x00080000) or hasFlag(flags,0x00100000)
else
dobjPassOK=hasFlag(flags,0x00040000)
end
if not dobjPassOK then budget.nonRenderDobjs=(budget.nonRenderDobjs or 0)+1 end
end

local shadowPass=mat and mat.shadow and budget.skipShadowMaterials
if shadowPass then budget.shadowDobjs=(budget.shadowDobjs or 0)+1 end
if not dobjPassOK or shadowPass then pobj=nil end

while pobj and localP<1024 and not budget.exhausted do
localP=localP+1;budget.pobjs=budget.pobjs+1;if budget.pobjs>maxPobjs then budget.exhausted="POBJ traversal budget";break end
local rows,compiled=parseDisplay(a,pobj,world,budget,j)
if #rows>0 then
if instanceMatrix then
for _,v in ipairs(rows) do
v[1],v[2],v[3]=point(instanceMatrix,v[1],v[2],v[3])
local k=#v>=12 and 10 or 6
v[k],v[k+1],v[k+2]=normal(instanceMatrix,v[k],v[k+1],v[k+2])
end
end
local accept=true
if type(opts.groupFilter)=="function" then
local okFilter,result=pcall(opts.groupFilter,rows,mat)
accept=okFilter and result~=false
end
if accept then

if not texLoaded then
tex=nil
if opts.textures~=false then tex,sourceTobj=firstEnabledTexture(a,mobj,opts.sourceTextureState==true or opts.sourceTextureAnimation==true,opts.sourceTextureMetadataOnly==true) end
if opts.sourceTextureLayers==true then layers,ramp=furtherTextures(a,mobj,tex) end
texLoaded=true
end
applySourceTextureState(rows,tex,opts.sourceTextureState==true)
for _,v in ipairs(rows) do for k=1,3 do if v[k]<min[k] then min[k]=v[k] end;if v[k]>max[k] then max[k]=v[k] end end end
vertices=vertices+#rows;budget.vertices=vertices
noteJointWorld(j,world)
if instanceMatrix or opts.groupFilter then planGroups=nil end
if planGroups then planGroups[#planGroups+1]={c=compiled,pobj=pobj,owner=j} end
groups[#groups+1]={vertices=rows,texture=tex,sourceDobj=(opts.sourceMaterialAnimation==true or opts.sourceTextureAnimation==true) and dobj or nil,
sourceTobj=opts.sourceTextureAnimation==true and sourceTobj or nil,
sourceLayers=not compiled.split and layers or nil,sourceRamp=ramp,
alpha=mat and mat.alpha or 1,xlu=mat and mat.xlu or false,noz=mat and mat.noz or false,
diffuse=mat and mat.diffuse or nil,ambient=mat and mat.ambient or nil,
specular=mat and mat.specular or nil,shininess=mat and mat.shininess or nil,
pe=mat and mat.pe or nil,
renderFlags=mat and mat.renderFlags or 0,shadow=mat and mat.shadow or false,
effect=mat and mat.effect or false,useConstant=mat and mat.useConstant or false,
useVertexColor=mat and mat.useVertexColor or false,
useDiffuseLighting=mat and mat.useDiffuseLighting or false,
textureSlot=tex and tex.slot or -1}
end
end
pobj=a:ptr(pobj+0x04)
end
dobj=a:ptr(dobj+0x04)
end
walk(a:ptr(j+0x08),world,depth+1,instanceMatrix)
if not singleRoot then walk(a:ptr(j+0x0C),parent,depth+1,instanceMatrix) end
activeInstances[j]=nil
end
walk(root,ident(),0)
local jointScaleMin,jointScaleMax,jointScaleMedian,jointOutliers=nil,nil,nil,0
if #jointStats>0 then
local sorted={}
for i,js in ipairs(jointStats) do sorted[i]=js.scale end
table.sort(sorted)
jointScaleMin,jointScaleMax=sorted[1],sorted[#sorted]
jointScaleMedian=sorted[math.ceil(#sorted/2)]
for _,s in ipairs(sorted) do
if jointScaleMedian>1e-6 and (s<jointScaleMedian*0.1 or s>jointScaleMedian*10) then jointOutliers=jointOutliers+1 end
end
end
local filteredGroups,removedGroups=groups,{}
if budget.filterPlaceholders then filteredGroups,removedGroups=filterPlaceholderGroups(groups) end
local placeholderVerts=0
for _,r in ipairs(removedGroups) do placeholderVerts=placeholderVerts+r.vertices end
local stats={vertices=vertices,shapePobjs=budget.shapePobjs or 0,envelopePobjs=budget.envelopePobjs or 0,displayOps=budget.displayOps or 0,jobjs=budget.jobjs or 0,pobjs=budget.pobjs or 0,nativeClipCount=clipCount,nativePoseApplied=pose~=nil,envelopeBlends=budget.envelopeBlends or 0,
displayMemoHits=budget.displayMemoHits or 0,envelopeBlendsMulti=budget.envelopeBlendsMulti or 0,skinFix=budget.skinFix,
hiddenJobjs=budget.hiddenJobjs or 0,quatJobjs=budget.quatJobjs or 0,
jointCount=#jointStats,jointScaleMin=jointScaleMin,jointScaleMedian=jointScaleMedian,jointScaleMax=jointScaleMax,jointScaleOutliers=jointOutliers,
envelopeCoordEntries=budget.envelopeCoordEntries or 0,singleEnvelopeCoord=budget.singleEnvelopeCoord or 0,singleEnvelopeNoCoord=budget.singleEnvelopeNoCoord or 0,inverseBindMissing=budget.inverseBindMissing or 0,
honorRenderPass=budget.honorRenderPass,nonRenderJobjs=budget.nonRenderJobjs or 0,
nonRenderDobjs=budget.nonRenderDobjs or 0,shadowDobjs=budget.shadowDobjs or 0,
placeholderGroupsRemoved=#removedGroups,placeholderVertsRemoved=placeholderVerts,sceneInstances=budget.sceneInstances or 0}
if budget.exhausted then return nil,budget.exhausted,stats end

local transformOnly=opts.semanticRootsOnly==true and opts.allowTransformOnly==true
and vertices==0 and #filteredGroups==0 and #jointWorlds>0 and (budget.jobjs or 0)>0 and (budget.pobjs or 0)==0
if vertices<math.max(3,tonumber(opts.minVertices) or 60) and not transformOnly then return nil,"too few renderable vertices",stats end
if transformOnly then min={0,0,0};max={0,0,0} end

local jointMatrices
if opts.preserveJointMatrices then
jointMatrices={}
for j,index in pairs(jointIndexByJobj) do
local m=worldByJobj[j];local copy={}
for k=1,12 do copy[k]=m[k] end
jointMatrices[index+1]=copy
end
end
local posePlan=planGroups and #removedGroups==0 and #planGroups==#filteredGroups and {groups=planGroups,order=jointOrder,
parentByJobj=parentByJobj,flagsByJobj=flagsByJobj,inverseBindByJobj=inverseBindByJobj,inverseBindResolved=budget.inverseBindResolved,
jointIndexByJobj=jointIndexByJobj,skinFix=budget.skinFix,scaleCompensation=opts.nativeScaleCompensation==true,trainerIK=opts.nativeTrainerIK==true} or nil
return {posePlan=posePlan,transformOnly=transformOnly,nativeIK=ikDiagnostics,groups=filteredGroups,vertexCount=vertices,jointPositions=jointWorlds,jointParents=jointParents,jointMatrices=jointMatrices,
bounds={min=min,max=max,center={(min[1]+max[1])/2,(min[2]+max[2])/2,(min[3]+max[3])/2}}},nil,stats
end

local function archiveDiag(a)
local names={};for _,s in ipairs(a:publicSymbols()) do if s.name and s.name~="" then names[#names+1]=s.name end end
local roots=candidateRoots(a,128)
return {base=a.base,fileSize=a.fileSize,dataSize=a.dataSize,relocations=a.relocCount,publicCount=a.publicCount,symbols=names,candidateRoots=#roots}
end

local function cameraVecDesc(a,p)
if not p then return nil end
local b=a.blob
local x,y,z=f32(b,p+0x04+1),f32(b,p+0x08+1),f32(b,p+0x0C+1)
if not (finite(x) and finite(y) and finite(z)) then return nil end
return {x,y,z}
end
local function cameraAObjEnd(a,aobj)
if not aobj then return 0 end
local v=f32(a.blob,aobj+0x04+1)
return finite(v) and math.max(0,v) or 0
end
local function cameraAObjValues(a,aobj,frame,out,unsupported,ignored,ignoreRoll)
if not aobj then return end
local fd=a:ptr(aobj+0x08);local seen=0
while fd and seen<128 do
local track,keys=decodeFobj(a,fd)
local value=fobjValue(keys,frame)
if track==9 and ignoreRoll then

if ignored then ignored[9]=true end
elseif value~=nil and finite(value) then out[track]=value end
if track~=1 and track~=2 and track~=3 and track~=5 and track~=6 and track~=7
and track~=10 and track~=11 and track~=12 and not (track==9 and ignoreRoll) then
unsupported[track]=true
end
fd=a:ptr(fd);seen=seen+1
end
end
local function cameraWObjAObj(a,anim)
return anim and a:ptr(anim) or nil
end

local function cameraSpline(a,aobj)
if not aobj then return nil,"WObj path AObj missing" end
local joint=a:ptr(aobj+0x0C)
if not joint then return nil,"WObj path AObj obj_id is not a relocated HSD_Joint" end
local flags=u32(a.blob,joint+0x04+1) or 0
if not hasFlag(flags,0x4000) then return nil,"WObj path obj_id is not JOBJ_SPLINE" end

if hasFlag(flags,0x20000) then return nil,"WObj path JObj quaternion transform unsupported" end
if hasFlag(flags,0x800000) then return nil,"WObj path JObj user matrix unsupported" end
local sp=a:ptr(joint+0x10)
if not sp then return nil,"WObj path HSD_Spline missing" end
local typ=a.blob:byte(sp+1);local num=s16(a.blob,sp+0x02+1)
local tension=f32(a.blob,sp+0x04+1);local cvp=a:ptr(sp+0x08)
local total=f32(a.blob,sp+0x0C+1);local lenp=a:ptr(sp+0x10);local polyp=a:ptr(sp+0x14)
if typ==nil or typ<0 or typ>3 or not num or num<2 or num>2048
or not finite(tension) or not cvp or not finite(total) or total<0 or not lenp then
return nil,"WObj HSD_Spline descriptor invalid"
end
local cvCount=typ==0 and num or (typ==1 and ((num-1)*3+1) or (num+2))
local cv={}
for i=0,cvCount-1 do
local p=cvp+i*12;local x,y,z=f32(a.blob,p+1),f32(a.blob,p+5),f32(a.blob,p+9)
if not (finite(x) and finite(y) and finite(z)) then return nil,"WObj HSD_Spline control vector invalid" end
cv[i+1]={x,y,z}
end
local seg={}
for i=0,num-1 do local v=f32(a.blob,lenp+i*4+1);if not finite(v) then return nil,"WObj HSD_Spline segment length invalid" end;seg[i+1]=v end
if abs(seg[1] or 0)>1e-4 or abs((seg[#seg] or 0)-1)>1e-3 then return nil,"WObj HSD_Spline segment lengths are not normalised" end
local poly={}
if typ~=0 then
if not polyp then return nil,"WObj curved HSD_Spline arc polynomial missing" end
for i=0,num-2 do
local c={};for j=0,4 do local v=f32(a.blob,polyp+(i*5+j)*4+1);if not finite(v) then return nil,"WObj HSD_Spline arc polynomial invalid" end;c[j+1]=v end
poly[i+1]=c
end
end
local rx,ry,rz=f32(a.blob,joint+0x14+1),f32(a.blob,joint+0x18+1),f32(a.blob,joint+0x1C+1)
local sx,sy,sz=f32(a.blob,joint+0x20+1),f32(a.blob,joint+0x24+1),f32(a.blob,joint+0x28+1)
local tx,ty,tz=f32(a.blob,joint+0x2C+1),f32(a.blob,joint+0x30+1),f32(a.blob,joint+0x34+1)
if not (finite(rx) and finite(ry) and finite(rz) and finite(sx) and finite(sy) and finite(sz)
and finite(tx) and finite(ty) and finite(tz)) then return nil,"WObj path JObj transform invalid" end
return {type=typ,numcv=num,tension=tension,cv=cv,totalLength=total,segLength=seg,segPoly=poly,
matrix=localM(rx,ry,rz,sx,sy,sz,tx,ty,tz)}
end
local function splinePolynomial(c,t)
local t2=t*t;local t3=t2*t;local t4=t3*t
local q=c[1]*t4+c[2]*t3+c[3]*t2+c[4]*t+c[5]

if q<0 and q>-0.0010000000474974513 then q=0 end
if q<0 then return nil end
return sqrt(q)
end
local function splineArcLength(c,start,finish)
local dx=(finish-start)*0.125
local t=start+dx;local middle=0
for i=2,8 do
local q=splinePolynomial(c,t);if q==nil then return nil end
middle=middle+(i%2==0 and 4 or 2)*q;t=t+dx
end
local a=splinePolynomial(c,start);local b=splinePolynomial(c,finish)
if a==nil or b==nil then return nil end
return dx*(middle+a+b)/3
end
local function splineParameter(s,distance)
if distance<=0 then return 0 end;if distance>=1 then return 1 end
local idx=1
while idx<s.numcv-1 and s.segLength[idx+1]<distance do idx=idx+1 end
local localT
if s.type==0 then
local span=s.segLength[idx+1]-s.segLength[idx]
if abs(span)<1e-12 then return nil end
localT=(distance-s.segLength[idx])/span
else
local remaining=s.totalLength*(distance-s.segLength[idx]);local lo,hi=0,1;local result=.5
while abs(hi-lo)>=0.00001 do
result=(lo+hi)/2
local length=splineArcLength(s.segPoly[idx],lo,result);if length==nil then return nil end
if remaining<0.00001+length then hi=result else lo=result;remaining=remaining-length end
end
localT=result
end
return ((idx-1)+localT)/(s.numcv-1)
end
local function splinePointAtParameter(s,u)
if u<0 or u>1 then return nil end
local function mix4(cp,b0,b1,b2,b3)
return {cp[1][1]*b0+cp[2][1]*b1+cp[3][1]*b2+cp[4][1]*b3,
cp[1][2]*b0+cp[2][2]*b1+cp[3][2]*b2+cp[4][2]*b3,
cp[1][3]*b0+cp[2][3]*b1+cp[3][3]*b2+cp[4][3]*b3}
end
if u>=1 then
if s.type==0 then local p=s.cv[s.numcv];return {p[1],p[2],p[3]} end
if s.type==1 then local p=s.cv[(s.numcv-1)*3+1];return {p[1],p[2],p[3]} end
if s.type==2 then
local base=s.numcv-1;local cp={s.cv[base],s.cv[base+1],s.cv[base+2],s.cv[base+3]}
return mix4(cp,0,1/6,4/6,1/6)
end
local p=s.cv[s.numcv+1];return {p[1],p[2],p[3]}
end
local q=u*(s.numcv-1);local idx=floor(q);local t=q-idx
if s.type==0 then
local a,b=s.cv[idx+1],s.cv[idx+2]
return {a[1]+t*(b[1]-a[1]),a[2]+t*(b[2]-a[2]),a[3]+t*(b[3]-a[3])}
elseif s.type==1 then
local base=idx*3+1;local cp={s.cv[base],s.cv[base+1],s.cv[base+2],s.cv[base+3]};local v=1-t
return mix4(cp,v*v*v,3*t*v*v,3*t*t*v,t*t*t)
elseif s.type==2 then
local base=idx+1;local cp={s.cv[base],s.cv[base+1],s.cv[base+2],s.cv[base+3]}
local t2=t*t;local t3=t2*t;local v=1-t
return mix4(cp,v*v*v/6,(4+3*t3-6*t2)/6,(3*(-t3+t2+t)+1)/6,t3/6)
end
local base=idx+1;local cp={s.cv[base],s.cv[base+1],s.cv[base+2],s.cv[base+3]};local t2=t*t;local t3=t2*t;local k=s.tension
return mix4(cp,k*(-t3+2*t2-t),(2-k)*t3+(k-3)*t2+1,(k-2)*t3+(3-2*k)*t2+k*t,k*(t3-t2))
end
local function splineArcPoint(s,distance)
local u=splineParameter(s,math.max(0,math.min(1,distance)))
return u and splinePointAtParameter(s,u) or nil
end
local function cameraWObjSample(a,base,aobj,frame,unsupported)
local pos={base[1],base[2],base[3]};if not aobj then return pos end
local fd=a:ptr(aobj+0x08);local seen=0;local path,pathWhy;local usePath=false
local function resolvePath()
if not usePath then return true end
if not path then path,pathWhy=cameraSpline(a,aobj) end
if not path then unsupported[4]=true;return false end
local x,y,z=point(path.matrix,pos[1],pos[2],pos[3]);pos={x,y,z};usePath=false;return true
end
while fd and seen<128 do
local track,keys=decodeFobj(a,fd);local value=fobjValue(keys,frame)
if value~=nil and finite(value) then
if track==4 then
if not path then path,pathWhy=cameraSpline(a,aobj) end
local p=path and splineArcPoint(path,math.max(0,math.min(1,value))) or nil
if not p then unsupported[4]=true else pos=p;usePath=true end
elseif track>=5 and track<=7 then
if resolvePath() then pos[track-4]=value end
end
end
fd=a:ptr(fd);seen=seen+1
end
resolvePath()
return pos,pathWhy
end
local function cameraSample(a,static,mainAObj,eyeAObj,interestAObj,frame,unsupported,ignored,ignoreRoll)
local values={};cameraAObjValues(a,mainAObj,frame,values,unsupported,ignored,ignoreRoll)
local eye={static.eye[1],static.eye[2],static.eye[3]}
local focus={static.focus[1],static.focus[2],static.focus[3]}

if values[1]~=nil then eye[1]=values[1] end;if values[2]~=nil then eye[2]=values[2] end;if values[3]~=nil then eye[3]=values[3] end
if values[5]~=nil then focus[1]=values[5] end;if values[6]~=nil then focus[2]=values[6] end;if values[7]~=nil then focus[3]=values[7] end
local fov=values[10] or static.fov
local near=values[11] or static.near
local far=values[12] or static.far

eye=cameraWObjSample(a,eye,eyeAObj,frame,unsupported)
focus=cameraWObjSample(a,focus,interestAObj,frame,unsupported)
return {eye=eye,focus=focus,fov=fov,near=near,far=far}
end

function H.extractCameraAnimation(blob,opts)
opts=opts or {}
if type(blob)~="string" then return nil,"HSD camera source is not bytes" end
local a=H.findArchive(blob)
if not a then return nil,"HSD camera archive not found" end
local scene=a:publicSymbol("scene_data")
if not scene then return nil,"HSD camera scene_data missing" end

local renderDesc=a:ptr(scene+0x04)
if not renderDesc then return nil,"HSD camera render descriptor missing" end
local cobj=a:ptr(renderDesc+0x00)
if not cobj then return nil,"HSD CObj descriptor missing" end
local projection=u16(a.blob,cobj+0x06+1)
if projection~=1 then return nil,"unsupported embedded HSD camera projection "..tostring(projection) end
local eyeDesc=a:ptr(cobj+0x18);local interestDesc=a:ptr(cobj+0x1C)
local eye=cameraVecDesc(a,eyeDesc);local focus=cameraVecDesc(a,interestDesc)
if not eye or not focus then return nil,"HSD camera eye/interest descriptors invalid" end
local fov=f32(a.blob,cobj+0x30+1);local aspect=f32(a.blob,cobj+0x34+1)
local near=f32(a.blob,cobj+0x28+1);local far=f32(a.blob,cobj+0x2C+1)
if not (finite(fov) and fov>0 and fov<180 and finite(aspect) and aspect>0
and finite(near) and near>0 and finite(far) and far>near) then
return nil,"HSD camera perspective descriptor invalid"
end
local mainAObj,eyeAObj,interestAObj
local animations=a:ptr(renderDesc+0x04)
local cameraAnim=animations and a:ptr(animations) or nil
if cameraAnim then
mainAObj=a:ptr(cameraAnim+0x00)
local eyeAnim=a:ptr(cameraAnim+0x04);local interestAnim=a:ptr(cameraAnim+0x08)
eyeAObj=cameraWObjAObj(a,eyeAnim);interestAObj=cameraWObjAObj(a,interestAnim)
end
local endFrame=math.max(cameraAObjEnd(a,mainAObj),cameraAObjEnd(a,eyeAObj),cameraAObjEnd(a,interestAObj))
if endFrame>3600 then return nil,"HSD camera animation exceeds safety frame limit" end

local cflags=u16(a.blob,cobj+0x04+1) or 0
local staticRoll=f32(a.blob,cobj+0x20+1) or 0
local explicitUp=hasFlag(cflags,1)
local up=nil
if explicitUp then
local upPtr=a:ptr(cobj+0x24)
if upPtr then
local ux,uy,uz=f32(a.blob,upPtr+1),f32(a.blob,upPtr+5),f32(a.blob,upPtr+9)
if not (finite(ux) and finite(uy) and finite(uz)) then return nil,"HSD camera explicit up vector invalid" end
up={ux,uy,uz}
else up={0,1,0} end
end

local offsetCameraWorldUp=opts.offsetCameraWorldUp==true or opts.wazaOffsetWorldUp==true
local orientationUnsupported=nil
if offsetCameraWorldUp then

elseif explicitUp then
if math.abs(up[1])>1e-6 or math.abs(up[2]-1)>1e-6 or math.abs(up[3])>1e-6 then
orientationUnsupported="explicit-up-vector"
end
elseif not finite(staticRoll) then
return nil,"HSD camera roll invalid"
elseif math.abs(staticRoll)>1e-6 then
orientationUnsupported="roll"
end
local static={eye=eye,focus=focus,fov=fov,near=near,far=far}
local unsupported={};local ignored={};local samples={};local last=math.max(0,math.ceil(endFrame))
for frame=0,last do
local s=cameraSample(a,static,mainAObj,eyeAObj,interestAObj,frame,unsupported,ignored,offsetCameraWorldUp)
samples[#samples+1]={eye=s.eye,focus=s.focus,fov=s.fov,near=s.near,far=s.far}
end
local unknown={};for track in pairs(unsupported) do unknown[#unknown+1]=track end;table.sort(unknown)
local ignoredTracks={};for track in pairs(ignored) do ignoredTracks[#ignoredTracks+1]=track end;table.sort(ignoredTracks)

local complete=#unknown==0 and orientationUnsupported==nil
return {revision=H.cameraRevision,source="GC6E01 HSD_CObj frame samples",projection="perspective",aspect=aspect,
sourceEndFrame=endFrame,frameCount=#samples,sampleStep=1,retailFrameExact=true,
static={eye=eye,focus=focus,fov=fov,near=near,far=far},samples=samples,
orientation={flags=cflags,mode=explicitUp and "up" or "roll",roll=staticRoll,up=up},
orientationPolicy=offsetCameraWorldUp
and (opts.wazaOffsetWorldUp==true and "retail-waza-world-up-overwrite" or "retail-offset-camera-world-up-overwrite")
or "hsd-cobj",
complete=complete,unsupportedTracks=unknown,ignoredTracks=ignoredTracks,unsupportedOrientation=orientationUnsupported}
end

H._internal={envelopeWorld=envelopeWorld,mul=mul,ident=ident,localM=localM,point=point,invertAffine=invertAffine,worldScaleTrans=worldScaleTrans,hsdMatrix4x3=hsdMatrix4x3,filterPlaceholderGroups=filterPlaceholderGroups,groupBounds=groupBounds}

function H.describe(blob)
local d={bytes=type(blob)=="string" and #blob or 0,archives={}}
if type(blob)~="string" then d.error="not a string";return d end
local archives=H.findArchives(blob)
for _,a in ipairs(archives) do d.archives[#d.archives+1]=archiveDiag(a) end
if #archives==0 then d.error="HSD archive not found" end
return d
end

local function decodeArchives(blob,opts)
local session=opts and opts.decodeSession
if session and session.blob==blob and session.archives then return session.archives end
local archives=H.findArchives(blob)
if session then session.blob=blob;session.archives=archives end
return archives
end

function H.extractSceneModel(blob,opts)
opts=opts or {}
if type(blob)~="string" then return nil,"HSD source is not bytes" end
local archives=decodeArchives(blob,opts);if #archives==0 then return nil,"HSD archive not found" end
local groups,total={},0
local min,max={1e30,1e30,1e30},{-1e30,-1e30,-1e30}
local rootCount,seenRoot=0,{}
for _,a in ipairs(archives) do
local roots=semanticModelRoots(a,(tonumber(opts.maxSceneRoots) or 31)+1)
for _,root in ipairs(roots) do
if root and not seenRoot[root] then
seenRoot[root]=true;rootCount=rootCount+1
if type(opts.progress)=="function" then pcall(opts.progress,rootCount,0) end
local model,why=extractRoot(a,root,opts)

if not model and opts.nativeSceneInstances and why~="too few renderable vertices" then
return nil,("scene modelset %d failed: %s"):format(rootCount,tostring(why))
end
if model then
if opts.sourceTextureAnimation==true then

local sourceStates={}
for _,g in ipairs(model.groups or {}) do
if g.sourceDobj and g.texture and g.sourceTobj then
sourceStates[g.sourceDobj]={state=g.texture,tobj=g.sourceTobj}
end
end
local texPose,texCount=nativeTexturePoseRoot(a,root,0,0,sourceStates)
for _,g in ipairs(model.groups or {}) do
if g.texture then
local state=texPose and texPose.byDobj[g.sourceDobj] or nil
local tracks=state and state.animation and state.animation.tracks
if state and type(tracks)=="table" and next(tracks)~=nil and (tonumber(texPose.endFrame) or 0)>0 then
local anim=state.animation
anim.state="animated";anim.clip=0;anim.endFrame=texPose.endFrame
g.sourceTextureAnimation=anim
elseif texPose or texCount==0 then
g.sourceTextureAnimation={revision=1,state="static"}
else

g.sourceTextureAnimation={revision=1,state="blocked"}
end
end
g.sourceTobj=nil
end
if opts.sourceTextureLayers==true then
local states={}
for _,g in ipairs(model.groups or {}) do
local l=g.sourceLayers and g.sourceLayers[1]
if l then states[g.sourceDobj]={state=l.texture,tobj=l.tobj} end
end
local pose=next(states) and nativeTexturePoseRoot(a,root,0,0,states)
for _,g in ipairs(model.groups or {}) do
local l=g.sourceLayers and g.sourceLayers[1]
if l then
-- The mesh keeps the first picture's coordinates, so its own placing is undone before the second one's.
local own=textureAffine(g.texture);local back=own and textureAffineInverse(own)
local moved=pose and pose.byDobj[g.sourceDobj]
local moving=moved and moved.animation
l.animation={revision=1,state="animated",clip=0,endFrame=moving and pose.endFrame or 0,tracks=moving and moving.tracks or {},
base=moving and moving.base or textureAnimBase(l.texture,back)}
l.animation.base.baseInverse=back
l.tobj=nil
end
end
end
end
if opts.sourceMaterialAnimation==true then
local matPose,matCount=nativeArenaMaterialAnimationRoot(a,root,0)
for _,g in ipairs(model.groups or {}) do
local state=matPose and matPose.byDobj[g.sourceDobj] or nil
if state and state.state=="animated" and (tonumber(matPose.endFrame) or 0)>0 then
state.clip=0;state.endFrame=matPose.endFrame;g.sourceMaterialAnimation=state
elseif state then

if state.state=="animated" then state={revision=1,state="blocked"} end
g.sourceMaterialAnimation=state
elseif matPose or matCount==0 then
g.sourceMaterialAnimation={revision=1,state="static"}
else
g.sourceMaterialAnimation={revision=1,state="blocked"}
end
end
end
for _,g in ipairs(model.groups or {}) do groups[#groups+1]=g end
total=total+(tonumber(model.vertexCount) or 0)
for k=1,3 do min[k]=math.min(min[k],model.bounds.min[k]);max[k]=math.max(max[k],model.bounds.max[k]) end
end
end
end
end
if total<60 then return nil,("no renderable HSD scene modelsets (%d roots)"):format(rootCount) end
return {groups=groups,vertexCount=total,sceneRoots=rootCount,textureStateVersion=opts.sourceTextureState==true and 1 or nil,
bounds={min=min,max=max,center={(min[1]+max[1])/2,(min[2]+max[2])/2,(min[3]+max[3])/2}}}
end

function H.nativeAnimationInfo(model,clipIndex)
if type(model)~="table" or not model.archive or not model.root then return nil,"decoded HSD model required" end
return nativeClipInfo(model.archive,model.root,clipIndex or 0)
end

function H.nativeMaterialAnimationInfo(model,clipIndex)
if type(model)~="table" or not model.archive or not model.root then return nil,"decoded HSD model required" end
local a,root=model.archive,model.root
local clips=nativeMaterialAnimations(a,root)
local ci=math.max(0,math.floor(tonumber(clipIndex) or 0))
local maroot=clips[ci+1]
if not maroot then return nil,"native material animation clip unavailable" end
local seen,maxEnd,aobjs={},0,0
local function walk(mj,depth)
if not mj or seen[mj] or depth>256 then return end
seen[mj]=true
local ma=a:ptr(mj+0x08);local guard=0
while ma and guard<256 do
guard=guard+1
local aobj=a:ptr(ma+0x04)
if aobj then
aobjs=aobjs+1
local ef=f32(a.blob,aobj+0x04+1)
if finite(ef) and ef>=0 and ef<100000 then maxEnd=math.max(maxEnd,ef) end
end
ma=a:ptr(ma)
end
walk(a:ptr(mj),depth+1)
walk(a:ptr(mj+0x04),depth+1)
end
walk(maroot,0)
return {clip=ci,endFrame=maxEnd,frameCount=math.max(1,math.floor(maxEnd+.5)+1),aobjCount=aobjs,clipCount=#clips}
end

function H.nativeMaterialPose(model,clipIndex,frame,options)
if type(model)~="table" or not model.archive or not model.root then return nil,"decoded HSD model required" end
local pose,_,why=nativeMaterialPoseRoot(model.archive,model.root,clipIndex or 0,frame or 0,options)
if not pose then return nil,why end
local groups={}
for i,g in ipairs(model.groups or {}) do
local state=pose.byDobj[g.sourceDobj]
local d=state and state.diffuse or g.diffuse or {1,1,1}
local pe=state and state.pe or g.pe
groups[i]={diffuse={d[1] or 1,d[2] or 1,d[3] or 1},
ambient=state and state.ambient or g.ambient,
specular=state and state.specular or g.specular,
alpha=(state and state.alpha) or g.alpha or 1,
ref0=pe and tonumber(pe.ref0) or 0,ref1=pe and tonumber(pe.ref1) or 0}
end
return {clip=pose.clip,clipCount=pose.clipCount,animated=pose.animated,groups=groups}
end

function H.textureRest(texture) return texture and textureAffine(texture) or nil end
function H.nativeTexturePose(model,clipIndex,frame)
if type(model)~="table" or not model.archive or not model.root then return nil,"decoded HSD model required" end
local pose,_,why=nativeTexturePoseRoot(model.archive,model.root,clipIndex or 0,frame or 0)
if not pose then return nil,why end
local groups={}
for i,g in ipairs(model.groups or {}) do
local state=pose.byDobj[g.sourceDobj]
groups[i]=state and {affine=state.affine,ends=state.ends,sourceTextureId=state.sourceTextureId} or false
end
return {clip=pose.clip,clipCount=pose.clipCount,animated=pose.animated,groups=groups}
end

function H.textureAnimations(model)
local pose,count,why=nativeTexturePoseRoot(model.archive,model.root,0,0)
local result={}
for i,g in ipairs(model.groups or {}) do
local state=pose and pose.byDobj[g.sourceDobj]
local anim=state and state.animation
if anim and next(anim.tracks or {}) and (pose.endFrame or 0)>0 then
anim.state="animated";anim.clip=0;anim.endFrame=pose.endFrame
result[i]=anim
end
end
return result,pose and nil or (count~=0 and why or nil)
end

function H.extractNativePose(model,clipIndex,frame,opts)
if type(model)~="table" or not model.archive or not model.root then return nil,"decoded HSD model required" end
opts=opts or {}
local o={}
for k,v in pairs(opts) do o[k]=v end
o.nativePose={clip=tonumber(clipIndex) or 0,frame=tonumber(frame) or 0}
return extractRoot(model.archive,model.root,o)
end

local function sampledBounds(groups)
local a1,a2,a3,b1,b2,b3=1e30,1e30,1e30,-1e30,-1e30,-1e30
for _,g in ipairs(groups) do
local X,Y,Z=g.x,g.y,g.z
for i=1,#X do
local x,y,z=X[i],Y[i],Z[i]
if x<a1 then a1=x end;if x>b1 then b1=x end
if y<a2 then a2=y end;if y>b2 then b2=y end
if z<a3 then a3=z end;if z>b3 then b3=z end
end
end
return {min={a1,a2,a3},max={b1,b2,b3},center={(a1+b1)/2,(a2+b2)/2,(a3+b3)/2}}
end
function H.sampledNormals(group)
if not group.nx then group.nx,group.ny,group.nz=skinNormals(group.compiled,group.palette) end
return group.nx,group.ny,group.nz
end
function H.poseSampler(model)
local plan=type(model)=="table" and model.posePlan
local a,root=model and model.archive,model and model.root
if not (plan and a and root) then return nil end
local order,rest={},{}
for i,j in ipairs(plan.order) do order[i]=j;rest[j]={restSRT(a,j)} end
local S={}
function S.sample(clip,frame,transform,options)
local pose,clipCount
if clip~=nil then pose,clipCount=nativePose(a,root,tonumber(clip) or 0,tonumber(frame) or 0) end
local worldByJobj,scaleByJobj,jointWorlds={},{},{}
local parentByJobj,flagsByJobj=plan.parentByJobj,plan.flagsByJobj
for i=1,#order do
local j=order[i];local s=pose and pose[j];local r=s or rest[j];local parent=parentByJobj[j]
local parentScale=plan.scaleCompensation and parent and scaleByJobj[parent] or nil
local classical=hasFlag(flagsByJobj[j],0x8);if s then classical=s.classicalScale end
if plan.scaleCompensation then scaleByJobj[j]=inheritedScale(parentScale,r[4],r[5],r[6],classical) end
local lm=localM(r[1],r[2],r[3],r[4],r[5],r[6],r[7],r[8],r[9],parentScale)
local world=parent and mul(worldByJobj[parent],lm) or mul(IDENTITY,lm)
worldByJobj[j]=world;jointWorlds[i]={world[4] or 0,world[8] or 0,world[12] or 0}
end
if plan.trainerIK then
solveTrainerIK(a,function(j)
local r=pose and pose[j] or rest[j];return r[1],r[2],r[3],r[4],r[5],r[6],r[7],r[8],r[9]
end,plan.scaleCompensation,worldByJobj,scaleByJobj,parentByJobj,flagsByJobj,plan.jointIndexByJobj,jointWorlds)
end
local budget={worldByJobj=worldByJobj,parentByJobj=parentByJobj,flagsByJobj=flagsByJobj,
inverseBindByJobj=plan.inverseBindByJobj,inverseBindResolved=plan.inverseBindResolved,
envelopeCoordCache={},envelopeWorldCache={},skinFix=plan.skinFix}
local groups={};local vertexCount=0
local ts,tx,ty,tz;if transform then ts,tx,ty,tz=transform.s,transform.cx,transform.cy,transform.cz end
for gi,pg in ipairs(plan.groups) do
local c=pg.c;local palette=displayPalette(a,c,pg.pobj,pg.owner,worldByJobj[pg.owner],budget)
local x,y,z=skinPositions(c,palette,ts,tx,ty,tz)
groups[gi]={n=c.n,pi=c.pi,ni=c.ni,x=x,y=y,z=z,compiled=c,palette=palette}
vertexCount=vertexCount+c.n
end
if transform then for _,q in ipairs(jointWorlds) do q[1]=(q[1]-tx)*ts;q[2]=(q[2]-ty)*ts;q[3]=(q[3]-tz)*ts end end
local jointMatrices
if options and options.jointMatrices then
jointMatrices={}
for i=1,#order do
local w=worldByJobj[order[i]];local copy={};for k=1,12 do copy[k]=w[k] end
if transform then copy[4]=(copy[4]-tx)*ts;copy[8]=(copy[8]-ty)*ts;copy[12]=(copy[12]-tz)*ts end
jointMatrices[i]=copy
end
end
return {sampled=true,groups=groups,vertexCount=vertexCount,jointPositions=jointWorlds,jointMatrices=jointMatrices,
bounds=#groups>0 and sampledBounds(groups) or model.bounds,clipCount=clipCount}
end
return S
end
function H.flatPose(model)
local groups={}
for gi,g in ipairs(model.groups or {}) do
local X,Y,Z,I,A,B,C={},{},{},{},{},{},{}
for vi,v in ipairs(g.vertices or {}) do
X[vi],Y[vi],Z[vi],I[vi]=v[1] or 0,v[2] or 0,v[3] or 0,vi
A[vi],B[vi],C[vi]=v[6] or 0,v[7] or 1,v[8] or 0
end
groups[gi]={n=#I,pi=I,ni=I,x=X,y=Y,z=Z,nx=A,ny=B,nz=C}
end
return {sampled=true,groups=groups,vertexCount=model.vertexCount,jointPositions=model.jointPositions,jointMatrices=model.jointMatrices,bounds=model.bounds}
end
function H.extractModels(blob,opts)
opts=opts or {}
if type(blob)~="string" then return nil,"HSD source is not bytes" end
local archives=H.findArchives(blob)
if #archives==0 and type(H.findArchivesDeep)=="function" then archives=H.findArchivesDeep(blob,#blob) end
if #archives==0 then return nil,"HSD archive not found" end
local out={};local rootCount=0;local lastBudget=nil
for _,a in ipairs(archives) do
local roots=opts.semanticRootsOnly
and semanticModelRoots(a,opts.maxRoots or 192)
or candidateRoots(a,opts.maxRoots or 192)
for ri,root in ipairs(roots) do
rootCount=rootCount+1
if type(opts.progress)=="function" and (ri==1 or ri%8==0) then pcall(opts.progress,ri,#roots) end
local model,why,stats=extractRoot(a,root,opts)
if why then lastBudget=why end
if model then
model.archive=a;model.root=root;model.stats=stats
model.semanticRootsOnly=opts.semanticRootsOnly==true
model.semanticRootCount=#roots
out[#out+1]=model
end
end
end
if #out==0 then
local suffix=lastBudget and ("; last guard="..tostring(lastBudget)) or ""
return nil,("no renderable HSD JOBJ models found (%d archive%s, %d candidate root%s%s)"):format(
#archives,#archives==1 and "" or "s",rootCount,rootCount==1 and "" or "s",suffix)
end
table.sort(out,function(a,b)return (tonumber(a.vertexCount) or 0)>(tonumber(b.vertexCount) or 0) end)
return out
end

function H.extractRetailModelBoundFromModel(model,animationIndex,opts)
if type(model)~="table" or not model.archive or not model.root then return nil,"decoded HSD model required" end
if model.semanticRootsOnly~=true then return nil,"retail-bound decoded model lacks semantic-root provenance" end
local semantic=false
for _,root in ipairs(semanticModelRoots(model.archive,(opts and opts.maxRoots) or 192)) do
if root==model.root then semantic=true;break end
end
if not semantic then return nil,"retail-bound decoded model root is not a semantic scene model root" end
return extractRetailBoundRoot(model.archive,model.root,animationIndex,opts or {})
end

function H.extractModel(blob,opts)
opts=opts or {}
if type(blob)~="string" then return nil,"HSD source is not bytes" end
local archives=decodeArchives(blob,opts);if #archives==0 then return nil,"HSD archive not found" end
local best=nil;local rootCount=0;local lastBudget=nil;local maxPartial=0;local shapeSeen=0
for _,a in ipairs(archives) do

local roots=opts.semanticRootsOnly
and semanticModelRoots(a,opts.maxRoots or 192)
or candidateRoots(a,opts.maxRoots or 192)
for ri,root in ipairs(roots) do
rootCount=rootCount+1
if type(opts.progress)=="function" and (ri==1 or ri%8==0) then pcall(opts.progress,ri,#roots) end
local model,why,stats=extractRoot(a,root,opts)
if why then lastBudget=why end
if stats then
if (stats.vertices or 0)>maxPartial then maxPartial=stats.vertices or 0 end
if (stats.shapePobjs or 0)>shapeSeen then shapeSeen=stats.shapePobjs or 0 end
end
if model and (not best or model.vertexCount>best.vertexCount) then
best=model;best.archive=a;best.root=root;best.stats=stats
best.semanticRootsOnly=opts.semanticRootsOnly==true
best.semanticRootCount=#roots
end
end
end
if not best then
local suffix=lastBudget and ("; last guard="..tostring(lastBudget)) or ""
if opts.semanticRootsOnly then suffix=suffix.."; semantic scene-modelset roots only" end
suffix=suffix..("; max partial=%d; shape POBJs=%d"):format(maxPartial,shapeSeen)
return nil,("no renderable HSD JOBJ model found (%d archive%s, %d candidate root%s%s)"):format(#archives,#archives==1 and "" or "s",rootCount,rootCount==1 and "" or "s",suffix)
end
return best
end
H.reflectionTextureMatrix=reflectionTextureMatrix
return H
