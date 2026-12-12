local UI = nil
local virtualFloor = 7
local viewRadioGroup = nil
local loadedAssetsDir = nil
local loadedFloorSet = {} -- floors already indexed for loadedAssetsDir

local mapData = nil
local markers = {}          -- widgets built from the asset data
local markersCenter = nil   -- camera position they were built around

-- Forward declarations — defined later in the file.
local refreshVirtualFloors
local refreshAssetWidgets
local refreshAreaNames

local selected = nil        -- subarea clicked on the map
local stopBlinkingSelection
local updateHighlightSize -- keeps the highlight on its tiles at any zoom
local highlight = nil       -- blinking shape drawn over it
local blinkEvent = nil

-- colour of a subarea name according to the exploration state of the character
local SUBAREA_COLORS = {
    unexplored = "#ffffff",  -- nothing discovered yet
    inProgress = "#ff55ff",  -- some points of interest found
    complete = "#44ff44",    -- the 7 points of interest found
    locked = "#a0a0a0"       -- cannot be discovered (or discovered automatically)
}
local SELECTED_COLOR = "#ffcc00"
local HIGHLIGHT_MIN, HIGHLIGHT_MAX = 0.1, 0.6
local HIGHLIGHT_PERIOD = 1600 -- milliseconds, fade in and out
-- the protocol sends no exploration data: every subarea stays "unexplored" until something
-- calls Cyclopedia.setSubareaState (for a server that provides it)
local subareaStates = {}

-- Surface View is only available for floors 0-7 (surface and above).
-- Underground floors (8-15) always use Map View.
local SEA_FLOOR = 7

local function ensureViewFloorsLoaded()
    local assetsDir = string.format("/data/things/%d", g_game.getClientVersion())

    -- Reset when switching game versions
    if assetsDir ~= loadedAssetsDir then
        g_satelliteMap.clear()
        loadedFloorSet = {}
        loadedAssetsDir = assetsDir
    end

    -- For surface floors: composite view needs [virtualFloor, SEA_FLOOR].
    -- For underground: only the current floor is needed (static minimap, map view only).
    local floorMax = (virtualFloor <= SEA_FLOOR) and SEA_FLOOR or virtualFloor

    local minNeeded, maxNeeded
    for f = virtualFloor, floorMax do
        if not loadedFloorSet[f] then
            if not minNeeded then
                minNeeded = f
            end
            maxNeeded = f
        end
    end

    if minNeeded then
        g_satelliteMap.loadFloors(assetsDir, minNeeded, maxNeeded)
        for f = minNeeded, maxNeeded do
            loadedFloorSet[f] = true
        end
    end
end

local function isSurfaceFloor(floor)
    return floor <= SEA_FLOOR
end

local function updateViewMode()
    if not UI or not viewRadioGroup then
        return
    end

    local minimapWidget = UI.MapBase.minimap
    local viewBase = UI.InformationBase.ScrollFrame.InternalBase.DisplayBase.ViewBase1
    local surfaceCheck = viewBase.SurfaceCheck
    local mapCheck = viewBase.MapCheck
    local separatorScroll = viewBase.SeparatorScroll
    local separatorLabel = viewBase.SeparatorLabel

    local surfaceFloor = isSurfaceFloor(virtualFloor)
    local canUseSurface = surfaceFloor and g_satelliteMap.hasChunksForView(virtualFloor)

    mapCheck:setEnabled(surfaceFloor)
    surfaceCheck:setEnabled(surfaceFloor)
    -- without satellite pictures only Map View works. selectWidget must come BEFORE setEnabled:
    -- UIRadioGroup calls setChecked(false) on the other widget, which fails if it is disabled
    if surfaceFloor and not canUseSurface then
        viewRadioGroup:selectWidget(mapCheck)
        surfaceCheck:setEnabled(false)
    end

    local inSurface = canUseSurface and surfaceCheck:isChecked()
    minimapWidget:setSatelliteMode(inSurface)

    -- at floor 7 there is no lower floor to blend with, so the separator is unused
    local canSeparate = inSurface and virtualFloor < SEA_FLOOR
    separatorScroll:setEnabled(canSeparate)
    separatorLabel:setEnabled(canSeparate)
end

