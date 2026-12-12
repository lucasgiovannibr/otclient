local standModeBox
local chaseModeBox
local optionsAmount = 0
local specialsAmount = 0
local storeAmount = 0

local chaseModeRadioGroup
local controlButton1400 = nil
local optionPanel = nil
local buttonConfigs = {}
local buttonOrder = {}
local COLORS = {
    BASE_1 = "#484848",
    BASE_2 = "#414141",
    FOCUS = "#585858"
}

-- names shown in Options > Interface > Control Buttons (button tooltips carry
-- shortcuts and verbs like "Open ... dialog", so they are not used as is)
local CONTROL_BUTTON_NAMES = {
    skillsButton = 'Skills',
    battleButton = 'Battle List',
    partyListButton = 'Party List',
    socialButton = 'Social',
    vipListButton = 'VIP List',
    spelllistButton = 'Spell List',
    wheelButton = 'Wheel of Destiny',
    questLogButton = 'Quest Log',
    QuestLogTracker = 'Quest Tracker',
    unjustifiedPointsButton = 'Unjustified Points',
    preyButton = 'Prey Dialog',
    preyTrackerButton = 'Prey Tracker',
    taskboardTrackerButton = 'Kill Tracker',
    taskHuntButton = 'Task Board',
    rewardWall = 'Reward Wall',
    analyzerButton = 'Analytics Selector',
    compendiumButton = 'Compendium',
    CyclopediaButton = 'Cyclopedia',
    bosstiary = 'Bosstiary',
    bossSlot = 'Boss Slots',
    bosstiarytrackerButton = 'Bosstiary Tracker',
    trackerButton = 'Bestiary Tracker',
    imbuementTrackerButton = 'Imbuement Tracker',
    ForgeButton = 'Exaltation Forge',
    ProficiencyButton = 'Weapon Proficiency',
    controButtons = 'Manage Control Buttons',
    highscore = 'Highscores'
}

local function controlButtonName(id, tooltip)
    -- other buttons: the tooltip without its shortcut
    local name = CONTROL_BUTTON_NAMES[id]
    if name then
        return tr(name)
    end
    return (tostring(tooltip or id):gsub('%s*%b()%s*$', ''))
end

local PANEL_CONSTANTS = {
    ICON_WIDTH = 18,
    ICON_HEIGHT = 18,
    MAX_ICONS_PER_ROW = {
        OPTIONS = 5,
        SPECIALS = 2,
        STORE = 1
    },
    MULTI_STORE_HEIGHT = 20,
    -- measured on the official 15.40 client: 4px above the Store button, 5px between it and the
    -- first row of buttons, rows 22px apart, 2px under the last row
    MARGIN_TOP = 4,
    MARGIN_BUTTONS = 5,
    ROW_STEP = 22,
    ROW_SPACING = 2,
    MARGIN_BOTTOM = 2
}

local optionsShrink = false

local function countVisibleIcons(panel)
    local icon_count = 0
    for _, icon in ipairs(panel:getChildren()) do
        if icon:isExplicitlyVisible() then
            icon_count = icon_count + 1
        end
    end
    return icon_count
end

local function rowsHeight(panel, max_icons_per_row)
    local rows = math.ceil(countVisibleIcons(panel) / max_icons_per_row)
    if rows == 0 then
        return 0
    end
    return rows * PANEL_CONSTANTS.ROW_STEP - PANEL_CONSTANTS.ROW_SPACING
end

local function optionsPanelHeight(panel)
    local store_count = countVisibleIcons(panel.onPanel.store)
    local store_height = PANEL_CONSTANTS.MULTI_STORE_HEIGHT
    if panel:isOn() and store_count > 1 then
        store_height = store_count * PANEL_CONSTANTS.MULTI_STORE_HEIGHT + (store_count - 1) * 2
    end
    panel.onPanel.store:setHeight(store_height)

    local height = PANEL_CONSTANTS.MARGIN_TOP + store_height + PANEL_CONSTANTS.MARGIN_BOTTOM
    if panel:isOn() then
        local buttons_height = math.max(rowsHeight(panel.onPanel.options, PANEL_CONSTANTS.MAX_ICONS_PER_ROW.OPTIONS),
            rowsHeight(panel.onPanel.specials, PANEL_CONSTANTS.MAX_ICONS_PER_ROW.SPECIALS))
        if buttons_height > 0 then
            height = height + PANEL_CONSTANTS.MARGIN_BUTTONS + buttons_height
        end
    end
    return height
