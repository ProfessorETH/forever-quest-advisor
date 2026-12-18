from pathlib import Path
from lupa.lua51 import LuaRuntime
lua=LuaRuntime()
lua.execute("""
local a={}
function CreateVector2D(x,y) return {GetXY=function() return x,y end} end
local jobs={}
C_Timer={After=function(t,f) jobs[#jobs+1]=f end}
assert(loadfile("Roads.lua"))("",a)
assert(loadfile("RoadGuide.lua"))("",a)
function a.CurrentRoad() return true end
local function point(x,y) return {world=CreateVector2D(x,y),continent=1,feature=0} end
local route={turns={point(0,0),point(40,0)},spot=point(75,0)}
local function passed(x,y)
 return a.PassedRoadTurn(route,{north=-x,east=y,yards=math.sqrt(x*x+y*y)})
end
assert(not passed(-25,0))
assert(passed(0,8/.9144))
assert(passed(16,14))
assert(not passed(-16,14) and not passed(16,22))
route.turns[1].feature=1
assert(not passed(0,9) and not passed(16,14) and passed(0,6))
route.turns={point(0,0)}
route.spot=point(0,40)
assert(passed(14,16) and not passed(14,-16))
print("Road near miss, forward projection, reverse, cave and final segment OK")
local n=0
for id,p in ipairs(a.roads) do
 if id%40==0 then
    local q=p
    local prev
    for i=1,14 do
        local j=q[5]
        if j==prev then j=q[6] end
        if not j then break end
        prev=nil
        for k=5,#a.roads[j] do
            if a.roads[a.roads[j][k]]==q then prev=a.roads[j][k] end
        end
        q=a.roads[j]
    end
    local dest={spot={world=CreateVector2D(q[2],q[3]),continent=p[1]}}
    a.AutoRoad(dest,p[1],CreateVector2D(p[2],p[3]))
    while #jobs>0 do table.remove(jobs,1)() end
    if dest.turns then
        n=n+1
        for i=2,#dest.turns do
            local from=a.roads[dest.turns[i-1].node]
            local valid=false
            for k=5,#from do if from[k]==dest.turns[i].node then valid=true end end
            assert(valid)
        end
    end
 end
end
print("Verified real routes",n)
assert(n>60)
local db={}
assert(loadfile("QuestDB.lua"))("",db)
local maps,areas,samples={},0,0
for _,entries in pairs(db.questDB.objectives) do
 for _,e in ipairs(entries) do
    for _,p in ipairs(e[5]) do
        local s={map=p[1],x=p[2]/100,y=p[3]/100}
        assert(a.RoadGap({spot=s},s,{yards=150}))
        if not maps[s.map] then maps[s.map]=true;areas=areas+1 end
        samples=samples+1
    end
 end
end
assert(areas>20)
print("Unmapped approach guard: maps and objective positions",areas,samples)
local incoming={}
for i,p in ipairs(a.roads) do
 for k=5,#p do
    local j=p[k]
    incoming[j]=incoming[j] or {}
    table.insert(incoming[j],i)
 end
end
local links,walked,stale,protected=0,0,0,0
for id,p in ipairs(a.roads) do
    for k=5,#p do
        local q=a.roads[p[k]]
        assert(q and q[1]==p[1] and (p[2]-q[2])^2+(p[3]-q[3])^2<=350^2,id)
        local dx,dy=q[2]-p[2],q[3]-p[3]
        local d=math.sqrt(dx*dx+dy*dy)
        local spot={from=CreateVector2D(p[2],p[3]),world=CreateVector2D(q[2],q[3])}
        local route={turns={spot},auto=true}
        if d>76 then
            assert(not a.RoadGap(route,spot,{yards=d/2,north=dx/2,east=-dy/2}))
            assert(a.RoadGap(route,spot,{yards=d/2+40,north=dx/2-40*dy/d,east=-dy/2-40*dx/d}))
        end
        assert(a.RoadGap({},spot,{yards=100}))
        assert(not a.RoadGap({direct=true},spot,{yards=100}))
        -- Replay a delayed update on every directed road, including the last pair.
        local start={feature=p[4],world=spot.from,continent=p[1]}
        spot.feature,spot.continent=q[4],q[1]
        local function replay(distance,bend)
            start.bend=bend
            local r={spot=spot,turns={start,spot},auto=true}
            local t=distance/d
            a.AutoRoad(r,p[1],CreateVector2D(p[2]+dx*t,p[3]+dy*t))
            return r.turns[1]~=start or a.PassedRoadTurn(r,{yards=distance,north=-dx*t,east=dy*t})
        end
        if p[4]==0 and q[4]==0 and d>0 then
            for _,distance in ipairs({d*.55,d}) do
                for _,bend in ipairs({false,true}) do
                    walked=walked+1
                    if not replay(distance,bend) then stale=stale+1 end
                end
            end
        elseif p[4]~=0 and d>10 then
            assert(not replay(9,true))
            protected=protected+1
        end
        links=links+1
    end
end
print("Map nodes and links checked",#a.roads,links)
print("Outdoor replays, stale turns, protected exits",walked,stale,protected)
assert(stale==0 and walked>0 and protected>0)
local tested,short,total=0,0,0
for id,q in ipairs(a.roads) do
 if q[4]==1 or q[4]==2 or q[4]==4 then
    total=total+1
    local queue,seen={{id,0}},{[id]=true}
    local idx=1
    while queue[idx] do
        local i,d=unpack(queue[idx])
        local p=a.roads[i]
        local dist=math.sqrt((p[2]-q[2])^2+(p[3]-q[3])^2)
        if dist>=40 and d<dist*5+480 then
            local dest={spot={world=CreateVector2D(q[2],q[3]),continent=p[1]}}
            a.AutoRoad(dest,p[1],CreateVector2D(p[2],p[3]))
            while #jobs>0 do table.remove(jobs,1)() end
            local last=dest.turns and a.roads[dest.turns[#dest.turns].node]
            assert(last and last[2]==q[2] and last[3]==q[3] and last[4]==q[4],id)
            tested=tested+1
            break
        end
        for _,j in ipairs(incoming[i] or {}) do
            if not seen[j] then
                local b=a.roads[j]
                queue[#queue+1]={j,d+math.sqrt((p[2]-b[2])^2+(p[3]-b[3])^2)}
                seen[j]=true
            end
        end
        idx=idx+1
    end
    if not queue[idx] then
        local approach=incoming[id]
        assert(approach and #approach>0)
        for _,j in ipairs(approach) do
            local entry=a.roads[j]
            assert((q[2]-entry[2])^2+(q[3]-entry[3])^2<40^2)
        end
        short=short+1
    end
 end
end
assert(tested>0 and tested+short==total)
print("Gate routes, no qualifying approach, total",tested,short,total)
""")

