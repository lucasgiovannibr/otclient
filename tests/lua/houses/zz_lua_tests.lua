-- TibiaKeyValueRowLayout, TibiaDatePicker, ServerTime and their screens: the Cyclopedia houses (details and the seven action screens), with a simulated
-- house list. What the client would send is recorded.
--   powershell -File tools\run_lua_tests.ps1 -Suite houses

local passed, failed = 0, 0

local function test(name, fn)
    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
        g_logger.info('LUATEST PASS ' .. name)
    else
        failed = failed + 1
        g_logger.warning('LUATEST FAIL ' .. name .. ' ' .. tostring(err))
    end
end

local function eq(actual, expected, label)
    if actual ~= expected then
        error((label or 'value') .. ': expected ' .. tostring(expected) .. ', got ' .. tostring(actual), 2)
    end
end

local function runComponent()
    local row = g_ui.createWidget('TibiaKeyValueRowLayout', rootWidget)
    row:setWidth(236)
    test('key with fixed width: text at the right, value 5 px after it', function()
        row:setKeyTextWidth(100)
        row:setKey('Tenant:')
        row:setValue('Fenrir Vox')
        eq(row.keyLabel:getWidth(), 100)
        eq(row.keyLabel:getTextAlign(), AlignTopRight)
        eq(row.valueLabel:getMarginLeft(), 105, 'value start')
        eq(row.valueLabel:getWidth(), 131, 'value takes the rest')
        eq(colortostring(row.keyLabel:getColor()):lower():sub(1, 7), '#909090', 'key color')
        eq(colortostring(row.valueLabel:getColor()):lower():sub(1, 7), '#c0c0c0', 'value color')
        eq(row:getHeight(), 15)
    end)
    test('value at the right, before the coin', function()
        row:setValue('11,002,002')
        row:setValueAlignment('right')
        row:setValueIcon('/images/icons/icon-goldcoin')
        eq(row.icon:isVisible(), true)
        eq(row.icon:getMarginLeft(), 227, 'coin at the end of the line')
        eq(row.valueLabel:getWidth(), 117, 'room left by the coin')
    end)
    test('the first form that fits is shown', function()
        row:setValueTextWidth(60)
        row:setValue({ '11,002,002', '11,002 k', '11 kk' })
        eq(row:getValue(), '11,002 k')
        row:setValueTextWidth(-1)
        eq(row:getValue(), '11,002,002')
    end)
    test('value with its own width: the coin comes right after it', function()
        row:setValueFillWidth(false)
        row:setValue('80 k')
        eq(row.valueLabel:getWidth(), row.valueLabel:getTextSize().width)
        eq(row.icon:getMarginLeft(), 105 + row.valueLabel:getWidth() + 5)
    end)
    test('a value that does not fit is cut and becomes the tooltip', function()
        row:setValueIcon(nil)
        row:setValueFillWidth(true)
        row:setValue('A very long character name that does not fit')
        eq(row:getValue():sub(-3), '...')
        eq(row.valueLabel:getTooltip(), 'A very long character name that does not fit')
        eq(row.icon:isVisible(), false)
        row:setValue('Short')
        local tip = row.valueLabel:getTooltip()
        assert(tip == nil or tip == '', 'tooltip left behind')
    end)
    test('keys of the style', function()
        local styled = g_ui.loadUIFromString([[
TibiaKeyValueRowLayout
  width: 200
  key: Rent:
  value: 80 k
  value-tooltip: 80,000
  value-fill: false
  value-icon: /images/icons/icon-goldcoin
]], rootWidget)
        eq(styled:getKey(), 'Rent:')
        eq(styled:getValue(), '80 k')
        eq(styled.valueLabel:getTooltip(), '80,000')
        eq(styled.keyLabel:getWidth(), styled.keyLabel:getTextSize().width, 'key with its own width')
        eq(styled.icon:isVisible(), true)
        styled:destroy()
    end)
    row:destroy()
end

