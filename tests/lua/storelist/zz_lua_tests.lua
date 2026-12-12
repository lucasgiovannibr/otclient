-- Product cards (lists and Home) and buy panel of the Store, offline: fake player and products.
--   powershell -File tools\run_lua_tests.ps1 -Suite storelist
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

local function colorOf(widget)
    return colortostring(widget:getColor()):lower():sub(1, 7)
end

local function run(finish)
    local store = modules.game_store
    assert(store, 'module not loaded')
    modules.client_locales.setLocale('en')

    local balances = { [ResourceTypes.COIN_NORMAL] = 2000, [ResourceTypes.COIN_TRANSFERRABLE] = 500,
                       [ResourceTypes.COSMETIC_TOKENS] = 5000 }
    local player = { getResourceBalance = function(_, resource) return balances[resource] or 0 end }
    local real = { player = g_game.getLocalPlayer, online = g_game.isOnline }
    g_game.getLocalPlayer = function() return player end
    g_game.isOnline = function() return true end

    local ui = store.controllerShop.ui
    local now = os.time()
    local function offer(id, price, extra)
        local data = { id = id, price = price, basePrice = price, count = 1, state = 0, validUntil = 0, coinType = 0,
                       disabled = false }
        for key, value in pairs(extra or {}) do
            data[key] = value
        end
        return data
    end
    local sale = { state = 2, basePrice = 1000, validUntil = now + 3 * 86400 + 600 }
    local products = {
        { name = 'Sun Sword', itemId = 3288, subOffers = { offer(1, 800, sale) } },
        { name = 'New Cape', itemId = 3567, subOffers = { offer(2, 25, { count = 125, state = 1 }),
                                                          offer(3, 50, { count = 300 }) } },
        { name = 'Winter Hat With A Very Long Name', itemId = 3385,
          subOffers = { offer(4, 250, { state = 3, coinType = 1 }) } },
        { name = 'Gift', itemId = 3031, subOffers = { offer(5, 0) } },
        { name = 'Golden Armor', itemId = 3360, subOffers = { offer(6, 3000) } },
        { name = 'Second On Sale', itemId = 3301, subOffers = { offer(7, 25, { count = 5 }),
              offer(8, 40, { count = 10, state = 2, basePrice = 50, validUntil = now + 1800 }) } },
        { name = 'Sold Out', itemId = 3299, subOffers = { offer(9, 180, { disabled = true }) } },
    }

    local list = ui.panelItem.listProduct
    local function card(name, from)
        for _, row in ipairs((from or list):getChildren()) do
            if row.product.name == name then
                return row
            end
        end
        error('card missing: ' .. name)
    end
    local function line(name, id, from)
        return card(name, from).StackOffers:getChildById(tostring(id))
    end
    local function panel(index)
        return ui.panelItem.StackOffers:getChildren()[index or 1]
    end

    local steps = {}
    local function step(name, fn, shot) steps[#steps + 1] = { name = name, fn = fn, shot = shot } end

    step('the list opens', function()
        ui:show()
        ui:raise()
        store.onParseStoreCreateProducts({ categoryName = 'Test', offers = products, menuFilter = {} })
        eq(list:getChildCount(), #products)
    end, 'sl_1_list')

    step('sale card: flag, colour, struck price and tooltips', function()
        local row = card('Sun Sword')
        eq(row.flag:getImageSource(), '/game_store/images/store-flag-sale'); eq(row.flag:isVisible(), true)
        eq(row.flag:getX(), row.frame:getX(), 'flag at the left of the card')
        eq(row.flag:getY() + row.flag:getHeight(), row.frame:getY() + row.frame:getHeight(), 'flag at the bottom')
        eq(row.flag.tooltip, '-20%, 3 d left')
        eq(colorOf(row.lblName), '#f7af48', 'name in the sale colour')
        local price = line('Sun Sword', 1).price
        eq(price:getText(), '800'); eq(price:getBasePrice(), '1,000'); eq(price.tooltip, '-20%, 3 d left')
        eq(price:getIconId(), 'TibiaCoin')
        local base = price:getChildById('basePrice')
        assert(base:getX() >= price:getX() + 3, 'old price leaves the box')
        eq(colorOf(base), '#707070', 'old price colour')
    end)

    step('amounts follow the colour of their own state', function()
        local row = card('New Cape')
        eq(row.flag:getImageSource(), '/game_store/images/store-flag-new'); eq(colorOf(row.lblName), '#44ad25')
        eq(row.flag.tooltip or '', '', 'only a sale has a tooltip')
        eq(line('New Cape', 2).count:getText(), '125x'); eq(colorOf(line('New Cape', 2).count), '#44ad25')
        eq(line('New Cape', 3).count:getText(), '300x'); eq(colorOf(line('New Cape', 3).count), '#c0c0c0')
        eq(line('New Cape', 3):getY() - line('New Cape', 2):getY(), 22, '2 px between the prices')
    end)

    step('the card takes the first amount with a state', function()
        local row = card('Second On Sale')
        eq(row.flag:getImageSource(), '/game_store/images/store-flag-sale'); eq(row.flag.tooltip, '-20%, <1 h left')
        eq(line('Second On Sale', 7).price:getBasePrice(), nil); eq(line('Second On Sale', 8).price:getBasePrice(), '50')
    end)

    step('timed, free, too expensive and plain cards', function()
        local row = card('Winter Hat With A Very Long Name')
        eq(row.flag:getImageSource(), '/game_store/images/store-flag-expires'); eq(colorOf(row.lblName), '#1872c3')
        eq(line('Winter Hat With A Very Long Name', 4).price:getIconId(), 'TibiaCoinTransferable')
        local free = line('Gift', 5).price
        eq(free:getText(), 'Free'); eq(free.icon:isVisible(), false, 'no coin')
        eq(card('Gift').flag:isVisible(), false); eq(colorOf(card('Gift').lblName), '#c0c0c0')
        eq(colorOf(line('Golden Armor', 6).price), '#d33c3c', 'not enough coins')
        eq(colorOf(line('Sun Sword', 1).price), '#c0c0c0', 'enough coins')
    end)

    step('buy panel of a sale', function()
        list:focusChild(card('Sun Sword'))
        local box = panel()
        eq(box:getHeight(), 42, 'no text under the price')
        eq(box.lblPrice:getText(), '800'); eq(box.lblPrice:getBasePrice(), '1,000')
        eq(box.lblPrice.tooltip, '-20%, 3 d left')
        eq(box.lblPrice:getY() - box.btnBuy:getY(), 22, '2 px under the button')
        eq(box.btnBuy:getImageSource(), '/images/ui/buttons/button-blue-up')
        local base, price = box.lblPrice:getChildById('basePrice'), box.lblPrice
        local left = base:getX() - price:getX()
        local right = price:getX() + price:getWidth() - (price.icon:getX() + price.icon:getWidth())
        assert(math.abs(left - right) <= 1, 'row not centred: ' .. left .. ' / ' .. right)
    end, 'sl_2_panel_sale')

    step('buy panel: amounts, disabled button', function()
        list:focusChild(card('New Cape'))
        eq(panel(1).btnBuy:getText(), 'Buy 125x'); eq(panel(2):getY() - panel(1):getY(), 47)
        list:focusChild(card('Golden Armor'))
        eq(panel().btnBuy:isEnabled(), false); eq(panel().btnBuy:getImageSource(), '/images/ui/buttons/button-grey-up')
        eq(colorOf(panel().lblPrice), '#d33c3c')
    end, 'sl_3_panel_poor')

    step('prices follow the coins', function()
        balances[ResourceTypes.COIN_NORMAL] = 9000
        store.onTokenBalanceChange(9000, 2000, ResourceTypes.COIN_NORMAL)
        eq(colorOf(line('Golden Armor', 6).price), '#c0c0c0')
        eq(line('Sun Sword', 1).price:getBasePrice(), '1,000', 'the old price stays')
    end)

    step('a long old price is cut and stays in the box', function()
        local price = line('Sun Sword', 1).price
        price:setText('1,234,567'); price:setBasePrice('9,999,999')
        local base = price:getChildById('basePrice')
        assert(base:getX() >= price:getX(), 'old price leaves the box')
        assert(base:getText():find('%.%.%.$'), 'not cut: ' .. base:getText())
        price:setBasePrice(nil)
        eq(price:getBasePrice(), nil); eq(base:isVisible(), false)
    end)

    step('Home cards use the same rules', function()
        store.onParseStoreCreateHome({ banners = {}, bannerDelay = 10, offers = {
            { name = 'Broken Moon Bundle', id = 20, price = 1200, coinType = 0, unknownU16 = 1, unknownByte2 = 2,
              basePrice = 1500, validUntil = now + 5 * 3600 + 60, itemId = 3288 },
            { name = 'Djinntaur', id = 21, price = 870, coinType = 0, unknownU16 = 1, unknownByte2 = 1, itemId = 3567 },
            { name = 'Full Moon', id = 22, price = 870, coinType = 0, unknownU16 = 1, unknownByte2 = 0, itemId = 3385 },
            { name = 'Midnight Dancer', id = 23, price = 180, coinType = 0, unknownU16 = 1, unknownByte2 = 0,
              disabled = true, itemId = 3360 },
        } })
        local home = ui.HomePanel.HomeRecentlyAdded.HomeProductos
        local row = card('Broken Moon Bundle', home)
        eq(row.flag.tooltip, '-20%, 5 h left')
        eq(line('Broken Moon Bundle', 20, home).price:getBasePrice(), '1,500')
        eq(card('Djinntaur', home).flag:getImageSource(), '/game_store/images/store-flag-new')
        eq(card('Full Moon', home).flag:isVisible(), false)
    end, 'sl_4_home')

    step('restore', function()
        g_game.getLocalPlayer, g_game.isOnline = real.player, real.online
        signalcall(g_game.onGameEnd)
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
