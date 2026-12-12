-- "Confirmation of Purchase" of the Store, offline: fake player and products, opened by the Buy button of the Store.
--   powershell -File tools\run_lua_tests.ps1 -Suite storeconfirm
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

local function window()
    return g_ui.getRootWidget():getChildById('storeConfirmWindow')
end

local function run(finish)
    local store = modules.game_store
    assert(store, 'module not loaded')
    modules.client_locales.setLocale('en')

    local balances = { [ResourceTypes.COIN_NORMAL] = 99999, [ResourceTypes.COIN_TRANSFERRABLE] = 50000,
                       [ResourceTypes.COSMETIC_TOKENS] = 5000 }
    local player = { getResourceBalance = function(_, resource) return balances[resource] or 0 end }
    local real = { player = g_game.getLocalPlayer, online = g_game.isOnline, buy = g_game.buyStoreOffer }
    local options = modules.client_options
    local realConfirm = options.getOption('confirmStorePurchases')
    options.setOption('confirmStorePurchases', true)
    g_game.getLocalPlayer = function() return player end
    g_game.isOnline = function() return true end

    local bought = {}
    g_game.buyStoreOffer = function(id, kind) bought[#bought + 1] = { id, kind } end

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

    -- shows the product in the Store and clicks its Buy button
    local function open(name, offers, index, tokens)
        if window() then
            window().onEscape()
        end
        ui:show()
        store.chooseOffert(nil, { product = { name = name, itemId = 3043, subOffers = offers } })
        local panels = ui.panelItem.StackOffers:getChildren()
        local panel = panels[index or 1]
        if tokens then
            panel = ui.panelItem.StackOffers:getChildById('tokenOffer')
        end
        assert(panel, 'offer missing')
        panel:getChildById('btnBuy').onClick(panel:getChildById('btnBuy'))
        local w = window()
        assert(w, 'window not created')
        return w, w.details.lines
    end

    -- "Processing purchase": the Store waits behind it for the answer of the server
    local function closeProcessing()
        for _, child in ipairs(g_ui.getRootWidget():getChildren()) do
            local title = child:getChildById('title')
            if title and title:getText() == 'Processing purchase.' then
                return child:destroy()
            end
        end
        error('processing window missing')
    end

    local steps = {}
    local function step(name, fn, shot) steps[#steps + 1] = { name = name, fn = fn, shot = shot } end

    step('normal offer: texts, coin and hidden parts', function()
        local w, lines = open('Temple Teleport', { offer(1, 15) })
        eq(w:getText(), 'Confirmation of Purchase')
        eq(w.question:getText(), 'Do you want to buy the product "Temple Teleport"?')
        eq(lines.product:getText(), 'Temple Teleport')
        eq(lines:getChildById('state'), nil, 'no state line')
        eq(w.flag:isVisible(), false, 'flag')
        eq(lines.price.value:getText(), '15')
        eq(lines.price.basePrice:isVisible(), false, 'price before the sale')
        eq(lines.price.sale:isVisible(), false, 'sale')
        eq(lines.price.coin:getImageSource(), '/images/icons/icon-tibiacoin')
        eq(w.buy:getText(), 'Buy'); eq(w.cancel:getText(), 'Cancel')
        eq(ui:isVisible(), false, 'the Store is hidden under the window')
    end, 'sc_1_normal')

    step('sizes of StorePurchaseConfirmationDialog.qml', function()
        local w = window()
        eq(w:getWidth(), 380, 'width'); eq(w:getHeight(), 222, 'height with one line')
        eq(w.image:getWidth(), 80, 'picture'); eq(w.image:getHeight(), 80, 'picture height')
        eq(w.image:getX() - w:getX(), 16, 'left'); eq(w.image:getY() - w:getY(), 29 + 13 + 10, 'top of the picture')
        eq(w.details:getX() - w.image:getX(), 90, 'details 10 from the picture')
        eq(w.details:getHeight(), 80, 'details height')
        eq(w:getX() + 380 - (w.details:getX() + w.details:getWidth()), 16, 'right')
        eq(w.dontShowAgain:getHeight(), 22, 'check box')
        eq(w.dontShowAgain:getY() - w.image:getY(), 90, 'check box 10 under the picture')
        eq(w.cancel:getY() + 20 - w:getY(), 222 - 16, 'buttons at the bottom')
        eq(w.cancel:getX() - (w.buy:getX() + w.buy:getWidth()), 5, 'between the buttons')
    end)

    step('amounts are part of the name; charges are not', function()
        local w, lines = open('Great Health Potion', { offer(2, 25, { count = 125 }), offer(3, 50, { count = 300 }) }, 2)
        eq(w.question:getText(), 'Do you want to buy the product "300x Great Health Potion"?')
        eq(lines.product:getText(), '300x Great Health Potion')
        w, lines = open('Two Amounts', { offer(4, 25), offer(5, 50, { count = 5 }) })
        eq(lines.product:getText(), '1x Two Amounts', 'one unit, two amounts on sale')
        w, lines = open('Durable Exercise Sword', { offer(6, 90, { count = 1800 }) })
        eq(lines.product:getText(), 'Durable Exercise Sword')
    end)

    step('new offer', function()
        local w, lines = open('Moth Cape', { offer(7, 1250, { state = 1 }) })
        eq(lines.state:getText(), 'New'); eq(colortostring(lines.state:getColor()):lower():sub(1, 7), '#44ad25')
        eq(lines:getChildIndex(lines.state), 1, 'first line')
        eq(lines.price.value:getText(), '1,250')
        eq(w.flag:isVisible(), true, 'flag'); eq(w.flag:getImageSource(), '/game_store/images/store-flag-new')
    end, 'sc_2_new')

    step('sale: struck price, discount and time left', function()
        local w, lines = open('Sun Sword', { offer(8, 800, { state = 2, basePrice = 1000,
                                                             validUntil = now + 3 * 86400 + 600 }) })
        eq(lines.state:getText(), 'Sale'); eq(colortostring(lines.state:getColor()):lower():sub(1, 7), '#f7af48')
        eq(lines.price.basePrice:isVisible(), true); eq(lines.price.basePrice:getText(), '1,000')
        eq(lines.price.value:getText(), '800')
        eq(lines.price.sale:getText(), '(-20%, 3 d left)')
        eq(lines.price.tooltip, '-20%, 3 d left'); eq(w.flag.tooltip, '-20%, 3 d left')
    end, 'sc_3_sale')

    step('time left of a sale in hours and under one hour', function()
        local function text(left, base, price)
            local _, lines = open('Sun Sword', { offer(8, price or 800, { state = 2, basePrice = base or 1000,
                                                                  validUntil = now + left }) })
            return lines.price.sale:isVisible() and lines.price.sale:getText() or nil
        end
        eq(text(5 * 3600 + 600), '(-20%, 5 h left)')
        eq(text(1800), '(-20%, <1 h left)')
        eq(text(86400 + 600, 300, 200), '(-33%, 1 d left)', 'rounded')
        eq(text(86400, 800, 800), nil, 'no discount, no sale')
    end)

    step('timed offer with a transferable coin', function()
        local w, lines = open('Winter Hat', { offer(9, 250, { state = 3, coinType = 1 }) })
        eq(lines.state:getText(), 'Time'); eq(colortostring(lines.state:getColor()):lower():sub(1, 7), '#1872c3')
        eq(w.flag:getImageSource(), '/game_store/images/store-flag-expires')
        eq(lines.price.coin:getImageSource(), '/images/icons/icon-tibiacointransferable')
        eq(lines.price.coin.tooltip, 'Transferable Tibia Coins')
    end, 'sc_4_timed')

    step('paid with Cosmetic Tokens', function()
        store.onTokenOffers(nil, 226, '10')
        local w, lines = open('Moth Cape', { offer(10, 750, { acceptsTokens = true }) }, 1, true)
        eq(lines.price.coin:getImageSource(), '/images/icons/icon-cosmetic-token')
        eq(lines.price.coin.tooltip, 'Cosmetic Tokens')
        w.buy.onClick()
        eq(bought[#bought][1], 10); eq(bought[#bought][2], 100, 'token purchase')
        eq(window(), nil, 'closed by Buy')
        closeProcessing()
    end)

    step('a free offer shows no coin', function()
        local _, lines = open('Gift', { offer(11, 0) })
        eq(lines.price.coin:isVisible(), false)
    end)

    step('a long name wraps and the window grows', function()
        open('Very Long Product Name That Does Not Fit In One Line Of The Window', { offer(12, 5) })
    end, 'sc_5_long')

    step('height of the long name', function()
        local w = window()
        eq(w.question:getHeight(), 30, 'two lines'); eq(w:getHeight(), 237, 'height')
        eq(w.buy:getY() - w.dontShowAgain:getY(), 44, 'the rest keeps its distances')
    end)

    step('Cancel and Esc buy nothing and forget the check box', function()
        local count = #bought
        local w = window()
        w.dontShowAgain:setChecked(true)
        w.cancel.onClick()
        eq(window(), nil, 'closed'); eq(#bought, count, 'nothing bought')
        eq(options.getOption('confirmStorePurchases'), true, 'still asks')
        eq(ui:isVisible(), true, 'back to the Store')
        w = open('Temple Teleport', { offer(1, 15) })
        w.onEscape()
        eq(window(), nil, 'closed by Esc'); eq(#bought, count, 'nothing bought by Esc')
    end)

    step('Enter buys; the check box is remembered', function()
        local count = #bought
        local w = open('Temple Teleport', { offer(1, 15) })
        w.dontShowAgain:setChecked(true)
        w.onEnter()
        eq(#bought, count + 1); eq(bought[#bought][1], 1)
        eq(options.getOption('confirmStorePurchases'), false, 'does not ask again')
        eq(window(), nil, 'closed')
        closeProcessing()
    end)

    step('portuguese', function()
        options.setOption('confirmStorePurchases', true)
        modules.client_locales.setLocale('pt')
        local w, lines = open('Sun Sword', { offer(8, 800, { state = 2, basePrice = 1000,
                                                             validUntil = now + 3 * 86400 + 600 }) })
        eq(w.question:getText(), 'Quer comprar o produto "Sun Sword"?')
        eq(lines.state:getText(), 'Oferta'); eq(lines.price.sale:getText(), '(-20%, por 3 d)')
    end, 'sc_6_pt')

    step('the sale text fits in the box', function()
        local lines = window().details.lines
        local sale = lines.price.sale
        assert(sale:getX() + sale:getWidth() <= lines:getX() + lines:getWidth(), 'leaves the box')
    end)

    step('restore', function()
        window().onEscape()
        modules.client_locales.setLocale('en')
        options.setOption('confirmStorePurchases', realConfirm)
        g_game.getLocalPlayer, g_game.isOnline, g_game.buyStoreOffer = real.player, real.online, real.buy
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
