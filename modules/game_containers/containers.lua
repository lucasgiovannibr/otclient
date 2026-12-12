containerSettings = nil

local TITLE_COLOR = '#909090'
local MANUAL_SORT_COLOR = '#c28400' -- measured on the original

-- the server only marks them while the depot search is available, the names do not change
local function isDepotContainer(container)
    if container:hasDepotSearch() then
        return true
    end
    local name = container:getName():lower()
    return name == 'locker' or name == 'depot chest' or name == 'your inbox' or name:find('^depot box ') ~= nil
end

local function updateTitleColor(container)
    local title = container.window and container.window:getChildById('miniwindowTitle')
    if not title then
        return
    end
    -- only the containers that have the sorting menu
    local manual = not isDepotContainer(container) and containerSettings and containerSettings['useManualSortMode'] == 1
    title:setColor(manual and MANUAL_SORT_COLOR or TITLE_COLOR)
end

function updateTitleColors()
    for _, container in pairs(g_game.getContainers()) do
        updateTitleColor(container)
    end
end

local sortConfirm
local menuContainerId -- container whose title bar the menu was opened from

local function closeSortConfirm()
    if sortConfirm and not sortConfirm:isDestroyed() then
        sortConfirm:destroy()
    end
    sortConfirm = nil
end

local markerEvent
local dropMarker -- the slot marked as the place the object goes to

local function markDropSlot(slot, color)
    if dropMarker == slot then
        if slot then
            slot:setBorderColor(color)
        end
        return
    end
    if dropMarker and not dropMarker:isDestroyed() then
        dropMarker:setBorderWidth(0)
    end
    dropMarker = slot
    if slot then
        slot:setBorderColor(color)
        slot:setBorderWidth(1)
    end
end

local function isManualSortContainer(container)
    return not isDepotContainer(container) and containerSettings and containerSettings['useManualSortMode'] == 1
end

-- over a free spot the object goes to the first free slot in the manual sort mode and to the
-- first slot otherwise (forceShowDropMarker of ContainerWidget.qml)
local function dropSlotFor(container, hovered)
    if hovered and hovered.getItem and hovered:getItem() then
        return nil -- an object under the mouse: its own hover outline shows it
    end
    local panel = container.itemsPanel
    if not isManualSortContainer(container) then
        return panel:getChildById('item0')
    end
    for slot = 0, container:getCapacity() - 1 do
        local widget = panel:getChildById('item' .. slot)
        if widget and not widget:getItem() then
            return widget
        end
    end
    return nil
end

-- the outline of the whole container is the TibiaObjectDropArea of the window; this marks the slot
local function updateDropMarker()
    local target
    for _, container in pairs(g_game.getContainers()) do
        local area = container.window and container.window:getChildById('dropArea')
        if area and area:isObjectOver() then
            target = container
            break
        end
    end
    if not target then
        return markDropSlot(nil)
    end
    local hovered = target.itemsPanel:getChildByPos(g_window.getMousePosition())
    local slot = dropSlotFor(target, hovered)
    -- an empty slot under the mouse takes nothing itself
    if hovered and hovered ~= slot and hovered.getItem and not hovered:getItem() then
        hovered:setBorderWidth(0)
    end
    markDropSlot(slot, target:isUnlocked() and '#ffffff' or '#ff0000')
end

function init()
    g_ui.importStyle('container')

    -- Initialize container settings
    containerSettings = g_settings.getNode('containers')
    if not containerSettings then
        containerSettings = {}
        -- Set useManualSortMode as default
        containerSettings['useManualSortMode'] = 1
        -- Set default sorting mode to none
        -- Initialize sorting options
        containerSettings['sortContainersFirst'] = 0
        containerSettings['sortNestedContainers'] = 0
        g_settings.setNode('containers', containerSettings)
    end

    -- Ensure all required settings exist
    if containerSettings['sortNestedContainers'] == nil then
        containerSettings['sortNestedContainers'] = 0
    end
    if containerSettings['sortContainersFirst'] == nil then
        containerSettings['sortContainersFirst'] = 0
    end

    connect(Container, {
        onOpen = onContainerOpen,
        onClose = onContainerClose,
        onSizeChange = onContainerChangeSize,
        onUpdateItem = onContainerUpdateItem
    })
    connect(Game, {
        onGameEnd = clean()
    })

    markerEvent = cycleEvent(updateDropMarker, 30)
    connect(g_game, { onGameEnd = closeSortConfirm })
    initSorting()
    reloadContainers()
end

