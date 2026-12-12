-- Crosshair offline tests: TargetSelection (modules/corelib/ui/uitargetselection.lua) with the rules read in the
-- official client (TTargetSelectionEventFilter) and every window that asks for a target.
--   powershell -File tools\run_lua_tests.ps1 -Suite targetselection
-- Each result goes to the log as "LUATEST PASS|FAIL <name>". Nothing here talks to a real server: the mouse release is
-- handed to the widget that holds the mouse, and the sends of g_game are replaced.

local passed, failed = 0, 0

local function report(name, ok, detail)
    if ok then
        passed = passed + 1
        g_logger.info('LUATEST PASS ' .. name)
    else
        failed = failed + 1
        g_logger.info('LUATEST FAIL ' .. name .. ' ' .. tostring(detail or ''))
    end
end

local function eq(actual, expected, label)
    if actual ~= expected then
        error((label or 'value') .. ': expected ' .. tostring(expected) .. ', got ' .. tostring(actual), 2)
    end
end

local BACKPACK, GOLD = 2854, 3031
local replaced = {}

local function replace(owner, name, value)
    table.insert(replaced, { owner, name, owner[name] })
    owner[name] = value
end

local function restore()
    for i = #replaced, 1, -1 do
        replaced[i][1][replaced[i][2]] = replaced[i][3]
    end
    replaced = {}
end

local function test(name, fn)
    local ok, err = pcall(fn)
    TargetSelection.cancel()
    restore()
    report(name, ok, err)
end

-- starts the crosshair through fn and returns the widget that took the mouse
local function grabberOf(fn)
    local grabber
    local create = g_ui.createWidget
    g_ui.createWidget = function(style, parent)
        local widget = create(style, parent)
        if style == 'UIWidget' and not parent then
            grabber = widget
        end
        return widget
    end
    local ok, err = pcall(fn)
    g_ui.createWidget = create
    if not ok then error(err, 0) end
    return grabber
end

local function release(grabber, button, position)
    signalcall(grabber.onMouseRelease, grabber, position or { x = 1, y = 1 }, button or MouseLeftButton)
end

local function pick(grabber, target)
    local original = TargetSelection.getTargetAt
    TargetSelection.getTargetAt = function() return target end
    local ok, err = pcall(release, grabber)
    TargetSelection.getTargetAt = original
    if not ok then error(err, 0) end
end

local function mapTarget(thing, position)
    return { kind = 'map', tile = {
        getTopUseThing = function() return thing end,
        getTopMultiUseThing = function() return thing end,
        getTopMoveThing = function() return thing end,
        getTopCreature = function() return nil end,
        getPosition = function() return position end
    } }
end