lua.execute("""
local a={roads={{1,0,0,0,2},{1,80,0,0,3},{1,100,0,1}}}
function a.CurrentRoad() return true end
assert(loadfile("RoadGuide.lua"))("",a)
local target={spot={world=CreateVector2D(112,0),continent=1}}
a.AutoRoad(target,1,CreateVector2D(0,0))
assert(target.turns and target.turns[#target.turns].node==3,"route stopped before the gate")
a.AutoRoad(target,1,CreateVector2D(0,0))
a.AutoRoad(target,1,CreateVector2D(0,90))
assert(not target.turns and not target.auto,"stale path survived deviation")
print("Road endpoint and deviation OK")
local b={roads={{1,0,0,0,2},{1,90,0,0,3},{1,180,0,0},{1,405,0,0}}}
function b.CurrentRoad() return true end
assert(loadfile("RoadGuide.lua"))("",b)
local d={spot={world=CreateVector2D(405,0),continent=1}}
b.AutoRoad(d,1,CreateVector2D(0,0))
assert(d.turns and d.turns[3].partial and d.turns[3].node==3)
d.turns=nil
assert(b.RoadGap(d,d.spot,{yards=225}))
b.roads[4][4]=1
local cave={spot=d.spot}
b.AutoRoad(cave,1,CreateVector2D(0,0))
assert(not cave.turns)
local c={roads={{1,0,0,0,2},{1,-90,0,0,1},{1,90,25,0,4},{1,180,25,0,3}}}
function c.CurrentRoad()return true end
assert(loadfile("RoadGuide.lua"))("",c)
local alt={spot=d.spot}
c.AutoRoad(alt,1,CreateVector2D(0,0))
assert(alt.turns[1].marker and alt.turns[1].node==3)
assert(c.RoadGap(alt,alt.turns[1],{yards=11}))
assert(not c.PassedRoadTurn(alt,{yards=11}))
print("Disconnected trail ends before gap and preserves cave guard OK")
""")

