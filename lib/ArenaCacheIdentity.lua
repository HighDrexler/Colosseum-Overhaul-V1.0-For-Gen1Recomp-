local I={version=1}
function I.fingerprint(bytes)
assert(type(bytes)=='string','arena source bytes required')
if love and love.data and love.data.hash then
local raw=love.data.hash('sha256',bytes)
return 'sha256:'..(raw:gsub('.',function(c)return string.format('%02x',c:byte())end))
end

local a,b=1,0
for i=1,#bytes do a=(a+bytes:byte(i))%65521;b=(b+a)%65521 end
return ('adler32:%08x:%d'):format(b*65536+a,#bytes)
end
local BATCH=192
local unpackArgs=table.unpack or unpack
local FORMATS=setmetatable({},{__index=function(t,n) local f=string.rep("f",n);t[n]=f;return f end})
-- Vertex rows of one width as little-endian floats; nil when the rows vary or hold a non-number.
function I.packRows(rows)
local stride=rows and rows[1] and #rows[1] or 0
if stride<5 then return nil end
local out,values,n={},{},0
for r=1,#rows do
local row=rows[r];if #row~=stride then return nil end
for i=1,stride do
local v=tonumber(row[i]) or 0
if v~=v or v==math.huge or v==-math.huge then v=0 end
n=n+1;values[n]=v
if n==BATCH then out[#out+1]=love.data.pack("string",FORMATS[n],unpackArgs(values,1,n));n=0 end
end
end
if n>0 then out[#out+1]=love.data.pack("string",FORMATS[n],unpackArgs(values,1,n)) end
return table.concat(out),stride
end
function I.unpackRows(bytes,stride)
stride=tonumber(stride)
if not stride or stride<5 or stride>64 or #bytes==0 or #bytes%(stride*4)~=0 then return nil,"arena vertex payload has the wrong size" end
local rows,total={},#bytes/4
local per=math.floor(BATCH/stride)*stride
for at=0,total-1,per do
local n=math.min(per,total-at)
local values={love.data.unpack(FORMATS[n],bytes,at*4+1)}
for first=1,n,stride do
local row={}
for i=0,stride-1 do row[i+1]=values[first+i] end
rows[#rows+1]=row
end
end
return rows
end
return I
