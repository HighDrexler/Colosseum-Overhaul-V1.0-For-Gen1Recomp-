local V=...
local Assets=V.GeneratedAssets
local Persist,mod=V.PayloadPreserver,V.mod
local R={version=2}
local luaMemo={}
local luaMemoHits=0
local luaMemoLoads=0
local unpackArgs=table.unpack or unpack

function R.packSupported()
return (love and love.data and type(love.data.pack)=="function")
or type(string.pack)=="function"
end
function R.supported()
return R.packSupported() and love and love.data and type(love.data.newByteData)=="function"
and love.graphics and type(love.graphics.newMesh)=="function"
end

local function finite(n)
n=tonumber(n) or 0
if n~=n or n==math.huge or n==-math.huge then return 0 end
return n
end

local PACK_BATCH=64

local PACK_SCALAR_LIMIT=192

function R.packRows(rows,stride,checkpoint)
stride=math.max(1,math.floor(tonumber(stride) or 0))
if stride<=0 or not R.packSupported() then return nil,"runtime binary pack API unavailable" end
rows=rows or {}
local count=#rows
if count==0 then return nil,"no vertex rows" end
local rowFmt=string.rep("f",stride)
local rowsPerBatch=math.max(1,math.min(PACK_BATCH,math.floor(PACK_SCALAR_LIMIT/stride)))
local batchFmt=string.rep(rowFmt,rowsPerBatch)
local buf={}
local chunks,chunkCount={},0
local i=1
while i<=count do
local take=count-i+1;if take>rowsPerBatch then take=rowsPerBatch end
local k=0
for r=i,i+take-1 do
local row=rows[r]
if type(row)~="table" then return nil,"vertex row missing" end
for j=1,stride do
local v=tonumber(row[j]) or 0
if v~=v or v==math.huge or v==-math.huge then v=0 end
k=k+1;buf[k]=v
end
end
local fmt=take==rowsPerBatch and batchFmt or string.rep(rowFmt,take)
local ok,bytes
if love and love.data and type(love.data.pack)=="function" then
ok,bytes=pcall(love.data.pack,"string",fmt,unpackArgs(buf,1,k))
end
if (not ok or type(bytes)~="string") and type(string.pack)=="function" then
ok,bytes=pcall(string.pack,"<"..fmt,unpackArgs(buf,1,k))
end
if not ok or type(bytes)~="string" then return nil,tostring(bytes or "float32 pack failed") end
chunkCount=chunkCount+1;chunks[chunkCount]=bytes
i=i+take
if checkpoint then checkpoint() end
end
return table.concat(chunks,"",1,chunkCount)
end

function R.writeRows(path,rows,stride,checkpoint,preserveExisting)
if not (Assets and Assets.write) then return false,"generated cache writer unavailable" end
local bytes,err=R.packRows(rows,stride,checkpoint);if not bytes then return false,err end
if preserveExisting and Persist then
local _,why=Persist.preserve(mod,"runtime_mesh",path,bytes)
if why then return false,why end
end
local ok,why=Assets.write(path,bytes)
return ok~=false and ok~=nil,why,#bytes
end