function showMap()
    g_minimap.saveOtmm('/minimap.otmm')
    UI = g_ui.loadUI("map", contentContainer)
    UI:show()
    -- the widgets of the previous opening died with its UI: forget them before anything refreshes the marks
    -- (loadMap builds the filter buttons, which refresh, before it reaches its own reset)
    markers = {}
    -- the map starts at the character. An event registered here was never connected (the controller
    -- connects only the ones registered at game start) and piled up at every opening: it is just called
    Cyclopedia.onUpdateCameraPosition()

    Cyclopedia.loadMap()
    UI.InformationBase.ScrollFrame.InternalBase.NavigationBase.minimapRose.onRoseClick = function(_, offsetX, offsetY)
        Cyclopedia.onMapRoseClick(offsetX, offsetY)
    end
    UI.InformationBase.ScrollFrame.InternalBase.NavigationBase.layersSlider.onLayerChange = function(_, layer)
        Cyclopedia.setMapLayer(layer)
    end

    controllerCyclopedia.ui.CharmsBase:setVisible(false)
    controllerCyclopedia.ui.GoldBase:setVisible(true)
    controllerCyclopedia.ui.BestiaryTrackerButton:setVisible(false)
    controllerCyclopedia.ui.CharmsBase1410:setVisible(false)
end

-- "Filter Marks": one button per mark type, 5 per row (the sheet has 40: 0-19 classic, 20-39 new). NPCs,
-- houses and passages have their own buttons in the sixth column, with text ids so they never clash.
local MARK_COLUMNS, MARK_PITCH, MARK_FIRST = 5, 21, 5

-- "Show All" and the buttons follow each other: it checks (or unchecks) every button, and it is
-- unchecked as soon as one button is, and checked again when all of them are
local syncingMarks = false

local function markList()
    return UI.InformationBase.ScrollFrame.InternalBase.DisplayBase.MarkList
end

function Cyclopedia.onShowAllChange(box)
    if syncingMarks then
        return
    end
    syncingMarks = true
    for _, child in ipairs(markList():getChildren()) do
        if child ~= box then
            child:setChecked(box:isChecked())
        end
    end
    syncingMarks = false
    Cyclopedia.refreshMapMarks()
end

function Cyclopedia.onMarkButtonChange()
    if syncingMarks then
        return
    end
    local list = markList()
    local all = true
    for _, child in ipairs(list:getChildren()) do
        if child:getId() ~= "ShowAllBox" and not child:isChecked() then
            all = false
            break
        end
    end
    syncingMarks = true
    list:getChildById("ShowAllBox"):setChecked(all)
    syncingMarks = false
    Cyclopedia.refreshMapMarks()
end

local function buildMarkButtons()
    local list = UI.InformationBase.ScrollFrame.InternalBase.DisplayBase.MarkList
    local _, count = UIMinimap.getMarkSheet()
    for i = 0, count - 1 do
        local button = g_ui.createWidget("TibiaMinimapMarkSelectionButton", list)
        button:setTooltip(tr('Show or hide this kind of mark'))
        button:setId(tostring(i))
        button:addAnchor(AnchorTop, "parent", AnchorTop)
        button:addAnchor(AnchorLeft, "parent", AnchorLeft)
        button:setMarginTop(MARK_FIRST + math.floor(i / MARK_COLUMNS) * MARK_PITCH)
        button:setMarginLeft(MARK_FIRST + (i % MARK_COLUMNS) * MARK_PITCH)
        button:setIconCell(i)
        button.onCheckChange = Cyclopedia.onMarkButtonChange
    end
    -- everything starts shown
    list:getChildById("ShowAllBox"):setChecked(true)
end

