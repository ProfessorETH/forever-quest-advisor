local _, addon = ...
local L = addon.L
local atlas
local PAGE_SIZE = 8
local bronze = {0.52, 0.35, 0.19, 1}
local leather = {0.11, 0.074, 0.049, 1}
local ink = {0.055, 0.038, 0.027, 1}
local gold = {0.98, 0.80, 0.49}

local function known(value)
    if not issecretvalue or not issecretvalue(value) then return value end
end

local function coordinates(point)
    if not point then return end
    local x, y = known(point.x), known(point.y)
    if type(x) == "number" and type(y) == "number" then return x, y end
    if type(point.GetXY) == "function" then
        x, y = point:GetXY()
        return known(x), known(y)
    end
end

local function fill(parent, layer, color)
    local texture = parent:CreateTexture(nil, layer)
    texture:SetAllPoints()
    texture:SetColorTexture(unpack(color))
    return texture
end

local function caption(parent, font, width)
    local text = parent:CreateFontString(nil, "OVERLAY", font)
    text:SetWidth(width)
    text:SetJustifyH("LEFT")
    text:SetTextColor(unpack(gold))
    return text
end

local function button(parent, width, action)
    local control = CreateFrame("Button", nil, parent)
    control:SetSize(width, 25)
    fill(control, "BACKGROUND", {0.24, 0.15, 0.082, 1})
    fill(control, "HIGHLIGHT", {0.79, 0.56, 0.26, 0.23})
    control.text = caption(control, "GameFontHighlightSmall", width - 8)
    control.text:SetPoint("CENTER")
    control.text:SetJustifyH("CENTER")
    control.text:SetWordWrap(false)
    control:SetScript("OnClick", action)
    control:SetScript("OnEnable", function(self) self:SetAlpha(1) end)
    control:SetScript("OnDisable", function(self) self:SetAlpha(0.35) end)
    return control
end

local function questMark(row)
    if row.ready then return "?", 1, 0.82, 0.24 end
    if row.active then return "•", 0.42, 0.91, 0.76 end
    return "!", 1, 0.67, 0.25
end

local function place(marker, x, y)
    marker:ClearAllPoints()
    marker:SetPoint("CENTER", atlas.art, "TOPLEFT", atlas.art:GetWidth() * x, -atlas.art:GetHeight() * y)
end

local function drawGeometry()
    if not atlas.layer then return end
    local side = atlas.canvas:GetWidth()
    local scale = side / math.max(atlas.layer.layerWidth, atlas.layer.layerHeight) * atlas.zoom
    local width, height = atlas.layer.layerWidth * scale, atlas.layer.layerHeight * scale
    local maxX, maxY = math.max(0, (width - side) / 2), math.max(0, (height - side) / 2)
    atlas.panX = math.max(-maxX, math.min(maxX, atlas.panX))
    atlas.panY = math.max(-maxY, math.min(maxY, atlas.panY))
    atlas.art:SetSize(width, height)
    atlas.art:SetPoint("CENTER", atlas.panX, atlas.panY)
    local tileWidth, tileHeight = atlas.layer.tileWidth, atlas.layer.tileHeight
    local columns = math.ceil(atlas.layer.layerWidth / tileWidth)
    for i, texture in ipairs(atlas.tiles) do
        if i > atlas.tileCount then break end
        local x, y = ((i - 1) % columns) * tileWidth, math.floor((i - 1) / columns) * tileHeight
        local actualWidth = math.min(tileWidth, atlas.layer.layerWidth - x)
        local actualHeight = math.min(tileHeight, atlas.layer.layerHeight - y)
        texture:SetPoint("TOPLEFT", atlas.art, "TOPLEFT", x * scale, -y * scale)
        texture:SetSize(actualWidth * scale, actualHeight * scale)
        texture:SetTexCoord(0, actualWidth / tileWidth, 0, actualHeight / tileHeight)
    end
    for _, pin in ipairs(atlas.pins) do
        if pin.row then place(pin, pin.row.spot.x / 100, pin.row.spot.y / 100) end
    end
end

