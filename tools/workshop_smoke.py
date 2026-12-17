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
local function kitList(role,lvl)
 local ids={}
 for _,r in ipairs(w.enchants(role,{},lvl)) do
  if r.kit then
   assert(r.slot==5 or r.slot==7 or r.slot==8 or r.slot==10)
   ids[r.kit]=r
  end
 end
 return ids
end
assert(kitList("fire",42)[252462] and not kitList("fire",42)[252487])
assert(kitList("caster",30)[252452] and kitList("ranged",42)[252463])
assert(not next(kitList("tank",42)))
for _,tier in ipairs({{15,252436,252437},{30,252452,252453},{40,252462,252463},{50,252487,252488}}) do
 local lvl,magic,physical=unpack(tier)
 assert(kitList("fire",lvl)[magic] and not kitList("fire",lvl-1)[magic])
 assert(kitList("agility",lvl)[physical] and not kitList("agility",lvl-1)[physical])
end
C_Item.GetItemCount=function(id) return id==252452 and 1 or 0 end
assert(kitList("fire",42)[252452].owned)
local savedInfo=C_Item.GetItemInfo
C_Item.GetItemInfo=function() return "Test",nil,nil,20 end
assert(not kitList("fire",42)[252462] and kitList("fire",42)[252452])
C_Item.GetItemInfo=savedInfo
C_Item.GetItemCount=nil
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
lua.execute("""
local a={L=function(x)return x end}
assert(loadfile("Recipes.lua"))("",a)
assert(loadfile("Workshop.lua"))("",a)
local w=a.workshop
local function noop() end
local function frame()
 local f={shown=true}
 function f:CreateTexture() return frame() end
 function f:Show() self.shown=true end
 function f:Hide() self.shown=false end
 function f:IsShown() return self.shown end
 function f:GetFrameLevel() return 1 end
 function f:SetText(s) self.value=s end
 return setmetatable(f,{__index=function()return noop end})
end
CreateFrame=frame
local panel=frame()
local function btn(parent,caption,width,fn)
 local b=frame();b.fill=frame();b.label=frame();b.click=fn
 return b
end
function UnitLevel()return 42 end
function GetMoney()return 50000 end
function GetInventoryItemLink()return "item:42:0:0" end
function GetServerTime() return 10 end
C_Item={GetItemInfo=function()return "Item",nil,nil,40 end,GetItemInfoInstant=function()return 1,nil,nil,nil,123 end}
C_Timer={After=function(t,f) f() end}
ForeverQuestAdvisorDB={marketSnapshot={[10]={price=500,at=10}}}
local plan={slotNames={[5]="Chest"},marketEligible=function()return false end}
local g={id=10,gain=2,level=40,equip="robe",name="Robe",priceFresh=true,price=500}
local dungeonRows
local function candidate(id) return id==10762 or id==9470 or id==17740 end
local function score(id)
 return {id=id,gain=4,level=id==10762 and 38 or 44,equip="robe",name="Drop"}
end
w.scan(42,candidate,score,function(rows) dungeonRows=rows end,function() return true end,true)
assert(#dungeonRows==2 and dungeonRows[1].gear.id==10762)
assert(dungeonRows[1].boss=="Amnennar the Coldbringer" and dungeonRows[2].dungeon=="Zul'Farrak")
w.scan(42,candidate,score,function() error("stale callback") end,function() return false end,true)
local delayed
local t,b=w.mount(panel,btn,frame,noop,tostring,noop,plan,function()return "fire",{class="MAGE",tree=2} end,score,frame(),
function() return {g} end,function(done) delayed=done;done({{title="Quest",active=true,upgrade=g}}) end,{robe={5}},noop,noop)
plan.marketEligible=candidate
panel.openGear(7);panel.openGear(1)
plan.slotFilter=8;panel.filterGear();plan.slotFilter=nil
plan.marketEligible=function()return false end
print("Dungeon boss, future level, cancellation and slot filtering OK")
panel.openGear(1);panel.openGear(2);panel.openGear(3);panel.openGear(4);panel.openGear(5)
assert(w.effect({spell=13746}):find("60"))
local x={gear=g,known=false,kind="Проверь рецепт",slot=5,cost=100,order=1}
local y={gear=g,known=true,slot=5,cost=120,order=2}
assert(w.rank({x,y},42,500,5,true)[1]==y)
assert(#w.rank({x,y},42,500,8,true)==0)
assert(loadfile("Training.lua"))("",a)
function GetProfessions() return nil,3 end
function GetProfessionInfo() return "Tailoring",0,200,225,0,0,197 end
function IsPlayerSpell(id) return id==3865 end
for _,lesson in ipairs(w.lessons(w.skills(),42)) do assert(lesson.spell~=12070) end
C_TradeSkillUI=nil
local lessons=w.lessons(w.skills(),42)
local found=false
for _,r in ipairs(lessons) do
 assert(r.spell~=3865 and r.profession==197)
 if r.spell==12070 then found=r.available and r.fee==4500 end
end
assert(found)
panel.openGear(6)
delayed({{title="stale",upgrade={}}})
panel.filterGear()
local snap=ForeverQuestAdvisorDB.marketSnapshot
snap[4339]={price=100,at=10}
snap[4338]={price=9,at=10}
local plan=w.planner()({mats={4339,6}})
assert(plan.total==270 and plan.flat[1]==4338 and plan.flat[2]==30)
snap[4338].price=21
assert(not w.planner()({mats={4339,6}}))
snap[4338].price=9
IsPlayerSpell=nil
assert(not w.planner()({mats={4339,6}}))
print("Combined gear panel, trainer and material savings OK")
""")

