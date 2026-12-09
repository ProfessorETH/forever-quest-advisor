local addonName, addon = ...
local L = addon.L
local atlas
local assets = "Interface\\AddOns\\" .. addonName .. "\\"
local localMapTextures = "Interface\\AddOns\\ForeverQuestAdvisorHD\\Textures\\"
local PAGE_SIZE = 6
local MAP_WIDTH, MIN_MAP_HEIGHT, MAX_MAP_HEIGHT = 638, 354, 465
local TURN = 2 * math.pi
local bronze = {0.52, 0.35, 0.19, 1}
local leather = {0.11, 0.074, 0.049, 1}
local gold = {0.98, 0.80, 0.49}
local charts = {
    [2548] = {
        layer = {layerWidth = 2048, layerHeight = 1365, tileWidth = 2048, tileHeight = 2048},
        tiles = {assets .. "RivergladesChart.png"},
        labels = {
            {id = 1418, x = 30, y = 11, region = true}, -- Badlands
            {id = 1428, x = 12, y = 49, region = true}, -- Burning Steppes
            {id = 1433, x = 21, y = 88, region = true}, -- Redridge Mountains
            {id = 16685, x = 29, y = 50},
            {id = 16726, x = 66, y = 10},
            {id = 16731, x = 82, y = 31},
            {id = 16743, x = 60, y = 44},
            {id = 16727, x = 80, y = 48},
            {id = 16723, x = 46, y = 65},
            {id = 16725, x = 56, y = 84},
            {id = 16724, x = 67, y = 92},
            {id = 16737, x = 26, y = 73},
        },
    },
}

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

function addon.CreateParchment(parent)
    fill(parent, "BACKGROUND", {0.91, 0.81, 0.62, 1})
    local texture = parent:CreateTexture(nil, "BACKGROUND", nil, 1)
    texture:SetAllPoints()
    texture:SetTexture(assets .. "AtlasParchment.tga")
    local function fitPaper(frame)
        local width, height = frame:GetWidth(), frame:GetHeight()
        if width <= 0 or height <= 0 then return end
        local x = (1 - math.min(1, width / height)) / 2
        local y = (1 - math.min(1, height / width)) / 2
        texture:SetTexCoord(x, 1 - x, y, 1 - y)
    end
    parent:HookScript("OnSizeChanged", fitPaper)
    fitPaper(parent)
    return texture
end

local function caption(parent, font, width)
    local text = parent:CreateFontString(nil, "OVERLAY", font)
    text:SetWidth(width)
    text:SetJustifyH("LEFT")
    text:SetTextColor(unpack(gold))
    return text
end

local function darkText(text)
    text:SetTextColor(0.24, 0.13, 0.06)
    text:SetShadowOffset(0, 0)
end

function addon.CreateQuestReader(parent, width, height)
    local viewport = CreateFrame("ScrollFrame", nil, parent)
    viewport:SetSize(width, height)
    viewport:EnableMouseWheel(true)
    local page = CreateFrame("Frame", nil, viewport)
    page:SetSize(width, height)
    viewport:SetScrollChild(page)
    local text = caption(page, "GameFontHighlight", width - 12)
    text:SetPoint("TOPLEFT")
    text:SetSpacing(5)
    darkText(text)
    local hint = caption(parent, "GameFontHighlightSmall", 13)
    hint:SetPoint("RIGHT", viewport, "RIGHT", 3, 0)
    hint:SetText("↕")
    darkText(hint)
    viewport:SetScript("OnMouseWheel", function(self, delta)
        local maximum = math.max(0, page:GetHeight() - self:GetHeight())
        self:SetVerticalScroll(math.max(0, math.min(maximum, self:GetVerticalScroll() - delta * 28)))
    end)
    viewport.SetStory = function(self, story)
        story = story or ""
        if self.story ~= story then
            self.story = story
            text:SetText((story:gsub(" ", " "):gsub(" ", " "):gsub("​", "")))
            self:SetVerticalScroll(0)
        end
        local textHeight = math.ceil(text:GetStringHeight()) + 4
        page:SetHeight(math.max(height, textHeight))
        hint:SetShown(textHeight > height)
    end
    viewport:SetScript("OnShow", function(self) self:SetStory(self.story) end)
    return viewport
end

