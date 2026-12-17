from lupa.lua51 import LuaRuntime

LuaRuntime().execute("""
local a={}
assert(loadfile("Market.lua"))("",a)
local m=a.Market
local sizes={16,12,10,16,14}
C_Container={
 GetContainerNumSlots=function(i)return sizes[i+1] end,
 GetContainerNumFreeSlots=function(i)return 1,i==2 and 32 or 0 end,
}
function GetInventoryItemID()return nil end
local s=m.storage()
assert(s.small==12 and s.slot==1 and s.total==58 and s.free==4)
sizes[5]=0
assert(m.storage().small==0)
C_Item={
 GetItemInfoInstant=function(id)return id,nil,nil,"INVTYPE_BAG",1,1,0 end,
 GetItemInfo=function(id)return "Bag","item:"..id,1,1,id==14156 and 60 or 1,nil,nil,nil,"INVTYPE_BAG",1,0,1,id==4500 and 1 or 0 end,
}
local db={marketSnapshot={},fullMarketAt=90000}
ForeverQuestAdvisorDB=db
for id,cost in pairs({[14155]=380,[14046]=200,[4500]=1,[14156]=2,[999]=700}) do
 m.record(db.marketSnapshot,id,nil,1,cost)
 db.marketSnapshot[id].at=90000
end
C_TooltipInfo={GetHyperlink=function(link)
 if link=="item:999" then return {lines={{leftText="20 Slot Bag"}}} end
end}
local r=m.bagOptions(s,90030,500,45)
assert(#r==3 and r[1].id==14155 and r[1].gain==4 and not r[3].affordable)
assert(m.bagOptions(s,90030,250,45)[1].id==14046)
assert(m.bagOptions(s,90030,750,45)[1].id==999)
assert(#m.bagOptions(s,180000,500,45)==0)
-- Saved scan values, with the bag slot token missing from the detailed item cache.
db.marketSnapshot={[14046]={price=24397,at=90000},[4500]={price=185099,at=90000}}
C_Item.GetItemInfo=function(id)return "Bag","item:"..id,1,1,0,nil,nil,nil,"",1,0,1,0 end
local offers=m.bagOptions(s,90679,180000,45)
assert(#offers==2 and offers[1].gain==2 and offers[2].gain==4,"missed known upgrades")
local manual=m.bagOptions(s,180000,500,45,true)
assert(manual[1].id==14046 and not manual[1].price and manual[2].gain==4)
function UnitClass()return "Mage","MAGE" end
a.workshop={skills=function()return {[182]=true} end}
m.specialBags={[22251]=true,[22249]=true,[21341]=true,[8217]=true}
local types={[22251]=2,[22249]=3,[21341]=1,[8217]=2}
C_Item.GetItemInfo=function(id)
 return "Bag","item:"..id,1,1,0,nil,"Category",nil,"INVTYPE_BAG",1,0,id==8217 and 11 or 1,types[id]
end
db.marketSnapshot[22251]={price=60886,at=90000}
local herbs=m.specialOptions(s,90679,100000,45,false)
assert(#herbs==1 and herbs[1].loss==12 and not herbs[1].gain and herbs[1].price==60886)
s.special[2]={slot=2,size=12}
local upgrade=m.specialOptions(s,90679,100000,45,false)
assert(upgrade[1].gain==8 and not upgrade[1].loss and upgrade[1].slot==2)
assert(#m.specialOptions(s,90679,100000,45,true)==4)
s.special[2].size=20
assert(#m.specialOptions(s,90679,100000,45,false)==0)
m.indexBag(999,"INVTYPE_REAGENTBAG",1,11)
types[999]=11
local old=C_Item.GetItemInfo
C_Item.GetItemInfo=function(id)
 if id==999 then return "Bag","item:999",1,1,0,nil,"Reagents",nil,"INVTYPE_REAGENTBAG",1,0,1,11 end
 return old(id)
end
s.special.reagent={slot=5,size=0}
assert(m.specialOptions(s,90679,100000,45,false)[1].gain==20)
function GetInventoryItemID(_,slot) if slot==24 then return 253667 end end
local actual=m.storage()
assert(actual.special.reagent.size==8)
m.specialBags={[253667]=true,[253973]=true,[254035]=true,[254079]=true,[254133]=true,[254139]=true}
for id,price in pairs({[253973]=28797,[254035]=20978,[254079]=22665,[254133]=545950,[254139]=2130000}) do
 db.marketSnapshot[id]={price=price,at=90000}
end
local reagents=m.specialOptions(actual,90679,180000,45,false)
assert(#reagents==5 and reagents[1].id==254079 and reagents[1].gain==6 and not reagents[1].loss)
print("Bag capacity, specialty exclusion, gain, budget, freshness and custom size OK")
""")

from pathlib import Path
src = Path("Advisor.lua").read_text(encoding="utf8")
LuaRuntime().execute("""
local planning={fit=function()end,priceAge=function()return "" end}
local function noop()end
local function obj()
 local b={scripts={}}
 function b:SetScript(k,v)self.scripts[k]=v end
 function b:SetShown(v)self.visible=v end
 function b:IsShown()return self.visible end
 function b:CreateTexture()return obj() end
 return setmetatable(b,{__index=function()return noop end})
end
CreateFrame=obj;surface=noop;buttonEdge=noop;label=obj
local buttons={}
function control(_,_,_,click)
 local b=obj(); b.label=obj(); b.fill=obj(); b.click=click
 buttons[#buttons+1]=b;return b
end
local function L(k)return k end
local function rewardCoins()return "" end
GetServerTime=function()return 100 end
GetMoney=GetServerTime;UnitLevel=GetServerTime
local chosen
function auctionSearch(r)chosen=r.id end
local market={storage=function()return {slot=2,small=8,free=2,total=45} end,
bagOptions=function()return {{id=1,name="A",size=10,gain=2,price=10},{id=2,name="B",size=12,gain=4,price=30}} end}
""" + src[src.index("function planning.mountBags"):src.index("local function createPanel()")] + """
market.specialOptions=function()
 local rows={}
 for i=1,5 do rows[i]={id=10+i,name="Spec",size=20,category="Herbs",loss=12} end
 return rows
end
local parent={GetFrameLevel=function()return 1 end}
local toggle=planning.mountBags(parent,obj())
toggle.click()
parent.bags.scripts.OnShow()
assert(buttons[2].visible and buttons[3].visible and not buttons[4].visible)
buttons[3]:click()
assert(chosen==2)
buttons[6]:click()
buttons[9]:click()
buttons[2]:click()
assert(chosen==14,"second page should search fourth specialty bag")
print("Bag picker opens and searches selected second item OK")
""")