lua.execute("""
local planning={}
local compact={body={IsShown=function()return true end},IsShown=function()return true end}
local function InCombatLockdown()return false end
local function setCompactExpanded(v) compact.body.IsShown=function()return v end end
"""+s[s.index('function planning.gearFocus('):s.index('function planning.alignTracker(')]+s[s.index('function planning.fit('):s.index('local function draw(rows, note)')]+"""
planning.gearFocus(true);planning.gearFocus(true);assert(not compact.body:IsShown())
planning.gearFocus(false);assert(compact.body:IsShown())
setCompactExpanded(false);planning.gearFocus(true);planning.gearFocus(false);assert(not compact.body:IsShown())
local f={size=14,value="Можно взять"}
function f:GetFont()return "font",self.size,"" end
function f:SetFont(_,size)self.size=size end
function f:GetText()return self.value end
function f:GetUnboundedStringWidth() return self.size*8 end
planning.fit(f,94);assert(f:GetUnboundedStringWidth()<=94)
planning.fit(f,200);assert(f.size==14)
print("Tracker restore, stale callbacks and adaptive type OK")
""")

lua.execute("""
local planning,compact={},{}
local combat=false
local function InCombatLockdown()return combat end
local pending
local C_Timer={After=function(_,fn) pending=fn end}
local function tracker()
    return {visible=true,hooks=0,
        IsShown=function(self)return self.visible end,
        HookScript=function(self,_,fn)self.hooks=self.hooks+1;self.callback=fn end,
        Show=function(self)self.visible=true;if self.callback then self.callback(self) end end,
        Hide=function(self)self.visible=false end}
end
ForeverQuestAdvisorDB={trackerMode="advisor"}
""" + s[s.index("local oldTrackers, hookedTrackers"):s.index("nativeQuestPoint = function(id, context, includeMapPins)")] + """
syncTrackers()
planning.checkTrackerFrames(10)
Questie_BaseFrame=tracker()
planning.checkTrackerFrames(.5)
assert(not Questie_BaseFrame.visible and Questie_BaseFrame.hooks==1)
Questie_BaseFrame:Show()
pending()
assert(not Questie_BaseFrame.visible)
Questie_BaseFrame=tracker()
combat=true
planning.checkTrackerFrames(1)
assert(Questie_BaseFrame.visible)
combat=false
syncTrackers()
assert(not Questie_BaseFrame.visible)
Questie_BaseFrame:Show()
ForeverQuestAdvisorDB.trackerMode="other"
syncTrackers()
pending()
assert(Questie_BaseFrame.visible)
ObjectiveTrackerFrame=tracker()
ForeverQuestAdvisorDB.trackerMode="classic"
syncTrackers()
assert(ObjectiveTrackerFrame.visible and not Questie_BaseFrame.visible and Questie_BaseFrame.hooks==1)
print("Late Questie login, replacement, combat and tracker selection OK")
""")
