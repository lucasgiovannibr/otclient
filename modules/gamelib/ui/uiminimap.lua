function UIMinimap:onCreate()
    self.autowalk = true
end

function UIMinimap:onSetup()
    self.flagWindow = nil
    self.floorUpWidget = self:getChildById('floorUpButton')
    self.floorDownWidget = self:getChildById('floorDownButton')
    self.zoomInWidget = self:getChildById('zoomInButton')
    self.zoomOutWidget = self:getChildById('zoomOutButton')
    self.flags = {}
    self.fullMapView = false
    self.zoomMinimap = 0
    self.zoomFullmap = 0
    self.alternatives = {}
    self.onAddAutomapFlag = function(pos, icon, description)
        self:addFlag(pos, icon, description)
    end
    self.onRemoveAutomapFlag = function(pos, icon, description)
        self:removeFlag(pos, icon, description)
    end
    connect(g_game, {
        onAddAutomapFlag = self.onAddAutomapFlag,
        onRemoveAutomapFlag = self.onRemoveAutomapFlag
    })
end

function UIMinimap:onDestroy()
    for _, widget in pairs(self.alternatives) do
        widget:destroy()
    end
    self.alternatives = {}
    disconnect(g_game, {
        onAddAutomapFlag = self.onAddAutomapFlag,
        onRemoveAutomapFlag = self.onRemoveAutomapFlag
    })
    self:destroyFlagWindow()
    self.flags = {}
end

function UIMinimap:onVisibilityChange()
    if not self:isVisible() then
        self:destroyFlagWindow()
    end
end

-- a mark shows only on its own floor (the engine parks the others at a screen corner) and
-- while a filter, such as the Cyclopedia one, does not hide it
function UIMinimap:updateFlagVisibility(flag)
    local camera = self:getCameraPosition()
    flag:setVisible(camera ~= nil and flag.pos.z == camera.z and not flag.filterHidden)
end

function UIMinimap:onCameraPositionChange(cameraPos)
    if self.cross then
        self:setCrossPosition(self.cross.pos)
    end
    for _, flag in pairs(self.flags or {}) do
        self:updateFlagVisibility(flag)
    end
end

function UIMinimap:hideFloor()
    self.floorUpWidget:hide()
    self.floorDownWidget:hide()
end

function UIMinimap:hideZoom()
    self.zoomInWidget:hide()
    self.zoomOutWidget:hide()
end

function UIMinimap:disableAutoWalk()
    self.autowalk = false
end

function UIMinimap:load()
    local settings = g_settings.getNode('Minimap')
    if settings then
        if settings.flags then
            for _, flag in pairs(settings.flags) do
                self:addFlag(flag.position, flag.icon, flag.description)
            end
        end
        self.zoomMinimap = settings.zoom
        self.zoomFullmap = settings.zoomFull or settings.zoom
        self:setZoom(self.zoomMinimap)
    end

    -- no marks saved yet: take them from the official file, if one was copied to minimap/minimapmarkers.bin
    if #self.flags == 0 then
        for _, mark in ipairs(MinimapMarkers.read() or {}) do
            self:addFlag(mark.position, mark.icon, mark.description)
        end
    end
end

function UIMinimap:save()
    local settings = {
        flags = {}
    }
    for _, flag in pairs(self.flags) do
        if not flag.temporary then
            table.insert(settings.flags, {
                position = flag.pos,
                icon = flag.icon,
                description = flag.description
            })
        end
    end
    settings.zoom = self.zoomMinimap
    settings.zoomFull = self.zoomFullmap
    g_settings.setNode('Minimap', settings)

    -- same marks in the official file format, so it can be exchanged with the official client
    local marks = {}
    for _, flag in ipairs(settings.flags) do
        if tonumber(flag.icon) then
            table.insert(marks, { position = flag.position, icon = tonumber(flag.icon), description = flag.description })
        end
    end
    MinimapMarkers.write(marks)
end

local function onFlagMouseRelease(widget, pos, button)
    if button == MouseLeftButton then
        local player = g_game.getLocalPlayer()
        if Position.distance(player:getPosition(), widget.pos) > 250 then
            modules.game_textmessage.displayStatusMessage(tr('Destination is out of range.'))
            return false
        end

        if widget:getParent().autowalk then
            player:autoWalk(widget.pos)
        end
        return true

    elseif button == MouseRightButton then
        local menu = g_ui.createWidget('PopupMenu')
        menu:setGameMenu(true)
        local minimap = widget:getParent()
        menu:addOption(tr('Edit Minimap Mark'), function()
            minimap:createFlagWindow(widget.pos)
        end)
        menu:addOption(tr('Delete Minimap Mark'), function()
            minimap:deleteFlag(widget)
        end)
        menu:display(pos)
        return true
    end
    return false
end

