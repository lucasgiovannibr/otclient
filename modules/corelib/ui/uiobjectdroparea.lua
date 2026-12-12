-- @docclass
-- TibiaObjectDropArea (data/styles/components/droparea.otui): the part of a window that takes, or refuses, an object
-- dragged from a container, the inventory or the map. Declare it over the content (it is phantom and has no look of
-- its own): while an object is over it there is a 1 px outline, white when it takes the object and red when not.
--   accepts: false                                  refuses: red outline, reject cursor, the drop does nothing
--   area.onObjectDropped = function(area, item, mousePos)   without it the drop goes on to the widgets below
--   area.onObjectOver = function(area, over)        the object came in or went away
--   area:isObjectOver()

UIObjectDropArea = extends(UIWidget, 'UIObjectDropArea')

local POLL_MS = 30
local areas = {} -- by a key of our own: the engine hands the same widget as different Lua values
local pollEvent

-- the area, or something of the window it covers, has to be what is under the mouse: not another window on top
local function isReachable(area, position)
    local owner = area:getParent()
    for _, widget in ipairs(rootWidget:recursiveGetChildrenByPos(position)) do
        if widget == area then
            return true
        end
        if not widget:isPhantom() then
            local parent = widget
            while parent and parent ~= owner do
                parent = parent:getParent()
            end
            return parent == owner
        end
    end
    return false
end

local function poll()
    local dragging = g_ui.getDraggingWidget()
    local thing = dragging and dragging.currentDragThing
    local position = thing and thing:isItem() and g_window.getMousePosition()
    for _, area in pairs(areas) do
        -- not over the slot the drag started from
        area:setObjectOver(position and area:isVisible() and area:containsPoint(position) and
            not dragging:containsPoint(position) and isReachable(area, position) or false)
    end
end

function UIObjectDropArea:onStyleApply(styleName, styleNode)
    signalcall(UIWidget.onStyleApply, self, styleName, styleNode)
    if styleNode['accepts'] ~= nil and self.accepts == nil then
        self.accepts = toboolean(styleNode['accepts'])
    end
end

function UIObjectDropArea:onSetup()
    self.areaKey = {}
    areas[self.areaKey] = self
    pollEvent = pollEvent or cycleEvent(poll, POLL_MS)
end

function UIObjectDropArea:onDestroy()
    self:setObjectOver(false)
    if self.areaKey then
        areas[self.areaKey] = nil
    end
    if not next(areas) then
        removeEvent(pollEvent)
        pollEvent = nil
    end
end

function UIObjectDropArea:setAccepts(accepts)
    if self.accepts ~= accepts then
        self:setObjectOver(false)
        self.accepts = accepts
    end
end

function UIObjectDropArea:isObjectOver()
    return self.objectOver == true
end

function UIObjectDropArea:setObjectOver(over)
    if over == self:isObjectOver() then
        return
    end
    self.objectOver = over
    local refuses = over and self.accepts == false
    if over then
        self:raise()
    end
    self:setChecked(refuses)
    self:setOn(over)

    if refuses and not (modules.client_options and modules.client_options.getOption('nativeCursor')) then
        g_mouse.pushCursor('target-reject')
        self.cursorPushed = true
    elseif self.cursorPushed then
        g_mouse.popCursor('target-reject')
        self.cursorPushed = nil
    end
    signalcall(self.onObjectOver, self, over)
end

function UIObjectDropArea:onDrop(widget, mousePos)
    local item = widget and widget.currentDragThing
    if not item or not item:isItem() then
        return false
    end
    self:setObjectOver(false)
    if self.accepts == false then
        return true -- nothing underneath receives it
    end
    if not self.onObjectDropped then
        return false
    end
    self.onObjectDropped(self, item, mousePos)
    return true
end