function terminate()
    removeEvent(markerEvent)
    markerEvent = nil
    disconnect(g_game, { onGameEnd = closeSortConfirm })
    terminateSorting()
    closeSortConfirm()
    markDropSlot(nil)
    disconnect(Container, {
        onOpen = onContainerOpen,
        onClose = onContainerClose,
        onSizeChange = onContainerChangeSize,
        onUpdateItem = onContainerUpdateItem
    })
    disconnect(Game, {
        onGameEnd = clean()
    })
end

function reloadContainers()
    clean()
    for _, container in pairs(g_game.getContainers()) do
        onContainerOpen(container)
    end
end

function clean()
    stopSorting()
    for containerid, container in pairs(g_game.getContainers()) do
        destroy(container)
    end
end

function destroy(container)
    if container.window then
        container.window:destroy()
        container.window = nil
        container.itemsPanel = nil
    end
end

-- the store inbox lists the categories it can show: the menu picks one (0x6E gives them, 0xCC asks)
local function showStoreInboxFilterMenu(widget, container)
    local menu = g_ui.createWidget('PopupMenu')
    menu:setGameMenu(true)
    local current = container:getStoreInboxCategory()
    for _, category in ipairs(container:getStoreInboxCategories()) do
        local id, name = category[1], category[2]
        local option = g_ui.createWidget('ContainersSubMenuOption', menu)
        option:setText(name)
        option:setChecked(id == current)
        option.onCheckChange = function()
            menu:destroy()
            if id ~= current then
                -- a new filter starts on the first page
                g_game.seekInContainerCategory(container:getId(), 0, id)
            end
        end
    end
    local position = widget:getPosition()
    menu:display({ x = position.x + widget:getWidth() / 2 - menu:getWidth(), y = position.y + widget:getHeight() / 2 })
    return true
end

function showContainersContextMenu(widget, mousePos, mouseButton)
    local window = widget
    while window and not window:getId():match('^container%d+$') do
        window = window:getParent()
    end
    menuContainerId = window and tonumber(window:getId():match('%d+'))

    local container = menuContainerId and g_game.getContainer(menuContainerId)
    if container and #container:getStoreInboxCategories() > 0 then
        return showStoreInboxFilterMenu(widget, container)
    end

    local menu = g_ui.createWidget('ContainersSubMenu')
    if not menu then
        return false
    end
    menu:setGameMenu(true)
    for _, choice in ipairs(menu:getChildren()) do
        local choiceId = choice:getId()
        if choiceId and choiceId ~= 'HorizontalSeparator' then
            local widgetClass = choice:getClassName()
            local isSortingAction = choiceId:find('sortAsc') or choiceId:find('sortDesc')
            local isActionButton = isSortingAction or choiceId == 'moveToObtainContainers'
            choice:setEnabled(true)
            choice:setColor('#f7f7f7')
            if isActionButton then
                choice.onClick = function()
                    onContainersMenuAction(choiceId)
                    menu:destroy()
                end
                choice.onMouseRelease = function(widget, mousePos, mouseButton)
                    if mouseButton == MouseLeftButton then
                        onContainersMenuAction(choiceId)
                        menu:destroy()
                        return true
                    end
                    return false
                end
            else
                choice:setChecked(getContainerOptionState(choiceId))
                choice.onCheckChange = function()
                    onContainersMenuAction(choiceId)
                    menu:destroy()
                end
            end
        end
    end
    local buttonPos = widget:getPosition()
    local buttonSize = widget:getSize()
    local menuWidth = menu:getWidth()
    local buttonCenterX = buttonPos.x + buttonSize.width / 2
    local buttonCenterY = buttonPos.y + buttonSize.height / 2
    local menuX = buttonCenterX - menuWidth
    local menuY = buttonCenterY
    menu:display({x = menuX, y = menuY})
    return true
end

function getContainerOptionState(optionId)
    -- Return the current state of container options
    -- These are stored in settings similar to skills module
    if not containerSettings then
        return false
    end

    if optionId == 'sortContainersFirst' then
        return containerSettings['sortContainersFirst'] == 1
    elseif optionId == 'sortNestedContainers' then
        return containerSettings['sortNestedContainers'] == 1
    elseif optionId == 'useManualSortMode' then
        return containerSettings['useManualSortMode'] == 1
    elseif optionId == 'moveNestedContainers' then
        return containerSettings['moveNestedContainers'] == 1
    end
    return false
end

