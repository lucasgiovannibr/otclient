-- Imbuement Shrine window used by clients 15.10+ (and by the choice/scroll windows).

local BLANK_SCROLL_ID = 51442
local IMAGES = '/game_imbuing/new_design/images/'

local PANEL_GAP = 10
local ICONS_PER_ROW = 9
local ICON_PITCH = 70

local TIERS = {
    { name = 'Basic', gems = 'icon-imbuementlevel-basic', gemsWidth = 8, premium = false },
    { name = 'Intricate', gems = 'icon-imbuementlevel-intricate', gemsWidth = 18, premium = true },
    { name = 'Powerful', gems = 'icon-imbuementlevel-powerful', gemsWidth = 28, premium = true }
}

-- Order used by the official client, by the iconId of the Basic version of each imbuement.
local ICON_ORDER = { 46, 49, 1, 70, 52, 55, 58, 64, 61, 67, 13, 7, 19, 10, 4, 28, 34, 40, 31, 37, 25, 79, 73, 76 }
local ICON_POSITION = {}
for position, iconId in ipairs(ICON_ORDER) do
    ICON_POSITION[iconId] = position
end

-- Imbuements that wear off while equipped instead of while fighting.
local EQUIPPED_ICONS = { [73] = true, [76] = true, [79] = true }

local MESSAGE_IMBUING_STATION_NOT_FOUND = 3

local window = nil
local confirmWindow = nil
local messageWindow = nil

-- mode: 'choice' | 'item' | 'scroll'
local state = { mode = 'choice' }

local refresh

local function child(parent, id)
    return parent:getChildById(id)
end

local function getBalance()
    local player = g_game.getLocalPlayer()
    if not player then
        return 0
    end

    return (player:getResourceBalance(ResourceTypes.BANK_BALANCE) or 0) +
        (player:getResourceBalance(ResourceTypes.GOLD_EQUIPPED) or 0)
end

local function isPremium()
    local player = g_game.getLocalPlayer()
    return player ~= nil and player:isPremium()
end

local function getItemName(itemId)
    local thingType = g_things.getThingType(itemId, ThingCategoryItem)
    local name = thingType and thingType.getName and thingType:getName() or ''
    return (name:gsub("(%a)([%w']*)", function(first, rest)
        return first:upper() .. rest
    end))
end

local function getTier(imbuement)
    for index, tier in ipairs(TIERS) do
        if tier.name == imbuement.group then
            return index
        end
    end
    return 1
end

local function getBaseIcon(imbuement)
    return imbuement.imageId - (getTier(imbuement) - 1)
end

local function formatDuration(seconds)
    return string.format('%dh %dmin', math.floor(seconds / 3600), math.floor((seconds % 3600) / 60))
end

local function getDescription(imbuement)
    local text = imbuement.description or ''
    if text:find('Lasts for') or (imbuement.duration or 0) <= 0 then
        return text
    end

    local condition = EQUIPPED_ICONS[getBaseIcon(imbuement)] and tr('equipped') or tr('fighting')
    return string.format('%s Lasts for %s while %s.', text, formatDuration(imbuement.duration), condition)
end

local function sortImbuements(imbuements)
    local sorted = {}
    for _, imbuement in ipairs(imbuements or {}) do
        table.insert(sorted, imbuement)
    end

    table.sort(sorted, function(a, b)
        local positionA = ICON_POSITION[getBaseIcon(a)] or 1000
        local positionB = ICON_POSITION[getBaseIcon(b)] or 1000
        if positionA ~= positionB then
            return positionA < positionB
        end
        return a.id < b.id
    end)
    return sorted
end

local function toCountMap(items)
    local counts = {}
    for _, item in ipairs(items or {}) do
        counts[item:getId()] = item:getCount()
    end
    return counts
end

local function setIcon(widget, imageId)
    child(widget, 'icon'):setImageClip({ x = imageId * 64, y = 0, width = 64, height = 64 })
end

local function setCost(widget, cost)
    local value = child(widget, 'value')
    value:setText(comma_value(cost))
    value:setColor(getBalance() < cost and '#d33c3c' or '#c0c0c0')
end

local function setActionButton(button, name, enabled)
    button:setEnabled(enabled)
    child(button, 'icon'):setImageSource(IMAGES .. 'imbuing-icon-' .. name .. (enabled and '-active' or '-disabled'))
end

