-- Reads what frames a battle on the disc: each stage's own lights, and the circle the waiting camera flies.
local V=...
local FSYS,HSD=V.FSYS,V.HSD
local L={path="cache/stages/lights_v1.lua",version=2}
local STAGES={
water="M1_water_colo",orre_colosseum="T1_ancient_colo",relic_chamber="M3_shrine_1F_bf",relic_cave="M3_cave_1F_1_bf",
outskirts="S1_out_bf",pyrite_colosseum="M2_earth_colo",deep_colosseum="M4_bottom_colo",realgam_colosseum="D4_casino_colo",
cipher_lab_underground="D1_labo_B1_bf",mt_battle_summit="D2_crater_colo",
}
L.stages=STAGES
local function f32(b,p) return (love.data.unpack(">f",b,p+1)) end
local function u16(b,p) return (love.data.unpack(">I2",b,p+1)) end
local function u32(b,p) return (love.data.unpack(">I4",b,p+1)) end
local function point(a,desc)
local w=desc and a:ptr(desc)
if not w then return nil end
return {f32(a.blob,w+4),f32(a.blob,w+8),f32(a.blob,w+12)}
end
function L.decode(blob)
local a=HSD.findArchive(blob)
local scene=a and a:publicSymbol("scene_data")
local sets=scene and a:ptr(scene+8)
if not sets then return nil,"stage has no lights" end
local b,out=a.blob,{ambient={0,0,0},lights={}}
for i=0,31 do
local set=a:ptr(sets+i*4)
if not set then break end
local desc=a:ptr(set)
while desc do
local flags=u16(b,desc+8);local kind=flags%4
local color={b:byte(desc+13)/255,b:byte(desc+14)/255,b:byte(desc+15)/255}
if color[1]+color[2]+color[3]>0 then
if kind==0 then
for c=1,3 do out.ambient[c]=math.min(1,out.ambient[c]+color[c]) end
else
local pos=point(a,desc+0x10)
if pos then
local row={kind=kind==1 and "sun" or "point",color=color,pos=pos,specular=math.floor(flags/8)%2==1,falloff=0}
if kind==1 then
local aim=point(a,desc+0x14)
if aim then for c=1,3 do pos[c]=pos[c]-aim[c] end end
elseif kind==2 then
-- GXInitLightDistAttn with GX_DA_STEEP, the only curve these stages use.
local d=a:ptr(desc+0x18)
if d and u32(b,d+8)==3 then
local br,dist=f32(b,d),f32(b,d+4)
if br>0 and br<1 and dist>0 then row.falloff=(1-br)/(br*dist*dist) end
end
end
out.lights[#out.lights+1]=row
end
end
end
desc=a:ptr(desc+4)
end
end
if #out.lights==0 then return nil,"stage lights are empty" end
return out
end
function L.read(disc,id)
local name=assert(STAGES[id],"no source stage for "..tostring(id))
local file=assert(disc:file(name..".fsys"),name.." missing from the disc")
local arc=FSYS.open(disc,file)
local entry=arc:member(name..".dat") or arc:member(name)
if not (entry and entry.modelKind) then
for _,e in ipairs(arc:modelEntries()) do if e.fileType==2 then entry=e;break end end
end
return L.decode(arc:extract(assert(entry,name.." has no stage model"),{maxOutput=64*1024*1024}))
end
-- fight_common's looping floor camera. Kept as angle, distance and height so it stays a circle between samples.
local ORBIT_KEY,ORBIT_STEP=0x007B1800,5
function L.readOrbit(disc)
local arc=FSYS.open(disc,assert(disc:file("fight_common.fsys"),"fight_common missing from the disc"))
for _,entry in ipairs(arc.entries) do
if tonumber(entry.resourceId)==ORBIT_KEY then
local anim=assert(HSD.extractCameraAnimation(arc:extract(entry),{offsetCameraWorldUp=true}))
local rows,turn={},nil
for i=1,#anim.samples,ORBIT_STEP do
local s=anim.samples[i];local e,f=s.eye,s.focus
local angle=math.atan2(e[1],e[3])
if turn then angle=turn+(angle-turn+math.pi)%(2*math.pi)-math.pi end
turn=angle
local ahead=math.sqrt((f[1]-e[1])^2+(f[3]-e[3])^2)
rows[#rows+1]={angle,math.sqrt(e[1]^2+e[3]^2),e[2],(f[2]-e[2])/math.max(1e-6,ahead),s.fov}
end
if #rows>8 then return {step=ORBIT_STEP,rows=rows} end
end
end
return nil,"floor camera missing"
end
local function list(t) return ("{%.5g,%.5g,%.5g}"):format(t[1],t[2],t[3]) end
function L.serialize(stages,orbit)
local ids,out={}, {"return {version="..L.version..",stages={"}
for id in pairs(stages) do ids[#ids+1]=id end
table.sort(ids)
for _,id in ipairs(ids) do
local s=stages[id]
out[#out+1]=("[%q]={ambient=%s,lights={"):format(id,list(s.ambient))
for _,row in ipairs(s.lights) do
out[#out+1]=("{kind=%q,color=%s,pos=%s,falloff=%.6g,specular=%s},"):format(row.kind,list(row.color),list(row.pos),row.falloff,tostring(row.specular))
end
out[#out+1]="}},"
end
out[#out+1]="},"
if orbit then
out[#out+1]="orbit={step="..orbit.step..",rows={"
for _,r in ipairs(orbit.rows) do out[#out+1]=("{%.6g,%.6g,%.6g,%.6g,%.6g},"):format(r[1],r[2],r[3],r[4],r[5]) end
out[#out+1]="}}"
end
out[#out+1]="}"
return table.concat(out,"\n")
end
function L.run(mod,disc)
local stages={}
for id in pairs(STAGES) do
local ok,row=pcall(L.read,disc,id)
if ok and row then stages[id]=row end
end
if not next(stages) then return nil,"no stage lights could be read" end
local found,orbit=pcall(L.readOrbit,disc)
orbit=found and orbit or nil
local ok,why=mod.cache:write(L.path,L.serialize(stages,orbit))
if ok==nil or ok==false then return nil,why end
return {stages=stages,orbit=orbit}
end
return L