end

-- Order of the blocks (TibiaSidebarPanel), which the user changes by dragging them
local PANEL_ORDER = { 'mainmappanel', 'mainhealthmanapanel', 'maininventorypanel', 'mainoptionspanel' }

local function savePanelOrder(container)
    local order = {}
    for _, panel in ipairs(container:getChildren()) do
        table.insert(order, panel:getId())
    end
    g_settings.setList('main_panel_order', order)
end

-- modules put their block back (login, extended view, language change) without knowing the chosen order
local function applyPanelOrder(container)
    container.onSidebarPanelsReordered = savePanelOrder
    if container:getChildById('sidebarPanelSlot') then
        return -- a block is being dragged
    end
    local order = g_settings.getList('main_panel_order') or {}
    for _, id in ipairs(PANEL_ORDER) do
        if not table.contains(order, id) then
            table.insert(order, id)
        end
    end
    local index = 1
    for _, id in ipairs(order) do
        local panel = container:getChildById(id)
        if panel then
            if container:getChildIndex(panel) ~= index then
                container:moveChildToIndex(panel, index)
            end
            index = index + 1
        end
    end
end

function reloadMainPanelSizes()
    local main_panel = modules.game_interface.getMainRightPanel()
    local right_panel = modules.game_interface.getRightPanel()
    if not main_panel or not right_panel then
        return
    end
    applyPanelOrder(main_panel)
    -- 2px: bottom line of the side panel frame (the official client shows it under the last row)
    local total_height = 2
    for _, panel in ipairs(main_panel:getChildren()) do
        if panel.panelHeight ~= nil then
            if panel:isVisible() then
                local height = panel.panelHeight
                if panel:getId() == 'mainoptionspanel' then
                    height = optionsPanelHeight(panel)
                end
                panel:setHeight(height)
                total_height = total_height + height
            else
                panel:setHeight(0)
            end
        end
    end
    main_panel:setHeight(total_height)
    right_panel:fitAll()
end

-- Official client: the menu button gets the golden frame while the control buttons are hidden and one of
-- them is highlighted (something new to see in that feature). Modules only show/hide the "highlight" child
-- of their MainToggleButton; this follows them.
function updateResizerHighlight()
    local ui = optionsController and optionsController.ui
    if not ui then
        return
    end
    local pending = false
    if optionsShrink then
        for _, panel in ipairs({ ui.onPanel.options, ui.onPanel.specials }) do
            for _, button in ipairs(panel:getChildren()) do
                local highlight = button:getChildById('highlight')
                if highlight and highlight:isExplicitlyVisible() and button:isExplicitlyVisible() then
                    pending = true
                end
            end
        end
    end
    ui.onPanel.resizerHighlight:setVisible(pending)
end

local function refreshOptionsSizes()
    local ui = optionsController.ui
    ui:setOn(not optionsShrink)
    ui.onPanel.resizer:setOn(not optionsShrink)
    ui.onPanel.options:setVisible(not optionsShrink)
    ui.onPanel.specials:setVisible(not optionsShrink)
    ui.onPanel.separator:setVisible(not optionsShrink)
    updateResizerHighlight()
    reloadMainPanelSizes()
end

-- Control buttons: what the user chose in Options > Interface > Control Buttons (which buttons are shown and
-- in which order) is applied here, whenever a button is created, and not only at login: modules create and
-- destroy their buttons at any time (login, version features, language change reloads every module).
-- A button is drawn when the module wants it (moduleVisible) and the user did not hide it.
local refreshEvent = nil

local function isUserVisible(id)
    local config = buttonConfigs[id]
    return not config or config.visible ~= false
end

local function applyButtonVisibility(button)
    button.rawSetVisible(button, button.moduleVisible ~= false and isUserVisible(button:getId()))
end

-- a button the user can see in the lists: it exists and its module did not hide it
local function listedButton(id)
    local button = optionsController.ui.onPanel.options:getChildById(id)
    if button and button.moduleVisible ~= false then
        return button
    end
end

