local V=... or {}
local Tactics=V.MoveTactics
local F={}

function F.analyze(data,speciesRows)
local out={
types={},
stab={},
physical=0,special=0,status=0,
hasRecovery=0,hasSetup=0,hasStatus=0,hasPriority=0,
coverageTypes={},
}
for _,row in ipairs(speciesRows or {}) do
local def=data.pokemon and data.pokemon[row.species]
local memberTypes={}
if def and def.types then
for _,t in ipairs(def.types) do
out.types[t]=(out.types[t] or 0)+1
memberTypes[t]=true
end
end
local recovery,setup,status=false,false,false
for _,mv in ipairs(row.moves or {}) do
local id=type(mv)=="table" and mv.id or mv
local mdef=data.moves and data.moves[id]
if mdef then
local kind=Tactics and Tactics.kind(mdef,id)
if (tonumber(mdef.power) or 0)>0 then
local side=mdef.category or Tactics and Tactics.side(mdef) or "physical"
if side=="special" then out.special=out.special+1 else out.physical=out.physical+1 end
else out.status=out.status+1;status=true end
if mdef.type and (mdef.power or 0)>0 then
out.coverageTypes[mdef.type]=(out.coverageTypes[mdef.type] or 0)+1
if memberTypes[mdef.type] then out.stab[mdef.type]=(out.stab[mdef.type] or 0)+1 end
end
if Tactics and Tactics.isPriority(mdef,id) then out.hasPriority=out.hasPriority+1 end
if kind=="heal" or kind=="seed" then recovery=true end
if Tactics and Tactics.isSetup(mdef,id) then setup=true end
end
end
if recovery then out.hasRecovery=out.hasRecovery+1 end
if setup then out.hasSetup=out.hasSetup+1 end
if status then out.hasStatus=out.hasStatus+1 end
end
return out
end

return F
