local _, addon = ...
local db,L = addon.questDB, addon.L
local loot = {}
addon.LootGuide=loot

-- Keep the large material tables shared. Build an index only on demand.
local indexes={}
function loot.rows(id,item)
    return db.lootByQuest[id..":"..item]
end

function loot.find(id,item,npc)
    local rows=loot.rows(id,item)
    if not rows then return end
    local index=indexes[rows]
    if not index then
        index={}
        for _,r in ipairs(rows) do index[r[1]]=r end
        indexes[rows]=index
    end
    return index[npc]
end

function loot.name(npc)
    local t=db.lootNames[npc]
    if not t then return db.lootSources[npc] end
    local lang=addon.GetLanguage().id
    return (lang=="ruRU" and t[2]) or (lang=="deDE" and t[3]) or t[1]
end

local function sample(hits,n)
    local pct=100*hits/n
    local rate=pct>0 and pct<1 and "<1%" or pct<100 and pct>99 and ">99%" or ("%.0f%%"):format(pct)
    return ("%s (%d/%d)"):format(rate,hits,n)
end

local function observed(label,hits,n)
    if n>=10 then return label.." "..sample(hits,n) end
    return ("%s %d/%d "):format(label,hits,n)..L("мало данных")
end

-- Forever Guide (EG Link, CC BY 4.0), https://guide.wow4ever.se/en/items/221361
-- The Guide denominator differs from loot windows. Keep the two samples separate.
local resinReports={[5245]="3/6",[5246]="2/7"}
-- Small independent sample. Do not combine with EG loot windows.
-- https://www.foreverdb.app/en/forever/items/8428/laden-dew-gland
function loot.rate(r,id,item)
    if id==2605 and item==8428 and r[1]==5481 and r[3]<10 then
        return "ForeverDB ~8% (1/12)  "..L("мало данных")
    end
    local report=id==82084 and item==221361 and resinReports[r[1]]
    if report then return "Forever Guide "..report.." "..L("мало данных") end
    if r[3]>0 then return observed("Forever",r[2],r[3]) end
    if r[6] then return observed(L("В группе"),r[5],r[6]) end
    if r[4]>0 then return ("Classic %g%%"):format(r[4]) end
    return L("Шанс неизвестен")
end

function loot.mine(id,item,npc)
    local counts=ForeverQuestAdvisorDB and ForeverQuestAdvisorDB.lootCounts
    local c=counts and counts[id..":"..item..":"..npc]
    if c and c[2]>0 then return observed(L("У тебя"),c[1],c[2]) end
end

function loot.details(id,item,r)
    local personal=loot.mine(id,item,r[1])
    local rate=loot.rate(r,id,item)
    if r[3]>0 and r[6] then rate=rate.."  "..observed(L("В группе"),r[5],r[6]) end
    return rate..(personal and ("  "..personal) or "")
end

-- Never bind an aggregate area to a particular NPC without spawn evidence.
function loot.attach(point,id,item,npc)
    local rows=loot.rows(id,item)
    if not rows then return end
    point.lootItem=item
    local r=npc and loot.find(id,item,npc)
    if r then
        point.lootKey=id..":"..item..":"..npc
        point.lootRate=loot.rate(r,id,item)
        point.drops,point.trials=nil,nil
        if r[3]>=10 then point.drops,point.trials=r[2],r[3] end
        point.npc=L("Добыча: %s"):format(loot.name(npc))
    end
end

function loot.preview(id,spot)
    local rows=spot and spot.lootItem and loot.rows(id,spot.lootItem)
    if not rows then return end
    local r=spot.npcID and loot.find(id,spot.lootItem,spot.npcID)
    if not r and UnitGUID then
        local guid=UnitGUID("target")
        if not (issecretvalue and issecretvalue(guid)) and type(guid)=="string" then
            local npc=tonumber(guid:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-"))
            if npc then r=loot.find(id,spot.lootItem,npc) end
        end
    end
    r=r or rows[1]
    return loot.name(r[1]).."  "..loot.rate(r,id,spot.lootItem)
end

-- No history is inferred from quest progress. Record only identified loot windows.
function loot.story(row)
    if not row.active or row.ready or not row.id then return end
    local journal=C_QuestLog.GetQuestObjectives(row.id) or {}
    if issecrettable and issecrettable(journal) then return end
    local lines={}
    for _,e in ipairs(db.objectives[row.id] or {}) do
        local obj=journal[e[1]]
        local rows=e[2]=="item" and loot.rows(row.id,e[4])
        if rows and not (issecretvalue and issecretvalue(obj)) and obj and not (issecrettable and issecrettable(obj))
            and not (issecretvalue and (issecretvalue(obj.type) or issecretvalue(obj.itemID)
                or issecretvalue(obj.numRequired) or issecretvalue(obj.finished) or issecretvalue(obj.text)))
            and obj.type=="item" and not obj.finished and obj.numRequired==e[3]
            and (not obj.itemID or obj.itemID==0 or obj.itemID==e[4]) then
            lines[#lines+1]=obj.text or ("#"..e[4])
            for i=1,math.min(#rows,12) do
                local r=rows[i]
                lines[#lines+1]=loot.name(r[1]).."  "..loot.details(row.id,e[4],r)
            end
            if row.id==82084 and e[4]==221361 then
                lines[#lines+1]=L("Ищи ос и рабочих на юго-востоке Фераласа. Данных для точного шанса мало.")
            end
            if #rows>12 then lines[#lines+1]=L("Ещё %d. Наведи на моба для проверки."):format(#rows-12) end
        end
    end
    if #lines>0 then
        local note=row.id==82084 and L("Forever Guide — сводка игроков. Твои данные — по обыскам.")
            or L("Forever и личные данные — по обыскам. Classic — ориентир другой версии.")
        return table.concat(lines,"\n").."\n"..note
    end
end
