local _, addon = ...
local byCreature, byName, dirty = {}, {}, true

local function readable(value)
    if not issecretvalue or not issecretvalue(value) then return value end
end

local function publicTable(value)
    value = readable(value)
    if type(value) == "table" and not (issecrettable and issecrettable(value)) then return value end
end

local function objectiveName(text)
    if type(text) ~= "string" then return end
    -- The log usually writes the name before or after a counter, depending on locale.
    local name = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    name = name:gsub("^%s*%d+%s*/%s*%d+%s*", ""):gsub("%s*:?%s*%d+%s*/%s*%d+%s*$", "")
    name = name:gsub("^%s*", ""):gsub("%s*:%s*$", ""):gsub("%s*$", "")
    name = name:gsub("%s+slain$", ""):gsub("%s+убито$", ""):gsub("%s+убит$", ""):gsub("%s+убита$", "")
    name = name:gsub("%s+getötet$", "")
    name = name:gsub("%s*%-%s*$", ""):gsub("%s*—%s*$", ""):gsub("%s*–%s*$", "")
    return name ~= "" and name:lower() or nil
end

local function indexTarget(bucket, key, objective)
    if not key then return end
    bucket[key] = bucket[key] or {}
    bucket[key][#bucket[key] + 1] = objective
end

local lootGoals={}
local function rebuildTargets()
    lootGoals={}
    dirty, byCreature, byName = false, {}, {}
    local db = LibQuestieDB and LibQuestieDB.Quest
    for index = 1, (readable(C_QuestLog.GetNumQuestLogEntries()) or 0) do
        local info = publicTable(C_QuestLog.GetInfo(index))
        local quest = info and readable(info.questID)
        local title = info and readable(info.title)
        if quest and quest > 0 and title then
            local objectives = publicTable(C_QuestLog.GetQuestObjectives(quest))
            local mapped = db and db.objectives(quest)
            local creatures = mapped and mapped[1]
            -- Link item goals by quest, objective, item and creature, never by similar names.
            local dbRows = addon.questDB and addon.questDB.objectives[quest]
            for _, e in ipairs(dbRows or {}) do
                local goal = objectives and publicTable(objectives[e[1]])
                if e[2] == "item" and goal and readable(goal.type) == "item" and readable(goal.finished) == false
                    and readable(goal.numRequired) == e[3] then
                    local item, count = readable(goal.itemID), readable(goal.numFulfilled)
                    if count and count < e[3] and (not item or item == 0 or item == e[4]) then
                        local indexed = {}
                        if addon.LootGuide and addon.LootGuide.rows(quest,e[4]) then
                            lootGoals[#lootGoals+1]={quest=quest,item=e[4],title=title,text=readable(goal.text),total=e[3],count=count}
                        end
                        for _, point in ipairs(e[5]) do
                            local npc = point[4]
                            if npc and npc > 0 and not indexed[npc] and not (addon.LootGuide and addon.LootGuide.find(quest,e[4],npc)) then
                                indexed[npc] = true
                                local rate = point[6] and (" ~%d%% (%d/%d)"):format(math.floor(100*point[5]/point[6]+0.5),point[5],point[6]) or ""
                                indexTarget(byCreature,npc,{title=title,total=e[3],count=count,loot=rate})
                            end
                        end
                    end
                end
            end
            local kills = {}
            for _, row in ipairs(objectives or {}) do
                row = publicTable(row)
                if row and readable(row.type) == "monster" then
                    local total, count = readable(row.numRequired), readable(row.numFulfilled)
                    kills[#kills + 1] = {title = title, total = total, count = count,
                        text = readable(row.text), finished = readable(row.finished)}
                end
            end
            for i, kill in ipairs(kills) do
                local remaining = kill.total and kill.count and kill.count < kill.total
                if kill.finished ~= true and (remaining or (kill.finished == false and (not kill.total or not kill.count))) then
                    indexTarget(byName, objectiveName(kill.text), kill)
                    -- Preserve the database order only when the two lists describe the same number of targets.
                    if creatures and #creatures == #kills then
                        indexTarget(byCreature, creatures[i][1], kill)
                    end
                end
            end
        end
    end
end

local function addTargetDetails(tooltip, data)
    if tooltip ~= GameTooltip or (tooltip.IsForbidden and tooltip:IsForbidden())
        or (ForeverQuestAdvisorDB and ForeverQuestAdvisorDB.hideUnitObjectives) then return end
    data = publicTable(data)
    local guid = data and readable(data.guid)
    local name
    local lines = data and publicTable(data.lines)
    local firstLine = lines and publicTable(lines[1])
    if firstLine then name = readable(firstLine.leftText) end
    if data and not guid then return end
    if tooltip.GetUnit and not name and not IsInInstance() then
        local unit
        name, unit = tooltip:GetUnit()
        name, unit = readable(name), readable(unit)
        guid = guid or (unit and readable(UnitGUID(unit)))
    end
    if type(guid) ~= "string" then return end
    local creature = tonumber(guid:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-"))
    if not creature then return end
    if dirty then rebuildTargets() end
    for _,goal in ipairs(lootGoals) do
        local r=addon.LootGuide.find(goal.quest,goal.item,creature)
        if r then
            local progress=("%d/%d"):format(goal.count,goal.total)
            local target=objectiveName(goal.text)
            tooltip:AddDoubleLine(goal.title,progress,1,.78,.43,.62,.91,.78)
            tooltip:AddDoubleLine(target or ("#"..goal.item),addon.LootGuide.rate(r,goal.quest,goal.item),.86,.89,.93,1,.85,.55)
            local mine=addon.LootGuide.mine(goal.quest,goal.item,creature)
            if mine then tooltip:AddDoubleLine(" ",mine,1,1,1,.62,.91,.78) end
        end
    end
    local seen = {}
    local keys = {byCreature[creature] or {}, byName[objectiveName(name) or ""] or {}}
    for _, entries in ipairs(keys) do
        for _, row in ipairs(entries) do
            if not seen[row] then
                seen[row] = true
                local progress = row.total and row.count and ("%d/%d"):format(row.count, row.total) or ""
                local label = row.loot and addon.L("Добыча: %s"):format(row.title) .. row.loot or addon.L("Убить") .. "  -  " .. row.title
                tooltip:AddDoubleLine(label, progress, 1, 0.78, 0.43, 0.62, 0.91, 0.78)
            end
        end
    end
end

local events = CreateFrame("Frame")
for _, event in ipairs({"QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_TURNED_IN", "PLAYER_ENTERING_WORLD", "ADDON_LOADED"}) do
    events:RegisterEvent(event)
end
events:SetScript("OnEvent", function() dirty = true end)

if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum.TooltipDataType
    and Enum.TooltipDataType.Unit then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, addTargetDetails)
elseif GameTooltip and GameTooltip:HasScript("OnTooltipSetUnit") then
    GameTooltip:HookScript("OnTooltipSetUnit", addTargetDetails)
end
