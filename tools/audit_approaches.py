"""Run from the addon root with the local AdventureGuideForever geometry file."""
from pathlib import Path
import sys
from lupa.lua51 import LuaRuntime
import re
# --all runs every objective position instead of eight per map.
args=[arg for arg in sys.argv[1:] if arg!="--all"]
geometry=Path(args[0]) if args else next(Path('..').glob('Adventure*/source/*/Data/Geometry.lua'))
geo=geometry.read_text(encoding="utf8")
g=re.findall(r'\[(\d+)\] = \{ name = ".*?", continent = (\d+), cx = ([\d.-]+), cy = ([\d.-]+), sx = ([\d.-]+), sy = ([\d.-]+)',geo)
lua=LuaRuntime()
lua.globals().all_positions="--all" in sys.argv
lua.execute('geo={'+','.join('[%s]={%s,%s,%s,%s,%s}'%t for t in g)+'}')
lua.execute("""
local a={}
function CreateVector2D(x,y)return {GetXY=function() return x,y end}end
local jobs={}
C_Timer={After=function(t,f) jobs[#jobs+1]=f end}
for _,f in ipairs({"Roads","RoadGuide","QuestDB"}) do assert(loadfile(f..".lua"))("",a) end
function a.CurrentRoad()return true end
local extra,unmapped=0,0
local base={0,0,0,0,0,0,0}
for id,b in pairs(a.roadBounds) do
 if not geo[id] then
  geo[id]={b[1],(b[2]+b[4])/2,(b[3]+b[5])/2,b[3]-b[5],b[2]-b[4]}
 end
end
local markers,alternates,close,detours=0,0,0,0
local counts,missing={},{}
local tests,found,z,partial=0,0,0,0
for _,entries in pairs(a.questDB.objectives) do for _,e in ipairs(entries) do for _,p in ipairs(e[5]) do
 local id=p[1]
 local g=geo[id]
 if not g then missing[id]=true
 elseif all_positions or (counts[id] or 0)<8 then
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
 if a.roadBounds[id] then extra=extra+1 end
 if not start or (a.roadBounds[id] and best>200) then unmapped=unmapped+1
 else
 local dest={spot={map=id,world=CreateVector2D(x,y),continent=c}}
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
  print("Missing",id,p[2]/100,p[3]/100,start[2],start[3])
 end
 if not a.roadBounds[id] then
  local index=not dest.turns and 4 or dest.turns[1].marker and 3 or dest.turns[#dest.turns].partial and 2 or 1
  base[index]=base[index]+1
  if dest.longPreview then base[5]=base[5]+1 end
 end
 if not dest.turns or dest.turns[#dest.turns].partial then
  local origin=CreateVector2D(start[2],start[3])
  local original=dest.turns
  local outcome
  if dest.longPreview then outcome="preview"
  else a.LongRoad(dest,c,origin,function(status) outcome=status end) end
  while #jobs>0 do table.remove(jobs,1)() end
  assert(dest.turns==original and (outcome=="preview" or outcome=="missing"))
  if outcome=="preview" then
    local yards=dest.longPreview.yards
    assert(a.LongRoad(dest,c,origin,error)=="started")
    local turns=dest.turns
    assert(not turns[1].marker and not turns[#turns].partial)
    local ax,ay=turns[#turns].world:GetXY()
    assert((ax-x)^2+(ay-y)^2<=38^2)
    for i=2,#turns do
      local prev=a.roads[turns[i-1].node]
      local ok=false
      for j=5,#prev do if prev[j]==turns[i].node then ok=true end end
      assert(ok)
    end
    detours=detours+1
    print("Detour",id,p[2]/100,p[3]/100,math.ceil(yards*.9144))
    assert(a.LongRoad(dest,c,origin,error)=="cancelled" and not dest.turns)
  end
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
    if alt.spot.world~=dest.spot.world then
        assert(alt.turns and not alt.turns[1].marker and not alt.turns[#alt.turns].partial and alt.spot.npcID==npc)
        local ax,ay=alt.spot.world:GetXY()
        local bx,by=alt.turns[#alt.turns].world:GetXY()
        assert((ax-bx)^2+(ay-by)^2<=65^2)
        alternates=alternates+1
        if not a.roadBounds[id] then
            local bucket=outcome=="preview" and 6 or 7
            base[bucket]=base[bucket]+1
        end
    end
  end
 end
 end
 end
end end end
print("Additional positions, no representative road origin",extra,unmapped)
print("Original maps: approach, partial, marker, missing, preview, alternate with preview, alternate alone",unpack(base))
print("Optional detours",detours)
print("Connected approaches within 38 yards",close)
print("Alternate camps for incomplete routes",alternates)
assert(z>0 and tests>0)
print("Maps, samples, approaches, partial, markers, unresolved",z,tests,found-partial,partial-markers,markers,tests-found)
for id in pairs(missing) do print("missing",id) end
""")