function Cyclopedia.loadMap()
    local clientVersion = g_game.getClientVersion()
    local minimapWidget = UI.MapBase.minimap
    buildMarkButtons()

    -- Prime virtualFloor from current player position before any floor-dependent logic
    local player = g_game.getLocalPlayer()
    if player then
        local pos = player:getPosition()
        if pos then
            virtualFloor = pos.z
        end
    end

    g_minimap.clean()

    local loaded = false
    local minimapFile = "/minimap.otmm"
    local dataMinimapFile = "/data" .. minimapFile
    local versionedMinimapFile = "/minimap" .. clientVersion .. ".otmm"

    if g_resources.fileExists(dataMinimapFile) then
        loaded = g_minimap.loadOtmm(dataMinimapFile)
    end

    if not loaded and g_resources.fileExists(versionedMinimapFile) then
        loaded = g_minimap.loadOtmm(versionedMinimapFile)
    end

    if not loaded and g_resources.fileExists(minimapFile) then
        loaded = g_minimap.loadOtmm(minimapFile)
    end

    if not loaded then
        print("Minimap couldn't be loaded, file missing?")
    end

    -- Preserve the zoom declared in the OTUI style — load() overwrites it with the
    -- HUD minimap's saved settings zoom, which we don't want for Cyclopedia.
    local initialZoom = minimapWidget:getZoom()
    minimapWidget:load()
    minimapWidget:setZoom(initialZoom)
    minimapWidget:setUseStaticMinimap(true)

    -- Load satellite chunks for the floors needed by the current view only.
    -- Additional floors are indexed on demand when the user navigates deeper.
    ensureViewFloorsLoaded()
    -- opened underground, the surface pictures still have to be indexed to choose the view
    if not loadedFloorSet[SEA_FLOOR] then
        g_satelliteMap.loadFloors(loadedAssetsDir, SEA_FLOOR, SEA_FLOOR)
        loadedFloorSet[SEA_FLOOR] = true
    end

    -- Views panel is always visible; satellite chunks determine whether Surface View is enabled.
    local viewBase = UI.InformationBase.ScrollFrame.InternalBase.DisplayBase.ViewBase1
    local surfaceCheck = viewBase.SurfaceCheck
    local mapCheck = viewBase.MapCheck

    -- Clean up previous radio group if the map tab was reopened
    if viewRadioGroup then
        viewRadioGroup:destroy()
        viewRadioGroup = nil
    end

    viewRadioGroup = UIRadioGroup.create()
    viewRadioGroup:addWidget(surfaceCheck)
    viewRadioGroup:addWidget(mapCheck)

    viewRadioGroup.onSelectionChange = function(self, selected)
        local inSurface = selected == surfaceCheck and isSurfaceFloor(virtualFloor) and
                              g_satelliteMap.hasChunksForView(virtualFloor)
        minimapWidget:setSatelliteMode(inSurface)

        -- Sync separator scroll enabled state (only for floors above z7)
        local separatorScroll = viewBase.SeparatorScroll
        local separatorLabel = viewBase.SeparatorLabel
        local canUseSeparator = inSurface and virtualFloor < SEA_FLOOR
        separatorScroll:setEnabled(canUseSeparator)
        separatorLabel:setEnabled(canUseSeparator)
    end

    -- Default: Surface View when satellite data exists and on a surface floor, else Map View
    viewRadioGroup:selectWidget(g_satelliteMap.hasChunksForView(SEA_FLOOR) and surfaceCheck or mapCheck)

    -- Hook separator scroll: adjusts floor compositing opacity (1.0 = all visible, 0.0 = target only)
    local separatorScroll = viewBase.SeparatorScroll
    separatorScroll.onValueChange = function(self, value)
        minimapWidget:setFloorSeparatorOpacity(1 - value / 100.0)
    end
    -- Reset opacity on (re-)open
    minimapWidget:setFloorSeparatorOpacity(1 - separatorScroll:getValue() / 100.0)

    updateViewMode()

    if player then
        minimapWidget:setCameraPosition(player:getPosition())
        minimapWidget:setCrossPosition(player:getPosition(), true)
    end

    -- Sync flags from main minimap's live table (avoids stale g_settings on first open).
    local mainMinimap = modules.game_minimap and modules.game_minimap.getMiniMapUi and
                            modules.game_minimap.getMiniMapUi()
    if mainMinimap then
        for _, flag in pairs(mainMinimap.flags) do
            if not minimapWidget:getFlag(flag.pos) then
                minimapWidget:addFlag(flag.pos, flag.icon, flag.description)
            end
        end
    end

    mapData = CyclopediaMapData.get(g_game.getClientVersion())
    markers = {}
    -- keep markers and area names following the camera
    minimapWidget.onCameraPositionChange = function(self, cameraPos, oldPos)
        UIMinimap.onCameraPositionChange(self, cameraPos, oldPos)
        if cameraPos.z ~= virtualFloor then
            virtualFloor = cameraPos.z
            ensureViewFloorsLoaded()
            refreshVirtualFloors()
            updateViewMode()
        end
        if not markersCenter or markersCenter.z ~= cameraPos.z or math.abs(markersCenter.x - cameraPos.x) > 100 or
            math.abs(markersCenter.y - cameraPos.y) > 100 then
            refreshAssetWidgets()
        end
    end
    -- the Cyclopedia map never walks: a left click (not a drag) only selects the subarea
    minimapWidget.autowalk = false
    local pressedAt = nil
    minimapWidget.onMousePress = function(self, mousePos, button)
        pressedAt = button == MouseLeftButton and { x = mousePos.x, y = mousePos.y } or nil
        return UIMinimap.onMousePress(self, mousePos, button)
    end
    minimapWidget.onMouseRelease = function(self, mousePos, button)
        -- right button (create mark) and the GM teleport keep the default behaviour
        if button ~= MouseLeftButton or (g_keyboard.isCtrlPressed() and g_keyboard.isShiftPressed()) then
            return UIMinimap.onMouseRelease(self, mousePos, button)
        end
        if pressedAt and math.abs(mousePos.x - pressedAt.x) <= 4 and math.abs(mousePos.y - pressedAt.y) <= 4 then
            local tile = self:getTilePosition(mousePos)
            if tile then
                Cyclopedia.selectSubarea(tile)
            end
        end
        pressedAt = nil
        self.allowNextRelease = false
        return true
    end
    -- nor do the marks, which walk on a left click by default
    local function keepStill(flag)
        local release = flag.onMouseRelease
        flag.onMouseRelease = function(widget, mousePos, button)
            if button == MouseLeftButton then
                return true
            end
            return release(widget, mousePos, button)
        end
    end
    for _, flag in pairs(minimapWidget.flags) do
        flag.keptStill = true
        keepStill(flag)
    end
    minimapWidget.addFlag = function(self, pos, icon, description, temporary)
        UIMinimap.addFlag(self, pos, icon, description, temporary)
        -- adding on a marked tile replaces the mark, so the count may not change: look the mark up
        local flag = pos and self:getFlag(pos)
        if flag and not flag.keptStill then
            flag.keptStill = true
            keepStill(flag)
        end
    end
    minimapWidget.onZoomChange = function(self, zoom, oldZoom)
        UIMinimap.onZoomChange(self, zoom, oldZoom)
        updateHighlightSize()
        refreshAssetWidgets()
    end
    -- marks created, edited or deleted on this map are kept by the main minimap, which saves them
    minimapWidget.onFlagsChanged = function(self)
        local main = modules.game_minimap and modules.game_minimap.getMiniMapUi()
        if main then
            main:syncFlags(self)
            signalcall(main.onFlagsChanged, main)
        end
    end
    stopBlinkingSelection()

    markersCenter = nil
    Cyclopedia.refreshMapMarks()
    refreshAreaNames()

    refreshVirtualFloors()
