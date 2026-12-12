-- Report Statement and Report Text offline tests: 0xAA and 0x81 go through the C++ reader and the 0xF2 report is
-- checked byte by byte against the official 15.40 layout.
--   powershell -File tools\run_lua_tests.ps1 -Suite bugreport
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
local function b16(v) return b8(v) .. b8(math.floor(v / 256)) end
local function b32(v) return b16(v % 65536) .. b16(math.floor(v / 65536)) end
local function bstr(s) return b16(#s) .. s end

local function run(finish)
    local bugreport = modules.game_bugreport

    -- 0xAA TALK: u32 statement id, string name, u8 suffix (only with an id), u16 level, u8 mode, [mode data],
    -- string text. Mode 4 is a private message (no extra field), mode 1 is "say" (position)
    local function talk(id, name, mode, text, extra)
        return b8(0xAA) .. b32(id) .. bstr(name) .. (id > 0 and b8(0) or '') .. b16(50) .. b8(mode) .. (extra or '') ..
            bstr(text)
    end
    test('C++ 0xAA: the statement id reaches g_game.onTalk, also on the packet after it', function()
        local talks = {}
        local handlers = { onTalk = function(...) talks[#talks + 1] = { ... } end }
        connect(g_game, handlers)
        local ok, err = pcall(function()
            ProtocolGame.create():parseTestBuffer(talk(70001, 'Bob', 4, 'first') ..
                talk(0, 'Ann', 1, 'second', b16(100) .. b16(200) .. b8(7)) .. talk(70003, 'Cid', 4, 'third'))
        end)
        disconnect(g_game, handlers)
        assert(ok, err)
        eq(#talks, 3, 'talks')
        eq(talks[1][1], 'Bob', 'name'); eq(talks[1][4], 'first', 'text'); eq(talks[1][7], 70001, 'statement id')
        eq(talks[2][4], 'second', 'text 2'); eq(talks[2][7], 0, 'no statement id')
        eq(talks[3][4], 'third', 'text 3'); eq(talks[3][7], 70003, 'statement id 3')
    end)

    local sent = {}
    local protocolOriginal, onlineOriginal = g_game.getProtocolGame, g_game.isOnline
    g_game.getProtocolGame = function() return { send = function(_, out) sent[#sent + 1] = out:getBuffer() end } end
    g_game.isOnline = function() return true end

    local function window()
        for _, child in ipairs(g_ui.getRootWidget():getChildren()) do
            if child:getStyleName() == 'RuleReportWindow' then
                return child
            end
        end
    end
    local function w(id) return window():recursiveGetChildById(id) end

    test('Report Statement opens with the official title and reasons, Next waits for a reason', function()
        bugreport.showStatementReport('Bob', 'buy gold at example', 70001)
        assert(window(), 'window not created')
        eq(window():getText(), tr('Report Statement'))
        local rows = w('reasons'):getChildById('rows'):getChildren()
        eq(#rows, 27, 'reasons')
        eq(rows[1]:getText(), 'insulting')
        eq(rows[11]:getText(), 'advertising a trade for real money')
        eq(w('next'):isEnabled(), false, 'next before choosing')
        rows[11].onClick()
        eq(w('next'):isEnabled(), true, 'next after choosing')
    end)

    test('details: translation and comment are shown, the comment is required', function()
        w('next').onClick()
        eq(w('detailsPage'):isVisible(), true, 'step 2')
        eq(w('translation'):isVisible(), true, 'translation box')
        eq(w('step'):getText(), 'Step 2 of 3:\nAdd details on the statement report.')
        eq(w('next'):isEnabled(), false, 'empty comment')
        w('translation'):getChildById('input'):setText('compre ouro')
        w('comment'):getChildById('input'):setText('seen twice')
        eq(w('next'):isEnabled(), true, 'with comment')
    end)

    test('summary shows the statement', function()
        w('next').onClick()
        eq(w('summaryPage'):isVisible(), true, 'step 3')
        eq(w('statementView'):isVisible(), true, 'statement box')
        eq(w('statementView'):getChildById('input'):getText(), 'buy gold at example')
        eq(w('name'):getText(), 'Bob')
        eq(w('reason'):getText(), 'advertising a trade for real money')
    end)

    test('0xF2 statement: type 1, reason, name, comment, translation, u32 statement id', function()
        w('send').onClick()
        eq(#sent, 1, 'packets')
        local comment = 'seen twice'
        eq(sent[1], b8(0xF2) .. b8(1) .. b8(7) .. bstr('Bob') .. bstr(comment) .. bstr('compre ouro') .. b32(70001))
        eq(window(), nil, 'window closed')
    end)

    test('0xF2 name: type 0 keeps the translation and has no statement id', function()
        sent = {}
        bugreport.resetReportWait()
        bugreport.showNameReport('Bob')
        eq(w('statementView'):isVisible(), false, 'no statement box')
        w('reasons'):getChildById('rows'):getChildren()[1].onClick()
        w('next').onClick()
        w('comment'):getChildById('input'):setText('bad')
        w('next').onClick()
        w('send').onClick()
        eq(sent[1], b8(0xF2) .. b8(0) .. b8(0) .. bstr('Bob') .. bstr('bad') .. bstr(''))
    end)

    test('0xF2 bot: type 2 has neither translation nor statement id', function()
        sent = {}
        bugreport.resetReportWait()
        bugreport.showBotReport('Bob')
        eq(w('translation'):isVisible(), false, 'no translation box')
        w('next').onClick()
        w('comment'):getChildById('input'):setText('runs in circles')
        w('next').onClick()
        w('send').onClick()
        eq(sent[1], b8(0xF2) .. b8(2) .. b8(13) .. bstr('Bob') .. bstr('runs in circles'))
    end)

    test('statement rules in the order of the official client', function()
        bugreport.resetReportWait()
        bugreport.showStatementReport('Bob', 'x', 1)
        local rows = w('reasons'):getChildById('rows'):getChildren()
        eq(rows[12]:getText(), 'religious or political view')
        eq(rows[13]:getText(), 'off-topic public statements in a channel or board')
        eq(rows[25]:getText(), 'violating applicable law')
        eq(rows[26]:getText(), 'violating the Tibia Service Agreement')
        eq(rows[27]:getText(), 'violating a right of a third party')
        bugreport.closeRuleReport()
    end)

    test('after a report the next one waits 10 minutes, as in the official client', function()
        sent = {}
        bugreport.resetReportWait()
        bugreport.showBotReport('Bob')
        w('next').onClick()
        w('comment'):getChildById('input'):setText('again')
        w('next').onClick()
        w('send').onClick()
        eq(#sent, 1, 'first report')
        bugreport.showBotReport('Bob')
        eq(window(), nil, 'second report refused')
        bugreport.showStatementReport('Bob', 'x', 1)
        eq(window(), nil, 'other type refused too')
        bugreport.resetReportWait()
        bugreport.showBotReport('Bob')
        assert(window(), 'opens again after the wait')
        bugreport.closeRuleReport()
    end)

    test('a statement without text opens nothing', function()
        bugreport.showStatementReport('Bob', '', 5)
        eq(window(), nil)
    end)

    -- 0x81 TEXTFORREPORT: u32 id, string text, string name of who wrote it
    test('C++ 0x81: the answer of the server opens Report Text, also with a packet after it', function()
        local talks = {}
        local handlers = { onTalk = function(...) talks[#talks + 1] = { ... } end }
        connect(g_game, handlers)
        bugreport.resetReportWait()
        local ok, err = pcall(function()
            ProtocolGame.create():parseTestBuffer(b8(0x81) .. b32(880042) .. bstr('cheap gold at example') ..
                bstr('Dan') .. talk(70009, 'Eve', 4, 'after'))
        end)
        disconnect(g_game, handlers)
        assert(ok, err)
        eq(#talks, 1, 'packet after 0x81'); eq(talks[1][4], 'after', 'text after 0x81')
        assert(window(), 'window not created')
        eq(window():getText(), tr('Report Text'))
        -- the text report has 22 rules: the ones of a statement without the five of chats
        local rows = w('reasons'):getChildById('rows'):getChildren()
        eq(#rows, 22, 'reasons')
        local expected = { [7] = 'advertising brand, product or service of a third party',
            [10] = 'religious or political view', [11] = 'disclosing personal data of other people',
            [18] = 'stealing other players\' account or personal data', [22] = 'violating a right of a third party' }
        for index, caption in pairs(expected) do
            eq(rows[index]:getText(), caption, 'rule ' .. index)
        end
    end)

    test('0xF2 text: type 4, reason, name of the writer, comment, translation, u32 text id', function()
        sent = {}
        w('reasons'):getChildById('rows'):getChildren()[9].onClick()
        w('next').onClick()
        eq(w('step'):getText(), 'Step 2 of 3:\nAdd details on the text report.')
        w('comment'):getChildById('input'):setText('on a blackboard')
        w('next').onClick()
        eq(w('statementTitle'):getText(), 'Text:')
        eq(w('statementView'):getChildById('input'):getText(), 'cheap gold at example')
        eq(w('name'):getText(), 'Dan')
        eq(w('step'):getText():find('Please verify your Text report', 1, true) ~= nil, true, 'summary text')
        w('send').onClick()
        local comment = 'on a blackboard'
        eq(sent[1], b8(0xF2) .. b8(4) .. b8(7) .. bstr('Dan') .. bstr(comment) .. bstr('') .. b32(880042))
    end)

    test('a text answer without text or writer opens nothing', function()
        bugreport.resetReportWait()
        ProtocolGame.create():parseTestBuffer(b8(0x81) .. b32(1) .. bstr('') .. bstr('Dan'))
        eq(window(), nil, 'empty text')
        ProtocolGame.create():parseTestBuffer(b8(0x81) .. b32(1) .. bstr('abc') .. bstr(''))
        eq(window(), nil, 'no writer')
    end)

    -- Só os itens que existem: pedir um id ausente escreve uma linha de erro por id no log.
    local function itemIds()
        local ids = {}
        for _, t in pairs(g_things.getThingTypes(ThingCategoryItem)) do
            local id = t:getId()
            if id >= 100 then ids[#ids + 1] = id end
        end
        table.sort(ids)
        return ids
    end

    test('the appearances mark the reportable items', function()
        assert(Thing.isReportable, 'binding missing')
        local count = 0
        for _, id in ipairs(itemIds()) do
            local t = g_things.getThingType(id, ThingCategoryItem)
            if t and t:isReportable() then count = count + 1 end
        end
        assert(count > 0, 'no reportable item in the 15.40 appearances')
        g_logger.info('LUATEST INFO reportable items: ' .. count)
    end)

    -- the "Edit Text" window (0x96): the official client reports the text from a button of the window
    local function textWindow()
        for _, child in ipairs(g_ui.getRootWidget():getChildren()) do
            if child:getStyleName() == 'TextWindow' then
                return child
            end
        end
    end
    -- reportableId: can be written and reported; plainId: can be written, not reported;
    -- onceId: "write once"; readId: neither flag
    local reportableId, plainId, onceId, readId
    for _, id in ipairs(itemIds()) do
        local t = g_things.getThingType(id, ThingCategoryItem)
        if t and t:getId() == id then
            if t:isWritable() and t:isReportable() then reportableId = reportableId or id
            elseif t:isWritable() then plainId = plainId or id
            elseif t:isWritableOnce() then onceId = onceId or id
            elseif id > 3000 then readId = readId or id end
        end
    end
    g_logger.info(string.format('LUATEST INFO items: write+report %s, write %s, write once %s, plain %s',
        tostring(reportableId), tostring(plainId), tostring(onceId), tostring(readId)))

    test('Edit Text: official sentences, date in the official format, Report Text button', function()
        signalcall(g_game.onEditText, 4711, reportableId, 500, 'teste', 'Roxzin Tenebroso', '2026-12-06 04:08:15.0000000')
        local tw = textWindow()
        assert(tw, 'text window not created')
        eq(tw:getText(), tr('Edit Text'))
        eq(tw:getChildById('description'):getText(), tr('You read the following, written by %s on %s.',
            'Roxzin Tenebroso', '06. Dec 2026') .. '\n' .. tr('You can enter new text.'))
        eq(tw:getChildById('reportButton'):isVisible(), true, 'report button')
        eq(tw:getChildById('cancelButton'):isVisible(), true, 'cancel button')
        -- three lines of sentence: the positions measured in the print of the official client
        local _, breaks = tw:getChildById('description'):getDrawText():gsub('\n', '')
        eq(breaks, 2, 'sentence of three lines')
        eq(tw:getChildById('textItem'):getMarginTop(), 32, 'item')
        eq(tw:getChildById('textBox'):getMarginTop(), 77, 'text box')
        eq(tw:getChildById('textBox'):getHeight(), 309, 'text box height')
        local button = tw:getChildById('reportButton')
        local center = button:getRect()
        local top = g_ui.getRootWidget():recursiveGetChildByPos({ x = center.x + center.width / 2,
            y = center.y + center.height / 2 }, false)
        eq(top, button, 'widget over the button')
    end)

    test('Report Text of the window opens the report with writer, text and the id of the window', function()
        sent = {}
        bugreport.resetReportWait()
        textWindow():getChildById('reportButton').onClick()
        eq(textWindow(), nil, 'text window closed')
        eq(window():getText(), tr('Report Text'))
        w('reasons'):getChildById('rows'):getChildren()[1].onClick()
        w('next').onClick()
        w('comment'):getChildById('input'):setText('letter')
        w('next').onClick()
        eq(w('name'):getText(), 'Roxzin Tenebroso')
        w('send').onClick()
        eq(sent[1], b8(0xF2) .. b8(4) .. b8(5) .. bstr('Roxzin Tenebroso') .. bstr('letter') ..
            bstr('') .. b32(4711))
    end)

    test('Edit Text: no button without writer, without text or on an item that is not reportable', function()
        local cases = {
            { reportableId, 'abc', '', '', tr('You read the following.') .. '\n' .. tr('You can enter new text.') },
            { reportableId, '', '', '', tr('It is currently empty.') .. '\n' .. tr('You can enter new text.') },
        }
        if plainId then
            cases[#cases + 1] = { plainId, 'abc', 'Bob', '', tr('You read the following, written by %s.', 'Bob') ..
                '\n' .. tr('You can enter new text.') }
        end
        for i, c in ipairs(cases) do
            signalcall(g_game.onEditText, 1, c[1], 500, c[2], c[3], c[4])
            local tw = textWindow()
            eq(tw:getChildById('reportButton'):isVisible(), false, 'button of case ' .. i)
            eq(tw:getChildById('description'):getText(), c[5], 'sentence of case ' .. i)
            tw:getChildById('cancelButton').onClick()
            eq(textWindow(), nil, 'closed ' .. i)
        end
    end)

    test('Show Text: read only, only Ok, "It is empty." and a date kept when it is not the one of Canary', function()
        signalcall(g_game.onEditText, 1, reportableId, 0, '', '', '')
        local tw = textWindow()
        eq(tw:getText(), tr('Show Text'))
        eq(tw:getChildById('description'):getText(), tr('It is empty.'))
        eq(tw:getChildById('cancelButton'):isVisible(), false, 'cancel hidden')
        tw:getChildById('okButton').onClick()
        signalcall(g_game.onEditText, 1, reportableId, 0, 'abc', 'Bob', '06. Dec 2026')
        tw = textWindow()
        eq(tw:getChildById('description'):getText(), tr('You read the following, written by %s on %s.', 'Bob',
            '06. Dec 2026'))
        eq(tw:getChildById('reportButton'):isVisible(), true, 'report button on a read-only text')
        tw:getChildById('okButton').onClick()
    end)

    test('editable comes from the flags of the item: write always, write once only while empty', function()
        local function editable(itemId, text)
            signalcall(g_game.onEditText, 1, itemId, 500, text, '', '')
            local tw = textWindow()
            local result = tw:getText() == tr('Edit Text') and tw:getChildById('text'):isEditable()
            tw:getChildById('okButton').onClick()
            return result
        end
        eq(editable(reportableId, 'full of text'), true, 'write with text')
        eq(editable(readId, ''), false, 'no flag, even with a limit from the server')
        if onceId then
            eq(editable(onceId, ''), true, 'write once, empty')
            eq(editable(onceId, 'abc'), false, 'write once, with text')
        end
    end)

    test('Edit List keeps working without item and without the report button', function()
        signalcall(g_game.onEditList, 1, 2, 'Bob')
        local tw = textWindow()
        eq(tw:getText(), tr('Edit List'))
        eq(tw:getChildById('reportButton'):isVisible(), false, 'report button')
        eq(tw:getChildById('textItem'):isVisible(), false, 'item')
        eq(tw:getChildById('listLogo'):isVisible(), true, 'image of the list')
        eq(tw:getChildById('listLogo'):getMarginTop(), 28, 'image at the top of the column')
        eq(tw:getChildById('textBox'):getMarginTop(), 70, 'text box')
        tw:getChildById('cancelButton').onClick()
    end)

    test('C++ 0x9D GETTEXTFORREPORT: position, u16 item id, u8 stack index', function()
        local protocol = ProtocolGame.create()
        protocol:setTestCapture(true)
        protocol:sendGetTextForReport({ x = 32100, y = 32200, z = 7 }, 2598, 3)
        eq(protocol:takeTestSent(), b8(0x9D) .. b16(32100) .. b16(32200) .. b8(7) .. b16(2598) .. b8(3))
        eq(protocol:takeTestSent(), '', 'buffer emptied')
        protocol:setTestCapture(false)
    end)

    test('Report Name of a hireling: 0xF2 type 3 with the rules of a name and the id of the creature', function()
        sent = {}
        bugreport.resetReportWait()
        bugreport.showHirelingReport('Hired Helper', 0x10203040)
        eq(window():getText(), tr('Report Name'))
        local rows = w('reasons'):getChildById('rows'):getChildren()
        eq(#rows, 11, 'rules')
        rows[7].onClick()
        w('next').onClick()
        w('comment'):getChildById('input'):setText('brand')
        w('next').onClick()
        eq(w('name'):getText(), 'Hired Helper')
        w('send').onClick()
        eq(sent[1], b8(0xF2) .. b8(3) .. b8(2) .. bstr('Hired Helper') ..
            bstr('brand') .. bstr('') .. b32(0x10203040))
    end)

    test('name rules show the explanation of the official client, with its examples', function()
        bugreport.resetReportWait()
        bugreport.showNameReport('Bob')
        w('reasons'):getChildById('rows'):getChildren()[11].onClick()
        local text = w('description'):getChildById('input'):getText()
        -- the sentences come in the language of the client; the example names stay as the official ones
        assert(text:find(tr('Names can be reported if they support a rule break, encourage others to break a ' ..
            'Tibia Rule or announce or imply a violation of the Tibia Rules. The same is true for names that ' ..
            'have been created to fake an official position.'), 1, true), text)
        assert(text:find(tr('Illegal - You can report names like:') .. '\nSellacc, Spam Sponsor', 1, true), text)
        if modules.client_locales.getCurrentLocale().name == 'pt' then
            assert(text:find('Nomes podem ser reportados se apoiarem a quebra de uma regra', 1, true), text)
            assert(text:find('Ilegal - ', 1, true), text)
        end
        assert(text:find('Evil Thief, Bad Guy, Steve Johnson, God of War, Count Stephan', 1, true), text)
        bugreport.closeRuleReport()
    end)

    test('Edit Text warnings: phishing on a stamped letter with writer, traded character by the packet', function()
        local letter = g_things.getStampedLetterId()
        eq(letter, 3506, 'stamped letter of appearances.dat')
        local function open(itemId, writer, traded)
            signalcall(g_game.onEditText, 1, itemId, 0, 'abc', writer, '', traded)
            local tw = textWindow()
            local box = tw:getChildById('textBox')
            local state = { tw:getChildById('phishingWarning'):isVisible(),
                tw:getChildById('recentlyTradedWarning'):isVisible(), box:getMarginTop(), box:getHeight(),
                tw:getChildById('recentlyTradedWarning'):getHeight() }
            tw:getChildById('okButton').onClick()
            return state
        end
        local s = open(letter, 'Bob', false)
        -- official column: rows from y=28, at least 32 px high, 10 px apart; the text ends at y=386
        eq(s[1], true, 'phishing'); eq(s[2], false, 'traded'); eq(s[3], 112, 'box top'); eq(s[4], 274, 'box height')
        s = open(letter, '', false)
        eq(s[1], false, 'no writer, no phishing'); eq(s[3], 70, 'box top'); eq(s[4], 316, 'box height')
        s = open(reportableId, 'Bob', false)
        eq(s[1], false, 'another item')
        s = open(reportableId, 'Bob', true)
        assert(s[5] >= 32 and (s[5] == 32 or s[5] % 13 == 0), 'height of the traded warning: ' .. s[5])
        eq(s[2], true, 'traded'); eq(s[3], 70 + s[5] + 10, 'box under the warning'); eq(s[3] + s[4], 386, 'box bottom')
        s = open(letter, 'Bob', true)
        eq(s[1] and s[2], true, 'both'); eq(s[3], 112 + s[5] + 10, 'box under both'); eq(s[3] + s[4], 386, 'bottom')
    end)

    test('C++ 0x96 EDITTEXT: the byte RecentlyTraded reaches g_game.onEditText', function()
        local got = {}
        local handlers = { onEditText = function(...) got[#got + 1] = { ... } end }
        local function packet(traded)
            return b8(0x96) .. b32(77) .. b16(plainId or 3001) .. b16(40) .. bstr('abc') .. bstr('Bob') ..
                b8(traded) .. bstr('06. Dec 2026')
        end
        connect(g_game, handlers, true)
        local ok, err = pcall(function()
            ProtocolGame.create():parseTestBuffer(packet(1) .. packet(0))
        end)
        disconnect(g_game, handlers)
        for _, tw in ipairs(g_ui.getRootWidget():getChildren()) do
            if tw:getStyleName() == 'TextWindow' then tw:destroy() end
        end
        assert(ok, err)
        eq(#got, 2, 'packets')
        eq(got[1][1], 77, 'id'); eq(got[1][5], 'Bob', 'writer'); eq(got[1][6], '06. Dec 2026', 'date')
        eq(got[1][7], true, 'recently traded'); eq(got[2][7], false, 'not traded')
    end)

    test('NPC icons: only the four of the official client have an image', function()
        eq(getIconImagePath(1), '/images/game/npcicons/icon_chat')
        eq(getIconImagePath(2), '/images/game/npcicons/icon_trade')
        eq(getIconImagePath(5), '/images/game/npcicons/icon_traveler')
        eq(getIconImagePath(7), '/images/game/npcicons/npc_hireling')
        for _, id in ipairs({ 0, 3, 4, 6, 8 }) do
            eq(getIconImagePath(id), nil, 'icon ' .. id)
        end
        for _, id in ipairs({ 1, 2, 5, 7 }) do
            assert(g_resources.fileExists(getIconImagePath(id) .. '.png'), 'image of icon ' .. id)
        end
    end)

    -- the creature record of 0x6A read by the C++ parser: the NPC icon byte keeps 1, 2, 5 and 7 and
    -- any other value becomes "none", as in the official client (FUN_1406e3160 of client.exe 15.40)
    test('creature record: the NPC icon byte is kept only for the four official icons', function()
        local function npc(id, icon)
            local outfit = b16(0) .. b16(0) .. b16(0) -- no look type, no item, no mount
            if g_game.getFeature(GameWingsAurasEffectsShader) then
                outfit = outfit .. b16(0) .. b16(0) .. b16(0) .. bstr('')
            end
            local record = b16(97) .. b32(0) .. b32(id) .. b8(2) .. bstr('Npc ' .. icon) ..
                b8(100) .. b8(2) .. outfit .. b8(0) .. b8(0) .. b16(100) ..
                b8(0) ..            -- creature icons
                b8(0) .. b8(0) ..   -- skull, shield
                b8(0) ..            -- emblem
                b8(2) ..            -- creature type: NPC
                b8(icon) .. b8(0xff) .. b8(0) .. b8(1)
            if g_game.getFeature(GameCreaturePaperdoll) then record = record .. b8(0) end
            if g_game.getFeature(GameCreatureShader) then record = record .. bstr('') end
            if g_game.getFeature(GameCreatureAttachedEffect) then record = record .. b8(0) end
            return b8(0x6A) .. b16(100) .. b16(100) .. b8(7) .. b8(0xff) .. record
        end
        local expected = { [0] = 0, 1, 2, 0, 0, 5, 0, 7, 0, [255] = 0 }
        for _, icon in ipairs({ 0, 1, 2, 3, 4, 5, 6, 7, 8, 255 }) do
            local id = 0x40000100 + icon
            local ok, err = pcall(function() ProtocolGame.create():parseTestBuffer(npc(id, icon)) end)
            local creature = g_map.getCreatureById(id)
            local got = creature and creature:getIcon()
            g_map.removeCreatureById(id)
            assert(ok, err)
            assert(creature, 'creature of icon ' .. icon)
            eq(got, expected[icon], 'icon byte ' .. icon)
        end
    end)

    g_game.getProtocolGame, g_game.isOnline = protocolOriginal, onlineOriginal
    bugreport.closeRuleReport()

    -- a capture of the window, to compare with the print of the official client
    signalcall(g_game.onEditText, 4711, g_things.getStampedLetterId(), 0, 'teste www.example.com', 'Roxzin Tenebroso',
        '06. Dec 2026', true)
    scheduleEvent(function()
        g_app.doScreenshot('wtest_textwindow.png')
        scheduleEvent(finish, 600)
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
