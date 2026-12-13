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
