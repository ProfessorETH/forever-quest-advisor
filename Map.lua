local addonName, addon = ...
local L = addon.L
local atlas
local prime
local setMap
local assets = "Interface\\AddOns\\" .. addonName .. "\\"
local localMapTextures = "Interface\\AddOns\\ForeverQuestAdvisorHD\\Textures\\"
local PAGE_SIZE = 6
local MAX_SEARCH_AREAS = 40
local MAP_WIDTH, MIN_MAP_HEIGHT, MAX_MAP_HEIGHT = 638, 354, 465
local TURN = 2 * math.pi
local AZEROTH_MAP = 947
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

-- Approximate Forever outdoor level brackets by UI map ID. No city or instance ratings.
local bands = {}
for _, group in ipairs({
    {1, 10, 1411, 1412, 1420, 1426, 1429, 1438},
    {1, 12, 2521},
    {10, 20, 1421, 1432, 1436, 1439},
    {10, 25, 1413},
    {15, 25, 1433},
    {15, 27, 1442},
    {18, 30, 1431, 1440},
    {20, 30, 1424, 1437},
    {25, 35, 1441},
    {30, 40, 1416, 1417, 1443},
    {30, 45, 1434},
    {35, 45, 1418, 1435, 1445, 2548, 2652},
    {40, 50, 1425, 1444, 1446},
    {43, 50, 1427},
    {45, 55, 1419, 1447},
    {48, 55, 1448, 1449},
    {50, 58, 1428},
    {51, 58, 1422},
    {53, 60, 1423},
    {55, 60, 1430, 1451, 1452, 2482},
}) do
    for i = 3, #group do bands[group[i]] = {low = group[1], high = group[2]} end
end

