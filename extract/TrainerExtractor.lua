local V=...
local HSD,FSYS=V.HSD,V.FSYS
local PosePack=V.PosePack
local ThrowSource=V.TrainerThrowSource
local T={}
local TARGETS={

{id="red",height=16.101305,scaleMul=1.62,playerScaleMul=1.00,pivotY=7.4,exactArchive="pkx_akami_m_a1.fsys",exactName="akami_m_a1.pkx"},
{id="leaf",height=15.735957,scaleMul=1.66,playerScaleMul=1.02,pivotY=7.3,exactArchive="pkx_akami_f_a1.fsys",exactName="akami_f_a1.pkx"},
{id="wes",height=17.406225,scaleMul=1.50,playerScaleMul=.93,pivotY=8.0,exactArchive="people_archive.fsys",exactName="ken_a1.dat",},

{id="brendan",height=16.86189,scaleMul=1.55,playerScaleMul=.96,pivotY=7.7,exactArchive="pkx_agb_m_a1.fsys",exactName="agb_m_a1.pkx"},
{id="may",height=16.25281,scaleMul=1.60,playerScaleMul=.99,pivotY=7.5,exactArchive="pkx_agb_f_a1.fsys",exactName="agb_f_a1.pkx"},
{id="cooltrainer_m",height=17.69574,scaleMul=1.47,pivotY=8.1,exactArchive="people_archive.fsys",exactName="traner_m_a1.dat"},
{id="cooltrainer_f",height=16.49731,scaleMul=1.58,pivotY=7.6,exactArchive="people_archive.fsys",exactName="traner_f_a1.dat"},
{id="dakim",height=34.61308,scaleMul=1.0,playerScaleMul=.62,pivotY=12.8,exactArchive="people_archive.fsys",exactName="battleyama_a1.dat"},
{id="nascour",height=22.98924,scaleMul=1.48,playerScaleMul=.92,pivotY=12.2,exactArchive="people_archive.fsys",exactName="boss999_a1.dat"},
{id="miror_b",height=26.78492,scaleMul=1.28,playerScaleMul=.80,pivotY=11.3,exactArchive="people_archive.fsys",exactName="boss555_a1.dat"},

{id="agent_m",exactArchive="people_archive.fsys",exactName="agent_m_a1.dat"},
{id="agent_f",exactArchive="people_archive.fsys",exactName="agent_f_a1.dat"},
{id="baba_a",exactArchive="people_archive.fsys",exactName="baba_a_a1.dat"},
{id="geinin",exactArchive="people_archive.fsys",exactName="geinin_a1.dat"},
{id="hunter_f",exactArchive="people_archive.fsys",exactName="hunter_f_a1.dat"},
{id="jiji_a",exactArchive="people_archive.fsys",exactName="jiji_a_a1.dat"},
{id="kenkyuin",exactArchive="people_archive.fsys",exactName="kenkyuin_a1.dat"},
{id="mania",exactArchive="people_archive.fsys",exactName="mania_a1.dat"},
{id="niku_m",exactArchive="people_archive.fsys",exactName="niku_m_a1.dat"},
{id="niku_f",exactArchive="people_archive.fsys",exactName="niku_f_a1.dat"},
{id="obo",exactArchive="people_archive.fsys",exactName="obo_a1.dat"},
{id="ojo",exactArchive="people_archive.fsys",exactName="ojo_a1.dat"},
{id="ojisan",exactArchive="people_archive.fsys",exactName="ojisan_a1.dat"},
{id="rider_m",exactArchive="people_archive.fsys",exactName="rider_m_a2.dat"},
{id="rider_f",exactArchive="people_archive.fsys",exactName="rider_f_a1.dat"},
{id="snach_zako",exactArchive="people_archive.fsys",exactName="snach_zako_a1.dat"},
{id="sport_m",exactArchive="people_archive.fsys",exactName="sport_m_a1.dat"},
{id="sport_f",exactArchive="people_archive.fsys",exactName="sport_f_a1.dat"},
{id="thief_m",exactArchive="people_archive.fsys",exactName="thief_m_a2.dat"},
{id="thief_f",exactArchive="people_archive.fsys",exactName="thief_f_a1.dat"},
{id="warugaki",exactArchive="people_archive.fsys",exactName="warugaki_a1.dat"},
{id="worker_m",exactArchive="people_archive.fsys",exactName="worker_m_a1.dat"},
}