local function refreshButtons()
    local optionsPanel = optionsController.ui.onPanel.options
    for _, button in ipairs(optionsPanel:getChildren()) do
        local id = button:getId()
        if not buttonConfigs[id] then
            buttonConfigs[id] = { visible = true }
        end
        buttonConfigs[id].tooltip = button:getTooltip() or id
        if button.rawSetVisible then
            applyButtonVisibility(button)
        end
    end
    reorderButtons()
    if optionPanel then
        updateDisplayedButtonsList()
        updateAvailableButtonsList()
    end
    refreshOptionsSizes()
end

local function scheduleButtonsRefresh()
    if refreshEvent then
        return
    end
    refreshEvent = addEvent(function()
        refreshEvent = nil
        if optionsController.ui and not optionsController.ui:isDestroyed() then
            refreshButtons()
        end
    end)
end

-- the saved order only has what the user ordered; before changing it, complete it with the buttons shown now
local function materializeOrder()
    for _, button in ipairs(optionsController.ui.onPanel.options:getChildren()) do
        local id = button:getId()
        if isUserVisible(id) and not table.find(buttonOrder, id) then
            table.insert(buttonOrder, id)
        end
    end
end

local function createButton_large(id, description, image, callback, special, front)
    local panel = optionsController.ui.onPanel.store

    storeAmount = storeAmount + 1

    local button = panel:getChildById(id)
    if not button then
        button = g_ui.createWidget('largeToggleButton')
        if front then
            panel:insertChild(1, button)
        else
            panel:addChild(button)
        end
    end
    button:setId(id)
    button:setTooltip(description)
    button:setImageSource(image)
    button:setImageClip('0 0 108 20')
    button.onMouseRelease = function(widget, mousePos, mouseButton)
        if widget:containsPoint(mousePos) and mouseButton ~= MouseMidButton then
            callback()
            return true
        end
    end

    return button
end

local function createButton(id, description, image, callback, special, front, index)
    local panel
    if special then
        panel = optionsController.ui.onPanel.specials
        specialsAmount = specialsAmount + 1
    else
        panel = optionsController.ui.onPanel.options
        optionsAmount = optionsAmount + 1
    end

    local button = panel:getChildById(id)
    if not button then
        button = g_ui.createWidget('MainToggleButton')
        if front then
            panel:insertChild(1, button)
        else
            panel:addChild(button)
        end
        local highlight = button:getChildById('highlight')
        if highlight then
            -- setVisible of a child of a hidden panel does not fire onVisibilityChange: hook the call
            local setVisible = highlight.setVisible
            highlight.setVisible = function(widget, visible)
                setVisible(widget, visible)
                updateResizerHighlight()
            end
            highlight.show = function(widget) widget:setVisible(true) end
            highlight.hide = function(widget) widget:setVisible(false) end
        end
        if not special then
            -- modules show/hide their button with the usual calls; the user choice is applied on top
            button.rawSetVisible = button.setVisible
            button.moduleVisible = true
            button.setVisible = function(widget, visible)
                widget.moduleVisible = visible and true or false
                applyButtonVisibility(widget)
                scheduleButtonsRefresh()
            end
            button.show = function(widget) widget:setVisible(true) end
            button.hide = function(widget) widget:setVisible(false) end
            button.onDestroy = function() scheduleButtonsRefresh() end
        end
    end

    button:setId(id)
    button:setTooltip(description)
    button:setSize('20 20')
    button:setImageSource(image)
    button:setImageClip('0 0 20 20')
    button.onMouseRelease = function(widget, mousePos, mouseButton)
        if widget:containsPoint(mousePos) and mouseButton ~= MouseMidButton then
            callback()
            return true
        end
    end
    if not button.index and type(index) == 'number' then
        button.index = index or 1000
    end

    if special then
        refreshOptionsSizes()
    else
        applyButtonVisibility(button)
        scheduleButtonsRefresh()
    end
    return button
end

optionsController = Controller:new()
optionsController:setUI('mainoptionspanel', modules.game_interface.getMainRightPanel())

function optionsController:onInit()
    createButton_large('Store shop', tr('Store shop'), '/images/options/store_large', toggleStore,
    false, 8)
    optionsController:registerEvents(g_game, { onStoreButtonIndicators = onStoreButtonIndicators })

    local config = loadButtonConfig()
    buttonConfigs = config.buttons or {}
    buttonOrder = config.order or {}

    if not optionPanel then
        optionPanel = g_ui.loadUI('option_control_buttons', modules.client_options:getPanel())
        modules.client_options.addButton("Interface", "Control Buttons", optionPanel, function() initControlButtons() end)
    end
