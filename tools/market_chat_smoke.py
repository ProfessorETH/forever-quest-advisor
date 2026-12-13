"""Offline checks for the market worker, Classic talent groups and whispers."""
from pathlib import Path
from lupa.lua51 import LuaRuntime

lua = LuaRuntime()
s = Path("Advisor.lua").read_text(encoding="utf-8")
lua.execute("""
addon={L=function(v) return v end}
local queue={}
local time=0
C_Timer={After=function(delay,f) queue[#queue+1]={at=time+delay,fn=f} end}
function drain()
    local n=0
    while #queue>0 do
        n=n+1;assert(n<5000)
        table.sort(queue,function(a,b) return a.at<b.at end)
        local job=table.remove(queue,1)
        time=job.at
        job.fn()
    end
end
function GetServerTime() return 100000 end
function InCombatLockdown() return combat end
C_Item={
    GetItemInfoInstant=function(id) return id,nil,nil,id==99999 and "" or "INVTYPE_CHEST" end,
    GetItemInfo=function(id) return "Test",nil,nil,40 end
}
Auctionator={FullScan={Events={ScanComplete="done"}},EventBus={Register=function(_,obj) receiver=obj end},
    Database={db={["9876"]={},["1321"]={},["12:foo"]={}}}}
""")
lua.execute(Path("Market.lua").read_text(encoding="utf-8"),"FQA",lua.globals().addon)
lua.execute("""
local m=addon.Market
assert(#m.candidates()==2)
m.listen()
local raw={}
for i=1,3000 do raw[i]={auctionInfo={[3]=1,[10]=500,[17]=10000+i}} end
raw[3001]={auctionInfo={[3]=1,[10]=250,[17]=10001}}
raw[3002]={auctionInfo={[3]=1,[10]=123,[17]=10001},itemLink="item:10001:0:0:0:0:0:-19:42"}
raw[3003]={auctionInfo={[3]=1,[10]=345,[17]=10001},itemLink="item:10001:0:0:0:0:0:51:50"}
raw[3004]={auctionInfo={[3]=1,[10]=123,[17]=99999}}
receiver:ReceiveEvent("done",raw)
drain()
local db=ForeverQuestAdvisorDB.marketSnapshot
assert(db[10001].price==250 and db["10001/-19"].price==123 and db["10001/51"].price==345)
assert(#m.candidates()==3002 and not db[99999])
local function start()
    m.start(42,function() return true end,function(ref) return {gain=1} end,function() finished=(finished or 0)+1 end)
end
start();m.invalidate();start();drain()
assert(#m.rows==3002 and finished==1)
m.fullScan({raw[1]});drain();assert(#m.candidates()==1)
print("3004 lots, suffixes, lowest buyout, cancelled scan, stale removal OK")
Auctionator=nil
CanSendAuctionQuery=function() return true,true end
QueryAuctionItems=function(...) assert(select(7,...)==true);queried=true end
GetNumAuctionItems=function() return 320,320 end
GetAuctionItemInfo=function(_,i) return "a",nil,1,nil,nil,nil,nil,nil,nil,125,nil,nil,nil,nil,nil,nil,40000+i end
GetAuctionItemLink=function(_,i) return "item:"..(40000+i) end
assert(m.query(false) and not queried)
assert(not m.query(true) and queried)
m.readNative()
drain()
assert(#m.candidates()==320 and ForeverQuestAdvisorDB.marketSnapshot[40320].price==125)
assert(not m.query(true))
m.readNative();m.cancelNative();drain()
assert(#m.candidates()==320)
CanSendAuctionQuery=function() return true,false end
assert(m.query(true) and not m.native)
print("Standalone full scan, cancellation and throttle OK")
""")
lua.execute("""
local planning={}
local characterProfile
local class,branch
function UnitClass() return class,class end
C_ClassTalents={GetActiveConfigID=function() return 1 end}
C_Traits={
    GetConfigInfo=function() return {treeIDs={10}} end,
    GetTreeCurrencyInfo=function() return {} end,
    GetGroupDisplayInfoByTreeID=function() return {{orderIndex=3,groupID=3},{orderIndex=1,groupID=1},{orderIndex=2,groupID=2}} end,
    GetTreeNodes=function() return {1,2,3} end,
    GetNodeInfo=function(_,id) return {isVisible=true,groupIDs={id},activeRank=id==branch and 5 or 1} end
}
"""+s[s.index('local classRole ='):s.index('local reloadingItems =')]+"""
local n=0
for c in pairs(classRole) do
    for i=1,3 do
        class,branch,characterProfile=c,i,nil
        local role,profile=playerRole()
        assert(profile.tree==i and profile.weights and role==treeRoles[c][i])
        n=n+1
    end
end
assert(n==27)
print("27 class and talent combinations OK")
local rangedWeapon={}
C_Item.GetItemStats=function() return {ITEM_MOD_SPELL_POWER_SHORT=33} end
local line
C_TooltipInfo={GetHyperlink=function() return {lines={{leftText=line}}} end}
"""+s[s.index('planning.schools='):s.index('local function canUseGear')]+"""
for _,v in ipairs({"усиливает творимое исцеление максимум на 33 ед., а урон от магических эффектов и заклинаний – максимум на 11 ед.",
    "Increases healing done by up to 33 and damage done by up to 11 for all magical spells and effects."}) do
    line=v
    local score,stats=gearPoint("item:2721",roleWeights.fire,"INVTYPE_HEAD")
    assert(score==11 and stats.healing==33, string.format("Holy Shroud %s score=%s heal=%s",v,tostring(score),tostring(stats.healing)))
end
print("Holy Shroud RU and EN damage vs healing OK")
""")
lua.execute("""
local methods={}
local mt={__index=function(_,key) return methods[key] or function() end end}
local widgets={}
function CreateFrame(kind,name,parent)
    local f=setmetatable({kind=kind,scripts={},visible=true,value=""},mt)
    widgets[#widgets+1]=f
    return f
end
function methods:CreateTexture() return CreateFrame("texture") end
function methods:CreateFontString() return CreateFrame("font") end
function methods:SetScript(k,v) self.scripts[k]=v end
function methods:SetText(v) self.value=v; if self.scripts.OnTextChanged then self.scripts.OnTextChanged(self) end end
function methods:GetText() return self.value end
function methods:Show() self.visible=true; if self.scripts.OnShow then self.scripts.OnShow(self) end end
function methods:Hide() self.visible=false; if self.scripts.OnHide then self.scripts.OnHide(self) end end
function methods:IsShown() return self.visible end
for _,k in ipairs({"GetHeight","GetStringHeight","GetUnboundedStringWidth","GetVerticalScroll","GetVerticalScrollRange"}) do methods[k]=function() return 12 end end
UISpecialFrames={}
date=function() return "12:00" end
function edits()
    local r={}
    for _,v in ipairs(widgets) do if v.kind=="EditBox" then r[#r+1]=v end end
    return unpack(r)
end
C_ChatInfo={SendChatMessage=function(body,kind,_,name) assert(body=="hello" and kind=="WHISPER" and name=="Alex");sent=true end}
""")
lua.execute(Path("Whispers.lua").read_text(encoding="utf-8"),"FQA",lua.globals().addon)
lua.execute("""
local w=addon.Whispers
local roster={{name="Zoe",connected=false},{name="Ray",connected=true,area="Durotar"}}
C_FriendList={GetNumFriends=function() return #roster end,GetFriendInfoByIndex=function(i) return roster[i] end}
w.receive(nil,"CHAT_MSG_WHISPER","ignored","Alex");assert(#w.order==0)
w.toggle()
assert(w.contacts()[1]=="Ray" and w.online==1 and w.contacts("zo")[1]=="Zoe")
assert(#w.order==0 and not sent)
roster[2].connected=false
w.refreshFriends()
assert(w.online==0)
w.receive(nil,"CHAT_MSG_WHISPER","hello","Alex")
w.onlyFriends=true
assert(#w.contacts()==2)
w.onlyFriends=false
assert(#w.contacts()==3)
print("Friend list, search, presence and chat separation OK")
assert(w.active=="Alex" and not sent)
local name,entry=edits()
entry:SetText("hello")
entry.scripts.OnEnterPressed()
assert(sent and entry:GetText()=="")
w.toggle()
for i=1,120 do w.receive(nil,"CHAT_MSG_WHISPER","hello","Alex") end
assert(#w.threads.Alex.messages==100 and w.threads.Alex.unread==120)
w.toggle()
assert(w.threads.Alex.unread==0)
print("Whisper opt-in, reply to selected player, history cap and unread state OK")
GetChannelList=function() return 1,"General",false,2,"Trade",false end
w.refreshRooms()
w.showRooms=true
w.selectName("#CHANNEL/Trade")
w.receive(nil,"CHAT_MSG_CHANNEL","hello","Bob",nil,nil,nil,nil,nil,2)
assert(w.threads[w.active].messages[1].sender=="Bob")
local kind,id=w.destination(w.active)
assert(kind=="CHANNEL" and id==2)
GetChannelList=function() return 2,"General",false end
assert(not w.destination(w.active))
ForeverQuestAdvisorDB.hiddenChats={["#GUILD"]=true}
w.receive(nil,"CHAT_MSG_GUILD","test","Bob")
assert(not w.threads["#GUILD"])
w.receive(nil,"CHAT_MSG_PARTY_LEADER","test","Bob")
assert(w.threads["#PARTY"].messages[1].sender=="Bob")
print("Dynamic channel routing, hidden channels and leader messages OK")
""")