local SOURCE_BATTLE_HEIGHT={agent_m=7.236,agent_f=7.242,baba_a=6.916,geinin=8.007,
hunter_f=6.997,jiji_a=5.728,kenkyuin=7.835,mania=7.827,niku_m=8.778,
niku_f=7.863,obo=6.038,ojo=6.016,ojisan=7.233,rider_m=7.597,
rider_f=7.603,snach_zako=6.551,sport_m=7.463,sport_f=6.990,
thief_m=6.840,thief_f=6.979,warugaki=5.937,worker_m=6.986}
for _,target in ipairs(TARGETS) do target.battleHeight=SOURCE_BATTLE_HEIGHT[target.id] or 6.90 end

-- What the disc's own battle rows call for. Every trainer has the same table: 1 throw, 2 give an order, 3 worry, 4 resolve,
-- 5 joy, 8 leap back, 10 despair. Only these two keep a clip somewhere else.
local ACTIONS={gesture=2,throw=2,sendout=2,opening=1,command=3,recall=3,brace=4,concern=4,approval=5,victory=9,reaction=6,frustration=6,defeat=6}
local OWN_ACTIONS={obo={command=4,recall=4,brace=3,concern=3},ojisan={victory=10}}
local function clipsOf(id)
local own=OWN_ACTIONS[id] or {}
return setmetatable({},{__index=function(_,role) return own[role] or ACTIONS[role] end})
end
local POSE_NAMES={"breath","look","gesture1","gesture2","gesture3","gesture4","gesture5",
"reaction1","reaction2","reaction3","reaction4","reaction5"}
local ROLE_ORDER={"idle","gesture","reaction","opening","throw","sendout","command","approval","brace","concern","frustration","defeat","recall","victory"}
local PHASES={.20,.36,.52,.68,.84}
local DECODE={textures=true,nativeScaleCompensation=true,nativeTrainerIK=true,sourceMaterialAnimation=true,
preserveVertexColors=true,sourceTextureState=true,honorRenderPass=true,skipShadowMaterials=true,
maxRoots=32,maxVertices=30000,maxDisplayOps=120000,maxJobjs=1536,maxDobjs=6144,maxPobjs=12288,
nativePose={clip=1,frame=0},semanticRootsOnly=true}

