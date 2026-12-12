-- TibiaIconSelectionButton offline tests (data/styles/components/iconselectionbutton.otui,
-- modules/corelib/ui/uitibiaiconselectionbutton.lua) and its three users: the "Edit Mark" window of the minimap,
-- the "Edit VIP" window and the mark filter of the Cyclopedia map.
--   powershell -File tools\run_lua_tests.ps1 -Suite iconselection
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

local UP, DOWN = 'button-textured-up', 'button-textured-down'

local function frame(button, expected, label)
    local source = button:getImageSource()
    if not source:find(expected, 1, true) then
        error((label or 'frame') .. ': expected ' .. expected .. ', got ' .. source, 2)
    end
end

-- where the icon is drawn inside the button: rectangle plus the offset the engine adds
local function iconAt(button, x, y, size)
    local rect = button:getIconRect()
    eq(rect.x + button.offset.x, x, 'icon x')
    eq(rect.y + button.offset.y, y, 'icon y')
    eq(rect.width, size, 'icon width')
    eq(rect.height, size, 'icon height')
end

local function checkedCount(parent)
    local count, last = 0, nil
    for _, child in ipairs(parent:getChildren()) do
        if child:isChecked() then
            count, last = count + 1, child
        end
    end
    return count, last
end

local function run()
    root = g_ui.createWidget('UIWidget', rootWidget)
    root:setSize({ width = 400, height = 300 })

    test('component: official size and frame of each state', function()
        local button = g_ui.createWidget('TibiaIconSelectionButton', root)
        eq(button:getWidth(), 16); eq(button:getHeight(), 16)
        eq(button:isFocusable(), false, 'NoFocus')
        eq(button:isChecked(), false); frame(button, UP, 'free')
        button:setChecked(true); frame(button, DOWN, 'checked')
        button:setChecked(false); frame(button, UP, 'free again')
    end)

    test('component: alone, each click toggles and signals', function()
        local button = g_ui.createWidget('TibiaIconSelectionButton', root)
        local changes = {}
        button.onCheckChange = function(_, checked) changes[#changes + 1] = checked end
        button:onClick(); eq(button:isChecked(), true)
        button:onClick(); eq(button:isChecked(), false)
        eq(#changes, 2); eq(changes[1], true); eq(changes[2], false)
    end)

    test('component: in a group one is checked and a click on it keeps it', function()
        local group = UIRadioGroup.create()
        local a, b = g_ui.createWidget('TibiaIconSelectionButton', root), g_ui.createWidget('TibiaIconSelectionButton', root)
        group:addWidget(a); group:addWidget(b); group:selectWidget(a)
        b.onClick(b); eq(a:isChecked(), false); eq(b:isChecked(), true)
        b.onClick(b); eq(b:isChecked(), true, 'stays checked')
        group:destroy()
    end)

    -- positions measured pixel by pixel on prints of the official client
    test('icon: 11x11 mark at 2,2 and cells of the sheet', function()
        local button = g_ui.createWidget('TibiaMinimapMarkSelectionButton', root)
        iconAt(button, 2, 2, 11)
        button:setIconCell(39); eq(button:getIconClip().x, 429); iconAt(button, 2, 2, 11)
    end)

    test('icon: 12x12 VIP type at 2,2 and cells of the sheet', function()
        local button = g_ui.createWidget('TibiaVipIconSelectionButton', root)
        iconAt(button, 2, 2, 12)
        button:setIconCell(10); eq(button:getIconClip().x, 120)
    end)

    test('icon: the offset takes part in the centring (NPC, 24x24 with 10 6 at 1,-1)', function()
        local button = g_ui.createWidget('TibiaIconSelectionButton', root)
        button:setIconClip({ x = 0, y = 0, width = 24, height = 24 })
        iconAt(button, -4, -4, 24)
        button:setIconOffset({ x = 10, y = 6 })
        iconAt(button, 1, -1, 24)
    end)

    local minimap = modules.game_minimap.getMiniMapUi()
    local pos = { x = 1000, y = 1000, z = 7 }

    test('Edit Mark: 40 marks, 10 per row, 21 apart, first one checked', function()
        minimap:createFlagWindow(pos)
        local window = minimap.flagWindow
        eq(window:getWidth(), 285); eq(window:getHeight(), 218)
        local grid = window:getChildById('markGrid')
        eq(grid:getChildCount(), 40)
        grid:getLayout():update()
        local first, second, below = grid:getChildByIndex(1), grid:getChildByIndex(2), grid:getChildByIndex(11)
        eq(second:getX() - first:getX(), 21); eq(below:getY() - first:getY(), 21); eq(below:getX(), first:getX())
        local count, checked = checkedCount(grid)
        eq(count, 1); eq(checked, first)
    end)

    test('Edit Mark: the chosen type goes to the mark and comes back checked', function()
        local window = minimap.flagWindow
        local button = window:getChildById('markGrid'):getChildByIndex(26)
        button.onClick(button)
        window:getChildById('description'):setText('depot')
        window:getChildById('okButton').onClick()
        local flag = minimap:getFlag(pos)
        eq(flag.icon, 25); eq(flag.description, 'depot'); eq(minimap.flagWindow, nil)
        minimap:createFlagWindow(pos)
        local count, checked = checkedCount(minimap.flagWindow:getChildById('markGrid'))
        eq(count, 1); eq(checked.icon, 25)
        minimap.flagWindow:getChildById('cancelButton').onClick()
        minimap:deleteFlag(minimap:getFlag(pos))
    end)

    test('Edit VIP: 11 types, the one of the VIP checked, the new one sent', function()
        local vip = modules.game_viplist
        vip.onAddVip(7, 'Fred Bada', 1, 'text', 3, true, {})
        vip.createEditWindow(7)
        local window = rootWidget:recursiveGetChildById('editVipWindow')
        local types = window:getChildById('types')
        eq(types:getChildCount(), 11)
        types:getLayout():update()
        eq(types:getChildByIndex(2):getX() - types:getChildByIndex(1):getX(), 21)
        local count, checked = checkedCount(types)
        eq(count, 1); eq(checked.iconId, 3)

        local original, sent = g_game.editVip, nil
        g_game.editVip = function(id, description, icon) sent = { id, description, icon } end
        local button = types:getChildById('icon8')
        button.onClick(button); eq(checked:isChecked(), false)
        local ok, err = pcall(function() window:getChildById('okButton').onClick() end)
        g_game.editVip = original
        if not ok then error(err) end
        eq(sent[1], 7); eq(sent[2], 'text'); eq(sent[3], 8)
    end)
end

local function runMap()
    local cyclopedia = modules.game_cyclopedia
    cyclopedia.show('map')
    local list = cyclopedia.controllerCyclopedia.ui:recursiveGetChildById('MarkList')
    local all = list:getChildById('ShowAllBox')

    test('Cyclopedia map: 40 marks and NPC, passage, house, all shown at first', function()
        eq(list:getChildCount(), 44)
        eq(checkedCount(list), 44)
        iconAt(list:getChildById('npc'), 1, -1, 24)
        iconAt(list:getChildById('passage'), 0, 0, 16)
        iconAt(list:getChildById('house'), 2, 2, 12)
        iconAt(list:getChildById('39'), 2, 2, 11)
    end)

    test('Cyclopedia map: official tooltips', function()
        eq(list:getChildById('npc'):getTooltip(), tr('Show or hide NPCs (only for discovered areas)'))
        eq(list:getChildById('passage'):getTooltip(), tr('Show or hide passages (only for discovered areas)'))
        eq(list:getChildById('house'):getTooltip(), tr('Show or hide houses'))
        eq(list:getChildById('0'):getTooltip(), tr('Show or hide this kind of mark'))
    end)

    test('Cyclopedia map: a click unchecks the type and "Show All" follows', function()
        local mark = list:getChildById('3')
        mark:onClick(); eq(mark:isChecked(), false); frame(mark, UP); eq(all:isChecked(), false)
        mark:onClick(); eq(mark:isChecked(), true); frame(mark, DOWN); eq(all:isChecked(), true)
        all:setChecked(false); eq(checkedCount(list), 0)
        all:setChecked(true); eq(checkedCount(list), 44)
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
            guarded(runMap)
            g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
            scheduleEvent(function() g_app.exit() end, 300)
        end, 700)
    end, 3000)
end
