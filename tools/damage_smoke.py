from lupa.lua51 import LuaRuntime
lua=LuaRuntime()
lua.execute("""
local event,now,payload
function CreateFrame() return {RegisterEvent=function()end,SetScript=function(_,_,cb)event=cb end} end
function GetTime() return now end
function UnitGUID(k)return k end
function CombatLogGetCurrentEventInfo()return unpack(payload) end
C_Spell={GetSpellInfo=function()return {castTime=3500}end}
function UnitAttackSpeed()return 2 end
function UnitRangedDamage()return 3 end
local a={L=function(x)return x end}
assert(loadfile("Damage.lua"))("",a)
local D=a.Damage
local function fire(e)event(nil,e) end
local function hit(e,who,id,school,dmg,over)
 payload={1,e,false,who,0,0,0,target or 0,0,0,0,id,"spell",school,dmg,over or 0,0,0,0,0,false}
 if e=="SWING_DAMAGE" then payload[13]=0;payload[18]=false end
 fire("COMBAT_LOG_EVENT_UNFILTERED")
end
local s=assert(io.open("Advisor.lua")):read("*a")
local roles=assert(loadstring(s:match("(local treeRoles =.-)%s*%-%- Relative leveling").." return treeRoles"))()
local n=0
for class,trees in pairs(roles) do
 for spec,role in ipairs(trees) do
    function UnitClass()return class,class end
    now=0;fire("PLAYER_REGEN_DISABLED")
    for i=1,20 do
        hit("SPELL_CAST_SUCCESS","player",33,4,0)
        hit("SPELL_DAMAGE","player",33,4,110,10)
        hit("SPELL_DAMAGE","pet",19,4,50)
        hit("SPELL_DAMAGE","other",33,4,10000)
    end
    now=60;fire("PLAYER_REGEN_ENABLED")
    assert(D.current() and D.current().dps==50 and D.current().pet==1000)
    assert(math.abs(D.predict({fire=3},{},role)-1)<.001)
    assert(D.predict({frost=10},{},role)==0)
    assert(D.predict({},{power=3},role)==-1)
    fire("TRAIT_CONFIG_UPDATED");assert(not D.current())
    n=n+1
 end
end
assert(n==27)
now=0;fire("PLAYER_REGEN_DISABLED")
hit("SPELL_CAST_SUCCESS","player",99,32,0)
for i=1,30 do
 hit("SPELL_PERIODIC_DAMAGE","player",99,32,20)
 hit("SWING_DAMAGE","player",100,1,0)
end
now=60;fire("PLAYER_REGEN_ENABLED")
assert(D.predict({shadow=60},{})==1)
assert(D.predict({dps=1},{})==1)
fire("PLAYER_EQUIPMENT_CHANGED");assert(not D.current())
now=61;fire("PLAYER_REGEN_DISABLED");hit("SPELL_DAMAGE","player",33,4,100)
now=66;fire("PLAYER_REGEN_ENABLED")
assert(not D.predict({power=30},{}))
fire("PLAYER_LEVEL_UP")
target="Creature-0-1-2-3-444-0000"
local talent=3
function UnitLevel()return 44 end
C_ClassTalents={GetActiveConfigID=function()return 1 end}
C_Traits={GetConfigInfo=function()return {treeIDs={99}} end,GetTreeNodes=function()return {10} end,
GetNodeInfo=function()return {activeRank=talent} end}
local ring="item:1"
function GetInventoryItemLink(_,i)if i==11 then return ring end end
function runTest(t,d)
 now=t;fire("PLAYER_REGEN_DISABLED")
 local mob=target
 target="player"
 hit("SPELL_AURA_APPLIED","player",100,1,"BUFF")
 now=t+5;hit("SPELL_AURA_REFRESH","player",100,1,"BUFF")
 now=t+12;hit("SPELL_AURA_REMOVED","player",100,1,"BUFF")
 target=mob
 for i=1,60 do hit("SPELL_DAMAGE","player",12,4,d) end
 now=t+60;fire("PLAYER_REGEN_ENABLED")
end
runTest(100,50)
assert(D.current().auras[100].seconds==12 and D.current().auras[100].count==2)
assert(D.pin())
ring="item:2"
fire("PLAYER_EQUIPMENT_CHANGED")
runTest(200,55)
local a1,b1,n1=D.compare()
assert(a1==50 and b1==55 and n1==1)
assert(not D.predict({special=1},{}))
talent=2;runTest(300,60);assert(not D.compare())
assert(D.pin())
target="Creature-0-1-2-3-555-0000"
runTest(400,60);assert(not D.compare())
local counted=0
a.recordKills=function(n,seconds) counted=counted+n;assert(seconds==9) end
now=500
fire("PLAYER_REGEN_DISABLED")
hit("SPELL_DAMAGE","player",133,4,50,-1)
hit("UNIT_DIED","other",0,0,0)
hit("UNIT_DIED","other",0,0,0)
now=509
fire("PLAYER_REGEN_ENABLED")
assert(counted==1)
local saved=D.current()
event(nil,"PLAYER_EQUIPMENT_CHANGED",20)
assert(saved==D.current(),"bag wiped DPS")
fire("TRAIT_CONFIG_UPDATED")
assert(saved==D.current(),"same talents wiped DPS")
ForeverQuestAdvisorDB={}
fire("PLAYER_LOGOUT")
assert(loadfile("Damage.lua"))("",a)
D=a.Damage
fire("PLAYER_ENTERING_WORLD")
assert(D.current() and D.current().total==saved.total,"reload lost DPS")
fire("PLAYER_LEVEL_UP")
a.recordKills=nil
for i=1,20 do
 now=600+4*i;fire("PLAYER_REGEN_DISABLED")
 hit("SPELL_DAMAGE","player",133,4,50,-1)
 now=now+3;fire("PLAYER_REGEN_ENABLED")
end
assert(D.current().ready,"short fights never qualify")
print("Talent isolation, proc duration, A/B gear swap and target guards OK")
print("27 role bindings, damage, pets, overkill, swing, DoT, sample gate and reset OK")
""")
