local V=...
local HSD,FSYS,Dex,PKXMetadata=V.HSD,V.FSYS,V.ColosseumDex,V.PKXMetadata
local PosePack=V.PosePack
local Persist,GeneratedAssets=V.PayloadPreserver,V.GeneratedAssets
local P={revision=39}
function P.installGeneratedAssets(assets) GeneratedAssets=assets;return true end

local MORPH_SLOTS=12
local STRIDE=44
local checkpoint
local MAX_CLIP_PROBE=8

local POSE_COHERENCE_MAX=0.16

local function q(s) return string.format("%q",tostring(s)) end
local function num(x)
if type(x)~="number" or x~=x or x==math.huge or x==-math.huge then return "0" end
return ("%.6g"):format(x)
end
local function safe(v) return (tostring(v or ""):gsub("[%c\r\n]","?")) end
local textureSignatures=setmetatable({},{__mode="k"})
local function signature(tex)
if not tex then return "none" end
local value=textureSignatures[tex]
if not value then value=table.concat({tex.w,tex.h,tex.format,tex.rgba},":");textureSignatures[tex]=value end
return value
end

local function measure(model,targetHeight)
local mn,mx=model.bounds.min,model.bounds.max
local h=math.max(1e-6,mx[2]-mn[2])
return {s=targetHeight/h,cx=(mn[1]+mx[1])/2,cy=mn[2],cz=(mn[3]+mx[3])/2}
end
local function applyTransform(model,t)
local nmin={1e30,1e30,1e30};local nmax={-1e30,-1e30,-1e30}
for _,g in ipairs(model.groups or {}) do
for vi,v in ipairs(g.vertices or {}) do
if vi%128==0 then checkpoint() end
v[1]=(v[1]-t.cx)*t.s;v[2]=(v[2]-t.cy)*t.s;v[3]=(v[3]-t.cz)*t.s
for k=1,3 do
if v[k]<nmin[k] then nmin[k]=v[k] end
if v[k]>nmax[k] then nmax[k]=v[k] end
end
end
end

for _,j in ipairs(model.jointPositions or {}) do
j[1]=((tonumber(j[1]) or 0)-t.cx)*t.s
j[2]=((tonumber(j[2]) or 0)-t.cy)*t.s
j[3]=((tonumber(j[3]) or 0)-t.cz)*t.s
end
model.bounds={min=nmin,max=nmax,center={(nmin[1]+nmax[1])/2,(nmin[2]+nmax[2])/2,(nmin[3]+nmax[3])/2}}
return model
end

local function retailWazaOwnerBound(base,metadata,transform)
if not (HSD and type(HSD.extractRetailModelBoundFromModel)=="function") then
return nil,"retail-bound extractor unavailable"
end
if type(base)~="table" or base.semanticRootsOnly~=true then
return nil,"retail-bound body lacks semantic-root provenance"
end

if tonumber(base.semanticRootCount)~=1 then
return nil,"retail-bound Pokemon resource root is ambiguous"
end
local idle=metadata and metadata.slots and metadata.slots.idle
local animationIndex=idle and idle.active==true and tonumber(idle.animationIndex) or nil
if animationIndex==nil or animationIndex<0 or animationIndex~=math.floor(animationIndex) then
return nil,"retail-bound base-row zero-motion animation unavailable"
end
local bound,why=HSD.extractRetailModelBoundFromModel(base,animationIndex)
if not (bound and bound.exact==true and bound.frame==0) then return nil,why or "retail-bound frame-0 bake unavailable" end
local t=transform
if not (type(t)=="table" and tonumber(t.s) and tonumber(t.cx) and tonumber(t.cy) and tonumber(t.cz) and t.s>0) then
return nil,"retail-bound source normalization unavailable"
end
local function map(v)
return {(v[1]-t.cx)*t.s,(v[2]-t.cy)*t.s,(v[3]-t.cz)*t.s}
end
local nmin,nmax=map(bound.min),map(bound.max)
local ncenter={(nmin[1]+nmax[1])*.5,(nmin[2]+nmax[2])*.5,(nmin[3]+nmax[3])*.5}
return {
exact=true,format="gc6e01-waza-owner-bound-v1",frame=0,animationIndex=animationIndex,
selector="base-row0-first-zero-motion",selectorExact=true,
source={min={bound.min[1],bound.min[2],bound.min[3]},max={bound.max[1],bound.max[2],bound.max[3]},
center={bound.center[1],bound.center[2],bound.center[3]},extent={bound.extent[1],bound.extent[2],bound.extent[3]}},
normalized={min=nmin,max=nmax,center=ncenter,
extent={nmax[1]-nmin[1],nmax[2]-nmin[2],nmax[3]-nmin[3]}},
sourceToCache={s=t.s,cx=t.cx,cy=t.cy,cz=t.cz,exact=true},
}
end

local function topologyMatches(base,sample)
if not (base and sample) then return false end
local bg,sg=base.groups or {},sample.groups or {}
if #bg~=#sg then return false end
for i=1,#bg do if bg[i].n~=sg[i].n or #bg[i].x~=#sg[i].x then return false end end
return true
end

local function motionRatio(base,sample,height)
if not topologyMatches(base,sample) then return nil end
local H=math.max(1e-6,height or 1)
local sum,n=0,0
for gi,g in ipairs(base.groups) do
local uses=g.uses
if not uses then
uses={};for i=1,#g.x do uses[i]=0 end
for i=1,g.n do local p=g.pi[i];uses[p]=uses[p]+1 end
g.uses=uses
end
local s=sample.groups[gi]
local x,y,z,sx,sy,sz=g.x,g.y,g.z,s.x,s.y,s.z
for i=1,#x do
local dx,dy,dz=sx[i]-x[i],sy[i]-y[i],sz[i]-z[i]
sum=sum+(dx*dx+dy*dy+dz*dz)*uses[i]
end
n=n+g.n
end
if n<12 then return nil end
return math.sqrt(sum/n)/H
end

local function finite(v)
return type(v)=="number" and v==v and v~=math.huge and v~=-math.huge
end

local function modelHeight(model)
local b=model and model.bounds
return b and b.min and b.max and math.max(.001,(tonumber(b.max[2]) or 0)-(tonumber(b.min[2]) or 0)) or 1
end

local function boundsCenterAndSpan(model)
local b=model and model.bounds
if not (b and b.min and b.max) then return nil end
local min,max=b.min,b.max
for i=1,3 do if not (finite(min[i]) and finite(max[i])) then return nil end end
local dx,dy,dz=max[1]-min[1],max[2]-min[2],max[3]-min[3]
if dx<0 or dy<0 or dz<0 then return nil end
return {(min[1]+max[1])*.5,(min[2]+max[2])*.5,(min[3]+max[3])*.5},math.sqrt(dx*dx+dy*dy+dz*dz)
end

local REACTION_SLOT={damage=true,damageHeavy=true,faint=true}
local ACTION_DRIFT_MAX={idle=1.25,extra1=3.5,extra2=3.5,extra3=3.5,extra4=3.5,
specialA=2.25,specialB=2.25,specialC=2.25,
physicalA=3.5,physicalB=3.5,physicalC=3.5,physicalD=3.5,physicalE=3.5,takeFlight=5.0}
local function actionPoseUsable(template,sample,label)
if not topologyMatches(template,sample) then return false,"topology mismatch" end
local tc,ts=boundsCenterAndSpan(template)
local sc,ss=boundsCenterAndSpan(sample)
if not (tc and sc and ts and ss) then return false,"non-finite bounds" end
local H=modelHeight(template)
if ss<math.max(.01,ts*.08) then return false,("collapsed span %.4f vs %.4f"):format(ss,ts) end
if ss>ts*7.0 then return false,("exploded span %.4f vs %.4f"):format(ss,ts) end
local dx,dy,dz=sc[1]-tc[1],sc[2]-tc[2],sc[3]-tc[3]
local centerDistance=math.sqrt(dx*dx+dy*dy+dz*dz)/H
if REACTION_SLOT[label] then

if centerDistance>6.0 then
return false,("reaction center displaced %.3f model heights"):format(centerDistance)
end
return true,nil,centerDistance
end
if centerDistance>3.5 then
return false,("center displaced %.3f model heights"):format(centerDistance)
end
local drift=motionRatio(template,sample,H)
local limit=ACTION_DRIFT_MAX[label] or 2.25
if not drift then return false,"pose displacement unavailable" end
if drift>limit then return false,("pose drift %.3f exceeds %.2f"):format(drift,limit) end
return true,nil,drift
end

local function materialSignature(g)
local function c(v)
if type(v)~="table" then return "-" end
return ("%.5f,%.5f,%.5f"):format(tonumber(v[1]) or 0,tonumber(v[2]) or 0,tonumber(v[3]) or 0)
end
return table.concat({
signature(g.texture),
tostring(g.renderFlags or 0),
("a=%.5f"):format(tonumber(g.alpha) or 1),
"d="..c(g.diffuse),"a2="..c(g.ambient),"s="..c(g.specular),
"x="..tostring(g.xlu==true),"z="..tostring(g.noz==true),
"sh="..tostring(g.shadow==true),"ef="..tostring(g.effect==true),
"ts="..tostring(g.textureSlot or -1),
"sampler="..tostring(g.texture and g.texture.wrapS)..","..tostring(g.texture and g.texture.wrapT),
"texflags="..tostring(g.texture and g.texture.flags),
"blend="..tostring(g.texture and g.texture.blending),
"texgen="..tostring(g.texture and g.texture.texgen),
"srt="..c(g.texture and g.texture.scale).."/"..c(g.texture and g.texture.rotation).."/"..c(g.texture and g.texture.translation),
"repeat="..tostring(g.texture and g.texture.repeatS)..","..tostring(g.texture and g.texture.repeatT),
"motion="..tostring(g.sourceTextureAnimation and g.sourceDobj),
},"|")
end

