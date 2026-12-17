local _,addon=...
local A={}
addon.Legacy=A
local function tr(ru,en,de)
    local i=addon.GetLanguage().index
    if i==1 then return en elseif i==2 then return de else return ru end
end
-- Perks are shared by all classes. These are leveling preferences by talent
-- tree, not spell damage weights. Only suggest ranks the client unlocks.
local profiles={
    MAGE={"mana","mana","mana"}, WARLOCK={"drain","pet","mana"},
    PRIEST={"support","support","mana"}, PALADIN={"support","tank","mana"},
    SHAMAN={"mana","hybrid","support"}, DRUID={"mana","hybrid","support"},
    WARRIOR={"physical","physical","tank"}, ROGUE={"physical","physical","physical"},
    HUNTER={"pet","mana","hybrid"},
}
local orders={
    mana="recover rest talent food travel camp",
    drain="recover food rest talent travel camp",
    support="rest talent food buffs recover travel camp",
    physical="recover bandage rest talent food travel camp",
    tank="recover armor food rest talent travel camp",
    pet="rest talent recover food travel camp",
    hybrid="recover rest talent bandage food travel camp",
    instance="food buffs armor rest talent craft",
    cap="food buffs armor reputation travel craft recover",
}
local spells={
    recover=1225472,rest=1225478,talent=1225474,food=1225499,
    armor=1225497,bandage=1225475,buffs=1225502,travel=1225490,
    camp=1307243,craft=1225451,reputation=1225485,
}
local function reason(key,physical)
    if key=="recover" then
        if physical then return tr("Добивай противников своего уровня, чтобы восстанавливать здоровье между боями.","Land killing blows on level-appropriate enemies to recover health between pulls.","Todesstöße gegen passende Gegner regenerieren Gesundheit.") end
        return tr("За добивание подходящего противника в открытом мире восстанавливает здоровье и ману за 10 сек.","Killing blows against level-appropriate outdoor enemies restore health and mana over 10 sec.","Todesstöße gegen passende Gegner in der offenen Welt regenerieren Gesundheit und Mana über 10 Sek.")
    elseif key=="rest" then return tr("Быстрее копится бонус за отдых. Не требует лично добивать врагов.","Build rested XP faster without needing killing blows.","Schnellerer Erholungsbonus ohne eigene Todesstöße.")
    elseif key=="talent" then return tr("Раньше получаешь классовые очки. Предел остаётся 51.","Earn class talents earlier. The cap remains 51.","Frühere Klassenpunkte. Das Maximum bleibt 51.")
    elseif key=="food" then return tr("Бонусы еды действуют дольше. Полезно в подземельях.","Food buffs last longer, including in dungeons.","Essensboni halten auch in Dungeons länger.")
    elseif key=="armor" then return tr("Меньше потерь прочности при смерти.","Less durability lost on death.","Weniger Haltbarkeitsverlust beim Tod.")
    elseif key=="bandage" then return tr("Можно чаще использовать бинты.","Use bandages more often.","Verbände häufiger einsetzen.")
    elseif key=="buffs" then return tr("Дольше действуют классовые усиления группы.","Longer class buffs for your group.","Längere Gruppenstärkungen.")
    elseif key=="travel" then return tr("Быстрее и дешевле перелёты.","Faster, cheaper flights.","Schnellere, günstigere Flüge.")
    elseif key=="camp" then return tr("Ускоряет развитие лагеря и открывает путь к улучшению перелётов.","Improve your camp and work toward better flights.","Lager ausbauen und bessere Flüge freischalten.")
    elseif key=="craft" then return tr("Выше шанс повысить навык профессии.","Better chance to gain profession skill.","Höhere Chance auf Berufspunkte.")
    else return tr("Ускоряет получение репутации.","Earn reputation faster.","Schneller Ruf sammeln.") end
end

function A.pick(nodes,class,tree,level,instance)
    local role=(profiles[class] or {})[tree] or ((class=="ROGUE" or class=="WARRIOR") and "physical" or "mana")
    local order=level>=60 and orders.cap or instance and orders.instance or orders[role]
    local buffer=class=="MAGE" or class=="DRUID" or class=="PRIEST" or class=="PALADIN"
    local function usable(k)
        local n=nodes[k]
        if not n or n.rank>=n.max or not n.buy then return end
        if k=="buffs" and not buffer then return end
        if instance and (k=="recover" or k=="bandage") then return end
        if level>=60 and (k=="rest" or k=="talent") then return end
        return n,reason(k,role=="physical" or class=="WARRIOR")
    end
    for k in (order.." travel camp food armor craft reputation"):gmatch("%S+") do
        local n,why=usable(k)
        if n then return n,why end
    end