local function run()
    g_game.setClientVersion(g_game.getFixedClientVersion())
    g_game.setProtocolVersion(1540)
    for _, name in ipairs({ 'game_interface', 'game_actionbar', 'game_hotkeys', 'game_imbuing', 'game_quickloot' }) do
        g_modules.ensureModuleLoaded(name)
    end
    local interface = modules.game_interface
    interface.getRootPanel():show()

    local function watch()
        local seen = { calls = 0, pushed = 0 }
        replace(g_mouse, 'pushCursor', function(name) eq(name, 'target'); seen.pushed = seen.pushed + 1 end)
        replace(g_mouse, 'popCursor', function(name) eq(name, 'target'); seen.pushed = seen.pushed - 1 end)
        replace(modules.client_options, 'getOption', function() return false end)
        seen.callback = function(target, reason)
            seen.calls = seen.calls + 1
            seen.target, seen.reason = target, reason
            seen.freeInCallback = not g_ui.isMouseGrabbed() and seen.pushed == 0 and not TargetSelection.isActive()
        end
        return seen
    end

    test('start takes the mouse and shows the crosshair; a left click picks and gives both back first', function()
        local seen = watch()
        local grabber = grabberOf(function() eq(TargetSelection.start(seen.callback), true, 'started') end)
        eq(g_ui.isMouseGrabbed(), true, 'grabbed'); eq(seen.pushed, 1, 'cursor'); eq(TargetSelection.isActive(), true)
        local target = { kind = 'item', item = Item.create(GOLD, 1) }
        pick(grabber, target)
        eq(seen.calls, 1); eq(seen.target, target); eq(seen.reason, 'selected')
        eq(seen.freeInCallback, true, 'released before the callback')
    end)

    test('left click on something that is not a target ends it as missed', function()
        local seen = watch()
        pick(grabberOf(function() TargetSelection.start(seen.callback) end), nil)
        eq(seen.calls, 1); eq(seen.target, nil); eq(seen.reason, 'missed'); eq(g_ui.isMouseGrabbed(), false)
    end)

    test('right and middle buttons cancel, over a target too', function()
        for _, button in ipairs({ MouseRightButton, MouseMidButton }) do
            local seen = watch()
            local grabber = grabberOf(function() TargetSelection.start(seen.callback) end)
            replace(TargetSelection, 'getTargetAt', function() return { kind = 'item' } end)
            release(grabber, button)
            eq(seen.calls, 1); eq(seen.target, nil); eq(seen.reason, 'cancelled'); eq(seen.pushed, 0)
            restore()
        end
    end)

    test('Esc: the press belongs to the crosshair, the release cancels it', function()
        local seen = watch()
        TargetSelection.start(seen.callback)
        replace(g_keyboard, 'isKeyPressed', function(key) return key == 'Escape' end)
        eq(TargetSelection.takesEscape(), true, 'takes the press')
        local closed = false
        local window = g_ui.createWidget('UIWindow', rootWidget)
        window.onEscape = function() closed = true end
        window:onKeyPress(KeyEscape, KeyboardNoModifier, 0)
        eq(closed, false, 'windows do not close'); eq(seen.calls, 0, 'still waiting')
        signalcall(rootWidget.onKeyUp, rootWidget, KeyEscape, KeyboardNoModifier)
        eq(seen.calls, 1); eq(seen.reason, 'cancelled'); eq(TargetSelection.takesEscape(), false)
        window:onKeyPress(KeyEscape, KeyboardNoModifier, 0)
        eq(closed, true, 'the next Esc closes the window')
        window:destroy()
    end)

    test('a new selection cancels the one waiting', function()
        local first, second = watch(), nil
        TargetSelection.start(first.callback)
        second = { calls = 0 }
        local other = function(_, reason) second.calls = second.calls + 1; second.reason = reason end
        eq(TargetSelection.start(other), true, 'second started')
        eq(first.calls, 1); eq(first.reason, 'cancelled'); eq(second.calls, 0); eq(first.pushed, 1, 'one cursor')
        eq(TargetSelection.cancel(first.callback), false, 'not the one waiting')
        eq(TargetSelection.isActive(), true)
        eq(TargetSelection.cancel(other), true); eq(second.reason, 'cancelled')
    end)

    test('with the mouse taken by a menu it does not start', function()
        local seen = watch()
        local menu = g_ui.createWidget('UIWidget', rootWidget)
        menu:grabMouse()
        eq(TargetSelection.start(seen.callback), false); eq(seen.calls, 0); eq(seen.pushed, 0)
        menu:ungrabMouse(); menu:destroy()
    end)

    test('the native cursor option may change while the crosshair is on', function()
        local native, calls = true, {}
        replace(modules.client_options, 'getOption', function() return native end)
        replace(g_window, 'setSystemCursor', function(name) table.insert(calls, name) end)
        replace(g_window, 'restoreMouseCursor', function() table.insert(calls, 'restore') end)
        replace(g_mouse, 'popCursor', function() table.insert(calls, 'pop') end)
        g_mouse.pushTargetCursor(); native = false; g_mouse.popTargetCursor(); g_mouse.popTargetCursor()
        eq(table.concat(calls, ' '), 'cross restore')
    end)

    test('what a position picks: container slot, virtual item, creature entry, empty map', function()
        local root = interface.getRootPanel()
        local function at(style, setup)
            local widget = g_ui.createWidget(style, root)
            widget:breakAnchors(); widget:setPhantom(false)
            widget:setSize({ width = 34, height = 34 }); widget:setPosition({ x = 300, y = 300 }); widget:raise()
            setup(widget)
            local target = TargetSelection.getTargetAt({ x = 310, y = 310 })
            widget:destroy()
            return target
        end
        local slot = at('UIItem', function(w) w:setItem(Item.create(GOLD, 5)) end)
        eq(slot and slot.kind, 'item'); eq(slot.item:getId(), GOLD)
        eq(at('UIItem', function() end), nil, 'empty slot')
        eq(at('UIItem', function(w) w:setVirtual(true); w:setItemId(GOLD) end), nil, 'virtual item')
        local creature = {}
        local entry = at('UICreatureButton', function(w) w.getCreature = function() return creature end end)
        eq(entry and entry.kind, 'creature'); eq(entry.creature, creature)
        local map = interface.getMapPanel()
        eq(TargetSelection.getTargetAt({ x = map:getX() + 100, y = map:getY() + 100 }), nil, 'no tile offline')
    end)

    test('use with: tile, item and creature go to g_game.useWith; a cancel sends nothing', function()
        local sent
        replace(g_game, 'useWith', function(thing, target) sent = { thing, target } end)
        local rope, gold, creature = Item.create(BACKPACK, 1), Item.create(GOLD, 1), {}
        for _, case in ipairs({ { mapTarget(gold), gold }, { { kind = 'item', item = gold }, gold },
            { { kind = 'creature', creature = creature }, creature } }) do
            sent = nil
            pick(grabberOf(function() interface.startUseWith(rope) end), case[1])
            assert(sent, 'sent'); eq(sent[1], rope); eq(sent[2], case[2])
        end
        sent = nil
        release(grabberOf(function() interface.startUseWith(rope) end), MouseRightButton)
        eq(sent, nil, 'cancelled')
    end)

    test('spell aim: tile and creature give a position, item and cancel give nil once', function()
        local here = { x = 10, y = 20, z = 7 }
        local creature = { getPosition = function() return here end }
        local calls, position
        local callback = function(value) calls = calls + 1; position = value end
        local function aim(target)
            calls, position = 0, nil
            pick(grabberOf(function() interface.startSpellAim(callback) end), target)
            eq(calls, 1, 'one callback')
            return position
        end
        eq(aim(mapTarget(nil, here)), here); eq(aim({ kind = 'creature', creature = creature }), here)
        eq(aim({ kind = 'item', item = {} }), nil); eq(aim(nil), nil)
        calls = 0
        interface.startSpellAim(callback); TargetSelection.cancel(); eq(calls, 1); eq(position, nil)
    end)

    test('trade with: only creatures', function()
        local sent
        replace(g_game, 'requestTrade', function(_, creature) sent = creature end)
        local item, creature = Item.create(GOLD, 1), {}
        pick(grabberOf(function() interface.startTradeWith(item) end), { kind = 'creature', creature = creature })
        eq(sent, creature); sent = nil
        pick(grabberOf(function() interface.startTradeWith(item) end), mapTarget(item)); eq(sent, nil, 'no creature')
        pick(grabberOf(function() interface.startTradeWith(item) end), { kind = 'item', item = item }); eq(sent, nil)
    end)

    test('action bar, assign object: left click on nothing warns, the right button only cancels', function()
        local bar, warned, assigned = modules.game_actionbar, 0, nil
        replace(modules.game_textmessage, 'displayFailureMessage', function() warned = warned + 1 end)
        replace(bar, 'assignItem', function(_, id) assigned = id end)
        pick(grabberOf(function() bar.assignItemEvent({}) end), mapTarget(nil)); eq(warned, 1, 'empty tile')
        release(grabberOf(function() bar.assignItemEvent({}) end), MouseRightButton); eq(warned, 1, 'cancelled')
        eq(assigned, nil)
        pick(grabberOf(function() bar.assignItemEvent({}) end), { kind = 'item', item = Item.create(BACKPACK, 1) })
        eq(assigned, BACKPACK)
    end)

    test('hotkeys and quick loot come back after a cancel', function()
        replace(g_game, 'isOnline', function() return true end)
        local hotkeys = modules.game_hotkeys
        local shown = 0
        replace(hotkeys, 'show', function() shown = shown + 1 end)
        release(grabberOf(function() hotkeys.startChooseItem() end), MouseRightButton)
        eq(shown, 1, 'hotkeys')

        local quickloot = modules.game_quickloot
        local visible
        local ui = quickloot.quickLootController.ui
        assert(ui, 'quick loot window')
        replace(ui, 'show', function() visible = true end)
        replace(ui, 'hide', function() visible = false end)
        local row = { getId = function() return '31' end, item = { setItem = function(self, item) self.set = item end } }
        local button = { Select = 4, getParent = function() return row end }
        for _, target in ipairs({ false, { kind = 'creature', creature = {} } }) do
            local grabber = grabberOf(function() quickloot.QuickLoot.chooseItem(button) end)
            eq(visible, false, 'hidden while picking')
            if target then pick(grabber, target) else release(grabber, MouseRightButton) end
            eq(visible, true, 'back'); eq(row.item.set, nil)
        end
        local sent
        replace(g_game, 'openContainerQuickLoot', function(action, category) sent = action .. ' ' .. category end)
        local bag = Item.create(BACKPACK, 1)
        pick(grabberOf(function() quickloot.QuickLoot.chooseItem(button) end), { kind = 'item', item = bag })
        eq(sent, '4 31'); eq(row.item.set, bag); eq(visible, true)
    end)

    test('imbuing: hidden while picking, back after a cancel and before the item goes to the server', function()
        replace(g_game, 'isOnline', function() return true end)
        signalcall(g_game.onOpenImbuementWindow)
        local button
        for _, widget in ipairs(rootWidget:recursiveGetChildren()) do
            if widget:getId() == 'pickItem' then button = widget end
        end
        assert(button, 'pickItem')
        local window = button:getParent():getParent()
        eq(window:isVisible(), true, 'open')
        local grabber = grabberOf(function() button.onClick(button) end)
        eq(window:isVisible(), false, 'hidden'); release(grabber, MouseRightButton)
        eq(window:isVisible(), true, 'back')
        local sent, visible
        replace(g_game, 'selectImbuementItem', function(id) sent = id; visible = window:isVisible() end)
        pick(grabberOf(function() button.onClick(button) end), { kind = 'item', item = Item.create(BACKPACK, 1) })
        eq(sent, BACKPACK); eq(visible, true)
        window:hide()
    end)

    test('leaving the game cancels the selection', function()
        local seen = watch()
        TargetSelection.start(seen.callback)
        signalcall(g_game.onGameEnd)
        eq(seen.calls, 1); eq(seen.reason, 'cancelled'); eq(g_ui.isMouseGrabbed(), false)
    end)
end

function init()
    scheduleEvent(function()
        local ok, err = pcall(run)
        restore()
        if not ok then
            failed = failed + 1
            g_logger.info('LUATEST FAIL setup ' .. tostring(err))
        end
        g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
        scheduleEvent(function() g_app.exit() end, 300)
    end, 3000)
end
