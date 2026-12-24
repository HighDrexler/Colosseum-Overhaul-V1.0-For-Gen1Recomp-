local A={}

A.EXCLUDED_MOVES={
BIDE=true,COUNTER=true,MIRROR_COAT=true,MIRROR_MOVE=true,METRONOME=true,
MIMIC=true,SLEEP_TALK=true,FUTURE_SIGHT=true,BATON_PASS=true,
TRANSFORM=true,ATTRACT=true,PURSUIT=true,BEAT_UP=true,DESTINY_BOND=true,
NIGHTMARE=true,SKETCH=true,ROAR=true,WHIRLWIND=true,TELEPORT=true,

BIND=true,WRAP=true,FIRE_SPIN=true,CLAMP=true,
}
-- The same moves under the numbers the third generation knows them by.
A.EXCLUDED_NUMBERS={}
for _,id in ipairs({117,68,243,119,118,102,214,248,226,144,213,228,251,194,171,166,46,18,100,20,35,83,128,250,328}) do A.EXCLUDED_NUMBERS[id]=true end

function A.isMoveAllowed(moveId,moveDef,adapter)
if not moveId or A.EXCLUDED_MOVES[moveId] or A.EXCLUDED_NUMBERS[moveId] then return false end
if adapter and type(adapter.supports)=="function" then
local ok=adapter:supports(moveDef)
if not ok then return false end
end
return true
end

A.FRUSTRATION_CAPS={
statusMovesPerTeam=3,
sleepMovesPerTeam=2,
protectMovesPerTeam=2,
evasionMovesPerTeam=1,
stallMovesPerTeam=3,
}

A.ARCHETYPES={
{id="balanced",label="Balanced",
roles={"sweeper","wall","support","revenge_killer","pivot","cleric"}},
{id="hyper_offense",label="Hyper Offense",
roles={"sweeper","sweeper","wallbreaker","suicide_lead","sweeper"}},
{id="bulky_offense",label="Bulky Offense",
roles={"bulky_attacker","wallbreaker","pivot","sweeper","wall"}},
{id="stall",label="Stall",
roles={"wall","wall","cleric","support","phazer"}},
{id="setup_sweep",label="Setup Sweep",
roles={"setup_sweeper","support","wall","pivot","setup_sweeper"}},
{id="speed_control",label="Speed Control",
roles={"speed_control","sweeper","pivot","wall","support"}},
}

function A.pickArchetype(stream)
return stream:pick(A.ARCHETYPES)
end

return A
