local _, addon = ...
local roads = {
 {1443,2652},{1452,2482},{1411,1413,1442,1443,1444,1441,1446,1449,1451},{1413,1412,1456},{1413,1445},
 {1413,1441},{1413,1440,1439},{1442,1440,1447},{1440,1448,1452},{1438,1457},{1411,1454},
 {1458,1420,1421,1424,1417,1437,1432,1426,1455},{1424,1416},{1424,1425,1422,1423},
 {1420,1422},{1432,1418,1427,1428,1433,1429,1453},{1426,1427},{1418,2548,1433},
 {1429,1436,1431,1434},{1429,1431,1433},{1431,1430,1435,1419},
}
local cities = {[1453]=1,[1455]=1,[1457]=1,[1454]=2,[1456]=2,[1458]=2}
local spells = {[3561]=1453,[3562]=1455,[3565]=1457,[3567]=1454,[3566]=1456,[3563]=1458}
local cache
local function safe(v)
    if not issecretvalue or not issecretvalue(v) then return v end
end
-- Save only a witnessed crossing, never a trace or an inferred reverse route.
local adjacent={}
for _,chain in ipairs(roads) do
    for i=2,#chain do
        local a,b=chain[i-1],chain[i]
        adjacent[a]=adjacent[a] or {}
        adjacent[b]=adjacent[b] or {}
        adjacent[a][b],adjacent[b][a]=true,true
    end
end
local previous
function addon.observeExit(map,continent,world,point,now)
    local p=previous
    previous=nil
    if not (ForeverQuestAdvisorDB and adjacent[map] and world and point and (continent==0 or continent==1)) then return end
    local x,y=point:GetXY()
    local n,w=world:GetXY()
    if not (safe(x) and safe(y) and safe(n) and safe(w)) or x<=0 or x>=1 or y<=0 or y>=1 then return end
    previous={map=map,continent=continent,x=x*100,y=y*100,n=n,w=w,time=now}
    if not p or not adjacent[p.map][map] or p.continent~=continent then return end
    local dt=now-p.time
    local d2=(p.n-n)^2+(p.w-w)^2
    if dt<=0 or dt>1.8 or d2<.01 or d2>(dt*16+2)^2 then return end
    local db=ForeverQuestAdvisorDB
    db.walkExits=db.walkExits or {}
    db.walkExits[p.map.."/"..map]={p.x,p.y}
    addon.travelRevision=(addon.travelRevision or 0)+1
end
local function learnedExit(source,target)
    local db=ForeverQuestAdvisorDB
    local v=db and db.walkExits and db.walkExits[source.."/"..target]
    if v and type(v[1])=="number" and type(v[2])=="number" and v[1]>0 and v[1]<100 and v[2]>0 and v[2]<100 then
        return v[1],v[2]
    end
end

function addon.roadExit(source,target,ctx)
    local best,distance
    for _,pair in ipairs(addon.roadPassages or {}) do
        if pair[1]==source and pair[2]==target then
            local node=addon.roads[pair[3]]
            if node and node[1]==ctx.continent and ctx.world then
                local n,w=ctx.world:GetXY()
                if not safe(n) or not safe(w) then return end
                local d=(n-node[2])^2+(w-node[3])^2
                if not distance or d<distance then best,distance=node,d end
            end
        end
    end
    if not best then return learnedExit(source,target) end
    local c,origin=C_Map.GetWorldPosFromMapPos(source,CreateVector2D(0,0))
    local c2,corner=C_Map.GetWorldPosFromMapPos(source,CreateVector2D(1,1))
    if not origin or not corner or c~=best[1] or c2~=c then return learnedExit(source,target) end
    local n,w=origin:GetXY()
    local s,e=corner:GetXY()
    if not (safe(n) and safe(w) and safe(s) and safe(e)) or s==n or e==w then return end
    local x,y=(best[3]-w)/(e-w)*100,(best[2]-n)/(s-n)*100
    if x>=0 and x<=100 and y>=0 and y<=100 then return x,y end
    return learnedExit(source,target)
end

local function list(fn,id)
    if fn then
        local ok,rows=pcall(fn,id)
        if ok and type(rows)=="table" then return rows end
    end
    return {}
end
local function xy(p)
    if not p then return end
    local x,y=p:GetXY()
    if safe(x) and safe(y) and x>0 and y>0 and x<1 and y<1 then return x*100,y*100 end