local function setHint(widget, hint, text)
    widget.onHoverChange = function(_, hovered)
        hint:setText(hovered and text or '')
    end
end

local function destroyDialogs()
    if confirmWindow then
        confirmWindow:destroy()
        confirmWindow = nil
    end
    if messageWindow then
        messageWindow:destroy()
        messageWindow = nil
    end
end

local function showWindow()
    if not window then
        return
    end

    window:show()
    window:raise()
    window:focus()
end

local function askConfirmation(title, text, onYes)
    destroyDialogs()
    window:hide()

    local function finish(accepted)
        if confirmWindow then
            confirmWindow:destroy()
            confirmWindow = nil
        end
        showWindow()
        if accepted then
            onYes()
        end
    end

    local function yes()
        finish(true)
    end

    local function no()
        finish(false)
    end

    confirmWindow = displayGeneralBox(title, text,
        { { text = tr('Yes'), callback = yes }, { text = tr('No'), callback = no } }, yes, no)
end

-- Picking an item ----------------------------------------------------------

local function onItemPicked(target, reason)
    if not window or not g_game.isOnline() then
        return
    end
    -- Shown again before asking the server, so its error dialogs have a window to return to.
    showWindow()

    local item = target and (target.item or (target.tile and target.tile:getTopMoveThing()))
    if item and item:isItem() and item:isPickupable() then
        g_game.selectImbuementItem(item:getId(), item:getPosition(), item:getStackPos())
    elseif reason ~= 'cancelled' then
        modules.game_textmessage.displayFailureMessage(tr('Sorry, not possible.'))
    end
end

local function startPicking()
    if TargetSelection.start(onItemPicked) then
        window:hide()
    end
end

-- Layout -------------------------------------------------------------------

local function layoutPickPanel()
    local panel = child(window, 'pickPanel')
    local slots = child(panel, 'slots')
    local itemWidget = child(panel, 'item')
    local itemName = child(panel, 'itemName')

    local height, buttonTop = 93, 22
    if state.mode == 'item' then
        height, buttonTop = 103, 28
    elseif state.mode == 'scroll' then
        height, buttonTop = 101, 26
    end
    panel:setHeight(height)
    child(panel, 'pickItem'):setMarginTop(buttonTop)

    local premium = isPremium()
    child(panel, 'imbueScroll'):setEnabled(premium)

    slots:destroyChildren()
    slots:setVisible(state.mode == 'item')
    itemWidget:setVisible(state.mode ~= 'choice')
    itemName:setVisible(state.mode ~= 'choice')
    child(itemWidget, 'tier'):setVisible(false)

    if state.mode == 'item' then
        local width = state.slots * 66 + math.max(0, state.slots - 1) * 5
        local rightMargin = state.slots > 2 and 12 or 47
        slots:setWidth(width)
        slots:setMarginRight(rightMargin)
        itemWidget:setMarginRight(rightMargin + width + 21)
        itemWidget:setItemId(state.itemId)
        if state.tier > 0 then
            ItemsDatabase.setTier(itemWidget, state.tier, false)
        end
        itemName:setText(getItemName(state.itemId))

        for slot = 0, state.slots - 1 do
            local cell = g_ui.createWidget('ImbuementSlotCell', slots)
            cell:setId('slot' .. slot)
            cell:setMarginLeft(slot * 71)
            local active = state.activeSlots[slot]
            setIcon(cell, active and active[1].imageId or 0)
            cell:setOn(slot == state.selectedSlot)
            cell:setTooltip(active and active[1].name or tr('Empty Slot'))
            cell.onClick = function()
                state.selectedSlot = slot
                state.selectedId = nil
                refresh()
            end
        end
    elseif state.mode == 'scroll' then
        itemWidget:setMarginRight(79)
        itemWidget:setItemId(BLANK_SCROLL_ID)
        itemName:setText(tr('Blank Imbuement Scroll'))
    end

    return height
end

local function getSelectedImbuement()
    for _, imbuement in ipairs(state.imbuements) do
        if imbuement.id == state.selectedId then
            return imbuement
        end
    end
    return nil
end

local function getTierImbuements()
    local list = {}
    for _, imbuement in ipairs(state.imbuements) do
        if getTier(imbuement) == state.selectedTier then
            table.insert(list, imbuement)
        end
    end
    return list
end