end

local function markEnabled(id)
    local display = UI.InformationBase.ScrollFrame.InternalBase.DisplayBase
    if display.MarkList.ShowAllBox and display.MarkList.ShowAllBox:isChecked() then
        return true
    end
    local button = display.MarkList:getChildById(tostring(id))
    return button ~= nil and button:isChecked()
end

local function addAssetWidget(minimapWidget, style, pos)
    local widget = g_ui.createWidget(style)
    minimapWidget:insertChild(1, widget)
    widget.pos = pos
    minimapWidget:centerInPosition(widget, pos)
    table.insert(markers, widget)
    return widget
end

-- what the 493x415 view can show at this zoom, plus the margin walked before the next rebuild
local function isNear(pos, center)
    local scale = UI.MapBase.minimap:getScale()
    return pos.z == center.z and math.abs(pos.x - center.x) <= 250 / scale + 150 and
               math.abs(pos.y - center.y) <= 210 / scale + 150
end

-- area names, NPCs and houses around the camera, on the visible floor
refreshAssetWidgets = function()
    if not UI or UI:isDestroyed() or not mapData then
        return
    end
    local minimapWidget = UI.MapBase.minimap
    local center = minimapWidget:getCameraPosition()
    if not center then
        return
    end
    markersCenter = { x = center.x, y = center.y, z = center.z }

    for _, widget in ipairs(markers) do
        widget:destroy()
    end
    markers = {}

    -- each insert goes below the previous ones: the names come first to stay on top
    -- subarea names; zoomed out, the names of the areas instead
    local wantedType = minimapWidget:getZoom() < 0 and 1 or 2
    for _, area in pairs(mapData.areas) do
        if area.pos and area.type == wantedType and isNear(area.pos, center) then
            local widget = addAssetWidget(minimapWidget, "MapAreaLabel", area.pos)
            widget:setText(area.name)
            if area == selected then
                widget:setColor(SELECTED_COLOR)
            else
                widget:setColor(SUBAREA_COLORS[area.locked and "locked" or subareaStates[area.id] or "unexplored"])
            end
        end
    end

    -- like the reference, "Show All" does not bring the NPCs: only their own button does
    local npcButton = UI.InformationBase.ScrollFrame.InternalBase.DisplayBase.MarkList:getChildById("npc")
    local showNpcs, showHouses = npcButton:isChecked(), markEnabled("house")
    if showNpcs then
        for _, npc in ipairs(mapData.npcs) do
            if isNear(npc.pos, center) then
                local widget = addAssetWidget(minimapWidget, "MinimapFlag", npc.pos)
                widget:setSize({ width = 24, height = 24 })
                widget:setImageSource("/game_cyclopedia/images/icon-map-npc")
                widget:setTooltip(npc.name)
            end
        end
    end
    if showHouses then
        for _, house in ipairs(mapData.houses) do
            if isNear(house.pos, center) then
                local widget = addAssetWidget(minimapWidget, "MinimapFlag", house.pos)
                widget:setSize({ width = 16, height = 16 })
                widget:setImageSource("/game_cyclopedia/images/map/icon-map-house-status")
                widget:setImageClip({ x = 32, y = 0, width = 16, height = 16 })
                widget:setTooltip(house.name .. "\n" .. tr('This house is currently rented or unrentable.'))
            end
        end
    end

    if highlight and not highlight:isDestroyed() then
        highlight:setVisible(highlight.floor == center.z)
        minimapWidget:lowerChild(highlight)
    end
