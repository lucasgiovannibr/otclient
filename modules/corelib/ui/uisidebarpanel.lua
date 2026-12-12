-- @docclass
-- TibiaSidebarPanel (data/styles/components/sidebarpanel.otui): block of the main right panel (minimap, health and
-- mana, inventory, Store and buttons). As in the official client (QML 0x1c727f0) it is dragged only up and down:
-- it swaps place with a neighbour when its leading edge passes the neighbour's middle, and slides into its place
-- when dropped. The panel that holds the blocks gets onSidebarPanelsReordered(container) after a change.
--   panel:setFreeMoving(true)   extended view: the block is dragged and docked like any mini window

UISidebarPanel = extends(UIMiniWindow, 'UISidebarPanel')

local SETTLE_MS = 50 -- official NumberAnimation, Easing.OutQuad

local function visibleNeighbour(container, index, step)
    index = index + step
    local child = container:getChildByIndex(index)
    while child and not child:isExplicitlyVisible() do
        index = index + step
        child = container:getChildByIndex(index)
    end
    return child, index
end

-- the layout is only applied on the next event, so the place comes from the heights
local function topOf(container, widget)
    local y = container:getY() + container:getPaddingTop()
    for _, child in ipairs(container:getChildren()) do
        if child == widget then
            return y
        end
        if child:isExplicitlyVisible() then
            y = y + child:getHeight()
        end
    end
    return y
end

function UISidebarPanel:setFreeMoving(free)
    free = free and true or false
    self.moveOnlyToMain = not free
    self:getChildById('background'):setVisible(free)
end

function UISidebarPanel:onDragEnter(mousePos)
    if not self.moveOnlyToMain then
        return UIMiniWindow.onDragEnter(self, mousePos)
    end
    local container = self:getParent()
    if self.slot or not container or container:getClassName() ~= 'UIMiniWindowContainer' then
        return false
    end

    local position, index = self:getPosition(), container:getChildIndex(self)
    local slot = g_ui.createWidget('UIWidget')
    slot:setId('sidebarPanelSlot')
    slot:setPhantom(true)
    slot:setHeight(self:getHeight())
    slot.panelHeight = self:getHeight() -- counted by reloadMainPanelSizes
    self.slot, self.slotStartIndex = slot, index

    self.UIMiniWindowContainer = false -- the containers under the mouse do not take it when it is dropped
    container:removeChild(self)
    container:insertChild(index, slot)
    container:getParent():addChild(self)
    self:setPosition(position)
    self:getChildById('background'):setVisible(true)
    self.dragOffsetY = mousePos.y - position.y
    return true
end

function UISidebarPanel:onDragMove(mousePos, mouseMoved)
    if not self.slot then
        return UIMiniWindow.onDragMove(self, mousePos, mouseMoved)
    end
    local container, root = self.slot:getParent(), self:getParent()
    local height, oldY = self:getHeight(), self:getY()
    local y = math.max(root:getY(), math.min(mousePos.y - self.dragOffsetY, root:getY() + root:getHeight() - height))
    self:setPosition({ x = self:getX(), y = y })

    local step = y < oldY and -1 or 1
    while y ~= oldY do
        local neighbour, index = visibleNeighbour(container, container:getChildIndex(self.slot), step)
        if not neighbour then
            break
        end
        local middle = topOf(container, neighbour) + neighbour:getHeight() / 2
        if step < 0 and y >= middle or step > 0 and y + height <= middle then
            break
        end
        container:moveChildToIndex(self.slot, index)
    end
    return true
end

function UISidebarPanel:onDragLeave(droppedWidget, mousePos)
    if not self.slot then
        return UIMiniWindow.onDragLeave(self, droppedWidget, mousePos)
    end
    local from, start = self:getY(), g_clock.millis()
    self.settleEvent = cycleEvent(function()
        local progress = math.min((g_clock.millis() - start) / SETTLE_MS, 1)
        if progress == 1 or self.slot:isDestroyed() then
            return self:settle()
        end
        local target = topOf(self.slot:getParent(), self.slot)
        self:setPosition({ x = self:getX(), y = math.floor(from + (target - from) * progress * (2 - progress)) })
    end, 10)
    return true
end

-- puts the block in the place kept by the slot
function UISidebarPanel:settle()
    removeEvent(self.settleEvent)
    self.settleEvent = nil
    local slot, startIndex = self.slot, self.slotStartIndex
    self.slot, self.slotStartIndex = nil, nil
    self.UIMiniWindowContainer = true
    self:getChildById('background'):setVisible(not self.moveOnlyToMain)
    if not slot or slot:isDestroyed() then
        return
    end
    local container = slot:getParent()
    local index = container:getChildIndex(slot)
    slot:destroy()
    -- the extended view may have docked the block somewhere else in the meantime
    if self:getParent() == container:getParent() then
        self:getParent():removeChild(self)
        container:insertChild(index, self)
        if index ~= startIndex then
            signalcall(container.onSidebarPanelsReordered, container)
        end
    end
end

function UISidebarPanel:onDestroy()
    removeEvent(self.settleEvent)
    self.settleEvent = nil
    if self.slot and not self.slot:isDestroyed() then
        self.slot:destroy()
    end
    self.slot = nil
end
