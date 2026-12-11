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
    for _,id in ipairs({map,1414,1415}) do
        local from,targets=nil,{}
        for _,n in ipairs(list(C_TaxiMap.GetAllTaxiNodes,id)) do
            local key=safe(n.nodeID)
            if key and safe(n.state)==state.Current then from=key
            elseif key and safe(n.state)==state.Reachable then targets[key]=true end
        end
        if from then
            local db=ForeverQuestAdvisorDB
            db.travelFlights=db.travelFlights or {}
            db.travelFlights[from]=targets
            return
        end
    end
end
if CreateFrame then
    local f=CreateFrame("Frame")
    for _,event in ipairs({"TAXIMAP_OPENED","TAXI_NODE_STATUS_CHANGED","SPELLS_CHANGED","BAG_UPDATE_DELAYED","PLAYER_ENTERING_WORLD"}) do
        f:RegisterEvent(event)
    end
    f:SetScript("OnEvent",function(_,event)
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
                edge(r[i-1],id,8,"По дороге")
                edge(id,r[i-1],8,"По дороге")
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
            if x and key and safe(n.isUndiscovered)==false and factions and
                (f==factions.Neutral or (faction and f==factions[faction])) then
                g.taxi[key]={map=id,x=x,y=y,name=safe(n.name)}
            end
        end
    end
    local learned=ForeverQuestAdvisorDB and ForeverQuestAdvisorDB.travelFlights or {}
    for key,a in pairs(g.taxi) do
        for k,b in pairs(g.taxi) do
            local known=learned[key]
            if known and known[k] then
                edge(a.map,b.map,2,"Полёт",a.x,a.y,b.name)
            elseif not known and C_Map.GetMapInfo(a.map).parentMapID==C_Map.GetMapInfo(b.map).parentMapID
                and C_Map.GetMapInfo(a.map).parentMapID then
                edge(a.map,b.map,7,"Проверь рейс",a.x,a.y,b.name)
            end
        end
    end
    cache=g
    return g
end

function addon.travelPath(source,target,side)
    if not source or not target or source==target then return end
    local g=graph(side)
    if not g.edges[source] or not g.edges[target] or (cities[target] and cities[target]~=side) then return end
    local distance,via,done={[source]=0},{},{}
    local knows=IsPlayerSpell or IsSpellKnown
    local count=C_Item and C_Item.GetItemCount or GetItemCount
    if knows and count and count(17031)>0 then
        for spell,id in pairs(spells) do
            if cities[id]==side and knows(spell) and id~=source then
                distance[id]=1
                via[id]={from=source,to=id,kind="Телепорт"}
            end
        end
    end
    while true do
        local here
        for id,d in pairs(distance) do
            if not done[id] and (not here or d<distance[here]) then here=id end
        end
        if not here then return end
        if here==target then break end
        done[here]=true
        for _,e in ipairs(g.edges[here]) do
            local d=distance[here]+e.cost
            if not distance[e.to] or d<distance[e.to] then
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
