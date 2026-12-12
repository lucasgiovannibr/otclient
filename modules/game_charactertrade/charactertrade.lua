-- Character Auction Settings: the dialog opened from the Store that puts the current character up for auction.
-- Protocol (0x76 / 0x80), official texts and rules: docs/funcionalidades/character-auction/plano.md.
-- The state lives in one table; events only update it and redraw.

local MAX_ITEMS = 4 -- cMAXIMUM_ITEMS_COUNT of the official dialog
local MAX_ARGUMENTS = 5 -- cMAXIMUM_HIGHLIGHT_COUNT: Store items and text highlights together
local SELECTOR_CELLS = 1000 -- cells drawn at once in the item selector
local ANSWER_TIMEOUT = 10000

local COLOR_TEXT = '#c0c0c0'
local COLOR_HIGHLIGHT = '#f4f4f4'
local COLOR_ERROR = '#d33c3c'

-- official texts (client.en.qm); the translation is looked up when drawing
local HINT_CONDITIONS =
    'Here you can set up an auction to sell the character you are currently logged in with. The auction will be running on the Tibia website in the section Char Bazaar.\n\nIf you like to put this character up for auction, the following conditions must be met:'
local HINT_CONFIGURATION =
    'Select here the starting price for your character\'s auction and choose at which day and time your auction should end. Note that your local time is used here.\n\nMoreover, you can select here some sales arguments which should be displayed for your character. Show your rarest and most valuable items, your best skills, your greatest achievements or other outstanding features of your character!\nAll items and features you select here, will be displayed on the auction overview page on the Tibia website. Everything else can only be viewed by checking the details for your character.'
local HINT_CONFIRMATION =
    'If you have selected everything correctly and you are sure that you want to put up this character for auction, "Confirm" your choice.\n\nGo back to a "Previous" page to change your current set up. If you have changed your mind and do not want to sell this character anymore, simply "Cancel" this set up.'
local HINTS = { HINT_CONDITIONS, HINT_CONFIGURATION, HINT_CONFIRMATION }

-- ASSUMED(15.40): the numbers of the world type are the ones our Canary sends (type 0 of packet 0x80)
local WORLD_TYPES = { [0] = 'Open PvP', [1] = 'Optional PvP', [2] = 'Hardcore PvP' }

local window
local answerEvent

local state

local MONTHS = { 'January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October',
    'November', 'December' }

local function newState()
    return {
        page = 1,
        base = nil, -- { name, level, vocation, outfit, worldType, minimumEnd, maximumEnd, minimumBid, conditions }
        items = {}, -- items the character owns: { id, tier, amount }
        storeItems = {}, -- same, for the Store inbox
        groups = {}, -- { category, name, entries = { { id, text } } }
        chosenItems = {}, -- up to 4 of { id, tier, amount }
        chosenArguments = {}, -- up to 5 of { store = bool, id, tier, category, text }
        price = nil,
        endTime = nil,
        summary = nil, -- { fee, errors } answered by the server
        waiting = false, -- a check or a confirmation was sent and not answered yet
        confirming = false,
        -- the selector open in the lower box: { kind = 'item' | 'argument' | 'date', index, choice, day, year, month }
        selecting = nil
    }
end

local function itemName(id)
    local thingType = g_things.getThingType(id, ThingCategoryItem)
    local name = thingType and thingType.getName and thingType:getName() or ''
    if name == '' then
        name = tr('item %d', id)
    end
    return name
end

-- as the official client: 2021-06-24, 10:00
local function formatEnd(timestamp)
    return os.date('%Y-%m-%d, %H:%M', timestamp)
end

local function white(text)
    return '[color=#ffffff]' .. tostring(text) .. '[/color]'
end

local function balance(resource)
    local player = g_game.getLocalPlayer()
    return player and player:getResourceBalance(resource) or 0
end

local function priceProblem()
    if not state.base then
        return nil
    end
    if not state.price or state.price < state.base.minimumBid then
        return tr('The starting price must be equal or higher than %d', state.base.minimumBid)
    end
    return nil