function R.regionBytes(group,stride)
local count,indices=tonumber(group.vertexCount) or 0,tonumber(group.indexCount) or 0
local bytes=count*stride*4
if indices>0 then bytes=bytes+math.ceil(indices*(count>65535 and 4 or 2)/4)*4 end
return bytes
end
function R.meshFromBytes(format,bytes,stride,usage,group)
if not (R.supported() and type(bytes)=="string") then return nil,"runtime binary mesh unavailable" end
stride=math.max(1,math.floor(tonumber(stride) or 0))
local bytesPerVertex=stride*4
local indices=group and tonumber(group.indexCount) or 0
if bytesPerVertex<=0 or #bytes<bytesPerVertex or (indices>0 and #bytes~=R.regionBytes(group,stride))
or (indices<=0 and #bytes%bytesPerVertex~=0) then
return nil,"runtime binary mesh byte count/stride mismatch"
end
local count=indices>0 and tonumber(group.vertexCount) or math.floor(#bytes/bytesPerVertex)
local okMesh,mesh=pcall(love.graphics.newMesh,format,count,"triangles",usage or "static")
if not okMesh or not mesh then return nil,tostring(mesh or "newMesh failed") end
local okData,data=pcall(love.data.newByteData,bytes)
if not okData or not data then pcall(function() if mesh.release then mesh:release() end end);return nil,tostring(data or "newByteData failed") end
local okSet,setErr=pcall(mesh.setVertices,mesh,data,1,count)
if okSet and indices>0 then
local wide=count>65535
local at=count*bytesPerVertex
local okMap,map=pcall(love.data.newByteData,bytes:sub(at+1,at+indices*(wide and 4 or 2)))
if okMap then okSet,setErr=pcall(mesh.setVertexMap,mesh,map,wide and "uint32" or "uint16");map:release()
else okSet,setErr=false,map end
end

if data.release then pcall(data.release,data) end
if not okSet then pcall(function() if mesh.release then mesh:release() end end);return nil,tostring(setErr) end
return mesh,nil,count
end

function R.meshFromPath(format,path,stride,usage)
if not (Assets and Assets.read) then return nil,"generated cache reader unavailable" end
local bytes,err=Assets.read(path);if type(bytes)~="string" then return nil,err end
return R.meshFromBytes(format,bytes,stride,usage)
end

function R.bundleUsable(meta,stride,expectedPath)
if type(meta)~="table"or meta.runtimeStorage~="bundle-f32-v1"
or meta.runtimeBundle~=expectedPath then return false end
local size=tonumber(meta.runtimeBundleBytes)
if not size or size<=0 or size>64*1024*1024 or size~=math.floor(size)then return false end
local info=Assets and Assets.info and Assets.info(expectedPath)
if not info or (info.size and tonumber(info.size)~=size)then return false end
local endAt=0
for _,g in ipairs(meta.groups or{})do
if type(g)~="table"then return false end
local offset,bytes,count=tonumber(g.runtimeOffset),tonumber(g.runtimeBytes),tonumber(g.vertexCount)
local corners=tonumber(g.indexCount)or count
if not offset or not bytes or not count or offset~=endAt or bytes~=R.regionBytes(g,stride)
or count<3 or corners%3~=0 or count~=math.floor(count)or offset+bytes>size then return false end
endAt=offset+bytes
end
return endAt==size
end
function R.readPack(spec)
if not(Assets and Assets.read and type(spec)=="table" and type(spec.path)=="string")then return nil,"pack reader unavailable"end
local stored,why=Assets.read(spec.path)
if type(stored)~="string"then return nil,why or("missing "..spec.path)end
if #stored~=tonumber(spec.storedBytes)then return nil,"pack size mismatch: "..spec.path end
local ok,data
if spec.compression=="raw"then ok,data=pcall(love.data.newByteData,stored)
else ok,data=pcall(love.data.decompress,"data",spec.compression,stored)end
if not ok or data:getSize()~=tonumber(spec.rawBytes)then return nil,"pack is damaged: "..spec.path end
return data
end
function R.meshFromPack(format,data,group,stride,usage)
local offset,count,indices=tonumber(group.runtimeOffset),tonumber(group.vertexCount),tonumber(group.indexCount)
if not(offset and count and indices and offset+R.regionBytes(group,stride)<=data:getSize())then return nil,"pack mesh range invalid"end
local mesh
local ok,why=pcall(function()
mesh=love.graphics.newMesh(format,count,"triangles",usage or "static")
local wide=count>65535
local vertices=love.data.newDataView(data,offset,count*stride*4)
local map=love.data.newDataView(data,offset+count*stride*4,indices*(wide and 4 or 2))
mesh:setVertices(vertices);mesh:setVertexMap(map,wide and "uint32" or "uint16")
vertices:release();map:release()
end)
if ok then return mesh end
if mesh then mesh:release()end
return nil,tostring(why)
end
function R.readBundle(meta)
if not(Assets and Assets.read and type(meta)=="table")then return nil,"bundle reader unavailable"end
local bytes,why=Assets.read(meta.runtimeBundle)
if type(bytes)~="string"or #bytes~=tonumber(meta.runtimeBundleBytes)then return nil,why or"bundle byte count mismatch"end
return bytes
end
function R.meshFromBundle(format,bytes,group,stride,usage)
local offset,size=tonumber(group and group.runtimeOffset),tonumber(group and group.runtimeBytes)
if type(bytes)~="string"or not offset or not size or offset<0 or size<=0
or offset~=math.floor(offset)or size~=math.floor(size)or offset+size>#bytes then return nil,"bundle group range invalid"end
return R.meshFromBytes(format,bytes:sub(offset+1,offset+size),stride,usage,group)
end

local function keySort(a,b)
local ta,tb=type(a),type(b)
if ta==tb then return tostring(a)<tostring(b) end
return ta<tb
end
local function serialize(v,seen,depth)
local t=type(v)
if t=="nil" then return "nil" end
if t=="boolean" then return v and "true" or "false" end
if t=="number" then return string.format("%.17g",finite(v)) end
if t=="string" then return string.format("%q",v) end
if t~="table" then return "nil" end
depth=(depth or 0)+1;if depth>24 then return "nil" end
seen=seen or {};if seen[v] then return "nil" end;seen[v]=true
local keys={};for k in pairs(v) do if type(k)=="string" or type(k)=="number" then keys[#keys+1]=k end end
table.sort(keys,keySort)
local out={"{"}
for _,k in ipairs(keys) do
local ks=type(k)=="number" and ("["..string.format("%.17g",k).."]") or ("["..string.format("%q",k).."]")
out[#out+1]=ks.."="..serialize(v[k],seen,depth)..","
end
out[#out+1]="}";seen[v]=nil
return table.concat(out)
end
function R.writeLua(path,value,preserveExisting)
if not (Assets and Assets.write) then return false,"generated cache writer unavailable" end
path=tostring(path or "")
local bytes="return "..serialize(value).."\n"
if preserveExisting and Persist then
local _,why=Persist.preserve(mod,"runtime_mesh",path,bytes)
if why then return false,why end
end
local ok,err=Assets.write(path,bytes)
if ok~=false and ok~=nil then luaMemo[path]=value end
return ok~=false and ok~=nil,err
end
function R.readLua(path)
if not (Assets and Assets.read) then return nil,"generated cache reader unavailable" end
path=tostring(path or "")
local memo=luaMemo[path]
if memo~=nil then luaMemoHits=luaMemoHits+1;return memo end
local src,err=Assets.read(path);if type(src)~="string" then return nil,err end
local f,e=load(src,"@generated/"..path);if not f then return nil,e end
local ok,v=pcall(f);if not ok then return nil,v end
luaMemo[path]=v;luaMemoLoads=luaMemoLoads+1
return v
end
function R.invalidateLua(path)
if path==nil then luaMemo={} else luaMemo[tostring(path)]=nil end
return true
end
function R.read(path)
return Assets and Assets.read and Assets.read(path) or nil
end
function R.exists(path)
return Assets and Assets.exists and Assets.exists(path) or false
end
return R
