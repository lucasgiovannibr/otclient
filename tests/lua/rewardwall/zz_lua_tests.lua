-- Reward Wall offline tests: 0xE4 is simulated with a message that checks the type of each read, 0xE2 and 0xDE
-- by their g_game events.
--   powershell -File tools\run_lua_tests.ps1 -Suite rewardwall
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

local function has(text, part, label)
    if not tostring(text):find(part, 1, true) then
        error((label or 'text') .. ': "' .. tostring(text) .. '" does not contain "' .. part .. '"', 2)
    end
end

-- 0xE4 in the official 15.40 order: every item is { type, value }
local function packet(streak)
    local p = {}
    local function u8(v) p[#p + 1] = { 'u8', v } end
    local function u16(v) p[#p + 1] = { 'u16', v } end
    local function u32(v) p[#p + 1] = { 'u32', v } end
    local function str(v) p[#p + 1] = { 'str', v } end
    local function count(kind, free, premium)
        u8(1); u8(kind); u8(free)
        u8(1); u8(kind); u8(premium)
    end
    local function boost(free, premium)
        u8(1); u8(3); u16(30); u16(free)
        u8(1); u8(3); u16(30); u16(premium)
    end
    u8(7)
    count(4, 2, 4) -- cosmetic tokens
    count(2, 1, 2) -- prey wildcards
    for _ = 1, 2 do -- temple teleport scroll, free and premium
        u8(1); u8(1); u16(25718); str('temple teleport scroll'); u8(1)
    end
    boost(10, 25)
    count(4, 3, 6)
    count(2, 1, 2)
    boost(20, 50)
    -- Reward Streak Bonus table and current streak
    u8(7)
    for chance = 1, 7 do u32(chance) end
    u16(streak)
    return p
end

local function fakeMessage(items)
    local pos = 0
    local msg = {}
    local function take(kind)
        pos = pos + 1
        local item = items[pos]
        if not item then
            error('read past the end of the packet (item ' .. pos .. ', wanted ' .. kind .. ')', 3)
        end
        if item[1] ~= kind then
            error('item ' .. pos .. ' is ' .. item[1] .. ' but the client read ' .. kind, 3)
        end
        return item[2]
    end
    msg.getU8 = function() return take('u8') end
    msg.getU16 = function() return take('u16') end
    msg.getU32 = function() return take('u32') end
    msg.getString = function() return take('str') end
    msg.consumed = function() return pos == #items end
    return msg
end

local function run(finish)
    assert(modules.game_rewardwall and modules.game_rewardwall.rewardWallController, 'module not loaded')
    g_game.setClientVersion(g_game.getFixedClientVersion())
    g_game.setProtocolVersion(1540)
    modules.client_locales.setLocale('en')

    local balances = { [ResourceTypes.DAILYREWARD_STREAK] = 2, [ResourceTypes.DAILYREWARD_JOKERS] = 3 }
    local player = {
        isPremium = function() return false end,
        getResourceBalance = function(_, resource) return balances[resource] or 0 end
    }
    g_game.getLocalPlayer = function() return player end
    local claims = {}
    g_game.requestGetRewardDaily = function(shrine) claims[#claims + 1] = shrine end
    g_game.sendOpenRewardWall = function() end

    -- capture the handler that the module registers for 0xE4
    local handler
    local register = ProtocolGame.registerOpcode
    ProtocolGame.registerOpcode = function(opcode, callback)
        if opcode == 0xE4 then handler = callback end
        return register(opcode, callback)
    end
    g_modules.getModule('game_rewardwall'):reload()
    ProtocolGame.registerOpcode = register
    assert(handler, 'the 0xE4 handler was not registered')

    local controller = modules.game_rewardwall.rewardWallController
    controller:onGameStart()
    local window = controller.ui
    local bonus = window.content.bonus
    local daily = window.content.daily

    -- shrine, next reward time, day index, taken, message, u16 of the state, deadline, streak, streak state
    local function wall(shrine, taken, stateU16, streak)
        local now = os.time()
        signalcall(g_game.onOpenRewardWall, shrine, taken and now + 3600 or 0, 0, taken and 1 or 0, '', stateU16,
            taken and 0 or now + 7200, streak, taken and 0 or 2)
    end

    test('0xE4 is read in the official order, table and streak included', function()
        local msg = fakeMessage(packet(3))
        handler(nil, msg)
        assert(msg.consumed(), 'bytes left over or missing')
    end)

    test('streak bonus text comes from the table', function()
        wall(0, false, 0, 3)
        has(bonus.bonusText:getText(), 'grants you a 3% chance')
        wall(0, false, 0, 30)
        has(bonus.bonusText:getText(), 'grants you a 7% chance', 'streak above the table')
        wall(0, false, 0, 0)
        eq(bonus.bonusText:getText(), 'You currently have no Reward Streak Bonus.')
    end)

    test('the u16 of 0xE2 is the jokers needed and the balance is the resource 0x15', function()
        wall(0, false, 1, 5)
        eq(bonus.jokers.value:getText(), '1', 'needed')
        eq(window.content.jokerBalance.value:getText(), '3', 'balance')
        has(bonus.jokerInfo:getTooltip(), 'To prevent a reset of your reward streak, 1 Daily Reward Joker will be used.')
        wall(0, false, 0, 5)
        eq(bonus.jokers.value:getText(), '0', 'needed')
        has(bonus.jokerInfo:getTooltip(), 'Characters can have up to 3 jokers.')
    end)

    test('official reward texts of the cards', function()
        local expected = {
            { 'Free Account:\n2 Cosmetic Tokens', 'Premium Account:\n4 Cosmetic Tokens' },
            { 'Free Account:\n1x Prey Wildcard', 'Premium Account:\n2x Prey Wildcards' },
            { 'Free Account:\n1 Temple Teleport Scroll', 'Premium Account:\n1 Temple Teleport Scroll' },
            { 'Free Account:\n30 minutes XP Boost 10%', 'Premium Account:\n30 minutes XP Boost 25%' }
        }
        for index, texts in ipairs(expected) do
            local card = daily:getChildById('day' .. index)
            card.onHoverChange(card, true)
            eq(daily.freeInfo:getText(), texts[1], 'day ' .. index)
            eq(daily.premiumInfo:getText(), texts[2], 'day ' .. index)
            card.onHoverChange(card, false)
        end
    end)

    test('tooltips of the current day: panel, shrine and collected', function()
        local box = daily:getChildById('state1')
        wall(0, false, 0, 5)
        has(box:getTooltip(), 'The daily reward can be claimed now.')
        has(box:getTooltip(), 'it will cost you one Instant Reward Access')
        has(bonus.claimInfo:getTooltip(), 'Hurry! Claim your daily reward at latest in ')
        wall(1, false, 0, 5)
        has(box:getTooltip(), "So it's absolutely free!")
        wall(0, true, 0, 5)
        has(box:getTooltip(), 'Come back in ')
        has(bonus.claimInfo:getTooltip(), 'Congratulations! You claimed your daily reward in time.')
    end)

    test('claim sends 0 at a shrine without asking', function()
        wall(1, false, 0, 5)
        local card = daily:getChildById('day1')
        card.onClick()
        eq(#claims, 1, 'claims')
        eq(claims[1], 0, 'shrine byte')
    end)

    -- The C++ readers (parseOpenRewardWall, parseResourceBalance) over real bytes. Every packet is followed by
    -- a second one: if the first reader takes a byte too many or too few, the second event comes out wrong.
    local function b8(v) return string.char(v % 256) end
    local function b16(v) return b8(v) .. b8(math.floor(v / 256)) end
    local function b32(v) return b16(v % 65536) .. b16(math.floor(v / 65536)) end
    local function bstr(s) return b16(#s) .. s end
    local function feed(bytes)
        local walls, balances = {}, {}
        local handlers = {
            onOpenRewardWall = function(...) walls[#walls + 1] = { ... } end,
            onResourcesBalanceChange = function(value, _, kind) balances[#balances + 1] = { kind, value } end
        }
        connect(g_game, handlers)
        local ok, err = pcall(function() ProtocolGame.create():parseTestBuffer(bytes) end)
        disconnect(g_game, handlers)
        assert(ok, err)
        return walls, balances
    end
    -- fields of g_game.onOpenRewardWall: shrine, next time, day, state, message, u16, deadline, streak, streak state
    local function wallIs(event, expected)
        assert(event, 'no onOpenRewardWall')
        for index, value in ipairs(expected) do
            eq(event[index], value, 'field ' .. index)
        end
    end

    test('C++ 0xE2: reward available, streak state 2 reads deadline and jokers needed', function()
        local walls, balances = feed(b8(0xE2) .. b8(1) .. b32(1000) .. b8(3) .. b8(0) .. b8(2) .. b32(5000) ..
            b16(1) .. b16(12) .. b8(0xEE) .. b8(0x59) .. b32(77))
        eq(#walls, 1, 'walls')
        wallIs(walls[1], { 1, 1000, 3, 0, '', 1, 5000, 12, 2 })
        eq(#balances, 1, 'balances')
        eq(balances[1][1], ResourceTypes.COSMETIC_TOKENS, 'resource')
        eq(balances[1][2], 77, 'value')
    end)

    test('C++ 0xE2: collected, message and streak state 0 with nothing after it', function()
        local walls, balances = feed(b8(0xE2) .. b8(0) .. b32(2000) .. b8(6) .. b8(1) .. bstr('wait') .. b8(0) ..
            b16(9) .. b8(0xEE) .. b8(ResourceTypes.DAILYREWARD_JOKERS) .. b32(2) .. b32(0))
        eq(#walls, 1, 'walls')
        wallIs(walls[1], { 0, 2000, 6, 1, 'wait', 0, 0, 9, 0 })
        eq(#balances, 1, 'balances')
        eq(balances[1][1], ResourceTypes.DAILYREWARD_JOKERS, 'resource')
        eq(balances[1][2], 2, 'value (u64)')
    end)

    test('C++ 0xE2: streak state 1 reads only the u16; state 2 of the day also carries the message', function()
        local walls = feed(b8(0xE2) .. b8(0) .. b32(0) .. b8(0) .. b8(0) .. b8(1) .. b16(2) .. b16(4) ..
            b8(0xE2) .. b8(1) .. b32(7) .. b8(1) .. b8(2) .. bstr('no') .. b8(3) .. b16(30))
        eq(#walls, 2, 'walls')
        wallIs(walls[1], { 0, 0, 0, 0, '', 2, 0, 4, 1 })
        wallIs(walls[2], { 1, 7, 1, 2, 'no', 0, 0, 30, 3 })
    end)

    test('C++ 0xEE: resource 0x59 has 32 bits and reaches Lua as Cosmetic Tokens', function()
        local _, balances = feed(b8(0xEE) .. b8(0x59) .. b32(123456) .. b8(0xEE) ..
            b8(ResourceTypes.DAILYREWARD_STREAK) .. b32(5) .. b32(0))
        eq(#balances, 2, 'balances')
        eq(balances[1][1], ResourceTypes.COSMETIC_TOKENS, 'resource')
        eq(balances[1][2], 123456, 'value')
        eq(balances[2][1], ResourceTypes.DAILYREWARD_STREAK, 'resource after it')
        eq(balances[2][2], 5, 'value after it')
    end)

    -- the controller creates the button in a later event of the game start
    scheduleEvent(function()
    local button = modules.game_mainpanel.getButton('rewardWall')
    test('0xDE highlights the main panel button while a reward waits', function()
        assert(button, 'button not created')
        signalcall(g_game.onDailyRewardCollectionState, 1)
        eq(button:getChildById('highlight'):isExplicitlyVisible(), true, 'waiting')
        eq(button:getChildById('brightButton'):isExplicitlyVisible(), true, 'waiting')
        signalcall(g_game.onDailyRewardCollectionState, 0)
        eq(button:getChildById('highlight'):isExplicitlyVisible(), false, 'collected')
    end)

    controller:onGameEnd()
    finish()
    end, 300)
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