end
local function learn()
    local state=Enum.FlightPathState
    if not state or not C_TaxiMap or not ForeverQuestAdvisorDB then return end
    local map=C_Map.GetBestMapForUnit("player")
    if not map then return end
    local seen={}
    for _,id in ipairs({map,1414,1415}) do
        local from,targets=nil,{}
        for _,n in ipairs(list(C_TaxiMap.GetAllTaxiNodes,id)) do
            local key=safe(n.nodeID)
            if key and safe(n.state)==state.Current then from=key
            elseif key and safe(n.state)==state.Reachable then targets[key]=true
            elseif key and state.Unreachable and safe(n.state)==state.Unreachable then targets[key]=false end
        end
        if from then
            local db=ForeverQuestAdvisorDB
            db.travelFlights=db.travelFlights or {}
            local flights=seen[from] or {}
            for k,reachable in pairs(targets) do if not flights[k] then flights[k]=reachable end end
            seen[from]=flights
            if next(flights) then db.travelFlights[from]=flights end
        end
    end
end
if CreateFrame then
    local f=CreateFrame("Frame")
    for _,event in ipairs({"TAXIMAP_OPENED","TAXI_NODE_STATUS_CHANGED","SPELLS_CHANGED","BAG_UPDATE_DELAYED","PLAYER_ENTERING_WORLD"}) do
        f:RegisterEvent(event)
    end
    f:SetScript("OnEvent",function(_,event)
        if event=="PLAYER_ENTERING_WORLD" then previous=nil end
        cache=nil
        addon.travelRevision=(addon.travelRevision or 0)+1
        if event=="TAXIMAP_OPENED" then learn() end
    end)
