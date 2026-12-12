local windows = {}

function init()
    g_ui.importStyle('textwindow')

    connect(g_game, {
        onEditText = onGameEditText,
        onEditList = onGameEditList,
        onGameEnd = destroyWindows
    })
end

function terminate()
    disconnect(g_game, {
        onEditText = onGameEditText,
        onEditList = onGameEditList,
        onGameEnd = destroyWindows
    })

    destroyWindows()
end

function destroyWindows()
    -- a new list first: destroying a window changes the current one
    local open = windows
    windows = {}
    for _, window in ipairs(open) do
        window:destroy()
    end
end

-- whoever destroys the window, the list forgets it
local function track(window)
    table.insert(windows, window)
    connect(window, {
        onDestroy = function()
            table.removevalue(windows, window)
        end
    })
end

local MONTHS = { 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec' }

-- The official server sends the date ready ("06. Dec 2026"). Canary sends "2026-12-06 04:08:15.0000000":
-- that one is shown in the official format; any other text is kept as it came
local function officialDate(date)
    local year, month, day = date:match('^(%d%d%d%d)%-(%d%d)%-(%d%d)')
    local name = month and MONTHS[tonumber(month)]
    if name then
        return string.format('%s. %s %s', day, name, year)
    end
    return date
end

-- The sentences of the official client (client.en.qm, keys edit_text_*; FUN_1403c84c0 of client.exe 15.40)
local function describe(text, writer, date, writeable)
    local desc
    if #text == 0 then
        desc = writeable and tr('It is currently empty.') or tr('It is empty.')
    elseif #writer == 0 then
        desc = tr('You read the following.')
    elseif #date == 0 then
        desc = tr('You read the following, written by %s.', writer)
    else
        desc = tr('You read the following, written by %s on %s.', writer, officialDate(date))
    end
    if writeable then
        desc = desc .. '\n' .. tr('You can enter new text.')
    end
    return desc
end

-- The official client shows "Report Text" when the item is reportable (appearances) and the text has
-- an author; the click opens the report with the author, the text and the id of this window (0x96),
-- without asking the server again (FUN_1403c8040 and FUN_140160300 of client.exe 15.40)
local function canReportText(itemId, text, writer)
    if #text == 0 or #writer == 0 or not modules.game_bugreport then
        return false
    end
    local thingType = g_things.getThingType(itemId, ThingCategoryItem)
    return thingType ~= nil and thingType:isReportable()
end

-- The official client decides it from the item, not from the packet: an item with the flag "write"
-- can always be edited, one with "write once" only while it is empty (FUN_1403c8040 of client.exe
-- 15.40). A limit of 0 keeps it read only here, because the server would discard what was typed
local function canEditText(itemId, text, maxLength)
    local thingType = g_things.getThingType(itemId, ThingCategoryItem)
    if not thingType or maxLength <= 0 then
        return false
    end
    return thingType:isWritable() or (thingType:isWritableOnce() and #text == 0)
end

-- The two warnings of the official window (FUN_1403c8040 of client.exe 15.40):
-- phishing: the item is the stamped letter of appearances.dat and the text has a writer;
-- recently traded: the byte "RecentlyTraded" of the packet 0x96.
--
-- Layout of EditTextDialog.qml (read from the compiled QML of client.exe 15.40): a column with
-- 10 px between its rows (TibiaStyle.marginUnrelated): item + sentence, phishing warning, traded
-- warning, text. A row is as high as its text (TibiaStyle.defaultTextLineHeight = 13 a line) and at
-- least 32 px (the item, the warning image, the box of the small image); its parts are centred.
-- The column starts at y=28 and the text ends at y=386 (print of the official window: with a
-- sentence of three lines the item is at y=32 and the text box at y=77)
local ROWS_TOP, TEXT_BOX_BOTTOM, ROW_GAP, ROW_MIN, LINE_HEIGHT = 28, 386, 10, 32, 13

local function rowHeight(label)
    local _, breaks = label:getDrawText():gsub('\n', '')
    return math.max(ROW_MIN, (breaks + 1) * LINE_HEIGHT)
end

local function placeRows(textWindow, phishing, recentlyTraded)
    local description = textWindow:getChildById('description')
    local shown = { phishingWarning = phishing, recentlyTradedWarning = recentlyTraded }

    local function layout()
        local height = rowHeight(description)
        local centred = ROWS_TOP + math.ceil((height - ROW_MIN) / 2)
        textWindow:getChildById('textItem'):setMarginTop(centred)
        textWindow:getChildById('listLogo'):setMarginTop(centred)
        -- 3 px of room on each side, so that the font does not cut the last line
        description:setMarginTop(ROWS_TOP - 2)
        description:setHeight(height + 6)

        local y = ROWS_TOP + height + ROW_GAP
        for _, id in ipairs({ 'phishingWarning', 'recentlyTradedWarning' }) do
            local warning = textWindow:getChildById(id)
            warning:setVisible(shown[id])
            if shown[id] then
                warning:setHeight(rowHeight(warning:getChildById('warningText')))
                warning:setMarginTop(y)
                y = y + warning:getHeight() + ROW_GAP
            end
        end
        local textBox = textWindow:getChildById('textBox')
        textBox:setMarginTop(y)
        textBox:setHeight(TEXT_BOX_BOTTOM - y)
    end

    layout()
    -- the wrapped lines may only be known after the first layout pass
    addEvent(function()
        if not textWindow:isDestroyed() then
            layout()
        end
    end)
end

local function isPhishingRisk(itemId, writer)
    local stampedLetter = g_things.getStampedLetterId and g_things.getStampedLetterId() or 0
    return stampedLetter ~= 0 and itemId == stampedLetter and #writer > 0
end

-- Ok and Cancel stay at the right; without Cancel, Ok takes its place
local function placeButtons(textWindow, withCancel)
    local okButton = textWindow:getChildById('okButton')
    textWindow:getChildById('cancelButton'):setVisible(withCancel)
    okButton:setMarginLeft(withCancel and 206 or 254)
end

function onGameEditText(id, itemId, maxLength, text, writer, time, recentlyTraded)
    local textWindow = g_ui.createWidget('TextWindow', rootWidget)

    local writeable = canEditText(itemId, text, maxLength)
    local textItem = textWindow:getChildById('textItem')
    local textEdit = textWindow:getChildById('text')
    local okButton = textWindow:getChildById('okButton')
    local cancelButton = textWindow:getChildById('cancelButton')
    local reportButton = textWindow:getChildById('reportButton')

    textItem:setItemId(itemId)
    textEdit:setMaxLength(maxLength)
    textEdit:setText(text)
    textEdit:setEditable(writeable)
    textEdit:setCursorVisible(writeable)

    textWindow:getChildById('description'):setText(describe(text, writer, time, writeable))
    textWindow:setText(writeable and tr('Edit Text') or tr('Show Text'))
    placeButtons(textWindow, writeable)
    placeRows(textWindow, isPhishingRisk(itemId, writer), recentlyTraded == true)
    if writeable then
        textEdit:focus()
        textEdit:setCursorPos(#text)
    end

    local function destroy()
        textWindow:destroy()
    end

    local doneFunc = function()
        if writeable then
            g_game.editText(id, textEdit:getText())
        end
        destroy()
    end

    okButton.onClick = doneFunc
    cancelButton.onClick = destroy

    reportButton:setVisible(canReportText(itemId, text, writer))
    -- 64 px fits the English caption; a longer translation widens the button
    reportButton:setWidth(math.max(64, reportButton:getTextSize().width + 14))
    reportButton.onClick = function()
        destroy()
        modules.game_bugreport.showTextReport(writer, text, id)
    end

    if not writeable then
        textWindow.onEnter = doneFunc
    end

    textWindow.onEscape = destroy

    track(textWindow)
end

function onGameEditList(id, doorId, text)
    local textWindow = g_ui.createWidget('TextWindow', rootWidget)

    local textEdit = textWindow:getChildById('text')
    local description = textWindow:getChildById('description')
    local okButton = textWindow:getChildById('okButton')
    local cancelButton = textWindow:getChildById('cancelButton')

    -- no item here: the official window shows the image of a list in its place
    textWindow:getChildById('textItem'):hide()
    textWindow:getChildById('listLogo'):show()

    textEdit:setMaxLength(8192)
    textEdit:setText(text)
    textEdit:setEditable(true)
    textEdit:focus()
    textEdit:setCursorPos(#text)
    description:setText(tr('Enter one name per line.'))
    textWindow:setText(tr('Edit List'))
    placeRows(textWindow, false, false)

    local function destroy()
        textWindow:destroy()
    end

    local doneFunc = function()
        g_game.editList(id, doorId, textEdit:getText())
        destroy()
    end

    okButton.onClick = doneFunc
    cancelButton.onClick = destroy
    textWindow.onEscape = destroy

    track(textWindow)
end