function UIMinimap:setCrossPosition(pos)
    local cross = self.cross
    if not self.cross then
        cross = g_ui.createWidget('MinimapCross', self)
        if self:getParent():getId() == "MapBase" then
            cross:setIcon('/game_cyclopedia/images/icon-map-player')
        else
            cross:setIcon('/images/game/minimap/cross')
        end
        self.cross = cross
    end

    pos.z = self:getCameraPosition().z
    cross.pos = pos
    if pos then
        self:centerInPosition(cross, pos)
    else
        cross:breakAnchors()
    end
end

-- official sheet of the marks: 40 cells of 11x11 (0-19 classic, 20-39 added in 15.40)
local MARK_SHEET = '/images/game/minimap/markers'
local MARK_COUNT = 40
local MARK_SIZE = 11

function UIMinimap.getMarkSheet()
    return MARK_SHEET, MARK_COUNT, MARK_SIZE
end

-- makes the marks of this minimap equal to those of another one (no change signal, so two maps can mirror each other)
function UIMinimap:syncFlags(source)
    for _, flag in ipairs(table.copy(self.flags)) do
        if not flag.temporary and not source:getFlag(flag.pos) then
            flag:destroy()
        end
    end
    for _, other in ipairs(source.flags) do
        if not other.temporary then
            local mine = self:getFlag(other.pos)
            if not mine or mine.icon ~= other.icon or mine.description ~= other.description then
                self:addFlag(other.pos, other.icon, other.description)
            end
        end
    end
end

-- a tile holds one mark: adding on a marked tile replaces the old one
function UIMinimap:addFlag(pos, icon, description, temporary)
    if not pos or not icon then
        return
    end
    local old = self:getFlag(pos)
    if old then
        old:destroy()
    end
    temporary = temporary or false

    local flag = g_ui.createWidget('MinimapFlag')
    self:insertChild(1, flag)
    flag.pos = { x = pos.x, y = pos.y, z = pos.z }
    flag.description = description
    flag.icon = icon
    flag.temporary = temporary
    local index = tonumber(icon)
    if index then
        if index < 0 or index >= MARK_COUNT then
            index = 0
            flag.icon = 0
        end
        flag:setIcon(MARK_SHEET)
        flag:setIconClip({ x = index * MARK_SIZE, y = 0, width = MARK_SIZE, height = MARK_SIZE })
    else
        flag:setIcon(resolvepath(icon, 1))
    end
    flag:setTooltip(description)
    flag.onMouseRelease = onFlagMouseRelease
    flag.onDestroy = function()
        table.removevalue(self.flags, flag)
    end
    table.insert(self.flags, flag)
    self:centerInPosition(flag, pos)
    self:updateFlagVisibility(flag)
end

function UIMinimap:addAlternativeWidget(widget, pos, maxZoom)
    widget.pos = pos
    widget.maxZoom = maxZoom or 0
    widget.minZoom = minZoom
    table.insert(self.alternatives, widget)
end

function UIMinimap:setAlternativeWidgetsVisible(show)
    local layout = self:getLayout()
    layout:disableUpdates()
    for _, widget in pairs(self.alternatives) do
        if show then
            self:insertChild(1, widget)
            self:centerInPosition(widget, widget.pos)
        else
            self:removeChild(widget)
        end
    end
    layout:enableUpdates()
    layout:update()
end

function UIMinimap:onZoomChange(zoom)
    if self.fullMapView then
        self.zoomFullmap = zoom
    else
        self.zoomMinimap = zoom
    end

    for _, widget in pairs(self.alternatives or {}) do
        if (not widget.minZoom or widget.minZoom >= zoom) and widget.maxZoom <= zoom then
            widget:show()
        else
            widget:hide()
        end
    end
end

function UIMinimap:getFlag(pos)
    for _, flag in pairs(self.flags) do
        if flag.pos.x == pos.x and flag.pos.y == pos.y and flag.pos.z == pos.z then
            return flag
        end
    end
    return nil
end

-- removal asked by the player: also tells the owner of the minimap to save
function UIMinimap:deleteFlag(flag)
    flag:destroy()
    signalcall(self.onFlagsChanged, self)
end

function UIMinimap:removeFlag(pos, icon, description)
    local flag = self:getFlag(pos)
    if flag then
        flag:destroy()
    end
end

function UIMinimap:reset()
    local player = g_game.getLocalPlayer()
    if player then
        self:setCameraPosition(player:getPosition())
    end
end

-- moves the camera by screen pixels in a direction (-1, 0 or 1 in each axis), in whole tiles and at least one
function UIMinimap:scrollPixels(directionX, directionY, pixels)
    local tiles = math.max(1, math.floor(pixels / self:getScale() + 0.5))
    local camera = self:getCameraPosition()
    self:setCameraPosition({
        x = camera.x + directionX * tiles,
        y = camera.y + directionY * tiles,
        z = camera.z
    })
end

