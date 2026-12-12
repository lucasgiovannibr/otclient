-- TibiaMinimapRose offline tests (data/styles/components/minimaprose.otui, modules/corelib/ui/uitibiaminimaprose.lua)
-- with the formulas of the official TibiaMinimapRose.qml, and its users: the minimap and the Cyclopedia map and houses.
--   powershell -File tools\run_lua_tests.ps1 -Suite minimaprose
-- Each result goes to the log as "LUATEST PASS|FAIL <name>". Nothing here talks to a server.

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

local function newRose()
    local rose = g_ui.createWidget('TibiaMinimapRose', root)
    rose:breakAnchors()
    rose:setPosition({ x = 100, y = 200 })
    return rose
end

local function at(rose, x, y)
    return { x = rose:getX() + x, y = rose:getY() + y }
end

-- strip pixel shown at a column of the rose
local function skyAt(rose, column)
    for _, piece in ipairs({ rose.sky, rose.skyWrapped }) do
        local left = piece:getMarginLeft()
        if piece:isExplicitlyVisible() and column >= left and column < left + piece:getWidth() then
            return piece:getImageClip().x + column - left
        end
    end
end

local POINTS = {
    { 2, 2, -1, -1, 'nw' }, { 21, 2, 0, -1, 'n' }, { 40, 2, 1, -1, 'ne' }, { 2, 21, -1, 0, 'w' },
    { 40, 21, 1, 0, 'e' }, { 2, 40, -1, 1, 'sw' }, { 21, 40, 0, 1, 's' }, { 40, 40, 1, 1, 'se' }, { 21, 21, 0, 0, 'idle' }
}

local function run()
    root = g_ui.createWidget('UIWidget', rootWidget)
    root:setSize({ width = 600, height = 600 })

    test('component: official size, idle picture, glass on top and one tooltip', function()
        local rose = newRose()
        eq(rose:getWidth(), 43); eq(rose:getHeight(), 43)
        eq(rose.frame:getImageSource(), '/images/automap/automap-rose-idle')
        eq(rose:getChildByIndex(rose:getChildCount()), rose.glass)
        eq(rose:getTooltip(), tr('Scroll minimap (Alt+Cursor)'))
    end)

    test('component: direction of each point, under the mouse and in the click', function()
        local rose = newRose()
        local x, y
        rose.onRoseClick = function(self, offsetX, offsetY) eq(self, rose); x, y = offsetX, offsetY end
        for _, point in ipairs(POINTS) do
            rose:light(at(rose, point[1], point[2]))
            eq(rose.frame:getImageSource(), '/images/automap/automap-rose-' .. point[5])
            rose:onClick(at(rose, point[1], point[2]))
            eq(x, point[3], point[5] .. ' x'); eq(y, point[4], point[5] .. ' y')
        end
    end)

    test('component: the centre is a circle of a third of the radius', function()
        local rose = newRose()
        eq(select(1, rose:getOffsetAt(at(rose, 14, 21))), 0)  -- 0.333 of the side is past the first third
        eq(select(1, rose:getOffsetAt(at(rose, 13, 21))), -1)
        eq(select(1, rose:getOffsetAt(at(rose, 27, 21))), 0)
        eq(select(1, rose:getOffsetAt(at(rose, 28, 21))), 1)
    end)

    test('component: leaving puts the arrows out', function()
        local rose = newRose()
        rose:light(at(rose, 2, 2)); eq(rose.direction, 'nw')
        rose:onHoverChange(false); eq(rose.direction, 'idle')
        eq(rose.frame:getImageSource(), '/images/automap/automap-rose-idle')
    end)

    test('component: a move with the mouse elsewhere does not light it', function()
        local rose = newRose()
        rose:onMouseMove(at(rose, 2, 2), { x = 0, y = 0 }); eq(rose.direction, 'idle')
    end)

    test('sky: official position (strip starts at noon, 6 px of border) and no gap at any time', function()
        local rose = newRose()
        rose:setTimeOfDay(0.5); eq(skyAt(rose, 0), 6, 'noon')
        rose:setTimeOfDay(0); eq(skyAt(rose, 0), 68, 'midnight')
        rose:setTimeOfDay(0.25); eq(skyAt(rose, 0), 99, 'six'); eq(skyAt(rose, 42), 17, 'six, wrapped')
        for minutes = 0, 1439, 7 do
            rose:setTimeOfDay(minutes / 1440)
            for column = 0, 41 do
                eq(skyAt(rose, column + 1), (skyAt(rose, column) + 1) % 124, 'column ' .. column .. ' at ' .. minutes)
            end
        end
    end)

    test('sky: the world time reaches every rose, the new ones too', function()
        local old = newRose()
        modules.game_minimap.onChangeWorldTime(18, 0)
        eq(old.timeOfDay, 0.75); eq(newRose().timeOfDay, 0.75)
        eq(modules.game_minimap.mapController.ui.minimapRose.timeOfDay, 0.75)
        modules.game_minimap.onChangeWorldTime(24, 0); eq(old.timeOfDay, 0)
        old:destroy()
        modules.game_minimap.onChangeWorldTime(12, 0)
    end)

    local minimap = modules.game_minimap.getMiniMapUi()
    local rose = modules.game_minimap.mapController.ui.minimapRose

    test('minimap: each click scrolls round(12 / zoom) tiles, at least one', function()
        for _, case in ipairs({ { 0, 12 }, { 1, 6 }, { 2, 3 }, { -1, 24 } }) do
            if minimap:setZoom(case[1]) then
                minimap:setCameraPosition({ x = 1000, y = 1000, z = 7 })
                rose.onRoseClick(rose, 1, -1)
                local camera = minimap:getCameraPosition()
                eq(camera.x, 1000 + case[2], 'zoom ' .. case[1]); eq(camera.y, 1000 - case[2], 'zoom ' .. case[1])
            end
        end
        minimap:setZoom(0)
    end)

    test('minimap: the centre brings the map back to the character', function()
        local original = g_game.getLocalPlayer
        g_game.getLocalPlayer = function() return { getPosition = function() return { x = 500, y = 600, z = 8 } end } end
        local ok, err = pcall(function() rose.onRoseClick(rose, 0, 0) end)
        g_game.getLocalPlayer = original
        if not ok then error(err) end
        local camera = minimap:getCameraPosition()
        eq(camera.x, 500); eq(camera.y, 600); eq(camera.z, 8)
    end)
