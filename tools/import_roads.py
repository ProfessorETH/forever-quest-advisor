"""Run with the SkuDB/assets/routedata_global.lua file at the revision below."""
import re,sys,math
from pathlib import Path
src=Path(sys.argv[1]).read_text(encoding="utf-8")
nodes={}
for block,i in re.findall(r'^      \{\n(.*?)^      \}, -- \[(\d+)\]',src.split('   ["Waypoints"]')[0],re.M|re.S):
    fields=dict(re.findall(r'\["(\w+)"\] = (.*?),?$',block,re.M))
    if fields.get("contintentId") not in ("0","1") or "worldX" not in fields: continue
    key=(1<<38)+(int(fields["areaId"])<<20)+int(i)
    name=fields.get("names","").lower().split("§")[0]
    kind=1 if re.search("cave|mine;|tunnel|cavern",name) else 2 if "pass;" in name else 0
    nodes[key]=(int(fields["contintentId"]),round(float(fields["worldX"]),1),round(float(fields["worldY"]),1),kind)
links={}
for a,body in re.findall(r'^      \[(\d+)\] = \{(.*?)^      \},',src.split('   ["Links"] = {')[1],re.M|re.S):
    a=int(a)
    if a not in nodes: continue
    for b in map(int,re.findall(r'\[(\d+)\]',body)):
        if b in nodes and nodes[a][0]==nodes[b][0] and math.dist(nodes[a][1:3],nodes[b][1:3])<=350:
            links.setdefault(a,[]).append(b)
keys=sorted(set(links).union(*links.values()))
ids={k:i for i,k in enumerate(keys,1)}
print(len(nodes),len(keys),sum(map(len,links.values())),sum(nodes[k][3]==1 for k in keys))
assert len(keys)>10000
with open("Roads.lua","w",encoding="utf8") as f:
    print("""-- Sku contributors, GPL-3.0, see Roads-LICENSE.txt
-- https://github.com/Duugu/Sku/blob/88d85f3b7a1c6982969a80b4e7ee921ba34f6ea6/SkuDB/assets/routedata_global.lua
-- Modified 2026-12-13 by Forever Quest Advisor. Filtered, rounded, classified and reindexed.
-- continent, north, west, feature, directed neighbors
local _,addon=...
addon.roads={""",file=f)
    for k in keys:
        print("{"+",".join(map(str,(*nodes[k],*(ids[b] for b in links.get(k,[])))))+"},",file=f)
    print("}",file=f)
