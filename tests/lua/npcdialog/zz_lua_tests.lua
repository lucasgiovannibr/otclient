-- NPC dialog offline tests: 0x1C and 0x7C go through the real C++ reader (parseTestBuffer); the NPCs are fake
-- creatures returned by a stubbed g_map.getCreatureById. Nothing here talks to a real server.
--   powershell -File tools\run_lua_tests.ps1 -Suite npcdialog
-- Each result goes to the log as "LUATEST PASS|FAIL <name>".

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

local function u32(v)
    return string.char(v % 256, math.floor(v / 256) % 256, math.floor(v / 65536) % 256, math.floor(v / 16777216) % 256)
end

local function str16(s)
    return string.char(#s % 256, math.floor(#s / 256)) .. s
end

-- 0x1C in the official 15.40 order: bool close, u8 n + u32 ids, u8 n + (u8 icon, string16 keyword)
local function talkPartners(ids, buttons)
    local p = { string.char(0x1C, 0x00, #ids) }
    for _, id in ipairs(ids) do p[#p + 1] = u32(id) end
    p[#p + 1] = string.char(#buttons)
    for _, b in ipairs(buttons) do p[#p + 1] = string.char(b[1]) .. str16(b[2]) end
    return table.concat(p)
end

local CLOSE_WINDOW = string.char(0x1C, 0x01)
local CLOSE_TRADE = string.char(0x7C)
local BUTTONS = { { 7, 'yes' }, { 8, 'no' }, { 9, 'bye' } }

local function parse(bytes)
    local ok, err = pcall(function() ProtocolGame.create():parseTestBuffer(bytes) end)
    assert(ok, err)
end

local fakeNpcs = {
    [0x40000001] = { name = 'Quentin', outfit = { type = 130, head = 0, body = 0, legs = 0, feet = 0, addons = 0 } },
    [0x40000002] = { name = 'Sam', outfit = { type = 131, head = 0, body = 0, legs = 0, feet = 0, addons = 0 } },
    [0x40000003] = { name = 'Frodo', outfit = { type = 128, head = 0, body = 0, legs = 0, feet = 0, addons = 0 } },
}

local function fakeCreature(id)
    local npc = fakeNpcs[id]
    if not npc then return nil end
    return {
        getName = function() return npc.name end,
        getOutfit = function() return npc.outfit end,
        getId = function() return id end,
    }
end

local saved = {}
local function stub()
    saved.getCreatureById = g_map.getCreatureById
    saved.isOnline = g_game.isOnline
    saved.closeNpcChannel = g_game.closeNpcChannel
    saved.closeNpcTrade = g_game.closeNpcTrade
    g_map.getCreatureById = function(id) return fakeCreature(id) end
end

local function unstub()
    g_map.getCreatureById = saved.getCreatureById
    g_game.isOnline = saved.isOnline
    g_game.closeNpcChannel = saved.closeNpcChannel
    g_game.closeNpcTrade = saved.closeNpcTrade
    if saved.talkPrivate then g_game.talkPrivate = saved.talkPrivate end
end

local C
local function ui() return C.ui end
local function isOpen() return C.ui ~= nil and C.ui:isVisible() end
local function title() return C:findWidget('#talkPartnerNames'):getText() end
local function lines() return C:findWidget('#consoleBuffer'):getChildCount() end
local function outfitWidget() return C:findWidget('#creatureOutfit') end
local function line(i) return C:findWidget('#consoleBuffer'):getChildByIndex(i) end
local function lineText(i) return line(i):getText() end
local function stamp(text)
    if modules.client_options.getOption('showTimestampsInConsole') then
        return os.date('%H:%M') .. ' ' .. text
    end
    return text
end
local function has(text, part, label)
    if not tostring(text):find(part, 1, true) then
        error((label or 'text') .. ': "' .. tostring(text) .. '" does not contain "' .. part .. '"', 2)
    end
end
local function buttonCount() return C:findWidget('#panelBotons'):getChildCount() end

local steps = {}
local function step(fn) steps[#steps + 1] = fn end

step(function()
    if not modules.game_npctrade then
        g_modules.ensureModuleLoaded('game_npctrade')
    end
    C = modules.game_npctrade and modules.game_npctrade.controllerNpcTrader
    assert(C, 'game_npctrade not loaded')
    g_game.setClientVersion(g_game.getFixedClientVersion())
    g_game.setProtocolVersion(g_game.getFixedClientVersion())
    stub()
    saved.npcDialogSettings = g_settings.getNode('npcDialog')
    g_settings.remove('npcDialog') -- start from the official size, centered
    C:onGameStart() -- registers the g_game events like a login does (they connect on the next frame)
    saved.chatEnabled = modules.game_console.isChatEnabled()
end)

step(function()

    test('one NPC opens the window', function()
        parse(talkPartners({ 0x40000001 }, BUTTONS))
        assert(isOpen(), 'window not open')
        eq(title(), 'Quentin', 'title')
        assert(outfitWidget():getCreature() ~= nil, 'outfit not shown')
        eq(lines(), 1, 'Talking to comes with the 0x1C (client.exe onNpcTalkPartnersChanged)')
        eq(lineText(1), stamp(tr('Talking to %s', 'Quentin')), 'header')
    end)
    test('NPC answer: Talking to, then Name: text', function()
        modules.game_npctrade.onNpcTalk('Quentin', 0, MessageModes.NpcFrom, 'Welcome! I can {heal} you.')
        eq(lines(), 2, 'lines')
        eq(lineText(1), stamp(tr('Talking to %s', 'Quentin')), 'header')
        eq(lineText(2), stamp('Quentin: Welcome! I can heal you.'), 'answer')
        has(line(2).coloredData, '[text-event]' .. string.char(1) .. 'heal[/text-event]', 'keyword link')
    end)
    test('NPC line: every {...} is a keyword, colour and number codings are not applied (client.exe)', function()
        modules.game_npctrade.onNpcTalk('Quentin', 0, MessageModes.NpcFrom, 'Beware {#FF0000|danger} and {3|marked}, {trade}?')
        eq(lineText(3), stamp('Quentin: Beware #FF0000|danger and 3|marked, trade?'), 'text')
        local link = '[text-event]' .. string.char(1)
        has(line(3).coloredData, '{' .. link .. '#FF0000|danger[/text-event], #20a0ff}', 'colour coding is a keyword')
        has(line(3).coloredData, '{' .. link .. '3|marked[/text-event], #20a0ff}', 'number coding is a keyword')
        eq(lines(), 3, 'same NPC: no second header')
    end)
    test('"} {" joins two keywords into one (client.exe)', function()
        local pieces = modules.game_console.parseNpcMarkup('Ask for {fire} {sword} or {axe}.')
        eq(#pieces, 5, 'pieces')
        eq(pieces[2].text .. '|' .. tostring(pieces[2].keyword), 'fire sword|true', 'joined keyword')
        eq(pieces[4].text, 'axe', 'separate keyword after " or "')
    end)
    test('player line is plain', function()
        modules.game_npctrade.onNpcTalk('Tester', 0, MessageModes.NpcTo, 'hi {x}')
        eq(lineText(4), stamp('Tester: hi {x}'), 'own text')
    end)
    test('map speech without markup', function()
        eq(modules.game_console.stripNpcMarkup('a {b} {#00FF00|c} {2|d} e'), 'a b #00FF00|c 2|d e', 'stripped')
    end)
    test('no keyword buttons: the row collapses and the chat grows (NpcDialog.qml)', function()
        local chat, top = C.chatHeight, C.buttonsTop
        parse(talkPartners({ 0x40000001 }, {}))
        eq(C.buttonsTop, C.inputTop - 5, 'row of height 0, spacing 5 kept')
        eq(C.chatHeight, chat + (C.buttonsTop - top), 'chat takes the room of the row')
        parse(talkPartners({ 0x40000001 }, BUTTONS))
        eq(C.chatHeight, chat, 'buttons back: chat back')
    end)
end)

step(function()
    g_app.doScreenshot('wtest_npc1.png') -- one NPC, drawn by now
    test('keyword buttons of the first packet', function()
        eq(buttonCount(), 3, 'keyword buttons') -- *for renders on the next frame
    end)
    test('second NPC keeps the history and shows both names', function()
        parse(talkPartners({ 0x40000001, 0x40000002 }, { { 7, 'yes' }, { 8, 'no' }, { 9, 'bye' }, { 0, 'trade' } }))
        assert(isOpen(), 'window closed')
        eq(title(), 'Quentin ' .. tr('and') .. ' Sam', 'title (official print: "Benjamin and Desmond Cheers")')
        eq(lines(), 5, 'lines kept and the new header')
        eq(lineText(5), stamp(tr('Talking to %s', 'Quentin ' .. tr('and') .. ' Sam')), 'header with all the partners')
        local history = modules.game_console.npcHistory
        eq(history[#history].text, lineText(5), 'same line in the NPCs history')
        parse(talkPartners({ 0x40000001, 0x40000002 }, { { 7, 'yes' }, { 8, 'no' }, { 9, 'bye' }, { 0, 'trade' } }))
        eq(lines(), 5, 'same list: no new header (FUN_14026ec10 compares the ids)')
        modules.game_npctrade.onNpcTalk('Sam', 0, MessageModes.NpcFrom, 'Hello.')
        eq(lines(), 6, 'the answer does not write another header')
        eq(outfitWidget():getCreature(), nil, 'outfit hidden with several NPCs')
        assert(tostring(outfitWidget():getImageSource()):find('multiplenpcs', 1, true), 'multi NPC icon')
        local r = outfitWidget():getImageRect()
        eq(string.format('%d,%d %dx%d', r.x, r.y, r.width, r.height), '7,6 57x58', 'icon at its natural size, bottom-right')
    end)
end)

step(function()
    g_app.doScreenshot('wtest_npc2.png') -- two NPCs, drawn by now
    test('keyword buttons follow the new packet', function()
        eq(buttonCount(), 4, 'buttons')
    end)
    test('two names fit the flag on one line', function()
        local label = C:findWidget('#talkPartnerNames')
        local oneLine = C:measureTextWidth('Quentin ' .. tr('and') .. ' Sam', label:getFont())
        assert(oneLine > 70, 'wider than the minimum flag text')
        eq(C.flagWidth, 87 + oneLine + 12, 'flag width')
        eq(label:getTextSize().height <= 15, true, 'one line (font height 15)')
    end)
    test('flag title in the official font (Verdana 11 px bold, no outline)', function()
        local label = C:findWidget('#talkPartnerNames')
        eq(label:getFont(), 'Verdana Bold-11px', 'font')
        eq(C:measureTextWidth('Benjamin and Desmond Cheers', label:getFont()), 200, 'width of the official print')
    end)
    test('talk partner variants of client.exe (FUN_14044dc00)', function()
        local v = C.buildTalkPartnerVariants({ 'A', 'B', 'C', 'D' })
        local andText, others = ' ' .. tr('and') .. ' ', tr('others')
        eq(table.concat(v, '|'), 'A, B, C' .. andText .. 'D|A, B' .. andText .. others .. '|A' .. andText .. others .. '|A...', 'four')
        eq(table.concat(C.buildTalkPartnerVariants({ 'A' }), '|'), 'A', 'one name')
        eq(table.concat(C.buildTalkPartnerVariants({ 'A', 'B' }), '|'), 'A' .. andText .. 'B|A...', 'two')
    end)
    test('three NPCs: the longest variant that fits the flag', function()
        parse(talkPartners({ 0x40000001, 0x40000002, 0x40000003 }, BUTTONS))
        local v = C.talkPartnerVariants
        eq(#v, 3, 'variants')
        eq(v[1], 'Quentin, Sam ' .. tr('and') .. ' Frodo', 'whole list')
        eq(title(), v[1], 'whole list fits')
        local savedWidth = C.dialogWidth
        local label = C:findWidget('#talkPartnerNames')
        C.dialogWidth = 87 + 12 + C:measureTextWidth(v[2], label:getFont()) + 2
        C:updateFlagWidth()
        eq(title(), v[2], 'narrow dialog: A and others')
        C.dialogWidth = savedWidth
        C:updateFlagWidth()
        eq(title(), v[1], 'back to the whole list')
    end)
    test('unknown NPC falls back to Some NPC', function()
        parse(talkPartners({ 0x4000FFFF }, BUTTONS))
        eq(title(), tr('Some NPC'), 'title')
        assert(tostring(outfitWidget():getImageSource()):find('multiplenpcs', 1, true), 'fallback icon')
    end)
    test('back to one NPC shows its outfit again', function()
        parse(talkPartners({ 0x40000002 }, BUTTONS))
        eq(title(), 'Sam', 'title')
        assert(outfitWidget():getCreature() ~= nil, 'outfit back')
        eq(outfitWidget():getImageSource(), '', 'icon cleared')
    end)
    test('0x7C closes only the trade', function()
        C.isTradeOpen = true
        C:updateDialogGeometry()
        eq(C.dialogWidth, C.baseWidth + C.TRADE_EXTRA_WIDTH, 'width with the trade')
        parse(CLOSE_TRADE)
        assert(isOpen(), 'window closed by 0x7C')
        eq(C.isTradeOpen, false, 'trade flag')
        eq(C.dialogWidth, C.baseWidth, 'width')
    end)
    test('0x1C close restores the chat mode', function()
        modules.game_console.toggleChat() -- the player changes the mode during the conversation
        assert(modules.game_console.isChatEnabled() ~= saved.chatEnabled, 'toggle did nothing')
        g_game.isOnline = function() return true end
        parse(CLOSE_WINDOW)
        g_game.isOnline = saved.isOnline
        assert(not isOpen(), 'window still open')
        eq(modules.game_console.isChatEnabled(), saved.chatEnabled, 'chat mode')
    end)
end)

step(function()
    test('reopening starts a fresh conversation', function()
        parse(talkPartners({ 0x40000001 }, BUTTONS))
        eq(lines(), 1, 'only the new header')
        eq(lineText(1), stamp(tr('Talking to %s', 'Quentin')), 'header')
    end)
end)

step(function()
    -- next frame: the reopened window has been laid out
    -- client.exe: TNpcDialogController slot 13 (FUN_14044db40) sends 0x9E, then 0x7C through
    -- TNPCTradeProtocolMessageHandler, even without an open trade
    test('close button sends 0x9E then 0x7C and closes', function()
        local sent = 0
        local order = {}
        g_game.isOnline = function() return true end
        g_game.closeNpcChannel = function() sent = sent + 1; order[#order + 1] = '9E' end
        g_game.closeNpcTrade = function() order[#order + 1] = '7C' end
        local button = C:findWidget('#closeButton')
        assert(button, 'close button')
        local rect = button:getRect()
        local center = { x = rect.x + math.floor(rect.width / 2), y = rect.y + math.floor(rect.height / 2) }
        local top = rootWidget:recursiveGetChildByPos(center, false)
        eq(top, button, 'widget on top of the close button (' .. tostring(top and (top:getClassName() .. ' ' .. top:getId() .. ' parent ' .. top:getParent():getId())) .. ')')
        signalcall(button.onClick, button)
        g_game.isOnline = saved.isOnline
        g_game.closeNpcChannel = saved.closeNpcChannel
        g_game.closeNpcTrade = saved.closeNpcTrade
        eq(sent, 1, '0x9E sent')
        eq(table.concat(order, ','), '9E,7C', 'packets in the official order')
        assert(not isOpen(), 'window still open')
    end)
    test('bye button does not close locally', function()
        parse(talkPartners({ 0x40000001 }, BUTTONS))
        C:onConsoleTextClicked('bye')
        assert(isOpen(), 'closed before the server answered')
        parse(CLOSE_WINDOW)
        assert(not isOpen(), 'not closed by 0x1C')
    end)
end)

step(function()
    local console = modules.game_console
    local talked = {}
    saved.talkPrivate = g_game.talkPrivate
    g_game.talkPrivate = function(mode, receiver, text) talked[#talked + 1] = { mode, receiver, text } end
    local leftover = console.getTab('NPCs')
    if leftover then console.consoleTabBar:removeTab(leftover) end
    console.npcHistory = {}
    console.npcTalkingToByDialog = false -- the console on its own, without the dialog

    test('NPC lines do not open the NPCs tab', function()
        local before = #console.npcHistory
        console.onTalk('Quentin', 0, MessageModes.NpcFrom, 'Hello {there}.', 0, nil)
        eq(console.getTab('NPCs'), nil, 'NPCs tab opened by itself')
        eq(#console.npcHistory, before + 2, 'history: Talking to + line')
    end)
    test('opening the NPCs tab shows the history and new lines do not flash it', function()
        local tab = console.openNpcTab()
        assert(tab, 'tab')
        eq(tab.tabPanel:getChildById('consoleBuffer'):getChildCount(), #console.npcHistory, 'replayed lines')
        console.consoleTabBar:selectTab(console.defaultTab)
        console.onTalk('Quentin', 0, MessageModes.NpcFrom, 'Anything else?', 0, nil)
        eq(console.consoleTabBar:getCurrentTab(), console.defaultTab, 'tab selected by an NPC line')
        eq(tab.newMessageEvent, nil, 'tab flashes')
        eq(tab.tabPanel:getChildById('consoleBuffer'):getChildCount(), #console.npcHistory, 'new line in the tab')
        console.consoleTabBar:removeTab(tab)
    end)
    test('Open NPC Channel shortcut (client.exe OpenNPCChannel): no default key, opens the NPCs tab', function()
        local action = Keybind.getAction('Chat Channel', 'Open NPC Channel')
        assert(action, 'keybind registered')
        local keys = Keybind.getKeybindKeys('Chat Channel', 'Open NPC Channel', CHAT_MODE.ON, nil, true)
        eq(tostring(keys.primary or ''), '', 'no default key')
        eq(action.callbacks[1].type, KEY_DOWN, 'on key down')
        eq(console.getTab('NPCs'), nil, 'tab closed before')
        action.callbacks[1].callback()
        local tab = console.getTab('NPCs')
        assert(tab, 'tab opened')
        eq(console.consoleTabBar:getCurrentTab(), tab, 'tab selected')
        eq(tab.tabPanel:getChildById('consoleBuffer'):getChildCount(), #console.npcHistory, 'history replayed')
        console.consoleTabBar:selectTab(console.defaultTab)
        action.callbacks[1].callback()
        eq(console.consoleTabBar:getCurrentTab(), tab, 'second press selects the open tab')
        console.consoleTabBar:removeTab(tab)
    end)
    test('Open Loot Channel shortcut (client.exe OpenLootChannel): no default key, opens the Loot tab', function()
        local action = Keybind.getAction('Chat Channel', 'Open Loot Channel')
        assert(action, 'keybind registered')
        local keys = Keybind.getKeybindKeys('Chat Channel', 'Open Loot Channel', CHAT_MODE.ON, nil, true)
        eq(tostring(keys.primary or ''), '', 'no default key')
        eq(action.callbacks[1].type, KEY_DOWN, 'on key down')
        local leftover = console.getChannelTab(0xFFF0)
        if leftover then console.removeTab(leftover) end
        action.callbacks[1].callback()
        local tab = console.getChannelTab(0xFFF0)
        assert(tab, 'tab opened')
        eq(tab:getText(), tr('Loot'), 'tab name')
        eq(console.consoleTabBar:getCurrentTab(), tab, 'tab selected')
        console.consoleTabBar:selectTab(console.defaultTab)
        action.callbacks[1].callback()
        eq(console.consoleTabBar:getCurrentTab(), tab, 'second press selects the open tab')
        eq(console.getChannelTab(0xFFF0), tab, 'no second tab')
        console.removeTab(tab)
        eq(console.getChannelTab(0xFFF0), nil, 'closed')
    end)
    test('dialog sends to the NPC without the NPCs tab', function()
        parse(talkPartners({ 0x40000001 }, BUTTONS))
        local count = lines()
        C:onConsoleTextClicked('job')
        eq(#talked, 1, 'talkPrivate calls')
        eq(talked[1][1], MessageModes.NpcTo, 'mode')
        eq(talked[1][3], 'job', 'text')
        eq(lines(), count + 1, 'own line in the dialog')
        eq(console.getTab('NPCs'), nil, 'NPCs tab opened by sending')
    end)
    test('text hotkey goes to the NPC while the dialog is open', function()
        console.sendHotkeyText('trade')
        eq(#talked, 2, 'talkPrivate calls')
        eq(talked[2][3], 'trade', 'text')
    end)
    test('text hotkey without auto send fills the dialog entry line', function()
        eq(console.setHotkeyText('deposit all'), true, 'handled')
        eq(C:findWidget('.inputConsole'):getText(), 'deposit all', 'entry line')
    end)
    test('with the dialog closed hotkeys use the console', function()
        parse(CLOSE_WINDOW)
        eq(console.setHotkeyText('hello'), false, 'handled by the dialog')
        console.sendHotkeyText('hello')
        eq(#talked, 2, 'sent to the NPC')
    end)
    g_game.talkPrivate = saved.talkPrivate
end)

-- Step 4 of docs/funcionalidades/janela-npc/plano.md: layout of the official NpcDialog.qml
local function frameRect() return C:findWidget('#dialogFrame'):getRect() end
local function rel(id)
    local f, r = frameRect(), C:findWidget('#' .. id):getRect()
    return { x = r.x - f.x, y = r.y - f.y, w = r.width, h = r.height }
end
local function box(id, x, y, w, h)
    local r = rel(id)
    eq(string.format('%d,%d %dx%d', r.x, r.y, r.w, r.h), string.format('%d,%d %dx%d', x, y, w, h), id)
end

step(function()
    g_settings.remove('npcDialog')
    parse(talkPartners({ 0x40000001 }, BUTTONS))
    modules.game_npctrade.onNpcTalk('Quentin', 0, MessageModes.NpcFrom, 'Hello, {Tester}! Do you want to {trade}?')
end)

step(function()
    test('official size without the trade: frame 398 x 395, outfit 17px above', function()
        local f = frameRect()
        eq(f.width .. 'x' .. f.height, '398x395', 'frame')
        eq(ui():getHeight(), 412, 'root with the outfit overflow')
        eq(f.y - ui():getY(), 17, 'frame below the outfit')
    end)
    test('podium, outfit and flag stick out of the frame like the QML', function()
        box('creatureOutfit', 1, -17, 64, 64)
        box('podium', 12, -5, 65, 67)
        -- one short name: the whole flag image (186 px), like the official print with "Quentin"
        box('captionFlag', 0, -7, 186, 27)
        box('titleSlot', 87, 1, 87, 15)
    end)
    test('chat frame, keyword row and entry line in the official places', function()
        box('chatSlot', 16, 29, 366, 289)
        box('consoleBuffer', 16, 29, 366, 289)
        box('panelBotons', 16, 323, 366, 35)
        box('chatInput', 16, 363, 300, 16)
        box('chatModeButton', 318, 363, 64, 16)
    end)
    test('keyword buttons are 35 x 35 with 5px between them', function()
        local row = C:findWidget('#panelBotons')
        local a, b = row:getChildByIndex(1):getRect(), row:getChildByIndex(2):getRect()
        eq(a.width .. 'x' .. a.height, '35x35', 'size')
        eq(b.x - (a.x + a.width), 5, 'spacing')
    end)
    test('exit button at the frame corner, resizer at the bottom right', function()
        box('closeButton', 383, 3, 12, 12)
        box('resizer', 382, 379, 13, 13)
        eq(C:findWidget('#contextMenuButton'):isVisible(), false, 'trade menu button without the trade')
    end)
    test('entry line: purple blue, 255 characters, placeholder', function()
        local input = C:findWidget('#chatInput')
        local c = input:getColor()
        local hex = type(c) == 'table' and string.format('#%02x%02x%02x', c.r, c.g, c.b) or tostring(c):lower():sub(1, 7)
        eq(hex, '#9f9ffe', 'colour')
        eq(input:getMaxLength(), 255, 'max length')
    end)
    test('chat button follows the console (Chat On, Chat On*, Chat Off)', function()
        local button = C:findWidget('#chatModeButton')
        eq(button:getTooltip(), tr('Enable/disable chat'), 'tooltip')
        eq(button:getText(), modules.game_console.consoleToggleChat:getText(), 'same text as the console')
    end)
    test('right click on a dialog line opens the chat menu for an NPC', function()
        local console = modules.game_console
        local got
        local original = console.processMessageMenu
        console.processMessageMenu = function(pos, button, name, text, label, tab) got = { name, text, tab } end
        local label = line(2)
        local ok, err = pcall(label.onMouseRelease, label, { x = 1, y = 1 }, MouseRightButton)
        console.processMessageMenu = original
        assert(ok, err)
        assert(got, 'menu not opened')
        eq(got[1], 'Quentin', 'name')
        has(got[2], 'Do you want to trade?', 'message')
        eq(got[3].npcChat, true, 'NPC menu (no player actions)')
        eq(got[3].tabPanel:getChildById('consoleBuffer'), C:findWidget('#consoleBuffer'), 'buffer')
    end)
    test('select all copies the dialog text', function()
        local buffer = C:findWidget('#consoleBuffer')
        modules.game_console.selectAll(buffer)
        has(buffer.selectionText, tr('Talking to %s', 'Quentin'), 'header')
        has(buffer.selectionText, 'Hello, Tester!', 'answer')
        modules.game_console.clearSelection(buffer)
    end)
    g_app.doScreenshot('wtest_npc3.png')
    if not modules.game_console.isChatEnabled() then
        modules.game_console.toggleChat()
    end
end)

step(function()
    test('chat on from the console enables and focuses the dialog entry line', function()
        local input = C:findWidget('#chatInput')
        eq(input:isEnabled(), true, 'enabled')
        eq(input:isFocused(), true, 'focused')
        eq(C:findWidget('#chatModeButton'):getText(), modules.game_console.consoleToggleChat:getText(), 'button text')
    end)
    test('Shift+Up / Shift+Down walk the entry history (the main chat history, client.exe)', function()
        local console = modules.game_console
        local savedHistory = console.messageHistory
        console.messageHistory = {}
        local input = C:findWidget('#chatInput')
        C:addInputHistory('hi')
        C:addInputHistory('')
        C:addInputHistory('hi')
        C:addInputHistory('trade')
        eq(table.concat(console.messageHistory, ','), 'hi,trade', 'shared with the console; empty and repeat skipped')
        C:addInputHistory('trade')
        input:setText('draft')
        C:navigateInputHistory(1)
        eq(input:getText(), 'trade', 'older 1')
        C:navigateInputHistory(1)
        eq(input:getText(), 'hi', 'older 2')
        C:navigateInputHistory(1)
        eq(input:getText(), 'hi', 'oldest stays')
        C:navigateInputHistory(-1)
        eq(input:getText(), 'trade', 'newer')
        C:navigateInputHistory(-1)
        eq(input:getText(), '', 'newest is empty')
        input:setText('draft')
        C:navigateInputHistory(-1)
        C:navigateInputHistory(1)
        eq(input:getText(), 'draft', 'typed text kept by the newer key')
        input:clearText()
        console.messageHistory = savedHistory
    end)
    test('opacity 0.9 without focus, 1.0 with focus', function()
        ui():getParent():focusChild(nil, ActiveFocusReason)
        eq(math.floor(ui():getOpacity() * 100 + 0.5), 90, 'unfocused (percent)')
        ui():focus()
        eq(ui():getOpacity(), 1, 'focused')
    end)
    C.isTradeOpen = true
    C:updateDialogGeometry()
    C:updateFlagWidth()
end)

step(function()
    test('the trade widens the dialog to 600 and keeps the chat width', function()
        eq(frameRect().width, 600, 'frame')
        box('chatSlot', 16, 29, 366, 289)
        box('tradeSeparator', 392, 29, 2, 350)
        box('tradePanel', 404, 29, 180, 350)
        box('closeButton', 585, 3, 12, 12)
        box('contextMenuButton', 569, 3, 12, 12)
    end)
    g_app.doScreenshot('wtest_npc4.png')
    C:closeTradePanel()
end)

step(function()
    test('resize keeps the minimum size', function()
        C:resizeDialog(100, 100)
        eq(C.baseWidth, C.MIN_CONSOLE_WIDTH, 'min width')
        eq(C.rootHeight, C.MIN_DIALOG_HEIGHT, 'min height')
    end)
    test('position and size are remembered', function()
        C:resizeDialog(450, 400)
        ui():breakAnchors()
        ui():setPosition({ x = 100, y = 120 })
        C:onDialogDropped() -- what the drop of a drag does
        parse(CLOSE_WINDOW)
        local node = g_settings.getNode('npcDialog')
        eq(node and node.width, 450, 'saved width')
        parse(talkPartners({ 0x40000001 }, BUTTONS))
        eq(C.baseWidth, 450, 'width back')
        eq(C.contentHeight, 400, 'height back')
    end)
end)

step(function()
    test('the window comes back where it was left', function()
        eq(ui():getX() .. ',' .. ui():getY(), '100,120', 'position back')
    end)
    test('resized dialog lays out its parts', function()
        eq(frameRect().width .. 'x' .. frameRect().height, '450x445', 'frame')
        box('chatSlot', 16, 29, 418, 339)
        box('chatModeButton', 370, 413, 64, 16)
    end)
    g_app.doScreenshot('wtest_npc5.png')
end)

-- In game the HTML engine can apply placement="center" after the saved position was set (its task
-- queue is longer there): the window must go back to where the player left it, and the centre must
-- never be saved over it.
step(function()
    ui():setPlacement('center') -- what the late HTML task does
end)

step(function()
    test('a late HTML re-centre does not move the window away from its place', function()
        eq(ui():getX() .. ',' .. ui():getY(), '100,120', 'position kept')
        parse(CLOSE_WINDOW)
        local node = g_settings.getNode('npcDialog') or {}
        eq(node.x .. ',' .. node.y, '100,120', 'saved position is not the centre')
    end)
    parse(talkPartners({ 0x40000001 }, BUTTONS))
end)

step(function()
    test('dragging by the header moves and saves the window', function()
        local handle = C:findWidget('#dragHandle')
        local start = { x = handle:getX() + 200, y = handle:getY() + 5 }
        handle:onDragEnter(start)
        handle:onDragMove({ x = start.x + 40, y = start.y + 30 }, { x = 40, y = 30 })
        handle:onDragLeave(nil, { x = start.x + 40, y = start.y + 30 })
        eq(ui():getX() .. ',' .. ui():getY(), '140,150', 'moved')
        local node = g_settings.getNode('npcDialog') or {}
        eq(node.x .. ',' .. node.y, '140,150', 'saved on drop')
    end)
    ui():setPlacement('center')
end)

step(function()
    test('the dragged place survives a late re-centre too', function()
        eq(ui():getX() .. ',' .. ui():getY(), '140,150', 'position kept')
    end)
    test('the flag and its title drag the window', function()
        local flag = C:findWidget('#captionFlag')
        local title = C:findWidget('#talkPartnerNames')
        -- a press on the title text and on the flag's right tip both start on the flag (its left part is
        -- under the NPC portrait, which does not drag, as in NpcDialog.qml)
        local points = {
            { x = title:getX() + 5, y = title:getY() + 7 },
            { x = flag:getX() + flag:getWidth() - 6, y = flag:getY() + 10 },
        }
        for i, pt in ipairs(points) do
            local hit = rootWidget:recursiveGetChildByPos(pt, false)
            eq(hit and hit:getId() or 'nil', 'captionFlag', 'widget under point ' .. i)
            eq(tostring(hit and hit:isDraggable()), 'true', 'draggable at point ' .. i)
        end
        local start = points[1]
        flag:onDragEnter(start)
        flag:onDragMove({ x = start.x + 20, y = start.y + 20 }, { x = 20, y = 20 })
        flag:onDragLeave(nil, { x = start.x + 20, y = start.y + 20 })
        eq(ui():getX() .. ',' .. ui():getY(), '160,170', 'moved')
        local node = g_settings.getNode('npcDialog') or {}
        eq(node.x .. ',' .. node.y, '160,170', 'saved on drop')
    end)
end)

step(function()
    parse(CLOSE_WINDOW)
    if saved.npcDialogSettings then
        g_settings.setNode('npcDialog', saved.npcDialogSettings)
    else
        g_settings.remove('npcDialog')
    end
end)

-- Step 5 of docs/funcionalidades/janela-npc/plano.md: the trade addon (NpcTrade.qml)
local POTION, ROPE = 268, 3003
-- runs fn with the client in English (the official prints are English), then restores the locale
local function inEnglish(fn)
    local locales = modules.client_locales
    local previous = locales.getCurrentLocale() and locales.getCurrentLocale().name
    locales.setLocale('en')
    local ok, err = pcall(fn)
    if previous then
        locales.setLocale(previous)
    end
    if not ok then
        error(err, 0)
    end
end

local function focusChain(widget)
    while widget and widget ~= rootWidget do
        widget:focus()
        widget = widget:getParent()
    end
end
local function tradeRel(id)
    local p, r = C:findWidget('#tradePanel'):getRect(), C:findWidget('#' .. id):getRect()
    return string.format('%d,%d %dx%d', r.x - p.x, r.y - p.y, r.width, r.height)
end
local function menuTexts(menu)
    local texts = {}
    for _, child in ipairs(menu:getChildren()) do
        local text = child.getText and child:getText() or ''
        if text ~= '' then texts[#texts + 1] = text end
    end
    return table.concat(texts, '|')
end
local function goods()
    return {
        { Item.create(POTION), 'mana potion', 1800, 50, 0 },
        { Item.create(ROPE), 'rope', 1800, 50, 8 },
        { Item.create(3457), 'shovel', 3500, 50, 8 },
    }
end
local function findGood(list, name)
    for _, item in ipairs(list) do if item.name == name then return item end end
end

step(function()
    saved.npcTradeSettings = g_settings.getNode('npcTrade')
    g_settings.setNode('npcTrade', { ignoreCapacity = true, showSearchField = false })
    saved.buyItem, saved.sellItem = g_game.buyItem, g_game.sellItem
    saved.trades = {}
    g_game.buyItem = function(item, amount) saved.trades[#saved.trades + 1] = { 'buy', item:getId(), amount } end
    g_game.sellItem = function(item, amount) saved.trades[#saved.trades + 1] = { 'sell', item:getId(), amount } end
    parse(talkPartners({ 0x40000001 }, BUTTONS))
    C:onOpenNpcTrade(goods())
    C:onPlayerGoods(5000, { { Item.create(ROPE), 3 } })
end)

step(function()
    test('trade opens at 600 in Buy mode, nothing selected', function()
        eq(frameRect().width, 600, 'frame')
        eq(C.isTradeOpen, true, 'open')
        eq(C.tradeMode, C.BUY, 'mode')
        eq(C:findWidget('#tabBuy'):isOn(), false, 'no pressed look (official print)')
        eq(C.selectedItem, nil, 'no selection (official print)')
        eq(C:findWidget('#amountInput'):getText(), '', 'Amount empty')
        eq(C:findWidget('#tradePriceValue'):getText(), '0', 'Price 0')
        eq(C:findWidget('#tabBuy'):getTooltip(), tr('You are currently buying items from the NPC'), 'Buy tooltip')
        eq(C:findWidget('#tabSell'):getTooltip(), tr('Sell items to the NPC'), 'Sell tooltip')
    end)
    test('trade parts in the NpcTrade.qml places', function()
        eq(tradeRel('tradeTop'), '2,0 176x34', 'top')
        eq(tradeRel('tradeCurrencyIcon'), '99,0 34x34', 'coin (176 - 43 - 2 - 34)')
        eq(tradeRel('tabBuy'), '135,0 43x16', 'Buy (buttonWidthDefault 43)')
        eq(tradeRel('tabSell'), '135,18 43x16', 'Sell')
        eq(tradeRel('tradeListSlot'), '0,39 180x247', 'list')
        eq(tradeRel('tradeBottom'), '2,291 176x59', 'bottom (Buy ends with the chat entry)')
        eq(tradeRel('tradePreview'), '144,291 34x34', 'selected item')
        eq(tradeRel('toggleButton'), '135,330 43x20', 'ok button 43x20')
        eq(tradeRel('tradeListScroll'), '0,39 180x247', 'list frame fills the slot (official print)')
        local first = C:findWidget('#tradeListScroll'):getChildByIndex(1)
        eq(first:getY() - C:findWidget('#tradeListScroll'):getY(), 2, 'first row 1 px below the border')
        -- 56 px in on the official print; a longer translation of "Amount:" pushes the field right
        local extra = math.max(0, C:measureTextWidth(tr('Amount:'), 'Verdana Bold-11px') - C:measureTextWidth('Amount:', 'Verdana Bold-11px'))
        eq(C:findWidget('#amountInput'):getX() - C:findWidget('#tradeBottom'):getX(), 56 + extra, 'Amount field after the text')
        eq(C:findWidget('#amountInput'):getWidth(), 71 - extra, 'Amount field fills the row')
        inEnglish(function()
            eq(C:getAmountFieldWidth(), 71, 'English: 71 wide, 56 px in (official print)')
        end)
        local text = C:findWidget('#tradePriceValue')
        eq(text:getFont(), 'Verdana Bold-11px', 'trade text font')
        eq(text:getColor().r, 192, 'trade text #C0C0C0')
        eq(C:findWidget('#tradeSearchSlot'):isVisible(), false, 'search hidden (setting off)')
        eq(C:findWidget('#tradeCurrencyIcon'):getImageSource():find('containerslot', 1, true) ~= nil, true, 'coin slot image')
        local row = C:findWidget('#tradeListScroll'):getChildByIndex(1)
        eq(row:getChildByIndex(1):getWidth(), 34, 'good slot 34')
    end)
    test('rows are 35 high with "Price %1, %2 oz"', function()
        local list = C:findWidget('#tradeListScroll')
        local row = list:getChildByIndex(1)
        eq(row:getHeight(), 35, 'row height')
        eq(row:getChildByIndex(2):getChildById('nameLabel'):getText(), 'mana potion', 'sorted by name')
        local info = row:getChildByIndex(2):getChildById('infoLabel'):getText()
        eq(info, C:elideText(C:formatPriceAndWeight({ price = 50, weight = 18 })), 'price and weight, elided')
        eq(info:sub(-3), '...', 'elided like the official print')
    end)
    test('coin shows a pile without count; Gold label and Cash/Bank tooltip', function()
        local coin = C:findWidget('#tradeCurrencyIcon')
        eq(coin:getItemId(), 3031, 'gold coin')
        eq(coin:getItemCount(), 250, 'pile of 250')
        eq(C:findWidget('#tradeBalanceLabel'):getText(), tr('Gold:'), 'label')
        eq(C:findWidget('#playerMoneyDisplay'):getText(), '5,000', 'balance with separator')
        has(C:findWidget('#playerMoneyDisplay'):getTooltip(), tr('Cash: %s\nBank: %s', '0', '0'):sub(1, 4), 'tooltip')
    end)
    test('search field on by default (official print), numbers with separators, texts elided at 113 px', function()
        eq(C.DEFAULT_SHOW_SEARCH_FIELD, true, 'default')
        eq(C:formatPriceAndWeight({ price = 12345, weight = 1234.5 }), tr('Price %s, %s oz', '12,345', '1,234.50'), 'price and weight')
        local long = C:elideText('Price 10, 18000.00 oz and more text')
        eq(long:sub(-3), '...', 'elided')
        local label = g_ui.createWidget('UILabel')
        label:setFont('Verdana Bold-11px')
        label:setText(long)
        assert(label:getTextSize().width <= 110, 'fits 110 px')
        label:destroy()
        eq(C:elideText('rope'), 'rope', 'short text kept')
        inEnglish(function()
            eq(C:elideText(tr('Price %s, %s oz', '10', '18.00')), 'Price 10, 18.00 ...', 'official print: Price 10, 18.00 ...')
            eq(C:elideText(tr('Price %s, %s oz', '5', '0.50')), 'Price 5, 0.50 oz', 'official print: Price 5, 0.50 oz kept')
        end)
    end)
    test('conversation texts translated (Portuguese locale file)', function()
        local pt = modules.client_locales.getInstalledLocales()['pt']
        eq(pt.translation['Talking to %s'], 'Falando com %s', 'Talking to')
        eq(pt.translation['and'], 'e', 'and')
        eq(pt.translation['others'], 'outros', 'others')
        assert(pt.translation['Some NPC'] and pt.translation['Enable/disable chat'] and pt.translation['Type here to chat'], 'others')
        inEnglish(function()
            eq(tr('Talking to %s', 'Quentin and Sam'), 'Talking to Quentin and Sam', 'English stays official')
        end)
    end)
    test('trade texts translated (Portuguese locale file)', function()
        local pt = modules.client_locales.getInstalledLocales()['pt']
        assert(pt, 'pt locale installed')
        for _, key in ipairs({ 'Currency:', 'Amount:', 'Price:', 'Stock:', 'Price %s', 'Price %s, %s oz', 'Type to search',
            'Buy items from the NPC', 'Sell items to the NPC', 'You are currently buying items from the NPC',
            'You are currently selling items to the NPC', 'Please select an item you want to buy',
            'Please select an item you want to sell', 'Buy %dx %s for %s %s', 'Sell %dx %s for %s %s',
            'Cash: %s\nBank: %s', 'Click here to configure the NPC trade.', 'Sort by name', 'Sort by price',
            'Sort by weight', 'Sort by amount', 'Ignore capacity', 'Buy in shopping bags', 'Sell equipped',
            'Show search field', 'Do not show a warning when trading large amounts', 'Look', 'Inspect',
            'You are about to %s %d items.\nDo you really want to proceed?', 'buy', 'sell', 'Buy', 'Sell', 'Warning', 'Do not show this dialog again!' }) do
            assert(pt.translation[key], 'missing pt: ' .. key)
            local _, inKey = key:gsub('%%', '')
            local _, inText = pt.translation[key]:gsub('%%', '')
            eq(inText, inKey, 'same placeholders: ' .. key)
        end
        eq(pt.translation['Cash: %s\nBank: %s']:find('\n', 1, true) ~= nil, true, 'line break kept')
    end)
    test('trade menu has the official texts', function()
        local menu = C:onOptionsClick()
        local texts = menuTexts(menu)
        menu:destroy()
        local expected = {}
        for _, text in ipairs({ 'Sort by name', 'Sort by price', 'Sort by weight', 'Buy in shopping bags',
            'Ignore capacity', 'Show search field', 'Do not show a warning when trading large amounts' }) do
            expected[#expected + 1] = tr(text)
        end
        eq(texts, table.concat(expected, '|'), 'buy menu')
    end)
    test('good without weight shows only the price (npc_trade_item_price)', function()
        eq(C:formatPriceAndWeight({ price = 1000, weight = 0 }), tr('Price %s', '1,000'), 'no weight')
        eq(C:formatPriceAndWeight({ price = 50, weight = 18 }), tr('Price %s, %s oz', '50', '18.00'), 'with weight')
    end)
    test('right click on a good: Look, Inspect, then the trade options', function()
        local menu = C:openGoodsMenu(findGood(C.buyItems, 'rope'), { x = 10, y = 10 })
        local texts = menuTexts(menu)
        menu:destroy()
        has(texts, tr('Look') .. '|' .. tr('Inspect') .. '|' .. tr('Sort by name'), 'goods menu')
    end)
    test('Inspect only for a good with the take flag (client.exe AppearanceFlags field 18)', function()
        local ground = Item.create(4526)
        assert(not ground:isPickupable(), 'item 4526 should not be pickupable')
        local menu = C:openGoodsMenu({ ptr = ground, name = 'grass', price = 1, weight = 0 }, { x = 10, y = 10 })
        local texts = menuTexts(menu)
        menu:destroy()
        has(texts, tr('Look') .. '|' .. tr('Sort by name'), 'Look, then the trade options')
        eq(texts:find(tr('Inspect'), 1, true), nil, 'no Inspect')
    end)
    test('maximum per good: 10000 stackable, 100 other, limited by money', function()
        local potion, rope = findGood(C.buyItems, 'mana potion'), findGood(C.buyItems, 'rope')
        assert(potion.ptr:isStackable(), 'mana potion should be stackable')
        eq(C:getMaxTradeAmount(potion), 100, 'potion with 5000 gold')
        C.playerMoney = 1000000
        eq(C:getMaxTradeAmount(potion), 10000, 'potion cap')
        eq(C:getMaxTradeAmount(rope), 100, 'rope cap')
        C.playerMoney = 20
        eq(C:getMaxTradeAmount(rope), 0, 'cannot afford')
        eq(C:canTradeItem(rope), false, 'grey')
        C.playerMoney = 5000
    end)
    test('non linear slider: the TibiaSliderNonLinear of client.exe', function()
        eq(C:sliderValueAt(10, 30), 11, 'linear mode: 1 + 10/30 * 29, rounded')
        eq(C:sliderValueAt(0, 10000), 1, 'start is the minimum')
        eq(C:sliderValueAt(2500, 10000), 26, 'first half linear from 1 to 50')
        eq(C:sliderValueAt(5000, 10000), 50, 'middle is 50')
        eq(C:sliderValueAt(7500, 10000), 1000, 'three quarters: 10% of the maximum')
        eq(C:sliderValueAt(10000, 10000), 10000, 'end is the maximum')
        eq(C:sliderValueAt(75, 100) % 5, 0, 'step 5 above 50 (linear mode too)')
        eq(C:sliderValueAt(450, 500), 400, 'biLinear: 50 + 450 * 0.8 = 410, step 25')
        local last = 0
        for pos = 0, 10000, 50 do
            local v = C:sliderValueAt(pos, 10000)
            assert(v >= last, 'not monotonic at ' .. pos)
            last = v
        end
        eq(C:sliderValueAt(C:sliderPositionOf(1000, 10000), 10000), 1000, 'round trip')
        eq(C:sliderArrowValue(50, true), 55, 'arrow up from 50: step 5')
        eq(C:sliderArrowValue(100, false), 95, 'arrow down from 100: step 5')
        eq(C:sliderArrowValue(105, false), 100, 'arrow down into a lower range stops at its threshold')
        eq(C:sliderArrowValue(37, true, true), 47, 'Shift: 10')
        eq(C:sliderArrowValue(137, false, false, true), 37, 'Ctrl: 100')
    end)
    test('typed amount is kept and the OK tooltip follows it', function()
        C:selectTradeItem(findGood(C.buyItems, 'mana potion'))
        C:updateAmount(37)
        eq(C.amount, 37, 'amount')
        eq(C.totalPrice, 1850, 'price')
        eq(C:findWidget('#toggleButton'):getText(), tr('Buy'), 'button text')
        eq(C:getOkTooltip(), tr('Buy %dx %s for %s %s', 37, 'mana potion', '1,850', tr('gold')), 'tooltip')
        C:updateAmount(500)
        eq(C.amount, 100, 'clamped to the maximum')
    end)
    test('Buy is disabled for 100 ms after a click', function()
        C:updateAmount(2)
        C:executeTrade()
        C:executeTrade()
        eq(#saved.trades, 1, 'second click ignored')
        eq(C:findWidget('#toggleButton'):isEnabled(), false, 'disabled')
    end)
end)

step(function()
    test('button enabled again after the delay', function()
        eq(C:findWidget('#toggleButton'):isEnabled(), true, 'enabled')
        eq(saved.trades[1][3], 2, 'amount sent')
    end)
    test('more than 100 asks first', function()
        C.playerMoney = 1000000
        C:selectTradeItem(findGood(C.buyItems, 'mana potion'))
        C:updateAmount(150)
        C:executeTrade()
        eq(#saved.trades, 1, 'not sent before the answer')
        local box = C.largeTradeBox
        assert(box, 'no warning')
        eq(box:getText(), tr('Warning'), 'caption')
        eq(box:getWidth(), 400, 'width')
        eq(box:getChildById('message'):getText(), tr('You are about to %s %d items.\nDo you really want to proceed?', tr('buy'), 150), 'text')
        local check = box:recursiveGetChildById('dontShowAgain')
        eq(check:getText(), tr('Do not show this dialog again!'), 'checkbox text')
        eq(check:isChecked(), false, 'checkbox off')
        eq(box:getChildById('yesButton'):getText(), tr('Yes'), 'yes')
        eq(box:getChildById('noButton'):getText(), tr('No'), 'no')
        box:getChildById('noButton'):onClick()
        eq(C.largeTradeBox, nil, 'No closes')
        eq(#saved.trades, 1, 'No sends nothing')
        C.okButtonLocked = false
        C:executeTrade()
        box = C.largeTradeBox
        box:recursiveGetChildById('dontShowAgain'):setChecked(true)
        box:getChildById('yesButton'):onClick()
        eq(C.largeTradeBox, nil, 'Yes closes')
        eq(#saved.trades, 2, 'Yes sends')
        eq(saved.trades[2][3], 150, 'amount')
        eq(C.noLargeTradeWarning, true, 'checkbox turns the warning off')
        eq(g_settings.getNode('npcTrade').noLargeTradeWarning, true, 'saved like the menu option')
        C.okButtonLocked = false
        C:executeTrade()
        eq(C.largeTradeBox, nil, 'no warning any more')
        eq(#saved.trades, 3, 'sent without the warning')
        C.noLargeTradeWarning = false
        C:saveTradeSettings()
        C.okButtonLocked = false
        C:executeTrade()
    end)
end)

step(function()
    test('large trade warning drawn over the dialog', function()
        assert(C.largeTradeBox and C.largeTradeBox:isVisible(), 'warning shown')
    end)
    g_app.doScreenshot('wtest_npc_largetrade.png')
end)

step(function()
    C:closeLargeTradeWarning()
    C.playerMoney = 5000
    C.okButtonLocked = false
    test('Sell: tooltips, carried amount, Sell equipped in the menu', function()
        C:onTradeTabClick(C.SELL)
        eq(C.selectedItem, nil, 'nothing selected after the switch')
        local rope = findGood(C.sellItems, 'rope')
        eq(C:getMaxTradeAmount(rope), 3, 'carried ropes')
        eq(C:getMaxTradeAmount(findGood(C.sellItems, 'shovel')), 0, 'no shovel')
        C:selectTradeItem(rope)
        eq(C.amount, 3, 'sell starts at the carried amount')
        local menu = C:onOptionsClick()
        local texts = menuTexts(menu)
        menu:destroy()
        eq(texts, table.concat({ tr('Sort by name'), tr('Sort by price'), tr('Sort by amount'), tr('Sell equipped'),
            tr('Show search field'), tr('Do not show a warning when trading large amounts') }, '|'), 'sell menu')
        eq(C:getSortBy(), 'amount', 'sell sorts by amount by default')
        C:setSortBy('price')
        eq(C.sortBySell, 'price', 'sell sort changed')
        eq(C.sortByBuy, 'name', 'buy sort kept')
        eq(g_settings.getNode('npcTrade').sortBySell, 'price', 'sell sort saved')
        C:setSortBy('amount')
        eq(C:getOkTooltip(), tr('Sell %dx %s for %s %s', 3, 'rope', '24', tr('gold')), 'ok tooltip')
    end)
    test('Show search field makes room above the amount', function()
        C:toggleShowSearchField()
        eq(C.tradeListHeight, 225, 'list shorter (search 20 + 2)')
        eq(g_settings.getNode('npcTrade').showSearchField, true, 'saved')
    end)
end)

step(function()
    test('Sell tooltip follows the mode', function()
        eq(C:findWidget('#tabSell'):getTooltip(), tr('You are currently selling items to the NPC'), 'tooltip')
        eq(C:findWidget('#tabBuy'):getTooltip(), tr('Buy items from the NPC'), 'Buy tooltip')
    end)
    test('the selected good is highlighted (#585858)', function()
        local list = C:findWidget('#tradeListScroll')
        local row
        for i = 1, list:getChildCount() do
            if C:getRowItem(list:getChildByIndex(i)) == C.selectedItem then row = list:getChildByIndex(i) end
        end
        assert(row, 'selected row')
        local c = row:getBackgroundColor()
        local hex = type(c) == 'table' and string.format('#%02x%02x%02x', c.r, c.g, c.b) or tostring(c):lower():sub(1, 7)
        eq(hex, '#585858', 'background')
    end)
    test('search field placed under the list', function()
        eq(C:findWidget('#tradeSearchSlot'):isVisible(), true, 'visible')
        eq(tradeRel('tradeSearchSlot'), '2,269 176x20', 'search 176x20 like the print')
        eq(tradeRel('tradeSearchClear'), '159,270 18x18', 'clear button inside the frame')
        eq(tradeRel('tradeBottom'), '2,291 176x59', 'bottom stays at the end')
    end)
    g_app.doScreenshot('wtest_npc6.png')
    test('no white frame while the trade has no focus', function()
        eq(C:findWidget('#tradeFocusFrame'):isVisible(), false, 'hidden')
    end)
    -- a mouse press focuses the widget and every parent (UIWidget::recursiveFocus)
    focusChain(C:findWidget('#tradeSearchInput'))
end)

-- NpcDialog.qml highlightFrame: 2 px white, 5 px outside the trade addon, while the search or the amount
-- field has the focus; ESC in the field gives the focus back to the chat line
local function frameShown()
    local frame = C:findWidget('#tradeFocusFrame')
    return frame:isVisible() and C.tradeHasFocus
end
step(function()
    test('search focus shows the white frame around the trade', function()
        eq(frameShown(), true, 'shown')
        eq(tradeRel('tradeFocusFrame'), '-5,-5 190x' .. (C.contentHeight + 10), 'rect')
        local frame = C:findWidget('#tradeFocusFrame')
        eq(frame:isPhantom(), true, 'phantom')
        local c = frame:getBorderTopColor()
        local hex = type(c) == 'table' and string.format('#%02x%02x%02x', c.r, c.g, c.b) or tostring(c):lower():sub(1, 7)
        eq(hex .. ' ' .. frame:getBorderTopWidth() .. ' ' .. frame:getBorderLeftWidth(), '#ffffff 2 2', 'border')
        -- clicks inside still reach the trade
        local row = C:findWidget('#tradeListScroll'):getChildByIndex(1)
        local r = row:getRect()
        local hit = rootWidget:recursiveGetChildByPos({ x = r.x + 40, y = r.y + 10 }, false)
        eq(hit and hit:getId() ~= 'tradeFocusFrame', true, 'frame does not take the click')
    end)
    g_app.doScreenshot('wtest_npc_focus.png')
    local search = C:findWidget('#tradeSearchInput')
    signalcall(search.onKeyPress, search, KeyEscape, KeyboardNoModifier, false)
end)

step(function()
    test('ESC in the search gives the focus back and hides the frame', function()
        eq(frameShown(), false, 'hidden')
        eq(C:findWidget('.inputConsole'):isActive(), true, 'chat line has the focus')
    end)
    focusChain(C:findWidget('#amountInput'))
end)

step(function()
    test('amount field focus shows it too; the chat line hides it', function()
        eq(frameShown(), true, 'shown by amount')
    end)
    -- a press on a row of the list: inside the trade area (TClickAreaEventFilter keeps the focus)
    focusChain(C:findWidget('#tradeListScroll'):getChildByIndex(1))
end)

step(function()
    test('a click inside the trade area keeps the frame', function()
        eq(frameShown(), true, 'still shown')
    end)
    focusChain(C:findWidget('.inputConsole'))
end)

step(function()
    test('focus on the chat line hides the frame', function()
        eq(frameShown(), false, 'hidden')
    end)
    C:toggleShowSearchField()
    C:onOpenNpcTrade(goods(), 22118, 'tibia coin')
end)

-- NpcTrade.qml okButtonTutorialMarker: green blinking frame 10 px around the Buy/Sell button
local markerOpacity
step(function()
    test('no tutorial marker by default', function()
        eq(C.ui:getChildById('okButtonTutorialMarker'), nil, 'none')
    end)
    C:setOkButtonTutorialMarker(1)
end)

step(function()
    test('tutorial marker: 2 px green frame 10 px around the button', function()
        local marker = C.ui:getChildById('okButtonTutorialMarker')
        eq(marker ~= nil, true, 'created')
        local b, r = C:findWidget('#toggleButton'):getRect(), marker:getRect()
        eq(string.format('%d,%d %dx%d', r.x - b.x, r.y - b.y, r.width, r.height),
            string.format('-10,-10 %dx%d', b.width + 20, b.height + 20), 'rect')
        local c = marker:getBorderTopColor()
        local hex = type(c) == 'table' and string.format('#%02x%02x%02x', c.r, c.g, c.b) or tostring(c):lower():sub(1, 7)
        eq(hex .. ' ' .. marker:getBorderTopWidth(), '#00ff00 2', 'border')
        eq(marker:isPhantom(), true, 'phantom')
        local hit = rootWidget:recursiveGetChildByPos({ x = b.x + 5, y = b.y + 5 }, false)
        eq(hit and hit:getId(), 'toggleButton', 'the button keeps its click')
        markerOpacity = marker:getOpacity()
    end)
    g_app.doScreenshot('wtest_npc_tutorial.png')
end)

step(function()
    test('tutorial marker blinks and goes away with 0', function()
        local marker = C.ui:getChildById('okButtonTutorialMarker')
        eq(marker:getOpacity() ~= markerOpacity, true, 'opacity changes')
        local button = C:findWidget('#toggleButton')
        local handlers = button.onGeometryChange
        C:setOkButtonTutorialMarker(2) -- another id keeps the same marker and does not pile up handlers
        eq(C.ui:getChildById('okButtonTutorialMarker'), marker, 'same marker')
        eq(type(button.onGeometryChange), type(handlers), 'one handler')
        C:setOkButtonTutorialMarker(0)
        eq(C.ui:getChildById('okButtonTutorialMarker'), nil, 'removed')
        eq(marker.blinkEvent, nil, 'blink stopped')
        eq(marker.target, nil, 'target released')
    end)
end)

step(function()
    -- NpcTrade.qml: the currency renderer is animated: true. The item draws its phases with the
    -- durations of the appearance; the gold coin has a single phase in 15.40 (still), the tibia coin 12
    test('currency icon animates when the coin has phases', function()
        local icon = C:findWidget('#tradeCurrencyIcon')
        local item = icon:getItem()
        eq(item:getId(), 22118, 'tibia coin')
        eq(item:canAnimate(), true, 'animate')
        eq(g_things.getThingType(22118, ThingCategoryItem):getAnimationPhases(), 12, 'tibia coin phases')
        eq(g_things.getThingType(3031, ThingCategoryItem):getAnimationPhases(), 1, 'gold coin is still')
    end)
    test('other currency shows Stock:', function()
        local label = C:findWidget('#tradeBalanceLabel')
        eq(label:getWidth() >= label:getTextSize().width, true, 'label fits its text (no wrap)')
        eq(C:findWidget('#tradeBalanceLabel'):getText(), tr('Stock:'), 'label')
        eq(C:findWidget('#playerMoneyDisplay'):getTooltip(), '', 'no Cash/Bank tooltip')
        eq(C:findWidget('#tradeCurrencyName'):getText(), 'tibia coin', 'name')
    end)
    g_game.buyItem, g_game.sellItem = saved.buyItem, saved.sellItem
    parse(CLOSE_WINDOW)
    if saved.npcTradeSettings then
        g_settings.setNode('npcTrade', saved.npcTradeSettings)
    else
        g_settings.remove('npcTrade')
    end
end)

-- same scene as the official print: one NPC, label / letter / parcel, 195,256 gold, search on
step(function()
    saved.npcTradeSettings2 = g_settings.getNode('npcTrade')
    g_settings.remove('npcTrade')
    parse(talkPartners({ 0x40000001 }, BUTTONS))
    modules.game_npctrade.onNpcTalk('Quentin', 0, MessageModes.NpcFrom,
        'Hello. How may I help you Roxzin Tenebroso? Ask me for a {trade} if you want to buy something. I can also explain the {mail} system.')
    C:onOpenNpcTrade({
        { Item.create(3507), 'label', 10, 1, 0 },
        { Item.create(3505), 'letter', 50, 5, 0 },
        { Item.create(3503), 'parcel', 1800, 10, 0 },
    })
    C:onPlayerGoods(195256, {})
end)

step(function()
    test('official scene: search visible, nothing selected, elided parcel text', function()
        eq(C:findWidget('#tradeSearchSlot'):isVisible(), true, 'search visible by default')
        eq(C.selectedItem, nil, 'no selection')
        eq(C:findWidget('#playerMoneyDisplay'):getText(), '195,256', 'gold')
    end)
    test('long NPC line: continuation lines with the hanging indent', function()
        local label = line(lines())
        local shown = label:getDisplayedText()
        assert(shown:find('\n  ', 1, true), 'indent after a wrap break: ' .. shown)
        assert(not label:getText():find('\n', 1, true), 'source text keeps no break')
        has(label:getText(), 'Quentin: Hello. How may I help you', 'source text')
        has(label.coloredData, '[text-event]' .. string.char(1) .. 'mail[/text-event]', 'keyword after the break still a link')
    end)
    g_app.doScreenshot('wtest_npc7.png')
end)

step(function()
    parse(CLOSE_WINDOW)
    if saved.npcTradeSettings2 then
        g_settings.setNode('npcTrade', saved.npcTradeSettings2)
    else
        g_settings.remove('npcTrade')
    end
end)

step(function()
    unstub()
    C:onGameEnd()
    g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
    g_app.exit()
end)

function init()
    local i = 0
    local function nextStep()
        i = i + 1
        if steps[i] then
            local ok, err = pcall(steps[i])
            if not ok then report('step ' .. i, false, err) end
            scheduleEvent(nextStep, 900)
        end
    end
    scheduleEvent(nextStep, 2500)
end
