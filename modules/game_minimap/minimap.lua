local iconTopMenu = nil
-- @ Minimap
local minimapWidget = nil -- bot fix
local otmm = true
local oldPos = nil
local fullscreenWidget
local MINIMAP_ROSE_PIXELS = 12 -- official TMinimapController: round(12 / zoom) tiles for each click
local currentDayTime = {
    h = 12,
    m = 0
}

local function onPositionChange()
    local player = g_game.getLocalPlayer()
    if not player then
        return
    end

    local pos = player:getPosition()
    if not pos then
        return
    end

    local minimapWidget = mapController.ui.minimapBorder.minimap
    if not (minimapWidget) or minimapWidget:isDragging() then
        return
    end

    if not minimapWidget.fullMapView then
        minimapWidget:setCameraPosition(pos)
    end

    minimapWidget:setCrossPosition(pos)
    mapController.ui.layersSlider:setLayer(pos.z)
end

mapController = Controller:new()
mapController:setUI('minimap', modules.game_interface.getMainRightPanel())

function onChangeWorldTime(hour, minute)
--[[ 

check 
tfs c++ (old) : void ProtocolGame::sendWorldTime()
tfs lua (new) : function Player.sendWorldTime(self, time)
Canary: void ProtocolGame::sendTibiaTime(int32_t time)
 ]]

    currentDayTime = {
        h = hour % 24,
        m = minute
    }

    mapController:scheduleEvent(function()
        local nextH = currentDayTime.h
        local nextM = currentDayTime.m + 12
        if nextM >= 60 then
            nextH = nextH + 1
            nextM = nextM - 60
        end

        onChangeWorldTime(nextH, nextM)
    end, 30000, 'dayTime')

    UITibiaMinimapRose.setWorldTime((hour * 60 + minute) / 1440)
end

-- Minimap marks (used by the tile menu and the hotkeys)
function getMarkAt(pos)
    local minimap = getMiniMapUi()
    return minimap and pos and minimap:getFlag(pos) or nil
end

-- opens "Edit Mark" on pos: creates the mark, or edits the one that is already there
function createMarkAt(pos)
    local minimap = getMiniMapUi()
    if minimap and pos then
        minimap:createFlagWindow(pos)
    end
end

function deleteMarkAt(pos)
    local flag = getMarkAt(pos)
    if flag then
        getMiniMapUi():deleteFlag(flag)
    end
end

-- the marks are saved a moment after each change, so a crash does not lose them
local saveMarksEvent = nil
local function scheduleSaveMarks()
    removeEvent(saveMarksEvent)
    saveMarksEvent = scheduleEvent(function()
        saveMarksEvent = nil
        local minimap = getMiniMapUi()
        if minimap and g_game.isOnline() then
            minimap:save()
            g_settings.save()
        end
    end, 1000)
end

local function createMarkHere()
    local player = g_game.getLocalPlayer()
    if player then
        createMarkAt(player:getPosition())
    end
end

-- hotkeys of the "Minimap" group (General Hotkeys), same names and default keys as the official client
local MINIMAP_HOTKEYS = {
    { 'Center', '', function() resetMap() end, KEY_DOWN },
    { 'Create Mark', '', function() createMarkHere() end, KEY_DOWN },
    { 'One Floor Down', 'Alt+PageDown', function() downLayer() end, KEY_DOWN },
    { 'One Floor Up', 'Alt+PageUp', function() upLayer() end, KEY_DOWN },
    { 'Scroll East', 'Alt+Right', function() onMinimapRoseClick(1, 0) end, KEY_PRESS },
    { 'Scroll North', 'Alt+Up', function() onMinimapRoseClick(0, -1) end, KEY_PRESS },
    { 'Scroll South', 'Alt+Down', function() onMinimapRoseClick(0, 1) end, KEY_PRESS },
    { 'Scroll West', 'Alt+Left', function() onMinimapRoseClick(-1, 0) end, KEY_PRESS },
    { 'Zoom In', 'Alt+End', function() zoomIn() end, KEY_PRESS },
    { 'Zoom Out', 'Alt+Home', function() zoomOut() end, KEY_PRESS }
}

-- floor chosen by the user in the floor selector
local function onLayerChange(_, layer)
    local camera = getMiniMapUi():getCameraPosition()
    getMiniMapUi():setCameraPosition({ x = camera.x, y = camera.y, z = layer })
end

function mapController:onInit()
    for _, hotkey in ipairs(MINIMAP_HOTKEYS) do
        Keybind.new('Minimap', hotkey[1], hotkey[2], '')
        Keybind.bind('Minimap', hotkey[1], { { type = hotkey[4], callback = hotkey[3] } })
    end
    self.ui.minimapBorder.minimap.onFlagsChanged = function()
        scheduleSaveMarks()
        -- the Cyclopedia map, when open, shows the same marks
        local cyclopedia = modules.game_cyclopedia and modules.game_cyclopedia.Cyclopedia
        if cyclopedia and cyclopedia.syncMapMarks then
            cyclopedia.syncMapMarks()
        end
    end
    self.ui.minimapRose.onRoseClick = function(_, offsetX, offsetY)
        onMinimapRoseClick(offsetX, offsetY)
    end
    self.ui.layersSlider.onLayerChange = onLayerChange
    self.ui.minimapBorder.minimap:getChildById('floorUpButton'):hide()
    self.ui.minimapBorder.minimap:getChildById('floorDownButton'):hide()
    self.ui.minimapBorder.minimap:getChildById('zoomInButton'):hide()
    self.ui.minimapBorder.minimap:getChildById('zoomOutButton'):hide()
    self.ui.minimapBorder.minimap:getChildById('resetButton'):hide()
