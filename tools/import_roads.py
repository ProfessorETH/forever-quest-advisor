"""Run with the SkuDB/assets/routedata_global.lua file at the revision below."""
import re,sys,math
from pathlib import Path
src=Path(sys.argv[1]).read_text(encoding="utf-8")
nodes={}
areas={}
interior=set()
for block,i in re.findall(r'^      \{\n(.*?)^      \}, -- \[(\d+)\]',src.split('   ["Waypoints"]')[0],re.M|re.S):
    fields=dict(re.findall(r'\["(\w+)"\] = (.*?),?$',block,re.M))
    if fields.get("contintentId") not in ("0","1") or "worldX" not in fields: continue
    key=(1<<38)+(int(fields["areaId"])<<20)+int(i)
    name=fields.get("names","").lower().split("§")[0]
    name=name.strip('"')
    areas[key]=int(fields["areaId"])
    kind=0
    if name.startswith("entry and exit;") and re.search(r"cave|mine|tunnel|cavern|crypt|catacomb|barrow den|frostmane hold|fel rock|burning blade coven|coldridge pass",name):
        kind=1
    elif name.startswith(("passage;from;", "through;","entry and exit;ramp;","entry and exit;gorge;")):
        kind=2
    elif name.startswith(("instance entrance;","dungeon entrance ")):
        kind=4
    elif name.startswith(("auto inside","central location;","centralpoint;")) and re.search(r"cave|mine|tunnel|crypt|catacomb|barrow den|frostmane hold|fel rock|burning blade coven",name):
        kind=3
        interior.add(key)
    nodes[key]=(int(fields["contintentId"]),round(float(fields["worldX"]),1),round(float(fields["worldY"]),1),kind)
links={}
for a,body in re.findall(r'^      \[(\d+)\] = \{(.*?)^      \},',src.split('   ["Links"] = {')[1],re.M|re.S):
    a=int(a)
    if a not in nodes: continue
    for b in map(int,re.findall(r'\[(\d+)\]',body)):
        if b in nodes and nodes[a][0]==nodes[b][0] and math.dist(nodes[a][1:3],nodes[b][1:3])<=350:
            links.setdefault(a,[]).append(b)
# Label the last surveyed outdoor approach where a named mine has no
# explicit gate. Keep it separate from a confirmed cave entrance.
for a in interior:
    for b in links.get(a,[]):
        n=nodes[b]
        if n[3]==0: nodes[b]=(*n[:3],5)
keys=sorted(set(links).union(*links.values()))
ids={k:i for i,k in enumerate(keys,1)}
print(len(nodes),len(keys),sum(map(len,links.values())),sum(nodes[k][3]==1 for k in keys))
assert len(keys)>10000
with open("Roads.lua","w",encoding="utf8") as f:
    print("""-- Sku contributors, GPL-3.0, see Roads-LICENSE.txt
-- https://github.com/Duugu/Sku/blob/88d85f3b7a1c6982969a80b4e7ee921ba34f6ea6/SkuDB/assets/routedata_global.lua
-- Modified 2026-12-16 by Forever Quest Advisor. Filtered, rounded, classified and reindexed.
-- continent, north, west, feature, directed neighbors
local _,addon=...
addon.roads={""",file=f)
    for k in keys:
        print("{"+",".join(map(str,(*nodes[k],*(ids[b] for b in links.get(k,[])))))+"},",file=f)
    print("}",file=f)

# Weak connectivity is a coverage check, not a guarantee of walkability.
adj={k:set() for k in keys}
for a,edges in links.items():
    for b in edges:
        assert nodes[a][0]==nodes[b][0] and math.dist(nodes[a][1:3],nodes[b][1:3])<=350.2
        adj[a].add(b)
        adj[b].add(a)
seen=set()
main={}
for k in keys:
    if k in seen: continue
    part={k}
    stack=[k]
    while stack:
        for b in adj[stack.pop()]:
            if b not in part:
                part.add(b)
                stack.append(b)
    seen.update(part)
    c=nodes[k][0]
    if len(part)>len(main.get(c,())): main[c]=part
outside=set(keys).difference(*main.values())
print("Areas, outside primary components",len(set(areas.values())),len(outside))
with open("docs/road-audit.md","w",encoding="utf8") as f:
    print("# Sku road coverage\n",file=f)
    print(f"{len(keys)} connected nodes, {sum(map(len,links.values()))} directed links. {len(outside)} nodes outside the largest weak component per continent. Source area IDs include subzones. Elevation, collision and unrecorded entrances are unknown. Approaches are inferred.\n",file=f)
    print("|Area ID|Nodes|Outside|Cave gates|Passages|Interior|Instances|Approaches|\n|---|---|---|---|---|---|---|---|",file=f)
    for area in sorted(set(areas.values())):
        group={k for k in keys if areas[k]==area}
        print("",area,len(group),len(group & outside),*(sum(nodes[k][3]==i for k in group) for i in range(1,6)), "",sep="|",file=f)
