-- Character Auction Settings window, offline: fake player, fake server answers, every state captured.
--   powershell -File tools\run_lua_tests.ps1 -Suite charactertradewindow
-- Each result goes to the log as "LUATEST PASS|FAIL <name>". Nothing here talks to a real server.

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

local function test(name, fn)
    report(name, pcall(fn))
end

local function eq(actual, expected, label)
    if actual ~= expected then
        error((label or 'value') .. ': expected ' .. tostring(expected) .. ', got ' .. tostring(actual), 2)
    end
end

local function find(style)
    for _, child in ipairs(g_ui.getRootWidget():getChildren()) do
        if child:getStyleName() == style then
            return child
        end
    end
end

-- the list of a combo box keeps the id "<combo id>PopupMenu" (its style comes from TibiaComboBox)
local function findPopup(comboId)
    return g_ui.getRootWidget():getChildById(comboId .. 'PopupMenu')
end

local function window() return find('CharacterTradeWindow') end

local function click(widget)
    assert(widget, 'widget missing')
    assert(widget:isEnabled(), 'widget disabled: ' .. widget:getId())
    widget.onClick(widget)
end

local MINIMUM_END = os.time({ year = 2026, month = 12, day = 7, hour = 6, min = 0, sec = 0 })
local MAXIMUM_END = MINIMUM_END + 27 * 86400