function UIMinimap:move(x, y)
    local cameraPos = self:getCameraPosition()
    local scale = self:getScale()
    if scale > 1 then
        scale = 1
    end
    local dx = x / scale
    local dy = y / scale
    local pos = {
        x = cameraPos.x - dx,
        y = cameraPos.y - dy,
        z = cameraPos.z
    }
    self:setCameraPosition(pos)
end

function UIMinimap:onMouseWheel(mousePos, direction)
    local keyboardModifiers = g_keyboard.getModifiers()
    if direction == MouseWheelUp and keyboardModifiers == KeyboardNoModifier then
        self:zoomIn()
    elseif direction == MouseWheelDown and keyboardModifiers == KeyboardNoModifier then
        self:zoomOut()
    elseif direction == MouseWheelDown and g_keyboard.isPrimaryModifierOnly(keyboardModifiers) then
        self:floorUp(1)
    elseif direction == MouseWheelUp and g_keyboard.isPrimaryModifierOnly(keyboardModifiers) then
        self:floorDown(1)
    end
end

function UIMinimap:onMousePress(pos, button)
    if not self:isDragging() then
        self.allowNextRelease = true
    end
end

function UIMinimap:onMouseRelease(pos, button)
    if not self.allowNextRelease then
        return true
    end
    self.allowNextRelease = false

    local mapPos = self:getTilePosition(pos)
    if not mapPos then
        return false
    end

    if button == MouseLeftButton then
        local player = g_game.getLocalPlayer()
        if g_keyboard.isCtrlPressed() and g_keyboard.isShiftPressed() then
            return g_game.sendGmTeleport(mapPos)
        end
        if Position.distance(player:getPosition(), mapPos) > 250 then
            modules.game_textmessage.displayStatusMessage(tr('Destination is out of range.'))
            return false
        end

        if self.autowalk then
            player:autoWalk(mapPos)
        end
        return true
    elseif button == MouseRightButton then
        local menu = g_ui.createWidget('PopupMenu')
        menu:setGameMenu(true)
        menu:addOption(tr('Create Minimap Mark'), function()
            self:createFlagWindow(mapPos)
        end)
        menu:display(pos)
        return true
    end
    return false
end

function UIMinimap:onDragEnter(pos)
    self.dragReference = pos
    self.dragCameraReference = self:getCameraPosition()
    return true
end

function UIMinimap:onDragMove(pos, moved)
    local scale = self:getScale()
    local dx = (self.dragReference.x - pos.x) / scale
    local dy = (self.dragReference.y - pos.y) / scale
    local pos = {
        x = self.dragCameraReference.x + dx,
        y = self.dragCameraReference.y + dy,
        z = self.dragCameraReference.z
    }
    self:setCameraPosition(pos)
    return true
end

function UIMinimap:onDragLeave(widget, pos)
    return true
end

function UIMinimap:onStyleApply(styleName, styleNode)
    for name, value in pairs(styleNode) do
        if name == 'autowalk' then
            self.autowalk = value
        end
    end
end

-- "Edit Mark" window: creates a mark on pos, or edits the one that is already there
function UIMinimap:createFlagWindow(pos)
    if self.flagWindow then
        return
    end
    if not pos then
        return
    end

    local window = g_ui.createWidget('MinimapFlagWindow', rootWidget)
    self.flagWindow = window
    local existing = self:getFlag(pos)

    local description = window:getChildById('description')
    local grid = window:getChildById('markGrid')
    local okButton = window:getChildById('okButton')
    local cancelButton = window:getChildById('cancelButton')

    local _, count = UIMinimap.getMarkSheet()
    local group = UIRadioGroup.create()
    for i = 0, count - 1 do
        local button = g_ui.createWidget('TibiaMinimapMarkSelectionButton', grid)
        button:setIconCell(i)
        button.icon = i
        group:addWidget(button)
    end

    local firstIcon = existing and tonumber(existing.icon) or 0
    group:selectWidget(grid:getChildByIndex(math.min(math.max(firstIcon, 0), count - 1) + 1))
    if existing and existing.description then
        description:setText(existing.description)
    end
    description:focus()

    local successFunc = function()
        local selected = group:getSelectedWidget()
        self:addFlag(pos, selected and selected.icon or 0, description:getText())
        self:destroyFlagWindow()
        signalcall(self.onFlagsChanged, self)
    end

    local cancelFunc = function()
        self:destroyFlagWindow()
    end

    okButton.onClick = successFunc
    cancelButton.onClick = cancelFunc

    window.onEnter = successFunc
    window.onEscape = cancelFunc

    window.onDestroy = function()
        group:destroy()
        if self.flagWindow == window then
            self.flagWindow = nil
        end
    end
end

function UIMinimap:destroyFlagWindow()
    if self.flagWindow then
        self.flagWindow:destroy()
        self.flagWindow = nil
    end
end
