-- Boss Difficulty window offline tests: the packets 0x2F are simulated and what the client sends (0xC2) is recorded.
--   powershell -File tools\run_lua_tests.ps1 -Suite bossdifficulty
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

-- packet builder: every item is { type, value } in the order the client must read it
local function builder()
    local p = {}
    local b = {}
    function b.u8(v) p[#p + 1] = { 'u8', v } return b end
    function b.u16(v) p[#p + 1] = { 'u16', v } return b end
    function b.u32(v) p[#p + 1] = { 'u32', v } return b end
    function b.str(v) p[#p + 1] = { 'str', v } return b end
    function b.items() return p end
    return b
end

local function lines(b, list)
    b.u8(#list)
    for _, text in ipairs(list) do b.str(text) end
end

local function fullPacket(leader, groupCap, personalCap, level, effects, rewards, pity)
    local b = builder()
    b.u8(0) -- window type
    -- official layout: u32 selection id, bool (0 = leader), u16 race id, u16 lowest, u16 group, u16 personal, u32 pity
    b.u32(4242).u8(leader and 0 or 1).u16(77).u16(0).u16(groupCap).u16(personalCap).u32(pity or 0)
    b.str('Yvara').str('Gryllan').str('Frost Walker').str('Eradrel').str('Drift Reaper')
    b.u16(level)
    lines(b, effects)
    lines(b, rewards)
    return b.items()
end

local function updatePacket(level, effects, rewards)
    local b = builder()
    b.u8(2).u16(level)
    lines(b, effects)
    lines(b, rewards)
    return b.items()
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
    msg.getUnreadSize = function() return #items - pos end
    msg.consumed = function() return pos == #items end
    return msg
end

local function run(finish)
    local mod = modules.game_bossdifficulty
    assert(mod and mod.bossDifficultyController, 'module not loaded')
    g_game.setClientVersion(g_game.getFixedClientVersion())
    g_game.setProtocolVersion(1540)
    modules.client_locales.setLocale('en')

    local handler, cooldownHandler
    local register = ProtocolGame.registerOpcode
    ProtocolGame.registerOpcode = function(opcode, callback)
        if opcode == 0x2F then handler = callback end
        return register(opcode, callback)
    end
    local registerExt = ProtocolGame.registerExtendedOpcode
    ProtocolGame.registerExtendedOpcode = function(opcode, callback)
        if opcode == 229 then cooldownHandler = callback end
        return registerExt(opcode, callback)
    end
    g_modules.getModule('game_bossdifficulty'):reload()
    ProtocolGame.registerExtendedOpcode = registerExt
    ProtocolGame.registerOpcode = register
    assert(handler, 'the 0x2F handler was not registered')
    assert(cooldownHandler, 'the cooldown handler was not registered')

    -- record what the client sends
    local sent = {}
    local createOriginal = OutputMessage.create
    OutputMessage.create = function()
        local out = { bytes = {} }
        function out:addU8(v) self.bytes[#self.bytes + 1] = { 'u8', v } end
        function out:addU16(v) self.bytes[#self.bytes + 1] = { 'u16', v } end
        function out:addU32(v) self.bytes[#self.bytes + 1] = { 'u32', v } end
        return out
    end
    local protocolOriginal = g_game.getProtocolGame
    g_game.getProtocolGame = function()
        return { send = function(_, out) sent[#sent + 1] = out.bytes end }
    end

    local controller = modules.game_bossdifficulty.bossDifficultyController
    local win = controller.ui
    local content = win.content
    local effects = { 'All characters and their summons receive 10% more damage.', 'Hit points of monsters increased by 5%.' }
    local rewards = { '2% more loot.', "Title 'Lamp Breaker' unlocked." }

    local msg = fakeMessage(fullPacket(true, 3, 8, 1, effects, rewards, 1500))
    test('full packet is read in the order of the official client', function()
        handler(nil, msg)
        assert(msg.consumed(), 'bytes left over or missing')
    end)
    test('window opens with the texts of the packet', function()
        eq(win:isVisible(), true, 'visible')
        eq(win:getText(), 'Boss Difficulty Selection')
        eq(content.modBox.title:getText(), 'Difficulty Modifiers')
        eq(content.groupValue:getText(), '3')
        eq(content.personalValue:getText(), '8')
        eq(content.level:getText(), '1')
        eq(content.bonusValue:getText(), '1.5%')
        eq(content.startButton.label:getText(), 'Start Fight')
    end)
    test('the five players are on their plates', function()
        -- string 1 goes to the bottom centre plate, then left-top, right-top, left-bottom, right-bottom (QML)
        local plateOfString = { 3, 1, 5, 2, 4 }
        local names = { 'Yvara', 'Gryllan', 'Frost Walker', 'Eradrel', 'Drift Reaper' }
        for i, name in ipairs(names) do
            local plate = content['player' .. plateOfString[i]]
            eq(plate:getStyleName(), 'TibiaSunkenPillLabel', 'style ' .. i)
            eq(plate:getText(), name, 'string ' .. i)
            eq(plate:isEnabled(), true, 'enabled ' .. i)
        end
    end)
    test('lists have one line per text', function()
        eq(#content.effectsList:getChildren(), 2, 'effects')
        eq(#content.rewardsList:getChildren(), 2, 'rewards')
        eq(content.effectsList:getChildren()[1].text:getText(), effects[1], 'first effect')
    end)
    test('leader controls are enabled', function()
        eq(content.startButton:isEnabled(), true, 'start')
        eq(content.level:isEnabled(), true, 'level')
        eq(content.level.up:isEnabled(), true, 'next')
        eq(content.level.last:isEnabled(), true, 'last')
    end)

    test('plus of the spin box sends the selection 0xC2', function()
        sent = {}
        content.level:upSpin()
        eq(#sent, 1, 'packets')
        local p = sent[1]
        eq(p[1][2], 0xC2, 'opcode')
        eq(p[2][2], 4242, 'selection id sent back')
        eq(p[3][2], 2, 'action select')
        eq(p[4][2], 2, 'level')
        eq(content.level:getText(), '2')
    end)
    test('a value above the group limit snaps back to it', function()
        sent = {}
        content.level:setText('9')
        eq(content.level:getText(), '3', 'text')
        eq(#sent, 1, 'packets')
        eq(sent[1][4][2], 3, 'level sent')
        eq(content.level.up:isEnabled(), false, 'next at the limit')
    end)
    test('first goes to the lowest level', function()
        sent = {}
        content.level.first.onClick()
        eq(content.level:getText(), '0')
        eq(sent[1][4][2], 0, 'level sent')
        eq(content.level.down:isEnabled(), false, 'prev at the lowest level')
    end)
    test('last goes to the group limit', function()
        sent = {}
        content.level.last.onClick()
        eq(content.level:getText(), '3')
        eq(sent[1][4][2], 3, 'level sent')
    end)
    test('the update of the server changes level and lists', function()
        local m = fakeMessage(updatePacket(3, { 'x' }, { 'a', 'b', 'c' }))
        handler(nil, m)
        assert(m.consumed(), 'bytes left over or missing')
        eq(content.level:getText(), '3')
        eq(#content.effectsList:getChildren(), 1, 'effects')
        eq(#content.rewardsList:getChildren(), 3, 'rewards')
    end)
    test('start sends action 0 with the level', function()
        sent = {}
        content.startButton.onClick()
        eq(#sent, 1)
        eq(sent[1][3][2], 0, 'action start')
        eq(sent[1][4][2], 3, 'level')
        eq(#sent[1], 4, 'size')
    end)
    test('close type hides the window', function()
        handler(nil, fakeMessage(builder().u8(1).items()))
        eq(win:isVisible(), false)
    end)

    -- a member who is not the leader: everything disabled, nothing is sent
    handler(nil, fakeMessage(fullPacket(false, 3, 5, 2, effects, rewards)))
    test('member sees the window with the controls disabled', function()
        eq(win:isVisible(), true, 'visible')
        eq(content.startButton:isEnabled(), false, 'start')
        eq(content.level:isEnabled(), false, 'level')
        eq(content.level.up:isEnabled(), false, 'next')
        eq(content.level:getText(), '2')
    end)
    test('member cancel also sends action 1 (the official Cancel does not check the leader)', function()
        sent = {}
        content.cancelButton.onClick()
        eq(#sent, 1, 'packets')
        eq(sent[1][3][2], 1, 'action cancel')
        eq(#sent[1], 3, 'no level')
        eq(win:isVisible(), false, 'hidden')
    end)
    test('leader cancel sends action 1', function()
        handler(nil, fakeMessage(fullPacket(true, 3, 3, 1, effects, rewards)))
        sent = {}
        content.cancelButton.onClick()
        eq(#sent, 1, 'packets')
        eq(sent[1][3][2], 1, 'action cancel')
        eq(win:isVisible(), false, 'hidden')
    end)
    test('level 0 packet draws', function()
        handler(nil, fakeMessage(fullPacket(true, 5, 5, 0, { 'All characters and their summons receive 50% less damage.' }, { 'No Boss Loot.', 'No Bosstiary Progress.' })))
        eq(content.level:getText(), '0')
        eq(content.level.down:isEnabled(), false, 'prev at level 0')
        eq(#content.rewardsList:getChildren(), 2)
    end)
    test('the leader sees Select Difficulty and the others see Selected Difficulty', function()
        handler(nil, fakeMessage(fullPacket(true, 5, 5, 1, effects, rewards, 0)))
        eq(content.selectLabel:getText(), tr('Select Difficulty:'), 'leader')
        handler(nil, fakeMessage(fullPacket(false, 5, 5, 1, effects, rewards, 0)))
        eq(content.selectLabel:getText(), tr('Selected Difficulty:'), 'member')
    end)
    test('the empty plates stay visible and the only player is in the centre', function()
        local b = builder()
        b.u8(0).u32(77).u8(1).u16(0).u16(5).u16(5).u16(30).u32(0)
        b.str('Only One').str('').str('').str('').str('')
        b.u16(1)
        lines(b, {})
        lines(b, {})
        handler(nil, fakeMessage(b.items()))
        eq(content.player3:getText(), 'Only One', 'centre plate')
        eq(content.player1:isVisible(), true, 'empty plate visible')
        eq(content.player1:getText(), '', 'empty plate text')
    end)
    test('a long name is cut with dots', function()
        local b = builder()
        b.u8(0).u32(77).u8(1).u16(0).u16(5).u16(5).u16(30).u32(0)
        b.str('Yda Pedro Assomadinho Longo Demais').str('').str('').str('').str('')
        b.u16(1)
        lines(b, {})
        lines(b, {})
        handler(nil, fakeMessage(b.items()))
        local text = content.player3:getText()
        eq(text:sub(-3), '...', 'dots')
        assert(content.player3:getTextSize().width <= 132, 'name too wide')
        eq(content.player3:getFullText(), 'Yda Pedro Assomadinho Longo Demais', 'full text')
        eq(content.player3:getTooltip(), 'Yda Pedro Assomadinho Longo Demais', 'tooltip of the cut name')
        eq(content.player3:isPhantom(), false, 'the tooltip needs the mouse')
        content.player3:setText('Yvara')
        eq(content.player3:getText(), 'Yvara', 'short name again')
        local tip = content.player3:getTooltip()
        assert(tip == nil or tip == '', 'no tooltip on a name that fits')
    end)
    test('a player on cooldown disables the plate and Start Fight with a tooltip', function()
        -- bit 1 (string 2, plate 1) = second player on cooldown
        handler(nil, fakeMessage(fullPacket(true, 5, 5, 1, effects, rewards, 0)))
        cooldownHandler(nil, 229, '2')
        eq(content.player1:isEnabled(), false, 'plate disabled')
        eq(content.player1:getBorderTopWidth(), 1, 'red border')
        eq(colortostring(content.player1:getColor()):lower():sub(1, 7), '#707070', 'disabled text')
        eq(content.player3:isEnabled(), true, 'other plate enabled')
        eq(content.startButton:isEnabled(), false, 'start disabled')
        assert(content.startButton:getTooltip():find('Gryllan', 1, true), 'tooltip names the player')
        sent = {}
        content.startButton.onClick()
        eq(#sent, 0, 'nothing sent while blocked')
    end)
    test('without cooldown Start Fight is enabled again with no tooltip', function()
        handler(nil, fakeMessage(fullPacket(true, 5, 5, 1, effects, rewards, 0)))
        cooldownHandler(nil, 229, '0')
        eq(content.startButton:isEnabled(), true, 'start enabled')
        local tip = content.startButton:getTooltip()
        assert(tip == nil or tip == '', 'no tooltip')
        eq(content.player1:isEnabled(), true, 'plate enabled')
    end)

    OutputMessage.create = createOriginal
    g_game.getProtocolGame = protocolOriginal
    if g_app.doScreenshot then
        handler(nil, fakeMessage(fullPacket(true, 8, 8, 12, { 'All characters and their summons receive 110% more damage.', 'Hit points of monsters increased by 55%.', 'Players may randomly switch positions.', 'Some minions gain increased movement speed.' }, { '22% more loot.', "'Radiant attire scraps' added to loot pool.", "'Cloud in a Bottle' added to loot pool.", "Title 'Lamp Breaker' unlocked." }, 2500)))
        scheduleEvent(function()
            g_app.doScreenshot('bossdifficulty_leader.png')
            -- the file is written by another thread: leave time before the client exits
            scheduleEvent(finish, 2500)
        end, 1500)
        return
    end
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