end

local function endProblem(timestamp)
    if not state.base then
        return nil
    end
    if not timestamp or timestamp < state.base.minimumEnd or timestamp > state.base.maximumEnd then
        return tr('The auction may end between %s and %s.', formatEnd(state.base.minimumEnd),
            formatEnd(state.base.maximumEnd))
    end
    return nil
end

local function hasUnfulfilledConditions()
    if not state.base then
        return true
    end
    for _, condition in ipairs(state.base.conditions) do
        if not condition[2] then
            return true
        end
    end
    return false
end

local function dayStart(timestamp)
    local date = os.date('*t', timestamp)
    return os.time({ year = date.year, month = date.month, day = date.day, hour = 0, min = 0, sec = 0 })
end

-- noon stands for the day: adding or removing 24h never skips or repeats a day when the clock changes
local function dayNoon(timestamp)
    return dayStart(timestamp) + 12 * 3600
end

local function selectedDate()
    local selecting = state.selecting
    if not selecting or selecting.kind ~= 'date' then
        return nil
    end
    local panel = window.lower.dateSelector
    local hour = panel.hour:getCurrentOption()
    local minute = panel.minute:getCurrentOption()
    if not hour or not minute then
        return nil
    end
    local date = os.date('*t', selecting.day)
    return os.time({ year = date.year, month = date.month, day = date.day, hour = hour.data, min = minute.data, sec = 0 })
end

-- ---------------------------------------------------------------------------------------------- drawing

-- text-auto-resize leaves a label 3px short and the descenders of its last line are cut; the engine also
-- applies it again when drawing, so it is turned off before the height is set
local function fitText(label)
    label:setTextAutoResize(false)
    label:setHeight(label:getTextSize().height + 3)
end

local function setProblem(text)
    local label = window.character.content.problem
    label:setText(text or '')
    fitText(label)
end

local LINE_ICONS = {
    yes = { '/images/icons/icon-yes', 12, 6 },
    no = { '/images/icons/icon-no', 12, 6 },
    warning = { '/images/icons/icon-exclamationmark', 4, 10 }
}

-- a line of the conditions and of the summary; kind is a key of LINE_ICONS or nil for no icon
local function addLine(rows, kind, text, color, colored)
    local row = g_ui.createWidget('CharacterTradeLine', rows)
    local icon = LINE_ICONS[kind]
    if icon then
        row.icon:setImageSource(icon[1])
        row.icon:setWidth(icon[2])
        row.icon:setMarginLeft(icon[3])
    else
        row.icon:setVisible(false)
    end
    if colored then
        row.text:parseColoredText(text, color)
    else
        row.text:setColor(color)
        row.text:setText(text)
    end
    row.text:setTextAutoResize(false)
    local height = row.text:getTextSize().height
    row.text:setHeight(height + 3)
    -- 13px per line of text, as the official list
    row:setHeight(math.max(1, math.ceil(height / 13)) * 13)
    return row
end

local function drawConditions()
    local box = window.conditionsBox
    box.hint:setText(tr(HINT_CONDITIONS))
    fitText(box.hint)

    local rows = box.conditions.rows
    rows:destroyChildren()
    rows:setPaddingTop(2)
    if not state.base then
        return
    end
    for _, condition in ipairs(state.base.conditions) do
        addLine(rows, condition[2] and 'yes' or 'no', condition[1], condition[2] and COLOR_TEXT or COLOR_HIGHLIGHT)
    end
end

local function categoryClip(category)
    return { x = category * 10, y = 0, width = 10, height = 10 }
end

local function itemTooltip(id, tier, amount)
    return string.format('%dx %s', amount, itemName(id)) .. (tier > 0 and ' (' .. tr('Tier %d', tier) .. ')' or '')
end