local function runDates()
    test('server save: 10:00 in Berlin, winter and summer', function()
        eq(os.date('!%Y-%m-%d %H:%M', ServerTime.saveOf(2026, 12, 13)), '2026-12-13 09:00')
        eq(os.date('!%Y-%m-%d %H:%M', ServerTime.saveOf(2027, 7, 1)), '2027-07-01 08:00')
        eq(os.date('!%H:%M', ServerTime.saveOf(2027, 3, 27)), '09:00', 'day before the change')
        eq(os.date('!%H:%M', ServerTime.saveOf(2027, 3, 28)), '08:00', 'day of the change')
        eq(os.date('!%H:%M', ServerTime.saveOf(2026, 10, 25)), '09:00', 'back to winter')
        eq(os.date('!%Y-%m-%d', ServerTime.saveOf(2028, 2, 29)), '2028-02-29')
        eq(ServerTime.format(ServerTime.saveOf(2026, 12, 13)), '2026-12-13, 10:00 CET')
        eq(ServerTime.formatShort(ServerTime.saveOf(2027, 7, 1)), 'Jul 01, 10:00 CEST')
    end)
    test('last server save', function()
        local save = ServerTime.saveOf(2026, 12, 13)
        eq(ServerTime.lastSave(save), save)
        eq(ServerTime.lastSave(save + 50000), save)
        eq(ServerTime.lastSave(save - 1), save - 86400)
    end)
    local picker = g_ui.createWidget('TibiaDatePicker', rootWidget)
    test('date picker: measures and start date', function()
        local tomorrow = os.date('*t', os.time() + 86400)
        local y, m, d = picker:getDate()
        eq(y, tomorrow.year); eq(m, tomorrow.month); eq(d, tomorrow.day)
        eq(picker.yearPicker:getWidth(), 70); eq(picker.monthPicker:getWidth(), 50); eq(picker.dayPicker:getWidth(), 50)
        eq(#picker.yearPicker.options, 2); eq(#picker.monthPicker.options, 12)
        eq(picker.monthPicker:getMarginLeft(), 70 + 2 + picker.yearDash:getTextSize().width + 2)
        eq(picker:getWidth(), picker.dayPicker:getMarginLeft() + 50)
    end)
    test('date picker: the days follow the month', function()
        local changes, last = 0, nil
        picker.onDateChange = function(_, timestamp) changes, last = changes + 1, timestamp end
        local year = picker:getDate()
        picker:setDate(year, 1, 31)
        eq(#picker.dayPicker.options, 31)
        changes = 0
        picker.monthPicker:setCurrentOption('4')
        eq(#picker.dayPicker.options, 30)
        eq(select(3, picker:getDate()), 1, 'a day that does not exist goes to 1')
        eq(changes, 1, 'one warning for each choice')
        eq(os.date('%m-%d %H:%M', last), '04-01 00:00')
        picker:setDate(year, 2, 28)
        eq(#picker.dayPicker.options, (year % 4 == 0) and 29 or 28)
        picker.monthPicker:setCurrentOption('3')
        eq(select(3, picker:getDate()), 28, 'a day that exists stays')
        picker.dayPicker:setCurrentOption('15')
        eq(os.date('%m-%d', picker:getTimestamp()), '03-15')
    end)
    picker:destroy()
end

local function runHouses()
    modules.client_locales.setLocale('en')
    local cy = modules.game_cyclopedia
    cy.show('houses')
    local page = cy.controllerCyclopedia.ui:recursiveGetChildById('Cat5')
    local data, ids = cy.CyclopediaHouseData.get(g_game.getClientVersion()), {}
    for id, house in pairs(data.houses) do
        if house.name:find('^Tusk Flats %d') or house.name:find('^Unklath') then ids[#ids + 1] = id end
    end
    table.sort(ids, function(a, b) return data.houses[a].name < data.houses[b].name end)

    local sent = {}
    local online, send, getPlayer = g_game.isOnline, g_game.sendCyclopediaHouseAuction, g_game.getLocalPlayer
    local balance = 50000000
    local box
    local makeBox = displayGeneralBox
    local env = getfenv(cy.Cyclopedia.loadHouseList)
    rawset(env, 'displayGeneralBox', function(title, message, buttons)
        box = { title = title, message = message, yes = buttons[1].callback }
        return { destroy = function() end }
    end)
    g_game.isOnline = function() return true end
    g_game.getLocalPlayer = function()
        return { getResourceBalance = function() return balance end }
    end
    g_game.sendCyclopediaHouseAuction = function(...) sent[#sent + 1] = { ... } end

    local soon, paid = os.time() + 7200, os.time() + 864000
    cy.Cyclopedia.loadHouseList({
        { id = ids[1], state = 2, owner = 'Fenrir Vox', paidUntil = paid, isOwner = true },
        { id = ids[2], state = 0, bidder = 'Hatakeda', isBidder = true, bidError = 0, bidEnd = soon, highestBid = 11002002,
            bidLimit = 12000000 },
        { id = ids[3], state = 3, owner = 'Fenrir Vox', paidUntil = paid, newOwner = 'Uther Valentine', transferDate = paid,
            transferPrice = 2500000, isNewOwner = true, acceptError = 0 },
        { id = ids[4], state = 4, owner = 'Fenrir Vox', paidUntil = paid, moveDate = paid, isOwner = true },
        { id = ids[5], state = 0, bidder = '', bidError = 0 },
        { id = ids[6], state = 0, bidder = 'Hatakeda', bidError = 3, bidEnd = soon, highestBid = 11002002 },
        { id = ids[7], state = 3, owner = 'Fenrir Vox', paidUntil = paid, newOwner = 'Uther Valentine', transferDate = paid,
            transferPrice = 2500000, isOwner = true },
        { id = ids[8], state = 1 },
    })
    local side, action = page.LateralBase, page.ActionBase
    local function choose(index) page.ListBase.AuctionList:getChildByIndex(index):onClick() end
    local function press(index) side.Buttons:getChildByIndex(index).button.onClick() end
    local function lines(parent)
        local out = {}
        for _, line in ipairs(parent:getChildren()) do
            out[#out + 1] = line.getKey and line:getKey() ~= '' and (line:getKey() .. line:getValue()) or line:getText()
        end
        return table.concat(out, '|')
    end
    local function has(text, part) assert(text:find(part, 1, true), 'missing "' .. part .. '" in ' .. text) end

    test('auction: rows 15 px apart and the bid at the right', function()
        choose(2)
        local rows = side.Details:getChildren()
        eq(#rows, 4, 'rows')
        eq(rows[1]:getKey(), 'Highest Bidder:')
        eq(rows[3]:getValue(), '11,002,002')
        eq(rows[4]:getKey(), 'Your Limit:')
        eq(rows[2]:getY() - rows[1]:getY(), 15, 'step')
    end)
    test('a refused bid disables the button and tells why', function()
        choose(6)
        local area = side.Buttons:getChildByIndex(1)
        eq(area.button:isEnabled(), false)
        has(area:getTooltip(), "beginner's island")
    end)
    test('pending transfer and move out have their section', function()
        choose(3)
        has(lines(side.Details), 'Pending Transfer|New Owner:Uther Valentine|Date:')
        has(lines(side.Details), 'Price:2,500,000')
        eq(side.Buttons:getChildByIndex(1).button:getText(), 'Accept Transfer')
        eq(side.Buttons:getChildByIndex(2):getX() - side.Buttons:getChildByIndex(1):getX(), 91, '5 px between the buttons')
        choose(4)
        has(lines(side.Details), 'Move out Pending|Date:')
    end)
    test('a house that cannot be rented does not break the list', function()
        choose(8)
        eq(side.DetailTitle:getText(), 'Unrentable')
        eq(#side.Buttons:getChildren(), 0, 'buttons')
    end)
    -- card, button, title, confirm button, section, what is sent (action code)
    local function row(key)
        for _, line in ipairs(action.Rows:getChildren()) do
            if line.getKey and line:getKey() == key then return line end
        end
    end
    for _, case in ipairs({
        { 2, 1, 'Place Your Bid', 'Bid', 'Auction Information', 1 },
        { 1, 1, 'Select Move Date', 'Move Out', 'Move Information', 2 },
        { 4, 1, 'Keep House', 'Keep House', 'Move Information', 4 },
        { 7, 1, 'Cancel House Transfer', 'Cancel Transfer', 'Transfer Information', 5 },
        { 3, 1, 'Accept House Transfer', 'Accept Transfer', 'Transfer Information', 6 },
        { 3, 2, 'Reject House Transfer', 'Reject Transfer', 'Transfer Information', 7 },
    }) do
        test('action screen: ' .. case[3], function()
            choose(case[1])
            press(case[2])
            eq(action:isVisible(), true, 'screen')
            eq(page.ListBase:isVisible(), false, 'list hidden')
            eq(action:getText(), case[3], 'title')
            eq(action.Confirm.button:getText(), case[4], 'button')
            local text = lines(action.Rows)
            has(text, 'House Information|Name:')
            has(text, case[5])
            sent, box = {}, nil
            action.Confirm.button.onClick()
            eq(#sent, 0, 'nothing before the confirmation')
            assert(box and box.title == 'Confirm House Action', 'confirmation')
            assert(not box.message:find('%%s'), 'text with a missing value: ' .. box.message)
            box.yes()
            eq(#sent, 1, 'packets')
            eq(sent[1][1], case[6], 'action code')
            eq(action:isVisible(), false, 'screen closed')
        end)
    end
    test('transfer: needs the new owner', function()
        choose(1)
        press(2)
        eq(action:getText(), 'Configure House Transfer')
        local confirm = action.Confirm
        eq(confirm.button:isEnabled(), false)
        eq(confirm:getTooltip(), 'You need to fill in the form correctly')
        eq(row('New Owner:').help:isVisible(), true)
        eq(row('New Owner:').help:getTooltip(), 'Field must be completed.')
        local owner, price = row('New Owner:'):getChildByIndex(4), row('Transfer Price:'):getChildByIndex(4)
        eq(owner:getWidth(), row('Transfer Date:'):getChildByIndex(4):getWidth(), 'as wide as the date')
        owner:setText('Uther')
        eq(confirm.button:isEnabled(), true)
        price:setText('')
        eq(confirm.button:isEnabled(), false); eq(row('Transfer Price:').help:isVisible(), true)
        price:setText('123')
        sent, box = {}, nil
        confirm.button.onClick()
        box.yes()
        local tomorrow = os.date('*t', os.time() + 86400)
        eq(sent[1][1], 3); eq(sent[1][3], ServerTime.saveOf(tomorrow.year, tomorrow.month, tomorrow.day), 'server save')
        eq(sent[1][4], 123); eq(sent[1][5], 'Uther')
        cy.Cyclopedia.houseCloseAction()
    end)
    test('date: in the future and within 30 days', function()
        choose(1)
        press(1)
        local line = row('Move Date:')
        local picker = line:getChildByIndex(4)
        local function pick(days)
            local date = os.date('*t', os.time() + days * 86400)
            picker:setDate(date.year, date.month, date.day)
        end
        eq(action.Confirm.button:isEnabled(), true); eq(line.help:isVisible(), false)
        eq(line.info:getTooltip(), 'You will move out at the daily server save of the selected day.')
        pick(-1)
        eq(action.Confirm.button:isEnabled(), false); eq(line.help:getTooltip(), 'Select a date in the future!')
        pick(32)
        eq(action.Confirm.button:isEnabled(), false)
        eq(line.help:getTooltip(), 'Please select a date within the next 30 days.')
        pick(29)
        eq(action.Confirm.button:isEnabled(), true); eq(line.help:isVisible(), false)
        cy.Cyclopedia.houseCloseAction()
    end)
    test('bid: balance, maximum and lower than the highest', function()
        choose(2)
        press(1)
        local line = row('Set bid limit:')
        local edit = line:getChildByIndex(4)
        local function state(text)
            edit:setText(text)
            local color = colortostring(edit:getColor()):lower():sub(1, 7)
            return action.Confirm.button:isEnabled(), line.help:isVisible() and line.help:getTooltip() or '', color
        end
        local ok, tip, normal = state('12000000')
        eq(ok, true); eq(tip, '')
        local color
        ok, tip, color = state('11002002')
        eq(ok, true, 'only a warning'); has(tip, 'must be higher'); assert(color ~= normal, 'warning color')
        ok, tip, color = state('62000000')
        eq(ok, true, 'balance plus the own limit'); eq(tip, '')
        ok, tip, color = state('62000001')
        eq(ok, false); has(tip, 'balance is too low'); assert(color ~= normal, 'error color')
        balance = 99999999999
        ok, tip = state('10000000001')
        eq(ok, false); has(tip, '10,000,000,000')
        ok, tip = state('')
        eq(ok, false); eq(tip, 'Field must be completed.')
        balance = 50000000
        cy.Cyclopedia.houseCloseAction()
    end)
    test('guildhall: the information must be read', function()
        choose(1)
        local entry = page.ListBase.AuctionList:getChildByIndex(1).entry
        entry.static.guildhall = true
        press(2)
        entry.static.guildhall = nil
        row('New Owner:'):getChildByIndex(4):setText('Uther')
        local rows = action.Rows:getChildren()
        local read = rows[#rows - 1]
        eq(read:getStyleName(), 'HouseGuildhallRead')
        eq(action.Confirm.button:isEnabled(), false); eq(read.help:isVisible(), true)
        read.check:setChecked(true)
        eq(action.Confirm.button:isEnabled(), true); eq(read.help:isVisible(), false)
        cy.Cyclopedia.houseCloseAction()
    end)
    test('answers of the server', function()
        local text
        rawset(env, 'displayInfoBox', function(_, message) text = message end)
        local result = cy.Cyclopedia.houseActionResult
        result(1, 0, false); has(text, 'currently holding')
        result(1, 0, true); has(text, 'not holding the highest bid')
        result(1, 17, false); eq(text, "Bid failed.\nYour character's bank account balance is too low to pay the bid and the rent for the first month.")
        result(3, 4, false); eq(text, 'Setting up a house transfer failed.\nA character with this name does not exist.')
        result(6, 3, false); has(text, 'Accepting the transfer failed.\nYou cannot accept a house transfer')
        result(2, 99, false); eq(text, 'Setting up your move out failed.\nInternal error')
    end)
    test('start value of the bid', function()
        local function field()
            for _, line in ipairs(action.Rows:getChildren()) do
                if line.getKey and line:getKey() == 'Set bid limit:' then return line:getChildByIndex(4) end
            end
        end
        choose(2)
        press(1)
        eq(field():getText(), '12000000', 'own limit')
        field():setText('12a')
        eq(field():getText(), '12000000', 'only digits')
        cy.Cyclopedia.houseCloseAction()
        choose(5)
        press(1)
        eq(field():getText(), '0', 'no bids')
        cy.Cyclopedia.houseCloseAction()
    end)
    test('every label fits in its 100 px in Portuguese', function()
        modules.client_locales.setLocale('pt')
        for _, key in ipairs({ 'Highest Bidder:', 'End Time:', 'Highest Bid:', 'Your Limit:', 'Set bid limit:', 'Tenant:',
            'Paid until:', 'New Owner:', 'Date:', 'Price:', 'Name:', 'Size:', 'Max. Beds:', 'Rent:', 'Move Date:',
            'Transfer Date:', 'Transfer Price:' }) do
            local row = g_ui.createWidget('HouseRow', rootWidget)
            row:setKey(tr(key))
            assert(row.keyLabel:getTextSize().width <= 100, tr(key))
            row:destroy()
        end
        modules.client_locales.setLocale('en')
    end)

    rawset(env, 'displayGeneralBox', nil)
    assert(displayGeneralBox == makeBox, 'displayGeneralBox not restored')
    rawset(env, 'displayInfoBox', nil)
    g_game.isOnline, g_game.sendCyclopediaHouseAuction, g_game.getLocalPlayer = online, send, getPlayer
    cy.hide()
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
        guarded(runComponent)
        -- the Cyclopedia only finds its pages at game start, and its styles load in the next cycle
        local controller = modules.game_cyclopedia.controllerCyclopedia
        guarded(function() controller.onGameStart(controller) end)
        scheduleEvent(function()
            guarded(runDates)
            guarded(runHouses)
            g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
            scheduleEvent(function() g_app.exit() end, 300)
        end, 700)
    end, 3000)
end

function terminate()
end