local function button(parent, width, action, onPaper)
    local control = CreateFrame("Button", nil, parent)
    control:SetSize(width, 25)
    fill(control, "BACKGROUND", onPaper and {0.42, 0.25, 0.10, 0.14} or {0.24, 0.15, 0.082, 1})
    fill(control, "HIGHLIGHT", {0.53, 0.31, 0.12, 0.24})
    control.text = caption(control, onPaper and "GameFontHighlight" or "GameFontHighlightSmall", width - 8)
    control.text:SetPoint("CENTER")
    control.text:SetJustifyH("CENTER")
    control.text:SetWordWrap(false)
    if onPaper then darkText(control.text) end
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

local function setMapTile(texture, file)
    if type(file) == "string" then
        texture:SetTexture(file, nil, nil, "LINEAR")
    elseif ForeverQuestAdvisorHD and ForeverQuestAdvisorHD[file] then
        texture:SetTexture(localMapTextures .. file .. ".png", nil, nil, "LINEAR")
    else
        texture:SetTexture(file, nil, nil, "TRILINEAR")
    end
end

local function tileTexture(pool, index, layer, sublevel)
    local texture = pool[index]
    if not texture then
        texture = atlas.art:CreateTexture(nil, layer)
        texture:SetSnapToPixelGrid(false)
        texture:SetTexelSnappingBias(0)
        pool[index] = texture
    end
    texture:SetDrawLayer(layer, sublevel or 0)
    return texture
end

local function placeTile(texture, scale, x, y, width, height, fileWidth, fileHeight)
    texture:SetPoint("TOPLEFT", atlas.art, "TOPLEFT", x * scale, -y * scale)
    texture:SetSize(width * scale, height * scale)
    texture:SetTexCoord(0, width / fileWidth, 0, height / fileHeight)
end

local function paddedSize(size)
    local padded = 16
    while padded < size do padded = padded * 2 end
    return padded
end