end

-- Official 0x19 (15.40): flags "sale" / "new" over the Store button. The corner triangles of the Store list are
-- reused here; their place on the button (new at the left corner, sale at the right one) is ASSUMED(15.40).
local function setStoreButtonFlag(button, id, source, visible, left)
    local flag = button:getChildById(id)
    if not flag then
        flag = g_ui.createWidget('UIWidget', button)
        flag:setId(id)
        flag:setSize({ width = 20, height = 20 })
        flag:setImageSource(source)
        flag:setPhantom(true)
        flag:addAnchor(AnchorTop, 'parent', AnchorTop)
        flag:addAnchor(left and AnchorLeft or AnchorRight, 'parent', left and AnchorLeft or AnchorRight)
    end
    flag:setVisible(visible)
end

function onStoreButtonIndicators(isSale, isNew)
    local button = optionsController.ui and optionsController.ui.onPanel.store:getChildById('Store shop')
    if not button then
        return
    end
    setStoreButtonFlag(button, 'flagNew', '/game_store/images/button-store-new', isNew, true)
    setStoreButtonFlag(button, 'flagSale', '/game_store/images/button-store-sale', isSale, false)
end

function toggleStore()
    modules.game_store.toggle() -- cipsoft packets
end

function optionsController:onTerminate()
    if refreshEvent then
        removeEvent(refreshEvent)
        refreshEvent = nil
    end
    if optionPanel then
        optionPanel:destroy()
        optionPanel = nil
        modules.client_options.removeButton("Interface", "Control Buttons")  -- hot reload
    end
    if controlButton1400 then
        controlButton1400:destroy()
        controlButton1400 = nil
    end
end

function optionsController:onGameStart()
    optionsShrink = g_settings.getBoolean('mainpanel_shrink_options')
    refreshOptionsSizes()
    modules.game_interface.setupOptionsMainButton()
    modules.client_options.setupOptionsMainButton()
    refreshButtons()
    if not controlButton1400 then
        controlButton1400 = modules.game_mainpanel.addToggleButton('controButtons', tr('Manage control buttons'),
        '/images/options/button_control', function() modules.client_options.openOptionsCategory("Interface", "Control Buttons") end, false, 1)
        controlButton1400:setOn(false)
    end
end

function optionsController:onGameEnd()
    onStoreButtonIndicators(false, false)
end

function changeOptionsSize()
    optionsShrink = not optionsShrink
    g_settings.set('mainpanel_shrink_options', optionsShrink)
    refreshOptionsSizes()
end

function addToggleButton(id, description, image, callback, front, index)
    return createButton(id, description, image, callback, false, front, index)
end

function addSpecialToggleButton(id, description, image, callback, front, index)
    return createButton(id, description, image, callback, true, front, index)
end

function addStoreButton(id, description, image, callback, front)
    return createButton_large(id, description, image, callback, true, front)
end

function getButton(id)
    return optionsController.ui.onPanel.options:recursiveGetChildById(id)
end

function toggleExtendedViewButtons(extended)
    local optionsPanel = optionsController.ui.onPanel.options
    local specialsPanel = optionsController.ui.onPanel.store
    local rightGamePanel = modules.client_topmenu.getRightGameButtonsPanel()
    if extended then
        local optionChildren = optionsPanel:getChildren()
        for _, button in ipairs(optionChildren) do
            if not button:isDestroyed() then
                button.originalPanel = "options"
                rightGamePanel:addChild(button)
            end
        end
        local specialChildren = specialsPanel:getChildren()
        for _, button in ipairs(specialChildren) do
            if not button:isDestroyed() then
                button.originalPanel = "specials"
                rightGamePanel:addChild(button)
            end
        end
        optionsController.ui:hide()
        optionsController.ui:setHeight(0)
    else
        local children = rightGamePanel:getChildren()
        for _, button in ipairs(children) do
            if not button:isDestroyed() then
                if button.originalPanel == "options" then
                    optionsPanel:addChild(button)
                elseif button.originalPanel == "specials" then
                    specialsPanel:addChild(button)
                end
            end
        end
        optionsController.ui:show()
        local mainRightPanel = modules.game_interface.getMainRightPanel()
        applyPanelOrder(mainRightPanel)
    end
    refreshButtons()