lua.execute('''
local a={roads={}}
assert(loadfile("RoadGuide.lua"))("",a)
local function point(x,k) return {feature=k or 0,continent=1,world=CreateVector2D(x,0)} end
local dest={spot=point(200),turns={point(0),point(50),point(100)},auto=true}
a.AutoRoad(dest,1,CreateVector2D(72,4))
assert(#dest.turns==1 and dest.turns[1].world:GetXY()==100)
dest.turns={point(0),point(50,1),point(100)}
a.AutoRoad(dest,1,CreateVector2D(72,4))
assert(#dest.turns==3)
a.toggleDirect(dest)
assert(dest.direct and not dest.turns)
a.AutoRoad(dest,1,CreateVector2D(72,4))
assert(not dest.searching and not dest.tried)
a.toggleDirect(dest)
assert(not dest.direct)
print("Shortcut rejoin, cave guard and direct mode OK")
''')

lua.execute('''
local a={roads={{1,0,0,0,2},{1,90,0,0,3},{1,90,90,0}}}
function a.CurrentRoad()return true end
assert(loadfile("RoadGuide.lua"))("",a)
local dest={spot={world=CreateVector2D(90,90),continent=1}}
a.AutoRoad(dest,1,CreateVector2D(0,0))
assert(dest.turns[2].bend)
table.remove(dest.turns,1)
assert(not a.PassedRoadTurn(dest,{yards=12,north=12,east=0}))
assert(a.PassedRoadTurn(dest,{yards=6,north=6,east=0}))
assert(a.PassedRoadTurn(dest,{yards=15,north=0,east=15}))
local node=dest.turns[1]
local far={yards=49,north=0,east=49}
assert(a.PassedRoadTurn(dest,far))
assert(not a.PassedRoadTurn(dest,{yards=49,north=9,east=48}))
dest.blocks={{}}
assert(not a.PassedRoadTurn(dest,far))
dest.blocks=nil
node.from=CreateVector2D(90,60)
assert(not a.PassedRoadTurn(dest,far))
dest.turns[2]=nil
assert(not a.PassedRoadTurn(dest,far))
print("Sharp terrain turn, delayed update, switchback and outgoing corridor OK")
''')

