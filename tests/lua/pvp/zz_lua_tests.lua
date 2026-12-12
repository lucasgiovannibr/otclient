-- PvP offline tests (B1 of docs/funcionalidades/combate-pvp): 0xB7, 0xB8 and 0x93 go through the C++ reader, and the
-- Unjustified Points widget is checked against the official 15.40 texts and colour rule.
--   powershell -File tools\run_lua_tests.ps1 -Suite pvp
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

local function b8(v) return string.char(v % 256) end
local function b32(v)
    return b8(v) .. b8(math.floor(v / 256)) .. b8(math.floor(v / 65536)) .. b8(math.floor(v / 16777216))
end

-- 0xB7: 3 x (u8 progress %, u8 full kills left) for 24h, 7 days, 30 days, then u8 skull days
local function unjust(d, dl, w, wl, m, ml, days)
    return b8(0xB7) .. b8(d) .. b8(dl) .. b8(w) .. b8(wl) .. b8(m) .. b8(ml) .. b8(days)
end
local function situations(n) return b8(0xB8) .. b8(n) end
local function b16(v) return b8(v) .. b8(math.floor(v / 256)) end
local function bstr(text) return b16(#text) .. text end
-- 0xAA private message (mode 4): fires g_game.onTalk even offline, so it shows whether the packets before it were
-- read with the right size (0xB7/0xB8 only reach Lua while online: Game::canPerformGameAction).
local function talk(text) return b8(0xAA) .. b32(70001) .. bstr('Bob') .. b8(0) .. b16(50) .. b8(4) .. bstr(text) end

local function parse(buffer)
    local talks = {}
    local handlers = { onTalk = function(name, level, mode, text) talks[#talks + 1] = text end }
    connect(g_game, handlers)
    local ok, err = pcall(function() ProtocolGame.create():parseTestBuffer(buffer) end)
    disconnect(g_game, handlers)
    assert(ok, err)
    return talks
end

local function run(finish)
    test('C++ 0xB7 (7 bytes) and 0xB8 (1 byte): the packet after them is read intact', function()
        local talks = parse(unjust(34, 2, 20, 4, 10, 9, 0) .. situations(3) .. talk('after'))
        eq(#talks, 1, 'talks'); eq(talks[1], 'after', 'text after 0xB7/0xB8')
    end)

    test('C++ 0x93: colour byte only for types 1, 2 and 3', function()
        -- unknown creature ids: the reader still has to consume exactly the right bytes
        local buffer = b8(0x93) .. b32(0x10000001) .. b8(1) .. b8(180) ..
            b8(0x93) .. b32(0x10000002) .. b8(2) .. b8(30) ..
            b8(0x93) .. b32(0x10000003) .. b8(3) .. b8(70) ..
            b8(0x93) .. b32(0x10000004) .. b8(0) ..
            b8(0x93) .. b32(0x10000005) .. b8(4) ..
            talk('after marks')
        local talks = parse(buffer)
        eq(#talks, 1, 'talks'); eq(talks[1], 'after marks', 'text after the marks')
    end)

    -- 0x17 (official 15.40, FUN_14065f3e0): u32 id, u16 beat, 3 doubles (u8 precision + u32), bool PvP frames,
    -- bool Expert Mode, string store URL, u16 coin package, u8 exiva
    local function dbl() return b8(3) .. b32(2147483647) end
    local function loginSuccess(frames, expert)
        return b8(0x17) .. b32(0x10000099) .. b16(50) .. dbl() .. dbl() .. dbl() .. b8(frames) .. b8(expert) ..
            bstr('http://127.0.0.1:8000/images/store/') .. b16(25) .. b8(0)
    end
    test('C++ 0x17: the two PvP bools reach g_game (Open PvP sends 1, the other world types 0)', function()
        local talks = parse(loginSuccess(1, 1) .. talk('after login'))
        eq(#talks, 1, 'talks'); eq(talks[1], 'after login', 'text after 0x17')
        eq(g_game.isPvpFramesAllowed(), true, 'frames on')
        eq(g_game.getExpertPvpMode(), true, 'expert on')
        parse(loginSuccess(0, 0))
        eq(g_game.isPvpFramesAllowed(), false, 'frames off')
        eq(g_game.getExpertPvpMode(), false, 'expert off')
        parse(loginSuccess(1, 0))
        eq(g_game.isPvpFramesAllowed(), true, 'only frames')
        eq(g_game.getExpertPvpMode(), false, 'only frames, expert off')
    end)

    -- 0x8E JOINAGGRESSION (official 15.40, FUN_140684d70): u8 opcode + u32 creature id. Offline nothing is sent
    -- (Game::canPerformGameAction), so this only checks the binding exists and is safe to call.
    test('C++ g_game.joinAggression: bound and a no-op while offline', function()
        eq(type(g_game.joinAggression), 'function', 'binding')
        g_game.joinAggression(0x10000001)
    end)

    -- B5: the PvP frame lives apart from the static square that the battle and party lists use for hover/target
    test('Creature PvP frame: a list hover does not erase it', function()
        local c = Creature.create()
        eq(c:hasPvpFrame(), false, 'new creature')
        c:setPvpFrame('#ffff00')
        eq(c:hasPvpFrame(), true, 'frame set')
        c:showStaticSquare('#ffffff')
        c:hideStaticSquare()
        eq(c:hasPvpFrame(), true, 'frame kept after hover')
        c:clearPvpFrame()
        eq(c:hasPvpFrame(), false, 'frame cleared')
    end)

    test('option showPvpFrames drives g_game.isShowPvpFrames', function()
        local opts = modules.client_options
        assert(opts, 'client_options not loaded')
        local before = opts.getOption('showPvpFrames')
        eq(before, g_game.isShowPvpFrames(), 'option and engine agree at start')
        opts.setOption('showPvpFrames', false, true)
        eq(g_game.isShowPvpFrames(), false, 'off')
        opts.setOption('showPvpFrames', true, true)
        eq(g_game.isShowPvpFrames(), true, 'on')
        opts.setOption('showPvpFrames', before, true)
    end)

    -- the widget, opened on the root so it gets a real layout
    g_modules.ensureModuleLoaded('game_unjustifiedpoints')
    local up = modules.game_unjustifiedpoints
    assert(up, 'game_unjustifiedpoints not loaded')
    local window = up.unjustifiedPointsWindow
    assert(window, 'unjustifiedPointsWindow not loaded')
    window:setParent(g_ui.getRootWidget())
    window:setVisible(true)
    window:raise()
    window:setPosition({ x = 200, y = 200 })

    local function w(id) return window:recursiveGetChildById(id) end

    scheduleEvent(function()
        test('widget: bar width follows the progress byte, colour follows kills left', function()
            up.onUnjustifiedPointsChange({ killsDay = 50, killsDayRemaining = 1, killsWeek = 25, killsWeekRemaining = 2,
                killsMonth = 10, killsMonthRemaining = 9, skullTime = 0 })
            local bg = w('dayProgressBarBackground')
            assert(bg:getWidth() > 0, 'background has no width')
            eq(w('dayProgressBar'):getWidth(), math.floor(bg:getWidth() * 50 / 100), 'day width')
            eq(w('weekProgressBar'):getWidth(), math.floor(w('weekProgressBarBackground'):getWidth() * 25 / 100),
                'week width')
            eq(w('dayProgressBar'):getImageSource():match('[^/]+$'), 'unjustified-points-bar-texture-red', 'day 1 left')
            eq(w('weekProgressBar'):getImageSource():match('[^/]+$'), 'unjustified-points-bar-texture-yellow',
                'week 2 left')
            eq(w('monthProgressBar'):getImageSource():match('[^/]+$'), 'unjustified-points-bar-texture-green',
                'month 9 left')
        end)

        test('widget: official tooltips and skull time texts', function()
            eq(w('dayProgressBar'):getTooltip(), 'UPs gained in 24h. 1 full kill left.', 'day tooltip')
            eq(w('weekProgressBar'):getTooltip(), 'UPs gained in 7 days. 2 full kills left.', 'week tooltip')
            eq(w('monthProgressBar'):getTooltip(), 'UPs gained in 30 days. 9 full kills left.', 'month tooltip')
            eq(w('skullTimeLabel'):getText(), '0 days', 'no skull')
            eq(w('skullTimeLabel'):getTooltip(), 'You currently have no red or black skull.', 'no skull tooltip')
            up.onUnjustifiedPointsChange({ killsDay = 100, killsDayRemaining = 0, killsWeek = 0, killsWeekRemaining = 5,
                killsMonth = 0, killsMonthRemaining = 10, skullTime = 1 })
            eq(w('skullTimeLabel'):getText(), '1 day', 'one day')
            eq(w('skullTimeLabel'):getTooltip(), 'Remaining skull time.', 'skull tooltip')
            eq(w('weekProgressBar'):isVisible(), false, 'empty bar hidden')
            eq(w('openPvpSituationsLabel'):getTooltip(), 'Open PvP situations.', 'open tooltip')
        end)

        up.onUnjustifiedPointsChange({ killsDay = 67, killsDayRemaining = 1, killsWeek = 40, killsWeekRemaining = 3,
            killsMonth = 20, killsMonthRemaining = 8, skullTime = 0 })
        up.onOpenPvpSituationsChange(2)
        scheduleEvent(function()
            g_app.doScreenshot('wtest_unjustified.png')
            scheduleEvent(finish, 600)
        end, 900)
    end, 900)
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