end

function saveButtonConfig()
    local config = {
        buttons = {},
        order = {}
    }
    for id, buttonConfig in pairs(buttonConfigs) do
        if type(id) == "string" and type(buttonConfig) == "table" then
            config.buttons[id] = {
                visible = buttonConfig.visible,
                tooltip = buttonConfig.tooltip
            }
        end
    end
    for i, id in ipairs(buttonOrder) do
        config.order[tostring(i)] = id
    end
    g_settings.setNode('control_buttons', config)
end

function loadButtonConfig()
    local config = g_settings.getNode('control_buttons') or {
        buttons = {},
        order = {}
    }
    local orderArray = {}
    if config.order then
        local keys = {}
        for k in pairs(config.order) do
            table.insert(keys, tonumber(k))
        end
        table.sort(keys)
        for _, k in ipairs(keys) do
            table.insert(orderArray, config.order[tostring(k)])
        end
    end

    -- the settings file gives the values back as text
    local buttons = {}
    for id, button in pairs(config.buttons or {}) do
        if type(button) == 'table' then
            buttons[id] = {
                visible = not (button.visible == false or button.visible == 'false'),
                tooltip = button.tooltip
            }
        end
    end

    return {
        buttons = buttons,
        order = orderArray
    }
end

local function updateList(listWidget, isVisibleList)
    if not g_game.isOnline() or not listWidget then
        return
    end
    local focusedItem = listWidget:getFocusedChild()
    local focusedId = focusedItem and focusedItem.buttonId
    local existingItems = {}
    for _, child in ipairs(listWidget:getChildren()) do
        existingItems[child.buttonId] = child
    end
    local displayButtons = {}
    -- only buttons that exist now; the displayed list follows the order of the panel
    for _, button in ipairs(optionsController.ui.onPanel.options:getChildren()) do
        local id = button:getId()
        local config = buttonConfigs[id]
        if config and button.moduleVisible ~= false and (config.visible ~= false) == isVisibleList then
            table.insert(displayButtons, {
                id = id,
                config = config
            })
        end
    end
    if not isVisibleList then
        table.sort(displayButtons, function(a, b)
            return controlButtonName(a.id, a.config.tooltip) < controlButtonName(b.id, b.config.tooltip)
        end)
    end
    for buttonId, item in pairs(existingItems) do
        local shouldBeInList = false
        for _, buttonData in ipairs(displayButtons) do
            if buttonData.id == buttonId then
                shouldBeInList = true
                break
            end
        end
        if not shouldBeInList then
            item:destroy()
            existingItems[buttonId] = nil
        end
    end

    local currentChildren = {}
    for i, buttonData in ipairs(displayButtons) do
        local buttonId = buttonData.id
        local buttonConfig = buttonData.config
        local item = existingItems[buttonId]
        if not item then
            item = g_ui.createWidget('ControlButtonItem', listWidget)
            item:setId(buttonId)
            item.buttonId = buttonId
            item:setText(controlButtonName(buttonId, buttonConfig.tooltip))
            item.onFocusChange = function(widget, focused)
                widget:setBackgroundColor(focused and COLORS.FOCUS or widget.baseColor)
            end
        end
        item.baseColor = (i % 2 == 0) and COLORS.BASE_1 or COLORS.BASE_2
        item:setBackgroundColor(item:isFocused() and COLORS.FOCUS or item.baseColor)

        table.insert(currentChildren, item)
    end
    listWidget:reorderChildren(currentChildren)
    -- like the reference, the displayed list always has a selected row
    if not focusedId and isVisibleList and currentChildren[1] then
        focusedId = currentChildren[1].buttonId
    end
    if focusedId then
        for _, child in ipairs(listWidget:getChildren()) do
            if child.buttonId == focusedId then
                child:focus()
                break
            end
        end
    end
end

function updateDisplayedButtonsList()
    updateList(optionPanel.optionControlButtonsScrollArea.panelDisplayedButtons.displayedButtonsList, true)
end

function updateAvailableButtonsList()
    updateList(optionPanel.optionControlButtonsScrollArea.panelAvailableButtons.displayedAvailableButtonsList, false)
end

