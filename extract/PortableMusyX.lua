local jobInput=...
local P={}

local floor,ceil,min,max,abs=math.floor,math.ceil,math.min,math.max,math.abs
local pow=math.pow or function(a,b)return a^b end
local sqrt=math.sqrt
local sin,PI=math.sin,math.pi

local VOLUME_TABLE={
0.000000,0.000031,0.000153,0.000397,0.000702,0.001129,0.001648,0.002228,0.002930,0.003723,
0.004608,0.005585,0.006653,0.007843,0.009125,0.010498,0.011963,0.013550,0.015198,0.016999,
0.018860,0.020844,0.022919,0.025117,0.027406,0.029817,0.032319,0.034944,0.037660,0.040468,
0.043428,0.046480,0.049623,0.052889,0.056276,0.059786,0.063387,0.067110,0.070956,0.074923,
0.078982,0.083163,0.087466,0.091922,0.096469,0.101138,0.105930,0.110843,0.115879,0.121036,
0.126347,0.131748,0.137303,0.142979,0.148778,0.154729,0.160772,0.166997,0.173315,0.179785,
0.186407,0.193121,0.200018,0.207007,0.214179,0.221473,0.228919,0.236488,0.244209,0.252083,
0.260079,0.268258,0.276559,0.285012,0.293649,0.302408,0.311319,0.320383,0.329600,0.339000,
0.348521,0.358226,0.368084,0.378094,0.388287,0.398633,0.409131,0.419813,0.430647,0.441664,
0.452864,0.464217,0.475753,0.487442,0.499313,0.511399,0.523606,0.536027,0.548631,0.561419,
0.574389,0.587542,0.600879,0.614399,0.628132,0.642018,0.656148,0.670431,0.684927,0.699637,
0.714530,0.729637,0.744926,0.760430,0.776147,0.792077,0.808191,0.824549,0.841090,0.857845,
0.874844,0.892056,0.909452,0.927122,0.945006,0.963073,0.981414,1.000000,1.000000,
}
local DLS_VOLUME_TABLE={
0.000000,0.000062,0.000248,0.000558,0.000992,0.001550,0.002232,0.003038,0.003968,0.005022,
0.006200,0.007502,0.008928,0.010478,0.012152,0.013950,0.015872,0.017918,0.020088,0.022382,
0.024800,0.027342,0.030008,0.032798,0.035712,0.038750,0.041912,0.045198,0.048608,0.052142,
0.055800,0.059582,0.063488,0.067518,0.071672,0.075950,0.080352,0.084878,0.089528,0.094302,
0.099200,0.104222,0.109368,0.114638,0.120032,0.125550,0.131192,0.136958,0.142848,0.148862,
0.155000,0.161262,0.167648,0.174158,0.180792,0.187550,0.194432,0.201438,0.208568,0.215822,
0.223200,0.230702,0.238328,0.246078,0.253953,0.261951,0.270073,0.278319,0.286689,0.295183,
0.303801,0.312543,0.321409,0.330399,0.339513,0.348751,0.358113,0.367599,0.377209,0.386943,
0.396801,0.406783,0.416889,0.427119,0.437473,0.447951,0.458553,0.469279,0.480129,0.491103,
0.502201,0.513423,0.524769,0.536239,0.547833,0.559551,0.571393,0.583359,0.595449,0.607663,
0.620001,0.632463,0.645049,0.657759,0.670593,0.683551,0.696633,0.709839,0.723169,0.736623,
0.750202,0.763904,0.777730,0.791680,0.805754,0.819952,0.834274,0.848720,0.863290,0.877984,
0.892802,0.907744,0.922810,0.938000,0.953314,0.968752,0.984314,1.000000,1.000000,
}
local MIDI_TO_TIME={
0,10,20,30,40,50,60,70,80,90,100,110,110,120,130,140,150,160,170,190,200,220,230,250,270,290,310,330,350,380,
410,440,470,500,540,580,620,660,710,760,820,880,940,1000,1000,1100,1200,1300,1400,1500,1600,1700,1800,2000,2100,2300,2400,2600,2800,3000,
3200,3500,3700,4000,4300,4600,4900,5300,5700,6100,6500,7000,7500,8100,8600,9300,9900,10000,11000,12000,13000,14000,15000,16000,17000,18000,19000,21000,22000,24000,
26000,28000,30000,32000,34000,37000,39000,42000,45000,49000,50000,55000,60000,65000,
}

