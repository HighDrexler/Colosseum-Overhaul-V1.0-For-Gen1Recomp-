-- What a stage's surfaces do beyond their first picture: how they mix with the scene behind them, and the second picture some carry.
local V=...
local FSYS,HSD=V.FSYS,V.HSD
local L={path="cache/stages/layers_v1.lua",version=1}
local floor=math.floor
-- Both sides of the match name a surface by its picture, its flags and where its picture slides from and to.
function L.signature(anim)
local tracks=type(anim)=="table" and anim.state=="animated" and anim.tracks
if not tracks then return "still" end
local out={}
for n=2,3 do
local keys=tracks[n]
local a,b=keys and keys[1],keys and keys[#keys]
out[#out+1]=("%.2f,%.2f"):format(a and tonumber(a.value) or 0,b and tonumber(b.value) or 0)
end
return (table.concat(out,":"):gsub("%-0%.00","0.00"))
end
-- nil is ordinary transparency, which needs no note.
local function mixing(pe)
if not pe then return nil end
if pe.type==3 then return "shade" end
if pe.type~=1 then return nil end
if pe.srcFactor==1 and pe.dstFactor==1 then return "add" end
if pe.srcFactor==4 and pe.dstFactor==1 then return "glow" end
if pe.srcFactor==2 and pe.dstFactor==1 then return "light" end
end
local function bake(rgba,ramp,seeThrough)
if not ramp then return (rgba:gsub("(.)(..).","%1%2%1")) end
local a,b=ramp[1],ramp[2]
local cache={}
return (rgba:gsub("(.)(.)(.)(.)",function(x,y,z,w)
local key=x..y..z;local out=cache[key]
if not out then
local c={x:byte(),y:byte(),z:byte()}
for i=1,3 do c[i]=string.char(floor(a[i]+(b[i]-a[i])*c[i]/255+.5)) end
out=table.concat(c);cache[key]=out
end
-- A one-channel picture is its own transparency.
return out..(seeThrough and x or w)
end))
end
local function quote(v)
if type(v)=="number" then return ("%.7g"):format(v) end
if type(v)=="boolean" then return tostring(v) end
if type(v)=="string" then return ("%q"):format(v) end
local out,n={},0
while v[n+1]~=nil do n=n+1;out[n]=quote(v[n]) end
local keys={}
for k in pairs(v) do if type(k)=="string" or type(k)=="number" and (k<1 or k>n or k%1~=0) then keys[#keys+1]=k end end
table.sort(keys,function(a,b) return tostring(a)<tostring(b) end)
for _,k in ipairs(keys) do out[#out+1]="["..quote(k).."]="..quote(v[k]) end
return "{"..table.concat(out,",").."}"
end
function L.read(mod,disc,id)
local name=assert(V.StageLights.stages[id],"no source stage for "..tostring(id))
local arc=FSYS.open(disc,assert(disc:file(name..".fsys"),name.." missing from the disc"))
local entry=arc:member(name..".dat") or arc:member(name)
if not (entry and entry.modelKind) then
for _,e in ipairs(arc:modelEntries()) do if e.fileType==2 then entry=e;break end end
end
local model=assert(HSD.extractSceneModel(arc:extract(assert(entry,name.." has no stage model"),{maxOutput=64*1024*1024}),{
sourceTextureState=true,sourceTextureMetadataOnly=true,sourceTextureAnimation=true,sourceTextureLayers=true,nativeSceneInstances=true,
maxSceneRoots=64,maxVertices=480000,maxDisplayOps=2700000,maxJobjs=32000,maxDobjs=96000,maxPobjs=160000}))
local rows,seen,saved={},{},{}
local function picture(t)
local key=("%06x%s"):format(t.dataOffset,t.ramp and "_r"..table.concat(t.ramp[1],"-").."_"..table.concat(t.ramp[2],"-") or "")
if not saved[key] then
local path=("cache/stages/layers/%s_%s_%dx%d.rgba"):format(id,key,t.w,t.h)
local seeThrough=(t.format==0 or t.format==1) and (tonumber(t.alphaMap) or 0)>0
local ok,why=mod.cache:write(path,(t.ramp or seeThrough) and bake(t.rgba,t.ramp,seeThrough) or t.rgba)
assert(ok~=nil and ok~=false,why or "layer picture could not be saved")
saved[key]={path=path,w=t.w,h=t.h,wrapS=t.wrapS,wrapT=t.wrapT}
end
return saved[key]
end
for _,g in ipairs(model.groups) do
local t=g.texture
if t and t.dataOffset then
local mix=mixing(g.pe)
local second=g.sourceLayers and g.sourceLayers[1]
if mix or second or g.sourceRamp then
local row={picture=("%06x"):format(t.dataOffset),flags=g.renderFlags or 0,sign=L.signature(g.sourceTextureAnimation),mix=mix,reflect=tonumber(t.coordinateMode)==1 or nil}
if g.sourceRamp then row.base=picture(g.sourceRamp) end
if second then
row.layer={image=picture(second.texture),op=second.texture.colorMap==7 and 2 or 1,thin=second.texture.alphaMap==3 or nil,motion=second.animation}
end
local low,high=math.huge,-math.huge
for _,v in ipairs(g.vertices) do low,high=math.min(low,v[2]),math.max(high,v[2]) end
row.height=(low+high)/2
local key=row.picture..row.flags..row.sign..(row.layer and row.layer.image.path or "")
if not seen[key] then seen[key]=true;rows[#rows+1]=row end
end
end
end
return rows
end
function L.run(mod,disc)
local out,n={version=L.version,stages={}},0
for id in pairs(V.StageLights.stages) do
local ok,rows=pcall(L.read,mod,disc,id)
if ok then out.stages[id]=rows;n=n+1 else L.error=id..": "..tostring(rows) end
end
if n==0 then return nil,L.error or "no stage layers could be read" end
local ok,why=mod.cache:write(L.path,"return "..quote(out))
if ok==nil or ok==false then return nil,why end
return true
end
return L
