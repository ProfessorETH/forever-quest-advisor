local _, addon = ...
local L = addon.L
local SQUARE_MASK, ROUND_MASK = 130937, 186178
local state = {}
local function squareShape() return "SQUARE" end

-- The minimap follows the same current turn as the main arrow.
function addon.routeOffset(bearing,width,height,square)
    local x,y=math.sin(bearing),math.cos(bearing)
    local scale=square and 1/math.max(math.abs(x),math.abs(y)) or 1
    return x*scale*(width/2-14),y*scale*(height/2-14)
end

function addon.minimapDirection(bearing,relative,delta,gap)
    local pin=state.routePin
    if not bearing or not Minimap or not Minimap:IsVisible() then
        if pin then pin:Hide() end
        return
    end
    if not pin then
        pin=CreateFrame("Frame",nil,Minimap)
        state.routePin=pin
        pin:SetSize(24,24)
        pin:SetFrameLevel(Minimap:GetFrameLevel()+15)
        pin:EnableMouse(false)
        pin.icon=pin:CreateTexture(nil,"OVERLAY")
        pin.icon:SetAllPoints()
        pin.icon:SetTexture("Interface\\AddOns\\ForeverQuestAdvisor\\RouteArrow.tga")
    end
    if pin.gap~=gap then
        pin.gap=gap
        pin.icon:SetTexture("Interface\\AddOns\\ForeverQuestAdvisor\\"..(gap and "AtlasObjectiveDot.tga" or "RouteArrow.tga"))
        pin.icon:SetVertexColor(1,gap and .8 or 1,gap and .32 or 1)
        pin:SetSize(gap and 15 or 24,gap and 15 or 24)
        pin.angle=nil
    end
    pin.elapsed=(pin.elapsed or 0)+(delta or 0)
    if pin:IsShown() and pin.angle and pin.elapsed<.05 then return end
    pin.elapsed=0
    local rotate=C_CVar and C_CVar.GetCVarBool and C_CVar.GetCVarBool("rotateMinimap")
    local angle=rotate and relative or bearing
    if not angle then pin:Hide();return end
    local w,h=Minimap:GetSize()
    local square=GetMinimapShape and GetMinimapShape()=="SQUARE"
    if not pin:IsShown() or angle~=pin.angle or w~=pin.w or h~=pin.h or square~=pin.square then
        local x,y=addon.routeOffset(angle,w,h,square)
        pin:ClearAllPoints()
        pin:SetPoint("CENTER",Minimap,"CENTER",x,y)
        pin.icon:SetRotation(-angle)
        pin.angle,pin.w,pin.h,pin.square=angle,w,h,square
        pin:Show()
    end
end

-- Collection markers use world yards, so zoom and a rotating minimap agree.
function addon.gatherOffset(north,east,angle,radius,w,h,square)
    local x=(east*math.cos(angle)+north*math.sin(angle))/radius
    local y=(north*math.cos(angle)-east*math.sin(angle))/radius
    local edge=1-12/math.min(w,h)
    if (square and math.max(math.abs(x),math.abs(y)) or math.sqrt(x*x+y*y))>edge then return end
    return x*w/2,y*h/2
end

