"""Run from the addon root with four paths in order:
SkuDB/assets/routedata_global.lua, SkuDB/assets/WotLK/creatures.lua,
SkuDB/assets/WotLK/objects.lua from Duugu/Sku at the revision below,
then AdventureGuideForever/Data/Geometry.lua and SkuDB/assets/TBC/{creatures,objects}.lua. Python 3.10+.
"""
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
# Preserve short directed paths through unpositioned Sku references.
# Reject bends, multi-level features, long spans and ambiguous detours.
import heapq
raw={int(a):{int(b):int(d) for b,d in re.findall(r'\[(\d+)\] = (\d+)',body)} for a,body in re.findall(r'^      \[(\d+)\] = \{(.*?)^      \},',src.split('   ["Links"] = {')[1],re.M|re.S)}
extra=[]
for a in nodes:
    if nodes[a][3]: continue
    heap=[(d,1,b) for b,d in raw.get(a,{}).items() if b not in nodes and d<=55]
    heapq.heapify(heap)
    seen={a}
    while heap:
        distance,hops,b=heapq.heappop(heap)
        if b in seen: continue
        seen.add(b)
        if b in nodes:
            if b in links.get(a,[]) or nodes[b][3] or nodes[b][0]!=nodes[a][0]: continue
            span=math.dist(nodes[a][1:3],nodes[b][1:3])
            if span<=55 and span<=distance+hops+.2 and (distance+hops+.2)**2-span**2<=256:
                links.setdefault(a,[]).append(b)
                extra.append((a,b))
        elif hops<4:
            for j,d in raw.get(b,{}).items():
                if j not in seen and distance+d<=55: heapq.heappush(heap,(distance+d,hops+1,j))
# Append newly recovered endpoints without renumbering existing roads.
keys.extend(sorted({k for edge in extra for k in edge if k not in ids}))
ids={k:i for i,k in enumerate(keys,1)}
print("Restored directed approaches",len(extra))
# Restore Sku spawn references using the same revision's WotLK and TBC assets.
# Arguments after routedata_global.lua: creatures.lua objects.lua Geometry.lua.
import hashlib
area_map=dict(zip([14,215,17,141,148,331,406,400,405,357,15,440,16,361,490,1377,618,1637,1638,1657,85,130,28,139,267,36,45,3,4,46,51,1,12,41,10,38,44,33,8,40,11,1519,1537,1497],
                  [1411,1412,1413,1438,1439,1440,1442,1441,1443,1444,1445,1446,1447,1448,1449,1451,1452,1454,1456,1457,1420,1421,1422,1423,1424,1416,1417,1418,1419,1428,1427,1426,1429,1430,1431,1432,1433,1434,1435,1436,1437,1453,1455,1458],strict=True))
geometry={int(i):(int(c),*map(float,(x,y,w,h))) for i,c,x,y,w,h in re.findall(r'\[(\d+)\] = \{ name = ".*?", continent = (\d+), cx = ([\d.-]+), cy = ([\d.-]+), sx = ([\d.-]+), sy = ([\d.-]+)',Path(sys.argv[4]).read_text(encoding="utf8"))}
# Mulgore has a different extent in the geometry export. Fit to 543
# recorded short waypoint-to-spawn distances; retain per-edge checks below.
geometry[1412]=(1,-1985.4,-520.83,5137.36,3424.91)
area_map.update({493:1450,47:1425})
# Redridge west offset fitted against fixed trail anchors. Validate each
# connection separately because some spawns differ between versions.
geometry[1433]=(0,-9298.9,-2656.22,2170.74,1447.16)
# Eastern Plaguelands: 19 recorded short anchor distances, median
# absolute residual 0.15 yd. Keep the same per-link rejection bounds.
geometry[1423]=(0,2360.39,-4302.66,4033.16,2688.77)
refs={}
variants={}
for offset,file,digest in [(200000,sys.argv[2],"46645383181c60e458c068900bca9b7eb0c728f04d7e0f992f60ef99a1013221"),(500000,sys.argv[3],"198114643e88815fa89da08dfcf88e69781be2da0bcf9f4905c77a7ace877ade"),
                           (200000,sys.argv[5],"2ceb0a8b939094efb9c1d6ae5e639da3ed71a54fdb8ddc80791d2c7dc955e94b"),
                           (500000,sys.argv[6],"6329620094521a94d32d6a7425621af19bda12869d88c77cbd81fe1a7e00f9ef")]:
    data=Path(file).read_bytes()
    assert hashlib.sha256(data).hexdigest()==digest
    for line in data.decode("utf8").splitlines():
        obj=re.match(r"^\s*\[(\d+)\] = \{",line)
        if not obj or "={{" not in line: continue
        for area,points in re.findall(r"\[(\d+)\]=\{((?:\{[\d.]+,[\d.]+\},?)+)\}",line):
            area=int(area)
            if area_map.get(area) not in geometry: continue
            c,x,y,w,h=geometry[area_map[area]]
            for index,(u,v) in enumerate(re.findall(r"\{([\d.]+),([\d.]+)\}",points),1):
                key=(index<<38)+(area<<20)+offset+int(obj[1])
                # Stormwind changed layout between the two exports. Its fixed
                # waypoints agree with WotLK, not the TBC spawn indices.
                if area==1519 and file in sys.argv[5:7]: continue
                if key in raw and key not in nodes and 0<float(u)<100 and 0<float(v)<100:
                    refs[key]=(c,round(x+(.5-float(v)/100)*h,1),round(y+(.5-float(u)/100)*w,1),0)
                    variants.setdefault(key,set()).add(refs[key])
