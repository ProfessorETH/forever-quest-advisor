local _, addon = ...
local L = addon.L
local SQUARE_MASK, ROUND_MASK = 130937, 186178
local state = {}
local function squareShape() return "SQUARE" end

local function corner(parent, point, x, y)
    local edge = parent:CreateTexture(nil, "OVERLAY")
    edge:SetSize(5, 5)
    edge:SetPoint(point, x, y)
    edge:SetColorTexture(0.74, 0.53, 0.28)
end

local function tool(parent, icon, name, click)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(25, 23)
    local background = button:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints()
    background:SetColorTexture(0.18, 0.111, 0.060, 0.98)
    local highlight = button:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetAllPoints()
    highlight:SetColorTexture(0.96, 0.71, 0.38, 0.23)
    local texture = button:CreateTexture(nil, "ARTWORK")
    texture:SetSize(15, 15)
    texture:SetPoint("CENTER")
    texture:SetTexture("Interface\\Icons\\" .. icon)
    texture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
        GameTooltip:SetText(L(name))
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", GameTooltip_Hide)
    button:SetScript("OnClick", function(self)
        if not InCombatLockdown() then click(self) end
    end)
    return button, texture
end

local function trackingMenu(button)
    if MenuUtil and MenuUtil.CreateContextMenu and C_Minimap and C_Minimap.GetNumTrackingTypes then
        MenuUtil.CreateContextMenu(button, function(_, menu)
            menu:CreateTitle(L("Отслеживание"))
            for index = 1, C_Minimap.GetNumTrackingTypes() do
                local info = C_Minimap.GetTrackingInfo(index)
                if info and info.name then
                    menu:CreateCheckbox(info.name, function(id)
                        local current = C_Minimap.GetTrackingInfo(id)
                        return current and current.active
                    end, function(id)
                        local current = C_Minimap.GetTrackingInfo(id)
                        if current and not InCombatLockdown() then C_Minimap.SetTracking(id, not current.active) end
                    end, index)
                end
            end
        end)
        return
    end
    local cluster = MinimapCluster
    local tracking = cluster and (cluster.Tracking or cluster.TrackingFrame)
    local original = tracking and tracking.Button or MiniMapTrackingButton
    if original and original.OpenMenu then original:OpenMenu()
    elseif original then original:Click() end
end

local function refreshCalendar()
    local dateInfo = C_DateAndTime and C_DateAndTime.GetCurrentCalendarTime and C_DateAndTime.GetCurrentCalendarTime()
    state.day:SetText(dateInfo and dateInfo.monthDay or date("%d"))
    local pending = C_Calendar and C_Calendar.GetNumPendingInvites and C_Calendar.GetNumPendingInvites()
    state.invite:SetShown((pending or 0) > 0)
end

