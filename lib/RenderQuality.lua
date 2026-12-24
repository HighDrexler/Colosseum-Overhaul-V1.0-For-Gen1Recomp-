-- One place decides how smooth the 3D views are drawn.
local V=...
local Q={}
local req=V.engineRequire or require
local limit
local battleCap
local watch={since=0,sum=0,count=0}
local function mobile()
local os=love.system and love.system.getOS()
return os=="Android" or os=="iOS"
end
local function tier()
local ok,P=pcall(req,"src.core.Performance")
return ok and type(P)=="table" and P.tier or "high"
end
local function samplesLimit()
if limit==nil then
local ok,row=pcall(love.graphics.getSystemLimits)
limit=ok and tonumber(row.canvasmsaa) or 0
end
return limit
end
function Q.samples(kind)
local level=tier()
if mobile() or level=="low" then return 0 end
local want=kind=="menu" and 8 or 4
if level~="high" then want=want/2 end
if kind~="menu" and battleCap then want=math.min(want,battleCap) end
return math.min(want,samplesLimit())
end
function Q.canvas(w,h,kind)
local samples=Q.samples(kind)
local ok,canvas=pcall(love.graphics.newCanvas,w,h,{dpiscale=1,msaa=samples})
if not ok then samples=0;canvas=love.graphics.newCanvas(w,h,{dpiscale=1}) end
canvas:setFilter("linear","linear")
return canvas,samples
end
-- Smaller copies stop distant surfaces from crawling; `sharp` leans the choice back towards the full picture.
function Q.image(data,sharp)
local ok,image=pcall(love.graphics.newImage,data,{mipmaps=true})
if not ok then return pcall(love.graphics.newImage,data) end
pcall(image.setMipmapFilter,image,"linear",sharp or .35)
return true,image
end
-- A battle that cannot hold 45 frames a second gives up edge smoothing, and takes it back if that was not the cause.
function Q.frame()
local now=love.timer.getTime()
local dt=now-(watch.last or now);watch.last=now
if watch.settled or dt<=0 or dt>.12 then watch.sum,watch.count=0,0;return end
watch.sum,watch.count=watch.sum+dt,watch.count+1
if watch.count<150 then return end
local mean=watch.sum/watch.count
watch.sum,watch.count=0,0
if watch.before then
if mean>watch.before*.9 then battleCap=watch.cap;watch.settled=true end
watch.before=nil
elseif mean>1/45 then
local samples=Q.samples("battle")
if samples<=0 then watch.settled=true;return end
watch.before,watch.cap=mean,battleCap
battleCap=samples>2 and 2 or 0
end
end
return Q
