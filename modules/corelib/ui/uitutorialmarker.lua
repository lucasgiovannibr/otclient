-- @docclass
-- TibiaTutorialMarker (data/styles/components/frame.otui): green frame that blinks around a widget.
--   local marker = g_ui.createWidget('TibiaTutorialMarker', window)
--   marker:setTarget(button)   follows the widget; it may live anywhere inside the window
--   marker:destroy()           stops it (it also goes away when the target is destroyed)

UITutorialMarker = extends(UIWidget, 'UITutorialMarker')

-- TibiaStyle.tutorialMarkerBorderMargins and the two NumberAnimation of TutorialOverlayTemplate (QML 0x1dd73a0)
local MARGIN = 10
local BLINK_MS = 500
local STEP_MS = 40

local function place(self)
    local target = self.target
    if target and not target:isDestroyed() then
        local rect = target:getRect()
        self:setRect({ x = rect.x - MARGIN, y = rect.y - MARGIN, width = rect.width + 2 * MARGIN,
            height = rect.height + 2 * MARGIN })
    end
end

local function release(self)
    if self.target then
        disconnect(self.target, self.targetHandlers)
        self.target = nil
    end
end

function UITutorialMarker:setTarget(target)
    release(self)
    self.target = target
    self.targetHandlers = {
        onGeometryChange = function() place(self) end,
        onDestroy = function()
            if not self:isDestroyed() then
                self:destroy()
            end
        end
    }
    connect(target, self.targetHandlers)
    self:raise()
    place(self)
end

function UITutorialMarker:onSetup()
    local start = g_clock.millis()
    self.blinkEvent = cycleEvent(function()
        local elapsed = (g_clock.millis() - start) % (2 * BLINK_MS)
        self:setOpacity(math.abs(1 - elapsed / BLINK_MS))
    end, STEP_MS)
end

function UITutorialMarker:onDestroy()
    removeEvent(self.blinkEvent)
    self.blinkEvent = nil
    release(self)
end
