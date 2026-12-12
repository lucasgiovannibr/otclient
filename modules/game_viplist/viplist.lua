vipWindow = nil
vipButton = nil
addVipWindow = nil
editVipWindow = nil
addGroupWindow = nil

local STATE_COLORS = {
    [VipState.Offline] = '#f86060',
    [VipState.Online] = '#60f860',
    [VipState.Pending] = '#f8a830',
    [VipState.Training] = '#b070f8'
}
-- a VIP that has just logged in is white for a moment
local JUST_LOGGED_COLOR = '#f8f8f8'
local JUST_LOGGED_TIME = 1000

local STATE_NAMES = {
    [VipState.Offline] = 'Offline',
    [VipState.Online] = 'Online',
    [VipState.Pending] = 'Pending',
    [VipState.Training] = 'Training'
}
-- order of "sort by status": the lower the number, the higher in the list
local STATE_RANK = {
    [VipState.Online] = 1,
    [VipState.Training] = 2,
    [VipState.Pending] = 3,
    [VipState.Offline] = 4
}

local PANEL_MENU_WIDTH = 127
local ENTRY_MENU_WIDTH = 173
local MAX_NAME_LENGTH = 29
local MAX_GROUP_NAME_LENGTH = 40
local TOOLTIP_LINE_LENGTH = 40

local settings = {
    showGrouped = false,
    hideOfflineVips = false,
    -- most recently chosen criterion first
    sortOrder = { 'status' }
}

-- every VIP of the list, by player id: this table is the only source of what is drawn
local vips = {}
local arrivals = 0
local groups = {}
local groupsLeft = 0
local redrawEvent = nil
local iconRadioGroup = nil

local function loadSettings()
    local node = g_settings.getNode('VipList')
    if not node then
        return
    end

    settings.showGrouped = tostring(node.Grouped) == 'true'
    settings.hideOfflineVips = tostring(node.OfflineVips) == 'true'

    local order = {}
    local saved = node.vipSortOrder or {}
    local legacy = { byName = 'name', byType = 'type', byState = 'status' }
    for i = 1, 3 do
        local value = saved[i] or saved[tostring(i)]
        value = legacy[value] or value
        if (value == 'name' or value == 'type' or value == 'status') and not table.contains(order, value) then
            table.insert(order, value)
        end
    end
    if #order > 0 then
        settings.sortOrder = order
    end
end

local function saveSettings()
    local node = g_settings.getNode('VipList') or {}
    node.Grouped = settings.showGrouped
    node.OfflineVips = settings.hideOfflineVips
    node.vipSortOrder = settings.sortOrder
    g_settings.setNode('VipList', node)
end

local function compareVips(a, b)
    for _, criterion in ipairs(settings.sortOrder) do
        if criterion == 'status' then
            local rankA, rankB = STATE_RANK[a.state] or 5, STATE_RANK[b.state] or 5
            if rankA ~= rankB then
                return rankA < rankB
            end
        elseif criterion == 'name' then
            local nameA, nameB = a.name:lower(), b.name:lower()
            if nameA ~= nameB then
                return nameA < nameB
            end
        elseif criterion == 'type' then
            if a.iconId ~= b.iconId then
                return a.iconId > b.iconId
            end
        end
    end
    return a.order < b.order
end

local function sortedVips(filter)
    local list = {}
    for _, vip in pairs(vips) do
        local hidden = settings.hideOfflineVips and vip.state == VipState.Offline
        if not hidden and (not filter or filter(vip)) then
            table.insert(list, vip)
        end
    end
    table.sort(list, compareVips)
    return list
end

local function sortedGroups()
    local list = {}
    for _, group in ipairs(groups) do
        table.insert(list, group)
    end
    table.sort(list, function(a, b)
        return a.name:lower() < b.name:lower()
    end)
    return list
end

