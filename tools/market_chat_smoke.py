"""Offline checks for the market worker, Classic talent groups and whispers."""
from pathlib import Path
from lupa.lua51 import LuaRuntime

lua = LuaRuntime()
s = Path("Advisor.lua").read_text(encoding="utf-8")
lua.execute("""
addon={L=function(v) return v end}
local queue={}
local time=0
function simulatedTime() return time end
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
    GetItemInfo=function(id) return "Test",nil,nil,55,40 end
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
local version=m.revision
m.observe({[10001]={id=10001,price=222}},100001)
assert(m.revision==version and m.completed==version,"single lookup invalidated all gear")
assert(db[10001].price==222)
start();drain();assert(finished==1)
db[10001].at=100000
m.fullScan({raw[1]});drain();assert(#m.candidates()==1)
print("3004 lots, suffixes, lowest buyout, cancelled scan, stale removal OK")
local previous=ForeverQuestAdvisorDB
local copy=previous.marketSnapshot
m.fullScan({{auctionInfo={[3]=1,[10]=0,[17]=10001}}});drain()
assert(previous.marketSnapshot==copy and m.snapshotCount()==1)
ForeverQuestAdvisorDB={fullMarketAt=80000,gearScanAt=50000,marketSnapshot={
 [4735]={id=4735,price=4371,at=80310},[2868]={id=2868,price=669,at=80002},[4047]={id=4047,price=4399,at=80313}}}
assert(m.snapshotCount()==0 and #m.candidates()==5)
m.fullScan({{replicateInfo={[3]=1,[10]=1000},itemLink="item:4047"}});drain()
assert(m.snapshotCount()==1 and #m.candidates()==1)
ForeverQuestAdvisorDB=previous
print("Empty import protection, fallback recovery and link ID OK")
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
GetNumAuctionItems=function() return 900,900 end
assert(not m.query(true))
m.readNative()
assert(m.native and m.native.progress==400)
GetTime=function() return 100004 end
local fraction,caption,eta=m.scanStatus()
assert(fraction==400/900 and caption:find("400 / 900") and eta:find("0:05"))
GetTime=nil
m.cancelNative();drain()
assert(#m.candidates()==320)
CanSendAuctionQuery=function() return true,false end
assert(m.query(true) and not m.native)
print("Standalone full scan, cancellation and throttle OK")
QueryAuctionItems=nil
local requested,misses=0,0
C_AuctionHouse={
    ReplicateItems=function() requested=requested+1 end,
    GetNumReplicateItems=function() return 500 end,
    GetReplicateItemInfo=function(i)
        assert(i>=0 and i<500)
        return "gear",nil,1,nil,nil,nil,nil,nil,nil,125,nil,nil,nil,nil,nil,nil,50000+i
    end,
    GetReplicateItemLink=function(i)
        if i==0 and misses==0 then misses=1;return nil end
        return "item:"..(50000+i)
    end
}
assert(not m.query(true) and requested==1,"modern scan unavailable")
assert(m.scanStatus()==0)
m.readNative()
drain()
assert(#m.candidates()==500 and ForeverQuestAdvisorDB.marketSnapshot[50000].price==125)
assert(m.query(true) and requested==1)
m.fullScan({{replicateInfo={[3]=1,[10]=124,[17]=50111},itemLink="item:50111"}})
drain()
assert(#m.candidates()==1 and ForeverQuestAdvisorDB.marketSnapshot[50111].price==124)
print("Replicate scan, delayed links and cooldown OK")
local complete=false
local first={itemKey={itemID=4329},minPrice=555,totalQuantity=1}
C_AuctionHouse.SendBrowseQuery=function(q) assert(q.searchString=="") end
C_AuctionHouse.GetBrowseResults=function() return {first} end
C_AuctionHouse.HasFullBrowseResults=function() return complete end
C_AuctionHouse.RequestMoreBrowseResults=function()
    complete=true
    m.readBrowse({{itemKey={itemID=1234},minPrice=333,totalQuantity=2}})
end
assert(not m.query(true) and m.native.browse)
m.readBrowse()
drain()
assert(not m.native and #m.candidates()==2 and ForeverQuestAdvisorDB.marketSnapshot[4329].price==555)
assert(not m.query(true))
m.cancelNative()
drain()
assert(#m.candidates()==2)
local pages,ready=0,true
C_AuctionHouse.IsThrottledMessageSystemReady=function() return ready end
complete=false
C_AuctionHouse.RequestMoreBrowseResults=function()
    assert(ready)
    pages=pages+1
    complete=pages==50
    m.readBrowse({{itemKey={itemID=5000+pages},minPrice=333,totalQuantity=2}})
end
assert(not m.query(true))
ready=false
m.readBrowse()
C_Timer.After(.05,function() ready=true end)
drain()
assert(pages==50 and not m.native and #m.candidates()==51)
print("Paged scan, throttle and cancellation OK")
local saved=C_Item.GetItemInfoInstant
C_Item.GetItemInfoInstant=function(id)
    return id,nil,nil,id==11176 and "" or "INVTYPE_CHEST",nil,id==11176 and 7 or 4
end
local before=ForeverQuestAdvisorDB.fullMarketAt
ForeverQuestAdvisorDB.marketSnapshot[11176]={id=11176,price=777,at=before}
C_AuctionHouse.SendBrowseQuery=function(q)
    assert(#q.itemClassFilters==2 and q.itemClassFilters[1].classID==2 and q.itemClassFilters[2].classID==4)
end
assert(not m.query(true,true))
m.readBrowse()
drain()
local snapshot=ForeverQuestAdvisorDB.marketSnapshot
assert(snapshot[11176].price==777 and snapshot[4329].price==555 and not snapshot[5001])
assert(snapshot[4329].at==ForeverQuestAdvisorDB.gearScanAt and m.snapshotCount()>0)
assert(#m.candidates()>0)
local healthy=ForeverQuestAdvisorDB
ForeverQuestAdvisorDB={fullMarketAt=100,gearScanAt=200,marketSnapshot={[4329]={id=4329,price=555}}}
assert(#m.candidates()==1 and ForeverQuestAdvisorDB.marketSnapshot[4329].at==200)
ForeverQuestAdvisorDB=healthy
assert(ForeverQuestAdvisorDB.fullMarketAt==before)
C_Item.GetItemInfoInstant=saved
print("Equipment-only scan preserves reagent snapshot OK")
-- Realistic paged volume with no Auctionator. Verify the whole pipeline,
-- including the first subsequent gear-only refresh and an interrupted scan.
do
    local oldAH,oldTime,oldServer,oldDB=C_AuctionHouse,GetTime,GetServerTime,ForeverQuestAdvisorDB
    local oldItems=addon.materials
    local sim=100010
    GetTime=simulatedTime
    GetServerTime=function() return sim end
    ForeverQuestAdvisorDB={}
    addon.materials={[11176]=true}
    C_Item.GetItemInfoInstant=function(id)
        if id==11176 then return id,nil,nil,"",nil,7 end
        return id,nil,nil,"INVTYPE_CHEST",nil,4
    end
    local function page(n)
        local rows={}
        for i=1,500 do
            local id=70000+n*500+i
            if n==0 and i==1 then id=11176 end
            rows[i]={itemKey={itemID=id},minPrice=100+n,totalQuantity=1}
        end
        return rows
    end
    local last,number,stall=64,0,false
    C_AuctionHouse={
        SendBrowseQuery=function() number=0 end,
        GetBrowseResults=function() return page(0) end,
        HasFullBrowseResults=function() return number==last end,
        RequestMoreBrowseResults=function()
            if stall then return end
            number=number+1
            m.readBrowse(page(number))
        end
    }
    assert(not Auctionator and not m.query(true))
    m.readBrowse();drain()
    assert(m.snapshotCount()==32500 and #m.candidates()==32500 and not m.native)
    local completed=0
    local function evaluate()
        m.start(43,function(id) return id==70002 or id==102500 end,
            function(id) return {gain=7} end,function() completed=completed+1 end)
        drain()
        assert(m.completed==m.revision and not m.running)
    end
    evaluate()
    assert(#m.rows==2 and completed==1)
    sim=sim+60
    last=0
    C_AuctionHouse.GetBrowseResults=function() return {{itemKey={itemID=70002},minPrice=15,totalQuantity=1}} end
    assert(not m.query(true,true))
    m.readBrowse();drain();evaluate()
    local prices=ForeverQuestAdvisorDB.marketSnapshot
    assert(completed==2 and #m.rows==1 and m.rows[1].marketKey==70002)
    assert(prices[70002].at==sim and prices[70002].price==15 and prices[11176].at==sim-60)
    assert(not prices[102500] and m.snapshotCount()==1)
    last,stall=1,true
    assert(not m.query(true))
    m.readBrowse();drain()
    assert(not m.native and ForeverQuestAdvisorDB.marketSnapshot==prices)
    C_AuctionHouse,GetTime,GetServerTime,ForeverQuestAdvisorDB=oldAH,oldTime,oldServer,oldDB
    addon.materials=oldItems
    C_Item.GetItemInfoInstant=saved
    m.invalidate()
    print("32500 browse rows, re-evaluation after gear refresh and timeout recovery OK")
end

local market=m
local L=addon.L
local planning={dockAuctionPanel=function() end}
local clicked,searches,value=0,0,""
local AuctionFrame={IsShown=function() return true end}
local AuctionFrameTab1={Click=function() clicked=clicked+1 end}
local BrowseName={SetText=function(_,s) value=s end}
local AuctionFrameBrowse={page=7,IsShown=function() return clicked>0 end}
local function AuctionFrameBrowse_Search()
    searches=searches+1
    assert(AuctionFrameBrowse.page==0)
end
"""+s[s.index("local function auctionSearch(row)"):s.index("function planning.marketTooltip")]+"""
auctionSearch({name="Cape"})
assert(value=="Cape" and searches==1 and clicked==1)
auctionSearch({name="Ring"})
assert(value=="Ring" and searches==2 and clicked==1)
assert(not m.native)
print("Single-item search and page reset OK")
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
line="Use: Increases damage done by Fire spells by 200 for 15 sec."
local _,temp=gearPoint("item:2721",roleWeights.fire,"INVTYPE_HEAD")
assert(temp.special and temp.fire==0)
line="(2) Set: Increases damage done by Fire spells by 50."
local _,set=gearPoint("item:2721",roleWeights.fire,"INVTYPE_HEAD")
assert(set.special and set.fire==0)
print("Holy Shroud RU and EN damage vs healing OK")
local slots={INVTYPE_WAIST={6}}
local function readItem() return "Belt","item:123",2,40,"INVTYPE_WAIST",1,4,1 end
local function canUseGear() return true end
local function GetInventoryItemID(_,slot) if slot==6 then return 4329 end end
local current=nil
local function GetInventoryItemLink(_,slot) if slot==6 then return current end end
local scoreStats={}
local function L(v) return v end
class,branch,characterProfile="MAGE",2,nil
C_Item.GetItemInfoInstant=function() return 4329,nil,nil,"INVTYPE_WAIST" end
local power=10
C_Item.GetItemStats=function(link)
    if link=="item:4329" then return {ITEM_MOD_SPIRIT_SHORT=4} end
    return {ITEM_MOD_INTELLECT_SHORT=20,ITEM_MOD_SPELL_POWER_SHORT=power}
end
line="Belt"
C_TooltipInfo.GetInventoryItem=function() return {lines={{leftText="Increases damage and healing done by magical spells and effects by up to 13."}}} end
"""+s[s.index('local function gearUpgrade('):s.index('local function questItemReward')]+"""
local item,why=gearUpgrade(123,42)
assert(not item and why=="loading")
current="item:4329"
assert(gearUpgrade(123,42).tradeoff)
line="Increases your chance to hit with spells by 1%."
local v,m=gearPoint("item:123",roleWeights.fire,"INVTYPE_WAIST")
assert(m.spellHitPct==1 and v>20)
line="Belt"
power=16
local cache={}
local upgrade=gearUpgrade(123,42,cache)
local belt=assert(cache[6])
assert(gearUpgrade(123,42,cache).fireDelta==3 and cache[6]==belt)
assert(upgrade.fireDelta==3 and upgrade.oldMetrics.power==13)
print("Star Belt, missing equipped data and fire downgrade OK")
""")
lua.execute("""
local methods={}
local mt={__index=function(_,key) if key=="who" or key=="image" or key=="tiles" then return nil end; return methods[key] or function() end end}
local widgets={}
function CreateFrame(kind,name,parent)
    local f=setmetatable({kind=kind,scripts={},visible=true,value=""},mt)
    widgets[#widgets+1]=f
    return f
end
function methods:SetShown(v) self.visible=v end
function methods:SetWidth(v) self.width=v end
function methods:SetSize(w,h) self.width=w;self.height=h end
function methods:SetPoint(...) self.anchor={...} end
function methods:CreateTexture() return CreateFrame("texture") end
function methods:CreateFontString() return CreateFrame("font") end
function methods:SetScript(k,v) self.scripts[k]=v end
function methods:SetText(v) self.value=v; if self.scripts.OnTextChanged then self.scripts.OnTextChanged(self) end end
function methods:GetFrameLevel() return 1 end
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
lua.execute(Path("ChatMedia.lua").read_text(encoding="utf-8"),"FQA",lua.globals().addon)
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
w.receive(nil,"CHAT_MSG_CHANNEL","missing channel","Bob")
for key,thread in pairs(w.threads) do if key:sub(1,1)=="#" then assert(#thread.messages==0) end end
local timer=C_Timer
C_Timer=nil
GetPlayerInfoByGUID=function(guid) if guid=="Player-42" then return "Mage","MAGE" end end
RAID_CLASS_COLORS={MAGE={r=.25,g=.78,b=.92}}
CLASS_ICON_TCOORDS={MAGE={0,.25,0,.25}}
w.receive(nil,"CHAT_MSG_CHANNEL","hello","Bob",nil,nil,nil,nil,nil,2,nil,nil,nil,"Player-42")
assert(w.threads[w.active].messages[1].class=="MAGE")
entry:SetText("draft")
w.frame.scripts.OnSizeChanged(w.frame,1100,820)
assert(w.active=="#CHANNEL/Trade" and entry:GetText()=="draft")
assert(entry.width==479 and entry.anchor[1]=="BOTTOMLEFT")
assert(ForeverQuestAdvisorDB.chatSize.width==1100 and ForeverQuestAdvisorDB.chatSize.height==820)
local flush
C_Timer={After=function(t,cb) assert(not flush and t==.05);flush=cb end}
for i=1,20 do w.receive(nil,"CHAT_MSG_CHANNEL","burst"..i,"Ray",nil,nil,nil,nil,nil,2) end
assert(w.queued and flush)
flush()
assert(not w.queued and w.threads[w.active].messages[21].text=="burst20" and entry:GetText()=="draft")
C_Timer=timer
w.frame.scripts.OnSizeChanged(w.frame,710,462)
assert(entry.width==309 and entry:GetText()=="draft")
entry:SetText("")
assert(w.threads[w.active].messages[1].sender=="Bob")
local kind,id=w.destination(w.active)
assert(kind=="CHANNEL" and id==2)
GetChannelList=function() return 2,"General",false end
assert(not w.destination(w.active))
w.receive(nil,"CHAT_MSG_CHANNEL","late","Bob",nil,nil,nil,nil,nil,2,"Trade")
assert(w.threads["#CHANNEL/Trade"].messages[21].text=="burst20")
w.receive(nil,"CHAT_MSG_CHANNEL","live","Bob",nil,nil,nil,nil,nil,2,"General")
assert(w.threads["#CHANNEL/General"].messages[1].text=="live")
ForeverQuestAdvisorDB.hiddenChats={["#GUILD"]=true}
w.receive(nil,"CHAT_MSG_GUILD","test","Bob")
assert(not w.threads["#GUILD"])
w.receive(nil,"CHAT_MSG_PARTY_LEADER","test","Bob")
assert(w.threads["#PARTY"].messages[1].sender=="Bob")
print("Dynamic channel routing, hidden channels and leader messages OK")
local card=assert(w.notice)
assert(not card:IsShown())
w.receive(nil,"CHAT_MSG_WHISPER","private","Ray")
assert(card:IsShown() and card.who=="Ray" and w.showRooms)
card.scripts.OnClick(card,"RightButton")
assert(not card:IsShown() and w.threads.Ray.unread==1)
w.receive(nil,"CHAT_MSG_WHISPER","again","Ray")
card.scripts.OnClick(card,"LeftButton")
assert(w.active=="Ray" and not w.showRooms and w.threads.Ray.unread==0)
w.toggle()
w.receive(nil,"CHAT_MSG_WHISPER","test","Alex")
card.scripts.OnUpdate(card,9)
assert(not card:IsShown() and w.threads.Alex.unread==1)
w.receive(nil,"CHAT_MSG_WHISPER","again","Alex")
card.scripts.OnClick(card,"LeftButton")
assert(w.frame:IsShown() and w.active=="Alex" and w.threads.Alex.unread==0)
assert(w.quote({text="|cfffffffftest|r"}):find("test"))
local db=ForeverQuestAdvisorDB
db.keepWhispers=false
w.archive()
assert(not db.messageArchive)
db.keepWhispers=true
w.archive()
local old,order=w.threads,w.order
w.threads,w.order={},{}
w.restore()
assert(w.threads.Alex.messages[#w.threads.Alex.messages].text=="again")
w.threads,w.order=old,order
print("Whisper notifications, dismissal, timeout and direct opening OK")
""")

