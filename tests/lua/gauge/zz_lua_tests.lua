-- Gauge offline tests: TibiaGauge (data/styles/components/gauge.otui, modules/corelib/ui/uitibiagauge.lua) with the
-- formulas of the official TibiaGauge.qml, and the four analysers that use it.
--   powershell -File tools\run_lua_tests.ps1 -Suite gauge
-- Each result goes to the log as "LUATEST PASS|FAIL <name>". Nothing here talks to a server.

local passed, failed = 0, 0
local root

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

local function test(name, fn)
    local ok, err = pcall(fn)
    report(name, ok, err)
end

local function newGauge(width)
    local gauge = g_ui.createWidget('TibiaGauge', root)
    gauge:setWidth(width or 152)
    gauge:onGeometryChange()    -- the engine only tells it in the next cycle
    return gauge
end

-- left edge of the arrow for a value, with the target at 1000
local function arrowAt(gauge, current, target)
    gauge:setValues(current, target or 1000)
    return gauge.arrow:getMarginLeft()
end

local function run()
    root = g_ui.createWidget('UIWidget', rootWidget)
    root:setSize({ width = 400, height = 400 })
    local analyser = modules.game_analyser

    test('size of gauge.png and arrow on its bottom edge', function()
        local gauge = g_ui.createWidget('TibiaGauge', root)
        eq(gauge:getWidth(), 111); eq(gauge:getHeight(), 13)
        eq(gauge.arrow:getWidth(), 9); eq(gauge.arrow:getHeight(), 8)
        eq(gauge.arrow:getMarginBottom(), 0)
    end)

    test('deviation: 50% of the target takes the arrow to the end', function()
        local deviation = UITibiaGauge.getDeviation
        eq(deviation(1000, 1000), 0); eq(deviation(1250, 1000), 0.5); eq(deviation(750, 1000), -0.5)
        eq(deviation(1500, 1000), 1); eq(deviation(9000, 1000), 1)
        eq(deviation(500, 1000), -1); eq(deviation(0, 1000), -1)
    end)

    test('without a target: centre while there is no value, then the right end', function()
        eq(UITibiaGauge.getDeviation(0, 0), 0)
        eq(UITibiaGauge.getDeviation(1, 0), 1)
    end)

    test('arrow: floor(middle + deviation * range), never before 1', function()
        local gauge = newGauge(152)
        -- middle 5 + 142 / 2 - 4.5 = 71.5, range 71
        eq(arrowAt(gauge, 1000), 71); eq(arrowAt(gauge, 1250), 107); eq(arrowAt(gauge, 750), 36)
        eq(arrowAt(gauge, 1500), 142); eq(arrowAt(gauge, 0), 1)
    end)

    test('black line in the middle, for an even and an odd width', function()
        eq(newGauge(152).targetLine:getMarginLeft(), 75)
        eq(newGauge(151).targetLine:getMarginLeft(), 75)
    end)

    test('a new width moves the arrow and the line', function()
        local gauge = newGauge(152)
        gauge:setValues(1500, 1000)
        gauge:setWidth(111)
        gauge:onGeometryChange()
        eq(gauge.arrow:getMarginLeft(), 101); eq(gauge.targetLine:getMarginLeft(), 55)
    end)

    test('the middle starts and ends next to the ends', function()
        local gauge = newGauge(152)
        eq(gauge.middle:getX(), gauge.leftCap:getX() + 5)
        eq(gauge.middle:getWidth(), 142)
        eq(gauge.rightCap:getX(), gauge.middle:getX() + 142)
    end)

    test('the ends keep 5 pixels of the image; mirrored swaps them', function()
        local gauge = newGauge(152)
        local function clips()
            return gauge.leftCap:getIconClip().x, gauge.middle:getIconClip().x, gauge.middle:getIconClip().width,
                gauge.rightCap:getIconClip().x, gauge.leftCap:isIconMirrored() and gauge.middle:isIconMirrored()
        end
        local left, middle, width, right, mirrored = clips()
        eq(left, 0); eq(middle, 5); eq(width, 101); eq(right, 106); eq(mirrored, false)
        gauge:setMirrored(true)
        left, middle, width, right, mirrored = clips()
        eq(left, 106); eq(middle, 5); eq(width, 101); eq(right, 0); eq(mirrored, true)
    end)

    test('mirroring does not move the arrow', function()
        local gauge = newGauge(152)
        gauge:setMirrored(true)
        eq(arrowAt(gauge, 1500), 142)
    end)

    test('tooltip', function()
        local gauge = newGauge()
        gauge:setValues(1234567.8, 2000)
        eq(gauge:getTooltip(), tr('Current: %s\nTarget: %s', '1,234,567', '2,000'))
    end)

    test('nil, nan and infinite count as 0', function()
        local gauge = newGauge(152)
        eq(arrowAt(gauge, nil, 0), 71); eq(arrowAt(gauge, 0 / 0, 0), 71); eq(arrowAt(gauge, math.huge, 0), 71)
        gauge:setValues(5, nil)
        eq(gauge.target, 0)
    end)

    test('only the Supply gauge is mirrored', function()
        for _, data in ipairs({ { 'XPAnalyser', 'gauge' }, { 'LootAnalyser', 'gauge' }, { 'SupplyAnalyser', 'gauge', true },
            { 'ImpactAnalyser', 'dpsGauge' }, { 'ImpactAnalyser', 'hpsGauge' } }) do
            local gauge = analyser[data[1]].window.contentsPanel[data[2]]
            eq(gauge:getStyleName(), 'TibiaGauge', data[1])
            eq(gauge.mirrored or false, data[3] or false, data[1])
        end
    end)

    test('Loot and Supply: the window moves the gauge', function()
        for _, name in ipairs({ 'LootAnalyser', 'SupplyAnalyser' }) do
            local owner = analyser[name]
            local gauge = owner.window.contentsPanel.gauge
            owner.target, owner.goldHour = 1000, 1250
            owner:updateBasicUI()
            eq(gauge.current, 1250, name); eq(gauge.target, 1000, name)
            owner.goldHour = 500
            owner:updateWindow(false, true)
            eq(gauge.current, 500, name)
            owner:reset()
            owner:updateBasicUI()
            eq(gauge.target, 0, name)
        end
    end)

    test('a new target shows at once, an empty field is 0', function()
        for _, name in ipairs({ 'LootAnalyser', 'SupplyAnalyser' }) do
            local owner = analyser[name]
            local panel = owner.window.contentsPanel
            owner:setTarget('2500')
            eq(panel.gauge.target, 2500, name); eq(panel.goldTarget:getText(), '2,500', name)
            owner:setTarget('')
            eq(owner.target, 0, name)
        end
    end)

    test('Impact: DPS and HPS gauges', function()
        local impact = analyser.ImpactAnalyser
        impact.targetDPS, impact.targetHPS = 300, 100
        impact.damageTicks = { { amount = 300, tick = g_clock.millis() } }
        impact.healingTicks = { { amount = 50, tick = g_clock.millis() } }
        impact:updateWindow(true)
        local panel = impact.window.contentsPanel
        eq(panel.dpsGauge.current, 300); eq(panel.dpsGauge.target, 300)
        eq(panel.hpsGauge.current, 50); eq(panel.hpsGauge.target, 100)
        impact:reset()
    end)

    test('right click on the XP, Loot and Supply gauges opens the menu', function()
        for _, name in ipairs({ 'XPAnalyser', 'LootAnalyser', 'SupplyAnalyser' }) do
            local gauge = analyser[name].window.contentsPanel.gauge
            local before = rootWidget:getChildCount()
            signalcall(gauge.onMouseRelease, gauge, { x = 10, y = 10 }, MouseLeftButton)
            eq(rootWidget:getChildCount(), before, name .. ' left')
            signalcall(gauge.onMouseRelease, gauge, { x = 10, y = 10 }, MouseRightButton)
            eq(rootWidget:getChildCount(), before + 1, name .. ' right')
            rootWidget:getLastChild():destroy()
        end
    end)

    test('the menu entries hide and show the gauge', function()
        for _, data in ipairs({ { 'XPAnalyser', 'gauge', 'setGaugeVisible' }, { 'LootAnalyser', 'gauge', 'setLootPerHourGauge' },
            { 'SupplyAnalyser', 'gauge', 'setSupplyPerHourGauge' }, { 'ImpactAnalyser', 'dpsGauge', 'setDPSGauge' },
            { 'ImpactAnalyser', 'hpsGauge', 'setHPSGauge' } }) do
            local owner = analyser[data[1]]
            local gauge = owner.window.contentsPanel[data[2]]
            owner[data[3]](owner, false); eq(gauge:isExplicitlyVisible(), false, data[1])
            owner[data[3]](owner, true); eq(gauge:isExplicitlyVisible(), true, data[1])
        end
    end)
end

function init()
    scheduleEvent(function()
        local ok, err = pcall(run)
        if not ok then
            failed = failed + 1
            g_logger.info('LUATEST FAIL setup ' .. tostring(err))
        end
        g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
        scheduleEvent(function() g_app.exit() end, 300)
    end, 3000)
end