-- long descriptions are broken into lines, the tooltip does not wrap by itself
local function wrapText(text, length)
    local lines = {}
    for paragraph in (text .. '\n'):gmatch('([^\n]*)\n') do
        local line = ''
        for word in paragraph:gmatch('%S+') do
            if line == '' then
                line = word
            elseif #line + #word + 1 <= length then
                line = line .. ' ' .. word
            else
                table.insert(lines, line)
                line = word
            end
            while #line > length do
                table.insert(lines, line:sub(1, length))
                line = line:sub(length + 1)
            end
        end
        table.insert(lines, line)
    end
    return table.concat(lines, '\n')
end

local function vipTooltip(vip)
    local text = tr('Name: %s', vip.name) .. '\n' .. tr('Status: %s', tr(STATE_NAMES[vip.state] or 'Offline'))
    local groupNames = {}
    for _, group in ipairs(sortedGroups()) do
        if table.contains(vip.groups, group.id) then
            table.insert(groupNames, group.name)
        end
    end
    if #groupNames > 0 then
        text = text .. '\n' .. wrapText(tr('Group: %s', table.concat(groupNames, ', ')), TOOLTIP_LINE_LENGTH)
    end
    if vip.description ~= '' then
        text = text .. '\n' .. wrapText(tr('Description: %s', vip.description), TOOLTIP_LINE_LENGTH)
    end
    return text
end

local function createVipWidget(parent, vip)
    local label = g_ui.createWidget('VipListLabel', parent)
    label:setId('vip' .. vip.id)
    label.vipId = vip.id
    label:setText(vip.name)
    label:setImageClip(torect((vip.iconId * 12) .. ' 0 12 12'))
    label:setColor(vip.justLogged and JUST_LOGGED_COLOR or STATE_COLORS[vip.state] or STATE_COLORS[VipState.Offline])
    label:setTooltip(vipTooltip(vip))
    label.onMousePress = onVipListLabelMousePress
    label.onDoubleClick = function()
        g_game.openPrivateChannel(vip.name)
        return true
    end
    return label
end

local function createGroupSection(parent, name, group, members)
    local header = g_ui.createWidget('VipGroupHeader', parent)
    header:setId(group and ('group' .. group.id) or 'noGroup')
    header.group = group
    local label = header:getChildById('name')
    label:setText(name)
    if label:getTextSize().width > 150 then
        header:setTooltip(name)
    end
    header.onMousePress = onVipGroupMousePress

    for _, vip in ipairs(members) do
        createVipWidget(parent, vip)
    end
end

local function isInKnownGroup(vip)
    for _, group in ipairs(groups) do
        if table.contains(vip.groups, group.id) then
            return true
        end
    end
    return false
end

function redraw()
    if redrawEvent then
        removeEvent(redrawEvent)
        redrawEvent = nil
    end
    if not vipWindow then
        return
    end

    local panel = vipWindow:getChildById('contentsPanel')
    local scrollBar = vipWindow:getChildById('miniwindowScrollBar')
    local scroll = scrollBar:getValue()
    panel:destroyChildren()

    if settings.showGrouped then
        for _, group in ipairs(sortedGroups()) do
            local members = sortedVips(function(vip)
                return table.contains(vip.groups, group.id)
            end)
            if #members > 0 then
                createGroupSection(panel, group.name, group, members)
            end
        end

        local others = sortedVips(function(vip)
            return not isInKnownGroup(vip)
        end)
        if #others > 0 then
            createGroupSection(panel, tr('No Group'), nil, others)
        end
    else
        for _, vip in ipairs(sortedVips()) do
            createVipWidget(panel, vip)
        end
    end

    panel:updateLayout()
    scrollBar:setValue(scroll)
end

-- the server sends the VIPs one by one at login: draw them all at once
local function scheduleRedraw()
    if not redrawEvent then
        redrawEvent = addEvent(function()
            redrawEvent = nil
            redraw()
        end)
    end
end

local function storeVip(id, name, state, description, iconId, notify, groupIds)
    local previous = vips[id]
    if not previous then
        arrivals = arrivals + 1
    elseif previous.justLoggedEvent then
        removeEvent(previous.justLoggedEvent)
    end

    local vip = {
        id = id,
        name = name,
        state = state,
        description = description or '',
        iconId = iconId or 0,
        notify = notify or false,
        groups = {},
        order = previous and previous.order or arrivals
    }
    for _, groupId in ipairs(groupIds or {}) do
        table.insert(vip.groups, groupId)
    end

    vips[id] = vip