local function build(minimap)
    local trim = CreateFrame("Frame", nil, minimap, "BackdropTemplate")
    trim:SetPoint("TOPLEFT", -3, 3)
    trim:SetPoint("BOTTOMRIGHT", 3, -3)
    trim:SetFrameLevel(minimap:GetFrameLevel() + 1)
    trim:SetBackdrop({edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 3})
    trim:SetBackdropBorderColor(0.32, 0.21, 0.12, 1)
    corner(trim, "TOPLEFT", 0, 0)
    corner(trim, "TOPRIGHT", 0, 0)
    corner(trim, "BOTTOMLEFT", 0, 0)
    corner(trim, "BOTTOMRIGHT", 0, 0)
    local tools = CreateFrame("Frame", nil, minimap)
    tools:SetFrameLevel(minimap:GetFrameLevel() + 6)
    tools:SetPoint("TOPRIGHT", minimap, "BOTTOMRIGHT", 0, -5)
    tools:SetSize(109, 23)
    local atlas = tool(tools, "INV_Misc_Map_01", "Карта", function() addon.OpenCurrentMap() end)
    atlas:SetPoint("LEFT")
    local tracking = tool(tools, "INV_Misc_Spyglass_03", "Отслеживание", trackingMenu)
    tracking:SetPoint("LEFT", atlas, "RIGHT", 3, 0)
    local calendar, calendarIcon = tool(tools, "INV_Misc_Note_01", "Календарь", function()
        if ToggleCalendar then ToggleCalendar()
        elseif GameTimeFrame then GameTimeFrame:Click() end
    end)
    calendar:SetPoint("LEFT", tracking, "RIGHT", 3, 0)
    calendarIcon:SetAlpha(0.25)
    local day = calendar:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    day:SetPoint("CENTER")
    day:SetTextColor(1, 0.87, 0.63)
    local invite = calendar:CreateTexture(nil, "OVERLAY")
    invite:SetSize(4, 4)
    invite:SetPoint("TOPRIGHT", -2, -2)
    invite:SetColorTexture(1, 0.46, 0.15)
    local friends, friendsIcon = tool(tools, "Achievement_GuildPerk_EverybodysFriend", "Друзья", function()
        if ToggleFriendsFrame then ToggleFriendsFrame() end
    end)
    friendsIcon:SetTexCoord(0, 1, 0, 1)
    friendsIcon:SetAtlas("housefinder_neighborhood-friends-icon", false)
    friends:SetPoint("LEFT", calendar, "RIGHT", 3, 0)

    state.trim, state.tools, state.day, state.invite = trim, tools, day, invite
    state.trim:Hide()
    state.tools:Hide()
    hooksecurefunc(minimap, "SetMaskTexture", function(_, asset)
        if state.writingMask then return end
        state.baseMask, state.currentMask = asset, asset
        if state.enabled and asset ~= SQUARE_MASK and not state.maskQueued then
            state.maskQueued = true
            C_Timer.After(0, function()
                state.maskQueued = nil
                addon.UpdateMinimap()
            end)
        end
    end)
end

local function setMask(minimap, asset)
    state.writingMask = true
    minimap:SetMaskTexture(asset)
    state.currentMask = asset
    state.writingMask = nil
end

function addon.UpdateMinimap()
    if InCombatLockdown() then return end
    local minimap = Minimap
    if not minimap or not minimap.SetMaskTexture then return end
    local enabled = not (ForeverQuestAdvisorDB and ForeverQuestAdvisorDB.originalMinimap)
    if enabled and not state.trim then build(minimap) end
    if not state.trim then return end
    local decoration = MinimapBorder
    if enabled then
        if not state.enabled then
            state.previousShape = GetMinimapShape
            state.baseMask = state.baseMask or (GetMinimapShape and GetMinimapShape() == "SQUARE" and SQUARE_MASK or ROUND_MASK)
            state.borderAlpha = decoration and decoration:GetAlpha()
            if decoration then decoration:SetAlpha(0) end
        end
        if (state.currentMask or state.baseMask) ~= SQUARE_MASK then setMask(minimap, SQUARE_MASK) end
        if GetMinimapShape ~= squareShape then
            state.previousShape = GetMinimapShape
            GetMinimapShape = squareShape
        end
        refreshCalendar()
    elseif state.enabled then
        if state.baseMask ~= SQUARE_MASK then setMask(minimap, state.baseMask) end
        if GetMinimapShape == squareShape then GetMinimapShape = state.previousShape end
        if decoration and state.borderAlpha then decoration:SetAlpha(state.borderAlpha) end
    end
    state.enabled = enabled
    state.trim:SetShown(enabled)
    state.tools:SetShown(enabled)
end

local events = CreateFrame("Frame")
for _, event in ipairs({"PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "CALENDAR_UPDATE_PENDING_INVITES"}) do
    events:RegisterEvent(event)
end
events:SetScript("OnEvent", function(_, event)
    if event == "CALENDAR_UPDATE_PENDING_INVITES" then
        if state.enabled then refreshCalendar() end
    elseif event == "PLAYER_ENTERING_WORLD" then
        C_Timer.After(0, addon.UpdateMinimap)
    else
        addon.UpdateMinimap()
    end
end)
