"""Run from the repository root with Python and lupa (Lua 5.1)."""
from lupa.lua51 import LuaRuntime
from pathlib import Path
lua=LuaRuntime()
for p in Path('.').glob('*.lua'):
    lua.compile(p.read_text(encoding="utf-8-sig"),name=p.name)
print("Lua 5.1 compilation OK")
s=Path('Advisor.lua').read_text(encoding='utf8')
def part(a,b):
    i=s.index(a)
    return s[i:s.index(b,i)]
lua.execute("""
local planning, market = {}, {start=function() end,rows={}}
local function GetServerTime() return 100000 end
local function GetMoney() return 50000 end
local ForeverQuestAdvisorDB={lastAuctionatorUpdate=99999,marketSnapshot={[1]={at=99000,price=60000}}}
local Auctionator={API={v1={
    GetAuctionPriceByItemID=function(_,id) return ({19098,37993,50000,50001,4000})[id] end,
    GetAuctionAgeByItemID=function(_,id) return id==5 and 1 or 0 end
}}}
local function gearUpgrade(id)
    return {id=id,name="item",level=id==3 and 43 or 40,slotKey="5",gain=({5,8,15,12,10})[id],metrics={int=id}}
end
for id=1,5 do market.rows[id]=gearUpgrade(id);market.rows[id].marketKey=id end
local scoreStats={{"int","int"}}
local function L(v) return v end
local function rewardCoins(v) return tostring(v) end
local lines={}
local GameTooltip={AddLine=function() end, AddDoubleLine=function(_,k,v) lines[k]=v end}
"""+part("function planning.rankMarket","local function auctionActivity")+part("function planning.marketTooltip","local function compareItem")+"""
local rows=auctionRows(42)
assert(rows[1].id==2 and rows[1].bestNow and rows[2].bestValue and rows[2].price==19098)
assert(rows[1].waitFor.id==3 and rows[5].goal and not rows[5].affordable)
assert(planning.marketTooltip(rows[1],rows[2]) and lines.int=="+1")
assert(auctionRows(43)[1].id==3)
ForeverQuestAdvisorDB.marketSnapshot[1].at=100000
assert(auctionRows(42)[4].price==60000)
print("Market snapshots, budget, slot comparison and level transitions OK")
""")
lua.execute("""
local mode, scope, scanGeneration = 3, 3, 1
local displayed = {{id=40},{id=41}}
local planning = {scope={[3]=3}, snapshots={["3/3"]=displayed}}
local function draw(rows) displayed=rows end
local function L(v) return v end
local panel={IsShown=function() return true end}
local function sortQuests(rows) draw(rows) end
local function refresh()
"""+part('        local generation = scanGeneration\n        local isCurrent = function()', '        planning.gearQuests(context, active, scope')+"""
end
refresh()
assert(displayed[2] and displayed[2].id==41, "Later cleared during background scan")
scope=2
planning.scope[3]=2
refresh()
assert(#displayed==0, "Other scope retained stale gear")
print("Gear refresh OK")
""")
lua.execute("""
planning={atlasActions={}}
Enum={UIMapType={Zone=3}}
function CreateVector2D(x,y) return {GetXY=function() return x,y end} end
C_Map={GetMapInfo=function(id) return {mapType=3} end,GetWorldPosFromMapPos=function(id,p) local x,y=p:GetXY();return id==1420 and 2 or 1,CreateVector2D(x*5000,y*5000) end}
function rankQuest(r) r.priorityScore=1 end
function L(s) return s end
"""+part('local function mapPoint','function planning.observedPoint')+part('function planning.travelMinutes','\nend\n')+'\nend\n'+part('function planning.localZone','local function draw(rows')+"""
local ctx={level=12,map=1454,world=CreateVector2D(0,0),point=CreateVector2D(0,0),continent=1}
local function row(id,map,x,active,live)
return {id=id,level=12,active=active,liveOffer=live,spot=mapPoint(map,x,1,ctx),minutes=3} end
local rows={row(1,1420,1,true),row(2,1411,35,true),row(3,1411,2,false,false),row(4,1411,1,false,true)}
local escort=row(5,1411,45,true)
escort.pending={"Сопроводите пленника"}
C_QuestLog={GetLogIndexForQuestID=function() return 0 end}
escort.escort=planning.isEscort(escort)
assert(escort.escort and planning.localQuests({rows[2],escort},ctx,true)[1].id==5)
escort.spot=nil
planning.acceptedMaps[5]=ctx.map
assert(planning.localQuests({rows[2],escort},ctx,true)[1].id==5)
escort.ready=true
assert(not planning.isEscort(escort))
escort.ready=false
C_QuestLog.IsFailed=function() return true end
function noSecret(v) return v end
assert(not planning.isEscort(escort))
local r=planning.localQuests(rows,ctx,true)
assert(#r==2 and r[1].id==4 and r[2].id==2)
r=planning.localQuests(rows,ctx,false)
assert(#r==1 and r[1].id==2)
ctx.world=CreateVector2D(1750,50)
r=planning.localQuests(rows,ctx,true)
assert(r[1].id==2)
r[1].pending={'Pearls 1/9'}
assert(planning.routeAction(r[1]):find('1/9'))
""")
lua.execute(part("function planning.trackerDifficulty","drawCompact = function")+"""
local function rgb(l) return string.format("%.2f %.2f %.2f",planning.trackerDifficulty(l,12)) end
local seen={}
for _,level in ipairs({1,9,12,15,17}) do local k=rgb(level);assert(not seen[k]);seen[k]=true end
function GetQuestDifficultyColor(l) return {r=1,g=0,b=0} end
assert(rgb(17)=='1.00 0.18 0.18')
""")
print("Colors OK")
lua.execute(part("local function mapPoint","function planning.observedPoint")+part("function planning.zoneRoutes","\nend\n")+'\nend\n'+"""addon={}
"""+Path("WorldLandmarks.lua").read_text(encoding="utf8").replace("local _, addon = ...","")+"\n"+Path("Travel.lua").read_text(encoding="utf8").replace("local _, addon = ...","")+"\n"+part('function planning.travelLeg','local function refreshCompact')+"""
C_Map.GetMapInfo=function(id) return {mapID=id,mapType=3,name='Zone '..id} end
local ctx={level=12,map=1454,world=CreateVector2D(0,0),point=CreateVector2D(0,0),continent=1}
compact={IsShown=function() return true end, body={IsShown=function() return true end}}
function drawCompact(rows) visible=rows end
local r={title="quest",id=5,spot=mapPoint(1411,1,1,ctx),minutes=3,level=12,liveOffer=true}
compact.routeCandidates={r}
planning.drawGuide(ctx)
assert(arrival.id==5 and compact.guideStep=='5/new')
planning.followGuide=true
function hideNavigation() end
function updateNavigation() end
navigation={Show=function() end}
r.active=true
planning.drawGuide(ctx)
assert(compact.guideStep=='5/work/' and destination.id==5)
r.ready=true
planning.drawGuide(ctx)
assert(compact.guideStep=='5/ready')
r.spot=mapPoint(1420,1,1,ctx)
r.xp=200
planning.drawGuide(ctx)
assert(not planning.followGuide and not destination)
assert(arrival.travelZone=='Zone 1420' and not arrival.routeStep)
compact.routeCandidates={}
planning.drawGuide(ctx)
assert(arrival==nil and #visible==0)
ctx.side=2
local function leg(map,target)
    ctx.map=map
    return planning.travelLeg(ctx,target)
end
assert(leg(1411,1434).spot.x==50.5 and leg(1411,1420).spot.x==51)
assert(leg(1446,2548).spot.x==68.6)
assert(not leg(1411,1455))
ctx.side=1
assert(not leg(1411,1454) and leg(1453,1455))
Enum.FlightPathFaction={Neutral=0,Horde=1,Alliance=2}
local fps={[1434]={32.5,29.4},[1435]={46.1,54.8},[2548]={59,45}}
C_TaxiMap={GetTaxiNodesForMap=function(id)
    local p=fps[id]
    if not p then return {} end
    return {{position=CreateVector2D(p[1]/100,p[2]/100),nodeID=id,faction=1,isUndiscovered=false}}
end}
ForeverQuestAdvisorDB={travelFlights={[1434]={[1435]=true},[1435]={[2548]=true}}}
ctx.side=2
ctx.map=1411
r.spot=mapPoint(2548,80,80,ctx)
compact.routeCandidates={r}
planning.drawGuide(ctx)
assert(arrival.leg.spot.map==1411)
function navigation:SetAlpha() end
function questContext() return ctx end
function InCombatLockdown() return false end
function planning.trackerMode() return 'other' end
planning.beginTrip(arrival)
assert(destination.spot.x==50.5)
destination=nil
planning.drawGuide(ctx)
assert(not destination)
ctx.map=1434
planning.drawGuide(ctx)
assert(destination.spot.x==32.5)
ctx.map=1435
planning.drawGuide(ctx)
assert(math.abs(destination.spot.x-46.1)<0.001)
ctx.map=2548
planning.drawGuide(ctx)
assert(not planning.trip and destination.id==5 and not destination.transport)
local count=0
for side=1,2 do
    local zones={}
    for _,r in ipairs(roads) do for _,id in ipairs(r) do
        if not cities[id] and (id~=1438 or side==1) then zones[id]=true end
    end end
    zones[2521]=true
    for a in pairs(zones) do for b in pairs(zones) do
        if a~=b then
            local path=addon.travelPath(a,b,side)
            assert(path and path[#path].to==b,a..' to '..b..' side '..side)
            count=count+1
        end
    end end
end
print(count,'zone pairs')
Enum.FlightPathState={Current=0,Reachable=1,Unreachable=2}
C_Map.GetBestMapForUnit=function() return 1434 end
C_TaxiMap.GetAllTaxiNodes=function() return {{nodeID=1434,state=0},{nodeID=1435,state=1},{nodeID=2548,state=2}} end
learn()
assert(ForeverQuestAdvisorDB.travelFlights[1434][1435] and not ForeverQuestAdvisorDB.travelFlights[1434][2548])
cache=nil
fps[1435]=nil
assert(addon.travelPath(1434,2548,2)[1].kind~='Полёт')
function IsPlayerSpell(id) return id==3567 end
function GetItemCount() return 1 end
assert(addon.travelPath(1434,1454,2)[1].kind=='Телепорт')
function GetItemCount() return 0 end
assert(addon.travelPath(1434,1454,2)[1].kind~='Телепорт')
""")
print("Local guide, travel, live offers, progress OK")
lua.execute(part("function planning.autoQuest","events:SetScript(\"OnEvent\"")+"""
local calls={}
local function record(k) calls[#calls+1]=k end
local function expect(event, expected)
    calls={}
    planning.autoQuest(event)
    assert(#calls==(expected and 1 or 0) and calls[1]==expected,event.." "..tostring(calls[1]))
end
local cost, count, shift, combat, full, npc=0,0,false,false,false,true
function UnitExists() return npc end
function UnitIsPlayer() return false end
function InCombatLockdown() return combat end
function IsShiftKeyDown() return shift end
C_QuestLog={IsQuestLogFull=function() return full end,IsQuestTrivial=function(id) return id==1 end}
function GetQuestID() return 2 end
function AcceptQuest() record("accept") end
function GetQuestMoneyToGet() return cost end
function IsQuestCompletable() return true end
function CompleteQuest() record("continue") end
function GetNumQuestChoices() return count end
function GetQuestReward(i) record("reward"..i) end
C_GossipInfo={GetActiveQuests=function() return {{questID=7,isComplete=true}} end,
    SelectActiveQuest=function(id) record("turn"..id) end,
    GetAvailableQuests=function() return {{questID=1},{questID=2}} end,
    SelectAvailableQuest=function(id) record("take"..id) end}
function GetNumAvailableQuests() return 2 end
function GetAvailableQuestInfo(i) return false,nil,nil,nil,i end
function SelectAvailableQuest(i) record("take"..i) end
ForeverQuestAdvisorDB={}
expect("QUEST_DETAIL")
expect("QUEST_COMPLETE")
ForeverQuestAdvisorDB.autoAccept=true
expect("QUEST_DETAIL","accept")
expect("GOSSIP_SHOW","take2")
expect("QUEST_GREETING","take2")
full=true
expect("QUEST_DETAIL")
expect("QUEST_GREETING")
full=false
expect("QUEST_COMPLETE")
ForeverQuestAdvisorDB.autoTurnIn=true
expect("GOSSIP_SHOW","turn7")
expect("QUEST_PROGRESS","continue")
expect("QUEST_COMPLETE","reward0")
count=1
expect("QUEST_COMPLETE","reward1")
count=2
expect("QUEST_COMPLETE")
count=0
cost=5
expect("QUEST_PROGRESS")
expect("QUEST_COMPLETE")
cost=0
shift=true
expect("QUEST_DETAIL")
expect("QUEST_COMPLETE")
shift=false
combat=true
expect("QUEST_PROGRESS")
combat=false
npc=false
expect("QUEST_DETAIL")
npc=true
EllesmereUIQuestTracker={Cfg=function(k) return true end}
expect("QUEST_COMPLETE")
expect("QUEST_DETAIL")
expect("GOSSIP_SHOW")
""")
print("NPC dialogue checks OK")
lua.execute(part("local function collectProgress","local function readItem")+"""
function noSecret(v) return v end
C_QuestLog.GetQuestObjectives=function()
    return {{text="First 2/2",numFulfilled=2,numRequired=2},{text="Second 1/9",numFulfilled=1,numRequired=9}}
end
local left,total,lines,pending=collectProgress(1)
assert(left==8 and total==11 and #pending==1 and pending[1]=="Second 1/9")
""")
s=Path("Map.lua").read_text(encoding="utf-8")
lua.execute("""
local pin={}
local atlas={art={GetWidth=function() return 800 end,GetHeight=function() return 500 end},quests={}}
for i,x in ipairs({10,11,45}) do atlas.quests[i]={id=i,spot={map=1,x=x,y=10}} end
pin.row=atlas.quests[1]
"""+part("function pin:neighbors()", 'pin:SetScript("OnEnter"')+"""
local near=pin:neighbors()
assert(#near==2 and near[2].id==2)
""")
print("Quest counters and shared pins OK")