end

local function clearJustLogged()
    for _, vip in pairs(vips) do
        if vip.justLoggedEvent then
            removeEvent(vip.justLoggedEvent)
            vip.justLoggedEvent = nil
        end
    end
end

local function resetList()
    clearJustLogged()
    vips = {}
    arrivals = 0
end

local function loadFromGame()
    resetList()
    local ids = {}
    local known = g_game.getVips()
    for id in pairs(known) do
        table.insert(ids, id)
    end
    table.sort(ids)
    for _, id in ipairs(ids) do
        storeVip(id, unpack(known[id]))
    end
end

-- loads the window configuration of the character; the header has no lock button,
-- so a window saved as locked by an older version is released
local function setupWindow()
    vipWindow:setupOnStart()
    vipWindow:unlock()
end

controllerVip = Controller:new()

function controllerVip:onInit()
    Keybind.new('Windows', 'Show/hide VIP list', 'Ctrl+P', '')
    Keybind.bind('Windows', 'Show/hide VIP list', { {
        type = KEY_DOWN,
        callback = toggle
    } })
    vipButton = modules.game_mainpanel.addToggleButton('vipListButton', tr('VIP List') .. ' (Ctrl+P)',
        '/images/options/button_vip', toggle, false, 3)
    vipWindow = g_ui.loadUI('viplist')
    controllerVip:registerEvents(g_game, {
        onAddVip = onAddVip,
        onVipStateChange = onVipStateChange,
        onVipGroupChange = onVipGroupChange
    })

    loadSettings()
    vipWindow:setup()
    vipWindow:setContentMinimumHeight(38)

    local panel = vipWindow:getChildById('contentsPanel')
    panel:setPhantom(false)
    panel.onMousePress = onVipListMousePress

    -- header: only the menu, minimize and close buttons
    for _, id in ipairs({ 'toggleFilterButton', 'newWindowButton', 'lockButton' }) do
        local button = vipWindow:recursiveGetChildById(id)
        if button then
            button:setVisible(false)
        end
    end

    local menuButton = vipWindow:recursiveGetChildById('contextMenuButton')
    local minimizeButton = vipWindow:recursiveGetChildById('minimizeButton')
    if menuButton and minimizeButton then
        menuButton:addAnchor(AnchorTop, minimizeButton:getId(), AnchorTop)
        menuButton:addAnchor(AnchorRight, minimizeButton:getId(), AnchorLeft)
        menuButton:setMarginRight(5)
        menuButton.onClick = function()
            showPanelMenu(g_window.getMousePosition())
            return true
        end
    end

    if g_game.isOnline() then
        setupWindow()
        loadFromGame()
        redraw()
    end
end

function controllerVip:onTerminate()
    Keybind.delete('Windows', 'Show/hide VIP list')
    destroyAddWindow()
    destroyAddGroupWindow()
    destroyEditWindow()
    if redrawEvent then
        removeEvent(redrawEvent)
        redrawEvent = nil
    end
    resetList()
    if vipWindow then
        vipWindow:destroy()
        vipWindow = nil
    end
    if vipButton then
        vipButton:destroy()
        vipButton = nil
    end
end

function controllerVip:onGameStart()
    loadSettings()
    loadFromGame()
    setupWindow()
    redraw()
    vipButton:setOn(vipButton:isOn())
end

function controllerVip:onGameEnd()
    saveSettings()
    destroyAddWindow()
    destroyAddGroupWindow()
    destroyEditWindow()
    vipWindow:setParent(nil, true)
    resetList()
    groups = {}
    groupsLeft = 0
    redraw()
end