# Require recorded edges, matching distance and a connection to an
# existing surface trail. Never splice by geographic proximity.
candidates=nodes|refs
queue=list(keys)
visited=set(queue)
restored=0
for a in queue:
    if candidates[a][3] not in (0,1,2): continue
    for b,d in raw.get(a,{}).items():
        if b not in candidates or (a not in refs and b not in refs): continue
        left,right=candidates[a],candidates[b]
        if right[3] not in (0,1,2) or left[0]!=right[0] or areas.get(b,(b>>20)%262144)!=areas[a]: continue
        span=math.dist(left[1:3],right[1:3])
        if not 1<=span<=(55 if left[3] or right[3] else 120) or not -.4<=span-d<=1.4: continue
        if b not in visited:
            visited.add(b)
            queue.append(b)
            nodes[b]=right
            areas[b]=areas[a]
            keys.append(b)
            ids[b]=len(keys)
        links.setdefault(a,[]).append(b)
        restored+=1
print("Spawn links",restored)
# Recover links cut at area borders and at the length cap. Require both
# recorded directions and measured distances. No nearest-neighbour joins.
recovered=0
for a in queue:
    left=candidates[a]
    if left[3]!=0: continue
    for b,d in raw.get(a,{}).items():
        if b not in candidates or b in links.get(a,[]) or (a not in refs and b not in refs): continue
        right=candidates[b]
        if right[3]!=0 or left[0]!=right[0] or raw.get(b,{}).get(a)!=d: continue
        span=math.dist(left[1:3],right[1:3])
        if not 1<=span<=200 or abs(span-d-.5)>.85: continue
        if b not in visited:
            visited.add(b)
            queue.append(b)
            nodes[b]=right
            areas[b]=(b>>20)%262144
            keys.append(b)
            ids[b]=len(keys)
        links.setdefault(a,[]).append(b)
        recovered+=1
restored+=recovered
print("Reciprocal approaches",recovered)
# A spawn index sometimes differs between the two exports. Recover only
# unique positions corroborated by reciprocal measured edges to known nodes.
before=restored
for a in queue:
    left=nodes[a]
    if left[3]: continue
    for b,d in raw.get(a,{}).items():
        if b not in variants or b in visited or raw.get(b,{}).get(a)!=d: continue
        choices=[v for v in variants[b] if v[0]==left[0] and 1<=math.dist(v[1:3],left[1:3])<=120
                 and -.35<=math.dist(v[1:3],left[1:3])-d<=1.35]
        if len(choices)!=1: continue
        nodes[b]=choices[0]
        areas[b]=(b>>20)%262144
        ids[b]=len(keys)+1
        keys.append(b)
        visited.add(b)
        queue.append(b)
for a in queue:
    if nodes[a][3]: continue
    for b,d in raw.get(a,{}).items():
        if b not in ids or b in links.get(a,[]) or raw.get(b,{}).get(a)!=d: continue
        if nodes[b][3] or nodes[b][0]!=nodes[a][0]: continue
        span=math.dist(nodes[a][1:3],nodes[b][1:3])
        if 1<=span<=120 and -.35<=span-d<=1.35:
            links.setdefault(a,[]).append(b)
            restored+=1
print("Additional verified spawn edges",restored-before)
# Apply the same collinearity bound to recovered outdoor spawn anchors.
# Unknown intermediates must not conceal a named feature or area crossing.
before=len(extra)
for a in keys:
    if nodes[a][3]: continue
    heap=[(d,1,b) for b,d in raw.get(a,{}).items() if b not in nodes and d<=55
          and (b>>20)%262144==areas[a]]
    heapq.heapify(heap)
    seen={a}
    while heap:
        distance,hops,b=heapq.heappop(heap)
        if b in seen: continue
        seen.add(b)
        if b in nodes:
            if b not in ids or b in links.get(a,[]) or nodes[b][3] or areas[b]!=areas[a] or nodes[b][0]!=nodes[a][0]: continue
            span=math.dist(nodes[a][1:3],nodes[b][1:3])
            if 1<=span<=55 and span<=distance+hops+.2 and (distance+hops+.2)**2-span**2<=256:
                links.setdefault(a,[]).append(b)
                extra.append((a,b))
        elif hops<4:
            for j,d in raw.get(b,{}).items():
                if j not in seen and distance+d<=55 and (j in nodes or (j>>20)%262144==areas[a]):
                    heapq.heappush(heap,(distance+d,hops+1,j))
print("Additional measured chains",len(extra)-before)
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
-- Spawn references from SkuDB/assets/TBC and WotLK creatures.lua and objects.lua at the same revision.
-- Modified 2026-12-18 by Forever Quest Advisor. Filtered, rounded, classified and reindexed.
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
    print(f"{len(keys)} connected nodes, {sum(map(len,links.values()))} directed links. {len(outside)} nodes outside the largest weak component per continent. {restored} links use distance-checked spawn coordinates from the TBC and WotLK creature and object tables in SkuDB/assets. Source area IDs include subzones. Elevation, collision and unrecorded entrances are unknown. Approaches are inferred. {len(extra)} links contract short directed chains through references without positions.\n",file=f)
    print("|Area ID|Nodes|Outside|Cave gates|Passages|Interior|Instances|Approaches|\n|---|---|---|---|---|---|---|---|",file=f)
    for area in sorted(set(areas.values())):
        group={k for k in keys if areas[k]==area}
        print("",area,len(group),len(group & outside),*(sum(nodes[k][3]==i for k in group) for i in range(1,6)), "",sep="|",file=f)
