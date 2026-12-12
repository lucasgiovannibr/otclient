-- Graph offline tests: TibiaGraph (data/styles/components/graph.otui, modules/corelib/ui/uitibiagraph.lua) with the
-- measures of the official onPaint, and the five analysers that use it.
--   powershell -File tools\run_lua_tests.ps1 -Suite graph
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

local function newGraph(minutes, rows)
    local graph = g_ui.createWidget('TibiaGraph', root)
    graph:setSize({ width = 153, height = 100 })
    graph.minutes = minutes or 60
    graph.labelCountY = rows or 3
    return graph
end

-- samples as { minutes ago, value }
local function fill(graph, samples, series)
    local now = g_clock.millis()
    local list = {}
    for _, sample in ipairs(samples) do
        table.insert(list, { time = now - sample[1] * 60000, value = sample[2] })
    end
    graph.series[series or 'main'] = list
end

local function texts(pool)
    local list = {}
    for i = 0, #pool do
        table.insert(list, pool[i]:getText())
    end
    return table.concat(list, ' ')
end

local function run()
    root = g_ui.createWidget('UIWidget', rootWidget)
    root:setSize({ width = 400, height = 300 })

    test('numbers are written as in the official client', function()
        local f = UITibiaGraph.formatValue
        eq(f(0), '0'); eq(f(24.84), '24.8'); eq(f(99.94), '99.9'); eq(f(745.2), '745')
        eq(f(1490), '1k'); eq(f(671000), '671k'); eq(f(1341389), '1kk'); eq(f(2400000000), '2kkk'); eq(f(-45), '-45')
    end)

    test('the plot area follows the official measures', function()
        local graph = newGraph()
        graph:setScale(1000)
        graph:redraw()
        eq(graph.plot.left, 12)
        eq((graph.plot.right - graph.plot.left) % 4, 0, 'columns')
        eq(graph.plot.bottom <= 88, true, 'bottom'); eq(graph.plot.right <= 153, true, 'right')
        eq(graph.xLines[0]:getMarginLeft(), graph.plot.left); eq(graph.xLines[4]:getMarginLeft(), graph.plot.right)
        eq(graph.yLines[0]:getMarginTop(), graph.plot.top)
        graph:destroy()
    end)

    test('x axis: five numbers, from the window to now', function()
        local graph = newGraph()
        graph:redraw(); eq(texts(graph.xTexts), '-60 -45 -30 -15 0')
        graph:setMinutes(4); graph:redraw(); eq(texts(graph.xTexts), '-4 -3 -2 -1 0')
        graph:destroy()
    end)

    test('without samples the scale is 1 and there is no line', function()
        local graph = newGraph(4, 4)
        graph:redraw()
        eq(graph.yMax, 1); eq(texts(graph.yTexts), '1 0.7 0.3 0'); eq(graph.line:isVisible(), false)
        graph:destroy()
    end)

    test('the scale is the highest value shown, not of the whole history', function()
        local graph = newGraph(4)
        fill(graph, { { 30, 9000 }, { 3, 200 }, { 1, 500 }, { 0, 100 } })
        graph:redraw(); eq(graph.yMax, 500)
        graph:setMinutes(60); graph:redraw(); eq(graph.yMax, 9000)
        graph:destroy()
    end)

    test('a fixed scale wins over the values', function()
        local graph = newGraph()
        fill(graph, { { 3, 200 }, { 0, 500 } })
        graph:setScale(1000); graph:redraw(); eq(graph.yMax, 1000)
        graph:setScale(nil); graph:redraw(); eq(graph.yMax, 500)
        graph:destroy()
    end)

    test('the line covers the time of the samples and touches the right edge', function()
        local graph = newGraph(60)
        fill(graph, { { 30, 0 }, { 0, 100 } })
        graph:redraw()
        local width = graph.plot.right - graph.plot.left
        eq(graph.line:isVisible(), true)
        eq(math.abs(graph.line:getMarginLeft() - (graph.plot.left + 1 + width / 2)) <= 1, true, 'start')
        eq(graph.line:getMarginLeft() + graph.line:getWidth(), graph.plot.right + 1, 'end')
        eq(graph.line:getMarginTop() + graph.line:getHeight(), graph.plot.bottom - 1, 'zero on the base')
        eq(graph.line:getHeight(), graph.plot.bottom - graph.plot.top - 3, 'peak on the top')
        graph:destroy()
    end)

    test('a flat line stays at its height', function()
        local graph = newGraph()
        fill(graph, { { 10, 0 }, { 0, 0 } })
        graph:redraw()
        eq(graph.line:getMarginTop() + graph.line:getHeight(), graph.plot.bottom - 1)
        eq(graph.line:getHeight(), 1)
        graph:destroy()
    end)

    test('one sample has no line, and samples close in time replace each other', function()
        local graph = newGraph()
        graph:addSample(5); graph:addSample(8)
        eq(#graph.series.main, 1); eq(graph.series.main[1].value, 8)
        graph:redraw(); eq(graph.line:isVisible(), false)
        graph:destroy()
    end)

    test('values that are not numbers do not break the scale', function()
        local graph = newGraph()
        graph:addSample(1 / 0); eq(graph.series.main[1].value, 0)
        graph:addSample(0 / 0); eq(graph.series.main[1].value, 0)
        graph:destroy()
    end)

    test('samples older than one hour are dropped and negatives become 0', function()
        local graph = newGraph()
        fill(graph, { { 61, 1 }, { 59, 2 } })
        graph:addSample(-3)
        eq(#graph.series.main, 2); eq(graph.series.main[2].value, 0)
        graph:destroy()
    end)

    test('series are kept apart and clear removes both', function()
        local graph = newGraph()
        fill(graph, { { 2, 10 }, { 0, 20 } })
        fill(graph, { { 2, 70 }, { 0, 90 } }, 'session')
        graph:redraw(); eq(graph.yMax, 20)
        graph:setSeries('session'); graph:redraw(); eq(graph.yMax, 90)
        graph:setSeries(nil); graph:redraw(); eq(graph.yMax, 20)
        graph:clear(); graph:redraw(); eq(graph.yMax, 1); eq(graph.line:isVisible(), false)
        graph:destroy()
    end)

    test('a graph too small to draw does not fail', function()
        local graph = newGraph()
        graph:setSize({ width = 20, height = 10 })
        graph:redraw()
        graph:destroy()
    end)

    local analyser = modules.game_analyser
    local windows = {
        { 'XPAnalyser', 'graphPanel', 'XP Per Hour', 60, 3 },
        { 'LootAnalyser', 'graphPanel', 'Loot Per Hour', 60, 3 },
        { 'SupplyAnalyser', 'graphPanel', 'Supply Per Hour', 60, 3 },
        { 'ImpactAnalyser', 'graphDpsPanel', 'DPS', 4, 4 },
        { 'ImpactAnalyser', 'graphHealPanel', 'HPS', 4, 4 },
        { 'InputAnalyser', 'graphPanel', 'DPS', 4, 4 },
    }

    test('each analyser has the official names and scales', function()
        for _, data in ipairs(windows) do
            local graph = analyser[data[1]].window.contentsPanel[data[2]]
            eq(graph.yLabel, tr(data[3]), data[1]); eq(graph.xLabel, tr('Minutes'), data[1])
            eq(graph.minutes, data[4], data[1]); eq(graph.labelCountY, data[5], data[1])
        end
    end)

    test('reset leaves only the zero of the new session', function()
        for _, name in ipairs({ 'XPAnalyser', 'LootAnalyser', 'SupplyAnalyser', 'ImpactAnalyser', 'InputAnalyser' }) do
            analyser[name]:reset()
        end
        for _, data in ipairs(windows) do
            local samples = analyser[data[1]].window.contentsPanel[data[2]].series.main
            eq(#samples, 1, data[1]); eq(samples[1].value, 0, data[1])
        end
    end)

    test('session values: 60 minutes of averages, and back to 4 minutes', function()
        for _, data in ipairs({ windows[4], windows[5], windows[6] }) do
            local owner = analyser[data[1]]
            local graph = owner.window.contentsPanel[data[2]]
            fill(graph, { { 1, 33 }, { 0, 44 } }, 'session')
            owner:toggleSessionMode()
            eq(graph.minutes, 60); eq(graph.currentSeries, 'session')
            owner:toggleSessionMode()
            eq(graph.minutes, 4); eq(graph.currentSeries, nil)
        end
    end)

    test('the minute average goes to the session series', function()
        local now = g_clock.millis()
        for _, data in ipairs({ windows[4], windows[6] }) do
            local owner = analyser[data[1]]
            owner.window.contentsPanel[data[2]]:clear()
            owner.lastMinuteUpdate = now - 60000
            owner.sessionDamageTicks = { { amount = 6000, tick = now - 1000 } }
            owner:updateMinuteData()
            local samples = owner.window.contentsPanel[data[2]].series.session
            eq(#samples, 1, data[1]); eq(samples[1].value, 100, data[1])
            owner:reset()
        end
    end)

    test('a hit in this same instant does not make the DPS infinite', function()
        local now = g_clock.millis()
        local impact, input = analyser.ImpactAnalyser, analyser.InputAnalyser
        impact.damageTicks = { { amount = 300, tick = now } }
        impact:updateWindow(true)
        eq(impact.maxDPS, 300, 'impact')
        input.damageTicks = { { amount = 300, tick = now } }
        input:checkDPS()
        eq(input.maxDPS, 300, 'input')
        impact:reset(); input:reset()
    end)

    test('right click on the XP, Loot and Supply graphs opens the menu', function()
        for _, name in ipairs({ 'XPAnalyser', 'LootAnalyser', 'SupplyAnalyser' }) do
            local graph = analyser[name].window.contentsPanel.graphPanel
            local before = rootWidget:getChildCount()
            signalcall(graph.onMouseRelease, graph, { x = 10, y = 10 }, MouseLeftButton)
            eq(rootWidget:getChildCount(), before, name .. ' left')
            signalcall(graph.onMouseRelease, graph, { x = 10, y = 10 }, MouseRightButton)
            eq(rootWidget:getChildCount(), before + 1, name .. ' right')
            rootWidget:getLastChild():destroy()
        end
    end)

    test('the menu entries hide and show the graph', function()
        for _, data in ipairs({
            { 'XPAnalyser', 'graphPanel', 'setGraphVisible' }, { 'LootAnalyser', 'graphPanel', 'setLootPerHourGraph' },
            { 'SupplyAnalyser', 'graphPanel', 'setSupplyPerHourGraph' }, { 'ImpactAnalyser', 'graphDpsPanel', 'setDPSGraph' },
            { 'ImpactAnalyser', 'graphHealPanel', 'setHPSGraph' }, { 'InputAnalyser', 'graphPanel', 'setDamageGraph' } }) do
            local owner = analyser[data[1]]
            local graph = owner.window.contentsPanel[data[2]]
            owner[data[3]](owner, false); eq(graph:isExplicitlyVisible(), false, data[1])
            owner[data[3]](owner, true); eq(graph:isExplicitlyVisible(), true, data[1])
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