-- Tiers that have a button: the item window shows all of them; the scroll window
-- only when the server offers more than one.
local function getTierButtons()
    if state.mode == 'item' then
        return { 1, 2, 3 }
    end

    local found = {}
    for _, imbuement in ipairs(state.imbuements) do
        found[getTier(imbuement)] = true
    end

    local tiers = {}
    for index = 1, #TIERS do
        if found[index] then
            table.insert(tiers, index)
        end
    end
    return #tiers > 1 and tiers or {}
end

local function layoutTierButtons(panel)
    local tiers = getTierButtons()
    local shown = {}
    for _, index in ipairs(tiers) do
        shown[index] = true
    end

    local premium = isPremium()
    local left = math.floor((668 - (#tiers * 144 + math.max(0, #tiers - 1) * 10)) / 2)
    for index, tier in ipairs(TIERS) do
        local button = child(panel, 'tier' .. index)
        button:setVisible(shown[index] == true)
        if shown[index] then
            button:setMarginLeft(left)
            button:setMarginTop(27)
            left = left + 154

            child(button, 'label'):setText(tr(tier.name))
            local gems = child(button, 'gems')
            gems:setImageSource(IMAGES .. tier.gems)
            gems:setWidth(tier.gemsWidth)

            local crown = child(button, 'crown')
            crown:setVisible(tier.premium)
            crown:setImageSource(IMAGES .. (premium and 'imbuing-icon-premium' or 'imbuing-icon-nopremium'))

            button:setEnabled(not tier.premium or premium)
            button:setOn(index == state.selectedTier)
            button.onClick = function()
                state.selectedTier = index
                state.selectedId = nil
                refresh()
            end
        end
    end
    return #tiers > 0
end

local function layoutChoices(panel, top, imbuements, fixedWidth)
    local list = child(panel, 'list')
    list:destroyChildren()
    list:setMarginTop(top)

    local rows = math.max(1, math.ceil(#imbuements / ICONS_PER_ROW))
    list:setHeight(rows * ICON_PITCH - 4)

    for index, imbuement in ipairs(imbuements) do
        local column = (index - 1) % ICONS_PER_ROW
        local row = math.floor((index - 1) / ICONS_PER_ROW)
        local left = 19
        if not fixedWidth then
            local inRow = math.min(ICONS_PER_ROW, #imbuements - row * ICONS_PER_ROW)
            left = math.floor((668 - (inRow * ICON_PITCH - 4)) / 2)
        end

        local cell = g_ui.createWidget('ImbuementChoice', list)
        cell:setId('imbuement' .. imbuement.id)
        cell:setMarginLeft(left + column * ICON_PITCH)
        cell:setMarginTop(row * ICON_PITCH)
        setIcon(cell, imbuement.imageId)
        cell:setOn(imbuement.id == state.selectedId)
        cell:setTooltip(imbuement.name)
        cell.onClick = function()
            state.selectedId = imbuement.id
            refresh()
        end
    end
    return rows
end

local function layoutImbuePanel(imbuement)
    local panel = child(window, 'imbuePanel')
    local sources = child(panel, 'sources')
    local hint = child(panel, 'hint')
    sources:destroyChildren()
    hint:setText('')

    local titleFormat = state.mode == 'scroll' and 'Imbue Blank Scroll with "%s"' or 'Imbue Empty Slot with "%s"'
    child(panel, 'title'):setText(tr(titleFormat, imbuement.name))

    local available = true
    for index, source in ipairs(imbuement.sources) do
        local itemId = source.item:getId()
        local needed = source.item:getCount()
        local owned = state.counts[itemId] or 0
        local enough = owned >= needed
        available = available and enough

        local widget = g_ui.createWidget('ImbuingSource', sources)
        widget:setId('source' .. index)
        widget:setMarginLeft(12 + (index - 1) * 71)
        child(widget, 'item'):setItemId(itemId)
        child(widget, 'item'):setShowCount(false)

        local count = child(child(widget, 'count'), 'value')
        count:setText(owned .. '/' .. needed)
        count:setColor(enough and '#c0c0c0' or '#d33c3c')

        local requirement = enough and 'The imbuement you have selected requires %s.' or
            'The imbuement requires %s. Unfortunately you do not own the needed amount.'
        setHint(widget, hint, tr(requirement, source.description))
    end

    -- Centered between the last source and the imbue button (panel coordinates).
    local sourcesEnd = 12 + #imbuement.sources * 71 - 5
    child(panel, 'arrow'):setMarginLeft(math.floor((sourcesEnd + 528) / 2) - 5)

    setCost(child(panel, 'cost'), imbuement.cost)
    available = available and getBalance() >= imbuement.cost

    local apply = child(panel, 'apply')
    setActionButton(apply, 'imbue', available)
    setHint(apply, hint, tr('Apply the selected imbuement. This will consume the required astral sources and gold.'))

    local slot = state.mode == 'scroll' and 0 or state.selectedSlot
    apply.onClick = function()
        local text = tr(
            'You are about to imbue your item with "%s". This will consume the required astral sources and %s\ngold coins. Do you wish to proceed?',
            imbuement.name, comma_value(imbuement.cost))
        askConfirmation(tr('Confirm Imbuing'), text, function()
            g_game.applyImbuement(slot, imbuement.id)
        end)
    end
end

local function layoutClearPanel(active)
    local imbuement, remaining, removalCost = active[1], active[2], active[3]
    local panel = child(window, 'clearPanel')
    local hint = child(panel, 'hint')
    hint:setText('')
    child(panel, 'title'):setText(tr('Clear Imbuement "%s"', imbuement.name))

    -- TibiaProgressBar: green while untouched (100%), golden once the time starts to run out
    local timeBar = child(panel, 'timeBar')
    local duration = math.max(1, imbuement.duration or 0)
    timeBar:setFillSource(remaining >= duration and '/images/bars/progressbar-green-large'
        or '/images/bars/progressbar-orange-large')
    timeBar:setValue(math.max(0, math.min(remaining, duration)), 0, duration)
    child(timeBar, 'timeText'):setText(formatDuration(remaining))
    setHint(timeBar, hint, tr('Show the time the imbuement is still active for.'))

    setCost(child(panel, 'cost'), removalCost)

    local clear = child(panel, 'clear')
    setActionButton(clear, 'remove', getBalance() >= removalCost)
    setHint(clear, hint, tr('Your needs have changed? Click here to clear the imbuement from your item for a fee.'))

    local slot = state.selectedSlot
    clear.onClick = function()
        local text = tr('Do you wish to spend %s gold coins to clear the imbuement "%s" from your item?',
            comma_value(removalCost), imbuement.name)
        askConfirmation(tr('Confirm Clearing'), text, function()
            g_game.clearImbuement(slot)
        end)
    end
end

refresh = function()
    if not window then
        return
    end

    local pickPanel = child(window, 'pickPanel')
    local blockedTitle = child(window, 'blockedTitlePanel')
    local selectionPanel = child(window, 'selectionPanel')
    local imbuePanel = child(window, 'imbuePanel')
    local clearPanel = child(window, 'clearPanel')
    local blockedPanel = child(window, 'blockedPanel')

    -- 'gold' is a TibiaCurrentBalanceView: it follows the balance by itself

    local top = 30 + layoutPickPanel() + PANEL_GAP

    blockedTitle:setVisible(state.mode == 'choice')
    selectionPanel:setVisible(state.mode ~= 'choice')
    imbuePanel:setVisible(false)
    clearPanel:setVisible(false)
    blockedPanel:setVisible(false)

    local bottomPanel = blockedPanel
    local selectionHeight

    if state.mode == 'choice' then
        blockedTitle:setMarginTop(top)
        selectionHeight = blockedTitle:getHeight()
    else
        local title = child(selectionPanel, 'title')
        local description = child(selectionPanel, 'description')
        local active = state.mode == 'item' and state.activeSlots[state.selectedSlot] or nil
        local imbuement = nil

        if active then
            title:setText(tr('Selected Imbuement'))
            for index = 1, #TIERS do
                child(selectionPanel, 'tier' .. index):setVisible(false)
            end

            local list = child(selectionPanel, 'list')
            list:destroyChildren()
            list:setMarginTop(52)
            list:setHeight(66)
            local cell = g_ui.createWidget('ImbuementChoice', list)
            cell:setMarginLeft(301)
            cell:setOn(true)
            setIcon(cell, active[1].imageId)

            description:setText(getDescription(active[1]))
            selectionHeight = 177
            bottomPanel = clearPanel
            layoutClearPanel(active)
        else
            local hasTierButtons = layoutTierButtons(selectionPanel)
            local imbuements = hasTierButtons and getTierImbuements() or state.imbuements

            if state.mode == 'scroll' then
                local tier = imbuements[1] and TIERS[getTier(imbuements[1])].name or 'Powerful'
                title:setText(tr('Select a %s Imbuement', tier))

                imbuement = getSelectedImbuement()
                if not imbuement or (hasTierButtons and getTier(imbuement) ~= state.selectedTier) then
                    imbuement = imbuements[1]
                    state.selectedId = imbuement and imbuement.id
                end

                local listTop = hasTierButtons and 74 or 26
                local rows = layoutChoices(selectionPanel, listTop, imbuements, true)
                selectionHeight = listTop + math.max(3, rows) * ICON_PITCH - 4 + 110 - 26
            else
                title:setText(tr('Select Quality and Imbuement'))
                imbuement = getSelectedImbuement()
                local rows = layoutChoices(selectionPanel, 74, imbuements, false)
                selectionHeight = 177 + (rows - 1) * ICON_PITCH
            end

            description:setText(imbuement and getDescription(imbuement) or '')
            if imbuement then
                bottomPanel = imbuePanel
                layoutImbuePanel(imbuement)
            end
        end

        selectionPanel:setMarginTop(top)
        selectionPanel:setHeight(selectionHeight)

        -- In the scroll window the description sits right below the icon grid.
        description:setMarginBottom(state.mode == 'scroll' and not active and 48 or 2)
    end

    top = top + selectionHeight + PANEL_GAP
    bottomPanel:setVisible(true)
    bottomPanel:setMarginTop(top)

    window:setHeight(top + 141 + 59)
end

-- Window -------------------------------------------------------------------

local function ensureWindow()
    if window then
        return
    end

    window = g_ui.displayUI('t_imbui')
    window:hide()

    local pickPanel = child(window, 'pickPanel')
    child(pickPanel, 'title'):setText(tr('Pick Item or Imbue a Blank Scroll'))
    child(child(window, 'blockedTitlePanel'), 'title'):setText(tr('Select Quality and Imbuement'))
    child(pickPanel, 'pickItem').onClick = startPicking
    child(child(pickPanel, 'imbueScroll'), 'icon'):setItemId(BLANK_SCROLL_ID)
    child(pickPanel, 'imbueScroll').onClick = function()
        g_game.selectImbuementScroll()
    end
end

local function open(newState)
    destroyDialogs()
    ensureWindow()
    state = newState
    refresh()
    showWindow()
end

local api = {}

function api.init()
end

function api.terminate()
    destroyDialogs()
    if window then
        window:destroy()
        window = nil
    end
    TargetSelection.cancel(onItemPicked)
    state = { mode = 'choice' }
end

function api.hide()
    if window then
        window:hide()
    end
end

function api.close()
    if g_game.isOnline() then
        g_game.closeImbuingWindow()
    end
    api.hide()
end

function api.onOpenImbuementWindow()
    open({ mode = 'choice' })
end

function api.onImbuementItem(itemId, tier, slots, activeSlots, imbuements, needItems)
    -- The server sends this again after imbuing or clearing: keep what was selected.
    local sameItem = state.mode == 'item' and state.itemId == itemId
    local selectedSlot = sameItem and state.selectedSlot or 0

    open({
        mode = 'item',
        itemId = itemId,
        tier = tier or 0,
        slots = slots,
        activeSlots = activeSlots or {},
        imbuements = sortImbuements(imbuements),
        counts = toCountMap(needItems),
        selectedSlot = selectedSlot < slots and selectedSlot or 0,
        selectedTier = sameItem and state.selectedTier or 1,
        selectedId = nil
    })
end

function api.onImbuementScroll(imbuements, needItems)
    local previous = state.mode == 'scroll' and state or nil

    open({
        mode = 'scroll',
        imbuements = sortImbuements(imbuements),
        counts = toCountMap(needItems),
        selectedTier = previous and previous.selectedTier or #TIERS,
        selectedId = previous and previous.selectedId
    })
end

function api.onResourcesBalanceChange()
    if window and window:isVisible() then
        refresh()
    end
end

function api.onMessageDialog(messageType, content)
    if messageType > MESSAGE_IMBUING_STATION_NOT_FOUND or not window or not window:isVisible() then
        return
    end

    destroyDialogs()
    window:hide()

    local function confirm()
        if messageWindow then
            messageWindow:destroy()
            messageWindow = nil
        end
        showWindow()
    end

    messageWindow = displayGeneralBox(tr('Message Dialog'), content or '',
        { { text = tr('Ok'), callback = confirm } }, confirm, confirm)
end

return api