-- Clip the search disk to the minimap, even when its centre is off screen.
local function searchDisk(cx,cy,r,w,h,square)
    local pool=state.searchDisk or {}
    state.searchDisk=pool
    local used=0
    local function draw(x,y,width,height,edge)
        used=used+1
        local tex=pool[used]
        if not tex then
            tex=Minimap:CreateTexture(nil,"ARTWORK")
            pool[used]=tex
        end
        tex:ClearAllPoints()
        tex:SetPoint("CENTER",Minimap,"CENTER",x*w/2,y*h/2)
        tex:SetSize(width,height)
        tex:SetColorTexture(.15,.87,1,edge and .82 or .13)
        tex:Show()
    end
    if r then
        local limit=1-10/math.min(w,h)
        local bottom,top=math.max(-limit,cy-r),math.min(limit,cy+r)
        if top>bottom and math.abs(cx)<limit+r then
            local step=(top-bottom)/40
            for i=1,40 do
                local y=bottom+(i-.5)*step
                local half=math.sqrt(math.max(0,r*r-(y-cy)^2))
                local cut=square and limit or math.sqrt(math.max(0,limit^2-(math.abs(y)+step/2)^2))
                local left,right=math.max(cx-half,-cut),math.min(cx+half,cut)
                if right>left then draw((left+right)/2,y,(right-left)*w/2,step*h/2) end
            end
            local dots=math.min(96,math.max(16,math.floor(math.pi*r*w/8)))
            for i=1,dots do
                local angle=2*math.pi*i/dots
                local x,y=cx+r*math.cos(angle),cy+r*math.sin(angle)
                if square or x*x+y*y<=limit^2 then
                    if math.max(math.abs(x),math.abs(y))<=limit then draw(x,y,2,2,true) end
                end
            end
        end
    end
    for i=used+1,#pool do pool[i]:Hide() end
end

function addon.gatherMarkers(sites,area,map,continent,world)
    local pool=state.sites
    if not pool and not sites and not area then return end
    local drawn=false
    pool=pool or {}
    state.sites=pool
    local count=0
    if (sites or area) and world and Minimap and Minimap:IsVisible() and Minimap:GetWidth()>20 then
        local n,e=world:GetXY()
        local w,h=Minimap:GetSize()
        local square=GetMinimapShape and GetMinimapShape()=="SQUARE"
        local rotate=C_CVar and C_CVar.GetCVarBool and C_CVar.GetCVarBool("rotateMinimap")
        local angle=rotate and GetPlayerFacing() or 0
        local radius=C_Minimap and C_Minimap.GetViewRadius and C_Minimap.GetViewRadius()
        if not radius then
            local zoom=Minimap:GetZoom()
            local indoor=GetCVar and tonumber(GetCVar("minimapZoom"))~=zoom
            radius=(indoor and {150,120,90,60,40,25} or {233.33,200,166.67,133.33,100,66.67})[zoom+1]
        end
        local function safe(v) return type(v)=="number" and not (issecretvalue and issecretvalue(v)) end
        if safe(n) and safe(e) and safe(radius) and radius>0 and safe(angle) then
            if area and area.world and area.map==map and area.continent==continent then
                local a,b=area.world:GetXY()
                if safe(a) and safe(b) then
                    local north,east=a-n,e-b
                    searchDisk((east*math.cos(angle)+north*math.sin(angle))/radius,
                        (north*math.cos(angle)-east*math.sin(angle))/radius,
                        (area.farmRadius or 45)/radius,w,h,square)
                    drawn=true
                end
            end
            for _,p in ipairs(sites or {}) do
                if p.world and p.map==map and p.continent==continent then
                    local a,b=p.world:GetXY()
                    if safe(a) and safe(b) then
                        local x,y=addon.gatherOffset(a-n,e-b,angle,radius,w,h,square)
                        if x then
                            count=count+1
                            local pin=pool[count]
                            if not pin then
                                pin=Minimap:CreateTexture(nil,"OVERLAY")
                                pin:SetTexture("Interface\\AddOns\\ForeverQuestAdvisor\\AtlasObjectiveDot.tga")
                                pool[count]=pin
                            end
                            local size=p.stop==1 and 14 or 8
                            pin:SetSize(size,size)
                            pin:ClearAllPoints()
                            pin:SetPoint("CENTER",Minimap,"CENTER",x,y)
                            pin:SetVertexColor(1,p.stop==1 and .8 or 1,p.stop==1 and .28 or 1,p.visited and .34 or 1)
                            pin:Show()
                            if count>=120 then break end
                        end
                    end
                end
            end
        end
    end
    if not drawn and state.searchDisk then searchDisk() end
    for i=count+1,#pool do pool[i]:Hide() end
end