end

local function runCyclopedia()
    local cyclopedia = modules.game_cyclopedia
    local ui = cyclopedia.controllerCyclopedia.ui

    cyclopedia.show('map')
    test('Cyclopedia map: 10 px for each click and back to the character', function()
        local rose = ui:recursiveGetChildById('minimapRose')
        local map = ui:recursiveGetChildById('MapBase').minimap
        map:setCameraPosition({ x = 1000, y = 1000, z = 7 })
        local tiles = math.max(1, math.floor(10 / map:getScale() + 0.5))
        rose.onRoseClick(rose, -1, 1)
        local camera = map:getCameraPosition()
        eq(camera.x, 1000 - tiles); eq(camera.y, 1000 + tiles)

        local original = g_game.getLocalPlayer
        g_game.getLocalPlayer = function() return { getPosition = function() return { x = 500, y = 600, z = 7 } end } end
        local ok, err = pcall(function() rose.onRoseClick(rose, 0, 0) end)
        g_game.getLocalPlayer = original
        if not ok then error(err) end
        eq(map:getCameraPosition().x, 500); eq(map:getCameraPosition().y, 600)
    end)

    cyclopedia.SelectWindow('houses')
    test('Cyclopedia houses: without a house the rose is off', function()
        local rose = ui:recursiveGetChildById('minimapRose')
        eq(rose:isEnabled(), false)
        rose.onRoseClick(rose, 0, 0)
    end)
    cyclopedia.hide()
end

local function guarded(fn)
    local ok, err = pcall(fn)
    if not ok then
        failed = failed + 1
        g_logger.warning('LUATEST FAIL setup ' .. tostring(err))
    end
end

function init()
    scheduleEvent(function()
        guarded(run)
        -- the Cyclopedia only finds its pages at game start, and its styles load in the next cycle
        local controller = modules.game_cyclopedia.controllerCyclopedia
        guarded(function() controller.onGameStart(controller) end)
        scheduleEvent(function()
            guarded(runCyclopedia)
            g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
            scheduleEvent(function() g_app.exit() end, 300)
        end, 700)
    end, 3000)
end