lua.execute("""
local clock,speed,combat,facing=0,7,false,0
GetTime=function()return clock end
GetPlayerFacing=function()return facing end
GetUnitSpeed=function()return speed end
InCombatLockdown=function()return combat end
for cont=0,1 do
 local a={roads={{cont,0,0,0,2,3},{cont,100,0,0},{cont,0,40,0,4},{cont,100,40,0,2}}}
 function a.CurrentRoad()return true end
 assert(loadfile("RoadGuide.lua"))("",a)
 local d={spot={world=CreateVector2D(100,0),continent=cont}}
 local function wait(seconds)
    for i=1,seconds*4 do
        clock=clock+.25
        a.AutoRoad(d,cont,CreateVector2D(0,0))
        if d.turns and d.turns[1].node==1 then table.remove(d.turns,1) end
    end
 end
 speed=0;wait(4);assert(not d.blocks and d.turns[1].node==2)
 speed=7;combat=true;wait(4);assert(not d.blocks)
 combat=false;facing=math.pi;wait(4);assert(not d.blocks)
 facing=0;wait(4)
 assert(d.blocks and d.turns[1].node==3,"must use alternate path")
 assert(a.RoadObstructed(d,CreateVector2D(0,0),d.spot))
 assert(not a.RoadObstructed(d,CreateVector2D(0,0),d.turns[1]))
 clock=clock+61;wait(1);assert(not d.blocks)
 for i=#a.roads,1,-1 do a.roads[i]=nil end
 local empty={spot=d.spot}
 d=empty;wait(4)
 assert(d.blocks and not d.turns and a.RoadObstructed(d,CreateVector2D(0,0),d.spot))
 assert(not a.RoadObstructed(d,CreateVector2D(0,20),d.spot))
 a.toggleDirect(d);assert(not d.blocks)
 d.manual=true;d.direct=nil;wait(4);assert(not d.blocks)
 GetBindingKey=function()return "W" end
 IsKeyDown=function(key)return key=="W" end
 d.manual=nil;speed=0
 GetCurrentKeyBoardFocus=function()return true end
 wait(4);assert(not d.blocks)
 GetCurrentKeyBoardFocus=nil
 wait(4);assert(d.blocks)
 IsKeyDown=nil;GetBindingKey=nil
end
print("Obstruction, reroute, cooldown, manual route and empty graph on both continents OK")
""")

lua.execute("""
local a={}
assert(loadfile("Roads.lua"))("",a)
assert(loadfile("RoadGuide.lua"))("",a)
function a.CurrentRoad()return true end
C_Timer={After=function(t,f)f()end}
local function pos(x,y)return CreateVector2D(-2366.65-y*46.333,5441.7-x*69.5) end
-- Starting just beyond the nearest road node used to pin a false bend behind us.
local fork={spot={map=1444,x=40.7,y=14.8,world=pos(40.7,14.8),continent=1}}
a.AutoRoad(fork,1,pos(48.15,24.7))
local behind=fork.turns[1]
local initial=behind.world:GetXY()
assert(initial>pos(48.15,24.7):GetXY(),"Feralas fork started behind player")
a.AutoRoad(fork,1,pos(48.4,24.2))
assert(fork.turns[1].world:GetXY()>=initial,"Feralas fork returned to an earlier node")
local north,west=pos(48.4,24.2):GetXY()
local n,w=fork.turns[1].world:GetXY()
if (n-north)^2+(w-west)^2<=49 then table.remove(fork.turns,1) end
n,w=fork.turns[1].world:GetXY()
assert(n>north and w>west)
local d={spot={map=1444,x=64,y=68.6,world=pos(64,68.6),continent=1}}
local function gate(x,y)return a.HighWilderness(d,1444,CreateVector2D(x/100,y/100)) end
local x,y=gate(67.7,60.3)
assert(x==61.8 and y==54)
d.approach={world=pos(x,y),continent=1}
a.AutoRoad(d,1,pos(67.7,60.3))
assert(d.turns and #d.turns>20)
local first=d.turns[1].world
local n,w=first:GetXY()
local px,py=pos(67.7,60.3):GetXY()
assert(n>px and w<py)
assert(gate(68,50.1)==61.8 and gate(63.8,50.7)==61.8)
assert(gate(61.8,54)==60.8 and gate(60.8,57.1)==60.2)
assert(gate(60.2,59.7)==59.8 and not gate(59.8,63.2))
d.direct=true
assert(not gate(67.7,60.3))
print("Feralas 67.7/60.3 to 64/68.6 via northern road OK",#d.turns)
""")