local function run(finish)
    local trade = modules.game_charactertrade
    assert(trade, 'module not loaded')
    g_game.setClientVersion(g_game.getFixedClientVersion())
    g_game.setProtocolVersion(1540)
    modules.client_locales.setLocale('en')

    local balances = { [ResourceTypes.COIN_TRANSFERRABLE] = 1250, [ResourceTypes.COIN_AUCTION] = 50 }
    local player = { getResourceBalance = function(_, resource) return balances[resource] or 0 end }
    local realGetLocalPlayer, realIsOnline = g_game.getLocalPlayer, g_game.isOnline
    g_game.getLocalPlayer = function() return player end
    g_game.isOnline = function() return true end

    local sent = {}
    g_game.requestCharacterTradeConditions = function() sent[#sent + 1] = { 'conditions' } end
    g_game.requestCharacterTradeItems = function() sent[#sent + 1] = { 'items' } end
    g_game.checkCharacterTradeConfiguration = function(...) sent[#sent + 1] = { 'check', ... } end
    g_game.confirmCharacterTradeConfiguration = function(...) sent[#sent + 1] = { 'confirm', ... } end

    local outfit = { type = 131, head = 78, body = 69, legs = 58, feet = 76, addons = 3 }
    local function baseData(houseFree)
        signalcall(g_game.onCharacterTradeBaseData, 'Roxzin Tenebroso', 312, 11, outfit, 1, MINIMUM_END, MAXIMUM_END, 57, {
            { 'Your character is at least level 8.', true },
            { 'Your character does not own a house and is not bidding on one.', houseFree },
            { 'Your character is not a member of a guild and has no open guild applications.', true },
            { 'Your character has no running offers in the Market.', true },
            { 'Your character is not scheduled for deletion.', true },
            { 'Your character is not marked with a skull.', true },
            { 'Your character is standing in a protection zone.', true },
            { 'Your account has no other character on auction.', true },
            { 'Your account has at least 50 transferable Tibia Coins to pay the auction fee.', true }
        })
    end
    local function lists()
        signalcall(g_game.onCharacterTradeItems, { { 3031, 0, 2500 }, { 3043, 0, 12 }, { 3065, 2, 1 }, { 3035, 0, 77 },
            { 3003, 0, 1 }, { 3457, 0, 3 } })
        signalcall(g_game.onCharacterTradeStoreItems, { { 3031, 0, 3 } })
        signalcall(g_game.onCharacterTradeHighlights, {
            { 0, 'Skills', { { 0, 'Magic Level 8' }, { 1, 'Sword Fighting 112' }, { 2, 'Shielding 105' } } },
            { 1, 'Gold', { { 256, '12,345,678 gold in bank account and inventory' } } },
            { 2, 'Achievements', { { 512, '420 achievement points' } } },
            { 13, 'Bosstiary', { { 3328, '1,250 boss points' } } }
        })
    end

    local steps = {}
    local function step(name, fn, shot)
        steps[#steps + 1] = { name = name, fn = fn, shot = shot }
    end

    local function content() return window().character.content end
    local function entries(rows)
        local list = {}
        for _, row in ipairs(rows:getChildren()) do
            if row:getStyleName() == 'CharacterTradeEntry' then
                list[#list + 1] = row
            end
        end
        return list
    end

    step('opens on page 1 and asks the server for conditions and lists', function()
        local storeHidden = 0
        local store = modules.game_store
        local realHide = store and store.hide
        if store then
            store.hide = function() storeHidden = storeHidden + 1 end
        end
        trade.show()
        if store then
            store.hide = realHide
            eq(storeHidden, 1, 'the Store is hidden when the dialog opens')
        end
        local w = window()
        assert(w, 'window not created')
        eq(w:getText(), 'Character Auction Settings (1/3)')
        eq(w:getWidth(), 776, 'width of the official window'); eq(w:getHeight(), 535, 'height')
        eq(sent[1][1], 'conditions'); eq(sent[2][1], 'items')
        eq(w.nextButton:isEnabled(), false, 'next before the server answers')
        eq(w.previousButton:isEnabled(), false, 'previous on page 1')
        eq(w.confirmButton:isVisible(), false, 'confirm only on page 3')
        eq(w.balance:getText(), '1,250', 'balance')
    end, 'ct_1_waiting')

    step('a condition that is not fulfilled blocks Next', function()
        baseData(false)
        local w = window()
        eq(w.conditionsBox.conditions.rows:getChildCount(), 9, 'conditions')
        eq(w.nextButton:isEnabled(), false, 'next')
    end, 'ct_2_condition_failed')

    step('all conditions fulfilled: Next goes to page 2 with the defaults', function()
        baseData(true)
        lists()
        local w = window()
        eq(w.nextButton:isEnabled(), true, 'next')
        click(w.nextButton)
        eq(w:getText(), 'Character Auction Settings (2/3)')
        eq(w.conditionsBox:isVisible(), false, 'page 1 hidden')
        eq(w.character:isVisible(), true); eq(w.lower.hint:isVisible(), true, 'explanation')
        eq(w.character.title:getText(), 'Roxzin Tenebroso (312) | Elite Knight | Optional PvP')
        eq(content().price:getText(), '57', 'price starts at the minimum')
        eq(content().endText:getText(), os.date('%Y-%m-%d, %H:%M', MAXIMUM_END), 'end starts at the maximum')
        eq(content().endServer:getText(), os.date('!%Y-%m-%d, %H:%M', MAXIMUM_END) .. ' UTC', 'end in UTC')
        eq(content().slot1.add:isVisible(), true, 'plus on the empty slot')
        eq(content().arguments:getChildCount(), 5, 'argument lines')
        eq(w.nextButton:isEnabled(), true, 'next on page 2')
    end, 'ct_3_configuration_empty')

    step('item selector opens inside the lower box; the footer becomes Ok and Cancel', function()
        click(content().slot1.add)
        local w = window()
        local s = w.lower.itemSelector
        eq(s:isVisible(), true, 'selector'); eq(w.lower.hint:isVisible(), false, 'explanation hidden')
        eq(s.box.cells:getChildCount(), 6, 'cells')
        eq(content():isEnabled(), false, 'card locked')
        eq(w.previousButton:isVisible(), false, 'no Previous'); eq(w.nextButton:getText(), 'Ok')
        eq(w.nextButton:isEnabled(), false, 'Ok before a choice')
        s.search.filter:setText('zzz'); eq(s.box.cells:getChildCount(), 0, 'filter')
        click(s.search.clear); eq(s.box.cells:getChildCount(), 6, 'filter cleared')
        click(s.box.cells:getChildByIndex(2))
        eq(s.box.cells:getChildByIndex(2):isChecked(), true, 'cell marked')
        eq(w.nextButton:isEnabled(), true, 'Ok after a choice')
    end, 'ct_4_item_selector')

    step('Cancel closes the selector only; 4 items chosen leave the selector', function()
        local w = window()
        click(w.cancel)
        assert(window(), 'Cancel closed the window')
        eq(w.lower.itemSelector:isVisible(), false, 'selector closed'); eq(content().slot1.item:getItemId(), 0, 'nothing taken')
        for index = 1, 4 do
            click(content()['slot' .. index].add)
            local cells = w.lower.itemSelector.box.cells
            eq(cells:getChildCount(), 6 - (index - 1), 'cells left')
            click(cells:getChildByIndex(1))
            click(w.nextButton)
        end
        eq(w.lower.itemSelector:isVisible(), false, 'selector closed')
        eq(content().slot4.item:getItemId() > 0, true, 'slot 4 filled')
        eq(content().slot4.remove:isVisible(), true, 'remove 4'); eq(content().slot4.add:isVisible(), false, 'no plus')
        eq(w.nextButton:getText(), 'Next', 'footer back')
    end)

    step('argument selector shows categories, Store Items included', function()
        trade.openArgumentSelector(1)
        local w = window()
        local s = w.lower.argumentSelector
        eq(s:isVisible(), true, 'selector')
        -- 5 categories (4 from the server + Store Items) and 7 entries
        eq(s.list.rows:getChildCount(), 12, 'rows')
        s.search.filter:setText('fighting'); eq(s.list.rows:getChildCount(), 2, 'filter keeps the category title')
        click(s.search.clear)
        click(entries(s.list.rows)[2])
        eq(w.nextButton:isEnabled(), true, 'Ok')
    end, 'ct_5_argument_selector')

    step('5 arguments chosen: the sixth cannot be added', function()
        local w = window()
        click(w.nextButton)
        eq(content().arguments:getChildByIndex(1).text:getText(), 'Sword Fighting 112')
        for index = 2, 5 do
            click(content().arguments:getChildByIndex(index).button)
            click(entries(w.lower.argumentSelector.list.rows)[1])
            click(w.nextButton)
        end
        trade.removeArgument(5)
        eq(content().arguments:getChildByIndex(5).text:getText(), 'Add sales argument #5', 'removed')
        click(content().arguments:getChildByIndex(5).button)
        click(entries(w.lower.argumentSelector.list.rows)[1]); click(w.nextButton)
        eq(w.lower.argumentSelector:isVisible(), false, 'selector closed')
        eq(content().arguments:getChildByIndex(5).icon:isVisible(), true, 'all five filled')
    end, 'ct_6_configuration_full')

    step('price below the minimum blocks Next and shows why', function()
        local w = window()
        content().price:setText('56')
        eq(w.nextButton:isEnabled(), false, 'next')
        eq(content().problem:getText(), 'The starting price must be equal or higher than 57')
        content().price:setText('12a3')
        eq(content().price:getText(), '123', 'only digits')
    end, 'ct_7_price_too_low')

    step('date selector: calendar of the month, days outside the range are off', function()
        local w = window()
        content().price:setText('1500')
        eq(w.nextButton:isEnabled(), true, 'next with a valid price')
        click(content().endEdit)
        local s = w.lower.dateSelector
        eq(s:isVisible(), true, 'selector')
        eq(#s.calendar.days.cells, 42, 'six weeks')
        eq(#s.calendar.days.captions, 7, 'weekdays')
        eq(s.calendar.month:getText(), 'January 2027', 'month of the latest end')
        eq(s.calendar.nextMonth:isEnabled(), false, 'nothing after the last month')
        eq(w.nextButton:isEnabled(), true, 'the default is valid')
    end, 'ct_8_date_selector')

    step('date selector: the hour menu opens with a background', function()
        local s = window().lower.dateSelector
        s.hour:onMousePress(s.hour:getPosition(), MouseLeftButton)
        local menu = findPopup('hour')
        assert(menu, 'menu not opened')
        eq(menu:getWidth(), s.hour:getWidth(), 'menu as wide as the combo')
        eq(menu.scrollArea:getChildCount(), 24, 'hours')
        eq(content().arguments:getChildByIndex(1).button.tooltip, nil, 'no tooltip on a locked line')
    end, 'ct_8b_hour_menu')

    step('date selector: the menu closes', function()
        local menu = findPopup('hour')
        if menu then menu:destroy() end
        eq(findPopup('hour'), nil)
        eq(content().slot1.add.tooltip, nil, 'no tooltip on a locked slot')
    end)

    step('date selector: a moment before the minimum blocks Ok', function()
        local w = window()
        local s = w.lower.dateSelector
        click(s.calendar.previousMonth)
        eq(s.calendar.month:getText(), 'December 2026')
        eq(s.calendar.previousMonth:isEnabled(), false, 'nothing before the first month')
        -- December 2026 starts on a Tuesday: cell 2 is day 1, cell 7 is day 6 (before the range), cell 8 is day 7
        eq(s.calendar.days.cells[7]:isEnabled(), false, 'day 6 is before the range')
        click(s.calendar.days.cells[8])
        s.hour:setCurrentIndex(1) -- 00:00 of the first day is before the minimum (06:00)
        eq(w.nextButton:isEnabled(), false, 'ok before the minimum')
    end, 'ct_9_date_out_of_range')

    step('date selector: a valid date is taken', function()
        local w = window()
        local s = w.lower.dateSelector
        click(s.calendar.days.cells[10]) -- day 9
        eq(s.calendar.days.cells[10]:isChecked(), true, 'day marked')
        s.hour:setCurrentIndex(21)
        s.minute:setCurrentIndex(31)
        eq(w.nextButton:isEnabled(), true, 'ok')
        click(w.nextButton)
        local expected = os.time({ year = 2026, month = 12, day = 9, hour = 20, min = 30, sec = 0 })
        eq(content().endText:getText(), os.date('%Y-%m-%d, %H:%M', expected))
        eq(content().endText:getText(), '2026-12-09, 20:30')
    end)

    step('Next sends the check with the chosen configuration and waits', function()
        local w = window()
        click(w.nextButton)
        eq(w:getText(), 'Character Auction Settings (3/3)')
        local check = sent[#sent]
        eq(check[1], 'check'); eq(check[2], 1500, 'price')
        eq(check[3], os.time({ year = 2026, month = 12, day = 9, hour = 20, min = 30, sec = 0 }), 'end')
        eq(#check[4], 4, 'items'); eq(#check[5] + #check[6], 5, 'store items + highlights')
        eq(w.nextButton:isVisible(), false, 'Next gives way to Confirm')
        eq(w.confirmButton:isVisible(), true); eq(w.confirmButton:getText(), 'Confirm')
        eq(w.confirmButton:isEnabled(), false, 'confirm before the answer')
        eq(content():isEnabled(), false, 'card locked on page 3')
    end, 'ct_10_waiting_summary')

    step('an error from the server blocks Confirm', function()
        signalcall(g_game.onCharacterTradeSummary, 50, { 'Your character no longer owns one of the selected items.' })
        local w = window()
        eq(w.confirmButton:isEnabled(), false, 'confirm')
        eq(w.lower.summary.rows:getChildCount(), 6, 'error + 5 texts')
    end, 'ct_11_summary_error')

    step('a clean summary enables Confirm, which sends action 3', function()
        signalcall(g_game.onCharacterTradeSummary, 50, {})
        local w = window()
        eq(w.lower.summary.rows:getChildCount(), 5, 'texts')
        eq(w.confirmButton:isEnabled(), true, 'confirm')
    end, 'ct_12_summary_ok')

    step('Confirm is sent once', function()
        local w = window()
        click(w.confirmButton)
        eq(sent[#sent][1], 'confirm'); eq(sent[#sent][2], 1500, 'price')
        eq(w.confirmButton:isEnabled(), false, 'no second confirm')
        eq(w.previousButton:isEnabled(), false, 'no way back while confirming')
    end)

    step('fee 0 leaves the page empty and Confirm off', function()
        signalcall(g_game.onCharacterTradeSummary, 0, {})
        local w = window()
        eq(w.lower.summary.rows:getChildCount(), 0, 'rows')
        eq(w.confirmButton:isEnabled(), false, 'confirm')
    end)

    step('Previous keeps the choices; Portuguese fits', function()
        local w = window()
        click(w.previousButton)
        -- the texts of the .otui are translated when the window is created: only the drawn ones change here
        modules.client_locales.setLocale('pt')
        trade.previousPage(); trade.nextPage()
        w = window()
        -- pt.lua is cp1252 and this file is not: only the part without accents is compared
        eq(w:getText():find('de Personagem (2/3)', 1, true) ~= nil, true, 'title in Portuguese')
        eq(content().price:getText(), '1500', 'price kept')
        eq(content().slot4.item:getItemId() > 0, true, 'items kept')
    end, 'ct_13_configuration_pt')

    step('Portuguese: the price warning stays inside the box', function()
        local price, problem = content().price, content().problem
        price:setText('15')
        local box = window().character
        eq(problem:getText() ~= '', true, 'warning shown')
        eq(problem:getX() + problem:getWidth() <= box:getX() + box:getWidth(), true, 'inside the box')
        eq(problem:getTextSize().width <= problem:getWidth(), true, 'text wrapped to the label')
    end, 'ct_13b_price_warning_pt')

    step('Portuguese: price valid again', function()
        content().price:setText('1500')
        eq(content().problem:getText(), '')
    end)

    step('Portuguese, date selector', function()
        trade.openDateSelector()
    end, 'ct_14_date_pt')

    step('Portuguese, page 3', function()
        local w = window()
        click(w.cancel)
        click(w.nextButton)
        signalcall(g_game.onCharacterTradeSummary, 50, {})
    end, 'ct_15_summary_pt')

    step('closing and reopening starts clean; the end of the game closes it', function()
        modules.client_locales.setLocale('en')
        trade.cancel()
        eq(window(), nil, 'Cancel closes the window when no selector is open')
        trade.show()
        local w = window()
        eq(w:getText(), 'Character Auction Settings (1/3)')
        eq(w.nextButton:isEnabled(), false, 'no data of the previous window')
        -- the other modules must not meet the fake player when the game ends
        g_game.getLocalPlayer, g_game.isOnline = realGetLocalPlayer, realIsOnline
        signalcall(g_game.onGameEnd)
        eq(window(), nil, 'closed by the end of the game')
    end)

    local index = 0
    local function nextStep()
        index = index + 1
        local current = steps[index]
        if not current then
            finish()
            return
        end
        test(current.name, current.fn)
        if current.shot then
            scheduleEvent(function()
                g_app.doScreenshot(current.shot .. '.png')
                scheduleEvent(nextStep, 500)
            end, 800)
        else
            scheduleEvent(nextStep, 100)
        end
    end
    nextStep()
end

function init()
    scheduleEvent(function()
        local ok, err = pcall(run, function()
            g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
            scheduleEvent(function() g_app.exit() end, 300)
        end)
        if not ok then
            failed = failed + 1
            g_logger.info('LUATEST FAIL setup ' .. tostring(err))
            g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
            scheduleEvent(function() g_app.exit() end, 300)
        end
    end, 3000)
end