local function updatePosition()
    local position = C_Map.GetPlayerMapPosition(atlas.mapID, "player")
    local x, y = coordinates(position)
    atlas.player:SetShown(atlas.layer ~= nil and x ~= nil and y ~= nil)
    if atlas.player:IsShown() then place(atlas.player, x, y) end
    local waypoint = C_Map.GetUserWaypoint and C_Map.GetUserWaypoint()
    local point = waypoint and waypoint.uiMapID == atlas.mapID and waypoint.position
    local wx, wy = coordinates(point)
    atlas.waypoint:SetShown(atlas.layer ~= nil and wx ~= nil and wy ~= nil)
    if atlas.waypoint:IsShown() then place(atlas.waypoint, wx, wy) end
    local here = x and y and (L("Ты") .. (" %.1f / %.1f"):format(x * 100, y * 100)) or ""
    atlas.coords:SetText(here)
end

local function drawList()
    local rows = atlas.showZones and atlas.zones or atlas.quests
    local pages = math.max(1, math.ceil(#rows / PAGE_SIZE))
    atlas.page = math.max(1, math.min(atlas.page, pages))
    atlas.range:SetText(("%d / %d"):format(atlas.page, pages))
    atlas.previous:SetEnabled(atlas.page > 1)
    atlas.next:SetEnabled(atlas.page < pages)
    atlas.empty:SetText(#rows == 0 and L(atlas.showZones and "Нет областей на этой карте." or "На этой карте пока нет целей.") or "")
    for i, control in ipairs(atlas.rows) do
        local row = rows[(atlas.page - 1) * PAGE_SIZE + i]
        control.row = row
        control:SetShown(row ~= nil)
        if row then
            local mark, r, g, b = questMark(row)
            control.mark:SetText(atlas.showZones and "›" or mark)
            control.mark:SetTextColor(r, g, b)
            control.text:SetText(atlas.showZones and row.name or row.title)
            control.active:SetShown(not atlas.showZones and atlas.selected and atlas.selected.id == row.id)
        end
    end
    local row = not atlas.showZones and atlas.selected
    atlas.detail:SetShown(not not row)
    atlas.route:SetShown(not not row)
    if row then
        atlas.detail.title:SetText(row.title)
        atlas.detail.goal:SetText(atlas.actions.describe(row))
        atlas.detail.reward:SetText(atlas.actions.rewards(row))
    end
end

local function selectQuest(row, navigate)
    atlas.selected = row
    if navigate then
        atlas:Hide()
        atlas.actions.navigate(row)
        return
    end
    drawList()
end

local function drawPins()
    for i, row in ipairs(atlas.quests) do
        local pin = atlas.pins[i]
        if not pin then
            pin = CreateFrame("Button", nil, atlas.art)
            pin:SetSize(22, 22)
            pin:RegisterForClicks("LeftButtonUp", "RightButtonUp")
            fill(pin, "BACKGROUND", {0.12, 0.073, 0.043, 0.93})
            fill(pin, "HIGHLIGHT", {0.91, 0.68, 0.3, 0.31})
            pin.mark = caption(pin, "GameFontNormalLarge", 20)
            pin.mark:SetPoint("CENTER")
            pin.mark:SetJustifyH("CENTER")
            pin:SetScript("OnClick", function(self, mouse) selectQuest(self.row, mouse == "RightButton") end)
            pin:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetText(self.row.title)
                GameTooltip:AddLine(L("ПКМ — маршрут"), 0.87, 0.76, 0.57)
                GameTooltip:Show()
            end)
            pin:SetScript("OnLeave", GameTooltip_Hide)
            atlas.pins[i] = pin
        end
        pin.row = row
        local mark, r, g, b = questMark(row)
        pin.mark:SetText(mark)
        pin.mark:SetTextColor(r, g, b)
        pin:SetShown(atlas.layer ~= nil)
    end
    for i = #atlas.quests + 1, #atlas.pins do
        atlas.pins[i].row = nil
        atlas.pins[i]:Hide()
    end
end

local function setMap(mapID, requested)
    local info = C_Map.GetMapInfo(mapID)
    if not info then return false end
    local changed = atlas.mapID ~= mapID
    atlas.mapID, atlas.parent = mapID, info.parentMapID
    atlas.page = 1
    if changed then atlas.zoom, atlas.panX, atlas.panY = 1, 0, 0 end
    atlas.zone:SetText(info.name)
    atlas.up:SetEnabled((atlas.parent or 0) > 0)
    atlas.zones = C_Map.GetMapChildrenInfo(mapID) or {}
    table.sort(atlas.zones, function(a, b) return a.name < b.name end)
    local index, tiles
    for i, layer in ipairs(C_Map.GetMapArtLayers(mapID) or {}) do
        local ids = C_Map.GetMapArtLayerTextures(mapID, i)
        if ids and #ids > 0 and layer.tileWidth > 0 and layer.tileHeight > 0
            and layer.layerWidth > 0 and layer.layerHeight > 0 then
            index, tiles = layer, ids
            break
        end
    end
    atlas.layer, atlas.tileCount = index, 0
    if index then
        local total = math.ceil(index.layerWidth / index.tileWidth) * math.ceil(index.layerHeight / index.tileHeight)
        atlas.tileCount = math.min(total, #tiles)
        for i = 1, atlas.tileCount do
            local tile = atlas.tiles[i]
            if not tile then
                tile = atlas.art:CreateTexture(nil, "BACKGROUND")
                tile:SetSnapToPixelGrid(false)
                tile:SetTexelSnappingBias(0)
                atlas.tiles[i] = tile
            end
            tile:SetTexture(tiles[i])
            tile:Show()
        end
    end
    for i = atlas.tileCount + 1, #atlas.tiles do atlas.tiles[i]:Hide() end
    atlas.noArt:SetShown(not index)
    atlas.quests = atlas.actions.quests(mapID, requested)
    atlas.selected = requested or atlas.quests[1]
    if requested then
        for _, row in ipairs(atlas.quests) do
            if row.id == requested.id then atlas.selected = row; break end
        end
    end
    drawPins()
    drawGeometry()
    updatePosition()
    drawList()
    return true
end

local function createAtlas()
    local window = CreateFrame("Frame", "ForeverQuestAdvisorAtlas", UIParent)
    atlas = window
    window:SetPoint("CENTER")
    window:SetFrameStrata("FULLSCREEN_DIALOG")
    window:SetClampedToScreen(true)
    window:EnableMouse(true)
    window:SetMovable(true)
    fill(window, "BACKGROUND", bronze)
    local inset = window:CreateTexture(nil, "BORDER")
    inset:SetPoint("TOPLEFT", 2, -2)
    inset:SetPoint("BOTTOMRIGHT", -2, 2)
    inset:SetColorTexture(unpack(leather))

    local header = CreateFrame("Frame", nil, window)
    header:SetPoint("TOPLEFT", 12, -8)
    header:SetPoint("TOPRIGHT", -12, -8)
    header:SetHeight(31)
    header:EnableMouse(true)
    header:RegisterForDrag("LeftButton")
    header:SetScript("OnDragStart", function() window:StartMoving() end)
    header:SetScript("OnDragStop", function()
        window:StopMovingOrSizing()
        local x, y = window:GetCenter()
        local parentX, parentY = UIParent:GetCenter()
        if not (x and y and parentX and parentY) then return end
        local scale = window:GetEffectiveScale() / UIParent:GetEffectiveScale()
        ForeverQuestAdvisorDB = ForeverQuestAdvisorDB or {}
        ForeverQuestAdvisorDB.atlasOffset = {x * scale - parentX, y * scale - parentY}
    end)
    local close = button(header, 26, function() window:Hide() end)
    close.text:SetText("×")
    close:SetPoint("RIGHT")
    window.gameMap = button(header, 134, function()
        window:Hide()
        window.actions.gameMap(window.selected or {}, window.mapID)
    end)
    window.gameMap:SetPoint("RIGHT", close, "LEFT", -7, 0)
    window.here = button(header, 99, function()
        local current = C_Map.GetBestMapForUnit("player")
        if current then setMap(current) end
    end)
    window.here:SetPoint("RIGHT", window.gameMap, "LEFT", -7, 0)
    window.up = button(header, 28, function()
        window.showZones = true
        setMap(window.parent)
    end)
    window.up.text:SetText("‹")
    window.up:SetPoint("LEFT")
    window.zone = caption(header, "GameFontNormalLarge", 285)
    window.zone:SetPoint("LEFT", window.up, "RIGHT", 10, 0)
    window.zone:SetWordWrap(false)

    local canvas = CreateFrame("Frame", nil, window)
    window.canvas = canvas
    canvas:SetPoint("TOPLEFT", 13, -45)
    canvas:SetClipsChildren(true)
    canvas:EnableMouse(true)
    canvas:EnableMouseWheel(true)
    fill(canvas, "BACKGROUND", ink)
    window.art = CreateFrame("Frame", nil, canvas)
    window.art:SetPoint("CENTER")
    window.tiles, window.pins = {}, {}
    window.player = window.art:CreateTexture(nil, "OVERLAY", nil, 7)
    window.player:SetSize(22, 22)
    window.player:SetTexture("Interface\\Minimap\\MinimapArrow")
    window.waypoint = caption(window.art, "GameFontNormalLarge", 30)
    window.waypoint:SetJustifyH("CENTER")
    window.waypoint:SetText("◆")
    window.noArt = caption(canvas, "GameFontNormal", 252)
    window.noArt:SetPoint("CENTER")
    window.noArt:SetJustifyH("CENTER")
    canvas:SetScript("OnMouseDown", function(_, key)
        if key == "LeftButton" then window.dragX, window.dragY = GetCursorPosition() end
    end)
    canvas:SetScript("OnMouseUp", function() window.dragX = nil end)
    canvas:SetScript("OnMouseWheel", function(self, delta)
        if not window.layer then return end
        local zoom = math.max(1, math.min(4, window.zoom * 1.24 ^ delta))
        local ratio = zoom / window.zoom
        local x, y = GetCursorPosition()
        local scale = self:GetEffectiveScale()
        local centerX, centerY = self:GetCenter()
        x, y = x / scale - (centerX or 0), y / scale - (centerY or 0)
        window.panX = x + (window.panX - x) * ratio
        window.panY = y + (window.panY - y) * ratio
        window.zoom = zoom
        drawGeometry()
        updatePosition()
    end)
    window.coords = caption(window, "GameFontHighlightSmall", 155)
    window.coords:SetPoint("BOTTOMLEFT", 14, 9)

    local side = CreateFrame("Frame", nil, window)
    side:SetWidth(244)
    side:SetPoint("TOPLEFT", canvas, "TOPRIGHT", 9, 0)
    side:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -13, 30)
    fill(side, "BACKGROUND", ink)
    window.questTab = button(side, 111, function() window.showZones, window.page = false, 1; drawList() end)
    window.questTab:SetPoint("TOPLEFT", 5, -5)
    window.zoneTab = button(side, 111, function() window.showZones, window.page = true, 1; drawList() end)
    window.zoneTab:SetPoint("LEFT", window.questTab, "RIGHT", 5, 0)
    window.empty = caption(side, "GameFontHighlightSmall", 219)
    window.empty:SetPoint("TOPLEFT", 10, -43)
    window.rows = {}
    for i = 1, PAGE_SIZE do
        local control = button(side, 227, function(self, mouse)
            if window.showZones then
                window.showZones = false
                setMap(self.row.mapID)
            else
                selectQuest(self.row, mouse == "RightButton")
            end
        end)
        control:SetPoint("TOPLEFT", 5, -36 - (i - 1) * 28)
        control:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        control.text:ClearAllPoints()
        control.text:SetPoint("LEFT", 23, 0)
        control.text:SetWidth(196)
        control.text:SetJustifyH("LEFT")
        control.mark = caption(control, "GameFontNormal", 15)
        control.mark:SetPoint("LEFT", 7, 0)
        control.active = fill(control, "BORDER", {0.68, 0.48, 0.19, 0.23})
        window.rows[i] = control
    end
    window.previous = button(side, 25, function() window.page = window.page - 1; drawList() end)
    window.previous.text:SetText("‹")
    window.previous:SetPoint("TOPLEFT", 5, -264)
    window.next = button(side, 25, function() window.page = window.page + 1; drawList() end)
    window.next.text:SetText("›")
    window.next:SetPoint("LEFT", window.previous, "RIGHT", 60, 0)
    window.range = caption(side, "GameFontHighlightSmall", 58)
    window.range:SetPoint("LEFT", window.previous, "RIGHT", 3, 0)
    window.range:SetJustifyH("CENTER")
    window.detail = CreateFrame("Frame", nil, side)
    window.detail:SetPoint("TOPLEFT", 5, -299)
    window.detail:SetPoint("BOTTOMRIGHT", -5, 39)
    local paper = fill(window.detail, "BACKGROUND", {0.80, 0.66, 0.45, 1})
    paper:SetGradient("VERTICAL", CreateColor(0.68, 0.51, 0.32, 1), CreateColor(0.85, 0.72, 0.51, 1))
    window.detail.title = caption(window.detail, "GameFontNormal", 207)
    window.detail.title:SetPoint("TOPLEFT", 9, -8)
    window.detail.title:SetMaxLines(2)
    window.detail.goal = caption(window.detail, "GameFontHighlightSmall", 207)
    window.detail.goal:SetPoint("TOPLEFT", window.detail.title, "BOTTOMLEFT", 0, -9)
    window.detail.goal:SetMaxLines(4)
    window.detail.reward = caption(window.detail, "GameFontHighlightSmall", 207)
    window.detail.reward:SetPoint("BOTTOMLEFT", 9, 8)
    for _, text in ipairs({window.detail.title, window.detail.goal, window.detail.reward}) do
        text:SetTextColor(0.23, 0.12, 0.05)
        text:SetShadowOffset(0, 0)
    end
    window.route = button(side, 157, function() selectQuest(window.selected, true) end)
    window.route:SetPoint("BOTTOM", 0, 8)
    local elapsed = 0
    window:SetScript("OnUpdate", function(self, delta)
        if self.dragX then
            if not IsMouseButtonDown("LeftButton") then self.dragX = nil
            else
                local x, y = GetCursorPosition()
                local scale = canvas:GetEffectiveScale()
                self.panX, self.panY = self.panX + (x - self.dragX) / scale, self.panY + (y - self.dragY) / scale
                self.dragX, self.dragY = x, y
                drawGeometry()
                updatePosition()
            end
        end
        elapsed = elapsed + delta
        if elapsed >= 0.15 then elapsed = 0; updatePosition() end
    end)
    window:SetScript("OnHide", function(self) self.dragX = nil end)
    tinsert(UISpecialFrames, window:GetName())
    window:Hide()
end

function addon.OpenAtlas(mapID, row, actions)
    if InCombatLockdown() or not (mapID and C_Map.GetMapArtLayers and C_Map.GetMapArtLayerTextures
        and C_Map.GetMapChildrenInfo) then return false end
    if not atlas then createAtlas() end
    local side = math.min(740, math.max(475, math.min(UIParent:GetHeight() - 112, UIParent:GetWidth() - 308)))
    local scale = math.min(1, (UIParent:GetWidth() - 30) / (side + 279), (UIParent:GetHeight() - 30) / (side + 76))
    atlas:SetScale(scale)
    atlas:SetSize(side + 279, side + 76)
    atlas.canvas:SetSize(side, side)
    local offset = ForeverQuestAdvisorDB and ForeverQuestAdvisorDB.atlasOffset
    atlas:ClearAllPoints()
    atlas:SetPoint("CENTER", UIParent, "CENTER", offset and offset[1] / scale or 0, offset and offset[2] / scale or 0)
    atlas.actions, atlas.showZones, atlas.page = actions, false, 1
    atlas.here.text:SetText(L("Моя зона"))
    atlas.gameMap.text:SetText(L("Игровая карта"))
    atlas.questTab.text:SetText(L("Задания"))
    atlas.zoneTab.text:SetText(L("Области"))
    atlas.route.text:SetText(L("Поставить метку"))
    atlas.noArt:SetText(L("Карта этой области недоступна."))
    if not setMap(mapID, row) then return false end
    atlas:Show()
    return true
end

function addon.CloseAtlas()
    if not atlas or not atlas:IsShown() then return false end
    atlas:Hide()
    return true
end