function moveToAvailable()
    local displayedList = optionPanel.optionControlButtonsScrollArea.panelDisplayedButtons.displayedButtonsList
    local selectedItem = displayedList:getFocusedChild()

    if not selectedItem then
        return
    end

    local buttonId = selectedItem.buttonId
    local optionsPanel = optionsController.ui.onPanel.options
    local button = optionsPanel:getChildById(buttonId)
    if button then
        materializeOrder()
        buttonConfigs[buttonId].visible = false
        table.removevalue(buttonOrder, buttonId)
        refreshButtons()
        saveButtonConfig()
        displayedList:focusNextChild(KeyboardFocusReason)
    end
end

function moveToDisplayed()
    local availableList = optionPanel.optionControlButtonsScrollArea.panelAvailableButtons.displayedAvailableButtonsList
    local selectedItem = availableList:getFocusedChild()

    if not selectedItem then
        return
    end

    local buttonId = selectedItem.buttonId
    local optionsPanel = optionsController.ui.onPanel.options
    local button = optionsPanel:getChildById(buttonId)

    if button then
        materializeOrder()
        buttonConfigs[buttonId].visible = true
        table.removevalue(buttonOrder, buttonId)
        table.insert(buttonOrder, buttonId)
        refreshButtons()
        saveButtonConfig()
        availableList:focusNextChild(KeyboardFocusReason)
    end
end

function moveButtonUp()
    if not g_game.isOnline() then
        return
    end

    local displayedList = optionPanel.optionControlButtonsScrollArea.panelDisplayedButtons.displayedButtonsList
    local selectedItem = displayedList:getFocusedChild()

    if not selectedItem then
        return
    end

    local buttonId = selectedItem.buttonId
    materializeOrder()
    local index = table.find(buttonOrder, buttonId)
    -- ids of buttons that do not exist now keep their place: swap with the nearest one that is listed
    local other = index and index - 1
    while other and other >= 1 and not listedButton(buttonOrder[other]) do
        other = other - 1
    end

    if other and other >= 1 then
        buttonOrder[index], buttonOrder[other] = buttonOrder[other], buttonOrder[index]
        refreshButtons()
        saveButtonConfig()
        local focusedChild = displayedList:getFocusedChild()
        if focusedChild then
            displayedList:ensureChildVisible(focusedChild)
        end
    end
end

function moveButtonDown()
    if not g_game.isOnline() then
        return
    end

    local displayedList = optionPanel.optionControlButtonsScrollArea.panelDisplayedButtons.displayedButtonsList
    local selectedItem = displayedList:getFocusedChild()

    if not selectedItem then
        return
    end

    local buttonId = selectedItem.buttonId
    materializeOrder()
    local index = table.find(buttonOrder, buttonId)
    local other = index and index + 1
    while other and other <= #buttonOrder and not listedButton(buttonOrder[other]) do
        other = other + 1
    end

    if other and other <= #buttonOrder then
        buttonOrder[index], buttonOrder[other] = buttonOrder[other], buttonOrder[index]
        refreshButtons()
        saveButtonConfig()
        local focusedChild = displayedList:getFocusedChild()
        if focusedChild then
            displayedList:ensureChildVisible(focusedChild)
        end
    end
end

function reorderButtons()
    local optionsPanel = optionsController.ui.onPanel.options
    local children = {}
    local placed = {}
    -- first what the user ordered, then the rest in the default order (index given by each module)
    for _, id in ipairs(buttonOrder) do
        local button = optionsPanel:getChildById(id)
        if button and not placed[id] then
            placed[id] = true
            table.insert(children, button)
        end
    end
    local rest = {}
    for position, button in ipairs(optionsPanel:getChildren()) do
        if not placed[button:getId()] then
            button.defaultPosition = position
            table.insert(rest, button)
        end
    end
    table.sort(rest, function(a, b)
        local indexA, indexB = a.index or 1000, b.index or 1000
        if indexA ~= indexB then
            return indexA < indexB
        end
        return a.defaultPosition < b.defaultPosition
    end)
    for _, button in ipairs(rest) do
        table.insert(children, button)
    end
    optionsPanel:reorderChildren(children)
end

function reset()
    g_settings.setNode('control_buttons', {})
    buttonConfigs = {}
    buttonOrder = {}
    refreshButtons()
end

function initControlButtons()
    refreshButtons()
end
