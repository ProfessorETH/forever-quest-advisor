local addonName, addon = ...
local L = addon.L
local atlas
local prime
local setMap
local assets = "Interface\\AddOns\\" .. addonName .. "\\"
local localMapTextures = "Interface\\AddOns\\ForeverQuestAdvisorHD\\Textures\\"
local PAGE_SIZE = 6
local MAX_OBJECTIVE_PINS = 16
local MAP_WIDTH, MIN_MAP_HEIGHT, MAX_MAP_HEIGHT = 638, 354, 465
local TURN = 2 * math.pi
local QUEST_DETAIL_HEIGHT = 148
local questBodyFont = QuestFont and "QuestFont" or "GameFontHighlight"
local questTitleFont = QuestTitleFont and "QuestTitleFont" or "GameFontNormalLarge"
local bronze = {0.52, 0.35, 0.19, 1}
local leather = {0.11, 0.074, 0.049, 1}
local gold = {0.98, 0.80, 0.49}
local inkLine = {0.41, 0.26, 0.12, 0.28}
local teal = {0.19, 0.54, 0.43, 1}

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

function addon.CreateParchment(parent, showEdges)
    fill(parent, "BACKGROUND", {0.91, 0.81, 0.62, 1})
    local texture = parent:CreateTexture(nil, "BACKGROUND", nil, 1)
    texture:SetAllPoints()
    texture:SetTexture(assets .. "AtlasParchment.tga")
    if showEdges then
        texture:SetTexCoord(0, 1, 0, 1)
        return texture
    end
    local function fitPaper(frame)
        local width, height = frame:GetWidth(), frame:GetHeight()
        if width <= 0 or height <= 0 then return end
        local aspect = width / height / 1.5
        local x = (1 - math.min(1, aspect)) / 2
        local y = (1 - math.min(1, 1 / aspect)) / 2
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
    viewport:EnableMouse(true)
    viewport:EnableMouseWheel(true)
    local page = CreateFrame("Frame", nil, viewport)
    page:SetSize(width, height)
    viewport:SetScrollChild(page)
    local text = caption(page, questBodyFont, width - 12)
    text:SetPoint("TOPLEFT")
    text:SetSpacing(5)
    darkText(text)
    local track = parent:CreateTexture(nil, "ARTWORK")
    track:SetSize(3, height)
    track:SetPoint("TOPLEFT", viewport, "TOPRIGHT", 3, 0)
    track:SetColorTexture(0.28, 0.16, 0.07, 0.22)
    local thumb = parent:CreateTexture(nil, "OVERLAY")
    thumb:SetWidth(3)
    thumb:SetColorTexture(0.36, 0.20, 0.09, 0.72)
    local function updateScroll()
        local full = page:GetHeight()
        local scrollable = full > height
        track:SetShown(scrollable)
        thumb:SetShown(scrollable)
        if scrollable then
            local length = math.max(12, height * height / full)
            local offset = (height - length) * viewport:GetVerticalScroll() / (full - height)
            thumb:SetHeight(length)
            thumb:SetPoint("TOPLEFT", track, "TOPLEFT", 0, -offset)
        end
    end
    viewport:SetScript("OnMouseWheel", function(self, delta)
        local maximum = math.max(0, page:GetHeight() - self:GetHeight())
        self:SetVerticalScroll(math.max(0, math.min(maximum, self:GetVerticalScroll() - delta * 28)))
        updateScroll()
    end)
    viewport.SetStory = function(self, story)
        story = story or ""
        if self.story ~= story then
            self.story = story
            local clean = story:gsub("\r\n?", "\n"):gsub("[%z\1-\8\11\12\14-\31\127]", "")
            clean = clean:gsub(" ", " "):gsub(" ", " "):gsub("​", ""):gsub("\194\173", "")
            text:SetText(clean)
            self:SetVerticalScroll(0)
        end
        local textHeight = math.ceil(text:GetStringHeight()) + 4
        page:SetHeight(math.max(height, textHeight))
        updateScroll()
    end
    viewport:SetScript("OnShow", function(self) self:SetStory(self.story) end)
    return viewport
end

local function button(parent, width, action, onPaper)
    local control = CreateFrame("Button", nil, parent)
    control:SetSize(width, 25)
    fill(control, "BACKGROUND", onPaper and {0.42, 0.25, 0.10, 0.11} or {0.22, 0.137, 0.077, 1})
    fill(control, "HIGHLIGHT", {0.62, 0.38, 0.16, 0.26})
    local edge = control:CreateTexture(nil, "BORDER")
    edge:SetPoint("TOPLEFT", 1, 0)
    edge:SetPoint("TOPRIGHT", -1, 0)
    edge:SetHeight(1)
    edge:SetColorTexture(unpack(onPaper and inkLine or {0.64, 0.44, 0.24, 0.65}))
    control.text = caption(control, "GameFontHighlight", width - 8)
    control.text:SetPoint("CENTER")
    control.text:SetJustifyH("CENTER")
    control.text:SetWordWrap(false)
    if onPaper then darkText(control.text) end
    control:SetScript("OnClick", action)
    control:SetScript("OnEnable", function(self) self:SetAlpha(1) end)
    control:SetScript("OnDisable", function(self) self:SetAlpha(0.35) end)
    return control
end

local function questGlyph(row)
    if row.ready then return assets .. "AtlasQuestTurnIn.tga" end
    if not row.active and row.liveOffer then return assets .. "AtlasQuestAvailable.tga" end
    return assets .. "AtlasQuestActive.tga"
end

local function useAtlas(texture, name)
    if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name) then
        texture:SetAtlas(name)
        return true
    end
end

local function playMapSound(open)
    if PlaySound and SOUNDKIT then
        local sound = open and SOUNDKIT.IG_QUEST_LOG_OPEN or SOUNDKIT.IG_QUEST_LOG_CLOSE
        if sound then PlaySound(sound) end
    end
end

local function place(marker, x, y)
    marker:ClearAllPoints()
    marker:SetPoint("CENTER", atlas.art, "TOPLEFT", atlas.art:GetWidth() * x, -atlas.art:GetHeight() * y)
end

local function hdEnabled()
    return ForeverQuestAdvisorDB and ForeverQuestAdvisorDB.atlasHD and ForeverQuestAdvisorHD
end

local function setMapTile(texture, file, native)
    local hd = not native and hdEnabled()
    if hd and hd[file] then
        texture:SetTexture(localMapTextures .. file .. ".png", nil, nil, "LINEAR")
    else
        texture:SetTexture(file, nil, nil, "TRILINEAR")
    end
end

