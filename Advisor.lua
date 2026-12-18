local ADDON, addon = ...
local L = addon.L

local market = addon.Market
local auctionOpen
-- The final reward can be worth pursuing before it appears in the quest log.
-- Riverglades steps verified against the Forever quest records. The installed
-- QuestieDB build does not carry these quest IDs.
local RIVERGLADES = 2548
local clugfist = {64.5, 14.8, "Клагфист", 255829}
local jezap = {65.6, 21.4, "Джезап", 257062}
local gobam = {66.8, 17.2, "Гобам", 257058}
local tranGul = {59.5, 44.0, "Тран’гул", 256710}
local sunnyglade = {50.0, 47.0, "Клабтоу", 260931}
local cellar = {49.9, 46.0, "Лестница в подвал у большого дерева"}
local twilightBrute = {49.2, 46.7, "Тело сумеречного огра в кругу рун"}
local whizzbuzz = {79.5, 52.7, "Начальник порта Виззбазз", 259961}
local riverQuests = {
    [94727] = {40, "Докопаться до истины", tranGul, sunnyglade, sunnyglade},
    [95417] = {40, "Лиловые", sunnyglade, twilightBrute, twilightBrute},
    [95601] = {40, "Лиловые", twilightBrute, sunnyglade, {47.9, 49.9, "Огры и ритуалисты в тоннелях"}},
    [95602] = {40, "Sickening Lights", sunnyglade, sunnyglade, {47.9, 49.9, "Ритуальные круги в тоннелях"}},
    [95427] = {41, "Twilight No More!", sunnyglade, sunnyglade, {47.0, 50.0, "Чогг’Зак в тоннелях", 256899}},
    [95418] = {41, "Spread the Word", sunnyglade, tranGul, tranGul},
    [95420] = {41, "Land of Giants", tranGul, clugfist, clugfist},
    [95424] = {41, "Might Makes Right", clugfist, clugfist, {75.5, 27.3, "Сектанты у восточной пещеры"}},
    [95425] = {42, "Unworthy Champion", clugfist, clugfist, {76.0, 26.0, "Вход в пещеру Кланка"}},
    [95183] = {41, "Шаг первый: камень", {69.6, 25.9, "Пузожор", 259988}, {67.2, 21.8, "Хамур", 263440}},
    [94668] = {41, "Bloodmaster’s Ring — к Джезапу", clugfist, jezap, jezap},
    [94669] = {41, "Pay to Play", jezap, jezap, jezap},
    [94670] = {41, "Bloodmaster’s Ring — бой 1", jezap, jezap, jezap, true},
    [94739] = {42, "Bloodmaster’s Ring — бой 2", jezap, jezap, jezap, true},
    [94962] = {42, "Bloodmaster’s Ring — бой 3", jezap, jezap, jezap, true},
    [94964] = {43, "Bloodmaster’s Ring — бой 4", jezap, jezap, jezap, true},
    [94733] = {41, "Our Ogre Friend", jezap, gobam, gobam},
    [94734] = {41, "A Boar’s Delight", gobam, gobam},
    [94737] = {41, "A Treat for a Friend", gobam, jezap, jezap},
    [94965] = {44, "Bloodmaster’s Ring — бой 5", jezap, jezap, jezap, true},
    [95063] = {45, "Bloodmaster’s Ring — финал", jezap, clugfist, jezap, true},
    [95124] = {45, "Адмирал Ламора", whizzbuzz, whizzbuzz, {90.6, 30.3, "Адмирал Ламора", 257861}, true},
    [95165] = {44, "Бывайте, прощелыги!", whizzbuzz, whizzbuzz},
}
local cellarInstructions = {
    [94727] = "Спустись по лестнице в разрушенном доме у большого дерева и поговори с Клабтоу.",
    [95417] = "Спустись в подвал и найди тело огра в кругу рун. Нажми на тело.",
    [95601] = "Спустись в подвал и иди глубже мимо тела огра. Цели находятся в тоннелях.",
    [95602] = "Спустись в подвал. Нажимай на светящиеся ритуальные круги в тоннелях.",
    [95427] = "Спустись в подвал и иди по тоннелям на запад к Чогг’Заку.",
}
local ships = {{88.3, 25.8, "Первый корабль"}, {90.6, 29.6, "Второй корабль"}, {90.9, 39.4, "Третий корабль"}}
local ringSteps = {94727, 95417, 95601, 95427, 95418, 95420, 95424, 95425, 94668, 94669, 94670,
    94739, 94962, 94964, 94733, 94734, 94737, 94965, 95063}
local slots = {
    INVTYPE_HEAD = {1}, INVTYPE_NECK = {2}, INVTYPE_SHOULDER = {3}, INVTYPE_CLOAK = {15},
    INVTYPE_CHEST = {5}, INVTYPE_ROBE = {5}, INVTYPE_WRIST = {9}, INVTYPE_HAND = {10},
    INVTYPE_WAIST = {6}, INVTYPE_LEGS = {7}, INVTYPE_FEET = {8}, INVTYPE_FINGER = {11, 12},
    INVTYPE_TRINKET = {13, 14}, INVTYPE_RANGEDRIGHT = {18}, INVTYPE_2HWEAPON = {16, 17},
    INVTYPE_WEAPON = {16}, INVTYPE_WEAPONMAINHAND = {16}, INVTYPE_WEAPONOFFHAND = {17},
    INVTYPE_HOLDABLE = {17}, INVTYPE_SHIELD = {17}, INVTYPE_RANGED = {18}, INVTYPE_THROWN = {18},
}
local JOURNAL, CHARACTER = 5, 6
local modes = {"Маршрут", "Золото", "Шмот", "Аукцион", "Журнал", "Персонаж"}
local mode, panel, render, nativeQuestPoint, startNavigation = 1
local page, selectedID, displayed = 1, nil, {}
local characterProfile
local questie, areaMaps, parentAreas, xpDB, provider
local scanGeneration = 0
local planning = {
    scope = {1, 1, 1},
    tabs = {
        {"Рядом", "По миру"},
        {"В журнале", "Можно взять", "Фарм"},
        {"В журнале", "Можно взять", "Позже"},
    },
}
local questRewards = addon.questRewards
planning.questDB = addon.questDB
planning.loot = addon.LootGuide
planning.questGuides = {
    [94556] = {
        start = "Джом-Джом внутри пещеры на 73.4, 24.8. Сопроводи его к Клагфисту.",
        active = "Сопроводи Джом-Джома из пещеры к Клагфисту в Болдер’оке.",
    },
    [95183] = {
        start = "Возьми задание у Пузожора (69.6, 25.9). Камни сдавать Хамуру.",
        requires = {95420, 95424, 95425},
    },
    [95992] = {
        active = "Призрачная Пасть патрулирует реку. Проверь отмеченные участки вдоль воды. Элитная цель.",
        patrol = {{43.2, 63.9}, {47.4, 56.6}, {51.0, 52.7}, {55.9, 46.5}, {59.5, 42.7}, {64.1, 35.8}},
        npc = 263380,
    },
}
planning.previous = {}
for id, record in pairs(questRewards) do
    local nextID = record[4]
    if nextID > 0 then
        if planning.previous[nextID] == nil then planning.previous[nextID] = id
        else planning.previous[nextID] = false end
    end
end
local classRole = {MAGE = "caster", WARLOCK = "caster", PRIEST = "caster", DRUID = "caster",
    SHAMAN = "caster", PALADIN = "melee", WARRIOR = "melee", ROGUE = "agility", HUNTER = "ranged"}
local armorLimit = {WARRIOR = 4, PALADIN = 4, SHAMAN = 3, HUNTER = 3, ROGUE = 2,
    DRUID = 2, MAGE = 1, PRIEST = 1, WARLOCK = 1}
local roleWeights = {
    fire = {power = 1, fire = 1, spellCritPct = 5, spellHitPct = 6, int = 0.42, spirit = 0.24, stamina = 0.12, crit = 0.5, hit = 0.6},
    caster = {power = 1, int = 0.52, spirit = 0.27, stamina = 0.15, crit = 0.5, hit = 0.6},
    healer = {power = 0.48, healing = 0.68, int = 0.62, spirit = 0.48, stamina = 0.16, crit = 0.45, regen = 1},
    melee = {str = 0.95, agi = 0.50, stamina = 0.31, attack = 0.45, crit = 0.65, hit = 0.8, dps = 3},
    agility = {str = 0.44, agi = 1, stamina = 0.27, attack = 0.48, crit = 0.65, hit = 0.8, dps = 3},
    ranged = {agi = 1, int = 0.28, stamina = 0.31, attack = 0.39, ranged = 0.5, crit = 0.65, hit = 0.8, rangedDps = 3},
    tank = {str = 0.57, agi = 0.55, stamina = 1, attack = 0.22, armor = 0.055, defense = 0.9, dps = 1.8},
}
for _,w in pairs(roleWeights) do
    w.haste=.5
    if w.power then w.spellCritPct=5;w.spellHitPct=6 end
end
local roleNames = {fire = "маг огня", caster = "заклинатель", healer = "лекарь", melee = "ближний бой",
    agility = "ближний бой / ловкость", ranged = "дальний бой", tank = "танк"}
local treeRoles = {MAGE={"caster","fire","caster"}, PALADIN={"healer","tank","melee"},
    DRUID={"caster","agility","healer"}, PRIEST={"healer","healer","caster"},
    SHAMAN={"caster","melee","healer"}, WARRIOR={"melee","melee","tank"},
    WARLOCK={"caster","caster","caster"}, ROGUE={"agility","agility","agility"},
    HUNTER={"ranged","ranged","ranged"}}

-- Relative leveling priorities, not simulated DPS.
planning.specWeights = {
    MAGE={{arcane=.9,int=.62},{fire=1},{frost=.9}},
    WARLOCK={{shadow=.95,stamina=.32},{shadow=.7,stamina=.45},{fire=.75,shadow=.55,crit=.65}},
    PRIEST={{int=.76,regen=1.1},{healing=.85,spirit=.58},{shadow=.95}},
    DRUID={{nature=.65,arcane=.55},{dps=0,str=.85,attack=.55},{healing=.82,spirit=.6}},
    PALADIN={{crit=.62,int=.8},{defense=1,power=.2},{holy=.3,str=1,crit=.8}},
    SHAMAN={{nature=.9,crit=.7},{agi=.65,crit=.8},{regen=1.25,healing=.8}},
    WARRIOR={{dps=3.5,str=1},{hit=1.1,crit=.9},{defense=1,stamina=1.15}},
    ROGUE={{crit=.95},{hit=1.15,dps=3.4},{agi=1.15,attack=.52}},
    HUNTER={{stamina=.45,agi=.95},{rangedDps=3.6,ranged=.6},{agi=1.15,crit=.82}},
}
function planning.detectTree(configID, treeID)
    local t=C_Traits
    if not (treeID and t.GetGroupDisplayInfoByTreeID and t.GetTreeNodes and t.GetNodeInfo) then return end
    local groups=t.GetGroupDisplayInfoByTreeID(treeID)
    if not groups or #groups~=3 then return end
    table.sort(groups,function(a,b) return a.orderIndex<b.orderIndex end)
    local totals, index={0,0,0},{}
    for i,g in ipairs(groups) do index[g.groupID]=i end
    for _,node in ipairs(t.GetTreeNodes(treeID) or {}) do
        local info=t.GetNodeInfo(configID,node)
        if info and info.isVisible then
            for _,group in ipairs(info.groupIDs or {}) do
                local i=index[group]
                if i then totals[i]=totals[i]+(info.activeRank or 0); break end
            end
        end
    end
    for i,n in ipairs(totals) do
        if n>totals[i%3+1] and n>totals[(i+1)%3+1] then return i,groups[i].displayName,n end
    end
end

local function noSecret(value)
    if not issecretvalue or not issecretvalue(value) then return value end
end

-- Count only identified single-creature loot windows while this goal is pending.
-- No player or creature GUID is persisted.
do
    local recent, order = {}, {}
    function planning.recordLoot()
        if not GetLootSourceInfo or not GetLootSlotLink or not GetNumLootItems
            or not ForeverQuestAdvisorDB or not planning.questDB.lootSources then return end
        local guid, items = nil, {}
        for slot = 1, noSecret(GetNumLootItems()) or 0 do
            local source, _, extra = GetLootSourceInfo(slot)
            source = noSecret(source)
            if not source or extra or (guid and guid ~= source) then return end
            guid = source
            local link = noSecret(GetLootSlotLink(slot))
            if link then
                local item = tonumber(link:match("item:(%d+)"))
                if item then items[item] = true end
            elseif GetLootSlotType and noSecret(GetLootSlotType(slot)) == 1 then return end
        end
        if not guid or recent[guid] then return end
        local npc = tonumber(guid:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-"))
        if not npc or not (planning.questDB.lootSources[npc] or (planning.questDB.lootNames and planning.questDB.lootNames[npc])) then return end
        recent[guid] = true
        order[#order+1] = guid
        if #order > 200 then recent[table.remove(order,1)] = nil end
        local db = ForeverQuestAdvisorDB
        for i = 1, C_QuestLog.GetNumQuestLogEntries() do
            local q = C_QuestLog.GetInfo(i)
            local id = q and not q.isHeader and noSecret(q.questID)
            for _, e in ipairs(id and planning.questDB.objectives[id] or {}) do
                if e[2] == "item" then
                    local found=planning.loot and planning.loot.find(id,e[4],npc)
                    if not found then
                        for _,point in ipairs(e[5]) do
                            if point[4]==npc then found=true;break end
                        end
                    end
                    if found then
                        local obj = (C_QuestLog.GetQuestObjectives(id) or {})[e[1]]
                        local live = obj and noSecret(obj.itemID)
                        if obj and noSecret(obj.type) == "item" and not noSecret(obj.finished)
                            and (not live or live == 0 or live == e[4]) and noSecret(obj.numRequired) == e[3]
                            and (noSecret(obj.numFulfilled) or 0) < e[3] then
                            db.lootCounts = db.lootCounts or {}
                            local key = id..":"..e[4]..":"..npc
                            local count = db.lootCounts[key] or {0,0}
                            count[2] = count[2]+1
                            if items[e[4]] then count[1] = count[1]+1 end
                            db.lootCounts[key] = count
                        end
                    end
                end
            end
        end
    end

end

local function playerRole()
    if not characterProfile then
        local className, class = UnitClass("player")
        local talent, points, tree = nil, 0, nil
        local spec = C_SpecializationInfo
        if spec and spec.GetSpecializationInfo then
            for index = 1, (spec.GetNumSpecializations and spec.GetNumSpecializations() or 3) do
                local id, name, _, _, _, _, spent = spec.GetSpecializationInfo(index)
                id = noSecret(id)
                if not id or id == 0 then break end
                spent = noSecret(spent)
                if type(spent) == "number" and spent > points then talent, points, tree = noSecret(name), spent, index end
            end
        end
        local loadout
        if C_ClassTalents and C_ClassTalents.GetActiveConfigID
            and C_Traits and C_Traits.GetConfigInfo and C_Traits.GetTreeCurrencyInfo then
            local configID = noSecret(C_ClassTalents.GetActiveConfigID())
            local config = configID and configID > 0 and C_Traits.GetConfigInfo(configID)
            if config then
                loadout = noSecret(config.name)
                local idx, branch, ranks = planning.detectTree(configID,(config.treeIDs or {})[1])
                if idx then tree,talent,points=idx,branch,ranks end
                local seen = {}
                for _, treeID in ipairs(config.treeIDs or {}) do
                    for _, currency in ipairs(C_Traits.GetTreeCurrencyInfo(configID, treeID, true) or {}) do
                        local id, spent = noSecret(currency.traitCurrencyID), noSecret(currency.spent)
                        if id and type(spent) == "number" then seen[id] = math.max(seen[id] or 0, spent) end
                    end
                end
                if not tree then for _, spent in pairs(seen) do points = points + spent end end
            end
        end
        local override = ForeverQuestAdvisorDB and ForeverQuestAdvisorDB.gearTree
        if override then tree,talent,loadout=override,nil,"/fqa spec "..override end
        local detected = tree and treeRoles[class] and treeRoles[class][tree]
        characterProfile = {className = className, class = class, talent = talent, loadout = loadout, points = points,
            tree = tree, role = detected or classRole[class] or "caster"}
        if detected then
            local weights={}
            for k,v in pairs(roleWeights[detected]) do weights[k]=v end
            for k,v in pairs(planning.specWeights[class][tree]) do weights[k]=v end
            characterProfile.weights=weights
        end
    end
    local manual = ForeverQuestAdvisorDB and ForeverQuestAdvisorDB.gearRole
    return manual or characterProfile.role, characterProfile
end
if addon and addon.Legacy then addon.Legacy.profile=playerRole end
local ROW_COUNT = 8
local reloadingItems = {}

local function rewardCoins(copper, onPaper)
    local parts = {}
    for _, coin in ipairs({
        {10000, "Gold", "ffd37d"},
        {100, "Silver", "e4edf7"},
        {1, "Copper", "e8ab85"},
    }) do
        local count = math.floor(copper / coin[1])
        copper = copper % coin[1]
        if count > 0 or (coin[1] == 1 and #parts == 0) then
            parts[#parts + 1] = ("|cff%s%d|r|TInterface\\MoneyFrame\\UI-%sIcon:12:12:1:0|t")
                :format(onPaper and "563417" or coin[3], count, coin[2])
        end
    end
    return table.concat(parts, " ")
end

local function xpCaption(row, size, onPaper)
    if row.xp <= 0 then return "" end
    local badge = ("|TInterface\\AddOns\\%s\\XPBadge.tga:%d:%d:0:0|t")
        :format(ADDON, size, size * 2)
    local fraction = row.xp / math.max(noSecret(UnitXPMax("player")) or 1, 1)
    local color
    if onPaper then
        color = fraction >= 0.04 and "225634" or (fraction >= 0.02 and "684208" or "344869")
    else
        color = fraction >= 0.04 and "9cf4bd" or (fraction >= 0.02 and "f6d990" or "dae6f4")
    end
    return ("%s |cff%s%d|r"):format(badge, color, row.xp)
end

local function questRewardCaption(row, size, onPaper)
    local xp = xpCaption(row, size, onPaper)
    local coin = row.gold and row.gold > 0 and rewardCoins(row.gold, onPaper) or ""
    return xp .. (xp ~= "" and coin ~= "" and "   " or "") .. coin
end

local function playerLocation()
    local map = C_Map.GetBestMapForUnit("player")
    local point = map and C_Map.GetPlayerMapPosition(map, "player")
    if not point then return map end
    local continent, world = C_Map.GetWorldPosFromMapPos(map, point)
    if not world and addon.RoadWorld then continent,world=addon.RoadWorld(map,point) end
    return map, continent, world, point
end

local function mapPoint(map, x, y, context)
    local point=CreateVector2D(x / 100, y / 100)
    local c, world = C_Map.GetWorldPosFromMapPos(map,point)
    if not world and addon and addon.RoadWorld then c,world=addon.RoadWorld(map,point) end
    local yards = map == context.map and 1500 or 24000
    local measured = c and world and context.continent == c and context.world
    local north, east
    if measured then
        local px, py = context.world:GetXY()
        local wx, wy = world:GetXY()
        -- C_Map's world vector is ordered north, west.
        north, east = wx - px, py - wy
        yards = math.sqrt(north^2 + east^2)
    end
    return {map = map, x = x, y = y, yards = yards, measured = not not measured, north = north, east = east,
        continent = c, world = world}
end

function planning.observedPoint(entities, context)
    local best
    for _, entityID in ipairs(entities or {}) do
        local entity = planning.questDB.entities[entityID]
        if entity and (entity[1] == 0 or bit.band(entity[1], context.side) ~= 0) then
            for _, point in ipairs(entity[2]) do
                local spot = mapPoint(point[1], point[2] / 100, point[3] / 100, context)
                if not best or spot.yards < best.yards then
                    spot.npcID = entityID > 0 and entityID or nil
                    best = spot
                end
            end
        end
    end
    return best
end

function planning.travelMinutes(from, to)
    if not from or not to then return end
    if from.world and to.world and from.continent and from.continent == to.continent then
        local north, west = from.world:GetXY()
        local nextNorth, nextWest = to.world:GetXY()
        return math.sqrt((north - nextNorth)^2 + (west - nextWest)^2) / 540
    end
    if from.map == to.map then
        return math.sqrt((from.x - to.x)^2 + (from.y - to.y)^2) / 10
    end
end

function planning.questTravel(id, start, handIn, context, active)
    if not start then return 0 end
    if not active then
        local first = (planning.questDB.objectives and planning.questDB.objectives[id] or {})[1]
        local best
        for _, point in ipairs(first and first[5] or {}) do
            local objective = mapPoint(point[1], point[2] / 100, point[3] / 100, context)
            local approach = planning.travelMinutes(start, objective)
            local finish = not handIn and 0 or planning.travelMinutes(objective, handIn)
            if approach and finish and (not best or approach + finish < best) then best = approach + finish end
        end
        if best then return best end
    end
    return planning.travelMinutes(start, handIn) or 0
end

local function closest(spawns, context, best)
    for area, points in pairs(spawns or {}) do
        local map = areaMaps and (areaMaps[area] or areaMaps[parentAreas[area]])
        if map and map > 0 then
            for _, point in ipairs(points) do
                local x, y = point[1], point[2]
                if x and y and x > 0 and x <= 100 and y > 0 and y <= 100 then
                    local candidate = mapPoint(map, x, y, context)
                    if not best or candidate.yards < best.yards then best = candidate end
                end
            end
        end
    end
    return best
end

local function entityPoint(groups, context)
    local best
    for group, db in ipairs({provider.Npc, provider.Object}) do
        for _, id in ipairs(groups and groups[group] or {}) do
            local candidate = closest(db.spawns(id), context, best)
            if candidate ~= best then
                candidate.npc = db.name(id)
                candidate.npcID = group == 1 and id or nil
                best = candidate
            end
        end
    end
    return best
end

-- Feralas farming areas, not individual kills. Keep the other maps intact.
-- https://www.foreverdb.app/en/forever/quests/3128/natural-materials
do
    local groups=planning.questDB and planning.questDB.objectives and planning.questDB.objectives[3128]
    local areas={
        [9590]={{1444,3840,2250,7584},{1444,7390,5350,7584},{1444,7380,5820,7584}},
        [9589]={{1444,6700,4720,5278},{1444,6930,4590,5278}},
        [9591]={{1444,5410,6880,5300},{1444,5610,6230,5300},{1444,5580,6330,5304}},
        [9592]={{1444,5410,6880,5300},{1444,5580,6330,5304},{1444,5610,6230,5300},{1444,3840,2250,7584},
            {1444,7390,5350,7584},{1444,3880,2350,5358},{1444,3940,2200,5357}},
    }
    for _,entry in ipairs(groups or {}) do
        local list=areas[entry[4]]
        if list then
            for _,pt in ipairs(entry[5]) do if pt[1]~=1444 then list[#list+1]=pt end end
            entry[5]=list
        end
    end
end

-- Retain one real spawn, not a centroid that could land across a ridge.
local farmAnchors={}
function planning.keepFarm(id,points,context)
    local first=points[1]
    local old=farmAnchors[id]
    if not first or not first.measured or first.map~=context.map then
        farmAnchors[id]=nil
        return
    end
    local counts={}
    for _,p in ipairs(points) do
        if p.map==context.map and p.farmGroup then
            counts[p.farmGroup]=(counts[p.farmGroup] or 0)+1
        end
    end
    local retained
    for i,p in ipairs(points) do
        if p.map==context.map and p.measured and p.farmGroup then
            if counts[p.farmGroup]>1 then p.farmRadius=p.farmRadius or 65 end
            if p.farmRadius and old and old.map==p.map and old.group==p.farmGroup
                and old.x==p.x and old.y==p.y and (p.yards<=p.farmRadius+45 or (old.alternate and p.yards<=1200)) then
                retained=i
            end
        end
    end
    if retained and retained>1 then
        first=table.remove(points,retained)
        table.insert(points,1,first)
    end
    if retained and old.alternate and first.yards>first.farmRadius+45 then return end
    if first.farmGroup and first.farmRadius and first.yards<=first.farmRadius+45 then
        farmAnchors[id]={map=first.map,group=first.farmGroup,x=first.x,y=first.y}
    else farmAnchors[id]=nil end
end

-- Known object sites, not live spawns. https://www.foreverwiki.net/w/Gordunni_Dirt_Mound/
local cobaltSites={{74.3,29},{74.6,30.2},{75.1,32.4},{75.1,32.5},{75.3,28.2},{75.3,33.7},
    {75.5,30.4},{75.5,30.5},{76,29},{76.3,34.4},{76.4,33.1},{76.4,34.5},{76.5,33.1},
    {76.7,33.8},{76.9,29.7},{77.5,35.1},{78.4,34},{78.5,34},{79.2,34.9},{80.4,34.3},
    {80.4,36},{80.5,34.2},{81,35.4},{81,35.5},{81.6,35}}
local circuits={}
function planning.resetCircuit(id) circuits[id]=nil end
function planning.orderGather(id,points,context)
    local first=points[1]
    local old=circuits[id]
    if old and old.map==context.map then
        for _,p in ipairs(points) do
            if p.site==old.site and p.map==old.map and p.group==old.group then first=p;break end
        end
    end
    if not first or not first.site then circuits[id]=nil;return end
    local candidates={}
    for _,p in ipairs(points) do
        if p.map==first.map and p.group==first.group then candidates[#candidates+1]=p end
    end
    if #candidates<2 then
        first.site=nil
        circuits[id]=nil
        return
    end
    if first.searchOnly then
        -- Approximate searches retain the farm behaviour until progress changes.
        for _,p in ipairs(candidates) do p.farmRadius=45 end
    end
    local state=old
    if not state or state.group~=first.group or state.map~=first.map then
        state={map=first.map,group=first.group,used={}}
    end
    local advance=state.skip or (first.done or 0)>(state.done or 0)
    if first.searchOnly and old and not state.skip and first.measured and first.yards>110
        and points[1].group==first.group and points[1].yards+70<first.yards then
        state.site=nil
    end
    if state.site and advance then
        state.used[state.site]=true
        for _,p in ipairs(candidates) do
            if p.site==state.site then
                for _,q in ipairs(candidates) do
                    if (q.x-p.x)^2+((q.y-p.y)*.67)^2<.22^2 then state.used[q.site]=true end
                end
                break
            end
        end
    end
    state.skip=nil
    local start
    for _,p in ipairs(candidates) do
        if not state.used[p.site] then
            start=start or p
            if not advance and p.site==state.site then start=p;break end
        end
    end
    if not start then
        state.used={}
        for _,p in ipairs(candidates) do
            if p.site~=state.site then start=p;break end
        end
    end
    if not start then return end
    state.site,state.done=start.site,start.done
    circuits[id]=state
    -- Use a short nearest-neighbour tour, preserving all sites as map markers.
    local path,seen={start}, {[start.site]=true}
    while #path<math.min(40,#candidates) do
        local from=path[#path]
        local best,d
        for _,p in ipairs(candidates) do
            if not seen[p.site] and not state.used[p.site] then
                local gap=(p.x-from.x)^2+((p.y-from.y)*.67)^2
                if gap<.22^2 then seen[p.site]=true
                elseif not d or gap<d then best,d=p,gap end
            end
        end
        if not best then break end
        seen[best.site]=true
        path[#path+1]=best
    end
    for _,p in ipairs(candidates) do p.visited=state.used[p.site] end
    for i,p in ipairs(path) do p.stop=i end
    points.gatherPath=path
    points.gatherSites=candidates
    for i,p in ipairs(points) do if p==start then points[1],points[i]=start,points[1];break end end
end
function planning.skipGather(id,site)
    local state=circuits[id]
    if state and state.site==site then state.skip=true end
end

function planning.objectiveLocations(id, context, db)
    local journal = C_QuestLog.GetQuestObjectives(id) or {}
    local points, cells = {}, {}
    local function add(index, map, x, y, npcID, npc, observed, sample, item, searchOnly)
        if not map or map <= 0 or not x or not y or x <= 0 or x > 100 or y <= 0 or y > 100 then return end
        local cell = ("%d:%d:%d:%d"):format(index, map, math.floor(x / 2), math.floor(y / 2))
        local source=sample and sample[4]
        local kind=noSecret(journal[index].type)
        local gathering=(noSecret(journal[index].numRequired) or 0)>1 and
            (searchOnly or (id==2987 and item==9463) or kind=="gameObject" or kind=="object"
                or (kind=="item" and ((source and source<0) or (not npcID and npc))))
        if gathering then cell=index..":"..map..":"..x..":"..y end
        if id==3128 and map==1444 and npcID then cell=cell..":"..npcID end
        if cells[cell] then return end
        cells[cell] = true
        local point = mapPoint(map, x, y, context)
        if sample and sample[4] and item then
            point.lootKey = id..":"..item..":"..sample[4]
            if sample[5] and sample[6] and sample[6]>0 then
                point.drops,point.trials=sample[5],sample[6]
                point.lootRate = ("~%d%% (%d/%d)"):format(math.floor(100*sample[5]/sample[6]+0.5),sample[5],sample[6])
            end
        end
        if id==3128 and map==1444 and item then
            point.farmRadius=(npcID==5300 or npcID==5304) and 110 or 65
            point.farmItem=item
        end
        point.done,point.need=noSecret(journal[index].numFulfilled),noSecret(journal[index].numRequired)
        point.itemGoal = noSecret(journal[index].type) == "item"
        if gathering then
            point.searchOnly=searchOnly
            point.site,point.group,point.index=cell,index..":"..(item or 0),index
            point.objectID=source and source<0 and -source or nil
        elseif (point.need or 0)>1 and (kind=="monster" or kind=="object" or kind=="gameObject"
            or (point.itemGoal and (item or npcID))) then
            point.farmGroup=index..":"..kind..":"..(item or npcID or 0)
        end
        point.index=index
        point.objective = noSecret(journal[index].text)
        point.npcID, point.npc, point.approximate = npcID, npc, observed or nil
        if planning.loot and item and not (source and source<0) then planning.loot.attach(point,id,item,npcID) end
        points[#points + 1] = point
    end
    local function pending(objective)
        if not objective or noSecret(objective.finished) then return false end
        local required, fulfilled = noSecret(objective.numRequired), noSecret(objective.numFulfilled)
        return not required or required <= 0 or not fulfilled or fulfilled < required
    end
    local itemTargets = {}
    for _, entry in ipairs(planning.questDB.objectives and planning.questDB.objectives[id] or {}) do
        local index, kind, amount, entity, positions = unpack(entry)
        local objective = journal[index]
        local actual = objective and noSecret(objective.type)
        local live = objective and noSecret(objective.itemID)
        if kind == "item" then itemTargets[index] = false end
        if (kind ~= "item" or not live or live == 0 or live == entity)
            and pending(objective) and (actual == kind or (actual == "object" and kind == "gameObject"))
            and noSecret(objective.numRequired) == amount then
            if kind == "item" and #positions == 0 then itemTargets[index] = entity end
            if id==2987 and entity==9463 then
                for _,v in ipairs(cobaltSites) do
                    add(index,1444,v[1],v[2],nil,L("Кучка земли Гордунни"),true,{1444,0,0,-144064},entity)
                end
            else
                -- Additional Gordunni Shaman sightings (https://x1x.tw/wow/en/npc/5236/).
                -- Seed the existing area filter with the southern and eastern camps.
                if id==2980 and kind=="monster" and entity==5236 then
                    for _,v in ipairs({{60.03,66.38},{62.49,69.07},{60.71,72.80},{64,68.57},
                        {62.13,73.11},{63.65,68.80},{60.98,67.86},{60.73,66.06},{59.89,67.02},
                        {60,63.28},{60.44,64.80},{60.29,65.87},{59.46,66.05},{58.98,69.92},{58.44,67.55}}) do
                        add(index,1444,v[1],v[2],entity,nil,true)
                    end
                end
                local records=kind=="item" and planning.loot and planning.loot.rows(id,entity)
                local searchOnly=kind=="item" and amount>1 and #positions>1 and not (records and (records[1][3]>0 or records[1][6]))
                if searchOnly then
                    for _,pt in ipairs(positions) do
                        if pt[4] then searchOnly=false;break end
                    end
                    if searchOnly and provider and provider.Item and provider.Item.npcDrops then
                        local mobs=provider.Item.npcDrops(entity)
                        if mobs and next(mobs) then searchOnly=false end
                    end
                end
                for _, point in ipairs(positions) do
                    local source = kind == "item" and point[4]
                    local name = source and planning.questDB.lootSources[source] or nil
                    if name then
                        local catalog = provider and (source > 0 and provider.Npc or source < 0 and provider.Object)
                        local localized = catalog and catalog.name and catalog.name(math.abs(source))
                        if source == 1907 then name = L("Нага-исследователь")
                        elseif localized and localized ~= "" then name = localized end
                        name = L(source > 0 and "Добыча: %s" or "Собери: %s"):format(name)
                    end
                    add(index, point[1], point[2] / 100, point[3] / 100,
                        (kind == "monster" or kind == "talkTo") and entity or (source and source > 0 and source or nil), name, true, point, kind == "item" and entity, searchOnly)
                end
            end
        end
    end
    local mapped = db and db.objectives(id)
    local function addEntities(index, entities, entityDB, isNPC, item)
        for _, entity in ipairs(entities or {}) do
            local name = entityDB.name(entity)
            for area, spawns in pairs(entityDB.spawns(entity) or {}) do
                local map = areaMaps and (areaMaps[area] or areaMaps[parentAreas[area]])
                for _, spot in ipairs(spawns) do
                    add(index, map, spot[1], spot[2], isNPC and entity or nil, name, true,nil,item)
                end
            end
        end
    end
    if mapped then
        for group, kind in ipairs({"monster", "object", "item"}) do
            local indices = {}
            for index, objective in ipairs(journal) do
                local actual = noSecret(objective.type)
                if actual == kind or (group == 2 and actual == "gameObject") then indices[#indices + 1] = index end
            end
            local entries = mapped[group] or {}
            if #indices == #entries then
                for offset, index in ipairs(indices) do
                    local entity = entries[offset][1]
                    if pending(journal[index]) and entity then
                        if group == 3 then
                            local live = noSecret(journal[index].itemID)
                            if itemTargets[index] == entity or (itemTargets[index] == nil and live == entity) then
                                addEntities(index, provider.Item.npcDrops(entity), provider.Npc, true,entity)
                                addEntities(index, provider.Item.objectDrops(entity), provider.Object, false)
                            end
                        else
                            addEntities(index, {entity}, group == 1 and provider.Npc or provider.Object, group == 1)
                        end
                    end
                end
            end
        end
    end
    if id==3128 then
        local sinew=pending(journal[3])
        local function cost(p)
            if not p.farmRadius then return p.yards end
            -- Favour the herd that supplies both items, then switch to stagwings.
            local penalty=0
            if p.npcID==5300 or p.npcID==5304 then
                if p.npcID~=(sinew and 5300 or 5304) then penalty=140 end
                if sinew and p.farmItem==9592 then penalty=penalty+1 end
            elseif p.npcID==7584 and p.farmItem==9592 then penalty=1 end
            return p.yards+penalty
        end
        table.sort(points,function(a,b) return cost(a)<cost(b) end)
    elseif id==82084 then
        -- The central resin sighting has no known source. Use the two verified
        -- camps when their coordinates exist, retaining normal distance order.
        local known=false
        for _,p in ipairs(points) do
            if p.map==1444 and (p.npcID==5245 or p.npcID==5246) then known=true end
        end
        if known then
            for i=#points,1,-1 do
                local p=points[i]
                if p.map==1444 and p.lootItem==221361 and not p.npcID then table.remove(points,i) end
            end
        end
        table.sort(points,function(a,b) return a.yards<b.yards end)
    else
        table.sort(points, function(a, b) return a.yards < b.yards end)
    end
    planning.keepFarm(id,points,context)
    planning.orderGather(id,points,context)
    return points
end

local function collectProgress(id)
    local left, total, lines, pending, kills = 0, 0, {}, {}, 0
    for _, objective in ipairs(C_QuestLog.GetQuestObjectives(id) or {}) do
        local required = noSecret(objective.numRequired) or 1
        local finished = noSecret(objective.finished)
        local fulfilled = noSecret(objective.numFulfilled) or 0
        finished = finished or (required > 0 and fulfilled >= required)
        total = total + math.max(required, 1)
        if not finished then left = left + math.max(required - fulfilled, 1) end
        if not finished and noSecret(objective.type)=="monster" then kills=kills+math.max(0,required-fulfilled) end
        local text = noSecret(objective.text)
        if text and text ~= "" then
            lines[#lines + 1] = text
            if not finished then pending[#pending + 1] = text end
        end
    end
    return left, total, lines, pending, kills
end

local function readItem(item)
    local name, link, quality, _, minimum, _, _, _, equip, icon, _, class, subclass =
        C_Item.GetItemInfo(item)
    if not name and type(item) == "number" and not reloadingItems[item] then
        reloadingItems[item] = true
        C_Item.RequestLoadItemDataByID(item)
    end
    return name, link, quality, minimum, equip, icon, class, subclass
end

local weaponSkills = {
    WARRIOR = {[0]=true,[1]=true,[2]=true,[3]=true,[4]=true,[5]=true,[6]=true,[7]=true,[8]=true,[10]=true,[13]=true,[15]=true,[16]=true,[18]=true},
    PALADIN = {[0]=true,[1]=true,[4]=true,[5]=true,[6]=true,[7]=true,[8]=true},
    HUNTER = {[0]=true,[1]=true,[2]=true,[3]=true,[6]=true,[7]=true,[8]=true,[10]=true,[13]=true,[15]=true,[16]=true,[18]=true},
    ROGUE = {[2]=true,[3]=true,[4]=true,[7]=true,[13]=true,[15]=true,[16]=true,[18]=true},
    PRIEST = {[4]=true,[10]=true,[15]=true,[19]=true},
    SHAMAN = {[0]=true,[1]=true,[4]=true,[5]=true,[10]=true,[13]=true,[15]=true},
    MAGE = {[7]=true,[10]=true,[15]=true,[19]=true},
    WARLOCK = {[7]=true,[10]=true,[15]=true,[19]=true},
    DRUID = {[4]=true,[5]=true,[10]=true,[13]=true,[15]=true},
}
local shieldClasses = {WARRIOR = true, PALADIN = true, SHAMAN = true}
local rangedWeapon = {INVTYPE_RANGED = true, INVTYPE_RANGEDRIGHT = true, INVTYPE_THROWN = true}
local scoreStats = {
    {"power", "сила заклинаний"}, {"fire", "урон огнём"}, {"healing", "сила исцеления"},
    {"frost","лёд"},{"arcane","тайная магия"},{"shadow","тьма"},{"nature","природа"},{"holy","свет"},
    {"dps", "DPS оружия"}, {"rangedDps", "DPS дальнего оружия"},
    {"str", "сила"}, {"agi", "ловкость"}, {"int", "интеллект"}, {"spirit", "дух"},
    {"stamina", "выносливость"}, {"attack", "сила атаки"}, {"ranged", "сила дальней атаки"},
    {"armor", "броня"}, {"defense", "защита"}, {"regen", "восстановление маны"},
    {"spellCritPct","крит заклинаний (%)"}, {"spellHitPct","меткость заклинаний (%)"}, {"haste","рейтинг скорости"}, {"crit", "рейтинг крита"}, {"hit", "рейтинг меткости"},
}

planning.schools={
    frost={"заклинаний льда","магии льда","Frost spells","Frostzauber"},
    arcane={"тайной магии","Arcane spells","Arkanzauber"},
    shadow={"темной магии","тёмной магии","Shadow spells","Schattenzauber"},
    nature={"сил природы","Nature spells","Naturzauber"},
    holy={"светлой магии","Holy spells","Heiligzauber"},
}
function planning.spellBonuses(line)
    local text=line:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r","")
    local heal=text:find("исцелен") or text:find("лечени") or text:find("healing") or text:find("Heil")
    local dmg=text:find("урон") or text:find("damage") or text:find("Schaden")
    local a,b=text:match("([0-9]+)[^0-9]+([0-9]+)")
    if heal and dmg and a and not text:find("%%") then
        if heal<dmg then return tonumber(b),tonumber(a) end
        return tonumber(a),tonumber(b)
    end
end

local function gearPoint(link, weights, equip, wornSlot)
    if not link then return 0, {} end
    local stat = C_Item.GetItemStats(link)
    if not stat then return nil end
    local power = stat.ITEM_MOD_SPELL_DAMAGE_DONE_SHORT or stat.ITEM_MOD_SPELL_POWER_SHORT or 0
    local healing = stat.ITEM_MOD_SPELL_HEALING_DONE_SHORT
    local splitDamage
    local fire = stat.ITEM_MOD_FIRE_DAMAGE_SHORT or 0
    if not equip and C_Item.GetItemInfoInstant then equip = select(4, C_Item.GetItemInfoInstant(link)) end
    local damageWeight = (rangedWeapon[equip] and weights.rangedDps or not rangedWeapon[equip] and weights.dps) or 0
    local tooltip
    if C_TooltipInfo and (weights.power or weights.fire or damageWeight>0) then
        tooltip=wornSlot and C_TooltipInfo.GetInventoryItem and C_TooltipInfo.GetInventoryItem("player",wornSlot)
            or C_TooltipInfo.GetHyperlink(link)
        if not tooltip or not tooltip.lines or #tooltip.lines==0 then return nil end
    end
    local schools = {}
    local special
    local dps = 0
    for _, line in ipairs(tooltip and tooltip.lines or {}) do
        local lineText = noSecret(line.leftText) or ""
        -- Do not count conditional effects or set thresholds as permanent stats.
        local conditional=lineText:match("%(%d+%)%s*:") or lineText:match("%(%d+/%d+%)")
            or lineText:find("Комплект:") or lineText:find("Set:") or lineText:find("При попадании:")
            or lineText:find("Chance on hit:") or lineText:find("Use:") or lineText:find("Использование:")
            or lineText:find("Benutzen:") or lineText:find("chance on") or lineText:find("a chance")
            or lineText:find("с вероятностью") or lineText:find("с некоторой вероятностью")
            or lineText:find("на %d+ сек") or lineText:find("for %d+ sec")
        if conditional then special=1;lineText="" end
        local damage,heal=planning.spellBonuses(lineText)
        -- Classic tooltips can expose raw percentages instead of rating.
        if weights.spellCritPct and not line.isEquipBonusInactive then
            local pct=tonumber((lineText:match("(%d+)%%")))
            if pct and pct<=10 and not lineText:find("|c") and not lineText:find("сек") and not lineText:find(" sec") then
                if lineText:find("critical strike with spells") or lineText:find("critical hit with spells")
                    or lineText:find("критического удара заклинаниями") then
                    schools.spellCritPct=pct
                elseif lineText:find("hit with spells") or lineText:find("попадания заклинаниями") then
                    schools.spellHitPct=pct
                end
            end
        end
        for key, patterns in pairs(planning.schools) do
            if weights[key] or weights.power then
                for _,pattern in ipairs(patterns) do
                    if lineText:find(pattern,1,true) then schools[key]=math.max(schools[key] or 0,tonumber(lineText:match("%d+")) or 0) end
                end
            end
        end
        if damage and (lineText:find("магичес") or lineText:find("spell") or lineText:find("Zauber")) then
            splitDamage=math.max(splitDamage or 0,damage)
            healing=math.max(healing or 0,heal)
        elseif lineText:find("заклинаний огня", 1, true) or lineText:find("Fire spells", 1, true)
            or lineText:find("Feuerzauber", 1, true) then
            fire = math.max(fire, tonumber(lineText:match("(%d+)")) or 0)
        elseif lineText:find("магических эффектов", 1, true) or lineText:find("magical spells and effects", 1, true)
            or lineText:find("magische Zauber und Effekte", 1, true) or lineText:find("magischen Zauber und Effekte", 1, true) then
            if not lineText:find("%%") and (lineText:find("урон") or lineText:find("damage") or lineText:find("Schaden")) then
                power=math.max(power,tonumber(lineText:match("%d+")) or 0)
            end
        elseif damageWeight > 0 and (lineText:find("damage per second", 1, true)
            or lineText:find("урон в секунду", 1, true) or lineText:find("урона в секунду", 1, true)
            or lineText:find("Schaden pro Sekunde", 1, true)) then
            local amount = lineText:match("(%d+[,.]?%d*)")
            if amount then dps = tonumber((amount:gsub(",", "."))) or 0 end
        end
    end
    if splitDamage then power=splitDamage end
    local caster = weights.power ~= nil
    local metrics = {special=special,power = power, fire = fire, dps = not rangedWeapon[equip] and dps or nil,
        rangedDps = rangedWeapon[equip] and dps or nil, healing = healing,
        int = stat.ITEM_MOD_INTELLECT_SHORT, spirit = stat.ITEM_MOD_SPIRIT_SHORT, stamina = stat.ITEM_MOD_STAMINA_SHORT,
        str = stat.ITEM_MOD_STRENGTH_SHORT, agi = stat.ITEM_MOD_AGILITY_SHORT, attack = stat.ITEM_MOD_ATTACK_POWER_SHORT,
        ranged = stat.ITEM_MOD_RANGED_ATTACK_POWER_SHORT, armor = stat.RESISTANCE0_NAME,
        defense = stat.ITEM_MOD_DEFENSE_SKILL_RATING_SHORT, regen = stat.ITEM_MOD_MANA_REGENERATION_SHORT,
        haste = stat.ITEM_MOD_HASTE_RATING_SHORT or stat[caster and "ITEM_MOD_SPELL_HASTE_RATING_SHORT" or "ITEM_MOD_HASTE_MELEE_RATING_SHORT"],
        crit = stat.ITEM_MOD_CRIT_RATING_SHORT or stat[caster and "ITEM_MOD_SPELL_CRIT_RATING_SHORT" or "ITEM_MOD_CRIT_MELEE_RATING_SHORT"],
        hit = stat.ITEM_MOD_HIT_RATING_SHORT or stat[caster and "ITEM_MOD_SPELL_HIT_RATING_SHORT" or "ITEM_MOD_HIT_MELEE_RATING_SHORT"]}
    for key in pairs(planning.schools) do
        metrics[key]=math.max(stat["ITEM_MOD_"..key:upper().."_DAMAGE_SHORT"] or 0,schools[key] or 0)
    end
    if (metrics.crit or 0)==0 then metrics.spellCritPct=schools.spellCritPct end
    if (metrics.hit or 0)==0 then metrics.spellHitPct=schools.spellHitPct end
    local score = 0
    for key, weight in pairs(weights) do score = score + (metrics[key] or 0) * weight end
    return score, metrics
end

local function canUseGear(equip, class, subclass, playerClass, level)
    local classArmor, classWeapon = Enum.ItemClass.Armor, Enum.ItemClass.Weapon
    if not slots[equip] or not class or not subclass then return false end
    local maxArmor = armorLimit[playerClass] or 1
    if level < 40 and maxArmor >= 3 then maxArmor = maxArmor - 1 end
    if class == classArmor and subclass >= 1 and subclass <= 4 and subclass > maxArmor then return false end
    if equip == "INVTYPE_SHIELD" and not shieldClasses[playerClass] then return false end
    if class == classWeapon and not (weaponSkills[playerClass] and weaponSkills[playerClass][subclass]) then return false end
    return equip ~= "INVTYPE_WEAPONOFFHAND" or (CanDualWield and CanDualWield())
end

function planning.marketEligible(id, level)
    local _,_,_,equip,_,class,subclass = C_Item.GetItemInfoInstant(id)
    if market.indexBag(id,equip,class,subclass) then return false end
    local _, profile = playerRole()
    return canUseGear(equip,class,subclass,profile.class,level)
end

local function gearUpgrade(item, level, wornCache)
    local name, link, quality, minimum, equip, icon, class, subclass = readItem(item)
    if not name or not minimum or minimum > level + 4 then return end
    local role, profile = playerRole()
    if not canUseGear(equip, class, subclass, profile.class, level) then return end
    local mainHand = GetInventoryItemLink("player", 16)
    if slots[equip][1] == 17 and mainHand and select(9, C_Item.GetItemInfo(mainHand)) == "INVTYPE_2HWEAPON" then return end
    local weights = (not (ForeverQuestAdvisorDB and ForeverQuestAdvisorDB.gearRole) and profile.weights)
        or roleWeights[role] or roleWeights.caster
    local value, metrics = gearPoint(link, weights, equip)
    if not value then return nil,"loading" end
    if value <= 0 then return end
    local equipped = math.huge
    local oldMetrics, worn
    for _, slot in ipairs(slots[equip]) do
        local itemID = type(item)=="number" and item or tonumber(item:match("item:(%d+)"))
        if itemID and GetInventoryItemID("player", slot)==itemID and
            (type(item)=="number" or equip=="INVTYPE_FINGER" or equip=="INVTYPE_TRINKET") then return end
        local oldLink = GetInventoryItemLink("player", slot)
        if oldLink and oldLink == link then return end
        if not oldLink and GetInventoryItemID("player",slot) then return nil,"loading" end
        local cached = wornCache and wornCache[slot]
        local old, stat
        if cached and cached.link == oldLink and cached.weights == weights then
            old, stat = cached.value, cached.stat
        else
            old, stat = gearPoint(oldLink, weights,nil,slot)
            if not old then return nil,"loading" end
            if wornCache then
                wornCache[slot] = {link=oldLink, weights=weights, value=old, stat=stat}
            end
        end
        if equip == "INVTYPE_2HWEAPON" then
            if equipped == math.huge then equipped, oldMetrics, worn = 0, {}, {} end
            equipped = equipped + old
            for key, count in pairs(stat) do oldMetrics[key] = (oldMetrics[key] or 0) + count end
            if oldLink then worn[#worn + 1] = oldLink end
        elseif old < equipped then
            equipped, oldMetrics, worn = old, stat, oldLink and {oldLink} or {}
        end
    end
    if value > equipped + 0.3 then
        local deltas = {}
        for _, entry in ipairs(scoreStats) do
            local key, label = unpack(entry)
            local change = (metrics[key] or 0) - (oldMetrics[key] or 0)
            if change ~= 0 and weights[key] then
                deltas[#deltas + 1] = {label = L(label), change = change, impact = math.abs(change * weights[key])}
            end
        end
        table.sort(deltas, function(a, b) return a.impact > b.impact end)
        local fireDelta = role == "fire" and ((metrics.power or 0) + (metrics.fire or 0)
            - (oldMetrics.power or 0) - (oldMetrics.fire or 0)) or nil
        local sidegrade=fireDelta==0 and #worn>0
        if sidegrade then
            for _,stat in ipairs({"int","crit","hit","spellCritPct","spellHitPct"}) do
                if (metrics[stat] or 0)>(oldMetrics[stat] or 0) then sidegrade=false; break end
            end
        end
        local tradeoff=sidegrade or (fireDelta and fireDelta<0)
        return {id = item, name = name, link = link, icon = icon, equip = equip, gain = value - equipped, level = minimum,
            oldMetrics=oldMetrics,tradeoff=tradeoff,sidegrade=sidegrade,
            quality = quality, worn = worn, deltas = deltas, fireDelta = fireDelta, metrics = metrics,
            slotKey = table.concat(slots[equip], "/") .. (equip == "INVTYPE_2HWEAPON" and "/2H" or "")}
    end
end

local function questItemReward(id, level)
    local best
    for _, source in ipairs({
        {GetNumQuestLogRewards, GetQuestLogRewardInfo, "reward"},
        {GetNumQuestLogChoices, GetQuestLogChoiceInfo, "choice"},
    }) do
        local count = source[1] and source[2] and source[1](id) or 0
        for index = 1, count do
            local _, icon, _, quality, _, item = source[2](index, id)
            if icon and item then
                local candidate = gearUpgrade(item, level)
                if candidate and not candidate.tradeoff and candidate.level <= level and (not best or candidate.gain > best.gain) then
                    candidate.kind, candidate.index, candidate.questID = source[3], index, id
                    candidate.quality = quality
                    best = candidate
                end
            end
        end
    end
    return best
end

function planning.rewardUpgrade(id, level)
    local record = questRewards[id]
    local best
    for _, item in ipairs(record and record[5] or {}) do
        local gear = gearUpgrade(item, level)
        if gear and (not best or gear.gain > best.gain) then best = gear end
    end
    return best
end

local function rewards(id, active, level)
    local xp = active and noSecret(GetQuestLogRewardXP(id)) or nil
    local estimate = xpDB and xpDB[id]
    if xp == nil and estimate and estimate[1] > 0 then
        xp = math.floor(estimate[2] * math.max(0.1, math.min(1, (estimate[1] - level + 10) / 5)))
    end
    local record = questRewards[id]
    local gold = active and noSecret(GetQuestLogRewardMoney(id)) or nil
    if gold == nil and record then gold = record[3] end
    return xp or 0, gold
end

local function riverPoint(id, record, active, ready, context)
    if not record then return end
    local point
    if ready then point = record[4] elseif active then point = record[5] else point = record[3] end
    if not point and id == 95165 and active and not ready then
        local closest
        for i, objective in ipairs(C_QuestLog.GetQuestObjectives(id) or {}) do
            local ship = ships[i]
            if ship and noSecret(objective.finished) == false then
                local candidate = mapPoint(RIVERGLADES, ship[1], ship[2], context)
                candidate.npc = L(ship[3])
                if not closest or candidate.yards < closest.yards then closest = candidate end
            end
        end
        return closest
    end
    if not point then return end
    local spot = mapPoint(RIVERGLADES, point[1], point[2], context)
    spot.npc = L(point[3])
    spot.npcID = point[4]
    return spot
end

-- Only verified deliveries. A recipe alone does not prove a quest accepts a traded item.
planning.supplies = {
    [716]={2868,"Аукцион или кузнец","5 бронзовых слитков","2 зернистых шлифовальных камня"},
    [714]={4389,"Аукцион или инженер","1 железный слиток","1 золотое силовое ядро"},
    [4244]={10561,"Аукцион или инженер","3 мифриловых слитка"},
}
function planning.supplyFor(id,active,ready,left)
    if not active or ready then return end
    if id==6962 or id==7025 then
        local count=(C_Item and C_Item.GetItemCount) or GetItemCount
        local function have(item,need)
            local n=count and count(item,false)
            if issecretvalue and issecretvalue(n) then return 0 end
            return math.min(need,tonumber(n) or 0)
        end
        local cookies,milk=have(17197,5),have(1179,1)
        return {cookies<5 and 17197 or 1179,"Угощение для Дедушки Зимы",
            treats=true,cookies=cookies,milk=milk}
    end
    if left<=0 then return end
    local entry=planning.questDB.objectives and planning.questDB.objectives[id]
    if not entry or #entry~=1 or entry[1][2]~="item" then return end
    local item=entry[1][4]
    if item==4304 or item==4234 or item==2318 then
        return {item,"Аукцион или шкуры","Сними шкуры со зверей.","Или купи недостающее на ауке.",farm=true}
    end
    local spec=planning.supplies[id]
    if not spec or item~=spec[1] then return end
    return spec
end

-- Winter Veil. Quest levels in the catalog often describe scaling, not eligibility.
-- Locations: https://azeroth.wiki/ru/forever/праздники/feast-of-winter-veil
planning.winter={
    [6961]=10,[6962]=10,[6963]=30,[6964]=10,[7021]=10,[7022]=10,[7023]=10,
    [7024]=10,[7025]=10,[7042]=30,[7062]=10,[8744]=1,[8746]=40,[8762]=40,
    [8767]=1,[8768]=20,[8769]=40,[8827]=1,[8828]=1,[79482]=25,[79483]=25,
    [79492]=25,[79495]=25,[79637]=20,[99145]=1,
}
function planning.winterLevel(id,level,player)
    local minimum=planning.winter[id]
    if minimum then return math.max(minimum,math.min(level or player,player)) end
    return level
end
function planning.winterHint(id)
    if id==6962 or id==7025 then
        return L("Имбирное печенье ×5 — кулинария или аукцион. Ледяное молоко ×1 — у торговца.")
    elseif id==6963 or id==7042 then
        return L("Найди Чудного снеговика в Альтеракских горах (35,4 / 72,5).")
    end
end
function planning.winterSpot(id,ready,context)
    local map,x,y,npc
    if (ready and id==6962) or id==6961 or id==7021 or id==7024 then
        map,x,y,npc=1454,52.5,69.2,"Дедушка Зима"
    elseif (ready and id==7025) or id==7022 or id==7023 then
        map,x,y,npc=1455,33.2,65.4,"Дедушка Зима"
    elseif (id==8746 or id==8762) and not ready and (context.map==1446 or context.map==1454 or context.continent==1) then
        map,x,y,npc=1446,73.3,48.1,"Метцен"
    elseif id==6963 or id==7042 then
        map,x,y,npc=1416,35.4,72.5,"Чудной снеговик"
    end
    if map then
        local point=mapPoint(map,x,y,context)
        point.npc=L(npc)
        return point
    end
end

function planning.instanceLabel(id, tag)
    local tags = planning.questDB and planning.questDB.instanceTags
    tag = tag or (tags and tags[id])
    if tag == 81 or tag == 85 then return L("Данж") end
    if tag == 62 or tag == 88 or tag == 89 then return L("Рейд") end
    if not tag and questie then
        if questie.IsRaidQuest and questie.IsRaidQuest(id) then return L("Рейд") end
        if questie.IsDungeonQuest and questie.IsDungeonQuest(id) then return L("Данж") end
    end
end

local function makeQuest(id, info, context, allowNoSpot)
    local db = provider and provider.Quest
    if db and not db.Exists(id) then db = nil end
    local river = riverQuests[id]
    local active = info ~= nil
    local observed = planning.questDB.quests[id]
    local record = questRewards[id]
    local level = (info and (info.difficultyLevel or info.level)) or (river and river[1])
        or (db and db.questLevel(id)) or (observed and observed[1]) or (record and record[1]) or context.level
    local festive=planning.winter[id]
    if festive then level=planning.winterLevel(id,level,context.level) end
    local ready = active and C_QuestLog.ReadyForTurnIn(id) == true
    local left, total, lines, pending, kills = 0, 0, {}, {}, 0
    if active then left, total, lines, pending, kills = collectProgress(id) end
    local supply=planning.supplyFor(id,active,ready,left)
    local spot, handIn, objectiveSpots
    if active and not ready and not supply and left > 0 then
        objectiveSpots = planning.objectiveLocations(id, context, db)
    elseif active and farmAnchors then farmAnchors[id]=nil end
    if river then
        spot = riverPoint(id, river, active, ready, context)
        handIn = riverPoint(id, river, true, true, context)
    elseif db then
        handIn = entityPoint(db.finishedBy(id), context)
        if ready then spot = handIn
        elseif not active then spot = entityPoint(db.startedBy(id), context) end
    end
    if not spot and objectiveSpots then spot = objectiveSpots[1] end
    if active and not ready and not spot and db then
        local trigger = db.triggerEnd(id)
        spot = closest(trigger and trigger[2], context)
    end
    if observed then
        handIn = handIn or planning.observedPoint(observed[7], context)
        if not spot then
            if ready then spot = handIn
            elseif not active then spot = planning.observedPoint(observed[6], context) end
        end
    end
    if active and not ready and (id==8746 or id==8762) and context.map==1446 then
        spot=planning.winterSpot(id,false,context)
    end
    if active and not spot and nativeQuestPoint then spot = nativeQuestPoint(id, context) end
    if active and festive and not spot then
        spot=planning.winterSpot(id,ready,context)
        if ready then handIn=spot end
    end
    if supply then
        if supply.treats then
            handIn=handIn or planning.winterSpot(id,true,context)
            total,left=6,6-supply.cookies-supply.milk
        end
        spot,objectiveSpots=nil,nil
        handIn=handIn or (observed and planning.observedPoint(observed[7],context))
    end
    local guide = planning.questGuides[id]
    if active and not ready and guide and guide.patrol then
        objectiveSpots = {}
        for _, coordinates in ipairs(guide.patrol) do
            local point = mapPoint(RIVERGLADES, coordinates[1], coordinates[2], context)
            point.approximate, point.npcID = true, guide.npc
            point.objective = L("Участок патруля")
            objectiveSpots[#objectiveSpots + 1] = point
        end
        table.sort(objectiveSpots, function(a, b) return a.yards < b.yards end)
        spot = objectiveSpots[1]
    end
    local cellarGuide = active and not ready and cellarInstructions[id]
    if cellarGuide and active and not ready then
        spot = mapPoint(RIVERGLADES, cellar[1], cellar[2], context)
        spot.npc = L(cellar[3])
    end
    if not active and not spot and not allowNoSpot then return end
    local title = info and info.title or C_QuestLog.GetTitleForQuestID(id)
    if not title or title == "" then title = (river and L(river[2])) or (db and db.GetRaw(id, "name")) end
    if not title or title == "" then title = (observed and observed[5] ~= "" and observed[5]) or "#" .. id end
    local xp, gold = rewards(id, active, context.level)
    local tag = C_QuestLog.GetQuestTagInfo(id)
    local tagID = tag and tag.tagID
    local instance = planning.instanceLabel(id, tagID)
    local group = instance ~= nil or (info and (info.groupSize or 0) > 1)
        or (river and river[6])
        or (observed and observed[4] == 1)
        or tagID == 1 or (questie and questie.IsGroupQuest(id))
    local minutes = 0.35 + (spot and spot.yards / 540 or 10)
    local objectives = not active and planning.questDB.objectives and planning.questDB.objectives[id]
    if not ready then
        local seconds=kills and kills>0 and planning.killSeconds and planning.killSeconds(spot and spot.map or context.map,context.level)
        minutes = minutes + math.max(1.5, (active and left or 11)*.27 + (seconds and kills*(seconds/60-.27) or 0))
        if not active then minutes = minutes + 1 end
        minutes = minutes + planning.questTravel(id, spot, handIn, context, active)
        if group then minutes = minutes + 9 end
        if level > context.level + 2 then minutes = minutes + (level - context.level - 2) * 1.6 end
    end
    return {
        id = id, title = title, level = level, active = active, ready = ready, left = left, total = total, winterMin=festive,
        lines = lines, pending = pending, spot = spot, objectiveSpots = objectiveSpots, supply=supply,
        xp = xp, gold = gold, group = group, instance = instance, minutes = minutes,
        estimateLimited = not active and not handIn and not (objectives and objectives[1] and #objectives[1][5] > 0) or nil,
        cellarGuide = cellarGuide and not ready and L(cellarGuide), cellarRoute = cellarGuide and not ready and cellar or nil,
        fieldGuide = guide and not ready and L(active and guide.active or (not active and guide.start) or nil),
        observedStart = not active and observed and #observed[6] > 0,
        handIn = handIn, upgrade = active and context.includeGear and (questItemReward(id, context.level)
            or planning.rewardUpgrade(id, context.level)) or nil,
    }
end

-- Only a confirmed turn-in counts. Removal also fires on abandon/timeout.
function planning.recordTurnIn(id)
    if type(id)~="number" or id<=0 then return end
    ForeverQuestAdvisorDB=ForeverQuestAdvisorDB or {}
    local db=ForeverQuestAdvisorDB
    db.turnedIn=db.turnedIn or {}
    db.turnedIn[id]=true
    if planning.npcOffers then planning.npcOffers[id]=nil end
end

function planning.forgetQuest(event,id,tracker)
    if type(id)~="number" or id<=0 then return end
    if event=="QUEST_TURNED_IN" then planning.recordTurnIn(id)
    elseif event~="QUEST_REMOVED" then return end
    local function remove(rows)
        if not rows then return end
        for i=#rows,1,-1 do
            if rows[i].id==id then table.remove(rows,i) end
        end
    end
    remove(planning.atlasActiveSnapshot)
    if planning.currentWork and planning.currentWork.id==id then planning.currentWork=nil end
    if planning.guideID==id then planning.guideID=nil end
    if not tracker then return end
    remove(tracker.routeCandidates)
    for _,rows in pairs(tracker.savedTabs or {}) do remove(rows) end
    if tracker.focus and tracker.focus.row.id==id then tracker.focus=nil end
end

local function completeSet()
    local db=ForeverQuestAdvisorDB
    local done=db and db.turnedIn or {}
    if db then
        db.turnedIn=done
        if db.alphaTurnedIn then done[2863]=true end
    end
    if C_QuestLog.GetAllCompletedQuestIDs then
        for _,id in ipairs(C_QuestLog.GetAllCompletedQuestIDs() or {}) do
            id=noSecret(id)
            if type(id)=="number" and id>0 then done[id]=true end
        end
    end
    return done
end

function planning.alreadyDone(id,done)
    done=done or completeSet()
    if done[id] then return true end
    if C_QuestLog.IsQuestFlaggedCompleted and noSecret(C_QuestLog.IsQuestFlaggedCompleted(id)) then
        done[id]=true
        return true
    end
    return false
end

local function loadProviders()
    if LibQuestieDB and provider ~= LibQuestieDB then
        provider = LibQuestieDB
        local support = provider.Support.Get("QuestXP")
        xpDB = support and support.db
        local maps = provider.Support.Get("ZoneDB")
        local private = maps and maps.private
        local function decode(value)
            if type(value) == "table" then return value end
            local chunk = type(value) == "string" and loadstring(value)
            return chunk and chunk() or {}
        end
        if private then
            areaMaps, parentAreas = {}, {}
            for key, value in pairs(decode(private.areaIdToUiMapId)) do areaMaps[key] = value end
            for key, value in pairs(decode(private.areaIdToUiMapIdOverride)) do areaMaps[key] = value end
            for key, value in pairs(decode(private.subZoneToParentZone)) do parentAreas[key] = value end
            for key, value in pairs(decode(private.subZoneToParentZoneOverride)) do parentAreas[key] = value end
        end
    end
    questie = nil
    if QuestieLoader and Questie and Questie.started then
        questie = QuestieLoader:ImportModule("QuestieDB")
    end
end

function planning.matchesCharacter(id, context)
    local q = provider and provider.Quest
    local observed = planning.questDB.quests[id]
    if observed and observed[3] ~= 0 and bit.band(observed[3], context.raceMask) == 0 then return false end
    if not q or not q.Exists(id) then return observed ~= nil end
    local races, classes = q.requiredRaces(id) or 0, q.requiredClasses(id) or 0
    return (races == 0 or bit.band(races, context.raceMask) ~= 0)
        and (classes == 0 or bit.band(classes, context.classMask) ~= 0)
end

local function available(id, active, done, context)
    if active[id] or planning.alreadyDone(id,done) then return false end
    if context.liveOffers and context.liveOffers[id] then return true end
    if planning.winter[id] then return false end
    if addon.Events and addon.Events.check and addon.Events.check({id=id}) then return false end
    local guide = planning.questGuides[id]
    for _, step in ipairs(guide and guide.requires or {}) do
        if not done[step] then return false end
    end
    local q = provider and provider.Quest
    if not q or not q.Exists(id) then
        local row, previous = planning.questDB.quests[id], planning.previous[id]
        if not row or row[2] > context.level or row[8] ~= 0 or not planning.matchesCharacter(id, context) then return false end
        if previous == false or (previous and not done[previous]) then return false end
        local reward = questRewards[id]
        local nextID = reward and reward[4]
        if active[nextID] or done[nextID] then return false end
        return planning.observedPoint(row[6], context) ~= nil, true
    end
    local minimum, maximum = q.requiredLevel(id) or 0, q.requiredMaxLevel(id)
    if minimum > context.level or (maximum and maximum > 0 and maximum < context.level)
        or not planning.matchesCharacter(id, context) then return false end
    if questie then return questie.IsDoable(id) end
    if bit.band(q.specialFlags(id) or 0, 2) ~= 0 or q.requiredSkill(id) or q.requiredRanks(id) or q.requiredSpecialization(id)
        or q.requiredMinRep(id) or q.requiredMaxRep(id) then return false end
    local parent, blocked = q.parentQuest(id), q.disabledByQuest(id)
    local ending, enabling = q.availableUntilCompleted(id), q.availableStartingWith(id)
    local nextID, breadcrumb = q.nextQuestInChain(id), q.breadcrumbForQuestId(id)
    if parent and parent ~= 0 and not active[parent] then return false end
    if active[blocked] or done[ending] or active[nextID] or done[nextID] or active[breadcrumb] or done[breadcrumb] then return false end
    if enabling and enabling ~= 0 and not active[enabling] and not done[enabling] then return false end
    for _, step in ipairs(q.preQuestGroup(id) or {}) do
        if not done[step] then return false end
    end
    for _, step in ipairs(q.exclusiveTo(id) or {}) do
        if active[step] or done[step] then return false end
    end
    for _, step in ipairs(q.breadcrumbs(id) or {}) do if active[step] then return false end end
    local requiresSpell = q.requiredSpell(id) or 0
    if requiresSpell ~= 0 then
        local known = C_SpellBook.IsSpellKnown(math.abs(requiresSpell))
        if (requiresSpell > 0) ~= (not not known) then return false end
    end
    local alternatives = q.preQuestSingle(id)
    if not alternatives or #alternatives == 0 then return true end
    for _, step in ipairs(alternatives) do
        if (step > 0 and done[step]) or (step < 0 and active[-step]) then return true end
    end
    return false
end

local function nextRingStage(active, done)
    if done[95063] then return end
    local currentStage, completedStage = 0, 0
    for i, id in ipairs(ringSteps) do
        if active[id] then currentStage = i end
        if done[id] then completedStage = i end
    end
    local stage = currentStage > completedStage and currentStage or completedStage + 1
    -- Both Clugfist errands are required even if one of them was turned in first.
    if stage <= 9 and (done[95424] or done[95425]) then
        if not done[95424] then stage = 7 elseif not done[95425] then stage = 8 end
    end
    return ringSteps[stage], stage
end

local function addGearRoutes(rows, active, context)
    if context.level < 36 or UnitFactionGroup("player") ~= "Horde" then return end
    local done = completeSet()
    local id, stage = nextRingStage(active, done)
    if not id then return end
    local gear = gearUpgrade(275043, context.level)
    if not gear then return end
    local row = makeQuest(id, active[id], context)
    if not row then return end
    for i = #rows, 1, -1 do if rows[i].id == id then table.remove(rows, i) end end
    row.upgrade = gear
    row.minutes = row.minutes + math.max(3, (#ringSteps - stage) * 2)
    row.note = (L("Кольцо за финал цепочки. Этап %d/%d. На бои арены нужна группа.")):format(stage, #ringSteps)
    if not done[94669] then row.note = row.note .. " " .. L("Вход: %s."):format(rewardCoins(10000)) end
    rows[#rows + 1] = row
end

local function activeRows(context, gearOnly)
    local rows, active = {}, {}
    local count, total = C_QuestLog.GetNumQuestLogEntries()
    local section
    for index = 1, count do
        local info = C_QuestLog.GetInfo(index)
        if info and info.isHeader then
            section = info.title
        elseif info and info.questID and info.questID > 0 then
            active[info.questID] = info
            local row = makeQuest(info.questID, info, context)
            row.section = section
            row.failed=C_QuestLog.IsFailed and noSecret(C_QuestLog.IsFailed(row.id)) or false
            if row.failed then
                row.ready,row.spot,row.handIn,row.objectiveSpots=false,nil,nil,nil
            end
            if addon.Events and addon.Events.filter then addon.Events.filter(row,context,mapPoint) end
            if not gearOnly or row.upgrade then rows[#rows + 1] = row end
        end
    end
    return rows, active, total
end

function planning.rankMarket(rows, level)
    local value, future, current = nil, {}, {}
    for _, row in ipairs(rows) do
        row.future = row.level > level
        row.projected=nil
        row.uncertain=(row.metrics and row.metrics.special) or (row.oldMetrics and row.oldMetrics.special)
        if addon and addon.Damage and row.oldMetrics and not row.future then
            local role=playerRole()
            local delta,_,partial=addon.Damage.predict(row.metrics,row.oldMetrics)
            if delta and role~="healer" and role~="tank" and not partial then
                row.projected=delta
            end
        end
        row.bestNow,row.bestValue,row.waitFor,row.goal=nil,nil,nil,nil
        local group = row.future and future or current
        local old = group[row.slotKey]
        if not row.uncertain and not row.tradeoff and (not old or row.gain > old.gain or (row.gain == old.gain and row.level < old.level)) then
            group[row.slotKey] = row
        end
        if not row.future and not row.uncertain and not row.tradeoff and (row.projected or 0)>=0 and row.affordable and (not value or row.gain / row.price > value.gain / value.price) then value = row end
    end
    for _, row in ipairs(rows) do
        local target, now = future[row.slotKey], current[row.slotKey]
        if target and target.gain > (now and now.gain or 0) + 0.3 then
            if row == target then row.goal = true
            elseif not row.future then row.waitFor = target end
        end
    end
    table.sort(rows, function(a, b)
        if a.future ~= b.future then return not a.future end
        if (not not a.affordable) ~= (not not b.affordable) then return a.affordable == true end
        if (not not a.tradeoff) ~= (not not b.tradeoff) then return not a.tradeoff end
        if a.future and a.level ~= b.level then return a.level < b.level end
        local da,db=a.projected or 0,b.projected or 0
        if da~=db then return da>db end
        if a.gain ~= b.gain then return a.gain > b.gain end
        if (a.price or math.huge) ~= (b.price or math.huge) then return (a.price or math.huge) < (b.price or math.huge) end
        if a.id == b.id then return tostring(a.marketKey) < tostring(b.marketKey) end
        return a.id < b.id
    end)
    if value then
        if not rows[1].uncertain and not rows[1].tradeoff and (rows[1].projected or 0)>=0 then rows[1].bestNow = true end
        value.bestValue = true
    end
    return rows
end

local function auctionRows(level)
    local api = Auctionator and Auctionator.API and Auctionator.API.v1
    local snapshot = ForeverQuestAdvisorDB and ForeverQuestAdvisorDB.marketSnapshot or {}
    local now = GetServerTime()
    local rows = {}
    market.start(level, planning.marketEligible, gearUpgrade, planning.marketDone)
    if market.pending or market.completed ~= market.revision then return rows end
    for _, cached in ipairs(market.rows) do
        local item, id = {}, cached.id
        for key, v in pairs(cached) do item[key] = v end
        if item then
            local price = api and api.GetAuctionPriceByItemID and api.GetAuctionPriceByItemID(ADDON, id)
            if price and price <= 0 then price = nil end
            local age = api and api.GetAuctionAgeByItemID and api.GetAuctionAgeByItemID(ADDON, id)
            local observed = snapshot[item.marketKey]
            if observed and (item.marketKey ~= id or ForeverQuestAdvisorDB.fullMarketAt or ForeverQuestAdvisorDB.gearScanAt) then price, age = nil, nil end
            local elapsed = observed and type(observed.at) == "number" and math.max(0, now - observed.at)
            local observedAge = elapsed and math.floor(elapsed / 86400)
            if observedAge and type(observed.price) == "number" and observed.price > 0
                and (not price or not age or observedAge < age or (observedAge == age
                    and observed.at > (ForeverQuestAdvisorDB.lastAuctionatorUpdate or now))) then
                price, age, item.priceSeconds = observed.price, observedAge, elapsed
                item.ownPrice = true
            end
            item.price, item.age = price, age
            item.priceFresh = price and (item.ownPrice and elapsed < 86400 or not item.ownPrice and age == 0)
            item.affordable = item.priceFresh and price <= GetMoney() and item.level <= level
            if price then rows[#rows + 1] = item end
        end
    end
    return planning.rankMarket(rows, level)
end

function planning.marketDone()
    local items, usable = auctionRows(UnitLevel("player")), {}
    for _, item in ipairs(items) do if not item.future then usable[#usable+1] = item end end
    planning.snapshots["4/1"], planning.snapshots["6/1"] = items, usable
    if mode == CHARACTER or mode == 4 then render() end
    if panel and panel.filterGear then panel.filterGear() end
end

local function auctionActivity()
    local db = ForeverQuestAdvisorDB or {}
    local visited = db.lastAuctionVisit and date("%d.%m %H:%M", db.lastAuctionVisit) or L("ещё нет записи")
    local updated = db.lastAuctionUpdate and date("%d.%m %H:%M", db.lastAuctionUpdate) or L("ещё нет записи")
    return (L("Визит к аукционисту — %s   •   Обновление цен — %s")):format(visited, updated)
end

function planning.priceAge(row)
    local seconds = row.priceSeconds
    if seconds and seconds < 60 then return L("только что") end
    if seconds and seconds < 3600 then return L("%d мин. назад"):format(math.floor(seconds / 60)) end
    if seconds and seconds < 86400 then return L("%d ч. назад"):format(math.floor(seconds / 3600)) end
    if row.age == 0 then return L("сегодня") end
    if row.age then return L("%d дн. назад"):format(row.age) end
    return L("возраст неизвестен")
end

local function priceCaption(row)
    if not row.price then return L("Цена неизвестна") end
    return rewardCoins(row.price) .. "  •  " .. planning.priceAge(row)
end

local function questScore(q)
    if mode == 2 then return (q.gold or 0) / q.minutes end
    if mode == 3 then return q.upgrade.gain / q.minutes end
    return q.xp / q.minutes
end

local function showPoint(spot)
    if not spot then return end
    if C_Map.CanSetUserWaypointOnMap(spot.map) then
        C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(spot.map, spot.x / 100, spot.y / 100))
        C_SuperTrack.SetSuperTrackedUserWaypoint(true)
    else
        print(("Forever Advisor: %.1f, %.1f"):format(spot.x, spot.y))
    end
end

local drawDetails

local function statusFor(row)
    if row.ready then return L("К сдаче") end
    if row.active then return L("В процессе") end
    return L("Доступно")
end

local priorities = {
    {label = "Сейчас", color = {0.52, 0.94, 0.72}},
    {label = "Отложить", color = {0.98, 0.77, 0.42}},
    {label = "Пропустить", color = {0.61, 0.67, 0.73}},
}

local function rankQuest(row, level)
    local spot = row.spot
    local distance = spot and spot.measured and spot.yards
    local gear = row.itemUpgrade or row.chainReward or row.upgrade
    local rate = distance and math.floor(row.xp / row.minutes) or 0
    local gold = row.gold or 0
    -- Scale XP thresholds to the character's level. Starter quests pay much less.
    local rewardPace = (row.xp + gold * 0.12) / row.minutes
    local levelFactor = math.min(1, math.max(0.1, level / 40))
    local gearValue = gear and gear.gain * 55 or 0
    row.gearRoute = nil
    row.priorityScore = rewardPace + math.min(row.xp, 9000) / 30 + gearValue
    row.xpRate = rate > 0 and rate or nil
    local rank, short, reason
    if row.failed then
        rank,short,reason=3,L("Задание провалено"),L("Проверь журнал перед повторной попыткой.")
    elseif row.waitEvent then
        rank,short,reason=3,row.waitEvent.when,row.waitEvent.short
    elseif not row.ready and row.group then
        rank, short, reason = 2, L("Нужна группа"), L("Задание рассчитано на группу. Возьми его на заход с пати.")
    elseif row.winterMin and not row.ready and (row.active or row.liveOffer) and level>=row.winterMin then
        rank,short,reason=2,L("Зимний Покров"),planning.winterHint(row.id) or L("Праздничное задание доступно ограниченное время.")
    elseif not row.ready and row.level >= level + 4 then
        rank, short, reason = 2, L("Высокий уровень"), L("Задание на четыре уровня или больше выше твоего. Вернись позже.")
    elseif row.chainReward and distance and distance <= 6500 then
        row.gearRoute = true
        rank, short, reason = 1, L("Цепочка на кольцо"), row.chainNote
    elseif row.ready and distance and (distance <= 1800 or rewardPace >= 700) then
        rank, short, reason = 1, distance <= 1800 and L("Сдать рядом") or L("Готово к сдаче"),
            L("Все цели закрыты. Награду можно забрать сразу после дороги.")
    elseif gear and distance and (gear.gain >= 5 or distance <= 2600) then
        rank, short, reason = 1, L("Полезная вещь"), L("Подходящая награда для твоей экипировки: %s."):format(gear.name)
    elseif gear then
        rank, short, reason = 2, L("Есть апгрейд"), L("Задание стоит сохранить ради награды: %s."):format(gear.name)
    elseif row.ready then
        rank, short, reason = 2, L("Сдать по пути"), L("Задание уже выполнено. Забери награду, когда будешь рядом.")
    elseif distance and distance <= 2200 and row.level >= level - 3 and row.xp > 0
        and (row.active or row.liveOffer) then
        rank, short, reason = 1, L("Рядом"), L("Задание подходит по уровню. Цель или место выдачи рядом.")
    elseif distance and not row.estimateLimited and (rewardPace >= 550 * levelFactor or (row.xp >= 4500 and row.minutes <= 11)) then
        if gold > 0 and rate < 550 * levelFactor and row.xp < 4500 then
            rank, short, reason = 1, L("Выгодно по деньгам"), L("Опыт и денежная награда вместе окупают время на выполнение.")
        else
            rank, short, reason = 1, L("Хороший опыт"), L("Награда опытом высокая для предполагаемого времени на дорогу и выполнение.")
        end
    elseif (row.xp > 0 or row.exactXP) and ((distance and not row.estimateLimited and rewardPace < 250 * levelFactor and row.level <= level - 4 and (row.xp < 2500 * levelFactor or row.minutes >= 12))
        or (row.level <= level - 6 and row.xp <= 1600)) and gold < 5000 then
        local record = questRewards[row.id]
        if record and record[4] > 0 then
            rank, short, reason = 2, L("Слабая награда"), L("За этот этап мало опыта для затраченного времени. Делай, если нужно продолжение.")
        else
            rank, short, reason = 3, L("Слабая награда"), L("Для прокачки слабая награда за время. Можно пропустить, если продолжение тебе не нужно.")
        end
    elseif row.estimateLimited then
        rank, short, reason = 2, L("Проверить цель"), L("Награда известна, но пока мало данных о дороге и целях.")
    elseif not distance then
        rank, short, reason = 2, L("Проверить цель"), L("Расстояние до цели неизвестно, темп пока оценить нельзя.")
    elseif row.xp <= 0 then
        rank, short, reason = 2, L("Опыт неизвестен"), L("Для этого задания пока нет подтверждённой награды опытом.")
    elseif distance > 3000 then
        rank, short, reason = 2, L("Далеко ехать"), L("Награда есть, но дорога снижает опыт за минуту. Вернись, когда будешь ближе.")
    elseif (row.left or 0) > 1 then
        rank, short, reason = 2, (L("Осталось %d целей")):format(row.left), L("Сначала возьми задания, которые можно быстрее закончить или сдать.")
    else
        rank, short, reason = 2, L("Есть опыт"), L("Задание принесёт опыт, но зелёные варианты сейчас выгоднее по времени или награде.")
    end
    row.priority, row.priorityShort, row.priorityReason = rank, short, reason
    row.priorityLabel = L(priorities[rank].label)
end

function planning.rateQuest(row, context, offeredUpgrade)
    row.itemUpgrade = offeredUpgrade or (row.active and questItemReward(row.id, context.level))
        or planning.rewardUpgrade(row.id, context.level)
    if row.itemUpgrade and row.itemUpgrade.level > context.level then row.itemUpgrade = nil end
    if context.level >= 36 and context.side == 2 then
        for stage, id in ipairs(ringSteps) do
            if row.id == id then
                local ring = gearUpgrade(275043, context.level)
                if ring then
                    row.chainReward = ring
                    row.chainNote = L("Этап %d из %d. Награда в финале — %s. На бои арены нужна группа.")
                        :format(stage, #ringSteps, ring.name)
                end
                break
            end
        end
    end
    rankQuest(row, context.level)
end

function planning.priorityEvidence(row)
    if not row.spot or not row.spot.measured or row.estimateLimited then return nil end
    local minutes = math.max(1, math.floor(row.minutes + 0.5))
    if row.xpRate then return L("%d мин.  •  %d опыта/мин."):format(minutes, row.xpRate) end
    return L("%d мин."):format(minutes)
end

local function sortPriority(rows)
    table.sort(rows, function(a, b)
        if a.priority ~= b.priority then return a.priority < b.priority end
        if a.gearRoute ~= b.gearRoute then return a.gearRoute == true end
        if (a.ready == true) ~= (b.ready == true) then return a.ready == true end
        if a.priorityScore ~= b.priorityScore then return a.priorityScore > b.priorityScore end
        if a.minutes ~= b.minutes then return a.minutes < b.minutes end
        return a.id < b.id
    end)
end

function planning.localZone(id)
    -- Some clients attach city maps directly to their continent.
    if id == 1454 then return 1411 end
    for _ = 1, 6 do
        local info = C_Map.GetMapInfo(id)
        if not info or not info.mapType or info.mapType < Enum.UIMapType.Zone then return end
        if info.mapType == Enum.UIMapType.Zone then return id end
        if not info.parentMapID or info.parentMapID <= 0 then return end
        id = info.parentMapID
    end
end

function planning.isNearby(spot, context)
    if not spot or not spot.map or not context.map then return false end
    if spot.map == context.map then return true end
    local zone = planning.localZone(context.map)
    if zone and zone == planning.localZone(spot.map) then return true end
    return not not (spot.measured and spot.yards <= 900)
end

planning.acceptedMaps = {}
function planning.isEscort(row)
    if not row.active or row.ready then return false end
    if C_QuestLog.IsFailed and noSecret(C_QuestLog.IsFailed(row.id)) then return false end
    local text = table.concat(row.pending or {}, " ")
    local index = C_QuestLog.GetLogIndexForQuestID(row.id)
    if index and index > 0 and GetQuestLogQuestText then
        local _, objective = GetQuestLogQuestText(index)
        text = text .. " " .. (noSecret(objective) or "")
    end
    text = (text .. " " .. (row.fieldGuide or "")):gsub("[A-Z]", string.lower)
    for _, word in ipairs({"Сопрово", "сопрово", "Сопровож", "сопровож", "Эскортиру", "эскортиру",
        "Проводите ", "проводите ", "Доведите ", "доведите ", "escort ", "escorted", "begleitet ", "eskortiert "}) do
        if text:find(word, 1, true) then return true end
    end
    return false
end

-- Match live progress to the specific unfinished objective, including when
-- its database spawn lies beyond the level-based recommendation cutoff.
function planning.workFocus(rows,ctx,npc,now)
    local counts=planning.workCounts or {}
    local nextCounts,best,bestScore={},nil,0
    local old=planning.currentWork
    for _,q in ipairs(rows) do
        if q.active and not q.ready and not q.failed and not q.waitEvent then
            local seen={}
            nextCounts[q.id]=seen
            for _,p in ipairs(q.objectiveSpots or {}) do
                local index=p.index
                if index and p.map==ctx.map and not p.site and (p.farmGroup or (p.npcID and p.itemGoal)) then
                    seen[index]=p.done
                    local last=counts[q.id] and counts[q.id][index]
                    local progress=last and p.done and p.done>last
                    local match=npc and npc==p.npcID
                    local keep=old and old.id==q.id and old.index==index and old.map==ctx.map
                        and now<old.expires
                    local score=(progress and 4 or 0)+(match and 2 or 0)+(keep and 1 or 0)
                    if score>bestScore then
                        local x,y
                        if ctx.point then x,y=ctx.point:GetXY() end
                        if noSecret(x) and noSecret(y) then
                            local anchor=keep and old
                            if progress or match then
                                anchor={id=q.id,index=index,map=p.map,x=x*100,y=y*100,expires=now+90}
                            end
                            local spot=mapPoint(p.map,anchor.x,anchor.y,ctx)
                            if spot.measured and spot.yards<=120 then
                                for k,v in pairs(p) do if spot[k]==nil then spot[k]=v end end
                                spot.farmRadius=math.max(65,p.farmRadius or 0)
                                spot.working=true
                                bestScore=score
                                best={row=q,spot=spot,anchor=anchor}
                            end
                        end
                    end
                end
            end
        end
    end
    planning.workCounts=nextCounts
    planning.currentWork=best and best.anchor
    return best
end

function planning.observeSpeed(map,c,w,now)
    local prev=planning.walkFix
    planning.walkFix=w and {map=map,c=c,w=w,t=now}
    if not prev or not map or prev.map~=map or prev.c~=c or not w or not ForeverQuestAdvisorDB then return end
    local dt=now-prev.t
    if dt<.5 or dt>2 then return end
    local x,y=w:GetXY()
    local a,b=prev.w:GetXY()
    local speed=math.sqrt((x-a)^2+(y-b)^2)/dt
    if speed<3 or speed>18 then return end
    local db=ForeverQuestAdvisorDB
    db.walkSpeeds=db.walkSpeeds or {}
    db.walkSpeeds[map]=(db.walkSpeeds[map] or speed)*.9+speed*.1
end

function planning.localCosts(ctx)
    local speeds=ForeverQuestAdvisorDB and ForeverQuestAdvisorDB.walkSpeeds
    local speed=60*(speeds and speeds[ctx.map] or 9)
    local flights=addon and addon.LocalFlights and addon.LocalFlights(ctx)
    local cache={}
    local function walk(a,b)
        local d=addon and addon.RouteYards and addon.RouteYards(a,b)
        return d and d/speed or planning.travelMinutes(a,b)
    end
    return function(a,b)
        if not a or not b then return end
        local pairsFrom=cache[a]
        if not pairsFrom then pairsFrom={};cache[a]=pairsFrom end
        if pairsFrom[b] then return unpack(pairsFrom[b]) end
        local cost,choice=walk(a,b)
        if cost and cost>1 and flights and a.map==ctx.map and b.map==ctx.map then
            for _,f in ipairs(flights) do
                local first,last=walk(a,f.from),walk(f.to,b)
                if first and last and first+last+f.minutes+.3<cost then
                    cost,choice=first+last+f.minutes,f
                end
            end
        end
        if cost then pairsFrom[b]={cost,choice} end
        return cost,choice
    end
end

-- Optimize the whole queue, rewarding early XP and a short total trip.
-- Fixed stops retain escort, deadline, pickup and hand-in constraints.
function planning.optimizeLocal(route,start,travel,ctx)
    if not start or #route==0 then return end
    local xp,hubs,at={}, {}, {}
    local totalXP=0
    for _,q in ipairs(route) do
        xp[q]=q.active and (q.xp or 0) or 0
        totalXP=totalXP+xp[q]
        local h=q.ready and q.spot or q.handIn
        if q.active and h and h.x and h.y and h.map==ctx.map then
            local key=("%d/%d"):format(math.floor(h.x+.5),math.floor(h.y+.5))
            at[q]=key
            hubs[key]=h
        end
        local s=q.spot
        local back=not q.ready and at[q] and planning.travelMinutes(s,q.handIn) or 0
        local work=math.max(.35,q.minutes-s.yards/540-back)
        if not q.ready and s.itemGoal and s.need and s.done and s.need>s.done then
            local rate=s.trials and s.trials>=10 and s.drops and s.drops>0 and s.drops/s.trials
            if q.id==2605 and s.npcID==5481 and not rate then rate=1/12 end
            local mine=s.lootKey and ForeverQuestAdvisorDB and ForeverQuestAdvisorDB.lootCounts
            local sample=mine and mine[s.lootKey]
            if sample and sample[2]>=5 then
                -- Shrink sparse personal results toward the reference; zero hits
                -- must never imply an infinite or zero completion time.
                if rate then rate=(sample[1]+12*rate)/(sample[2]+12)
                elseif sample[1]>0 then rate=sample[1]/sample[2] end
            end
            if rate then
                local sec=planning.killSeconds and planning.killSeconds(s.map,ctx.level) or 16.2
                work=math.max(work,(s.need-s.done)*sec/(60*rate))
            end
        end
        q.workMinutes=work
    end
    local function score(save)
        local last,elapsed,weighted=start,0,0
        local pending,order={},{}
        for i,q in ipairs(route) do
            local t,flight=travel(last,q.spot)
            t=t or q.spot.yards/540
            elapsed=elapsed+t+q.workMinutes
            local hub=at[q]
            if hub and not q.ready then
                if not pending[hub] then order[#order+1]=hub end
                pending[hub]=(pending[hub] or 0)+xp[q]
            else
                weighted=weighted+elapsed*(xp[q]+(pending[hub] or 0))
                if hub then pending[hub]=nil end
            end
            if save then
                q.routeStep,q.legMinutes,q.etaMinutes,q.localFlight=i,t,elapsed,flight
                local back=hub and not q.ready and travel(q.spot,hubs[hub]) or 0
                q.routeRate=q.active and math.floor(xp[q]/(t+q.workMinutes+back)+.5) or nil
            end
            last=q.spot
        end
        -- Collect outstanding rewards together, counting a shared return once.
        for i=#order,1,-1 do
            local k=order[i]
            if pending[k] then
                elapsed=elapsed+(travel(last,hubs[k]) or 0)+.15
                weighted=weighted+elapsed*pending[k]
                last,pending[k]=hubs[k],nil
            end
        end
        if save and elapsed>0 then route[1].planRate=math.floor(totalXP/elapsed+.5) end
        return elapsed+weighted/math.max(totalXP,1)
    end
    local function movable(q)
        return q.active and not q.ready and not q.escort and not q.event and not q.supply
            and not q.followUp and not q.group and not q.spot.working and q.level<ctx.level+4
            and not (q.id==planning.guideID and (q.spot.site or
                (q.spot.measured and q.spot.yards<=(q.spot.farmRadius or 75)+45)))
    end
    if totalXP>0 then
        local best=score()
        for pass=1,3 do
            local changed=false
            for i=1,#route-1 do
                if movable(route[i]) then
                    for j=i+1,math.min(i+5,#route) do
                        if not movable(route[j]) then break end
                        route[i],route[j]=route[j],route[i]
                        local value=score()
                        if value+.08<best then best,changed=value,true
                        else route[i],route[j]=route[j],route[i] end
                    end
                end
            end
            if not changed then break end
        end
    end
    score(true)
end

function planning.localQuests(rows, context, guide)
    local candidates, route = {}, {}
    for _, row in ipairs(rows) do
        local spot = row.spot
        if not row.failed and not row.waitEvent and (row.active or (guide and row.liveOffer)) and spot and spot.map and spot.x and spot.y then
            local current = mapPoint(spot.map, spot.x, spot.y, context)
            local difficult = not row.ready and (row.level >= context.level + 4
                or (row.group and not (IsInGroup and IsInGroup())))
            if planning.isNearby(current, context)
                and (not guide or not row.instance or row.ready or (IsInGroup and IsInGroup()))
                and (not guide or row.escort or not difficult
                or (current.measured and current.yards <= 135)) then
                local candidate = {}
                for key, value in pairs(row) do candidate[key] = value end
                current.npc, current.npcID, current.approximate = spot.npc, spot.npcID, spot.approximate
                current.lootKey, current.lootRate, current.lootItem = spot.lootKey, spot.lootRate, spot.lootItem
                current.drops,current.trials=spot.drops,spot.trials
                current.done,current.need=spot.done,spot.need
                current.farmRadius,current.farmItem,current.farmGroup=spot.farmRadius,spot.farmItem,spot.farmGroup
                current.searchOnly=spot.searchOnly
                current.site,current.index,current.objectID=spot.site,spot.index,spot.objectID
                current.itemGoal = spot.itemGoal
                current.objective = spot.objective
                candidate.spot = current
                candidate.minutes = math.max(0.35, row.minutes + (current.yards - spot.yards) / 540)
                rankQuest(candidate, context.level)
                candidates[#candidates + 1] = candidate
            end
        end
    end
    local travel=guide and planning.localCosts(context) or planning.travelMinutes
    local start = context.point
    local last
    if start then
        local x, y = start:GetXY()
        last = {map = context.map, x = x * 100, y = y * 100, world = context.world, continent = context.continent}
    end
    local origin=last
    local function tier(row)
        if not guide then return 0 end
        if row.escort then return 0 end
        if row.event and (row.ready or (row.level<=context.level+3
            and (not row.group or (IsInGroup and IsInGroup())))) then return 1 end
        return 2
    end
    -- Compare stopping for a hand-in against continuing to the next
    -- feasible objective. Re-evaluate from each planned stop.
    local full=guide and C_QuestLog and C_QuestLog.IsQuestLogFull and C_QuestLog.IsQuestLogFull()
    while #candidates > 0 do
        local work,workCost
        if guide and last and not full then
            for _,q in ipairs(candidates) do
                if q.active and not q.ready and tier(q)==2 and q.level<context.level+4
                    and not q.supply and (not q.group or (IsInGroup and IsInGroup())) then
                    local d=travel(last,q.spot)
                    if d and (not workCost or d<workCost or (d==workCost and q.id<work.id)) then
                        work,workCost=q,d
                    end
                end
            end
        end
        local bestIndex, best, bestCost
        for i, row in ipairs(candidates) do
            local leg = last and travel(last, row.spot)
            local cost = leg or row.spot.yards / 540
            if not row.ready and cost > 0.25 and (row.level >= context.level + 4
                or (row.group and not (IsInGroup and IsInGroup()))) then
                cost = cost + 4
            end
            if not row.active and not row.followUp then
                -- Take offers while passing their NPC. Avoid detours during an objective.
                cost = cost + (cost <= 0.08 and 0 or 0.35)
            end
            if work and row.ready and tier(row)==2 and leg and leg>.13 and leg<=workCost
                and workCost<=math.max(2.5,leg+1) then
                local onward=travel(row.spot,work.spot)
                local hub=work.handIn and planning.travelMinutes(row.spot,work.handIn)
                local extra=onward and leg+onward-workCost
                if extra and extra>(hub and hub<.30 and .06 or .16) then
                    cost=workCost+extra
                    if #route==0 then row.laterTurnIn=true end
                end
            end
            if row.ready and cost < 0.08 then cost = cost - 0.1 end
            if row.followUp and cost < 0.15 then cost = cost - 0.08 end
            if guide and row.escort then
                cost = row.id == planning.guideID and -101 or -100
            end
            if guide and #route==0 and row.id==planning.guideID and planning.followGuide and not row.ready then
                if row.spot.site or (row.spot.measured and row.spot.yards<=120) then cost=-1
                else cost=cost-.12 end
            end
            if guide and #route==0 and row.id==planning.guideID and row.spot.farmRadius
                and row.spot.measured and row.spot.yards<=row.spot.farmRadius+45 then cost=-1 end
            local order=tier(row)
            local bestOrder=best and tier(best)
            local deadline=order==1 and row.event.left or 0
            local bestDeadline=bestOrder==1 and best.event.left or 0
            if not best or order<bestOrder or (order==bestOrder and
                (deadline<bestDeadline or (deadline==bestDeadline and
                (cost<bestCost or (cost==bestCost and (row.priorityScore>best.priorityScore
                or (row.priorityScore==best.priorityScore and row.id<best.id))))))) then
                bestIndex, best, bestCost = i, row, cost
            end
        end
        table.remove(candidates, bestIndex)
        best.routeStep = #route + 1
        route[#route + 1] = best
        last = best.spot
    end
    if guide then
        planning.optimizeLocal(route,origin,travel,context)
        for _,row in ipairs(rows) do
            -- Keep accepted seasonal tasks visible even without a navigable objective.
            if not row.failed and not row.waitEvent and ((row.active and (row.event or row.winterMin) and not row.spot and not row.escort)
                or (row.supply and (row.supply.treats or auctionOpen or planning.isNearby(row.handIn,context)
                or (not row.handIn and planning.acceptedMaps[row.id]==context.map)))) then
                local copy={}
                for k,v in pairs(row) do copy[k]=v end
                local at=#route+1
                if copy.event then
                    for i,step in ipairs(route) do
                        if not step.escort and (not step.event or step.event.left>copy.event.left) then at=i; break end
                    end
                end
                table.insert(route,at,copy)
                for i=at,#route do route[i].routeStep=i end
            end
        end
    end
    if guide and context.map and not (route[1] and route[1].escort) then
        for _, row in ipairs(rows) do
            if not row.failed and not row.waitEvent and row.escort and not row.spot and planning.acceptedMaps[row.id] == context.map then
                local copy = {}
                for k, v in pairs(row) do copy[k] = v end
                table.insert(route, 1, copy)
                for i, step in ipairs(route) do step.routeStep = i end
                break
            end
        end
    end
    return route
end

function planning.routeAction(row)
    if row.waitEvent then return row.waitEvent.short end
    if not row.routeStep then return end
    if row.supply and row.supply.treats then
        return L("Печенье %d/5   Молоко %d/1"):format(row.supply.cookies,row.supply.milk)
    end
    if row.supply then return L(row.supply[2]).."  "..(row.total-row.left).."/"..row.total end
    if row.escort then return L("Сопровождение") end
    if not row.spot and (row.event or row.winterMin) then return row.ready and L("Сдать") or (row.pending and row.pending[1]) or L("Описание") end
    local action = L(row.laterTurnIn and row.routeStep>1 and "Сдать позже" or row.ready and "Сдать" or (row.active and "Выполнить" or "Взять"))
    local distance = row.spot.measured and math.floor(row.spot.yards * 0.9144 + 0.5)
    local objective = row.spot.objective or (row.pending and row.pending[1])
    local progress = objective and objective:match("%d+%s*/%s*%d+")
    if row.group and not row.ready then action = L("Нужна группа") end
    if progress and not row.ready then action = action .. " " .. progress end
    if not distance then return action end
    return action .. "  " .. (distance < 20 and L("У цели") or L("%d м"):format(distance))
end

planning.snapshots = {}
planning.slotNames={[1]="Голова",[2]="Шея",[3]="Плечи",[5]="Грудь",[6]="Пояс",[7]="Ноги",[8]="Ступни",[9]="Запястья",[10]="Кисти рук",[11]="Кольцо",[13]="Аксессуар",[15]="Плащ",[16]="Оружие",[17]="Левая рука",[18]="Дальний бой"}
function planning.slotLabel(item)
    return L(planning.slotNames[slots[item.equip][1]] or "Все")
end

function planning.fit(f,width,lines)
    if not f or not f.GetFont or not f.GetUnboundedStringWidth then return end
    local path,size,flags=f:GetFont()
    if not path or not size then return end
    local original=f.fqaFontSize or size
    f.fqaFontSize=original
    local value=f:GetText() or ""
    local key=tostring(value).."/"..width.."/"..(lines or 1)
    if f.fqaFit==key then return end
    f.fqaFit=key
    if size~=original then f:SetFont(path,original,flags) end
    local needed=f:GetUnboundedStringWidth()
    if needed and needed>width then
        local floorSize=math.min(10,original)
        if lines then
            f:SetWordWrap(true)
            local target=original
            while f.IsTruncated and f:IsTruncated() and target>floorSize do
                target=target-1
                f:SetFont(path,target,flags)
            end
        else
            f:SetFont(path,math.max(floorSize,math.floor(original*(width-2)/needed)),flags)
        end
    end
end

local function draw(rows, note)
    if not InCombatLockdown() then
        planning.snapshots[mode .. "/" .. (planning.scope[mode] or 1)] = rows
    end
    if mode==4 and planning.slotFilter then
        local filtered={}
        for _,item in ipairs(rows) do
            if slots[item.equip][1]==planning.slotFilter then filtered[#filtered+1]=item end
        end
        rows=filtered
    end
    displayed = rows
    local pages = math.max(1, math.ceil(#rows / ROW_COUNT))
    page = math.max(1, math.min(page, pages))
    panel.status:SetText(note)
    planning.fit(panel.status,panel.status:GetWidth())
    panel.pageNumber:SetText(("%d / %d"):format(page, pages))
    panel.previous:SetEnabled(page > 1)
    panel.next:SetEnabled(page < pages)
    for i, tab in ipairs(panel.tabs) do
        local mode = mode==4 and 3 or mode
        tab.fill:SetColorTexture(i == mode and 0.38 or 0.17, i == mode and 0.24 or 0.105,
            i == mode and 0.12 or 0.065, 1)
        tab.label:SetTextColor(i == mode and 1 or 0.93, i == mode and 0.86 or 0.77, i == mode and 0.57 or 0.55)
        tab.edge:SetShown(i == mode)
    end
    local selection
    for i, button in ipairs(panel.rows) do
        local row = rows[(page - 1) * ROW_COUNT + i]
        button.data = row
        button:SetShown(row ~= nil)
        button.rewardBox:Hide()
        local gear=row and ((mode==4 or mode==CHARACTER) and row or mode==3 and row.upgrade)
        local offset=gear and 45 or 10
        button.art:SetShown(not not gear)
        if gear then button.art:SetTexture(gear.icon or select(5,C_Item.GetItemInfoInstant(gear.id)) or 134400) end
        button.title:SetPoint("TOPLEFT",offset,-4)
        button.title:SetWidth(335-offset)
        if button.hasGear~=not not gear then
            button.hasGear=not not gear
            button.title:SetFontObject(gear and GameFontNormal or GameFontHighlight)
            button.title.fqaFit,button.title.fqaFontSize=nil,nil
        end
        button.detail:SetPoint("TOPLEFT",offset,-21)
        if row and (row.marketKey or row.id) == selectedID then selection = row end
        if row and (mode == 4 or mode == CHARACTER) then
            button.title:SetText(row.name)
            local price = row.price and rewardCoins(row.price) or L("нет цены")
            button.detail:SetWidth(170)
            button.detail:SetTextColor(0.69, 0.79, 0.87)
            button.detail:SetText(L("ур. %d"):format(row.level) .. ("  |cff77efb4+%.1f|r  "):format(row.gain) .. planning.slotLabel(row))
            button.rewardBox.amount:SetText(price)
            button.rewardBox:Show()
            button.rail:SetColorTexture(0.9, 0.70, 0.39, 1)
        elseif row then
            if not row.category then rankQuest(row, UnitLevel("player")) end
            local priority = priorities[row.priority]
            local map = row.spot and C_Map.GetMapInfo(row.spot.map)
            local where = mode == JOURNAL and row.section or (map and map.name) or L("Без метки")
            local reward = questRewardCaption(row, 10)
            button.title:SetText(row.category == "zone" and row.title
                or (row.routeStep and ("%d. [%d] %s"):format(row.routeStep, row.level, row.title) or ("[%d] %s"):format(row.level, row.title)))
            button.detail:SetWidth((reward == "" and 325 or 217)-offset)
            button.detail:SetTextColor(unpack(priority.color))
            button.detail:SetText(row.category == "zone" and row.summary
                or (planning.routeAction(row) or ((row.summary or row.priorityShort) .. "  •  |cff9aaebb" .. where .. "|r")))
            button.rewardBox.amount:SetText(reward)
            button.rewardBox:SetShown(reward ~= "")
            button.rail:SetColorTexture(priority.color[1], priority.color[2], priority.color[3], 1)
        end
        if row then
            planning.fit(button.title,button.title:GetWidth())
            planning.fit(button.detail,button.detail:GetWidth())
        end
    end
    selection = selection or rows[(page - 1) * ROW_COUNT + 1]
    drawDetails(selection)
end

local function sortQuests(rows, note)
    table.sort(rows, function(a, b)
        local aa, bb = questScore(a), questScore(b)
        if aa == bb then return a.minutes < b.minutes end
        return aa > bb
    end)
    draw(rows, note)
end

local function questContext(includeGear)
    local map, continent, world, point = playerLocation()
    local _, _, classID = UnitClass("player")
    local _, _, raceID = UnitRace("player")
    local raceMasks = provider and provider.Enum.raceMaskById
    local faction = UnitFactionGroup("player")
    return {
        map = map, continent = continent, world = world, point = point, level = UnitLevel("player"), includeGear = includeGear,
        raceMask = raceMasks and raceMasks[raceID] or (raceID and 2 ^ (raceID - 1) or 0),
        side = faction == "Alliance" and 1 or (faction == "Horde" and 2 or 0),
        classMask = classID and 2 ^ (classID - 1) or 0,
    }
end

-- Only explicit NPC offers count as available. Never infer pickup from a generic minimap icon.
planning.npcOffers = {}
-- Nearby starts are hints only. Keep them out of automatic routes and confirmed pins.
function planning.nearbyHints(context,active,done)
    if not context.map or not context.world then return {} end
    if not planning.startsByMap then
        local index={}
        for id,q in pairs(planning.questDB.quests) do
            for _,giver in ipairs(q[6]) do
                local entity=planning.questDB.entities[giver]
                if entity then
                    for _,point in ipairs(entity[2]) do
                        index[point[1]]=index[point[1]] or {}
                        index[point[1]][id]=q
                    end
                end
            end
        end
        planning.startsByMap=index
    end
    local hints={}
    for id,q in pairs(planning.startsByMap[context.map] or {}) do
        if not active[id] and not done[id] and q[2]<=context.level then
            local spot=planning.observedPoint(q[6],context)
            if spot and spot.measured and spot.map==context.map and spot.yards<=200
                and available(id,active,done,context) then
                local row=makeQuest(id,nil,context,true)
                if row then
                    row.spot,row.observedStart,row.nearbyHint=spot,true,true
                    rankQuest(row,context.level)
                    hints[#hints+1]=row
                end
            end
        end
    end
    -- Pick up the hive quests before leaving Camp Mojache for Zukk'ash resin.
    local function sameArea(id) return active[82084] and (id==7730 or id==7731) or false end
    table.sort(hints,function(a,b)
        if sameArea(a.id)~=sameArea(b.id) then return sameArea(a.id) end
        local da,db=math.abs(context.level-a.level),math.abs(context.level-b.level)
        if da~=db then return da<db end
        if a.spot.yards==b.spot.yards then return a.id<b.id end
        return a.spot.yards<b.spot.yards
    end)
    return hints
end

function planning.captureOffers(event)
    local map, _, _, pos = playerLocation()
    if not map or not pos then return end
    local x,y = pos:GetXY()
    if not x or not y or x<=0 or y<=0 then return end
    planning.lastNpcTalk=GetTime()
    local guid = noSecret(UnitGUID("npc"))
    local name = noSecret(UnitName("npc"))
    local cache = planning.npcOffers
    local function remember(id, title, level)
        id = noSecret(id)
        if type(id) ~= "number" or id <= 0 then return end
        local old = cache[id]
        cache[id] = {map=map,x=x*100,y=y*100,guid=guid,npc=name,at=GetTime(),
            title=noSecret(title) or (old and old.title),level=noSecret(level) or (old and old.level)}
    end
    if event == "QUEST_DETAIL" then
        remember(GetQuestID and GetQuestID(),GetTitleText and GetTitleText())
        return
    end
    if guid then
        for id, offer in pairs(cache) do if offer.guid == guid then cache[id]=nil end end
    end
    if event == "GOSSIP_SHOW" and C_GossipInfo and C_GossipInfo.GetAvailableQuests then
        for _,q in ipairs(C_GossipInfo.GetAvailableQuests() or {}) do remember(q.questID,q.title,q.questLevel) end
    elseif event == "QUEST_GREETING" and GetNumAvailableQuests and GetAvailableQuestInfo then
        for i=1,GetNumAvailableQuests() do
            local _,_,_,_,id = GetAvailableQuestInfo(i)
            remember(id,GetAvailableTitle and GetAvailableTitle(i),GetAvailableLevel and GetAvailableLevel(i))
        end
    end
end

function planning.mapQuestPins(map, context, completed)
    local offers, progress = {}, {}
    if not map then return offers, progress end
    local function add(info, isOffer)
        local id, x, y = noSecret(info.questID), noSecret(info.x), noSecret(info.y)
        if type(id) ~= "number" or id <= 0 or type(x) ~= "number" or type(y) ~= "number"
            or x <= 0 or x > 1 or y <= 0 or y > 1 then return end
        local point = mapPoint(map, x * 100, y * 100, context)
        if isOffer then offers[id] = point
        else point.approximate = true; progress[id] = point end
    end
    if C_QuestLog.GetQuestsOnMap then
        for _, pin in ipairs(C_QuestLog.GetQuestsOnMap(map) or {}) do
            add(pin, noSecret(pin.isQuestStart) == true)
        end
    end
    if C_QuestLine and C_QuestLine.GetAvailableQuestLines then
        for _, offer in ipairs(C_QuestLine.GetAvailableQuestLines(map) or {}) do
            if not noSecret(offer.isHidden) then add(offer, true) end
        end
    end
    for id, offer in pairs(planning.npcOffers) do
        if GetTime()-offer.at > 180 then
            planning.npcOffers[id]=nil
        elseif offer.map == map then
            local point = offers[id] or mapPoint(map,offer.x,offer.y,context)
            point.dialog, point.npc = offer, offer.npc
            offers[id]=point
        end
    end
    if addon.Events and addon.Events.check then
        for id in pairs(offers) do
            if addon.Events.check({id=id,winterMin=planning.winter[id],offerMap=map}) then offers[id]=nil end
        end
    end
    if next(offers) then
        local done=completed or completeSet()
        for id in pairs(offers) do
            if planning.alreadyDone(id,done) then offers[id]=nil end
        end
    end
    return offers, progress
end

function planning.applyLiveOffer(row, spot, context)
    if row.minutes then
        local previous = row.spot
        row.minutes = row.minutes - (previous and previous.yards / 540 or 10)
            - planning.questTravel(row.id, previous, row.handIn, context, false)
            + spot.yards / 540 + planning.questTravel(row.id, spot, row.handIn, context, false)
    end
    if row.spot and row.spot.map == spot.map and math.abs(row.spot.x - spot.x) < 1 and math.abs(row.spot.y - spot.y) < 1 then
        spot.npc, spot.npcID = row.spot.npc, row.spot.npcID
    end
    if spot.dialog then
        local offer = spot.dialog
        if offer.title and offer.title ~= "" then row.title = offer.title end
        if not row.winterMin and type(offer.level) == "number" and offer.level > 0 then row.level=offer.level end
        spot.npc = offer.npc or spot.npc
    end
    row.spot, row.liveOffer = spot, true
    return row
end

local function scanNearby(context, active, isCurrent, finished, scope)
    local done, ids, seen = completeSet(), {}, {}
    local offers = planning.mapQuestPins(context.map, context, done)
    if provider and areaMaps then
        for _, id in ipairs(provider.Quest.GetAllIds()) do ids[#ids + 1], seen[id] = id, true end
    end
    for id, row in pairs(planning.questDB.quests) do
        if not seen[id] and #row[6] > 0 then ids[#ids + 1], seen[id] = id, true end
    end
    for id in pairs(offers) do if not seen[id] then ids[#ids + 1] = id end end
    local index, found, level = 1, {}, context.level
    local function scan()
        if not isCurrent() or InCombatLockdown() then return end
        local last = math.min(index + 149, #ids)
        for i = index, last do
            local id = ids[i]
            local base = xpDB and xpDB[id]
            local record = questRewards[id]
            local observed = planning.questDB.quests[id]
            local offered = offers[id] and not active[id] and not done[id] and offers[id]
            local questLevel = (observed and observed[1]) or (base and base[1]) or (offered and level)
            if offered and planning.winter then questLevel=planning.winterLevel(id,questLevel,level) end
            local relevant = scope == "gold" and record and record[3] > 0
                or scope ~= "gold" and (offered or (base and base[2] > 0) or (observed and #observed[6] > 0))
            if relevant and questLevel and questLevel >= level - (scope == "gold" and 8 or 5)
                and questLevel <= level + 3 then
                local eligible, observedOnly
                if offered then eligible = true else eligible, observedOnly = available(id, active, done, context) end
                local row = eligible and makeQuest(id, nil, context, offered)
                if row and offered then planning.applyLiveOffer(row, offered, context) end
                if row and not (scope == "world" and observedOnly) then
                    if observedOnly then row.note = L("Точка выдачи из базы. Игра пока не показала задание для твоего персонажа.") end
                    found[#found + 1] = row
                end
            end
        end
        index = last + 1
        if index <= #ids then
            C_Timer.After(0, scan)
        else
            finished(found)
        end
    end
    scan()
end

function planning.zoneRoutes(rows, context)
    local byMap, routes = {}, {}
    for _, row in ipairs(rows) do
        if row.spot and (row.ready or (not row.group and row.level <= context.level + 3
            and (row.event or row.xp > 0 or (row.gold or 0) > 0 or row.observedStart or row.liveOffer))) then
            local map = C_Map.GetMapInfo(row.spot.map)
            for _ = 1, 5 do
                if not map or map.mapType == Enum.UIMapType.Zone or not map.parentMapID then break end
                map = C_Map.GetMapInfo(map.parentMapID)
            end
            if map and map.mapType == Enum.UIMapType.Zone then
                local list = byMap[map.mapID] or {}
                byMap[map.mapID] = list
                list[#list + 1] = row
            end
        end
    end
    for mapID, list in pairs(byMap) do
        local ordered, used = {}, {}
        local xp, gold, duration, ready, gearValue = 0, 0, 0, 0, 0
        local upgrade
        local last
        for step = 1, math.min(6, #list) do
            local best, bestCost, bestScore
            for i, row in ipairs(list) do
                if not used[i] then
                    local spot = row.spot
                    local travel = spot.yards / 540
                    local cost = math.max(0.35, row.minutes - travel)
                        + (last and (planning.travelMinutes(last, spot) or 8) or travel)
                    local score = (row.xp + (row.gold or 0) * 0.06 + (row.ready and 800 or 0)
                        + (row.upgrade and math.min(row.upgrade.gain * 120, 4500) or 0)) / cost
                    if not best or score > bestScore or (score == bestScore and row.id < list[best].id) then
                        best, bestCost, bestScore = i, cost, score
                    end
                end
            end
            local row = list[best]
            used[best], last = true, row.handIn or row.spot
            xp, gold, duration = xp + row.xp, gold + (row.gold or 0), duration + bestCost
            if row.upgrade and (not upgrade or row.upgrade.gain > upgrade.gain) then upgrade = row.upgrade end
            if row.upgrade then gearValue = gearValue + math.min(row.upgrade.gain * 120, 4500) end
            if row.ready then ready = ready + 1 end
            local action = row.ready and "Сдать" or (row.active and "В работе" or "Взять")
            ordered[step] = ("%d. %s — %s"):format(step, L(action), row.title)
            if step == 1 then ordered.first = row end
        end
        local zone = C_Map.GetMapInfo(mapID)
        local first = ordered.first
        local leg = planning.travelLeg(context, mapID)
        routes[#routes + 1] = {
            id = -mapID, category = "zone", title = zone.name, level = context.level, spot = first.spot,
            xp = xp, gold = gold, minutes = duration, routeQuest = first, lines = ordered, priority = 1,
            nearby = planning.isNearby(first.spot, context),
            upgrade = upgrade, score = (xp + gold * 0.06 + gearValue) / duration,
            summary = L("Шагов %d  •  К сдаче %d"):format(#ordered, ready),
            leg = leg,
            note = leg and (leg.action .. "  " .. leg.coords .. "\n" .. leg.nextStep) or L("Метка ведёт к первому шагу. Маршрут обновится после выполнения заданий."),
        }
    end
    table.sort(routes, function(a, b)
        if a.nearby ~= b.nearby then return a.nearby end
        if a.score == b.score then return a.id > b.id end
        return a.score > b.score
    end)
    return routes
end

function planning.farms(context)
    local rows, curated = {}, {}
    local role = playerRole()
    local function add(id, map, x, y, minimum, maximum, title, material, npc, warning, side, observed)
        if (not side or bit.band(side, context.side) ~= 0)
            and context.level >= minimum - 2 and context.level <= maximum + 5 then
            local key = ("%d:%d"):format(map, npc)
            if observed and curated[key] then return end
            if not observed then curated[key] = true end
            local spot = mapPoint(map, x, y, context)
            spot.npcID = npc
            local zone = C_Map.GetMapInfo(map)
            local loot = C_Item.GetItemNameByID and C_Item.GetItemNameByID(material)
            if not loot then loot = readItem(material) end
            rows[#rows + 1] = {
                id = id, category = "farm", title = observed and title or L(title), level = minimum, spot = spot,
                xp = 0, gold = 0, priority = role == "fire" and warning == "Цели невосприимчивы к огню." and 3 or 2,
                summary = L("Мобы %d–%d"):format(minimum, maximum),
                lines = {
                    ("%s  %.1f, %.1f"):format(zone and zone.name or "", x, y),
                    loot and L("Лут: %s"):format(loot) or L("Цена добычи зависит от аукциона."),
                },
                note = observed and L("Добыча подтверждена наблюдениями. Темп респавна неизвестен.")
                    or (warning and L(warning) or L("Цена добычи зависит от аукциона.")),
                score = math.abs(context.level - maximum) * 2 + spot.yards / 1800,
            }
        end
    end
    for i, farm in ipairs(addon.farmSpots) do add(-100000 - i, unpack(farm, 1, 10)) end
    for i, farm in ipairs(planning.questDB.farms or {}) do
        local map, x, y, minimum, maximum, title, material, npc, side = unpack(farm)
        add(-200000 - i, map, x / 100, y / 100, minimum, maximum, title, material, npc, nil, side, true)
    end
    table.sort(rows, function(a, b)
        if a.priority ~= b.priority then return a.priority < b.priority end
        if a.score ~= b.score then return a.score < b.score end
        return a.id > b.id
    end)
    return rows
end

function planning.nextPrerequisite(id, active, done, context, depth, seen)
    if depth > 12 or seen[id] or planning.alreadyDone(id,done) then return end
    seen[id] = true
    if active[id] or available(id, active, done, context) then return id end
    if not planning.matchesCharacter(id, context) then return end
    local q = provider and provider.Quest
    local known = q and q.Exists(id)
    local guide = planning.questGuides[id]
    local all = guide and guide.requires or (known and q.preQuestGroup(id)) or {}
    local any = known and q.preQuestSingle(id) or {}
    for _, prior in ipairs(all) do
        if prior > 0 and not done[prior] then
            local step = planning.nextPrerequisite(prior, active, done, context, depth + 1, seen)
            if step then return step end
        end
    end
    for _, prior in ipairs(any) do
        if (prior > 0 and done[prior]) or (prior < 0 and active[-prior]) then return end
    end
    for _, prior in ipairs(any) do
        if prior > 0 then
            local step = planning.nextPrerequisite(prior, active, done, context, depth + 1, seen)
            if step then return step end
        end
    end
    local previous = planning.previous[id]
    if #all == 0 and #any == 0 and previous then
        return planning.nextPrerequisite(previous, active, done, context, depth + 1, seen)
    end
end

function planning.gearQuests(context, active, scope, isCurrent, finished)
    local done, rows, goal = completeSet(), {}, nil
    context.liveOffers = planning.mapQuestPins(context.map, context, done)
    local ringStep, stage
    if context.level >= 36 and UnitFactionGroup("player") == "Horde" then
        ringStep, stage = nextRingStage(active, done)
    end
    local function scan()
        if not isCurrent() or InCombatLockdown() then return end
        for _ = 1, 140 do
            local record
            goal, record = next(questRewards, goal)
            if not goal then finished(rows); return end
            local nearLevel = record[1] >= context.level - 7 and record[1] <= context.level + 6
            if record[5] and nearLevel and not active[goal] and not planning.alreadyDone(goal,done)
                and (planning.matchesCharacter(goal, context) or (goal == 95063 and ringStep)) then
                local step
                if goal == 95063 and ringStep then
                    if stage > 1 or done[94680] then step = ringStep end
                else
                    step = planning.nextPrerequisite(goal, active, done, context, 1, {})
                end
                local gear = (scope == 2 and step and not active[step] or scope == 3 and (not step or active[step]))
                    and planning.rewardUpgrade(goal, context.level)
                if gear then
                    local entry = makeQuest(goal, nil, context, true)
                    local action = step and makeQuest(step, active[step], context, true)
                    if action and not action.active and context.liveOffers[step] then
                        planning.applyLiveOffer(action, context.liveOffers[step], context)
                    end
                    local summary, note
                    if action then
                        summary = active[step] and L("Цепочка уже в журнале") or L("Можно взять")
                        if step ~= goal then note = L("Следующий шаг: %s"):format(action.title) end
                        local _, observedOnly = available(step, active, done, context)
                        if observedOnly then
                            note = (note and (note .. "\n") or "") .. L("Точка выдачи из базы. Игра пока не показала задание для твоего персонажа.")
                        end
                    elseif record[2] > context.level then
                        summary = L("Доступно с %d уровня"):format(record[2])
                    elseif planning.previous[goal] and not done[planning.previous[goal]] then
                        summary = L("Нужен предыдущий этап")
                        note = L("Сначала выполни %s."):format(makeQuest(planning.previous[goal], nil, context, true).title)
                    else
                        summary = L("Старт пока не подтверждён")
                        note = L("Условия начала пока не подтверждены.")
                    end
                    if scope == 3 or (action and action.spot) then
                        entry.category, entry.upgrade, entry.routeQuest = "gear", gear, action
                        entry.spot, entry.note = action and action.spot, note
                        entry.priority = scope == 2 and 1 or 2
                        entry.summary = summary
                        entry.minutes = (action and action.minutes or entry.minutes) + (step ~= goal and 8 or 0)
                        rows[#rows + 1] = entry
                    end
                end
            end
        end
        C_Timer.After(0, scan)
    end
    scan()
end

render = function()
    if not panel or not panel:IsShown() then return end
    scanGeneration = scanGeneration + 1
    planning.gearScan = nil
    panel.updateScopes()
    if mode==4 and panel.workshop:IsShown() then
        -- Keep the underlying auction/quest card out of the render path.
        local stamp=market.snapshotCount()>0 and math.max(ForeverQuestAdvisorDB.gearScanAt or 0,ForeverQuestAdvisorDB.fullMarketAt or 0) or 0
        panel.status:SetText(stamp>0 and date("%d.%m %H:%M",stamp) or L("Нет снимка"))
        if not InCombatLockdown() then
            market.start(UnitLevel("player"),planning.marketEligible,gearUpgrade,planning.marketDone)
        end
        return
    end
    if InCombatLockdown() then
        local cached = planning.snapshots[mode .. "/" .. (planning.scope[mode] or 1)]
        if mode == JOURNAL then cached = planning.atlasActiveSnapshot or cached end
        draw(cached or {}, L(cached and "Данные до боя" or "Обновление после боя"))
        return
    end
    loadProviders()
    local level = UnitLevel("player")
    if mode == CHARACTER then
        local gear = {}
        for _, item in ipairs(auctionRows(level)) do
            if item.level <= level then gear[#gear + 1] = item end
        end
        draw(gear, market.running and L("Проверяю экипировку…") or auctionActivity())
        return
    elseif mode == 4 then
        local items = auctionRows(level)
        local status = market.running and L("Проверяю экипировку…") or L("Цены из снимков. Выбери вещь и наведи на другую того же слота для сравнения.")
        if market.native then status=L("Не закрывай аукцион и не меняй поиск.")
        elseif market.pending then status=L("Разбор лотов…")
        elseif not market.running and ForeverQuestAdvisorDB and ForeverQuestAdvisorDB.fullMarketAt and market.snapshotCount()>0 then
            status=L("Полный скан").."  "..date("%d.%m %H:%M",ForeverQuestAdvisorDB.fullMarketAt).."    •    "..status
        end
        local stamp=market.snapshotCount()>0 and math.max(ForeverQuestAdvisorDB.gearScanAt or 0,ForeverQuestAdvisorDB.fullMarketAt or 0) or 0
        draw(items,stamp>0 and (date("%d.%m %H:%M",stamp).." · "..market.snapshotCount()) or L("Нет полного скана"))
        return
    end
    local worldRoute = mode == 1 and planning.scope[1] == 2
    local context = questContext(mode == 3 or worldRoute)
    local rows, active, total = activeRows(context, mode == 3)
    if mode == JOURNAL then
        table.sort(rows, function(a, b)
            if (not not a.waitEvent) ~= (not not b.waitEvent) then return not a.waitEvent end
            if a.ready ~= b.ready then return a.ready end
            if a.section ~= b.section then return (a.section or "") < (b.section or "") end
            return a.title < b.title
        end)
        local readyCount = 0
        for _, row in ipairs(rows) do if row.ready and not row.waitEvent then readyCount = readyCount + 1 end end
        draw(rows, (L("%d заданий  •  %d к сдаче")):format(total or #rows, readyCount))
        return
    end
    if mode == 3 then
        local scope = planning.scope[3]
        if scope == 1 then
            addGearRoutes(rows, active, context)
            for i = #rows, 1, -1 do if not rows[i].active then table.remove(rows, i) end end
            sortQuests(rows, #rows > 0 and L("Улучшения из журнала и известных цепочек.") or L("Доступных улучшений пока не найдено."))
            return
        end
        local generation = scanGeneration
        local isCurrent = function() return generation == scanGeneration and panel:IsShown() end
        -- Keep the selected reward and its model mounted while the next batch loads.
        if displayed ~= planning.snapshots["3/" .. scope] then
            draw({}, L("Проверяю награды и условия…"))
        end
        planning.gearScan = true
        planning.gearQuests(context, active, scope, isCurrent, function(found)
            planning.gearScan = nil
            sortQuests(found, #found > 0 and L("Награды сравнены с твоей экипировкой.") or L("Доступных улучшений пока не найдено."))
            if planning.itemsDirty then
                planning.itemsDirty = nil
                C_Timer.After(0, function() if isCurrent() then render() end end)
            end
        end)
        return
    end
    if mode == 2 then
        local scope = planning.scope[2]
        if scope == 3 then
            draw(planning.farms(context), L("Подборка по уровню и расстоянию. Доход зависит от лута и цен."))
            return
        elseif scope == 2 then
            draw({}, L("Проверяю доступные задания…"))
            local generation = scanGeneration
            scanNearby(context, active, function() return generation == scanGeneration and panel:IsShown() end, function(found)
                sortQuests(found, #found > 0 and L("Денежные награды за доступные задания.")
                    or L("В базе пока нет подходящих денежных квестов."))
            end, "gold")
            return
        end
        local paying = {}
        for _, row in ipairs(rows) do if (row.gold or 0) > 0 then paying[#paying + 1] = row end end
        table.sort(paying, function(a, b)
            if a.ready ~= b.ready then return a.ready end
            if questScore(a) ~= questScore(b) then return questScore(a) > questScore(b) end
            return a.id < b.id
        end)
        draw(paying, L("Золото за сдачу активных квестов с учётом дороги."))
        return
    end
    if worldRoute then
        local generation = scanGeneration
        local note = L("Маршруты по зонам с учётом уровня и дороги.")
        draw(planning.zoneRoutes(rows, context), L("Проверяю доступные задания…"))
        scanNearby(context, active, function() return generation == scanGeneration and panel:IsShown() end, function(found)
            for _, row in ipairs(found) do rows[#rows + 1] = row end
            draw(planning.zoneRoutes(rows, context), note)
        end, "world")
        return
    end
    for _, row in ipairs(rows) do planning.rateQuest(row, context) end
    local nearby = planning.localQuests(rows, context)
    draw(nearby, #nearby > 0 and L("Маршрут от твоей позиции. Ближайшие шаги сверху.")
        or L("Подходящих заданий рядом нет. Открой «По миру»."))
end

local function surface(parent, color, layer)
    local fill = parent:CreateTexture(nil, layer or "BACKGROUND")
    fill:SetAllPoints()
    fill:SetColorTexture(unpack(color))
    return fill
end

local function label(parent, template, width)
    local text = parent:CreateFontString(nil, "OVERLAY", template)
    if width then text:SetWidth(width) end
    text:SetJustifyH("LEFT")
    return text
end

function planning.showQuestOffer(id)
    if not id or planning.questOfferID ~= id or planning.alreadyDone(id) or not QuestFrame or not QuestFrameDetailPanel
        or not QuestFrameDetailPanel:IsVisible() or noSecret(GetQuestID()) ~= id then return end
    loadProviders()
    local context = questContext(false)
    local row = makeQuest(id, nil, context, true)
    local level = C_QuestLog.GetQuestDifficultyLevel and noSecret(C_QuestLog.GetQuestDifficultyLevel(id))
    if level and level > 0 then
        row.minutes = row.minutes + (math.max(0, level - context.level - 2)
            - math.max(0, row.level - context.level - 2)) * 1.6
        row.level = level
    end
    local xp = GetRewardXP and noSecret(GetRewardXP())
    row.xp, row.exactXP = xp or row.xp, xp ~= nil
    row.gold = GetRewardMoney and noSecret(GetRewardMoney()) or row.gold
    if context.map and context.point then
        local x, y = context.point:GetXY()
        if x and y then
            planning.applyLiveOffer(row, mapPoint(context.map, x * 100, y * 100, context), context)
        end
    end
    local best
    planning.questOfferItems = {}
    if GetQuestItemInfo then
        for kind, count in pairs({reward = GetNumQuestRewards and GetNumQuestRewards() or 0,
            choice = GetNumQuestChoices and GetNumQuestChoices() or 0}) do
            for i = 1, count do
                local item = noSecret(select(6, GetQuestItemInfo(kind, i)))
                if item then
                    planning.questOfferItems[item] = true
                    local gear = gearUpgrade(item, context.level)
                    if gear and gear.level <= context.level and (not best or gear.gain > best.gain) then best = gear end
                end
            end
        end
    end
    planning.rateQuest(row, context, best)
    local card = planning.questOfferCard
    if not card then
        card = CreateFrame("Frame", nil, QuestFrameDetailPanel)
        card:SetPoint("TOPLEFT", QuestFrame, "TOPRIGHT", 6, -32)
        card:SetWidth(270)
        card:SetFrameStrata("DIALOG")
        surface(card, {0.09, 0.065, 0.047, 0.98})
        card.rail = card:CreateTexture(nil, "ARTWORK")
        card.rail:SetPoint("TOPLEFT")
        card.rail:SetPoint("BOTTOMLEFT")
        card.rail:SetWidth(3)
        card.verdict = label(card, "GameFontNormal", 246)
        card.verdict:SetPoint("TOPLEFT", 12, -10)
        card.reason = label(card, "GameFontHighlight", 246)
        card.reason:SetPoint("TOPLEFT", card.verdict, "BOTTOMLEFT", 0, -6)
        card.reward = label(card, "GameFontHighlightSmall", 246)
        card.reward:SetPoint("TOPLEFT", card.reason, "BOTTOMLEFT", 0, -7)
        planning.questOfferCard = card
    end
    local color = priorities[row.priority].color
    card.rail:SetColorTexture(color[1], color[2], color[3], 1)
    card.verdict:SetTextColor(unpack(color))
    card.verdict:SetText(("[%d] %s  -  %s"):format(row.level, row.priority == 1 and L("Взять") or row.priorityLabel, row.priorityShort))
    card.reason:SetText(row.priorityReason)
    local reward, estimate = questRewardCaption(row, 13), planning.priorityEvidence(row)
    if estimate then reward = reward ~= "" and (reward .. "\n" .. estimate) or estimate end
    card.reward:SetText(reward)
    local verdictHeight = card.verdict:GetStringHeight()
    local reasonHeight = card.reason:GetStringHeight()
    local rewardHeight = card.reward:GetStringHeight()
    card:SetHeight(33 + verdictHeight + reasonHeight + rewardHeight)
    card:Show()
end

local function control(parent, caption, width, callback)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(width, 29)
    button.fill = surface(button, {0.18, 0.117, 0.072, 1})
    if addon.Events then addon.Events.decorate(button,"button") end
    surface(button, {0.85, 0.64, 0.37, 0.17}, "HIGHLIGHT")
    button.label = button:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    button.label:SetPoint("CENTER")
    button.label:SetText(caption)
    button.label:SetWidth(width - 6)
    button.label:SetJustifyH("CENTER")
    button.label:SetWordWrap(false)
    button:SetScript("OnClick", callback)
    button:SetScript("OnDisable", function(self) self:SetAlpha(0.35) end)
    button:SetScript("OnEnable", function(self) self:SetAlpha(1) end)
    return button
end

local function buttonEdge(button, r, g, b)
    local edge = button:CreateTexture(nil, "ARTWORK")
    edge:SetPoint("BOTTOMLEFT", 1, 0)
    edge:SetPoint("BOTTOMRIGHT", -1, 0)
    edge:SetHeight(1)
    edge:SetColorTexture(r, g, b, 0.9)
    return edge
end

local function iconControl(parent, icon, caption, size, callback)
    local button = control(parent, "", size, callback)
    button:SetSize(size, size)
    local texture = button:CreateTexture(nil, "ARTWORK")
    texture:SetPoint("TOPLEFT", 4, -4)
    texture:SetPoint("BOTTOMRIGHT", -4, 4)
    texture:SetTexture("Interface\\Icons\\" .. icon)
    texture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L(caption))
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", GameTooltip_Hide)
    return button
end

local function showDefaultJournal()
    if InCombatLockdown() then return end
    panel:Hide()
    if QuestLogMicroButton then
        QuestLogMicroButton:Click()
    elseif ToggleQuestLog then
        ToggleQuestLog()
    end
end

function planning.dockAuctionPanel(auction)
    if planning.auctionPanelPosition then return end
    local left, right, bottom, top = auction:GetLeft(), auction:GetRight(), auction:GetBottom(), auction:GetTop()
    if not (left and right and bottom and top) then return end
    local ratio = auction:GetEffectiveScale() / UIParent:GetEffectiveScale()
    left, right, bottom, top = left * ratio, right * ratio, bottom * ratio, top * ratio
    local width, height, gap = UIParent:GetWidth(), UIParent:GetHeight(), 10
    local panelWidth, panelHeight = panel:GetWidth(), panel:GetHeight()
    local choices = {
        {space = (width - right - 2 * gap) / panelWidth, x = right + gap, y = top},
        {space = (left - 2 * gap) / panelWidth, x = left - gap, y = top, alignRight = true},
        {space = (height - top - 2 * gap) / panelHeight, x = left, y = height - gap},
        {space = (bottom - 2 * gap) / panelHeight, x = left, y = bottom - gap},
    }
    local best
    for _, choice in ipairs(choices) do
        if not best or math.min(1, choice.space) > math.min(1, best.space) then best = choice end
    end
    if best.space < 0.60 then return end
    planning.auctionPanelPosition = {point = {panel:GetPoint()}, scale = panel:GetScale()}
    local scale = math.min(1, best.space, (height - 2 * gap) / panelHeight, (width - 2 * gap) / panelWidth)
    local x = best.x - (best.alignRight and panelWidth * scale or 0)
    x = math.max(gap, math.min(x, width - gap - panelWidth * scale))
    local y = math.max(gap + panelHeight * scale, math.min(best.y, height - gap))
    panel:ClearAllPoints()
    panel:SetScale(scale)
    panel:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / scale, y / scale)
end

local function auctionSearch(row)
    if not row then return end
    if market.native or market.pending then print(L("Дождись завершения сканирования."));return end
    local api = Auctionator and Auctionator.API and Auctionator.API.v1
    if AuctionFrame and AuctionFrame:IsShown() and BrowseName and AuctionFrameTab1 and AuctionFrameBrowse_Search then
        if CanSendAuctionQuery and not CanSendAuctionQuery() then print(L("Аукцион занят. Повтори поиск через секунду."));return end
        if BrowseResetButton then BrowseResetButton:Click() end
        BrowseName:SetText(row.name)
        if not AuctionFrameBrowse or not AuctionFrameBrowse:IsShown() then AuctionFrameTab1:Click() end
        BrowseName:SetText(row.name)
        if AuctionFrameBrowse then AuctionFrameBrowse.page=0 end
        AuctionFrameBrowse_Search()
        planning.dockAuctionPanel(AuctionFrame)
    elseif api and api.MultiSearchExact and AuctionHouseFrame and AuctionHouseFrame:IsShown() then
        api.MultiSearchExact(ADDON, {row.name})
        planning.dockAuctionPanel(AuctionHouseFrame)
    elseif AuctionHouseFrame and AuctionHouseFrame:IsShown() and C_AuctionHouse
        and C_AuctionHouse.MakeItemKey and C_AuctionHouse.SendSearchQuery then
        C_AuctionHouse.SendSearchQuery(C_AuctionHouse.MakeItemKey(row.id), {}, true)
        planning.dockAuctionPanel(AuctionHouseFrame)
    else
        print(L("Куда дальше: открой аукцион и повтори поиск."))
    end
end

function planning.marketTooltip(item, base)
    if not base or (base.marketKey or base.id) == (item.marketKey or item.id)
        or not item.metrics or item.slotKey ~= base.slotKey then return end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(L("Вместо %s"):format(base.name), 1, .82, .39, true)
    local function diff(label, amount)
        if math.abs(amount) < .001 then return end
        GameTooltip:AddDoubleLine(label, ("%+.1f"):format(amount):gsub("%.0$", ""),
            .93, .93, .93, amount > 0 and .45 or 1, amount > 0 and 1 or .47, .55)
    end
    diff(L("Оценка роли"), item.gain - base.gain)
    if addon and addon.Damage and base.metrics then
        local delta,_,partial=addon.Damage.predict(item.metrics,base.metrics)
        if delta then diff(partial and "~DPS *" or "~DPS",delta) end
    end
    if item.fireDelta and base.fireDelta then diff(L("Итого к огню"), item.fireDelta - base.fireDelta) end
    for _, entry in ipairs(scoreStats) do
        diff(L(entry[2]), (item.metrics[entry[1]] or 0) - (base.metrics[entry[1]] or 0))
    end
    if item.price and base.price then
        local delta = item.price - base.price
        GameTooltip:AddDoubleLine(delta < 0 and L("Дешевле на") or delta > 0 and L("Дороже на") or L("Цена"),
            rewardCoins(delta == 0 and item.price or math.abs(delta)))
        if not (item.priceFresh and base.priceFresh) then GameTooltip:AddLine(L("Проверь старые цены"), 1,.65,.3) end
    end
    return true
end

local function compareItem(owner, item)
    if not item or not item.link then return end
    GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
    GameTooltip:SetHyperlink(item.link)
    if addon and addon.Damage and addon.Damage.line(item) then
        GameTooltip:AddLine(addon.Damage.line(item),1,.85,.4)
        GameTooltip:AddLine(L("~ прогноз по боям, * часть статов не учтена. /fqadps"),.74,.81,.9,true)
    end
    for _,delta in ipairs(item.deltas or {}) do
        GameTooltip:AddDoubleLine(delta.label,("%+.1f"):format(delta.change),1,.86,.55,delta.change>0 and .4 or 1,delta.change>0 and 1 or .45,.45)
    end
    local compared = (mode == 4 or mode == CHARACTER) and planning.marketTooltip(item, panel.selected)
    GameTooltip:Show()
    if not compared and GameTooltip_ShowCompareItem then GameTooltip_ShowCompareItem(GameTooltip) end
end

function planning.gearComparison(gear)
    local lines = #gear.worn > 0 and {L("Вместо %s"):format(table.concat(gear.worn, " + "))}
        or {L("Свободный слот")}
    if gear.level > UnitLevel("player") then
        lines[#lines + 1] = L("Надеть с %d уровня"):format(gear.level)
    end
    local prediction=addon and addon.Damage and addon.Damage.line(gear)
    if prediction then lines[#lines+1]=prediction end
    if gear.fireDelta==0 then
        lines[#lines+1]=L("Огонь без изменений")
        local loss=(gear.oldMetrics.power or 0)-(gear.metrics.power or 0)
        if loss>0 then lines[#lines+1]=L("Общая сила заклинаний: -%d"):format(loss) end
    elseif gear.fireDelta then
        local value = ("%+.1f"):format(gear.fireDelta):gsub("%.0$", "")
        local color = gear.fireDelta > 0 and "|cff9ce7c7" or "|cffffa27b"
        local before=gear.oldMetrics and ((gear.oldMetrics.power or 0)+(gear.oldMetrics.fire or 0))
        lines[#lines + 1] = before and (L("Огонь %d -> %d"):format(before,before+gear.fireDelta).."  "..color..value.."|r")
            or L("Итого к огню %s"):format(color .. value .. "|r")
    end
    for index, delta in ipairs(gear.deltas) do
        if index > (prediction and 3 or 4) then break end
        local value = ("%+.1f"):format(delta.change):gsub("%.0$", "")
        local color = delta.change > 0 and "|cff9ce7c7" or "|cffffa27b"
        lines[#lines + 1] = color .. value .. "|r " .. delta.label
    end
    return table.concat(lines, "\n")
end

local function tryCardItem(model)
    if model:IsVisible() and model.previewLink then model:TryOn(model.previewLink) end
end

local function showCardPreview(card, row, gearView)
    local item = gearView and row or nil
    local npc = (not gearView and row and row.spot and row.spot.npcID) or nil
    local visible = gearView or npc ~= nil
    card.preview:SetShown(visible)
    card.itemButton:SetShown(item ~= nil)
    card.itemButton.item = item
    card.itemButton.icon:SetTexture(item and item.icon or nil)
    if card.compareArrow then card.compareArrow:SetShown(item ~= nil and #(item.worn or {}) > 0) end
    for index, tile in ipairs(card.wornItems or {}) do
        local link = item and item.worn and item.worn[index]
        local icon = link and C_Item.GetItemInfoInstant and select(5, C_Item.GetItemInfoInstant(link))
        tile.link = link
        tile.icon:SetTexture(icon or 134400)
        tile:SetShown(link ~= nil)
    end
    for _, text in ipairs(card.previewText) do text:SetWidth(visible and 183 or 297) end
    if card.preview.isGear == gearView and card.preview.link == (item and item.link)
        and card.preview.npc == npc then return end
    card.preview.isGear, card.preview.link, card.preview.npc = gearView, item and item.link, npc
    card.hero:SetShown(gearView)
    card.target:SetShown(npc ~= nil)
    if gearView then
        card.hero.previewLink = item and item.link
        card.hero:SetUnit("player")
        card.hero:Dress()
        tryCardItem(card.hero)
    elseif npc then
        card.target:ClearModel()
        local models = planning.questDB.models
        if models and models[npc] and card.target.SetDisplayInfo then
            card.target:SetDisplayInfo(models[npc])
        else
            card.target:SetCreature(npc)
        end
    end
end

function planning.populateCard(row)
    panel.selected = row
    selectedID = row and (row.marketKey or row.id) or nil
    for _, button in ipairs(panel.rows) do
        local chosen = row and button.data == row
        local base = button.base
        if chosen then
            button.fill:SetColorTexture(0.31, 0.20, 0.104, 1)
        else
            button.fill:SetColorTexture(base[1], base[2], base[3], 1)
        end
    end
    local card = panel.card
    local shopping = mode==4 and row~=nil
    card.priceBand:SetShown(shopping)
    card.wallet:SetShown(shopping)
    card.primary:SetWidth(shopping and 163 or 148)
    card.primary.label:SetWidth(shopping and 157 or 142)
    card.reward:ClearAllPoints()
    card.reward:SetPoint("TOPLEFT",card.summary,"BOTTOMLEFT",shopping and 6 or 0,shopping and -13 or -6)
    card.objectives:SetSpacing(shopping and 4 or 3)
    local questView = mode ~= CHARACTER and mode ~= 4
    card.reward:SetFontObject(questView and GameFontNormalLarge or GameFontHighlight)
    card.reward:SetTextColor(0.74, 0.86, 0.96)
    card.accent:SetColorTexture(0.35, 0.58, 0.56, 1)
    if mode == 3 and row and row.upgrade then
        showCardPreview(card, row.upgrade, true)
    elseif row and row.category == "zone" then
        showCardPreview(card, nil, false)
    else
        showCardPreview(card, row, mode == CHARACTER or mode == 4)
    end
    card.primary:SetShown(row ~= nil)
    card.track:SetShown(row and row.active or false)
    card.reward:SetShown(row and (mode == 4 or (row.upgrade or row.xp or row.price) ~= nil) or false)
    if mode == CHARACTER then
        local role, profile = playerRole()
        local build = profile.talent and (L("%s / %d очк.")):format(profile.talent, profile.points)
            or (profile.loadout and L("Раскладка «%s», %d очк."):format(profile.loadout, profile.points))
            or L("Ветка пока не определена")
        card.heading:SetText(row and row.name or L("Текущий персонаж"))
        local slot = row and row.equip and _G[row.equip]
        card.kicker:SetText(profile.className .. "  •  " .. L("Уровень %d"):format(UnitLevel("player"))
            .. (slot and ("  •  " .. slot) or ""))
        card.kicker:SetTextColor(0.63, 0.93, 0.76)
        local roleLabel = L(roleNames[role] or role)
        card.summary:SetText(build .. "\n" .. L("Оценка для роли: %s"):format(roleLabel))
        card.track:Hide()
        card.reward:Show()
        card.primary:SetShown(row ~= nil)
        card.primary:SetEnabled(row ~= nil)
        if row then
            card.reward:SetText(priceCaption(row) .. "\n" .. L("+%.1f к оценке"):format(row.gain))
            card.objectives:SetText(planning.gearComparison(row))
            card.note:SetText(row.price and not row.priceFresh and L("Цена из старого снимка. Проверь лоты у аукциониста.")
                or (row.priceFresh and row.price > GetMoney() and L("До покупки не хватает %s"):format(rewardCoins(row.price - GetMoney())))
                or L("Оценка по статам роли. Цену лота проверь перед покупкой."))
            card.primary.label:SetText(L("Поиск на аукционе"))
        else
            card.reward:SetText("")
            card.objectives:SetText(L("В подборке нет доступной по уровню вещи с положительной оценкой для этой роли."))
            card.note:SetText(L("Цены появятся после просмотра лотов у аукциониста."))
        end
        return
    end
    if not row then
        card.kicker:SetText("")
        local emptyNearby = mode == 1 and planning.scope[1] == 1 and not InCombatLockdown()
        card.heading:SetText(L(emptyNearby and "Задания рядом" or "Выбрать задание"))
        card.summary:SetText(L(emptyNearby and "Посмотри, куда стоит поехать дальше."
            or "Когда появятся подходящие записи, они будут в списке слева."))
        card.reward:SetText("")
        card.objectives:SetText("")
        card.note:SetText("")
        if mode == 4 then
            local db=ForeverQuestAdvisorDB or {}
            local slot=planning.slotFilter
            local busy=market.pending or market.native or market.running
            local hasData=market.snapshotCount()>0
            card.heading:SetText(L(market.native and "Полный скан" or market.pending and "Разбор лотов…" or market.running and "Проверяю экипировку…"
                or not hasData and "Нет полного скана" or slot and planning.slotNames[slot] or "Нет подходящих улучшений"))
            if slot and not InCombatLockdown() then
                local worn=GetInventoryItemLink("player",slot)
                if worn then card.objectives:SetText(L("Сейчас надето").."\n"..worn) end
            end
            if busy then
                card.summary:SetText(L("Дождись завершения сканирования."))
            elseif hasData then
                card.summary:SetText(L("В сохранённых лотах нет подходящих улучшений для выбранного фильтра."))
                if slot then card.note:SetText(L("Выбери «Все слоты», чтобы увидеть остальные вещи.")) end
            else
                card.summary:SetText(L("Открой аукцион и нажми «Полный скан». Можно также просмотреть лоты вручную."))
            end
        elseif emptyNearby then
            card.primary.label:SetText(L("Маршрут по миру"))
            card.primary:SetEnabled(true)
            card.primary:Show()
        end
        return
    end
    if mode == 4 then
        local verdict=row.sidegrade and L("Огонь без изменений") or row.tradeoff and L("Потеря силы огня") or (row.projected or 0)<0 and L("Риск потери DPS") or row.bestNow and L("Лучший сейчас") or row.bestValue and L("Выгодно")
            or row.future and L("На вырост") or row.affordable and L("по карману") or L("Аукцион")
        card.kicker:SetText(verdict.."   |cff93a6b0"..planning.priceAge(row).."|r")
        card.kicker:SetTextColor(.55,.89,.76)
        card.heading:SetText(row.name)
        local summary=planning.slotLabel(row).."  /  "..L("ур. %d"):format(row.level)
        if row.metrics.healing and row.metrics.healing>(row.metrics.power or 0) then
            summary=summary.."\n"..L("Урон +%d / лечение +%d"):format(row.metrics.power or 0,row.metrics.healing)
        end
        card.summary:SetText(summary.."\n|cff80e4b5"..L("+%.1f к оценке"):format(row.gain).."|r")
        card.reward:SetTextColor(1,.84,.49)
        card.reward:SetText(L("Цена").."   "..rewardCoins(row.price))
        card.wallet:SetText("|TInterface\\Icons\\INV_Misc_Coin_01:15:15|t  "..rewardCoins(GetMoney()))
        card.objectives:SetText(planning.gearComparison(row))
        card.note:SetText(row.priceFresh and row.price > GetMoney()
            and L("До покупки не хватает %s"):format(rewardCoins(row.price - GetMoney()))
            or (row.ownPrice and L("Последний просмотр лотов") or L("Снимок Auctionator")))
        local nextItem = row.waitFor
        if nextItem then
            local cost = nextItem.priceFresh and nextItem.price - GetMoney()
            card.note:SetText(L("На ур. %d — %s (+%.1f)"):format(nextItem.level, nextItem.name, nextItem.gain - row.gain)
                .. "\n" .. priceCaption(nextItem) .. (cost and cost > 0 and (" • " .. L("не хватает %s"):format(rewardCoins(cost))) or ""))
        elseif row.sidegrade then
            card.note:SetText(L("Бонус к огню тот же. Прирост DPS не подтверждён."))
        elseif row.tradeoff then
            card.note:SetText(L("Оценка статов выше, но бонус к огню ниже. Рост DPS не гарантирован."))
        elseif row.bestNow or row.bestValue then
            card.note:SetText(row.bestNow and L("Максимальный прирост в бюджете по свежим ценам.")
                or L("Лучший прирост за золото по свежим ценам."))
        elseif row.goal and row.priceFresh and row.price <= GetMoney() then
            card.note:SetText(L("Отложи %s до уровня %d"):format(rewardCoins(row.price), row.level))
        end
        card.primary.label:SetText("|TInterface\\Icons\\INV_Misc_Spyglass_03:15:15|t "..L("Поиск на аукционе"))
        card.primary:SetEnabled(not market.native and not market.pending)
        return
    end
    if row.category then
        local color = priorities[row.priority].color
        local category = row.category == "zone" and "Маршрут зоны" or (row.category == "farm" and "Фарм" or "Награда за задание")
        card.accent:SetColorTexture(color[1], color[2], color[3], 0.85)
        card.kicker:SetTextColor(unpack(color))
        card.kicker:SetText(L(category))
        card.heading:SetText(row.title)
        card.summary:SetText(row.summary)
        local reward = questRewardCaption(row, 13)
        if row.upgrade then reward = row.upgrade.name .. (reward ~= "" and "\n" .. reward or "") end
        card.reward:SetText(reward)
        if row.category == "gear" and row.upgrade then
            card.objectives:SetText(planning.gearComparison(row.upgrade))
        else
            card.objectives:SetText(table.concat(row.lines, "\n"))
        end
        card.note:SetText(row.note or "")
        local destination = row.routeQuest or row
        card.primary.label:SetText(row.leg and L("В путь") or row.category == "zone" and L("Метка первого шага") or L("Поставить метку"))
        card.primary:SetEnabled((row.routeQuest ~= nil or row.category ~= "gear") and destination.spot ~= nil)
        card.track:Hide()
        return
    end
    local status = statusFor(row)
    local priority = priorities[row.priority]
    local red, green, blue = unpack(priority.color)
    card.kicker:SetText(L(priority.label) .. "  •  " .. (row.priorityShort or status))
    card.kicker:SetTextColor(red, green, blue)
    card.accent:SetColorTexture(red, green, blue, 0.85)
    card.heading:SetText(row.title)
    local detail = L("Уровень %d"):format(row.level)
    if row.spot then
        local info = C_Map.GetMapInfo(row.spot.map)
        detail = detail .. ("\n%s  %.1f, %.1f"):format(info and info.name or "", row.spot.x, row.spot.y)
        if row.spot.npc then detail = detail .. "\n" .. row.spot.npc end
    elseif row.section then
        detail = detail .. "\n" .. row.section
    end
    card.summary:SetText(detail)
    local reward = questRewardCaption(row, 13)
    if row.upgrade then reward = reward .. (reward ~= "" and "\n" or "") .. row.upgrade.name end
    card.reward:SetText(reward)
    local lines = row.lines
    local objectives = {}
    for i = 1, math.min(6, #lines) do objectives[i] = "• " .. lines[i] end
    if #lines > 6 then objectives[7] = L("… ещё %d"):format(#lines - 6) end
    if #objectives == 0 then
        objectives[1] = row.ready and L("Задание можно сдавать.") or (row.active and "" or L("Возьми задание у указанного NPC."))
    end
    if mode == 3 and row.upgrade then
        card.objectives:SetText(planning.gearComparison(row.upgrade))
    else
        card.objectives:SetText(table.concat(objectives, "\n"))
    end
    local evidence = planning.priorityEvidence(row)
    local why = row.priorityReason or row.note or ""
    card.note:SetText(why .. (evidence and ("\n" .. evidence) or ""))
    card.primary.label:SetText(L("Поставить метку"))
    card.primary:SetEnabled(row.spot ~= nil)
    card.track.label:SetText(row.active and C_QuestLog.GetQuestWatchType(row.id) and L("Скрыть из трекера") or L("Отслеживать"))
end

drawDetails = function(row)
    planning.populateCard(row)
    panel.card:layoutBody()
end

local function turnPage(amount)
    local target = math.min(math.max(1, math.ceil(#displayed / ROW_COUNT)), math.max(1, page + amount))
    if target ~= page then
        page, selectedID = target, nil
        draw(displayed, panel.status:GetText())
    end
end

local function setMode(nextMode)
    mode, page, selectedID = nextMode, 1, nil
    render()
end

local journalBinding, mapBinding
local updateLocale
local function applyJournalBinding()
    if InCombatLockdown() then return end
    ClearOverrideBindings(journalBinding)
    if not ForeverQuestAdvisorDB or ForeverQuestAdvisorDB.journalKey ~= false then
        for _, key in ipairs({GetBindingKey("TOGGLEQUESTLOG")}) do
            SetOverrideBindingClick(journalBinding, true, key, journalBinding:GetName())
        end
    end
end

function planning.applyMapBinding()
    local gameMap = WorldMapFrame
    if gameMap and mapBinding.watchedMap ~= gameMap then
        mapBinding.watchedMap = gameMap
        gameMap:HookScript("OnShow", planning.applyMapBinding)
        gameMap:HookScript("OnHide", planning.applyMapBinding)
    end
    if InCombatLockdown() then return end
    ClearOverrideBindings(mapBinding)
    if ForeverQuestAdvisorDB and ForeverQuestAdvisorDB.useGameMap then return end
    -- Let the original binding close the Blizzard panel, including during combat.
    if gameMap and gameMap:IsShown() then return end
    for _, key in ipairs({GetBindingKey("TOGGLEWORLDMAP")}) do
        SetOverrideBindingClick(mapBinding, true, key, mapBinding:GetName())
    end
end

function planning.hdStatus()
    if type(ForeverQuestAdvisorHD) == "table" and next(ForeverQuestAdvisorHD) then
        return "HD-текстуры активны"
    end
    if C_AddOns and C_AddOns.GetAddOnInfo and C_AddOns.GetAddOnInfo("ForeverQuestAdvisorHD") then
        return "HD-модуль установлен, но не загружен"
    end
    return "HD-текстуры не установлены"
end

function planning.hdInstallerURL()
    local version = C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON, "Version")
    local base = "https://github.com/ProfessorETH/forever-quest-advisor/releases"
    if version and version:match("^%d+%.%d+%.%d+[%w.-]*$") then
        return base .. "/download/v" .. version .. "/ForeverQuestAdvisor-HD-Setup.exe"
    end
    return base
end

function planning.showHDInstaller()
    local state = planning.hdStatus()
    local instruction
    if state == "HD-модуль установлен, но не загружен" then
        instruction = L("Включи Forever Quest Advisor HD в списке модификаций и перезапусти WoW.")
    else
        instruction = L("Скопируй ссылку (Ctrl+C), открой её в браузере и запусти скачанный установщик Windows. Он соберёт текстуры из твоей игры. Потом перезапусти WoW.")
    end
    StaticPopup_Show("FOREVER_QUEST_ADVISOR_HD", L(state) .. "\n\n" .. instruction)
end

function addon.LinkQuest(row, mouse)
    if mouse ~= "LeftButton" or not IsShiftKeyDown() or not row or not row.id or row.id <= 0
        or row.category == "farm" or row.category == "zone" or row.manualZone then return false end
    local get = C_QuestLog.GetQuestLink or GetQuestLink
    local link = get and get(row.id)
    if not link or tonumber(link:match("|Hquest:(%d+)")) ~= row.id then
        print(L("Ссылка на задание недоступна"))
        return true
    end
    local insert = ChatEdit_InsertLink or (ChatFrameUtil and ChatFrameUtil.InsertLink)
    local open = ChatFrame_OpenChat or (ChatFrameUtil and ChatFrameUtil.OpenChat)
    if not insert or not insert(link) then
        if open then open(link) else print(L("Ссылка на задание недоступна")) end
    end
    return true
end

function planning.updateRanks()
    if InCombatLockdown() or GetCursorInfo() then print(L("Выйди из боя и освободи курсор.")); return end
    local book, bank = C_SpellBook, Enum.SpellBookSpellBank.Player
    local top, count = {}, 0
    for i = 1, book.GetNumSpellBookSkillLines() or 0 do
        local line = book.GetSpellBookSkillLineInfo(i)
        if line and not line.offSpecID then
            for slot = line.itemIndexOffset + 1, line.itemIndexOffset + line.numSpellBookItems do
                local info = book.GetSpellBookItemInfo(slot, bank)
                if info and info.spellID and info.name and book.GetSpellBookItemType(slot, bank) == Enum.SpellBookItemType.Spell
                    and not book.IsSpellBookItemPassive(slot, bank) and not book.IsSpellBookItemLowRank(slot, bank)
                    and book.IsSpellKnown(info.spellID) then
                    top[info.name] = info.spellID
                end
            end
        end
    end
    for slot = 1, 180 do
        if InCombatLockdown() or GetCursorInfo() then break end
        local kind, id = GetActionInfo(slot)
        if kind == "spell" and noSecret(id) and book.IsSpellKnown(id) then
            local best = top[C_Spell.GetSpellName(id)]
            if best and best ~= id then
                local old = tonumber((C_Spell.GetSpellSubtext(id) or ""):match("%d+") or "")
                local new = tonumber((C_Spell.GetSpellSubtext(best) or ""):match("%d+") or "")
                if old and new and new > old then
                    C_Spell.PickupSpell(best)
                    if GetCursorInfo() == "spell" then
                        PlaceAction(slot)
                        ClearCursor()
                        if select(2, GetActionInfo(slot)) == best then count = count + 1 end
                    end
                end
            end
        end
    end
    print(L("Обновлено слотов: %d"):format(count))
end

StaticPopupDialogs.FQA_ABANDON = {
    text = L("Отказаться от задания «%s»? Прогресс и предметы задания могут быть потеряны."),
    button1 = YES, button2 = CANCEL, timeout = 0, whileDead = true, hideOnEscape = true,
    OnAccept = function(_, data)
        if not data or InCombatLockdown() then return end
        local q = C_QuestLog
        local idx = q.GetLogIndexForQuestID(data.id)
        local entry = idx and idx > 0 and q.GetInfo(idx)
        if not entry or entry.questID ~= data.id or entry.title ~= data.title or entry.isHeader
            or (q.CanAbandonQuest and not q.CanAbandonQuest(data.id)) then return end
        local mark, abandon = q.SetAbandonQuest or SetAbandonQuest, q.AbandonQuest or AbandonQuest
        if not mark or not abandon then return end
        q.SetSelectedQuest(data.id)
        if q.GetSelectedQuest() ~= data.id then return end
        mark()
        local check = q.GetAbandonQuestName or GetAbandonQuestName
        if check and check() ~= entry.title then return end
        abandon()
    end,
}

function planning.createSettings(header, anchor)
    local settings = CreateFrame("Frame", nil, header)
    settings:SetSize(304, 409)
    settings:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -4)
    settings:SetFrameLevel(header:GetFrameLevel() + 15)
    settings:EnableMouse(true)
    surface(settings, {0.11, 0.079, 0.055, 1})
    if addon.Events then addon.Events.decorate(settings,"window") end
    buttonEdge(settings, 0.66, 0.48, 0.28)
    local heading = label(settings, "GameFontNormal", 280)
    heading:SetPoint("TOPLEFT", 12, -9)
    local spec = {{"advisor", "Наш трекер"}, {"other", "Другой аддон"}, {"classic", "Классический"}}
    local choices = {}
    for i, option in ipairs(spec) do
        local button = control(settings, "", 92, function()
            planning.setTrackerMode(option[1])
            settings.refresh()
        end)
        button:SetPoint("TOPLEFT", 10 + (i - 1) * 96, -27)
        button.edge = buttonEdge(button, 0.86, 0.68, 0.39)
        choices[i] = button
    end
    local routeOverlay = CreateFrame("CheckButton", nil, settings, "UICheckButtonTemplate")
    routeOverlay:SetSize(24, 24)
    routeOverlay:SetPoint("TOPLEFT", 8, -61)
    local overlayText = label(settings, "GameFontHighlightSmall", 260)
    overlayText:SetPoint("LEFT", routeOverlay, "RIGHT", 3, 0)
    routeOverlay:SetScript("OnClick", function(self)
        ForeverQuestAdvisorDB = ForeverQuestAdvisorDB or {}
        ForeverQuestAdvisorDB.hideMapRoute = not self:GetChecked()
        planning.refreshMapPanel()
    end)
    local gameMap = CreateFrame("CheckButton", nil, settings, "UICheckButtonTemplate")
    gameMap:SetSize(24, 24)
    gameMap:SetPoint("TOPLEFT", 8, -90)
    local gameMapText = label(settings, "GameFontHighlightSmall", 260)
    gameMapText:SetPoint("LEFT", gameMap, "RIGHT", 3, 0)
    gameMap:SetScript("OnClick", function(self)
        ForeverQuestAdvisorDB = ForeverQuestAdvisorDB or {}
        ForeverQuestAdvisorDB.useGameMap = self:GetChecked() or nil
        planning.applyMapBinding()
    end)
    local minimapBox = CreateFrame("CheckButton", nil, settings, "UICheckButtonTemplate")
    minimapBox:SetSize(24, 24)
    minimapBox:SetPoint("TOPLEFT", 8, -119)
    local minimapText = label(settings, "GameFontHighlightSmall", 260)
    minimapText:SetPoint("LEFT", minimapBox, "RIGHT", 3, 0)
    minimapBox:SetScript("OnClick", function(self)
        ForeverQuestAdvisorDB = ForeverQuestAdvisorDB or {}
        ForeverQuestAdvisorDB.originalMinimap = not self:GetChecked() or nil
        addon.UpdateMinimap()
        settings.refresh()
    end)
    local hdButton = control(settings, "", 92, planning.showHDInstaller)
    hdButton:SetPoint("TOPLEFT", 10, -148)
    local hdStatus = label(settings, "GameFontHighlightSmall", 184)
    hdStatus:SetPoint("LEFT", hdButton, "RIGHT", 4, 0)
    hdStatus:SetMaxLines(2)
    local mapButton = control(settings, "", 92, function()
        settings:Hide()
        local current = panel.selected
        if not current or mode == CHARACTER or mode == 4 then current = {} end
        planning.openQuestMap(current.routeQuest or current)
    end)
    mapButton:SetPoint("TOPLEFT", 10, -178)
    local align = control(settings, "", 284, function() planning.alignTracker() end)
    align:SetPoint("TOPLEFT", 10, -208)
    local smaller = control(settings, "-", 28, function()
        addon.ResizeMinimap(-10)
        settings.refresh()
    end)
    smaller:SetPoint("TOPLEFT", 106, -178)
    local larger = control(settings, "+", 28, function()
        addon.ResizeMinimap(10)
        settings.refresh()
    end)
    larger:SetPoint("TOPRIGHT", -10, -178)
    local size = label(settings, "GameFontHighlightSmall", 132)
    size:SetPoint("LEFT", smaller, "RIGHT", 0, 0)
    size:SetJustifyH("CENTER")
    local function option(key, top)
        local box = CreateFrame("CheckButton", nil, settings, "UICheckButtonTemplate")
        box:SetSize(24, 24)
        box:SetPoint("TOPLEFT", 10, top)
        box.caption = label(box, "GameFontHighlightSmall", 251)
        box.caption:SetPoint("LEFT", box, "RIGHT", 3, 0)
        box:SetHitRectInsets(0, -253, 0, 0)
        box:SetScript("OnClick", function(self)
            ForeverQuestAdvisorDB = ForeverQuestAdvisorDB or {}
            ForeverQuestAdvisorDB[key] = self:GetChecked() and true or nil
        end)
        return box
    end
    local accept = option("autoAccept", -241)
    local turn = option("autoTurnIn", -267)
    local hint = label(settings, "GameFontHighlightSmall", 281)
    hint:SetPoint("TOPLEFT", 13, -297)
    hint:SetTextColor(0.90, 0.75, 0.53)
    local ranks = control(settings, "", 284, planning.updateRanks)
    ranks:SetPoint("BOTTOM", 0, 42)
    local buffs = control(settings, "", 284, function()
        settings:Hide()
        addon.toggleBuffs(control,label,surface)
    end)
    buffs:SetPoint("BOTTOM",0,7)
    settings.refresh = function()
        buffs.label:SetText(L("Мировые бафы"))
        ranks.label:SetText(L("Обновить ранги на панелях"))
        local db = ForeverQuestAdvisorDB or {}
        accept:SetChecked(db.autoAccept)
        turn:SetChecked(db.autoTurnIn)
        accept.caption:SetText(L("Автопринятие заданий"))
        turn.caption:SetText(L("Автосдача заданий"))
        local cfg = EllesmereUIQuestTracker and EllesmereUIQuestTracker.Cfg
        local conflict = cfg and (cfg("autoAccept") or cfg("autoTurnIn"))
        hint:SetText(L(conflict and "Отключи автоматизацию заданий в EllesmereUI, чтобы управлять ею здесь."
            or "Shift — вручную. Выбор награды и оплату подтверждаешь сам."))
        heading:SetText(L("Трекер заданий"))
        overlayText:SetText(L("Карточка маршрута на карте"))
        gameMapText:SetText(L("Игровая карта на M и кнопках"))
        minimapText:SetText(L("Квадратная мини-карта"))
        hdButton.label:SetText(L("HD-карта"))
        local status = planning.hdStatus()
        hdStatus:SetText(L(status))
        if status == "HD-текстуры активны" then hdStatus:SetTextColor(0.60, 0.88, 0.71)
        else hdStatus:SetTextColor(0.79, 0.72, 0.62) end
        mapButton.label:SetText(L("Карта"))
        align.label:SetText(L("Выровнять под мини-картой"))
        align:SetEnabled(planning.trackerMode() == "advisor" and Minimap ~= nil)
        routeOverlay:SetChecked(not (ForeverQuestAdvisorDB and ForeverQuestAdvisorDB.hideMapRoute))
        gameMap:SetChecked(ForeverQuestAdvisorDB and ForeverQuestAdvisorDB.useGameMap)
        minimapBox:SetChecked(not (ForeverQuestAdvisorDB and ForeverQuestAdvisorDB.originalMinimap))
        local currentSize = addon.MinimapSize()
        size:SetText(L("Мини %d%%"):format(currentSize))
        smaller:SetEnabled(minimapBox:GetChecked() and currentSize > 80)
        larger:SetEnabled(minimapBox:GetChecked() and currentSize < 160)
        local tracker = planning.trackerMode()
        for i, option in ipairs(spec) do
            choices[i].label:SetText(L(option[2]))
            choices[i].edge:SetShown(tracker == option[1])
        end
    end
    settings:SetScript("OnShow", function(self)
        self:RegisterEvent("GLOBAL_MOUSE_DOWN")
        self.refresh()
    end)
    settings:SetScript("OnHide", function(self) self:UnregisterEvent("GLOBAL_MOUSE_DOWN") end)
    settings:SetScript("OnEvent", function(self)
        if not self:IsMouseOver() and not anchor:IsMouseOver() then self:Hide() end
    end)
    settings:Hide()
    return settings
end

StaticPopupDialogs.FOREVER_QUEST_ADVISOR_HD = {
    text = "%s",
    button1 = CLOSE,
    hasEditBox = true,
    editBoxWidth = 340,
    maxLetters = 255,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
    OnShow = function(self)
        local edit = self.editBox or (self.GetEditBox and self:GetEditBox()) or self.EditBox
        edit:SetText(planning.hdInstallerURL())
        edit:SetFocus()
        edit:HighlightText()
    end,
    EditBoxOnEscapePressed = function() StaticPopup_Hide("FOREVER_QUEST_ADVISOR_HD") end,
}

function planning.mountBags(parent,anchor)
    local tab,page,pages=1,1,1
    local function options()
        local state=market.storage()
        if not state then return nil,{},true end
        local now,cash,level=GetServerTime(),GetMoney(),UnitLevel("player")
        local rows,loading={},false
        if tab~=2 then rows,loading=market.bagOptions(state,now,cash,level,true,tab==3) end
        if tab~=1 then
            local extra,pending=market.specialOptions(state,now,cash,level,tab==3)
            for _,r in ipairs(extra) do rows[#rows+1]=r end
            loading=loading or pending
        end
        return state,rows,loading
    end
    local picker=CreateFrame("Frame",nil,parent)
    picker:SetFrameLevel(parent:GetFrameLevel()+80)
    picker:SetSize(356,246)
    picker:EnableMouse(true)
    surface(picker,{.05,.065,.06,1})
    buttonEdge(picker,.9,.67,.31)
    picker:Hide()
    local title=label(picker,"GameFontNormal",302)
    title:SetPoint("TOPLEFT",13,-12)
    local hint=label(picker,"GameFontHighlightSmall",329)
    hint:SetPoint("TOPLEFT",13,-66)
    hint:SetTextColor(.76,.88,.84)
    local close=control(picker,"×",24,function() picker:Hide() end)
    close:SetSize(24,22)
    close:SetPoint("TOPRIGHT",-6,-6)
    local choices={}
    for i=1,3 do
        local c=control(picker,"",336,function(self)
            if self.item then auctionSearch(self.item) end
        end)
        c:SetPoint("TOPLEFT",10,-89-(i-1)*59)
        c:SetHeight(55)
        c.fill:SetColorTexture(i==1 and .085 or .12,i==1 and .21 or .115,.105,1)
        c.icon=c:CreateTexture(nil,"ARTWORK")
        c.icon:SetSize(34,34)
        c.icon:SetPoint("LEFT",9,0)
        c.name=label(c,"GameFontNormal",222)
        c.name:SetPoint("TOPLEFT",51,-8)
        c.name:SetWordWrap(false)
        c.gain=label(c,"GameFontHighlight",53)
        c.gain:SetPoint("TOPRIGHT",-9,-8)
        c.gain:SetJustifyH("RIGHT")
        c.gain:SetTextColor(.51,1,.75)
        c.cost=label(c,"GameFontHighlightSmall",279)
        c.cost:SetPoint("BOTTOMLEFT",51,9)
        c.cost:SetWordWrap(false)
        c:SetScript("OnEnter",function(self)
            GameTooltip:SetOwner(self,"ANCHOR_LEFT")
            GameTooltip:AddLine(self.item.name)
            local r=self.item
            if r.category then
                GameTooltip:AddLine(r.category,.56,1,.8)
                if r.restricted then GameTooltip:AddLine(L("Для другого класса"),1,.58,.35)
                elseif r.loss and r.loss>0 then
                    GameTooltip:AddLine(L("Замена сумки %d отнимет %d обычных ячеек"):format(r.slot,r.loss),1,.64,.32,true)
                elseif r.slot then GameTooltip:AddLine(L("Сумка %d  /  %d яч."):format(r.slot,r.gain and r.size-r.gain or 0)) end
            end
            GameTooltip:AddLine(self.item.price and planning.priceAge(self.item) or L("Нет свежей цены. Проверить на аукционе"),.8,.85,.85)
            if self.item.price and not self.item.affordable then
                GameTooltip:AddLine(L("Не хватает").."  "..rewardCoins(math.max(0,self.item.price-GetMoney())),1,.65,.38)
            end
            GameTooltip:AddLine(L("Поиск на аукционе"),.5,1,.78)
            GameTooltip:Show()
        end)
        c:SetScript("OnLeave",GameTooltip_Hide)
        choices[i]=c
    end
    local redraw
    local tabs={}
    for i,caption in ipairs({"Обычные","По профессии","Все сумки"}) do
        tabs[i]=control(picker,L(caption),110,function() tab=i;page=1;redraw() end)
        tabs[i]:SetHeight(24)
        tabs[i]:SetPoint("TOPLEFT",10+(i-1)*113,-33)
    end
    local prev=control(picker,"<",36,function() page=math.max(1,page-1);redraw() end)
    local nextPage=control(picker,">",36,function() page=math.min(pages,page+1);redraw() end)
    local counter=label(picker,"GameFontNormalSmall",90)
    prev:SetPoint("BOTTOMLEFT",10,6)
    nextPage:SetPoint("BOTTOMRIGHT",-10,6)
    counter:SetPoint("BOTTOM",0,14)
    counter:SetJustifyH("CENTER")
    redraw=function()
        local s,rows,loading=options()
        title:SetText(L("Сумки").."    "..(s and L("Свободно %d из %d"):format(s.free,s.total) or ""))
        local msg=loading and "Данные загружаются" or not s and "Данные загружаются"
            or not s.small and "Нет обычных сумок для замены."
            or (ForeverQuestAdvisorDB and ForeverQuestAdvisorDB.fullMarketAt or 0)>GetServerTime()-86400 and "В свежем скане нет подходящих улучшений."
            or "Для цен на сумки запусти полный скан аукциона."
        for i,t in ipairs(tabs) do t.fill:SetColorTexture(i==tab and .37 or .13,i==tab and .24 or .11,.08,1) end
        pages=math.max(1,math.ceil(#rows/3))
        page=math.min(page,pages)
        prev:SetShown(pages>1);nextPage:SetShown(pages>1);counter:SetShown(pages>1)
        prev:SetEnabled(page>1);nextPage:SetEnabled(page<pages)
        counter:SetText(page.." / "..pages)
        if tab==2 and not loading then msg="Нет подходящих специальных сумок" end
        local info=tab==1 and s and s.slot and L("Сумка %d  /  %d яч."):format(s.slot,s.small) or L("По назначению")
        hint:SetText(rows[1] and (info.."    "..L("ЛКМ по сумке — поиск на аукционе")) or L(msg))
        picker:SetHeight(99+59*math.min(3,#rows)+(pages>1 and 36 or 0))
        for i,c in ipairs(choices) do
            local r=rows[i+(page-1)*3]
            c.item=r
            c:SetShown(r~=nil)
            if r then
                c.icon:SetTexture(r.icon or 134400)
                c.name:SetText(r.name)
                planning.fit(c.name,222)
                c.gain:SetText(r.gain and ("%+d"):format(r.gain) or r.size and L("%d яч."):format(r.size) or "?")
                c.gain:SetTextColor(.56,r.gain and r.gain<=0 and .63 or 1,.78)
                local text=r.price and rewardCoins(r.price) or L("Нет цены")
                if r.category then
                    local note=r.restricted and L("Для другого класса") or r.loss and r.loss>0 and L("-%d обычн."):format(r.loss) or ""
                    text=r.category.."   "..text.."   |cffffb57a"..note.."|r"
                elseif r.size then
                    text=L("%d яч."):format(r.size).."   "..text
                    if r.price and r.gain and r.gain>0 then text=text.."   "..L("За ячейку").." "..rewardCoins(math.ceil(r.price/r.gain)) end
                end
                c.cost:SetText(text)
                planning.fit(c.cost,279)
                c.name:SetTextColor(1,r.affordable==false and .55 or .85,r.affordable==false and .38 or .48)
            end
        end
    end
    local b=control(parent,"",143,function()
        picker:SetShown(not picker:IsShown())
    end)
    b:SetHeight(22)
    b:SetPoint("RIGHT",anchor,"LEFT",-6,0)
    picker:SetPoint("TOPRIGHT",b,"BOTTOMRIGHT",0,-3)
    picker:SetScript("OnShow",redraw)
    picker.refresh=redraw
    picker:SetScript("OnHide",GameTooltip_Hide)
    b:SetScript("OnHide",function() picker:Hide() end)
    parent.bags=picker
    local function refresh()
        local s=market.storage()
        local low=s and s.small and (s.small==0 or s.free<=math.max(3,math.floor(s.total*.1)))
        b.label:SetText("|TInterface\\Icons\\INV_Misc_Bag_08:16:16|t "..L("Сумки")..(low and " !" or ""))
        b.label:SetTextColor(1,low and .69 or .92,low and .25 or .78)
    end
    b:SetScript("OnShow",refresh)
    for _,e in ipairs({"BAG_UPDATE_DELAYED","PLAYER_MONEY","GET_ITEM_INFO_RECEIVED"}) do b:RegisterEvent(e) end
    b:SetScript("OnEvent",function(self,event,unit)
        if event=="GET_ITEM_INFO_RECEIVED" and market.bagSizes[unit]==nil and not market.specialBags[unit] then return end
        if not self:IsVisible() or self.pending then return end
        self.pending=true
        C_Timer.After(.3,function()
            refresh()
            if picker:IsVisible() then redraw() end
            self.pending=nil
        end)
    end)
    refresh()
    return b
end

local function createPanel()
    panel = CreateFrame("Frame", "ForeverQuestAdvisorFrame", UIParent)
    panel:SetSize(712, 478)
    panel:SetPoint("CENTER", 0, 27)
    panel:SetFrameStrata("DIALOG")
    panel:SetClampedToScreen(true)
    panel:EnableMouse(true)
    panel:SetMovable(true)
    local shell = surface(panel, {0.56, 0.39, 0.21, 1})
    local inset = panel:CreateTexture(nil, "BORDER")
    inset:SetPoint("TOPLEFT", shell, "TOPLEFT", 1, -1)
    inset:SetPoint("BOTTOMRIGHT", shell, "BOTTOMRIGHT", -1, 1)
    inset:SetColorTexture(0.068, 0.046, 0.032, 1)
    if addon.Events then addon.Events.decorate(panel,"shell") end

    local header = CreateFrame("Frame", nil, panel)
    header:SetPoint("TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", -1, -1)
    header:SetHeight(41)
    surface(header, {0.153, 0.095, 0.053, 1})
    if addon.Events then addon.Events.decorate(header,"advisorHeader") end
    header:EnableMouse(true)
    if addon.Events then addon.Events.decorate(panel,"window") end
    header:RegisterForDrag("LeftButton")
    header:SetScript("OnDragStart", function() panel:StartMoving() end)
    header:SetScript("OnDragStop", function() panel:StopMovingOrSizing() end)
    local title = label(header, "GameFontNormalHuge")
    title:SetPoint("LEFT", 19, 0)
    title:SetText(L("Куда дальше"))
    title:SetTextColor(0.99, 0.82, 0.53)
    local close = control(header, "×", 27, function() panel:Hide() end)
    close:SetPoint("RIGHT", -12, 0)
    local refresh = iconControl(header, "Spell_Nature_TimeStop", "Обновить список", 27, render)
    refresh:SetPoint("RIGHT", close, "LEFT", -5, 0)
    local preferences = iconControl(header, "INV_Misc_Gear_01", "Настройки", 27, function()
        panel.settings:SetShown(not panel.settings:IsShown())
    end)
    preferences:SetPoint("RIGHT", refresh, "LEFT", -5, 0)
    panel.settings = planning.createSettings(header, preferences)
    local atlas = iconControl(header, "INV_Misc_Map_01", "Карта", 27, function()
        local current = panel.selected
        if not current or mode == CHARACTER or mode == 4 then current = {} end
        planning.openQuestMap(current.routeQuest or current)
    end)
    atlas:SetPoint("RIGHT", preferences, "LEFT", -5, 0)
    local languageMenu = CreateFrame("Frame", nil, header)
    languageMenu:SetFrameLevel(header:GetFrameLevel() + 10)
    languageMenu:SetSize(128, 128)
    surface(languageMenu, {0.11, 0.075, 0.046, 1})
    if addon.Events then addon.Events.decorate(languageMenu,"menu") end
    local languageButton = control(header, addon.GetLanguage().badge, 53, function()
        languageMenu:SetShown(not languageMenu:IsShown())
    end)
    languageButton:SetPoint("RIGHT", atlas, "LEFT", -6, 0)
    if addon.Events then addon.Events.attach(panel,header,languageButton,control,label,surface) end
    if addon.Legacy then addon.Legacy.attach(panel,header,languageButton,control) end
    languageButton.label:SetPoint("CENTER", -5, 0)
    for i, tilt in ipairs({-math.pi / 4, math.pi / 4}) do
        local mark = languageButton:CreateTexture(nil, "ARTWORK")
        mark:SetPoint("RIGHT", -15 + (i - 1) * 3, 0)
        mark:SetSize(5, 2)
        mark:SetColorTexture(0.65, 0.79, 0.86, 1)
        mark:SetRotation(tilt)
    end
    buttonEdge(languageButton, 0.31, 0.55, 0.65)
    languageButton:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L("Язык интерфейса"))
        GameTooltip:Show()
    end)
    languageButton:SetScript("OnLeave", GameTooltip_Hide)
    languageMenu:SetPoint("TOPRIGHT", languageButton, "BOTTOMRIGHT", 0, -4)
    local choices = {}
    for i, language in ipairs(addon.languages) do
        local caption = language.id == "auto" and L(language.name) or language.name
        local choice = control(languageMenu, caption, 120, function()
            languageMenu:Hide()
            if InCombatLockdown() then print(L("Сменить язык после боя.")); return end
            ForeverQuestAdvisorDB = ForeverQuestAdvisorDB or {}
            ForeverQuestAdvisorDB.language = language.id
            updateLocale()
        end)
        choice:SetPoint("TOP", 0, -4 - (i - 1) * 30)
        choice.edge = buttonEdge(choice, 0.48, 0.86, 0.74)
        choice.edge:SetShown((ForeverQuestAdvisorDB and ForeverQuestAdvisorDB.language or "auto") == language.id)
        choices[i] = choice
    end
    languageMenu:Hide()
    panel:HookScript("OnHide", function() languageMenu:Hide(); panel.settings:Hide() end)
    tinsert(UISpecialFrames, panel:GetName())

    panel.tabs = {}
    for i, name in ipairs(modes) do
        local tab = control(panel, L(name), 133, function()
            if i==3 then
                if mode~=4 and mode~=3 then planning.slotFilter=nil end
                setMode(4)
                panel.openGear(1)
            else setMode(i) end
        end)
        tab:SetShown(i~=4)
        tab:SetPoint("TOPLEFT",14+(i-1-(i>4 and 1 or 0))*137,-49)
        tab.edge = buttonEdge(tab, 0.90, 0.68, 0.36)
        panel.tabs[i] = tab
    end
    panel.status = label(panel, "GameFontHighlightSmall", 684)
    panel.status:SetPoint("TOPLEFT", 15, -86)
    panel.status:SetTextColor(0.68, 0.77, 0.83)
    panel.status:SetWordWrap(false)
    local scopes = {}
    for i = 1, 3 do
        local button = control(panel, "", 101, function()
            if not planning.tabs[mode] then return end
            planning.scope[mode] = i
            page, selectedID = 1, nil
            render()
        end)
        button:SetSize(101, 20)
        button:SetPoint("TOPLEFT", 14 + (i - 1) * 105, -82)
        button.edge = buttonEdge(button, 0.82, 0.60, 0.32)
        scopes[i] = button
    end
    local menu=CreateFrame("Frame",nil,panel)
    menu:SetSize(345,305)
    menu:SetFrameLevel(panel:GetFrameLevel()+65)
    menu:EnableMouse(true)
    surface(menu,{.087,.064,.046,1})
    if addon.Events then addon.Events.decorate(menu,"menu") end
    buttonEdge(menu,.78,.55,.24)
    menu:Hide()
    local filter=control(panel,"",155,function() menu:SetShown(not menu:IsShown()) end)
    filter:SetSize(155,22)
    filter:SetPoint("TOPLEFT",14,-80)
    menu:SetPoint("TOPLEFT",filter,"BOTTOMLEFT",0,-3)
    local arrow=filter:CreateTexture(nil,"OVERLAY")
    arrow:SetSize(21,21)
    arrow:SetPoint("RIGHT",-2,0)
    arrow:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up")
    local icons={[0]="INV_Misc_Bag_08",[1]="INV_Helmet_03",[2]="INV_Jewelry_Necklace_01",[3]="INV_Shoulder_02",
        [5]="INV_Chest_Cloth_17",[6]="INV_Belt_03",[7]="INV_Pants_03",[8]="INV_Boots_03",[9]="INV_Bracer_03",
        [10]="INV_Gauntlets_04",[11]="INV_Jewelry_Ring_03",[13]="INV_Misc_Orb_01",[15]="INV_Misc_Cape_18",
        [16]="INV_Sword_04",[17]="INV_Shield_04",[18]="INV_Weapon_Bow_07"}
    local function decorate(b,slot)
        b.label:ClearAllPoints()
        b.label:SetPoint("LEFT",30,0)
        b.label:SetJustifyH("LEFT")
        b.label:SetWidth(b:GetWidth()-53)
        b.symbol=b:CreateTexture(nil,"ARTWORK")
        b.symbol:SetPoint("LEFT",6,0)
        b.symbol:SetSize(18,18)
        b.symbol:SetTexCoord(.07,.93,.07,.93)
        b.symbol:SetTexture("Interface\\Icons\\"..icons[slot])
    end
    decorate(filter,0)
    local choices={}
    for i,slot in ipairs({0,1,2,3,15,5,9,10,6,7,8,11,13,16,17,18}) do
        local choice=control(menu,L(planning.slotNames[slot] or "Все слоты"),163,function()
            planning.slotFilter=slot~=0 and slot or nil
            if panel.filterGear then panel.filterGear() end
            page,selectedID=1,nil
            menu:Hide()
            render()
        end)
        choice:SetSize(163,33)
        choice:SetPoint("TOPLEFT",7+((i-1)%2)*168,-8-math.floor((i-1)/2)*36)
        decorate(choice,slot)
        choice.mark=choice:CreateTexture(nil,"OVERLAY")
        choice.mark:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
        choice.mark:SetSize(21,21)
        choice.mark:SetPoint("RIGHT",-2,0)
        choices[slot]=choice
    end
    menu:SetScript("OnShow",function(self)
        self:RegisterEvent("GLOBAL_MOUSE_DOWN")
        for slot,b in pairs(choices) do
            local selected=slot==(planning.slotFilter or 0)
            b.mark:SetShown(selected)
            if selected then b.fill:SetColorTexture(.15,.295,.23,1);b.label:SetTextColor(.68,1,.84)
            else b.fill:SetColorTexture(.177,.126,.086,1);b.label:SetTextColor(.97,.84,.65) end
        end
    end)
    menu:SetScript("OnEvent",function(self)
        if not self:IsMouseOver() and not filter:IsMouseOver() then self:Hide() end
    end)
    menu:SetScript("OnHide",function(self) self:UnregisterEvent("GLOBAL_MOUSE_DOWN") end)
    panel:HookScript("OnHide",function() menu:Hide() end)
    local function collect(done,alive)
        if InCombatLockdown() then done({});return end
        local context=questContext(true)
        local quests,active=activeRows(context,true)
        addGearRoutes(quests,active,context)
        planning.gearQuests(context,active,2,alive,function(found)
            for _,q in ipairs(found) do quests[#quests+1]=q end
            done(quests)
        end)
    end
    local toggle,ench=addon.workshop.mount(panel,control,label,surface,rewardCoins,auctionSearch,planning,playerRole,gearUpgrade,menu,
        auctionRows,collect,slots,setMode,showPoint)
    panel.workshop=ench
    local bags=planning.mountBags(panel,toggle)
    ench:HookScript("OnShow",function()
        panel.card:Hide()
        for _,b in ipairs(panel.rows) do b:Hide() end
    end)
    ench:HookScript("OnHide",function()
        panel.card:Show()
    end)
    panel:HookScript("OnHide",function() planning.gearFocus(false);planning.slotFilter=nil end)
    local fast=control(panel,L("Только шмот"),114,function()
        local problem=market.query(auctionOpen,true)
        if problem then print(problem) end
    end)
    fast:SetHeight(21)
    fast:SetPoint("LEFT",filter,"RIGHT",4,0)
    local scan=control(panel,L("Полный скан"),132,function()
        if market.native then market.cancelNative();return end
        local problem=market.query(auctionOpen)
        if problem then panel.status:SetText(problem);print(problem) end
    end)
    scan:SetSize(132,21)
    local bar=CreateFrame("Frame",nil,panel)
    bar:SetPoint("TOPLEFT",14,-80)
    bar:SetSize(260,22)
    surface(bar,{.045,.060,.055,1})
    local fill=bar:CreateTexture(nil,"ARTWORK")
    fill:SetPoint("LEFT",1,0)
    fill:SetHeight(20)
    fill:SetColorTexture(.105,.37,.295,1)
    local phase=label(bar,"GameFontHighlightSmall",190)
    phase:SetPoint("LEFT",9,0)
    local timer=label(bar,"GameFontHighlightSmall",52)
    timer:SetPoint("RIGHT",-9,0)
    timer:SetJustifyH("RIGHT")
    timer:SetTextColor(1,.84,.53)
    bar:Hide()
    scan:SetScript("OnHide",function()
        bar:Hide()
        panel.status:Show()
    end)
    scan:SetScript("OnUpdate",function(self,elapsed)
        self.tick=(self.tick or 0)+elapsed
        if self.tick<.1 then return end
        self.tick=0
        local fraction,caption,remaining=market.scanStatus()
        bar:SetShown(fraction~=nil)
        filter:SetShown(fraction==nil and mode==4)
        fast:SetShown(fraction==nil and mode==4)
        if fraction then menu:Hide() end
        panel.status:SetShown(fraction==nil)
        if fraction then
            fill:SetWidth(math.max(1,258*fraction))
            phase:SetText(caption)
            planning.fit(phase,189)
            timer:SetText(remaining)
        end
    end)
    scan:SetPoint("LEFT",fast,"RIGHT",4,0)
    panel.updateScopes = function()
        planning.gearFocus(mode==4 or mode==3)
        toggle:SetShown(mode==4 or mode==3)
        bags:SetShown(mode==4)
        fast:SetShown(mode==4 and not bar:IsShown())
        fast:SetEnabled(not market.native and not market.pending)
        if mode~=4 then ench:Hide() end
        scan:SetShown(mode==4)
        scan:SetEnabled(not market.pending)
        scan.label:SetText(L(market.native and "Отменить" or "Полный скан"))
        filter:SetShown(mode==4 and not bar:IsShown())
        filter.label:SetText(L(planning.slotNames[planning.slotFilter] or "Все слоты"))
        filter.symbol:SetTexture("Interface\\Icons\\"..icons[planning.slotFilter or 0])
        if mode~=4 then menu:Hide() end
        local captions = planning.tabs[mode]
        for i, button in ipairs(scopes) do
            local caption = captions and captions[i]
            local selected = planning.scope[mode] == i
            button:SetShown(caption ~= nil)
            button.edge:SetShown(selected)
            button.label:SetText(caption and L(caption) or "")
            planning.fit(button.label,94)
            button.fill:SetColorTexture(selected and 0.33 or 0.15,
                selected and 0.21 or 0.10, selected and 0.11 or 0.067, 1)
        end
        local left = mode==4 and 430 or captions and 18 + #captions * 105 or 15
        panel.status:ClearAllPoints()
        if mode==4 then panel.status:SetPoint("BOTTOMLEFT",390,21)
        else panel.status:SetPoint("TOPLEFT",left,-86) end
        panel.status:SetWidth(mode==4 and 105 or (mode==3 and 580 or 698)-left)
    end

    if addon.Events then addon.Events.decorate(panel,"advisorSnow") end
    panel.rows = {}
    for i = 1, ROW_COUNT do
        local button = CreateFrame("Button", nil, panel)
        button:SetSize(345, 38)
        button:SetPoint("TOPLEFT", 14, -106 - (i - 1) * 40)
        button.base = i % 2 == 0 and {0.108, 0.078, 0.056, 1} or {0.139, 0.100, 0.071, 1}
        button.fill = surface(button, button.base)
        if addon.Events then addon.Events.decorate(button,"trackerRow",button.fill) end
        surface(button, {0.82, 0.61, 0.34, 0.14}, "HIGHLIGHT")
        button.rail = button:CreateTexture(nil, "ARTWORK")
        button.rail:SetPoint("TOPLEFT", 0, -6)
        button.rail:SetPoint("BOTTOMLEFT", 0, 6)
        button.rail:SetWidth(2)
        button.art=button:CreateTexture(nil,"ARTWORK")
        button.art:SetSize(32,32)
        button.art:SetPoint("LEFT",7,0)
        button.art:SetTexCoord(.07,.93,.07,.93)
        button.title = label(button, "GameFontHighlight", 325)
        button.title:SetPoint("TOPLEFT", 10, -5)
        button.title:SetWordWrap(false)
        button.detail = label(button, "GameFontHighlightSmall", 325)
        button.detail:SetPoint("TOPLEFT", 10, -21)
        button.detail:SetTextColor(0.70, 0.79, 0.86)
        button.detail:SetWordWrap(false)
        button.rewardBox = CreateFrame("Frame", nil, button)
        button.rewardBox:SetSize(121, 16)
        button.rewardBox:SetPoint("BOTTOMRIGHT", -5, 2)
        surface(button.rewardBox, {0.031, 0.058, 0.082, 0.72})
        local amount = label(button.rewardBox, "GameFontHighlight", 113)
        amount:SetPoint("RIGHT", -5, 0)
        amount:SetJustifyH("RIGHT")
        amount:SetWordWrap(false)
        button.rewardBox.amount = amount
        button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        button:EnableMouseWheel(true)
        button:SetScript("OnMouseWheel", function(_, delta) turnPage(delta < 0 and 1 or -1) end)
        button:SetScript("OnClick", function(self, mouse)
            if not self.data then return end
            if mode ~= 4 and mode ~= CHARACTER and addon.LinkQuest(self.data, mouse) then return end
            drawDetails(self.data)
            if mouse == "RightButton" and mode ~= 4 and mode ~= CHARACTER then
                local row = self.data
                if row.leg then planning.beginTrip(planning.tripStep(row, questContext(false)))
                elseif row.category ~= "gear" or row.routeQuest then startNavigation(row.routeQuest or row) end
            end
        end)
        button:SetScript("OnEnter", function(self)
            local row = self.data
            local item = row and (mode == 3 and row.upgrade or row)
            if not (item and item.link and (mode == 4 or mode == CHARACTER or mode == 3)) then return end
            compareItem(self, item)
        end)
        button:SetScript("OnLeave", GameTooltip_Hide)
        panel.rows[i] = button
    end

    panel.previous = control(panel, "‹", 29, function() turnPage(-1) end)
    panel.previous:SetPoint("BOTTOMLEFT", 14, 12)
    panel.next = control(panel, "›", 29, function() turnPage(1) end)
    panel.next:SetPoint("LEFT", panel.previous, "RIGHT", 65, 0)
    panel.pageNumber = label(panel, "GameFontHighlightSmall")
    panel.pageNumber:SetPoint("CENTER", panel.previous, "CENTER", 47, 0)
    local coffee = iconControl(panel, "INV_Drink_05", "Благодарность в чате", 28, function()
        print("|cffffcf78Forever Quest Advisor|r  " .. L("Спасибо за отзывы и найденные ошибки. Хорошей дороги по Азероту! — Очкобус Парк"))
    end)
    coffee:SetPoint("LEFT", panel.next, "RIGHT", 12, 0)
    local whispers = control(panel,"|TInterface\\Icons\\INV_Letter_15:16:16|t  "..L("Сообщения"),180,addon.Whispers.toggle)
    whispers:SetScript("OnEnter",function(self)
        GameTooltip:SetOwner(self,"ANCHOR_TOP")
        GameTooltip:AddLine(L("Личные сообщения"))
        GameTooltip:AddLine(L("Друзья, каналы и личные сообщения. Открыть — /fqa chat"),.92,.84,.69,true)
        GameTooltip:Show()
    end)
    whispers:SetScript("OnLeave",GameTooltip_Hide)
    whispers:SetPoint("LEFT",coffee,"RIGHT",8,0)
    addon.Whispers.badge=label(whispers,"GameFontNormalSmall")
    addon.Whispers.badge:SetPoint("LEFT",whispers,"RIGHT",5,0)
    addon.Whispers.updateBadge()
    local original = iconControl(panel, "INV_Misc_Book_09", "Обычный журнал", 29, showDefaultJournal)
    original:SetPoint("BOTTOMRIGHT", -14, 12)
    local bind = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
    bind:SetSize(23, 23)
    bind:SetPoint("RIGHT", original, "LEFT", -153, 0)
    local bindLabel = label(panel, "GameFontHighlightSmall")
    bindLabel:SetPoint("LEFT", bind, "RIGHT", 2, 0)
    local key = GetBindingKey("TOGGLEQUESTLOG")
    bindLabel:SetText(key and L("Обзор на %s"):format(key) or L("Назначь клавишу журналу"))
    panel.updateTrackerBinding = function()
        bind:SetEnabled(key ~= nil)
        bind:SetChecked(not ForeverQuestAdvisorDB or ForeverQuestAdvisorDB.journalKey ~= false)
    end
    panel.updateTrackerBinding()
    bind:SetScript("OnClick", function(self)
        if InCombatLockdown() then
            self:SetChecked(not ForeverQuestAdvisorDB or ForeverQuestAdvisorDB.journalKey ~= false)
            return
        end
        ForeverQuestAdvisorDB = ForeverQuestAdvisorDB or {}
        ForeverQuestAdvisorDB.journalKey = not not self:GetChecked()
        applyJournalBinding()
    end)

    local card = CreateFrame("Frame", nil, panel)
    panel.card = card
    card:SetPoint("TOPLEFT", 369, -106)
    card:SetPoint("BOTTOMRIGHT", -14, 54)
    surface(card, {0.115, 0.080, 0.054, 1})
    if addon.Events then addon.Events.decorate(card,"card") end
    card.accent = card:CreateTexture(nil, "ARTWORK")
    card.accent:SetPoint("TOPLEFT", 0, 0)
    card.accent:SetPoint("TOPRIGHT", 0, 0)
    card.accent:SetHeight(2)
    local scroll=CreateFrame("ScrollFrame",nil,card)
    scroll:SetPoint("TOPLEFT",16,-12)
    scroll:SetSize(297,210)
    local body=CreateFrame("Frame",nil,scroll)
    body:SetSize(297,210)
    scroll:SetScrollChild(body)
    local thumb=scroll:CreateTexture(nil,"OVERLAY")
    thumb:SetWidth(2)
    thumb:SetColorTexture(.96,.75,.39,.85)
    function card:layoutBody()
        local width=self.preview:IsShown() and 183 or 297
        local height=math.max(100,self:GetHeight()-12-55-8-self.note:GetStringHeight())
        self.preview:SetHeight(math.min(226,height))
        scroll:SetSize(width+4,height)
        body:SetWidth(width)
        self.kicker:SetWidth(width)
        local bottom=19+self.heading:GetStringHeight()+6+self.summary:GetStringHeight()
            +(self.wallet:IsShown() and 13 or 6)+self.reward:GetStringHeight()+9+self.objectives:GetStringHeight()+4
        body:SetHeight(math.max(height,bottom))
        local limit=math.max(0,bottom-height)
        local key=table.concat({self.heading:GetText() or "",self.objectives:GetText() or ""},"|")
        scroll.offset=self.bodyKey==key and math.min(scroll.offset or 0,limit) or 0
        self.bodyKey=key
        scroll.limit=limit
        thumb:SetShown(limit>0)
        thumb:SetHeight(height*height/math.max(height,bottom))
        scroll:move(0)
    end
    function scroll:move(delta)
        self.offset=math.max(0,math.min(self.limit or 0,(self.offset or 0)-delta*32))
        self:SetVerticalScroll(self.offset)
        thumb:SetPoint("TOPRIGHT",0,-self.offset*self:GetHeight()/body:GetHeight())
    end
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel",scroll.move)
    card.kicker = label(body, "GameFontHighlightSmall", 297)
    card.kicker:SetPoint("TOPLEFT", 0, 0)
    card.heading = label(body, "GameFontNormalLarge", 297)
    card.heading:SetPoint("TOPLEFT", 0, -19)
    card.heading:SetTextColor(0.99, 0.83, 0.57)
    card.summary = label(body, "GameFontHighlight", 297)
    card.summary:SetPoint("TOPLEFT", card.heading, "BOTTOMLEFT", 0, -6)
    card.summary:SetTextColor(0.71, 0.81, 0.87)
    card.reward = label(body, "GameFontHighlight", 297)
    card.reward:SetPoint("TOPLEFT", card.summary, "BOTTOMLEFT", 0, -10)
    card.reward:SetTextColor(0.63, 0.93, 0.76)
    card.priceBand=body:CreateTexture(nil,"BORDER")
    card.priceBand:SetColorTexture(.26,.18,.086,.85)
    card.priceBand:SetPoint("TOPLEFT",card.reward,"TOPLEFT",-6,6)
    card.priceBand:SetSize(182,25)
    card.wallet=label(card,"GameFontHighlightSmall",119)
    card.wallet:SetJustifyH("RIGHT")
    card.wallet:SetPoint("BOTTOMRIGHT",-16,24)
    card.objectives = label(body, "GameFontHighlightSmall", 297)
    card.objectives:SetPoint("TOPLEFT", card.reward, "BOTTOMLEFT", 0, -9)

    card.objectives:SetSpacing(3)
    card.note = label(card, "GameFontHighlightSmall", 297)
    card.note:SetPoint("BOTTOMLEFT", 16, 55)
    card.note:SetTextColor(0.87, 0.75, 0.51)
    card.previewText = {card.heading, card.summary, card.reward, card.objectives}
    card.preview = CreateFrame("Frame", nil, card)
    card.preview:SetPoint("TOPRIGHT", -10, -12)
    card.preview:SetSize(107, 226)
    surface(card.preview, {0.037, 0.062, 0.079, 1})
    card.hero = CreateFrame("DressUpModel", nil, card.preview)
    card.hero:SetPoint("TOPLEFT", 2, -10)
    card.hero:SetPoint("BOTTOMRIGHT", -2, 2)
    card.hero:SetKeepModelOnHide(true)
    if addon.Events then addon.Events.decorate(card.preview,"portrait",card.hero) end
    card.hero:SetScript("OnModelLoaded", function(self)
        C_Timer.After(0, function() tryCardItem(self) end)
    end)
    card.hero:SetScript("OnShow", function(self)
        C_Timer.After(0, function() tryCardItem(self) end)
    end)
    card.target = CreateFrame("PlayerModel", nil, card.preview)
    card.target:SetPoint("TOPLEFT", 2, -2)
    card.target:SetPoint("BOTTOMRIGHT", -2, 2)
    card.target:SetPortraitZoom(0.35)
    card.itemButton = CreateFrame("Button", nil, card.preview)
    card.itemButton:SetFrameLevel(card.hero:GetFrameLevel() + 2)
    card.itemButton:SetPoint("BOTTOMRIGHT", -5, 6)
    card.itemButton:SetSize(36, 36)
    card.itemButton.icon = card.itemButton:CreateTexture(nil, "ARTWORK")
    card.itemButton.icon:SetAllPoints()
    card.itemButton:SetScript("OnEnter", function(self) compareItem(self, self.item) end)
    card.itemButton:SetScript("OnLeave", GameTooltip_Hide)
    card.compareArrow = card.itemButton:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    card.compareArrow:SetPoint("RIGHT", card.itemButton, "LEFT", -2, 0)
    card.compareArrow:SetText("›")
    card.wornItems = {}
    for index = 1, 2 do
        local tile = CreateFrame("Button", nil, card.preview)
        tile:SetFrameLevel(card.hero:GetFrameLevel() + 2)
        tile:SetPoint("BOTTOMRIGHT", -49 - (index - 1) * 29, 6)
        tile:SetSize(25, 25)
        tile.icon = tile:CreateTexture(nil, "ARTWORK")
        tile.icon:SetAllPoints()
        tile:SetScript("OnEnter", function(self)
            if not self.link then return end
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            GameTooltip:SetHyperlink(self.link)
            GameTooltip:AddLine(L("Сейчас надето"), 0.63, 0.93, 0.76)
            GameTooltip:Show()
        end)
        tile:SetScript("OnLeave", GameTooltip_Hide)
        card.wornItems[index] = tile
    end
    card.preview:Hide()
    card.primary = control(card, L("Поставить метку"), 148, function()
        if InCombatLockdown() then return end
        if not panel.selected then
            if mode == 1 and planning.scope[1] == 1 then
                planning.scope[1], page, selectedID = 2, 1, nil
                render()
            end
            return
        end
        if mode == 4 or mode == CHARACTER then
            auctionSearch(panel.selected)
        else
            if panel.selected.leg then planning.beginTrip(planning.tripStep(panel.selected, questContext(false)))
            else startNavigation(panel.selected.routeQuest or panel.selected) end
        end
    end)
    card.primary.fill:SetColorTexture(0.37, 0.23, 0.105, 1)
    buttonEdge(card.primary, 0.85, 0.63, 0.33)
    card.primary:SetPoint("BOTTOMLEFT", 16, 16)
    card.track = control(card, L("Отслеживать"), 132, function()
        local row = panel.selected
        if not row or not row.active or InCombatLockdown() then return end
        if C_QuestLog.GetQuestWatchType(row.id) then C_QuestLog.RemoveQuestWatch(row.id)
        else C_QuestLog.AddQuestWatch(row.id) end
        drawDetails(row)
    end)
    card.track:SetPoint("BOTTOMRIGHT", -16, 16)
    buttonEdge(card.track, 0.27, 0.40, 0.49)
    panel.updateLanguage = function()
        title:SetText(L("Куда дальше"))
        languageButton.label:SetText(addon.GetLanguage().badge)
        if addon.Events and addon.Events.reload then addon.Events.reload() end
        if addon.Legacy then addon.Legacy.refresh() end
        bindLabel:SetText(key and L("Обзор на %s"):format(key) or L("Назначь клавишу журналу"))
        for i, name in ipairs(modes) do panel.tabs[i].label:SetText(L(name)) end
        panel.settings.refresh()
        local preference = ForeverQuestAdvisorDB and ForeverQuestAdvisorDB.language or "auto"
        for i, language in ipairs(addon.languages) do
            choices[i].edge:SetShown(preference == language.id)
            choices[i].label:SetText(language.id == "auto" and L(language.name) or language.name)
        end
    end
end

local MINI_WIDTH, MINI_ROWS, MINI_HEIGHT = 342, 10, 478
local compact, navigation, destination, arrival
local ARRIVAL_RADIUS = 22
local tab, offset, visibleRows = "now", 0, {}
local oldTrackers, hookedTrackers = {}, {}
local expandReview, drawCompact
local euiSuppressed
local trackerFrames={"Questie_BaseFrame","EUI_CustomQuestTracker","ObjectiveTrackerFrame","EllesmereUIQTBackground"}

function planning.trackerMode()
    local db = ForeverQuestAdvisorDB or {}
    return db.trackerMode or (db.classicTracker and "other" or "advisor")
end

local function replaceTracker()
    return planning.trackerMode() == "advisor"
end

function planning.suppressTracker(name)
    local mode = planning.trackerMode()
    return compact and (mode == "advisor" or (mode == "classic" and name ~= "ObjectiveTrackerFrame"))
end

local function syncTrackers()
    if InCombatLockdown() then return end
    if _EQT_SetSuppressed then
        local enabled = compact ~= nil and planning.trackerMode() ~= "other"
        if euiSuppressed ~= enabled then
            _EQT_SetSuppressed(ADDON, enabled)
            euiSuppressed = enabled
        end
    end
    for _, name in ipairs(trackerFrames) do
        local tracker = _G[name]
        if tracker and not hookedTrackers[tracker] then
            hookedTrackers[tracker] = true
            tracker:HookScript("OnShow", function(frame)
                if planning.suppressTracker(name) then
                    C_Timer.After(0, function()
                        if planning.suppressTracker(name) and not InCombatLockdown() and frame:IsShown() then
                            oldTrackers[frame] = true
                            frame:Hide()
                        end
                    end)
                end
            end)
        end
        if tracker and planning.suppressTracker(name) and tracker:IsShown() then
            oldTrackers[tracker] = true
            tracker:Hide()
        elseif tracker and not planning.suppressTracker(name) and oldTrackers[tracker] then
            oldTrackers[tracker] = nil
            tracker:Show()
        end
    end
    if ObjectiveTrackerFrame and planning.trackerMode() == "classic" and not ObjectiveTrackerFrame:IsShown() then
        ObjectiveTrackerFrame:Show()
    end
end

-- Questie initializes its tracker asynchronously after loading its database.
-- Detect late or replaced frames without calling Hide on every update.
function planning.checkTrackerFrames(delta)
    if not compact or planning.trackerMode()=="other" then return end
    planning.trackerClock=(planning.trackerClock or 0)+delta
    if planning.trackerClock<0.5 then return end
    planning.trackerClock=0
    if InCombatLockdown() then return end
    for _,name in ipairs(trackerFrames) do
        local frame=_G[name]
        if frame and not hookedTrackers[frame] then
            syncTrackers()
            return
        end
    end
end

nativeQuestPoint = function(id, context, includeMapPins)
    local function validPoint(x, y)
        return type(x) == "number" and type(y) == "number" and x > 0 and x <= 1 and y > 0 and y <= 1
    end
    local map, x, y
    if C_QuestLog.GetNextWaypoint then map, x, y = C_QuestLog.GetNextWaypoint(id) end
    map, x, y = noSecret(map), noSecret(x), noSecret(y)
    if map and map > 0 and validPoint(x, y) then
        return mapPoint(map, x * 100, y * 100, context), map
    end
    if not map or map == 0 then map = GetQuestUiMapID and noSecret(GetQuestUiMapID(id)) end
    if (not map or map == 0) and areaMaps and provider then
        local area = provider.Quest.zoneOrSort(id)
        if area and area > 0 then map = areaMaps[area] or areaMaps[parentAreas[area]] end
    end
    if includeMapPins then
        local maps, seen = {}, {}
        local function addMap(candidate)
            if candidate and candidate > 0 and not seen[candidate] then
                maps[#maps + 1], seen[candidate] = candidate, true
            end
        end
        addMap(map)
        addMap(context.map)
        addMap(C_QuestLog.GetMapForQuestPOIs and noSecret(C_QuestLog.GetMapForQuestPOIs()))
        local current = context.map and C_Map.GetMapInfo(context.map)
        if current then addMap(current.parentMapID) end
        for _, mapID in ipairs(maps) do
            if C_QuestLog.GetNextWaypointForMap then
                local px, py = C_QuestLog.GetNextWaypointForMap(id, mapID)
                px, py = noSecret(px), noSecret(py)
                if validPoint(px, py) then return mapPoint(mapID, px * 100, py * 100, context), mapID end
            end
            if C_QuestLog.GetQuestsOnMap then
                for _, pin in ipairs(C_QuestLog.GetQuestsOnMap(mapID) or {}) do
                    local px, py = noSecret(pin.x), noSecret(pin.y)
                    local questStart = noSecret(pin.isQuestStart)
                    if noSecret(pin.questID) == id and (questStart == false
                        or (questStart == nil and noSecret(pin.inProgress))) and validPoint(px, py) then
                        local point = mapPoint(mapID, px * 100, py * 100, context)
                        point.approximate = true
                        return point, mapID
                    end
                end
            end
        end
    end
    if map and map > 0 then return nil, map end
end

function planning.questMapLocation(row, context)
    if row.waitEvent or row.failed then return end
    if row.supply then return row.handIn and row.handIn.map end
    if not row.id then return end
    if row.active and row.cellarRoute then
        local guide = row.cellarRoute
        return RIVERGLADES, mapPoint(RIVERGLADES, guide[1], guide[2], context)
    end
    if row.spot then return row.spot.map, row.spot end
    local spot, map = nativeQuestPoint(row.id, context, row.active)
    if spot then return map, spot end
    if map and C_Map.GetMapInfo(map) then return map end
    if row.ready and row.handIn then return row.handIn.map, row.handIn end
    local observed = planning.questDB.quests[row.id]
    if not row.active and observed then
        spot = planning.observedPoint(observed[6], context)
        if spot then return spot.map, spot end
    end
end

local function relativeBearing(point, facing)
    local sinFacing, cosFacing = math.sin(facing), math.cos(facing)
    return math.atan2(point.east * cosFacing + point.north * sinFacing,
        point.north * cosFacing - point.east * sinFacing)
end

local function updateArrow(delta)
    local title=not planning.returning and destination and destination.row and destination.row.title or ""
    if navigation.routeTitle and navigation.routeTitle:GetText()~=title then navigation.routeTitle:SetText(title) end
    local facing = noSecret(GetPlayerFacing())
    if navigation.gapMark then navigation.gapMark:SetShown(navigation.point and navigation.point.gap or false) end
    if not navigation.point then
        navigation.arrow:Hide()
        addon.minimapDirection(nil)
        return
    end
    local bearing = facing and relativeBearing(navigation.point, facing) or navigation.displayBearing
    local gap=navigation.point.gap
    addon.minimapDirection(relativeBearing(navigation.point,0),bearing,delta,gap)
    if gap then navigation.arrow:Hide();navigation.displayBearing=nil;return end
    navigation.arrow:SetShown(bearing ~= nil)
    if not bearing then return end
    local angle = navigation.displayBearing or bearing
    local turn = (bearing - angle + math.pi) % (2 * math.pi) - math.pi
    navigation.displayBearing = angle + turn * (1 - math.exp(-22 * delta))
    navigation.arrow:SetRotation(-navigation.displayBearing)
end

local function hideNavigation()
    navigation:Hide()
end

local function ownsWaypoint(spot)
    local pin = C_Map.GetUserWaypoint()
    local point = pin and pin.uiMapID == spot.map and pin.position
    if not point then return false end
    local x, y = noSecret(point.x), noSecret(point.y)
    if x == nil and y == nil and point.GetXY then x, y = point:GetXY() end
    return type(x) == "number" and type(y) == "number"
        and math.abs(x - spot.x / 100) < 0.0001 and math.abs(y - spot.y / 100) < 0.0001
end

-- Cancel outstanding path searches as well as the visible arrow.
-- A pin placed by the player after ours must survive cancellation.
function planning.clearDestination()
    planning.gatherFocus=nil
    local old=destination
    if not old then return end
    destination=nil
    if not planning.returning then hideNavigation() end
    if InCombatLockdown() then
        if old.waypoint then planning.deferredRouteWaypoint=old.spot end
        if old.tracksQuest then planning.deferredQuest=old.id end
        return
    end
    if old.waypoint and ownsWaypoint(old.spot) then C_Map.ClearUserWaypoint() end
    if old.tracksQuest and C_SuperTrack.GetSuperTrackedQuestID()==old.id then
        C_SuperTrack.SetSuperTrackedQuestID(0)
    end
end

local function coordinatePair(x, y)
    return (("%.1f / %.1f"):format(x, y):gsub("%.", ","))
end

local function updateCoordinates()
    if not compact or not compact:IsShown() then return end
    local map = C_Map.GetBestMapForUnit("player")
    local point = map and C_Map.GetPlayerMapPosition(map, "player")
    local x, y
    if point then x, y = point:GetXY() end
    x, y = noSecret(x), noSecret(y)
    local target = destination and destination.spot
    if planning.returning then target=planning.corpse end
    local currentText = L("Ты") .. "  " .. (x and y and coordinatePair(x * 100, y * 100) or "—")
    local targetText = target and (L("Цель") .. "  " .. coordinatePair(target.x, target.y))
    local coords = compact.coordinates
    if coords.current:GetText() ~= currentText then coords.current:SetText(currentText) end
    if coords.target:GetText() ~= targetText then coords.target:SetText(targetText) end
    if coords.targetVisible ~= (target ~= nil) then
        coords.targetVisible = target ~= nil
        coords.current:SetPoint("RIGHT", 0, target and 7 or 0)
        coords.target:SetShown(target ~= nil)
    end
    if target then
        local sameMap = target.map == map
        if coords.sameMap ~= sameMap then
            coords.sameMap = sameMap
            if sameMap then coords.target:SetTextColor(0.67, 0.94, 0.81)
            else coords.target:SetTextColor(0.99, 0.75, 0.46) end
        end
    end
end

function addon.CurrentRoad(d) return d==destination end
function addon.UseFarmApproach(d,p)
    if d~=destination or not planning.followGuide or d.manual or d.direct or d.blocks
        or InCombatLockdown() or planning.returning or planning.trip or d.row.escort then return false end
    if d.waypoint then
        if not ownsWaypoint(d.spot) then return false end
        showPoint(p)
        d.waypoint=ownsWaypoint(p)
    end
    d.spot,d.row.spot=p,p
    farmAnchors[d.id]={map=p.map,group=p.farmGroup,x=p.x,y=p.y,alternate=true}
    if compact then compact.guideTarget=p end
    return true
end

function addon.RouteTurns()
    return destination and destination.turns, destination ~= nil
end

function addon.RouteTurn(map,x,y,reset)
    if not destination then return end
    if destination.auto then destination.turns=nil;destination.auto=nil end
    destination.direct=nil
    destination.longSearch,destination.longPreview,destination.longActive=nil,nil,nil
    destination.manual=not reset
    destination.tried=nil
    if reset then
        destination.turns=nil
    elseif x and y then
        local turns=destination.turns or {}
        if #turns>=12 then return end
        turns[#turns+1]=mapPoint(map,x*100,y*100,{map=map})
        destination.turns=turns
    end
    navigation.displayBearing=nil
end

-- A temporary bearing only. Never replace the player's pin or consume a guide step.
function planning.corpsePoint()
    local map=noSecret(C_Map.GetBestMapForUnit("player"))
    for i=1,3 do
        if not map or map<=0 then break end
        local pos=noSecret(C_DeathInfo.GetCorpseMapPosition(map))
        local player=pos and noSecret(C_Map.GetPlayerMapPosition(map,"player"))
        if player then
            local x,y=pos:GetXY()
            local px,py=player:GetXY()
            x,y,px,py=noSecret(x),noSecret(y),noSecret(px),noSecret(py)
            if x and y and px and py and x>=0 and x<=1 and y>=0 and y<=1 and (x>0 or y>0) then
                local width,height
                if C_Map.GetMapWorldSize then width,height=C_Map.GetMapWorldSize(map) end
                width,height=noSecret(width),noSecret(height)
                local east,north,yards
                if width and height and width>0 and height>0 then
                    east,north=(x-px)*width,(py-y)*height
                    yards=math.sqrt(east^2+north^2)
                else
                    local c,a=C_Map.GetWorldPosFromMapPos(map,player)
                    local d,b=C_Map.GetWorldPosFromMapPos(map,pos)
                    if a and b and c==d then
                        local n,w=a:GetXY()
                        local tn,tw=b:GetXY()
                        if noSecret(n) and noSecret(w) and noSecret(tn) and noSecret(tw) then
                            east,north=w-tw,tn-n
                            yards=math.sqrt(east^2+north^2)
                        end
                    end
                end
                if yards then return {map=map,x=x*100,y=y*100,east=east,north=north,yards=yards} end
            end
        end
        local info=C_Map.GetMapInfo(map)
        map=info and info.parentMapID
    end
end

-- Booty Bay and the Wild Shore are separated by a cliff. Use broad gates
-- so leaving the tunnel off-centre never sends the player back inside.
function planning.metzenStep(row,map,pos)
    if map~=1446 or not pos or not row or not row.active or row.ready or row.leg or row.travelZone
        or (row.id~=8746 and row.id~=8762 and row.id~=79492 and row.id~=79495)
        or not row.spot or row.spot.map~=1446 or not row.spot.x or row.spot.x<70 then return end
    local x,y=pos:GetXY()
    x,y=noSecret(x),noSecret(y)
    if not x or not y then return end
    x,y=x*100,y*100
    if x>=70 and y>=42 then return "К Метцену",73.3,48.1 end
    if x>=68 and y>=40.9 and y<=43.5 then return "Пройди тоннель в бухту",70.3,42.6 end
    if x<65 and (y<32 or y>40) then return "К восточному берегу",67,26 end
    return "К тоннелю у моря",68.5,41.4
end
function planning.bayStep(row,map,pos)
    local cue,x1,y1=planning.metzenStep(row,map,pos)
    if cue and cue~="К Метцену" then return cue,x1,y1 end
    if not row or not row.active or row.ready or row.travelZone or row.leg
        or (row.id~=604 and row.id~=587 and row.id~=576)
        or map~=1434 or not pos or not row.spot or row.spot.map~=1434 or row.spot.y<77 then return end
    local x,y=pos:GetXY()
    x,y=noSecret(x),noSecret(y)
    if not x or not y then return end
    x,y=x*100,y*100
    if y>=74.1 and y<78.4 and x>=25.4 and x<28.95 then
        return "По настилу к тоннелю",28.4,73.7
    elseif y>=72.8 and y<74.1 and x>=26 and x<29.45 then
        return "Через тоннель",29.3,72.4
    elseif y>=71.8 and y<74.7 and x>=28.8 and x<31.4 then
        return "Вправо к берегу"
    elseif y>=74.7 and y<79.5 and x>=29 and x<33.7 then
        return "По пляжу на юг"
    end
end

local function updateNavigation()
    if planning.returning then return end
    if not destination then return end
    local map, continent, world, mapPosition = playerLocation()
    local gate,gx,gy
    if not destination.manual and not destination.turns then
        gate,gx,gy=planning.bayStep(destination.row,map,mapPosition)
    end
    if gate then
        local x,y=mapPosition:GetXY()
        navigation.point=gx and {east=(gx/100-x)*1.5,north=y-gy/100} or nil
        if not gx then navigation.displayBearing=nil end
        navigation.detail:SetText(L(gate))
        return
    end
    local inside=map==1446 and planning.metzenStep(destination.row,map,mapPosition)=="К Метцену"
    if addon.HighWilderness then
        local ax,ay=addon.HighWilderness(destination,map,mapPosition)
        local old=destination.approach
        if (ax and (not old or old.x~=ax or old.y~=ay)) or (old and not ax) then
            local anchor=ax and mapPoint(map,ax,ay,{map=map,continent=continent,world=world})
            destination.approach=anchor and anchor.world and anchor or nil
            if destination.auto then destination.turns,destination.auto=nil,nil end
            destination.longSearch,destination.longActive,destination.longPreview=nil,nil,nil
            destination.tried,destination.searching,destination.motion=nil,nil,nil
        end
    end
    if addon.AutoRoad and not inside then addon.AutoRoad(destination,continent,world) end
    local turns=destination.turns
    local farm=destination.spot
    if turns and destination.auto and not destination.approach and not destination.blocks and farm and farm.farmRadius and farm.map==map and world and farm.world and continent==farm.continent then
        local px,py=world:GetXY()
        local tx,ty=farm.world:GetXY()
        local near=farm.farmRadius+22
        if noSecret(px) and noSecret(py) and noSecret(tx) and noSecret(ty)
            and (px-tx)^2+(py-ty)^2<=near^2 then
            local clear=true
            for _,node in ipairs(turns) do
                if node.marker or node.bend or node.feature~=0 or not node.world then clear=false;break end
                local x,y=node.world:GetXY()
                if not noSecret(x) or not noSecret(y) or (px-x)^2+(py-y)^2>near^2 then clear=false;break end
            end
            if clear then
                turns=nil
                destination.turns,destination.auto,destination.tried=nil,nil,{px,py}
            end
        end
    end
    local spot = turns and turns[1] or destination.approach or destination.spot
    -- A failed search must not turn the northern road approach into a
    -- straight bearing through the very ridge it was meant to avoid.
    local fallback
    if not turns and destination.approach and destination.approach.x==61.8 and mapPosition then
        local x,y=mapPosition:GetXY()
        if noSecret(x) and noSecret(y) and x>=.65 and y>.51 then
            local ax,ay=68,50.1
            if y>.57 then ax,ay=70,56.5
            elseif y>.54 then ax,ay=69.4,53 end
            fallback=destination.fallback
            if not fallback or fallback.x~=ax or fallback.y~=ay then
                fallback=mapPoint(map,ax,ay,{map=map,continent=continent,world=world})
            end
            if fallback.world then spot=fallback else fallback=nil end
        end
    end
    destination.fallback=fallback
    local mapInfo = C_Map.GetMapInfo(destination.map)
    local text = mapInfo and mapInfo.name or ""
    local current
    if spot.world and world and continent == spot.continent then
        local positionNorth, positionWest = world:GetXY()
        local targetNorth, targetWest = spot.world:GetXY()
        if not (noSecret(positionNorth) and noSecret(positionWest) and noSecret(targetNorth) and noSecret(targetWest)) then return end
        local north, east = targetNorth - positionNorth, positionWest - targetWest
        current = {north = north, east = east, yards = math.sqrt(north ^ 2 + east ^ 2)}
    end
    if not current and map == spot.map and mapPosition and C_Map.GetMapWorldSize then
        local width, height = C_Map.GetMapWorldSize(map)
        local x, y = mapPosition:GetXY()
        width, height, x, y = noSecret(width), noSecret(height), noSecret(x), noSecret(y)
        if width and height and width > 0 and height > 0 and x and y then
            local east, north = (spot.x / 100 - x) * width, (y - spot.y / 100) * height
            current = {east = east, north = north, yards = math.sqrt(east^2 + north^2)}
        end
    end
    if turns and current and (current.yards <= (destination.auto and 7 or 12)
        or (destination.auto and addon.PassedRoadTurn and addon.PassedRoadTurn(destination,current))) then
        table.remove(turns,1)
        if #turns==0 then
            destination.turns=nil
            if destination.auto then
                destination.auto=nil
                destination.tried=world and {world:GetXY()} or destination.tried
            end
        end
        -- Keep smoothing through consecutive road nodes.
        return updateNavigation()
    end
    if not turns and not destination.approach and current and current.yards <= (spot.farmRadius or ARRIVAL_RADIUS) then
        local reached = destination
        if addon.SaveApproach then addon.SaveApproach(reached,continent,world) end
        destination = nil
        hideNavigation()
        if InCombatLockdown() then
            if reached.waypoint then planning.deferredRouteWaypoint = spot end
            if reached.tracksQuest then planning.deferredQuest = reached.id end
            planning.deferredArrival = reached
            return
        elseif reached.waypoint and ownsWaypoint(spot) then
            C_Map.ClearUserWaypoint()
        elseif reached.tracksQuest and C_SuperTrack.GetSuperTrackedQuestID() == reached.id then
            C_SuperTrack.SetSuperTrackedQuestID(0)
        end
        if reached.row and reached.row.flightPin then return end
        arrival = reached.row
        compact.detailKind = "arrived"
        if compact:IsShown() and compact.body:IsShown() then drawCompact(visibleRows) end
        return
    end
    if current and destination.blocks and not destination.direct and not destination.manual
        and addon.RoadObstructed(destination,world,spot) then
        navigation.point,navigation.displayBearing=nil,nil
        navigation.detail:SetText(L(destination.searching and "Ищу обход" or "Проход не найден. Обойди препятствие."))
        return
    end
    navigation.point = current
    if not navigation.point and spot and map == spot.map and mapPosition then
        local x, y = mapPosition:GetXY()
        local width, height
        if C_Map.GetMapWorldSize then width, height = C_Map.GetMapWorldSize(map) end
        x, y = noSecret(x), noSecret(y)
        if x and y then
            navigation.point = {east = (spot.x / 100 - x) * (noSecret(width) or 1),
                north = (y - spot.y / 100) * (noSecret(height) or 1)}
        end
    end
    if not navigation:IsShown() then return end
    if not navigation.point then navigation.displayBearing = nil end
    if current then
        local meters = current.yards * 0.9144
        text = meters < 1000 and (L("%d м")):format(math.floor(meters + 0.5))
            or ((L("%.1f км")):format(meters / 1000):gsub("%.", ","))
        -- Route labels indicate uncertainty separately from the distance.
    elseif navigation.point then
        text = ("%.1f, %.1f"):format(spot.x, spot.y)
    end
    if (navigation.point and addon.RoadGap and addon.RoadGap(destination,spot,current)) or
        (not current and navigation.point and not destination.direct and not destination.manual) then
        navigation.point.gap=true
        local bearing=addon.RoadBearing and addon.RoadBearing(navigation.point)
        local hint=spot.marker and "Ориентир на тропе" or "Нет пути. ПКМ — прямо"
        if bearing then
            text=L(bearing).."  "..text
            if not spot.marker then hint="Без пути. ПКМ" end
        end
        text=destination.searching and L("Ищу путь") or (L(hint).."  "..text)
        if current and not turns and spot.farmRadius and not destination.searching and
            current.yards>spot.farmRadius and current.yards<=spot.farmRadius+40 then
            text=L("До края района").."  "..L("%d м"):format(math.ceil((current.yards-spot.farmRadius)*.9144))
        end
    elseif turns then
        local hint=spot.personal and "Знакомый путь" or spot.partial and "До конца пути" or spot.feature==1 and "Вход в пещеру" or spot.feature==2 and "Проход"
            or spot.feature==3 and "Внутри пещеры" or spot.feature==4 and "Вход в подземелье"
            or spot.feature==5 and "Подход к пещере" or "До поворота"
        text=L(destination.auto and not destination.blocks and hint or "Обход").."  "..text
    elseif destination.approach then
        text=L("К проходу").."  "..text
    elseif destination.direct then
        text=L("По прямой").."  "..text
    elseif addon.AutoRoad and current and current.yards>38 then
        text=L(destination.searching and "Ищу путь" or "Путь не проверен").."  "..text
    end
    local preview=destination.longPreview
    if preview and preview.suggested and not destination.searching then
        text=L("Обход %d м · Ctrl + ПКМ"):format(math.ceil(preview.yards*.9144))
    end
    if navigation.detail:GetText() ~= text then navigation.detail:SetText(text) end
end

function planning.refreshDeath()
    if not navigation or not C_DeathInfo or not C_DeathInfo.GetCorpseMapPosition then return end
    local dead=UnitIsDeadOrGhost and noSecret(UnitIsDeadOrGhost("player"))
    if dead then
        if not planning.returning then
            planning.returning=true
            navigation.displayBearing=nil
        end
        local point=not planning.corpseMuted and planning.corpsePoint() or nil
        planning.corpse=point
        navigation.point=point
        if not point or point.yards<1 then navigation:Hide();return end
        local meters=math.floor(point.yards*.9144+.5)
        local text=L("Место смерти").."  "..L("%d м"):format(meters)
        if navigation.detail:GetText()~=text then navigation.detail:SetText(text) end
        navigation:Show()
    elseif planning.returning then
        planning.returning,planning.corpse,planning.corpseMuted=nil,nil,nil
        navigation.point,navigation.displayBearing=nil,nil
        if destination then navigation:Show();updateNavigation() else navigation:Hide() end
    end
end

function planning.openGameMap(row, mapID)
    if InCombatLockdown() then
        if ToggleWorldMap then ToggleWorldMap() end
        return
    end
    if row.id then planning.mapQuest = row end
    if not mapID and row.active and QuestMapFrame_OpenToQuestDetails then
        QuestMapFrame_OpenToQuestDetails(row.id)
    else
        local map = mapID or (row.spot and row.spot.map) or C_Map.GetBestMapForUnit("player")
        if map then C_Map.OpenWorldMap(map) end
    end
    planning.refreshMapPanel()
end

function planning.atlasQuests(mapID, requested)
    local combat = InCombatLockdown()
    local context
    if not combat then loadProviders(); context = questContext(false) end
    local active = combat and (planning.atlasActiveSnapshot or {}) or activeRows(context)
    if not combat then planning.atlasActiveSnapshot = active end
    local rows, seen = {}, {}
    local activeIDs = {}
    for _, row in ipairs(active) do activeIDs[row.id] = true end
    local completed = not combat and completeSet()
    local offers, pins
    if not combat then offers, pins = planning.mapQuestPins(mapID, context, completed)
    else offers, pins = {}, {} end
    local function add(row)
        if not row or row.failed or row.waitEvent or seen[row.id] then return end
        if combat and not row.active then return end
        if not combat and not row.active then
            local id = row.id
            if activeIDs[id] or completed[id] then return end
            if offers[id] then
                row = planning.applyLiveOffer(makeQuest(id, nil, context, true), offers[id], context)
            else
                return
            end
        end
        local spot = row.spot
        if not spot or spot.map ~= mapID then
            spot = nil
            for _, objective in ipairs(row.objectiveSpots or {}) do
                if objective.map == mapID then spot = objective; break end
            end
            spot = spot or (not row.supply and row.active and (not row.ready or not row.handIn) and pins[row.id] or nil)
            local questMap = spot and mapID or row.mapID
            if not combat and not questMap and row.active and not row.spot then
                questMap = GetQuestUiMapID and noSecret(GetQuestUiMapID(row.id))
            end
            if questMap ~= mapID then return end
            local copy = {}
            for key, value in pairs(row) do copy[key] = value end
            copy.spot = spot
            copy.mapID = questMap
            row = copy
        end
        seen[row.id], rows[#rows + 1] = true, row
        if context then planning.rateQuest(row, context) end
    end
    for _, row in ipairs(active) do
        if requested and row.id == requested.id then add(row); break end
    end
    if not (requested and requested.active) or combat then add(requested) end
    for _, row in ipairs(active) do add(row) end
    if not combat then
        for id in pairs(offers) do add({id = id}) end
    end
    -- Only current map offers can produce pickup pins.
    if context then sortPriority(rows) end
    return rows
end

function planning.atlasJournal()
    if InCombatLockdown() then return planning.atlasActiveSnapshot or {} end
    loadProviders()
    local context = questContext(false)
    planning.atlasActiveSnapshot = activeRows(context)
    for _, row in ipairs(planning.atlasActiveSnapshot) do planning.rateQuest(row, context) end
    sortPriority(planning.atlasActiveSnapshot)
    return planning.atlasActiveSnapshot
end

function planning.atlasLocate(row)
    if row.waitEvent or InCombatLockdown() then return row end
    loadProviders()
    local map, spot = planning.questMapLocation(row, questContext(false))
    local result = {}
    for key, value in pairs(row) do result[key] = value end
    result.mapID, result.spot = map, spot
    return result
end

function planning.openQuestMap(row)
    if not (ForeverQuestAdvisorDB and ForeverQuestAdvisorDB.useGameMap) then
        local found = row.id and planning.atlasLocate(row)
        local playerMap = noSecret(C_Map.GetBestMapForUnit("player"))
        local map = found and (found.mapID or (found.spot and found.spot.map)) or playerMap
        if addon.OpenAtlas(map, found, planning.atlasActions) then return end
    end
    planning.openGameMap(row)
end

function addon.OpenCurrentMap()
    if addon.CloseAtlas() then return end
    if WorldMapFrame and WorldMapFrame:IsShown() then
        if InCombatLockdown() then
            if ToggleWorldMap then ToggleWorldMap() end
        else
            HideUIPanel(WorldMapFrame)
        end
        return
    end
    planning.openQuestMap({})
end

startNavigation = function(row, followGuide)
    local wait=planning.eventBlocked(row)
    if wait then print(wait.short); return end
    if InCombatLockdown() then
        print(L("Куда дальше: открой маршрут после боя."))
        return
    end
    if row.supply then
        print(L(row.supply[2]).."  "..(row.pending[1] or ""))
        return
    end
    planning.cancelTrip()
    planning.currentWork=nil
    if compact then compact.focus=nil end
    planning.followGuide = followGuide or nil
    planning.gatherFocus=row.spot and row.spot.site and row or nil
    local context = questContext(false)
    local spot = row.spot
    if row.cellarRoute then
        local x, y = row.cellarRoute[1], row.cellarRoute[2]
        spot = mapPoint(RIVERGLADES, x, y, context)
        spot.npc = L(row.cellarRoute[3])
    end
    if not spot and row.active then spot = nativeQuestPoint(row.id, context, true) end
    if row.localFlight and row.leg then planning.beginTrip(row);return end
    if row.routeStep and row.routeStep>1 and not row.travelZone and not row.leg then
        local step=planning.flightFromPlayer(row,context)
        if step then planning.beginTrip(step);return end
    end
    if row.ready and spot and compact and navigation then
        local original=row.turnInRow or row
        if not original.spot then original.spot=spot end
        local step=planning.turnInStep(original,context)
        if step then
            if step.leg then planning.beginTrip(step)
            else print(L("Маршрут неизвестен. Открой карту."));planning.openQuestMap(original) end
            return
        end
    end
    local map = spot and spot.map
    local waypoint = spot and C_Map.CanSetUserWaypointOnMap(spot.map)
    local tracksQuest
    if waypoint then
        showPoint(spot)
        waypoint = ownsWaypoint(spot)
    else
        if destination and destination.waypoint and ownsWaypoint(destination.spot) then
            C_Map.ClearUserWaypoint()
        end
        if row.active then
            tracksQuest = C_SuperTrack.GetSuperTrackedQuestID() ~= row.id
                or (destination and destination.tracksQuest and destination.id == row.id)
            C_SuperTrack.SetSuperTrackedQuestID(row.id)
        end
    end
    if spot then
        destination = {id = row.id, row = row, map = map, spot = spot, waypoint = waypoint,
            tracksQuest = tracksQuest}
        if not followGuide then arrival = nil end
        if compact and compact:IsShown() and compact.body:IsShown() then drawCompact(visibleRows) end
        navigation:SetAlpha(1)
        navigation.displayBearing = nil
        navigation.point = nil
        navigation:Show()
        updateNavigation()
        if navigation:IsShown() then updateArrow(0) end
    else
        destination = nil
        hideNavigation()
        if compact then
            arrival = row
            compact.detailKind = "unmapped"
            if compact:IsShown() and compact.body:IsShown() then drawCompact(visibleRows) end
        end
    end
    planning.mapQuest = row
    planning.refreshMapPanel()
    updateCoordinates()
end

-- Keep a chosen collection route alive after arriving, until completion or cancellation.
function planning.syncGather()
    local old=planning.gatherFocus
    if not old or planning.returning or InCombatLockdown() then return end
    if planning.trip or (destination and (destination.id~=old.id or destination.manual
        or (destination.waypoint and not ownsWaypoint(destination.spot)))) then
        planning.gatherFocus=nil
        return
    end
    local index=C_QuestLog.GetLogIndexForQuestID(old.id)
    local info=index and index>0 and C_QuestLog.GetInfo(index)
    if not info or info.questID~=old.id then planning.gatherFocus=nil;return end
    local ctx=questContext(false)
    local fresh=makeQuest(old.id,info,ctx)
    local spot=fresh and fresh.spot
    if not spot or not spot.site or fresh.ready or fresh.failed or fresh.waitEvent then
        planning.gatherFocus=nil
        if destination and destination.id==old.id then planning.clearDestination() end
        return
    end
    planning.gatherFocus=fresh
    if spot.site~=old.spot.site and spot.map==ctx.map then
        startNavigation(fresh,planning.followGuide)
    end
end

function planning.activeGather()
    if planning.returning or planning.trip then return end
    if destination then return destination.row end
    if planning.gatherFocus then return planning.gatherFocus end
    if compact and compact:IsShown() and compact.body:IsShown() then
        return arrival or (tab=="now" and visibleRows and visibleRows[1])
    end
end

local ARRIVAL_HEIGHT = 146

function planning.alphaTimer()
    if C_QuestLog.GetQuestTimers then
        local ok,list=pcall(C_QuestLog.GetQuestTimers)
        if ok and type(list)=="table" then
            for _,t in ipairs(list) do
                local sec=noSecret(t.questTimer)
                if noSecret(t.questID)==2863 and type(sec)=="number" and sec>=0 then
                    return ("%d:%02d"):format(math.floor(sec/60),math.floor(sec%60))
                end
            end
        end
    end
end

-- Escort starts can also be the turn-in for a preceding quest.
do
    local starts, actors = {}, {}
    local quests=planning.questDB and planning.questDB.quests or {}
    for _,id in ipairs({155,219,309,435,648,665,731,836,863,898,994,1144,1222,1270,1273,
        1393,1440,1560,2742,2767,2845,2904,3367,4245,4261,4322,4491,4770,4904,5203,
        5321,5821,5943,6132,6482,6523,6544,94556}) do
        starts[id]=true
        local q=quests[id]
        for _,npc in ipairs(q and q[6] or {}) do
            if npc>0 then actors[npc]=true end
        end
    end
    -- Some Forever records omit the starter or the preceding hand-in.
    for _,npc in ipairs({7807,7806,7784,9623,7780,5391,12818,258048,4880,2917,3692}) do actors[npc]=true end
    local places={
        [7807]="На поляне между пещерами йети.",
        [7806]="На островке посреди озера.",
        [7784]="Ищи на песке у отметки в Танарисе.",
        [9623]="Внутри пещеры с гориллами.",
        [7780]="В клетке у отметки.", [5391]="В клетке у отметки.",
        [12818]="В клетке у отметки.",
    }
    function planning.escortMeeting(row)
        if not row.spot or row.failed or row.waitEvent or row.leg or row.travelZone
            or row.supply or (row.active and not row.ready) then return end
        local q=quests[row.id]
        local ids=q and q[row.ready and 7 or 6]
        local npc=row.spot.npcID or (ids and #ids==1 and ids[1])
        if not actors[npc] and not (not row.ready and starts[row.id]) then return end
        local instance=IsInInstance and IsInInstance()
        return L(places[npc] or (npc==258048 and "Внутри пещеры." or "Ищи у начала сопровождения.")),
            instance and L("Нет NPC? Возможно, идёт сопровождение. Подожди.")
            or L("Нет NPC? Возможно, его уже сопровождают. Подожди или смени слой.")
    end
end

local function questInstructions(row)
    if row.failed then return {L("Задание провалено"),L("Проверь журнал перед повторной попыткой.")} end
    if row.waitEvent then
        local w=row.waitEvent
        return {w.when,w.where,w.npc}
    end
    if row.supply then
        local spec=row.supply
        if spec.treats then
            return {L("Имбирное печенье %d/5"):format(spec.cookies),
                L("Ледяное молоко %d/1"):format(spec.milk),
                L(spec.cookies<5 and "Испеки печенье или купи на аукционе." or
                  spec.milk<1 and "Купи молоко у торговца напитками." or "Вернись к Дедушке Зиме.")}
        end
        local item=readItem(spec[1]) or (row.pending and row.pending[1]) or ("#"..spec[1])
        if spec.farm and row.pending and row.pending[1] then item=row.pending[1] end
        return {item, (spec.farm and "" or L("Для заказа").."  ")..L(spec[3]),spec[4] and L(spec[4]) or L("Отнеси заказчику")}
    end
    if row.category == "farm" then return row.lines end
    if row.turnInRow and row.spot and row.spot.x and row.spot.y then
        local s=row.spot
        local final=(s.npc or L("Сдай задание")).."  "..coordinatePair(s.x,s.y)
        if not row.leg then return {row.travelZone,row.travelSummary,final} end
        return {row.leg.action,row.leg.coords,final}
    end
    if row.leg then
        local leg=row.leg
        local steps={leg.action}
        if leg.coords and leg.kind~="Камень возвращения" and leg.kind~="Телепорт" then
            steps[#steps+1]=leg.coords
        end
        local nextStep=leg.lines and leg.lines[2]
        if not nextStep and not row.manualZone then
            nextStep=row.ready and L("Сдай задание") or (row.pending and row.pending[1])
            if nextStep then nextStep=L("По прибытии").."  "..nextStep end
        end
        if nextStep then steps[#steps+1]=nextStep end
        return steps
    end
    if row.travelZone then
        return {L("Следующая зона — %s"):format(row.travelZone), row.travelSummary,
            row.ready and L("Сдай задание") or (row.pending and row.pending[1]) or L("Выполнить")}
    end
    local spot = row.spot
    local place = spot and ((spot.npc and (spot.npc .. "  ") or "") .. coordinatePair(spot.x, spot.y))
    local landmark,missing=planning.escortMeeting(row)
    if landmark then
        return {(row.ready and L("Сдай задание") or L("Возьми задание")).." — "..place,landmark,missing}
    end
    if row.ready and not place and (row.event or row.winterMin) then return {L("Сдать"), L("Точка неизвестна. Открой описание задания.")} end
    if row.ready then return {L("Сдай задание") .. (place and (" — " .. place) or ".")} end
    if row.active and (row.id==8746 or row.id==8762 or row.id==79492 or row.id==79495)
        and spot and spot.map==1446 and spot.x>=70 then
        local map,_,_,pos=playerLocation()
        local cue,x,y=planning.metzenStep(row,map,pos)
        return {L(cue or "К тоннелю у моря")..("  %.1f / %.1f"):format(x or 68.5,y or 41.4),
            L("Метцен в бухте — 73,3 / 48,1."),L("Возьми пыль из сумки и поговори с ним.")}
    end
    if row.active and not spot and (row.event or row.winterMin) then
        local goals={}
        for _,v in ipairs(row.pending or {}) do goals[#goals+1]=v end
        goals[#goals+1]=row.fieldGuide or L("Точка неизвестна. Открой описание задания.")
        return goals
    end
    if row.active and (row.id==604 or row.id==587 or row.id==576) then
        local map,_,_,pos=playerLocation()
        local gate=planning.bayStep(row,map,pos)
        if gate then
            local turn=gate=="По настилу к тоннелю" or gate=="Через тоннель"
            return {L(gate),L(turn and "У кладбища направо к пляжу." or "Иди к лагерям пиратов."),
                L(row.id==604 and "Бумаги на столах, ящиках, в лодке." or "Убивай пиратов на берегу.")}
        elseif row.id==604 then
            return {L("Бумаги на столах, ящиках, в лодке."),L("Проверь лагеря 29,80 и 27,82."),
                row.pending and row.pending[1] or place}
        end
    end
    if spot and spot.working and row.id~=2863 then
        return {spot.objective or row.pending[1],L("Ты в районе добычи. Ищи цель вокруг."),place}
    end
    if row.id==2863 and row.active and not row.ready then
        local timer=planning.alphaTimer()
        return {row.pending and row.pending[1] or L("Вожак стаи Древолапов"),
            IsInRaid and IsInRaid() and L("Проверь рейд и зачёт убийств") or
            (timer and L("Осталось").." "..timer or L("Лимит 1 ч. Проверь таймер.")),
            L("Нет зачёта? Выбери вожака и введи /fqa2863")}
    end
    if row.id==576 and row.active and not row.ready then
        return {row.pending and row.pending[1] or L("Глаз Дизи"),
            L("Сорвиголова из шайки Кровавого Паруса"),
            L("Редкая добыча на берегу у 28, 82")}
    end
    if row.fieldGuide and row.active then return {row.fieldGuide, place} end
    if not row.active and row.observedStart and not row.liveOffer then
        return {L("Здесь видели выдачу. Доступность для тебя не подтверждена.")}
    end
    if not row.active then
        local spot = row.spot
        local action = L("Возьми задание") .. (spot and spot.npc and (" — " .. spot.npc) or "")
        if spot then action = action .. "  " .. coordinatePair(spot.x, spot.y) end
        return {action, row.fieldGuide}
    end
    if row.pending and #row.pending > 0 then
        local first = spot and spot.objective or row.pending[1]
        local lines = {first}
        if spot and spot.lootItem and planning.loot and not spot.npcID and not spot.site and not spot.npc then
            return {first,planning.loot.preview(row.id,spot),L("Шансы по мобам — в описании")}
        end
        if spot and spot.site then
            if row.id==2987 then
                return {first,L("Ищи голубое свечение. Используй лопату."),L("Обыщи кучку земли.").."  "..coordinatePair(spot.x,spot.y)}
            end
            if spot.searchOnly then return {first,L("Область поиска, источник не подтверждён"),place} end
            return {first,place,L("После сбора — к следующей точке.")}
        end
        if spot and spot.farmRadius then
            local here=spot.measured and spot.yards<=spot.farmRadius
            lines[2]=spot.itemGoal and not spot.npc and L("Область поиска, источник не подтверждён")
                or (here and L("Ты в районе добычи. Ищи цель вокруг.") or L("Ищи цель в отмеченном районе."))
            if spot.lootRate then lines[2]=spot.lootRate end
            lines[3]=place
            return lines
        end
        if spot and spot.lootKey then
            local counts = ForeverQuestAdvisorDB and ForeverQuestAdvisorDB.lootCounts
            local mine = counts and counts[spot.lootKey]
            local rate = spot.lootRate or ""
            if mine and not spot.lootItem then rate = rate .. (rate ~= "" and "   " or "") .. L("Обыски: %d/%d"):format(mine[1], mine[2]) end
            if rate ~= "" then lines[#lines+1] = rate end
        end
        if spot and spot.itemGoal and not spot.npc then
            lines[#lines + 1] = L("Область поиска, источник не подтверждён")
        end
        if place then lines[#lines + 1] = (spot.approximate and not spot.npc and L("Примерно") .. " " or "") .. place end
        for _, line in ipairs(row.pending) do
            if line ~= first then lines[#lines + 1] = line end
        end
        return lines
    end
    return {L("Открой описание задания на карте.")}
end

function planning.questStory(row)
    local rates=planning.loot and planning.loot.story(row)
    local function withRates(text)
        return rates and (rates.."\n\n"..text) or text
    end
    if not InCombatLockdown() and row.active and GetQuestLogQuestText and C_QuestLog.GetLogIndexForQuestID then
        local index = noSecret(C_QuestLog.GetLogIndexForQuestID(row.id))
        if index and index > 0 then
            local description, objective = GetQuestLogQuestText(index)
            description, objective = noSecret(description), noSecret(objective)
            if description and description ~= "" then return withRates(description) end
            if objective and objective ~= "" then return withRates(objective) end
        end
    end
    if row.note and row.note ~= "" then return withRates(row.note) end
    return withRates(table.concat(questInstructions(row), "\n"))
end

planning.atlasActions = {
    quests = planning.atlasQuests,
    guideID = function() return tab == "now" and compact and compact:IsShown() and planning.guideID end,
    journal = planning.atlasJournal,
    locate = planning.atlasLocate,
    focus = function(row)
        if row.active and not InCombatLockdown() and C_SuperTrack and C_SuperTrack.SetSuperTrackedQuestID then
            C_SuperTrack.SetSuperTrackedQuestID(row.id)
        end
    end,
    describe = function(row)
        local text=row.cellarGuide or table.concat(questInstructions(row), "\n")
        return row.supply and (L(row.supply[2]).."\n"..text) or text
    end,
    story = planning.questStory,
    listXP = function(row) return xpCaption(row, 10, true) end,
    rewards = function(row) return questRewardCaption(row, 13, true) end,
    navigate = startNavigation,
    mark = function(map, x, y)
        if C_Map.CanSetUserWaypointOnMap(map) then showPoint({map = map, x = x * 100, y = y * 100}) end
    end,
    gameMap = planning.openGameMap,
}

function planning.refreshMapPanel()
    local worldMap = WorldMapFrame
    if not worldMap or InCombatLockdown() then return end
    if not planning.mapHooked then
        worldMap:HookScript("OnShow", planning.refreshMapPanel)
        planning.mapHooked = true
    end
    local mapPanel = planning.mapPanel
    local row = planning.mapQuest or (destination and destination.row)
    local show = worldMap:IsShown() and row and not row.flightPin and not (ForeverQuestAdvisorDB and ForeverQuestAdvisorDB.hideMapRoute)
    if not show then
        if mapPanel then mapPanel:Hide() end
        return
    end
    if not mapPanel then
        mapPanel = CreateFrame("Frame", nil, worldMap)
        mapPanel:SetSize(318, 156)
        mapPanel:SetPoint("BOTTOMLEFT", 25, 30)
        mapPanel:SetFrameLevel(worldMap:GetFrameLevel() + 20)
        mapPanel:EnableMouse(true)
        addon.CreateParchment(mapPanel)
        buttonEdge(mapPanel, 0.67, 0.48, 0.28)
        mapPanel.title = label(mapPanel, "GameFontNormal", 252)
        mapPanel.title:SetPoint("TOPLEFT", 9, -8)
        mapPanel.title:SetWordWrap(false)
        mapPanel.goal = label(mapPanel, "GameFontHighlightSmall", 274)
        mapPanel.goal:SetPoint("TOPLEFT", 9, -27)
        mapPanel.goal:SetMaxLines(1)
        mapPanel.story = addon.CreateQuestReader(mapPanel, 283, 66)
        mapPanel.story:SetPoint("TOPLEFT", 9, -46)
        mapPanel.reward = label(mapPanel, "GameFontHighlightSmall", 155)
        mapPanel.reward:SetPoint("BOTTOMLEFT", 9, 14)
        for _, text in ipairs({mapPanel.title, mapPanel.goal, mapPanel.reward}) do
            text:SetTextColor(0.24, 0.13, 0.06)
            text:SetShadowOffset(0, 0)
        end
        mapPanel.action = control(mapPanel, "", 108, function() startNavigation(mapPanel.quest) end)
        mapPanel.action:SetPoint("BOTTOMRIGHT", -8, 7)
        local close = control(mapPanel, "×", 21, function() mapPanel:Hide() end)
        close:SetSize(21, 21)
        close:SetPoint("TOPRIGHT", -4, -4)
        planning.mapPanel = mapPanel
    end
    mapPanel.quest = row
    mapPanel.title:SetText(row.title)
    mapPanel.goal:SetText(row.cellarGuide or questInstructions(row)[1])
    mapPanel.story:SetStory(planning.questStory(row))
    mapPanel.reward:SetText(questRewardCaption(row, 12, true))
    mapPanel.action.label:SetText(L("Маршрут"))
    mapPanel:Show()
end

-- Separate from GameTooltip so tooltip skins cannot squeeze the guide into a narrow column.
function planning.hideQuestTip()
    if planning.questTip then planning.questTip:Hide() end
end

local function showQuestTooltip(owner, quest)
    local tip=planning.questTip
    if not tip then
        tip=CreateFrame("Frame",nil,UIParent)
        planning.questTip=tip
        tip:SetClampedToScreen(true)
        tip:EnableMouse(false)
        tip.rows={}
        local bg=tip:CreateTexture(nil,"BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(.065,.055,.05,.98)
        local bar=tip:CreateTexture(nil,"BORDER")
        bar:SetPoint("TOPLEFT");bar:SetPoint("TOPRIGHT");bar:SetHeight(2)
        bar:SetColorTexture(.78,.55,.24,1)
    end
    tip:Hide()
    if not owner.fqaTipHook then
        owner:HookScript("OnHide",function(self)
            if tip:GetParent()==self then tip:Hide() end
        end)
        owner.fqaTipHook=true
    end
    tip:SetParent(owner)
    tip:SetFrameStrata("TOOLTIP")
    tip:ClearAllPoints()
    local textWidth=math.min(350,UIParent:GetWidth()*.48)
    local spot=not quest.leg and quest.spot
    local npc=spot and spot.npcID
    local portrait=tip.rows.portrait
    if portrait then portrait:Hide();portrait:ClearModel() end
    local width=textWidth
    if type(npc)=="number" and npc>0 and not quest.manualZone
        and (quest.active or quest.ready or quest.liveOffer or quest.category=="farm" or not quest.observedStart)
        and (not quest.supply or quest.ready or spot.lootKey) then
        if not portrait then
            portrait=CreateFrame("PlayerModel",nil,tip)
            tip.rows.portrait=portrait
            portrait:EnableMouse(false)
            portrait:SetSize(134,182)
            portrait:SetPoint("TOPRIGHT",tip,"TOPRIGHT",-8,-9)
        end
        local models=planning.questDB and planning.questDB.models
        local display=models and models[npc]
        width=textWidth+144
        tip:SetWidth(width)
        portrait:Show()
        local ok,loaded
        if display and portrait.SetDisplayInfo then
            ok,loaded=pcall(portrait.SetDisplayInfo,portrait,display)
        end
        if not ok or loaded==false then
            ok,loaded=pcall(portrait.SetCreature,portrait,npc)
        end
        if ok and loaded~=false then
            portrait:SetPortraitZoom(.08)
        else
            portrait:Hide()
            width=textWidth
        end
    end
    tip:SetWidth(width)
    if (owner:GetLeft() or 0)>width+12 then
        tip:SetPoint("TOPRIGHT",owner,"TOPLEFT",-10,0)
    else
        tip:SetPoint("TOPLEFT",owner,"TOPRIGHT",10,0)
    end
    local y,count,seen=15,0,{}
    local function strip(key,w,h,r,g,b,a)
        local tex=tip.rows[key] or tip:CreateTexture(nil,"ARTWORK")
        tip.rows[key]=tex
        tex:ClearAllPoints()
        tex:SetPoint("TOPLEFT",16,-y)
        tex:SetSize(w,h)
        tex:SetColorTexture(r,g,b,a)
        tex:Show()
    end
    for _,key in ipairs({"track","fill","divider"}) do
        if tip.rows[key] then tip.rows[key]:Hide() end
    end
    local function line(value,color,gap,font)
        if not value or value=="" or seen[value] then return end
        seen[value]=true
        count=count+1
        local fs=tip.rows[count] or label(tip,"GameFontHighlight")
        tip.rows[count]=fs
        fs:SetFontObject(font or GameFontHighlight)
        fs:SetWidth(textWidth-32)
        fs:SetWordWrap(true)
        fs:SetSpacing(3)
        fs:ClearAllPoints()
        y=y+(gap or 5)
        fs:SetPoint("TOPLEFT",16,-y)
        fs:SetText("|cff"..color..value.."|r")
        fs:Show()
        y=y+math.ceil(fs:GetStringHeight())
    end
    local coords=spot and spot.x and spot.y and coordinatePair(spot.x,spot.y)
    local map=spot and spot.map and C_Map.GetMapInfo(spot.map)
    local ready=quest.ready and not quest.leg and not quest.travelZone
    local pickup=spot and not quest.active and not quest.ready and not quest.leg and not quest.travelZone
        and not quest.manualZone and quest.category~="farm" and not quest.supply
        and (quest.liveOffer or not quest.observedStart)
    line(quest.title,"ffd181",0,GameFontNormalLarge)
    if quest.instance then line(quest.instance,"c3adff",5) end
    if quest.waitEvent then line(quest.ready and L("Сдать") or L("Задания"), "99dfff",7)
    elseif quest.event then line(quest.event.name.."   "..quest.event.time,"99dfff",7)
    elseif quest.winterMin then line(L("Зимний Покров").."   "..L("от ур. %d"):format(quest.winterMin),"99dfff",7) end
    if quest.waitEvent then
        local w=quest.waitEvent
        line(w.when,"ffd181",8)
        line(w.where,"fff4e0")
        line(w.npc,"b7cbd4")
    elseif ready or pickup then
        line(ready and L("Готово к сдаче") or L("Возьми задание"),"83e8bc",8)
        line(spot and spot.npc,"fff4e0",10)
        local landmark,missing=planning.escortMeeting(quest)
        if landmark then
            line(landmark,"fff4e0",5)
            line(missing,"ffd181",6)
        end
        if pickup then line(quest.fieldGuide,"ece5d9") end
    else
        local steps=questInstructions(quest)
        if quest.cellarGuide then
            line(quest.cellarGuide,"fff4e0",10)
            line(L("Вход в подвал — 49,9 / 46,0"),"b7cbd4")
        end
        local objective=spot and spot.objective or (quest.pending and quest.pending[1])
        local done,need
        if objective then
            done,need=objective:match("(%d+)%s*/%s*(%d+)%s*$")
            done,need=tonumber(done),tonumber(need)
        end
        if spot and spot.objective and spot.done and spot.need and spot.need>0 then
            done,need=spot.done,spot.need
        end
        local progress=quest.active and not quest.leg and not quest.travelZone and not quest.supply
            and done and need and need>1 and done>=0 and done<=need and steps[1]==objective
        for i,step in ipairs(steps or {}) do
            if progress and i==1 then
                local title=step:gsub("%s*:?%s*%d+%s*/%s*%d+%s*$","")
                line(title.."   |cff88edbd"..done.." / "..need.."|r","f6eee1",10)
                y=y+6
                strip("track",textWidth-32,5,.24,.21,.17,1)
                if done>0 then strip("fill",(textWidth-32)*done/need,5,.32,.82,.62,1) end
                y=y+9
                if spot and spot.npc then line(spot.npc,"fff4e0",8) end
            elseif spot and spot.lootRate and step:sub(1,#spot.lootRate)==spot.lootRate then
                local info=L("Шанс добычи").."  |cffffd27c"..spot.lootRate.."|r"
                if progress and spot.itemGoal and spot.objective==objective and spot.npcID and spot.npcID>0
                    and spot.drops and spot.trials and spot.drops>0 and spot.drops<=spot.trials and done<need then
                    local kills=math.ceil((need-done)*spot.trials/spot.drops)
                    info=info.."   "..L("Около %d обысков"):format(kills)
                end
                line(info,"d6dfe4",6)
                line(step:sub(#spot.lootRate+1):gsub("^%s+",""),"b9d1df",4,GameFontHighlightSmall)
            elseif quest.leg and i==1 then
                local icon=quest.leg.kind=="Камень возвращения" and "|T134414:18:18:0:0|t  " or ""
                line(icon..step,"83e8bc",11)
            elseif not (coords and step:find(coords,1,true) and
                (step==coords or step==L("Примерно").." "..coords or (spot.npc and step:find(spot.npc,1,true)))) then
                line(step,"f6eee1",7)
            end
        end
        if quest.leg then
            for i=quest.turnInRow and 2 or 3,#quest.leg.lines do line(quest.leg.lines[i],"ffd181") end
            if quest.travelTarget==2548 and quest.leg.spot and quest.leg.spot.map~=1446 then
                line(L("Нет рейса? Из Танариса (68.6, 23.0) ходит корабль в Пороховой порт."),"ffd181")
            end
        elseif spot then line(spot.npc,"fff4e0") end
    end
    if coords then
        line((map and map.name.."   " or "")..(spot.approximate and L("Примерно").." " or "")..coords,"b9d1df")
    end
    if spot and spot.lootItem and planning.loot and quest.active and not quest.ready then
        local rows=planning.loot.rows(quest.id,spot.lootItem)
        if rows and #rows>1 then line(L("Шансы по мобам — в описании"),"88edbd",6) end
        if spot.npcID then line(planning.loot.mine(quest.id,spot.lootItem,spot.npcID),"88edbd",4) end
    end
    local gear=quest.itemUpgrade or quest.chainReward or quest.upgrade
    local why=quest.priorityReason
    if not quest.waitEvent and not quest.ready and not quest.leg and why
        and not (gear and gear.name and why:find(gear.name,1,true))
        and why~=L("Расстояние до цели неизвестно, темп пока оценить нельзя.") then
        line(why,"d8c6a9",10)
    end
    line(quest.chainNote,"b9d1df",8)
    local rewards=quest.xp and not quest.manualZone and questRewardCaption(quest,13) or ""
    if quest.routeRate and quest.legMinutes then
        line(L("Дорога ~%.1f мин.  Шаг ~%d XPM"):format(quest.legMinutes,quest.routeRate),"99dfff",7)
        if quest.planRate then line(L("По маршруту ~%d XPM"):format(quest.planRate),"83e8bc",5) end
    elseif not quest.manualZone and not ready and not quest.leg and spot and spot.measured
        and not quest.estimateLimited and quest.minutes then
        rewards=rewards..(rewards~="" and "     " or "")..L("%d мин."):format(math.max(1,math.floor(quest.minutes+.5)))
    end
    if gear or rewards~="" then
        y=y+12
        strip("divider",textWidth-32,1,.85,.66,.35,.42)
        if gear and gear.name then
            local color=ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[gear.quality or 1]
            local hex=color and color.hex or "|cff86e6ad"
            local icon=gear.icon and ("|T%s:20:20:0:0|t  "):format(gear.icon) or ""
            line(icon..hex..gear.name.."|r   "..L(gear==quest.chainReward and "За цепочку" or "Улучшение"),"83e8bc",10)
        end
        line(rewards,"b9d1df",9)
    end
    local keys=quest.waitEvent and L("Описание") or L("ЛКМ  Подробнее     ПКМ  Маршрут")
    if not quest.manualZone then keys=keys.."     "..L("Shift + ЛКМ  В чат") end
    line(keys,"ad9e88",14,GameFontHighlightSmall)
    for i=count+1,#tip.rows do tip.rows[i]:Hide() end
    tip:SetHeight(math.max(y+13,width>textWidth and 200 or 0))
    tip:Show()
end

function planning.trackerDifficulty(level, playerLevel)
    if not level or level <= 0 then return 0.87, 0.84, 0.77 end
    local color = GetQuestDifficultyColor and GetQuestDifficultyColor(level)
    if color and color.r and color.g and color.b then
        -- Lift the darkest channels for contrast against the brown tracker.
        return 0.18 + color.r * 0.82, 0.18 + color.g * 0.82, 0.18 + color.b * 0.82
    end
    local delta = level - playerLevel
    if delta >= 5 then return 1, 0.34, 0.3 end
    if delta >= 3 then return 1, 0.59, 0.21 end
    if delta >= -2 then return 1, 0.87, 0.32 end
    local green = GetQuestGreenRange and GetQuestGreenRange() or math.min(10, math.floor(playerLevel / 10) + 5)
    if delta >= -green then return 0.42, 0.94, 0.42 end
    return 0.66, 0.66, 0.66
end

do
    local button, combatButton, dirty
    local function resolve(row)
        if not row or not row.active or row.travelZone or row.leg or not row.id then return end
        local index = C_QuestLog.GetLogIndexForQuestID(row.id)
        if not index or index <= 0 then return end
        local count = C_Item.GetItemCount or GetItemCount
        local special = GetQuestLogSpecialItemInfo or C_QuestLog.GetQuestLogSpecialItemInfo
        if special then
            local link, texture, _, complete = special(index)
            if link then
                local id = tonumber(link:match("item:(%d+)"))
                if id and (not row.ready or complete) and count(id) > 0 then return id, texture end
                return
            end
        end
        local db = provider and provider.Quest
        local spell = C_Item.GetItemSpell or GetItemSpell
        if row.id==2987 and not row.ready and count and count(9466)>0 then return 9466 end
        if row.ready or not spell or not db or not db.sourceItemId or not db.Exists(row.id) then return end
        local id = db.sourceItemId(row.id)
        if id and id > 0 and count(id) > 0 and spell(id) then return id end
    end

    -- Keep protected anchors off the movable tracker so combat cannot lock its layout.
    local function update()
        if InCombatLockdown() then return end
        local card = compact.arrival
        if not arrival then
            button:Hide()
            combatButton:Hide()
            dirty = true
            return
        end
        if dirty or button.row ~= arrival then
            dirty, button.row = false, arrival
            local id, texture = resolve(arrival)
            button.id = id
            card.goal:SetWidth(id and 258 or 296)
            button:SetAttribute("item1", id and ("item:" .. id) or nil)
            combatButton.id = id
            combatButton:SetAttribute("item1", id and ("item:" .. id) or nil)
            if id then
                local icon = C_Item.GetItemIconByID or GetItemIcon
                local art = texture or (icon and icon(id)) or 134400
                button.icon:SetTexture(art)
                combatButton.icon:SetTexture(art)
                combatButton.caption:SetText(arrival.title)
            end
            combatButton:SetShown(id ~= nil)
        end
        local x, y = card:GetRight(), card:GetTop()
        if not card.goal:IsVisible() or not button.id or not x or not y then button:Hide() return end
        local scale = card:GetEffectiveScale() / UIParent:GetEffectiveScale()
        if x ~= button.x or y ~= button.y or scale ~= button.scale then
            button.x, button.y, button.scale = x, y, scale
            button:SetScale(scale)
            button:ClearAllPoints()
            button:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", x - 12, y - 40)
        end
        button:Show()
    end

    function planning.setupGuideItem(card)
        if InCombatLockdown() then
            card:RegisterEvent("PLAYER_REGEN_ENABLED")
            card:SetScript("OnEvent", function(self)
                self:UnregisterEvent("PLAYER_REGEN_ENABLED")
                planning.setupGuideItem(self)
            end)
            return
        end
        local function makeItemButton(parent)
            local button = CreateFrame("Button", nil, parent, "SecureActionButtonTemplate")
            button:Hide()
            button:SetSize(32, 32)
            button:SetFrameStrata(compact:GetFrameStrata())
            button:SetFrameLevel(card:GetFrameLevel() + 5)
            button:RegisterForClicks("AnyUp", "AnyDown")
            button:SetAttribute("type1", "item")
            button.icon = button:CreateTexture(nil, "ARTWORK")
            button.icon:SetAllPoints()
            button.icon:SetTexCoord(.07, .93, .07, .93)
            button:SetNormalTexture("Interface\\Buttons\\UI-Quickslot2")
            local rim = button:GetNormalTexture()
            rim:ClearAllPoints()
            rim:SetPoint("CENTER")
            rim:SetSize(54, 54)
            button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
            button:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_LEFT")
                GameTooltip:SetHyperlink("item:" .. self.id)
                GameTooltip:AddLine(L("ЛКМ — применить предмет"), 1, .82, 0)
                GameTooltip:Show()
            end)
            button:SetScript("OnLeave", GameTooltip_Hide)
            return button
        end
        -- Only the secure parents switch in combat. Both actions are armed beforehand.
        local function layer(condition)
            local frame = CreateFrame("Frame", nil, UIParent, "SecureHandlerStateTemplate")
            frame:SetAllPoints(UIParent)
            RegisterStateDriver(frame, "visibility", condition)
            return frame
        end
        button = makeItemButton(layer("[combat] hide; show"))
        combatButton = makeItemButton(layer("[combat] show; hide"))
        combatButton:SetPoint("CENTER", UIParent, "CENTER", 168, -92)
        combatButton:SetScale(1.25)
        local caption = combatButton:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        caption:SetPoint("TOP", combatButton, "BOTTOM", 0, -5)
        caption:SetWidth(154)
        caption:SetMaxLines(2)
        caption:SetShadowOffset(1, -1)
        combatButton.caption = caption
        card:HookScript("OnHide", function()
            dirty = true
            if not InCombatLockdown() then button:Hide() combatButton:Hide() end
        end)
        card:RegisterEvent("BAG_UPDATE_DELAYED")
        card:RegisterEvent("PLAYER_REGEN_ENABLED")
        card:SetScript("OnEvent", function(self)
            dirty = true
            if not InCombatLockdown() and not self:IsVisible() then
                button:Hide()
                combatButton:Hide()
            end
        end)
        card:SetScript("OnUpdate", update)
        dirty = true
    end
    function planning.refreshGuideItem() dirty = true end
end

drawCompact = function(rows, emptyMessage)
    planning.refreshGuideItem()
    visibleRows = rows
    local extra = arrival and ARRIVAL_HEIGHT or 0
    local top, bottom = compact:GetTop(), UIParent:GetBottom()
    local availableHeight = top and bottom and top - bottom - 6 or MINI_HEIGHT + extra
    local baseHeight = MINI_HEIGHT - MINI_ROWS * 36
    local limit = math.max(3, math.min(MINI_ROWS, math.floor((availableHeight - baseHeight - extra) / 36)))
    compact.rowLimit = limit
    offset = math.max(0, math.min(offset, #rows - limit))
    local arrivalIndex = 0
    if arrival then
        for i, row in ipairs(rows) do
            if row.id == arrival.id then
                arrival = row
                if i > offset and i <= offset + limit then arrivalIndex = i - offset end
                break
            end
        end
        local card = compact.arrival
        card.drop.label:SetText(L("Отказаться"))
        card.drop:SetShown(arrival.active and not arrival.travelZone or false)
        card.drop:SetEnabled(not InCombatLockdown())
        local goals = questInstructions(arrival)
        -- Keep the four-line card readable. The tooltip retains the full NPC name.
        local meeting=planning.escortMeeting(arrival)
        if meeting then
            local s=arrival.spot
            goals[1]=(arrival.ready and L("Сдай задание") or L("Возьми задание")).."  "..coordinatePair(s.x,s.y)
        end
        card:SetPoint("TOPLEFT", 9, -43 - arrivalIndex * 36)
        card.title:SetText(arrival.instance and not arrival.active and not arrival.ready and arrival.instance or arrival.supply and L(arrival.supply[2]) or arrivalIndex == 0 and arrival.title or meeting and arrival.spot.npc or L(compact.detailKind == "guide" and "Следующий шаг" or "Что сделать"))
        local instructions = {}
        if not arrival.travelZone and arrival.cellarGuide then instructions[#instructions + 1] = arrival.cellarGuide end
        for i = 1, math.min(3 - #instructions, #goals) do instructions[#instructions + 1] = goals[i] end
        card.goal:SetText(table.concat(instructions, "\n"))
        planning.fit(card.goal,card.goal:GetWidth(),4)
        planning.fit(card.title,169)
        local showStory = compact.detailStoryID == arrival.id
        card.goal:SetShown(not showStory)
        card.story:SetShown(showStory)
        if showStory then card.story:SetStory(planning.questStory(arrival)) end
        card.storyButton.label:SetText(L(arrival.leg and (planning.trip and "Стоп" or "В путь") or showStory and "Цели" or "Описание"))
        card.mapButton:SetEnabled(not arrival.waitEvent)
        card.mapButton.label:SetText(L(arrival.supply and "Аукцион" or "На карте"))
        local detailKind = compact.detailKind
        card.status:SetText(arrival.waitEvent and "" or arrival.supply and arrival.supply.treats and L("Зимний Покров") or arrival.supply and L(arrival.supply.farm and "Снятие шкур" or "Отнеси заказчику") or arrival.leg and (planning.trip and L("В пути") or L("ПКМ — маршрут")) or arrival.travelZone and (arrival.travelXP > 0 and ("~%d XP"):format(arrival.travelXP) or "") or detailKind == "guide" and L("ПКМ — маршрут") or detailKind == "arrived" and L("У цели") or
            (detailKind == "unmapped" and L("Точная точка неизвестна") or arrival.priorityShort or ""))
        local canRoute=arrival.active and arrival.spot and not arrival.waitEvent and not arrival.supply
            and ((not arrival.travelZone and not arrival.leg) or (arrival.turnInRow and arrival.leg)) and not planning.returning and not planning.trip
            and detailKind~="arrived" and (not destination or destination.id~=arrival.id)
        card.routeHere:SetShown(not not canRoute)
        card.status:SetShown(not canRoute)
        if destination and destination.id==arrival.id and not arrival.leg then card.status:SetText(L("Маршрут выбран")) end
        planning.fit(card.status,128)
    end
    compact.arrival:SetShown(arrival ~= nil)
    local shownRows = math.min(limit, #rows)
    compact:SetHeight(baseHeight + math.max(shownRows, arrival and 0 or 1) * 36 + extra)
    compact.message:SetText(#rows == 0 and not arrival and (emptyMessage or L("В этом списке пока пусто.")) or "")
    local pages = #rows > limit
    compact.range:SetText(pages and ("%d–%d / %d"):format(offset + 1, math.min(offset + limit, #rows), #rows) or "")
    compact.previous:SetShown(pages)
    compact.next:SetShown(pages)
    compact.previous:SetEnabled(offset > 0)
    compact.next:SetEnabled(offset + limit < #rows)
    for name, button in pairs(compact.tabs) do
        local selected = name == tab
        button.fill:SetColorTexture(selected and 0.33 or 0.15, selected and 0.22 or 0.108,
            selected and 0.11 or 0.077, 1)
    end
    local playerLevel = UnitLevel("player")
    for i, button in ipairs(compact.rows) do
        button:SetPoint("TOPLEFT", 9, -43 - (i - 1) * 36 - (arrival and i > arrivalIndex and ARRIVAL_HEIGHT or 0))
        local row = i <= limit and rows[offset + i] or nil
        button.data = row
        button:SetShown(row ~= nil)
        if row then
            local priority = priorities[row.priority or 2]
            local r, g, b = unpack(priority.color)
            button.rail:SetColorTexture(r, g, b, 0.95)
            button.symbol:SetText(row.waitEvent and "|TInterface\\Icons\\INV_Misc_PocketWatch_01:14:14|t" or row.ready and "?" or (row.active and "-" or (row.observedStart and not row.liveOffer and "~" or "!")))
            button.symbol:SetTextColor(r, g, b)
            local badge = row.instance and ("|cffc3adff["..row.instance.."]|r ") or ""
            button.title:SetText(badge .. (row.event and ("|T"..row.event.icon..":15:15|t  "..row.title) or row.winterMin and ("|TInterface\\AddOns\\"..ADDON.."\\WinterGift:15:15|t  "..row.title) or row.manualZone and row.title or row.routeStep and ("%d. [%d] %s"):format(row.routeStep, row.level, row.title)
                or ("[%d] %s"):format(row.level, row.title)))
            button.title:SetTextColor(planning.trackerDifficulty(row.level, playerLevel))
            button.detail:SetTextColor(r, g, b)
            button.detail:SetText(row.nearbyHint and (L("Уточни у NPC").."  "..math.floor(row.spot.yards*.9144+.5).." "..L("м")) or row.turnInLabel or row.manualZone and row.leg.action or row.travelZone or planning.routeAction(row) or (row.active and not row.ready and row.pending and row.pending[1]) or row.priorityShort)
            local reward = row.waitEvent and "" or questRewardCaption(row, 10)
            local tile = button.item
            tile.reward = row.chainReward or row.itemUpgrade
            button.rewards:SetPoint("TOPRIGHT", tile.reward and -37 or -8, -18)
            button.rewards:SetText(reward)
            local space=MINI_WIDTH-18-25-(tile.reward and 37 or 8)
            button.detail:SetWidth(math.max(110,space-math.min(133,button.rewards:GetStringWidth())-6))
            tile:SetShown(tile.reward ~= nil)
            if tile.reward then
                tile.icon:SetTexture(tile.reward.icon)
                local qualityColor = C_Item.GetItemQualityColor or GetItemQualityColor
                local r, g, b = qualityColor(tile.reward.quality or 1)
                if tile.reward.gain then r, g, b = 0.42, 0.92, 0.70 end
                tile.border:SetColorTexture(r or 0.37, g or 0.48, b or 0.54, 1)
            end
        end
    end
end

planning.borderAdvice={
    ["1413/1441"]="Великий подъём. Осторожно, охрана Орды",
    ["1427/1428"]="Через Чёрную гору на юг",
    ["1428/1427"]="Через Чёрную гору на север",
    ["1418/2548"]="На юго-восток от Каргата, к южному проходу",
    ["2548/1418"]="На северо-запад к проходу в Бесплодные земли",
    ["1433/2548"]="От Приозерья по дороге на восток",
    ["2548/1433"]="К западному проходу в Красногорье",
    ["1443/2652"]="На юг Пустошей, через Долину Костей",
    ["2652/1443"]="Через Долину Костей на северо-западе",
    ["1452/2482"]="Зелье в Круговзоре 60.8, 37.8. Затем южный тоннель",
    ["2482/1452"]="Через тоннель в Зимние Ключи",
}
function planning.travelLeg(context, target)
    local source = context.map
    if not source or source == target then return end
    local path = addon.travelPath(source, target, context.side)
    if not path then
        source = planning.localZone(source)
        path = addon.travelPath(source, target, context.side)
    end
    if not path or not path[1] or path[1].to==context.map then return end
    -- Route from the real city. Only skip the generic exit when the next
    -- Durotar landmark already gives us a usable waypoint (e.g. zeppelin).
    if source==1454 and path[1].to==1411 and path[1].kind=="По дороге"
        and path[2] and path[2].x and path[2].y then
        source=1411
        table.remove(path,1)
    end
    -- Project named border crossings onto the departure map without mutating cached edges.
    local edge=path[1]
    if edge.kind=="По дороге" and not edge.x and edge.from==source then
        local x,y=addon.roadExit(source,edge.to,context)
        if x then path[1]={from=source,to=edge.to,cost=edge.cost,kind=edge.kind,x=x,y=y} end
    end
    local function describe(edge)
        local name = edge.name and L(edge.name) or C_Map.GetMapInfo(edge.to).name
        if edge.to == 1434 and edge.kind == "Дирижабль" then return L("Дирижабль до Гром’гола") end
        return L(edge.kind) .. " — " .. name
    end
    local e = path[1]
    local coords = e.to == 2482 and L("Проверь доступ на Хиджал") or L("Ориентир по зоне")
    local spot
    if e.x then
        spot = mapPoint(source, e.x, e.y, context)
        coords = (source == 1411 and e.to == 1434 and L("Северная площадка") .. "  " or "") ..
            ("%.1f, %.1f"):format(e.x, e.y)
    elseif e.kind == "Камень возвращения" then
        coords = L("Используй камень из сумки")
    elseif e.kind == "Портал" then
        coords = L("Открой портал и войди в него")
    elseif e.kind == "Телепорт" then
        coords = L("Примени заклинание")
    end
    local advice=e.kind=="По дороге" and planning.borderAdvice[source.."/"..e.to]
    if advice then coords=L(advice)..(spot and ("  "..coords) or "") end
    local lines = {}
    local cost=0
    for i,edge in ipairs(path) do
        cost=cost+(edge.cost or 0)
        lines[i] = i .. ". " .. describe(edge) .. (edge.x and ("  %.1f, %.1f"):format(edge.x,edge.y) or "")
    end
    return {target=target,key = table.concat(lines,"/") .. source, spot = spot, kind = e.kind, action = describe(e), coords = coords,
        cost=cost, lines = lines, nextStep = lines[2] or L("После прибытия следуй гиду")}
end

function planning.eventBlocked(row)
    if not row then return end
    if row.failed then return {short=L("Задание провалено")} end
    return row.waitEvent or (addon.Events and addon.Events.check and addon.Events.check(row))
end
function planning.tripStep(zone, context)
    local step = {}
    for k, v in pairs(zone.routeQuest) do step[k] = v end
    step.travelZone, step.travelSummary, step.travelXP = zone.title, zone.summary, zone.xp
    step.travelTarget = -zone.id
    step.leg = planning.travelLeg(context, step.travelTarget)
    return step
end

-- Keep the original journal row intact for the final walk and guide ranking.
function planning.turnInStep(row,ctx,cache)
    local spot=row.spot
    if not row.ready or row.failed or row.waitEvent or row.supply or row.leg or row.travelZone
        or not ctx.map or not spot or not spot.map or planning.isNearby(spot,ctx) then return end
    local target=spot.map
    local info=C_Map.GetMapInfo(target)
    if not info then return end
    local leg=cache and cache[target]
    if leg==nil then
        leg=planning.travelLeg(ctx,target)
        local zone=planning.localZone(target)
        if not leg and zone and zone~=target and zone~=planning.localZone(ctx.map) then
            leg=planning.travelLeg(ctx,zone)
        end
        if cache then cache[target]=leg or false end
    end
    local step={}
    for k,v in pairs(row) do step[k]=v end
    step.turnInRow=row
    step.travelTarget=leg and leg.target or target
    step.travelZone,step.travelXP,step.leg=info.name,row.xp or 0,leg or nil
    step.travelSummary=L("Маршрут неизвестен. Открой карту.")
    step.turnInLabel=info.name.."  "..(leg and L(leg.kind) or L("На карте"))
    return step
end

function planning.turnInList(rows,ctx)
    local cache,order,groups={},{},{}
    for i,row in ipairs(rows) do
        local step=planning.turnInStep(row,ctx,cache) or row
        rows[i],order[step]=step,i
        if step.turnInRow and step.leg then
            local id=step.travelTarget
            groups[id]=groups[id] or {first=i,count=0}
            groups[id].count=groups[id].count+1
        end
    end
    local function cost(q)
        if q.waitEvent or q.failed then return math.huge end
        if q.turnInRow then return q.leg and q.leg.cost or 100000 end
        return q.spot and (q.spot.yards or 0)/540 or 100001
    end
    table.sort(rows,function(a,b)
        local x,y=cost(a),cost(b)
        if x~=y then return x<y end
        local ga,gb=groups[a.travelTarget],groups[b.travelTarget]
        local ia,ib=ga and ga.first or order[a],gb and gb.first or order[b]
        if ia~=ib then return ia<ib end
        return order[a]<order[b]
    end)
    for _,step in ipairs(rows) do
        local group=groups[step.travelTarget]
        if group and group.count>1 then
            step.turnInLabel=step.travelZone.." ("..group.count..")  "..L(step.leg.kind)
        end
    end
    return rows
end

function planning.cancelTrip()
    planning.trip = nil
    if destination and destination.transport then
        destination = nil
        hideNavigation()
    end
end

function planning.beginTrip(step)
    local wait=planning.eventBlocked(step)
    if wait then print(wait.short); return end
    if not step.leg or not compact or not navigation or InCombatLockdown() then return end
    if destination and destination.waypoint and ownsWaypoint(destination.spot) then C_Map.ClearUserWaypoint() end
    if destination and destination.tracksQuest and C_SuperTrack.GetSuperTrackedQuestID() == destination.id then
        C_SuperTrack.SetSuperTrackedQuestID(0)
    end
    destination, planning.followGuide = nil, nil
    hideNavigation()
    planning.trip = {step = step}
    if planning.tripClock then planning.tripClock(planning.trip) end
    if planning.trackerMode() == "advisor" then
        compact:Show()
        compact.body:Show()
        compact.expand.label:SetText("-")
    end
    tab, offset, arrival = "now", 0, step
    compact.detailKind, compact.detailStoryID = "guide", nil
    planning.drawGuide(questContext(false))
end

function planning.atlasActions.flight(mark)
    if InCombatLockdown() then print(L("Обновление после боя"));return end
    local ctx=questContext(false)
    local map=mark.origin
    local spot=mapPoint(map,mark.originX*100,mark.originY*100,ctx)
    local target=planning.localZone(map) or map
    local step={id=-target,title=mark.name or L("Полётка"),level=ctx.level,xp=0,gold=0,
        flightPin=true,spot=spot,travelTarget=target}
    local leg=not planning.isNearby(spot,ctx) and planning.travelLeg(ctx,target)
    if not leg and not spot.measured and map~=ctx.map then print(L("Нет маршрута к полётке."));return end
    addon.CloseAtlas()
    if leg then
        step.manualZone,step.travelZone,step.leg=true,step.title,leg
        planning.beginTrip(step)
    else startNavigation(step,false) end
end

function planning.atlasActions.travel(map, preview)
    if InCombatLockdown() then return end
    local context = questContext(false)
    local info = C_Map.GetMapInfo(map)
    local leg = info and planning.travelLeg(context, map)
    if preview then return leg end
    if not leg then return end
    addon.CloseAtlas()
    planning.beginTrip({id = -map, title = info.name, level = context.level, xp = 0,
        travelZone = info.name, travelTarget = map, travelXP = 0, leg = leg, manualZone = true})
end

function planning.tripRoute(context)
    local trip = planning.trip
    if not trip then return end
    local step = trip.step
    if planning.returning then return {step} end
    if UnitOnTaxi and UnitOnTaxi("player") then
        if destination and destination.transport then destination = nil; hideNavigation() end
        if step.localFlight and not trip.boarded then trip.boarded=GetTime() end
        trip.key = nil
        return {step}
    end
    if step.localFlight and trip.boarded then
        local f=step.localFlight
        local dt=GetTime()-trip.boarded
        local gap=context.world and planning.travelMinutes(context,f.to)
        if gap and gap<.22 and dt>4 and dt<1800 and ForeverQuestAdvisorDB then
            local log=ForeverQuestAdvisorDB.flightTimes or {}
            ForeverQuestAdvisorDB.flightTimes=log
            log[f.key]=log[f.key] and .6*log[f.key]+.4*dt/60 or dt/60
        end
        planning.cancelTrip()
        step.localFlight,step.leg,step.travelZone,step.travelTarget=nil,nil,nil,nil
        if gap and gap<.22 then startNavigation(step,false) end
        return
    end
    if not step.localFlight and context.map and (context.map == step.travelTarget or planning.localZone(context.map) == step.travelTarget) then
        if planning.finishClock then planning.finishClock(trip) end
        planning.cancelTrip()
        if step.turnInRow then
            compact.guideStep,arrival=nil,nil
            startNavigation(step.turnInRow,false)
            if destination and destination.id==step.id and not planning.trip then
                tab,offset,arrival="ready",0,step.turnInRow
                compact.detailKind="selected"
            end
            return
        end
        if step.flightPin then
            step.leg,step.manualZone,step.travelZone=nil,nil,nil
            startNavigation(step,false)
            return
        end
        if (tab and tab~="now") or not compact:IsShown() or not compact.body:IsShown() then
            if not step.manualZone then startNavigation(step, false) end
            return
        end
        compact.guideStep, arrival = nil, nil
        planning.followGuide = not step.manualZone or nil
        return
    end
    if trip.key and not trip.missingExit and trip.source == context.map and trip.cache == addon.travelRevision then return {step} end
    trip.source, trip.cache = context.map, addon.travelRevision
    local leg = step.localFlight and step.leg or planning.travelLeg(context, step.travelTarget)
    -- Transport loading screens and intermediate flight zones aren't destinations.
    if not leg and context.map and C_Map.GetMapInfo(context.map) and C_Map.GetMapInfo(context.map).mapType == Enum.UIMapType.Zone then
        planning.cancelTrip()
        compact.guideStep, arrival = nil, nil
        return
    end
    if leg and leg.key ~= trip.key then
        trip.key, step.leg = leg.key, leg
        trip.missingExit=not leg.spot and leg.kind=="По дороге" and not context.world
        if not leg.spot then
            destination = nil
            hideNavigation()
            return {step}
        end
        destination = {id = step.id, row = step, map = leg.spot.map, spot = leg.spot, transport = true}
        navigation.displayBearing, navigation.point = nil, nil
        navigation:SetAlpha(1)
        navigation:Show()
        updateNavigation()
    end
    return {step}
end

function planning.applyFocus(route,context)
    local focus=compact.focus
    if focus and (not focus.row.instance or (IsInGroup and IsInGroup())) and focus.anchor.map==context.map and not planning.trip and not planning.returning
        and not (route[1] and route[1].escort) and not (destination and (destination.manual or destination.transport or not (destination.row and destination.row.active)))
        and GetTime()<focus.anchor.expires then
        local spot=mapPoint(focus.spot.map,focus.spot.x,focus.spot.y,context)
        if spot.measured and spot.yards<=120 then
            for i=#route,1,-1 do if route[i].id==focus.row.id then table.remove(route,i) end end
            local work={}
            for k,v in pairs(focus.row) do work[k]=v end
            work.spot=focus.spot
            work.spot.yards=spot.yards
            table.insert(route,1,work)
            for i,q in ipairs(route) do q.routeStep=i end
            if destination and destination.row and destination.row.active then planning.clearDestination() end
            if not destination then
                arrival,compact.detailKind=work,"guide"
                planning.gatherFocus=nil
                return true
            end
        end
    end
end

function planning.attachFlight(q)
    if not q.localFlight or q.leg or q.travelZone or q.escort then return end
    local f=q.localFlight
    local action=L("Полёт").." — "..(f.to.npc or L("Полётка"))
    local coords=coordinatePair(f.from.x,f.from.y)
    q.leg={spot=f.from,key=f.key,kind="Полёт",action=action,coords=coords,
        cost=q.legMinutes,lines={action.."  "..coords}}
    q.travelTarget,q.travelZone,q.travelXP=q.spot.map,action,q.xp or 0
end

function planning.flightFromPlayer(row,ctx)
    if not ctx.point or not row.spot or row.spot.map~=ctx.map or row.escort then return end
    local x,y=ctx.point:GetXY()
    local origin={map=ctx.map,x=x*100,y=y*100,world=ctx.world,continent=ctx.continent}
    local minutes,flight=planning.localCosts(ctx)(origin,row.spot)
    if not flight then return end
    local step={}
    for k,v in pairs(row) do step[k]=v end
    step.localFlight,step.legMinutes=flight,minutes
    planning.attachFlight(step)
    return step
end

function planning.drawGuide(context)
    compact.routeContext=context
    compact.routeCandidates=compact.routeCandidates or {}
    local route = planning.tripRoute(context) or planning.localQuests(compact.routeCandidates, context, true)
    planning.applyFocus(route,context)
    if context.map and not planning.trip and not (route[1] and (route[1].escort or route[1].event or (route[1].spot and route[1].spot.working))) then
        local remote
        for _,q in ipairs(compact.routeCandidates) do
            if not q.failed and not q.waitEvent and q.event and q.active and q.spot and not planning.isNearby(q.spot,context)
                and (q.ready or (not q.group and q.level<=context.level+3))
                and (not remote or q.event.left<remote.event.left) then remote=q end
        end
        if remote then
            local zone=planning.zoneRoutes({remote},context)[1]
            if zone and zone.routeQuest then
                local step=planning.tripStep(zone,context)
                if step.leg then
                    table.insert(route,1,step)
                    for i=2,#route do route[i].routeStep=i end
                end
            end
        end
    end
    if not route[1] and context.map then
        local travel = {}
        for _, row in ipairs(compact.routeCandidates) do
            if not row.failed and not row.waitEvent and row.active and row.spot and not planning.isNearby(row.spot, context)
                and (row.ready or (not row.group and row.level <= context.level + 3 and row.priority ~= 3)) then
                travel[#travel + 1] = row
            end
        end
        local zones = planning.zoneRoutes(travel, context)
        local best, value
        for _, zone in ipairs(zones) do
            -- A cluster of quests can justify travel better than one distant errand.
            local score = zone.score * (zone.spot.measured and 1.3 or 1)
                * (1 + math.min(3, #zone.lines - 1) * 0.3)
            if not best or score > value then best, value = zone, score end
        end
        if best then
            local step = planning.tripStep(best, context)
            route[1] = step
        end
    end
    local first = route[1]
    -- Subsequent legs start at hypothetical stops until the player selects one.
    if first and first.localFlight then planning.attachFlight(first) end
    local key = first and (first.id .. "/" .. (first.ready and "ready" or first.active and "work" or "new"))
    if first and first.travelZone then key = key .. "/travel/" .. (first.leg and first.leg.key or "") end
    if first and first.active and not first.ready then
        key = key .. "/" .. (first.spot and first.spot.objective or (first.pending and first.pending[1]) or ""):gsub("%d+%s*/%s*%d+", "")
    end
    planning.guideID = first and first.id
    -- Keep progress live without restarting the arrow for every item.
    local target=first and not first.travelZone and first.spot
    local previous=compact.guideTarget
    local moved=target and previous and (target.map~=previous.map
        or (target.x and previous.x and math.abs(target.x-previous.x)>.1)
        or (target.y and previous.y and math.abs(target.y-previous.y)>.1))
    local advance = planning.followGuide and (compact.guideStep ~= key or moved or (not not target ~= not not previous))
    compact.guideTarget=target
    if arrival then
        local present = false
        for _, row in ipairs(route) do
            if row.id == arrival.id then arrival=row; present = true; break end
        end
        if not present then arrival, compact.guideStep = nil, nil end
    end
    if compact.guideStep ~= key or compact.reopenGuide then
        compact.reopenGuide=nil
        compact.guideStep = key
        offset = 0
        if not arrival or compact.detailKind == "guide" or (compact.detailKind~="selected" and arrival.id == compact.previousGuideID) then
            arrival = first
            compact.detailKind, compact.detailStoryID = "guide", nil
        end
        compact.previousGuideID = first and first.id
    end
    if planning.returning or (destination and destination.manual) or (target and target.working) then advance=false end
    if advance and first and first.localFlight and first.leg and not planning.trip
        and not InCombatLockdown() and not (destination and destination.waypoint and not ownsWaypoint(destination.spot)) then
        planning.beginTrip(first)
        return
    end
    if advance and (not first or first.travelZone) then planning.followGuide = nil end
    if advance then
        -- Continue only after a deliberate right click on step one. Never replace
        -- a third-party waypoint or redirect a manual route from another tab.
        if destination and destination.waypoint and not ownsWaypoint(destination.spot) then
            planning.followGuide = nil
        else
            if destination and destination.waypoint then C_Map.ClearUserWaypoint() end
            if destination and destination.tracksQuest and C_SuperTrack.GetSuperTrackedQuestID() == destination.id then
                C_SuperTrack.SetSuperTrackedQuestID(0)
            end
            destination = nil
            hideNavigation()
            if first and first.spot and not first.travelZone then
                destination = {id = first.id, row = first, map = first.spot.map, spot = first.spot}
                navigation.displayBearing, navigation.point = nil, nil
                navigation:Show()
                updateNavigation()
            end
        end
    end
    -- Keep uncertain pickups outside automatic navigation and escort priority.
    if not planning.trip and not (first and first.escort) then
        local inserted=0
        for _,hint in ipairs(compact.pickupHints or {}) do
            if inserted>=3 then break end
            inserted=inserted+1
            table.insert(route,math.min(#route+1,1+inserted),hint)
        end
    end
    if compact.savedTabs then compact.savedTabs.now = route end
    drawCompact(route, (compact.waitingCount or 0)>0 and L("Сезонные задания ждут события. Даты во вкладке «Сдать».")
        or L("Заданий рядом нет. Маршрут — в обзоре на L."))
end

-- Pace uses actual character XP, independent of route estimates.
function planning.paceSample(p,now,level,xp,cap)
    if not p.start then p.start=now;p.gains={} end
    local gain=0
    if p.level==level then gain=xp-p.xp
    elseif p.level and level==p.level+1 then gain=p.cap-p.xp+xp end
    p.level,p.xp,p.cap=level,xp,cap
    if gain>0 then
        local last=p.gains[#p.gains]
        if last and last.at==now then last.xp=last.xp+gain
        else p.gains[#p.gains+1]={at=now,xp=gain} end
    end
    return math.max(0,gain)
end
function planning.paceStats(p,now)
    if not p.start then return end
    local elapsed=now-p.start
    local bins={}
    for i=1,20 do bins[i]=0 end
    local recent,previous=0,0
    for i=#p.gains,1,-1 do
        local g=p.gains[i]
        local age=now-g.at
        if age>=1200 then table.remove(p.gains,i)
        elseif age>=0 then
            local k=20-math.floor(age/60)
            bins[k]=bins[k]+g.xp
            if age<600 then recent=recent+g.xp else previous=previous+g.xp end
        end
    end
    local rate=elapsed>=60 and math.floor(recent*60/math.min(600,elapsed)+.5)
    local diff=elapsed>=1200 and previous>0 and math.floor((recent/previous-1)*100+.5)
    return rate,diff,bins,elapsed,previous
end
function planning.zoneHistory(map,level,create)
    if not ForeverQuestAdvisorDB or not map or not level then return end
    local db=ForeverQuestAdvisorDB
    db.paceZones=db.paceZones or {}
    local h=db.paceZones[map]
    if h and math.abs(h.level-level)>3 then h=nil end
    if not h and create then
        h={level=level,xp=0,seconds=0,kills=0,combat=0}
        db.paceZones[map]=h
    end
    return h
end
function planning.killSeconds(map,level)
    local h=planning.zoneHistory(map,level)
    if h and h.kills>=5 then return math.max(3,math.min(90,h.combat/h.kills)) end
end
function planning.learnZone(map,level,seconds,gain)
    local h=planning.zoneHistory(map,level,true)
    if not h then return end
    local decay=math.min(1,3600/math.max(1,h.seconds+seconds))
    h.seconds=h.seconds*decay+seconds
    h.xp=h.xp*decay+gain
end
function planning.tripClock(trip)
    local from=C_Map.GetBestMapForUnit("player")
    if from and trip.step.travelTarget and not trip.step.localFlight then
        trip.paceKey=from.."/"..trip.step.travelTarget
        trip.started=GetTime()
    end
end
function planning.finishClock(trip)
    if not trip.started or not ForeverQuestAdvisorDB then return end
    local dt=GetTime()-trip.started
    if dt<5 or dt>1800 then return end
    local db=ForeverQuestAdvisorDB
    db.paceTrips=db.paceTrips or {}
    local r=db.paceTrips[trip.paceKey] or {n=0,minutes=0}
    r.n=math.min(5,r.n+1)
    r.minutes=r.minutes+(dt/60-r.minutes)/r.n
    db.paceTrips[trip.paceKey]=r
end
function planning.paceZones(rows,ctx)
    local tasks={}
    for _,q in ipairs(rows) do
        if q.active and q.spot and not q.ready and not q.group and not q.event and not q.winterMin
            and q.level<=ctx.level+2 and q.xp>0 then tasks[#tasks+1]=q end
    end
    local list={}
    for _,zone in ipairs(planning.zoneRoutes(tasks,ctx)) do
        if #zone.lines>=2 and (zone.nearby or zone.leg) then
            local travel=zone.spot and zone.spot.yards/540 or 0
            local work=math.max(1,zone.minutes-travel)
            local history=planning.zoneHistory(-zone.id,ctx.level)
            if not zone.nearby and zone.leg.cost then
                local trips=ForeverQuestAdvisorDB and ForeverQuestAdvisorDB.paceTrips
                local t=trips and ctx.map and trips[ctx.map.."/"..(-zone.id)]
                travel=(t and t.minutes or zone.leg.cost)+2
                zone.measuredTrip=t and t.n
            end
            local pace=zone.xp/work
            if history and history.seconds>=600 then
                local weight=math.min(.7,history.seconds/3600)
                zone.personal=history.xp*60/history.seconds
                pace=pace*(1-weight)+zone.personal*weight
            end
            zone.travel=travel
            zone.rate=math.floor(pace*work/(work+travel)+.5)
            list[#list+1]=zone
        end
    end
    table.sort(list,function(a,b)
        if a.rate==b.rate then return a.id>b.id end
        return a.rate>b.rate
    end)
    return list
end
function planning.updatePaceZones(rows,ctx)
    if not compact.pace then return end
    local b=compact.pace
    b.zones=planning.paceZones(rows,ctx)
    local best=b.zones[1]
    b.suggest=best and -best.id or (addon.levelZone and addon.levelZone(ctx))
    local info=b.suggest and C_Map.GetMapInfo(b.suggest)
    b.suggestName=info and info.name or L("Обзор")
    b.zone:SetText(L("Сменить локацию"))
end

function planning.combatFocus()
    if tab~="now" or not compact or not compact:IsShown() or not compact.body:IsShown()
        or not compact.savedTabs or not compact.routeCandidates or planning.trip or planning.returning then return end
    local guid=noSecret(UnitGUID("target"))
    local npc=guid and tonumber(guid:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-") or "")
    if not npc then return end
    local ctx=questContext(false)
    local f=planning.workFocus(compact.routeCandidates,ctx,npc,GetTime())
    if not f or f.spot.npcID~=npc then return end
    compact.focus=f
    local route=compact.savedTabs.now
    if route and planning.applyFocus(route,ctx) then
        offset=0
        planning.guideID=f.row.id
        drawCompact(route)
    end
end

local function refreshCompact()
    if not compact or not compact:IsShown() or not compact.body:IsShown() then return end
    if InCombatLockdown() then
        drawCompact(compact.savedTabs and compact.savedTabs[tab] or {}, L("Обновление после боя"))
        return
    end
    loadProviders()
    local context = questContext(false)
    local rows, active, total = activeRows(context)
    planning.atlasActiveSnapshot = rows
    local guid=UnitGUID and noSecret(UnitGUID("target"))
    local npc=guid and tonumber(guid:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-") or "")
    compact.focus=planning.workFocus(rows,context,npc,GetTime())
    if arrival and arrival.active then
        local fresh=active[arrival.id]
        if not fresh then arrival=nil
        else
            for _, row in ipairs(rows) do
                if row.id==arrival.id then
                    if row.failed then arrival=nil
                    elseif tab~="now" or row.waitEvent then arrival=row end
                    break
                end
            end
        end
    end
    local ringID, stage, ring
    if context.level >= 36 and UnitFactionGroup("player") == "Horde" then
        ringID, stage = nextRingStage(active, completeSet())
        if ringID then ring = gearUpgrade(275043, context.level) end
    end
    local events=addon.Events and addon.Events.guideEvents() or {}
    local function prepare(row)
        row.event=events[row.seasonKey] or row.winterMin and events.winter or events[row.section]
        if row.active then
            row.itemUpgrade = questItemReward(row.id, context.level)
        end
        if ring and row.id == ringID then
            row.chainReward = ring
            row.chainNote = (L("Этап %d из %d. Награда в финале — %s. На бои арены нужна группа."))
                :format(stage, #ringSteps, ring.name)
        end
        rankQuest(row, context.level)
    end
    local ready = {}
    for _, row in ipairs(rows) do
        prepare(row)
        local trip=planning.trip and planning.trip.step
        if trip and trip.id==row.id and (row.failed or row.waitEvent or
            (row.ready and not trip.ready) or (row.spot and trip.spot and row.spot.map~=trip.spot.map)) then
            planning.cancelTrip()
            compact.guideStep=nil
        end
        if destination and row.id==destination.id and (row.failed or row.waitEvent) then
            planning.clearDestination()
        end
        if row.ready then ready[#ready + 1] = row end
    end
    sortPriority(ready)
    local ordered={}
    for _,q in ipairs(ready) do if not q.waitEvent then ordered[#ordered+1]=q end end
    compact.waitingCount=#ready-#ordered
    compact.count:SetText((L("%d  /  %d к сдаче")):format(total or #rows, #ordered))
    for _,q in ipairs(ready) do if q.waitEvent then ordered[#ordered+1]=q end end
    ready=planning.turnInList(ordered,context)
    compact.readyRevision=addon.travelRevision
    if arrival and arrival.waitEvent and tab=="now" then arrival=nil end
    local done, found = completeSet(), {}
    local offers, pins = planning.mapQuestPins(context.map, context, done)
    local zone = context.map and planning.localZone(context.map)
    if zone and zone ~= context.map then
        local zoneOffers, zonePins = planning.mapQuestPins(zone, context, done)
        for id, spot in pairs(zonePins) do pins[id] = pins[id] or spot end
        for id, spot in pairs(zoneOffers) do
            if not offers[id] then offers[id] = spot end
        end
    end
    local candidates = {}
    for _, row in ipairs(rows) do
        row.escort = planning.isEscort(row)
        local pin = pins[row.id]
        if not row.failed and not row.waitEvent and not row.supply and pin and (not row.spot or (not row.ready and not planning.isNearby(row.spot, context))) then
            local copy = {}
            for k, v in pairs(row) do copy[k] = v end
            copy.spot = pin
            copy.minutes = math.max(0.35, row.minutes - (row.spot and row.spot.yards / 540 or 10) + pin.yards / 540)
            row = copy
        end
        if not row.failed and not row.waitEvent then candidates[#candidates + 1] = row end
    end
    local full = (C_QuestLog.IsQuestLogFull and C_QuestLog.IsQuestLogFull()) or (total or #rows) >= 40
    for id, spot in pairs(offers) do
        if not active[id] and not done[id] then
            local row = planning.applyLiveOffer(makeQuest(id, nil, context, true), spot, context)
            prepare(row)
            found[#found + 1] = row
            local previous = planning.previous[id]
            row.followUp = previous and done[previous]
            if not full and row.level <= context.level + 3 and (row.event or row.followUp or row.priority < 3
                or (row.level>=context.level-5 and spot.measured and spot.yards<=200))
                and (not row.group or (IsInGroup and IsInGroup())) then
                candidates[#candidates + 1] = row
            end
        end
    end
    sortPriority(found)
    compact.pickupHints={}
    for _,hint in ipairs(planning.nearbyHints(context,active,done)) do
        if not done[hint.id] and not offers[hint.id] and not hint.waitEvent and not hint.failed then
            found[#found+1]=hint
            if not full and hint.level>=context.level-5 and hint.level<=context.level+3
                and (not hint.group or (IsInGroup and IsInGroup())) then
                compact.pickupHints[#compact.pickupHints+1]=hint
            end
        end
    end
    compact.tabs.new.label:SetText(L("! Взять")..(#found>0 and (" ("..#found..")") or ""))
    planning.updatePaceZones(candidates,context)
    compact.savedTabs = {ready = ready, new = found, now = tab ~= "now" and planning.localQuests(candidates, context, true) or {}}
    if tab == "ready" then
        drawCompact(ready, L("Нет заданий к сдаче."))
        return
    end
    if tab == "new" then
        if #found>1 then
            local first,rest={},{}
            for _,row in ipairs(found) do
                local list=row.spot and row.spot.dialog and row.spot.dialog.at==planning.lastNpcTalk and first or rest
                list[#list+1]=row
            end
            for _,row in ipairs(rest) do first[#first+1]=row end
            found=first
        end
        drawCompact(found, L("Открой диалог с NPC, чтобы увидеть его задания."))
        return
    end
    compact.routeCandidates, compact.routeContext = candidates, context
    planning.drawGuide(context)
end

function addon.RefreshEventRoutes()
    if InCombatLockdown() or planning.returning then planning.deferCalendar=true; return end
    planning.deferCalendar=nil
    if destination and planning.eventBlocked(destination.row) then
        planning.clearDestination()
    end
    if planning.trip and planning.eventBlocked(planning.trip.step) then planning.cancelTrip() end
    refreshCompact()
end

function planning.updateLocalRoutePosition()
    if planning.returning then return end
    if (tab=="new" or (tab=="now" and not planning.trip)) and compact and compact:IsShown() and compact.body:IsShown() and not InCombatLockdown() then
        local now=GetTime()
        if now >= (planning.offerCheck or 0) and not compact.body:IsMouseOver() then
            planning.offerCheck=now+3
            local map,_,world=playerLocation()
            local x,y
            if world then x,y=world:GetXY() end
            local last=planning.offerLocation
            if x and (not last or last.map~=map or (last.x-x)^2+(last.y-y)^2>50^2 or now-last.time>=30) then
                planning.offerLocation={x=x,y=y,map=map,time=now}
                refreshCompact()
            end
        end
        if tab=="new" and not planning.trip then return end
    end
    if tab=="ready" and compact and compact:IsShown() and compact.body:IsShown() and not InCombatLockdown()
        and compact.readyRevision~=addon.travelRevision then
        refreshCompact()
        return
    end
    if (planning.trip or tab=="ready" or (tab=="now" and arrival and arrival.leg)) and not InCombatLockdown() then
        local side=UnitFactionGroup("player")
        local changed=addon.checkTravelOptions(side=="Horde" and 2 or side=="Alliance" and 1 or 0)
        if changed and not planning.trip then refreshCompact(); return end
    end
    if planning.trip and not InCombatLockdown() then
        local ctx = questContext(false)
        local previousKey = planning.trip.key
        if not planning.tripRoute(ctx) then
            refreshCompact()
        elseif tab=="now" and previousKey ~= planning.trip.key then
            planning.drawGuide(ctx)
        end
        return
    end
    if tab ~= "now" or not compact or not compact:IsShown() or not compact.body:IsShown()
        or not compact.routeCandidates or compact.body:IsMouseOver() or InCombatLockdown() then return end
    local previous = compact.routeContext
    local map, continent, world = playerLocation()
    if not map then return end
    if not previous or map ~= previous.map or continent ~= previous.continent or (world and not previous.world) then
        offset = 0
        refreshCompact()
        return
    end
    if not world or not previous.world then return end
    local x, y = world:GetXY()
    local fromX, fromY = previous.world:GetXY()
    if (x - fromX)^2 + (y - fromY)^2 < 35^2 and not addon.routeTimesChanged then return end
    addon.routeTimesChanged=nil
    local context = questContext(false)
    compact.routeContext = context
    offset = 0
    planning.drawGuide(context)
end

local function scrollCompact(amount)
    offset = offset + amount
    drawCompact(visibleRows)
end

local function setCompactExpanded(expanded)
    compact.body:SetShown(expanded)
    compact:SetHeight(expanded and MINI_HEIGHT or 38)
    compact.expand.label:SetText(expanded and "-" or "+")
    if expanded then refreshCompact() end
end

function planning.gearFocus(active)
    if not compact or not compact.body or InCombatLockdown() then return end
    if active and not planning.inGear then
        planning.inGear=true
        planning.restoreTracker=compact:IsShown() and compact.body:IsShown()
        if planning.restoreTracker then setCompactExpanded(false) end
    elseif not active and planning.inGear then
        planning.inGear=nil
        local restore=planning.restoreTracker
        planning.restoreTracker=nil
        if restore and compact:IsShown() and not compact.body:IsShown() then setCompactExpanded(true) end
    end
end

function planning.alignTracker()
    if not compact or not Minimap or InCombatLockdown() then return end
    compact:ClearAllPoints()
    compact:SetPoint("TOPRIGHT", Minimap, "BOTTOMRIGHT", 0, -35)
    ForeverQuestAdvisorDB = ForeverQuestAdvisorDB or {}
    ForeverQuestAdvisorDB.trackerPosition = {"MINIMAP"}
end

function planning.trackerNearMinimap(right, top)
    if not Minimap or not right or not top then return false end
    local mapRight, mapBottom = Minimap:GetRight(), Minimap:GetBottom()
    if not mapRight or not mapBottom then return false end
    local scale = Minimap:GetEffectiveScale() / compact:GetEffectiveScale()
    return math.abs(right - mapRight * scale) <= 23 and math.abs(top - (mapBottom * scale - 35)) <= 28
end

local function pinCompactTop(detach)
    local right, top = compact:GetRight(), compact:GetTop()
    local screenRight, screenTop = UIParent:GetRight(), UIParent:GetTop()
    if not right or not top or not screenRight or not screenTop then return end
    if not detach and planning.trackerNearMinimap(right, top) then
        planning.alignTracker()
        return
    end
    local x, y = right - screenRight, (detach and top or math.max(top, MINI_HEIGHT)) - screenTop
    compact:ClearAllPoints()
    compact:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", x, y)
    ForeverQuestAdvisorDB = ForeverQuestAdvisorDB or {}
    ForeverQuestAdvisorDB.trackerPosition = {"TOPRIGHT", "TOPRIGHT", x, y, detach or nil}
end

function addon.ToggleTrackerAnchor()
    if not compact or InCombatLockdown() then return end
    local saved = ForeverQuestAdvisorDB and ForeverQuestAdvisorDB.trackerPosition
    if saved and saved[1] == "MINIMAP" then pinCompactTop(true) else planning.alignTracker() end
end

function planning.otherZones(ctx, forecasts)
    local list, byID={},{}
    if not ctx.map then return list end
    local current=planning.localZone(ctx.map)
    for _,z in ipairs(forecasts or {}) do byID[-z.id]=z end
    for id,band in pairs(addon.levelBands()) do
        if id~=ctx.map and id~=current and ctx.level>=(band.start or band.low) and ctx.level<=band.high then
            local info=C_Map.GetMapInfo(id)
            local leg=info and planning.travelLeg(ctx,id)
            if leg then
                local trips=ForeverQuestAdvisorDB and ForeverQuestAdvisorDB.paceTrips
                local t=trips and trips[ctx.map.."/"..id]
                local travel=(t and t.minutes or leg.cost)+2
                local z,h=byID[id],planning.zoneHistory(id,ctx.level)
                local rate,source
                if z and not z.nearby then
                    rate=z.rate
                    source=z.personal and L("Задания и история") or L("По заданиям")
                elseif h and h.seconds>=600 and h.xp>0 then
                    -- Compare a 30-minute leveling session plus the journey.
                    rate=math.floor(h.xp*60/h.seconds*30/(30+travel)+.5)
                    source=L("История за 30 мин. фарма")
                end
                list[#list+1]={id=id,name=info.name,low=band.low,high=band.high,leg=leg,
                    travel=travel,rate=rate,source=source,fit=math.abs(ctx.level-(band.low+band.high)/2)}
            end
        end
    end
    table.sort(list,function(a,b)
        if a.rate~=b.rate then return (a.rate or -1)>(b.rate or -1) end
        if a.fit~=b.fit then return a.fit<b.fit end
        if a.travel~=b.travel then return a.travel<b.travel end
        return a.id<b.id
    end)
    return list
end

function planning.zoneChooser(b)
    local f=CreateFrame("Frame",nil,compact.body)
    f:SetFrameStrata("DIALOG")
    f:SetSize(356,360)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    surface(f,{.075,.055,.046,.99})
    f:Hide()
    local title=label(f,"GameFontNormalLarge",310)
    title:SetPoint("TOPLEFT",12,-12)
    control(f,"x",26,function() f:Hide() end):SetPoint("TOPRIGHT",-5,-5)
    local hint=label(f,"GameFontHighlightSmall",332)
    hint:SetPoint("TOPLEFT",12,-38)
    local icons={
        ["Камень возвращения"]="INV_Misc_Rune_01",["Телепорт"]="Spell_Arcane_TeleportOrgrimmar",
        ["Портал"]="Spell_Arcane_PortalOrgrimmar",["Полёт"]="Ability_Mount_Gryphon_01",
        ["Проверь рейс"]="Ability_Mount_Gryphon_01",["Корабль"]="INV_Misc_Map_01",
        ["Дирижабль"]="INV_Misc_Map_01"}
    local list,offset,buttons={},0,{}
    local prev,nextPage
    local function draw()
        prev:SetEnabled(offset>0)
        nextPage:SetEnabled(offset+3<#list)
        for i,row in ipairs(buttons) do
            local z=list[offset+i]
            row.zone=z
            row:SetShown(z~=nil)
            if z then
                row.label:SetText(z.name)
                row.level:SetText(("%d–%d"):format(z.low,z.high))
                row.time:SetText(("%d %s"):format(math.floor(z.travel+.5),L("мин.")))
                row.icon:SetTexture("Interface\\Icons\\"..(icons[z.leg.kind] or "Ability_Rogue_Sprint"))
                row.stripe:SetShown(offset+i==1)
                row.stat:SetText(z.rate and ("%d XPM"):format(z.rate) or L("Мало данных для XPM"))
                row.step:SetText(z.leg.action)
                row.step:SetTextColor(.91,.88,.79)
            end
        end
    end
    prev=control(f,"<",32,function() offset=math.max(0,offset-3);draw() end)
    prev:SetPoint("BOTTOMLEFT",10,7)
    nextPage=control(f,">",32,function() if offset+3<#list then offset=offset+3;draw() end end)
    nextPage:SetPoint("BOTTOMRIGHT",-10,7)
    local footer=label(f,"GameFontNormalSmall",250)
    footer:SetJustifyH("CENTER")
    footer:SetPoint("BOTTOM",0,15)
    footer:SetText(L("ЛКМ — начать поездку"))
    for i=1,3 do
        local row=control(f,"",336,function(self)
            if InCombatLockdown() then return end
            if not planning.atlasActions.travel(self.zone.id,true) then f:Hide();b.choose();return end
            f:Hide()
            planning.atlasActions.travel(self.zone.id)
        end)
        buttons[i]=row
        row:SetSize(336,80)
        row:SetPoint("TOPLEFT",10,-62-(i-1)*84)
        row.label:ClearAllPoints()
        row.stripe=row:CreateTexture(nil,"OVERLAY")
        row.stripe:SetColorTexture(.38,.93,.74,1)
        row.stripe:SetPoint("TOPLEFT",0,-2)
        row.stripe:SetSize(3,76)
        row.icon=row:CreateTexture(nil,"ARTWORK")
        row.icon:SetSize(32,32)
        row.icon:SetTexCoord(.07,.93,.07,.93)
        row.icon:SetPoint("TOPLEFT",11,-10)
        row.level=label(row,"GameFontNormalSmall",64)
        row.level:SetPoint("TOPRIGHT",-10,-10)
        row.level:SetJustifyH("RIGHT")
        row.time=label(row,"GameFontHighlightSmall",76)
        row.time:SetPoint("TOPRIGHT",-10,-29)
        row.time:SetJustifyH("RIGHT")
        row.label:SetPoint("TOPLEFT",52,-9)
        row.label:SetWidth(210)
        row.label:SetJustifyH("LEFT")
        row.label:SetTextColor(1,.82,.42)
        row.stat=label(row,"GameFontHighlightSmall",198)
        row.stat:SetPoint("TOPLEFT",52,-29)
        row.stat:SetTextColor(.52,1,.78)
        row.step=label(row,"GameFontHighlightSmall",320)
        row.step:SetPoint("TOPLEFT",12,-48)
        row.step:SetHeight(31)
        row.step:SetJustifyV("TOP")
        row:SetScript("OnEnter",function(self)
            GameTooltip:SetOwner(self,"ANCHOR_LEFT")
            GameTooltip:AddLine(self.zone.name)
            if self.zone.source then GameTooltip:AddLine(self.zone.source,.52,1,.78) end
            GameTooltip:AddLine(self.zone.leg.coords,.9,.82,.63)
            for _,line in ipairs(self.zone.leg.lines) do GameTooltip:AddLine(line,1,1,1,true) end
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave",GameTooltip_Hide)
        row:SetScript("OnHide",function(self) if GameTooltip:IsOwned(self) then GameTooltip:Hide() end end)
    end
    b.choose=function()
        if f:IsShown() then f:Hide(); return end
        if InCombatLockdown() then print(L("Обновление после боя"));return end
        refreshCompact()
        local ctx=questContext(false)
        list,offset=planning.otherZones(ctx,b.zones),0
        if #list==0 then
            if ctx.map==1438 and ctx.side==2 then
                print(L("Для Орды нет известного выхода с острова. Проверь камень возвращения."))
            elseif ctx.map==1441 and ctx.level==31 then
                print(L("Пока оставайся в Тысяче Игл. Новые зоны для соло с 32-го уровня."))
            else print(L("Нет маршрутов в другие зоны по уровню.")) end
            return
        end
        title:SetText(L("Сменить локацию").."   |cff92ddca["..ctx.level.."]|r")
        hint:SetText(L("XPM с учётом пути. Наведи для маршрута."))
        f:ClearAllPoints()
        if (compact:GetLeft() or 0)>365 then f:SetPoint("BOTTOMRIGHT",compact,"BOTTOMLEFT",-6,0)
        else f:SetPoint("BOTTOMLEFT",compact,"BOTTOMRIGHT",6,0) end
        draw()
        f:Show()
    end
    b.chooser=f
    b:HookScript("OnHide",function() f:Hide() end)
end

function planning.createPace(parent)
    local b=CreateFrame("Button",nil,parent)
    compact.pace=b
    b:SetSize(135,34)
    surface(b,{.065,.145,.122,.97})
    local accent=b:CreateTexture(nil,"ARTWORK")
    accent:SetPoint("TOPLEFT")
    accent:SetSize(135,1)
    accent:SetColorTexture(.41,.84,.68,.85)
    surface(b,{.85,.64,.37,.19},"HIGHLIGHT")
    b:SetPoint("BOTTOMLEFT",144,2)
    b.zone=label(b,"GameFontNormalSmall",132)
    b.zone:SetPoint("BOTTOMLEFT",2,3)
    b.zone:SetWordWrap(false)
    b.zone:SetJustifyH("CENTER")
    local value=label(b,"GameFontHighlightSmall",132)
    value:SetPoint("TOPLEFT",2,-3)
    value:SetJustifyH("CENTER")
    value:SetWordWrap(false)
    local p={}
    local last,previous
    local function learningMap()
        if planning.trip or UnitIsAFK("player") or UnitOnTaxi("player") or UnitIsDeadOrGhost("player")
            or IsInInstance() or IsResting() then return end
        return C_Map.GetBestMapForUnit("player")
    end
    addon.recordKills=function(n,seconds)
        local map=learningMap()
        if not map or IsInGroup() then return end
        local h=planning.zoneHistory(map,noSecret(UnitLevel("player")),true)
        if not h then return end
        local scale=math.min(1,50/math.max(1,h.kills))
        h.kills=h.kills*scale+n
        h.combat=h.combat*scale+seconds
    end
    local function sample()
        local xp,cap=noSecret(UnitXP("player")),noSecret(UnitXPMax("player"))
        local level=noSecret(UnitLevel("player"))
        if xp and cap and level and cap>0 then
            local now=GetTime()
            local gain=planning.paceSample(p,now,level,xp,cap)
            local map=learningMap()
            if map and map==previous and last and now-last<15 then
                planning.learnZone(map,level,now-last,gain)
            end
            previous,last=map,now
            if planning.trip and UnitIsAFK("player") then planning.trip.started=nil end
        end
    end
    local function update()
        local rate,diff=planning.paceStats(p,GetTime())
        local change=diff and (diff>=0 and " |cff79e9af" or " |cffffaa88")..("%+d%%|r"):format(diff) or ""
        local text="|cff87ebc9"..(rate or "...").."|r XPM"
        value:SetText(text..change)
        if value:IsTruncated() then value:SetText(text) end
    end
    sample()
    update()
    b.ticker=C_Timer.NewTicker(5,sample)
    b:RegisterEvent("PLAYER_XP_UPDATE")
    b:RegisterEvent("PLAYER_ENTERING_WORLD")
    b:SetScript("OnEvent",function() sample();update() end)
    b:SetScript("OnShow",update)
    local elapsed,refreshTip=0,nil
    b:SetScript("OnUpdate",function(_,dt)
        elapsed=elapsed+dt
        if elapsed>=5 then
            elapsed=0
            update()
            if refreshTip then refreshTip() end
        end
    end)
    local tip=CreateFrame("Frame",nil,UIParent)
    tip:SetFrameStrata("TOOLTIP")
    tip:SetClampedToScreen(true)
    tip:SetSize(368,320)
    surface(tip,{.044,.068,.066,.99})
    tip:Hide()
    local gold,mint,soft,blue={1,.80,.43},{.45,.92,.75},{.78,.83,.82},{.6,.76,.9}
    local function rect(x,y,w,h,r,g,bb,a)
        local t=tip:CreateTexture(nil,"BORDER")
        t:SetPoint("TOPLEFT",x,-y)
        t:SetSize(w,h)
        t:SetColorTexture(r,g,bb,a or 1)
        return t
    end
    local function field(x,y,w,color,font,align)
        local s=label(tip,font or "GameFontHighlightSmall",w)
        s:SetPoint("TOPLEFT",x,-y)
        s:SetJustifyH(align or "LEFT")
        s:SetWordWrap(false)
        s:SetTextColor(unpack(color))
        return s
    end
    rect(0,0,368,2,.87,.61,.26)
    local heading=field(16,13,220,gold,"GameFontNormal")
    local trend=field(236,13,116,mint,"GameFontHighlight","RIGHT")
    local score=field(16,34,152,mint,"GameFontNormalLarge")
    local status=field(168,38,184,soft,nil,"RIGHT")
    rect(16,64,336,56,.073,.11,.118)
    rect(16,92,336,1,.20,.29,.28,.45)
    rect(184,64,1,56,.42,.55,.54,.42)
    local bars={}
    for i=1,20 do
        local bar=tip:CreateTexture(nil,"ARTWORK")
        bar:SetPoint("BOTTOMLEFT",tip,"TOPLEFT",19+(i-1)*16.8,-120)
        bar:SetWidth(11)
        if i<=10 then bar:SetColorTexture(.38,.56,.71,1) else bar:SetColorTexture(.28,.8,.63,1) end
        bars[i]=bar
    end
    local old=field(16,127,164,blue)
    local recent=field(188,127,164,mint,nil,"RIGHT")
    local history=field(16,151,336,soft)
    local combat=field(16,170,336,soft)
    rect(16,190,336,1,.27,.34,.31)
    local forecast=field(16,201,253,gold)
    local travel=field(270,201,82,soft,nil,"RIGHT")
    local rows={}
    for i=1,3 do
        local y=222+(i-1)*25
        rows[i]={bg=rect(12,y-4,344,23,.12,.27,.22,i==1 and .85 or .27),
            name=field(18,y,167,i==1 and gold or soft),rate=field(187,y,88,mint,nil,"RIGHT"),
            time=field(277,y,73,soft,nil,"RIGHT")}
    end
    local note=field(16,0,336,soft)
    note:SetWordWrap(true)
    local action=field(16,0,336,gold,nil,"CENTER")
    local function describe()
        local rate,diff,bins,age,prev=planning.paceStats(p,GetTime())
        age=age or 0
        heading:SetText(L("Опыт за минуту"))
        score:SetText(rate and rate.." XPM" or L("Сбор данных"))
        trend:SetText(diff and ("%+d%%"):format(diff) or "")
        if diff and diff<0 then trend:SetTextColor(1,.58,.43) else trend:SetTextColor(unpack(mint)) end
        status:SetText(age<60 and L("Замер через %d сек."):format(math.ceil(60-age)) or
            age<1200 and L("До сравнения: %d мин."):format(math.ceil((1200-age)/60)) or
            L("Было: %d XPM"):format(math.floor((prev or 0)/10+.5)))
        local peak=bins and math.max(1,unpack(bins)) or 1
        for i,bar in ipairs(bars) do
            bar:SetHeight(math.max(1,52*(bins and bins[i] or 0)/peak))
            bar:SetShown(bins and age>=(20-i)*60 or false)
        end
        old:SetText(L("Прошлые 10 мин."))
        recent:SetText(L("Последние 10 мин."))
        local map=C_Map.GetBestMapForUnit("player")
        local h=planning.zoneHistory(map,UnitLevel("player"))
        history:SetText(h and h.seconds>=60 and L("В этой зоне: %d XPM за %d мин."):format(
            math.floor(h.xp*60/h.seconds+.5),math.floor(h.seconds/60+.5)) or L("Копим статистику зоны"))
        combat:SetText(h and h.kills>=5 and L("Бой: %.1f сек. на моба"):format(h.combat/h.kills) or L("Для оценки боя нужно 5 убийств соло"))
        forecast:SetText(L("Прогноз с учётом дороги"))
        local count=math.min(3,#(b.zones or {}))
        travel:SetText(count>0 and L("В пути") or "")
        local personal=false
        for i,r in ipairs(rows) do
            local z=b.zones and b.zones[i]
            r.bg:SetShown(z~=nil)
            r.name:SetText(z and z.title or "")
            r.rate:SetText(z and ("%d XPM%s"):format(z.rate,z.personal and "*" or "") or "")
            r.time:SetText(z and (z.travel<.5 and L("Рядом") or L("%d мин."):format(math.floor(z.travel+.5))) or "")
            if z and z.personal then personal=true end
        end
        local y=222+count*25
        note:ClearAllPoints()
        note:SetPoint("TOPLEFT",16,-y)
        note:SetText(count==0 and (not b.suggest and L("Мало данных для XPM") or (b.suggestName or "").."  "..L("Подходит по уровню. Мало данных для прогноза."))
            or (personal and L("* Учтён твой темп в зоне") or L("Оценка по наградам заданий")))
        action:ClearAllPoints()
        y=y+note:GetStringHeight()+12
        action:SetPoint("TOPLEFT",16,-y)
        action:SetText(L("ЛКМ — выбрать другую зону"))
        tip:SetHeight(y+27)
    end
    refreshTip=function() if tip:IsShown() then describe() end end
    b:SetScript("OnEnter",function()
        if b.chooser:IsShown() then return end
        tip:ClearAllPoints()
        if (compact:GetLeft() or 0)>374 then tip:SetPoint("BOTTOMRIGHT",compact,"BOTTOMLEFT",-6,0)
        else tip:SetPoint("BOTTOMLEFT",compact,"BOTTOMRIGHT",6,0) end
        describe()
        tip:Show()
    end)
    b:SetScript("OnLeave",function()tip:Hide()end)
    b:SetScript("OnHide",function()tip:Hide()end)
    b:SetScript("OnClick",function()
        tip:Hide()
        b.choose()
    end)
    planning.zoneChooser(b)
end

local function createCompact()
    if compact then return end
    compact = CreateFrame("Frame", "ForeverQuestAdvisorCompact", UIParent)
    compact:SetSize(MINI_WIDTH, MINI_HEIGHT)
    compact:SetPoint("TOPRIGHT", Minimap or UIParent, "BOTTOMRIGHT", 0, -35)
    compact:SetFrameStrata("MEDIUM")
    compact:SetClampedToScreen(true)
    compact:SetMovable(true)
    local edge = surface(compact, {0.44, 0.32, 0.20, 0.9})
    local backdrop = compact:CreateTexture(nil, "BORDER")
    backdrop:SetPoint("TOPLEFT", edge, "TOPLEFT", 1, -1)
    backdrop:SetPoint("BOTTOMRIGHT", edge, "BOTTOMRIGHT", -1, 1)
    backdrop:SetColorTexture(0.060, 0.047, 0.037, 0.97)
    local header = CreateFrame("Frame", nil, compact)
    header:SetPoint("TOPLEFT")
    header:SetPoint("TOPRIGHT")
    header:SetHeight(38)
    surface(header, {0.15, 0.105, 0.070, 1})
    local accent = header:CreateTexture(nil, "ARTWORK")
    accent:SetPoint("LEFT", 1, 0)
    accent:SetSize(3, 21)
    accent:SetColorTexture(0.84, 0.59, 0.30, 1)
    header:EnableMouse(true)
    header:RegisterForDrag("LeftButton")
    header:SetScript("OnDragStart", function() compact:StartMoving() end)
    header:SetScript("OnDragStop", function()
        compact:StopMovingOrSizing()
        pinCompactTop(IsShiftKeyDown())
    end)
    local saved = ForeverQuestAdvisorDB and ForeverQuestAdvisorDB.trackerPosition
    if saved and saved[1] == "MINIMAP" then
        planning.alignTracker()
    elseif saved then
        compact:ClearAllPoints()
        compact:SetPoint(saved[1], UIParent, saved[2], saved[3], saved[4])
        if saved[1] ~= "TOPRIGHT" then pinCompactTop() end
        C_Timer.After(0, function()
            local db = ForeverQuestAdvisorDB
            if db and not saved[5] and db.trackerPosition == saved and planning.trackerNearMinimap(compact:GetRight(), compact:GetTop()) then
                planning.alignTracker()
            end
        end)
    end
    local heading = label(header, "GameFontHighlightLarge")
    heading:SetPoint("LEFT", 10, 0)
    heading:SetText(L("Задания"))
    heading:SetTextColor(0.99, 0.84, 0.59)
    if addon.Events then addon.Events.tracker(header,heading) end
    compact.count = label(header, "GameFontHighlightSmall", 102)
    compact.count:SetPoint("LEFT", heading, "RIGHT", 11, 0)
    compact.count:SetTextColor(0.65, 0.77, 0.81)
    compact.count:SetWordWrap(false)
    compact.expand = control(header, "-", 28, function() setCompactExpanded(not compact.body:IsShown()) end)
    compact.expand:SetPoint("RIGHT", -5, 0)
    local coords = CreateFrame("Frame", nil, header)
    coords:SetSize(115, 36)
    coords:SetPoint("RIGHT", compact.expand, "LEFT", -7, 0)
    coords.current = label(coords, "GameFontHighlight")
    coords.current:SetPoint("RIGHT", 0, 0)
    coords.current:SetTextColor(0.89, 0.95, 0.98)
    coords.target = label(coords, "GameFontHighlightSmall")
    coords.target:SetPoint("RIGHT", 0, -8)
    coords.target:Hide()
    coords:EnableMouse(true)
    coords:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(L("Координаты карты"))
        local map = C_Map.GetBestMapForUnit("player")
        local here = map and C_Map.GetMapInfo(map)
        local spot = destination and destination.spot
        local there = spot and C_Map.GetMapInfo(spot.map)
        if here then GameTooltip:AddLine(L("Ты") .. " — " .. here.name, 0.89, 0.95, 0.98) end
        if there then GameTooltip:AddLine(L("Цель") .. " — " .. there.name, 0.67, 0.94, 0.81) end
        GameTooltip:AddLine(L("X — слева направо, Y — сверху вниз."), 0.75, 0.83, 0.9)
        GameTooltip:Show()
    end)
    coords:SetScript("OnLeave", GameTooltip_Hide)
    compact.coordinates = coords

    compact.body = CreateFrame("Frame", nil, compact)
    compact.body:SetPoint("TOPLEFT", 0, -38)
    compact.body:SetPoint("BOTTOMRIGHT")
    if addon.Events then addon.Events.decorate(compact.body,"trackerSnow") end
    compact.tabs, compact.rows = {}, {}
    local sections = {{"now", "Гид"}, {"ready", "? Сдать"}, {"new", "! Взять"}}
    for i, spec in ipairs(sections) do
        local key = spec[1]
        local button = control(compact.body, L(spec[2]), 105, function()
            -- Browsing another tab leaves the current journey intact.
            tab, offset, visibleRows = key, 0, {}
            if key=="now" then compact.reopenGuide=true end
            arrival = nil
            refreshCompact()
        end)
        button:SetPoint("TOPLEFT", 9 + (i - 1) * 109, -7)
        compact.tabs[key] = button
    end
    compact.updateLanguage = function()
        heading:SetText(L("Задания"))
        if addon.Events then addon.Events.paint() end
        for _, spec in ipairs(sections) do compact.tabs[spec[1]].label:SetText(L(spec[2])) end
    end
    compact.message = label(compact.body, "GameFontHighlightSmall", 270)
    compact.message:SetPoint("TOPLEFT", 13, -51)
    local arrivalCard = CreateFrame("Frame", nil, compact.body)
    arrivalCard:SetSize(MINI_WIDTH - 18, ARRIVAL_HEIGHT - 4)
    addon.CreateParchment(arrivalCard)
    arrivalCard.title = label(arrivalCard, "GameFontNormal", 169)
    arrivalCard.title:SetPoint("TOPLEFT", 14, -11)
    arrivalCard.title:SetTextColor(0.24, 0.13, 0.06)
    arrivalCard.title:SetShadowOffset(0, 0)
    arrivalCard.title:SetWordWrap(false)
    arrivalCard.title:SetWidth(169)
    arrivalCard.drop = control(arrivalCard, "", 96, function()
        if not arrival or not arrival.active or InCombatLockdown() then return end
        local id = arrival.id
        local index = C_QuestLog.GetLogIndexForQuestID(id)
        local entry = index and index > 0 and C_QuestLog.GetInfo(index)
        if not entry or entry.questID ~= id then return end
        StaticPopupDialogs.FQA_ABANDON.text = L("Отказаться от задания «%s»? Прогресс и предметы задания могут быть потеряны.")
        StaticPopup_Show("FQA_ABANDON", entry.title, nil, {id=id, title=entry.title})
    end)
    arrivalCard.drop:SetHeight(19)
    arrivalCard.drop:SetPoint("TOPRIGHT", -37, -8)
    arrivalCard.goal = label(arrivalCard, "GameFontHighlight", 295)
    arrivalCard.goal:SetPoint("TOPLEFT", 14, -39)
    arrivalCard.goal:SetSpacing(3)
    for _,y in ipairs({-31,-101}) do
        local rule=arrivalCard:CreateTexture(nil,"ARTWORK")
        rule:SetPoint("TOPLEFT",12,y)
        rule:SetPoint("TOPRIGHT",-12,y)
        rule:SetHeight(1)
        rule:SetColorTexture(.38,.19,.05,.33)
    end
    arrivalCard.goal:SetMaxLines(4)
    arrivalCard.goal:SetTextColor(0.20, 0.10, 0.04)
    arrivalCard.goal:SetShadowOffset(0, 0)
    arrivalCard.story = addon.CreateQuestReader(arrivalCard, 296, 60)
    arrivalCard.story:SetPoint("TOPLEFT", 14, -36)
    arrivalCard.story:Hide()
    arrivalCard.status = label(arrivalCard, "GameFontHighlightSmall", 142)
    arrivalCard.status:SetPoint("BOTTOMLEFT", 14, 15)
    arrivalCard.status:SetWidth(128)
    arrivalCard.status:SetMaxLines(1)
    arrivalCard.status:SetTextColor(0.24, 0.13, 0.06)
    arrivalCard.status:SetShadowOffset(0, 0)
    arrivalCard.routeHere=control(arrivalCard,L("Вести сюда"),126,function()
        if arrival and arrival.spot and not planning.returning and not planning.trip then
            local chosen=arrival
            startNavigation(chosen,false)
            if not planning.trip and destination and destination.id==chosen.id then
                arrival,compact.detailKind=chosen,"selected"
                drawCompact(visibleRows)
            end
        end
    end)
    arrivalCard.routeHere:SetSize(126,24)
    arrivalCard.routeHere:SetPoint("BOTTOMLEFT",12,9)
    arrivalCard.routeHere:Hide()
    arrivalCard:EnableMouse(true)
    arrivalCard:SetScript("OnEnter", function(self) if arrival then showQuestTooltip(self, arrival) end end)
    arrivalCard:SetScript("OnLeave", planning.hideQuestTip)
    local closeArrival = control(arrivalCard, "×", 22, function()
        arrival = nil
        drawCompact(visibleRows)
    end)
    closeArrival:SetSize(22, 19)
    closeArrival:SetPoint("TOPRIGHT", -9, -8)
    local questMap = control(arrivalCard, "", 78, function()
        if arrival and arrival.supply then
            local id=arrival.supply[1]
            local name=readItem(id)
            if name then auctionSearch({id=id,name=name}) else print(L("Данные загружаются")) end
        elseif arrival and arrival.manualZone then addon.OpenAtlas(arrival.travelTarget, nil, planning.atlasActions)
        elseif arrival then planning.openQuestMap(arrival) end
    end)
    questMap:SetHeight(24)
    questMap:SetPoint("BOTTOMRIGHT", -10, 9)
    arrivalCard.mapButton = questMap
    arrivalCard.storyButton = control(arrivalCard, "", 84, function()
        if not arrival then return end
        if arrival.leg then
            if planning.trip then planning.cancelTrip(); refreshCompact() else planning.beginTrip(arrival) end
            return
        end
        if compact.detailStoryID == arrival.id then compact.detailStoryID = nil
        else compact.detailStoryID = arrival.id end
        drawCompact(visibleRows)
    end)
    arrivalCard.storyButton:SetHeight(24)
    arrivalCard.storyButton:SetPoint("RIGHT", questMap, "LEFT", -5, 0)
    arrivalCard:Hide()
    compact.arrival = arrivalCard
    planning.setupGuideItem(arrivalCard)
    for i = 1, MINI_ROWS do
        local row = CreateFrame("Button", nil, compact.body)
        row:SetSize(MINI_WIDTH - 18, 34)
        row:SetPoint("TOPLEFT", 9, -43 - (i - 1) * 36)
        local rowFill=surface(row, i % 2 == 0 and {0.100, 0.079, 0.061, 1} or {0.117, 0.089, 0.066, 1})
        if addon.Events then addon.Events.decorate(row,"trackerRow",rowFill) end
        surface(row, {0.82, 0.62, 0.35, 0.17}, "HIGHLIGHT")
        row.rail = row:CreateTexture(nil, "BORDER")
        row.rail:SetPoint("TOPLEFT", 0, -3)
        row.rail:SetPoint("BOTTOMLEFT", 0, 3)
        row.rail:SetWidth(2)
        row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        row:EnableMouseWheel(true)
        row:SetScript("OnMouseWheel", function(_, delta) scrollCompact(delta > 0 and -1 or 1) end)
        row.symbol = label(row, "GameFontNormalLarge")
        row.symbol:SetPoint("LEFT", 7, 0)
        row.title = label(row, "GameFontHighlight", 262)
        row.title:SetPoint("TOPLEFT", 25, -3)
        row.title:SetWordWrap(false)
        row.detail = label(row, "GameFontHighlightSmall", 132)
        row.detail:SetPoint("TOPLEFT", 25, -18)
        row.detail:SetTextColor(0.65, 0.76, 0.82)
        row.detail:SetWordWrap(false)
        row.rewards = label(row, "GameFontHighlightSmall", 133)
        row.rewards:SetPoint("TOPRIGHT", -37, -18)
        row.rewards:SetJustifyH("RIGHT")
        row.rewards:SetWordWrap(false)
        local item = CreateFrame("Button", nil, row)
        item:SetSize(26, 26)
        item:SetPoint("RIGHT", -5, 0)
        item:EnableMouse(true)
        item.border = surface(item, {0.37, 0.48, 0.54, 1})
        item.icon = item:CreateTexture(nil, "ARTWORK")
        item.icon:SetPoint("TOPLEFT", 1, -1)
        item.icon:SetPoint("BOTTOMRIGHT", -1, 1)
        item.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        item:SetScript("OnEnter", function(self)
            local reward = self.reward
            if not reward then return end
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            if reward.kind then
                GameTooltip:SetQuestLogItem(reward.kind, reward.index, reward.questID)
            else
                GameTooltip:SetHyperlink(reward.link)
                GameTooltip:AddLine(L("Награда за финал цепочки."), 0.54, 0.94, 0.73, true)
            end
            if reward.gain then GameTooltip:AddLine(L("Апгрейд по оценке статов выбранной роли."), 0.54, 0.94, 0.73, true) end
            GameTooltip:Show()
        end)
        item:SetScript("OnLeave", GameTooltip_Hide)
        item:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        local function clickQuest(button)
            local quest = row.data
            if not quest or addon.LinkQuest(quest, button) then return end
            GameTooltip_Hide()
            if button == "RightButton" then
                if quest.turnInRow then startNavigation(quest.turnInRow,false)
                elseif quest.leg then planning.beginTrip(quest)
                elseif quest.travelZone then planning.openQuestMap(quest)
                else startNavigation(quest, tab == "now" and quest.routeStep == 1) end
            else
                if arrival and arrival.id == quest.id then arrival = nil else arrival = quest end
                compact.detailStoryID = nil
                compact.detailKind = "selected"
                drawCompact(visibleRows)
            end
        end
        item:SetScript("OnClick", function(_, button) clickQuest(button) end)
        row.item = item
        row:SetScript("OnClick", function(_, button) clickQuest(button) end)
        row:SetScript("OnEnter", function(self) if self.data then showQuestTooltip(self, self.data) end end)
        row:SetScript("OnLeave", planning.hideQuestTip)
        compact.rows[i] = row
    end
    compact.previous = control(compact.body, "‹", 25, function() scrollCompact(-(compact.rowLimit or MINI_ROWS)) end)
    compact.previous:SetSize(25, 24)
    compact.previous:SetPoint("BOTTOMLEFT", 9, 7)
    compact.next = control(compact.body, "›", 25, function() scrollCompact(compact.rowLimit or MINI_ROWS) end)
    compact.next:SetSize(25, 24)
    compact.next:SetPoint("BOTTOMLEFT", 115, 7)
    compact.range = label(compact.body, "GameFontHighlightSmall")
    compact.range:SetPoint("CENTER", compact.previous, "CENTER", 53, 0)
    planning.createPace(compact.body)
    local overview = iconControl(compact.body, "INV_Misc_Map_01", "Обзор", 24, function() expandReview() end)
    overview:SetPoint("BOTTOMRIGHT", -9, 7)
    local character = iconControl(compact.body, "INV_Misc_Book_11", "Персонаж", 24, function() expandReview(CHARACTER) end)
    character:SetPoint("RIGHT", overview, "LEFT", -5, 0)

    navigation = CreateFrame("Frame", "ForeverQuestAdvisorNavigation", UIParent)
    navigation:SetSize(198, 82)
    local arrowOffset = ForeverQuestAdvisorDB and ForeverQuestAdvisorDB.arrowOffset
    navigation:SetPoint("CENTER", UIParent, "CENTER", arrowOffset and arrowOffset[1] or 0,
        arrowOffset and arrowOffset[2] or math.floor(UIParent:GetHeight() * 0.16))
    navigation:SetFrameStrata("MEDIUM")
    navigation:SetMovable(true)
    navigation:SetClampedToScreen(true)
    navigation.arrow = navigation:CreateTexture(nil, "ARTWORK")
    navigation.gapMark=navigation:CreateTexture(nil,"ARTWORK")
    navigation.gapMark:SetSize(32,32)
    navigation.gapMark:SetPoint("CENTER",0,6)
    navigation.gapMark:SetTexture("Interface\\AddOns\\"..ADDON.."\\AtlasObjectiveDot.tga")
    navigation.gapMark:SetVertexColor(1,.8,.32)
    navigation.gapMark:Hide()
    navigation.arrow:SetSize(91, 91)
    navigation.arrow:SetPoint("CENTER", 0, 6)
    navigation.arrow:SetTexture("Interface\\AddOns\\" .. ADDON .. "\\RouteArrow.tga")
    navigation.arrow:SetSnapToPixelGrid(false)
    navigation.arrow:SetTexelSnappingBias(0)
    navigation.routeTitle=label(navigation,"GameFontNormal",330)
    navigation.routeTitle:SetPoint("BOTTOM",navigation,"TOP",0,0)
    navigation.routeTitle:SetJustifyH("CENTER")
    navigation.routeTitle:SetWordWrap(false)
    navigation.routeTitle:SetShadowOffset(1,-1)
    navigation.detail = label(navigation, "GameFontHighlightLarge", 336)
    navigation.detail:SetPoint("BOTTOM", 0, 3)
    navigation.detail:SetJustifyH("CENTER")
    navigation.detail:SetTextColor(0.91, 1, 0.98)
    local font, size = navigation.detail:GetFont()
    navigation.detail:SetFont(font, size, "THICKOUTLINE")
    navigation.detail:SetShadowColor(0, 0.08, 0.10, 0.95)
    navigation.detail:SetShadowOffset(0, -1)
    navigation.detail:SetWordWrap(false)
    local routeButton = CreateFrame("Button", nil, navigation)
    routeButton:SetSize(62, 61)
    routeButton:SetPoint("CENTER")
    routeButton:RegisterForClicks("LeftButtonUp","RightButtonUp")
    routeButton:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(L("Маршрут"))
        GameTooltip:AddLine(L("Стрелка исчезнет у цели. ЛКМ — скрыть раньше."), 0.83, 0.91, 0.93, true)
        if destination and not destination.manual and not planning.returning then
            GameTooltip:AddLine(L("Shift + ПКМ — искать обход"),.48,1,.76)
            if not destination.approach and not destination.transport then
                GameTooltip:AddLine(L(destination.longActive and "Ctrl + ПКМ — отменить обход" or "Ctrl + ПКМ — рассчитать длинный обход"),.48,1,.76,true)
            end
            GameTooltip:AddLine(L(destination.direct and "ПКМ — вернуть маршрут" or "ПКМ — по прямой к цели"),.48,1,.76)
        end
        GameTooltip:AddLine(L("Shift + перетаскивание — переместить стрелку."), 0.85, 0.76, 0.59, true)
        GameTooltip:Show()
    end)
    routeButton:SetScript("OnLeave", GameTooltip_Hide)
    routeButton:RegisterForDrag("LeftButton")
    routeButton:SetScript("OnDragStart", function(self)
        if IsShiftKeyDown() then
            self.moving = true
            navigation:StartMoving()
        end
    end)
    routeButton:SetScript("OnDragStop", function(self)
        if not self.moving then return end
        self.moving = nil
        navigation:StopMovingOrSizing()
        local x, y = navigation:GetCenter()
        local parentX, parentY = UIParent:GetCenter()
        if x and y and parentX and parentY then
            ForeverQuestAdvisorDB = ForeverQuestAdvisorDB or {}
            ForeverQuestAdvisorDB.arrowOffset = {x - parentX, y - parentY}
        end
    end)
    routeButton:SetScript("OnClick", function(_, button)
        if planning.returning then
            if button=="LeftButton" and not IsShiftKeyDown() then
                planning.corpseMuted=true
                GameTooltip_Hide()
                hideNavigation()
            end
            return
        end
        if not destination then return end
        if button=="RightButton" and not destination.manual then
            GameTooltip_Hide()
            if IsControlKeyDown() and addon.LongRoad then
                local _,cont,world=playerLocation()
                local state=addon.LongRoad(destination,cont,world,function(status,yards)
                    if status=="preview" then
                        print("FQA  "..L("Обход %d м. Ctrl + ПКМ ещё раз, чтобы начать."):format(math.ceil(yards*.9144)))
                    else print("FQA  "..L("Связный обход не найден.")) end
                end)
                if state=="unavailable" then print("FQA  "..L("Связный обход не найден.")) end
            elseif IsShiftKeyDown() and addon.BlockApproach then
                local _,cont,world=playerLocation()
                addon.BlockApproach(destination,cont,world)
            else
                addon.toggleDirect(destination)
            end
            updateNavigation()
            return
        end
        if button == "LeftButton" and not IsShiftKeyDown() then
            GameTooltip_Hide()
            planning.followGuide = nil
            planning.clearDestination()
            planning.cancelTrip()
            if tab == "now" then refreshCompact() end
        end
    end)
    navigation:HookScript("OnHide",function() addon.minimapDirection(nil) end)
    navigation:SetScript("OnUpdate", function(_, delta)
        if not destination and not planning.returning then return end
        updateArrow(delta)
    end)
    navigation:Hide()
end

function planning.setTrackerMode(tracker)
    if InCombatLockdown() then
        print(L("Сменить трекер после боя."))
        return
    end
    ForeverQuestAdvisorDB = ForeverQuestAdvisorDB or {}
    ForeverQuestAdvisorDB.trackerMode = tracker
    createCompact()
    compact:SetShown(replaceTracker())
    syncTrackers()
    applyJournalBinding()
    if panel then panel.updateTrackerBinding() end
    if replaceTracker() then refreshCompact() end
end

expandReview = function(nextMode)
    if not panel then createPanel() end
    panel:Show()
    if nextMode then setMode(nextMode) else render() end
end

SLASH_FQA2863A1="/fqa2863"
SlashCmdList.FQA2863A=function()
    local q=C_QuestLog
    local guid=noSecret(UnitGUID("target"))
    local npc=guid and guid:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
    local obj=(q.GetQuestObjectives(2863) or {})[1]
    local failed=q.IsFailed and noSecret(q.IsFailed(2863))
    local progress=obj and noSecret(obj.numFulfilled)
    print("FQA #2863  "..(failed and L("Задание провалено") or tostring(progress or "?").."/5")
        .."  "..L("Осталось").." "..(planning.alphaTimer() or "?"))
    print(L("Цель").." "..(npc or "?").."  /  "..L("Вожак стаи Древолапов").." 5258")
    if IsInRaid and IsInRaid() then print(L("Проверь рейд и зачёт убийств")) end
    if UnitIsTapDenied and noSecret(UnitIsTapDenied("target")) then print(L("Цель занята другим игроком")) end
end

SLASH_FQABAGS1="/fqabags"
SlashCmdList.FQABAGS=function()
    expandReview(4)
    panel.bags:Show()
end

updateLocale = function()
    GameTooltip_Hide()
    if panel then panel.updateLanguage() end
    if compact then compact.updateLanguage() end
    if arrival then
        local context = questContext(false)
        for _, row in ipairs(activeRows(context)) do
            if row.id == arrival.id then arrival = row; break end
        end
    end
    refreshCompact()
    updateCoordinates()
    updateNavigation()
    render()
end

local function toggleCompact()
    createCompact()
    if not replaceTracker() then
        expandReview()
        return
    end
    local expanded = compact.body:IsShown()
    if not compact:IsShown() then compact:Show(); expanded = false end
    setCompactExpanded(not expanded)
end

SLASH_FOREVERQUESTADVISOR1 = "/fqa"
SlashCmdList.FOREVERQUESTADVISOR = function(command)
    local role = command:match("^role%s+(%S+)%s*$")
    if command == "buffs" then addon.toggleBuffs(control,label,surface)
    elseif command == "chat" then addon.Whispers.toggle()
    elseif command == "tracker" then
        planning.setTrackerMode(replaceTracker() and "other" or "advisor")
    elseif command:match("^spec ") then
        local branch=command:match("^spec ([123])$")
        if not branch and command~="spec auto" then print("/fqa spec 1 | 2 | 3 | auto"); return end
        ForeverQuestAdvisorDB=ForeverQuestAdvisorDB or {}
        ForeverQuestAdvisorDB.gearTree,ForeverQuestAdvisorDB.gearRole=tonumber(branch),nil
        characterProfile=nil
        market.invalidate()
        print("FQA / "..command)
        render()
    elseif role then
        if role ~= "auto" and not roleWeights[role] then
            print(L("Роли: auto, fire, caster, healer, melee, agility, ranged, tank."))
            return
        end
        ForeverQuestAdvisorDB = ForeverQuestAdvisorDB or {}
        ForeverQuestAdvisorDB.gearRole = role ~= "auto" and role or nil
        market.invalidate()
        print(L("Оценка экипировки — %s"):format(role))
        refreshCompact()
        render()
    elseif command == "role" then
        print(L("Роли: auto, fire, caster, healer, melee, agility, ranged, tank."))
    elseif command == "targets" then
        ForeverQuestAdvisorDB = ForeverQuestAdvisorDB or {}
        ForeverQuestAdvisorDB.hideUnitObjectives = not ForeverQuestAdvisorDB.hideUnitObjectives
        print(ForeverQuestAdvisorDB.hideUnitObjectives and L("Подсказки целей выключены.") or L("Подсказки целей включены."))
    elseif command == "character" then
        expandReview(CHARACTER)
    elseif command == "map" then
        planning.openQuestMap({})
    elseif command == "обзор" or command == "review" then
        expandReview()
    else
        toggleCompact()
    end
end

journalBinding = CreateFrame("Button", "ForeverQuestAdvisorJournalBinding", UIParent)
journalBinding:RegisterForClicks("AnyUp")
journalBinding:SetScript("OnClick", function()
    if panel and panel:IsShown() then panel:Hide() else expandReview() end
end)
mapBinding = CreateFrame("Button", "ForeverQuestAdvisorMapBinding", UIParent)
mapBinding:RegisterForClicks("AnyUp")
mapBinding:SetScript("OnClick", addon.OpenCurrentMap)

local events = CreateFrame("Frame")
local routeElapsed, coordinatesElapsed, localRouteElapsed = 0, 0, 0
events:SetScript("OnUpdate", function(_, delta)
    planning.checkTrackerFrames(delta)
    if planning.returning then
        routeElapsed=routeElapsed+delta
        if routeElapsed>=.1 then
            routeElapsed=0
            planning.refreshDeath()
            updateCoordinates()
        end
        return
    end
    planning.markerClock=(planning.markerClock or 0)+delta
    if planning.markerClock>=.15 then
        planning.markerClock=0
        local active=planning.activeGather()
        local sites=active and active.objectiveSpots and active.objectiveSpots.gatherSites
        local area=active and active.active and not active.ready and not active.leg and active.spot
        if area and not (area.farmRadius or area.farmGroup or area.searchOnly
            or (area.itemGoal and not area.site and area.approximate)) then area=nil end
        if sites or area then addon.gatherMarkers(sites,area,playerLocation())
        elseif planning.hadSites then addon.gatherMarkers(nil) end
        planning.hadSites=not not (sites or area)
    end
    if not destination and not planning.trip and not (compact and compact:IsShown()) then return end
    if destination then
        routeElapsed = routeElapsed + delta
        local interval = navigation:IsShown() and 0.05 or 0.2
        if routeElapsed >= interval then
            routeElapsed = routeElapsed % interval
            updateNavigation()
        end
    end
    coordinatesElapsed = coordinatesElapsed + delta
    if coordinatesElapsed >= 0.2 then
        coordinatesElapsed = coordinatesElapsed % 0.2
        updateCoordinates()
    end
    localRouteElapsed = localRouteElapsed + delta
    if localRouteElapsed >= 1 then
        localRouteElapsed = localRouteElapsed % 1
        if not InCombatLockdown() and not UnitOnTaxi("player") and not UnitIsDeadOrGhost("player")
            and not IsInInstance() and not IsFalling() and not IsSwimming()
            and not (IsFlying and IsFlying()) and not (UnitInVehicle and UnitInVehicle("player")) then
            local map,continent,world,point=playerLocation()
            planning.observeSpeed(map,continent,world,GetTime())
            addon.observeExit(map,continent,world,point,GetTime())
        else
            planning.walkFix=nil
            addon.observeExit()
        end
        planning.updateLocalRoutePosition()
    end
end)
for _, event in ipairs({"PLAYER_TARGET_CHANGED","PLAYER_REGEN_DISABLED","PLAYER_DEAD","PLAYER_ALIVE","PLAYER_UNGHOST","PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "UPDATE_BINDINGS", "QUEST_LOG_UPDATE", "QUEST_WATCH_UPDATE", "QUEST_ACCEPTED", "QUEST_TURNED_IN", "PLAYER_LEVEL_UP", "PLAYER_EQUIPMENT_CHANGED",
    "GOSSIP_SHOW", "QUEST_DETAIL", "QUEST_FINISHED", "QUEST_GREETING", "QUEST_PROGRESS", "QUEST_COMPLETE",
    "PLAYER_MONEY", "PLAYER_REGEN_ENABLED", "QUEST_REMOVED", "ZONE_CHANGED_NEW_AREA", "GET_ITEM_INFO_RECEIVED",
    "AUCTION_HOUSE_SHOW", "PLAYER_TALENT_UPDATE", "TRAIT_CONFIG_UPDATED", "ACTIVE_TALENT_GROUP_CHANGED",
    "GROUP_ROSTER_UPDATE", "ADDON_LOADED"}) do events:RegisterEvent(event) end
if C_QuestLine and C_QuestLine.RequestQuestLinesForMap then events:RegisterEvent("QUESTLINE_UPDATE") end
local refreshQueued, auctionListener
local function captureAuctionPage(event, itemKey)
    local prices = {}
    if event == "AUCTION_ITEM_LIST_UPDATE" then
        local count = GetNumAuctionItems("list")
        if count > 100 then return end -- A complete scan belongs to the add-on that requested it.
        for index = 1, count do
            local _, _, quantity, _, _, _, _, _, _, buyout, _, _, _, _, _, _, id = GetAuctionItemInfo("list", index)
            market.record(prices, id, GetAuctionItemLink and GetAuctionItemLink("list", index), quantity, buyout)
        end
    elseif itemKey then
        for index = 1, C_AuctionHouse.GetNumItemSearchResults(itemKey) do
            local result = C_AuctionHouse.GetItemSearchResultInfo(itemKey, index)
            if result and (result.itemLink or (itemKey.itemSuffix or 0) == 0) then
                market.record(prices,itemKey.itemID,result.itemLink,result.quantity or 1,result.buyoutAmount)
            end
        end
    end
    if next(prices) then market.observe(prices, GetServerTime()) end
end

market.changed = function()
    if panel and panel.bags and panel.bags:IsVisible() then panel.bags.refresh() end
    if mode == CHARACTER or mode == 4 then render() end
end

events:RegisterEvent("AUCTION_HOUSE_CLOSED")
if C_AuctionHouse and C_AuctionHouse.SendBrowseQuery then
    events:RegisterEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    events:RegisterEvent("AUCTION_HOUSE_BROWSE_RESULTS_ADDED")
end
if C_AuctionHouse and C_AuctionHouse.ReplicateItems then events:RegisterEvent("REPLICATE_ITEM_LIST_UPDATE") end
if GetNumAuctionItems and GetAuctionItemInfo then events:RegisterEvent("AUCTION_ITEM_LIST_UPDATE") end
if C_AuctionHouse and C_AuctionHouse.GetNumItemSearchResults and C_AuctionHouse.GetItemSearchResultInfo then
    events:RegisterEvent("ITEM_SEARCH_RESULTS_UPDATED")
end

local function trackAuctionUpdates()
    market.listen()
    local api = Auctionator and Auctionator.API and Auctionator.API.v1
    if auctionListener or not (api and api.RegisterForDBUpdate) then return end
    api.RegisterForDBUpdate(ADDON, function()
        ForeverQuestAdvisorDB = ForeverQuestAdvisorDB or {}
        ForeverQuestAdvisorDB.lastAuctionUpdate = GetServerTime()
        ForeverQuestAdvisorDB.lastAuctionatorUpdate = ForeverQuestAdvisorDB.lastAuctionUpdate
        -- Full scans have their own event. Price notifications also fire for every search.
        if auctionOpen or market.snapshotCount()>0 then return end
        market.invalidate()
        if mode == CHARACTER or mode == 4 then render() end
    end)
    auctionListener = true
end
-- One transition per NPC dialog. Never select gossip options or confirm a cost.
function planning.autoQuest(event)
    local db = ForeverQuestAdvisorDB
    if not db or not (db.autoAccept or db.autoTurnIn) or InCombatLockdown()
        or IsShiftKeyDown() or not UnitExists("npc") or UnitIsPlayer("npc") then return end
    local log = C_QuestLog
    local cfg = EllesmereUIQuestTracker and EllesmereUIQuestTracker.Cfg
    local accept = db.autoAccept and not (cfg and cfg("autoAccept"))
        and not (log.IsQuestLogFull and log.IsQuestLogFull())
    local turnIn = db.autoTurnIn and not (cfg and cfg("autoTurnIn"))
    if not accept and not turnIn then return end
    if cfg and (event == "QUEST_GREETING" or event == "GOSSIP_SHOW") then
        -- A single owner must choose the page even if the two toggles are split.
        if cfg("autoTurnIn") or cfg("autoAccept") then return end
    end
    local completed=accept and completeSet()
    local function eligible(id)
        return id and id > 0 and not planning.alreadyDone(id,completed) and not (log.IsOnQuest and log.IsOnQuest(id))
            and not (log.IsQuestTrivial and log.IsQuestTrivial(id))
    end
    if event == "GOSSIP_SHOW" and C_GossipInfo then
        local g = C_GossipInfo
        if turnIn and g.GetActiveQuests and g.SelectActiveQuest then
            for _, q in ipairs(g.GetActiveQuests() or {}) do
                if q.isComplete and q.questID then g.SelectActiveQuest(q.questID); return end
            end
        end
        if accept and g.GetAvailableQuests and g.SelectAvailableQuest then
            for _, q in ipairs(g.GetAvailableQuests() or {}) do
                if not q.isTrivial and eligible(q.questID) then g.SelectAvailableQuest(q.questID); return end
            end
        end
    elseif event == "QUEST_GREETING" then
        if turnIn and GetNumActiveQuests and GetActiveTitle and SelectActiveQuest then
            for i = 1, GetNumActiveQuests() do
                local _, complete = GetActiveTitle(i)
                if complete then SelectActiveQuest(i); return end
            end
        end
        if accept and GetNumAvailableQuests and GetAvailableQuestInfo and SelectAvailableQuest then
            for i = 1, GetNumAvailableQuests() do
                local trivial, _, _, _, id = GetAvailableQuestInfo(i)
                if not trivial and eligible(id) then SelectAvailableQuest(i); return end
            end
        end
    elseif event == "QUEST_DETAIL" then
        if accept and eligible(GetQuestID()) and not (QuestGetAutoAccept and QuestGetAutoAccept()) then
            AcceptQuest()
        end
    elseif turnIn and GetQuestMoneyToGet and (GetQuestMoneyToGet() or 0) == 0 then
        if event == "QUEST_PROGRESS" and IsQuestCompletable() then
            CompleteQuest()
        elseif event == "QUEST_COMPLETE" then
            local choices = GetNumQuestChoices()
            if choices == 0 or choices == 1 then GetQuestReward(choices) end
        end
    end
end

events:SetScript("OnEvent", function(_, event, item)
    if event=="PLAYER_TARGET_CHANGED" or event=="PLAYER_REGEN_DISABLED" then
        if InCombatLockdown() or event=="PLAYER_REGEN_DISABLED" then planning.combatFocus() end
        return
    end
    if event=="PLAYER_DEAD" or event=="PLAYER_ALIVE" or event=="PLAYER_UNGHOST" then
        addon.gatherMarkers(nil)
        planning.refreshDeath()
        C_Timer.After(0,planning.refreshDeath)
        return
    end
    if event=="QUEST_TURNED_IN" or event=="QUEST_REMOVED" then
        planning.forgetQuest(event,noSecret(item),compact)
        if planning.questOfferID==item then
            planning.questOfferID,planning.questOfferItems=nil,nil
            if planning.questOfferCard then planning.questOfferCard:Hide() end
        end
    end
    if event == "QUEST_ACCEPTED" and item then
        planning.acceptedMaps[item] = C_Map.GetBestMapForUnit("player")
    elseif (event == "QUEST_REMOVED" or event == "QUEST_TURNED_IN") and item then
        planning.acceptedMaps[item] = nil
    end
    if event == "GOSSIP_SHOW" or event == "QUEST_GREETING" or event == "QUEST_DETAIL" then
        planning.captureOffers(event)
        if tab=="new" then offset,arrival=0,nil end
        C_Timer.After(0, function()
            refreshCompact()
            addon.RefreshAtlasQuests()
        end)
    elseif event == "QUEST_ACCEPTED" or event == "QUEST_REMOVED" or event == "QUEST_TURNED_IN" then
        if item then planning.npcOffers[item]=nil end
    elseif event == "ZONE_CHANGED_NEW_AREA" or event == "PLAYER_ENTERING_WORLD" then
        planning.npcOffers={}
        planning.lastNpcTalk=nil
    end
    if event == "GOSSIP_SHOW" then planning.autoQuest(event); return end
    if event == "QUEST_DETAIL" then
        local id = GetQuestID and noSecret(GetQuestID())
        planning.questOfferID = id
        if planning.questOfferCard then planning.questOfferCard:Hide() end
        if id and id > 0 then
            C_Timer.After(0, function() planning.showQuestOffer(id) end)
            planning.autoQuest(event)
        end
        return
    end
    if event == "QUEST_ACCEPTED" or event == "QUEST_FINISHED" or event == "QUEST_GREETING"
        or event == "QUEST_PROGRESS" or event == "QUEST_COMPLETE" then
        planning.questOfferID, planning.questOfferItems = nil, nil
        if planning.questOfferCard then planning.questOfferCard:Hide() end
        if event ~= "QUEST_ACCEPTED" then
            if event ~= "QUEST_FINISHED" then planning.autoQuest(event) end
            return
        end
    elseif event == "GET_ITEM_INFO_RECEIVED" and planning.questOfferItems and planning.questOfferItems[item] then
        planning.showQuestOffer(planning.questOfferID)
    end
    if event == "ADDON_LOADED" then
        if item == "Auctionator" then trackAuctionUpdates(); market.invalidate() end
        if item == "Blizzard_WorldMap" then
            planning.applyMapBinding()
            planning.refreshMapPanel()
        end
        return
    end
    if event=="AUCTION_HOUSE_BROWSE_RESULTS_UPDATED" or event=="AUCTION_HOUSE_BROWSE_RESULTS_ADDED" then
        market.readBrowse(event=="AUCTION_HOUSE_BROWSE_RESULTS_ADDED" and item or nil)
        return
    end
    if event=="REPLICATE_ITEM_LIST_UPDATE" then
        if market.native and market.native.modern then market.readNative() end
        return
    end
    if event == "AUCTION_ITEM_LIST_UPDATE" or event == "ITEM_SEARCH_RESULTS_UPDATED" then
        if market.native and not market.native.modern and event=="AUCTION_ITEM_LIST_UPDATE" then market.readNative()
        elseif auctionOpen then captureAuctionPage(event, item) end
        return
    end
    if event == "AUCTION_HOUSE_CLOSED" then
        auctionOpen = false
        C_Timer.After(0,refreshCompact)
        market.cancelNative()
        if market.newListings then market.invalidate() end
        local position = planning.auctionPanelPosition
        if position then
            planning.auctionPanelPosition = nil
            panel:ClearAllPoints()
            panel:SetScale(position.scale)
            panel:SetPoint(unpack(position.point, 1, 5))
        end
        return
    end
    if (event=="QUEST_REMOVED" or event=="QUEST_TURNED_IN") and item then
        farmAnchors[item]=nil
        planning.resetCircuit(item)
        if planning.gatherFocus and planning.gatherFocus.id==item then planning.gatherFocus=nil end
    end
    if planning.gatherFocus and not planning.syncPending and
        (event=="QUEST_LOG_UPDATE" or event=="QUEST_WATCH_UPDATE" or event=="PLAYER_REGEN_ENABLED") then
        planning.syncPending=true
        C_Timer.After(.3,function()
            planning.syncPending=nil
            planning.syncGather()
        end)
    end
    if event == "PLAYER_LOGIN" or event == "AUCTION_HOUSE_SHOW" then trackAuctionUpdates() end
    if event == "PLAYER_TALENT_UPDATE" or event == "TRAIT_CONFIG_UPDATED" or event == "ACTIVE_TALENT_GROUP_CHANGED"
        or event == "PLAYER_LEVEL_UP" or event == "PLAYER_ENTERING_WORLD" or event == "PLAYER_EQUIPMENT_CHANGED" then
        market.invalidate()
    end
    if event == "PLAYER_ENTERING_WORLD" or event == "PLAYER_EQUIPMENT_CHANGED" or event == "AUCTION_HOUSE_CLOSED" then
        C_Timer.After(1, function()
            if InCombatLockdown() then return end
            local level = UnitLevel("player")
            local items, usable = auctionRows(level), {}
            for _, item in ipairs(items) do
                if item.level <= level then usable[#usable+1] = item end
            end
            planning.snapshots["4/1"], planning.snapshots["6/1"] = items, usable
        end)
    end
    if event == "AUCTION_HOUSE_SHOW" then
        auctionOpen = true
        C_Timer.After(0,refreshCompact)
        ForeverQuestAdvisorDB = ForeverQuestAdvisorDB or {}
        ForeverQuestAdvisorDB.lastAuctionVisit = GetServerTime()
    end
    if event == "PLAYER_TALENT_UPDATE" or event == "TRAIT_CONFIG_UPDATED" or event == "ACTIVE_TALENT_GROUP_CHANGED"
        or event == "PLAYER_LEVEL_UP" or event == "PLAYER_ENTERING_WORLD" then
        characterProfile = nil
    end
    if event == "PLAYER_LOGIN" or event == "UPDATE_BINDINGS" or event == "PLAYER_REGEN_ENABLED" then
        applyJournalBinding()
        planning.applyMapBinding()
    end
    if event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
        C_Timer.After(0, function() addon.PrimeAtlas(noSecret(C_Map.GetBestMapForUnit("player"))) end)
    end
    if event == "PLAYER_ENTERING_WORLD" then
        C_Timer.After(0, planning.applyMapBinding)
        planning.refreshMapPanel()
        createCompact()
        planning.refreshDeath()
        compact:SetShown(replaceTracker())
        if replaceTracker() then setCompactExpanded(true) end
        updateCoordinates()
        syncTrackers()
        C_Timer.After(1, syncTrackers)
    elseif event == "PLAYER_REGEN_ENABLED" then
        if planning.deferCalendar then addon.RefreshEventRoutes() end
        if planning.deferredQuest and not destination and C_SuperTrack.GetSuperTrackedQuestID() == planning.deferredQuest then
            C_SuperTrack.SetSuperTrackedQuestID(0)
        end
        planning.deferredQuest = nil
        local reached = planning.deferredArrival
        planning.deferredArrival = nil
        if reached and not destination and reached.row.active and (C_QuestLog.GetLogIndexForQuestID(reached.id) or 0) > 0 then
            arrival, compact.detailKind = reached.row, "arrived"
        end
        if planning.deferredRouteWaypoint then
            if not destination and ownsWaypoint(planning.deferredRouteWaypoint) then C_Map.ClearUserWaypoint() end
            planning.deferredRouteWaypoint = nil
        end
        syncTrackers()
        planning.refreshMapPanel()
    end
    if event == "GET_ITEM_INFO_RECEIVED" then
        if reloadingItems[item] ~= true then return end
        -- Consume each pending request once, including failed lookups.
        reloadingItems[item] = "handled"
    end
    if event == "GET_ITEM_INFO_RECEIVED" or event == "PLAYER_EQUIPMENT_CHANGED" then addon.RefreshAtlasQuests() end
    if event == "GET_ITEM_INFO_RECEIVED" and planning.gearScan and panel and panel:IsShown() then
        planning.itemsDirty = true
        return
    end
    if (event == "QUEST_TURNED_IN" or event == "QUEST_REMOVED") and arrival and arrival.id == item then
        arrival = nil
    end
    if event == "QUEST_TURNED_IN" or event == "QUEST_REMOVED" then
        if planning.trip and planning.trip.step.id == item then planning.cancelTrip() end
        if planning.mapQuest and planning.mapQuest.id == item then planning.mapQuest = nil end
        if destination and destination.id == item and (event=="QUEST_TURNED_IN" or destination.row.active) then
            planning.clearDestination()
        end
        planning.refreshMapPanel()
    end
    if event == "QUEST_TURNED_IN" or event == "PLAYER_LEVEL_UP" or event == "PLAYER_EQUIPMENT_CHANGED" then
        offset = 0
    end
    if event=="PLAYER_REGEN_ENABLED" then planning.gearFocus(panel and panel:IsShown() and (mode==4 or mode==3)) end
    if event == "PLAYER_EQUIPMENT_CHANGED" and panel then panel.card.preview.isGear = nil end
    local questChanged = event == "QUEST_ACCEPTED" or event == "QUEST_TURNED_IN" or event == "QUEST_REMOVED"
    local offerRefresh = questChanged or event == "PLAYER_LEVEL_UP" or event == "PLAYER_ENTERING_WORLD"
        or event == "ZONE_CHANGED_NEW_AREA" or (event == "QUESTLINE_UPDATE" and item == true)
    if event == "ZONE_CHANGED_NEW_AREA" then offset = 0 end
    if offerRefresh then planning.questOffersDirty = true end
    if planning.questOffersDirty and not InCombatLockdown() and C_QuestLine and C_QuestLine.RequestQuestLinesForMap then
        planning.questOffersDirty = nil
        local map = noSecret(C_Map.GetBestMapForUnit("player"))
        if map then C_QuestLine.RequestQuestLinesForMap(map) end
        addon.RequestAtlasQuestOffers(map)
    end
    if questChanged or event == "QUESTLINE_UPDATE" then
        scanGeneration = scanGeneration + 1
    end
    if questChanged or event == "QUEST_LOG_UPDATE" or event == "QUEST_WATCH_UPDATE" or event == "QUESTLINE_UPDATE" or event == "PLAYER_LEVEL_UP" then
        addon.RefreshAtlasQuests()
    end
    if refreshQueued or not ((panel and panel:IsShown()) or (compact and compact:IsShown())) then return end
    refreshQueued = true
    C_Timer.After(0.35, function()
        refreshQueued = nil
        refreshCompact()
        render()
    end)
end)

do
    local loot = CreateFrame("Frame")
    loot:RegisterEvent("LOOT_OPENED")
    loot:RegisterEvent("LOOT_SLOT_CLEARED")
    loot:RegisterEvent("LOOT_CLOSED")
    loot:SetScript("OnEvent",function(self,event,index)
        if event=="LOOT_OPENED" then
            self.mound=nil
            planning.recordLoot()
            local row=planning.activeGather()
            if not row or row.id~=2987 or not row.spot or not row.spot.site or not GetLootSourceInfo then return end
            for i=1,GetNumLootItems() do
                local guid=noSecret(GetLootSourceInfo(i))
                local link=noSecret(GetLootSlotLink(i))
                if guid and guid:match("^GameObject%-%d+%-%d+%-%d+%-%d+%-144064%-") and link then
                    if link:find("item:9463:",1,true) then self.mound=nil;return end
                    self.mound={site=row.spot.site,slot=i}
                end
            end
        elseif event=="LOOT_SLOT_CLEARED" and self.mound and self.mound.slot==index then
            planning.skipGather(2987,self.mound.site)
            self.mound=nil
            C_Timer.After(.35,function()
                if InCombatLockdown() then return end
                planning.syncGather()
                refreshCompact()
                addon.RefreshAtlasQuests()
            end)
        elseif event=="LOOT_CLOSED" then self.mound=nil end
    end)
end

do
    local reminder=CreateFrame("Frame")
    reminder:RegisterEvent("PLAYER_ENTERING_WORLD")
    reminder:RegisterEvent("BAG_UPDATE_DELAYED")
    reminder:RegisterEvent("PLAYER_REGEN_ENABLED")
    reminder:SetScript("OnEvent",function(self)
        if self.pending or market.bagWarned then return end
        self.pending=true
        C_Timer.After(2,function()
            self.pending=nil
            local s=market.storage()
            local low=s and s.small and (s.small==0 or s.free<=math.max(3,math.floor(s.total*.1)))
            if low and not market.bagWarned and not InCombatLockdown() then
                market.bagWarned=true
                print("|cffffcc66FQA|r  "..L("Свободно %d из %d. Шмот — Сумки  /fqabags"):format(s.free,s.total))
            end
        end)
    end)
end
