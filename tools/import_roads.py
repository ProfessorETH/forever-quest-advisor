"""Run with the SkuDB/assets/routedata_global.lua file at the revision below."""
import re,sys,math
from pathlib import Path
src=Path(sys.argv[1]).read_text(encoding="utf-8")
nodes={}
areas={}
passages={}
names="1438 Teldrassil|1453 Stormwind City|1457 Darnassus|1411 Durotar|1412 Mulgore|1413 The Barrens|1416 Alterac Mountains|1417 Arathi Highlands|1418 Badlands|1419 Blasted Lands|1421 Silverpine Forest|1422 Western Plaguelands|1424 Hillsbrad Foothills|1425 The Hinterlands|1426 Dun Morogh|1427 Searing Gorge|1429 Elwynn Forest|1430 Deadwind Pass|1431 Duskwood|1432 Loch Modan|1433 Redridge Mountains|1434 Stranglethorn Vale|1435 Swamp of Sorrows|1436 Westfall|1437 Wetlands|1439 Darkshore|1440 Ashenvale|1441 Thousand Needles|1442 Stonetalon Mountains|1443 Desolace|1444 Feralas|1445 Dustwallow Marsh|1446 Tanaris|1447 Azshara|1448 Felwood|1449 Un'Goro Crater|1451 Silithus|1452 Winterspring|1454 Orgrimmar|1455 Ironforge|1456 Thunder Bluff"
zones={n[5:]:int(n[:4]) for n in names.split('|')}
zones['Southern Barrens']=1413
interior=set()
for block,i in re.findall(r'^      \{\n(.*?)^      \}, -- \[(\d+)\]',src.split('   ["Waypoints"]')[0],re.M|re.S):
    fields=dict(re.findall(r'\["(\w+)"\] = (.*?),?$',block,re.M))
    if fields.get("contintentId") not in ("0","1") or "worldX" not in fields: continue
    key=(1<<38)+(int(fields["areaId"])<<20)+int(i)
    name=fields.get("names","").lower().split("§")[0]
    name=name.strip('"')
    areas[key]=int(fields["areaId"])
    original=fields.get("names","").strip('"').split("§")[0]
    if original.startswith("passage;") and ";to;" in original and "attention" not in original:
        a,b=[next((zones[w] for w in side.split(';') if w in zones),None) for side in original.split(';to;',1)]
        if a and b: passages[key]=(a,b)
    kind=0
    if name.startswith("entry and exit;") and re.search(r"cave|mine|tunnel|cavern|crypt|catacomb|barrow den|frostmane hold|fel rock|burning blade coven|coldridge pass",name):
        kind=1
    elif key in passages or name.startswith(("passage;from;", "through;","entry and exit;ramp;","entry and exit;gorge;")):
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
# Named points miss several borders. Use only short reciprocal links
# between these surveyed outdoor areas. Exclude ambiguous multi-level areas.
border_maps={85:1420,130:1421,28:1422,139:1423,267:1424,46:1428,44:1433,1497:1458}
for a,b in [(85,130),(85,28),(130,267),(28,139),(46,44),(85,1497)]:
    crossings=[(k,j) for k in links if areas[k]==a for j in links[k]
        if areas[j]==b and k in links.get(j,[]) and math.dist(nodes[k][1:3],nodes[j][1:3])<=55]
    if b==1497:
        # Use the surface entrance, not the sewer or interior levels.
        crossings=[(k,j) for k,j in crossings if nodes[k][1:3]==(1879.0,238.1)]
    if len(crossings)!=1: continue
    k,j=crossings[0]
    for node,src,dst in ((k,a,b),(j,b,a)):
        passages[node]=(border_maps[src],border_maps[dst])
        nodes[node]=(*nodes[node][:3],2)
# Blackrock Mountain. Keep points on the two outside approaches,
# not a single waypoint in the multi-level interior.
for k in keys:
    if areas[k]==51 and nodes[k][1:3]==(-7319.5,-1078.2):
        passages[k]=(1427,1428)
    elif areas[k]==46 and nodes[k][1:3]==(-8042.1,-1103.4):
        passages[k]=(1428,1427)
    elif areas[k]==17 and nodes[k][1:3]==(-4565.0,-1859.6):
        passages[k]=(1413,1441)
    else: continue
    nodes[k]=(*nodes[k][:3],2)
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
    print("addon.roadPassages={",file=f)
    for k in sorted(passages):
        if k in ids:
            a,b=passages[k]
            print(f"    {{{a},{b},{ids[k]}}},",file=f)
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
