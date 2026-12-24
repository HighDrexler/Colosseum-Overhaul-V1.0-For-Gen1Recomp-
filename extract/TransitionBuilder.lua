-- The Poke Ball pictures and sounds of Colosseum's battle openings, taken from the player's own disc.
local V=...
local FSYS,GX,Portable=V and V.FSYS,V and V.GXTexture,V and V.PortableMusyX
local T={markerPath="assets/transition/source.txt",marker="gc6e01-battle-opening-2\n"}
local PICTURES={{"wipe_ball00","assets/transition/wipe_ball00.rgba"},{"wipe_ball01","assets/transition/wipe_ball01.rgba"}}
local SOUNDS={{1127,"assets/transition/opening_1127.wav"},{1162,"assets/transition/opening_1162.wav"}}
local SIDE,CMPR=256,14
local RATE=32000
local function be16(bytes,at) local a,b=bytes:byte(at+1,at+2);assert(b,"GameSound table truncated");return a*256+b end
local function decode(raw)
local a,b,c,d=raw:byte(1,4)
assert(d and a*256+b==SIDE and c*256+d==SIDE and raw:byte(12)==0xB0,"unexpected wipe picture layout")
local rgba=GX.decode(raw:sub(0x81),SIDE,SIDE,CMPR)
assert(type(rgba)=="string" and #rgba==SIDE*SIDE*4,"wipe picture did not decode")
return rgba
end
function T.ready(mod)
local ok,value=pcall(mod.cache.read,mod.cache,T.markerPath)
if not ok or value~=T.marker then return false end
for _,rows in ipairs({PICTURES,SOUNDS}) do for _,row in ipairs(rows) do
local worked,info=pcall(mod.cache.info,mod.cache,row[2])
if not worked or type(info)~="table" then return false end
end end
return true
end
function T.run(mod,disc,progress,generated)
progress=progress or function()end
assert(disc,"the battle opening pictures need the disc")
local archive=FSYS.open(disc,assert(disc:file("common.fsys"),"common.fsys missing from the disc"))
local function write(path,data)
local ok,why=mod.cache:write(path,data);assert(ok,why or ("cache write failed: "..path))
if generated then generated[#generated+1]=path end
end
local members={}
for _,entry in ipairs(archive:list()) do members[entry.name:lower():match("^[^.]+")]=entry end
local function member(name) return archive:extract(assert(members[name],name.." missing from common.fsys"),{maxOutput=64*1024*1024}) end
for i,row in ipairs(PICTURES) do
progress("BATTLE OPENING PICTURE "..i,i-1,#PICTURES+#SOUNDS)
write(row[2],decode(member(row[1])))
end
-- These belong to the general sound bank, not the battle one the moves use.
local rel=member("common_rel")
assert(be16(rel,0x14BF3A)==1236,"GameSound table count mismatch")
local bank=Portable.prepareSfx({sfx={proj=member("snd_se_proj"),pool=member("snd_se_pool"),sdir=member("snd_se_sdir"),
samp=assert(disc:readFile((assert(disc:file("snd_se.samp"),"snd_se.samp missing from the disc"))))}})
for i,row in ipairs(SOUNDS) do
progress("BATTLE OPENING SOUND "..i,#PICTURES+i-1,#PICTURES+#SOUNDS)
local at=0x141654+row[1]*12
assert(rel:byte(at+1)>=128 and rel:byte(at+2)==bank.project.groupId,"GameSound "..row[1].." is in another bank")
local wav,stats=Portable.renderLayeredSfx(bank,be16(rel,at+4),RATE,nil,{quality="high"})
assert(type(wav)=="string" and #wav>44 and stats and (stats.peak or 0)>0.000001,"GameSound "..row[1].." rendered silent")
write(row[2],wav)
end
write(T.markerPath,T.marker)
progress("BATTLE OPENING READY",#PICTURES+#SOUNDS,#PICTURES+#SOUNDS)
return true
end
return T
