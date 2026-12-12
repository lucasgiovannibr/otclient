-- @docclass
-- TibiaTargetSelection: the crosshair that waits for the player to pick a target. In the official client it is a C++
-- element (TTargetSelectionQuickItem) laid over the map, the container slots, the battle list and the action bar, plus
-- one event filter (TTargetSelectionEventFilter) that takes the mouse while the crosshair is on. Here:
--   TargetSelection.start(function(target, reason) ... end)   one click picks; returns false when the mouse is taken
--   TargetSelection.cancel([callback])                        ends it; with a callback, only when it is the one waiting
--   TargetSelection.isActive()
-- target, nil when nothing was picked:
--   { kind = 'map', tile }  { kind = 'item', item }  { kind = 'creature', creature }   all with widget and mousePosition
-- reason: 'selected', 'missed' (left click on something that is not a target) or 'cancelled' (any other button, Esc,
-- leaving the game, another selection).
-- Official rules (client.exe 15.40, FUN_1404e0730): only the left button picks, when released; the release of any button
-- ends the selection; Esc does nothing but end it, when released.

TargetSelection = {}

local current -- { callback, grabber }

local function finish(target, reason)
    local selection = current
    if not selection then
        return false
    end
    -- everything is released before the callback: it may open a window, a menu or another selection
    current = nil
    selection.grabber:ungrabMouse()
    selection.grabber:destroy()
    g_mouse.popTargetCursor()
    selection.callback(target, reason)
    return true
end

-- What a click at this position picks, or nil.
function TargetSelection.getTargetAt(mousePosition)
    local gameInterface = modules.game_interface
    local root = gameInterface and gameInterface.getRootPanel()
    local widget = root and root:recursiveGetChildByPos(mousePosition, false)
    if not widget then
        return nil
    end

    local target = { widget = widget, mousePosition = mousePosition }
    local className = widget:getClassName()
    if className == 'UIGameMap' then
        target.kind = 'map'
        target.tile = widget:getTile(mousePosition)
        return target.tile and target or nil
    elseif className == 'UIItem' and not widget:isVirtual() then
        target.kind = 'item'
        target.item = widget:getItem()
        return target.item and target or nil
    elseif className == 'UICreatureButton' then
        target.kind = 'creature'
        target.creature = widget:getCreature()
        return target.creature and target or nil
    end
    return nil
end

local function onMouseRelease(_, mousePosition, mouseButton)
    if mouseButton ~= MouseLeftButton then
        finish(nil, 'cancelled')
        return true
    end
    local target = TargetSelection.getTargetAt(mousePosition)
    finish(target, target and 'selected' or 'missed')
    return true
end

local function onEscapeReleased()
    finish(nil, 'cancelled')
end

local escapeBound = false

function TargetSelection.start(callback)
    finish(nil, 'cancelled')
    if g_ui.isMouseGrabbed() then
        return false
    end
    if not escapeBound then
        escapeBound = true
        g_keyboard.bindKeyUp('Escape', onEscapeReleased, rootWidget)
    end

    local grabber = g_ui.createWidget('UIWidget')
    grabber:setVisible(false)
    grabber:setFocusable(false)
    grabber.onMouseRelease = onMouseRelease
    current = { callback = callback, grabber = grabber }
    grabber:grabMouse()
    g_mouse.pushTargetCursor()
    return true
end

function TargetSelection.cancel(callback)
    if callback and not (current and current.callback == callback) then
        return false
    end
    return finish(nil, 'cancelled')
end

function TargetSelection.isActive()
    return current ~= nil
end

-- True while Esc belongs to the crosshair: whoever handles the key press has to leave it alone.
function TargetSelection.takesEscape()
    return current ~= nil and g_keyboard.isKeyPressed('Escape')
end

connect(g_game, { onGameEnd = function() TargetSelection.cancel() end })
