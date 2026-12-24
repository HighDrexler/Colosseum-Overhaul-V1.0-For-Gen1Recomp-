local P={}
local unpackArgs=table.unpack or unpack
local pack=love.data.pack
local LIMIT=192
local FLOATS=string.rep("f",LIMIT)

function P.new() return {chunks={},size=0} end
function P.append(out,bytes)
local offset=out.size
out.chunks[#out.chunks+1]=bytes;out.size=offset+#bytes
return offset
end
function P.bytes(out)
local value=table.concat(out.chunks);out.chunks={value};return value
end
function P.floats(values,count)
local out={}
for i=1,count,LIMIT do
local last=math.min(count,i+LIMIT-1)
out[#out+1]=pack("string",last-i+1==LIMIT and FLOATS or string.rep("f",last-i+1),unpackArgs(values,i,last))
end
return table.concat(out)
end
function P.compress(bytes)
local ok,value=pcall(love.data.compress,"string","lz4",bytes,-1)
if ok and type(value)=="string" and #value<#bytes then return value,"lz4" end
return bytes,"raw"
end

function P.source(index,vertices,colors)
local attr={}
for i=1,#vertices do
local v=vertices[i]
if colors and #v>=12 then attr[i]=pack("string","ffffff",v[4],v[5],v[6],v[7],v[8],v[9])
elseif colors then attr[i]=pack("string","ffffff",v[4] or 0,v[5] or 0,1,1,1,1)
else attr[i]=pack("string","ff",v[4] or 0,v[5] or 0) end
end
return {index=index,attr=attr}
end

local function weld(source,g)
if source.pi==g.pi and source.ni==g.ni then return end
local pi,ni,attr=g.pi,g.ni,source.attr
local points,normals=1,1
for i=1,g.n do
if pi[i]>=points then points=pi[i]+1 end
if ni[i]>=normals then normals=ni[i]+1 end
end
local ids,idCount,seen={},0,{}
local up,un,ua,order,count={},{},{},{},0
for i=1,g.n do
local a=attr[i];local id=ids[a]
if not id then id=idCount;idCount=idCount+1;ids[a]=id end
local key=(id*normals+ni[i])*points+pi[i]
local at=seen[key]
if not at then at=count;count=count+1;seen[key]=at;up[count]=pi[i];un[count]=ni[i];ua[count]=a end
order[i]=at
end
source.pi,source.ni=pi,ni
source.up,source.un,source.ua,source.order,source.count=up,un,ua,order,count
end
local function weldAll(sources,pose)
local vertices,indices,changed=0,0,sources.indexBytes==nil
for _,source in ipairs(sources) do
local g=pose.groups[source.index]
if source.pi~=g.pi or source.ni~=g.ni then weld(source,g);changed=true end
vertices=vertices+source.count;indices=indices+g.n
end
if changed then
local wide=vertices>65535
local format=wide and "I4" or "I2"
local batch=string.rep(format,LIMIT)
local out,base,values,n={},0,{},0
for _,source in ipairs(sources) do
for i=1,#source.order do
n=n+1;values[n]=base+source.order[i]
if n==LIMIT then out[#out+1]=pack("string",batch,unpackArgs(values,1,n));n=0 end
end
base=base+source.count
end
if n>0 then out[#out+1]=pack("string",string.rep(format,n),unpackArgs(values,1,n)) end
sources.indexBytes=table.concat(out)
if #sources.indexBytes%4~=0 then sources.indexBytes=sources.indexBytes.."\0\0" end
sources.vertexCount,sources.indexCount=vertices,indices
end
return vertices,indices
end

function P.group(sources,poses,slots,HSD,checkpoint)
local first=poses[0]
local vertices,indices=weldAll(sources,first)
local parts,k={},0
local width=slots*3
local tailFormat=string.rep("f",width)
local row={}
for _,source in ipairs(sources) do
local g=first.groups[source.index]
local x,y,z=g.x,g.y,g.z
local columns={}
for slot=1,slots do
local s=(poses[slot] or first).groups[source.index]
columns[slot*3-2]=s.x;columns[slot*3-1]=s.y;columns[slot*3]=s.z
end
local head,tail,normal={},{},{}
for p=1,#x do
head[p]=pack("string","fff",x[p],y[p],z[p])
if width>0 then
for c=1,width do row[c]=columns[c][p] end
tail[p]=pack("string",tailFormat,unpackArgs(row,1,width))
end
end
local nx,ny,nz=HSD.sampledNormals(g)
for p=1,#nx do normal[p]=pack("string","fff",nx[p],ny[p],nz[p]) end
if checkpoint then checkpoint("Packing model cache") end
local up,un,ua=source.up,source.un,source.ua
if width>0 then
for i=1,source.count do
local p=up[i]
parts[k+1]=head[p];parts[k+2]=ua[i];parts[k+3]=normal[un[i]];parts[k+4]=tail[p];k=k+4
end
else
for i=1,source.count do parts[k+1]=head[up[i]];parts[k+2]=ua[i];parts[k+3]=normal[un[i]];k=k+3 end
end
if checkpoint then checkpoint("Packing model cache") end
end
parts[k+1]=sources.indexBytes
return table.concat(parts),vertices,indices
end

function P.track(sources,pose,HSD)
weldAll(sources,pose)
local values,k={},0
for _,source in ipairs(sources) do
local g=pose.groups[source.index]
local x,y,z=g.x,g.y,g.z
local nx,ny,nz=HSD.sampledNormals(g)
local up,un=source.up,source.un
for i=1,source.count do
local p,n=up[i],un[i]
values[k+1],values[k+2],values[k+3],values[k+4],values[k+5],values[k+6]=x[p],y[p],z[p],nx[n],ny[n],nz[n]
k=k+6
end
end
return P.floats(values,k)
end

function P.floor(poses,slots)
local out={}
for slot=0,slots do
local low=math.huge
for _,g in ipairs((poses[slot] or poses[0]).groups) do
local ys=g.y;for i=1,#ys do if ys[i]<low then low=ys[i] end end
end
out[slot+1]=low==math.huge and 0 or low
end
return out
end

function P.joints(out,poses,slots)
local joints=poses[0].jointPositions or {}
if #joints==0 then return nil end
local values,n={},0
for slot=0,slots do
local list=(poses[slot] or poses[0]).jointPositions or joints
for i=1,#joints do
local j=list[i] or joints[i]
values[n+1]=j[1] or 0;values[n+2]=j[2] or 0;values[n+3]=j[3] or 0;n=n+3
end
end
return {offset=P.append(out,P.floats(values,n)),count=#joints}
end

function P.motion(a,b)
if #a.groups~=#b.groups then return math.huge end
local top=0
for gi,g in ipairs(a.groups) do
local h=b.groups[gi]
if g.n~=h.n or #g.x~=#h.x then return math.huge end
local x,y,z,sx,sy,sz=g.x,g.y,g.z,h.x,h.y,h.z
for i=1,#x do
local dx,dy,dz=sx[i]-x[i],sy[i]-y[i],sz[i]-z[i]
local d=dx*dx+dy*dy+dz*dz
if d>top then top=d end
end
end
return math.sqrt(top)
end

function P.sameTopology(a,b)
if not (a and b) or #a.groups~=#b.groups then return false end
for gi,g in ipairs(a.groups) do
local h=b.groups[gi]
if g.n~=h.n or #g.x~=#h.x then return false end
end
return true
end
return P