lua.execute("""
local a={roads={}}
assert(loadfile("RoadGuide.lua"))("",a)
function a.CurrentRoad()return true end
local now=0
GetTime=function()return now end
GetUnitSpeed=nil
ForeverQuestAdvisorDB={}
local function trip(map)
 return {map=map,spot={map=map,continent=1,world=CreateVector2D(100,0)}}
end
local function move(d,x,y)
 now=now+.5
 local p=CreateVector2D(x,y)
 a.AutoRoad(d,1,p)
 return p
end
local d=trip(1444)
for x=0,80,5 do move(d,x,0) end
assert(not ForeverQuestAdvisorDB.localTrails)
a.SaveApproach(d,1,CreateVector2D(80,0))
assert(#ForeverQuestAdvisorDB.localTrails==1)
local again=trip(1444)
move(again,5,0)
assert(again.turns and again.turns[1].personal and again.turns[1].from)
local other=trip(1443)
move(other,5,0);assert(not other.turns)
for x=10,40,5 do move(other,x,0) end
move(other,80,0)
a.SaveApproach(other,1,CreateVector2D(80,0))
assert(#ForeverQuestAdvisorDB.localTrails==1)
for _,api in ipairs({"IsFlying","UnitOnTaxi","IsFalling","IsSwimming","UnitIsDeadOrGhost"}) do
 _G[api]=function()return true end
 local invalid=trip(1443)
 for x=0,80,5 do move(invalid,x,0) end
 a.SaveApproach(invalid,1,CreateVector2D(80,0))
 assert(#ForeverQuestAdvisorDB.localTrails==1)
 _G[api]=nil
end
print("Personal approach completion, reuse, zone isolation, teleport and excluded movement OK")
""")

lua.execute("""
local a={roads={{1,0,0,0,2},{1,90,0,0,3},{1,180,0,0}}}
assert(loadfile("RoadGuide.lua"))("",a)
function a.CurrentRoad()return true end
function a.UseFarmApproach(d,s)d.spot=s;return true end
local function spot(x,y,npc)
 return {map=1444,continent=1,world=CreateVector2D(x,y),npcID=npc,farmGroup="1:monster:5300",farmRadius=65}
end
local camp=spot(180,0,5300)
local d={spot=spot(0,480,5300),row={objectiveSpots={spot(175,0,5304),camp}}}
a.AutoRoad(d,1,CreateVector2D(0,0))
assert(d.turns and d.turns[#d.turns].node==3 and d.spot==camp)
print("Same mob reachable camp and wrong NPC rejection OK")
""")

lua.execute("""
local a={roads={{1,0,0,0,2},{1,35,0,0},{1,450,0,5}}}
assert(loadfile("RoadGuide.lua"))("",a)
function a.CurrentRoad()return true end
for i,dir in ipairs({"С","СВ","В","ЮВ","Ю","ЮЗ","З","СЗ"}) do
 local angle=(i-1)*math.pi/4
 assert(a.RoadBearing({north=math.cos(angle),east=math.sin(angle)})==dir)
end
assert(not a.RoadBearing({north=0,east=0}))
local d={spot={world=CreateVector2D(450,0),continent=1}}
a.AutoRoad(d,1,CreateVector2D(0,0))
assert(#d.turns==2 and d.turns[2].partial and d.turns[2].node==2)
a.roads[1][5]=nil
local gap={spot=d.spot}
a.AutoRoad(gap,1,CreateVector2D(0,0))
assert(not gap.turns and a.RoadGap(gap,gap.spot,{yards=450}))
print("Eight bearings, partial approach and disconnected cliff OK")
""")

