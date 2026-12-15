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
""")