local function mapLayers(mapID)
    local layers = {}
    for i, layer in ipairs(C_Map.GetMapArtLayers(mapID) or {}) do
        local ids = C_Map.GetMapArtLayerTextures(mapID, i)
        if ids and #ids > 0 and layer.tileWidth > 0 and layer.tileHeight > 0
            and layer.layerWidth > 0 and layer.layerHeight > 0 then
            layers[#layers + 1] = {layer = layer, tiles = ids}
        end
    end
    return layers
end

local function prefetch(frame, files)
    for i, file in ipairs(files) do
        local tile = frame.tiles[i]
        if not tile then
            tile = frame:CreateTexture(nil, "BACKGROUND")
            tile:SetSize(4, 4)
            tile:SetPoint("TOPLEFT", ((i - 1) % 40) * 4, -math.floor((i - 1) / 40) * 4)
            frame.tiles[i] = tile
        end
        setMapTile(tile, file)
        tile:Show()
    end
    for i = #files + 1, #frame.tiles do frame.tiles[i]:Hide() end
end

function addon.PrimeAtlas(mapID)
    if not mapID or mapID <= 0 or not C_Map.GetMapArtLayers or not C_Map.GetMapArtLayerTextures then return end
    if prime and prime.mapID == mapID and prime.hd == ForeverQuestAdvisorHD then return end
    local layers = mapLayers(mapID)
    if not layers[1] then return end
    if not prime then
        prime = CreateFrame("Frame", nil, UIParent)
        prime:SetPoint("BOTTOMLEFT")
        prime:SetSize(160, 12)
        prime:SetFrameStrata("BACKGROUND")
        prime:SetAlpha(0.005)
        prime.tiles = {}
    end
    prime.mapID, prime.hd, prime.layers = mapID, ForeverQuestAdvisorHD, layers
    local files, seen = {}, {}
    local function addFiles(ids)
        for _, file in ipairs(ids or {}) do
            if #files == 48 then return end
            if not seen[file] then
                files[#files + 1], seen[file] = file, true
            end
        end
    end
    addFiles(layers[1].tiles)
    local getExplored = C_MapExplorationInfo and C_MapExplorationInfo.GetExploredMapTextures
    if getExplored then
        for _, area in ipairs(getExplored(mapID) or {}) do
            if not area.isShownByMouseOver then addFiles(area.fileDataIDs) end
        end
    end
    prefetch(prime, files)
end

local function warmParent(mapID)
    if atlas.warmMapID == mapID and atlas.warmHD == ForeverQuestAdvisorHD then return end
    atlas.warmMapID = mapID
    atlas.warmHD = ForeverQuestAdvisorHD
    atlas.warmLayers = mapID and mapID > 0 and mapLayers(mapID) or {}
    local base = atlas.warmLayers[1]
    prefetch(atlas.warmer, base and base.tiles or {})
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
    if layer and getExplored then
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
                        -- Exploration masks depend on the exact native alpha at their edges.
                        setMapTile(texture, file, true)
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

local function updateFog()
    if not atlas.fog then return end
    local id = atlas.layer and C_FogOfWar.GetFogOfWarForMap(atlas.mapID)
    local info = id and C_FogOfWar.GetFogOfWarInfo(id)
    if info then
        atlas.fog:SetUiMapID(atlas.mapID)
        atlas.fog:SetFogOfWarBackgroundAtlas(info.backgroundAtlas)
        atlas.fog:SetFogOfWarMaskAtlas(info.maskAtlas)
        atlas.fog:SetMaskScalar(info.maskScalar)
    end
    atlas.fog:SetShown(info ~= nil)
end

local function updateMapArt()
    local selected = atlas.layers[1]
    local nativeWidth = MAP_WIDTH * atlas.canvas:GetEffectiveScale() * atlas.zoom
    for i = 2, #atlas.layers do
        local candidate = atlas.layers[i]
        local current = selected.layer
        local higherDetail = candidate.layer.layerWidth > current.layerWidth and nativeWidth > current.layerWidth
        if atlas.zoom >= (candidate.layer.minScale or math.huge) or higherDetail then selected = candidate end
    end
    local layer = selected and selected.layer
    local hd = hdEnabled()
    if layer == atlas.layer and atlas.hdTiles == hd then return false end
    atlas.hdTiles = hd
    atlas.layer, atlas.tileCount = layer, 0
    if layer then
        local total = math.ceil(layer.layerWidth / layer.tileWidth) * math.ceil(layer.layerHeight / layer.tileHeight)
        atlas.tileCount = math.min(total, #selected.tiles)
        for i = 1, atlas.tileCount do
            local file = selected.tiles[i]
            local tile = tileTexture(atlas.tiles, i, "BACKGROUND", 1)
            local original = atlas.originalTiles[i]
            if hd and hd[file] then
                original = tileTexture(atlas.originalTiles, i, "BACKGROUND", 0)
                original:SetTexture(file, nil, nil, "TRILINEAR")
                original:Show()
            elseif original then
                original:Hide()
            end
            setMapTile(tile, file)
            tile:Show()
        end
    end
    for i = atlas.tileCount + 1, #atlas.tiles do atlas.tiles[i]:Hide() end
    for i, tile in pairs(atlas.originalTiles) do if i > atlas.tileCount then tile:Hide() end end
    loadExploration()
    return true
end

local function textureReady(texture)
    return not texture.IsObjectLoaded or texture:IsObjectLoaded()
end

local function atlasArtReady()
    for i = 1, atlas.tileCount or 0 do
        local original = atlas.originalTiles[i]
        if not textureReady(atlas.tiles[i]) and not (original and original:IsShown() and textureReady(original)) then
            return false
        end
    end
    for i = 1, #atlas.exploredPieces do
        if not textureReady(atlas.explored[i]) then return false end
    end
    return true
end

local function syncArtCover()
    atlas.cover:SetShown(atlas.layer ~= nil and not atlasArtReady())
    atlas.coverElapsed = 0
end

local function placePinCaption()
    local marker = atlas.selectedMarker
    if not marker then return end
    local spot = marker.row.spot
    local x = atlas.art:GetWidth() * (spot.x / 100 - 0.5) + atlas.panX
    local y = atlas.art:GetHeight() * (0.5 - spot.y / 100) + atlas.panY
    local halfWidth, halfHeight = atlas.canvas:GetWidth() / 2, atlas.canvas:GetHeight() / 2
    local visible = math.abs(x) <= halfWidth and math.abs(y) <= halfHeight
    atlas.pinCaption:SetShown(visible)
    if not visible then return end
    local maxLabelX = math.max(0, halfWidth - atlas.pinCaption:GetWidth() / 2 - 5)
    local dx = math.max(-maxLabelX, math.min(maxLabelX, x)) - x
    local above = y + atlas.pinCaption:GetHeight() + marker:GetHeight() / 2 + 5 <= halfHeight
    atlas.pinCaption:ClearAllPoints()
    if above then atlas.pinCaption:SetPoint("BOTTOM", marker, "TOP", dx, 1)
    else atlas.pinCaption:SetPoint("TOP", marker, "BOTTOM", dx, -1) end
end

local function layoutObjectives()
    local width, height = atlas.art:GetWidth(), atlas.art:GetHeight()
    local halfWidth, halfHeight = atlas.canvas:GetWidth() / 2, atlas.canvas:GetHeight() / 2
    local visible = {}
    for _, pin in ipairs(atlas.objectivePins) do
        local spot = pin.spot
        local inView = false
        if spot then
            local x = width * (spot.x / 100 - 0.5) + atlas.panX
            local y = height * (0.5 - spot.y / 100) + atlas.panY
            inView = math.abs(x) < halfWidth - 5 and math.abs(y) < halfHeight - 5
            if inView then
                for _, other in ipairs(visible) do
                    if (x - other[1])^2 + (y - other[2])^2 < 15^2 then inView = false; break end
                end
            end
            if inView then
                visible[#visible + 1] = {x, y}
                place(pin, spot.x / 100, spot.y / 100)
            end
        end
        pin:SetShown(inView)
    end
    atlas.objectiveLegend:SetShown(#visible > 0)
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
        local original = atlas.originalTiles[i]
        if original and original:IsShown() then
            placeTile(original, scale, x, y, actualWidth, actualHeight, tileWidth, tileHeight)
        end
    end
    for i, piece in ipairs(atlas.exploredPieces) do
        placeTile(atlas.explored[i], scale, piece.x, piece.y, piece.width, piece.height, piece.fileWidth, piece.fileHeight)
    end
    for _, pin in ipairs(atlas.pins) do
        if pin.row then place(pin, pin.row.spot.x / 100, pin.row.spot.y / 100) end
    end
    layoutObjectives()
    if atlas.player.x then place(atlas.player, atlas.player.x, atlas.player.y) end
    if atlas.waypoint.x then place(atlas.waypoint, atlas.waypoint.x, atlas.waypoint.y) end
    placePinCaption()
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
            marker.outline:SetRotation(facing)
        end
    end
end

local function updatePositionText()
    local waypoint = C_Map.GetUserWaypoint and C_Map.GetUserWaypoint()
    local point = waypoint and waypoint.uiMapID == atlas.mapID and waypoint.position
    local wx, wy = coordinates(point)
    atlas.waypoint:SetShown(atlas.layer ~= nil and wx ~= nil and wy ~= nil)
    if atlas.waypoint:IsShown() then
        local matchingPin, closest = nil, 0.001
        for _, pin in ipairs(atlas.pins) do
            if pin:IsShown() and pin.row then
                local spot = pin.row.spot
                local distance = math.abs(wx - spot.x / 100) + math.abs(wy - spot.y / 100)
                if distance < closest then matchingPin, closest = pin, distance end
            end
        end
        local size = matchingPin and matchingPin.icon:GetWidth() + 11 or 18
        atlas.waypoint:SetSize(size, size)
        if matchingPin then wx, wy = matchingPin.row.spot.x / 100, matchingPin.row.spot.y / 100 end
        if wx ~= atlas.waypoint.x or wy ~= atlas.waypoint.y then place(atlas.waypoint, wx, wy) end
        atlas.waypoint.x, atlas.waypoint.y = wx, wy
    else
        atlas.waypoint.x, atlas.waypoint.y = nil, nil
    end
    local x, y = atlas.playerX, atlas.playerY
    local here = x and y and (L("Ты") .. (" %.1f / %.1f"):format(x * 100, y * 100)) or ""
    atlas.coords:SetText(here)
end

local function sizeAtlas()
    local base = atlas.layers[1]
    local layer = base and base.layer
    local ratio = layer and layer.layerHeight / layer.layerWidth or 0.66
    local mapHeight = math.floor(math.max(MIN_MAP_HEIGHT, math.min(MAX_MAP_HEIGHT, MAP_WIDTH * ratio)))
    local width = MAP_WIDTH + 270
    local fullHeight = mapHeight + 68 + QUEST_DETAIL_HEIGHT + 8
    local height = atlas.detail:IsShown() and fullHeight or mapHeight + 68
    local scale = math.min(1, (UIParent:GetWidth() - 30) / width, (UIParent:GetHeight() - 30) / fullHeight)
    atlas:SetScale(scale)
    atlas:SetSize(width, height)
    atlas.canvas:SetSize(MAP_WIDTH, mapHeight)
    local offset = ForeverQuestAdvisorDB and ForeverQuestAdvisorDB.atlasOffset
    atlas:ClearAllPoints()
    atlas:SetPoint("TOP", UIParent, "CENTER", offset and offset[1] / scale or 0,
        fullHeight / 2 + (offset and offset[2] / scale or 0))
end

local function pinAlpha(pin)
    if atlas.selected and pin.row.id == atlas.selected.id then return 1 end
    return pin.row.active and not pin.row.ready and 0.8 or 0.92
end

local function updatePinFocus()
    local marker
    for _, pin in ipairs(atlas.pins) do
        local selected = pin.row and atlas.selected and pin.row.id == atlas.selected.id
        if selected and pin:IsShown() then marker = pin end
        if pin.row then
            pin:SetAlpha(pinAlpha(pin))
            if pin.glyph then
                pin:SetFrameLevel(atlas.art:GetFrameLevel() + (selected and 5 or 2))
                pin.glow:SetShown(not not selected)
            end
        end
    end
    atlas.selectedMarker = marker
    if marker then
        atlas.pinCaption.text:SetText(marker.row.title)
        atlas.pinCaption:SetWidth(math.min(204, atlas.pinCaption.text:GetStringWidth() + 16))
        placePinCaption()
    else
        atlas.pinCaption:Hide()
    end
end

local function createObjectivePin()
    local pin = CreateFrame("Button", nil, atlas.art)
    pin:SetFrameLevel(atlas.art:GetFrameLevel() + 1)
    pin:SetSize(14, 14)
    pin:RegisterForClicks("RightButtonUp")
    local dot = pin:CreateTexture(nil, "ARTWORK")
    dot:SetAllPoints()
    dot:SetTexture(assets .. "AtlasObjectiveDot.tga")
    pin:SetScript("OnEnter", function(self)
        if not self.spot then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.spot.objective or atlas.selected.title)
        GameTooltip:AddLine(L("Цель замечена здесь") .. ("  %.1f, %.1f"):format(self.spot.x, self.spot.y), 0.79, 0.93, 0.81)
        GameTooltip:AddLine(L("ПКМ — маршрут"), 0.87, 0.76, 0.57)
        GameTooltip:Show()
    end)
    pin:SetScript("OnLeave", GameTooltip_Hide)
    pin:SetScript("OnClick", function(self)
        if not self.spot or not atlas.selected or InCombatLockdown() then return end
        local row = {}
        for key, value in pairs(atlas.selected) do row[key] = value end
        row.spot, row.cellarRoute = self.spot, nil
        atlas:Hide()
        atlas.actions.navigate(row)
    end)
    return pin
end

local function drawQuestArea(row)
    if not atlas.questArea then return end
    atlas.questArea:DrawNone()
    if row and row.active and not row.ready and atlas.layer and not InCombatLockdown() then
        atlas.questArea:SetMapID(atlas.mapID)
        atlas.questArea:DrawBlob(row.id, true)
    end
end

local function drawObjectives(row)
    drawQuestArea(row)
    local count = 0
    local primary = row and row.spot
    for _, spot in ipairs(row and not row.ready and atlas.layer and row.objectiveSpots or {}) do
        if spot.map == atlas.mapID and (not primary or primary.map ~= spot.map
            or math.abs(primary.x - spot.x) + math.abs(primary.y - spot.y) > 2) then
            count = count + 1
            local pin = atlas.objectivePins[count] or createObjectivePin()
            atlas.objectivePins[count], pin.spot = pin, spot
            if count == MAX_OBJECTIVE_PINS then break end
        end
    end
    for i = count + 1, #atlas.objectivePins do
        atlas.objectivePins[i].spot = nil
    end
    layoutObjectives()
end

local function drawList()
    local rows = atlas.showZones and atlas.zones or (atlas.showJournal and atlas.journal or atlas.quests)
    atlas.questTab.text:SetAlpha((atlas.showZones or atlas.showJournal) and 0.72 or 1)
    atlas.zoneTab.text:SetAlpha(atlas.showZones and 1 or 0.72)
    atlas.journalTab.text:SetAlpha(atlas.showJournal and 1 or 0.72)
    atlas.questTab.accent:SetShown(not atlas.showZones and not atlas.showJournal)
    atlas.zoneTab.accent:SetShown(atlas.showZones)
    atlas.journalTab.accent:SetShown(atlas.showJournal)
    for _, pin in ipairs(atlas.pins) do
        pin:SetShown(not atlas.showZones and atlas.layer ~= nil and pin.row ~= nil)
    end
    updatePinFocus()
    local pages = math.max(1, math.ceil(#rows / PAGE_SIZE))
    atlas.page = math.max(1, math.min(atlas.page, pages))
    atlas.range:SetText(pages > 1 and ("%d / %d"):format(atlas.page, pages) or "")
    atlas.previous:SetShown(pages > 1)
    atlas.next:SetShown(pages > 1)
    atlas.previous:SetEnabled(atlas.page > 1)
    atlas.next:SetEnabled(atlas.page < pages)
    atlas.empty:SetText(#rows == 0 and (not atlas.showJournal and not atlas.showZones
        and L("На этой карте пока нет целей. Открой «Журнал», чтобы найти задание в другой зоне.")
        or L("На этой карте пока нет целей.")) or "")
    for i, control in ipairs(atlas.rows) do
        local row = rows[(atlas.page - 1) * PAGE_SIZE + i]
        control.row = row
        control:SetShown(row ~= nil)
        if row then
            control.mark:SetShown(atlas.showZones)
            control.icon:SetShown(not atlas.showZones)
            if not atlas.showZones then control.icon:SetTexture(questGlyph(row), nil, nil, "LINEAR") end
            control.text:SetText(atlas.showZones and row.name or row.title)
            local mapID = row.spot and row.spot.map or row.mapID
            local map = atlas.showJournal and mapID and C_Map.GetMapInfo(mapID)
            control.summary:SetText(atlas.showZones and "" or (map and map.name or atlas.actions.describe(row):match("^[^\n]+")))
            local selected = not atlas.showZones and atlas.selected and atlas.selected.id == row.id
            control.active:SetShown(not not selected)
            control.rail:SetShown(not not selected)
        end
    end
    local row = not atlas.showZones and atlas.selected
    drawObjectives(row)
    local showDetail = not not row
    atlas.route:SetEnabled(not InCombatLockdown() and not not (row and (row.spot or row.active)))
    if atlas.detail:IsShown() ~= showDetail then
        atlas.detail:SetShown(showDetail)
        sizeAtlas()
    end
    if row then
        atlas.detail.title:SetText(row.title)
        local mapID = row.spot and row.spot.map or row.mapID
        local map = mapID and C_Map.GetMapInfo(mapID)
        atlas.detail.region:SetText(map and (map.name .. (not row.spot and (" · " .. L("Точная точка неизвестна")) or ""))
            or L("Область неизвестна"))
        atlas.detail.goal:SetText(atlas.actions.describe(row))
        atlas.detail.story:SetStory(atlas.actions.story and atlas.actions.story(row) or "")
        atlas.detail.reward:SetText(atlas.actions.rewards(row))
        atlas.route.text:SetText(L(row.spot and "Поставить метку" or "Отслеживать"))
    end
end

local function selectQuest(row, navigate, fromList)
    atlas.selected = row
    if navigate then
        if not InCombatLockdown() then atlas:Hide() end
        atlas.actions.navigate(row)
        return
    end
    if fromList and atlas.showJournal then
        local located = atlas.actions.locate and atlas.actions.locate(row) or row
        local map = located.mapID or (located.spot and located.spot.map)
        if atlas.actions.focus then atlas.actions.focus(located) end
        if map and setMap(map, located, false, true) then return end
        atlas.selected = located
    elseif atlas.actions.focus then
        atlas.actions.focus(row)
    end
    if not atlas.showJournal then
        for i, candidate in ipairs(atlas.quests) do
            if candidate.id == row.id then atlas.page = math.ceil(i / PAGE_SIZE); break end
        end
    end
    drawList()
end

local function createQuestPin()
    local pin = CreateFrame("Button", nil, atlas.art)
    pin:SetFrameLevel(atlas.art:GetFrameLevel() + 2)
    pin:SetSize(28, 28)
    pin:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    pin.icon = pin:CreateTexture(nil, "ARTWORK")
    pin.icon:SetPoint("CENTER")
    pin.bubble = useAtlas(pin.icon, "UI-QuestPoi-QuestNumber")
    pin.glyph = pin:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    pin.glyph:SetPoint("CENTER", 0, 0)
    pin.status = pin:CreateTexture(nil, "OVERLAY")
    pin.status:SetPoint("CENTER")
    pin.status:SetSize(16, 16)
    pin.glow = pin:CreateTexture(nil, "BACKGROUND")
    pin.glow:SetSize(37, 37)
    pin.glow:SetPoint("CENTER")
    pin.glow:SetTexture(assets .. "AtlasRouteRing.tga")
    pin.glow:Hide()
    pin:SetScript("OnClick", function(self, mouse) selectQuest(self.row, mouse == "RightButton") end)
    pin:SetScript("OnEnter", function(self)
        self:SetAlpha(1)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.row.title)
        if self.row.spot.approximate or (not self.row.active and not self.row.liveOffer) then
            GameTooltip:AddLine(L("Координаты по наблюдениям"), 0.94, 0.77, 0.5)
        end
        GameTooltip:AddLine(L("ПКМ — маршрут"), 0.87, 0.76, 0.57)
        GameTooltip:Show()
    end)
    pin:SetScript("OnLeave", function(self)
        if self.row then self:SetAlpha(pinAlpha(self)) end
        GameTooltip_Hide()
    end)
    return pin
end

local function drawPins()
    local count = 0
    for _, row in ipairs(atlas.quests) do
        if row.spot then
            count = count + 1
            local pin = atlas.pins[count] or createQuestPin()
            atlas.pins[count], pin.row = pin, row
            local actionable = row.ready or row.liveOffer
            local size = pin.bubble and 28 or (actionable and 25 or 21)
            pin.icon:SetSize(size, size)
            if pin.bubble then
                pin.glyph:SetText(actionable and "" or (row.active and "..." or "."))
                pin.glyph:SetTextColor(1, 0.82, 0.45)
                pin.status:SetShown(not not actionable)
                if actionable then pin.status:SetTexture(questGlyph(row), nil, nil, "LINEAR") end
            else
                pin.icon:SetTexture(questGlyph(row), nil, nil, "LINEAR")
            end
            pin:SetShown(atlas.layer ~= nil and not atlas.showZones)
        end
    end
    for unused = count + 1, #atlas.pins do
        atlas.pins[unused].row = nil
        atlas.pins[unused]:Hide()
    end
    updatePinFocus()
end

setMap = function(mapID, requested, preferAreas, keepJournal)
    if not mapID or mapID <= 0 then return false end
    local info = C_Map.GetMapInfo(mapID)
    if not info then return false end
    local changed = atlas.mapID ~= mapID
    atlas.mapID, atlas.parent = mapID, info.parentMapID
    if not keepJournal then atlas.showJournal, atlas.page = false, 1 end
    if changed then
        atlas.zoom, atlas.panX, atlas.panY = 1, 0, 0
        atlas.player.x, atlas.player.y, atlas.player.facing = nil, nil, nil
    end
    local parent = atlas.parent and atlas.parent > 0 and C_Map.GetMapInfo(atlas.parent)
    atlas.zone:SetText(parent and (parent.name .. " › " .. info.name) or info.name)
    atlas.up:SetEnabled((atlas.parent or 0) > 0)
    atlas.zones = C_Map.GetMapChildrenInfo(mapID) or {}
    table.sort(atlas.zones, function(a, b) return a.name < b.name end)
    atlas.zoneByID = {}
    for _, zone in ipairs(atlas.zones) do atlas.zoneByID[zone.mapID] = zone end
    if changed then
        if not InCombatLockdown() and C_QuestLine and C_QuestLine.RequestQuestLinesForMap then
            C_QuestLine.RequestQuestLinesForMap(mapID)
        end
        local primed = prime and prime.mapID == mapID and prime.layers
        atlas.layers = atlas.warmMapID == mapID and atlas.warmLayers or primed or mapLayers(mapID)
        atlas.highlight:Hide()
        atlas.hoverLabel:Hide()
        atlas.hoverX, atlas.hoverY, atlas.hoverRegion, atlas.hoverWidth, atlas.hoverHeight = nil, nil, nil, nil, nil
    end
    if not updateMapArt() then loadExploration() end
    updateFog()
    if not atlas.layer then
        for _, tile in ipairs(atlas.tiles) do tile:Hide() end
        loadExploration()
    end
    atlas.noArt:SetShown(not atlas.layer)
    atlas.quests = atlas.actions.quests(mapID, requested)
    local hasZones = #atlas.zones > 0
    atlas.showZones = hasZones and not requested and (preferAreas or (info.mapType or 3) <= 2) or false
    atlas.zoneTab:SetShown(hasZones)
    local tabWidth = hasZones and 72 or 110
    for _, tab in ipairs({atlas.questTab, atlas.journalTab, atlas.zoneTab}) do
        tab:SetWidth(tabWidth)
        tab.text:SetWidth(tabWidth - 8)
    end
    atlas.selected = requested or atlas.quests[1]
    if requested then
        for _, row in ipairs(atlas.quests) do
            if row.id == requested.id then atlas.selected = row; break end
        end
    end
    drawPins()
    drawList()
    sizeAtlas()
    drawGeometry()
    updatePlayer()
    updatePositionText()
    syncArtCover()
    warmParent(atlas.parent)
    return true
end

local function mapCursor()
    if not atlas.showZones or not atlas.layer then return end
    local left, top = atlas.art:GetLeft(), atlas.art:GetTop()
    if not left or not top then return end
    local x, y = GetCursorPosition()
    local scale = atlas.art:GetEffectiveScale()
    x = (x / scale - left) / atlas.art:GetWidth()
    y = (top - y / scale) / atlas.art:GetHeight()
    if x < 0 or x > 1 or y < 0 or y > 1 then return end
    return x, y
end

local function regionAt(x, y)
    if not x or not C_Map.GetMapInfoAtPosition then return end
    local candidate = C_Map.GetMapInfoAtPosition(atlas.mapID, x, y)
    for _ = 1, 8 do
        if not candidate or candidate.mapID == atlas.mapID then return end
        if atlas.zoneByID[candidate.mapID] then return atlas.zoneByID[candidate.mapID] end
        if not candidate.parentMapID or candidate.parentMapID <= 0 then return end
        candidate = C_Map.GetMapInfo(candidate.parentMapID)
    end
end

local function updateHighlight()
    local x, y
    if not atlas.dragX and atlas.canvas:IsMouseOver() then x, y = mapCursor() end
    local width, height = atlas.art:GetWidth(), atlas.art:GetHeight()
    local resized = width ~= atlas.hoverWidth or height ~= atlas.hoverHeight
    if x == atlas.hoverX and y == atlas.hoverY and not resized then return end
    atlas.hoverX, atlas.hoverY, atlas.hoverWidth, atlas.hoverHeight = x, y, width, height
    local region = regionAt(x, y)
    if region == atlas.hoverRegion and not resized then return end
    atlas.hoverRegion = region
    atlas.hoverLabel:SetShown(region ~= nil)
    if region then atlas.hoverLabel.text:SetText(region.name) end
    local highlight = atlas.highlight
    highlight:Hide()
    if not region or not C_Map.GetMapHighlightInfoAtPosition then return end
    local file, textureAtlas, right, bottom, w, h, left, top = C_Map.GetMapHighlightInfoAtPosition(atlas.mapID, x, y)
    if not (textureAtlas or (file and file > 0)) or not (left and top and w and h and w > 0 and h > 0) then return end
    highlight:ClearAllPoints()
    if textureAtlas then
        highlight:SetAtlas(textureAtlas, true, "TRILINEAR")
        highlight:SetPoint("CENTER", atlas.art, "TOPLEFT", (left + w / 2) * width, -(top + h / 2) * height)
    else
        highlight:SetTexture(file, nil, nil, "TRILINEAR")
        highlight:SetTexCoord(0, right or 1, 0, bottom or 1)
        highlight:SetSize(w * width, h * height)
        highlight:SetPoint("TOPLEFT", atlas.art, "TOPLEFT", left * width, -top * height)
    end
    highlight:Show()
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
        local x = window:GetCenter()
        local y = window:GetTop()
        local parentX, parentY = UIParent:GetCenter()
        if not (x and y and parentX and parentY) then return end
        local scale = window:GetEffectiveScale() / UIParent:GetEffectiveScale()
        ForeverQuestAdvisorDB = ForeverQuestAdvisorDB or {}
        local fullHeight = window.canvas:GetHeight() + 68 + QUEST_DETAIL_HEIGHT + 8
        ForeverQuestAdvisorDB.atlasOffset = {x * scale - parentX, y * scale - parentY - fullHeight * scale / 2}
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
        local current = known(C_Map.GetBestMapForUnit("player"))
        if current and setMap(current) then window.pulseElapsed = 0 end
    end)
    window.here:SetPoint("RIGHT", window.gameMap, "LEFT", -7, 0)
    window.hd = button(header, 64, function(self)
        ForeverQuestAdvisorDB = ForeverQuestAdvisorDB or {}
        ForeverQuestAdvisorDB.atlasHD = not ForeverQuestAdvisorDB.atlasHD
        self.text:SetText(hdEnabled() and "HD +" or "HD")
        updateMapArt()
        drawGeometry()
    end)
    window.hd:SetPoint("RIGHT", window.here, "LEFT", -7, 0)
    window.up = button(header, 28, function()
        setMap(window.parent, nil, true)
    end)
    window.up.text:SetText("‹")
    window.up:SetPoint("LEFT")
    window.zone = caption(header, "GameFontNormalLarge", 540)
    window.zone:SetPoint("LEFT", window.up, "RIGHT", 10, 0)
    window.zone:SetWordWrap(false)

    local canvas = CreateFrame("Frame", nil, window)
    window.canvas = canvas
    canvas:SetPoint("TOPLEFT", 13, -45)
    canvas:SetClipsChildren(true)
    canvas:EnableMouse(true)
    canvas:EnableMouseWheel(true)
    fill(canvas, "BACKGROUND", {0.15, 0.10, 0.06, 1})
    window.warmer = CreateFrame("Frame", nil, canvas)
    window.warmer:SetAllPoints()
    window.warmer:SetAlpha(0.01)
    window.warmer.tiles = {}
    window.art = CreateFrame("Frame", nil, canvas)
    window.art:SetFrameLevel(window.warmer:GetFrameLevel() + 1)
    window.art:SetPoint("CENTER")
    window.tiles, window.originalTiles, window.pins, window.explored, window.objectivePins = {}, {}, {}, {}, {}
    local ok, area = pcall(CreateFrame, "QuestPOIFrame", nil, window.art)
    if ok and area.DrawBlob and area.SetMapID then
        area:SetAllPoints()
        area:SetFrameLevel(window.art:GetFrameLevel() + 1)
        area:EnableMouse(false)
        area:SetFillTexture("Interface\\WorldMap\\UI-QuestBlob-Inside")
        area:SetBorderTexture("Interface\\WorldMap\\UI-QuestBlob-Outside")
        area:SetFillAlpha(100)
        area:SetBorderAlpha(185)
        area:SetBorderScalar(1)
        window.questArea = area
        area:SetScript("OnSizeChanged", function()
            drawQuestArea(not atlas.showZones and atlas.selected)
        end)
    end
    if C_FogOfWar and C_FogOfWar.GetFogOfWarForMap and C_FogOfWar.GetFogOfWarInfo then
        local ok, fog = pcall(CreateFrame, "FogOfWarFrame", nil, window.art)
        if ok then
            fog:SetAllPoints()
            fog:SetFrameLevel(window.art:GetFrameLevel() + 1)
            fog:EnableMouse(false)
            fog:Hide()
            window.fog = fog
        end
    end
    window.highlight = window.art:CreateTexture(nil, "OVERLAY")
    window.highlight:SetBlendMode("ADD")
    window.highlight:SetAlpha(0.8)
    window.highlight:Hide()
    window.hoverLabel = CreateFrame("Frame", nil, canvas)
    window.hoverLabel:SetFrameLevel(window.art:GetFrameLevel() + 15)
    window.hoverLabel:SetSize(300, 30)
    window.hoverLabel:SetPoint("TOP", canvas, "TOP", 0, -13)
    fill(window.hoverLabel, "BACKGROUND", {0.12, 0.075, 0.043, 0.91})
    window.hoverLabel.text = caption(window.hoverLabel, "GameFontNormalLarge", 282)
    window.hoverLabel.text:SetPoint("CENTER")
    window.hoverLabel.text:SetJustifyH("CENTER")
    window.hoverLabel:Hide()
    window.pinCaption = CreateFrame("Frame", nil, window.art)
    window.pinCaption:SetFrameLevel(window.art:GetFrameLevel() + 9)
    window.pinCaption:SetSize(204, 21)
    window.pinCaption.text = caption(window.pinCaption, "GameFontHighlightSmall", 188)
    window.pinCaption.text:SetPoint("CENTER")
    window.pinCaption.text:SetJustifyH("CENTER")
    window.pinCaption.text:SetWordWrap(false)
    window.pinCaption.text:SetShadowColor(0.06, 0.04, 0.02, 1)
    window.pinCaption.text:SetShadowOffset(1, -1)
    window.pinCaption:Hide()
    window.player = CreateFrame("Frame", nil, window.art)
    window.player:SetFrameLevel(window.art:GetFrameLevel() + 10)
    window.player:SetSize(44, 44)
    window.player.pulse = window.player:CreateTexture(nil, "BACKGROUND")
    window.player.pulse:SetPoint("CENTER")
    window.player.pulse:SetTexture(assets .. "AtlasPlayerPulse.tga")
    window.player.pulse:Hide()
    window.player.outline = window.player:CreateTexture(nil, "BORDER")
    window.player.outline:SetSize(51, 51)
    window.player.outline:SetPoint("CENTER")
    window.player.outline:SetTexture(assets .. "AtlasPlayer.tga")
    window.player.outline:SetVertexColor(0.035, 0.095, 0.075, 1)
    window.player.arrow = window.player:CreateTexture(nil, "ARTWORK")
    window.player.arrow:SetSize(43, 43)
    window.player.arrow:SetPoint("CENTER")
    window.player.arrow:SetTexture(assets .. "AtlasPlayer.tga")
    if useAtlas(window.player.arrow, "UI-WorldMapArrow") then
        window.player.arrow:SetSize(30, 30)
        window.player.outline:Hide()
    end
    window.waypoint = CreateFrame("Frame", nil, window.art)
    window.waypoint:SetFrameLevel(window.art:GetFrameLevel() + 1)
    local routeRing = window.waypoint:CreateTexture(nil, "ARTWORK")
    routeRing:SetAllPoints()
    routeRing:SetTexture(assets .. "AtlasRouteRing.tga", nil, nil, "LINEAR")
    window.noArt = caption(canvas, "GameFontNormal", 252)
    window.noArt:SetPoint("CENTER")
    window.noArt:SetJustifyH("CENTER")
    window.cover = CreateFrame("Frame", nil, canvas)
    window.cover:SetAllPoints()
    window.cover:SetFrameLevel(window.art:GetFrameLevel() + 20)
    addon.CreateParchment(window.cover)
    window.cover.text = caption(window.cover, "GameFontNormal", 230)
    window.cover.text:SetPoint("CENTER")
    window.cover.text:SetJustifyH("CENTER")
    darkText(window.cover.text)
    window.cover:Hide()
    canvas:SetScript("OnMouseDown", function(_, key)
        if key == "LeftButton" then
            window.pressX, window.pressY = GetCursorPosition()
            window.dragX, window.dragY = window.pressX, window.pressY
            window.dragMoved = false
        end
    end)
    canvas:SetScript("OnMouseUp", function(self, key)
        if key == "RightButton" then
            setMap(window.parent, nil, true)
        elseif key == "LeftButton" and window.pressX then
            local x, y = GetCursorPosition()
            local clicked = not window.dragMoved and math.abs(x - window.pressX) + math.abs(y - window.pressY) <= 5 * self:GetEffectiveScale()
            window.dragX, window.pressX = nil, nil
            if clicked then
                local region = regionAt(mapCursor())
                if region then setMap(region.mapID) end
            end
        end
    end)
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
        if updateMapArt() then syncArtCover() end
        drawGeometry()
    end)
    window.coords = caption(window, "GameFontHighlight", 155)
    window.coords:SetPoint("BOTTOMLEFT", 14, 9)
    window.objectiveLegend = caption(window, "GameFontHighlightSmall", 235)
    window.objectiveLegend:SetPoint("BOTTOMRIGHT", -14, 9)
    window.objectiveLegend:SetJustifyH("RIGHT")
    window.objectiveLegend:Hide()

    local side = CreateFrame("Frame", nil, window)
    side:SetWidth(235)
    side:SetPoint("TOPLEFT", canvas, "TOPRIGHT", 9, 0)
    side:SetPoint("BOTTOMRIGHT", canvas, "BOTTOMRIGHT", 244, 0)
    addon.CreateParchment(side)
    window.questTab = button(side, 72, function() window.showZones, window.showJournal, window.page = false, false, 1; drawList() end)
    window.questTab:SetPoint("TOPLEFT", 5, -5)
    window.journalTab = button(side, 72, function()
        window.journal = window.actions.journal and window.actions.journal() or {}
        window.showZones, window.showJournal, window.page = false, true, 1
        drawList()
    end)
    window.journalTab:SetPoint("LEFT", window.questTab, "RIGHT", 4, 0)
    window.zoneTab = button(side, 72, function() window.showZones, window.showJournal, window.page = true, false, 1; drawList() end)
    window.zoneTab:SetPoint("LEFT", window.journalTab, "RIGHT", 4, 0)
    for _, tab in ipairs({window.questTab, window.journalTab, window.zoneTab}) do
        tab.accent = tab:CreateTexture(nil, "ARTWORK")
        tab.accent:SetPoint("BOTTOMLEFT", 5, 1)
        tab.accent:SetPoint("BOTTOMRIGHT", -5, 1)
        tab.accent:SetHeight(2)
        tab.accent:SetColorTexture(0.82, 0.61, 0.32, 0.95)
    end
    window.empty = caption(side, "GameFontHighlightSmall", 219)
    window.empty:SetPoint("TOPLEFT", 10, -43)
    darkText(window.empty)
    window.rows = {}
    for i = 1, PAGE_SIZE do
        local control = button(side, 225, function(self, mouse)
            if window.showZones then
                setMap(self.row.mapID)
            else
                selectQuest(self.row, mouse == "RightButton", true)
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
        control.mark:SetText("›")
        control.mark:SetTextColor(0.39, 0.25, 0.12)
        control.icon = control:CreateTexture(nil, "ARTWORK")
        control.icon:SetPoint("LEFT", 5, 0)
        control.icon:SetSize(17, 17)
        control.summary = caption(control, "GameFontHighlightSmall", 194)
        control.summary:SetPoint("BOTTOMLEFT", 24, 4)
        control.summary:SetWordWrap(false)
        darkText(control.summary)
        control.active = fill(control, "BORDER", {0.20, 0.46, 0.31, 0.20})
        control.rail = control:CreateTexture(nil, "ARTWORK")
        control.rail:SetPoint("TOPLEFT", 0, -4)
        control.rail:SetPoint("BOTTOMLEFT", 0, 4)
        control.rail:SetWidth(2)
        control.rail:SetColorTexture(unpack(teal))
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
    window.detail:SetHeight(QUEST_DETAIL_HEIGHT)
    addon.CreateParchment(window.detail, true)
    window.detail.title = caption(window.detail, questTitleFont, 548)
    window.detail.title:SetPoint("TOPLEFT", 18, -12)
    window.detail.title:SetMaxLines(2)
    window.detail.story = addon.CreateQuestReader(window.detail, 546, 83)
    window.detail.story:SetPoint("TOPLEFT", window.detail.title, "BOTTOMLEFT", 0, -6)
    local rule = window.detail:CreateTexture(nil, "ARTWORK")
    rule:SetPoint("TOPLEFT", 593, -14)
    rule:SetPoint("BOTTOMLEFT", 593, 14)
    rule:SetWidth(1)
    rule:SetColorTexture(unpack(inkLine))
    window.detail.goal = caption(window.detail, "GameFontHighlight", 225)
    window.detail.goal:SetPoint("TOPRIGHT", -18, -34)
    window.detail.goal:SetMaxLines(3)
    window.detail.region = caption(window.detail, "GameFontNormal", 225)
    window.detail.region:SetPoint("TOPRIGHT", -18, -13)
    window.detail.region:SetTextColor(0.43, 0.23, 0.09)
    window.detail.region:SetShadowOffset(0, 0)
    window.detail.region:SetWordWrap(false)
    window.detail.reward = caption(window.detail, "GameFontHighlight", 225)
    window.detail.reward:SetPoint("BOTTOMRIGHT", -18, 46)
    for _, text in ipairs({window.detail.title, window.detail.goal, window.detail.reward}) do
        darkText(text)
    end
    window.route = button(window.detail, 157, function() selectQuest(window.selected, true) end)
    window.route:SetPoint("BOTTOMRIGHT", -18, 11)
    local elapsed, hoverElapsed = 0, 0
    window:SetScript("OnUpdate", function(self, delta)
        if self.cover:IsShown() then
            self.coverElapsed = self.coverElapsed + delta
            if self.coverElapsed >= 0.7 or atlasArtReady() then self.cover:Hide() end
        end
        updatePlayer(delta)
        if self.pulseElapsed and not self.cover:IsShown() then
            if self.player:IsShown() and self.pulseElapsed < 1.44 then
                local phase = (self.pulseElapsed % 0.72) / 0.72
                local size = 41 + 24 * (1 - (1 - phase) ^ 2)
                self.player.pulse:SetSize(size, size)
                self.player.pulse:SetAlpha(0.55 * math.sin(math.pi * math.sqrt(phase)))
                self.player.pulse:Show()
                self.pulseElapsed = self.pulseElapsed + delta
            else
                self.player.pulse:Hide()
                self.pulseElapsed = nil
            end
        end
        if self.dragX then
            local x, y = GetCursorPosition()
            local scale = canvas:GetEffectiveScale()
            if self.dragMoved or math.abs(x - self.pressX) + math.abs(y - self.pressY) > 5 * scale then
                self.dragMoved = true
                self.panX, self.panY = self.panX + (x - self.dragX) / scale, self.panY + (y - self.dragY) / scale
                self.dragX, self.dragY = x, y
                drawGeometry()
            end
        end
        elapsed = elapsed + delta
        if elapsed >= 0.12 then elapsed = 0; updatePositionText() end
        hoverElapsed = hoverElapsed + delta
        if hoverElapsed >= 0.035 then hoverElapsed = 0; updateHighlight() end
    end)
    window:SetScript("OnShow", function(self)
        self.pulseElapsed = 0
        playMapSound(true)
    end)
    window:SetScript("OnHide", function(self)
        self.dragX, self.pressX = nil, nil
        if self.opened then playMapSound(false) end
    end)
    window:RegisterEvent("PLAYER_REGEN_DISABLED")
    window:RegisterEvent("PLAYER_REGEN_ENABLED")
    window:RegisterEvent("QUEST_POI_UPDATE")
    if window.fog then window:RegisterEvent("FOG_OF_WAR_UPDATED") end
    if C_MapExplorationInfo and C_MapExplorationInfo.GetExploredMapTextures then
        window:RegisterEvent("MAP_EXPLORATION_UPDATED")
    end
    window:SetScript("OnEvent", function(self, event)
        if not self:IsShown() then return end
        if event == "MAP_EXPLORATION_UPDATED" then
            loadExploration()
            drawGeometry()
        elseif event == "FOG_OF_WAR_UPDATED" then
            updateFog()
        elseif event == "PLAYER_REGEN_ENABLED" or event == "QUEST_POI_UPDATE" then
            addon.RefreshAtlasQuests()
        else
            self.route:Disable()
        end
    end)
    tinsert(UISpecialFrames, window:GetName())
    window:Hide()
end

function addon.RefreshAtlasQuests()
    if not atlas or not atlas:IsShown() or InCombatLockdown() or atlas.questRefreshQueued then return end
    atlas.questRefreshQueued = true
    C_Timer.After(0.2, function()
        atlas.questRefreshQueued = nil
        if not atlas:IsShown() or InCombatLockdown() then return end
        local selected = atlas.selected
        atlas.quests = atlas.actions.quests(atlas.mapID, selected)
        if atlas.showJournal and atlas.actions.journal then atlas.journal = atlas.actions.journal() end
        atlas.selected = nil
        for _, row in ipairs(atlas.quests) do
            if selected and row.id == selected.id then atlas.selected = row; break end
        end
        atlas.selected = atlas.selected or atlas.quests[1]
        drawPins()
        drawList()
        drawGeometry()
    end)
end

function addon.OpenAtlas(mapID, row, actions)
    if not (mapID and C_Map.GetMapArtLayers and C_Map.GetMapArtLayerTextures
        and C_Map.GetMapChildrenInfo) then return false end
    if not atlas then createAtlas() end
    atlas.actions, atlas.showZones, atlas.page = actions, false, 1
    atlas.here.text:SetText(L("Моя зона"))
    atlas.hd:SetShown(ForeverQuestAdvisorHD ~= nil)
    atlas.hd.text:SetText(hdEnabled() and "HD +" or "HD")
    atlas.gameMap.text:SetText(L("Игровая карта"))
    atlas.questTab.text:SetText(L("Задания"))
    atlas.journalTab.text:SetText(L("Журнал"))
    atlas.zoneTab.text:SetText(L("Области"))
    atlas.route.text:SetText(L("Поставить метку"))
    atlas.noArt:SetText(L("Карта этой области недоступна."))
    atlas.objectiveLegend:SetText("|T" .. assets .. "AtlasObjectiveDot.tga:16:16:0:-1|t " .. L("Места выполнения"))
    atlas.cover.text:SetText(L("Карта загружается…"))
    if not setMap(mapID, row) then return false end
    atlas.opened = true
    atlas:Show()
    return true
end

function addon.CloseAtlas()
    if not atlas or not atlas:IsShown() then return false end
    atlas:Hide()
    return true
end