local function followsAnchor(frame, target, depth)
    if frame == target then return true end
    if not frame or frame == UIParent or frame == WorldFrame or depth == 0 then return false end
    local count = frame:GetNumPoints()
    if count == 0 then return false end
    for i = 1, count do
        local _, relative = frame:GetPoint(i)
        if not followsAnchor(relative or frame:GetParent(), target, depth - 1) then return false end
    end
    return true
end

local function layoutTarget(minimap)
    local parent = minimap:GetParent()
    local ancestor = parent
    while ancestor and ancestor ~= UIParent do
        if ancestor == MinimapCluster and followsAnchor(minimap, ancestor, 8) then return ancestor end
        ancestor = ancestor:GetParent()
    end
    if parent and parent ~= UIParent and parent ~= WorldFrame and parent ~= MinimapBackdrop
        and parent:GetWidth() > 0 and parent:GetWidth() <= minimap:GetWidth() + 24
        and parent:GetHeight() > 0 and parent:GetHeight() <= minimap:GetHeight() + 36
        and followsAnchor(minimap, parent, 8) then
        return parent
    end
    return minimap
end

local function positionOf(frame)
    local right, top = frame:GetRight(), frame:GetTop()
    local screenRight, screenTop = UIParent:GetRight(), UIParent:GetTop()
    if right and top and screenRight and screenTop then
        local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
        return right * scale - screenRight, top * scale - screenTop
    end
end

local function place(frame, x, y)
    local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local width, height = frame:GetWidth() * scale, frame:GetHeight() * scale
    x = math.max(math.min(-7, width - UIParent:GetWidth() + 7), math.min(-7, x))
    y = math.max(math.min(-7, height - UIParent:GetHeight() + 38), math.min(-7, y))
    local currentX, currentY = positionOf(frame)
    if not currentX or math.abs(currentX - x) > 0.1 or math.abs(currentY - y) > 0.1 then
        frame:ClearAllPoints()
        frame:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", x / scale, y / scale)
    end
    return x, y
end

local function restoreLayout()
    local layout = state.layout
    if not layout then return end
    local frame = layout.frame
    frame:SetScale(layout.scale)
    frame:ClearAllPoints()
    for _, point in ipairs(layout.points) do frame:SetPoint(unpack(point, 1, 5)) end
    state.layout = nil
end

function addon.MinimapSize()
    return ForeverQuestAdvisorDB and ForeverQuestAdvisorDB.minimapSize or 100
end

local function updateLayout(minimap)
    if state.dragging then return end
    local frame = layoutTarget(minimap)
    local layout = state.layout
    if layout and layout.frame ~= frame then restoreLayout(); layout = nil end
    if not layout then
        local x, y = positionOf(frame)
        if not x then return end
        layout = {frame = frame, scale = frame:GetScale(), points = {}, x = x, y = y + 11}
        for i = 1, frame:GetNumPoints() do layout.points[i] = {frame:GetPoint(i)} end
        state.layout = layout
    end
    local scale = layout.scale * addon.MinimapSize() / 100
    if math.abs(frame:GetScale() - scale) > 0.001 then frame:SetScale(scale) end
    local saved = ForeverQuestAdvisorDB and ForeverQuestAdvisorDB.minimapOffset
    place(frame, saved and saved[1] or layout.x, saved and saved[2] or layout.y)
end

function addon.ResizeMinimap(delta)
    if InCombatLockdown() then return end
    ForeverQuestAdvisorDB = ForeverQuestAdvisorDB or {}
    ForeverQuestAdvisorDB.minimapSize = math.max(80, math.min(160, addon.MinimapSize() + delta))
    addon.UpdateMinimap()
