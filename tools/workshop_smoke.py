from pathlib import Path
from lupa.lua51 import LuaRuntime
lua=LuaRuntime()
s=Path("Advisor.lua").read_text(encoding="utf8")
lua.execute("""
local a={L=function(x)return x end}
assert(loadfile("Recipes.lua"))("",a)
assert(loadfile("Workshop.lua"))("",a)
assert(loadfile("Market.lua"))("",a)
local w=a.workshop
local planning={}
"""+s[s.index('local treeRoles ='):s.index('-- Relative leveling')]+"""
local off,main,ench="INVTYPE_HOLDABLE","INVTYPE_WEAPON",0
function GetInventoryItemLink(_,slot) return "item:"..slot..":"..ench..":0" end
C_Item={GetItemInfo=function(link)
 local slot=tonumber(tostring(link):match("item:(%d+)"))
 return "Test",nil,nil,50,nil,nil,nil,nil,slot==17 and off or main,nil,nil,(slot==16 or slot==18) and 2 or 4,slot==18 and 2 or 1
end,GetItemInfoInstant=function() return 1,nil,nil,"" end}
function GetServerTime() return 100000 end
ForeverQuestAdvisorDB={marketSnapshot={}}
local db=ForeverQuestAdvisorDB.marketSnapshot
local count=0
for class,roles in pairs(treeRoles) do
 for spec,role in ipairs(roles) do
  local found={}
  for _,r in ipairs(w.enchants(role,{class=class,tree=spec},60)) do
   found[r.slot]=true
   if class=="MAGE" and spec==2 and r.slot==10 and r.spell then assert(r.spell==25078) end
   if not r.source then
    for i=1,#r.mats,2 do assert(a.materials[r.mats[i]]) end
   end
  end
  for _,slot in ipairs({1,2,3,5,7,8,9,10,15,16,17,18}) do assert(found[slot],class..slot) end
  count=count+1
 end
end
assert(count==27)
main,off="INVTYPE_2HWEAPON","INVTYPE_SHIELD"
local spells={}
for _,r in ipairs(w.enchants("fire",{class="MAGE",tree=2},42)) do
 spells[r.spell or 0]=true
end
assert(spells[1219580] and spells[1219581])
ench=22; assert(#w.enchants("fire",{},42)==0)
local v={mats=a.formulas[1249057]}
assert(not w.quote(v))
for i=1,#v.mats,2 do a.Market.record(db,v.mats[i],nil,2,100) end
assert(w.quote(v)==1200)
local jobs={}
C_Timer={After=function(t,f) jobs[#jobs+1]=f end}
C_TradeSkillUI={GetRecipeInfo=function(id) return {learned=id==12070} end}
local done=false
for _,r in ipairs(a.crafts) do assert(#r<=24 and #r%2==0 and #r>=6) end
w.scan(42,function() return true end,function(id) return {id=id,gain=2,level=40} end,function(rows)
 assert(rows[1].known and rows[1].gear.id==10021)
 assert(#rows[1].mats==8)
 done=true
end,function() return true end)
while #jobs>0 do table.remove(jobs,1)() end
assert(done)
print("27 specs, equipped slots, craft sorting, multi-material quote OK",#a.crafts)
""")
