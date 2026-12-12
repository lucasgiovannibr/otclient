-- @docclass
-- Button that repeats while held, with the times of the official client (TibiaButton autoRepeat and
-- TibiaAutorepeatIconButton.qml): one action when the click is released; held for 350 ms, another every 60 ms.
-- trigger(widget, modifiers): the repeated ones get 0, as in the official (the keys count only in the click).
-- It stops when the button is released, disabled, hidden or destroyed; with stopOutside (official TibiaButton, not the
-- icon one) also when the mouse leaves it.
local AUTOREPEAT_DELAY, AUTOREPEAT_INTERVAL = 350, 60

function g_mouse.bindAutoRepeat(widget, trigger, stopOutside)
    local function canRepeat()
        return not widget:isDestroyed() and widget:isPressed() and widget:isEnabled() and widget:isVisible() and
            not (stopOutside and not widget:containsPoint(g_window.getMousePosition()))
    end
    connect(widget, {
        onClick = function()
            trigger(widget, g_keyboard.getModifiers())
        end,
        onMousePress = function(_, _, mouseButton)
            if mouseButton ~= MouseLeftButton then
                return false
            end
            removeEvent(widget.autoRepeatEvent)
            local function repeatTrigger()
                widget.autoRepeatEvent = nil
                if canRepeat() then
                    widget.autoRepeatEvent = scheduleEvent(repeatTrigger, AUTOREPEAT_INTERVAL)
                    trigger(widget, 0)
                end
            end
            widget.autoRepeatEvent = scheduleEvent(function()
                widget.autoRepeatEvent = nil
                if canRepeat() then
                    widget.autoRepeatEvent = scheduleEvent(repeatTrigger, AUTOREPEAT_INTERVAL)
                end
            end, AUTOREPEAT_DELAY)
            return true
        end
    })
end

function g_mouse.bindPressMove(widget, callback)
    connect(widget, {
        onMouseMove = function(widget, mousePos, mouseMoved)
            if widget:isPressed() then
                callback(mousePos, mouseMoved)
                return true
            end
        end
    })
end

function g_mouse.bindMove(widget, callback)
    connect(widget, {
        onMouseMove = function(widget, mousePos, mouseMoved)
            callback(mousePos, mouseMoved)
            return true
        end
    })
end

function g_mouse.bindPress(widget, callback, button)
    connect(widget, {
        onMousePress = function(widget, mousePos, mouseButton)
            if not button or button == mouseButton then
                callback(mousePos, mouseButton)
                return true
            end
            return false
        end
    })
end

function g_mouse.bindOnDrop(widget, callback)
    connect(widget, {
        onDrop = function(widget, mousePos)
            callback(mousePos, mouseButton)
            return true
        end
    })
end

-- The crosshair cursor, of an object being dragged and of TargetSelection. The mode of each push is remembered, so the
-- native cursor option can change in between.
local targetCursors = {}

function g_mouse.pushTargetCursor()
    local native = modules.client_options and modules.client_options.getOption('nativeCursor') or false
    table.insert(targetCursors, native)
    if native then
        g_window.setSystemCursor('cross')
    else
        g_mouse.pushCursor('target')
    end
end

function g_mouse.popTargetCursor()
    local native = table.remove(targetCursors)
    if native == nil then
        return
    end
    if native then
        g_window.restoreMouseCursor()
    else
        g_mouse.popCursor('target')
    end
end