-- the card of the character: it can be changed on page 2 while no selector is open, otherwise it is dimmed
local function drawCharacter()
    local card = window.character
    local content = card.content
    local base = state.base
    local editable = state.page == 2 and not state.selecting
    content:setEnabled(editable)
    -- opacity does not reach the children: each text and icon is dimmed on its own
    local dimmed = '#777777'
    if not base then
        return
    end

    card.title:setText(string.format('%s (%d) | %s | %s', base.name, base.level,
        tr(vocationNamesByClientId[base.vocation] or 'Unknown Vocation'), tr(WORLD_TYPES[base.worldType] or 'Unknown')))
    card.outfit:setOutfit(base.outfit)
    if card.outfit.setCenter then
        card.outfit:setCenter(true)
    end

    for index = 1, MAX_ITEMS do
        local slot = content['slot' .. index]
        local chosen = state.chosenItems[index]
        if chosen then
            slot.item:setItemId(chosen.id)
            slot.item:setItemCount(math.min(chosen.amount, 100))
            slot.click:setTooltip(itemTooltip(chosen.id, chosen.tier, chosen.amount))
        else
            slot.item:clearItem()
        end
        slot.add:setTooltip(editable and tr('Select an item which should be highlighted in the auction') or nil)
        slot.add:setVisible(not chosen)
        slot.item:setVisible(chosen ~= nil)
        slot.click:setVisible(chosen ~= nil)
        slot.remove:setVisible(chosen ~= nil and editable)
    end

    -- the lines are made again under the mouse: the tooltip of the old line is taken away here, and a locked
    -- line gets none, so that the new line does not show it again while the selector is open
    g_tooltip.hide()
    local arguments = content.arguments
    arguments:destroyChildren()
    for index = 1, MAX_ARGUMENTS do
        local chosen = state.chosenArguments[index]
        local row = g_ui.createWidget('CharacterTradeArgument', arguments)
        if chosen then
            row.button:setIcon('/images/icons/icon-delete')
            row.button:setTooltip(editable and tr('Remove sales argument') or nil)
            row.button.onClick = function() removeArgument(index) end
            row.icon:setImageClip(categoryClip(chosen.category))
            row.text:setMarginLeft(30)
            row.text:setText(chosen.text)
            row.text:setColor(editable and '#ffffff' or dimmed)
        else
            row.button:setIcon('/images/ui/miniwindow/icon-add-small')
            row.button:setTooltip(editable and tr('Select an outstanding feature of your character') or nil)
            row.button.onClick = function() openArgumentSelector(#state.chosenArguments + 1) end
            row.icon:setVisible(false)
            row.text:setText(tr('Add sales argument #%d', index))
            row.text:setColor(editable and COLOR_TEXT or dimmed)
        end
    end

    for _, row in ipairs(arguments:getChildren()) do
        row.icon:setOpacity(editable and 1 or 0.5)
        row.button:setOpacity(editable and 1 or 0.4)
    end
    content.priceIcon:setOpacity(editable and 1 or 0.5)

    if not content.price:isFocused() or content.price:getText() == '' then
        content.price:setText(state.price and tostring(state.price) or '', true)
    end
    local problem = priceProblem()
    content.price:setColor(problem and COLOR_ERROR or (editable and '#ffffff' or dimmed))
    content.price:setTooltip(tr('The starting price must be equal or higher than %d', base.minimumBid))
    content.endText:setText(state.endTime and formatEnd(state.endTime) or '')
    -- the official client repeats the moment in the time of its servers (CEST); this client does not know the
    -- time zone of the server, so it shows UTC
    content.endServer:setText(state.endTime and os.date('!%Y-%m-%d, %H:%M', state.endTime) .. ' UTC' or '')
    setProblem(problem or endProblem(state.endTime))
    content.endText:setColor(editable and '#ffffff' or dimmed)
    content.endServer:setColor(editable and COLOR_TEXT or dimmed)
    content.priceLabel:setColor(editable and COLOR_TEXT or dimmed)
    content.endLabel:setColor(editable and COLOR_TEXT or dimmed)
    content.endEdit:setOpacity(editable and 1 or 0.4)
end

local function drawSummary()
    local rows = window.lower.summary.rows
    rows:destroyChildren()
    rows:setPaddingTop(2)

    local summary = state.summary
    if not summary then
        addLine(rows, nil, state.waiting and tr('Please wait') .. '...' or
            tr('The server did not answer. Go back to the previous page and try again.'), COLOR_TEXT)
        return
    end

    for _, message in ipairs(summary.errors) do
        addLine(rows, 'no', message, COLOR_ERROR)
    end

    -- the official client leaves the page empty when the fee is 0
    if summary.fee == 0 or not state.base then
        return
    end

    addLine(rows, 'yes', tr('You will be auctioning your character %s with a starting price of %s Tibia Coins.',
        white(state.base.name), white(comma_value(state.price))), COLOR_TEXT, true)
    addLine(rows, 'yes', tr('The auction will start at the next server save and end on %s.',
        white(os.date('%Y-%m-%d, %H:%M:%S', state.endTime))), COLOR_TEXT, true)
    addLine(rows, 'yes', tr(
        'By confirming the auction, an auction fee of %s Tibia Coins becomes due which will be deducted from your account\'s Tibia Coins balance. Further, 12%% of the auction\'s sales revenue will be kept as commission.',
        white(comma_value(summary.fee))), COLOR_TEXT, true)
    addLine(rows, 'warning', tr(
        'The 14 days refund period for certain services purchased in the Store expires by putting this character on auction.'),
        COLOR_TEXT)
    addLine(rows, 'warning', tr(
        'Finally, make sure to remove all items (e.g. letters or other writable documents) with sensitive data (addresses, passwords etc.) your character may have in its depot or inventory before you confirm the auction.'),
        COLOR_TEXT)
end

local function canGoOn()
    local page = state.page
    if page == 1 then
        return not hasUnfulfilledConditions()
    elseif page == 2 then
        return state.base ~= nil and not priceProblem() and not endProblem(state.endTime)
    end
    return state.summary ~= nil and state.summary.fee ~= 0 and #state.summary.errors == 0 and not state.waiting
end

local function canConfirmSelector()
    local selecting = state.selecting
    if selecting.kind == 'date' then
        return endProblem(selectedDate()) == nil
    end
    return selecting.choice ~= nil
end

local function drawFooter()
    -- window.balance is a TibiaCurrentBalanceView (TibiaCoinTransferable): value and tooltip come by themselves

    -- while a selector is open the official footer has only "Ok" and "Cancel"
    if state.selecting then
        window.previousButton:setVisible(false)
        window.confirmButton:setVisible(false)
        window.nextButton:setVisible(true)
        window.nextButton:setText(tr('Ok'))
        window.nextButton:setEnabled(canConfirmSelector())
        return
    end

    local page = state.page
    window.previousButton:setVisible(true)
    window.previousButton:setEnabled(page > 1 and not state.confirming)
    window.nextButton:setVisible(page < 3)
    window.nextButton:setText(tr('Next'))
    window.nextButton:setEnabled(canGoOn())
    window.confirmButton:setVisible(page == 3)
    window.confirmButton:setEnabled(canGoOn())
end

local function draw()
    if not window then
        return
    end

    local page = state.page
    local selecting = state.selecting
    local kind = selecting and selecting.kind
    window:setText(tr('Character Auction Settings (%d/3)', page))
    window.conditionsBox:setVisible(page == 1)
    window.character:setVisible(page > 1)

    local lower = window.lower
    lower:setVisible(page > 1)
    lower.hint:setVisible(not selecting)
    lower.summary:setVisible(page == 3 and not selecting)
    lower.itemSelector:setVisible(kind == 'item')
    lower.argumentSelector:setVisible(kind == 'argument')
    lower.dateSelector:setVisible(kind == 'date')

    if page == 1 then
        drawConditions()
    else
        lower.hint:setText(tr(page == 2 and HINT_CONFIGURATION or HINT_CONFIRMATION))
        fitText(lower.hint)
        drawCharacter()
        if page == 3 then
            drawSummary()
        end
    end
    drawFooter()
end

-- ---------------------------------------------------------------------------------------------- requests

local function stopWaiting()
    removeEvent(answerEvent)
    answerEvent = nil
    state.waiting = false
    state.confirming = false
end

local function configurationArguments()
    local items, storeItems, highlights = {}, {}, {}
    for _, chosen in ipairs(state.chosenItems) do
        items[#items + 1] = { chosen.id, chosen.tier }
    end
    for _, chosen in ipairs(state.chosenArguments) do
        if chosen.store then
            storeItems[#storeItems + 1] = { chosen.id, chosen.tier }
        else
            highlights[#highlights + 1] = chosen.id
        end
    end
    return state.price, state.endTime, items, storeItems, highlights
end

local function send(confirm)
    state.waiting = true
    state.confirming = confirm
    if confirm then
        g_game.confirmCharacterTradeConfiguration(configurationArguments())
    else
        -- as the official client: the old summary is dropped when a new check is asked
        state.summary = nil
        g_game.checkCharacterTradeConfiguration(configurationArguments())
    end

    removeEvent(answerEvent)
    answerEvent = scheduleEvent(function()
        answerEvent = nil
        if state and state.waiting then
            stopWaiting()
            draw()
        end
    end, ANSWER_TIMEOUT)
end

function nextPage()
    if not window then
        return
    end
    if state.selecting then
        confirmSelector()
        return
    end
    if not canGoOn() then
        return
    end

    if state.page == 1 then
        state.page = 2
    elseif state.page == 2 then
        state.page = 3
        send(false)
    else
        send(true)
    end
    draw()
end

function previousPage()
    if not window or state.page == 1 or state.confirming or state.selecting then
        return
    end
    stopWaiting()
    state.page = state.page - 1
    draw()
end

-- ---------------------------------------------------------------------------------------------- selectors
-- The selectors take the place of the explanation in the lower box; "Ok" applies the choice, "Cancel" drops it.

function closeSelector()
    if state.selecting then
        state.selecting = nil
        draw()
    end
end

function cancel()
    if state.selecting then
        closeSelector()
    else
        hide()
    end
end

local function check(widget, parent)
    for _, child in ipairs(parent:getChildren()) do
        if child.setChecked and child:getStyleName() == widget:getStyleName() then
            child:setChecked(child == widget)
            if child.mark then
                child.mark:setVisible(child == widget)
            end
        end
    end
end

local function isItemChosen(item)
    for _, chosen in ipairs(state.chosenItems) do
        if chosen.id == item[1] and chosen.tier == item[2] then
            return true
        end
    end
    return false
end

local function fillItems()
    local selecting = state.selecting
    if not selecting or selecting.kind ~= 'item' then
        return
    end

    local panel = window.lower.itemSelector
    local cells = panel.box.cells
    local filter = panel.search.filter:getText():lower()
    cells:destroyChildren()
    local drawn = 0
    for _, item in ipairs(state.items) do
        local name = itemName(item[1])
        if drawn < SELECTOR_CELLS and not isItemChosen(item) and (filter == '' or name:lower():find(filter, 1, true)) then
            drawn = drawn + 1
            local cell = g_ui.createWidget('CharacterTradeCell', cells)
            cell.item:setItemId(item[1])
            cell.item:setItemCount(math.min(item[3], 100))
            cell:setTooltip(itemTooltip(item[1], item[2], item[3]))
            cell:setChecked(selecting.choice == item)
            cell.mark:setVisible(selecting.choice == item)
            cell.onClick = function()
                selecting.choice = item
                check(cell, cells)
                drawFooter()
            end
            cell.onDoubleClick = function()
                selecting.choice = item
                confirmSelector()
            end
        end
    end
end

function openItemSelector(index)
    if not window or state.page ~= 2 then
        return
    end
    -- a filled slot is replaced, an empty one always fills the next free position
    index = math.min(index, #state.chosenItems + 1)
    state.selecting = { kind = 'item', index = index }
    window.lower.itemSelector.search.filter:setText('')
    draw()
    fillItems()
    window.lower.itemSelector.search.filter:focus()
end

function removeItem(index)
    if state.chosenItems[index] then
        table.remove(state.chosenItems, index)
        draw()
    end
end

local function isArgumentChosen(store, id, tier)
    for _, chosen in ipairs(state.chosenArguments) do
        if chosen.store == store and chosen.id == id and (not store or chosen.tier == tier) then
            return true
        end
    end
    return false
end

-- the text highlights of the server plus the Store items as category 4, ordered by category
local function argumentGroups()
    local groups = {}
    for _, group in ipairs(state.groups) do
        local entries = {}
        for _, entry in ipairs(group[3]) do
            entries[#entries + 1] = { store = false, id = entry[1], tier = 0, category = group[1], text = entry[2] }
        end
        groups[#groups + 1] = { category = group[1], name = group[2], entries = entries }
    end

    if #state.storeItems > 0 then
        local entries = {}
        for _, item in ipairs(state.storeItems) do
            entries[#entries + 1] = {
                store = true,
                id = item[1],
                tier = item[2],
                category = CharacterTradeHighlightCategory.StoreItems,
                text = string.format('%dx %s', item[3], itemName(item[1]))
            }
        end
        groups[#groups + 1] = {
            category = CharacterTradeHighlightCategory.StoreItems,
            name = tr('Store Items'),
            entries = entries
        }
    end

    table.sort(groups, function(a, b) return a.category < b.category end)
    return groups
end

local function sameArgument(a, b)
    return a ~= nil and b ~= nil and a.store == b.store and a.id == b.id and a.tier == b.tier
end

local function fillArguments()
    local selecting = state.selecting
    if not selecting or selecting.kind ~= 'argument' then
        return
    end

    local panel = window.lower.argumentSelector
    local rows = panel.list.rows
    local filter = panel.search.filter:getText():lower()
    rows:destroyChildren()
    for _, group in ipairs(selecting.groups) do
        local header
        local count = 0
        for _, entry in ipairs(group.entries) do
            if not isArgumentChosen(entry.store, entry.id, entry.tier) and
                (filter == '' or entry.text:lower():find(filter, 1, true)) then
                if not header then
                    header = g_ui.createWidget('CharacterTradeCategory', rows)
                    header.text:setText(group.name)
                end
                count = count + 1
                local row = g_ui.createWidget('CharacterTradeEntry', rows)
                row:setText(entry.text)
                row:setOn(count % 2 == 1)
                row.icon:setImageClip(categoryClip(entry.category))
                row:setChecked(sameArgument(selecting.choice, entry))
                row.onClick = function()
                    selecting.choice = entry
                    check(row, rows)
                    drawFooter()
                end
                row.onDoubleClick = function()
                    selecting.choice = entry
                    confirmSelector()
                end
            end
        end
    end
end

function openArgumentSelector(index)
    if not window or state.page ~= 2 then
        return
    end
    index = math.min(index, #state.chosenArguments + 1)
    state.selecting = { kind = 'argument', index = index, groups = argumentGroups() }
    window.lower.argumentSelector.search.filter:setText('')
    draw()
    fillArguments()
    window.lower.argumentSelector.search.filter:focus()
end

-- the lists of the server changed while the selector was open
local function dropArgumentSelector()
    if state.selecting and state.selecting.kind == 'argument' then
        state.selecting = nil
    end
end

function removeArgument(index)
    if state.chosenArguments[index] then
        table.remove(state.chosenArguments, index)
        draw()
    end
end

local function monthIndex(timestamp)
    local date = os.date('*t', timestamp)
    return date.year * 12 + date.month - 1
end

local function drawCalendar()
    local selecting = state.selecting
    if not selecting or selecting.kind ~= 'date' then
        return
    end

    local base = state.base
    local panel = window.lower.dateSelector
    local calendar = panel.calendar
    panel.hint:setText(tr('Select the time and date your auction should end.\nThe auction may end between %s and %s.',
        formatEnd(base.minimumEnd), formatEnd(base.maximumEnd)))

    local year, month = math.floor(selecting.month / 12), selecting.month % 12 + 1
    calendar.month:setText(tr(MONTHS[month]) .. ' ' .. year)
    calendar.previousMonth:setEnabled(selecting.month > monthIndex(base.minimumEnd))
    calendar.nextMonth:setEnabled(selecting.month < monthIndex(base.maximumEnd))

    local firstAllowed, lastAllowed = dayStart(base.minimumEnd), dayStart(base.maximumEnd)
    calendar.days:setMonth(year, month, function(noon, _, cell)
        local start = dayStart(noon)
        local valid = start >= firstAllowed and start <= lastAllowed
        cell:setPickable(valid)
        cell.onClick = function()
            selecting.day = noon
            selecting.month = monthIndex(noon)
            drawCalendar()
            drawFooter()
        end
        return { valid = valid, selected = start == dayStart(selecting.day) }
    end)
end

function changeMonth(delta)
    local selecting = state.selecting
    if not window or not selecting or selecting.kind ~= 'date' then
        return
    end
    local month = selecting.month + delta
    if month < monthIndex(state.base.minimumEnd) or month > monthIndex(state.base.maximumEnd) then
        return
    end
    selecting.month = month
    drawCalendar()
end

function openDateSelector()
    if not window or not state.base or state.page ~= 2 then
        return
    end

    local current = state.endTime or state.base.maximumEnd
    local date = os.date('*t', current)
    state.selecting = { kind = 'date', day = dayNoon(current), month = monthIndex(current) }
    local panel = window.lower.dateSelector
    panel.hour:setCurrentIndex(date.hour + 1)
    panel.minute:setCurrentIndex(date.min + 1)
    draw()
    drawCalendar()
end

function confirmSelector()
    local selecting = state.selecting
    if not window or not selecting or not canConfirmSelector() then
        return
    end

    if selecting.kind == 'item' then
        local item = selecting.choice
        state.chosenItems[selecting.index] = { id = item[1], tier = item[2], amount = item[3] }
    elseif selecting.kind == 'argument' then
        state.chosenArguments[selecting.index] = selecting.choice
    else
        state.endTime = selectedDate()
    end
    state.selecting = nil
    draw()
end

-- ---------------------------------------------------------------------------------------------- server events

local function onBaseData(name, level, vocation, outfit, worldType, minimumEnd, maximumEnd, minimumBid, conditions)
    if not window then
        return
    end
    state.base = {
        name = name,
        level = level,
        vocation = vocation,
        outfit = outfit,
        worldType = worldType,
        minimumEnd = minimumEnd,
        maximumEnd = maximumEnd,
        minimumBid = minimumBid,
        conditions = conditions
    }
    -- as the official client: the price starts at the minimum, the end at the latest moment allowed
    if not state.price or state.price < minimumBid then
        state.price = minimumBid
    end
    if not state.endTime or state.endTime < minimumEnd or state.endTime > maximumEnd then
        state.endTime = maximumEnd
    end
    draw()
end

local function onItems(items)
    if not window then
        return
    end
    -- as the official client: a new list clears the items already chosen
    state.items = items
    state.chosenItems = {}
    if state.selecting and state.selecting.kind == 'item' then
        state.selecting = nil
    end
    draw()
end

local function dropStaleArguments()
    local known = {}
    for _, group in ipairs(argumentGroups()) do
        for _, entry in ipairs(group.entries) do
            known[(entry.store and 's' or 't') .. entry.id .. '.' .. entry.tier] = true
        end
    end
    for index = #state.chosenArguments, 1, -1 do
        local chosen = state.chosenArguments[index]
        if not known[(chosen.store and 's' or 't') .. chosen.id .. '.' .. chosen.tier] then
            table.remove(state.chosenArguments, index)
        end
    end
end

local function onStoreItems(items)
    if not window then
        return
    end
    state.storeItems = items
    dropStaleArguments()
    dropArgumentSelector()
    draw()
end

local function onHighlights(groups)
    if not window then
        return
    end
    state.groups = groups
    dropStaleArguments()
    dropArgumentSelector()
    draw()
end

local function onSummary(fee, errors)
    if not window then
        return
    end
    stopWaiting()
    state.summary = { fee = fee, errors = errors }
    if state.page ~= 3 then
        state.page = 3
    end
    draw()
end

local function onResourcesBalanceChange()
    if window then
        drawFooter()
    end
end

-- ---------------------------------------------------------------------------------------------- window

function hide()
    removeEvent(answerEvent)
    answerEvent = nil
    if window then
        window:destroy()
        window = nil
    end
    state = newState()
end

function show()
    if not g_game.isOnline() then
        return
    end

    -- an executable built before the Character Auction has no 0x76 / 0x80: say so instead of failing
    if not g_game.requestCharacterTradeConditions then
        displayErrorBox(tr('Character Auction Settings'), tr(
            'This otclient.exe is older than the interface files and cannot open the Character Auction. Install the new executable.'))
        return
    end

    hide()
    window = g_ui.createWidget('CharacterTradeWindow', rootWidget)

    local content = window.character.content
    for index = 1, MAX_ITEMS do
        local slot = content['slot' .. index]
        slot.click.onClick = function() openItemSelector(index) end
        slot.add.onClick = function() openItemSelector(index) end
        slot.remove.onClick = function() removeItem(index) end
    end
    content.price.onTextChange = function(widget, text)
        local digits = text:gsub('%D', '')
        if digits ~= text then
            widget:setText(digits)
            return
        end
        state.price = tonumber(digits)
        local problem = priceProblem()
        widget:setColor(problem and COLOR_ERROR or '#ffffff')
        setProblem(problem or endProblem(state.endTime))
        drawFooter()
    end

    local lower = window.lower
    lower.itemSelector.search.filter.onTextChange = fillItems
    lower.itemSelector.search.clear.onClick = function() lower.itemSelector.search.filter:setText('') end
    lower.argumentSelector.search.filter.onTextChange = fillArguments
    lower.argumentSelector.search.clear.onClick = function() lower.argumentSelector.search.filter:setText('') end

    local dateSelector = lower.dateSelector
    for hour = 0, 23 do
        dateSelector.hour:addOption(string.format('%02d', hour), hour)
    end
    for minute = 0, 59 do
        dateSelector.minute:addOption(string.format('%02d', minute), minute)
    end
    local function onTimeChange()
        if window and state.selecting then
            drawFooter()
        end
    end
    dateSelector.hour.onOptionChange = onTimeChange
    dateSelector.minute.onOptionChange = onTimeChange

    draw()
    window:raise()
    window:focus()

    -- the dialog takes the place of the Store that opened it: the two windows are never shown together
    if modules.game_store and modules.game_store.hide then
        modules.game_store.hide()
    end

    -- as the official client when the dialog opens: the conditions first, then the item and highlight lists
    g_game.requestCharacterTradeConditions()
    g_game.requestCharacterTradeItems()
end

function toggle()
    if window then
        hide()
    else
        show()
    end
end

local gameEvents = {
    onCharacterTradeBaseData = onBaseData,
    onCharacterTradeItems = onItems,
    onCharacterTradeStoreItems = onStoreItems,
    onCharacterTradeHighlights = onHighlights,
    onCharacterTradeSummary = onSummary,
    onResourcesBalanceChange = onResourcesBalanceChange,
    onGameEnd = hide
}

function init()
    state = newState()
    g_ui.importStyle('charactertrade')
    connect(g_game, gameEvents)
end

function terminate()
    disconnect(g_game, gameEvents)
    hide()
end
