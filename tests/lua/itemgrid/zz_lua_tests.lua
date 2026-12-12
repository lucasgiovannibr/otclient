-- TibiaItemSelectionGrid offline tests (data/styles/components/itemselectiongrid.otui,
-- modules/corelib/ui/uitibiaitemselectiongrid.lua), with the measures of the official TibiaItemSelectionGrid.qml, and
-- its users: the Exaltation Forge (simulated server list) and the Weapon Proficiency window.
--   powershell -File tools\run_lua_tests.ps1 -Suite itemgrid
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

local SWORD, AXE, MACE = 3264, 3274, 3286 -- sword, axe, mace

local function entries(count)
    local list = {}
    for index = 1, count do
        list[index] = { id = SWORD, tier = 0, key = index }
    end
    return list
end

-- the steps that need the layout run in the next cycles
local steps = {}
local function later(name, fn) table.insert(steps, { name, fn }) end

local function run()
    root = g_ui.createWidget('UIWidget', rootWidget)
    root:setSize({ width = 600, height = 600 })
    local grid = g_ui.createWidget('TibiaItemSelectionGrid', root)
    local wide = g_ui.createWidget('TibiaItemSelectionGrid', root)
    wide:setSize({ width = 202, height = 219 })
    local clicked, hovers = nil, {}
    grid.onItemClick = function(self, entry) eq(self, grid); clicked = entry end
    grid.onHoverChange = function(self, hovered) eq(self, grid); table.insert(hovers, hovered) end
    grid:setItems(entries(13)); wide:setItems(entries(13))

    later('component: official size, 4 and 5 columns, steps of 37 and 3 px of margin', function()
        eq(grid:getWidth(), 165); eq(grid:getHeight(), 82)
        for column, owner in pairs({ [4] = grid, [5] = wide }) do
            local cells = owner.slots:getChildren()
            local first = cells[1].slot
            eq(first:getWidth(), 34); eq(first:getX() - owner:getX(), 4); eq(first:getY() - owner:getY(), 4)
            eq(cells[2].slot:getX() - first:getX(), 37)
            eq(cells[column].slot:getY(), first:getY(), 'last of the row')
            eq(cells[column + 1].slot:getX(), first:getX(), 'next row'); eq(cells[column + 1].slot:getY() - first:getY(), 37)
        end
    end)

    later('component: white border outside the chosen slot only', function()
        grid:setSelectedKey(2)
        for index, cell in ipairs(grid.slots:getChildren()) do
            eq(cell:isOn(), index == 2); eq(cell:getBorderTopWidth(), index == 2 and 1 or 0, 'border ' .. index)
        end
        eq(grid:getSelectedSlot():getWidth(), 36)
        grid:setSelectedKey('none'); eq(grid:getSelectedSlot(), nil)
    end)

    later('component: click gives the entry and does not choose by itself', function()
        local cell = grid.slots:getChildByIndex(3)
        cell.slot:onClick(); eq(clicked.key, 3); eq(cell:isOn(), false)
        signalcall(cell.slot.onHoverChange, cell.slot, true); signalcall(cell.slot.onHoverChange, cell.slot, false)
        eq(hovers[1], true); eq(hovers[2], false)
    end)

    later('component: the view follows the chosen slot', function()
        grid:setSelectedKey(13)
        assert(grid:getScrollBar():getValue() > 0, 'scrolled')
        grid:setSelectedKey(1)
    end)

    later('component: a new list starts at the chosen slot, the same list stays', function()
        grid:getScrollBar():setValue(40)
        grid:setItems(entries(13), true)
    end)
    later('component: keepScroll keeps the place', function()
        eq(grid:getScrollBar():getValue(), 40)
        eq(grid.slots:getChildByIndex(1):isOn(), true, 'still chosen')
        grid:setItems(entries(13))
    end)
    later('component: without keepScroll shows the chosen one', function()
        eq(grid:getScrollBar():getValue() <= 3, true)
    end)

    later('component: tier, count, tooltip and stars of an entry', function()
        grid:setItems({
            { id = SWORD, tier = 3, countText = '2', tooltip = 'sword', proficiencyLevel = 3 },
            { id = AXE, tier = 0, proficiencyLevel = 2, mastery = true }, { id = MACE }
        })
        local first, second, third = unpack(grid.slots:getChildren())
        eq(first.key, SWORD .. '_3'); eq(third.key, MACE .. '_0')
        eq(first.slot.item.tier:isExplicitlyVisible(), true); eq(second.slot.item.tier:isExplicitlyVisible(), false)
        eq(first.slot.count:getText(), '2'); eq(second.slot.count:getText(), ''); eq(first.slot:getTooltip(), 'sword')
        eq(first.slot.item:getItemId(), SWORD)
        local function stars(cell)
            local list = {}
            for _, child in ipairs(cell.slot:getChildren()) do
                if child:getImageSource():find('icon%-star%-tiny') then table.insert(list, child) end
            end
            return list
        end
        eq(#stars(first), 3); eq(#stars(second), 2); eq(#stars(third), 0)
        eq(stars(first)[1]:getImageSource(), '/images/icons/icon-star-tiny-silver')
        eq(stars(second)[2]:getImageSource(), '/images/icons/icon-star-tiny-gold')
        eq(stars(first)[3]:getMarginLeft(), 10)
        grid:setItems({}); eq(grid.slots:getChildCount(), 0)
    end)

    -- Exaltation Forge ----------------------------------------------------------------------------------------
    local forge = modules.game_forge.ForgeController
    local function grids()
        local found = {}
        local function walk(widget)
            for _, child in ipairs(widget:getChildren()) do
                if child.slots and child.setSelectedKey then if child:isVisible() then table.insert(found, child) end else walk(child) end
            end
        end
        walk(forge.ui)
        table.sort(found, function(a, b) return a:getY() * 10000 + a:getX() < b:getY() * 10000 + b:getX() end)
        return found
    end
    local getLocalPlayer = g_game.getLocalPlayer
    later('forge: opens with the list of the server', function()
        local player = setmetatable({ getResourceBalance = function() return 100 end,
            getTotalMoney = function() return 1000000 end }, { __index = function() return function() return 0 end end })
        g_game.getLocalPlayer = function() return player end
        modules.game_forge.onOpenForge({
            dustLevel = 100,
            fusionItems = { { id = SWORD, tier = 1, count = 2 }, { id = AXE, tier = 0, count = 3 } },
            convergenceFusion = { [1] = { { id = SWORD, tier = 1, count = 1 }, { id = MACE, tier = 1, count = 1 }, { id = AXE, tier = 0, count = 2 } } },
            transfers = { [1] = { donors = { { id = SWORD, tier = 2, count = 1 } }, receivers = { { id = AXE, tier = 0, count = 1 }, { id = SWORD, tier = 0, count = 1 } } } },
            convergenceTransfers = {}
        })
        if not forge.ui then forge:show(true) end
        forge:showTab('fusion')
    end)
    later('forge fusion: one grid, highest tier first, click selects', function()
        local list = grids()
        eq(#list, 1); eq(list[1]:getWidth(), 165); eq(list[1]:getHeight(), 82)
        local cells = list[1].slots:getChildren()
        eq(#cells, 2); eq(cells[1].key, SWORD .. '_1'); eq(cells[1].slot.count:getText(), '2')
        cells[1].slot:onClick()
        eq(forge.fusion.selected.id, SWORD)
    end)
    later('forge fusion: the chosen item keeps the border and the list is not rebuilt', function()
        local grid = grids()[1]
        eq(grid:getSelectedSlot().key, SWORD .. '_1')
        eq(forge:gridItems('fusion'), forge:gridItems('fusion'))
        forge.ui:recursiveGetChildById('fusion_convergence'):setChecked(true)
    end)
    later('forge convergence: choose the first item', function()
        for _, cell in ipairs(grids()[1].slots:getChildren()) do
            if cell.key == SWORD .. '_1' then cell.slot:onClick() end
        end
    end)
    later('forge convergence: the second grid has the other items of the same tier', function()
        local list = grids()
        eq(#list, 2)
        local cells = list[2].slots:getChildren()
        eq(#cells, 1); eq(cells[1].key, MACE .. '_1')
        cells[1].slot:onClick(); eq(forge.fusion.selectedTarget.id, MACE)
        forge:showTab('transfer')
    end)
    later('forge transfer: both grids, the target empty until an item is chosen', function()
        local list = grids()
        eq(#list, 2); eq(list[2].slots:getChildCount(), 0); eq(list[2]:getWidth(), 165)
        list[1].slots:getChildByIndex(1).slot:onClick()
    end)
    later('forge transfer: the target never offers the same item', function()
        local list = grids()
        eq(list[1]:getSelectedSlot().key, SWORD .. '_2')
        local cells = list[2].slots:getChildren()
        eq(#cells, 1); eq(cells[1].key, AXE .. '_0')
        cells[1].slot:onClick(); eq(forge.transfer.selectedTarget.id, AXE)
    end)
    later('forge transfer: target border', function()
        eq(grids()[2]:getSelectedSlot().key, AXE .. '_0')
        forge:hide()
        g_game.getLocalPlayer = getLocalPlayer
    end)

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
        scheduleEvent(nextStep, 200)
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
