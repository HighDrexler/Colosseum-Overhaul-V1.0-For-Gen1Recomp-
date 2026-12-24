local V=...
local req=V.engineRequire or require
local M={installed=false}
local function G() return love.graphics end
local function draw(manager,w,h) return V.ModManagerView.draw(manager,w,h) end
function M.install()
if M.installed then return end
local Manager=req('src.mods.ManagerState')
if not (Manager and type(Manager.draw)=='function') then return end
local native=Manager.draw
Manager.draw=function(self,...)
if not V.UIStyle.feature('revampedModsUI') then return V.Gen3Overlay.native('revampedModsUI',native,self,...) end
local g=G();local R=req('src.render.Renderer')
local target=g.getCanvas()
if target==R.canvas and not req('src.core.game3.display').planesBroken
and type(R.frameRects)=='function' then
return V.Gen3Screens.present('gen3-mod-manager',
function(w,h) draw(self,w,h) end)
end
if target==nil and g.getWidth()>400 and g.getHeight()>300 then
g.push('all');g.origin();g.clear(.025,.038,.044,1)
local ok,err=pcall(draw,self,g.getWidth(),g.getHeight())
g.pop()
if not ok then error(err,0) end
return
end
return native(self,...)
end
M.installed=true
end
return M