local function applySort(actionId)
    local container = menuContainerId and g_game.getContainer(menuContainerId)
    if not container then
        return
    end

    -- choosing a sorting turns the manual mode off
    if containerSettings['useManualSortMode'] == 1 then
        containerSettings['useManualSortMode'] = 0
        g_settings.setNode('containers', containerSettings)
        updateTitleColors()
    end

    -- "sortAscByName" gives "Name" and ascending
    local order, criterion = actionId:match('^sort(%a-)By(%a+)$')
    startSorting(container, criterion, order == 'Desc', containerSettings['sortContainersFirst'] == 1,
        containerSettings['sortNestedContainers'] == 1)
end

-- texts of client.en.qm (container_confirm_*), broken in lines as the original dialog does
local NESTED_CONFIRM = {
    sort = {
        caption = 'Confirmation to Sort Nested Containers',
        lines = { 'You are about to sort the contents of all containers and',
            'their nested subcontainers. Do you want to proceed?' },
        setting = 'hideNestedSortWarning'
    },
    move = {
        caption = "Confirmation to Move Items to 'Obtain' Containers",
        lines = { 'You are about to move items of all containers and their',
            "nested subcontainers to 'Obtain' containers under Manage",
            'Containers. Do you want to proceed?' },
        setting = 'hideNestedMoveWarning'
    }
}

