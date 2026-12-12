-- Offline tests of the buttons that repeat while held: g_mouse.bindAutoRepeat (modules/corelib/mouse.lua) and
-- TibiaAutorepeatIconButton (data/styles/components/iconbutton.otui), with the times of the official QML, and their
-- users: slider, scroll bar, spin box, Wheel of Destiny points and action bar arrows.
--   powershell -File tools\run_lua_tests.ps1 -Suite autorepeat
-- The press is simulated (isPressed/containsPoint replaced in the widget). Nothing here talks to a server.

local passed, failed = 0, 0
local root

local function report(name, ok, detail)
    if ok then
        passed = passed + 1
        g_logger.info('LUATEST PASS ' .. name)
    else
        failed = failed + 1
        g_logger.warning('LUATEST FAIL ' .. name .. ' ' .. tostring(detail or ''))
    end
end

local function eq(actual, expected, label)
    if actual ~= expected then
        error((label or 'value') .. ': expected ' .. tostring(expected) .. ', got ' .. tostring(actual), 2)
    end
end

local function test(name, fn)
    local ok, err = pcall(fn)
    report(name, ok, err)
end

-- steps run one after the other; wait: ms until the next one
local steps = {}
local function later(name, fn, wait) table.insert(steps, { name, fn, wait }) end

local function press(button)
    button.held = true
    button.isPressed = function(self) return self.held end
    signalcall(button.onMousePress, button, { x = 0, y = 0 }, MouseLeftButton)
end

local function release(button)
    button.held = false
    signalcall(button.onClick, button)
end

local function withModifiers(modifiers, fn)
    local original = g_keyboard.getModifiers
    g_keyboard.getModifiers = function() return modifiers end
    local ok, err = pcall(fn)
    g_keyboard.getModifiers = original
    if not ok then error(err, 0) end
end