end
local function graph(side)
    if cache and cache.side==side then return cache end
    local g={side=side,nodes={},edges={},taxi={}}
    local function add(id)
        if not id or g.edges[id] then return end
        local info=C_Map.GetMapInfo(id)
        if not info then return end
        g.nodes[#g.nodes+1]=id
        g.edges[id]={}
    end
    local function edge(a,b,cost,kind,x,y,name)
        if not g.edges[a] or not g.edges[b] or a==b then return end
        if cities[b] and cities[b]~=side then return end
        table.insert(g.edges[a],{from=a,to=b,cost=cost,kind=kind,x=x,y=y,name=name})
    end
    for _,r in ipairs(roads) do
        for i,id in ipairs(r) do
            add(id)
            if i>1 then
                -- Capital gates are short links, not a full outdoor zone crossing.
                local cost=(cities[id] or cities[r[i-1]]) and 1.5 or 8
                edge(r[i-1],id,cost,"По дороге")
                edge(id,r[i-1],cost,"По дороге")
            end
        end
    end
    for _,id in ipairs({2521,2482,2652}) do add(id) end
    local faction=side==1 and "Alliance" or side==2 and "Horde"
    for _,r in ipairs(addon.worldLandmarks) do
        if r[5] and r[4]~="Портал" and (not r[6] or r[6]==faction) then
            edge(r[1],r[5],3,r[4],r[2],r[3],r[7])
        end
    end
    local learned=ForeverQuestAdvisorDB and ForeverQuestAdvisorDB.travelFlights or {}
    local knownNodes={}
    for from,targets in pairs(learned) do
        knownNodes[from]=true
        for to,available in pairs(targets) do if available then knownNodes[to]=true end end
    end
    local factions=Enum.FlightPathFaction
    for _,id in ipairs(g.nodes) do
        for _,link in ipairs(list(C_Map.GetMapLinksForMap,id)) do
            local x,y=xy(safe(link.position))
            local icon=(safe(link.atlasName) or ""):lower()
            if x and not icon:find("ship") and not icon:find("zeppelin") and not icon:find("vehicle")
                and not icon:find("boat") and not icon:find("portal") and not icon:find("ferry") then
                edge(id,safe(link.linkedUiMapID),6,"Переход",x,y)
            end
        end
        for _,n in ipairs(list(C_TaxiMap and C_TaxiMap.GetTaxiNodesForMap,id)) do
            local x,y=xy(safe(n.position))
            local f,key=safe(n.faction),safe(n.nodeID)
            local hidden=safe(n.isUndiscovered)
            if x and key and (hidden==false or (hidden==nil and knownNodes[key])) and factions and
                (f==factions.Neutral or (faction and f==factions[faction])) then
                local node={map=id,x=x,y=y,name=safe(n.name)}
                if C_Map.GetWorldPosFromMapPos then
                    local ok,continent,pos=pcall(C_Map.GetWorldPosFromMapPos,id,n.position)
                    if ok and safe(continent) and safe(pos) then
                        local wx,wy=pos:GetXY()
                        node.world,node.wx,node.wy=continent,safe(wx),safe(wy)
                    end
                end
                -- A city node can also appear on the surrounding zone map.
                if not g.taxi[key] or cities[id] then g.taxi[key]=node end
            end
        end
    end
    -- Relative travel cost, not a timetable. Keep a boarding cost per leg.
    local function flightCost(a,b)
        if a.world and a.world==b.world and a.wx and a.wy and b.wx and b.wy then
            return 1+math.sqrt((a.wx-b.wx)^2+(a.wy-b.wy)^2)/1500
        end
        return 2
    end
    for key,a in pairs(g.taxi) do
        for k,b in pairs(g.taxi) do
            local known=learned[key]
            if known and known[k] then
                edge(a.map,b.map,flightCost(a,b),"Полёт",a.x,a.y,b.name)
            elseif (not known or known[k]==nil) and ((a.world and a.world==b.world) or
                ((not a.world or not b.world) and C_Map.GetMapInfo(a.map).parentMapID
                and C_Map.GetMapInfo(a.map).parentMapID==C_Map.GetMapInfo(b.map).parentMapID)) then
                edge(a.map,b.map,flightCost(a,b)+5,"Проверь рейс",a.x,a.y,b.name)
            end
        end
    end
    cache=g
    return g
end

local portals = {[10059]=1453,[11416]=1455,[11419]=1457,[11417]=1454,[11420]=1456,[11418]=1458}
local inns = {}
local function inn(map,...)
    for i=1,select("#",...) do inns[select(i,...)]=map end
end
inn(1434,"Пиратская Бухта","Пиратская бухта","Booty Bay","Beutebucht","Лагерь Гром'гол","Лагерь Гром’гол","Grom'gol Base Camp","Basislager Grom'gol")
inn(1413,"Кабестан","Ratchet","Ratschet","Перекресток","Перекрёсток","The Crossroads","Das Wegekreuz","Camp Taurajo","Лагерь Таурахо")
inn(1411,"Колючий Холм","Razor Hill","Klingenhügel")
inn(1420,"Брилл","Brill")
inn(1446,"Прибамбасск","Gadgetzan")
inn(1429,"Златоземье","Goldshire","Goldhain")
inn(1424,"Мельница Таррен","Tarren Mill","Tarrens Mühle","Южнобережье","Southshore","Süderstade")
inn(1431,"Темнолесье","Darkshire","Dunkelhain")
inn(1436,"Сторожевой холм","Sentinel Hill","Späherkuppe")
inn(1433,"Приозерье","Lakeshire","Seenhain")
inn(1440,"Астранаар","Astranaar","Застава Расщепленного Дерева","Splintertree Post")
inn(1445,"Терамор","Theramore Isle","Остров Терамор","Brackenwall Village","Деревня Гиблотопь")
inn(1452,"Круговзор","Everlook","Ewige Warte")
inn(1421,"Гробница","The Sepulcher","Das Grabmal")
inn(1412,"Деревня Кровавого Копыта","Bloodhoof Village","Dorf der Bluthufe")
inn(1439,"Аубердин","Auberdine")
inn(1437,"Гавань Менетилов","Menethil Harbor","Hafen von Menethil")
inn(1432,"Телсамар","Thelsamar")
inn(1426,"Каранос","Kharanos")

local function ready(start,duration,enabled)
    if not safe(start) or not safe(duration) or (issecretvalue and issecretvalue(enabled)) or enabled==false or enabled==0 then return false end
    return duration==0 or start+duration<=GetTime()
end

local function has(id)
    local count=C_Item and C_Item.GetItemCount or GetItemCount
    return count and (safe(count(id)) or 0)>0
end

local function hearth(g)
    local cooldown=C_Item and C_Item.GetItemCooldown or C_Container and C_Container.GetItemCooldown or GetItemCooldown
    if not GetBindLocation or not cooldown or not has(6948) or not ready(cooldown(6948)) then return end
    local name=safe(GetBindLocation())
    if not name or name=="" then return end
    local map=inns[name]
    if not map then
        for _,id in ipairs(g.nodes) do
            local info=C_Map.GetMapInfo(id)
            if info and info.name==name then map=id; break end
        end
    end
    if not map then
        for _,node in pairs(g.taxi) do
            if node.name and node.name:match("^[^,]+")==name then
                if map and map~=node.map then return end
                map=node.map
            end
        end
    end
    if map and g.edges[map] and (not cities[map] or cities[map]==g.side) then return map,name end
end

local function spellReady(id)
    local knows=IsPlayerSpell or IsSpellKnown or C_SpellBook and C_SpellBook.IsSpellKnown
    if not knows or not safe(knows(id)) then return false end
    if C_Spell and C_Spell.GetSpellCooldown then
        local cd=C_Spell.GetSpellCooldown(id)
        if not cd or not safe(cd.duration) or not safe(cd.startTime) then return false end
        if not ready(cd.startTime,cd.duration,cd.isEnabled) then return false end
    elseif GetSpellCooldown then
        local start,duration,enabled=GetSpellCooldown(id)
        if not ready(start,duration,enabled) then return false end
    end
    return true
end

-- Poll only for an active travel plan. Item cooldowns can expire without a bag event.
function addon.checkTravelOptions(side)
    if not side then return end
    local map,name=hearth(graph(side))
    local key=tostring(map).."/"..tostring(name)
    local teleport,portal=has(17031),has(17032)
    for spell,id in pairs(spells) do
        if cities[id]==side and teleport and spellReady(spell) then key=key.."/"..spell end
    end
    for spell,id in pairs(portals) do
        if cities[id]==side and portal and spellReady(spell) then key=key.."/"..spell end
    end
    if key~=addon.travelOptions then
        addon.travelOptions=key
        addon.travelRevision=(addon.travelRevision or 0)+1
        return true
    end
end

function addon.travelPath(source,target,side)
    if not source or not target or source==target then return end
    local g=graph(side)
    if not g.edges[source] or not g.edges[target] or (cities[target] and cities[target]~=side) then return end
    local distance,via,done={[source]=0},{},{}
    local function shortcut(id,cost,kind,name)
        if id and g.edges[id] and id~=source and (not distance[id] or distance[id]>cost) then
            distance[id]=cost
            via[id]={from=source,to=id,kind=kind,name=name,cost=cost}
        end
    end
    local home,bind=hearth(g)
    shortcut(home,0.5,"Камень возвращения",bind)
    local function addSpells(ids,rune,cost,kind)
        if not has(rune) then return end
        for spell,id in pairs(ids) do
            if cities[id]==side and spellReady(spell) then shortcut(id,cost,kind) end
        end
    end
    addSpells(spells,17031,1,"Телепорт")
    addSpells(portals,17032,1.5,"Портал")
    while true do
        local here
        for id,d in pairs(distance) do
            if not done[id] and (not here or d<distance[here]) then here=id end
        end
        if not here then return end
        if here==target then break end
        done[here]=true
        for _,e in ipairs(g.edges[here]) do
            -- Budget extra time to reach a dock and leave it at intermediate
            -- stops. Keep edge costs independent of how a node was reached.
            local dock=e.kind=="Корабль" and ((here~=source and 2 or 0)+(e.to~=target and 2 or 0)) or 0
            -- Prefer a surveyed way around mountain walls and river crossings.
            local uncertain=(here==1426 and e.to==1427) or (here==1427 and e.to==1426)
                or (here==1422 and e.to==1425) or (here==1425 and e.to==1422)
                or (here==1429 and e.to==1431) or (here==1431 and e.to==1429)
            local extra=uncertain and e.kind=="По дороге" and not learnedExit(here,e.to) and 40 or 0
            local d=distance[here]+e.cost+dock+extra
            -- A speculative flight must never be the reason to travel to a hub.
            if (e.kind~="Проверь рейс" or here==source) and (not distance[e.to] or d<distance[e.to]) then
                distance[e.to],via[e.to]=d,e
            end
        end
    end
    local path={}
    while target~=source do
        table.insert(path,1,via[target])
        target=via[target].from
    end
    return path
end

-- Only observed, reachable taxi connections may shorten a local walk.
function addon.LocalFlights(ctx)
    local learned=ForeverQuestAdvisorDB and ForeverQuestAdvisorDB.travelFlights
    if not learned or not ctx.map or not ctx.world then return end
    local taxi=graph(ctx.side).taxi
    local out={}
    for key,a in pairs(taxi) do
        if a.map==ctx.map and a.wx and a.wy and learned[key] then
            for id,known in pairs(learned[key]) do
                local b=taxi[id]
                if known and b and b.map==ctx.map and b.wx and b.wy and key~=id then
                    local function stop(node)
                        return {world=CreateVector2D(node.wx,node.wy),continent=node.world,map=node.map,
                            x=node.x,y=node.y,npc=node.name}
                    end
                    local name=key.."/"..id
                    local log=ForeverQuestAdvisorDB.flightTimes
                    local length=math.sqrt((a.wx-b.wx)^2+(a.wy-b.wy)^2)
                    out[#out+1]={from=stop(a),to=stop(b),key=name,
                        minutes=.4+(log and log[name] or length/1500)}
                end
            end
        end
    end
    if #out>0 then return out end
end