local function loadExploration()
    local pieces = {}
    local layer = atlas.layer
    local getExplored = C_MapExplorationInfo and C_MapExplorationInfo.GetExploredMapTextures
    if layer and getExplored and not atlas.chart then
        for _, area in ipairs(getExplored(atlas.mapID) or {}) do
            if not area.isShownByMouseOver and area.fileDataIDs and area.textureWidth > 0 and area.textureHeight > 0 then
                local columns = math.ceil(area.textureWidth / layer.tileWidth)
                for i, file in ipairs(area.fileDataIDs) do
                    local x = ((i - 1) % columns) * layer.tileWidth
                    local y = math.floor((i - 1) / columns) * layer.tileHeight
                    local width = math.min(layer.tileWidth, area.textureWidth - x)
                    local height = math.min(layer.tileHeight, area.textureHeight - y)
                    if width > 0 and height > 0 then
                        local texture = tileTexture(atlas.explored, #pieces + 1, "ARTWORK", area.isDrawOnTopLayer and 1 or 0)
                        setMapTile(texture, file)
                        texture:Show()
                        pieces[#pieces + 1] = {
                            x = area.offsetX + x, y = area.offsetY + y, width = width, height = height,
                            fileWidth = paddedSize(width), fileHeight = paddedSize(height),
                        }
                    end
                end
            end
        end
    end
    for i = #pieces + 1, #atlas.explored do atlas.explored[i]:Hide() end
    atlas.exploredPieces = pieces
end

local function updateMapArt()
    local selected = atlas.layers[1]
    for i = 2, #atlas.layers do
        local candidate = atlas.layers[i]
        if atlas.zoom >= (candidate.layer.minScale or math.huge) then selected = candidate end
    end
    local layer = selected and selected.layer
    if layer == atlas.layer then return end
    atlas.layer, atlas.tileCount = layer, 0
    if layer then
        local total = math.ceil(layer.layerWidth / layer.tileWidth) * math.ceil(layer.layerHeight / layer.tileHeight)
        atlas.tileCount = math.min(total, #selected.tiles)
        for i = 1, atlas.tileCount do
            local tile = tileTexture(atlas.tiles, i, "BACKGROUND")
            setMapTile(tile, selected.tiles[i])
            tile:Show()
        end
    end
    for i = atlas.tileCount + 1, #atlas.tiles do atlas.tiles[i]:Hide() end
    loadExploration()
end

local function updateChartLabels()
    local labels = atlas.chart and atlas.chart.labels or {}
    for i, spot in ipairs(labels) do
        local label = atlas.chartLabels[i]
        if not label then
            label = atlas.art:CreateFontString(nil, "OVERLAY")
            label:SetWidth(134)
            label:SetMaxLines(2)
            label:SetJustifyH("CENTER")
            label:SetJustifyV("MIDDLE")
            label:SetShadowColor(0.10, 0.075, 0.045, 0.95)
            label:SetShadowOffset(1, -1)
            atlas.chartLabels[i] = label
        end
        label:SetFontObject(spot.region and "GameFontNormalSmall" or "GameFontHighlight")
        local font, size = label:GetFont()
        if font then label:SetFont(font, size, "OUTLINE") end
        local map = spot.region and C_Map.GetMapInfo(spot.id)
        local name = spot.region and map and map.name
        if not spot.region and C_Map.GetAreaInfo then name = C_Map.GetAreaInfo(spot.id) end
        local color = spot.region and {0.91, 0.84, 0.66} or {1, 0.96, 0.82}
        label:SetTextColor(unpack(color))
        label:SetText(name or "")
        label:SetShown(name ~= nil)
    end
    for i = #labels + 1, #atlas.chartLabels do atlas.chartLabels[i]:Hide() end
end

local function drawGeometry()
    if not atlas.layer then return end
    local canvasWidth, canvasHeight = atlas.canvas:GetWidth(), atlas.canvas:GetHeight()
    local scale = math.min(canvasWidth / atlas.layer.layerWidth, canvasHeight / atlas.layer.layerHeight) * atlas.zoom
    local width, height = atlas.layer.layerWidth * scale, atlas.layer.layerHeight * scale
    local maxX, maxY = math.max(0, (width - canvasWidth) / 2), math.max(0, (height - canvasHeight) / 2)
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
        placeTile(texture, scale, x, y, actualWidth, actualHeight, tileWidth, tileHeight)
    end
    for i, piece in ipairs(atlas.exploredPieces) do
        placeTile(atlas.explored[i], scale, piece.x, piece.y, piece.width, piece.height, piece.fileWidth, piece.fileHeight)
    end
    if atlas.chart then
        for i, spot in ipairs(atlas.chart.labels) do
            place(atlas.chartLabels[i], spot.x / 100, spot.y / 100)
        end
    end
    for _, pin in ipairs(atlas.pins) do
        if pin.row then place(pin, pin.row.spot.x / 100, pin.row.spot.y / 100) end
    end
    if atlas.player.x then place(atlas.player, atlas.player.x, atlas.player.y) end
    if atlas.waypoint.x then place(atlas.waypoint, atlas.waypoint.x, atlas.waypoint.y) end
end

local function updatePlayer(delta)
    local marker = atlas.player
    local position = C_Map.GetPlayerMapPosition(atlas.mapID, "player")
    local x, y = coordinates(position)
    atlas.playerX, atlas.playerY = x, y
    local visible = atlas.layer ~= nil and type(x) == "number" and type(y) == "number"
        and x >= 0 and x <= 1 and y >= 0 and y <= 1
    marker:SetShown(visible)
    if not visible then
        marker.x, marker.y, marker.facing = nil, nil, nil
        return
    end
    local fraction = delta and 1 - math.exp(-delta * 32) or 1
    if marker.x and math.abs(x - marker.x) + math.abs(y - marker.y) < 0.08 then
        if math.abs(x - marker.x) > 0.00005 then x = marker.x + (x - marker.x) * fraction end
        if math.abs(y - marker.y) > 0.00005 then y = marker.y + (y - marker.y) * fraction end
    end
    if x ~= marker.x or y ~= marker.y then
        marker.x, marker.y = x, y
        place(marker, x, y)
    end
    local facing = GetPlayerFacing and known(GetPlayerFacing())
    if type(facing) == "number" then
        if marker.facing then
            local difference = (facing - marker.facing + math.pi) % TURN - math.pi
            if math.abs(difference) > 0.003 then facing = (marker.facing + difference * fraction) % TURN end
        end
        if facing ~= marker.facing then
            marker.facing = facing
            marker.arrow:SetRotation(facing)
        end
    end
end

local function updatePositionText()
    local waypoint = C_Map.GetUserWaypoint and C_Map.GetUserWaypoint()
    local point = waypoint and waypoint.uiMapID == atlas.mapID and waypoint.position
    local wx, wy = coordinates(point)
    atlas.waypoint:SetShown(atlas.layer ~= nil and wx ~= nil and wy ~= nil)
    if atlas.waypoint:IsShown() then
        if wx ~= atlas.waypoint.x or wy ~= atlas.waypoint.y then place(atlas.waypoint, wx, wy) end
        atlas.waypoint.x, atlas.waypoint.y = wx, wy
    else
        atlas.waypoint.x, atlas.waypoint.y = nil, nil
    end
    local x, y = atlas.playerX, atlas.playerY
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
            control.mark:SetTextColor(r * 0.49, g * 0.43, b * 0.36)
            control.text:SetText(atlas.showZones and row.name or row.title)
            control.summary:SetText(atlas.showZones and "" or atlas.actions.describe(row):match("^[^\n]+"))
            control.active:SetShown(not atlas.showZones and atlas.selected and atlas.selected.id == row.id)
        end
    end
    local row = not atlas.showZones and atlas.selected
    atlas.route:SetShown(not not row)
    if row then
        atlas.detail.title:SetText(row.title)
        atlas.detail.goal:SetText(atlas.actions.describe(row))
        atlas.detail.story:SetStory(atlas.actions.story and atlas.actions.story(row) or "")
        atlas.detail.reward:SetText(atlas.actions.rewards(row))
    else
        atlas.detail.title:SetText(L(atlas.showZones and "Выбери область" or "Выбери задание"))
        atlas.detail.goal:SetText("")
        atlas.detail.story:SetStory("")
        atlas.detail.reward:SetText("")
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
    for _, pin in ipairs(atlas.pins) do
        if pin.row then pin:SetAlpha(pin.row.id == row.id and 1 or 0.88) end
    end
end

local function drawPins()
    for i, row in ipairs(atlas.quests) do
        local pin = atlas.pins[i]
        if not pin then
            pin = CreateFrame("Button", nil, atlas.art)
            pin:SetSize(28, 28)
            pin:RegisterForClicks("LeftButtonUp", "RightButtonUp")
            local badge = pin:CreateTexture(nil, "BACKGROUND")
            badge:SetAllPoints()
            badge:SetTexture(assets .. "AtlasBadge.tga")
            pin.badge = badge
            pin.mark = caption(pin, "GameFontNormalLarge", 20)
            pin.mark:SetPoint("CENTER")
            pin.mark:SetJustifyH("CENTER")
            pin:SetScript("OnClick", function(self, mouse) selectQuest(self.row, mouse == "RightButton") end)
            pin:SetScript("OnEnter", function(self)
                self:SetAlpha(1)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetText(self.row.title)
                GameTooltip:AddLine(L("ПКМ — маршрут"), 0.87, 0.76, 0.57)
                GameTooltip:Show()
            end)
            pin:SetScript("OnLeave", function(self)
                self:SetAlpha(atlas.selected == self.row and 1 or 0.88)
                GameTooltip_Hide()
            end)
            atlas.pins[i] = pin
        end
        pin.row = row
        local mark, r, g, b = questMark(row)
        pin.mark:SetText(mark)
        pin.mark:SetTextColor(r, g, b)
        pin.badge:SetVertexColor(row.active and not row.ready and 0.67 or 1, 0.97, row.active and not row.ready and 1 or 0.84)
        pin:SetAlpha(atlas.selected == row and 1 or 0.88)
        pin:SetShown(atlas.layer ~= nil)
    end
    for i = #atlas.quests + 1, #atlas.pins do
        atlas.pins[i].row = nil
        atlas.pins[i]:Hide()
    end
end

local function sizeAtlas(layer)
    local ratio = layer and layer.layerHeight / layer.layerWidth or 0.66
    local mapHeight = math.floor(math.max(MIN_MAP_HEIGHT, math.min(MAX_MAP_HEIGHT, MAP_WIDTH * ratio)))
    local width, height = MAP_WIDTH + 270, mapHeight + 206
    local scale = math.min(1, (UIParent:GetWidth() - 30) / width, (UIParent:GetHeight() - 30) / height)
    atlas:SetScale(scale)
    atlas:SetSize(width, height)
    atlas.canvas:SetSize(MAP_WIDTH, mapHeight)
    local offset = ForeverQuestAdvisorDB and ForeverQuestAdvisorDB.atlasOffset
    atlas:ClearAllPoints()
    atlas:SetPoint("CENTER", UIParent, "CENTER", offset and offset[1] / scale or 0, offset and offset[2] / scale or 0)
end

local function setMap(mapID, requested)
    local info = C_Map.GetMapInfo(mapID)
    if not info then return false end
    local changed = atlas.mapID ~= mapID
    atlas.mapID, atlas.parent = mapID, info.parentMapID
    atlas.page = 1
    if changed then
        atlas.zoom, atlas.panX, atlas.panY = 1, 0, 0
        atlas.player.x, atlas.player.y, atlas.player.facing = nil, nil, nil
    end
    atlas.zone:SetText(info.name)
    atlas.up:SetEnabled((atlas.parent or 0) > 0)
    atlas.zones = C_Map.GetMapChildrenInfo(mapID) or {}
    table.sort(atlas.zones, function(a, b) return a.name < b.name end)
    atlas.chart = charts[mapID]
    atlas.layers = atlas.chart and {atlas.chart} or {}
    if not atlas.chart then
        for i, layer in ipairs(C_Map.GetMapArtLayers(mapID) or {}) do
            local ids = C_Map.GetMapArtLayerTextures(mapID, i)
            if ids and #ids > 0 and layer.tileWidth > 0 and layer.tileHeight > 0
                and layer.layerWidth > 0 and layer.layerHeight > 0 then
                atlas.layers[#atlas.layers + 1] = {layer = layer, tiles = ids}
            end
        end
    end
    local base = atlas.layers[1]
    sizeAtlas(base and base.layer)
    atlas.layer = nil
    updateMapArt()
    if not atlas.layer then
        for _, tile in ipairs(atlas.tiles) do tile:Hide() end
        loadExploration()
    end
    atlas.noArt:SetShown(not atlas.layer)
    atlas.quests = atlas.actions.quests(mapID, requested)
    atlas.selected = requested or atlas.quests[1]
    if requested then
        for _, row in ipairs(atlas.quests) do
            if row.id == requested.id then atlas.selected = row; break end
        end
    end
    drawPins()
    updateChartLabels()
    drawGeometry()
    updatePlayer()
    updatePositionText()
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
    fill(canvas, "BACKGROUND", {0.15, 0.10, 0.06, 1})
    window.art = CreateFrame("Frame", nil, canvas)
    window.art:SetPoint("CENTER")
    window.tiles, window.pins, window.explored = {}, {}, {}
    window.chartLabels = {}
    window.player = CreateFrame("Frame", nil, window.art)
    window.player:SetFrameLevel(window.art:GetFrameLevel() + 10)
    window.player:SetSize(29, 29)
    local playerBadge = window.player:CreateTexture(nil, "BACKGROUND")
    playerBadge:SetAllPoints()
    playerBadge:SetTexture(assets .. "AtlasBadge.tga")
    playerBadge:SetVertexColor(0.48, 0.82, 1)
    window.player.arrow = window.player:CreateTexture(nil, "ARTWORK")
    window.player.arrow:SetSize(25, 25)
    window.player.arrow:SetPoint("CENTER")
    window.player.arrow:SetTexture(assets .. "AtlasPlayer.tga")
    window.waypoint = CreateFrame("Frame", nil, window.art)
    window.waypoint:SetFrameLevel(window.art:GetFrameLevel() + 5)
    window.waypoint:SetSize(22, 22)
    local waypointBadge = window.waypoint:CreateTexture(nil, "BACKGROUND")
    waypointBadge:SetAllPoints()
    waypointBadge:SetTexture(assets .. "AtlasBadge.tga")
    waypointBadge:SetVertexColor(1, 0.82, 0.50)
    local waypointMark = caption(window.waypoint, "GameFontHighlight", 20)
    waypointMark:SetPoint("CENTER")
    waypointMark:SetJustifyH("CENTER")
    waypointMark:SetText("◆")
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
        updateMapArt()
        drawGeometry()
    end)
    window.coords = caption(window, "GameFontHighlightSmall", 155)
    window.coords:SetPoint("BOTTOMLEFT", 14, 9)

    local side = CreateFrame("Frame", nil, window)
    side:SetWidth(235)
    side:SetPoint("TOPLEFT", canvas, "TOPRIGHT", 9, 0)
    side:SetPoint("BOTTOMRIGHT", canvas, "BOTTOMRIGHT", 244, 0)
    addon.CreateParchment(side)
    window.questTab = button(side, 111, function() window.showZones, window.page = false, 1; drawList() end)
    window.questTab:SetPoint("TOPLEFT", 5, -5)
    window.zoneTab = button(side, 107, function() window.showZones, window.page = true, 1; drawList() end)
    window.zoneTab:SetPoint("LEFT", window.questTab, "RIGHT", 5, 0)
    window.empty = caption(side, "GameFontHighlightSmall", 219)
    window.empty:SetPoint("TOPLEFT", 10, -43)
    darkText(window.empty)
    window.rows = {}
    for i = 1, PAGE_SIZE do
        local control = button(side, 225, function(self, mouse)
            if window.showZones then
                window.showZones = false
                setMap(self.row.mapID)
            else
                selectQuest(self.row, mouse == "RightButton")
            end
        end, true)
        control:SetPoint("TOPLEFT", 5, -36 - (i - 1) * 44)
        control:SetHeight(42)
        control:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        control.text:ClearAllPoints()
        control.text:SetPoint("TOPLEFT", 24, -4)
        control.text:SetWidth(196)
        control.text:SetJustifyH("LEFT")
        control.text:SetWordWrap(true)
        control.text:SetMaxLines(2)
        control.mark = caption(control, "GameFontNormal", 15)
        control.mark:SetPoint("LEFT", 7, 0)
        control.summary = caption(control, "GameFontHighlightSmall", 194)
        control.summary:SetPoint("BOTTOMLEFT", 24, 4)
        control.summary:SetWordWrap(false)
        darkText(control.summary)
        control.active = fill(control, "BORDER", {0.68, 0.48, 0.19, 0.23})
        window.rows[i] = control
    end
    window.previous = button(side, 25, function() window.page = window.page - 1; drawList() end)
    window.previous.text:SetText("‹")
    window.previous:SetPoint("BOTTOMLEFT", 5, 6)
    window.next = button(side, 25, function() window.page = window.page + 1; drawList() end)
    window.next.text:SetText("›")
    window.next:SetPoint("LEFT", window.previous, "RIGHT", 60, 0)
    window.range = caption(side, "GameFontHighlightSmall", 58)
    window.range:SetPoint("LEFT", window.previous, "RIGHT", 3, 0)
    window.range:SetJustifyH("CENTER")
    darkText(window.range)
    window.detail = CreateFrame("Frame", nil, window)
    window.detail:SetPoint("TOPLEFT", canvas, "BOTTOMLEFT", 0, -8)
    window.detail:SetPoint("TOPRIGHT", side, "BOTTOMRIGHT", 0, -8)
    window.detail:SetHeight(130)
    addon.CreateParchment(window.detail)
    window.detail.title = caption(window.detail, "GameFontNormalLarge", 507)
    window.detail.title:SetPoint("TOPLEFT", 12, -9)
    window.detail.title:SetMaxLines(2)
    window.detail.story = addon.CreateQuestReader(window.detail, 494, 74)
    window.detail.story:SetPoint("TOPLEFT", window.detail.title, "BOTTOMLEFT", 0, -6)
    window.detail.goal = caption(window.detail, "GameFontHighlight", 225)
    window.detail.goal:SetPoint("TOPRIGHT", -12, -11)
    window.detail.goal:SetMaxLines(3)
    window.detail.reward = caption(window.detail, "GameFontHighlight", 225)
    window.detail.reward:SetPoint("BOTTOMRIGHT", -12, 40)
    for _, text in ipairs({window.detail.title, window.detail.goal, window.detail.reward}) do
        darkText(text)
    end
    window.route = button(window.detail, 157, function() selectQuest(window.selected, true) end)
    window.route:SetPoint("BOTTOMRIGHT", -12, 7)
    local elapsed = 0
    window:SetScript("OnUpdate", function(self, delta)
        updatePlayer(delta)
        if self.dragX then
            if not IsMouseButtonDown("LeftButton") then self.dragX = nil
            else
                local x, y = GetCursorPosition()
                local scale = canvas:GetEffectiveScale()
                self.panX, self.panY = self.panX + (x - self.dragX) / scale, self.panY + (y - self.dragY) / scale
                self.dragX, self.dragY = x, y
                drawGeometry()
            end
        end
        elapsed = elapsed + delta
        if elapsed >= 0.12 then elapsed = 0; updatePositionText() end
    end)
    window:SetScript("OnHide", function(self) self.dragX = nil end)
    if C_MapExplorationInfo and C_MapExplorationInfo.GetExploredMapTextures then
        window:RegisterEvent("MAP_EXPLORATION_UPDATED")
        window:SetScript("OnEvent", function(self)
            if self:IsShown() and not self.chart then
                loadExploration()
                drawGeometry()
            end
        end)
    end
    tinsert(UISpecialFrames, window:GetName())
    window:Hide()
end

function addon.OpenAtlas(mapID, row, actions)
    if InCombatLockdown() or not (mapID and C_Map.GetMapArtLayers and C_Map.GetMapArtLayerTextures
        and C_Map.GetMapChildrenInfo) then return false end
    if not atlas then createAtlas() end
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