local function u16be(s,o)local a,b=s:byte(o,o+1);assert(b,"truncated u16be");return a*256+b end
local function s16be(s,o)local v=u16be(s,o);return v>=32768 and v-65536 or v end
local function u32be(s,o)local a,b,c,d=s:byte(o,o+3);assert(d,"truncated u32be");return a*16777216+b*65536+c*256+d end
local function u16le(s,o)local a,b=s:byte(o,o+1);assert(b,"truncated u16le");return a+b*256 end
local function u32le(s,o)local a,b,c,d=s:byte(o,o+3);assert(d,"truncated u32le");return a+b*256+c*65536+d*16777216 end
local function s32le(s,o)local v=u32le(s,o);return v>=2147483648 and v-4294967296 or v end
local function s8(s,o)local v=s:byte(o);assert(v,"truncated s8");return v>=128 and v-256 or v end
local function le16(v)v=v%65536;return string.char(v%256,floor(v/256)%256)end
local function le32(v)v=v%4294967296;return string.char(v%256,floor(v/256)%256,floor(v/65536)%256,floor(v/16777216)%256)end
local function clamp(v,lo,hi)if v<lo then return lo elseif v>hi then return hi end return v end
local function lookupTableExact(t,vol)
local x=(tonumber(vol) or 0)*127;if x<0 then x=0 elseif x>127 then x=127 end
local f=floor(x);local c=ceil(x);local a=t[f+1] or 0
if f==c then return a end
local b=t[c+1] or a;local q=x-f;return a*(1-q)+b*q
end
local VOLUME_FAST,DLS_VOLUME_FAST={},{}
for i=0,4095 do
local v=i/4095;VOLUME_FAST[i+1]=lookupTableExact(VOLUME_TABLE,v);DLS_VOLUME_FAST[i+1]=lookupTableExact(DLS_VOLUME_TABLE,v)
end
local function lookupVolume(vol,dls)
if vol<=0 then return 0 elseif vol>=1 then return 1 end
local idx=floor(vol*4095+0.5)+1;return (dls and DLS_VOLUME_FAST or VOLUME_FAST)[idx]
end
local function midiTime(v)return (MIDI_TO_TIME[clamp(floor(tonumber(v) or 0),0,103)+1] or 0)/1000 end
local function wav16(raw,rate,channels)
return "RIFF"..le32(36+#raw).."WAVEfmt "..le32(16)..le16(1)..le16(channels)..le32(rate)
..le32(rate*channels*2)..le16(channels*2)..le16(16).."data"..le32(#raw)..raw
end
local function reverseWords8(raw)
return raw:sub(1,4):reverse()..raw:sub(5,8):reverse()
end
local function validWav(bytes)
return type(bytes)=="string" and #bytes>=44 and bytes:sub(1,4)=="RIFF" and bytes:sub(9,12)=="WAVE"
end

local function parseProject(proj)
assert(type(proj)=="string" and #proj>=48,"portable MusyX: PROJ missing/truncated")
local groupEnd=u32be(proj,1)
assert(groupEnd<=#proj and groupEnd>=40,"portable MusyX: unsupported PROJ group")
local groupId=u16be(proj,5)
local groupType=u16be(proj,7)
assert(groupType==0,"portable MusyX: snd_music group is not a SongGroup")
local pageOff=u32be(proj,29)
local drumOff=u32be(proj,33)
local midiOff=u32be(proj,37)
local normal,drum={},{}
local o=pageOff+1
while o+5<=#proj and u16be(proj,o)~=65535 do
local obj=u16be(proj,o);local priority=proj:byte(o+2);local maxVoices=proj:byte(o+3);local program=proj:byte(o+4)
normal[program]={obj=obj,priority=priority,maxVoices=maxVoices};o=o+6
end
o=drumOff+1
while o+5<=#proj and u16be(proj,o)~=65535 do
local obj=u16be(proj,o);local priority=proj:byte(o+2);local maxVoices=proj:byte(o+3);local program=proj:byte(o+4)
drum[program]={obj=obj,priority=priority,maxVoices=maxVoices};o=o+6
end
local setups={};o=midiOff+1
while o+83<=groupEnd do
local songId=u16be(proj,o);o=o+4
local chans={}
for ch=0,15 do
chans[ch]={program=proj:byte(o),volume=proj:byte(o+1),pan=proj:byte(o+2),reverb=proj:byte(o+3),chorus=proj:byte(o+4)}
o=o+5
end
setups[songId]=chans
end
return {groupId=groupId,normal=normal,drum=drum,setups=setups}
end

local function parseSfxProject(proj)
assert(type(proj)=="string" and #proj>=40,"portable MusyX SFX: PROJ missing/truncated")
local groupEnd=u32be(proj,1)
assert(groupEnd<=#proj and groupEnd>=40,"portable MusyX SFX: unsupported PROJ group")
local groupId=u16be(proj,5)
local groupType=u16be(proj,7)
assert(groupType==1,"portable MusyX SFX: snd_se_battle group is not an SFXGroup")
local pageOff=u32be(proj,29)
local o=pageOff+1
assert(o+3<=#proj,"portable MusyX SFX: page table missing")
local count=u16be(proj,o);o=o+4
local entries={};local ids={};local firstId=nil
for i=1,count do
assert(o+9<=#proj and o+9<=groupEnd,"portable MusyX SFX: truncated SFX entry "..i)
local id=u16be(proj,o)
entries[id]={id=id,sourceId=id,obj=u16be(proj,o+2),priority=proj:byte(o+4),maxVoices=proj:byte(o+5),
velocity=proj:byte(o+6),pan=proj:byte(o+7),key=proj:byte(o+8)}
ids[#ids+1]=id
if not firstId or id<firstId then firstId=id end
o=o+10
end
return {groupId=groupId,entries=entries,count=count,firstId=firstId}
end

local function parsePool(pool)
assert(type(pool)=="string" and #pool>=20,"portable MusyX: POOL missing/truncated")

local offsets={u32be(pool,1),u32be(pool,5),u32be(pool,9),u32be(pool,13)}
local function objects(index)
local offset=offsets[index]
if offset==0 then return {} end
assert(offset>=16 and offset+4<=#pool,"portable MusyX: invalid POOL section")
local last=#pool
for _,other in ipairs(offsets) do
if other>offset and other<last then last=other end
end
local out={};local o=offset+1
while o+3<=last and u32be(pool,o)~=4294967295 do
assert(o+7<=last,"portable MusyX: truncated POOL object")
local size=u32be(pool,o);local id=u16be(pool,o+4)
assert(size>=8 and o+size-1<=last,"portable MusyX: malformed POOL object")
out[id]=pool:sub(o+8,o+size-1);o=o+size
end
return out
end
local macros=objects(1)
local rawTables=objects(2)
local rawKeymaps=objects(3)
local rawLayers=objects(4)
local tables={}
for id,data in pairs(rawTables) do
if #data==8 then
local attack=u16le(data,1);local decay=u16le(data,3);local sustain=u16le(data,5);local release=u16le(data,7)
tables[id]={kind="adsr",attack=attack/1000,decay=(decay==32768) and 0 or decay/1000,
sustain=clamp(sustain/4096,0,1),release=release/1000}
elseif #data==20 then
local attack=s32le(data,1);local decay=s32le(data,5);local sustain=u16le(data,9);local release=u16le(data,11)
local velToAttack=u32le(data,13);local keyToDecay=u32le(data,17)
local function tc(v)return v==-2147483648 and 0 or pow(2,v/(1200*65536)) end
tables[id]={kind="dls",attack=tc(attack),decay=tc(decay),sustain=clamp(sustain/4096,0,1),release=release/1000,
velToAttack=velToAttack,keyToDecay=keyToDecay}
else
local curve={kind="curve",data={}}
for i=1,#data do curve.data[i]=data:byte(i) end
tables[id]=curve
end
end
local keymaps={}
for id,data in pairs(rawKeymaps) do
local arr={}
for key=0,127 do
local o=key*8+1
if o+4<=#data then arr[key]={obj=u16be(data,o),transpose=s8(data,o+2),pan=s8(data,o+3),priority=s8(data,o+4)} end
end
keymaps[id]=arr
end
local layers={}
for id,data in pairs(rawLayers) do
local count=#data>=4 and u32be(data,1) or 0;local arr={}
assert(count<=math.floor(math.max(0,#data-4)/12),"portable MusyX: truncated POOL layer")
for i=0,count-1 do
local o=5+i*12
if o+8<=#data then
arr[#arr+1]={obj=u16be(data,o),keyLo=s8(data,o+2),keyHi=s8(data,o+3),transpose=s8(data,o+4),
volume=s8(data,o+5),priority=s8(data,o+6),span=s8(data,o+7),pan=s8(data,o+8)}
end
end
layers[id]=arr
end
return {macros=macros,tables=tables,keymaps=keymaps,layers=layers}
end

local function parseSdir(sdir)
assert(type(sdir)=="string" and #sdir>=32,"portable MusyX: SDIR missing/truncated")
local out={}
for o=1,#sdir-31,32 do
local id=u16be(sdir,o);if id==65535 then break end
local rawCount=u32be(sdir,o+16)
local e={id=id,offset=u32be(sdir,o+4),pitch=sdir:byte(o+12),rate=u16be(sdir,o+14),
format=floor(rawCount/16777216),count=rawCount%16777216,loopStart=u32be(sdir,o+20),loopLength=u32be(sdir,o+24),adpcm=u32be(sdir,o+28)}
e.looped=e.loopLength>0 and e.loopStart~=4294967295
if e.looped then
assert(e.loopStart<e.count and e.loopStart+e.loopLength<=e.count,
"portable MusyX: loop outside sample "..id)
end
out[id]=e
end
return out
end

local function decodeCurveUnsigned(data,pos)
local a=data:byte(pos);assert(a,"portable MusyX: truncated continuous-controller delta")
if a>=128 then
local b=data:byte(pos+1);assert(b,"portable MusyX: truncated continuous-controller delta")
return (a%128)*256+b,pos+2
end
return a,pos+1
end
local function decodeCurveSigned(data,pos)
local a=data:byte(pos);assert(a,"portable MusyX: truncated continuous-controller value")
if a>=128 then
local b=data:byte(pos+1);assert(b,"portable MusyX: truncated continuous-controller value")
local v=(a%128)*256+b

if v>=16384 then v=v-32768 end
return v,pos+2
end

if a>=64 then return a+128,pos+1 end
return a,pos+1
end
local function decodeCurveDelta(data,pos)
local ticks=0
while true do
local a,b=data:byte(pos,pos+1)
if a==128 and b==0 then return nil,nil,pos,true end
local dt;dt,pos=decodeCurveUnsigned(data,pos);ticks=ticks+dt
local dv;dv,pos=decodeCurveSigned(data,pos)
if dv~=0 then return ticks,dv,pos,false end
end
end

local function parseSong(seq)
assert(type(seq)=="string" and #seq>=64,"portable MusyX: SNG missing/truncated")
local trackIdxOff=u32be(seq,1);local regionIdxOff=u32be(seq,5);local chanMapOff=u32be(seq,9);local tempoOff=u32be(seq,13)
local initialRaw=u32be(seq,17);local initialTempo=initialRaw%2147483648

local perChannelLoop=(initialRaw>=2147483648)
local headerLoopStarts={}
if perChannelLoop then
assert(#seq>=84,"portable MusyX: extended SNG loop header truncated")
for ch=0,15 do headerLoopStarts[ch]=u32be(seq,21+ch*4) end
else
local shared=u32be(seq,21)
for ch=0,15 do headerLoopStarts[ch]=shared end
end
local trackIdx={};local maxRegion=-1
for i=0,63 do trackIdx[i]=u32be(seq,trackIdxOff+1+i*4) end
local chanMap={};for i=0,63 do chanMap[i]=seq:byte(chanMapOff+1+i) or 0 end
local tracks={};local loopEndCounts={};local loopTrackCount=0
for ti=0,63 do
local at=trackIdx[ti]
if at and at>0 and at+12<=#seq then
local regs={};local o=at+1
while o+11<=#seq do
local startTick=u32be(seq,o);local regionIndex=s16be(seq,o+8);local loopTo=s16be(seq,o+10)
regs[#regs+1]={startTick=startTick,regionIndex=regionIndex,loopTo=loopTo}
o=o+12
if regionIndex==-2 then

loopTrackCount=loopTrackCount+1;loopEndCounts[startTick]=(loopEndCounts[startTick] or 0)+1
end
if regionIndex<0 then break end
if regionIndex>maxRegion then maxRegion=regionIndex end
end
tracks[#tracks+1]={channel=chanMap[ti],regions=regs}
end
end
local regionOffsets={}
for i=0,maxRegion do regionOffsets[i]=u32be(seq,regionIdxOff+1+i*4) end
local tempos={}
if tempoOff and tempoOff>0 then
local o=tempoOff+1
while o+7<=#seq do
local tick=u32be(seq,o);local tempo=u32be(seq,o+4)
if tick==4294967295 then break end
tempos[#tempos+1]={tick=tick,tempo=tempo%2147483648};o=o+8
end
end
table.sort(tempos,function(a,b)return a.tick<b.tick end)
local events={};local serial=0
local function add(ev)serial=serial+1;ev.serial=serial;events[#events+1]=ev end
for _,track in ipairs(tracks) do
local ch=track.channel
for _,reg in ipairs(track.regions) do
if reg.regionIndex<0 then break end
local ro=regionOffsets[reg.regionIndex]
if ro then

local pitchOff=u32be(seq,ro+5)
local modOff=u32be(seq,ro+9)
local function addContinuous(kind,off)
if not off or off<=0 or off+1>#seq then return end
local pos=off+1;local tick=reg.startTick;local value=0;local guard=0
while pos+1<=#seq and guard<65536 do
guard=guard+1
local dt,dv,nextPos,done=decodeCurveDelta(seq,pos)
if done or dt==nil then break end
pos=nextPos;tick=tick+dt;value=value+dv
if kind=="pitch" then
add({tick=tick,kind="pitch",ch=ch,value=clamp(value/8191,-1,1)})
else
add({tick=tick,kind="ctrl",ch=ch,ctrl=1,value=clamp(floor(value/127),0,127)})
end
end
end
addContinuous("pitch",pitchOff);addContinuous("mod",modOff)
local o=ro+13
local tick=reg.startTick
while o+1<=#seq do
local delta=0
while true do
assert(o+1<=#seq,"portable MusyX: truncated event time")
local part=u16be(seq,o)
if o+3<=#seq and seq:byte(o+2)==0 and seq:byte(o+3)==0 then delta=delta+part;o=o+4 else delta=delta+part;o=o+2;break end
end
tick=tick+delta
assert(o+1<=#seq,"portable MusyX: truncated event")
local a,b=seq:byte(o,o+1)
if a==255 and b==255 then o=o+2;break
elseif a>=128 and b>=128 then add({tick=tick,kind="ctrl",ch=ch,ctrl=b%128,value=a%128});o=o+2
elseif a>=128 then add({tick=tick,kind="program",ch=ch,program=a%128});o=o+2
else
assert(o+3<=#seq,"portable MusyX: truncated note")
add({tick=tick,kind="note",ch=ch,key=a%128,velocity=b%128,length=u16be(seq,o+2)});o=o+4
end
end
end
end
end
table.sort(events,function(a,b)
if a.tick~=b.tick then return a.tick<b.tick end
local pa=(a.kind=="note") and 2 or 1;local pb=(b.kind=="note") and 2 or 1
if pa~=pb then return pa<pb end
return a.serial<b.serial
end)
local loopEndTick=nil
if loopTrackCount>0 then

for tick,count in pairs(loopEndCounts) do if count==loopTrackCount then loopEndTick=tick;break end end
end
local activeChannels,loopStartSet={},{}
for _,track in ipairs(tracks) do activeChannels[track.channel]=true end
for ch in pairs(activeChannels) do
local tick=headerLoopStarts[ch]
if tick~=nil then loopStartSet[tick]=(loopStartSet[tick] or 0)+1 end
end
local loopStartTick,loopStartVariants=nil,0
for tick in pairs(loopStartSet) do loopStartVariants=loopStartVariants+1;loopStartTick=tick end
if loopStartVariants~=1 then loopStartTick=nil end
return {initialTempo=initialTempo,tempos=tempos,events=events,loopStartTick=loopStartTick,
loopStartVariants=loopStartVariants,perChannelLoop=perChannelLoop,loopEndTick=loopEndTick,loopTrackCount=loopTrackCount}
end

local function tickSeconds(song,tick)
local sec,curTick,tempo=0,0,song.initialTempo
for _,change in ipairs(song.tempos) do
if change.tick>tick then break end
if change.tick>curTick then sec=sec+(change.tick-curTick)/(tempo*384/60) end
curTick=change.tick;tempo=change.tempo
end
if tick>curTick then sec=sec+(tick-curTick)/(tempo*384/60) end
return sec
end
local function tempoAtTick(song,tick)
local tempo=song.initialTempo
for _,change in ipairs(song.tempos) do
if change.tick>tick then break end
tempo=change.tempo
end
return tempo
end
local function macroSeconds(song,tick,msSwitch,value)
local q=msSwitch and 1000 or (tempoAtTick(song,tick)*384/60)
if q<=0 then return 0 end
return (tonumber(value) or 0)/q
end

local function resolveObject(pool,obj,key,seen,out,transpose,volume,pan)
seen=seen or {};out=out or {};transpose=transpose or 0;volume=volume or 1;pan=pan or 64
if seen[obj] then return out end
seen[obj]=true
if obj>=32768 then
local list=pool.layers[obj]
if list then
for _,m in ipairs(list) do
if key>=m.keyLo and key<=m.keyHi then
local v=volume
if m.volume>=0 then v=v*clamp(m.volume/127,0,1) end
local p=(m.pan==-128) and pan or m.pan
resolveObject(pool,m.obj,clamp(key+m.transpose,0,127),seen,out,transpose+m.transpose,v,p)
end
end
end
elseif obj>=16384 then
local km=pool.keymaps[obj];local m=km and km[clamp(key,0,127)]
if m then resolveObject(pool,m.obj,clamp(key+m.transpose,0,127),seen,out,transpose+m.transpose,volume,(m.pan==-128) and pan or m.pan) end
else
out[#out+1]={macro=obj,transpose=transpose,volume=volume,pan=pan}
end
seen[obj]=nil
return out
end

local function compileMacro(pool,id)
pool.compiled=pool.compiled or {};local hit=pool.compiled[id];if hit then return hit end
local data=pool.macros[id];if not data then return nil end
local spec={id=id,pitchOps={},waitKeyOff=true,waitSampleEnd=true,volumeScale=nil,dlsVol=false,
sampleMode=0,sampleOffset=0,initialEnvelope=nil,postKeyoffEnvelope=nil,commandCount=0}
local afterWait=false;local waitForKeyoff=false
for o=1,#data-7,8 do
local c=reverseWords8(data:sub(o,o+7));local op=c:byte(1);spec.commandCount=spec.commandCount+1
if op==0 then break
elseif op==0x04 or op==0x07 then

local keyOff=c:byte(2)~=0;local sampleEnd=c:byte(4)~=0
local n=(op==0x04) and u16le(c,7) or u16le(c,7)
if n==65535 then
afterWait=true;waitForKeyoff=keyOff
spec.waitKeyOff=keyOff;spec.waitSampleEnd=sampleEnd
elseif not afterWait and spec.sampleId==nil then

spec.preStartWait=spec.preStartWait or {}
spec.preStartWait[#spec.preStartWait+1]={msSwitch=(op==0x07),value=n}
end
elseif op==0x0c then spec.adsrId=u16le(c,2);spec.adsrDls=c:byte(4)~=0
elseif op==0x0d then spec.volumeScale={scale=s8(c,2),add=s8(c,3),tableId=u16le(c,4),original=c:byte(6)~=0}
elseif op==0x0f then
local env={kind="envelope",scale=s8(c,2),add=s8(c,3),tableId=u16le(c,4),msSwitch=c:byte(6)~=0,value=u16le(c,7)}
if afterWait and waitForKeyoff then spec.postKeyoffEnvelope=env elseif not afterWait then spec.initialEnvelope=env end
elseif op==0x10 then

spec.sampleId=u16le(c,2);spec.sampleMode=s8(c,4);spec.sampleOffset=u32le(c,5)
elseif op==0x14 then
local env={kind="fadein",scale=s8(c,2),add=s8(c,3),tableId=u16le(c,4),msSwitch=c:byte(6)~=0,value=u16le(c,7)}
if afterWait and waitForKeyoff then spec.postKeyoffEnvelope=env elseif not afterWait then spec.initialEnvelope=env end
elseif op==0x16 then
spec.adsrCtrl={attack=c:byte(2),decay=c:byte(3),sustain=c:byte(4),release=c:byte(5)}
elseif op==0x18 then

spec.pitchOps[#spec.pitchOps+1]={kind="add",semitones=s8(c,2),detune=s8(c,3),afterWait=afterWait}
elseif op==0x19 then
spec.pitchOps[#spec.pitchOps+1]={kind="set",key=s8(c,2),detune=s8(c,3),afterWait=afterWait}
elseif op==0x1c then
local msSwitch=c:byte(6)~=0;local n=u16le(c,7)
spec.vibrato={level=s8(c,2)*100+s8(c,3),modwheel=c:byte(4)~=0,msSwitch=msSwitch,value=n}
elseif op==0x21 then spec.volumeScaleDls={scale=(function()local v=u16le(c,2);return v>=32768 and v-65536 or v end)(),original=c:byte(4)~=0}
elseif op==0x58 then spec.dlsVol=c:byte(2)~=0
elseif op==0x59 then spec.keygroup={group=c:byte(2),killNow=c:byte(3)~=0}
end
end
local adsr=pool.tables[spec.adsrId]
if adsr and (adsr.kind=="adsr" or adsr.kind=="dls") then spec.adsr=adsr else spec.adsr=nil end
pool.compiled[id]=spec;return spec
end

local function pitchAtSampleStart(baseKey,spec)
local cents=clamp(tonumber(baseKey) or 0,0,127)*100
for _,op in ipairs((spec and spec.pitchOps) or {}) do
if not op.afterWait then
if op.kind=="set" then cents=(tonumber(op.key) or 0)*100+(tonumber(op.detune) or 0)
else cents=cents+(tonumber(op.semitones) or 0)*100+(tonumber(op.detune) or 0) end
end
end
return cents
end

local function scaledSampleOffset(spec,velocity)
local offset=max(0,floor(tonumber(spec and spec.sampleOffset) or 0))
local mode=tonumber(spec and spec.sampleMode) or 0;local vel=clamp(floor(tonumber(velocity) or 0),0,127)
if mode==1 then offset=floor(offset*(127-vel)/127)
elseif mode==2 then offset=floor(offset*vel/127) end
return offset
end

local function macroScaledValue(pool,cmd,velocity)
if type(cmd)~="table" then return 1,nil end
local eval=clamp(floor((tonumber(velocity) or 0)*(tonumber(cmd.scale) or 0)/127+(tonumber(cmd.add) or 0)),0,127)

local curve=pool.tables[tonumber(cmd.tableId) or -1]
if not (curve and curve.kind=="curve" and #curve.data>=128) then curve=nil end
return clamp(eval,0,1),curve
end

local PAD=8
local LOOP_SPAN=4096
local function decodeDsp(sdir,samp,entry,cache)
local hit=cache[entry.id];if hit then return hit end
assert(entry.format==0 or entry.format==1,"portable MusyX: sample "..entry.id.." is not DSP-ADPCM")
local count=entry.count
assert(entry.offset+ceil(count/14)*8<=#samp,"portable MusyX: DSP sample exceeds SAMP")
assert(entry.adpcm>0 and entry.adpcm+39<=#sdir,"portable MusyX: DSP coefficients exceed SDIR")
local first,second={},{}
for i=0,7 do first[i+1],second[i+1]=s16be(sdir,entry.adpcm+9+i*4),s16be(sdir,entry.adpcm+11+i*4) end
local pcm={}
local prev1,prev2,done=0,0,0
local frame=entry.offset+1
while done<count do
local header=samp:byte(frame)
local predictor=floor(header/16)
assert(predictor<=7,"portable MusyX: invalid DSP predictor")
local scale=2^(header%16)*2048
local c1,c2=first[predictor+1],second[predictor+1]
local n=min(14,count-done)
for i=0,n-1 do
local packed=samp:byte(frame+1+floor(i/2))
local nib=(i%2==0) and floor(packed/16) or packed%16;if nib>=8 then nib=nib-16 end
local sample=floor((nib*scale+1024+c1*prev1+c2*prev2)/2048)
if sample>32767 then sample=32767 elseif sample<-32768 then sample=-32768 end
prev2,prev1=prev1,sample
pcm[done+i+1]=sample/32768
end
done=done+n;frame=frame+8
end
local loopStart,loopEnd=entry.loopStart,entry.loopStart+entry.loopLength
local looped=entry.looped and loopStart>=0 and loopEnd>loopStart and loopEnd<=count
local limit=looped and loopEnd or count
local head={}
for i=1,PAD do head[i]=pcm[1] or 0 end
for i=1,limit do head[PAD+i]=pcm[i] end
for i=0,PAD-1 do head[PAD+limit+i+1]=looped and pcm[loopStart+i%(loopEnd-loopStart)+1] or pcm[count] or 0 end
hit={head=head,limit=limit,count=count,looped=looped,loopStart=loopStart,loopEnd=loopEnd,span=loopEnd-loopStart}
if looped then
local span=hit.span;local length=ceil(LOOP_SPAN/span)*span
local ring={};for i=1,length+2*PAD do ring[i]=pcm[loopStart+(i-1-PAD)%span+1] end
hit.ring=ring;hit.ringLength=length
end
cache[entry.id]=hit;return hit
end

local TAPS,PHASES=4,512
local LANCZOS={}
for phase=0,PHASES do
local q=phase/PHASES;local weights,sum={},0
for k=1-TAPS,TAPS do
local x=k-q;local w=0
if x==0 then w=1 elseif x>-TAPS and x<TAPS then local px=PI*x;w=(sin(px)/px)*(sin(px/TAPS)/(px/TAPS)) end
weights[k+TAPS]=w;sum=sum+w
end
for j=1,2*TAPS do LANCZOS[phase*8+j]=weights[j]/sum end
end

local function mixHigh(t,pos,step,first,last,L,R,EL,ER,gl,gr,dl,dr,send)
local W=LANCZOS
for i=first,last do
local at=floor(pos)
local w=floor((pos-at)*PHASES+.5)*8
at=at+PAD
local s=t[at-2]*W[w+1]+t[at-1]*W[w+2]+t[at]*W[w+3]+t[at+1]*W[w+4]
+t[at+2]*W[w+5]+t[at+3]*W[w+6]+t[at+4]*W[w+7]+t[at+5]*W[w+8]
local l,r=s*gl,s*gr
L[i]=L[i]+l;R[i]=R[i]+r
EL[i]=EL[i]+l*send;ER[i]=ER[i]+r*send
gl=gl+dl;gr=gr+dr;pos=pos+step
end
return pos
end
local function mixFast(t,pos,step,first,last,L,R,EL,ER,gl,gr,dl,dr,send)
for i=first,last do
local at=floor(pos);local q=pos-at
at=at+PAD+1
local a=t[at];local s=a+(t[at+1]-a)*q
local l,r=s*gl,s*gr
L[i]=L[i]+l;R[i]=R[i]+r
EL[i]=EL[i]+l*send;ER[i]=ER[i]+r*send
gl=gl+dl;gr=gr+dr;pos=pos+step
end
return pos
end
local function qualityName(opts)
return type(opts)=="table" and opts.quality=="fast" and "fast" or "high"
end

local function adsrTimes(adsr,ctrl,ctrlSpec,key,vel)
if ctrlSpec then
return midiTime(ctrl[ctrlSpec.attack] or 0),midiTime(ctrl[ctrlSpec.decay] or 0),
clamp((ctrl[ctrlSpec.sustain] or 0)/127,0,1),midiTime(ctrl[ctrlSpec.release] or 0)
end
if not adsr then return 0,0,1,0 end
if adsr.kind=="dls" then
local a=adsr.attack or 0;local d=adsr.decay or 0
if adsr.velToAttack and adsr.velToAttack~=2147483648 then a=a+(vel or 0)*(adsr.velToAttack/65536/1000)/128 end
if adsr.keyToDecay and adsr.keyToDecay~=2147483648 then d=d+(key or 0)*(adsr.keyToDecay/65536/1000)/128 end
return max(0,a),max(0,d),adsr.sustain or 1,adsr.release or 0
end
return adsr.attack or 0,adsr.decay or 0,adsr.sustain or 1,adsr.release or 0
end
local function adsrPreValues(a,d,s,t)
if a>0 and t<a then return t/a end
if d>0 and t<a+d then return 1-(1-s)*((t-a)/d) end
return s
end
local function refreshVoiceAdsr(v)
local a,d,s,r=adsrTimes(v.adsr,v.ctrl,v.adsrCtrl,v.key,v.velocity)
v.adsrA,v.adsrD,v.adsrS,v.adsrR=a,d,s,r
end
local function adsrAtVoice(v,t)
if not v.adsr and not v.adsrCtrl then return 1 end
local a,d,s,r=v.adsrA or 0,v.adsrD or 0,v.adsrS or 1,v.adsrR or 0
if v.keyoff and t>=v.keyoff then
if r<=0 then return 0 end
if v.releaseStart==nil then v.releaseStart=adsrPreValues(a,d,s,v.keyoff) end
local q=(t-v.keyoff)/r;if q>=1 then return 0 end
return min(v.releaseStart,1-q)
end
return adsrPreValues(a,d,s,t)
end
local function envelopeCurveT(env,q)
q=clamp(q,0,1)
local curve=env and env.curve
if curve and curve.kind=="curve" and #curve.data>=128 then return (curve.data[clamp(floor(q*127),0,127)+1] or 0)/127 end
return q
end
local function envelopeAtVoice(v,t)
local env=v.initialEnvelope
local value=1
if env and env.duration and env.duration>0 then
local q=envelopeCurveT(env,t/env.duration)
local from=(env.kind=="fadein") and 0 or 1
value=from*(1-q)+(env.target or 1)*q
elseif env then value=(env.kind=="fadein") and (env.target or 1) or (env.target or 1) end
if v.keyoff and t>=v.keyoff and v.postKeyoffEnvelope then
local post=v.postKeyoffEnvelope
if v._postEnvelopeStart==nil then v._postEnvelopeStart=value end
if post.duration and post.duration>0 then
local q=envelopeCurveT(post,(t-v.keyoff)/post.duration)
value=v._postEnvelopeStart*(1-q)+(post.target or 1)*q
else value=post.target or value end
end
return clamp(value,0,1)
end

local function noteVoices(project,pool,sdirEntries,song,setupId,outputRate)
local setup=project.setups[setupId];assert(setup,"portable MusyX: setup "..tostring(setupId).." missing")
local chan={}
local relevant={[1]=true,[7]=true,[10]=true,[20]=true,[22]=true,[23]=true,[24]=true,[64]=true,[91]=true,[93]=true}
for ch=0,15 do
local src=setup[ch] or {program=0,volume=127,pan=64,reverb=0,chorus=0}

local ctrl={[1]=0,[7]=127,[10]=64,[91]=src.reverb or 0,[93]=src.chorus or 0}
chan[ch]={program=src.program,volume=src.volume,pan=src.pan,reverb=src.reverb or 0,chorus=src.chorus or 0,
pitchWheel=0,pitchRangeCents=200,rpnMsb=127,rpnLsb=127,ctrl=ctrl,automation={}}
end
local voices={};local lastSec=0;local noteOwners={}

local function pushAuto(st,sec,ctrl,value)
st.ctrl[ctrl]=value
if ctrl==101 then st.rpnMsb=value
elseif ctrl==100 then st.rpnLsb=value
elseif ctrl==6 and st.rpnMsb==0 and st.rpnLsb==0 then
st.pitchRangeCents=math.max(0,tonumber(value) or 2)*100
st.automation[#st.automation+1]={sec=sec,ctrl=129,value=st.pitchRangeCents}
elseif ctrl==38 and st.rpnMsb==0 and st.rpnLsb==0 then
local semis=math.floor((tonumber(st.pitchRangeCents) or 200)/100)
st.pitchRangeCents=semis*100+math.min(99,math.max(0,tonumber(value) or 0))
st.automation[#st.automation+1]={sec=sec,ctrl=129,value=st.pitchRangeCents}
end
if relevant[ctrl] or ctrl==128 then st.automation[#st.automation+1]={sec=sec,ctrl=ctrl,value=value} end
if ctrl==7 then st.volume=value elseif ctrl==10 then st.pan=value elseif ctrl==91 then st.reverb=value elseif ctrl==93 then st.chorus=value
elseif ctrl==128 then st.pitchWheel=value end
end
for eventId,ev in ipairs(song.events) do
local st=chan[ev.ch] or chan[0];local evSec=tickSeconds(song,ev.tick)
if ev.kind=="program" then st.program=ev.program
elseif ev.kind=="pitch" then pushAuto(st,evSec,128,ev.value)
elseif ev.kind=="ctrl" then pushAuto(st,evSec,ev.ctrl,ev.value)
elseif ev.kind=="note" and ev.velocity>0 then
noteOwners[ev.ch]=noteOwners[ev.ch] or {}
local owner={id=eventId,key=ev.key,sec=evSec}
local previous=noteOwners[ev.ch][ev.key]
if previous then previous.retriggerSec=evSec end
noteOwners[ev.ch][ev.key]=owner
local page=((ev.ch==9) and project.drum or project.normal)[st.program]
if page then
local mappings=resolveObject(pool,page.obj,ev.key)
local noteStartSec=evSec;local offSec=tickSeconds(song,ev.tick+ev.length)
if noteStartSec>lastSec then lastSec=noteStartSec end
for _,map in ipairs(mappings) do
local spec=compileMacro(pool,map.macro)
local entry=spec and spec.sampleId and sdirEntries[spec.sampleId]
if entry then
local preDelay=0
for _,wait in ipairs(spec.preStartWait or {}) do
preDelay=preDelay+macroSeconds(song,ev.tick,wait.msSwitch,wait.value)
end
local startSec=noteStartSec+preDelay
if startSec>lastSec then lastSec=startSec end
local macroKey=clamp(ev.key+(map.transpose or 0),0,127)
local pitchCents=pitchAtSampleStart(macroKey,spec)
local key=clamp(floor(pitchCents/100+0.5),0,127)
local basePitch=(entry.pitch==0 and 60 or entry.pitch)*100
local ratio=pow(2,(pitchCents-basePitch)/1200)
local macroVol=1
if spec.volumeScale then
local vs=spec.volumeScale;local sourceVel=ev.velocity
local eval=clamp(floor(sourceVel*vs.scale/127+vs.add),0,127)
local curve=pool.tables[vs.tableId]
if curve and curve.kind=="curve" and #curve.data>=128 then macroVol=(curve.data[eval+1] or 0)/127 else macroVol=eval/127 end
elseif spec.volumeScaleDls then
local vs=spec.volumeScaleDls;macroVol=ev.velocity*vs.scale/4096/127
end

local keyoff=max(0,offSec-startSec)
local ctrl={};for k,v in pairs(st.ctrl) do ctrl[k]=v end
local vib=nil
if spec.vibrato then
vib={level=spec.vibrato.level,modwheel=spec.vibrato.modwheel,period=macroSeconds(song,ev.tick,spec.vibrato.msSwitch,spec.vibrato.value)}
end
local initialEnvelope=nil
if type(spec.initialEnvelope)=="table" then
local target,curve=macroScaledValue(pool,spec.initialEnvelope,ev.velocity)
initialEnvelope={kind=spec.initialEnvelope.kind,target=target,curve=curve,duration=macroSeconds(song,ev.tick,spec.initialEnvelope.msSwitch,spec.initialEnvelope.value)}
end
local postKeyoffEnvelope=nil
if type(spec.postKeyoffEnvelope)=="table" then
local target,curve=macroScaledValue(pool,spec.postKeyoffEnvelope,ev.velocity)
postKeyoffEnvelope={kind=spec.postKeyoffEnvelope.kind,target=target,curve=curve,duration=macroSeconds(song,ev.tick,spec.postKeyoffEnvelope.msSwitch,spec.postKeyoffEnvelope.value)}
end

local resolvedVolume=clamp((st.volume or 127)/127,0,1)
voices[#voices+1]={noteOwner=owner,midiKey=ev.key,noteEventId=eventId,startSec=startSec,startFrame=floor(startSec*outputRate+0.5),nominalKeyoff=keyoff,keyoff=nil,channel=ev.ch,
sampleId=spec.sampleId,sampleOffset=scaledSampleOffset(spec,ev.velocity),baseStep=entry.rate*ratio/outputRate,velocity=ev.velocity,macroVolume=macroVol,dlsVol=spec.dlsVol,
objectVolume=1,initialUserVol=resolvedVolume,targetUserVol=resolvedVolume,userVol=resolvedVolume,
pan=clamp(tonumber(st.pan) or 64,0,127),pitchWheel=tonumber(st.pitchWheel) or 0,pitchRangeCents=tonumber(st.pitchRangeCents) or 200,reverb=st.reverb or 0,chorus=st.chorus or 0,
adsr=spec.adsr,adsrCtrl=spec.adsrCtrl,ctrl=ctrl,
initialEnvelope=initialEnvelope,postKeyoffEnvelope=postKeyoffEnvelope,waitSampleEnd=spec.waitSampleEnd,vibrato=vib,key=key,keygroup=spec.keygroup,
automation=st.automation,autoIndex=#st.automation+1}
end
end
end
end
end
for _,v in ipairs(voices) do
if v.noteOwner and v.noteOwner.retriggerSec then
v.retriggerKeyoff=max(0,v.noteOwner.retriggerSec-v.startSec)
end
v.noteOwner=nil
refreshVoiceAdsr(v);v.userSlewStep=1/max(1,outputRate*0.005);v.reverbGain=lookupVolume(clamp((v.reverb or 0)/127,0,1),v.dlsVol) end
table.sort(voices,function(a,b)
if a.startFrame~=b.startFrame then return a.startFrame<b.startFrame end
if a.noteEventId~=b.noteEventId then return (a.noteEventId or 0)<(b.noteEventId or 0) end
return (a.sampleId or 0)<(b.sampleId or 0)
end)
return voices,lastSec
end

local function sfxVoices(project,pool,sdirEntries,sfxId,outputRate)
local entry=project and project.entries and project.entries[tonumber(sfxId)]
if not entry then return nil,"GameSound id "..tostring(sfxId).." missing from SFXGroup" end
local key=clamp(tonumber(entry.key) or 60,0,127)
local velocity=clamp(tonumber(entry.velocity) or 127,0,127)
local mappings=resolveObject(pool,entry.obj,key)
local voices={}
for _,map in ipairs(mappings or {}) do
local spec=compileMacro(pool,map.macro)
local sampleEntry=spec and spec.sampleId and sdirEntries[spec.sampleId]
if sampleEntry then
local macroKey=clamp(key+(map.transpose or 0),0,127)
local pitchCents=pitchAtSampleStart(macroKey,spec)
local resolvedKey=clamp(floor(pitchCents/100+0.5),0,127)
local basePitch=(sampleEntry.pitch==0 and 60 or sampleEntry.pitch)*100
local ratio=pow(2,(pitchCents-basePitch)/1200)
local macroVol=1
if spec.volumeScale then
local vs=spec.volumeScale
local eval=clamp(floor(velocity*vs.scale/127+vs.add),0,127)
local curve=pool.tables[vs.tableId]
if curve and curve.kind=="curve" and #curve.data>=128 then macroVol=(curve.data[eval+1] or 0)/127 else macroVol=eval/127 end
elseif spec.volumeScaleDls then
macroVol=velocity*spec.volumeScaleDls.scale/4096/127
end
local ctrl={[1]=0,[7]=127,[10]=64,[91]=0,[93]=0}
local initialEnvelope=nil
if type(spec.initialEnvelope)=="table" then
local target,curve=macroScaledValue(pool,spec.initialEnvelope,velocity)
initialEnvelope={kind=spec.initialEnvelope.kind,target=target,curve=curve,duration=(spec.initialEnvelope.msSwitch and (spec.initialEnvelope.value or 0)/1000 or 0)}
end
local vib=nil
if spec.vibrato then
vib={level=spec.vibrato.level,modwheel=spec.vibrato.modwheel,period=(spec.vibrato.value or 0)/1000}
end
local baseUser=clamp(tonumber(map.volume) or 1,0,1)
local voice={startSec=0,startFrame=0,keyoff=nil,sampleId=spec.sampleId,sampleOffset=scaledSampleOffset(spec,velocity),
baseStep=sampleEntry.rate*ratio/outputRate,velocity=velocity,macroVolume=macroVol,dlsVol=spec.dlsVol,
objectVolume=baseUser,initialUserVol=baseUser,targetUserVol=baseUser,userVol=baseUser,
pan=tonumber(entry.pan) or 64,pitchWheel=0,reverb=0,chorus=0,adsr=spec.adsr,adsrCtrl=spec.adsrCtrl,ctrl=ctrl,
initialEnvelope=initialEnvelope,waitSampleEnd=spec.waitSampleEnd,vibrato=vib,key=resolvedKey,keygroup=spec.keygroup,
automation={},autoIndex=1}
refreshVoiceAdsr(voice);voice.userSlewStep=1/max(1,outputRate*0.005);voice.reverbGain=0
voices[#voices+1]=voice
end
end
if #voices==0 then return nil,"GameSound id "..tostring(sfxId).." resolved no playable SoundMacro sample" end
table.sort(voices,function(a,b)return (a.sampleId or 0)<(b.sampleId or 0) end)
return voices,nil,entry
end

local function delayLine(tap)
tap=max(1,floor(tap));local n=tap+2;local data={};for i=1,n do data[i]=0 end
return {n=n,data=data,inp=1,out=((0-tap)%n)+1,last=0}
end
local function newReverb(rate)
local ratio=rate/32000
local function comb(delay)
local tap=max(1,floor(delay*ratio));local line=delayLine(tap);line.coef=pow(10,tap*-3/(3*rate));return line
end
local function channel()
local preN=max(1,floor(rate*0.1)-1);local pre={};for i=1,preN do pre[i]=0 end
return {comb1=comb(1789),comb2=comb(1999),ap1=delayLine(433*ratio),ap2=delayLine(149*ratio),low=0,pre=pre,preN=preN,preP=1}
end
return {channel(),channel()}
end
local ALLPASS,DAMPING,WET,DRY=0.5,0.55,0.48,0.12
local function reverbBlock(c,input,out,n)
local pre,preN,preP=c.pre,c.preN,c.preP
local a,b,p,q=c.comb1,c.comb2,c.ap1,c.ap2
local ad,an,ai,ao,ak,al=a.data,a.n,a.inp,a.out,a.coef,a.last
local bd,bn,bi,bo,bk,bl=b.data,b.n,b.inp,b.out,b.coef,b.last
local pd,pn,pi,po,pl=p.data,p.n,p.inp,p.out,p.last
local qd,qn,qi,qo,ql=q.data,q.n,q.inp,q.out,q.last
local low=c.low
for i=1,n do
local x=input[i]
local late=pre[preP];pre[preP]=x;preP=preP+1;if preP>preN then preP=1 end
ad[ai]=ak*al+late;bd[bi]=bk*bl+late
al=ad[ao];bl=bd[bo]
ai=ai+1;if ai>an then ai=1 end
ao=ao+1;if ao>an then ao=1 end
bi=bi+1;if bi>bn then bi=1 end
bo=bo+1;if bo>bn then bo=1 end
local v=ALLPASS*pl+al+bl
pd[pi]=v;local d=pl-ALLPASS*v;pl=pd[po]
pi=pi+1;if pi>pn then pi=1 end
po=po+1;if po>pn then po=1 end
low=DAMPING*low+d*0.3
v=ALLPASS*ql+low
qd[qi]=v;d=ql-ALLPASS*v;ql=qd[qo]
qi=qi+1;if qi>qn then qi=1 end
qo=qo+1;if qo>qn then qo=1 end
out[i]=out[i]+WET*d+DRY*x
end
c.preP,c.low=preP,low
a.inp,a.out,a.last=ai,ao,al;b.inp,b.out,b.last=bi,bo,bl
p.inp,p.out,p.last=pi,po,pl;q.inp,q.out,q.last=qi,qo,ql
end
local function updatePan(v)

local front=clamp((tonumber(v.pan) or 64)/64-1,-1,1)
v.left=sqrt(-front*0.5+0.5);v.right=sqrt(front*0.5+0.5)
end
local function applyAutomation(v,absSec)
local list=v.automation or {};local i=v.autoIndex or 1
while i<=#list and (list[i].sec or 0)<=absSec+1e-9 do
local e=list[i];v.ctrl[e.ctrl]=e.value
if e.ctrl==7 then v.targetUserVol=clamp(e.value/127,0,1)
elseif e.ctrl==10 then v.pan=e.value;updatePan(v)
elseif e.ctrl==91 then v.reverb=e.value;v.reverbGain=lookupVolume(clamp(e.value/127,0,1),v.dlsVol)
elseif e.ctrl==1 and v.vibrato then v.mod=e.value
elseif e.ctrl==128 then v.pitchWheel=clamp(tonumber(e.value) or 0,-1,1)
elseif e.ctrl==129 then v.pitchRangeCents=math.max(0,tonumber(e.value) or 200)
elseif e.ctrl==64 and e.value<64 and v._pendingSustainKeyoff then
v.keyoff=math.max(0,absSec-(tonumber(v.startSec) or 0));v._pendingSustainKeyoff=nil
end
if v.adsrCtrl and (e.ctrl==v.adsrCtrl.attack or e.ctrl==v.adsrCtrl.decay or e.ctrl==v.adsrCtrl.sustain or e.ctrl==v.adsrCtrl.release) then refreshVoiceAdsr(v) end
i=i+1
end
v.autoIndex=i
end
local BLOCK,SLICE=512,32
local PCM_BATCH=192
local PCM_FORMAT=string.rep("h",PCM_BATCH)
local packData,unpackArgs=love.data.pack,table.unpack or unpack
local function voiceGain(v,t)
local env=(v.adsr or v.adsrCtrl) and adsrAtVoice(v,t) or 1
if env<=0 and v.keyoff then return 0,true end
local curve=(v.initialEnvelope or (v.keyoff and v.postKeyoffEnvelope)) and envelopeAtVoice(v,t) or 1
return lookupVolume(clamp(v.userVol*(v.macroVolume or 1)*curve*env*(v.velocity/127),0,1),v.dlsVol),false
end
local function vibratoCents(v,t)
local vib=v.vibrato
if not (vib and vib.period and vib.period>0) then return 0 end
local scale=vib.modwheel and (v.ctrl[1] or 0)/127 or 1
if scale==0 then return 0 end
local phase=(t/vib.period)%1
local wave=phase<0.25 and phase/0.25 or phase>=0.75 and (phase-0.75)/0.25-1 or (phase-0.25)/0.5*-2+1
return (vib.level or 0)*wave*scale
end
local function startVoice(v,sample,offset)
local pos=max(0,tonumber(v.sampleOffset) or 0)
v.table,v.limit,v.ring=sample.head,sample.limit,false
if sample.looped then
if pos>=sample.loopEnd then pos=(pos-sample.loopStart)%sample.span;v.table,v.limit,v.ring=sample.ring,sample.ringLength,true end
else pos=min(pos,sample.count) end
v.sample=sample;v.pos=pos;v.localStart=offset
updatePan(v)
end
local function renderVoice(v,mixer,frame,n,rate,L,R,EL,ER)
local i=v.localStart;v.localStart=0
while i<n do
local at=frame+i;local count=min(SLICE,n-i)
if v.killFrame then
if at>=v.killFrame then return false end
count=min(count,v.killFrame-at)
end
local t,sec=(at-v.startFrame)/rate,at/rate
local event=v.automation and v.automation[v.autoIndex or 1]
if event and (event.sec or 0)<=sec+1e-9 then applyAutomation(v,sec);event=v.automation[v.autoIndex] end
if event then count=max(1,min(count,ceil((event.sec-1e-9)*rate)-at)) end
local request=v.nominalKeyoff
if v.retriggerKeyoff then request=min(request or v.retriggerKeyoff,v.retriggerKeyoff) end
if v.keyoff==nil and request and t>=request then
if (tonumber(v.ctrl and v.ctrl[64]) or 0)>=64 then v._pendingSustainKeyoff=true else v.keyoff=request end
elseif v.keyoff==nil and request then count=max(1,min(count,ceil((request-t)*rate))) end
if not v.gainL then local g=voiceGain(v,t);v.gainL,v.gainR=g*v.left,g*v.right end
if v.targetUserVol~=v.userVol then
local step=v.userSlewStep*count
if v.targetUserVol<v.userVol then v.userVol=max(v.targetUserVol,v.userVol-step) else v.userVol=min(v.targetUserVol,v.userVol+step) end
end
local gain,ended=voiceGain(v,t+count/rate)
local gl,gr=v.gainL,v.gainR
local dl,dr=(gain*v.left-gl)/count,(gain*v.right-gr)/count
v.gainL,v.gainR=gain*v.left,gain*v.right
local step=v.baseStep
local cents=vibratoCents(v,t+count/rate*.5)+(tonumber(v.pitchWheel) or 0)*(tonumber(v.pitchRangeCents) or 200)
if cents~=0 then step=step*pow(2,cents/1200) end
local silent=gl==0 and gr==0 and dl==0 and dr==0
local first,stop=i+1,i+count
while first<=stop do
if v.pos>=v.limit then
local sample=v.sample
if not sample.looped then return false end
if v.ring then v.pos=v.pos%v.limit
else v.pos=(v.pos-sample.loopStart)%sample.span;v.table,v.limit,v.ring=sample.ring,sample.ringLength,true end
end
local last=min(stop,first+max(1,ceil((v.limit-v.pos)/step))-1)
local m=last-first+1
if silent then v.pos=v.pos+step*m
else
v.pos=mixer(v.table,v.pos,step,first,last,L,R,EL,ER,gl,gr,dl,dr,v.reverbGain or 0)
gl=gl+dl*m;gr=gr+dr*m
end
first=last+1
end
if ended then return false end
i=i+count
end
return true
end
local function encodePcm(blocks,gain)
local out,values,clipped={},{},0
local fill=0
for _,block in ipairs(blocks) do
for i=1,#block do
local x=block[i]*gain
if x>1 then x=1;clipped=clipped+1 elseif x<-1 then x=-1;clipped=clipped+1 end
fill=fill+1;values[fill]=x>=0 and floor(x*32767+0.5) or ceil(x*32768-0.5)
if fill==PCM_BATCH then out[#out+1]=packData("string",PCM_FORMAT,unpackArgs(values,1,fill));fill=0 end
end
end
if fill>0 then out[#out+1]=packData("string",string.rep("h",fill),unpackArgs(values,1,fill)) end
return table.concat(out),clipped
end
local function renderPcm(sdir,samp,voices,rate,opts,progress,sampleCache)
local mixer=qualityName(opts)=="fast" and mixFast or mixHigh
local active,blocks,nextVoice,frame={},{},1,0
local minFrames=opts.minFrames or 0
local total=opts.exactFrames or max(rate,minFrames,floor((opts.lastSec+(opts.maxTail or 6))*rate+0.5))
local quiet=floor((opts.lastSec+(opts.releaseFloor or 1))*rate)
local peak,reverb=0,newReverb(rate)
local L,R,EL,ER={},{},{},{}
while frame<total do
local n=min(BLOCK,total-frame)
for i=1,n do L[i]=0;R[i]=0;EL[i]=0;ER[i]=0 end
while nextVoice<=#voices and voices[nextVoice].startFrame<frame+n do
local v=voices[nextVoice]
if v.startFrame>=frame then
if v.keygroup and v.keygroup.group and v.keygroup.group~=0 and v.keygroup.killNow then
for _,old in ipairs(active) do
if old.keygroup and old.keygroup.group==v.keygroup.group then old.killFrame=min(old.killFrame or v.startFrame,v.startFrame) end
end
end
startVoice(v,decodeDsp(sdir._raw,samp,sdir[v.sampleId],sampleCache),v.startFrame-frame)
active[#active+1]=v
end
nextVoice=nextVoice+1
end
local kept=0
for i=1,#active do
local v=active[i];active[i]=nil
if renderVoice(v,mixer,frame,n,rate,L,R,EL,ER) then kept=kept+1;active[kept]=v end
end
reverbBlock(reverb[1],EL,L,n);reverbBlock(reverb[2],ER,R,n)
local block={}
for i=1,n do
local l,r=L[i],R[i]
block[i*2-1]=l;block[i*2]=r
peak=max(peak,l,-l,r,-r)
end
blocks[#blocks+1]=block;frame=frame+n
if progress and frame%(rate*4)<BLOCK then progress(frame,total) end
if not opts.exactFrames and nextVoice>#voices and kept==0 and frame>=minFrames and frame>quiet then break end
end
local gain=opts.normalize and peak>1 and .98/peak or 1
local pcm,clipped=encodePcm(blocks,gain)
return pcm,{frames=frame,sourcePeak=peak,peak=peak*gain,outputGain=gain,voices=#voices,clipped=clipped}
end

function P.prepare(payload)
assert(type(payload)=="table" and type(payload.music)=="table","portable MusyX: payload missing")
local project=parseProject(payload.music.proj);local pool=parsePool(payload.music.pool);local sdir=parseSdir(payload.music.sdir)
sdir._raw=payload.music.sdir
return {project=project,pool=pool,sdir=sdir,samp=payload.music.samp,sampleCache={}}
end

function P.prepareSfx(payload)
assert(type(payload)=="table" and type(payload.sfx)=="table","portable MusyX SFX: payload missing")
local project=parseSfxProject(payload.sfx.proj);local pool=parsePool(payload.sfx.pool);local sdir=parseSdir(payload.sfx.sdir)
sdir._raw=payload.sfx.sdir
return {project=project,pool=pool,sdir=sdir,samp=payload.sfx.samp,sampleCache={}}
end

function P.hasSfx(ctx,id)
return type(ctx)=="table" and type(ctx.project)=="table" and type(ctx.project.entries)=="table"
and ctx.project.entries[math.floor(tonumber(id) or -1)]~=nil
end

function P.renderSfx(ctx,sfxId,outputRate,progress,opts)
opts=type(opts)=="table" and opts or {}
assert(type(ctx)=="table" and type(ctx.project)=="table","portable MusyX SFX: context missing")
outputRate=tonumber(outputRate) or 32000
sfxId=math.floor(tonumber(sfxId) or -1);assert(sfxId>=0,"portable MusyX SFX: invalid GameSound id")
local voices,why,entry=sfxVoices(ctx.project,ctx.pool,ctx.sdir,sfxId,outputRate)
assert(voices,why)

local turn
for _,v in ipairs(voices) do local s=ctx.sdir[v.sampleId];if s and s.looped then turn=math.max(turn or 0,s.loopLength/(v.baseStep*outputRate)) end end
local pcm,stats=renderPcm(ctx.sdir,ctx.samp,voices,outputRate,{maxTail=tonumber(opts.seconds) or 4,releaseFloor=.08,lastSec=0,quality=opts.quality},progress,ctx.sampleCache)
local wav=wav16(pcm,outputRate,2);assert(validWav(wav),"portable MusyX SFX: generated invalid WAV")
return wav,{frames=stats.frames,peak=stats.peak,voices=stats.voices,rate=outputRate,clipped=stats.clipped,sfxId=sfxId,entry=entry,loopSeconds=turn,quality=qualityName(opts)}
end

-- A SoundMacro that starts other macros beside itself or several samples in a row; renderSfx plays only one
-- sample of each. Every sample start becomes a voice that ends where the next one of the same macro begins.
local function layeredVoices(ctx,entry,rate)
local voices={}
local function walk(id,key,at,depth)
local data=assert(ctx.pool.macros[id],"portable MusyX: SoundMacro "..id.." missing")
assert(depth<8,"portable MusyX: SoundMacro nesting too deep")
local volume,pan,cents,open=1,tonumber(entry.pan) or 64,key*100,nil
for o=1,#data-7,8 do
local c=reverseWords8(data:sub(o,o+7));local op=c:byte(1)
if op==0 then break
elseif op==0x08 then walk(u16le(c,3),clamp(key+s8(c,2),0,127),at,depth+1)
elseif op==0x0e then pan=c:byte(2)
elseif op==0x19 then cents=s8(c,2)*100+s8(c,3)
elseif op==0x40 then volume=clamp(u16le(c,3)/100,0,1)
elseif op==0x10 then
local sample=assert(ctx.sdir[u16le(c,2)],"portable MusyX: layered sample missing")
local step=sample.rate*pow(2,(cents-(sample.pitch==0 and 60 or sample.pitch)*100)/1200)/rate
if open then open.killFrame=floor(at*rate+.5) end
open={startSec=at,startFrame=floor(at*rate+.5),sampleId=u16le(c,2),baseStep=step,velocity=tonumber(entry.velocity) or 127,
macroVolume=1,initialUserVol=volume,targetUserVol=volume,userVol=volume,userSlewStep=1,pan=pan,reverbGain=0,
ctrl={[1]=0,[7]=127,[10]=64,[91]=0,[93]=0},automation={},autoIndex=1,
seconds=not sample.looped and sample.count/(step*rate) or nil}
voices[#voices+1]=open
elseif op==0x07 then
local wait=u16le(c,7)
if wait==65535 then break end
wait=wait/1000
-- The fourth byte also ends the wait when the sample is over.
if c:byte(4)~=0 and open and open.seconds then wait=min(wait,max(0,open.startSec+open.seconds-at)) end
at=at+wait
end
end
end
walk(entry.obj,tonumber(entry.key) or 60,0,0)
assert(#voices>0,"portable MusyX: layered sound has no samples")
table.sort(voices,function(a,b)
if a.startFrame~=b.startFrame then return a.startFrame<b.startFrame end
return a.sampleId<b.sampleId
end)
return voices
end
function P.renderLayeredSfx(ctx,sfxId,outputRate,progress,opts)
local entry=assert(ctx.project.entries[sfxId],"portable MusyX SFX: unknown sound "..tostring(sfxId))
local voices=layeredVoices(ctx,entry,outputRate)
local pcm,stats=renderPcm(ctx.sdir,ctx.samp,voices,outputRate,{maxTail=4,releaseFloor=.08,lastSec=voices[#voices].startSec,
normalize=true,quality=opts and opts.quality},progress,ctx.sampleCache)
return wav16(pcm,outputRate,2),stats
end

function P.renderSong(ctx,sequence,setupId,loopSpec,outputRate,progress,opts)
opts=type(opts)=="table" and opts or {}
outputRate=tonumber(outputRate) or 22050
local song=parseSong(sequence)
local loopOut=nil
if loopSpec then
if loopSpec==true or loopSpec=="source" then
assert(tonumber(song.loopStartTick) and song.loopStartTick>0,
"portable MusyX: source song has no single authoritative loop-start tick")
loopOut=floor(tickSeconds(song,song.loopStartTick)*outputRate+0.5)
else

loopOut=floor((assert(tonumber(loopSpec),"portable MusyX: invalid loop specification"))*outputRate/48000+0.5)
end
end
local loopEndOut=nil
if loopOut and song.loopEndTick then
loopEndOut=floor(tickSeconds(song,song.loopEndTick)*outputRate+0.5)
if loopEndOut<=loopOut then loopEndOut=nil end
end
local voices,lastSec=noteVoices(ctx.project,ctx.pool,ctx.sdir,song,setupId,outputRate)
local pcm,stats=renderPcm(ctx.sdir,ctx.samp,voices,outputRate,{quality=opts.quality,lastSec=lastSec,normalize=true,
exactFrames=loopEndOut,minFrames=loopOut and loopOut+outputRate*6 or outputRate*2},progress,ctx.sampleCache)
local frames=stats.frames
stats.voiceRenderer="midi-note-ownership-v2";stats.rate=outputRate;stats.quality=qualityName(opts)
if loopOut then
assert(loopOut>0 and loopOut<frames,("portable MusyX: scaled loop frame %d outside render %d"):format(loopOut,frames))
local cut=loopOut*4
local loopEndFrame=loopEndOut and min(loopEndOut,frames) or frames
assert(loopEndFrame>loopOut,"portable MusyX: empty loop segment")
local intro=wav16(pcm:sub(1,cut),outputRate,2)
local loop=wav16(pcm:sub(cut+1,loopEndFrame*4),outputRate,2)
assert(validWav(intro) and validWav(loop),"portable MusyX: generated invalid theme WAV")
stats.loopStartFrame=loopOut;stats.sourceLoopStartTick=song.loopStartTick
stats.loopEndFrame=loopEndFrame;stats.sourceLoopEndTick=song.loopEndTick
return intro,loop,stats
end
local wav=wav16(pcm,outputRate,2);assert(validWav(wav),"portable MusyX: generated invalid WAV")
return wav,nil,stats
end

function P.renderAll(payload,send)
send=send or function()end
local rate=tonumber(payload.sampleRate) or 22050
local renderOpts={quality=payload.quality}
local ctx=P.prepare(payload)
local complete=0
for i,song in ipairs(payload.songs or {}) do
local source=tostring(song.source or ("song "..i));send({kind="source",source=source})
local intro,loop,stats=P.renderSong(ctx,assert(song.sequence,source..": sequence missing"),assert(tonumber(song.setup),source..": setup missing"),true,rate,
function(frame,total) send({kind="heartbeat",source=source,frame=frame,total=total}) end,renderOpts)
assert(stats.peak>0.00001,source..": portable synthesis produced silence")
send({kind="asset",source=source.." intro",path=song.introPath,bytes=intro,stats=stats});complete=complete+1
send({kind="asset",source=source.." loop",path=song.loopPath,bytes=loop,stats=stats});complete=complete+1
intro=nil;loop=nil;if collectgarbage then pcall(collectgarbage,"step",300) end
end
for i,shot in ipairs(payload.oneShots or {}) do
local source=tostring(shot.source or ("one-shot "..i));send({kind="source",source=source})
local wav,_,stats=P.renderSong(ctx,assert(shot.sequence,source..": sequence missing"),assert(tonumber(shot.setup),source..": setup missing"),nil,rate,
function(frame,total) send({kind="heartbeat",source=source,frame=frame,total=total}) end,renderOpts)
assert(stats.peak>0.00001,source..": portable synthesis produced silence")
send({kind="asset",source=source,path=shot.outputPath,bytes=wav,stats=stats});complete=complete+1
wav=nil;if collectgarbage then pcall(collectgarbage,"step",300) end
end
return {complete=complete,rate=rate,quality=qualityName(renderOpts),renderer="Lua MusyX / "..qualityName(renderOpts).." / 48 kHz source timing"}
end

P.validWav=validWav
local function adler(bytes)
local a,b=1,0
for start=1,#bytes,4096 do
for i=start,min(#bytes,start+4095) do a=a+bytes:byte(i);b=b+a end
a=a%65521;b=b%65521
end
return string.format("%08x",b*65536+a)
end
-- New files go straight to the cache from the worker; the caller then only records them.
local function store(paths,wav)
for _,path in ipairs(paths) do
local ok,why=job.cache:write(path,wav);assert(ok,why)
local info=job.cache:info(path);assert(info and tonumber(info.size)==#wav,"short write: "..path)
end
return #wav
end
function P.renderJob(input,progress,prepared)
assert(type(input)=="table","audio job input missing")
if input.mode=="probe" then return {assetIO=type(job)=="table" and type(job.cache)=="table",jitEnabled=jit and jit.status and jit.status() or false}end
local lastWrite=0
local function heartbeat(frame,total)
if progress then progress(frame,total)end
if type(job)=="table" and input.progressPath and love and love.timer then
local current=love.timer.getTime()
if current-lastWrite>=1 then
lastWrite=current
pcall(job.cache.write,job.cache,input.progressPath,("%d\t%d"):format(frame,total))
end
end
end
if input.mode=="song" then
local ctx=prepared or P.prepare({music=input.music})
local intro,loop,stats=P.renderSong(ctx,input.sequence,input.setup,input.loop,input.rate,heartbeat,{quality=input.quality})
if input.direct and type(job)=="table" then
local files={{path=input.introPath or input.outputPath,wav=intro},{path=input.loopPath,wav=loop}}
for i=#files,1,-1 do local f=files[i]
if f.wav then f.size=store({f.path},f.wav);f.sum=adler(f.wav);f.wav=nil else files[i]=nil end
end
return {files=files,stats=stats}
end
return {intro=intro,loop=loop,stats=stats}
elseif input.mode=="sfx" then
local ctx=prepared or P.prepareSfx({sfx=input.sfx});local rows={}
for _,id in ipairs(input.ids)do
local ok,wav,stats=pcall(P.renderSfx,ctx,id,input.rate,heartbeat,{quality=input.quality})
local size
if ok and input.outputs and input.outputs[id] and type(job)=="table" and stats.peak>0.000001 then size=store(input.outputs[id],wav);wav=nil end
rows[#rows+1]={id=id,ok=ok,size=size,wav=ok and wav or nil,stats=ok and stats or nil,error=not ok and tostring(wav)or nil}
end
return {rows=rows}
end
error("unknown audio job mode")
end
if type(jobInput)=="table" and jobInput.cbeAudioJob==1 then return P.renderJob(jobInput)end
return P