local function run()
    root = g_ui.createWidget('UIWidget', rootWidget)
    root:setSize({ width = 600, height = 400 })

    -- component
    local button = g_ui.createWidget('TibiaAutorepeatIconButton', root)
    local calls = {}
    local started
    button.onTrigger = function(self, modifiers)
        eq(self, button); table.insert(calls, { modifiers, g_clock.millis() - (started or 0) })
    end
    later('component: one action per click, on release, with the keys held', function()
        press(button); eq(#calls, 0, 'nothing on press')
        withModifiers(KeyboardShiftModifier, function() release(button) end)
        eq(#calls, 1); eq(calls[1][1], KeyboardShiftModifier)
        calls = {}
    end, 600)
    later('component: a released button does not repeat', function()
        eq(#calls, 0); started = g_clock.millis(); press(button)
    end, 1000)
    later('component: held, repeats after 350 ms every 60 ms, without keys', function()
        eq(#calls >= 6 and #calls <= 11, true, 'repetitions ' .. #calls)
        eq(calls[1][2] >= 400, true, 'first at ' .. calls[1][2])
        for _, call in ipairs(calls) do eq(call[1], 0) end
        button:setEnabled(false); calls = {}
    end, 300)
    later('component: disabling stops it for good', function()
        eq(#calls, 0); button:setEnabled(true)
    end, 600)
    later('component: the right button does nothing', function()
        eq(#calls, 0)
        signalcall(button.onMousePress, button, { x = 0, y = 0 }, MouseRightButton)
    end, 600)
    later('component: destroyed while held', function()
        eq(#calls, 0); press(button); button:destroy()
    end, 600)

    -- bindAutoRepeat with stopOutside (TibiaButton autoRepeat)
    local plain = g_ui.createWidget('TibiaButton', root)
    local count, inside = 0, true
    plain.containsPoint = function() return inside end
    g_mouse.bindAutoRepeat(plain, function() count = count + 1 end, true)
    later('TibiaButton: repeats while the mouse is on it', function() press(plain) end, 800)
    later('TibiaButton: leaving it stops', function()
        eq(count >= 3, true, 'repetitions ' .. count); inside = false
    end, 200)
    later('TibiaButton: coming back does not start again', function() count = 0; inside = true end, 300)
    later('TibiaButton: still stopped', function() eq(count, 0); plain:destroy() end)

    -- slider, scroll bar and spin box
    later('slider: click 1, Shift 10, Ctrl 100', function()
        local slider = g_ui.createWidget('TibiaSlider', root)
        slider:setMinimum(0); slider:setMaximum(1000); slider:setValue(500)
        local plus, minus = slider:getChildById('incrementButton'), slider:getChildById('decrementButton')
        eq(plus:getClassName(), 'UIAutorepeatIconButton')
        for modifiers, step in pairs({ [0] = 1, [KeyboardShiftModifier] = 10, [KeyboardCtrlModifier] = 100 }) do
            withModifiers(modifiers, function() release(plus) end); eq(slider:getValue(), 500 + step)
            withModifiers(modifiers, function() release(minus) end); eq(slider:getValue(), 500)
        end
        signalcall(plus.onTrigger, plus, 0); eq(slider:getValue(), 501, 'repetition')
    end)
    later('scroll bar: the arrows act on the click', function()
        local bar = g_ui.createWidget('TibiaVerticalScrollBar', root)
        bar:setMinimum(0); bar:setMaximum(100); bar:setValue(50)
        withModifiers(0, function() release(bar:getChildById('incrementButton')) end)
        eq(bar:getValue() > 50, true, 'value ' .. bar:getValue())
        withModifiers(0, function() release(bar:getChildById('decrementButton')) end); eq(bar:getValue(), 50)
    end)
    later('spin box: plus and minus', function()
        local spin = g_ui.createWidget('TibiaSpinBox', root)
        spin:setMinimum(0); spin:setMaximum(10); spin:setValue(5)
        release(spin:getChildById('up')); eq(spin:getValue(), 6)
        release(spin:getChildById('down')); eq(spin:getValue(), 5)
    end)

    -- Wheel of Destiny
    local wheel = modules.game_wheel
    local W = wheel.WheelOfDestiny
    local function open(state, points, slice)
        local invested = {}
        for id = 1, 36 do invested[id] = 0 end
        invested[15] = slice or 0
        W.onDestinyWheel(1, 1, state, 1, points, 0, invested, {}, {}, {}, {}, {}, 0)
        W.clickIndex = 15
        W.checkManagerPointsButtons(15)
    end
    local function widget(id) return wheel.wheelWindow:recursiveGetChildById(id) end
    later('wheel: steps 1, 10, 100 and 1000', function()
        eq(wheel.getPointStep(0), 1); eq(wheel.getPointStep(KeyboardAltModifier), 1)
        eq(wheel.getPointStep(KeyboardShiftModifier), 10); eq(wheel.getPointStep(KeyboardCtrlModifier), 100)
        eq(wheel.getPointStep(KeyboardCtrlShiftModifier), 1000)
    end)
    later('wheel: +1 and -1 with the keys, limited by the slice', function()
        open(1, 300)
        local function click(id, modifiers) withModifiers(modifiers, function() release(widget(id)) end) end
        click('addOne', 0); eq(W.pointInvested[15], 1)
        click('addOne', KeyboardShiftModifier); eq(W.pointInvested[15], 11); eq(W.usedPoints, 11)
        click('addOne', KeyboardCtrlModifier); eq(W.pointInvested[15], 50, 'full')
        click('rmvOne', KeyboardShiftModifier); eq(W.pointInvested[15], 40)
        click('rmvOne', KeyboardCtrlModifier); eq(W.pointInvested[15], 0); eq(W.usedPoints, 0)
    end)
    later('wheel: limited by the free points', function()
        open(1, 7)
        withModifiers(KeyboardShiftModifier, function() release(widget('addOne')) end)
        eq(W.pointInvested[15], 7); eq(W.getFreePoints(), 0)
        eq(widget('addOne'):isEnabled(), false)
        eq(widget('addArea'):getTooltip(), tr('You have no promotion points left to spend.'))
    end)
    later('wheel: -Max and +Max', function()
        open(1, 300); widget('addMax'):onClick(); eq(W.pointInvested[15], 50)
        eq(widget('addMax'):isEnabled(), false); eq(widget('addArea'):getTooltip(), tr('This slice is already filled.'))
        widget('rmvMax'):onClick(); eq(W.pointInvested[15], 0)
        eq(widget('rmvMax'):isEnabled(), false)
        eq(widget('rmvArea'):getTooltip(), tr('This slice does not contain any promotion points that could be removed.'))
    end)
    later('wheel: looking only (state 0) keeps the points and changes nothing', function()
        open(0, 300, 20); eq(W.pointInvested[15], 20)
        for _, id in ipairs({ 'addOne', 'addMax', 'rmvOne', 'rmvMax' }) do eq(widget(id):isEnabled(), false, id) end
        wheel.addPoints(15, 5); wheel.removePoints(15, 5); eq(W.pointInvested[15], 20)
    end)
    later('wheel: outside the protection zone (state 2) it only adds', function()
        open(2, 300, 20)
        eq(widget('addOne'):isEnabled(), true); eq(widget('rmvOne'):isEnabled(), false)
        wheel.removePoints(15, 5); eq(W.pointInvested[15], 20)
    end)
    later('wheel: official layout of the four buttons (34x20, 2 px)', function()
        local max, one = widget('rmvMax'), widget('rmvOne')
        eq(max:getWidth(), 34); eq(one:getWidth(), 34); eq(one:getHeight(), 20)
        eq(one:getX() - max:getX(), 36); eq(widget('addMax'):getX() - widget('addOne'):getX(), 36)
        wheel.hide()
    end)

    -- action bars
    local bars = modules.game_actionbar
    later('action bar: creates the bars', function()
        modules.game_interface.getRootPanel():show()
        bars.onCreateActionBars()
        for _, n in ipairs({ 1, 4 }) do
            bars.actionBars[n]:setVisible(true); bars.actionBars[n]:setOn(true)
        end
    end, 600)
    for _, n in ipairs({ 1, 4 }) do
        local bar, prev, next
        later('action bar ' .. n .. ': first position disables the arrows back', function()
            bar = bars.actionBars[n]; prev, next = bar.prevPanel, bar.nextPanel
            bar.firstVisibleIndex = 1
            bars.updateVisibleWidgets()
            eq(prev.prev:isEnabled(), false); eq(prev.first:isEnabled(), false)
            eq(next.next:isEnabled(), true); eq(next.last:isEnabled(), true)
            eq(prev.prev:getWidth(), 17); eq(prev.prev:getHeight(), 17)
            eq(prev:getTooltip(), tr('No further action buttons available in this direction'))
        end, 500)
        later('action bar ' .. n .. ': next, last and first', function()
            release(next.next); eq(bar.firstVisibleIndex, 2); eq(prev.prev:isEnabled(), true)
            release(prev.prev); eq(bar.firstVisibleIndex, 1)
            next.last:onClick(); eq(next.next:isEnabled(), false); eq(next.last:isEnabled(), false)
            prev.first:onClick(); eq(bar.firstVisibleIndex, 1); eq(prev.first:isEnabled(), false)
        end, 500)
    end

    local index = 0
    local function nextStep()
        index = index + 1
        local step = steps[index]
        if not step then
            g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
            scheduleEvent(function() g_app.exit() end, 300)
            return
        end
        test(step[1], step[2])
        scheduleEvent(nextStep, step[3] or 200)
    end
    scheduleEvent(nextStep, 200)
end

function init()
    scheduleEvent(function()
        local ok, err = pcall(run)
        if not ok then
            g_logger.warning('LUATEST FAIL setup ' .. tostring(err))
            g_logger.warning('LUATEST SUMMARY passed=0 failed=1')
            g_app.exit()
        end
    end, 3000)
end
