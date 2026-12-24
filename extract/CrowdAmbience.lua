-- The noise each colosseum's stands make in the original: one held sound per stage, kept as an exact loop.
local V=...
local FSYS,P=V.FSYS,V.PortableMusyX
local C={version=1,marker="cache/crowd/ready_v1.txt",rate=32000}
-- GameSound numbers from the original's battle-stage table. Orre Colosseum has none there, so it borrows Realgam's.
local CUES={water=982,pyrite_colosseum=983,deep_colosseum=985,mt_battle_summit=986,realgam_colosseum=987}
local SHARED={orre_colosseum="realgam_colosseum"}
local TABLE,COUNT_AT,COUNT,GROUP=0x141654,0x14BF38,1236,6
local LEAD=1
C.cues=CUES
function C.path(arena)
local id=SHARED[arena] or arena
return CUES[id] and ("cache/crowd/"..id..".wav") or nil
end
local function u16(b,p) return (love.data.unpack(">I2",b,p+1)) end
local function u32(b,p) return (love.data.unpack(">I4",b,p+1)) end
local function le(n,bytes)
local out={}
for i=1,bytes do out[i]=string.char(n%256);n=math.floor(n/256) end
return table.concat(out)
end
-- One turn of the sample, taken after it has swelled to full, so the end runs straight into the start. Both sides are equal: keep one.
local function turn(wav,seconds)
local from,count=math.floor(LEAD*C.rate),math.floor(seconds*C.rate+.5)
assert(#wav>=44+(from+count)*4,"crowd sound ended early")
local out,n={},0
for first=0,count-1,4096 do
local last=math.min(count,first+4096)
local piece={}
for i=first,last-1 do local at=45+(from+i)*4;piece[#piece+1]=wav:sub(at,at+1) end
n=n+1;out[n]=table.concat(piece)
end
local pcm=table.concat(out)
return "RIFF"..le(36+#pcm,4).."WAVEfmt "..le(16,4)..le(1,2)..le(1,2)..le(C.rate,4)..le(C.rate*2,4)..le(2,2)..le(16,2).."data"..le(#pcm,4)..pcm
end
C.turn=turn
function C.ready(mod)
local ok,text=pcall(mod.cache.read,mod.cache,C.marker)
return ok and text=="crowd="..C.version
end
function C.run(mod,disc)
local common=FSYS.open(disc,assert(disc:file("common.fsys"),"common.fsys missing from the disc"))
local function part(name) return (common:extract(assert(common:member(name),name.." missing"),{maxOutput=64*1024*1024})) end
local rel=part("common_rel")
assert(#rel>COUNT_AT+4 and u32(rel,COUNT_AT)==COUNT,"unexpected GameSound table")
local ctx=P.prepareSfx({sfx={proj=part("snd_se_proj"),pool=part("snd_se_pool"),sdir=part("snd_se_sdir"),
samp=assert(disc:readFile((assert(disc:file("snd_se.samp"),"snd_se.samp missing from the disc"))))}})
for id,sound in pairs(CUES) do
local row=TABLE+sound*12
assert(rel:byte(row+1)>=128 and rel:byte(row+2)==GROUP,"unexpected crowd sound "..sound)
local source=u16(rel,row+4)
local _,first=P.renderSfx(ctx,source,C.rate,nil,{seconds=.05,quality="fast"})
local seconds=assert(first.loopSeconds,"crowd sound does not loop")
local wav,stats=P.renderSfx(ctx,source,C.rate,nil,{seconds=LEAD+seconds+.1,quality="high"})
assert(stats.peak>.01,"crowd sound is silent")
local ok,why=mod.cache:write(C.path(id),turn(wav,seconds))
if ok==nil or ok==false then return nil,why end
end
local ok,why=mod.cache:write(C.marker,"crowd="..C.version)
if ok==nil or ok==false then return nil,why end
return true
end
return C