end

function mapController:onGameStart()
    mapController:registerEvents(g_game, {
        onChangeWorldTime = onChangeWorldTime
    })

    mapController:registerEvents(LocalPlayer, {
        onPositionChange = onPositionChange
    }):execute()

    -- Load Map
    g_minimap.clean()

    local minimapFile = '/minimap'
    local loadFnc = nil

    if otmm then
        minimapFile = minimapFile .. '.otmm'
        loadFnc = g_minimap.loadOtmm
    else
        minimapFile = minimapFile .. '_' .. g_game.getClientVersion() .. '.otcm'
        loadFnc = g_map.loadOtcm
    end

    if g_resources.fileExists(minimapFile) then
        loadFnc(minimapFile)
    end

    self.ui.minimapBorder.minimap:load()
end

function mapController:onGameEnd()
    -- Save Map
    if otmm then
        g_minimap.saveOtmm('/minimap.otmm')
    else
        g_map.saveOtcm('/minimap_' .. g_game.getClientVersion() .. '.otcm')
    end

    self.ui.minimapBorder.minimap:save()
end

function mapController:onTerminate()
    for _, hotkey in ipairs(MINIMAP_HOTKEYS) do
        Keybind.delete('Minimap', hotkey[1])
    end
    if iconTopMenu then
        iconTopMenu:destroy()
        iconTopMenu = nil
    end
end

function zoomIn()
    mapController.ui.minimapBorder.minimap:zoomIn()
end

function zoomOut()
    mapController.ui.minimapBorder.minimap:zoomOut()
end

function openCyclopediaMap()
    modules.game_cyclopedia.toggle('map')
end

function fullscreen()
    local minimapWidget = mapController.ui.minimapBorder.minimap
    if not minimapWidget then
        minimapWidget = fullscreenWidget
    end
    local zoom;

    if not minimapWidget then
        return
    end

    if minimapWidget.fullMapView then
        fullscreenWidget = nil
        minimapWidget:setParent(mapController.ui.minimapBorder)
        minimapWidget:fill('parent')
        mapController.ui:show()
        zoom = minimapWidget.zoomMinimap
        g_keyboard.unbindKeyDown('Escape')
        minimapWidget.fullMapView = false
    else
        fullscreenWidget = minimapWidget
        mapController.ui:hide(true)
        minimapWidget:setParent(modules.game_interface.getRootPanel())
        minimapWidget:fill('parent')
        zoom = minimapWidget.zoomFullmap
        g_keyboard.bindKeyDown('Escape', fullscreen)
        minimapWidget.fullMapView = true
    end

    local pos = oldPos or minimapWidget:getCameraPosition()
    oldPos = minimapWidget:getCameraPosition()
    minimapWidget:setZoom(zoom)
    minimapWidget:setCameraPosition(pos)
end

function upLayer()
    local slider = mapController.ui.layersSlider
    slider:changeLayer(slider:getLayer() - 1)
end

function downLayer()
    local slider = mapController.ui.layersSlider
    slider:changeLayer(slider:getLayer() + 1)
end

-- compass rose and "Scroll" hotkeys: -1, 0 or 1 in each axis; the centre brings the map back to the character
function onMinimapRoseClick(offsetX, offsetY)
    if offsetX == 0 and offsetY == 0 then
        resetMap()
    else
        mapController.ui.minimapBorder.minimap:scrollPixels(offsetX, offsetY, MINIMAP_ROSE_PIXELS)
    end
end

function resetMap()
    mapController.ui.minimapBorder.minimap:reset()
    local player = g_game.getLocalPlayer()
    if player then
        mapController.ui.layersSlider:setLayer(player:getPosition().z)
    end
end

function getMiniMapUi()
    return mapController.ui.minimapBorder.minimap
end

function extendedView(extendedView)
    if extendedView then
        if not iconTopMenu then
            iconTopMenu = modules.client_topmenu.addTopRightToggleButton('miniMap', tr('Show miniMap'),
                '/images/topbuttons/minimap', toggle)
            iconTopMenu:setOn(mapController.ui:isVisible())
            mapController.ui:setBorderColor('black')
            mapController.ui:setBorderWidth(2)
        end
    else
        if iconTopMenu then
            iconTopMenu:destroy()
            iconTopMenu = nil
        end
        mapController.ui:setBorderColor('alpha')
        mapController.ui:setBorderWidth(0)
        local mainRightPanel = modules.game_interface.getMainRightPanel()
        if not mainRightPanel:hasChild(mapController.ui) then
            mainRightPanel:insertChild(1, mapController.ui)
        end
        mapController.ui:show()

    end
    mapController.ui:setFreeMoving(extendedView)
end

function toggle()
    if iconTopMenu:isOn() then
        mapController.ui:hide()
        iconTopMenu:setOn(false)
    else
        mapController.ui:show()
        iconTopMenu:setOn(true)
    end
end