lua.execute("""
local w=addon.Whispers
ForeverQuestAdvisorDB.whispers=true
w.frame:Hide()
local now=1000
local function GetTime() return now end
local function GetServerTime() return now end
local function GetNormalizedRealmName() return "Realm" end
local sent,after={},{}
local C_ChatInfo={RegisterAddonMessagePrefix=function() return true end,
    SendAddonMessage=function(tag,body,channel,target)
        assert(channel=="WHISPER" and #body<=240 and tag=="FQAPic1")
        sent[#sent+1]=body
        return true
    end}
local C_Timer={After=function(t,f) after[#after+1]={t,f} end}
local function run(...)
""" + Path("ChatMedia.lua").read_text(encoding="utf8") + """
events.scripts.OnEvent(events,"PLAYER_LOGIN")
assert(not send("#GUILD",{icon=1}))
local data=("A_"):rep(864)
assert(valid(data) and not valid("bad"))
assert(send("Alice",{data=data}))
local id=sent[1]:sub(3)
receive("R:"..id,"Other")
assert(#sent==1)
receive("R:"..id,"Alice-Realm")
for _,job in ipairs(after) do if job[1]<5 then job[2]() end end
assert(#sent==9)
for i=9,2,-1 do receive(sent[i],"Bob-Realm") end
assert(not w.threads.Bob)
receive(sent[1],"Bob-Realm")
for i=9,2,-1 do receive(sent[i],"Bob-Realm") end
assert(w.threads.Bob.messages[1].media.data==data)
assert(sent[#sent]=="A:"..id)
receive(sent[#sent],"Alice-Realm")
assert(w.threads.Alice.messages[1].media.data==data and w.threads.Alice.messages[1].mine)
receive("S:44:999","Ann")
assert(not w.threads.Ann)
receive("S:44:3","Ann")
assert(w.threads.Ann.messages[1].media.icon==3)
local frame=CreateFrame("Frame")
frame.tiles={}
paint(frame,data,36,24,10)
assert(#frame.tiles==864)
now=now+100
local hd=data:rep(4)
local start=#sent+1
after={}
assert(send("Alice",{data=hd}))
local tag=sent[start]:sub(3)
assert(sent[start]:sub(1,2)=="H:")
receive("R:"..tag,"Alice")
for _,job in ipairs(after) do if job[1]<5 then job[2]() end end
assert(#sent==start+32)
receive(sent[start],"Cara")
for i=start+32,start+1,-1 do receive(sent[i],"Cara") end
assert(w.threads.Cara.messages[1].media.data==hd)
receive(sent[#sent],"Alice")
assert(w.threads.Alice.messages[2].media.data==hd)
paint(frame,hd,72,48,5)
paint(frame,data,36,24,10)
assert(not frame.tiles[865]:IsShown())
end
run("FQA",addon)
print("Image packets, private recipient, out-of-order assembly, sticker IDs and confirmation OK")
""")