local function copyGroupShell(g)
return {
texture=g.texture,alpha=g.alpha,xlu=g.xlu,noz=g.noz,
diffuse=g.diffuse,ambient=g.ambient,specular=g.specular,shininess=g.shininess,
renderFlags=g.renderFlags,shadow=g.shadow,effect=g.effect,
useConstant=g.useConstant,useVertexColor=g.useVertexColor,
useDiffuseLighting=g.useDiffuseLighting,textureSlot=g.textureSlot,
sourceTextureAnimation=g.sourceTextureAnimation,sourceDobj=g.sourceDobj,
sources={},vertexCount=0,
}
end
local function materialPlan(model)
local map,out={},{}
for gi,g in ipairs(model.groups) do
local key=materialSignature(g)
local dst=map[key]
if not dst then dst=copyGroupShell(g);map[key]=dst;out[#out+1]=dst end
dst.sources[#dst.sources+1]=PosePack.source(gi,g.vertices)
dst.vertexCount=dst.vertexCount+#g.vertices
end
return out
end

local DECODE={
textures=true,sourceTextureState=true,sourceTextureAnimation=true,maxRoots=64,maxVertices=200000,
maxDisplayOps=600000,maxJobjs=8192,maxDobjs=24576,maxPobjs=49152,
maxSceneRoots=64,

semanticRootsOnly=true,

skipShadowMaterials=true,
}

local MAIN={}
local extractionContexts=setmetatable({}, {__mode="k"})
local function contextKey() return coroutine.running() or MAIN end
local function extractionContext()
return extractionContexts[contextKey()] or {skinFix=true,renderPassFilter=true}
end
checkpoint=function(label)
local c=extractionContext()
if c.checkpoint then c.checkpoint(label) end
end
local function decodeOpts(clip,frame,withTextures)
local o={}
for k,v in pairs(DECODE) do o[k]=v end
o.textures=withTextures and true or false
o.skinFix=extractionContext().skinFix
o.nativeScaleCompensation=true
o.honorRenderPass=extractionContext().renderPassFilter
o.checkpoint=extractionContext().checkpoint
o.decodeSession=extractionContext().decodeSession
o.filterPlaceholders=false
if clip~=nil then o.nativePose={clip=clip,frame=frame or 0} end
return o
end

local function decodeBest(blob,clip,frame,withTextures,trail,label,mode)
mode=mode or "auto"
local opts=decodeOpts(clip,frame,withTextures)

checkpoint("Decoding source pose")

local scene,single,singleErr
local function readScene()
if type(HSD.extractSceneModel)=="function" then
local ok,value=pcall(HSD.extractSceneModel,blob,opts)
if ok then scene=value end
end
end
if mode=="scene" then
readScene()
if not scene then single,singleErr=HSD.extractModel(blob,opts) end
else
single,singleErr=HSD.extractModel(blob,opts)
if not single or (mode~="single" and (tonumber(single.vertexCount) or 0)<=0) then readScene() end
end
checkpoint()
local sv=scene and tonumber(scene.vertexCount) or 0
local nv=single and tonumber(single.vertexCount) or 0

local DUPLICATION_FACTOR=1.9
local chosen,path
if mode=="scene" and scene then
chosen,path=scene,"scene(forced)"
elseif mode=="single" and single then
chosen,path=single,"single(forced)"
elseif single and nv>0 then
chosen,path=single,"single"
elseif scene and sv>0 then
chosen,path=scene,"scene(single unavailable)"
end

if trail and label then
trail[#trail+1]=("%s scene=%d verts/%s roots  single=%d verts  ratio=%.2f  -> %s")
:format(label,sv,tostring(scene and scene.sceneRoots or "-"),nv,
(nv>0) and (sv/nv) or 0,tostring(path))
if scene and single and nv>0 and sv>=nv*DUPLICATION_FACTOR then
trail[#trail+1]=("  note: scene path would have returned %.2fx the single-root geometry -- "
.."single was used regardless, since scene is no longer preferred by default."):format(sv/nv)
elseif scene and single then
trail[#trail+1]=("  note: scene found %s root(s) totalling %d verts vs single's %d -- "
.."single was used; force scene mode (F10) on this species to compare directly."):format(tostring(scene.sceneRoots or "?"),sv,nv)
end
if not chosen then
trail[#trail+1]=("%s both paths failed: %s"):format(label,safe(singleErr))
end
end
if chosen then return chosen,path,tonumber(chosen.vertexCount) or 0 end
return nil,nil,0,singleErr
end

local function boundsReport(model)
local xs,ys,zs={},{},{}
for _,g in ipairs(model.groups or {}) do
for _,v in ipairs(g.vertices or {}) do
xs[#xs+1]=v[1];ys[#ys+1]=v[2];zs[#zs+1]=v[3]
end
end
if #ys<8 then return nil end
table.sort(xs);table.sort(ys);table.sort(zs)

local function trimmed(t)
local n=#t
local cut=math.max(1,math.floor(n*0.01))
if n-2*cut<4 then return t[n]-t[1] end
return t[n-cut]-t[1+cut]
end
local rawH=ys[#ys]-ys[1]
local trimH=trimmed(ys)
local rawW=xs[#xs]-xs[1]
local trimW=trimmed(xs)
return {
rawH=rawH,trimH=trimH,rawW=rawW,trimW=trimW,
heightRatio=(trimH>1e-9) and (rawH/trimH) or 0,
widthRatio=(trimW>1e-9) and (rawW/trimW) or 0,
count=#ys,
}
end

local function poseMatchesRows(model,pose)
if #model.groups~=#pose.groups then return false end
for gi,g in ipairs(model.groups) do
local s=pose.groups[gi]
if s.n~=#g.vertices then return false end
for vi=1,s.n,7 do
local v,p=g.vertices[vi],s.pi[vi]
if not (math.abs(v[1]-s.x[p])<1e-4 and math.abs(v[2]-s.y[p])<1e-4 and math.abs(v[3]-s.z[p])<1e-4) then return false end
end
end
return true
end
local function poseSource(blob,model,mode)
local sampler=type(HSD.poseSampler)=="function" and HSD.poseSampler(model) or nil
return function(clip,frame,transform)
checkpoint("Decoding source pose")
if sampler then return sampler.sample(clip,frame,transform) end
local sample=decodeBest(blob,clip,frame,false,nil,nil,mode)
if not sample then return nil end
if transform then applyTransform(sample,transform) end
return HSD.flatPose(sample)
end
end

local function chooseIdleClip(blob,targetHeight,trail,mode)
local base=decodeBest(blob,0,0,false,trail,"bind",mode)
if not base then return nil,nil,"clip probe: bind frame did not decode" end
local clipCount=(base.stats and tonumber(base.stats.nativeClipCount)) or 0
trail[#trail+1]=("clips=%d"):format(clipCount)
if clipCount<2 then

return 0,clipCount,"only a bind clip is present"
end
local pose=poseSource(blob,base,mode)
local bind=pose(0,0)
local referenceVerts=tonumber(base.vertexCount) or 0
trail[#trail+1]=("bind-pose reference vertices=%d"):format(referenceVerts)

local bestClip,bestScore,bestRatio=nil,1e30,nil
local limit=math.min(clipCount-1,MAX_CLIP_PROBE)
for clip=1,limit do
local a,b=pose(clip,0),pose(clip,12)
local av=a and tonumber(a.vertexCount) or 0
if referenceVerts>0 and av<referenceVerts*0.995 then
trail[#trail+1]=("clip %d REJECTED: %d verts vs %d at bind (%.1f%% lost)")
:format(clip,av,referenceVerts,(1-av/referenceVerts)*100)
a=nil
end
if a and b then
local height=targetHeight/measure(a,targetHeight).s
local r=motionRatio(a,b,height)
local drift=bind and motionRatio(bind,a,height) or nil
if drift and drift>POSE_COHERENCE_MAX then
trail[#trail+1]=("clip %d REJECTED: drifts %.3f from bind (max %.2f). "
.."Joint sampling is displacing geometry, not animating it.")
:format(clip,drift,POSE_COHERENCE_MAX)
elseif r then
trail[#trail+1]=("clip %d motion=%.5f drift=%s")
:format(clip,r,drift and ("%.4f"):format(drift) or "?")

if r>=.0015 then
local score=math.abs(r-.030)
if score<bestScore then bestClip,bestScore,bestRatio=clip,score,r end
end
else
trail[#trail+1]=("clip %d topology mismatch"):format(clip)
end
else
trail[#trail+1]=("clip %d did not decode"):format(clip)
end
end
if not bestClip then
return 0,clipCount,"no clip carried usable authored motion"
end
trail[#trail+1]=("selected clip %d motion=%.5f"):format(bestClip,bestRatio or 0)
return bestClip,clipCount,nil
end

local function packPoses(pack,plan,poses)
local page={groups={},floor=PosePack.floor(poses,MORPH_SLOTS)}
for mi,material in ipairs(plan) do
local bytes,count,indices=PosePack.group(material.sources,poses,MORPH_SLOTS,HSD,checkpoint)
page.groups[mi]={offset=PosePack.append(pack,bytes),rawBytes=#bytes,vertexCount=count,indexCount=indices}
end
page.joints=PosePack.joints(pack,poses,MORPH_SLOTS)
return page
end

local function attachFrames(pose,poses,template,clip,transform,spacing,trail,actionLabel)
local attached=0
local validSlots={}
for slot=1,MORPH_SLOTS do
local frame=slot*spacing
local sample=pose(clip,frame,transform)
local usable,reason
if sample then
if actionLabel then usable,reason=actionPoseUsable(template,sample,actionLabel)
else usable=topologyMatches(template,sample);reason=usable and nil or "topology mismatch" end
else reason="frame did not decode" end
poses[slot]=usable and sample or nil
validSlots[slot]=usable and true or false
if usable then
attached=attached+1
else
trail[#trail+1]=("%sframe %.3f unusable (%s); slot %d holds base")
:format(actionLabel and ("native "..actionLabel.." ") or "",frame,tostring(reason or "invalid pose"),slot)
end
end
return attached,validSlots
end

local function actionSpacing(duration,endFrame)
duration=tonumber(duration) or 0
endFrame=tonumber(endFrame)

if endFrame and endFrame>0.5 then
return math.max(.25,endFrame/MORPH_SLOTS)
end
if duration>0.02 then
local frameCount=duration*30
return math.max(.25,math.max(1,frameCount-1)/MORPH_SLOTS)
end
return 4
end

local function buildActionModel(pose,template,plan,clip,transform,duration,endFrame,trail,label)
clip=tonumber(clip)
if clip==nil or clip<0 then return nil,"no animation index" end
local first=pose(clip,0,transform)
if not first then return nil,"frame 0 did not decode" end
local usable,poseErr=actionPoseUsable(template,first,label)
if not usable then return nil,"frame 0 "..tostring(poseErr or "pose invalid") end
local poses={[0]=first}
local spacing=actionSpacing(duration,endFrame)
local attached,validSlots=attachFrames(pose,poses,first,clip,transform,spacing,trail,label)
if attached<1 then return nil,"no authored target frames decoded" end
local pack=PosePack.new()
local page=packPoses(pack,plan,poses)
page.validSlots=validSlots;page.pack=pack
return page,nil,spacing,attached
end

local function denseReactionIntervals(label,duration,endFrame)
if label=="idle" then return MORPH_SLOTS end
local sourceIntervals=math.max(1,math.floor((tonumber(endFrame) or 0)+.5))
if sourceIntervals<=1 then
local seconds=math.max(.05,tonumber(duration) or 0)
sourceIntervals=math.max(1,math.floor(seconds*30+.5)-1)
end

return math.max(MORPH_SLOTS,math.min(144,sourceIntervals))
end

local function buildActionPage(pose,template,plan,pack,clip,transform,spacing,startInterval,slotCount,trail,label,previous)
local first=previous
if not first then
first=pose(clip,startInterval*spacing,transform)
if not first then return nil,"page base frame did not decode" end
local usable,poseErr=actionPoseUsable(template,first,label)
if not usable then return nil,"page base "..tostring(poseErr or "pose invalid") end
end
local poses={[0]=first}
local validSlots={}
local attached=0
for slot=1,MORPH_SLOTS do
local ok,reason=false,nil
if slot<=slotCount then
local frame=(startInterval+slot)*spacing
local sample=pose(clip,frame,transform)
if sample then ok,reason=actionPoseUsable(template,sample,label)
else reason="frame did not decode" end
if ok then poses[slot]=sample;attached=attached+1
else
trail[#trail+1]=("native %s dense frame %.3f unusable (%s); page slot %d bridges")
:format(label,frame,tostring(reason or "invalid pose"),slot)
end
end
validSlots[slot]=ok and true or false
end
if attached<1 then return nil,"dense page has no authored target frames" end
local page=packPoses(pack,plan,poses)
page.morphFrames=slotCount;page.validSlots=validSlots;page.attached=attached
return page,nil,slotCount==MORPH_SLOTS and poses[MORPH_SLOTS] or nil
end

local function buildActionPages(pose,template,plan,clip,transform,duration,endFrame,trail,label)
local intervals=denseReactionIntervals(label,duration,endFrame)
if intervals<=MORPH_SLOTS then return nil end
local finalFrame=tonumber(endFrame)
if not finalFrame or finalFrame<=0.5 then finalFrame=math.max(1,(tonumber(duration) or .25)*30-1) end
local spacing=math.max(.25,finalFrame/intervals)
local pages={}
local start=0
local validTotal=0
local pack=PosePack.new()
local last
while start<intervals do
local count=math.min(MORPH_SLOTS,intervals-start)
local page,err
page,err,last=buildActionPage(pose,template,plan,pack,clip,transform,spacing,start,count,trail,label,last)
if not page then return nil,err end
page.startPhase=start/intervals
page.endPhase=(start+count)/intervals
pages[#pages+1]=page
validTotal=validTotal+(page.attached or 0)
start=start+count
end
pages.pack=pack
return pages,nil,spacing,intervals,validTotal
end

local function extractActionBanks(pose,base,template,plan,transform,metadata,clipCount,trail,wantedActions)
local actions={}
if not (metadata and type(metadata.slots)=="table") then
trail[#trail+1]="PKX action banks: metadata unavailable; retaining legacy single-clip fallback"
return actions
end

local semanticOrder={
{"idle",{"idle"}},
{"specialA",{"specialA"}},
{"physicalA",{"physicalA"}},
{"physicalB",{"physicalB"}},
{"physicalC",{"physicalC"}},
{"physicalD",{"physicalD"}},
{"specialB",{"specialB"}},
{"physicalE",{"physicalE"}},
{"damage",{"damage"}},
{"damageHeavy",{"damageHeavy"}},
{"faint",{"faint"}},
{"extra1",{"extra1"}},
{"specialC",{"specialC"}},
{"extra2",{"extra2"}},
{"extra3",{"extra3"}},
{"extra4",{"extra4"}},
{"takeFlight",{"takeFlight"}},
}

local ownerByClip={}
local failedClip={}

local function slotInfo(key)
local slot=metadata.slots[key]
if slot and slot.active==false then return nil end
local clip=slot and tonumber(slot.animationIndex) or nil
local duration=slot and tonumber(slot.duration) or 0
if not clip or clip<0 or (clipCount and clipCount>0 and clip>=clipCount) then return nil end
return slot,clip,duration
end

local function buildSemantic(requestKey,candidates)
for _,sourceKey in ipairs(candidates) do
local slot,clip,duration=slotInfo(sourceKey)
if slot then
local clipInfo=nil
if HSD and type(HSD.nativeAnimationInfo)=="function" then
local okInfo,value=pcall(HSD.nativeAnimationInfo,base,clip)
if okInfo and type(value)=="table" then clipInfo=value end
end
local endFrame=clipInfo and tonumber(clipInfo.endFrame) or nil
local owner=ownerByClip[clip]
if owner then
actions[requestKey]={alias=owner,clip=clip,duration=duration}
trail[#trail+1]=("native %-11s -> clip %d (source %s, alias %s) duration %.3fs")
:format(requestKey,clip,sourceKey,owner,duration)
return true
end

if not failedClip[clip] then
local pages,pageErr,pageSpacing,pageIntervals,pageValid=
buildActionPages(pose,template,plan,clip,transform,duration,endFrame,trail,requestKey)
if pages then
ownerByClip[clip]=requestKey
actions[requestKey]={pages=pages,clip=clip,duration=duration,frameSpacing=pageSpacing,sourceEndFrame=endFrame,
totalIntervals=pageIntervals,validMorphFrames=pageValid,dense=true}
trail[#trail+1]=("native %-11s -> clip %d (source %s) dense=%d intervals / %d pages valid=%d spacing=%.3f duration=%.3fs")
:format(requestKey,clip,sourceKey,pageIntervals,#pages,pageValid or 0,pageSpacing,duration)
return true
end

local page,err,spacing,attached=
buildActionModel(pose,template,plan,clip,transform,duration,endFrame,trail,requestKey)
if page then
ownerByClip[clip]=requestKey
actions[requestKey]={page=page,clip=clip,duration=duration,frameSpacing=spacing,sourceEndFrame=endFrame,
morphFrames=MORPH_SLOTS,validMorphFrames=attached}
trail[#trail+1]=("native %-11s -> clip %d (source %s) %d/%d valid targets playback=%d spacing=%.3f duration=%.3fs")
:format(requestKey,clip,sourceKey,attached,MORPH_SLOTS,MORPH_SLOTS,spacing,duration)
return true
end
failedClip[clip]=tostring(pageErr or err or "source bank rejected")
end

trail[#trail+1]=("native %-11s source %-11s clip %d rejected: %s; trying fallback")
:format(requestKey,sourceKey,clip,tostring(failedClip[clip]))
end
end
trail[#trail+1]=("native %-11s unavailable after source fallback sweep"):format(requestKey)
return false
end

for _,spec in ipairs(semanticOrder) do
local wanted=wantedActions and wantedActions[spec[1]] or nil
if wantedActions==nil then buildSemantic(spec[1],spec[2])
elseif wanted==true then buildSemantic(spec[1],spec[2])
elseif type(wanted)=="table" then buildSemantic(spec[1],wanted) end
end
return actions
end

local function jointBlockLua(joints)
return joints and "{offset="..joints.offset..",count="..joints.count.."}" or "nil"
end
local function validSlotsLua(slots)
local out={"{"}
for slot=1,MORPH_SLOTS do out[#out+1]=(slots and slots[slot] and "true" or "false").."," end
out[#out+1]="}"
return table.concat(out)
end

local ACTION_ORDER={
"idle","specialA","physicalA","physicalB","physicalC","physicalD","specialB","physicalE",
"damage","damageHeavy","faint","extra1","specialC","extra2","extra3","extra4","takeFlight",
}
local SELECTIVE_ACTION_REF_VERSION=1
local function selectiveActionRefPathFromRoot(cacheRoot,key)
return cacheRoot.."/actions/selective_"..tostring(key or "action"):gsub("[^%w_%-]","_").."_v1.lua"
end
local function mat4Lua(m)
if type(m)~="table" or #m<16 then return "nil" end
local out={"{"};for i=1,16 do out[#out+1]=num(m[i]);out[#out+1]="," end;out[#out+1]="}"
return table.concat(out)
end
local function selectiveActionRefLua(ref,stamp)
local out={"-- Generated additive source-action reference; base cache remains unchanged.\nreturn {version=",
tostring(SELECTIVE_ACTION_REF_VERSION),",stamp=",q(stamp or ""),",clip=",tostring(tonumber(ref and ref.clip) or -1),
",duration=",num(ref and ref.duration or 0)}
if ref and ref.alias then out[#out+1]=",alias="..q(ref.alias)
elseif ref and ref.path then out[#out+1]=",path="..q(ref.path) end
out[#out+1]="}\n"
return table.concat(out)
end

local function metadataCacheLua(metadata)
if type(metadata)~="table" then return nil end
local keys={"origin","mouth","chest","tail","eye_left","eye_right","hand_left","hand_right","additional_1","additional_2","additional_3","additional_4","foot_left","foot_right","center","additional_5"}
local function appendBodyMap(out,map)
out[#out+1]="bodyMap={"
for _,key in ipairs(keys) do out[#out+1]="["..q(key).."]="..tostring(tonumber(map and map[key]) or -1).."," end
out[#out+1]="},"
end
local out={"-- Compact PKX runtime metadata generated from the user's GC6E01 disc.\nreturn {revision=6,"
.."sequenceKind="..tostring(tonumber(metadata.sequenceKind or metadata.scaleSelector) or 0)..","
.."scaleSelector="..tostring(tonumber(metadata.scaleSelector or metadata.sequenceKind) or 0)..","
.."loadMode="..tostring(tonumber(metadata.loadMode) or 0)..","}
if V.ShinySupport then out[#out+1]=V.ShinySupport.filterField(metadata.shinyFilter) end
appendBodyMap(out,metadata.bodyMap)
out[#out+1]="slots={"
local slotKeys={"idle","specialA","physicalA","physicalB","physicalC","physicalD","specialB","physicalE","damage","damageHeavy","faint","extra1","specialC","extra2","extra3","extra4","takeFlight"}
for _,key in ipairs(slotKeys) do
local slot=metadata.slots and metadata.slots[key]
if type(slot)=="table" then
out[#out+1]="["..q(key).."]={index="..tostring(tonumber(slot.index) or -1)
..",animationIndex="..tostring(tonumber(slot.animationIndex) or -1)
..",animType="..tostring(tonumber(slot.animType) or 0)
..",subAnimCount="..tostring(tonumber(slot.subAnimCount) or #(slot.subAnimations or {}))
..",active="..tostring(slot.active==true)
..",duration="..num(slot.duration or 0)
..",cameraTimingCount="..tostring(tonumber(slot.cameraTimingCount) or 0)
..",cameraTimingRate="..tostring(tonumber(slot.cameraTimingRate) or 60)
..",cameraTimingExact="..tostring(slot.cameraTimingExact==true)
..",cameraTimingRaw={"
for i=1,3 do out[#out+1]=tostring(tonumber(slot.cameraTimingRaw and slot.cameraTimingRaw[i]) or 0).."," end
out[#out+1]="},cameraTimingFrames={"
for i=1,3 do out[#out+1]=tostring(tonumber(slot.cameraTimingFrames and slot.cameraTimingFrames[i]) or 0).."," end
out[#out+1]="},wazaTimingExact="..tostring(slot.wazaTimingExact==true)..",wazaTimingFrames={"
for _,frame in ipairs(slot.wazaTimingFrames or {}) do out[#out+1]=tostring(frame).."," end
out[#out+1]="},timing={"
for i=1,4 do out[#out+1]=num(slot.timing and slot.timing[i] or 0).."," end
out[#out+1]="},"
appendBodyMap(out,slot.bodyMap)
out[#out+1]="subAnimations={"
for _,sub in ipairs(slot.subAnimations or {}) do
out[#out+1]="{motionType="..tostring(tonumber(sub.motionType) or 0)
..",animationIndex="..tostring(tonumber(sub.animationIndex) or -1)
..",active="..tostring(sub.active==true).."},"
end
out[#out+1]="}},"
end
end
out[#out+1]="}}\n"
return table.concat(out)
end

local function materialTableLua(value)
if type(value)=="number" then return string.format("%.17g",value) end
if type(value)=="string" then return q(value) end
if type(value)=="boolean" then return tostring(value) end
if type(value)~="table" then return "nil" end
local keys={};for k in pairs(value) do keys[#keys+1]=k end
table.sort(keys,function(a,b)return tostring(a)<tostring(b)end)
local out={"{"}
for _,k in ipairs(keys) do out[#out+1]="["..materialTableLua(k).."]="..materialTableLua(value[k]).."," end
out[#out+1]="}";return table.concat(out)
end
local function cacheLua(stem,dex,model,texturePaths,clip,clipCount,frameSpacing,attached,sourceName,decodeMode,actionRefs,body,runtimeStamp,actionProfile)
local b=model.bounds
local rb=model.__cbeRetailWazaOwnerBound
local function vec3(v)return "{"..num(v and v[1])..","..num(v and v[2])..","..num(v and v[3]).."}" end
local function retailBoundLua(value)
if type(value)~="table" or value.exact~=true then return "nil" end
local src,norm=value.source,value.normalized
if not (type(src)=="table" and type(norm)=="table" and type(value.sourceToCache)=="table") then return "nil" end
local t=value.sourceToCache
return "{exact=true,format="..q(value.format or "gc6e01-waza-owner-bound-v1")
..",frame=0,animationIndex="..tostring(tonumber(value.animationIndex) or -1)
..",selector="..q(value.selector or "")..",selectorExact="..tostring(value.selectorExact==true)
..",source={min="..vec3(src.min)..",max="..vec3(src.max)..",center="..vec3(src.center)..",extent="..vec3(src.extent).."}"
..",normalized={min="..vec3(norm.min)..",max="..vec3(norm.max)..",center="..vec3(norm.center)..",extent="..vec3(norm.extent).."}"
..",sourceToCache={s="..num(t.s)..",cx="..num(t.cx)..",cy="..num(t.cy)..",cz="..num(t.cz)..",exact=true}}"
end
local function sourceNormalizationLua(t)
if type(t)~="table" or not (tonumber(t.s) and t.s>0) then return "nil" end
return "{s="..num(t.s)..",cx="..num(t.cx)..",cy="..num(t.cy)..",cz="..num(t.cz)
..",rawHeight="..num(t.rawHeight)..",exact=true}"
end
local out={
"-- Generated locally from the user's own Pokemon Colosseum GC6E01 disc.\n",
"return {formatVersion=4,materialTexgenVersion=1,poseFormat=\"source-hsd-authored-pages-v4-split-actions\",\n",
"dex=",tostring(dex),",stem=",q(stem),",source=",q(sourceName),",\n",
"clip=",tostring(clip),",clipCount=",tostring(clipCount),
",idleDuration=",num(model.__cbeIdleDuration or 0),
",frameSpacing=",tostring(frameSpacing),",morphFrames=",tostring(attached),
",morphSlots=",tostring(MORPH_SLOTS),",\n",
"vertexCount=",tostring(model.vertexCount or 0),
",groupCount=",tostring(#(model.groups or {})),
",actionProfile=",q(actionProfile or "full"),
",actionInventoryComplete=",tostring(actionProfile~="storage"),
",requestedDecodeMode=",q(tostring(decodeMode or "auto")),
",decodePath=",q(tostring(model.__cbeDecodePath or "?")),
",heightRatio=",num(model.__cbeHeightRatio or 0),
",widthRatio=",num(model.__cbeWidthRatio or 0),
",envBlends=",tostring(model.__cbeEnvBlends or 0),
",envPobjs=",tostring(model.__cbeEnvPobjs or 0),
",envBlendsMulti=",tostring(model.__cbeEnvBlendsMulti or 0),
",skinFix=",tostring(model.__cbeSkinFix~=false),
",poseDrift=",num(model.__cbeDrift or 0),
",hiddenJobjs=",tostring(model.__cbeHidden or 0),
",quatJobjs=",tostring(model.__cbeQuat or 0),
",jointCount=",tostring(model.__cbeJointCount or 0),
",jointScaleMin=",num(model.__cbeJointScaleMin or 0),
",jointScaleMedian=",num(model.__cbeJointScaleMedian or 0),
",jointScaleMax=",num(model.__cbeJointScaleMax or 0),
",jointScaleOutliers=",tostring(model.__cbeJointScaleOutliers or 0),
",renderPassFilter=",tostring(model.__cbeRenderPassFilter~=false),
",nonRenderJobjs=",tostring(model.__cbeNonRenderJobjs or 0),
",nonRenderDobjs=",tostring(model.__cbeNonRenderDobjs or 0),
",shadowDobjs=",tostring(model.__cbeShadowDobjs or 0),
",semanticRootsOnly=",tostring(model.__cbeSemanticRootsOnly==true),
",semanticRootCount=",tostring(model.__cbeSemanticRootCount or 0),
",envelopeCoordEntries=",tostring(model.__cbeEnvelopeCoordEntries or 0),
",singleEnvelopeCoord=",tostring(model.__cbeSingleEnvelopeCoord or 0),
",singleEnvelopeNoCoord=",tostring(model.__cbeSingleEnvelopeNoCoord or 0),
",inverseBindMissing=",tostring(model.__cbeInverseBindMissing or 0),
",placeholderGroupsRemoved=",tostring(model.__cbePlaceholderGroupsRemoved or 0),
",placeholderVertsRemoved=",tostring(model.__cbePlaceholderVertsRemoved or 0),",\n",
"retailWazaOwnerBound=",retailBoundLua(rb),",\n",
"sourceNormalization=",sourceNormalizationLua(model.__cbeSourceNormalization),",\n",
"bounds={min={",num(b.min[1]),",",num(b.min[2]),",",num(b.min[3]),
"},max={",num(b.max[1]),",",num(b.max[2]),",",num(b.max[3]),
"},center={",num(b.center[1]),",",num(b.center[2]),",",num(b.center[3]),"}},\n",
"joints=",jointBlockLua(body.page.joints),",\n",
"bodyPack={path=",q(body.path),",compression=",q(body.compression),",rawBytes=",tostring(body.rawBytes),",storedBytes=",tostring(body.storedBytes),"},\n",
"groups={\n",
}
table.insert(out,3,"runtimeMeshVersion=1,stamp="..q(runtimeStamp or "")..",\n")
for gi,g in ipairs(model.groups) do
out[#out+1]="{material="..q("pkx_group_"..gi)
local tp=texturePaths[gi]
if tp then out[#out+1]=",texture={path="..q(tp.path)..",w="..tp.w..",h="..tp.h..",wrapS="..tostring(tp.wrapS or 0)..",wrapT="..tostring(tp.wrapT or 0)..",offset="..tp.offset.."}" end
local d=g.diffuse or {1,1,1}
local a=g.ambient or {1,1,1}
local sp=g.specular or {0,0,0}
out[#out+1]=",diffuse={"..num(d[1] or 1)..","..num(d[2] or 1)..","..num(d[3] or 1).."}"
out[#out+1]=",ambient={"..num(a[1] or 1)..","..num(a[2] or 1)..","..num(a[3] or 1).."}"
out[#out+1]=",specular={"..num(sp[1] or 0)..","..num(sp[2] or 0)..","..num(sp[3] or 0).."}"
out[#out+1]=",alpha="..num(g.alpha or 1)
out[#out+1]=",shininess="..num(g.shininess or 0)
out[#out+1]=",xlu="..tostring(g.xlu==true)..",noz="..tostring(g.noz==true)
out[#out+1]=",renderFlags="..tostring(g.renderFlags or 0)
out[#out+1]=",shadow="..tostring(g.shadow==true)..",effect="..tostring(g.effect==true)
out[#out+1]=",textureSlot="..tostring(g.textureSlot or -1)
local sourceTexture=g.texture
out[#out+1]=",textureColorMap="..tostring(sourceTexture and sourceTexture.colorMap or 5)
out[#out+1]=",textureAlphaMap="..tostring(sourceTexture and sourceTexture.alphaMap or 0)
out[#out+1]=",textureBlend="..num(sourceTexture and sourceTexture.blending or 1)
out[#out+1]=",textureIntensityAlpha="..tostring(sourceTexture and (sourceTexture.format==0 or sourceTexture.format==1) or false)
if g.sourceTextureAnimation then out[#out+1]=",sourceTextureAnimation="..materialTableLua(g.sourceTextureAnimation) end
local coordMode=sourceTexture and tonumber(sourceTexture.coordinateMode) or 0
out[#out+1]=",textureCoordMode="..tostring(coordMode or 0)
out[#out+1]=",textureTexgen="..tostring(sourceTexture and tonumber(sourceTexture.texgen) or 0)
if coordMode==1 and HSD and type(HSD.reflectionTextureMatrix)=="function" then
out[#out+1]=",reflectionTexMtx="..mat4Lua(HSD.reflectionTextureMatrix(sourceTexture))
end
local range=body.page.groups[gi]
out[#out+1]=",vertexStride="..tostring(STRIDE)..",vertexCount="..range.vertexCount..",indexCount="..range.indexCount
..",runtimeOffset="..range.offset..",runtimeBytes="..range.rawBytes.."},\n"
end
out[#out+1]="},\nactions={\n"
for _,key in ipairs(ACTION_ORDER) do
local a=actionRefs and actionRefs[key]
if a then
out[#out+1]="["..q(key).."]={clip="..tostring(a.clip or -1)..",duration="..num(a.duration or 0)
if a.alias then out[#out+1]=",alias="..q(a.alias)
elseif a.path then out[#out+1]=",path="..q(a.path) end
out[#out+1]="},\n"
end
end
out[#out+1]="}}\n"
return table.concat(out)
end

local function write(mod,path,data,generated)
if Persist and extractionContext().preserveExisting==true then
local _,why=Persist.preserve(mod,"pokemon",path,data)
assert(why==nil,why)
end

local ok,err
if GeneratedAssets and type(GeneratedAssets.write)=="function" then
ok,err=GeneratedAssets.write(path,data)
else ok,err=mod.cache:write(path,data) end
assert(ok,err or ("cache write failed: "..path))
if generated then generated[#generated+1]=path end
end

local ACTION_PACK_VERSION=1
local ACTION_PACK_GUARD_VERSION=3
local function numberListLua(values)
local out={"{"}
for i=1,#(values or {}) do out[#out+1]=num(values[i]);out[#out+1]="," end
out[#out+1]="}";return table.concat(out)
end
local function actionPackTag(key)
return tostring(key or "action"):gsub("[^%w_%-]","_")
end
local function packedGroupLua(g)
return "g("..g.offset..","..g.rawBytes..","..g.vertexCount..","..g.indexCount..")"
end
local function packedGroupsLua(groups,floorSlots)
local out={"{_packedActionVersion="..ACTION_PACK_VERSION..",_poseGuardVersion="..ACTION_PACK_GUARD_VERSION
..",_floorMinYSlots="..numberListLua(floorSlots)..","}
for _,g in ipairs(groups or {}) do out[#out+1]=packedGroupLua(g).."," end
out[#out+1]="}";return table.concat(out)
end
local function actionPackedPayloadLua(mod,cacheRoot,key,a,generated,written)
local pack=a.pages and a.pages.pack or a.page and a.page.pack
if not pack or pack.size<=0 then return nil,"compact action has no geometry" end
local raw=PosePack.bytes(pack);pack.chunks={}
local body,compression=PosePack.compress(raw)
local path=cacheRoot.."/actions/packed_v1/"..actionPackTag(key)..(compression=="raw" and ".f32" or ".f32z")
write(mod,path,body,generated);written[#written+1]=path
local function pageLua(page)
return ",validSlots="..validSlotsLua(page.validSlots)
..",joints="..jointBlockLua(page.joints)
..",groups="..packedGroupsLua(page.groups,page.floor)
end
local out={"-- Compact canonical native Pokemon action bank.\nlocal function g(o,b,n,i) return {binaryPath="..q(path)
..",compression="..q(compression)..",bundleRawBytes="..#raw..",bundleStoredBytes="..#body
..",offset=o,rawBytes=b,vertexCount=n,indexCount=i,vertexStride="..STRIDE.."} end\nreturn {packedActionVersion="..ACTION_PACK_VERSION
..",poseGuardVersion="..ACTION_PACK_GUARD_VERSION..",clip="..tostring(a.clip or -1)
..",duration="..num(a.duration or 0)}
if a.pages then
out[#out+1]=",dense=true,frameSpacing="..tostring(a.frameSpacing or 1)
..",totalIntervals="..tostring(a.totalIntervals or 0)..",pages={\n"
for _,page in ipairs(a.pages) do
out[#out+1]="{startPhase="..num(page.startPhase or 0)..",endPhase="..num(page.endPhase or 1)
..",morphFrames="..tostring(page.morphFrames or 0)..pageLua(page).."},\n"
end
out[#out+1]="}"
else
out[#out+1]=",frameSpacing="..tostring(a.frameSpacing or 1)
..",morphFrames="..tostring(a.morphFrames or 0)..pageLua(a.page)
end
out[#out+1]="}\n"
return table.concat(out)
end

function P.cachePath(dex,variant) return Dex.cacheRoot(dex,variant).."/model_cache.lua" end
function P.revPath(dex,variant) return Dex.cacheRoot(dex,variant).."/rev.txt" end
function P.materialTexgenPath(dex,variant) return Dex.cacheRoot(dex,variant).."/material_texgen_v1.complete" end

local function stampOptions(opts)
opts=opts or {}
return {
skinFix=opts.skinFix~=false,
renderPassFilter=opts.renderPassFilter~=false,
decodeMode=tostring(opts.decodeMode or "auto"),
}
end

function P.stamp(opts)
local o=stampOptions(opts)
return ("pkx-extractor=%d\nstride=%d\nmorphSlots=%d\nskinFix=%s\nrenderPassFilter=%s\ndecodeMode=%s\n")
:format(P.revision,STRIDE,MORPH_SLOTS,tostring(o.skinFix),tostring(o.renderPassFilter),o.decodeMode)
end

local CACHE_COMPAT_REVISIONS={[39]=true}
local function stampForRevision(revision,opts)
local o=stampOptions(opts)
return ("pkx-extractor=%d\nstride=%d\nmorphSlots=%d\nskinFix=%s\nrenderPassFilter=%s\ndecodeMode=%s\n")
:format(revision,STRIDE,MORPH_SLOTS,tostring(o.skinFix),tostring(o.renderPassFilter),o.decodeMode)
end
function P.isCompatibleStamp(raw,opts)
if type(raw)~="string" then return false end
for revision in pairs(CACHE_COMPAT_REVISIONS) do
if raw==stampForRevision(revision,opts) then return true,revision end
end
return false
end

function P.isCached(mod,dex,opts)
if not (mod.cache and mod.cache.info) then return false end
local identity=Dex.sourceIdentity and Dex.sourceIdentity(dex,opts and opts.variant)
if identity then
local ok,raw=pcall(mod.cache.read,mod.cache,Dex.sourceIdentityPath(dex,opts and opts.variant))
if not ok or raw~=identity then return false end
end
local info=mod.cache:info(P.cachePath(dex,opts and opts.variant))
if not (type(info)=="table" and (info.type==nil or info.type=="file")) then return false end

local ok,raw=pcall(mod.cache.read,mod.cache,P.revPath(dex,opts and opts.variant))
return ok and P.isCompatibleStamp(raw,opts)==true
end

P.MANIFEST="cache/pokemon/manifest.lua"
P.MANIFEST_SHARD_SIZE=32
local MANIFEST_SHARD_COUNT=math.ceil((tonumber(Dex and Dex.speciesCount) or 386)/P.MANIFEST_SHARD_SIZE)
local manifestMemo=setmetatable({}, {__mode="k"})
local manifestStats={reads=0,parses=0,memoHits=0,writes=0,serializedEntries=0}

local function manifestShardIndex(dex)
dex=tonumber(dex)
if not dex or dex<1 then return nil end
return math.floor((dex-1)/P.MANIFEST_SHARD_SIZE)+1
end
function P.manifestShardPath(dexOrIndex,isIndex)
local index=isIndex and tonumber(dexOrIndex) or manifestShardIndex(dexOrIndex)
if not index or index<1 then return nil end
return ("cache/pokemon/manifest_v2/%02d.lua"):format(math.floor(index))
end
local function memoBucket(mod)
local token=mod and mod.cache
if token==nil then return nil end
local bucket=manifestMemo[token]
if not bucket then bucket={};manifestMemo[token]=bucket end
return bucket
end
local function readManifestPath(mod,path,memoKey,force)
local bucket=memoBucket(mod)
if not force and bucket and bucket[memoKey]~=nil then
manifestStats.memoHits=manifestStats.memoHits+1
return bucket[memoKey]
end
manifestStats.reads=manifestStats.reads+1
local ok,raw=pcall(mod.cache.read,mod.cache,path)
if not ok or type(raw)~="string" then
local empty={};if bucket then bucket[memoKey]=empty end;return empty
end
local chunk=load(raw,"@generated/"..path)
if not chunk then
local empty={};if bucket then bucket[memoKey]=empty end;return empty
end
manifestStats.parses=manifestStats.parses+1
local okRun,value=pcall(chunk)
if not okRun or type(value)~="table" then value={} end
if bucket then bucket[memoKey]=value end
return value
end
local function readLegacyManifest(mod,force)
return readManifestPath(mod,P.MANIFEST,"legacy",force)
end
local function readManifestShard(mod,index,force)
return readManifestPath(mod,P.manifestShardPath(index,true),"shard:"..tostring(index),force)
end
local function appendManifestPaths(out,seen,list)
for _,entry in ipairs(list or {}) do
if type(entry)=="table" then
for _,path in ipairs(entry.paths or {}) do
if type(path)=="string" and path~="" and not seen[path] then seen[path]=true;out[#out+1]=path end
end
end
end
end

function P.manifestPaths(mod)

local out,seen={},{}
appendManifestPaths(out,seen,readLegacyManifest(mod,true))
for index=1,MANIFEST_SHARD_COUNT do
appendManifestPaths(out,seen,readManifestShard(mod,index,true))
local shard=P.manifestShardPath(index,true)
if shard and not seen[shard] then seen[shard]=true;out[#out+1]=shard end
end
if not seen[P.MANIFEST] then out[#out+1]=P.MANIFEST end
return out
end

function P.invalidateManifestMemo(mod)
if mod and mod.cache then manifestMemo[mod.cache]=nil
else manifestMemo=setmetatable({}, {__mode="k"}) end
return true
end

local function recordManifest(mod,dex,stem,paths,variant,mergeExisting)
if P.manifestSink then
P.manifestSink({dex=dex,stem=stem,paths=paths,variant=variant,merge=mergeExisting});return true
end
local cacheKey=Dex.modelKey(dex,variant)
local index=manifestShardIndex(dex)
if not index or index>MANIFEST_SHARD_COUNT then return false,"invalid manifest dex" end
local list=readManifestShard(mod,index,false)
local replaced=false
local stalePaths=nil
for i,entry in ipairs(list) do
if type(entry)=="table" and Dex.modelKey(entry.dex,entry.variant)==cacheKey then
if mergeExisting then
local merged,seen={},{}
for _,path in ipairs(entry.paths or {}) do if type(path)=="string" and path~="" and not seen[path] then seen[path]=true;merged[#merged+1]=path end end
for _,path in ipairs(paths or {}) do if type(path)=="string" and path~="" and not seen[path] then seen[path]=true;merged[#merged+1]=path end end
list[i]={dex=dex,variant=variant,stem=stem or entry.stem,paths=merged}
else
stalePaths={};for _,path in ipairs(entry.paths or {}) do stalePaths[#stalePaths+1]=path end
list[i]={dex=dex,variant=variant,stem=stem,paths=paths}
end
replaced=true;break
end
end
if not replaced then list[#list+1]={dex=dex,variant=variant,stem=stem,paths=paths} end
local out={"-- Generated. Sharded lazy Colosseum Pokemon cache manifest.\nreturn {\n"}
for _,entry in ipairs(list) do
out[#out+1]=("{dex=%d,variant=%s,stem=%s,paths={"):format(tonumber(entry.dex) or 0,q(entry.variant or "normal"),q(entry.stem))
for _,path in ipairs(entry.paths or {}) do out[#out+1]=q(path).."," end
out[#out+1]="}},\n"
end
out[#out+1]="}\n"
local body=table.concat(out)
manifestStats.writes=manifestStats.writes+1
manifestStats.serializedEntries=manifestStats.serializedEntries+#list
local ok,written=pcall(mod.cache.write,mod.cache,P.manifestShardPath(index,true),body)
if not ok or written==false then
local bucket=memoBucket(mod);if bucket then bucket["shard:"..tostring(index)]=nil end
return false,tostring(written)
end

if stalePaths and GeneratedAssets and type(GeneratedAssets.delete)=="function" then
local keep={};for _,path in ipairs(paths or {}) do keep[path]=true end
for _,path in ipairs(stalePaths) do
if type(path)=="string" and path~="" and not keep[path] then pcall(GeneratedAssets.delete,path) end
end
end
return true
end

P.recordManifest=recordManifest
local function commitSelectiveActions(mod,dex,variant,stem,cacheRoot,actions,wantedActions,stamp,generated,trail)
local requested={}
for _,key in ipairs(ACTION_ORDER) do
local wanted=wantedActions and wantedActions[key]
if wanted==true or type(wanted)=="table" then requested[#requested+1]=key end
end
if #requested==0 then return {ready=true,actions={},paths={}} end
for _,key in ipairs(requested) do
if type(actions and actions[key])~="table" then return nil,"source action unavailable: "..tostring(key) end
end

local written,refs,runtimePaths={},{},{}
for _,key in ipairs(requested) do
local a=actions[key]
local ref={clip=a.clip,duration=a.duration}
if a.alias then
ref.alias=a.alias
else
local path=(cacheRoot.."/actions/%s.lua"):format(key)
local payload,packWhy=actionPackedPayloadLua(mod,cacheRoot,key,a,generated,written)
if not payload then return nil,"compact action pack failed: "..tostring(packWhy) end
write(mod,path,payload,generated)
ref.path=path;written[#written+1]=path
end

local descriptor=selectiveActionRefPathFromRoot(cacheRoot,key)
write(mod,descriptor,selectiveActionRefLua(ref,stamp),generated)
written[#written+1]=descriptor;refs[key]=ref
end
for _,path in ipairs(runtimePaths) do written[#written+1]=path end
local ok,why=recordManifest(mod,dex,stem,written,variant,true)
if not ok then return nil,"selective action manifest update failed: "..tostring(why) end
return {ready=true,actions=refs,paths=written,count=#requested}
end

local function extractSpeciesImpl(mod,disc,dex,opts)
opts=opts or {}
local variant=Dex.variant(dex,opts.variant)
dex=Dex.number(dex)
if not dex then return nil,"invalid species" end
local cacheKey=Dex.modelKey(dex,variant)
local cacheRoot=Dex.cacheRoot(cacheKey)
local targetHeight=tonumber(opts.targetHeight) or 16.0
local progress=function(label,current,total)
if opts.progress then opts.progress(label,current,total) end
checkpoint(label)
end
local generated=opts.generated
local currentSkinFix=opts.skinFix~=false
local currentRenderPassFilter=opts.renderPassFilter~=false

local selectiveActions=opts.selectiveActions==true and type(opts.wantedActions)=="table"
-- A cold required model needs a body plus its concrete action plan, not every
-- source animation. Store it under the existing bounded/storage contract so
-- later moves can add exact actions without invalidating the base or caches.
local requiredActions=opts.actionProfile=="required" and type(opts.wantedActions)=="table"
local actionProfile=selectiveActions and "selective" or ((opts.actionProfile=="storage" or requiredActions) and "storage" or "full")
local wantedActions=(selectiveActions or requiredActions) and opts.wantedActions or (actionProfile=="storage" and {idle=true} or nil)

pcall(function()
mod.cache:write("cache/pokemon/_last_attempt.txt",
("dex=%s skinFix=%s renderPassFilter=%s decodeMode=%s time=%s\n")
:format(tostring(dex),tostring(currentSkinFix),tostring(currentRenderPassFilter),
tostring(opts.decodeMode or "auto"),tostring(os.time and os.time() or "?")))
end)

local archiveName,stem=Dex.archive(dex,variant,opts.unownForm)
if not archiveName then return nil,("dex %s has no Colosseum asset"):format(tostring(dex)) end

local trail={("pkx %s dex=%s archive=%s"):format(safe(stem),tostring(dex),safe(archiveName))}

local file=disc:file(archiveName)
if not file then return nil,("source archive missing: "..archiveName) end
local okArc,arc=pcall(FSYS.open,disc,file)
if not okArc then return nil,("FSYS open failed for %s: %s"):format(archiveName,safe(arc)) end

local members=arc:list()
if #members==0 then return nil,("archive %s has no members"):format(archiveName) end

local entry=members[1]
local typed=arc:modelEntries()
if #typed>0 then entry=typed[1] end
trail[#trail+1]=("member %s type=0x%02X bytes=%d"):format(safe(entry.name),entry.fileType or 0,entry.storedSize or 0)

progress(("POKEMON %s DECOMPRESS"):format(stem:upper()),0,1)
local okBlob,blob=pcall(arc.extract,arc,entry,{
maxOutput=48*1024*1024,
checkpoint=opts.checkpoint or opts.progress,
progress=function(done,total)
local pct=(tonumber(total) or 0)>0 and math.floor((tonumber(done) or 0)*100/total) or 0
progress(("POKEMON %s DECOMPRESS %d%%"):format(stem:upper(),pct),0,1)
end,
})
if not okBlob or type(blob)~="string" then
return nil,("LZSS extract failed for %s: %s"):format(archiveName,safe(blob))
end
trail[#trail+1]=("decompressed bytes=%d"):format(#blob)

progress(("POKEMON %s CLIPS"):format(stem:upper()),0,1)
local decodeMode=tostring(opts.decodeMode or "auto")
trail[#trail+1]="decode mode: "..decodeMode
trail[#trail+1]="skin fix: "..(currentSkinFix and "on (native IBM + owner-coordinate envelope matrices)" or "off (legacy raw-world envelope path)")
trail[#trail+1]="source render-pass filter: "..(currentRenderPassFilter and "on (skip JOBJ geometry the Colosseum renderer never submits)" or "off (diagnostic legacy draw-all)")
local metadata=nil
if PKXMetadata and type(PKXMetadata.parse)=="function" then
local okMeta,value=pcall(PKXMetadata.parse,blob)
if okMeta and type(value)=="table" then metadata=value
else trail[#trail+1]="PKX metadata parse failed: "..safe(value) end
end
local idleSlot=metadata and metadata.slots and metadata.slots.idle
local sourceIdle=idleSlot and idleSlot.active~=false and tonumber(idleSlot.animationIndex)
local clip,clipCount,clipNote,sourceInfo
if sourceIdle and sourceIdle>=0 then
local ref=decodeBest(blob,sourceIdle,0,false,nil,nil,decodeMode)
if ref then
sourceInfo=HSD.nativeAnimationInfo(ref,sourceIdle)
clipCount=ref.stats and tonumber(ref.stats.nativeClipCount) or 0
if sourceInfo and (clipCount==0 or sourceIdle<clipCount) then
clip=sourceIdle
trail[#trail+1]=("PKX authoritative idle: clip %d / %.3fs / %.3f source frames")
:format(clip,tonumber(idleSlot.duration) or 0,tonumber(sourceInfo.endFrame) or 0)
end
end
end
local trustedIdle=clip~=nil
if not trustedIdle then
clip,clipCount,clipNote=chooseIdleClip(blob,targetHeight,trail,decodeMode)
end
if clipNote then trail[#trail+1]="note: "..clipNote end
clip=clip or 0

progress(("POKEMON %s DECODE"):format(stem:upper()),0,1)
local attachedOverride=nil
local base,decodePath,_,decodeErr=decodeBest(blob,clip,0,true,trail,"final",decodeMode)
if not base then
return nil,("HSD decode failed for %s: %s"):format(archiveName,safe(decodeErr))
end

local pre=boundsReport(base)
if pre then
trail[#trail+1]=("pre-normalize height raw=%.4f trimmed=%.4f ratio=%.2f | width raw=%.4f trimmed=%.4f ratio=%.2f | verts=%d")
:format(pre.rawH,pre.trimH,pre.heightRatio,pre.rawW,pre.trimW,pre.widthRatio,pre.count)
if pre.heightRatio>1.6 or pre.widthRatio>1.6 then
trail[#trail+1]="WARNING: outlier vertices detected. A few strays are inflating the bounding box, "
.."which shrinks the visible body when the model is normalized. Likely an envelope/bind transform "
.."issue on skinned POBJs rather than missing geometry."
end
end

local transform=measure(base,targetHeight)
local retailOwnerBound,retailOwnerBoundWhy=retailWazaOwnerBound(base,metadata,transform)
if retailOwnerBound then
trail[#trail+1]=("retail Waza owner bound: exact frame-0 animation %d (%s)")
:format(retailOwnerBound.animationIndex,retailOwnerBound.selector)
else
trail[#trail+1]="retail Waza owner bound blocked: "..safe(retailOwnerBoundWhy)
end
applyTransform(base,transform)

local bindRef=not trustedIdle and decodeBest(blob,0,0,true,nil,nil,decodeMode) or nil
local bindVerts=bindRef and tonumber(bindRef.vertexCount) or 0
local poseVerts=tonumber(base.vertexCount) or 0
local finalDrift=nil
if clip>0 and bindRef then
applyTransform(bindRef,transform)
finalDrift=motionRatio(bindRef,base,targetHeight)
end
local lostGeometry=(clip>0 and bindVerts>0 and poseVerts<bindVerts*0.995)
local incoherent=(finalDrift~=nil and finalDrift>POSE_COHERENCE_MAX)
if clip>0 and (lostGeometry or incoherent) then
trail[#trail+1]=("FALLBACK TO BIND POSE: clip %d %s. Cached static and correctly "
.."assembled instead of animated and scattered.")
:format(clip,lostGeometry
and ("decoded %d verts vs %d at bind"):format(poseVerts,bindVerts)
or ("drifts %.3f from bind, past the %.2f limit"):format(finalDrift,POSE_COHERENCE_MAX))
base=bindRef
decodePath=(decodePath or "?").."/bind-fallback"
clip=0
attachedOverride=0
end
base.__cbeRetailWazaOwnerBound=retailOwnerBound

base.__cbeSourceNormalization={s=transform.s,cx=transform.cx,cy=transform.cy,cz=transform.cz,
rawHeight=pre and pre.rawH or (transform.s>0 and targetHeight/transform.s or nil)}
if V.PokemonMaterial then
for _,g in ipairs(base.groups or {}) do
local baked,why=V.PokemonMaterial.bakeTexture(g.texture)
if baked then trail[#trail+1]="source static texture TEV baked";textureSignatures[g.texture]=nil
elseif why then trail[#trail+1]="source texture TEV: "..why end
end
end
if HSD.textureAnimations then
local animations,why=HSD.textureAnimations(base)
for gi,anim in pairs(animations or {}) do base.groups[gi].sourceTextureAnimation=anim end
if why then trail[#trail+1]="material animation: "..tostring(why) end
end
base.__cbeDrift=finalDrift or 0
trail[#trail+1]=("decoded via %s: vertices=%d groups=%d")
:format(tostring(decodePath),base.vertexCount or 0,#(base.groups or {}))

local plan=materialPlan(base)
local pose=poseSource(blob,base,decodeMode)
local rest=pose(clip,0,transform)
if not (rest and poseMatchesRows(base,rest)) then
trail[#trail+1]="flat pose sampler disagrees with the decoded body; sampling through the full decoder"
base.posePlan=nil
pose=poseSource(blob,base,decodeMode)
rest=pose(clip,0,transform)
if not (rest and poseMatchesRows(base,rest)) then return nil,"pose sampling unavailable for "..archiveName end
end
local actions=extractActionBanks(pose,base,rest,plan,transform,metadata,clipCount or 0,trail,wantedActions)
trail[#trail+1]="action extraction profile: "..actionProfile

local spacing=trustedIdle and actionSpacing(idleSlot.duration,sourceInfo.endFrame)
or math.max(1,math.floor(tonumber(opts.frameSpacing) or 4))
base.__cbeIdleDuration=trustedIdle and tonumber(idleSlot.duration) or 0
if base.__cbeIdleDuration<=0 and trustedIdle then
base.__cbeIdleDuration=(tonumber(sourceInfo.endFrame) or 0)/30
end
local attached=0
local restPoses={[0]=rest}
if attachedOverride==0 then clip=0 end
if attachedOverride~=0 and (trustedIdle or clip>0) then
progress(("POKEMON %s FRAMES"):format(stem:upper()),0,1)
attached=attachFrames(pose,restPoses,rest,clip,transform,spacing,trail,"idle")
trail[#trail+1]=("authored frames attached=%d/%d spacing=%.3f"):format(attached,MORPH_SLOTS,spacing)
else
trail[#trail+1]="static: no authored clip selected"
end

base.__cbeDecodePath=decodePath

local st=base.stats or {}
base.__cbeEnvBlends=tonumber(st.envelopeBlends) or 0
base.__cbeEnvPobjs=tonumber(st.envelopePobjs) or 0
base.__cbeEnvBlendsMulti=tonumber(st.envelopeBlendsMulti) or 0
base.__cbeSkinFix=currentSkinFix
base.__cbeHidden=tonumber(st.hiddenJobjs) or 0
base.__cbeQuat=tonumber(st.quatJobjs) or 0
trail[#trail+1]=("envelopes: %d matrices (%d multi-bone) across %d enveloped meshes")
:format(base.__cbeEnvBlends,base.__cbeEnvBlendsMulti,base.__cbeEnvPobjs)

base.__cbeJointCount=tonumber(st.jointCount) or 0
base.__cbeJointScaleMin=tonumber(st.jointScaleMin) or 0
base.__cbeJointScaleMedian=tonumber(st.jointScaleMedian) or 0
base.__cbeJointScaleMax=tonumber(st.jointScaleMax) or 0
base.__cbeJointScaleOutliers=tonumber(st.jointScaleOutliers) or 0
trail[#trail+1]=("joint world scale: %d contributing joints, min=%.4f median=%.4f max=%.4f, %d outlier(s) >=10x off median")
:format(base.__cbeJointCount,base.__cbeJointScaleMin,base.__cbeJointScaleMedian,base.__cbeJointScaleMax,base.__cbeJointScaleOutliers)

base.__cbeRenderPassFilter=currentRenderPassFilter
base.__cbeNonRenderJobjs=tonumber(st.nonRenderJobjs) or 0
base.__cbeNonRenderDobjs=tonumber(st.nonRenderDobjs) or 0
base.__cbeShadowDobjs=tonumber(st.shadowDobjs) or 0
base.__cbeSemanticRootsOnly=base.semanticRootsOnly==true
base.__cbeSemanticRootCount=tonumber(base.semanticRootCount) or 0
base.__cbeEnvelopeCoordEntries=tonumber(st.envelopeCoordEntries) or 0
base.__cbeSingleEnvelopeCoord=tonumber(st.singleEnvelopeCoord) or 0
base.__cbeSingleEnvelopeNoCoord=tonumber(st.singleEnvelopeNoCoord) or 0
base.__cbeInverseBindMissing=tonumber(st.inverseBindMissing) or 0
trail[#trail+1]=("source visibility: %d non-render JOBJ(s) + %d DOBJ pass mismatch(es) skipped; %d shadow-pass DOBJ(s) quarantined")
:format(base.__cbeNonRenderJobjs,base.__cbeNonRenderDobjs,base.__cbeShadowDobjs)
trail[#trail+1]=("root selection: %s (%d semantic model-set root%s)")
:format(base.__cbeSemanticRootsOnly and "scene-modelset-only" or "scene-union/legacy",
base.__cbeSemanticRootCount,base.__cbeSemanticRootCount==1 and "" or "s")
trail[#trail+1]=("envelope coord: %d palette entries use owner coord; single-bone coord=%d no-coord=%d; missing IBM fallbacks=%d")
:format(base.__cbeEnvelopeCoordEntries,base.__cbeSingleEnvelopeCoord,base.__cbeSingleEnvelopeNoCoord,base.__cbeInverseBindMissing)
if pre then base.__cbeHeightRatio=pre.heightRatio;base.__cbeWidthRatio=pre.widthRatio end

base.__cbePlaceholderGroupsRemoved=tonumber(st.placeholderGroupsRemoved) or 0
base.__cbePlaceholderVertsRemoved=tonumber(st.placeholderVertsRemoved) or 0

base.groups=plan

if selectiveActions then
local stamp=P.stamp({skinFix=currentSkinFix,renderPassFilter=currentRenderPassFilter,decodeMode=decodeMode})
local committed,commitWhy=commitSelectiveActions(mod,dex,variant,stem,cacheRoot,actions,wantedActions,stamp,generated,trail)
if not committed then return nil,commitWhy end
pcall(function()
mod.cache:write("cache/pokemon/_last_attempt.txt",
("dex=%s skinFix=%s renderPassFilter=%s decodeMode=%s time=%s SELECTIVE COMPLETED actions=%d\n")
:format(tostring(dex),tostring(currentSkinFix),tostring(currentRenderPassFilter),
tostring(opts.decodeMode or "auto"),tostring(os.time and os.time() or "?"),tonumber(committed.count) or 0))
end)
progress(("POKEMON %s ACTIONS READY"):format(stem:upper()),1,1)
return {dex=dex,stem=stem,archive=archiveName,selective=true,nativeActions=committed.count,
actions=committed.actions,paths=committed.paths,actionProfile="selective",trail=trail}
end

local texturePaths,textureMap={},{}
local bodyPack=PosePack.new()
local bodyPage=packPoses(bodyPack,plan,restPoses)
local bodyPath=cacheRoot.."/runtime_mesh_v1/body.pack"
for gi,g in ipairs(base.groups) do
if g.texture then
local sig=signature(g.texture)
local tp=textureMap[sig]
if not tp then
tp={path=bodyPath,offset=PosePack.append(bodyPack,g.texture.rgba),w=g.texture.w,h=g.texture.h}
textureMap[sig]=tp
end

texturePaths[gi]={path=tp.path,offset=tp.offset,w=tp.w,h=tp.h,wrapS=g.texture.wrapS or 0,wrapT=g.texture.wrapT or 0}
end
end

for gi,g in ipairs(base.groups or {}) do
local d=g.diffuse or {1,1,1}
trail[#trail+1]=("  group %d: %d verts%s slot=%d diffuse=%.3f,%.3f,%.3f alpha=%.3f flags=0x%08X%s%s")
:format(gi,g.vertexCount or 0,
g.texture and (" tex %dx%d"):format(g.texture.w or 0,g.texture.h or 0) or " (untextured)",
g.textureSlot or -1,d[1] or 1,d[2] or 1,d[3] or 1,g.alpha or 1,g.renderFlags or 0,
g.shadow and " SHADOW" or "",g.effect and " EFFECT" or "")
end

local sourceName=archiveName.." :: "..tostring(entry.name)
local cachePath=P.cachePath(cacheKey)
local diagPath=cacheRoot.."/extract.txt"

local stamp=P.stamp({skinFix=currentSkinFix,renderPassFilter=currentRenderPassFilter,decodeMode=decodeMode})
local actionRefs,actionPaths={},{}
local runtimePaths={}
for _,key in ipairs(ACTION_ORDER) do
local a=actions and actions[key]
if a then
if a.alias then
actionRefs[key]={alias=a.alias,clip=a.clip,duration=a.duration}
else
local path=(cacheRoot.."/actions/%s.lua"):format(key)
local payload,packWhy=actionPackedPayloadLua(mod,cacheRoot,key,a,generated,actionPaths)
if not payload then return nil,"compact action pack failed: "..tostring(packWhy) end
write(mod,path,payload,generated)
actionRefs[key]={path=path,clip=a.clip,duration=a.duration}
actionPaths[#actionPaths+1]=path
end

end
end

if actionProfile=="full" then
local compactMarker=cacheRoot.."/actions/compact_v1.complete"
write(mod,compactMarker,"pokemon-action-pack=1\npose-guard=3\n",generated)
actionPaths[#actionPaths+1]=compactMarker
end

local metadataPath=cacheRoot.."/metadata_v1.lua"
local metadataLua=metadataCacheLua(metadata)
if metadataLua then write(mod,metadataPath,metadataLua,generated) end
local bodyRaw=table.concat(bodyPack.chunks)
local bodyBytes,bodyCompression=PosePack.compress(bodyRaw)
write(mod,bodyPath,bodyBytes,generated);runtimePaths[#runtimePaths+1]=bodyPath
local bodyLua=cacheLua(stem,dex,base,texturePaths,clip,clipCount or 0,spacing,attached,sourceName,decodeMode,actionRefs,
{page=bodyPage,path=bodyPath,compression=bodyCompression,rawBytes=#bodyRaw,storedBytes=#bodyBytes},stamp,actionProfile)
local runtimeMeta=cacheRoot.."/runtime_mesh_v1/base.lua"
write(mod,runtimeMeta,bodyLua,generated);runtimePaths[#runtimePaths+1]=runtimeMeta
write(mod,cachePath,bodyLua,generated)
write(mod,diagPath,table.concat(trail,"\n").."\n",generated)

local materialTexgenPath=P.materialTexgenPath(cacheKey)
write(mod,materialTexgenPath,"material-texgen=1\n",generated)

local identity=Dex.sourceIdentity and Dex.sourceIdentity(cacheKey)
local identityPath=identity and Dex.sourceIdentityPath(cacheKey)
if identityPath then write(mod,identityPath,identity,generated) end

local revPath=P.revPath(cacheKey)
write(mod,revPath,stamp,generated)

local written={cachePath,diagPath,revPath,materialTexgenPath}
if identityPath then written[#written+1]=identityPath end
for _,path in ipairs(runtimePaths) do written[#written+1]=path end
if metadataLua then written[#written+1]=metadataPath end
for _,path in ipairs(actionPaths) do written[#written+1]=path end
recordManifest(mod,dex,stem,written,variant)

pcall(function()
mod.cache:write("cache/pokemon/_last_attempt.txt",
("dex=%s skinFix=%s renderPassFilter=%s decodeMode=%s time=%s COMPLETED\n")
:format(tostring(dex),tostring(currentSkinFix),tostring(currentRenderPassFilter),
tostring(opts.decodeMode or "auto"),tostring(os.time and os.time() or "?")))
end)

progress(("POKEMON %s READY"):format(stem:upper()),1,1)
return {
dex=dex,stem=stem,cache=cachePath,archive=archiveName,
vertices=base.vertexCount,groups=#base.groups,
clip=clip,clipCount=clipCount or 0,morphFrames=attached,
nativeActions=(function() local n=0;for _ in pairs(actions or {}) do n=n+1 end;return n end)(),
actionProfile=actionProfile,bounds=base.bounds,trail=trail,
}
end

function P.prefetch(mod,disc,list,progress,generated)
progress=progress or function() end
local done,failed={},{}
for i,dex in ipairs(list or {}) do
progress(("PREFETCH %d/%d"):format(i,#list),i-1,#list)
if P.isCached(mod,dex,{skinFix=true,renderPassFilter=true,decodeMode="auto"}) then
done[#done+1]=dex
else
local ok,err=P.extractSpecies(mod,disc,dex,{progress=progress,generated=generated})
if ok then done[#done+1]=dex else failed[#failed+1]={dex=dex,error=tostring(err)} end
end
end
return {cached=done,failed=failed,total=#(list or {})}
end

function P.extractSpecies(mod,disc,dex,opts)
opts=opts or {}
local key=contextKey();local previous=extractionContexts[key]

local preserveExisting=opts.preserveExisting~=false and Persist and Persist.has(mod,P.cachePath(dex,opts.variant)) or false
extractionContexts[key]={skinFix=opts.skinFix~=false,renderPassFilter=opts.renderPassFilter~=false,
checkpoint=opts.checkpoint or opts.progress,decodeSession={},preserveExisting=preserveExisting}
local ok,result,why=pcall(extractSpeciesImpl,mod,disc,dex,opts)
extractionContexts[key]=previous
if not ok then error(result,0) end
return result,why
end
function P.selectiveActionRefPath(dex,key,variant)
return selectiveActionRefPathFromRoot(Dex.cacheRoot(Dex.modelKey(dex,variant)),key)
end
function P.extractActions(mod,disc,dex,wantedActions,opts)
opts=opts or {}
local requested={}
for key,value in pairs(type(wantedActions)=="table" and wantedActions or {}) do
if value==true then requested[key]=true
elseif type(value)=="table" then
local candidates={};for _,name in ipairs(value) do if type(name)=="string" and name~="" then candidates[#candidates+1]=name end end
if #candidates>0 then requested[key]=candidates end
end
end
if next(requested)==nil then return {ready=true,actions={},paths={},selective=true,nativeActions=0} end
local selective={}
for k,v in pairs(opts) do selective[k]=v end
selective.selectiveActions=true;selective.wantedActions=requested
return P.extractSpecies(mod,disc,dex,selective)
end
return P
