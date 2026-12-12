-- TibiaMapLayersSlider offline tests (data/styles/components/maplayersslider.otui,
-- modules/corelib/ui/uitibiamaplayersslider.lua), with the rules of the official TibiaMapLayersSlider.qml, and its
-- users: the minimap and the Cyclopedia map and houses.
--   powershell -File tools\run_lua_tests.ps1 -Suite maplayers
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

local NORMAL, SELECTED, DISABLED = 0, 8, 16
local changes = {}

local function newSlider()
    local slider = g_ui.createWidget('TibiaMapLayersSlider', root)
    slider:breakAnchors()
    slider:setPosition({ x = 100, y = 200 })
    changes = {}
    slider.onLayerChange = function(self, layer) eq(self, slider); table.insert(changes, layer) end
    return slider
end

local function at(slider, y, x)
    return { x = slider:getX() + (x or 5), y = slider:getY() + y }
end

local function click(slider, y, button)
    slider:onMousePress(at(slider, y), button or MouseLeftButton)
    slider:onMouseRelease(at(slider, y), button or MouseLeftButton)
end

local function rowOf(slider, layer)
    local clip = slider.layers[layer]:getImageClip()
    eq(clip.x, layer * 14)
    return clip.y
end

local function run()
    root = g_ui.createWidget('UIWidget', rootWidget)
    root:setSize({ width = 600, height = 600 })

    test('component: official size, chosen floor lit and the mark beside it', function()
        local slider = newSlider()
        eq(slider:getWidth(), 20); eq(slider:getHeight(), 67)
        for _, layer in ipairs({ 0, 7, 15 }) do
            slider:setLayer(layer)
            eq(slider.indicator:getMarginTop(), layer * 4)
            for other = 0, 15 do
                eq(rowOf(slider, other), other == layer and SELECTED or NORMAL, 'floor ' .. other)
                eq(slider.layers[other]:getMarginTop(), other * 4)
            end
        end
        eq(#changes, 0, 'setLayer does not signal')
    end)

    test('component: the higher floor is drawn over the one below', function()
        local slider = newSlider()
        for layer = 0, 14 do
            assert(slider:getChildIndex(slider.layers[layer]) > slider:getChildIndex(slider.layers[layer + 1]))
        end
    end)

    test('component: a click above the green floor goes up, below goes down, on it does nothing', function()
        local slider = newSlider()
        click(slider, 5); eq(slider:getLayer(), 6)
        click(slider, 60); eq(slider:getLayer(), 7)
        click(slider, 32); eq(slider:getLayer(), 7)
        click(slider, 30); eq(slider:getLayer(), 6)   -- last pixel above: (30 - 3) / 4 = 6
        click(slider, 35); eq(slider:getLayer(), 7)   -- first pixel below: (35 - 3) / 4 = 8
        eq(table.concat(changes, ' '), '6 7 6 7')
        click(slider, 5, MouseRightButton); eq(slider:getLayer(), 7, 'right button')
    end)

    test('component: the ends hold and do not signal again', function()
        local slider = newSlider()
        slider:setLayer(0); click(slider, 5); eq(slider:getLayer(), 0)
        slider:setLayer(15); click(slider, 60); eq(slider:getLayer(), 15)
        eq(#changes, 0)
    end)

    test('component: dragging goes straight to the floor under the mouse, after 4 px', function()
        local slider = newSlider()
        slider:onMouseMove(at(slider, 50)); eq(slider:getLayer(), 7, 'not pressed')
        slider:onMousePress(at(slider, 30), MouseLeftButton)
        slider:onMouseMove(at(slider, 33)); eq(slider:getLayer(), 7, 'under 4 px')
        slider:onMouseMove(at(slider, 45)); eq(slider:getLayer(), 10)
        slider:onMouseMove(at(slider, -40)); eq(slider:getLayer(), 0)
        slider:onMouseMove(at(slider, 400)); eq(slider:getLayer(), 15)
        slider:onMouseRelease(at(slider, 5), MouseLeftButton); eq(slider:getLayer(), 15, 'release is not a click')
        slider:onMouseMove(at(slider, 20)); eq(slider:getLayer(), 15, 'released')
        eq(table.concat(changes, ' '), '10 0 15')
    end)

    test('component: the wheel goes one floor up or down', function()
        local slider = newSlider()
        slider:onMouseWheel(at(slider, 5), MouseWheelUp); eq(slider:getLayer(), 6)
        slider:onMouseWheel(at(slider, 5), MouseWheelDown); slider:onMouseWheel(at(slider, 5), MouseWheelDown)
        eq(slider:getLayer(), 8)
    end)

    test('component: floors outside the range are grey and cannot be chosen', function()
        local slider = newSlider()
        slider:setLayerRange(5, 7)
        eq(rowOf(slider, 4), DISABLED); eq(rowOf(slider, 5), NORMAL); eq(rowOf(slider, 7), SELECTED); eq(rowOf(slider, 8), DISABLED)
        slider:onMouseWheel(at(slider, 5), MouseWheelDown); eq(slider:getLayer(), 7)
        slider:setLayer(2); eq(slider:getLayer(), 5)
        slider:setLayerRange(8, 9); eq(slider:getLayer(), 8)
    end)

    test('component: without a map everything is grey, with no line, no mark and no action', function()
        local slider = newSlider()
        slider:setNoLayers(true)
        for layer = 0, 15 do eq(rowOf(slider, layer), DISABLED) end
        eq(slider.line:isExplicitlyVisible(), false); eq(slider.indicator:isExplicitlyVisible(), false)
        click(slider, 5); slider:onMouseWheel(at(slider, 5), MouseWheelUp); eq(slider:getLayer(), 7); eq(#changes, 0)
        slider:setNoLayers(false); eq(rowOf(slider, 7), SELECTED); eq(slider.line:isExplicitlyVisible(), true)
    end)

    local minimap = modules.game_minimap.getMiniMapUi()
    local ui = modules.game_minimap.mapController.ui

    test('minimap: selector and hotkeys change the floor of the map, same place', function()
        minimap:setCameraPosition({ x = 1000, y = 1000, z = 7 }); ui.layersSlider:setLayer(7)
        click(ui.layersSlider, 5); eq(minimap:getCameraPosition().z, 6)
        modules.game_minimap.upLayer(); eq(minimap:getCameraPosition().z, 5); eq(ui.layersSlider:getLayer(), 5)
        modules.game_minimap.downLayer(); eq(minimap:getCameraPosition().z, 6)
        eq(minimap:getCameraPosition().x, 1000); eq(minimap:getCameraPosition().y, 1000)
    end)

    test('minimap: distances of the official panel', function()
        local frame, rose = ui.minimapBorder, ui.minimapRose
        eq(rose:getX() - frame:getX(), 118); eq(rose:getY(), frame:getY())
        eq(ui.layersSlider:getX() - rose:getX(), 22); eq(ui.layersSlider:getY() - rose:getY(), 44)
        for index, id in ipairs({ 'zoomOut', 'zoomIn', 'fullMap' }) do
            eq(ui[id]:getX(), rose:getX(), id); eq(ui[id]:getY() - rose:getY(), 31 + index * 20, id)
        end
    end)

    test('minimap: zoom and map buttons have the official pictures and tooltips', function()
        for id, name in pairs({ zoomIn = 'zoomin', zoomOut = 'zoomout', fullMap = 'cyclopediamap' }) do
            eq(ui[id]:getImageSource(), '/images/automap/automap-button-' .. name .. '-up')
            assert(ui[id]:getTooltip() ~= '', id)
        end
        minimap:setZoom(0)
        ui.zoomIn:onClick(); eq(minimap:getZoom(), 1); ui.zoomOut:onClick(); eq(minimap:getZoom(), 0)
    end)
end

local function runCyclopedia()
    local cyclopedia = modules.game_cyclopedia
    local ui = cyclopedia.controllerCyclopedia.ui

    cyclopedia.show('map')
    test('Cyclopedia map: the selector moves the map and follows it', function()
        local slider = ui:recursiveGetChildById('layersSlider')
        local map = ui:recursiveGetChildById('MapBase').minimap
        map:setCameraPosition({ x = 1000, y = 1000, z = 7 }); eq(slider:getLayer(), 7)
        local rose, zoomOut, zoomIn = slider:getParent().minimapRose, slider:getParent().ZoomOutButton, slider:getParent().ZoomInButton
        eq(slider:getX() - rose:getX(), 48); eq(slider:getY(), rose:getY())
        eq(zoomOut:getX(), rose:getX()); eq(zoomIn:getX() - rose:getX(), 23)
        eq(zoomOut:getY() - rose:getY(), 48); eq(zoomIn:getY() - rose:getY(), 48)
        click(slider, 60); eq(map:getCameraPosition().z, 8); eq(slider:getLayer(), 8)
        map:setCameraPosition({ x = 1000, y = 1000, z = 3 }); eq(slider:getLayer(), 3)
    end)

    cyclopedia.SelectWindow('houses')
    test('Cyclopedia houses: without a house the selector is off', function()
        eq(ui:recursiveGetChildById('layersSlider').noLayers, true)
        eq(ui:recursiveGetChildById('ZoomIn'):isEnabled(), false)
    end)

    test('Cyclopedia houses: every entrance is inside the floors of its plan', function()
        local data = modules.game_cyclopedia.CyclopediaHouseData.get(g_game.getClientVersion())
        local checked, outside, first = 0, 0, nil
        for id, house in pairs(data.houses) do
            local plan = house.pos and modules.game_cyclopedia.CyclopediaHouseData.plan(data, id)
            if plan and plan.pos and plan.size then
                checked = checked + 1
                if house.pos.z < plan.pos.z or house.pos.z > plan.pos.z + plan.size.z - 1 then
                    outside = outside + 1
                    first = first or string.format('%s z=%d plan=%d+%d', id, house.pos.z, plan.pos.z, plan.size.z)
                end
            end
        end
        assert(checked > 100, 'houses checked: ' .. checked)
        eq(outside, 0, first or '')
    end)

    test('Cyclopedia houses: a chosen house gives its floors to the selector', function()
        local houseData = cyclopedia.CyclopediaHouseData
        local data = houseData.get(g_game.getClientVersion())
        local id, plan
        for houseId, house in pairs(data.houses) do
            local candidate = house.pos and houseData.plan(data, houseId)
            if candidate and candidate.size and candidate.size.z == 3 and (not id or houseId < id) then
                id, plan = houseId, candidate
            end
        end
        assert(id, 'no house with three floors')
        cyclopedia.Cyclopedia.loadHouseList({ { id = id, state = 2, owner = 'Tester', paidUntil = 0, bidder = '' } })
        ui:recursiveGetChildById('AuctionList'):getChildByIndex(1):onClick()
        local slider = ui:recursiveGetChildById('layersSlider')
        local map = ui:recursiveGetChildById('Preview').map
        eq(slider.noLayers, false)
        eq(slider.minimumLayer, plan.pos.z); eq(slider.maximumLayer, plan.pos.z + 2)
        eq(slider:getLayer(), data.houses[id].pos.z)
        for _ = 1, 4 do slider:onMouseWheel(at(slider, 5), MouseWheelUp) end
        eq(map:getCameraPosition().z, plan.pos.z)
        for _ = 1, 4 do slider:onMouseWheel(at(slider, 5), MouseWheelDown) end
        eq(map:getCameraPosition().z, plan.pos.z + 2)
        local rose = ui:recursiveGetChildById('minimapRose')
        rose.onRoseClick(rose, 0, 0)
        eq(slider:getLayer(), data.houses[id].pos.z, 'centre of the rose')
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