end

local function spellName(id)
    return id and C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id)
end
local function balance()
    local t=C_Traits
    local c=Constants and Constants.LegacyConsts
    if not (t and c and t.GetConfigIDByTreeID and t.GetTreeCurrencyInfo) then return end
    local trees={c.LEGACY_TREE_PROFESSIONS_ID,c.LEGACY_TREE_ADVENTURE_ID,c.LEGACY_TREE_PROGRESSION_ID}
    local config=t.GetConfigIDByTreeID(trees[1])
    if not config or config<=0 then return end
    -- All three trees share one balance. Use the same currency as Blizzard.
    local currency=(t.GetTreeCurrencyInfo(config,trees[1],false) or {})[1]
    if not currency or type(currency.quantity)~="number" then return end
    local free=currency.quantity
    return math.max(0, free),trees,t
end
function A.scan()
    local free,trees,t=balance()
    if not free or free==0 then return free end
    local keys,nodes={},{}
    for k,id in pairs(spells) do
        keys[id]=k
        local name=spellName(id)
        if name and name~="" then keys[name]=k end
    end
    for page,id in ipairs(trees) do
        local cfg=t.GetConfigIDByTreeID(id)
        if cfg and cfg>0 then
            for _,nid in ipairs(t.GetTreeNodes(id) or {}) do
                local n=t.GetNodeInfo(cfg,nid)
                if n and n.isVisible~=false and n.isAvailable~=false and n.canPurchaseRank then
                    for _,eid in ipairs(n.entryIDs or {}) do
                        local e=t.GetEntryInfo(cfg,eid)
                        local d=e and e.definitionID and t.GetDefinitionInfo(e.definitionID)
                        local sid=d and d.spellID
                        local name=spellName(sid) or (d and d.overrideName)
                        local key=keys[sid] or keys[name]
                        if key and name and name~='' and e.isAvailable~=false and e.canPurchaseRank~=false then
                            nodes[key]={name=name,page=page,rank=n.currentRank,max=n.maxRanks,buy=true}
                        end
                    end
                end
            end
        end
    end
    local _,profile=A.profile()
    local _,instance=IsInInstance()
    local node,why=A.pick(nodes,profile.class,profile.tree,UnitLevel("player"),instance and instance~="none")
    return free,node,why,profile
end

local button,free,node,why,profile,last,queued
local function muted() return ForeverQuestAdvisorDB and ForeverQuestAdvisorDB.legacyMuted end
local function title() return tr("Старинное древо","Legacy Tree","Vermächtnisbaum") end
local function suggestion()
    return node.name.."  "..node.rank.."/"..node.max.."  >  "..math.min(node.max,node.rank+free).."/"..node.max
end
local function showTip()
    GameTooltip:SetOwner(button,"ANCHOR_BOTTOM")
    GameTooltip:AddLine(title(),1,.8,.42)
    if free==nil then
        GameTooltip:AddLine(tr("Открой древо для проверки очков.","Open the tree to check points.","Baum öffnen, um Punkte zu prüfen."),1,1,1,true)
    elseif free==0 then
        GameTooltip:AddLine(tr("Свободных очков нет.","No unspent points.","Keine freien Punkte."),.85,.85,.85)
    else
        GameTooltip:AddLine(tr("Свободно: ","Unspent: ","Verfügbar: ")..free,.48,1,.77)
        if node then
            local page=({LEGACY_TREE_PROFESSIONS,LEGACY_TREE_ADVENTURE,LEGACY_TREE_PROGRESSION})[node.page]
            GameTooltip:AddLine((profile.talent or profile.className or "").."    "..(page or ""),.7,.84,1)
            GameTooltip:AddLine(suggestion(),1,.84,.44,true)
            GameTooltip:AddLine(why,1,1,1,true)
        else
            GameTooltip:AddLine(tr("Проверь доступные узлы в древе.","Check available perks in the tree.","Verfügbare Boni im Baum prüfen."),1,1,1,true)
        end
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(tr("ЛКМ  Открыть древо","Left click  Open tree","Linksklick  Baum öffnen"),.9,.8,.6)
    GameTooltip:AddLine(muted() and tr("ПКМ  Включить напоминания","Right click  Enable reminders","Rechtsklick  Erinnerungen an") or
        tr("ПКМ  Выключить напоминания","Right click  Mute reminders","Rechtsklick  Erinnerungen aus"),.9,.8,.6)
    GameTooltip:Show()