lua.execute("""
local a={roads={{1,0,0,0,2},{1,90,0,0,3},{1,180,0,0}}}
assert(loadfile("RoadGuide.lua"))("",a)
function a.CurrentRoad()return true end
local function run()
 local d={map=1444,spot={map=1444,continent=1,world=CreateVector2D(420,0)}}
 a.AutoRoad(d,1,CreateVector2D(0,0))
 return d
end
local trail={map=1444,c=1,x=420,y=0,r=0,path={}}
ForeverQuestAdvisorDB={localTrails={trail}}
for x=180,420,5 do table.insert(trail.path,{x,0}) end
local d=run()
assert(d.learned and d.turns[4].personal and not d.turns[3].partial)
assert(d.turns[#d.turns].world:GetXY()==420)
local function other(x,target)
 local trip={map=1444,spot={map=1444,continent=1,world=CreateVector2D(target,0)}}
 a.AutoRoad(trip,1,CreateVector2D(x,0))
 return trip
end
local midway=other(200,300)
assert(midway.learned and math.abs(midway.turns[#midway.turns].world:GetXY()-300)<=6)
assert(not other(300,200).learned)
trail.map=1411
assert(not run().learned)
trail.map=1444
for _,pt in ipairs(trail.path)do pt[2]=20 end
assert(not run().learned)
assert(a.RoadGap({approach={}}, {}, {yards=400}))
print("Recorded continuation, map mismatch, offset and unlinked pass OK")
""")

lua.execute("""
local a={roads={{1,0,0,0,2,3},{1,90,0,0},{1,0,90,0}}}
assert(loadfile("RoadGuide.lua"))("",a)
function a.CurrentRoad()return true end
local trail={map=1444,c=1,x=450,y=0,r=0,path={}}
ForeverQuestAdvisorDB={localTrails={trail}}
for x=0,450,5 do table.insert(trail.path,{x,90-x/5}) end
local d={spot={map=1444,continent=1,world=CreateVector2D(450,0)},map=1444}
a.AutoRoad(d,1,CreateVector2D(0,0))
assert(d.learned and d.turns[2].node==3 and d.turns[3].personal and not d.turns[2].partial)
local endX,endY=d.turns[#d.turns].world:GetXY()
assert(endX==450 and endY==0)
local point=CreateVector2D(0,0)
local short={spot={world=CreateVector2D(90,0),continent=1}}
local function preview(state,dist)assert(state=="preview" and dist==90) end
a.LongRoad(short,1,point,preview)
assert(short.longPreview and not short.turns)
a.toggleDirect(short)
assert(not short.longPreview)
a.toggleDirect(short)
a.LongRoad(short,1,point,preview)
a.LongRoad(short,1,CreateVector2D(40,0),function(state)assert(state=="missing")end)
assert(not short.longPreview and not short.turns)
print("Approach via recorded fork, preview cancellation and stale start OK")
""")

lua.execute('''
local a={roads={{1,0,0,0,2},{1,90,0,0,4},{1,30,18,0,5},{1,180,0,0},{1,120,18,0,4}}}
assert(loadfile("RoadGuide.lua"))("",a)
function a.CurrentRoad()return true end
local now=0
GetTime=function()return now end
ForeverQuestAdvisorDB={}
C_Timer={After=function(t,f)f()end}
local function p(x,y)return CreateVector2D(x,y) end
local d={spot={world=p(180,0),continent=1}}
a.AutoRoad(d,1,p(0,0))
assert(d.turns[1].node==1)
table.remove(d.turns,1)
a.AutoRoad(d,1,p(30,18))
assert(d.turns[1].node==2)
now=.3
a.AutoRoad(d,1,p(30,4))
now=.7
a.AutoRoad(d,1,p(30,18))
assert(d.turns[1].node==2)
now=1.5
a.AutoRoad(d,1,p(30,18))
assert(d.tried[2]==18 and d.turns[1].node==3 and d.turns[2].node==5)
for id,c in pairs({[1414]=1,[1415]=0,[2548]=0,[2652]=1,[2482]=1,[2521]=2991}) do
 local world,tl=a.RoadWorld(id,p(0,0))
 local _,br=a.RoadWorld(id,p(1,1))
 local n,w=tl:GetXY()
 local s,e=br:GetXY()
 assert(world==c and n>s and w>e)
end
local island={map=2521,spot={map=2521,continent=2991,world=p(180,0)}}
a.AutoRoad(island,2991,p(0,0))
assert(not island.turns and island.trace)
print("Live fork reroute, brief deviation guard and all six map transforms OK")
''')