function toggle()
    if vipButton:isOn() then
        vipWindow:close()
        vipButton:setOn(false)
        return
    end

    if not vipWindow:getParent() then
        local panel = modules.game_interface.findContentPanelAvailable(vipWindow, vipWindow:getMinimumHeight())
        if not panel then
            return
        end
        panel:addChild(vipWindow)
    end
    vipWindow:open()
    vipButton:setOn(true)
end

function onMiniWindowOpen()
    vipButton:setOn(true)
end

function onMiniWindowClose()
    vipButton:setOn(false)
end

-- server events

function onAddVip(id, name, state, description, iconId, notify, groupIds)
    storeVip(id, name, state, description, iconId, notify, groupIds)
    scheduleRedraw()
end

function onVipStateChange(id, state)
    local vip = vips[id]
    if not vip then
        return
    end

    local previous = vip.state
    vip.state = state
    if vip.justLoggedEvent then
        removeEvent(vip.justLoggedEvent)
        vip.justLoggedEvent = nil
    end
    vip.justLogged = state == VipState.Online and (previous == VipState.Offline or previous == VipState.Pending)
    if vip.justLogged then
        vip.justLoggedEvent = scheduleEvent(function()
            vip.justLoggedEvent = nil
            vip.justLogged = false
            redraw()
        end, JUST_LOGGED_TIME)
    end
    scheduleRedraw()

    if vip.notify then
        if vip.justLogged then
            modules.game_textmessage.displayFailureMessage(tr('%s has logged in.', vip.name))
        elseif state == VipState.Offline and previous ~= VipState.Offline then
            modules.game_textmessage.displayFailureMessage(tr('%s has logged out.', vip.name))
        end
    end
end

function onVipGroupChange(groupList, amountLeft)
    groups = {}
    local known = {}
    for _, group in ipairs(groupList) do
        table.insert(groups, { id = group[1], name = group[2], editable = group[3] })
        known[group[1]] = true
    end
    groupsLeft = amountLeft

    -- the server reuses the id of a removed group: forget its former members
    for _, vip in pairs(vips) do
        for i = #vip.groups, 1, -1 do
            if not known[vip.groups[i]] then
                table.remove(vip.groups, i)
            end
        end
    end
    scheduleRedraw()
end

-- list options

function getSortedBy()
    return settings.sortOrder[1]
end

function sortBy(criterion)
    table.removevalue(settings.sortOrder, criterion)
    table.insert(settings.sortOrder, 1, criterion)
    saveSettings()
    redraw()
end

function hideOffline(state)
    settings.hideOfflineVips = state
    saveSettings()
    redraw()
end

function isHiddingOffline()
    return settings.hideOfflineVips
end

function showGroups(state)
    settings.showGrouped = state
    saveSettings()
    redraw()
end

function removeVip(idOrName)
    for id, vip in pairs(vips) do
        if id == idOrName or (type(idOrName) == 'string' and vip.name:lower() == idOrName:lower()) then
            if vip.justLoggedEvent then
                removeEvent(vip.justLoggedEvent)
            end
            vips[id] = nil
            g_game.removeVip(id)
            redraw()
            return
        end
    end
end

-- menus

local function createMenu()
    local menu = g_ui.createWidget('VipPopupMenu')
    menu:setGameMenu(true)
    return menu
end

local function addSeparator(menu)
    menu:addSeparator()
    local separator = menu:getLastChild()
    separator:setMarginTop(3)
    separator:setMarginBottom(3)
    separator:setMarginLeft(1)
    separator:setMarginRight(0)
end

-- padding: what is left beside the longest option
local function displayMenu(menu, mousePos, minWidth, padding)
    local width = minWidth
    for _, child in ipairs(menu:getChildren()) do
        if child:getText() ~= '' then
            width = math.max(width, child:getTextSize().width + (padding or 18))
        end
    end
    menu:setWidth(width)
    menu:display(mousePos)
end