end

refreshAreaNames = function()
    local player = g_game.getLocalPlayer()
    if not player or not mapData then
        return
    end
    local subarea, area = CyclopediaMapData.locate(mapData, player:getPosition())
    local areaName = area and area.name or subarea and subarea.name or "-"
    UI.InformationBase.ScrollFrame.InternalBase.NavigationBase.CurrentArea:setText(areaName)
end

local function stopBlinking()
    removeEvent(blinkEvent)
    blinkEvent = nil
    if highlight and not highlight:isDestroyed() then
        highlight:destroy()
    end
    highlight = nil
end

stopBlinkingSelection = function()
    selected = nil
    stopBlinking()
end

-- half a tile from the centres of the corner tiles to the edges of the shape
updateHighlightSize = function()
    if highlight and not highlight:isDestroyed() then
        local half = math.floor(UI.MapBase.minimap:getScale() / 2)
        highlight:setMarginLeft(-half)
        highlight:setMarginTop(-half)
        highlight:setMarginRight(-half)
        highlight:setMarginBottom(-half)
    end
end

local function showHighlight(subarea)
    stopBlinking()
    local image = subarea.image
    local picture = image and CyclopediaSubareaMask.picture(mapData.version, image)
    if not picture then
        return
    end

    local minimapWidget = UI.MapBase.minimap
    highlight = g_ui.createWidget("MapSubareaHighlight")
    minimapWidget:insertChild(1, highlight)
    highlight:setImageSource(picture)
    highlight.floor = image.pos.z

    local first = { x = image.pos.x, y = image.pos.y, z = image.pos.z }
    local last = { x = image.pos.x + image.width - 1, y = image.pos.y + image.height - 1, z = image.pos.z }
    -- the engine's tile rectangle is much larger than a tile: only its centre is reliable
    minimapWidget:anchorPosition(highlight, AnchorLeft, first, AnchorHorizontalCenter)
    minimapWidget:anchorPosition(highlight, AnchorTop, first, AnchorVerticalCenter)
    minimapWidget:anchorPosition(highlight, AnchorRight, last, AnchorHorizontalCenter)
    minimapWidget:anchorPosition(highlight, AnchorBottom, last, AnchorVerticalCenter)
    updateHighlightSize()
    highlight:setVisible(minimapWidget:getCameraPosition().z == image.pos.z)

    -- the yellow fades in and out at a constant rate
    local start = g_clock.millis()
    highlight:setOpacity(HIGHLIGHT_MIN)
    blinkEvent = cycleEvent(function()
        if not highlight or highlight:isDestroyed() then
            removeEvent(blinkEvent)
            return
        end
        local phase = ((g_clock.millis() - start) % HIGHLIGHT_PERIOD) / HIGHLIGHT_PERIOD
        local rise = phase < 0.5 and phase * 2 or 2 - phase * 2
        highlight:setOpacity(HIGHLIGHT_MIN + rise * (HIGHLIGHT_MAX - HIGHLIGHT_MIN))
    end, 30)
end