lua.execute('''
local a={roads={{1,0,0,0,2},{1,90,0,0,3},{1,270,0,0,4},{1,400,0,0}}}
assert(loadfile("RoadGuide.lua"))("",a)
function a.CurrentRoad()return true end
local function p(x,y)return CreateVector2D(x,y) end
local d={spot={world=p(180,8),continent=1}}
a.AutoRoad(d,1,p(0,0))
local endNode=d.turns[#d.turns]
assert(endNode.world:GetXY()==180 and endNode.node==3)
local moving={spot={world=p(400,0),continent=1}}
a.AutoRoad(moving,1,p(145,2))
assert(moving.turns[1].world:GetXY()==270 and moving.turns[1].from)
local other={roads={}}
for i=1,7600 do other.roads[i]={0,i,0,0} end
for i=1,4 do
 local n=a.roads[i]
 other.roads[i+7600]={1,n[2],0,0,n[5] and n[5]+7600}
end
assert(loadfile("RoadGuide.lua"))("",other)
function other.CurrentRoad()return true end
local jobs={}
C_Timer={After=function(t,f) jobs[#jobs+1]=f end}
local pending={spot={world=p(400,0),continent=1}}
other.AutoRoad(pending,1,p(0,0))
assert(pending.searching)
other.AutoRoad(pending,1,p(145,2))
while #jobs>0 do table.remove(jobs,1)() end
assert(pending.turns[1].world:GetXY()==270 and pending.tried[1]==145)
print("Projected exit, mid-road start and obsolete asynchronous search OK")
''')

lua.execute('''
local a={roads={{1,250,0,0,2},{1,400,0,0,3},{1,550,0,0}}}
assert(loadfile("RoadGuide.lua"))("",a)
function a.CurrentRoad()return true end
C_Timer={After=function(t,f)f()end}
local trail={map=1444,c=1,x=250,y=80,r=0,path={}}
ForeverQuestAdvisorDB={localTrails={trail}}
for x=0,250,5 do table.insert(trail.path,{x,0}) end
for y=5,80,5 do table.insert(trail.path,{250,y}) end
local function run()
 local d={map=1444,spot={map=1444,continent=1,world=CreateVector2D(550,0)}}
 a.AutoRoad(d,1,CreateVector2D(0,0))
 return d
end
local trip=run()
assert(trip.learned and trip.turns[1].personal and trip.turns[#trip.turns].node==3)
a.roads[1][4]=1
assert(not run().learned)
print("Completed walk to road, unrelated destination and cave exclusion OK")
''')

lua.execute('''
local a={roads={{1,0,0,0,2},{1,0,150,0,3},{1,300,150,0,4},{1,300,0,0}}}
assert(loadfile("RoadGuide.lua"))("",a)
local function point(x,y) return {continent=1,world=CreateVector2D(x,y)} end
local jobs={}
C_Timer={After=function(t,f) jobs[#jobs+1]=f end}
local s,t=point(0,0),point(300,0)
assert(a.RouteYards(s,t)==360)
assert(a.RouteYards(s,t)==360 and #jobs==1)
while #jobs>0 do table.remove(jobs,1)() end
assert(a.routeTimesChanged and a.RouteYards(s,t)==600)
a.RouteYards(t,s)
while #jobs>0 do table.remove(jobs,1)() end
assert(a.RouteYards(t,s)==420)
print("Background road distance, directed detour and cache OK")
''')