local function confirmNested(kind, onAccept)
    closeSortConfirm()
    local texts = NESTED_CONFIRM[kind]
    local window = g_ui.createWidget('NestedConfirmWindow', rootWidget)
    sortConfirm = window
    window:setText(tr(texts.caption))
    local lines = {}
    for _, line in ipairs(texts.lines) do
        table.insert(lines, tr(line))
    end
    window:getChildById('message'):setText(table.concat(lines, '\n'))
    -- two lines fit the original size, each further one adds its height
    window:setHeight(window:getHeight() + 13 * (#lines - 2))

    local function accept()
        if window:recursiveGetChildById('dontShowAgain'):isChecked() then
            containerSettings[texts.setting] = 1
            g_settings.setNode('containers', containerSettings)
        end
        closeSortConfirm()
        onAccept()
    end
    window:getChildById('yesButton').onClick = accept
    window:getChildById('noButton').onClick = closeSortConfirm
    window.onEnter = accept
    window.onEscape = closeSortConfirm

    modules.game_interface.blockInterfaceBehind(window)
end

function onContainersMenuAction(actionId)
    local isToggleOption = actionId == 'sortContainersFirst' or actionId == 'sortNestedContainers' or
                          actionId == 'useManualSortMode' or actionId == 'moveNestedContainers'
    local isActionButton = actionId == 'moveToObtainContainers' or actionId:find('sortAsc') or actionId:find('sortDesc')
    if isActionButton then
        -- Handle action buttons (non-toggle actions)
        if actionId == 'moveToObtainContainers' then
            local container = menuContainerId and g_game.getContainer(menuContainerId)
            if not container then
                return
            end
            local nested = containerSettings['moveNestedContainers'] == 1
            local function move()
                -- 0x75 action 1, as the official client (ContainerActionMoveToManagedContainers)
                g_game.moveContainerContentToManaged(container, nested)
            end
            if nested and containerSettings['hideNestedMoveWarning'] ~= 1 then
                confirmNested('move', move)
            else
                move()
            end
            return
        elseif actionId:find('sortAsc') or actionId:find('sortDesc') then
            if containerSettings['sortNestedContainers'] == 1 and containerSettings['hideNestedSortWarning'] ~= 1 then
                confirmNested('sort', function()
                    applySort(actionId)
                end)
            else
                applySort(actionId)
            end
            return
        end
    end

    if isToggleOption then
        -- Toggle options
        local newState = not getContainerOptionState(actionId)

        -- the sorting and moving options count from the next action on

        -- Save the new state to settings
        containerSettings[actionId] = newState and 1 or 0
        g_settings.setNode('containers', containerSettings)
        updateTitleColors()
    end
end

-- names of the quick loot categories (object categories of the server), texts of client.en.qm
local LOOT_CATEGORY_NAMES = {
    [1] = 'Armors', [2] = 'Amulets', [3] = 'Boots', [4] = 'Containers', [5] = 'Decoration', [6] = 'Food',
    [7] = 'Helmets and Hats', [8] = 'Legs', [9] = 'Others', [10] = 'Potions', [11] = 'Rings', [12] = 'Runes',
    [13] = 'Shields', [14] = 'Tools', [15] = 'Valuables', [16] = 'Weapons: Ammo', [17] = 'Weapons: Axes',
    [18] = 'Weapons: Clubs', [19] = 'Weapons: Distance', [20] = 'Weapons: Swords', [21] = 'Weapons: Wands',
    [22] = 'Premium Scrolls', [23] = 'Tibia Coins', [24] = 'Creature Products', [25] = 'Quivers',
    [27] = 'Weapons: Fist', [30] = 'Gold', [31] = 'Unassigned'
}

local function categoryList(flags)
    local names = {}
    for category = 0, 31 do
        if bit.band(flags, bit.lshift(1, category)) ~= 0 then
            table.insert(names, tr(LOOT_CATEGORY_NAMES[category] or '(Unknown)'))
        end
    end
    return names
end

-- the managed container marker (loot or obtain container) and the one of wrapped items, at the
-- bottom right of the slot or at its top right when the slot shows a count (ContainerSlot.qml)
local function updateSlotMarker(itemWidget, item)
    local marker = itemWidget:getChildById('slotMarker')
    local tooltip, image
    if item then
        if item:getDecoKitItemId() > 0 then
            image = '/images/game/containers/icon-boxed'
            tooltip = tr('Wrapped Item')
        elseif item:isContainer() then
            local parts = {}
            local loot = categoryList(item:getLootContainerFlags())
            if #loot > 0 then
                table.insert(parts, tr('Loot container for:') .. '\n' .. table.concat(loot, '\n'))
            end
            local obtain = categoryList(item:getObtainContainerFlags())
            if #obtain > 0 then
                -- ASSUMED(15.40): both lists in one tooltip when the container is used for both
                table.insert(parts, tr('Obtain container for:') .. '\n' .. table.concat(obtain, '\n'))
            end
            if #parts > 0 then
                image = '/images/game/containers/icon-loot-container'
                tooltip = table.concat(parts, '\n\n')
            end
        end
    end

    if not image then
        if marker then
            marker:destroy()
        end
        return
    end
    if not marker then
        marker = g_ui.createWidget('ContainerSlotMarker', itemWidget)
    end
    marker:setImageSource(image)
    marker:setTooltip(tooltip)
    local counted = item:isStackable() and item:getCount() > 1
    marker:breakAnchors()
    marker:addAnchor(AnchorRight, 'parent', AnchorRight)
    marker:addAnchor(counted and AnchorTop or AnchorBottom, 'parent', counted and AnchorTop or AnchorBottom)
end

local function setSlotItem(itemWidget, item)
    itemWidget:setItem(item)
    ItemsDatabase.setRarityItem(itemWidget, item)
    ItemsDatabase.setTier(itemWidget, item)
    itemWidget:setShowDuration(modules.client_options.getOption('showExpiryInContainers'))
    itemWidget:setShowCharges(modules.client_options.getOption('showExpiryInContainers'))
    updateSlotMarker(itemWidget, item)
end

function refreshContainerItems(container)
    for slot = 0, container:getCapacity() - 1 do
        setSlotItem(container.itemsPanel:getChildById('item' .. slot), container:getItem(slot))
    end

    if container:hasPages() then
        refreshContainerPages(container)
    end
end

-- TibiaSidebarWidget.qml: [icon][caption][search][menu] 4 [up][min/max][close], 12x12 buttons touching inside
-- each group, 4 px between groups, 3 px from the right border. The lock is an OTClient extra (no lock in the
-- official sidebar widget): its own group, 4 px to the left of the others
function layoutTitleButtons(containerWindow)
    local groups = { { 'upButton', 'minimizeButton', 'closeButton' }, { 'searchButton', 'contextMenuButton' },
        { 'lockButton' } }
    local anchor = nil
    for _, group in ipairs(groups) do
        local first = true
        for i = #group, 1, -1 do
            local button = containerWindow:recursiveGetChildById(group[i])
            if button and button:isExplicitlyVisible() and group[i] ~= 'closeButton' then
                button:breakAnchors()
                button:addAnchor(AnchorTop, anchor or 'closeButton', AnchorTop)
                button:addAnchor(AnchorRight, anchor or 'closeButton', AnchorLeft)
                button:setMarginTop(0)
                -- the right edge is inclusive: margin 1 touches, margin 5 leaves the 4 px of the official layout
                button:setMarginRight((first and anchor and group[1] ~= 'upButton') and 5 or 1)
                anchor = button:getId()
                first = false
            elseif group[i] == 'closeButton' then
                anchor = 'closeButton'
            end
        end
    end
end

function toggleContainerPages(containerWindow, pages)
    local scrollbar = containerWindow:getChildById('miniwindowScrollBar')
    local pagePanel = containerWindow:getChildById('pagePanel')
    local separator = containerWindow:getChildById('separator')
    local contentsPanel = containerWindow:getChildById('contentsPanel')
    local upButton = containerWindow:getChildById('upButton')
    local contextMenuButton = containerWindow:recursiveGetChildById('contextMenuButton')
    local lockButton = containerWindow:recursiveGetChildById('lockButton')
    local minimizeButton = containerWindow:recursiveGetChildById('minimizeButton')

    if pages then
        -- When pages are visible, the scrollbar goes from below the header to the separator
        scrollbar:breakAnchors()
        scrollbar:addAnchor(AnchorTop, 'parent', AnchorTop)
        scrollbar:addAnchor(AnchorRight, 'parent', AnchorRight)
        scrollbar:addAnchor(AnchorBottom, 'separator', AnchorTop)
        scrollbar:setMarginTop(16)
        scrollbar:setMarginRight(4)
        scrollbar:setMarginBottom(1)

        -- Content panel anchors to separator when pages are visible
        contentsPanel:breakAnchors()
        contentsPanel:addAnchor(AnchorTop, 'miniwindowTopBar', AnchorBottom)
        contentsPanel:addAnchor(AnchorLeft, 'parent', AnchorLeft)
        contentsPanel:addAnchor(AnchorRight, 'miniwindowScrollBar', AnchorLeft)
        contentsPanel:addAnchor(AnchorBottom, 'separator', AnchorTop)
        contentsPanel:setMarginLeft(3)
        contentsPanel:setMarginBottom(1)
        contentsPanel:setMarginTop(-2)
        contentsPanel:setMarginRight(1)
    else
        -- When pages are hidden, use normal bottom anchor
        scrollbar:breakAnchors()
        scrollbar:addAnchor(AnchorTop, 'parent', AnchorTop)
        scrollbar:addAnchor(AnchorRight, 'parent', AnchorRight)
        scrollbar:addAnchor(AnchorBottom, 'parent', AnchorBottom)
        scrollbar:setMarginTop(16)
        scrollbar:setMarginRight(4)
        scrollbar:setMarginBottom(3)

        -- Content panel extends to bottom when pages are hidden
        contentsPanel:breakAnchors()
        contentsPanel:addAnchor(AnchorTop, 'miniwindowTopBar', AnchorBottom)
        contentsPanel:addAnchor(AnchorLeft, 'parent', AnchorLeft)
        contentsPanel:addAnchor(AnchorRight, 'miniwindowScrollBar', AnchorLeft)
        contentsPanel:addAnchor(AnchorBottom, 'parent', AnchorBottom)
        contentsPanel:setMarginLeft(3)
        contentsPanel:setMarginBottom(3)
        contentsPanel:setMarginTop(-2)
        contentsPanel:setMarginRight(1)
    end

    layoutTitleButtons(containerWindow)

    -- the padding clips the items: with the footer, the smallest window has no room to spare
    contentsPanel:setPaddingBottom(pages and 2 or 8)

    pagePanel:setVisible(pages)
    separator:setVisible(pages)
end

-- cut by width: the room left depends on how many buttons the title bar shows
local function setContainerTitle(containerWindow, titleWidget, name)
    local leftmost = containerWindow:getWidth()
    for _, id in ipairs({ 'searchButton', 'lockButton', 'contextMenuButton', 'upButton', 'minimizeButton' }) do
        local button = containerWindow:recursiveGetChildById(id)
        if button and button:isExplicitlyVisible() and button:getX() > containerWindow:getX() then
            leftmost = math.min(leftmost, button:getX() - containerWindow:getX())
        end
    end
    local room = leftmost - titleWidget:getMarginLeft() - 2
    titleWidget:setMarginRight(containerWindow:getWidth() - leftmost + 2)

    local length = #name
    titleWidget:setText(name)
    while room > 0 and length > 1 and titleWidget:getTextSize().width > room do
        length = length - 1
        titleWidget:setText(name:sub(1, length) .. '...')
    end
end

-- depot containers show only the search, parent, minimize and close buttons
local function setupDepotSearchButton(containerWindow, hasDepotSearch, isDepot)
    local searchButton = containerWindow:getChildById('searchButton')
    searchButton:setVisible(hasDepotSearch)

    local lockButton = containerWindow:recursiveGetChildById('lockButton')
    if not isDepot then
        -- the window may have shown a depot container before
        if containerWindow.hidLockForDepot and lockButton then
            lockButton:setVisible(true)
        end
        containerWindow.hidLockForDepot = nil
        return
    end

    if lockButton and lockButton:isExplicitlyVisible() then
        lockButton:setVisible(false)
        containerWindow.hidLockForDepot = true
    end
    local contextMenuButton = containerWindow:recursiveGetChildById('contextMenuButton')
    if contextMenuButton then
        contextMenuButton:setVisible(false)
    end
    if not hasDepotSearch then
        return
    end

    searchButton.onClick = function()
        if modules.game_depotsearch then
            modules.game_depotsearch.toggle()
        end
    end
end

function refreshContainerPages(container)
    local currentPage = 1 + math.floor(container:getFirstIndex() / container:getCapacity())
    local pages = 1 + math.floor(math.max(0, (container:getSize() - 1)) / container:getCapacity())
    container.window:recursiveGetChildById('pageLabel'):setText(string.format('Page %i of %i', currentPage, pages))

    local prevPageButton = container.window:recursiveGetChildById('prevPageButton')
    local nextPageButton = container.window:recursiveGetChildById('nextPageButton')

    -- If there's only one page, hide both navigation buttons
    if pages == 1 then
        prevPageButton:setVisible(false)
        nextPageButton:setVisible(false)
    else
        -- Multiple pages logic
        if currentPage == 1 then
            -- Hide the back button when on the first page of multiple pages
            prevPageButton:setVisible(false)
        else
            prevPageButton:setVisible(true)
            prevPageButton:setEnabled(true)
            prevPageButton.onClick = function()
                -- Store current height before page change
                local currentHeight = container.window:getHeight()
                container.window.preservedHeight = currentHeight
                g_game.seekInContainer(container:getId(), container:getFirstIndex() - container:getCapacity())
            end
        end

        if currentPage >= pages then
            nextPageButton:setVisible(false)
        else
            nextPageButton:setVisible(true)
            nextPageButton:setEnabled(true)
            nextPageButton.onClick = function()
                -- Store current height before page change
                local currentHeight = container.window:getHeight()
                container.window.preservedHeight = currentHeight
                g_game.seekInContainer(container:getId(), container:getFirstIndex() + container:getCapacity())
            end
        end
    end
end

local function keepSmallestHeight(containerWindow)
    local smallest = containerWindow.smallestHeight
    if smallest and not containerWindow:isOn() and containerWindow:getHeight() < smallest then
        containerWindow:setHeight(smallest)
    end
end

function onContainerOpen(container, previousContainer)
    local containerWindow
    -- the server sends the whole container again when items are moved into it (and on page
    -- changes): the window the player sized stays as it is
    local resent = previousContainer ~= nil and previousContainer.window ~= nil and
        previousContainer:getName() == container:getName() and
        previousContainer:getContainerItem():getId() == container:getContainerItem():getId()
    -- a window that is reused (going in, back, or resent) keeps the size it has
    local keptHeight, keptSmallest, keptScroll
    if previousContainer ~= nil and previousContainer.window ~= nil then
        keptHeight = previousContainer.window:getHeight()
        keptSmallest = previousContainer.window.smallestHeight
        if resent then
            keptScroll = previousContainer.window:getChildById('miniwindowScrollBar'):getValue()
        end
        -- the option asks for every row of each container that gets opened
        if not resent and modules.client_options.getOption('openMaximized') then
            keptHeight = nil
        end
    end
    if previousContainer then
        containerWindow = previousContainer.window
        previousContainer.window = nil
        previousContainer.itemsPanel = nil
    else
        containerWindow = g_ui.createWidget('ContainerWindow')
    end
    containerWindow:setId('container' .. container:getId())
    local containerPanel = containerWindow:getChildById('contentsPanel')
    local containerItemWidget = containerWindow:getChildById('containerItemWidget')
    containerWindow.onClose = function()
        g_game.close(container)
        containerWindow:hide()
    end

    -- this disables scrollbar auto hiding
    local scrollbar = containerWindow:getChildById('miniwindowScrollBar')
    scrollbar:mergeStyle({
        ['$!on'] = {}
    })

    -- Scrollbar positioning will be handled by toggleContainerPages function

    local upButton = containerWindow:getChildById('upButton')
    upButton.onClick = function()
        g_game.openParent(container)
    end
    -- the server says the locker has a parent (the tile), the official client shows no button there
    local isLocker = container:getName():lower() == 'locker'
    upButton:setVisible(container:hasParent() and not isLocker)

    -- Add minimize/maximize event handlers to manage pagePanel visibility
    containerWindow.onMinimize = function()
        local pagePanel = containerWindow:getChildById('pagePanel')
        if pagePanel and pagePanel:isVisible() then
            pagePanel.wasVisibleBeforeMinimize = true
            pagePanel:setVisible(false)
        end
    end

    containerWindow.onMaximize = function()
        keepSmallestHeight(containerWindow)
        local pagePanel = containerWindow:getChildById('pagePanel')
        if pagePanel and pagePanel.wasVisibleBeforeMinimize then
            pagePanel:setVisible(true)
            pagePanel.wasVisibleBeforeMinimize = nil
        end
    end

    -- Hide toggleFilterButton and adjust button positioning
    local toggleFilterButton = containerWindow:recursiveGetChildById('toggleFilterButton')
    if toggleFilterButton then
        toggleFilterButton:setVisible(false)
        toggleFilterButton:setOn(false)
    end

    -- Hide newWindowButton
    local newWindowButton = containerWindow:recursiveGetChildById('newWindowButton')
    if newWindowButton then
        newWindowButton:setVisible(false)
    end

    local contextMenuButton = containerWindow:recursiveGetChildById('contextMenuButton')
    local lockButton = containerWindow:recursiveGetChildById('lockButton')
    local minimizeButton = containerWindow:recursiveGetChildById('minimizeButton')

    -- Make sure contextMenuButton is visible
    if contextMenuButton then
        contextMenuButton:setVisible(true)
    end

    if contextMenuButton and minimizeButton then
        -- the official button only has a tooltip when it filters the store inbox
        contextMenuButton:setTooltip(#container:getStoreInboxCategories() > 0 and
            tr('Click here to set filters for your Store inbox.') or '')

        -- Add onClick handler for context menu
        contextMenuButton.onClick = function(widget, mousePos, mouseButton)
            return showContainersContextMenu(widget, mousePos, mouseButton)
        end
    end

    local name = container:getName()
    name = name:sub(1, 1):upper() .. name:sub(2)
    if isDepotContainer(container) then
        -- "your inbox" is shown as "Your Inbox"
        name = name:gsub('(%s)(%a)', function(space, letter) return space .. letter:upper() end)
    end

    -- Set the title in the new miniwindowTitle element
    local titleWidget = containerWindow:getChildById('miniwindowTitle')
    if titleWidget then
        titleWidget:setText(name)
    else
        -- Fallback to old method if miniwindowTitle doesn't exist
        containerWindow:setText(name)
    end

    containerItemWidget:setItem(container:getContainerItem())
    containerItemWidget:setPhantom(true)

    containerPanel:destroyChildren()
    for slot = 0, container:getCapacity() - 1 do
        local itemWidget = g_ui.createWidget('Item', containerPanel)
        itemWidget:setId('item' .. slot)
        setSlotItem(itemWidget, container:getItem(slot))
        itemWidget:setMargin(0)
        itemWidget.position = container:getSlotPosition(slot)

        if not container:isUnlocked() then
            itemWidget:setBorderColor('#ff0000')
        end
    end

    container.window = containerWindow
    container.itemsPanel = containerPanel
    updateTitleColor(container)

    toggleContainerPages(containerWindow, container:hasPages())
    refreshContainerPages(container)
    setupDepotSearchButton(containerWindow, container:hasDepotSearch(), isDepotContainer(container))
    layoutTitleButtons(containerWindow)

    local layout = containerPanel:getLayout()
    local cellSize = layout:getCellSize()
    local step = cellSize.height + layout:getCellSpacing()
    local numLines = math.max(layout:getNumLines(), 1)
    -- ContainerWidget.qml: header 15 + bottom border 4, content margins 4 (top) and 6 (bottom), rows of
    -- 37 and the page footer of 24. The smallest window shows one row without the bottom margin
    -- (60, 84 with pages); n rows take n*37+29 (n*37+53 with pages)
    local footerHeight = container:hasPages() and 24 or 0
    local smallestHeight = step + 4 + 19 + footerHeight
    local function windowHeightFor(rows)
        return math.max(rows * step + 10 + 19 + footerHeight, smallestHeight)
    end
    local frameHeight = containerPanel:getMarginTop() + containerPanel:getMarginBottom() +
        containerPanel:getPaddingTop() + containerPanel:getPaddingBottom()
    containerWindow:setContentMinimumHeight(cellSize.height)

    local resizeBorder = containerWindow:getChildById('bottomResizeBorder')
    if resizeBorder then
        resizeBorder:setMinimum(smallestHeight)
        resizeBorder:setMaximum(windowHeightFor(numLines))
    end
    -- Enables dragging only when mouse press occurs within window bounds (with tolerance margins)
    -- and not over the containerPanel child widget
    -- On Drop: When an item is dropped, it is placed at the nearest valid parent location, such as in a grid.
    local TOLERANCE_HORIZONTAL = 5
    local TOLERANCE_VERTICAL = 2
    local function isLocked()
        local lockButton = containerWindow:getChildById('lockButton')
        return lockButton ~= nil and lockButton:isOn()
    end
    containerWindow.onMousePress = function(widget, mousePos, mouseButton)
        if mouseButton ~= MouseLeftButton then
            return false
        end
        local winX, winY = containerWindow:getX(), containerWindow:getY()
        local winW, winH = containerWindow:getWidth(), containerWindow:getHeight()
        local inBounds = mousePos.x >= winX + TOLERANCE_HORIZONTAL and
                        mousePos.x <= winX + winW - TOLERANCE_HORIZONTAL and
                        mousePos.y >= winY + TOLERANCE_VERTICAL and
                        mousePos.y <= winY + winH - TOLERANCE_VERTICAL
        containerWindow:setDraggable(not isLocked() and inBounds and
            containerWindow:getChildByPos(mousePos) ~= containerPanel)
        return inBounds
    end
    containerWindow.onMouseRelease = function(widget, mousePos, mouseButton)
        containerWindow:setDraggable(not isLocked())
    end
    local locked = not container:isUnlocked()
    containerWindow:getChildById('dropArea'):setAccepts(not locked)
    containerWindow.onDrop = function(container, widget, mousePos)
        markDropSlot(nil)
        if locked then
            return true
        end
        if containerPanel:getChildByPos(mousePos) then
            return false
        end
        local child = containerPanel:getNearestChild(mousePos)
        if child then
            child:onDrop(widget, mousePos, true)
        end
    end

    if not previousContainer then
        local panel = modules.game_interface.findContentPanelAvailable(containerWindow, cellSize.height)
        panel:addChild(containerWindow)
        -- a new window flashes once; one that is reused (going in, back, resent) does not
        containerWindow:highlightFlash()
    end

    if not keptHeight then
        -- Always set the content height based on the current container's content, with a minimum of one row
        -- as tall as the filled rows (an empty container opens in the smallest window)
        local function showLines(lines)
            containerWindow:setContentHeight(windowHeightFor(lines) - frameHeight)
        end
        if modules.client_options.getOption('openMaximized') then
            showLines(math.max(layout:getNumLines(), 1))
        else
            local numColumns = math.max(layout:getNumColumns(), 1)
            showLines(math.ceil(container:getItemsCount() / numColumns))
        end
    end

    containerWindow:setup()
    -- a window reused from a shorter container (the inbox opened inside the locker) kept
    -- its height, which cut the first row: never below the smallest size of this one
    containerWindow.smallestHeight = smallestHeight
    if keptHeight and not containerWindow:isOn() then
        -- with or without the page footer the same rows stay visible; never taller than
        -- the new content
        local height = keptHeight + smallestHeight - (keptSmallest or smallestHeight)
        local resizeBorder = containerWindow:getChildById('bottomResizeBorder')
        if resizeBorder then
            height = math.min(height, math.max(resizeBorder:getMaximum(), smallestHeight))
        end
        containerWindow:setHeight(height)
        if keptScroll then
            -- the scroll range only exists after the items are laid out
            addEvent(function()
                if not containerWindow:isDestroyed() then
                    containerWindow:getChildById('miniwindowScrollBar'):setValue(keptScroll)
                end
            end)
        end
    end
    keepSmallestHeight(containerWindow)
    setupDepotSearchButton(containerWindow, container:hasDepotSearch(), isDepotContainer(container))
    layoutTitleButtons(containerWindow)
    if titleWidget then
        -- the buttons are only in place after the layout pass
        addEvent(function()
            if not containerWindow:isDestroyed() then
                setContainerTitle(containerWindow, titleWidget, name)
            end
        end)
    end

end

function onContainerClose(container)
    destroy(container)
end

function onContainerChangeSize(container, size)
    if not container.window then
        return
    end

    -- Store the current height if one was preserved from page navigation
    local preservedHeight = container.window.preservedHeight

    refreshContainerItems(container)

    -- Restore the preserved height if it exists (from page switching)
    if preservedHeight then
        container.window:setHeight(preservedHeight)
        container.window.preservedHeight = nil -- Clear the preserved height
    end
end

function onContainerUpdateItem(container, slot, item, oldItem)
    if not container.window then
        return
    end
    setSlotItem(container.itemsPanel:getChildById('item' .. slot), item)

    -- Note: Removed automatic re-sorting to prevent interference with manual item movement
    -- Sorting should only happen when explicitly requested by the user
end