addon = lua.table()
lua.compile(Path("QuestDB.lua").read_text(encoding="utf-8"))("FQA",addon)
lua.globals().addon = addon
lua.execute(part("local function known", "local function coordinates")+"""
local level=42
function UnitLevel() return level end
local n=0
for id, b in pairs(bands) do
    local span, detail = zoneAdvice(id)
    assert(span and detail and b.start>=b.low and b.start<=b.high)
    n=n+1
end
print(n,"zones")
local span,detail=zoneAdvice(2548)
print(span,detail)
assert(bands[1411].start==1 and not zoneAdvice(1454))
for _, pair in ipairs({{34,"Рано"},{35,"Сложно"},{42,"По уровню"},{46,"Перерос"}}) do
    level=pair[1]
    local _,advice=zoneAdvice(2548,true)
    assert(advice:find(pair[2]))
end
""")

s=Path("Advisor.lua").read_text(encoding="utf-8")
lua.execute("""
StaticPopupDialogs={}
local combat=false
local cursor
local slots={[1]=10,[180]=10,[2]=20}
local function InCombatLockdown() return combat end
local function noSecret(x) return x end
local function GetCursorInfo() return cursor end
local function ClearCursor() cursor=nil end
local function PlaceAction(i) slots[i]=11 end
local function GetActionInfo(i) if i==2 then return 'macro',10 end return 'spell',slots[i] end
Enum.SpellBookSpellBank={Player=0}
Enum.SpellBookItemType={Spell=1}
C_SpellBook={GetNumSpellBookSkillLines=function() return 1 end,
GetSpellBookSkillLineInfo=function() return {itemIndexOffset=0,numSpellBookItems=1} end,
GetSpellBookItemInfo=function() return {name='Fire',spellID=11} end,GetSpellBookItemType=function() return 1 end,
IsSpellBookItemPassive=function() return false end,IsSpellBookItemLowRank=function() return false end,IsSpellKnown=function() return true end}
C_Spell={GetSpellName=function() return 'Fire' end,GetSpellSubtext=function(id) return 'Rank '..(id-9) end,
PickupSpell=function(id) assert(id==11);cursor='spell' end}
"""+part("function planning.updateRanks","function planning.createSettings")+"""
combat=true; planning.updateRanks(); assert(slots[1]==10)
combat=false; cursor='item'; planning.updateRanks(); assert(slots[1]==10)
cursor=nil; planning.updateRanks(); assert(slots[1]==11 and slots[180]==11 and slots[2]==20)
local dropped=0
local data={id=11,title='Quest'}
C_QuestLog={GetLogIndexForQuestID=function() return 1 end,GetInfo=function() return {questID=11,title='Quest'} end,
SetSelectedQuest=function() end,GetSelectedQuest=function() return 11 end,SetAbandonQuest=function() end,
AbandonQuest=function() dropped=dropped+1 end}
local accept=StaticPopupDialogs.FQA_ABANDON.OnAccept
combat=true; accept(nil,data); combat=false; accept(nil,{id=12,title='Quest'})
assert(dropped==0);accept(nil,data);assert(dropped==1)
""")
print("Rank and abandon checks OK")
lua.execute("""
local function InCombatLockdown() return true end
local ARRIVAL_RADIUS=10
local distance=200
local function playerLocation() return 1,1,CreateVector2D(distance,0) end
local destination={id=5,row={active=true},spot={world=CreateVector2D(0,0),continent=1},map=1,waypoint=true}
local label,hidden
local navigation={IsShown=function() return true end,detail={GetText=function() return label end,
SetText=function(_,value) label=value end}}
local function hideNavigation() hidden=true end
local addon={}
local function mapPoint(map,x,y) return {map=map,continent=1,world=CreateVector2D(x,y)} end
"""+part("function addon.RouteTurns()", "function planning.openGameMap")+"""
addon.RouteTurn(1,.8,0)
addon.RouteTurn(1,.5,0)
updateNavigation()
assert(navigation.point.yards==120)
distance=80
updateNavigation()
assert(navigation.point.yards==30 and #addon.RouteTurns()==1)
distance=50
updateNavigation()
assert(navigation.point.yards==50 and not addon.RouteTurns() and not hidden)
addon.RouteTurn(1,.4,0)
addon.RouteTurn(1,nil,nil,true)
assert(not addon.RouteTurns())
distance=200
updateNavigation()
assert(label=="183 м")
distance=100
updateNavigation()
assert(label=="91 м" and navigation.point.yards==100)
distance=3
updateNavigation()
assert(hidden and not destination and planning.deferredArrival.id==5 and planning.deferredRouteWaypoint)
""")
lua.execute("""
local owned=1
C_Item={GetItemCount=function() return owned end,GetItemSpell=function() return 'Use' end}
local provider={Quest={Exists=function() return true end,sourceItemId=function() return 33 end}}
function GetQuestLogSpecialItemInfo() return 'item:22',123 end
"""+part("local function resolve(row)", "-- Keep protected anchors")+"""
local q={active=true,id=1}
assert(resolve(q)==22)
q.ready=true
assert(not resolve(q))
q.ready=false
owned=0
assert(not resolve(q))
GetQuestLogSpecialItemInfo=nil
owned=1
assert(resolve(q)==33)
""")
print("Combat navigation, escort priority and quest items OK")
