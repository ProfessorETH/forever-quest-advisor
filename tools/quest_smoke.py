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
"""+part("planning.supplies = {","local function makeQuest")+"""
local oldDB=planning.questDB
local db={}
assert(loadfile("QuestDB.lua"))("",db)
planning.questDB=db.questDB
assert(planning.instanceLabel(2768)=="Данж" and planning.instanceLabel(2865)=="Данж")
assert(planning.instanceLabel(5721)=="Рейд" and not planning.instanceLabel(2768,1))
for id,t in pairs(planning.questDB.instanceTags) do
    assert(planning.questDB.quests[id][4]==1)
    assert(planning.instanceLabel(id)==(t==81 and "Данж" or "Рейд"))
end
local inventory={[17197]=2,[1179]=0}
C_Item={GetItemCount=function(item)return inventory[item] end}
for _,id in ipairs({6962,7025}) do
    inventory[17197]=2
    local treats=planning.supplyFor(id,true,false,4)
    assert(treats[1]==17197 and treats.cookies==2)
    local list=planning.localQuests({{id=id,active=true,supply=treats,event={left=30}}},{map=1454},true)
    assert(#list==1 and planning.routeAction(list[1]):find("2/5"))
    inventory[17197]=5
    assert(planning.supplyFor(id,true,false,1)[1]==1179)
    assert(not planning.supplyFor(id,true,true,0) and not planning.supplyFor(id,false,false,0))
end
C_Item=nil
local checked=0
for id in pairs(planning.winter) do
    assert(planning.questDB.quests[id],id)
    for _,ready in ipairs({true,false}) do
        local task={id=id,active=true,ready=ready,winterMin=1,event={left=90},pending={"goal"}}
        local steps=planning.localQuests({task},{map=1454,level=44},true)
        assert(#steps==1 and planning.routeAction(steps[1]),id)
    end
    checked=checked+1
end
print(checked,"Winter Veil quests without pins retained")
local supply=assert(planning.supplyFor(716,true,false,1))
assert(supply[1]==2868 and not planning.supplyFor(716,true,true,0))
assert(planning.supplyFor(714,true,false,1)[1]==4389)
assert(planning.supplyFor(4244,true,false,1)[1]==10561)
assert(planning.supplyFor(2854,true,false,10).farm)
assert(not planning.supplyFor(604,true,false,1))
local task={id=716,supply=supply,active=true,left=1,total=1,handIn={map=1418}}
local steps=planning.localQuests({task},{map=1418},true)
assert(#steps==1 and not steps[1].spot and planning.routeAction(steps[1])=="Аукцион или кузнец  0/1")
planning.questDB=oldDB
print("Craft and leather errands, no bogus arrival, hand-in transition OK")
local ctx={level=12,map=1454,world=CreateVector2D(0,0),point=CreateVector2D(0,0),continent=1}
local function row(id,map,x,active,live)
return {id=id,level=12,active=active,liveOffer=live,spot=mapPoint(map,x,1,ctx),minutes=3} end
do
 local oldProjection=C_Map.GetWorldPosFromMapPos
 C_Map.GetWorldPosFromMapPos=function(_,p)
  local x,y=p:GetXY()
  return 1,CreateVector2D(-8175+(.5-y)*4600,-3668.7+(.5-x)*6900)
 end
 local _,here=C_Map.GetWorldPosFromMapPos(1446,CreateVector2D(.479,.252))
 local c={level=46,map=1446,world=here,point=CreateVector2D(.479,.252),continent=1}
 local function task(id,x,y,ready)
  return {id=id,level=45,active=true,ready=ready,spot=mapPoint(1446,x,y,c),minutes=3}
 end
 local dust=task(1,51.2,27.9,true)
 local water=task(992,39.18,29.28,false)
 water.handIn=mapPoint(1446,51,27,c)
 local east=task(1690,57.51,24.65,false)
 local function plan(...) return planning.localQuests({...},c,true) end
 local result=plan(dust,east,water)
 assert(result[1].id==992 and result[2].id==1 and result[3].id==1690,"Tanaris backtrack")
 assert(planning.routeAction(result[2]):find("Сдать позже") and not dust.laterTurnIn)
 assert(plan(dust)[1].id==1)
 assert(plan(task(2,47.95,25.2,true),water)[1].id==2)
 assert(plan(task(3,44,27,true),water)[1].id==3)
 dust.event={left=5}
 assert(plan(dust,water)[1].id==1)
 dust.event=nil
 C_QuestLog={IsQuestLogFull=function()return true end}
 assert(plan(dust,water)[1].id==1)
 C_QuestLog=nil
 C_Map.GetWorldPosFromMapPos=oldProjection
 print("Tanaris: work before backtracking, on-path hand-ins, event and full log OK")
end
do
 local prev=addon
 local db=ForeverQuestAdvisorDB
 ForeverQuestAdvisorDB={}
 local function pos(x) return {map=1454,world=CreateVector2D(x,0),continent=1,x=x/50,y=0,yards=x} end
 planning.observeSpeed(1454,1,pos(0).world,1)
 planning.observeSpeed(1454,1,pos(10).world,2)
 planning.observeSpeed(1454,1,pos(2000).world,3)
 assert(ForeverQuestAdvisorDB.walkSpeeds[1454]==10)
 addon={RouteYards=function(a,b) return planning.travelMinutes(a,b)*540 end}
 local travel=planning.localCosts(ctx)
 assert(math.abs(travel(pos(0),pos(600))-1)<.001)
 local start=pos(0)
 local slow={id=2605,active=true,spot=pos(150),level=12,minutes=2,xp=100}
 slow.spot.npcID,slow.spot.itemGoal,slow.spot.need,slow.spot.done=5481,true,1,0
 local fast={id=2,active=true,spot=pos(160),level=12,minutes=2,xp=4000}
 local q={slow,fast}
 planning.optimizeLocal(q,start,travel,ctx)
 assert(q[1]==fast and slow.workMinutes>=3.2 and fast.planRate>0)
 local reference=slow.workMinutes
 slow.spot.lootKey="2605:8428:5481"
 ForeverQuestAdvisorDB.lootCounts={["2605:8428:5481"]={0,24}}
 planning.optimizeLocal(q,start,travel,ctx)
 assert(slow.workMinutes>reference and slow.workMinutes<math.huge)
 slow.spot.measured,slow.spot.yards=true,60
 planning.guideID=2605
 local pinned={slow,fast}
 planning.optimizeLocal(pinned,start,travel,ctx)
 assert(pinned[1]==slow)
 planning.guideID=nil
 slow.spot.yards=150
 local hub=pos(1000)
 slow.handIn,fast.handIn=hub,hub
 local before=fast.planRate
 planning.optimizeLocal(q,start,travel,ctx)
 assert(fast.planRate<before)
 local flight={from=pos(50),to=pos(2900),minutes=1.5}
 addon.LocalFlights=function()return {flight} end
 local function coordinatePair() return "0 / 0" end
"""+part("function planning.attachFlight","function planning.drawGuide")+"""
 local future={spot=pos(3000),localFlight={}}
 local choice=planning.flightFromPlayer(future,ctx)
 assert(choice and choice.leg.spot==flight.from and not future.leg)
 future.spot=pos(200)
 assert(not planning.flightFromPlayer(future,ctx))
 local air=planning.localCosts(ctx)
 local m,f=air(start,pos(3000))
 assert(f==flight and math.abs(m-1.75)<.001)
 assert(not select(2,air(start,pos(200))))
 local many,seen={},{}
 for i=1,40 do
    many[i]={id=i,active=true,level=12,spot=pos(i*45),minutes=5,xp=100*i,handIn=hub}
 end
 planning.optimizeLocal(many,start,travel,ctx)
 for i,q in ipairs(many) do
    assert(q.routeStep==i and not seen[q.id] and q.etaMinutes>0 and q.routeRate>0)
    seen[q.id]=true
 end
 assert(many[1].planRate>0)
 addon,ForeverQuestAdvisorDB=prev,db
 planning.walkFix=nil
 print("Zone speed, teleport guard, XP order, shared turn-in, gland and taxi time OK")
end
local rows={row(1,1420,1,true),row(2,1411,35,true),row(3,1411,2,false,false),row(4,1411,1,false,true)}
do
 local dungeon=row(2768,1411,1,true)
 dungeon.instance,dungeon.group="Данж",true
 assert(#planning.localQuests({dungeon},ctx,true)==0)
 assert(#planning.localQuests({dungeon},ctx,false)==1)
 IsInGroup=function() return true end
 assert(#planning.localQuests({dungeon},ctx,true)==1)
 IsInGroup=nil
 dungeon.ready=true
 assert(#planning.localQuests({dungeon},ctx,true)==1)
end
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
rows[2].event={left=25}
assert(planning.localQuests(rows,ctx,true)[1].id==2)
rows[4].event={left=10}
assert(planning.localQuests(rows,ctx,true)[1].id==4)
assert(planning.localQuests({escort,rows[2]},ctx,true)[1].id==5)
rows[2].event,rows[4].event=nil,nil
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
"""+Path("WorldLandmarks.lua").read_text(encoding="utf8").replace("local _, addon = ...","")+"\n"+Path("Travel.lua").read_text(encoding="utf8").replace("local _, addon = ...","")+"\n"+part('planning.borderAdvice={','local function refreshCompact')+"""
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
r.pending={'Pearls 1/9'}
planning.drawGuide(ctx)
local initial=destination
r.pending={'Pearls 2/9'}
planning.drawGuide(ctx)
assert(arrival.pending[1]=='Pearls 2/9' and destination==initial,'stale progress or reset arrow')
arrival=nil
compact.reopenGuide=true
planning.drawGuide(ctx)
assert(arrival.id==5 and destination==initial,'tab switch restarted navigation')
r.waitEvent={when='later'}
planning.drawGuide(ctx)
assert(not arrival and not destination and #visible==0,'inactive holiday still routed')
r.waitEvent=nil
planning.followGuide=true
planning.drawGuide(ctx)
r.spot=mapPoint(1411,15,12,ctx)
planning.drawGuide(ctx)
assert(destination.spot.x==15 and arrival.spot.x==15,'same objective moved')
r.failed=true
planning.drawGuide(ctx)
assert(not arrival and not destination and #visible==0,'failed quest still routed')
r.failed=nil
r.pending=nil
planning.followGuide=true
r.ready=true
planning.drawGuide(ctx)
assert(compact.guideStep=='5/ready')
r.spot=mapPoint(1420,1,1,ctx)
r.xp=200
planning.drawGuide(ctx)
assert(not planning.followGuide and not destination)
assert(arrival.travelZone=='Zone 1420' and not arrival.routeStep)
arrival=r
planning.drawGuide(ctx)
assert(arrival.travelZone=='Zone 1420','refresh lost transport details')
compact.routeCandidates={}
planning.drawGuide(ctx)
assert(arrival==nil and #visible==0)
ctx.side=2
local function leg(map,target)
    ctx.map=map
    return planning.travelLeg(ctx,target)
end
C_Map.GetBestMapForUnit=function()return ctx.map end
function GetTime()return 1 end
do
    assert(loadfile("Roads.lua"))("",addon)
    local project=C_Map.GetWorldPosFromMapPos
    C_Map.GetWorldPosFromMapPos=function(map,p)
        local x,y=p:GetXY()
        return 1,CreateVector2D(500-y*4000,4500-x*5000)
    end
    local exit=leg(1443,1444)
    assert(exit.spot and exit.spot.map==1443 and math.abs(exit.spot.x-43.44)<.01)
    assert(leg(1444,1443).spot.map==1444)
    ctx.map=1443
    local oldCombat,oldContext,oldNav=InCombatLockdown,questContext,startNavigation
    function InCombatLockdown()return false end
    function questContext()return ctx end
    function addon.CloseAtlas()end
    local clicked
    function startNavigation(step)clicked=step end
    local prev=planning.beginTrip
    planning.beginTrip=function(step)planning.trip={step=step}end
    planning.atlasActions.flight({origin=1444,originX=.748,originY=.435,name="Camp"})
    assert(planning.trip.step.flightPin and planning.trip.step.leg.spot.map==1443)
    ctx.map=1444
    planning.tripRoute(ctx)
    assert(clicked and clicked.spot.x==74.8 and clicked.spot.y==43.5 and not clicked.leg)
    planning.beginTrip=prev
    InCombatLockdown,questContext,startNavigation=oldCombat,oldContext,oldNav
    ctx.map=1443
    navigation.SetAlpha=function()end
    planning.trip={step={id=82084,travelTarget=1444}}
    planning.tripRoute(ctx)
    assert(destination and destination.transport and destination.spot.map==1443)
    ctx.map=1444
    planning.tripRoute(ctx)
    assert(not planning.trip and planning.followGuide)
    planning.followGuide=nil
    C_Map.GetWorldPosFromMapPos=project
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
    for id,faction in pairs(cities) do if faction==side then zones[id]=true end end
    zones[2521]=true
    zones[2482]=true
    zones[2652]=true
    for a in pairs(zones) do for b in pairs(zones) do
        if a~=b then
            local path=addon.travelPath(a,b,side)
            assert(path and path[#path].to==b,a..' to '..b..' side '..side)
            local at,seen=a,{[a]=true}
            for _,edge in ipairs(path) do
                assert(edge.from==at and not seen[edge.to] and edge.cost>0)
                assert(not cities[edge.to] or cities[edge.to]==side)
                seen[edge.to]=true
                at=edge.to
            end
            count=count+1
        end
    end end
end
print(count,'zone pairs')
do
    local points,linked,total={},0,0
    for _,pair in ipairs(addon.roadPassages) do
        local node=addon.roads[pair[3]]
        assert(node and node[4]==2 and pair[1]~=pair[2])
        points[pair[1]..'/'..pair[2]]=true
    end
    for _,chain in ipairs(roads) do
        for i=2,#chain do
            local a,b=chain[i-1],chain[i]
            total=total+2
            if points[a..'/'..b] then linked=linked+1 end
            if points[b..'/'..a] then linked=linked+1 end
        end
    end
    assert(linked>=90)
    local saved=ForeverQuestAdvisorDB
    ForeverQuestAdvisorDB={}
    local function walk(id,x,t)
        addon.observeExit(id,0,CreateVector2D(x,0),CreateVector2D(.35,.52),t)
    end
    walk(1418,0,1);walk(2548,150,2)
    assert(not ForeverQuestAdvisorDB.walkExits)
    walk(1418,148,8);addon.observeExit();walk(2548,151,9)
    assert(not ForeverQuestAdvisorDB.walkExits)
    walk(1418,147,10)
    local px,py=addon.roadExit(2548,1418,{})
    assert(px==35 and py==52 and not addon.roadExit(1418,2548,{}))
    walk(2548,151,11)
    assert(addon.roadExit(1418,2548,{})==35)
    local learnedCount=0
    for a,targets in pairs(adjacent) do
        for b in pairs(targets) do
            if not points[a.."/"..b] then
                ForeverQuestAdvisorDB={}
                addon.observeExit()
                walk(a,100,1);walk(b,104,2)
                assert(addon.roadExit(a,b,{})==35)
                learnedCount=learnedCount+1
                ForeverQuestAdvisorDB={}
                for side=1,2 do
                    local path=addon.travelPath(a,b,side)
                    if path and path[1].kind=="По дороге" and path[1].to==b then
                        assert(planning.borderAdvice[a.."/"..b],a.."/"..b)
                    end
                end
            end
        end
    end
    assert(learnedCount+linked==total)
    print("Unmapped borders tested with simulated walking",learnedCount)
    addon.observeExit()
    ForeverQuestAdvisorDB=saved
    print("Walking border, teleport rejection and directional learning OK")
    print("Road directions with recorded exits",linked,total)
    assert(loadfile("QuestDB.lua"))("",addon)
local bands = {}
""" + Path("Map.lua").read_text(encoding="utf8").split("local bands = {}",1)[1].split("local function zoneAdvice",1)[0] + part("function planning.otherZones","function planning.zoneChooser") + """
    local count,empty,results=0,0,0
    for id,band in pairs(addon.levelBands()) do
        for side=1,2 do
            local c={map=id,side=side,world=ctx.world,continent=1}
            for level=1,60 do
                c.level=level
                local list=planning.otherZones(c,{})
                count=count+1
                if #list==0 then
                    assert((id==1438 and side==2) or (id==1441 and level==31),id.."/"..side.."/"..level)
                    empty=empty+1
                end
                local seen={}
                for _,z in ipairs(list) do
                    assert(z.id~=id and not seen[z.id] and z.leg.action and z.travel>0)
                    assert(level>=bands[z.id].start and level<=z.high)
                    seen[z.id]=true
                    results=results+1
                end
            end
        end
    end
    print("Zone/level/faction cases, empty, suggestions",count,empty,results)
end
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
local bind,now,owned="Пиратская Бухта",100,true
local rune,portal=true,false
function GetTime() return now end
function GetBindLocation() return bind end
function GetItemCount(id) return (id==6948 and owned or id==17031 and rune or id==17032 and portal) and 1 or 0 end
C_Item={GetItemCooldown=function(id) assert(id==6948);return 0,0,1 end}
local hearthLeg=leg(1458,1434)
assert(hearthLeg.action=="Камень возвращения — Пиратская Бухта" and #hearthLeg.lines==1 and not hearthLeg.spot)
assert(addon.checkTravelOptions(2) and not addon.checkTravelOptions(2))
C_Item.GetItemCooldown=function() return 90,3600,1 end
assert(addon.checkTravelOptions(2) and not leg(1458,1434).action:find("Камень"))
now=3690
assert(addon.checkTravelOptions(2) and leg(1458,1434).action:find("Камень"))
owned=false
assert(not leg(1458,1434).action:find("Камень"))
owned=true
bind="Unknown Inn"
assert(not leg(1458,1434).action:find("Камень"))
bind="Booty Bay"
assert(leg(1458,1434).action:find("Booty Bay"))
assert(not leg(1434,1434))
bind="Unknown Inn"
function IsPlayerSpell(id) return id==3567 or id==11417 end
portal=true
assert(leg(1434,1454).action:find("Телепорт"))
local network=graph(2)
table.insert(network.edges[1454],{from=1454,to=1446,kind="Полёт",x=45,y=63,cost=2})
assert(not leg(1454,1454))
local outbound=leg(1454,1446)
assert(outbound.kind=="Полёт",outbound.action)
assert(outbound.spot.map==1454)
assert(leg(1454,1434).spot.map==1411)
assert(leg(1454,1434).spot.x==50.5)
rune=false
assert(leg(1434,1454).action:find("Портал"))
C_Spell={GetSpellCooldown=function() return {startTime=now,duration=60,isEnabled=true} end}
assert(not leg(1434,1454).action:find("Портал"))
C_Spell=nil
rune=true
bind="Booty Bay"
function IsPlayerSpell(id) return id==3563 end
fps={[1454]={45,63},[1458]={62,45},[1424]={60,19},[1434]={32,29}}
local world={[1458]=2000,[1424]=0,[1434]=-12000,[1454]=5000}
C_Map.GetWorldPosFromMapPos=function(id)
    return (id==1454 or id==1446) and 1 or 2,CreateVector2D(world[id] or 0,0)
end
ForeverQuestAdvisorDB.travelFlights={[1458]={[1424]=true},[1434]={[1424]=true}}
cache=nil
assert(leg(1454,1416).kind=="Телепорт")
assert(leg(1454,1434).kind=="Камень возвращения")
C_Map.GetBestMapForUnit=function()return 1454 end
C_TaxiMap.GetAllTaxiNodes=function(id)
    return {{nodeID=1454,state=0},{nodeID=id==1415 and 1424 or 1446,state=1}}
end
learn()
cache=nil
assert(leg(1454,1416).kind=="Полёт")
assert(leg(1454,1424).spot.map==1454)
assert(ForeverQuestAdvisorDB.travelFlights[1454][1446])
-- Competing southern ship and northern zeppelin with flight transfers.
owned,rune,portal=false,false,false
fps[1446]={52,25}
fps[2548]={59,45}
world[1446],world[2548]=11000,-4600
ForeverQuestAdvisorDB.travelFlights={[1454]={[1446]=true},[2548]={[1424]=true},[1458]={[1424]=true}}
cache=nil
for _,target in ipairs({1424,1416}) do
    local path=addon.travelPath(1454,target,2)
    for _,e in ipairs(path) do assert(e.to~=1446,"Tanaris detour to "..target) end
    assert(leg(1454,target).kind=="Дирижабль")
end
assert(leg(1454,1446).kind=="Полёт")
do
 local temple={id=3380,ready=true,active=true,spot={map=1446,x=52.7,y=45.9,npc="Марвон Клепальщик",yards=11000}}
 local localQuest={id=2,ready=true,spot={map=1454,yards=45}}
 local holiday={id=3,ready=true,waitEvent={},spot=temple.spot}
 local list=planning.turnInList({temple,holiday,localQuest},ctx)
 assert(list[1]==localQuest and list[3]==holiday)
 local step=list[2]
 assert(step.turnInRow==temple and step.leg.kind=="Полёт" and step.leg.spot.map==1454)
 assert(step.travelTarget==1446 and not temple.leg and step.turnInLabel:find("Полёт"))
 local batch=planning.turnInList({temple,{id=4,ready=true,spot=temple.spot}},ctx)
 assert(batch[1].turnInLabel:find("(2)",1,true) and batch[2].leg==batch[1].leg)
 local saved=ForeverQuestAdvisorDB.travelFlights
 ForeverQuestAdvisorDB.travelFlights={}
 cache=nil
 local maybe=planning.turnInStep(temple,ctx)
 assert(maybe.leg.kind=="Проверь рейс",maybe.leg.kind)
 ForeverQuestAdvisorDB.travelFlights={[1454]={[1446]=false}}
 cache=nil
 local blocked=planning.turnInStep(temple,ctx)
 assert(blocked.leg.kind~="Полёт" and blocked.leg.kind~="Проверь рейс")
 ForeverQuestAdvisorDB.travelFlights=saved
 cache=nil
 local oldList=C_TaxiMap.GetTaxiNodesForMap
 C_TaxiMap.GetTaxiNodesForMap=function(id)
    local list=oldList(id)
    if list[1] then list[1].isUndiscovered=nil end
    return list
 end
 assert(planning.turnInStep(temple,ctx).leg.kind=="Полёт")
 C_TaxiMap.GetTaxiNodesForMap=oldList
 cache=nil
 local oldNav=startNavigation
 local finish
 startNavigation=function(row) finish=row end
 planning.trip={step=step}
 planning.tripRoute(ctx)
 assert(destination.transport and destination.spot.map==1454)
 ctx.map=1446
 planning.tripRoute(ctx)
 assert(finish==temple and not planning.trip and not planning.turnInStep(temple,ctx))
 startNavigation=oldNav
 ctx.map=1454
 local oldTaxi,oldTime,oldWorld=UnitOnTaxi,GetTime,ctx.world
 local clock,aboard=10,false
 GetTime=function()return clock end
 UnitOnTaxi=function()return aboard end
 local f={from=mapPoint(1454,45,63,ctx),to=mapPoint(1454,50,45,ctx),key="7/8"}
 local localStep={id=55,localFlight=f,travelTarget=1454,leg={spot=f.from,key=f.key,kind="Полёт"}}
 planning.trip={step=localStep}
 startNavigation=function(row)finish=row end
 planning.tripRoute(ctx)
 assert(planning.trip and destination.spot==f.from)
 aboard=true
 planning.tripRoute(ctx)
 assert(not destination)
 clock,aboard,ctx.world,ctx.continent=70,false,f.to.world,f.to.continent
 planning.tripRoute(ctx)
 assert(not planning.trip and finish==localStep and not finish.localFlight)
 assert(ForeverQuestAdvisorDB.flightTimes["7/8"]==1)
 startNavigation,UnitOnTaxi,GetTime,ctx.world=oldNav,oldTaxi,oldTime,oldWorld
 print("Orgrimmar turn-ins: local first, taxi to Tanaris, selected NPC after landing OK")
end
assert(leg(1446,2548).kind=="Корабль")
print("Undercity to Booty Bay, hearth cooldown, bind, reagents and portals OK")

""")
print("Local guide, travel, live offers, progress OK")
lua.execute(part("function planning.recordTurnIn","local function loadProviders")+part("function planning.autoQuest","events:SetScript(\"OnEvent\"")+"""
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
planning.recordTurnIn(2)
expect("QUEST_DETAIL")
expect("GOSSIP_SHOW")
expect("QUEST_GREETING")
ForeverQuestAdvisorDB.turnedIn={}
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
C_Map={GetMapInfo=function(id)return {name=tostring(id)} end}
local choice=addon.levelZone({level=44,map=1454})
assert(bands[choice].start<=44 and bands[choice].high>=44)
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
local deer={id=8746,active=true,spot={map=1446,x=73.3,y=48.1}}
local function cove(x,y) return planning.metzenStep(deer,1446,CreateVector2D(x/100,y/100)) end
assert(cove(52,27)=="К восточному берегу")
assert(cove(67,26)=="К тоннелю у моря")
assert(cove(68.5,41.4)=="Пройди тоннель в бухту")
assert(cove(70.3,42.6)=="К Метцену")
deer.ready=true
assert(not cove(52,27))
local pirate={id=604,active=true,spot={map=1434,y=80.8}}
local function gate(x,y) return planning.bayStep(pirate,1434,CreateVector2D(x/100,y/100)) end
local tip,x,y=gate(28.3,76.9)
assert(tip=="По настилу к тоннелю" and x==28.4 and y==73.7)
assert(gate(x,y)=="Через тоннель")
assert(gate(29.3,72.4)=="Вправо к берегу")
assert(gate(31,77)=="По пляжу на юг")
assert(not gate(29.6,80.8))
pirate.ready=true
assert(not gate(28.3,76.9))
print("Booty Bay to Wild Shore gates OK")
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
local original=destination
distance=79
destination={id=42,row={active=true},auto=true,map=1,
    spot={world=CreateVector2D(0,0),map=1,continent=1,farmRadius=65},
    turns={{world=CreateVector2D(130,0),continent=1,feature=0}}}
addon.RoadGap=function(d,s,c) return not d.turns end
updateNavigation()
assert(not destination.turns and navigation.point.gap and label=="До края района  13 м",label)
destination=original
distance=100
addon.RoadGap=nil
updateNavigation()
local oldMap=C_Map
local dead,body=true,nil
local saved=destination
function navigation:Show() hidden=false end
function navigation:Hide() hidden=true end
UnitIsDeadOrGhost=function() return dead end
C_DeathInfo={GetCorpseMapPosition=function(id) if id==2 then return body end end}
C_Map=setmetatable({
 GetBestMapForUnit=function() return 1 end,
 GetMapInfo=function(id) return {parentMapID=id==1 and 2 or 0} end,
 GetPlayerMapPosition=function() return CreateVector2D(.25,.5) end,
 GetMapWorldSize=function() return 400,200 end
},{__index=oldMap})
planning.refreshDeath()
assert(hidden and planning.returning and destination==saved)
body=CreateVector2D(.5,.5)
planning.refreshDeath()
assert(not hidden and navigation.point.east==100 and label:find("91 м"))
distance=3
updateNavigation()
assert(destination==saved and navigation.point.east==100)
distance=100
dead=false
planning.refreshDeath()
assert(not hidden and destination==saved and label=="91 м" and not planning.returning)
destination=nil
dead=true
planning.refreshDeath()
assert(not hidden and navigation.point.yards==100)
planning.corpseMuted=true
planning.refreshDeath()
assert(hidden)
dead=false
planning.refreshDeath()
assert(hidden and not planning.corpseMuted)
C_Map=oldMap
destination=saved
print("Corpse arrow, delayed position, parent map, ghost without quest and route restore OK")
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

atlas_src=Path("Map.lua").read_text(encoding="utf8")
lua.execute("""
local addon={}
local function v(x,y) return {GetXY=function() return x,y end} end
local function CreateVector2D(x,y) return v(x,y) end
local C_Map={GetWorldPosFromMapPos=function(_,p) local x,y=p:GetXY();return 0,v(100-y*100,100-x*100) end}
"""+atlas_src[atlas_src.index("function addon.AtlasTurnLayout"):atlas_src.index("local function hdEnabled")]+"""
local nodes={}
for i=1,12 do nodes[i]={node=i,continent=0,world=v(80,80-i/10)} end
nodes[13]={node=13,continent=0,world=v(60,40)}
nodes[14]={node=14,continent=1,world=v(70,50)}
nodes[15]={node=15,continent=0,world=v(50,-1)}
local layout=addon.AtlasTurnLayout(nodes,1418,638,410)
assert(#layout==2 and not layout[1].number and layout[2].x>350)
local manual={{x=40,y=20,map=1418},{x=41,y=21,map=1418},{x=65,y=20,map=1418}}
local marks=addon.AtlasTurnLayout(manual,1418,638,410)
assert(#marks==2 and marks[1].number==1 and marks[2].number==3)
assert(#addon.AtlasTurnLayout(manual,1434,638,410)==0)
assert(#nodes==15 and nodes[1].node==1)
local trail={{personal=true,continent=0,world=v(60,40)}}
assert(#addon.AtlasTurnLayout(trail,1418,638,410)==1)
print("Atlas turn spacing, manual numbering and map boundaries OK")
""")

# Exercise the shipped database and the guide resolver together, without Questie.
lua.execute("""
local addon, planning = {}, {}
(function(...)
""" + Path("QuestDB.lua").read_text(encoding="utf8") + """
end)("test", addon)
addon.L=function(x)return x end
addon.GetLanguage=function()return {id="ruRU"} end
assert(loadfile("LootData.lua"))("test",addon)
assert(loadfile("LootGuide.lua"))("test",addon)
planning.loot=addon.LootGuide
planning.questDB=addon.questDB
local journal={}
local C_QuestLog={GetQuestObjectives=function() return journal end}
local function noSecret(x) return x end
local function L(x) return x end
local function mapPoint(map,x,y) return {map=map,x=x,y=y,yards=x+y} end
""" + part("-- Feralas farming areas", "local function collectProgress") + """
local gathers=0
local total,named,areas,checkedFarms=0,0,0,0
for id,entries in pairs(planning.questDB.objectives) do
    assert(planning.questDB.quests[id])
    journal={}
    for _,e in ipairs(entries) do
        assert(not journal[e[1]])
        journal[e[1]]={type=e[2],numRequired=e[3],text=tostring(e[4]),itemID=e[2]=="item" and e[4] or nil}
        local found=false
        for _,pt in ipairs(e[5]) do
            assert(pt[1]>0 and pt[2]>0 and pt[2]<=10000 and pt[3]>0 and pt[3]<=10000)
            if pt[4] then
                assert(e[2]=="item" and planning.questDB.lootSources[pt[4]])
                if pt[5] then assert(pt[6]>=10 and pt[5]>0 and pt[5]<=pt[6]) end
                found=true
            end
        end
        if e[2]=="item" then
            total=total+1
            if found then named=named+1 elseif #e[5]>0 then areas=areas+1 end
        end
    end
    local points=planning.objectiveLocations(id,{})
    if id==82084 then
        local found={}
        for _,pt in ipairs(points) do
            if pt.map==1444 then
                assert(pt.npcID and pt.lootItem==221361)
                found[pt.npcID]=pt.lootRate
            end
        end
        assert(found[5245]:find("3/6") and found[5246]:find("2/7"))
    end
    if id==2862 then
        assert(#points>0 and not points.gatherPath)
        for _,pt in ipairs(points) do assert(pt.lootItem==9237 and not pt.trials and not pt.npcID) end
        assert(planning.loot.preview(id,points[1]):find("4/14"))
    end
    if points.gatherPath then
        gathers=gathers+1
        assert(points[1]==points.gatherPath[1])
        local seen={}
        for _,pt in ipairs(points.gatherPath) do
            assert(pt.map==points[1].map and pt.group==points[1].group and not seen[pt.site])
            seen[pt.site]=true
        end
        local site=points[1].site
        assert(planning.objectiveLocations(id,{})[1].site==site,id)
        planning.skipGather(id,site)
        local nextPoints=planning.objectiveLocations(id,{})
        assert(nextPoints.gatherPath and nextPoints[1].site~=site,id)
        assert(planning.objectiveLocations(id,{})[1].site==nextPoints[1].site,id)

    end
    local checked={}
    for _,p in ipairs(points) do
        local key=p.farmGroup and (p.map..":"..p.farmGroup)
        if key and not checked[key] then
            checked[key]=true
            local localPoints={}
            for _,other in ipairs(points) do
                if other.map==p.map and other.farmGroup==p.farmGroup then
                    localPoints[#localPoints+1]=other
                    other.measured=true
                    other.yards=30
                end
            end
            if #localPoints>=2 then
                local ctx={map=p.map}
                planning.keepFarm(id,localPoints,ctx)
                local held=localPoints[1]
                localPoints[1],localPoints[2]=localPoints[2],held
                planning.keepFarm(id,localPoints,ctx)
                assert(localPoints[1]==held and held.farmRadius)
                planning.keepFarm(id,{},ctx)
                checkedFarms=checkedFarms+1
            end
        end
    end
    if id==617 then
        assert(#points>0)
        for _,p in ipairs(points) do assert(p.npcID==1907 and p.npc:find("Нага")) end
        local wrong={objectives=function() return {{},{},{{8888}}} end}
        assert(#planning.objectiveLocations(id,{},wrong)==#points)
        journal[1].itemID=999999
        assert(#planning.objectiveLocations(id,{},wrong)==0)
        assert(#planning.objectiveLocations(id,{})==0)
        journal[1].itemID=4029
        journal[1].numFulfilled=10
        assert(#planning.objectiveLocations(id,{})==0)
    elseif id==1525 or id==94466 then
        assert(#points>0)
        for _,p in ipairs(points) do assert((p.map==1432)==(id==94466)) end
    end
end
journal={}
for _,e in ipairs(planning.questDB.objectives[3128]) do
 journal[e[1]]={type="item",itemID=e[4],numRequired=e[3],text=tostring(e[4]),finished=e[1]<3}
end
mapPoint=function(map,x,y)
 return {map=map,x=x,y=y,yards=map==1444 and math.sqrt(((x-55.6)*76)^2+((y-60.5)*51)^2) or 24000}
end
local natural=planning.objectiveLocations(3128,{})
assert(natural[1].npcID==5300 and natural[1].farmItem==9591 and natural[1].farmRadius)
journal[3].finished=true
natural=planning.objectiveLocations(3128,{})
assert(natural[1].npcID==5304 and natural[1].farmItem==9592)
journal[4].finished=true
assert(#planning.objectiveLocations(3128,{})==0)
journal={{type="monster",numRequired=10,numFulfilled=9,text="Shaman"}}
local east,south=false,false
for _,p in ipairs(planning.objectiveLocations(2980,{})) do
 assert(p.npcID==5236 and p.map==1444)
 east=east or p.x>=63
 south=south or p.y>=72
end
assert(east and south)
journal[1].numFulfilled=10
assert(#planning.objectiveLocations(2980,{})==0)
journal={{type="item",itemID=9463,numRequired=12,numFulfilled=0,text="Cobalt"},{type="item",itemID=9466,numRequired=1,finished=true}}
local function dig()
    return planning.objectiveLocations(2987,{map=1444})
end
planning.resetCircuit(2987)
local dirt=dig()
assert(#dirt==25 and #dirt.gatherSites==25 and #dirt.gatherPath>10)
assert(dirt[1].objectID==144064 and not dirt[1].farmRadius)
local first=dirt[1].site
assert(dig()[1].site==first)
journal[1].numFulfilled=1
local second=dig()[1].site
assert(second~=first and dig()[1].site==second)
planning.skipGather(2987,second)
local third=dig()[1].site
assert(third~=first and third~=second)
for i=1,35 do
    local current=dig()[1].site
    planning.skipGather(2987,current)
    assert(dig()[1].site~=current)
end
journal[1].numFulfilled=12
assert(#dig()==0)
print("Gordunni 25 sites, progress, empty digs, cycle, completion OK",gathers)
-- Walk back and forth across a midpoint, complete the objective, then leave the area.
local function farmPoint(x,d,group)
    return {map=1444,x=x,y=50,yards=d,measured=true,farmGroup=group}
end
local function choose(points)
    planning.keepFarm(123456,points,{map=1444})
    return points[1]
end
assert(choose({farmPoint(1,30,"a"),farmPoint(2,50,"a")}).farmRadius==65)
assert(choose({farmPoint(2,28,"a"),farmPoint(1,52,"a")}).x==1)
assert(choose({farmPoint(2,28,"a"),farmPoint(1,140,"a")}).x==2)
assert(choose({farmPoint(4,30,"b"),farmPoint(2,50,"b")}).x==4)
assert(not choose({farmPoint(5,25,nil)}).farmRadius)
assert(not choose({farmPoint(5,25,"solo")}).farmRadius)
assert(checkedFarms>0)
print("Farm quest/map groups checked",checkedFarms)
print("Farm anchor hysteresis, departure and objective switch OK")
print("Item goals",total,"named",named,"area only",areas,"no local points",total-named-areas)
local ForeverQuestAdvisorDB={}
local guid="Creature-0-1-2-3-1907-abc"
local item=4029
local function GetLootSourceInfo() return guid,1 end
local function GetNumLootItems() return 1 end
local function GetLootSlotLink() return "item:"..item end
local function CreateFrame() return {RegisterEvent=function()end,SetScript=function()end} end
journal={{type="item",itemID=4029,numRequired=10,numFulfilled=0,finished=false}}
C_QuestLog.GetNumQuestLogEntries=function() return 1 end
C_QuestLog.GetInfo=function() return {questID=617,title="Akiris"} end
""" + part("-- Count only identified", "local function playerRole()") + """
planning.recordLoot()
planning.recordLoot()
item=1
guid="Creature-0-1-2-3-1907-def"
planning.recordLoot()
local c=ForeverQuestAdvisorDB.lootCounts["617:4029:1907"]
assert(c[1]==1 and c[2]==2)
local GameTooltip={AddDoubleLine=function(self,title,progress)
 if not self.title then self.title=title;self.progress=progress end
 self.last=progress
end}
local function tooltipTest(...)
""" + Path("Targets.lua").read_text(encoding="utf8").split("local events = CreateFrame")[0] + """
addTargetDetails(GameTooltip,{guid=guid})
assert(GameTooltip.title:find("Akiris") and GameTooltip.progress=="0/10")
assert(GameTooltip.last:find("4/10"))
GameTooltip.title=nil
addTargetDetails(GameTooltip,{guid="Creature-0-1-2-3-99-def"})
assert(not GameTooltip.title)
end
addon.L=L
tooltipTest("test",addon)
print("Loot sample, duplicate protection and quest target tooltip OK")
""")

lua.execute("""
local planning={questDB={entities={[20]={0,{{1434,100,200}}}},quests={[5]={10,8,0,0,"Hint",{20}}}}}
local now=1
local function GetTime() return now end
local function noSecret(x) return x end
local function UnitGUID() return "giver" end
local function UnitName() return "Captain" end
local function playerLocation() return 1434,nil,nil,{GetXY=function() return .26,.7 end} end
local function mapPoint(map,x,y) return {map=map,x=x,y=y,yards=5,measured=true} end
local function available() return true end
local function rankQuest() end
local function makeQuest(id) return {id=id} end
function planning.observedPoint() return mapPoint(1434,1,2) end
local C_QuestLog={}
local C_GossipInfo={GetAvailableQuests=function() return {{questID=7,title="Pirate",questLevel=43}} end}
local function GetNumAvailableQuests() return 1 end
local function GetAvailableQuestInfo() return false,nil,nil,nil,8 end
local function GetQuestID() return 9 end
local ForeverQuestAdvisorDB={}
local finished={}
C_QuestLog.GetAllCompletedQuestIDs=function()return finished end
""" + part("function planning.recordTurnIn", "local function loadProviders") + part("planning.npcOffers = {}", "local function scanNearby") + """
local ctx={map=1434,world=true,level=43}
local hints=planning.nearbyHints(ctx,{},{})
assert(#hints==1 and hints[1].nearbyHint and not hints[1].liveOffer)
assert(#planning.nearbyHints(ctx,{[5]=true},{})==0)
assert(#planning.nearbyHints(ctx,{},{[5]=true})==0)
planning.captureOffers("GOSSIP_SHOW")
local offers=planning.mapQuestPins(1434,ctx)
local row=planning.applyLiveOffer({},offers[7],ctx)
assert(row.title=="Pirate" and row.level==43 and row.liveOffer)
assert(not planning.mapQuestPins(1411,ctx)[7])
planning.captureOffers("QUEST_GREETING")
planning.captureOffers("QUEST_DETAIL")
offers=planning.mapQuestPins(1434,ctx)
assert(not offers[7] and offers[8] and offers[9])
planning.npcOffers[2863]={map=1434,x=26,y=70,at=now}
assert(planning.mapQuestPins(1434,ctx)[2863])
finished={2863}
assert(not planning.mapQuestPins(1434,ctx)[2863])
finished={}
assert(completeSet()[2863])
ForeverQuestAdvisorDB={}
C_QuestLog.IsQuestFlaggedCompleted=function(id)return id==2863 end
assert(planning.alreadyDone(2863))
C_QuestLog.IsQuestFlaggedCompleted=nil
ForeverQuestAdvisorDB={}
planning.recordTurnIn(8)
assert(not completeSet()[2863])
planning.recordTurnIn(2863)
offers=planning.mapQuestPins(1434,ctx)
assert(completeSet()[2863] and not offers[2863] and not offers[8] and offers[9])
planning.captureOffers("QUEST_GREETING")
assert(not planning.mapQuestPins(1434,ctx)[8])
C_QuestLog.GetQuestsOnMap=function()return {
 {questID=8,x=.25,y=.7,isQuestStart=true},
 {questID=10,x=.24,y=.72,isQuestStart=true},
 {questID=11,x=.24,y=.73,isQuestStart=false}} end
C_QuestLog.IsQuestFlaggedCompleted=function(id)return id==10 end
local starts,progress=planning.mapQuestPins(1434,ctx)
assert(not starts[8] and not starts[10] and progress[11])
C_QuestLog.GetQuestsOnMap=nil
C_QuestLog.IsQuestFlaggedCompleted=nil
ForeverQuestAdvisorDB={alphaTurnedIn=true}
assert(completeSet()[2863] and not completeSet()[8])
local one,two={id=21},{id=22}
local tracker={savedTabs={now={one,two},ready={two},new={one,two}},routeCandidates={one,two},focus={row=one}}
planning.atlasActiveSnapshot={one,two}
planning.currentWork={id=21}
planning.forgetQuest("QUEST_REMOVED",21,tracker)
assert(not completeSet()[21] and not tracker.focus and not planning.currentWork)
assert(#tracker.savedTabs.now==1 and tracker.savedTabs.now[1]==two)
planning.forgetQuest("QUEST_TURNED_IN",22,tracker)
planning.forgetQuest("QUEST_REMOVED",22,tracker)
assert(#tracker.routeCandidates==0 and #tracker.savedTabs.new==0 and #tracker.savedTabs.ready==0)
assert(#planning.atlasActiveSnapshot==0)
local saved=ForeverQuestAdvisorDB.turnedIn
ForeverQuestAdvisorDB={turnedIn=saved}
assert(completeSet()[22] and not completeSet()[21])
print("Completed quests, combat cache, abandonment, reload and Alpha migration OK")
now=185
assert(not next((planning.mapQuestPins(1434,ctx))))
print("NPC offers, map isolation, expiry and nearby hints OK")
""")

# World buff plans are player announcements, never evidence of a received aura.
lua.execute("""
local addon={L=function(x) return x end}
local now,calls,notices=1000000000,{},{}
local function GetServerTime() return now end
local function GetTime() return now end
local function UnitFullName() return "Player","Realm" end
local function IsInGuild() return true end
local function IsInGroup() return true end
local function IsInRaid() return false end
local function InCombatLockdown() return false end
local function print(t) notices[#notices+1]=t end
local ForeverQuestAdvisorDB={}
local C_ChatInfo={
 RegisterAddonMessagePrefix=function() return true end,
 SendAddonMessage=function(p,v,channel) calls[#calls+1]={v,channel};return true end
}
local aura
local C_UnitAuras={GetAuraDataByIndex=function(_,i) if i==1 then return aura end end}
local deferred
local C_Timer={NewTicker=function() end,After=function(_,fn) deferred=fn end}
local function GetGameTime() return 23,55 end
local function noop() end
local function CreateFrame()
 local f=setmetatable({},{__index=function() return noop end})
 f.SetScript=function(self,k,v) self[k]=v end
 f.CreateTexture=CreateFrame
 f.CreateFontString=CreateFrame
 f.IsShown=function() return true end
 return f
end
local UISpecialFrames={}
local function button(_,_,_,fn) return {SetPoint=noop,label=CreateFrame(),click=fn,SetEnabled=noop} end
local function run(...)
""" + Path("WorldBuffs.lua").read_text(encoding="utf8") + """
events:OnEvent("PLAYER_LOGIN")
addon.toggleBuffs(button,CreateFrame,noop)
window.rows[1].buttons[2].click()
local plans,db=state()
assert(#calls==2 and calls[1][2]=="GUILD" and calls[2][2]=="PARTY")
assert(plans["self:1"].at==now+600 and not current[1])
receive(calls[1][1],"GUILD","Player-Realm")
assert(not plans["Player-Realm:1"])
now=now+300;tick();tick()
assert(#calls==4 and #notices==2)
now=now+240;tick()
assert(#calls==6 and #notices==3)
now=now+60;tick()
assert(not next(plans) and not current[1])
local payload="2:"..(now+900)
receive(payload,"WHISPER","Other")
receive("2:"..(now+9000),"GUILD","Other")
receive("4:100","PARTY","Other")
assert(not next(plans))
receive(payload,"PARTY","Other")
receive(payload,"GUILD","Other")
assert(#notices==4 and nearest(plans,2).by=="Other")
receive("2:0","GUILD","Third")
assert(nearest(plans,2))
receive("2:0","GUILD","Other")
assert(not nearest(plans,2))
db.disableBuffSync=true
receive(payload,"GUILD","Other")
plan(3,10)
assert(not nearest(plans,2) and #calls==6)
plan(3,0)
aura={spellId=22888,expirationTime=now+120}
scan()
assert(current[1]==now+120)
aura=nil;scan();assert(not current[1])
now=now+120
assert(parse("СДАЮ ГОЛОВУ ОНИКСИИ через 10 мин!") == now+600)
assert(parse("Оня через 5") == now+300)
assert(parse("Ony head drop in 5 mins") == now+300)
assert(parse("Onyxia um 00:05") == now-now%60+600)
assert(parse("Ониксия в 00:05") == now-now%60+600)
for _,msg in ipairs({"Оня через 5?", "кто сдаёт голову через 5 минут", "они через 5 минут придут",
    "Ony raid in 10","when ony in 10","Оня через 15 сек","голова Ренда через 5 мин",
    "Оня через 90 минут","Оня в 00:05 мск","Оня в 30:02","Ony cancelled in 5",
    "сдаю голову через 5 минут шучу","Ониксия через 3 часа","сдаю квест через 5 минут"}) do
    assert(not parse(msg),msg)
end
db.disableBuffSync=nil
local function message(zone,base)
    events:OnEvent("CHAT_MSG_CHANNEL","Оня через 10 мин","Speaker","","",nil,nil,zone,1,base)
end
message(2,"Trade")
message(0,"Private")
assert(not plans.general)
message(1,"General")
assert(plans.general.at==now+600 and plans.general.chat and not plans.general.mine)
local first=plans.general
message(1,"General")
assert(plans.general==first)
receive("C:"..(now+601),"GUILD","Other")
local n=#calls
deferred()
assert(#calls==n+1 and calls[#calls][2]=="PARTY" and calls[#calls][1]=="C:"..(now+600))
deferred=nil
plans.general=nil
receive("C:"..(now+450),"GUILD","Other")
assert(plans.general and not deferred)
receive("1:"..(now+450),"GUILD","Other")
assert(not plans.general and plans["Other:1"])
receive("1:0","GUILD","Other")
db.disableBuffChat=true
message(1,"General")
receive("C:"..(now+450),"GUILD","Other")
assert(not plans.general)
db.disableBuffChat=nil
db.disableBuffSync=true
message(0,"Общий")
assert(plans.general and not deferred)
now=now+601
tick()
assert(not plans.general and not current[1])

end
run("FQA",addon)
""")
print("World buff UI, announcements, reminders, deduplication, cancellation, privacy and auras OK")

# Exercise the damage module in the same CI job as the Lua compilation check.
import runpy
runpy.run_path(str(Path(__file__).with_name("damage_smoke.py")))

lua.execute("""
local planning={}
local rows={}
local noop=function() end
local mock={GetWidth=function()return 1200 end, GetLeft=function()return 900 end,
 GetStringHeight=function()return 16 end, SetText=function(self,v) self.text=v end,
 Show=function(self) self.visible=true end,Hide=function(self)self.visible=false end}
local function widget()return setmetatable({},{__index=function(_,k)return mock[k] or noop end})end
mock.CreateTexture=widget
local CreateFrame,label=widget,widget
local UIParent=widget()
local C_Map={GetMapInfo=function()return {name="Тернистая долина"}end}
local function L(k)return k end
local function coordinatePair()return "32,1 / 29,2" end
local function questRewardCaption()return "3600 XP   60s" end
local function questInstructions(row)
 if row.leg or row.pending then return instructions(row) end
 return {"Цель","Цель"}
end
planning.priorityEvidence=noop
local escortDB={}
assert(loadfile("QuestDB.lua"))("",escortDB)
planning.questDB=escortDB.questDB
"""+part("-- Escort starts can","function planning.questStory").replace("local function questInstructions(row)","function instructions(row)")+part("function planning.hideQuestTip","function planning.trackerDifficulty")+"""
local owner=widget()
showQuestTooltip(owner,{title="Чары Мок'тардина",ready=true,priorityReason="Отложить",spot={map=1,x=32.1,y=29.2,npc="Провозвестник"}})
local function visible()
 local out={}
 for _,r in ipairs(planning.questTip.rows) do if r.visible then out[#out+1]=r.text end end
 return table.concat(out," ")
end
local v=visible()
showQuestTooltip(owner,{id=2768,title="Test",instance="Данж",liveOffer=true,spot={map=1444,x=53,y=55}})
assert(visible():find("Данж"))
local chicken={id=2766,title="ККХ",active=true,ready=true,spot={map=1444,x=53.4,y=55.7,npc="Робот"}}
local steps=instructions(chicken)
assert(steps[2]:find("между пещерами") and steps[3]:find("смени слой"))
showQuestTooltip(owner,chicken)
assert(visible():find("между пещерами") and visible():find("сопровождают"))
for _,id in ipairs({351,485,4243}) do assert(planning.escortMeeting({id=id,ready=true,spot={}})) end
for _,id in ipairs({2767,648,836,4245,94556,2742}) do
 assert(planning.escortMeeting({id=id,spot={}}))
 assert(not planning.escortMeeting({id=id,active=true,spot={}}))
 assert(not planning.escortMeeting({id=id,ready=true,spot={}}))
end
assert(not planning.escortMeeting({id=2766,ready=true,spot={npcID=7406}}))
assert(v:find("Готово к сдаче") and not v:find("Отложить"))
assert(select(2,v:gsub("Провозвестник",""))==1 and select(2,v:gsub("32,1 / 29,2",""))==1)
showQuestTooltip(owner,{title="Test",active=true})
assert(not visible():find("Провозвестник") and select(2,visible():gsub("Цель",""))==1)
local travel={title="Лихорадка Тернистой долины",leg={kind="Камень возвращения",action="Камень возвращения — Пиратская бухта",coords="Используй камень из сумки",lines={"1"},nextStep="После прибытия следуй гиду"},priorityReason="Расстояние до цели неизвестно, темп пока оценить нельзя.",pending={"Цель 0/1"}}
showQuestTooltip(owner,travel)
assert(visible():find("Пиратская бухта") and visible():find("Цель 0/1"))
assert(not visible():find("неизвестно") and not visible():find("из сумки") and not visible():find("следуй гиду"))
travel.leg.lines[2]="2. Корабль"
showQuestTooltip(owner,travel)
assert(visible():find("Корабль") and not visible():find("Цель 0/1"))
local loaded,cleared
mock.SetCreature=function(_,id)loaded=id end
mock.ClearModel=function()cleared=true; loaded=nil end
mock.SetDisplayInfo=function(_,id)loaded=-id end
planning.questDB={models={[123]=987}}
showQuestTooltip(owner,{title="Turn in",ready=true,spot={npcID=123}})
local portrait=planning.questTip.rows.portrait
assert(portrait.visible and loaded==-987)
showQuestTooltip(owner,{title="Kill",active=true,spot={npcID=555}})
assert(loaded==555 and cleared and portrait.visible and portrait==planning.questTip.rows.portrait)
showQuestTooltip(owner,{title="Object",active=true,spot={npcID=-7}})
assert(not portrait.visible and not loaded)
local akiris={active=true,id=617,title="Кипы акириса",xp=3600,gold=6000,minutes=4.2,
 pending={"Стебли акириса: 5/10"},itemUpgrade={name="Обжигающий кушак",icon=1234,quality=2},
 priorityReason="Подходящая награда для твоей экипировки: Обжигающий кушак.",
 spot={npcID=1907,npc="Добыча: Нага-исследователь",objective="Стебли акириса: 5/10",itemGoal=true,
 done=5,need=10,measured=true,lootKey="617:4029:1907",lootRate="~40% (4/10)",drops=4,trials=10}}
showQuestTooltip(owner,akiris)
local result=visible()
assert(result:find("5 / 10") and result:find("13 обысков") and result:find("3600 XP") and result:find("4 мин"))
assert(result:find("|T1234:") and select(2,result:gsub("Обжигающий кушак",""))==1)
assert(planning.questTip.rows.fill.visible and planning.questTip.rows.divider.visible)
akiris.spot.npcID=nil
showQuestTooltip(owner,akiris)
assert(not visible():find("13 обысков"))
mock.SetCreature=function()error("unknown creature")end
showQuestTooltip(owner,{title="Missing",active=true,spot={npcID=66}})
assert(not portrait.visible)
assert(not planning.questTip.rows.fill.visible and not planning.questTip.rows.divider.visible)
planning.hideQuestTip()
assert(not planning.questTip.visible)
print("Tracker tooltip: unique NPC, location, status and row reuse OK")
""")

lua.execute("""
local planning={}
local function L(k)return k end
local function mapPoint(map,x,y) return {map=map,x=x,y=y} end
local C_QuestLog={}
"""+part("function planning.recordTurnIn","local function loadProviders")+part("planning.winter={","local function makeQuest(")+part("local function available(id, active, done, context)","    local guide = planning.questGuides[id]")+"""
end
assert(planning.winterLevel(6962,60,44)==44 and planning.winterLevel(123,60,44)==60)
assert(planning.winterLevel(8746,60,20)==40)
assert(not available(6962,{},{},{}))
assert(available(6962,{},{},{liveOffers={[6962]=true}}))
assert(not available(6962,{[6962]=true},{},{liveOffers={[6962]=true}}))
assert(not planning.winterSpot(6962,false,{}))
assert(planning.winterSpot(6962,true,{}).map==1454)
assert(planning.winterSpot(7025,true,{}).map==1455)
assert(planning.winterSpot(7042,false,{}).map==1416)
print("Winter Veil: verified offers, scaling and faction turn-ins OK")
""")

lua.execute("""
local idx,side,level=nil,"Horde",44
local a={GetLanguage=function()return {index=idx}end,L=function(k)return k end}
function UnitFactionGroup()return side end
function UnitLevel()return level end
local today={year=2026,month=12,monthDay=15,hour=6,minute=0,weekday=3}
C_DateAndTime={GetCurrentCalendarTime=function()return today end}
C_Timer={NewTicker=function()end}
local methods={}
local function widget()return setmetatable({scripts={},shown=true},{__index=function(_,k)return methods[k] or function()end end})end
function methods:GetFrameLevel()return 1 end
function methods:SetScript(k,v)self.scripts[k]=v end
function methods:Show()self.shown=true;if self.scripts.OnShow then self.scripts.OnShow() end end
function methods:SetShown(v)self.shown=v;if v then self:Show() end end
function methods:IsShown()return self.shown end
function methods:Hide()self.shown=false end
function methods:CreateTexture()return widget()end
function methods:SetText(v)self.value=v end
CreateFrame=widget
ForeverQuestAdvisorDB={}
assert(loadfile("Events.lua"))("",a)
local E=a.Events
local function get(id,list)
 for _,r in ipairs(list or E.list())do if r.id==id then return r end end
end
assert(#E.list()==14)
local realList=E.list
for _,event in ipairs(realList()) do
    event.active=true
    event.left=60
    E.list=function()return {event} end
    local guide=E.guideEvents()
    assert(guide[event.id] and guide[event.name])
    for _,name in ipairs(event.names or {}) do assert(guide[name]) end
    assert(not guide["Мулгор"] and not guide["Thunder Bluff"])
    if event.id=="fair1" then assert(guide["Darkmoon Faire"]) end
end
E.list=realList
local fair={id=7926,ready=true,spot={map=1412,npc="Gelvas"},section="Mulgore"}
E.filter(fair)
assert(fair.waitEvent and not fair.spot and fair.waitEvent.where=="Элвиннский лес")
assert(fair.waitEvent.when:find("04.01.2027",1,true))
assert(not E.check({id=123456,section="Мулгор"}))
assert(not E.check({id=123456,section="Arathi Basin"}))
assert(E.check({id=8767}).when:find("25.12",1,true))
assert(not E.check({id=8746}))
for _,key in ipairs({171,8149,1657,8619,8897,9324,8193}) do assert(E.check({id=key}),key) end
assert(E.check({section="Noblegarden"}))
today.weekday=1; today.hour=15
assert(not E.check({id=8221}))
today.hour=16
assert(E.check({id=8221}))
today.weekday=3; today.hour=6
today.monthDay=13
assert(not E.check({id=7926,ready=true,spot={map=1412}}))
today.monthDay=14; today.hour=4
assert(E.check({id=7926,ready=true,spot={map=1412}}))
today.hour=6
today.monthDay=25
assert(not E.check({id=8767}))
today.year=2027;today.month=1;today.monthDay=5
assert(E.check({id=7905,ready=true,spot={map=1412}}))
assert(not E.check({id=7905,ready=true,spot={map=1429}}))
local changed={id=7926,ready=true,handIn={map=1412}}
E.filter(changed,{},function(map,x,y) return {map=map,x=x,y=y} end)
assert(changed.spot.map==1429 and changed.handIn==changed.spot and not changed.waitEvent)
assert(E.check({id=7894,offerMap=1412}))
assert(not E.check({id=7894,offerMap=1429}))
assert(E.check({id=8746}))
today.year=2026;today.month=12;today.monthDay=15
print("14 calendar entries, journal names and fair exclusions OK")
local win=get("winter")
assert(win.active and win.left==18*1440 and win.hint:find("Оргриммар"))
today.hour=5;today.minute=59
assert(not get("winter").active and get("winter").left==1)
today.year=2027;today.month=1;today.monthDay=2
assert(get("winter").left==1)
today.hour=6;today.minute=0
assert(not get("winter").active)
side="Alliance";idx=1;level=15
assert(get("winter").hint:find("Ironforge") and get("winter").hint:find("level 40"))
idx=2;assert(get("winter").name=="Winterhauchfest")
C_Calendar={GetMonthInfo=function()return {year=2027,month=1,numDays=31}end,
 GetNumDayEvents=function(m,d)if m==0 and d==2 then return 3 end return 0 end,
 GetDayEvent=function(m,d,i)return {calendarType=i==3 and "PLAYER" or "HOLIDAY"}end,
 GetHolidayInfo=function(m,d,i)return {name=i==1 and "Winter Veil" or "Other"..i,
 startTime={year=2027,month=1,monthDay=1},endTime={year=2027,month=1,monthDay=3}}end}
local live=E.list()
assert(#live==15 and get("winter",live).active and not get("winter",live).approx)
assert(get("winter",E.list(true)).left==1080)
local byName=E.guideEvents()
assert(byName.winter.left==1080 and byName["Зимний Покров"]==byName.winter and byName["Winter Veil"]==byName.winter)
local buttons={}
local function control(_,name,w,fn)local b=widget();b.label=widget();b.click=fn;buttons[#buttons+1]=b;return b end
local panel=widget();panel.settings=widget()
E.tracker(widget(),widget())
E.attach(panel,widget(),widget(),control,widget,function()end)
buttons[1].click();buttons[10].click();buttons[2].click();buttons[9].click()
local clocks,updates={},0
local oldCreate=CreateFrame
CreateFrame=function()
    local c=widget()
    clocks[#clocks+1]=c
    return c
end
function methods:SetTexCoord(x1,x2,y1,y2)
    assert(x1>=0 and x2<=1 and y1>=0 and y2<=1)
    updates=updates+1
end
local layers={}
local testFrame={GetWidth=function()return 720 end,CreateTexture=function()
    local t=widget();layers[#layers+1]=t;return t end}
for _,kind in ipairs({"wide","window","header","button","menu","row","shell","portrait","card","advisorHeader"}) do E.decorate(testFrame,kind) end
local fill=widget()
function fill:SetAlpha(v) self.alpha=v end
E.decorate(testFrame,"trackerRow",fill)
E.decorate(testFrame,"trackerSnow")
E.decorate(testFrame,"advisorSnow")
assert(fill.alpha==.38)
CreateFrame=oldCreate
assert(#clocks==4)
for _,c in ipairs(clocks) do
    assert(c.shown)
    local start=updates
    for i=1,3600 do c.scripts.OnUpdate(c,1/60) end
    if c==clocks[3] or c==clocks[4] then assert(updates-start>=590 and updates-start<=720)
    else assert(updates-start>1500 and updates-start<=2160) end
end
assert(E.trim.shown and E.garland.shown)
for _,t in ipairs(layers) do assert(t.shown) end
E.toggle.click();assert(not E.trim.shown and not E.garland.shown)
for _,t in ipairs(layers) do assert(not t.shown) end
for _,c in ipairs(clocks) do assert(not c.shown) end
assert(fill.alpha==1)
E.close.click()
C_DateAndTime=nil
assert(#E.list()==14 and not get("winter").active)
print("Events: 14 entries, locales, dates, native overrides, privacy, pagination and theme OK")
""")


lua.execute("""
local function compare(metrics)
    local role,oldMetrics,worn="fire",{power=13,spirit=4},{4329}
""" + part("        local fireDelta = role", "        return {id = item, name = name") + """
    return sidegrade,tradeoff
end
local same,trade=compare({fire=13,spirit=9})
assert(same and trade)
assert(not compare({fire=14,spirit=9}))
assert(not compare({fire=13,spellCritPct=1}))
print("Event ordering and fire belt comparison OK")
""")

lua.execute("local planning={}\n"+part('function planning.paceSample','function planning.updatePaceZones')+"""
local p={}
planning.paceSample(p,0,44,9900,10000)
planning.paceSample(p,20,45,100,12000)
assert(not planning.paceStats(p,30))
assert(planning.paceStats(p,60)==200)
planning.paceSample(p,700,45,400,12000)
local rate,diff,bins=planning.paceStats(p,1200)
assert(rate==30 and diff==50 and bins[1]==200)
assert(planning.paceStats(p,2000)==0 and #p.gains==0)
function planning.zoneRoutes(rows)
    assert(#rows==2)
    return {{id=-2,nearby=true,lines={1,2},xp=2000,minutes=10},
        {id=-1,nearby=false,leg={cost=10},spot={yards=540},lines={1,2},xp=3000,minutes=10}}
end
local q={active=true,spot={},level=44,xp=500}
local result=planning.paceZones({q,q,{active=true,ready=true,spot={}},{active=true,event={},spot={}}},{level=44})
assert(result[1].id==-2 and result[1].rate==200)
ForeverQuestAdvisorDB={}
planning.learnZone(2,44,1200,6000)
local h=planning.zoneHistory(2,44)
assert(not planning.zoneHistory(2,48))
h.kills,h.combat=10,80
assert(planning.killSeconds(2,44)==8)
local t={step={travelTarget=1}}
C_Map.GetBestMapForUnit=function()return 1454 end
local now=100
function GetTime()return now end
planning.tripClock(t)
now=160
planning.finishClock(t)
local learned=planning.paceZones({q,q},{map=1454,level=44})
assert(learned[1].id==-1 and learned[1].travel==3 and learned[2].personal==300 and learned[2].rate==233)
local addon={}
local function L(x)return x end
"""+part('function planning.otherZones','function planning.zoneChooser')+"""
local band={start=40,low=40,high=50}
addon.levelBands=function()return {[1]=band,[2]=band,[3]=band,[4]=band,[5]={start=46,high=55,low=45},[6]=band} end
planning.localZone=function()return 3 end
C_Map.GetMapInfo=function(id)return {name=tostring(id)} end
planning.travelLeg=function(ctx,id)if id~=4 then return {cost=8} end end
local choices=planning.otherZones({level=44,map=1454},learned)
assert(#choices==3 and choices[1].id==1 and choices[1].rate==250 and choices[1].travel==3)
assert(choices[2].id==2 and choices[2].rate==225 and choices[3].rate==nil)
assert(#planning.otherZones({level=44},{})==0)
assert(#planning.otherZones({level=44,map=1},{})==2)
print("Zone chooser filters, price of travel, fallback and personal history OK")
print("Rolling XPM, level-up, personal zone, combat and travel history OK")
""")

lua.execute("""
local destination,hidden,owned,cleared,combat
local function hideNavigation() hidden=true end
local function ownsWaypoint() return owned end
local function InCombatLockdown() return combat end
local C_Map={ClearUserWaypoint=function() cleared=true end}
local planning={}
"""+part("function planning.clearDestination()", "local function coordinatePair")+"""
for _,isMine in ipairs({true,false}) do
    destination={spot={},waypoint=true}
    owned,cleared,hidden=isMine,false,false
    planning.clearDestination()
    assert(hidden and not destination and cleared==owned)
end
combat=true
local saved={}
destination={spot=saved,waypoint=true}
planning.clearDestination()
assert(not destination and planning.deferredRouteWaypoint==saved)
print("Cancel route, preserve foreign pins and defer combat cleanup OK")
""")

mini = Path('Minimap.lua').read_text(encoding='utf8')
lua.execute("local addon={}\n" + mini[mini.index('function addon.routeOffset'):mini.index('function addon.minimapDirection')] + '''
local x,y=addon.routeOffset(0,200,200,false)
assert(x==0 and y==86)
x,y=addon.routeOffset(math.pi/2,200,200,false)
assert(math.abs(x-86)<.01 and math.abs(y)<.01)
x,y=addon.routeOffset(-math.pi*.75,200,200,true)
assert(math.abs(x+86)<.01 and math.abs(y+86)<.01)
print("Minimap edge marker OK")
''')

lua.execute("""
local compact,addon,planning={},{},{}
local texts={}
local function noop()end
local function obj()
    return setmetatable({SetScript=function(self,k,v) self[k]=v end,
        SetText=function(_,s)texts[s]=true end,GetStringHeight=function()return 13 end,
        CreateTexture=function()return obj()end,GetLeft=function()return 500 end,
        IsShown=function()return false end}, {__index=function()return noop end})
end
local CreateFrame,label,surface=obj,obj,noop
local UnitXP,UnitXPMax,UnitLevel=noop,noop,function()return 45 end
local function noSecret(x)return x end
local function L(x)return x end
local C_Timer={NewTicker=noop}
local C_Map={GetBestMapForUnit=function()return 1444 end}
local function GetTime()return 0 end
planning.zoneChooser=function(b)b.chooser=obj()end
planning.zoneHistory=noop
planning.paceStats=function()return false,false,{},0,0 end
compact.GetLeft=function()return 500 end
""" + part("function planning.createPace","local function createCompact") + """
planning.createPace({})
local b=compact.pace
b.zones={}
b.suggestName=false
b.suggest=false
b.OnEnter()
assert(texts['Замер через 60 сек.'] and texts['Мало данных для XPM'])
planning.paceStats=function()return 347,-50,{300,100},1200,6920 end
b.zones={{title='Feralas',rate=421,personal=392,travel=0},{title='Other',rate=145,travel=17}}
b.OnEnter()
assert(texts['347 XPM'] and texts['-50%'] and texts['Было: 692 XPM'])
assert(texts['421 XPM*'] and texts['Рядом'] and texts['17 мин.'])
b.zones={}
b.OnEnter()
print('Pace card warmup, decline, personal forecast and empty reset OK')
""")

lua.execute("local addon={}\n" + mini[mini.index('function addon.gatherOffset'):mini.index('function addon.gatherMarkers')] + """
local x,y=addon.gatherOffset(0,40,0,100,200,200,false)
assert(x==40 and y==0)
x,y=addon.gatherOffset(0,-40,math.pi/2,100,200,200,false)
assert(math.abs(x)<.01 and math.abs(y-40)<.01)
assert(not addon.gatherOffset(80,80,0,100,200,200,false))
assert(addon.gatherOffset(80,80,0,100,200,200,true))
print("Gathering minimap scale, rotation, square and round clipping OK")
""")

lua.execute("""
local function obj()
    return setmetatable({SetShown=function(self,v) self.visible=v end,
        Show=function(self) self.visible=true end,Hide=function(self) self.visible=false end},
        {__index=function(_,key) if key~="spot" then return function()end end end})
end
local assets,caption="",obj
local function place()end
local function drawQuestArea()end
local function L(x)return x end
local atlas={mapID=1444,layer=true,art={GetWidth=function()return 1100 end,GetHeight=function()return 700 end},
    searchAreas={},searchLayer={CreateTexture=obj,CreateLine=obj},objectiveLegend=obj()}
""" + atlas_src[atlas_src.index("local function layoutSearchAreas"):atlas_src.index("local function landmarkVisible")] + atlas_src[atlas_src.index("local function drawObjectives"):atlas_src.index("local function displayedRows")] + """
local points={}
for i=1,25 do points[i]={site=i,map=1444,x=75+i/100,y=31} end
points.gatherPath={points[1],points[2]}
drawObjectives({active=true,objectiveSpots=points})
assert(#atlas.searchAreas==25 and atlas.gatherLines[2].visible)
drawObjectives(nil)
assert(not atlas.searchAreas[1].visible and not atlas.gatherLines[2].visible and not atlas.gatherNumbers[1].visible)
""")
adv=Path("Advisor.lua").read_text(encoding="utf8")
lua.execute("""
local old={id=2987,spot={site="a"}}
local planning={gatherFocus=old}
local destination={id=2987,manual=true}
local function InCombatLockdown()return false end
local C_QuestLog={GetLogIndexForQuestID=function()return 1 end,GetInfo=function()return {questID=2987} end}
local function questContext()return {map=1444} end
local function makeQuest()return {id=2987,spot={site="b",map=1444}} end
local started=0
local function startNavigation(row) assert(row.spot.site=="b");started=started+1 end
""" + adv[adv.index("function planning.syncGather()"):adv.index("function planning.activeGather()")] + """
planning.syncGather()
assert(not planning.gatherFocus and started==0)
planning.gatherFocus=old
destination.manual=false
planning.syncGather()
planning.syncGather()
assert(started==1)
print("Gathering map cleanup, manual override and navigation advance OK")
""")

# Cross-check every quest/item/mob in the generated tables against the shipped journal.
lua.execute("""
local a={}
for _,file in ipairs({"Localization","QuestDB","LootData","LootGuide"}) do
    assert(loadfile(file..".lua"))("test",a)
end
ForeverQuestAdvisorDB={language="ruRU",lootCounts={["2862:9237:5249"]={1,7}}}
local db,loot=a.questDB,a.LootGuide
local goals,withMobs,haveRate,quests={},{},{},{}
for id,entries in pairs(db.objectives) do
    for _,e in ipairs(entries) do
        if e[2]=="item" then
            local key=id..":"..e[4]
            goals[key]=true
            for _,p in ipairs(e[5]) do
                if p[4] and p[4]>0 then assert(loot.find(id,e[4],p[4]),key) end
            end
        end
    end
end
local n,solo,group,small,classic=0,0,0,0,0
for key,rows in pairs(db.lootByQuest) do
    assert(goals[key] and #rows>0,key)
    local id,item=key:match("^(%d+):(%d+)$")
    local seen={}
    n=n+1
    quests[id]=true
    for _,r in ipairs(rows) do
        assert(r[1]>0 and not seen[r[1]] and loot.name(r[1])~="",key)
        seen[r[1]]=true
        assert(loot.find(id,item,r[1])==r and r[2]<=r[3] and r[4]>=0 and r[4]<=100,key)
        assert(not r[6] or (r[5]>0 and r[5]<=r[6]),key)
        assert(loot.rate(r)~=a.L("Шанс неизвестен"),key)
        if r[3]>0 or r[6] then withMobs[key]=true end
        if r[3]>=10 then solo=solo+1;haveRate[key]=true
        elseif (r[6] or 0)>=10 then group=group+1;haveRate[key]=true
        elseif r[3]>0 or r[6] then small=small+1
        else classic=classic+1 end
    end
end
local function size(t) local i=0;for _ in pairs(t) do i=i+1 end;return i end
print("Loot coverage",size(goals),n,size(quests),size(withMobs),size(haveRate),solo,group,small,classic)
local obj={type="item",text="Грива 8/10",numRequired=10,itemID=9237,finished=false}
C_QuestLog={GetQuestObjectives=function()return {obj} end}
local row={id=2862,active=true}
UnitGUID=function() return "Creature-0-1-2-3-5251-abc" end
assert(loot.preview(row.id,{lootItem=9237}):find("3/11"))
UnitGUID=nil
for _,lang in ipairs({"ruRU","enUS","deDE"}) do
    ForeverQuestAdvisorDB.language=lang
    local text=loot.story(row)
    for _,value in ipairs({"4/14","8/16","3/11","3/14","1/7","Classic 60%"}) do assert(text:find(value,1,true),text) end
    assert(not loot.rate(loot.find(2862,9237,5249)):find("60%%"))
end
assert(loot.rate(loot.find(2605,8428,5481),2605,8428):find("1/12",1,true))
assert(not loot.rate({1,1,1,0}):find("100%%"))
obj.itemID=123
assert(not loot.story(row))
obj.itemID=9237
obj.finished=true
assert(not loot.story(row))
ForeverQuestAdvisorDB=nil
C_QuestLog=nil
print("Per-mob loot, small samples, group, personal, language and live item checks OK")
""")

lua.execute("""
local addon,state={},{}
local shape="ROUND"
local function GetMinimapShape()return shape end
local C_Minimap={GetViewRadius=function()return 100 end}
local function pos(n,e)return {GetXY=function()return n,-e end} end
local Minimap={IsVisible=function()return true end,GetWidth=function()return 200 end,GetSize=function()return 200,200 end}
function Minimap:CreateTexture()
 return {ClearAllPoints=function()end, SetColorTexture=function()end,
 SetPoint=function(self,_,_,_,x,y) self.x=x;self.y=y end,
 SetSize=function(self,w,h)self.w=w;self.h=h end,
 Show=function(self) self.shown=true end,Hide=function(self)self.shown=false end}
end
""" + mini[mini.index("local function searchDisk"):mini.index("local function followsAnchor")] + """
local function check(area)
 addon.gatherMarkers(nil,area,1444,1,pos(0,0))
 local count=0
 for _,tex in ipairs(state.searchDisk) do
    if tex.shown then
        count=count+1
        local x,y=math.abs(tex.x)+tex.w/2,math.abs(tex.y)+tex.h/2
        assert(x<=100 and y<=100 and (shape=="SQUARE" or x*x+y*y<=10000))
    end
 end
 return count
end
local a={world=pos(0,115),map=1444,continent=1,farmRadius=45}
assert(check(a)>0)
shape="SQUARE"
assert(check(a)>0)
a.map=1445
assert(check(a)==0)
a.map=1444
assert(check(a)>0 and check(nil)==0)
print("Minimap quest disk, clipping, map change and cleanup OK")
""")

lua.execute("""
local planning,SlashCmdList,lines={},{},{}
local function L(x)return x end
local function noSecret(x)return x end
local function print(x)lines[#lines+1]=x end
local function UnitGUID()return "Creature-0-1-2-3-5258-ABC" end
local function UnitIsTapDenied()return true end
local function IsInRaid()return true end
local C_QuestLog={GetQuestTimers=function()return {{questID=2863,questTimer=185}} end,
 GetQuestObjectives=function()return {{numFulfilled=0}} end}
"""+part("function planning.alphaTimer()", "local function questInstructions")+part("SLASH_FQA2863A1=", "SLASH_FQABAGS1=")+"""
SlashCmdList.FQA2863A()
assert(lines[1]:find("0/5") and lines[1]:find("3:05") and lines[2]:find("5258") and #lines==4)
C_QuestLog.GetQuestTimers=nil
assert(not planning.alphaTimer())
""")
print("Quest 2863 timer, kill count, target, tap and raid checks OK")

lua.execute("""
local planning,compact={},{}
local arrival,destination
local function GetTime()return 110 end
local function mapPoint(map,x,y,ctx)
 return {map=map,x=x,y=y,measured=true,yards=0}
end
function planning.clearDestination()destination=nil end
local tab,offset,ctx="now",0
local function UnitGUID() return "Creature-0-1-2-3-5300-abc" end
local function noSecret(x)return x end
local function questContext() return ctx end
local function drawCompact(route) assert(route[1].id==3128) end
"""+part("function planning.workFocus","function planning.localQuests")+part("function planning.applyFocus","function planning.drawGuide")+part("function planning.combatFocus()", "local function refreshCompact()")+"""
ctx={level=46,map=1444,point=CreateVector2D(.541,.688)}
local p={index=3,map=1444,npcID=5300,done=8,farmGroup="3:item:9591",objective="8/20"}
local q={active=true,id=3128,level=50,objectiveSpots={p}}
local ogre={id=99,active=true}
assert(not planning.workFocus({q},ctx,nil,95))
compact.focus=planning.workFocus({q},ctx,5300,100)
local route={ogre}
destination={row=ogre,id=99,manual=true}
assert(not planning.applyFocus(route,ctx) and route[1]==ogre)
destination.manual=nil
assert(not planning.applyFocus({{escort=true}},ctx))
assert(planning.applyFocus(route,ctx) and route[1].id==3128 and not destination)
assert(arrival==route[1] and math.abs(arrival.spot.x-54.1)<.01)
p.done=9
assert(planning.workFocus({q},ctx,nil,195).row.id==3128)
assert(not planning.workFocus({q},ctx,nil,290))
q.ready=true
assert(not planning.workFocus({q},ctx,5300,291))
q.ready=false
compact.IsShown=function()return true end
compact.body=compact
compact.savedTabs={now={ogre}}
compact.routeCandidates={q}
destination={row=ogre,id=99}
planning.combatFocus()
assert(not destination and planning.guideID==3128)
""")
print("Feralas focus, progress, expiry, escort, manual route and completion OK")