local function addListOptions(menu)
    menu:addOption(tr('Sort by name'), function()
        sortBy('name')
    end)
    menu:addOption(tr('Sort by type'), function()
        sortBy('type')
    end)
    menu:addOption(tr('Sort by status'), function()
        sortBy('status')
    end)
    if settings.hideOfflineVips then
        menu:addOption(tr('Show offline VIPs'), function()
            hideOffline(false)
        end)
    else
        menu:addOption(tr('Hide offline VIPs'), function()
            hideOffline(true)
        end)
    end

    if settings.showGrouped then
        menu:addOption(tr('Hide groups'), function()
            showGroups(false)
        end)
    else
        menu:addOption(tr('Show groups'), function()
            showGroups(true)
        end)
    end
end

local function addNewOptions(menu)
    menu:addOption(tr('Add new VIP'), function()
        createAddWindow()
    end)
    -- only while the player can still create groups
    if groupsLeft > 0 then
        menu:addOption(tr('Add new group'), function()
            createAddGroupWindow()
        end)
    end
end

function showPanelMenu(mousePos)
    local menu = createMenu()
    addNewOptions(menu)
    addSeparator(menu)
    addListOptions(menu)
    displayMenu(menu, mousePos, PANEL_MENU_WIDTH)
end

function onVipListMousePress(widget, mousePos, mouseButton)
    if mouseButton ~= MouseRightButton then
        return false
    end
    showPanelMenu(mousePos)
    return true
end

function onVipGroupMousePress(widget, mousePos, mouseButton)
    if mouseButton ~= MouseRightButton then
        return false
    end

    local group = widget.group
    local menu = createMenu()
    if group and group.editable then
        menu:addOption(tr('Edit group %s', group.name), function()
            createEditGroupWindow(group.name, group.id)
        end)
        menu:addOption(tr('Remove group %s', group.name), function()
            g_game.editVipGroups(3, group.id, '')
        end)
    end
    addNewOptions(menu)
    addSeparator(menu)
    addListOptions(menu)
    displayMenu(menu, mousePos, ENTRY_MENU_WIDTH)
    return true
end

function onVipListLabelMousePress(widget, mousePos, mouseButton)
    if mouseButton ~= MouseRightButton then
        return false
    end

    local vip = vips[widget.vipId]
    if not vip then
        return true
    end
    local id, name = vip.id, vip.name

    local menu = createMenu()
    menu:addOption(tr('Edit %s', name), function()
        createEditWindow(id)
    end)
    menu:addOption(tr('Remove %s', name), function()
        removeVip(id)
    end)
    if vip.state == VipState.Online then
        menu:addOption(tr('Message to %s', name), function()
            g_game.openPrivateChannel(name)
        end)
    end
    addNewOptions(menu)

    if modules.game_console.getOwnPrivateTab() then
        addSeparator(menu)
        menu:addOption(tr('Invite to private chat'), function()
            g_game.inviteToOwnChannel(name)
        end)
        menu:addOption(tr('Exclude from private chat'), function()
            g_game.excludeFromOwnChannel(name)
        end)
    end

    addSeparator(menu)
    addListOptions(menu)

    addSeparator(menu)
    menu:addOption(tr('Report Name'), function()
        modules.game_bugreport.showNameReport(name)
    end)

    addSeparator(menu)
    menu:addOption(tr('Copy Name'), function()
        g_window.setClipboardText(name)
    end)

    -- the menu of a name is as roomy as the one of a name in the chat
    displayMenu(menu, mousePos, ENTRY_MENU_WIDTH, 49)
    return true
end

-- windows

-- only one window of the list is open at a time: a new one replaces the previous
local function closeWindows()
    destroyAddWindow()
    destroyAddGroupWindow()
    destroyEditWindow()
end

local function createNameWindow(title, question, maxLength, onConfirm, onClose)
    local window = g_ui.displayUI('addvip')
    window:getChildById('title'):setText(title)
    window:getChildById('question'):setText(question)
    local input = window:getChildById('name')
    input:setMaxLength(maxLength)
    input:focus()

    local function confirm()
        local text = input:getText():trim()
        if text ~= '' then
            onConfirm(text)
        end
        onClose()
    end

    window:getChildById('okButton').onClick = confirm
    window:getChildById('cancelButton').onClick = onClose
    window.onEnter = confirm
    window.onEscape = onClose
    window:raise()
    window:focus()
    return window