end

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
    tools:SetSize(137, 23)
    local grip = tool(tools, "INV_Misc_MonsterScales_15", "Перетащить мини-карту", function() end)
    grip:SetPoint("LEFT")
    grip:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    grip:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
        GameTooltip:SetText(L("Перетащить мини-карту"))
        GameTooltip:AddLine(L("Колесо — масштаб. Ctrl + ПКМ — сброс позиции и масштаба"), 1, 0.82, 0.4)
        GameTooltip:AddLine(L("ПКМ — скрыть или вернуть рамку FQA"), 1, 0.82, 0.4)
        local pos = ForeverQuestAdvisorDB and ForeverQuestAdvisorDB.trackerPosition
        GameTooltip:AddLine(L(pos and pos[1] == "MINIMAP" and "Shift + ПКМ — открепить задания" or "Shift + ПКМ — прикрепить задания"), 1, 0.82, 0.4)
        GameTooltip:Show()
    end)
    grip:SetScript("OnClick", function(self, button)
        if button ~= "RightButton" or InCombatLockdown() or state.dragging then return end
        if IsControlKeyDown() then
            ForeverQuestAdvisorDB = ForeverQuestAdvisorDB or {}
            ForeverQuestAdvisorDB.minimapOffset, ForeverQuestAdvisorDB.minimapSize = nil, nil
            restoreLayout()
            addon.UpdateMinimap()
        elseif IsShiftKeyDown() then
            addon.ToggleTrackerAnchor()
        else
            ForeverQuestAdvisorDB = ForeverQuestAdvisorDB or {}
            ForeverQuestAdvisorDB.hideMinimapTrim = not ForeverQuestAdvisorDB.hideMinimapTrim
            trim:SetShown(not ForeverQuestAdvisorDB.hideMinimapTrim)
        end
        GameTooltip_Hide()
    end)
    grip:EnableMouseWheel(true)
    grip:SetScript("OnMouseWheel", function(_, delta) addon.ResizeMinimap(delta > 0 and 10 or -10) end)
    grip:RegisterForDrag("LeftButton")
    grip:SetScript("OnDragStart", function(self)
        if InCombatLockdown() then return end
        -- Other minimap addons can change the anchors after login.
        if not state.layout or layoutTarget(minimap) ~= state.layout.frame then updateLayout(minimap) end
        if not state.layout then return end
        local x, y = positionOf(state.layout.frame)
        if not x then return end
        local mouseX, mouseY = GetCursorPosition()
        state.dragging = {mouseX = mouseX, mouseY = mouseY, x = x, y = y}
        self:SetScript("OnUpdate", function()
            local drag = state.dragging
            if not drag or InCombatLockdown() then return end
            local cx, cy = GetCursorPosition()
            local scale = UIParent:GetEffectiveScale()
            drag.finalX, drag.finalY = place(state.layout.frame,
                drag.x + (cx - drag.mouseX) / scale, drag.y + (cy - drag.mouseY) / scale)
        end)
    end)
    local function stopDrag(self)
        local drag = state.dragging
        if not drag then return end
        self:SetScript("OnUpdate", nil)
        state.dragging = nil
        if drag.finalX then
            ForeverQuestAdvisorDB = ForeverQuestAdvisorDB or {}
            ForeverQuestAdvisorDB.minimapOffset = {drag.finalX, drag.finalY}
        end
    end
    grip:SetScript("OnDragStop", stopDrag)
    grip:SetScript("OnHide", stopDrag)
    local atlas = tool(tools, "INV_Misc_Map_01", "Карта", function() addon.OpenCurrentMap() end)
    atlas:SetPoint("LEFT", grip, "RIGHT", 3, 0)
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
        if state.enabled and not state.maskQueued then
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
        updateLayout(minimap)
        refreshCalendar()
    elseif state.enabled then
        restoreLayout()
        if state.baseMask ~= SQUARE_MASK then setMask(minimap, state.baseMask) end
        if GetMinimapShape == squareShape then GetMinimapShape = state.previousShape end
        if decoration and state.borderAlpha then decoration:SetAlpha(state.borderAlpha) end
    end
    state.enabled = enabled
    state.trim:SetShown(enabled and not (ForeverQuestAdvisorDB and ForeverQuestAdvisorDB.hideMinimapTrim))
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
