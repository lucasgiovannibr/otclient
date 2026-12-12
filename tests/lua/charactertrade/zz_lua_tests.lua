-- Character Auction protocol offline tests: the 0x80 packets go through the C++ reader and the 0x76 packets are
-- checked byte by byte against the layout read from the official 15.40 client (docs/funcionalidades/character-auction/plano.md).
--   powershell -File tools\run_lua_tests.ps1 -Suite charactertrade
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

local function hex(s)
    return (s:gsub('.', function(c) return string.format('%02X ', c:byte()) end))
end

local function b8(v) return string.char(v % 256) end
local function b16(v) return b8(v) .. b8(math.floor(v / 256)) end
local function b32(v) return b16(v % 65536) .. b16(math.floor(v / 65536)) end
local function bstr(s) return b16(#s) .. s end

-- one item with an upgrade classification (it carries the tier byte) and one without
local function findItems()
    local classified, plain
    for id = 3000, 40000 do
        local t = g_things.getThingType(id, ThingCategoryItem)
        if t and t:getId() == id then
            if t:getClassification() > 0 then
                classified = classified or id
            else
                plain = plain or id
            end
            if classified and plain then
                break
            end
        end
    end
    return classified, plain
end

-- parses the bytes and returns every character trade event, in order, as { name, args... }
local function parse(bytes)
    local events = {}
    local handlers = {}
    for _, name in ipairs({ 'onCharacterTradeBaseData', 'onCharacterTradeItems', 'onCharacterTradeStoreItems',
        'onCharacterTradeHighlights', 'onCharacterTradeSummary' }) do
        handlers[name] = function(...) events[#events + 1] = { name, ... } end
    end
    connect(g_game, handlers)
    local ok, err = pcall(function() ProtocolGame.create():parseTestBuffer(bytes) end)
    disconnect(g_game, handlers)
    assert(ok, err)
    return events
end

-- a packet put after the one under test: it only parses right when the first one consumed exactly its bytes
local tail = b8(0x80) .. b8(4) .. b16(50) .. b8(1) .. bstr('tail')
local function checkTail(event)
    assert(event, 'the packet after the tested one was not parsed')
    eq(event[1], 'onCharacterTradeSummary', 'tail event')
    eq(event[2], 50, 'tail fee')
    eq(event[3][1], 'tail', 'tail error')
end

local function run(finish)
    g_game.setClientVersion(g_game.getFixedClientVersion())
    g_game.setProtocolVersion(1540)

    local classified, plain = findItems()
    assert(classified and plain, 'no item with and without classification found')
    g_logger.info(string.format('LUATEST INFO classified item %d, plain item %d', classified, plain))

    test('0x80 type 0: base data with an outfit and conditions', function()
        local packet = b8(0x80) .. b8(0) .. bstr('Roxzin') .. b16(321) .. b8(11) ..
            b16(131) .. b8(10) .. b8(20) .. b8(30) .. b8(40) .. b8(3) .. -- outfit, no mount
            b8(1) .. b32(1800000000) .. b32(1802419200) .. b16(57) ..
            b8(2) .. bstr('Level 8') .. b8(1) .. bstr('No house') .. b8(0)
        local events = parse(packet .. tail)
        eq(#events, 2, 'events')
        local e = events[1]
        eq(e[1], 'onCharacterTradeBaseData')
        eq(e[2], 'Roxzin', 'name'); eq(e[3], 321, 'level'); eq(e[4], 11, 'vocation')
        eq(e[5].type, 131, 'look type'); eq(e[5].head, 10, 'head'); eq(e[5].body, 20, 'body')
        eq(e[5].legs, 30, 'legs'); eq(e[5].feet, 40, 'feet'); eq(e[5].addons, 3, 'addons')
        eq(e[6], 1, 'world type'); eq(e[7], 1800000000, 'minimum end'); eq(e[8], 1802419200, 'maximum end')
        eq(e[9], 57, 'minimum bid')
        eq(#e[10], 2, 'conditions')
        eq(e[10][1][1], 'Level 8'); eq(e[10][1][2], true)
        eq(e[10][2][1], 'No house'); eq(e[10][2][2], false)
        checkTail(events[2])
    end)

    test('0x80 type 0: outfit of an item (look type 0) and no conditions', function()
        local packet = b8(0x80) .. b8(0) .. bstr('') .. b16(8) .. b8(0) .. b16(0) .. b16(plain) ..
            b8(0) .. b32(1) .. b32(2) .. b16(65535) .. b8(0)
        local events = parse(packet .. tail)
        eq(#events, 2, 'events')
        eq(events[1][5].auxType, plain, 'item of the outfit')
        eq(events[1][9], 65535, 'minimum bid')
        eq(#events[1][10], 0, 'conditions')
        checkTail(events[2])
    end)

    test('0x80 types 1 and 2: the tier byte only comes with classified items', function()
        local items = b8(0x80) .. b8(1) .. b16(2) .. b16(plain) .. b32(70000) .. b16(classified) .. b8(2) .. b32(1)
        local store = b8(0x80) .. b8(2) .. b16(1) .. b16(plain) .. b32(3)
        local events = parse(items .. store .. tail)
        eq(#events, 3, 'events')
        eq(events[1][1], 'onCharacterTradeItems')
        eq(#events[1][2], 2, 'items')
        eq(events[1][2][1][1], plain); eq(events[1][2][1][2], 0, 'no tier'); eq(events[1][2][1][3], 70000, 'amount')
        eq(events[1][2][2][1], classified); eq(events[1][2][2][2], 2, 'tier'); eq(events[1][2][2][3], 1, 'amount')
        eq(events[2][1], 'onCharacterTradeStoreItems')
        eq(events[2][2][1][1], plain); eq(events[2][2][1][3], 3, 'store amount')
        checkTail(events[3])
    end)

    test('0x80 types 1 and 2: empty lists', function()
        local events = parse(b8(0x80) .. b8(1) .. b16(0) .. b8(0x80) .. b8(2) .. b16(0) .. tail)
        eq(#events, 3, 'events')
        eq(#events[1][2], 0); eq(#events[2][2], 0)
        checkTail(events[3])
    end)

    test('0x80 type 3: highlights grouped by category', function()
        local packet = b8(0x80) .. b8(3) .. b8(2) ..
            b8(0) .. bstr('Skills') .. b16(2) .. b16(0) .. bstr('Magic Level 80') .. b16(1) .. bstr('Sword Fighting 100') ..
            b8(13) .. bstr('Bosstiary') .. b16(1) .. b16(13 * 256) .. bstr('10 boss points')
        local events = parse(packet .. tail)
        eq(#events, 2, 'events')
        local groups = events[1][2]
        eq(events[1][1], 'onCharacterTradeHighlights')
        eq(#groups, 2, 'groups')
        eq(groups[1][1], 0, 'category'); eq(groups[1][2], 'Skills'); eq(#groups[1][3], 2, 'entries')
        eq(groups[1][3][2][1], 1, 'highlight id'); eq(groups[1][3][2][2], 'Sword Fighting 100')
        eq(groups[2][1], CharacterTradeHighlightCategory.Bosstiary, 'category 2'); eq(groups[2][3][1][1], 3328, 'id 2')
        eq(groups[2][3][1][2], '10 boss points')
        checkTail(events[2])
    end)

    test('0x80 type 4: fee without errors', function()
        local events = parse(b8(0x80) .. b8(4) .. b16(50) .. b8(0) .. tail)
        eq(#events, 2, 'events')
        eq(events[1][2], 50, 'fee'); eq(#events[1][3], 0, 'errors')
        checkTail(events[2])
    end)

    local protocol = ProtocolGame.create()
    protocol:setTestCapture(true)
    local function sent(expected, label)
        local got = protocol:takeTestSent()
        if got ~= expected then
            error((label or 'bytes') .. ': expected ' .. hex(expected) .. '| got ' .. hex(got), 2)
        end
    end

    test('0x76 actions 0 and 1 carry only the action', function()
        protocol:sendCharacterTradeConfigurationAction(0, 123, 456, { { plain, 0 } }, {}, { 1 })
        sent(b8(0x76) .. b8(0), 'action 0')
        protocol:sendCharacterTradeConfigurationAction(1, 0, 0, {}, {}, {})
        sent(b8(0x76) .. b8(1), 'action 1')
    end)

    test('0x76 action 2: price, end and the three lists, tier only for classified items', function()
        protocol:sendCharacterTradeConfigurationAction(2, 57, 1800086400, { { plain, 0 }, { classified, 3 } },
            { { plain, 0 } }, { 0, 3328 })
        sent(b8(0x76) .. b8(2) .. b32(57) .. b32(1800086400) ..
            b8(2) .. b16(plain) .. b16(classified) .. b8(3) ..
            b8(1) .. b16(plain) ..
            b8(2) .. b16(0) .. b16(3328))
    end)

    test('0x76 action 3 with nothing selected', function()
        protocol:sendCharacterTradeConfigurationAction(3, 1000000, 4294967295, {}, {}, {})
        sent(b8(0x76) .. b8(3) .. b32(1000000) .. b32(4294967295) .. b8(0) .. b8(0) .. b8(0))
    end)
    protocol:setTestCapture(false)

    test('g_game functions exist and stay silent offline', function()
        for _, name in ipairs({ 'requestCharacterTradeConditions', 'requestCharacterTradeItems',
            'checkCharacterTradeConfiguration', 'confirmCharacterTradeConfiguration' }) do
            eq(type(g_game[name]), 'function', name)
        end
        g_game.requestCharacterTradeConditions()
        g_game.requestCharacterTradeItems()
        g_game.checkCharacterTradeConfiguration(57, 1, {}, {}, {})
        eq(SessionEndReason.CharacterTrade, 4, 'session end reason')
    end)

    finish()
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