local function number(x) if x~=x or x==math.huge or x==-math.huge then return "0" end;return ("%.9g"):format(x) end
local function lua(v)
local t=type(v)
if t=="number" then return number(v) elseif t=="string" then return ("%q"):format(v) elseif t~="table" then return tostring(v) end
local out,keys={},{}
for _,x in ipairs(v) do out[#out+1]=lua(x) end
local listed=#out
for k in pairs(v) do if type(k)=="string" then keys[#keys+1]=k end end
table.sort(keys)
for _,k in ipairs(keys) do out[#out+1]=k.."="..lua(v[k]) end
assert(listed==#v,"sparse trainer table")
return "{"..table.concat(out,",").."}"
end
local function write(mod,path,data,generated)
local ok,err=mod.cache:write(path,data);assert(ok,err or ("cache write failed: "..path))
if generated then generated[#generated+1]=path end
end
local function signature(tex) return table.concat({tex.w,tex.h,tex.format,tex.rgba:sub(1,48)},":") end

local function transformFor(model,target)
local mn,mx=model.bounds.min,model.bounds.max
target.height=tonumber(target.height) or (mx[2]-mn[2])
target.pivotY=tonumber(target.pivotY) or target.height*.48
return {s=target.height/math.max(1e-6,mx[2]-mn[2]),cx=(mn[1]+mx[1])/2,cy=mn[2],cz=(mn[3]+mx[3])/2}
end

local function metricPlan(bind,height)
local plan={H=math.max(.001,height),minY=bind.bounds.min[2],bind=bind,weights={}}
for gi,g in ipairs(bind.groups) do
local w={};for i=1,#g.x do w[i]=0 end
for i=1,g.n do local p=g.pi[i];w[p]=w[p]+1 end
plan.weights[gi]=w
end
return plan
end
local function poseMetrics(plan,pose)
local H,minY=plan.H,plan.minY
local sum,upper,lower,head,n,nu,nl,nh=0,0,0,0,0,0,0,0
local left,right,nLeft,nRight=0,0,0,0
local torsoDy,torsoN,top=0,0,0
for gi,g in ipairs(plan.bind.groups) do
local s,weights=pose.groups[gi],plan.weights[gi]
local x,y,z,sx,sy,sz=g.x,g.y,g.z,s.x,s.y,s.z
for i=1,#x do
local w=weights[i]
if w>0 then
local dx,dy,dz=sx[i]-x[i],sy[i]-y[i],sz[i]-z[i]
local d2=dx*dx+dy*dy+dz*dz
if d2>top then top=d2 end
local yn=(y[i]-minY)/H
sum=sum+d2*w;n=n+w
if yn>=.32 then
upper=upper+d2*w;nu=nu+w
if x[i]<0 then left=left+d2*w;nLeft=nLeft+w else right=right+d2*w;nRight=nRight+w end
else lower=lower+d2*w;nl=nl+w end
if yn>=.72 then head=head+d2*w;nh=nh+w end
if yn>=.28 and yn<=.78 then torsoDy=torsoDy+dy*w;torsoN=torsoN+w end
end
end
end
if n<24 then return nil end
local function rms(v,c) return c>0 and math.sqrt(v/c)/H or 0 end
local m={overall=rms(sum,n),upper=rms(upper,nu),lower=rms(lower,nl),head=rms(head,nh),
left=rms(left,nLeft),right=rms(right,nRight),torsoDy=torsoN>0 and torsoDy/torsoN/H or 0,max=math.sqrt(top)/H}
m.asym=math.abs(m.left-m.right)
for _,v in pairs(m) do if v~=v or v==math.huge or v==-math.huge then return nil end end
return m.overall<=.78 and m.max<=1.85 and m or nil
end

local function choose(list,score,used)
local best,bestScore=nil,math.huge
for _,c in ipairs(list) do
if not (used and used[c]) then local s=score(c.metrics);if s<bestScore then best,bestScore=c,s end end
end
if best and used then used[best]=true end
return best
end
local function gestureScore(m,side)
local lead,off=math.max(m.left,m.right),math.min(m.left,m.right)
if side then lead=side<0 and m.left or m.right;off=side<0 and m.right or m.left end
return lead*1.95+m.asym*1.10+m.upper*.62-off*.42-m.lower*.22+m.overall*.12
end
local function reactionScore(m) return m.upper*.78+m.overall*.52+math.abs(m.torsoDy)*1.05+m.head*.22-m.lower*.38 end
local function best(row,score,side)
local top=-math.huge
for _,c in ipairs(row.samples) do top=math.max(top,score(c.metrics,side)) end
return top
end
local function nearest(samples,phase)
local pick,distance=nil,math.huge
for _,c in ipairs(samples) do local d=math.abs(c.phase-phase);if d<distance then pick,distance=c,d end end
return pick
end

local function selectPoses(model,target,sampler,transform,bind)
local plan=metricPlan(bind,target.height)
local excluded={};for _,clip in ipairs(target.excludedBattleClips or {}) do excluded[clip]=true end
local function samples(clip,phases)
local info=HSD.nativeAnimationInfo(model,clip)
local finish=info and tonumber(info.endFrame) or 0
local out={}
if finish>1 then
for _,phase in ipairs(phases) do
local pose=sampler.sample(clip,finish*phase,transform)
local metrics=pose and poseMetrics(plan,pose)
if metrics and metrics.overall>=.0012 then out[#out+1]={phase=phase,pose=pose,metrics=metrics} end
end
end
return out
end
local _,clipCount=HSD.nativeAnimationInfo(model,1)
clipCount=tonumber(clipCount) or 0
local idle=samples(1,{.16,.34,.52,.70,.88})
local actions,locomotion={},{}
for clip=2,math.min(math.max(1,clipCount-1),12) do
local list=samples(clip,PHASES)
if #list>=3 and not excluded[clip] then
local lower,upper,asym,head=0,0,0,0
for _,c in ipairs(list) do local m=c.metrics;lower=lower+m.lower;upper=upper+m.upper;asym=asym+m.asym;head=head+m.head end
local n=#list;lower,upper,asym,head=lower/n,upper/n,asym/n,head/n
local row={clip=clip,samples=list,gait=lower/math.max(.001,upper)}
if lower>.028 and lower>upper*1.55 and asym<.020 and head<lower*.82 then locomotion[#locomotion+1]=row
else actions[#actions+1]=row end
end
end
table.sort(locomotion,function(a,b) return a.gait<b.gait end)
for _,row in ipairs(locomotion) do if #actions>=2 then break end;actions[#actions+1]=row end

local used={}
local breath=choose(idle,function(m) return math.abs(m.overall-.018)+m.max*.025 end,used)
local look=choose(idle,function(m) return m.overall*.18+m.lower*.35-m.head*1.4 end,used)
breath=breath or look;look=look or breath

local side=tonumber(target.releaseSide)
local gesture,gestureTop,reaction,reactionTop=nil,-math.huge,nil,-math.huge
for _,row in ipairs(actions) do
local s=best(row,gestureScore,side);if s>gestureTop then gesture,gestureTop=row,s end
end
for _,row in ipairs(actions) do
local s=best(row,reactionScore)-((row==gesture and #actions>1) and .22 or 0)
if s>reactionTop then reaction,reactionTop=row,s end
end
local roles=clipsOf(target.id)
for _,pool in ipairs({actions,locomotion}) do
for _,row in ipairs(pool) do
if row.clip==roles.gesture then gesture=row end
if row.clip==roles.reaction then reaction=row end
end
end
local selected={breath=breath,look=look}
for i,phase in ipairs(PHASES) do
selected["gesture"..i]=gesture and nearest(gesture.samples,phase)
selected["reaction"..i]=reaction and nearest(reaction.samples,phase)
end
local poses={[0]=bind}
for i,name in ipairs(POSE_NAMES) do poses[i]=selected[name] and selected[name].pose end
return poses
end

local function selectReleaseJoint(model,target,poses)
local base=poses[0].jointPositions
local action=(poses[5] or poses[6] or poses[4] or poses[0]).jointPositions
local parents=model.jointParents or {}
local b=poses[0].bounds
local h=math.max(.001,b.max[2]-b.min[2])
local side=tonumber(target.releaseSide) or -1
local children={}
for _,parent in ipairs(parents) do children[parent]=(children[parent] or 0)+1 end
local pick,top=nil,-1e30
for i,p in ipairs(action) do
local r=base[i]
local sideX=side*(r[1]-b.center[1])/h
local height=(r[2]-b.min[2])/h
local leaf=#parents==#base and (children[i] or 0)==0
if sideX>.10 and height>.56 and height<.90 then
local dx,dy,dz=p[1]-r[1],p[2]-r[2],p[3]-r[3]
local score=sideX*7+math.sqrt(dx*dx+dy*dy+dz*dz)/h*1.25+(1-math.min(1,math.abs(height-.74)/.18))*.9+(leaf and 2.4 or 0)
if score>top then pick,top=i,score end
end
end
return pick,side,pick and top
end

local function settled(frames)
local first=frames[1]
for i=2,#frames do for k=1,6 do if frames[i][k]~=first[k] then return frames end end end
return {first}
end
local function materialFrames(model,clip,finish,count)
local first=HSD.nativeMaterialPose(model,clip,0)
if not (first and first.animated==true) then return nil end
local out={};for gi=1,#model.groups do out[gi]={} end
for fi=0,count-1 do
local pose=fi==0 and first or assert(HSD.nativeMaterialPose(model,clip,math.min(fi,finish)))
assert(#pose.groups==#model.groups,"native trainer material topology changed")
for gi,m in ipairs(pose.groups) do local d=m.diffuse;out[gi][fi+1]={d[1],d[2],d[3],m.alpha,m.ref0,m.ref1} end
end
for gi=1,#out do out[gi]=settled(out[gi]) end
return out
end

local function storePack(mod,path,pack,generated)
local raw=PosePack.bytes(pack)
local stored,compression=PosePack.compress(raw)
write(mod,path,stored,generated)
return {path=path,compression=compression,rawBytes=#raw,storedBytes=#stored}
end

T.clipsPath="cache/trainers/generic/clips_v2.lua"
-- Held poses breathe slowly enough to keep every other frame; a clip that beats faster keeps them all.
local function restful(rows,height)
for i=2,#rows-1,2 do
local before,here,after=rows[i-1],rows[i],rows[i+1]
for j,p in ipairs(here) do for k=1,3 do
if math.abs(p[k]-(before[j][k]+after[j][k])*.5)>height*.004 then return false end
end end
end
return true
end
local function loops(rows,height)
for j,p in ipairs(rows[1]) do for k=1,3 do if math.abs(p[k]-rows[#rows][j][k])>height*.02 then return false end end end
return true
end
local function writeTracks(mod,target,model,sampler,transform,sources,known,generated,checkpoint)
local throw=ThrowSource.trainers[target.id]
local throwPart,throwClip=throw and throw.partIndex,throw and throw.animationIndex
local roles=setmetatable({idle=1,throw=throwClip,sendout=throwClip},{__index=clipsOf(target.id)})
local out,encoded={"local r={}\n"},{}
for _,role in ipairs(ROLE_ORDER) do
local clip=roles[role]
local info=clip and HSD.nativeAnimationInfo(model,clip)
local finish=info and tonumber(info.endFrame)
if clip and encoded[clip] then out[#out+1]="r."..role.."=r."..encoded[clip].."\n"
elseif known and known[clip] then
encoded[clip]=role;out[#out+1]="r."..role.."="..lua(known[clip]).."\n"
elseif finish and finish>0 and finish<=1800 then
encoded[clip]=role
local count=math.ceil(finish)+1
local holdsBall=throwPart and clip==throwClip
local poses,rows={},{}
for fi=0,count-1 do
if checkpoint then checkpoint("Packing trainer animation") end
poses[fi+1]=assert(sampler.sample(clip,math.min(fi,finish),transform,{jointMatrices=holdsBall}))
rows[fi+1]=poses[fi+1].jointPositions
end
local loop=not holdsBall and loops(rows,target.height) or nil
local step=clip~=1 and loop and finish%2==0 and restful(rows,target.height) and 2 or 1
local frames,joints,matrices,jointCount={},{},{},#rows[1]
for gi=1,#sources do frames[gi]={} end
for fi=1,count,step do
local pose=poses[fi];local at=#joints+1
for gi,set in ipairs(sources) do frames[gi][at]=PosePack.track(set,pose,HSD) end
local flat={};for i,p in ipairs(pose.jointPositions) do flat[i*3-2],flat[i*3-1],flat[i*3]=p[1],p[2],p[3] end
joints[at]=PosePack.floats(flat,jointCount*3)
if holdsBall then matrices[at]=PosePack.floats(assert(pose.jointMatrices[throwPart+1],"trainer throw joint unavailable"),12) end
end
local pack=PosePack.new()
local row={clip=clip,endFrame=finish/step,count=#joints,fps=30/step,loop=loop,groups={},materials=materialFrames(model,clip,finish,count)}
if step>1 and row.materials then
for gi,list in ipairs(row.materials) do if #list>1 then local kept={};for i=1,#list,step do kept[#kept+1]=list[i] end;row.materials[gi]=kept end end
end
for gi,set in ipairs(sources) do row.groups[gi]={offset=PosePack.append(pack,table.concat(frames[gi])),vertices=set.vertexCount} end
row.jointOffset=PosePack.append(pack,table.concat(joints));row.jointCount=jointCount
if holdsBall then
row.throwPart={partIndex=throwPart,selector=ThrowSource.waza.model.attachmentSelector,offset=PosePack.append(pack,table.concat(matrices))}
end
row.pack=storePack(mod,("cache/trainers/%s/native_v1/clip%d.pack"):format(target.id,clip),pack,generated)
out[#out+1]="r."..role.."="..lua(row).."\n"
end
end
out[#out+1]="return {version=2,fps=30,roles=r}\n"
write(mod,("cache/trainers/%s/native_v1/clips.lua"):format(target.id),table.concat(out),generated)
end

local MATERIAL_FLAGS={"xlu","noz","shadow","effect","useConstant","useVertexColor"}
local function writeBody(mod,target,model,poses,sources,sourceName,release,generated)
local path=("cache/trainers/%s/body.pack"):format(target.id)
local pack,textures,groups=PosePack.new(),{},{}
for gi,g in ipairs(model.groups) do
local bytes,vertices,indices=PosePack.group(sources[gi],poses,#POSE_NAMES,HSD)
local row={material="source_group_"..gi,diffuse=g.diffuse or {1,1,1},ambient=g.ambient or {0,0,0},specular=g.specular or {0,0,0},
alpha=g.alpha or 1,shininess=g.shininess or 0,renderFlags=g.renderFlags or 0,pe=g.pe,
useDiffuseLighting=g.useDiffuseLighting~=false,textureSlot=g.textureSlot or -1,
vertexCount=vertices,indexCount=indices,runtimeOffset=PosePack.append(pack,bytes),runtimeBytes=#bytes}
for _,k in ipairs(MATERIAL_FLAGS) do row[k]=g[k]==true end
local t=g.texture
if t then
local key=signature(t)
textures[key]=textures[key] or PosePack.append(pack,t.rgba)
row.texture={path=path,offset=textures[key],w=t.w,h=t.h,wrapS=t.wrapS or 0,wrapT=t.wrapT or 0,magFilt=t.magFilt or 1,
minFilt=t.minFilt or 5,effectiveMinFilt=t.effectiveMinFilt or 1,mipmap=t.mipmap==true,maxAnisotropy=t.maxAnisotropy or 0}
end
groups[gi]=row
end
local joints=PosePack.joints(pack,poses,#POSE_NAMES)
local joint,side,score=release[1],release[2],release[3]
write(mod,("cache/trainers/%s/model_cache.lua"):format(target.id),"return "..lua({formatVersion=27,source="Pokemon Colosseum / "..target.id.." / "..sourceName,
bodyPack=storePack(mod,path,pack,generated),groups=groups,joints=joints,jointParents=model.jointParents or {},
releaseJoint=joint or 0,releaseSide=side,releaseJointScore=score or 0,bounds=poses[0].bounds}).."\n",generated)
end

local function open(disc,target,checkpoint)
local file=assert(disc:file(target.exactArchive),"exact source missing: "..target.exactArchive)
local archive=FSYS.open(disc,file)
local entry
for _,e in ipairs(archive:list()) do if e.name:lower()==target.exactName then entry=e;break end end
assert(entry,("exact source missing: %s:%s"):format(target.exactArchive,target.exactName))
local options={};for k,v in pairs(DECODE) do options[k]=v end
options.decodeSession={};options.checkpoint=checkpoint
local model=assert(HSD.extractModel(archive:extract(entry,{maxOutput=64*1024*1024}),options))
local sampler=assert(HSD.poseSampler(model),"trainer pose plan unavailable: "..target.id)
local sources={}
for gi,g in ipairs(model.groups) do sources[gi]={PosePack.source(gi,g.vertices,true)} end
return model,sampler,transformFor(model,target),sources,entry
end
function T.extract(mod,disc,target,generated,checkpoint)
local model,sampler,transform,sources,entry=open(disc,target,checkpoint)
local bind=assert(sampler.sample(1,0,transform))
local poses=selectPoses(model,target,sampler,transform,bind)
writeBody(mod,target,model,poses,sources,target.exactArchive.." :: "..entry.name,{selectReleaseJoint(model,target,poses)},generated)
writeTracks(mod,target,model,sampler,transform,sources,nil,generated,checkpoint)
return {height=target.height,pivotY=target.pivotY,vertices=model.vertexCount,groups=#model.groups}
end

local LABELS={red="RED",leaf="GREEN / LEAF",wes="WES / SETH",brendan="BRENDAN",may="MAY",
cooltrainer_m="COOLTRAINER M",cooltrainer_f="COOLTRAINER F",dakim="DAKIM",nascour="NASCOUR",miror_b="MIROR B."}
local ARCHETYPES={
{"default_m","cooltrainer_m"},{"cooltrainer_m","cooltrainer_m"},{"cooltrainer_f","cooltrainer_f"},
{"young_m","warugaki"},{"young_f","ojo"},{"adult_f","hunter_f"},{"school_m","obo"},
{"athletic_m","niku_m"},{"athletic_f","niku_f"},{"sport_m","sport_m"},{"sport_f","sport_f"},
{"scientist_m","kenkyuin"},{"adult_m","ojisan"},{"elderly_m","jiji_a"},{"elderly_f","baba_a"},
{"specialist_m","mania"},{"rocket_m","thief_m"},{"rocket_f","thief_f"},
{"team_m","agent_m"},{"team_f","agent_f"},{"ninja_m","snach_zako"},
{"rider_m","rider_m"},{"rider_f","rider_f"},{"entertainer_m","geinin"},{"worker_m","worker_m"},
}
function T.finish(mod,results,generated)
local byId,resolved,firstError={},0,nil
local scan={"exact trainer sources"}
for _,t in ipairs(TARGETS) do
local r=results[t.id];byId[t.id]=t
if type(r)=="table" then
resolved=resolved+1;t.height,t.pivotY=r.height,r.pivotY
scan[#scan+1]=("RESOLVED %s <- %s:%s vertices=%d groups=%d"):format(t.id,t.exactArchive,t.exactName,r.vertices,r.groups)
else
firstError=firstError or (t.id..": "..tostring(r));scan[#scan+1]=("UNRESOLVED %s: %s"):format(t.id,tostring(r))
end
end
write(mod,"build/trainer_scan.txt",table.concat(scan,"\n").."\n",generated)
local out={ready=resolved==#TARGETS,resolvedCount=resolved,total=#TARGETS,diagnostic="build/trainer_scan.txt",firstError=firstError}
if not out.ready then return out end
local function entry(id)
local t=byId[id]
return {id=id,label=LABELS[id] or id:gsub("_"," "):upper(),cache="cache/trainers/"..id.."/model_cache.lua",
scaleMul=t.scaleMul or 1,playerScaleMul=t.playerScaleMul or t.scaleMul or 1,battleHeight=t.battleHeight,sourceHeight=t.height,
pivotY=t.pivotY,playerPivotY=t.pivotY,rig=id,directSource=true}
end
local index={version=2,models={},players={},rivals={},archetypes={}}
for _,t in ipairs(TARGETS) do index.models[t.id]=entry(t.id) end
for _,row in ipairs(ARCHETYPES) do index.archetypes[row[1]]=entry(row[2]) end
write(mod,"cache/trainers/generic/index.lua","return "..lua(index).."\n",generated)
write(mod,T.clipsPath,"return {version=2}\n",generated)
return out
end
function T.run(mod,disc,progress,generated,checkpoint)
local results={}
for i,target in ipairs(TARGETS) do
progress("TRAINER "..(LABELS[target.id] or target.id:gsub("_"," "):upper()),i-1,#TARGETS)
local ok,result=pcall(T.extract,mod,disc,target,generated,checkpoint)
results[target.id]=ok and result or tostring(result)
end
local out=T.finish(mod,results,generated)
progress(out.ready and "TRAINERS READY" or ("TRAINERS PARTIAL %d/%d"):format(out.resolvedCount,out.total),out.resolvedCount,out.total)
return out
end
-- Caches from before the action table was read keep their models, idles and throws and gain the other clips.
-- Their sticks hung in the air and Wes stood without his crouch, so nothing of theirs is kept.
local REMADE={wes=true,baba_a=true,geinin=true,jiji_a=true}
function T.clipsReady(mod) return mod.cache:info(T.clipsPath)~=nil end
function T.addClips(mod,disc)
for _,target in ipairs(TARGETS) do
local base="cache/trainers/"..target.id.."/native_v1/"
if not mod.cache:info(base.."clips.lua") then
if REMADE[target.id] then T.extract(mod,disc,target) else
local raw=mod.cache:read(base.."index.lua")
local chunk=type(raw)=="string" and loadstring(raw)
local ok,old=pcall(chunk or error);local known={}
if ok and type(old)=="table" and old.version==1 then
for _,row in pairs(old.roles) do if row.pack and (row.clip==1 or row.clip==2 and row.throwPart) then known[row.clip]=row end end
end
if known[1] then
local model,sampler,transform,sources=open(disc,target)
local bind=assert(sampler.sample(1,0,transform))
-- The welded order the stored model uses comes from seeing the resting shape first.
for gi,set in ipairs(sources) do PosePack.track(set,bind,HSD);if known[1].groups[gi] and known[1].groups[gi].vertices~=set.vertexCount then known=nil;break end end
if known then writeTracks(mod,target,model,sampler,transform,sources,known) end
end
end
end
end
write(mod,T.clipsPath,"return {version=2}\n")
return true
end
T.targets=TARGETS
T.targetCount=#TARGETS
T.sourceBattleHeights=SOURCE_BATTLE_HEIGHT
return T
