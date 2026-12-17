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
local incoming={}
for i,p in ipairs(a.roads) do
 for k=5,#p do
    local j=p[k]
    incoming[j]=incoming[j] or {}
    table.insert(incoming[j],i)
 end
end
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
    if not queue[idx] then short=short+1 end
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
