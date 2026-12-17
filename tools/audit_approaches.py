"""Run from the addon root with the local AdventureGuideForever geometry file."""
from pathlib import Path
import sys
from lupa.lua51 import LuaRuntime
import re
geometry=Path(sys.argv[1]) if len(sys.argv)>1 else next(Path('..').glob('Adventure*/source/*/Data/Geometry.lua'))
geo=geometry.read_text(encoding="utf8")
g=re.findall(r'\[(\d+)\] = \{ name = ".*?", continent = (\d+), cx = ([\d.-]+), cy = ([\d.-]+), sx = ([\d.-]+), sy = ([\d.-]+)',geo)
lua=LuaRuntime()
lua.execute('geo={'+','.join('[%s]={%s,%s,%s,%s,%s}'%t for t in g)+'}')
lua.execute("""
local a={}
function CreateVector2D(x,y)return {GetXY=function() return x,y end}end
local jobs={}
C_Timer={After=function(t,f) jobs[#jobs+1]=f end}
for _,f in ipairs({"Roads","RoadGuide","QuestDB"}) do assert(loadfile(f..".lua"))("",a) end
function a.CurrentRoad()return true end
local markers,alternates,close=0,0,0
local counts,missing={},{}
local tests,found,z,partial=0,0,0,0
for _,entries in pairs(a.questDB.objectives) do for _,e in ipairs(entries) do for _,p in ipairs(e[5]) do
 local id=p[1]
 local g=geo[id]
 if not g then missing[id]=true
 elseif (counts[id] or 0)<8 then
 if not counts[id] then z=z+1 end
 counts[id]=(counts[id] or 0)+1
 local c,x,y,sx,sy=unpack(g)
 x=x+(.5-p[3]/10000)*sy
 y=y+(.5-p[2]/10000)*sx
 local start,best=nil,1e15
 -- Keep the same origin pool for before/after comparisons. Appended
 -- endpoints are available to the route search, not the sample selector.
 for ri,r in ipairs(a.roads) do if ri<=23778 and r[1]==c then
 local diff=math.abs(math.sqrt((r[2]-x)^2+(r[3]-y)^2)-450)
 if diff<best then start=r;best=diff end end end
 local dest={spot={world=CreateVector2D(x,y),continent=c}}
 a.AutoRoad(dest,c,CreateVector2D(start[2],start[3]))
 while #jobs>0 do table.remove(jobs,1)() end
 tests=tests+1
 if dest.turns then
  local u,v=dest.turns[#dest.turns].world:GetXY()
  if not dest.turns[1].marker and (u-x)^2+(v-y)^2<=38^2 then close=close+1 end
  found=found+1;if dest.turns[1].marker then markers=markers+1;assert(a.RoadGap(dest,dest.turns[1],{yards=20})) end
  if dest.turns[#dest.turns].partial then partial=partial+1 end
  for i=2,#dest.turns do
    local prev=a.roads[dest.turns[i-1].node]
    local ok=false
    for k=5,#prev do if prev[k]==dest.turns[i].node then ok=true end end
    assert(ok)
  end
 else
  assert(a.RoadGap(dest,dest.spot,{yards=450}))
  local npc=e[2]=="monster" and e[4] or p[4]
  if npc and npc>0 and e[3]>1 then
    local spots={}
    for _,q in ipairs(e[5]) do
      if q[1]==id and (e[2]=="monster" or q[4]==npc) then
        local _,cx,cy,w,h=unpack(g)
        spots[#spots+1]={map=id,continent=c,npcID=npc,farmGroup="test",farmRadius=65,
            world=CreateVector2D(cx+(.5-q[3]/10000)*h,cy+(.5-q[2]/10000)*w)}
      end
    end
    local alt={spot={map=id,continent=c,npcID=npc,farmGroup="test",farmRadius=65,world=dest.spot.world},row={objectiveSpots=spots}}
    function a.UseFarmApproach(d,s) d.spot=s;return true end
    a.AutoRoad(alt,c,CreateVector2D(start[2],start[3]))
    while #jobs>0 do table.remove(jobs,1)() end
    if alt.turns then
        assert(alt.spot.world~=dest.spot.world and alt.spot.npcID==npc)
        alternates=alternates+1
    end
  end
  print("Missing",id,p[2]/100,p[3]/100,start[2],start[3])
 end
 end
end end end
print("Connected approaches within 38 yards",close)
print("Alternate camps for missing routes",alternates)
assert(z>0 and tests>0)
print("Maps, samples, approaches, partial, markers, unresolved",z,tests,found-partial,partial-markers,markers,tests-found)
for id in pairs(missing) do print("missing",id) end
""")