-- click on the map: highlights the subarea and opens its box; outside any subarea, closes it
function Cyclopedia.selectSubarea(pos)
    if not UI or UI:isDestroyed() or not mapData then
        return
    end
    local subarea = CyclopediaMapData.subareaAt(mapData, pos)
    local base = UI.InformationBase.ScrollFrame.InternalBase.SubareaBase
    selected = subarea
    base:setVisible(subarea ~= nil)
    if not subarea then
        stopBlinking()
        refreshAssetWidgets()
        return
    end

    local areaName = subarea.parent and subarea.parent.name or subarea.name
    base.AreaName:setText(areaName)
    base.SubareaName:setText(subarea.name)
    showHighlight(subarea)
    refreshAssetWidgets()
end

function Cyclopedia.setSubareaState(subareaId, state)
    subareaStates[subareaId] = SUBAREA_COLORS[state] and state or nil
    refreshAssetWidgets()
end

-- the main minimap changed its marks while this tab is open
function Cyclopedia.syncMapMarks()
    if not UI or UI:isDestroyed() or not UI.MapBase then
        return
    end
    local main = modules.game_minimap and modules.game_minimap.getMiniMapUi()
    if main then
        UI.MapBase.minimap:syncFlags(main)
        Cyclopedia.refreshMapMarks()
    end
end

function Cyclopedia.refreshMapMarks()
    if not UI or UI:isDestroyed() or not UI.MapBase then
        return
    end
    local minimap = UI.MapBase.minimap
    for _, flag in pairs(minimap.flags or {}) do
        flag.filterHidden = not markEnabled(flag.icon)
        minimap:updateFlagVisibility(flag)
    end
    refreshAssetWidgets()
end

function Cyclopedia.focusMap(pos)
    if UI and not UI:isDestroyed() and UI.MapBase then
        UI.MapBase.minimap:setCameraPosition({ x = pos.x, y = pos.y, z = pos.z })
    end
end

refreshVirtualFloors = function()
    UI.InformationBase.ScrollFrame.InternalBase.NavigationBase.layersSlider:setLayer(virtualFloor)

    -- Update player marker (cross) visibility on the minimap
    local cross = UI.MapBase.minimap.cross
    if cross then
        cross:setSize({ width = 31, height = 31 })
        cross:setIcon('/game_cyclopedia/images/map/icon-map-player')
        cross:setPhantom(false)
        cross:setTooltip(tr('Character position'))
        if virtualFloor > SEA_FLOOR then
            cross:setVisible(false)
        elseif virtualFloor < SEA_FLOOR then
            cross:setVisible(true)
            cross:setIconColor("#ffffff80")
        else
            cross:setVisible(true)
            cross:setIconColor("#ffffffff")
        end
    end
end

function Cyclopedia.onUpdateCameraPosition()
    -- the map is destroyed when another tab is chosen
    if not UI or UI:isDestroyed() or not UI.MapBase then
        return
    end
    local player = g_game.getLocalPlayer()
    if not player then
        return
    end

    local pos = player:getPosition()
    if not pos then
        return
    end

    local minimapWidget = UI.MapBase.minimap
    if not minimapWidget:isDragging() then
        minimapWidget:setCameraPosition(player:getPosition())

        minimapWidget:setCrossPosition(player:getPosition(), true)
        refreshAreaNames()
    end

    local prevFloor = virtualFloor
    virtualFloor = pos.z

    -- When the player changes floor, sync the visual floor indicator and
    -- satellite/map view toggle (e.g. walking underground disables Surface View).
    if virtualFloor ~= prevFloor then
        ensureViewFloorsLoaded()
        refreshVirtualFloors()
        updateViewMode()
    end
end

-- the centre of the rose brings the map back to the character, as in the official client
function Cyclopedia.onMapRoseClick(offsetX, offsetY)
    if offsetX == 0 and offsetY == 0 then
        Cyclopedia.onUpdateCameraPosition()
    else
        UI.MapBase.minimap:scrollPixels(offsetX, offsetY, Cyclopedia.ROSE_PIXELS)
    end
end

function Cyclopedia.setZoom(zoom)
    if zoom then
        UI.MapBase.minimap:zoomIn()
    else
        UI.MapBase.minimap:zoomOut()
    end
end

-- floor chosen in the floor selector; the camera callback updates everything else
function Cyclopedia.setMapLayer(layer)
    local map = UI.MapBase.minimap
    local camera = map:getCameraPosition()
    map:setCameraPosition({ x = camera.x, y = camera.y, z = layer })
end