local function buildEntryLevels()
    local db = addon.questDB
    if not db then return end
    for id, q in pairs(db.quests) do
        if q[4] ~= 1 then
            for _, entity in ipairs(q[6]) do
                local source = db.entities[entity]
                for _, point in ipairs(source and source[2] or {}) do
                    local b = bands[point[1]]
                    if b and q[1] >= b.low and q[1] <= b.high then
                        b.sample = b.sample or {}
                        b.sample[id] = math.max(q[1] - 1, q[2])
                    end
                end
            end
        end
    end
    for _, b in pairs(bands) do
        local levels = {}
        for _, level in pairs(b.sample or {}) do levels[#levels+1] = level end
        table.sort(levels)
        -- Lower quartile of solo quest starts, allowing one level above the hero.
        local entry = #levels >= 10 and levels[math.floor(#levels / 4) + 1] or b.low + 2
        b.start = b.low == 1 and 1 or math.max(b.low, math.min(b.high, entry))
        b.sample = nil
    end
end

function addon.levelBands()
    if not bands[1411].start then buildEntryLevels() end
    return bands
end

function addon.levelZone(ctx)
    if not bands[1411].start then buildEntryLevels() end
    local best,score
    for id,b in pairs(bands) do
        local info=C_Map.GetMapInfo(id)
        if info and b.start and ctx.level>=b.start and ctx.level<=b.high then
            local value=math.abs(ctx.level-(b.low+b.high)/2)-(ctx.map==id and 2 or 0)
            if not best or value<score or (value==score and id<best) then best,score=id,value end
        end
    end
    return best
end
local function zoneAdvice(id, paper)
    local b = bands[id]
    if not b then return end
    if not b.start then buildEntryLevels() end
    if not b.start then return end
    local level = known(UnitLevel("player")) or 0
    local state, ink
    if level > b.high then state, ink = "Перерос", paper and "67594a" or "c6b8a5"
    elseif level < b.low then state, ink = "Рано", paper and "912617" or "ff8972"
    elseif level < b.start then state, ink = "Сложно", paper and "814112" or "ffc263"
    else state, ink = "По уровню", paper and "175338" or "77e2ae" end
    local span = ("%d–%d"):format(b.low, b.high)
    local advice = L("Соло с ~%d"):format(b.start)
    return span, advice .. "   |cff" .. ink .. L(state) .. "|r"
end

local function zoneHeading(info)
    local span, advice = zoneAdvice(info.mapID)
    if span then return info.name .. "   " .. span, advice end
    local parent = info.parentMapID and info.parentMapID > 0 and C_Map.GetMapInfo(info.parentMapID)
    return parent and (parent.name .. " › " .. info.name) or info.name
end

local function updateZoneTitle(info)
    local title, advice = zoneHeading(info)
    atlas.zone:SetFontObject(advice and GameFontNormal or GameFontNormalLarge)
    atlas.zone:SetPoint("LEFT", atlas.up, "RIGHT", 10, advice and 7 or 0)
    atlas.zone:SetText(title)
    if not advice and atlas.zone.IsTruncated and atlas.zone:IsTruncated() then atlas.zone:SetText(info.name) end
    atlas.entry:SetText(advice or "")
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
    if not onPaper and addon.Events then addon.Events.decorate(control,"button") end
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

local questPinColors = {{0.37, 1, 0.53}, {1, 0.76, 0.27}, {0.72, 0.76, 0.80}}
local priorityInk = {{0.10, 0.35, 0.22}, {0.50, 0.28, 0.07}, {0.31, 0.30, 0.29}}

local function offerPinColor(row)
    if not row.active and not row.ready and row.liveOffer then return questPinColors[row.priority] end
end

local function drawQuestGlyph(texture, row)
    local color = offerPinColor(row)
    texture:SetTexture(questGlyph(row), nil, nil, "LINEAR")
    texture:SetDesaturated(color ~= nil)
    texture:SetVertexColor(unpack(color or {1, 1, 1}))
end

local function questTitle(row)
    if row.level and row.level > 0 then return ("[%d] %s"):format(row.level, row.title) end
    return row.title
end

local function addPriorityTooltip(row)
    if atlas.actions.describe then
        local goal = atlas.actions.describe(row)
        if goal and goal ~= "" then GameTooltip:AddLine(goal, 1, 0.88, 0.62, true) end
    end
    if not row.priorityReason or not row.priorityLabel then return end
    local color = questPinColors[row.priority] or {1, 1, 1}
    GameTooltip:AddLine(row.priorityLabel .. " / " .. row.priorityShort, unpack(color))
    GameTooltip:AddLine(row.priorityReason, 0.92, 0.92, 0.92, true)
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

-- Only thin the display. Navigation still follows every surveyed road node.
function addon.AtlasTurnLayout(turns,map,width,height)
    local marks={}
    if not turns or not map or width<=0 or height<=0 then return marks end
    local continent,north,west,south,east
    if turns[1] and (turns[1].node or turns[1].personal) then
        local c,a=C_Map.GetWorldPosFromMapPos(map,CreateVector2D(0,0))
        local _,b=C_Map.GetWorldPosFromMapPos(map,CreateVector2D(1,1))
        if (not a or not b) and addon.RoadWorld then
            c,a=addon.RoadWorld(map,CreateVector2D(0,0))
            _,b=addon.RoadWorld(map,CreateVector2D(1,1))
        end
        if not a or not b then return marks end
        continent=c
        north,west=a:GetXY()
        south,east=b:GetXY()
        if north==south or west==east then return marks end
    end
    for i,p in ipairs(turns) do
        local x,y,number
        if p.node or p.personal then
            if continent and p.continent==continent and p.world then
                local n,w=p.world:GetXY()
                x,y=(w-west)/(east-west),(n-north)/(south-north)
            end
        elseif p.map==map and p.x and p.y then
            x,y,number=p.x/100,p.y/100,i
        end
        if x and y and x>=0 and x<=1 and y>=0 and y<=1 then
            x,y=x*width,y*height
            local clear=true
            for _,m in ipairs(marks) do
                local gap=(number or m.number) and 25 or 13
                if (x-m.x)^2+(y-m.y)^2<gap*gap then clear=false;break end
            end
            if clear then
                marks[#marks+1]={x=x,y=y,number=number}
                if #marks==48 then break end
            end
        end
    end
    return marks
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

local function revealOverlays(mapID)
    local artID = C_Map.GetMapArtID and C_Map.GetMapArtID(mapID)
    return addon.mapOverlays and addon.mapOverlays[artID]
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
    if not ForeverQuestAdvisorDB.hideAtlasReveal then
        for _, area in ipairs(revealOverlays(mapID) or {}) do addFiles(area[5]) end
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
    local pieces, exploredAreas = {}, {}
    local layer = atlas.layer
    local overlays = layer and revealOverlays(atlas.mapID)
    local reveal = not ForeverQuestAdvisorDB.hideAtlasReveal
    atlas.reveal:SetShown(overlays ~= nil)
    atlas.reveal.text:SetAlpha(reveal and 1 or 0.58)
    local function append(areaWidth, areaHeight, offsetX, offsetY, files, sublevel, tint)
        local columns = math.ceil(areaWidth / layer.tileWidth)
        for i, file in ipairs(files) do
            local x = ((i - 1) % columns) * layer.tileWidth
            local y = math.floor((i - 1) / columns) * layer.tileHeight
            local width = math.min(layer.tileWidth, areaWidth - x)
            local height = math.min(layer.tileHeight, areaHeight - y)
            if width > 0 and height > 0 then
                local texture = tileTexture(atlas.explored, #pieces + 1, "ARTWORK", sublevel)
                -- Exploration masks depend on the exact native alpha at their edges.
                setMapTile(texture, file, true)
                texture:SetVertexColor(tint, tint, tint)
                texture:Show()
                pieces[#pieces + 1] = {
                    x = offsetX + x, y = offsetY + y, width = width, height = height,
                    fileWidth = paddedSize(width), fileHeight = paddedSize(height),
                }
            end
        end
    end
    local function areaKey(width, height, x, y)
        return width .. ":" .. height .. ":" .. x .. ":" .. y
    end
    local getExplored = C_MapExplorationInfo and C_MapExplorationInfo.GetExploredMapTextures
    if layer and getExplored then
        for _, area in ipairs(getExplored(atlas.mapID) or {}) do
            if not area.isShownByMouseOver and area.fileDataIDs and area.textureWidth > 0 and area.textureHeight > 0 then
                exploredAreas[areaKey(area.textureWidth, area.textureHeight, area.offsetX, area.offsetY)] = true
                append(area.textureWidth, area.textureHeight, area.offsetX, area.offsetY,
                    area.fileDataIDs, area.isDrawOnTopLayer and 1 or 0, 1)
            end
        end
    end
    if reveal and overlays then
        for _, area in ipairs(overlays) do
            local width, height, x, y, files = unpack(area)
            if not exploredAreas[areaKey(width, height, x, y)] then
                append(width, height, x, y, files, -1, 0.73)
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

local function layoutSearchAreas()
    local width, height = atlas.art:GetWidth(), atlas.art:GetHeight()
    -- Collection markers share the quest layer and scale with the map.
    local path=atlas.gatherPath or {}
    atlas.gatherLines=atlas.gatherLines or {}
    atlas.gatherNumbers=atlas.gatherNumbers or {}
    for i,p in ipairs(path) do
        local n=atlas.gatherNumbers[i]
        if not n then
            n=caption(atlas.searchLayer,"GameFontNormalSmall",24)
            n:SetJustifyH("CENTER")
            n:SetShadowOffset(1,-1)
            atlas.gatherNumbers[i]=n
        end
        n:ClearAllPoints()
        n:SetPoint("CENTER",atlas.art,"TOPLEFT",p.x*width/100,10-p.y*height/100)
        n:SetText(i)
        n:SetShown(i<=2 or width>=1800)
        if i>1 then
            local line=atlas.gatherLines[i]
            if not line then
                line=atlas.searchLayer:CreateLine(nil,"BACKGROUND")
                line:SetThickness(1.6)
                line:SetColorTexture(.38,1,.82,.78)
                atlas.gatherLines[i]=line
            end
            local prev=path[i-1]
            line:SetStartPoint("TOPLEFT",atlas.art,prev.x*width/100,-prev.y*height/100)
            line:SetEndPoint("TOPLEFT",atlas.art,p.x*width/100,-p.y*height/100)
            line:Show()
        end
    end
    for i=#path+1,#atlas.gatherNumbers do
        atlas.gatherNumbers[i]:Hide()
        if atlas.gatherLines[i] then atlas.gatherLines[i]:Hide() end
    end
    for _, texture in ipairs(atlas.searchAreas) do
        if texture.spot then
            if texture.spot.site then
                local size=texture.spot.stop==1 and 14 or 9
                texture:SetSize(size,size)
            else texture:SetSize(width * 0.091, height * 0.135) end
            place(texture, texture.spot.x / 100, texture.spot.y / 100)
        end
    end
end

local function landmarkVisible()
    return atlas.layer and not (ForeverQuestAdvisorDB and ForeverQuestAdvisorDB.hideAtlasLandmarks)
end

local landmarkIcons = {
    ["Полётка"] = "Interface\\Icons\\Ability_Mount_Gryphon_01",
    ["Дирижабль"] = "Interface\\Icons\\INV_Misc_EngGizmos_02",
    ["Корабль"] = "Interface\\Icons\\INV_Misc_Map_01",
    ["Подземный поезд"] = "Interface\\Icons\\INV_Misc_Gear_01",
    ["Воздушный корабль"] = "Interface\\Icons\\INV_Misc_EngGizmos_02",
    ["Портал"] = "Interface\\Icons\\Spell_Arcane_PortalStormWind",
    ["Вход в подземелье"] = "Interface\\Icons\\INV_Misc_Key_03",
}

local landmarkAtlases = {
    ["Полётка"] = "TaxiNode_Neutral",
    ["Дирижабль"] = "Vehicle-Air-Horde",
    ["Воздушный корабль"] = "Vehicle-Air-Unoccupied",
    ["Корабль"] = "FlightMasterFerry",
    ["Подземный поезд"] = "poi-door-arrow-up",
    ["Переход"] = "poi-door-arrow-up",
    ["Портал"] = "PortalPurple",
    ["Вход в подземелье"] = "Dungeon",
}

local function landmarkPosition(origin, map, x, y, depth)
    if origin == map then return x, y end
    if not C_Map.GetMapRectOnMap then return end
    local left, right, top, bottom = C_Map.GetMapRectOnMap(origin, map)
    left, right, top, bottom = known(left), known(right), known(top), known(bottom)
    if left and right and top and bottom and right > left and bottom > top then
        return left + (right - left) * x, top + (bottom - top) * y
    end
    local info = C_Map.GetMapInfo(origin)
    local parent = info and info.parentMapID
    if depth ~= 0 and parent and parent > 0 and parent ~= origin then
        local px, py = landmarkPosition(origin, parent, x, y, 0)
        if px then return landmarkPosition(parent, map, px, py, (depth or 3) - 1) end
    end
end

local function createLandmarkPin()
    local pin = CreateFrame("Button", nil, atlas.art)
    pin:SetFrameLevel(atlas.art:GetFrameLevel() + 2)
    pin:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    pin.icon = pin:CreateTexture(nil, "ARTWORK")
    pin.icon:SetAllPoints()
    pin.label = caption(pin, "GameFontNormalSmall", 110)
    pin.label:SetPoint("TOP", pin, "BOTTOM", 0, 0)
    pin.label:SetJustifyH("CENTER")
    pin.label:SetWordWrap(false)
    pin.label:SetShadowColor(0, 0, 0, 1)
    pin.label:SetShadowOffset(1, -1)
    pin.label:Hide()
    pin:SetScript("OnEnter", function(self)
        local mark = self.mark
        if not mark then return end
        self:SetAlpha(1)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(mark.destination and L(mark.kind) or mark.name)
        if mark.destination then
            GameTooltip:AddLine(L("Куда") .. "  " .. mark.destination, 0.94, 0.76, 0.48)
        elseif mark.name ~= L(mark.kind) then
            GameTooltip:AddLine(L(mark.kind), 0.94, 0.76, 0.48)
        end
        if mark.undiscovered then GameTooltip:AddLine(L("Полётка не открыта"), 1, 0.74, 0.36) end
        if mark.origin ~= atlas.mapID then
            local origin = C_Map.GetMapInfo(mark.origin)
            if origin then GameTooltip:AddLine(origin.name, 0.89, 0.87, 0.81) end
        end
        if mark.description and mark.description ~= "" then
            GameTooltip:AddLine(mark.description, 0.89, 0.87, 0.81, true)
        end
        if mark.kind=="Полётка" then GameTooltip:AddLine(L("ЛКМ — вести к полётке"),.48,1,.76)
        elseif mark.link then GameTooltip:AddLine(L("ЛКМ — открыть карту назначения"), 0.87, 0.76, 0.57) end
        GameTooltip:AddLine(L("ПКМ — поставить метку"), 0.87, 0.76, 0.57)
        GameTooltip:Show()
    end)
    pin:SetScript("OnLeave", function(self)
        self:SetAlpha(self.mark and self.mark.undiscovered and 0.63 or 0.9)
        GameTooltip_Hide()
    end)
    pin:SetScript("OnClick", function(self, mouse)
        local mark = self.mark
        if not mark then return end
        if mouse=="LeftButton" and mark.kind=="Полётка" and atlas.actions.flight then
            GameTooltip_Hide()
            atlas.actions.flight(mark)
        elseif mouse == "LeftButton" and mark.link then
            GameTooltip_Hide()
            setMap(mark.link)
        elseif mouse == "RightButton" and not InCombatLockdown() and atlas.actions.mark then
            atlas.actions.mark(mark.origin, mark.originX, mark.originY)
        end
    end)
    return pin
end

local function refreshLandmarks()
    if not landmarkVisible() or (InCombatLockdown() and atlas.landmarkMap ~= atlas.mapID) then
        for _, pin in ipairs(atlas.landmarks) do pin:Hide() end
        return
    end
    if InCombatLockdown() then return end
    atlas.landmarkMap = atlas.mapID
    local map, count, seen, main, labels = atlas.mapID, 0, {}, {}, {}
    local mapInfo = C_Map.GetMapInfo(map)
    local mapType = mapInfo and mapInfo.mapType or 3
    local function add(info, kind, fallbackAtlas, name, link, undiscovered, origin, isFallback)
        if not info then return end
        origin = origin or map
        local originX, originY = coordinates(known(info.position))
        if type(originX) ~= "number" or type(originY) ~= "number" then return end
        local x, y = landmarkPosition(origin, map, originX, originY)
        if type(x) ~= "number" or type(y) ~= "number" or x < 0 or y < 0 or x > 1 or y > 1 then return end
        local title = known(info.name) or name or L(kind)
        local key = ("%s:%d:%d"):format(title, math.floor(x * 1000), math.floor(y * 1000))
        if seen[key] then return end
        if isFallback then
            for _, mark in ipairs(main) do
                if math.abs(mark.x - x) < 0.016 and math.abs(mark.y - y) < 0.016
                    and ((link and link == mark.link) or (not link and kind == mark.kind)) then return end
            end
        end
        seen[key] = true
        count = count + 1
        local pin = atlas.landmarks[count] or createLandmarkPin()
        atlas.landmarks[count] = pin
        pin.mark = {x = x, y = y, name = title, kind = kind, link = link, undiscovered = undiscovered,
            origin = origin, originX = originX, originY = originY, description = known(info.description),
            destination = link and name}
        if not isFallback then main[#main + 1] = pin.mark end
        local glyph = known(info.atlasName)
        if not (glyph and useAtlas(pin.icon, glyph)) then
            local index = known(info.textureIndex)
            if index and POIButtonUtil and POIButtonUtil.GetPOITextureCoords then
                pin.icon:SetTexture("Interface\\Minimap\\POIIcons")
                pin.icon:SetTexCoord(POIButtonUtil.GetPOITextureCoords(index))
            else
                local icon = fallbackAtlas or landmarkAtlases[kind]
                if not (icon and useAtlas(pin.icon, icon)) then
                    pin.icon:SetTexture(landmarkIcons[kind] or (assets .. "AtlasQuestBadge.tga"))
                    pin.icon:SetTexCoord(0, 1, 0, 1)
                end
            end
        end
        local size = kind == "Полётка" and 24 or 21
        pin:SetSize(size, size)
        local labelTransport = mapType > 2 and (kind == "Дирижабль" or kind == "Корабль" or kind == "Воздушный корабль")
        if labelTransport then
            for _, label in ipairs(labels) do
                if label.kind == kind and math.abs(label.x - x) < 0.085 and math.abs(label.y - y) < 0.05 then
                    labelTransport = false
                    break
                end
            end
        end
        if labelTransport then
            labels[#labels + 1] = pin.mark
            pin.label:SetText(L(kind))
        end
        pin.label:SetShown(not not labelTransport)
        pin:SetAlpha(undiscovered and 0.63 or 0.9)
        pin:Show()
        place(pin, x, y)
    end
    local faction = UnitFactionGroup("player")
    local function flightPoints(origin)
        if not (C_TaxiMap and C_TaxiMap.GetTaxiNodesForMap) then return end
        local factions = Enum and Enum.FlightPathFaction
        for _, node in ipairs(C_TaxiMap.GetTaxiNodesForMap(origin) or {}) do
            local side = known(node.faction)
            if not factions or not side or (side ~= factions.Horde and side ~= factions.Alliance)
                or (side == factions.Horde and faction == "Horde")
                or (side == factions.Alliance and faction == "Alliance") then
                local undiscovered = known(node.isUndiscovered)
                local glyph = undiscovered and "TaxiNode_Undiscovered"
                    or (factions and side == factions.Horde and "TaxiNode_Horde")
                    or (factions and side == factions.Alliance and "TaxiNode_Alliance")
                add(node, "Полётка", glyph, nil, nil, undiscovered, origin)
            end
        end
    end
    local function dungeonEntrances(origin)
        if not (C_EncounterJournal and C_EncounterJournal.GetDungeonEntrancesForMap) then return end
        for _, entrance in ipairs(C_EncounterJournal.GetDungeonEntrancesForMap(origin) or {}) do
            local name = EJ_GetInstanceInfo and EJ_GetInstanceInfo(entrance.journalInstanceID)
            add(entrance, "Вход в подземелье", known(entrance.isRaid) and "Raid" or nil, known(name), nil, nil, origin)
        end
    end
    if mapType > 1 then
        flightPoints(map)
        local noFlights = count == 0
        local beforeDungeons = count
        dungeonEntrances(map)
        local noDungeons = count == beforeDungeons
        if mapType == 2 and C_Map.GetMapRectOnMap and (noFlights or noDungeons) then
            for _, zone in ipairs(atlas.zones) do
                if noFlights then flightPoints(zone.mapID) end
                if noDungeons then dungeonEntrances(zone.mapID) end
            end
        end
    end
    if C_Map.GetMapLinksForMap then
        for _, link in ipairs(C_Map.GetMapLinksForMap(map) or {}) do
            local destination = known(link.linkedUiMapID)
            local info = destination and C_Map.GetMapInfo(destination)
            local icon = (known(link.atlasName) or ""):lower()
            local kind = (icon:find("zeppelin", 1, true) or icon:find("vehicle-air-horde", 1, true)) and "Дирижабль"
                or (icon:find("vehicle-air", 1, true) and "Воздушный корабль")
                or ((icon:find("ship", 1, true) or icon:find("boat", 1, true) or icon:find("ferry", 1, true)) and "Корабль")
                or "Переход"
            add(link, kind, nil, info and info.name, destination)
        end
    end
    if C_AreaPoiInfo and C_AreaPoiInfo.GetAreaPOIForMap and C_AreaPoiInfo.GetAreaPOIInfo then
        for _, id in ipairs(C_AreaPoiInfo.GetAreaPOIForMap(map) or {}) do
            add(C_AreaPoiInfo.GetAreaPOIInfo(map, id), "Ориентир")
        end
    end
    for _, record in ipairs(addon.worldLandmarks or {}) do
        local origin, x, y, kind, link, side, title = unpack(record, 1, 7)
        if (not side or side == faction)
            and (origin == map or (kind ~= "Переход" and mapType <= 2 and (link or mapType == 2))) then
            local destination = link and C_Map.GetMapInfo(link)
            local name = (title and L(title)) or (destination and destination.name)
            local icon = kind == "Воздушный корабль" and side and ("Vehicle-Air-" .. side) or nil
            if kind == "Полётка" and side then icon = "TaxiNode_" .. side end
            add({position = {x = x / 100, y = y / 100}}, kind, icon, name, link, nil, origin, true)
        end
    end
    for i = count + 1, #atlas.landmarks do
        atlas.landmarks[i].mark = nil
        atlas.landmarks[i]:Hide()
    end
end

local gossipPoiForMap = C_GossipInfo and (C_GossipInfo.GetPoiForUiMapID or C_GossipInfo.GetGossipPoiForUiMapID)
local gossipPoiInfo = C_GossipInfo and (C_GossipInfo.GetPoiInfo or C_GossipInfo.GetGossipPoiInfo)

local function refreshGuardPin()
    if not (gossipPoiForMap and gossipPoiInfo) then return end
    local map = atlas.mapID
    local id = atlas.layer and known(gossipPoiForMap(map))
    local info = id and id > 0 and gossipPoiInfo(map, id)
    local x, y = coordinates(info and known(info.position))
    local pin = atlas.guardPin
    if not (x and y and x >= 0 and x <= 1 and y >= 0 and y <= 1) then
        if pin then pin.mark = nil; pin:Hide() end
        return
    end
    if not pin then
        pin = createLandmarkPin()
        atlas.guardPin = pin
        pin:SetSize(24, 24)
        pin:SetFrameLevel(atlas.art:GetFrameLevel() + 4)
    end
    local index = known(info.textureIndex)
    if index and POIButtonUtil and POIButtonUtil.GetPOITextureCoords then
        pin.icon:SetTexture("Interface\\Minimap\\POIIcons")
        pin.icon:SetTexCoord(POIButtonUtil.GetPOITextureCoords(index))
    else
        pin.icon:SetTexture("Interface\\Icons\\INV_BannerPVP_01")
        pin.icon:SetTexCoord(0, 1, 0, 1)
    end
    pin.mark = {x = x, y = y, name = known(info.name) or L("Ориентир"), kind = "Ориентир",
        origin = map, originX = x, originY = y}
    place(pin, x, y)
    pin:Show()
end

local function refreshCorpse()
    if not atlas.corpse then return end
    local marker = atlas.corpse
    local position
    if atlas.layer and UnitIsDeadOrGhost("player") then
        position = known(C_DeathInfo.GetCorpseMapPosition(atlas.mapID))
    end
    local x, y = coordinates(position)
    if type(x) == "number" and type(y) == "number" and x >= 0 and x <= 1 and y >= 0 and y <= 1 then
        marker.x, marker.y = x, y
        place(marker, x, y)
        marker:Show()
    else
        marker.x, marker.y = nil, nil
        marker:Hide()
    end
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
    for _, pin in ipairs(atlas.landmarks) do
        if pin:IsShown() and pin.mark then place(pin, pin.mark.x, pin.mark.y) end
    end
    if atlas.guardPin and atlas.guardPin.mark then
        place(atlas.guardPin, atlas.guardPin.mark.x, atlas.guardPin.mark.y)
    end
    layoutSearchAreas()
    if atlas.player.x then place(atlas.player, atlas.player.x, atlas.player.y) end
    if atlas.corpse and atlas.corpse.x then place(atlas.corpse, atlas.corpse.x, atlas.corpse.y) end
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
    if atlas.hoverQuest == pin.row.id or (atlas.selected and pin.row.id == atlas.selected.id) then return 1 end
    return pin.row.active and not pin.row.ready and 0.8 or 0.92
end

local function updatePinFocus()
    for _, pin in ipairs(atlas.pins) do
        if pin.row then
            local selected = atlas.hoverQuest == pin.row.id or (atlas.selected and pin.row.id == atlas.selected.id)
            local size = (pin.row.liveOffer or pin.row.ready) and 27 or 23
            size = selected and (size + 7) or size
            pin.icon:SetSize(size, size)
            pin.status:SetSize(selected and 20 or 16, selected and 20 or 16)
            pin:SetAlpha(pinAlpha(pin))
            local level = offerPinColor(pin.row) and (6 - pin.row.priority) or 2
            pin:SetFrameLevel(atlas.art:GetFrameLevel() + (selected and 7 or level))
            pin.icon:SetTexture(assets .. (selected and "AtlasQuestBadgeSelected.tga" or "AtlasQuestBadge.tga"))
            pin.glyph:SetTextColor(1, selected and 0.91 or 0.79, selected and 0.64 or 0.49)
        end
    end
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
    local count, seen = 0, {}
    local points = row and row.active and not row.ready and atlas.layer and row.objectiveSpots or {}
    atlas.gatherPath=points.gatherPath and points.gatherPath[1].map==atlas.mapID and points.gatherPath or nil
    for _, spot in ipairs(points) do
        if spot.map == atlas.mapID then
            local cell = spot.site or ("%d:%d"):format(math.floor(spot.x / 3), math.floor(spot.y / 4))
            if not seen[cell] then
                seen[cell] = true
                count = count + 1
                local area = atlas.searchAreas[count]
                if not area then
                    area = atlas.searchLayer:CreateTexture(nil, "ARTWORK")
                    area:SetTexture(assets .. "AtlasSearchArea.tga", nil, nil, "LINEAR")
                    area:SetVertexColor(0.26, 0.68, 0.77, 0.42)
                    atlas.searchAreas[count] = area
                end
                area:SetTexture(assets .. (spot.site and "AtlasObjectiveDot.tga" or "AtlasSearchArea.tga"))
                if spot.site then
                    area:SetVertexColor(1,spot.stop==1 and .8 or 1,spot.stop==1 and .28 or 1,spot.visited and .4 or 1)
                else area:SetVertexColor(.26,.68,.77,.42) end
                area.spot = spot
                area:Show()
                if count >= (atlas.gatherPath and 200 or MAX_SEARCH_AREAS) then break end
            end
        end
    end
    for i = count + 1, #atlas.searchAreas do
        atlas.searchAreas[i].spot = nil
        atlas.searchAreas[i]:Hide()
    end
    atlas.objectiveLegend:SetText(L(atlas.gatherPath and "Порядок обхода. Увеличь карту." or "Примерная область поиска"))
    atlas.objectiveLegend:SetShown(count > 0)
    layoutSearchAreas()
end

local function displayedRows()
    if atlas.showZones then return atlas.zones end
    if not atlas.showJournal then return atlas.quests end
    if atlas.journalFilter == "all" then return atlas.journal end
    local rows = {}
    for _, row in ipairs(atlas.journal) do
        if (row.ready == true) == (atlas.journalFilter == "ready") then rows[#rows + 1] = row end
    end
    return rows
end

local function selectedQuest(id, includeJournal)
    if not id then return end
    for _, row in ipairs(atlas.quests) do
        if row.id == id then return row end
    end
    if includeJournal and atlas.showJournal then
        for _, row in ipairs(atlas.journal) do
            if row.id == id then return atlas.actions.locate and atlas.actions.locate(row) or row end
        end
    end
end

local function showSelectedPage()
    if atlas.showZones or not atlas.selected then return end
    for i, row in ipairs(displayedRows()) do
        if row.id == atlas.selected.id then
            atlas.page = math.ceil(i / PAGE_SIZE)
            return
        end
    end
end

local function drawList()
    local rows = displayedRows()
    atlas.questTab.text:SetAlpha((atlas.showZones or atlas.showJournal) and 0.72 or 1)
    atlas.zoneTab.text:SetAlpha(atlas.showZones and 1 or 0.72)
    atlas.journalTab.text:SetAlpha(atlas.showJournal and 1 or 0.72)
    atlas.questTab.accent:SetShown(not atlas.showZones and not atlas.showJournal)
    atlas.zoneTab.accent:SetShown(atlas.showZones)
    atlas.journalTab.accent:SetShown(atlas.showJournal)
    local ready, total = 0, 0
    if atlas.showJournal then
        total = #atlas.journal
        for _, row in ipairs(atlas.journal) do if row.ready then ready = ready + 1 end end
    end
    local counts = {all = total, ready = ready, work = total - ready}
    for _, filter in ipairs(atlas.journalFilters) do
        filter:SetShown(atlas.showJournal)
        filter.text:SetText(("%s %d"):format(L(filter.caption), counts[filter.key]))
        filter.accent:SetShown(atlas.journalFilter == filter.key)
    end
    local hasRatedOffers = false
    for _, pin in ipairs(atlas.pins) do
        pin:SetShown(not atlas.showZones and atlas.layer ~= nil and pin.row ~= nil)
        if pin:IsShown() and offerPinColor(pin.row) then hasRatedOffers = true end
    end
    atlas.priorityLegend:SetShown(hasRatedOffers and not atlas.showJournal)
    updatePinFocus()
    local pages = math.max(1, math.ceil(#rows / PAGE_SIZE))
    atlas.page = math.max(1, math.min(atlas.page, pages))
    atlas.range:SetText(pages > 1 and ("%d / %d"):format(atlas.page, pages) or "")
    atlas.previous:SetShown(pages > 1)
    atlas.next:SetShown(pages > 1)
    atlas.previous:SetEnabled(atlas.page > 1)
    atlas.next:SetEnabled(atlas.page < pages)
    atlas.empty:SetPoint("TOPLEFT", 10, atlas.showJournal and -68 or -43)
    atlas.empty:SetText(#rows == 0 and (atlas.showJournal and L("В этой группе нет заданий.") or (not atlas.showZones
        and L("На этой карте пока нет целей. Открой «Журнал», чтобы найти задание в другой зоне.")
        or L("На этой карте пока нет целей."))) or "")
    for i, control in ipairs(atlas.rows) do
        control:SetPoint("TOPLEFT", 5, (atlas.showJournal and -59 or -36) - (i - 1) * 44)
        local row = rows[(atlas.page - 1) * PAGE_SIZE + i]
        control.row = row
        control:SetShown(row ~= nil)
        if row then
            control.mark:SetShown(atlas.showZones)
            control.icon:SetShown(not atlas.showZones)
            if not atlas.showZones then drawQuestGlyph(control.icon, row) end
            control.text:SetText(atlas.showZones and row.name or questTitle(row))
            local mapID = row.spot and row.spot.map or row.mapID
            local map = atlas.showJournal and mapID and C_Map.GetMapInfo(mapID)
            local xp = not atlas.showZones and atlas.actions.listXP and atlas.actions.listXP(row) or ""
            local tone = not atlas.showZones and (row.ready and priorityInk[1] or priorityInk[row.priority])
            local goal = row.spot and row.spot.objective or (row.pending and row.pending[1])
            local progress = goal and goal:match("%d+%s*/%s*%d+")
            local action = not atlas.showZones and (row.ready and L("Сдать") or (row.active and (progress or L("В работе")))
                or (row.liveOffer and L("Взять")) or L("Проверить цель"))
            local summary = not atlas.showZones and (map and map.name or
                (row.ready and row.spot and row.spot.npc) or
                (row.active and not row.ready and goal and goal:gsub("%s*:?%s*%d+%s*/%s*%d+%s*$", "")) or row.priorityShort)
            if row.ready and summary == row.priorityShort then summary = nil end
            if not atlas.showJournal and row.active and not row.ready and row.group then summary = L("Нужна группа") end
            if atlas.showZones then action, summary = zoneAdvice(row.mapID, true) end
            if summary == action then summary = nil end
            control.action:SetWidth(102)
            control.action:SetText(action or "")
            local actionWidth = action and math.min(102, math.ceil(control.action:GetStringWidth())) or 0
            control.action:SetWidth(actionWidth)
            control.summary:SetText(summary or "")
            control.summary:SetWidth((xp ~= "" and 126 or 185) - actionWidth)
            control.reward:SetText(xp)
            control.rewardPaper:SetShown(xp ~= "")
            if tone then control.action:SetTextColor(unpack(tone)) else darkText(control.action) end
            local selected = not atlas.showZones and atlas.selected and atlas.selected.id == row.id
            control.active:SetShown(not not selected)
            control.rail:SetShown(not not selected)
            control.text:SetFontObject(selected and GameFontNormal or GameFontHighlight)
            darkText(control.text)
            if selected then control.text:SetTextColor(0.10, 0.25, 0.16) end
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
        atlas.detail.title:SetText(questTitle(row))
        local mapID = row.spot and row.spot.map or row.mapID
        local map = mapID and C_Map.GetMapInfo(mapID)
        atlas.detail.region:SetText(map and (map.name .. (not row.spot and (" / " .. L("Точная точка неизвестна")) or ""))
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
    showSelectedPage()
    drawList()
end

local function questClick(row, mouse, fromList)
    if not row then return end
    if mouse ~= "RightButton" or IsShiftKeyDown() or not row.active or InCombatLockdown() then
        return selectQuest(row, mouse == "RightButton", fromList)
    end
    local q = C_QuestLog
    local index = q.GetLogIndexForQuestID(row.id)
    local entry = index and index > 0 and q.GetInfo(index)
    if not entry or entry.questID ~= row.id or entry.isHeader
        or (q.CanAbandonQuest and not q.CanAbandonQuest(row.id)) then
        return selectQuest(row, true)
    end
    local menu = atlas.questMenu
    if not menu then
        menu = CreateFrame("Frame", nil, atlas)
        atlas.questMenu = menu
        menu:SetSize(236, 88)
        menu:SetFrameStrata("TOOLTIP")
        menu:SetClampedToScreen(true)
        menu:EnableMouse(true)
        fill(menu, "BACKGROUND", {0.11, 0.075, 0.04, 1})
        menu.title = caption(menu, "GameFontNormal", 216)
        menu.title:SetPoint("TOPLEFT", 10, -8)
        menu.title:SetWordWrap(false)
        local route = button(menu, 224, function()
            menu:Hide()
            if not menu.confirm then selectQuest(menu.quest, true) end
        end)
        route:SetPoint("TOP", 0, -28)
        menu.route = route
        local drop = button(menu, 224, function()
            if InCombatLockdown() then menu:Hide(); return end
            if not menu.confirm then
                menu.confirm = true
                menu:SetHeight(158)
                menu.title:SetWordWrap(true)
                menu.title:SetText(L("Отказаться от задания «%s»? Прогресс и предметы задания могут быть потеряны."):format(menu.nameText))
                menu:SetHeight(math.max(158, menu.title:GetStringHeight() + 76))
                menu.route:ClearAllPoints()
                menu.route:SetPoint("BOTTOM", 0, 6)
                menu.route.text:SetText(CANCEL)
                menu.drop:ClearAllPoints()
                menu.drop:SetPoint("BOTTOM", 0, 34)
                menu.drop.text:SetText(YES)
                return
            end
            menu:Hide()
            StaticPopupDialogs.FQA_ABANDON.OnAccept(nil, {id=menu.quest.id, title=menu.nameText})
        end)
        drop:SetPoint("TOP", 0, -56)
        drop.text:SetTextColor(1, 0.47, 0.35)
        menu.drop = drop
        menu:RegisterEvent("GLOBAL_MOUSE_DOWN")
        menu:RegisterEvent("PLAYER_REGEN_DISABLED")
        menu:SetScript("OnEvent", function(self, event)
            if event == "PLAYER_REGEN_DISABLED" or not self:IsMouseOver() then self:Hide() end
        end)
    end
    GameTooltip:Hide()
    menu.quest, menu.nameText = row, entry.title
    menu.confirm = false
    menu:SetHeight(88)
    menu.title:SetWordWrap(false)
    menu.route:ClearAllPoints()
    menu.route:SetPoint("TOP", 0, -28)
    menu.drop:ClearAllPoints()
    menu.drop:SetPoint("TOP", 0, -56)
    menu.title:SetText(entry.title)
    menu.route.text:SetText(L("Поставить метку"))
    menu.drop.text:SetText(L("Отказаться"))
    local x, y = GetCursorPosition()
    local scale = menu:GetEffectiveScale()
    menu:ClearAllPoints()
    menu:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / scale, y / scale)
    menu:Show()
end

local function createQuestPin()
    local pin = CreateFrame("Button", nil, atlas.art)
    pin:SetFrameLevel(atlas.art:GetFrameLevel() + 2)
    pin:SetSize(28, 28)
    pin:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    pin.icon = pin:CreateTexture(nil, "ARTWORK")
    pin.icon:SetPoint("CENTER")
    pin.glyph = pin:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    pin.glyph:SetPoint("CENTER", 0, 0)
    pin.status = pin:CreateTexture(nil, "OVERLAY")
    pin.status:SetPoint("CENTER")
    pin.status:SetSize(16, 16)
    pin:SetScript("OnClick", function(self, mouse)
        local row = self.row
        if not row or addon.LinkQuest(row, mouse) then return end
        if mouse == "LeftButton" then
            atlas.showJournal = false
            -- Every quest remains anchored to its real coordinates.
            if atlas.selected and atlas.selected.id == row.id then
                local shared = self:neighbors()
                if #shared > 1 then
                    for i, other in ipairs(shared) do
                        if other.id == row.id then row = shared[i % #shared + 1]; break end
                    end
                end
            end
        end
        questClick(row, mouse)
    end)
    function pin:neighbors()
        local shared, spot = {}, self.row.spot
        for _, other in ipairs(atlas.quests) do
            local pt = other.spot
            if pt and pt.map == spot.map then
                local dx = (pt.x - spot.x) * atlas.art:GetWidth() / 100
                local dy = (pt.y - spot.y) * atlas.art:GetHeight() / 100
                if dx * dx + dy * dy <= 14 * 14 then shared[#shared + 1] = other end
            end
        end
        return shared
    end
    pin:SetScript("OnEnter", function(self)
        self:SetAlpha(1)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(questTitle(self.row))
        addPriorityTooltip(self.row)
        local nearby = self:neighbors()
        if #nearby > 1 then
            GameTooltip:AddLine(L("ЛКМ — переключить задания в этой точке"), 0.55, 1, 0.84, true)
            for _, other in ipairs(nearby) do
                if other.id ~= self.row.id then GameTooltip:AddLine(questTitle(other), 1, 0.84, 0.5) end
            end
        end
        if self.row.spot.approximate or (not self.row.active and not self.row.liveOffer) then
            GameTooltip:AddLine(L("Координаты по наблюдениям"), 0.94, 0.77, 0.5)
        end
        GameTooltip:AddLine(L(self.row.active and not InCombatLockdown() and "ПКМ — меню, Shift + ПКМ — маршрут" or "ПКМ — маршрут"), 0.87, 0.76, 0.57)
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
            local size = actionable and 27 or 23
            pin.icon:SetSize(size, size)
            pin.glyph:SetText((actionable or row.active) and "" or ".")
            pin.status:SetShown(not not (actionable or row.active))
            if actionable or row.active then drawQuestGlyph(pin.status, row) end
            pin:SetShown(atlas.layer ~= nil and not atlas.showZones)
        end
    end
    for unused = count + 1, #atlas.pins do
        atlas.pins[unused].row = nil
        atlas.pins[unused]:Hide()
    end
    updatePinFocus()
end

setMap = function(mapID, requested, preferAreas, keepJournal, keepView)
    if not mapID or mapID <= 0 then return false end
    local info = C_Map.GetMapInfo(mapID)
    if not info then return false end
    local changed = atlas.mapID ~= mapID
    atlas.mapID, atlas.parent = mapID, info.parentMapID
    atlas.travel.text:SetText(L("В путь"))
    atlas.travel:SetShown(not not (atlas.actions.travel and atlas.actions.travel(mapID, true)))
    if not keepJournal and not keepView then atlas.showJournal, atlas.page = false, 1 end
    if changed then
        atlas.zoom, atlas.panX, atlas.panY = 1, 0, 0
        atlas.player.x, atlas.player.y, atlas.player.facing = nil, nil, nil
    end
    updateZoneTitle(info)
    atlas.up:SetEnabled((atlas.parent or 0) > 0)
    atlas.zones = C_Map.GetMapChildrenInfo(mapID) or {}
    if mapID == AZEROTH_MAP then
        local isle = C_Map.GetMapInfo(2521)
        if isle then
            local listed = false
            for _, zone in ipairs(atlas.zones) do if zone.mapID == isle.mapID then listed = true; break end end
            if not listed then atlas.zones[#atlas.zones + 1] = isle end
        end
    end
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
    if not keepView then
        atlas.showZones = hasZones and not requested and (preferAreas or (info.mapType or 3) <= 2) or false
    end
    if keepView and atlas.showJournal and atlas.actions.journal then atlas.journal = atlas.actions.journal() end
    atlas.zoneTab:SetShown(hasZones)
    local tabWidth = hasZones and 72 or 110
    for _, tab in ipairs({atlas.questTab, atlas.journalTab, atlas.zoneTab}) do
        tab:SetWidth(tabWidth)
        tab.text:SetWidth(tabWidth - 8)
    end
    atlas.hoverQuest = nil
    local guide = not atlas.showJournal and atlas.actions.guideID and atlas.actions.guideID()
    atlas.selected = (requested and selectedQuest(requested.id, true)) or (not keepView and requested)
        or (guide and selectedQuest(guide)) or (not atlas.showZones and displayedRows()[1])
    if requested or guide then showSelectedPage() end
    drawPins()
    drawList()
    refreshLandmarks()
    refreshGuardPin()
    refreshCorpse()
    sizeAtlas()
    drawGeometry()
    updatePlayer()
    updatePositionText()
    syncArtCover()
    warmParent(atlas.parent)
    return true
end

local function mapCursor()
    if not atlas.layer then return end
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
        if not candidate or candidate.mapID == atlas.mapID or candidate.mapID == atlas.parent then return end
        if atlas.zoneByID[candidate.mapID] then return atlas.zoneByID[candidate.mapID] end
        if atlas.parent and atlas.parent > 0 and candidate.parentMapID == atlas.parent then
            return C_Map.GetMapInfo(candidate.mapID)
        end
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
    local regionID = region and region.mapID
    if regionID == atlas.hoverRegion and not resized then return end
    atlas.hoverRegion = regionID
    atlas.hoverLabel:SetShown(region ~= nil)
    if region then
        local title, entry = zoneHeading(region)
        atlas.hoverLabel:SetHeight(entry and 47 or 30)
        atlas.hoverLabel.text:SetPoint("CENTER", 0, entry and 9 or 0)
        atlas.hoverLabel.text:SetText(title)
        atlas.hoverLabel.entry:SetText(entry or "")
    end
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
    if addon.Events then addon.Events.decorate(window,"wide") end

    local header = CreateFrame("Frame", nil, window)
    header:SetPoint("TOPLEFT", 12, -8)
    header:SetPoint("TOPRIGHT", -12, -8)
    header:SetHeight(31)
    if addon.Events then addon.Events.decorate(header,"header") end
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
    window.landmarkToggle = button(header, 113, function(self)
        ForeverQuestAdvisorDB = ForeverQuestAdvisorDB or {}
        ForeverQuestAdvisorDB.hideAtlasLandmarks = not ForeverQuestAdvisorDB.hideAtlasLandmarks
        self.text:SetAlpha(ForeverQuestAdvisorDB.hideAtlasLandmarks and 0.58 or 1)
        refreshLandmarks()
    end)
    window.landmarkToggle:SetPoint("RIGHT", window.hd, "LEFT", -7, 0)
    window.world = button(header, 64, function() setMap(AZEROTH_MAP, nil, true) end)
    window.world:SetPoint("RIGHT", window.landmarkToggle, "LEFT", -7, 0)
    window.up = button(header, 28, function()
        setMap(window.parent, nil, true)
    end)
    window.up.text:SetText("‹")
    window.up:SetPoint("LEFT")
    window.zone = caption(header, "GameFontNormalLarge", 324)
    window.zone:SetPoint("LEFT", window.up, "RIGHT", 10, 0)
    window.zone:SetWordWrap(false)
    window.entry = caption(header, "GameFontHighlightSmall", 301)
    window.entry:SetPoint("LEFT", window.up, "RIGHT", 10, -7)
    window.entry:SetWordWrap(false)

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
    window.tiles, window.originalTiles, window.pins, window.explored, window.searchAreas = {}, {}, {}, {}, {}
    window.reveal = button(canvas, 100, function()
        ForeverQuestAdvisorDB.hideAtlasReveal = not ForeverQuestAdvisorDB.hideAtlasReveal
        loadExploration()
        drawGeometry()
    end)
    window.reveal:SetPoint("BOTTOMLEFT", 8, 8)
    window.reveal:SetFrameLevel(window.art:GetFrameLevel() + 16)
    window.reveal:Hide()
    window.travel = button(canvas, 100, function() atlas.actions.travel(atlas.mapID) end)
    window.travel:SetPoint("LEFT", window.reveal, "RIGHT", 5, 0)
    window.travel:SetFrameLevel(window.reveal:GetFrameLevel())
    window.travel:Hide()
    window.landmarks = {}
    window.searchLayer = CreateFrame("Frame", nil, window.art)
    window.searchLayer:SetAllPoints()
    window.searchLayer:SetFrameLevel(window.art:GetFrameLevel() + 1)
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
    window.hoverLabel.entry = caption(window.hoverLabel, "GameFontHighlightSmall", 282)
    window.hoverLabel.entry:SetPoint("BOTTOM", 0, 6)
    window.hoverLabel.entry:SetJustifyH("CENTER")
    window.hoverLabel:Hide()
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
    if C_DeathInfo and C_DeathInfo.GetCorpseMapPosition and UnitIsDeadOrGhost then
        local corpse = CreateFrame("Button", nil, window.art)
        corpse:SetSize(26, 26)
        corpse:SetFrameLevel(window.art:GetFrameLevel() + 11)
        corpse:RegisterForClicks("RightButtonUp")
        local icon = corpse:CreateTexture(nil, "ARTWORK")
        icon:SetAllPoints()
        icon:SetTexture("Interface\\Minimap\\POIIcons")
        icon:SetTexCoord(0.56640625, 0.6328125, 0.001953125, 0.03515625)
        corpse:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(L("Место смерти"))
            GameTooltip:AddLine(L("ПКМ — поставить метку"), 0.87, 0.76, 0.57)
            GameTooltip:Show()
        end)
        corpse:SetScript("OnLeave", GameTooltip_Hide)
        corpse:SetScript("OnClick", function(self, mouse)
            if mouse == "RightButton" and self.x and not InCombatLockdown() and atlas.actions.mark then
                atlas.actions.mark(atlas.mapID, self.x, self.y)
            end
        end)
        corpse:Hide()
        window.corpse = corpse
        window:RegisterEvent("PLAYER_DEAD")
        window:RegisterEvent("PLAYER_ALIVE")
        window:RegisterEvent("PLAYER_UNGHOST")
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
                if IsShiftKeyDown() and addon.RouteTurns then
                    local _,active=addon.RouteTurns()
                    if active then
                        local mx,my=mapCursor()
                        addon.RouteTurn(atlas.mapID,mx,my,IsControlKeyDown())
                        return
                    end
                end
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
    window.turnHint=caption(window,"GameFontHighlightSmall",370)
    window.turnHint:SetPoint("BOTTOM", -110,9)
    window.turnHint:SetText(L("Shift + ЛКМ: обход    Ctrl + Shift + ЛКМ: сброс"))
    window.turnMarks={}
    function window:paintTurns(turns,w,h)
        local layout=addon.AtlasTurnLayout(turns,self.mapID,w,h)
        for i,p in ipairs(layout) do
            local mark=self.turnMarks[i]
            if not mark then
                mark=CreateFrame("Frame",nil,self.art)
                mark:SetFrameLevel(self.art:GetFrameLevel()+1)
                mark.bg=mark:CreateTexture(nil,"BACKGROUND")
                mark.bg:SetAllPoints()
                mark.number=caption(mark,"GameFontNormal",22)
                mark.number:SetPoint("CENTER")
                self.turnMarks[i]=mark
            end
            local size=p.number and 23 or (i==1 and 12 or 9)
            mark:SetSize(size,size)
            mark.bg:SetTexture(assets .. (p.number and "AtlasQuestBadge.tga" or "AtlasObjectiveDot.tga"))
            mark.number:SetText(p.number or "")
            mark:ClearAllPoints()
            mark:SetPoint("CENTER",self.art,"TOPLEFT",p.x,-p.y)
            mark:Show()
        end
        for i=#layout+1,#self.turnMarks do self.turnMarks[i]:Hide() end
    end

    local side = CreateFrame("Frame", nil, window)
    side:SetWidth(235)
    side:SetPoint("TOPLEFT", canvas, "TOPRIGHT", 9, 0)
    side:SetPoint("BOTTOMRIGHT", canvas, "BOTTOMRIGHT", 244, 0)
    addon.CreateParchment(side)
    window.questTab = button(side, 72, function()
        window.showZones, window.showJournal, window.page = false, false, 1
        window.selected = (window.selected and selectedQuest(window.selected.id)) or window.quests[1]
        showSelectedPage()
        drawList()
    end)
    window.questTab:SetPoint("TOPLEFT", 5, -5)
    window.journalTab = button(side, 72, function()
        window.journal = window.actions.journal and window.actions.journal() or {}
        window.showZones, window.showJournal, window.page = false, true, 1
        window.journalFilter = "all"
        window.selected = (window.selected and window.selected.active and selectedQuest(window.selected.id, true)) or window.journal[1]
        showSelectedPage()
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
    window.journalFilter, window.journalFilters = "all", {}
    for i, spec in ipairs({{"all", "Все"}, {"ready", "Сдать"}, {"work", "В работе"}}) do
        local key = spec[1]
        local filter = button(side, i == 3 and 80 or 69, function()
            local selected = window.selected
            window.journalFilter, window.page = key, 1
            local rows = displayedRows()
            for _, row in ipairs(rows) do
                if selected and row.id == selected.id then showSelectedPage(); drawList(); return end
            end
            window.selected = nil
            drawList()
        end, true)
        filter.key, filter.caption = key, spec[2]
        filter:SetPoint("TOPLEFT", 5 + (i - 1) * 72, -33)
        filter:SetHeight(22)
        filter.accent = filter:CreateTexture(nil, "ARTWORK")
        filter.accent:SetPoint("BOTTOMLEFT", 5, 1)
        filter.accent:SetPoint("BOTTOMRIGHT", -5, 1)
        filter.accent:SetHeight(2)
        filter.accent:SetColorTexture(unpack(teal))
        window.journalFilters[i] = filter
    end
    for i = 1, PAGE_SIZE do
        local control = CreateFrame("Button", nil, side)
        control:SetSize(225, 42)
        control:SetPoint("TOPLEFT", 5, -36 - (i - 1) * 44)
        control:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        control:SetScript("OnClick", function(self, mouse)
            if window.showZones then
                setMap(self.row.mapID)
            else
                if addon.LinkQuest(self.row, mouse) then return end
                questClick(self.row, mouse, true)
            end
        end)
        fill(control, "BACKGROUND", {0.98, 0.91, 0.71, 0.19})
        fill(control, "HIGHLIGHT", {0.67, 0.48, 0.25, 0.16})
        local rule = control:CreateTexture(nil, "BORDER")
        rule:SetPoint("BOTTOMLEFT", 5, 0)
        rule:SetPoint("BOTTOMRIGHT", -5, 0)
        rule:SetHeight(1)
        rule:SetColorTexture(0.44, 0.29, 0.13, 0.18)
        control.text = caption(control, "GameFontHighlight", 190)
        control.text:SetPoint("TOPLEFT", 29, -7)
        control.text:SetWordWrap(false)
        control.text:SetMaxLines(1)
        control.mark = caption(control, "GameFontNormal", 15)
        control.mark:SetPoint("LEFT", 7, 0)
        control.mark:SetText("›")
        control.mark:SetTextColor(0.39, 0.25, 0.12)
        control.icon = control:CreateTexture(nil, "ARTWORK")
        control.icon:SetPoint("LEFT", 6, 0)
        control.icon:SetSize(19, 19)
        control.action = caption(control, "GameFontNormalSmall", 102)
        control.action:SetPoint("BOTTOMLEFT", 29, 6)
        control.action:SetWordWrap(false)
        control.action:SetShadowOffset(0, 0)
        control.summary = caption(control, "GameFontHighlightSmall", 185)
        control.summary:SetPoint("LEFT", control.action, "RIGHT", 7, 0)
        control.summary:SetWordWrap(false)
        control.summary:SetTextColor(0.46, 0.32, 0.20)
        control.summary:SetShadowOffset(0, 0)
        control.rewardPaper = control:CreateTexture(nil, "BORDER")
        control.rewardPaper:SetPoint("BOTTOMRIGHT", -6, 4)
        control.rewardPaper:SetSize(56, 16)
        control.rewardPaper:SetColorTexture(0.27, 0.39, 0.48, 0.13)
        control.reward = caption(control, "GameFontHighlightSmall", 54)
        control.reward:SetPoint("CENTER", control.rewardPaper, "CENTER")
        control.reward:SetJustifyH("CENTER")
        control.reward:SetWordWrap(false)
        darkText(control.reward)
        control:SetScript("OnEnter", function(self)
            local row = self.row
            if window.showZones or not row then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            atlas.hoverQuest = row.id
            updatePinFocus()
            GameTooltip:SetText(questTitle(row))
            addPriorityTooltip(row)
            GameTooltip:Show()
        end)
        control:SetScript("OnLeave", function() atlas.hoverQuest = nil; updatePinFocus(); GameTooltip:Hide() end)
        control.active = fill(control, "BORDER", {0.19, 0.44, 0.31, 0.24})
        control.active:SetDrawLayer("BORDER", -1)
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
    window.priorityLegend = caption(side, "GameFontHighlightSmall", 221)
    window.priorityLegend:SetPoint("BOTTOM", 0, 38)
    window.priorityLegend:SetJustifyH("CENTER")
    darkText(window.priorityLegend)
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
        local turns,active=addon.RouteTurns()
        self.turnHint:SetShown(active)
        local w,h=self.art:GetWidth(),self.art:GetHeight()
        if self.turnList~=turns or self.turnCount~=(turns and #turns) or self.turnMap~=self.mapID or self.turnWidth~=w or self.turnHeight~=h then
            self.turnList,self.turnCount,self.turnMap,self.turnWidth,self.turnHeight=turns,turns and #turns,self.mapID,w,h
            self:paintTurns(turns,w,h)
        end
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
        if self.questMenu then self.questMenu:Hide() end
        self.dragX, self.pressX = nil, nil
        if self.opened then playMapSound(false) end
    end)
    window:RegisterEvent("PLAYER_REGEN_DISABLED")
    window:RegisterEvent("PLAYER_REGEN_ENABLED")
    window:RegisterEvent("QUEST_POI_UPDATE")
    window:RegisterEvent("PLAYER_LEVEL_UP")
    if C_TaxiMap then window:RegisterEvent("TAXI_NODE_STATUS_CHANGED") end
    if C_AreaPoiInfo then window:RegisterEvent("AREA_POIS_UPDATED") end
    if gossipPoiForMap and gossipPoiInfo then window:RegisterEvent("DYNAMIC_GOSSIP_POI_UPDATED") end
    if window.fog then window:RegisterEvent("FOG_OF_WAR_UPDATED") end
    if C_MapExplorationInfo and C_MapExplorationInfo.GetExploredMapTextures then
        window:RegisterEvent("MAP_EXPLORATION_UPDATED")
    end
    window:SetScript("OnEvent", function(self, event)
        if not self:IsShown() then return end
        if event == "PLAYER_LEVEL_UP" then
            C_Timer.After(0, function()
                if not self:IsShown() then return end
                self.hoverX, self.hoverRegion = nil, nil
                updateZoneTitle(C_Map.GetMapInfo(self.mapID))
                updateHighlight()
                drawList()
            end)
        elseif event == "MAP_EXPLORATION_UPDATED" then
            loadExploration()
            drawGeometry()
        elseif event == "FOG_OF_WAR_UPDATED" then
            updateFog()
        elseif event == "TAXI_NODE_STATUS_CHANGED" or event == "AREA_POIS_UPDATED" then
            refreshLandmarks()
        elseif event == "DYNAMIC_GOSSIP_POI_UPDATED" then
            refreshGuardPin()
        elseif event == "PLAYER_DEAD" or event == "PLAYER_ALIVE" or event == "PLAYER_UNGHOST" then
            refreshCorpse()
            C_Timer.After(0, function() if self:IsShown() then refreshCorpse() end end)
        elseif event == "PLAYER_REGEN_ENABLED" or event == "QUEST_POI_UPDATE" then
            if event == "PLAYER_REGEN_ENABLED" then refreshLandmarks() end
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
        local rows = displayedRows()
        for _, row in ipairs(rows) do
            if selected and row.id == selected.id and not atlas.showZones then
                atlas.selected = selectedQuest(row.id, true) or row
                break
            end
        end
        if not atlas.showZones then atlas.selected = atlas.selected or rows[1] end
        drawPins()
        drawList()
        drawGeometry()
    end)
end

function addon.RequestAtlasQuestOffers(currentMap)
    if atlas and atlas:IsShown() and atlas.mapID ~= currentMap then
        C_QuestLine.RequestQuestLinesForMap(atlas.mapID)
    end
end

function addon.OpenAtlas(mapID, row, actions)
    if not (mapID and C_Map.GetMapArtLayers and C_Map.GetMapArtLayerTextures
        and C_Map.GetMapChildrenInfo) then return false end
    if not atlas then createAtlas() end
    local resume = not row and atlas.opened and atlas.mapID == mapID
    atlas.actions = actions
    atlas.here.text:SetText(L("Моя зона"))
    atlas.hd:SetShown(ForeverQuestAdvisorHD ~= nil)
    atlas.hd.text:SetText(hdEnabled() and "HD +" or "HD")
    atlas.landmarkToggle.text:SetText(L("Ориентиры"))
    atlas.reveal.text:SetText(L("Весь рельеф"))
    atlas.world.text:SetText(L("Мир"))
    atlas.landmarkToggle.text:SetAlpha(ForeverQuestAdvisorDB and ForeverQuestAdvisorDB.hideAtlasLandmarks and 0.58 or 1)
    atlas.gameMap.text:SetText(L("Игровая карта"))
    atlas.questTab.text:SetText(L("Задания"))
    atlas.journalTab.text:SetText(L("Журнал"))
    atlas.zoneTab.text:SetText(L("Области"))
    atlas.route.text:SetText(L("Поставить метку"))
    atlas.noArt:SetText(L("Карта этой области недоступна."))
    atlas.objectiveLegend:SetText(L("Примерная область поиска"))
    atlas.priorityLegend:SetText(("|cff216946! %s|r   |cff855014! %s|r   |cff595550! %s|r")
        :format(L("Сейчас"), L("Отложить"), L("Пропустить")))
    atlas.cover.text:SetText(L("Карта загружается…"))
    if not setMap(mapID, resume and atlas.selected or row, false, false, resume) then return false end
    atlas.opened = true
    atlas:Show()
    return true
end

function addon.CloseAtlas()
    if not atlas or not atlas:IsShown() then return false end
    atlas:Hide()
    return true
end