# Exercise the actual resize handler with lightweight widget doubles.
layout_source=Path("Whispers.lua").read_text(encoding="utf-8").split("    layout=function(_,w,h)",1)[1].split('    f:SetScript("OnSizeChanged"',1)[0]
lua.execute("""
local function widget()
 return {SetWidth=function(self,w) self.w=w end,SetHeight=function(self,h) self.h=h end,
 SetSize=function(self,w,h) self.w,self.h=w,h end,SetShown=function(self,v) self.visible=v end,
 SetColorTexture=function() end,IsShown=function()return true end}
end
local f,details,profile,entry,scroll,content,empty=widget(),widget(),{bg=widget()},widget(),widget(),widget(),widget()
local topLine,baseline,divider,rule,title,presence=widget(),widget(),widget(),widget(),widget(),widget()
local width,height,rows,rail,people,ForeverQuestAdvisorDB,media=0,0,0,0,{},{}
local function anchor()end
local chat={atEnd=function()return false end,draw=function(bottom)assert(not bottom)end,list=function()end}
local layout=function(_,w,h)
"""+layout_source+"""
for _,w in ipairs({710,929,930,1400,710}) do
 for _,h in ipairs({462,932}) do
  layout(f,w,h)
  assert(details.visible==(w>=930) and scroll.w==content.w and scroll.h==h-101)
  assert(entry.w>300 and empty.w>0 and ForeverQuestAdvisorDB.chatSize.width==w)
 end
end
ForeverQuestAdvisorDB.hideProfile=true
layout(f,1020,590)
assert(not details.visible and rail==0)
print("Chat resize, profile threshold, saved dimensions and scroll state OK")
""")