end
function A.refresh(notify)
    if InCombatLockdown() then A.deferred=true; return end
    local ok,count,n,w,p=pcall(A.scan)
    if not ok then
        n,w,p=nil,nil,nil
        local valid,value=pcall(balance)
        count=valid and value or nil
    end
    if count==nil and notify and not A.retried then
        A.retried=true
        C_Timer.After(5,function() A.refresh(true) end)
    end
    if count and last and count<last then last=count end
    free,node,why,profile=count,n,w,p
    if button then
        button.label:SetText(tr("Древо","Legacy","Vermächtnis")..(free and free>0 and "  |cff77efb4+"..free.."|r" or ""))
        if GameTooltip:IsOwned(button) then showTip() end
    end
    if notify and free and not (LegacySystemFrame and LegacySystemFrame:IsShown()) then
        if free>0 and (not last or free>last) and not muted() then
            print("|cffefbf63"..title().." +"..free.."|r  "..(node and suggestion().."  " or "").."/fqalegacy")
        end
        last=free
    end
end
local function open()
    if InCombatLockdown() then print(tr("Открой древо после боя.","Open the tree after combat.","Baum nach dem Kampf öffnen."));return end
    local function unavailable()
        print(tr("Старинное древо пока недоступно.","Legacy Tree is currently unavailable.","Vermächtnisbaum derzeit nicht verfügbar."))
    end
    if not ToggleLegacySystemUI then unavailable(); return end
    if not LegacySystemFrame or not LegacySystemFrame:IsShown() then ToggleLegacySystemUI() end
    if not LegacySystemFrame or not LegacySystemFrame:IsShown() then unavailable(); return end
    A.refresh()
    EventRegistry:TriggerEvent("Legacy.SelectPage",3)
    if node then EventRegistry:TriggerEvent("Legacy.SelectTree",node.page) end
end
function A.attach(panel,header,anchor,control)
    button=control(header,"",112,function(_,mouse)
        if mouse=="RightButton" then
            ForeverQuestAdvisorDB=ForeverQuestAdvisorDB or {}
            ForeverQuestAdvisorDB.legacyMuted=not muted()
            showTip()
        else open() end
    end)
    button:RegisterForClicks("LeftButtonUp","RightButtonUp")
    button:SetPoint("RIGHT",anchor,"LEFT",-119,0)
    button:SetScript("OnEnter",function() A.refresh();showTip() end)
    button:SetScript("OnLeave",GameTooltip_Hide)
    panel:HookScript("OnShow",function() A.refresh() end)
    A.refresh()
end

SLASH_FQALEGACY1="/fqalegacy"
SlashCmdList.FQALEGACY=open
local f=CreateFrame("Frame")
for _,e in ipairs({"PLAYER_ENTERING_WORLD","TRAIT_CONFIG_UPDATED","TRAIT_CONFIG_CREATED","TRAIT_TREE_CURRENCY_INFO_UPDATED",
    "PLAYER_REGEN_ENABLED","PLAYER_LEVEL_UP","MAJOR_FACTION_RENOWN_LEVEL_CHANGED"}) do
    if not C_EventUtils or not C_EventUtils.IsEventValid or C_EventUtils.IsEventValid(e) then f:RegisterEvent(e) end
end
f:SetScript("OnEvent",function(_,event)
    if event=="PLAYER_REGEN_ENABLED" and not A.deferred then return end
    if event=='PLAYER_ENTERING_WORLD' then A.retried=nil end
    if queued then return end
    queued=true
    C_Timer.After(1,function()
        queued=nil
        A.deferred=InCombatLockdown()
        if not A.deferred then A.refresh(true) end
    end)
end)