end

function createAddWindow()
    closeWindows()
    addVipWindow = createNameWindow(tr('Add to VIP list'), tr('Please enter a character name') .. ':',
        MAX_NAME_LENGTH, function(name)
            g_game.addVip(name)
        end, destroyAddWindow)
end

function destroyAddWindow()
    if addVipWindow then
        addVipWindow:destroy()
        addVipWindow = nil
    end
end

function createAddGroupWindow()
    closeWindows()
    if groupsLeft < 1 then
        displayInfoBox(tr('Maximum of User-Created Groups Reached'),
            tr('You have already reached the maximum of groups you can create yourself.'))
        return
    end

    addGroupWindow = createNameWindow(tr('Add VIP Group'), tr('Please enter a group name:'), MAX_GROUP_NAME_LENGTH,
        function(name)
            g_game.editVipGroups(1, 0, name)
        end, destroyAddGroupWindow)
end

function createEditGroupWindow(groupName, groupId)
    closeWindows()
    addGroupWindow = createNameWindow(tr('Edit VIP Group'), tr('Please enter a group name:'), MAX_GROUP_NAME_LENGTH,
        function(name)
            if name ~= groupName then
                g_game.editVipGroups(2, groupId, name)
            end
        end, destroyAddGroupWindow)

    local input = addGroupWindow:getChildById('name')
    input:setText(groupName)
    input:selectAll()
end

function destroyAddGroupWindow()
    if addGroupWindow then
        addGroupWindow:destroy()
        addGroupWindow = nil
    end
end

function destroyEditWindow()
    if iconRadioGroup then
        iconRadioGroup:destroy()
        iconRadioGroup = nil
    end
    if editVipWindow then
        editVipWindow:destroy()
        editVipWindow = nil
    end
end

function createEditWindow(id)
    local vip = vips[id]
    if not vip then
        return
    end

    closeWindows()
    editVipWindow = g_ui.displayUI('editvip')
    editVipWindow:getChildById('title'):setText(tr('Edit VIP'))
    editVipWindow:getChildById('nameLabel'):setText(vip.name)

    local types = editVipWindow:getChildById('types')
    iconRadioGroup = UIRadioGroup.create()
    for i = VipIconFirst, VipIconLast do
        local button = g_ui.createWidget('TibiaVipIconSelectionButton', types)
        button:setId('icon' .. i)
        button.iconId = i
        button:setIconCell(i)
        iconRadioGroup:addWidget(button)
    end
    iconRadioGroup:selectWidget(types:getChildById('icon' .. vip.iconId) or types:getChildById('icon0'))

    local description = editVipWindow:getChildById('descriptionText')
    description:setText(vip.description)

    local notify = editVipWindow:recursiveGetChildById('checkBoxNotify')
    notify:setChecked(vip.notify)

    local groupsPanel = editVipWindow:getChildById('groups')
    for _, group in ipairs(sortedGroups()) do
        local box = g_ui.createWidget('VipGroupBox', groupsPanel)
        box.groupId = group.id
        box:setText(group.name)
        box:setChecked(table.contains(vip.groups, group.id))
    end
    editVipWindow:setHeight(299 + 15 * #groups)

    local function save()
        local current = vips[id]
        if current then
            current.description = description:getText()
            current.iconId = iconRadioGroup:getSelectedWidget().iconId
            current.notify = notify:isChecked()
            current.groups = {}
            for _, box in ipairs(groupsPanel:getChildren()) do
                if box:isChecked() then
                    table.insert(current.groups, box.groupId)
                end
            end

            g_game.editVip(id, current.description, current.iconId, current.notify, current.groups)
            redraw()
        end
        destroyEditWindow()
    end

    editVipWindow:getChildById('okButton').onClick = save
    editVipWindow:getChildById('cancelButton').onClick = destroyEditWindow
    editVipWindow.onEnter = save
    editVipWindow.onEscape = destroyEditWindow
    editVipWindow:raise()
    editVipWindow:focus()
end
