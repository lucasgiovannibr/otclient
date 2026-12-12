gameRootPanel = nil
gameMapPanel = nil
gameMainRightPanel = nil
gameRightPanel = nil
gameRightExtraPanel = nil
gameLeftPanel = nil
gameLeftExtraPanel = nil
gameSelectedPanel = nil
panelsList = {}
panelsRadioGroup = nil
gameTopPanel = nil
gameBottomStatsBarPanel = nil
gameBottomPanel = nil
showTopMenuButton = nil
logoutButton = nil
logOutMainButton = nil
countWindow = nil
logoutWindow = nil
exitWindow = nil
bottomSplitter = nil
-- timestamp of the last manual keyboard walk, refreshed by game_walk and read
-- by consumers (e.g. game_bot) to pause automation while the player walks;
-- defined here so it is always present whenever this module is loaded
lastManualWalk = 0
limitedZoom = false
currentViewMode = 0
leftIncreaseSidePanels = nil
leftDecreaseSidePanels = nil
rightIncreaseSidePanels = nil
rightDecreaseSidePanels = nil

gameBottomActionPanel = nil
gameLeftActionPanel = nil
gameRightActionPanel = nil
gameBottomLockPanel = nil
gameRightLockPanel = nil
gameLeftLockPanel = nil

hookedMenuOptions = {}
focusReason = {}
local lastStopAction = 0
local mobileConfig = {
    mobileWidthJoystick = 0,
    mobileWidthShortcuts = 0,
    mobileHeightJoystick = 0,
    mobileHeightShortcuts = 0
}
local isExtendedViewActive = false

-- Default width of the side panels declared on 'GameSidePanel' (gameinterface.otui).
local SIDE_PANEL_WIDTH = 176

-- Exposed as a module function so modules.client_options can keep the top bar
-- arrows in sync with the side panel options, both when they are applied from
-- the saved settings and when they are toggled.
function updateSidePanelButtons()
    if not (leftIncreaseSidePanels and leftDecreaseSidePanels and
        rightIncreaseSidePanels and rightDecreaseSidePanels) then
        return
    end

    leftIncreaseSidePanels:setEnabled(not modules.client_options.getOption('showLeftExtraPanel'))
    if g_platform.isMobile() then
        leftDecreaseSidePanels:setEnabled(false)
    else
        leftDecreaseSidePanels:setEnabled(
            modules.client_options.getOption('showLeftPanel') or
            modules.client_options.getOption('showLeftExtraPanel'))
    end
    rightIncreaseSidePanels:setEnabled(not modules.client_options.getOption('showRightExtraPanel'))
    rightDecreaseSidePanels:setEnabled(modules.client_options.getOption('showRightExtraPanel'))
end

-- Single entry point used by the client_options side panel options and by the
-- top bar arrows. Keeping it here guarantees that showing/hiding a panel also
-- relocates its mini windows and refreshes the arrow states.
function setSidePanelVisible(panel, visible)
    if not panel then
        return
    end

    if not visible then
        -- windows parked in a hidden panel are unreachable, move them back
        movePanel(panel)
    end

    panel:setOn(visible)
    panel:setVisible(visible)
    panel:setWidth(visible and SIDE_PANEL_WIDTH or 0)

    updateSidePanelButtons()

    if modules.game_actionbar and modules.game_actionbar.updateVisibleWidgetsExternal then
        addEvent(function()
            modules.game_actionbar.updateVisibleWidgetsExternal()
        end)
    end
end

-- Called by client_options once every persisted option has been applied, so the
-- top bar arrows reflect the saved panel state from the start instead of only
-- being synced after the first game. updateStretchShrink() is intentionally not
-- called here: it applies an incremental margin offset and is already run from
-- init()/onGeometryChange.
function onOptionsLoaded()
    updateSidePanelButtons()
end

local function applyMobileMargins()
    if g_platform.isMobile() then
        gameRightPanel:setMarginBottom(mobileConfig.mobileHeightShortcuts)
        gameLeftPanel:setMarginBottom(mobileConfig.mobileHeightJoystick)
    end
end

function init()
    g_ui.importStyle('styles/countwindow')

    connect(g_game, {
        onGameStart = onGameStart,
        onGameEnd = onGameEnd,
        onLoginAdvice = onLoginAdvice
    }, true)

    -- Call load AFTER game window has been created and
    -- resized to a stable state, otherwise the saved
    -- settings can get overridden by false onGeometryChange
    -- events
    if g_app.hasUpdater() then
        connect(g_app, {
            onUpdateFinished = load,
        })
    else
        connect(g_app, {
            onRun = load,
        })
    end

    connect(g_app, {
        onExit = save
    })

    gameRootPanel = g_ui.displayUI('gameinterface')
    gameRootPanel:hide()
    gameRootPanel:lower()
    gameRootPanel.onGeometryChange = function(_, newRect, oldRect)
        if newRect and oldRect then
            applyResizeMode(newRect.height, oldRect.height)
        end
        updateStretchShrink()
    end


    bottomSplitter = gameRootPanel:getChildById('bottomSplitter')
    gameMapPanel = gameRootPanel:getChildById('gameMapPanel')
    gameMainRightPanel = gameRootPanel:getChildById('gameMainRightPanel')
    gameRightPanel = gameRootPanel:getChildById('gameRightPanel')
    gameRightExtraPanel = gameRootPanel:getChildById('gameRightExtraPanel')
    gameLeftExtraPanel = gameRootPanel:getChildById('gameLeftExtraPanel')
    gameLeftPanel = gameRootPanel:getChildById('gameLeftPanel')
    gameBottomPanel = gameRootPanel:getChildById('gameBottomPanel')
    gameTopPanel = gameRootPanel:getChildById('gameTopPanel')
    gameBottomStatsBarPanel = gameRootPanel:getChildById('gameBottomStatsBarPanel')

    leftIncreaseSidePanels = gameRootPanel:getChildById('leftIncreaseSidePanels')
    leftDecreaseSidePanels = gameRootPanel:getChildById('leftDecreaseSidePanels')
    rightIncreaseSidePanels = gameRootPanel:getChildById('rightIncreaseSidePanels')
    rightDecreaseSidePanels = gameRootPanel:getChildById('rightDecreaseSidePanels')

    gameBottomActionPanel = gameRootPanel:getChildById('gameBottomActionPanel')
    gameRightActionPanel = gameRootPanel:getChildById('gameRightActionPanel')
    gameLeftActionPanel = gameRootPanel:getChildById('gameLeftActionPanel')
    gameBottomLockPanel = gameRootPanel:recursiveGetChildById('bottomLock')
    gameRightLockPanel = gameRootPanel:recursiveGetChildById('rightLock')
    gameLeftLockPanel = gameRootPanel:recursiveGetChildById('leftLock')

    updateSidePanelButtons()
    applyMobileMargins()

    panelsList = { {
        panel = gameRightPanel,
        checkbox = gameRootPanel:getChildById('gameSelectRightColumn')
    }, {
        panel = gameRightExtraPanel,
        checkbox = gameRootPanel:getChildById('gameSelectRightExtraColumn')
    }, {
        panel = gameLeftPanel,
        checkbox = gameRootPanel:getChildById('gameSelectLeftColumn')
    }, {
        panel = gameLeftExtraPanel,
        checkbox = gameRootPanel:getChildById('gameSelectLeftExtraColumn')
    } }

    panelsRadioGroup = UIRadioGroup.create()
    for k, v in pairs(panelsList) do
        panelsRadioGroup:addWidget(v.checkbox)
        connect(v.checkbox, {
            onCheckChange = onSelectPanel
        })
    end
    panelsRadioGroup:selectWidget(panelsList[1].checkbox)

    logoutButton = modules.client_topmenu.addTopRightToggleButton('logoutButton', tr('Exit'), '/images/topbuttons/logout',
        tryLogout, true)

    gameMapPanel.onClick = toggleInternalFocus
    gameRightPanel.onClick = toggleInternalFocus
    gameRightExtraPanel.onClick = toggleInternalFocus
    gameLeftExtraPanel.onClick = toggleInternalFocus
    gameLeftPanel.onClick = toggleInternalFocus
    gameBottomPanel.onClick = toggleInternalFocus

    showTopMenuButton = gameMapPanel:getChildById('showTopMenuButton')
    showTopMenuButton.onClick = function()
        modules.client_topmenu.toggle()
    end

    bindKeys()

    if g_game.isOnline() then
        show()
    end

    StatsBar.init()
    setupMapScaleIndicator()
    setupMapFrame()
end

function bindKeys()
    gameRootPanel:setAutoRepeatDelay(50)

    g_keyboard.bindKeyPress('Ctrl+=', function()
        gameMapPanel:zoomIn()
    end, gameRootPanel)
    g_keyboard.bindKeyPress('Ctrl+-', function()
        gameMapPanel:zoomOut()
    end, gameRootPanel)

    Keybind.new("Movement", "Stop All Actions", "Escape", "", true)
    Keybind.bind("Movement", "Stop All Actions", {
        {
            type = KEY_PRESS,
            callback = function()
                -- Esc with a crosshair active only cancels the crosshair (observed by the user in the official game, 2026-12-05)
                if TargetSelection.takesEscape() then return end
                if lastStopAction + 50 > g_clock.millis() then return end
                lastStopAction = g_clock.millis()
                g_game.cancelAttackAndFollow()
            end,
        }
    }, gameRootPanel)

    Keybind.new("Misc", "Logout", "Ctrl+L", "Ctrl+Q")
    Keybind.bind("Misc", "Logout", {
        {
            type = KEY_PRESS,
            callback = function() tryLogout(false) end,
        }
    }, gameRootPanel)

    Keybind.new("UI", "Clear All Texts", "Ctrl+W", "")
    Keybind.bind("UI", "Clear All Texts", {
        {
            type = KEY_DOWN,
            callback = function()
                g_map.cleanTexts()
                modules.game_textmessage.clearMessages()
            end,
        }
    }, gameRootPanel)

    g_keyboard.bindKeyDown('Ctrl+.', nextViewMode, gameRootPanel)
end

function terminate()
    StatsBar.terminate()

    hide()
    if g_app.hasUpdater() then
        disconnect(g_app, {
            onUpdateFinished = load,
        })
    else
        disconnect(g_app, {
            onRun = load,
        })
    end
    disconnect(g_app, {
        onExit = save,
    })

    hookedMenuOptions = {}

    disconnect(g_game, {
        onGameStart = onGameStart,
        onGameEnd = onGameEnd,
        onLoginAdvice = onLoginAdvice
    })

    for k, v in pairs(panelsList) do
        disconnect(v.checkbox, {
            onCheckChange = onSelectPanel
        })
    end

    logoutButton:destroy()
    gameRootPanel:destroy()
    Keybind.delete("Movement", "Stop All Actions")
    Keybind.delete("Misc", "Logout")
    Keybind.delete("UI", "Clear All Texts")
end

function onGameStart()
    show()
    updateSidePanelButtons()
    applyMobileMargins()
    -- windows restored from the last session may no longer fit (client window or main panel changed size):
    -- shrink them, never close
    scheduleEvent(function()
        if not g_game.isOnline() then
            return
        end
        for _, v in ipairs(panelsList) do
            v.panel:fitAll(nil, true)
        end
    end, 1000)
end

function onGameEnd()
    hide()
end

function show()
    connect(g_app, {
        onClose = tryExit
    })
    modules.client_background.hide()
    gameRootPanel:show()
    gameRootPanel:focus()
    gameMapPanel:followCreature(g_game.getLocalPlayer())

    updateStretchShrink()
    logoutButton:setTooltip(tr('Logout'))

    if g_platform.isMobile() then
        mobileConfig.mobileWidthJoystick = modules.game_joystick.getPanel():getWidth()
        mobileConfig.mobileWidthShortcuts = modules.game_shortcuts.getPanel():getWidth()
        mobileConfig.mobileHeightJoystick = modules.game_joystick.getPanel():getHeight()
        mobileConfig.mobileHeightShortcuts = modules.game_shortcuts.getPanel():getHeight()
    end

    setupViewMode(0)
    if g_platform.isMobile() or g_gameConfig.isExtendedViewUI() then
        setupViewMode(1)
        setupViewMode(2)
    end

    addEvent(function()
        if not limitedZoom then
            gameMapPanel:setMaxZoomOut(513)
            gameMapPanel:setLimitVisibleRange(false)
        else
            gameMapPanel:setMaxZoomOut(11)
            gameMapPanel:setLimitVisibleRange(true)
        end
    end)
end

function hide()
    setupViewMode(0)

    disconnect(g_app, {
        onClose = tryExit
    })
    logoutButton:setTooltip(tr('Exit'))

    if logoutWindow then
        logoutWindow:destroy()
        logoutWindow = nil
    end
    if exitWindow then
        exitWindow:destroy()
        exitWindow = nil
    end
    if countWindow then
        countWindow:destroy()
        countWindow = nil
    end
    gameRootPanel:hide()
    modules.client_background.show()
end

function save()
    local settings = {}
    settings.splitterMarginBottom = bottomSplitter:getMarginBottom()
    g_settings.setNode('game_interface', settings)
end

function load()
    local settings = g_settings.getNode('game_interface')
    if settings then
        if settings.splitterMarginBottom then
            bottomSplitter:setMarginBottom(settings.splitterMarginBottom)
        end
    end
end

function onLoginAdvice(message)
    displayInfoBox(tr('For Your Information'), message)
end

function forceExit()
    g_game.cancelLogin()
    scheduleEvent(exit, 10)
    return true
end

function tryExit()
    if exitWindow then
        return true
    end

    local exitFunc = function()
        g_game.safeLogout()
        forceExit()
    end
    local logoutFunc = function()
        g_game.safeLogout()
        exitWindow:destroy()
        exitWindow = nil
    end
    local cancelFunc = function()
        exitWindow:destroy()
        exitWindow = nil
    end

    exitWindow = displayGeneralBox(tr('Exit'), tr(
            'If you shut down the program, your character might stay in the game.\nClick on \'Logout\' to ensure that you character leaves the game properly.\nClick on \'Exit\' if you want to exit the program without logging out your character.'),
        {
            {
                text = tr('Cancel'),
                callback = cancelFunc
            },
            {
                text = tr('Logout'),
                callback = logoutFunc
            },
            {
                text = tr('Force Exit'),
                callback = exitFunc
            },
            anchor = AnchorHorizontalCenter
        }, logoutFunc, cancelFunc)

    return true
end

function tryLogout(prompt)
    if type(prompt) ~= 'boolean' then
        prompt = true
    end
    if not g_game.isOnline() then
        exit()
        return
    end

    if logoutWindow then
        return
    end

    local msg, yesCallback
    if not g_game.isConnectionOk() then
        msg =
        'Your connection is failing, if you logout now your character will be still online, do you want to force logout?'

        yesCallback = function()
            g_game.forceLogout()
            if logoutWindow then
                logoutWindow:destroy()
                logoutWindow = nil
            end
        end
    else
        msg = 'Are you sure you want to logout?'

        yesCallback = function()
            g_game.safeLogout()
            if logoutWindow then
                logoutWindow:destroy()
                logoutWindow = nil
            end
        end
    end

    local noCallback = function()
        logoutWindow:destroy()
        logoutWindow = nil
    end

    if prompt then
        logoutWindow = displayGeneralBox(tr('Logout'), tr(msg), {
            {
                text = tr('No'),
                callback = noCallback
            },
            {
                text = tr('Yes'),
                callback = yesCallback
            },
            anchor = AnchorHorizontalCenter
        }, yesCallback, noCallback)
    else
        yesCallback()
    end
end

function updateStretchShrink()
    if modules.client_options.getOption('dontStretchShrink') and not alternativeView then
        gameMapPanel:setVisibleDimension({
            width = 15,
            height = 11
        })

        -- Set gameMapPanel size to height = 11 * 32 + 2
        bottomSplitter:setMarginBottom(bottomSplitter:getMarginBottom() + (gameMapPanel:getHeight() - 32 * 11) - 10)
    end
    -- Update action bar layout when window geometry changes
    if modules.game_actionbar and modules.game_actionbar.updateVisibleWidgetsExternal then
        addEvent(function()
            modules.game_actionbar.updateVisibleWidgetsExternal()
        end)
    end
end

-- The crosshair: TargetSelection (modules/corelib/ui/uitargetselection.lua) waits for the click.
function startUseWith(thing)
    if not thing then
        return
    end
    TargetSelection.start(function(target)
        if not target then
            return
        end
        if target.kind == 'map' then
            if thing:isFluidContainer() or thing:isMultiUse() then
                g_game.useWith(thing, target.tile:getTopMultiUseThing())
            else
                g_game.useWith(thing, target.tile:getTopUseThing())
            end
        else
            g_game.useWith(thing, target.item or target.creature)
        end
    end)
end

-- Position a spell is aimed at: the clicked tile, or the creature of a battle list entry (observed by the user in the
-- official game, 2026-12-05). Any other target cancels the aim (nil).
function getSpellAimPosition(target)
    if not target then
        return nil
    elseif target.kind == 'map' then
        return target.tile:getPosition()
    elseif target.kind == 'creature' then
        return target.creature:getPosition()
    end
    return nil
end

-- The callback receives the clicked position, or nil when the aim is cancelled.
function startSpellAim(callback)
    local started = TargetSelection.start(function(target)
        callback(getSpellAimPosition(target))
    end)
    if not started then
        callback(nil)
    end
end

function startTradeWith(thing)
    if not thing then
        return
    end
    TargetSelection.start(function(target)
        if not target or target.kind == 'item' then
            return
        end
        local creature = target.creature or target.tile:getTopCreature()
        if creature then
            g_game.requestTrade(thing, creature)
        end
    end)
end

function isMenuHookCategoryEmpty(category)
    if category then
        for _, opt in pairs(category) do
            if opt then
                return false
            end
        end
    end
    return true
end

function addMenuHook(category, name, callback, condition, shortcut)
    if not hookedMenuOptions[category] then
        hookedMenuOptions[category] = {}
    end
    hookedMenuOptions[category][name] = {
        callback = callback,
        condition = condition,
        shortcut = shortcut
    }
end

function removeMenuHook(category, name)
    if not name then
        hookedMenuOptions[category] = {}
    else
        hookedMenuOptions[category][name] = nil
    end
end

local function unavailableMenuOption(message)
    return function()
        modules.game_textmessage.displayFailureMessage(message)
    end
end

-- map position of what was clicked, nil for things inside containers or the inventory
local function getMenuMapPosition(...)
    for i = 1, select('#', ...) do
        local thing = select(i, ...)
        local position = thing and thing:getPosition()
        if position and position.x ~= 0xffff then
            return position
        end
    end
end

-- Layout of the official client: no leading, doubled or trailing separators, and the width is
-- the longest option plus the longest shortcut
local function fitThingMenu(menu)
    local textWidth, shortcutWidth = 0, 0
    local pendingSeparator = nil
    local hasOption = false
    for _, child in ipairs(menu:getChildren()) do
        if child:getText() == '' then
            if pendingSeparator or not hasOption then
                child:destroy()
            else
                pendingSeparator = child
                child:setMarginTop(2)
                child:setMarginBottom(5)
            end
        else
            pendingSeparator = nil
            hasOption = true
            textWidth = math.max(textWidth, child:getTextSize().width)
            local shortcut = child:getChildren()[1]
            if shortcut then
                shortcutWidth = math.max(shortcutWidth, shortcut:getTextSize().width)
            end
        end
    end
    if pendingSeparator then
        pendingSeparator:destroy()
    end
    menu:setWidth(textWidth + shortcutWidth + 14)
end

function createThingMenu(menuPosition, lookThing, useThing, creatureThing)
    if not g_game.isOnline() then
        return
    end

    local menu = g_ui.createWidget('GameMenu')
    menu:setGameMenu(true)

    local classic = modules.client_options.getOption('classicControl')
    local smartLeftClick = modules.client_options.getOption('smartLeftClick')
    local mobile = g_platform.isMobile()
    local shortcut = nil

    -- the shortcuts follow the mouse preset of the Options window: Classic Controls shows none
    if not classic and not mobile then
        shortcut = '(Shift)'
    else
        shortcut = nil
    end
    if lookThing then
        menu:addOption(tr('Look'), function()
            g_game.look(lookThing)
        end, shortcut)
        local canInspect = lookThing:isItem() and not lookThing:isNotMoveable() and lookThing:isPickupable()
        if modules.game_inspect and canInspect then
            menu:addOption(tr('Inspect'), function()
                local pos = lookThing:getPosition()
                if pos and pos.x and pos.y and pos.z then
                    g_game.inspectionNormalObject(pos)
                else
                    g_game.inspectionObject(InspectObjectTypes.INSPECT_CYCLOPEDIA, lookThing:getId())
                end
            end, shortcut)
        end
        if canInspect and modules.game_cyclopedia and lookThing:getCyclopediaType() > 0 then
            menu:addOption(tr('Cyclopedia'), function()
                modules.game_cyclopedia.Cyclopedia.openItem(lookThing:getId())
            end, shortcut)
        end
        if modules.game_proficiency and lookThing:getProficiencyId() > 0 then
            menu:addOption(tr("Weapon Proficiency"), function()
                modules.game_proficiency.requestOpenWindow(lookThing)
            end, shortcut)
        end
    end

    -- with Left Smart-Click, Ctrl+click opens this menu, except on a container lying on the map
    local ctrlUses = not smartLeftClick or
                         (useThing and useThing:isContainer() and not useThing:getParentContainer())
    if not classic and not mobile and not creatureThing and ctrlUses then
        shortcut = '(Ctrl)'
    else
        shortcut = nil
    end
    if useThing then
        if useThing:isContainer() then
            if useThing:getParentContainer() then
                menu:addOption(tr('Open'), function()
                    g_game.open(useThing, useThing:getParentContainer())
                end, shortcut)
                menu:addOption(tr('Open in new window'), function()
                    g_game.open(useThing)
                end)
            else
                menu:addOption(tr('Open'), function()
                    g_game.open(useThing)
                end, shortcut)
            end
        else
            if useThing:isMultiUse() then
                menu:addOption(tr('Use with ...'), function()
                    startUseWith(useThing)
                end, shortcut)
            else
                menu:addOption(tr('Use'), function()
                    g_game.use(useThing)
                end, shortcut)
            end
        end

        if useThing:isRotateable() then
            menu:addOption(tr('Rotate'), function()
                g_game.rotate(useThing)
            end)
        end

        local onWrapItem = function()
            g_game.wrap(useThing)
        end
        if useThing:isWrapable() then
            menu:addOption(tr('Wrap'), onWrapItem)
        end
        if useThing:isUnwrapable() then
            menu:addOption(tr('Unwrap'), onWrapItem)
        end

        if useThing and useThing:getPosition() and useThing:getPosition().x ~= 0xffff then
            menu:addOption(tr('Browse Field'), function()
                g_game.browseField(useThing:getPosition())
            end)
        end
        if useThing:isLyingCorpse() and modules.game_quickloot and useThing:getPosition().x ~= 0xffff then
            menu.addOption(menu, tr("Loot corpse"), function()
                g_game.sendQuickLoot(1, useThing)
            end)
        end
    end

    -- Minimap marks: right after the thing options, before the creature ones (as in the official client)
    local mapPosition = getMenuMapPosition(useThing, lookThing, creatureThing)
    if mapPosition and modules.game_minimap then
        menu:addSeparator()
        if modules.game_minimap.getMarkAt(mapPosition) then
            menu:addOption(tr('Edit Minimap Mark'), function()
                modules.game_minimap.createMarkAt(mapPosition)
            end)
            menu:addOption(tr('Delete Minimap Mark'), function()
                modules.game_minimap.deleteMarkAt(mapPosition)
            end)
        else
            menu:addOption(tr('Create Minimap Mark'), function()
                modules.game_minimap.createMarkAt(mapPosition)
            end)
        end
    end

    if lookThing and not lookThing:isCreature() and not lookThing:isNotMoveable() and lookThing:isPickupable() then
        menu:addSeparator()
        menu:addOption(tr('Trade with ...'), function()
            startTradeWith(lookThing)
        end)
    end

    if lookThing then
        local parentContainer = lookThing:getParentContainer()
        if parentContainer and parentContainer:hasParent() then
            menu:addOption(tr('Move up'), function()
                g_game.moveToParentContainer(lookThing, lookThing:getCount())
            end)
        end
    end

    -- with a creature, Report Coordinate joins the report group at the end of the menu
    local reportPosition = mapPosition
    -- "Report Text": only on items the official appearances mark as reportable (a text a player can
    -- write on); the window opens when the server answers with the text (0x9D -> 0x81)
    local function reportable(thing)
        return thing and thing:isItem() and thing:isReportable() and thing or nil
    end
    local reportItem = reportable(useThing) or reportable(lookThing)
    if modules.game_bugreport and not creatureThing and (reportPosition or reportItem) then
        menu:addSeparator()
        if reportPosition then
            menu:addOption(tr('Report Coordinate'), function()
                modules.game_bugreport.show(reportPosition)
            end)
        end
        if reportItem then
            menu:addOption(tr('Report Text'), function()
                g_game.requestTextForReport(reportItem)
            end)
        end
    end

    if creatureThing then
        local localPlayer = g_game.getLocalPlayer()
        menu:addSeparator()

        if creatureThing:isLocalPlayer() then
            menu:addOption(tr("Customise Character"), function()
                g_game.requestOutfit()
            end)

            if not localPlayer:isMounted() then
                menu:addOption(tr('Mount'), function()
                    localPlayer:mount()
                end)
            else
                menu:addOption(tr('Dismount'), function()
                    localPlayer:dismount()
                end)
            end

            menu:addOption(tr('Open Prey Dialog'), function()
                modules.game_prey.show()
            end)

            if modules.game_inspect then
                menu:addOption(tr('Inspect %s', creatureThing:getName()), function()
                    modules.game_inspect.inspectOwnCharacter()
                end)
            end

            if creatureThing:isPartyMember() then
                if creatureThing:isPartyLeader() then
                    if creatureThing:isPartySharedExperienceActive() then
                        menu:addOption(tr('Disable Shared Experience'), function()
                            g_game.partyShareExperience(false)
                        end)
                    else
                        menu:addOption(tr('Enable Shared Experience'), function()
                            g_game.partyShareExperience(true)
                        end)
                    end
                end
                menu:addOption(tr('Leave Party'), function()
                    g_game.partyLeave()
                end)
            end
        else
            local localPosition = localPlayer:getPosition()
            if not classic and not mobile then
                shortcut = '(Alt)'
            else
                shortcut = nil
            end
            if creatureThing:getPosition().z == localPosition.z then
                if creatureThing:isNpc() then
                    menu:addOption(tr('Talk'), function()
                        g_game.talk("hi")
                    end, shortcut)
                elseif g_game.getAttackingCreature() ~= creatureThing then
                    menu:addOption(tr('Attack'), function()
                        g_game.attack(creatureThing)
                    end, shortcut)
                else
                    menu:addOption(tr('Stop Attack'), function()
                        g_game.cancelAttack()
                    end, shortcut)
                end

                if g_game.getFollowingCreature() ~= creatureThing then
                    menu:addOption(tr('Follow'), function()
                        g_game.follow(creatureThing)
                    end)
                else
                    menu:addOption(tr('Stop Follow'), function()
                        g_game.cancelFollow()
                    end)
                end
            end

            if creatureThing:isPlayer() then
                menu:addSeparator()
                local creatureName = creatureThing:getName()
                menu:addOption(tr('Message to %s', creatureName), function()
                    g_game.openPrivateChannel(creatureName)
                end)
                if not localPlayer:hasVip(creatureName) then
                    menu:addOption(tr('Add %s to VIP list', creatureName), function()
                        g_game.addVip(creatureName)
                    end)
                end

                if modules.game_console.isIgnored(creatureName) then
                    menu:addOption(tr('Unignore %s', creatureName), function()
                        modules.game_console.removeIgnoredPlayer(creatureName)
                    end)
                else
                    menu:addOption(tr('Ignore %s', creatureName), function()
                        modules.game_console.addIgnoredPlayer(creatureName)
                    end)
                end

                local localPlayerShield = localPlayer:getShield()
                local creatureShield = creatureThing:getShield()

                if localPlayerShield == ShieldNone or localPlayerShield == ShieldWhiteBlue then
                    if creatureShield == ShieldWhiteYellow then
                        menu:addOption(tr('Join %s\'s party', creatureThing:getName()), function()
                            g_game.partyJoin(creatureThing:getId())
                        end)
                    else
                        menu:addOption(tr('Invite %s to party', creatureThing:getName()), function()
                            g_game.partyInvite(creatureThing:getId())
                        end)
                    end
                elseif localPlayerShield == ShieldWhiteYellow then
                    if creatureShield == ShieldWhiteBlue then
                        menu:addOption(tr('Revoke %s\'s party invitation', creatureThing:getName()), function()
                            g_game.partyRevokeInvitation(creatureThing:getId())
                        end)
                    end
                elseif localPlayerShield == ShieldYellow or localPlayerShield == ShieldYellowSharedExp or
                    localPlayerShield == ShieldYellowNoSharedExpBlink or localPlayerShield == ShieldYellowNoSharedExp then
                    if creatureShield == ShieldWhiteBlue then
                        menu:addOption(tr('Revoke %s\'s party invitation', creatureThing:getName()), function()
                            g_game.partyRevokeInvitation(creatureThing:getId())
                        end)
                    elseif creatureShield == ShieldBlue or creatureShield == ShieldBlueSharedExp or creatureShield ==
                        ShieldBlueNoSharedExpBlink or creatureShield == ShieldBlueNoSharedExp then
                        menu:addOption(tr('Pass leadership to %s', creatureThing:getName()), function()
                            g_game.partyPassLeadership(creatureThing:getId())
                        end)
                    else
                        menu:addOption(tr('Invite %s to party', creatureThing:getName()), function()
                            g_game.partyInvite(creatureThing:getId())
                        end)
                    end
                end

                -- Join Aggression (manual 5.3.11 g, official text "Join aggression of %1"): only in Open PvP, where the
                -- server turns on Expert Mode (0x17), and on a party member or a member of the own guild (emblem
                -- "member", or green while the guild is at war).
                -- ASSUMED(15.40): the official client's exact condition for the option is not known.
                local emblem = creatureThing:getEmblem()
                local guildMate = emblem == EmblemMember or emblem == EmblemGreen
                if g_game.getExpertPvpMode() and (creatureThing:isPartyMember() or guildMate) then
                    menu:addOption(tr('Join aggression of %s', creatureName), function()
                        g_game.joinAggression(creatureThing:getId())
                    end)
                end

                -- Canary reads and discards these requests
                local unavailable = unavailableMenuOption(tr('Character inspection is not available on this server.'))
                menu:addOption(tr('Ask to inspect %s', creatureName), unavailable)
                menu:addOption(tr('Invite %s to inspect me', creatureName), unavailable)

                if modules.game_console.getOwnPrivateTab() then
                    menu:addOption(tr('Invite to private chat'), function()
                        g_game.inviteToOwnChannel(creatureName)
                    end)
                    menu:addOption(tr('Exclude from private chat'), function()
                        g_game.excludeFromOwnChannel(creatureName)
                    end) -- [TODO] must be removed after message's popup labels been implemented
                end

            end
        end

        local canReportPlayer = creatureThing:isPlayer() and not creatureThing:isLocalPlayer()
        -- The official client offers "Report Name" on a hireling (context_report_hireling_name, action
        -- 0x9b with the name and the id of the creature). The hireling is told apart by the NPC icon
        -- byte of the creature record: 7 on the wire, which the official client turns into its inner
        -- value 4, the one its menu tests (client.exe 15.40, FUN_1406e3160 and FUN_1407090a0)
        local canReportHireling = creatureThing:isNpc() and creatureThing:getIcon() == NpcIconHireling
        if modules.game_bugreport and (reportPosition or canReportPlayer or canReportHireling) then
            menu:addSeparator()
            if reportPosition then
                menu:addOption(tr('Report Coordinate'), function()
                    modules.game_bugreport.show(reportPosition)
                end)
            end
            if canReportPlayer then
                local targetName = creatureThing:getName()
                menu:addOption(tr('Report Name'), function()
                    modules.game_bugreport.showNameReport(targetName)
                end)
                menu:addOption(tr('Report Bot/Macro'), function()
                    modules.game_bugreport.showBotReport(targetName)
                end)
            end
            if canReportHireling then
                local targetName, creatureId = creatureThing:getName(), creatureThing:getId()
                menu:addOption(tr('Report Name'), function()
                    modules.game_bugreport.showHirelingReport(targetName, creatureId)
                end)
            end
        end

        menu:addSeparator()
        menu:addOption(tr('Copy Name'), function()
            g_window.setClipboardText(creatureThing:getName())
        end)
    end

    -- hooked menu options
    for _, category in pairs(hookedMenuOptions) do
        if not isMenuHookCategoryEmpty(category) then
            menu:addSeparator()
            for name, opt in pairs(category) do
                if opt and opt.condition(menuPosition, lookThing, useThing, creatureThing) then
                    menu:addOption(name, function()
                        opt.callback(menuPosition, lookThing, useThing, creatureThing)
                    end, opt.shortcut)
                end
            end
        end
    end

    if modules.game_bot and useThing and useThing:isItem() then
        menu:addSeparator()
        local useThingId = useThing:getId()
        menu:addOption("ID: " .. useThingId, function() g_window.setClipboardText(useThingId) end)
    end

    if modules.game_quickloot and lookThing and not lookThing:isCreature() and lookThing:isPickupable() then
        local quickLoot = modules.game_quickloot.QuickLoot
        menu.addSeparator(menu)

        if lookThing:isContainer() then
            menu.addOption(menu, tr("Manage Loot Containers"), function()
                quickLoot.toggle()
            end)
        end

        local lootExists = quickLoot.lootExists(lookThing:getId())
        local optionText = lootExists and "Remove from" or "Add to"
        local actionFunction = lootExists and quickLoot.removeLootList or quickLoot.addLootList

        menu.addOption(menu, tr(optionText .. " loot list"), function()
            actionFunction(lookThing:getId())
        end)
    end

    if lookThing and not lookThing:isCreature() and not lookThing:isNotMoveable() and lookThing:isPickupable() then
        local player = g_game.getLocalPlayer()
        if player and player:isSupplyStashAvailable() then
            local itemTier = lookThing:getTier() or 0
            if itemTier <= 0 then
                menu:addSeparator()
                -- a container only sends what it holds: the server refuses to stow it itself
                if lookThing:isContainer() then
                    menu:addOption(tr('Stow container\'s content'), function()
                        g_game.stashStowItem(lookThing:getPosition(), lookThing:getId(), 0,
                            lookThing:getStackPos(), 1)
                    end)
                else
                    menu:addOption(tr("Stow"), function()
                        stashItem(lookThing)
                    end)
                    -- action 2 of 0x28: every item of this type the server finds in the backpack (or locker)
                    menu:addOption(tr("Stow all items of this type"), function()
                        g_game.stashStowItem(lookThing:getPosition(), lookThing:getId(), 0,
                            lookThing:getStackPos(), 2)
                    end)
                end
            end
        end
    end

    fitThingMenu(menu)
    menu:display(menuPosition)
end

function processMouseAction(menuPosition, mouseButton, autoWalkPos, lookThing, useThing, creatureThing, attackCreature)
    local keyboardModifiers = g_keyboard.getModifiers()

    local smartLeftClick = modules.client_options.getOption('smartLeftClick')
    local classicControls = modules.client_options.getOption('classicControl')

    -- Classic controls: right-click on NPC says "hi"
    if creatureThing and creatureThing:isNpc() and mouseButton == MouseRightButton and 
    keyboardModifiers == KeyboardNoModifier then
        -- In classic controls, always allow NPC interaction
        -- In non-classic controls, check the talkOnRightClick option
        if classicControls or modules.client_options.getOption('talkOnRightClick') then
            local player = g_game.getLocalPlayer()
            if player then
                local playerPos = player:getPosition()
                local npcPos = creatureThing:getPosition()
                if playerPos.z == npcPos.z then
                    local dist = math.max(math.abs(playerPos.x - npcPos.x), math.abs(playerPos.y - npcPos.y))
                    if dist <= 3 then
                        g_game.talk("hi")
                        return true
                    end
                end
            end
        end
    end

    if g_platform.isMobile() then
        if mouseButton == MouseRightButton then
            createThingMenu(menuPosition, lookThing, useThing, creatureThing)
            return true
        end
        local shortcut = modules.game_shortcuts.getShortcut()
        if shortcut == "look" then
            if lookThing then
                modules.game_shortcuts.resetShortcuts()
                g_game.look(lookThing)
                return true
            end
            return true
        elseif shortcut == "use" then
            if useThing then
                modules.game_shortcuts.resetShortcuts()
                if useThing:isContainer() then
                    if useThing:getParentContainer() then
                        g_game.open(useThing, useThing:getParentContainer())
                    else
                        g_game.open(useThing)
                    end
                    return true
                elseif useThing:isMultiUse() then
                    startUseWith(useThing)
                    return true
                else
                    g_game.use(useThing)
                    return true
                end
            end
            return true
        elseif shortcut == "attack" then
            if attackCreature and attackCreature ~= player then
                modules.game_shortcuts.resetShortcuts()
                g_game.attack(attackCreature)
                return true
            elseif creatureThing and creatureThing ~= player and autoWalkPos and creatureThing:getPosition().z == autoWalkPos.z then
                modules.game_shortcuts.resetShortcuts()
                g_game.attack(creatureThing)
                return true
            end
            return true
        elseif shortcut == "follow" then
            if attackCreature and attackCreature ~= player then
                modules.game_shortcuts.resetShortcuts()
                g_game.follow(attackCreature)
                return true
            elseif creatureThing and creatureThing ~= player and autoWalkPos and creatureThing:getPosition().z == autoWalkPos.z then
                modules.game_shortcuts.resetShortcuts()
                g_game.follow(creatureThing)
                return true
            end
            return true
        elseif not autoWalkPos and useThing then
            createThingMenu(menuPosition, lookThing, useThing, creatureThing)
            return true
        end
    elseif not modules.client_options.getOption('classicControl') then
        local smartLeftClick = modules.client_options.getOption('smartLeftClick')

        if smartLeftClick and mouseButton == MouseLeftButton and keyboardModifiers == KeyboardNoModifier then
            local player = g_game.getLocalPlayer()

            -- Handle NPCs first - they should not be attacked
            if creatureThing and creatureThing:isNpc() then
                local playerPos = player:getPosition()
                local npcPos = creatureThing:getPosition()
                if playerPos.z == npcPos.z then
                    local dist = math.max(math.abs(playerPos.x - npcPos.x), math.abs(playerPos.y - npcPos.y))
                    if dist <= 3 then
                        g_game.talk("hi")
                        return true
                    end
                end
            end

            -- Handle creature attacks (but not NPCs)
            if attackCreature and attackCreature ~= player and not attackCreature:isNpc() then
                g_game.attack(attackCreature)
                return true
            elseif creatureThing and creatureThing ~= player and not creatureThing:isNpc() and autoWalkPos and creatureThing:getPosition().z == autoWalkPos.z then
                g_game.attack(creatureThing)
                return true
            elseif useThing then
                -- Handle interactive items first, without looking at them
                if useThing:isUsable() then
                    -- Only use the item, don't look at it
                    if useThing:isContainer() then
                        if useThing:getParentContainer() then
                            g_game.open(useThing, useThing:getParentContainer())
                        else
                            g_game.open(useThing)
                        end
                        return true
                    elseif useThing:isMultiUse() then
                        startUseWith(useThing)
                        return true
                    else
                        g_game.use(useThing)
                        return true
                    end
                end

                -- Standard handling for other usable items
                -- For containers (including corpses), only execute quicklooting with Smart Left-Click
                -- Exception: If container has a parent container, open it instead of quicklooting
                if useThing:isContainer() or useThing:isLyingCorpse() then
                    -- Prioritize containers/corpses even if there are creatures on the same tile
                    if useThing:getParentContainer() then
                        -- For containers inside other containers, we want to open them, not quickloot
                        g_game.open(useThing, useThing:getParentContainer())
                        return true
                    elseif useThing:isPickupable() then
                        -- For pickupable containers like quivers, backpacks, etc., open them instead of quicklooting
                        g_game.open(useThing)
                        return true
                    elseif modules.game_quickloot then
                        -- For containers in the world (not inside another container), quickloot
                        g_game.sendQuickLoot(1, useThing)
                        return true
                    end
                elseif useThing:isMultiUse() then
                    startUseWith(useThing)
                    return true
                else
                    local useResult = g_game.use(useThing)

                    if useResult ~= nil then
                        return true
                    end
                end

                -- If we couldn't use the item through any of the above methods,
                -- but it's pickupable, try to pick it up (like in Classic Control mode)
                if useThing:isPickupable() then
                    g_game.move(useThing, useThing:getPosition(), 1)
                    return true
                end

                -- If we couldn't use or pick up the item, try to walk to its position if possible
                local position = useThing:getPosition()
                if position and position.x ~= 0 and autoWalkPos then
                    local player = g_game.getLocalPlayer()
                    player:autoWalk(autoWalkPos)
                    return true
                end

                return true
            end

            -- Only look at things if no usable item was found
            if lookThing and lookThing ~= useThing then
                local lookPosition = lookThing:getPosition()
                local lookTile = nil

                if lookPosition and lookPosition.x ~= 0 then
                    lookTile = g_map.getTile(lookPosition)
                end

                -- For walkable tiles, we want to walk
                if lookTile and lookTile:isWalkable() and autoWalkPos then
                    local player = g_game.getLocalPlayer()
                    player:autoWalk(autoWalkPos)
                    return true
                else
                    -- Only look at the thing if we haven't used it already
                    g_game.look(lookThing)
                    return true
                end
            end

            if autoWalkPos then
                local player = g_game.getLocalPlayer()
                player:autoWalk(autoWalkPos)
                return true
            end
        end

        if keyboardModifiers == KeyboardNoModifier and mouseButton == MouseRightButton then
            createThingMenu(menuPosition, lookThing, useThing, creatureThing)
            return true
        elseif lookThing and keyboardModifiers == KeyboardShiftModifier and
            (mouseButton == MouseLeftButton or mouseButton == MouseRightButton) then
            g_game.look(lookThing)
            return true
        elseif useThing and g_keyboard.isPrimaryModifierOnly(keyboardModifiers) and
            (mouseButton == MouseLeftButton or mouseButton == MouseRightButton) then
            local smartLeftClick = modules.client_options.getOption('smartLeftClick')

            if smartLeftClick then
                local player = g_game.getLocalPlayer()
                -- For containers in the world, Ctrl+Left Click opens them even if there's a creature
                if (useThing:isContainer() or useThing:isLyingCorpse()) and not useThing:getParentContainer() then
                    g_game.open(useThing)
                    return true
                else
                    createThingMenu(menuPosition, lookThing, useThing, creatureThing)
                    return true
                end
            else
                if useThing:isContainer() then
                    if useThing:getParentContainer() then
                        g_game.open(useThing, useThing:getParentContainer())
                    else
                        g_game.open(useThing)
                    end
                    return true
                elseif useThing:isMultiUse() then
                    startUseWith(useThing)
                    return true
                else
                    g_game.use(useThing)
                    return true
                end
            end
            return true
        elseif useThing and useThing:isContainer() and g_keyboard.isPrimaryShiftModifierOnly(keyboardModifiers) and
            (mouseButton == MouseLeftButton or mouseButton == MouseRightButton) then
            g_game.open(useThing)
            return true
        elseif creatureThing and creatureThing:isNpc() and g_keyboard.isAltPressed() and
            (mouseButton == MouseLeftButton or mouseButton == MouseRightButton) then
            g_game.talk("hi")
            return true
        elseif attackCreature and not attackCreature:isNpc() and g_keyboard.isAltPressed() and
            (mouseButton == MouseLeftButton or mouseButton == MouseRightButton) then
            g_game.attack(attackCreature)
            return true
        elseif creatureThing and not creatureThing:isNpc() and autoWalkPos and creatureThing:getPosition().z == autoWalkPos.z and g_keyboard.isAltPressed() and
            (mouseButton == MouseLeftButton or mouseButton == MouseRightButton) then
            g_game.attack(creatureThing)
            return true
        end

        -- classic control
    else
        local lootControlMode = modules.client_options.getOption('lootControlMode')
        local player = g_game.getLocalPlayer()

        -- ###############################
        -- ### MODE 0: LOOT RIGHT CLICK ##
        -- ###############################
        if lootControlMode == 0 then
            -- Right click with no modifiers: main loot functionality
            if mouseButton == MouseRightButton and keyboardModifiers == KeyboardNoModifier then
                -- Handle NPCs first - they should not be attacked
                if creatureThing and creatureThing:isNpc() then
                    local playerPos = player:getPosition()
                    local npcPos = creatureThing:getPosition()
                    if playerPos.z == npcPos.z then
                        local dist = math.max(math.abs(playerPos.x - npcPos.x), math.abs(playerPos.y - npcPos.y))
                        if dist <= 3 then
                            g_game.talk("hi")
                            return true
                        end
                    end
                end
                
                -- Handle creature attacks (match Smart Left-Click behavior)
                if attackCreature and attackCreature ~= player then
                    g_game.attack(attackCreature)
                    return true
                elseif creatureThing and creatureThing ~= player and autoWalkPos and creatureThing:getPosition().z == autoWalkPos.z then
                    g_game.attack(creatureThing)
                    return true
                elseif useThing then
                    -- For containers/corpses
                    if useThing:isContainer() or useThing:isLyingCorpse() then
                        -- For containers inside other containers, we want to open them
                        if useThing:getParentContainer() then
                            g_game.open(useThing, useThing:getParentContainer())
                            return true
                        elseif useThing:isPickupable() then
                            -- For pickupable containers like quivers, backpacks, etc., open them instead of quicklooting
                            g_game.open(useThing)
                            return true
                        elseif table.find({ 3497, 3498, 3499, 3500, 3502, 12902 }, useThing:getId()) then
                            -- For depot chests, lockers, depot boxes, inbox, etc., always open them
                            g_game.open(useThing)
                            return true
                        elseif modules.game_quickloot then
                            -- For containers in the world, quickloot
                            g_game.sendQuickLoot(1, useThing)
                            return true
                        else
                            g_game.open(useThing)
                            return true
                        end
                    elseif useThing:isMultiUse() then
                        startUseWith(useThing)
                        return true
                    else
                        g_game.use(useThing)
                        return true
                    end
                end

                -- Handle pickupable items if no container/corpse was handled
                if lookThing and not lookThing:isCreature() and lookThing:isPickupable() then
                    g_game.move(lookThing, lookThing:getPosition(), 1)
                    return true
                end
            end

            -- SHIFT+Right click: opens containers without quicklooting
            if mouseButton == MouseRightButton and keyboardModifiers == KeyboardShiftModifier then
                if useThing then
                    if useThing:isContainer() or useThing:isLyingCorpse() then
                        if useThing:getParentContainer() then
                            g_game.open(useThing, useThing:getParentContainer())
                        else
                            g_game.open(useThing)
                        end
                        return true
                    elseif useThing:isMultiUse() then
                        startUseWith(useThing)
                        return true
                    else
                        g_game.use(useThing)
                        return true
                    end
                end
            end

            -- #################################
            -- ### MODE 1: LOOT SHIFT+RIGHT  ###
            -- #################################
        elseif lootControlMode == 1 then
            -- Right click with no modifiers: use or open containers
            if mouseButton == MouseRightButton and keyboardModifiers == KeyboardNoModifier then
                -- Handle NPCs first - they should not be attacked
                if creatureThing and creatureThing:isNpc() then
                    local playerPos = player:getPosition()
                    local npcPos = creatureThing:getPosition()
                    if playerPos.z == npcPos.z then
                        local dist = math.max(math.abs(playerPos.x - npcPos.x), math.abs(playerPos.y - npcPos.y))
                        if dist <= 3 then
                            g_game.talk("hi")
                            return true
                        end
                    end
                end
                
                -- Handle creature attacks
                if attackCreature and attackCreature ~= player then
                    g_game.attack(attackCreature)
                    return true
                elseif creatureThing and creatureThing ~= player and autoWalkPos and creatureThing:getPosition().z == autoWalkPos.z then
                    g_game.attack(creatureThing)
                    return true
                elseif useThing then
                    -- For containers
                    if useThing:isContainer() or useThing:isLyingCorpse() then
                        if useThing:getParentContainer() then
                            g_game.open(useThing, useThing:getParentContainer())
                        else
                            g_game.open(useThing)
                        end
                        return true
                    elseif useThing:isMultiUse() then
                        startUseWith(useThing)
                        return true
                    else
                        g_game.use(useThing)
                        return true
                    end
                end
            end

            -- SHIFT+Right click: quickloot on containers
            if mouseButton == MouseRightButton and keyboardModifiers == KeyboardShiftModifier then
                if useThing and (useThing:isContainer() or useThing:isLyingCorpse()) then
                    if modules.game_quickloot then
                        g_game.sendQuickLoot(1, useThing)
                        return true
                    end
                end

                -- Handle pickupable items
                if lookThing and not lookThing:isCreature() and lookThing:isPickupable() then
                    g_game.move(lookThing, lookThing:getPosition(), 1)
                    return true
                end
            end

            -- #############################
            -- ### MODE 2: LOOT LEFT     ###
            -- #############################
        elseif lootControlMode == 2 then
            -- Left click with no modifiers: ONLY for loot functionality
            if mouseButton == MouseLeftButton and keyboardModifiers == KeyboardNoModifier then
                -- ONLY for quicklooting and picking up items, NOT for attacking
                if useThing then
                    -- ONLY quickloot containers/corpses in the game world
                    if (useThing:isContainer() or useThing:isLyingCorpse()) and not useThing:getParentContainer() then
                        -- Only handle containers that are in the game world (not in inventory)
                        if table.find({ 3497, 3498, 3499, 3500, 3502, 12902 }, useThing:getId()) then
                            -- For depot chests, lockers, depot boxes, inbox, etc., always open them
                            g_game.open(useThing)
                            return true
                        elseif modules.game_quickloot then
                            g_game.sendQuickLoot(1, useThing)
                            return true
                        else
                            g_game.open(useThing)
                            return true
                        end
                    end
                end

                -- Handle pickupable items in the game world
                if lookThing and not lookThing:isCreature() and lookThing:isPickupable() then
                    g_game.move(lookThing, lookThing:getPosition(), 1)
                    return true
                end
            end

            -- Right click for Loot: Left mode - use items instead of showing context menu
            if mouseButton == MouseRightButton and keyboardModifiers == KeyboardNoModifier then
                -- Handle NPCs first - they should not be attacked
                if creatureThing and creatureThing:isNpc() then
                    local playerPos = player:getPosition()
                    local npcPos = creatureThing:getPosition()
                    if playerPos.z == npcPos.z then
                        local dist = math.max(math.abs(playerPos.x - npcPos.x), math.abs(playerPos.y - npcPos.y))
                        if dist <= 3 then
                            g_game.talk("hi")
                            return true
                        end
                    end
                end
                
                -- Handle creature attacks
                if attackCreature and attackCreature ~= player then
                    g_game.attack(attackCreature)
                    return true
                elseif creatureThing and creatureThing ~= player and autoWalkPos and creatureThing:getPosition().z == autoWalkPos.z then
                    g_game.attack(creatureThing)
                    return true
                    -- Use the item if it's a container in inventory or use other items
                elseif useThing then
                    if useThing:isContainer() or useThing:isLyingCorpse() then
                        if useThing:getParentContainer() then
                            g_game.open(useThing, useThing:getParentContainer())
                            return true
                        else
                            g_game.open(useThing)
                            return true
                        end
                    elseif useThing:isMultiUse() then
                        startUseWith(useThing)
                        return true
                    else
                        g_game.use(useThing)
                        return true
                    end
                end

                -- Only show context menu when no usable item is present
                if not useThing then
                    createThingMenu(menuPosition, lookThing, useThing, creatureThing)
                    return true
                end
            end
        end

        -- Common key combinations for all Classic Control modes
        if useThing and useThing:isContainer() and g_keyboard.isPrimaryShiftModifierOnly(keyboardModifiers) and
            (mouseButton == MouseLeftButton or mouseButton == MouseRightButton) then
            g_game.open(useThing)
            return true
        elseif lookThing and keyboardModifiers == KeyboardShiftModifier and
            (mouseButton == MouseLeftButton or mouseButton == MouseRightButton) then
            g_game.look(lookThing)
            return true
        elseif lookThing and ((g_mouse.isPressed(MouseLeftButton) and mouseButton == MouseRightButton) or
                (g_mouse.isPressed(MouseRightButton) and mouseButton == MouseLeftButton)) then
            g_game.look(lookThing)
            return true
        elseif useThing and g_keyboard.isPrimaryModifierOnly(keyboardModifiers) and
            (mouseButton == MouseLeftButton or mouseButton == MouseRightButton) then
            createThingMenu(menuPosition, lookThing, useThing, creatureThing)
            return true
        elseif creatureThing and creatureThing:isNpc() and g_keyboard.isAltPressed() and
            (mouseButton == MouseLeftButton or mouseButton == MouseRightButton) then
            g_game.talk("hi")
            return true
        elseif attackCreature and not attackCreature:isNpc() and g_keyboard.isAltPressed() and
            (mouseButton == MouseLeftButton or mouseButton == MouseRightButton) then
            g_game.attack(attackCreature)
            return true
        elseif creatureThing and not creatureThing:isNpc() and autoWalkPos and creatureThing:getPosition().z == autoWalkPos.z and g_keyboard.isAltPressed() and
            (mouseButton == MouseLeftButton or mouseButton == MouseRightButton) then
            g_game.attack(creatureThing)
            return true
        end
    end

    local player = g_game.getLocalPlayer()
    player:stopAutoWalk()

    if autoWalkPos and keyboardModifiers == KeyboardNoModifier and mouseButton == MouseLeftButton then
        -- In Classic Control with Loot: Left option, we want to avoid walking when trying to loot
        local classicControl = modules.client_options.getOption('classicControl')
        local lootControlMode = modules.client_options.getOption('lootControlMode')

        if classicControl and lootControlMode == 2 then
            -- Check if there's a corpse or item we should be looting instead of walking
            -- If not, proceed with autowalk
            local isCorpseOrContainer = useThing and (useThing:isContainer() or useThing:isLyingCorpse())

            if not isCorpseOrContainer and
                not (lookThing and not lookThing:isCreature() and lookThing:isPickupable()) then
                player:autoWalk(autoWalkPos)
                if g_game.isAttacking() and g_game.getChaseMode() == ChaseOpponent then
                    g_game.setChaseMode(DontChase)
                end
            end
        else
            player:autoWalk(autoWalkPos)
            if g_game.isAttacking() and g_game.getChaseMode() == ChaseOpponent then
                g_game.setChaseMode(DontChase)
            end
        end
        return true
    end

    return false
end

--- Makes a window modal without greying out the rest: an invisible layer right under it takes
--- every mouse event. The layer goes away with the window; hide and show it along with the window.
function blockInterfaceBehind(window)
    local blocker = g_ui.createWidget('UIWidget', rootWidget)
    blocker:setId('modalBlocker')
    blocker:fill('parent')
    blocker:setPhantom(false)
    blocker:setFocusable(false)
    blocker.onMousePress = function()
        return true
    end
    window:raise()
    window:focus()
    connect(window, {
        onDestroy = function()
            blocker:destroy()
        end
    })
    return blocker
end

-- the single "number of items" window: "Move Items" everywhere and "Retrieve Items" in the stash
function closeCountWindow()
    if countWindow and not countWindow:isDestroyed() then
        countWindow:destroy()
    end
    countWindow = nil
end

--- options: itemId, count and onAccept(amount); optional title, message, height,
--- modal (blocks the rest of the interface) and onClose()
function openCountWindow(options)
    closeCountWindow()

    local widget = g_ui.createWidget('CountWindow', rootWidget)
    countWindow = widget
    widget:setText(options.title or tr('Move Items'))
    widget:setHeight(options.height or 130)
    widget:getChildById('message'):setText(options.message or tr('Set or type the number of\nitems you want to move'))

    local hotkeyBlock = modules.game_hotkeys and modules.game_hotkeys.createHotkeyBlock('stackable_item_dialog')
    connect(widget, {
        onDestroy = function()
            if hotkeyBlock then
                hotkeyBlock.release()
                hotkeyBlock = nil
            end
            if options.onClose then
                addEvent(options.onClose)
            end
        end
    })
    if options.modal then
        blockInterfaceBehind(widget)
    end

    local item = widget:getChildById('item')
    local scrollbar = widget:getChildById('countScrollBar')
    local spinbox = widget:getChildById('spinBox')

    local function showAmount(value)
        item:setItemCount(math.min(value, 100))
        item:setDisplayCount(value)
    end
    item:setItemId(options.itemId)
    showAmount(options.count)

    scrollbar:setMaximum(options.count)
    scrollbar:setMinimum(1)
    scrollbar:setValue(options.count)

    spinbox:setMaximum(options.count)
    spinbox:setMinimum(0)
    spinbox:setValue(0)
    spinbox:hideButtons()
    spinbox:focus()

    local function onTyped(_, value)
        scrollbar:setValue(value)
    end
    spinbox.onValueChange = onTyped
    scrollbar.onValueChange = function(_, value)
        showAmount(value)
        spinbox.onValueChange = nil
        spinbox:setValue(value)
        spinbox.onValueChange = onTyped
    end

    local steps = { Up = 1, Down = -1, Right = 1, Left = -1, PageUp = 10, PageDown = -10 }
    for key, step in pairs(steps) do
        g_keyboard.bindKeyPress(key, function()
            scrollbar:setValue(scrollbar:getValue() + step)
        end, spinbox)
    end

    local function accept()
        local amount = scrollbar:getValue()
        closeCountWindow()
        options.onAccept(amount)
    end
    widget.onEnter = accept
    widget.onEscape = closeCountWindow
    widget:getChildById('buttonOk').onClick = accept
    widget:getChildById('buttonCancel').onClick = closeCountWindow
end

function stashItem(item)
    local position, itemId, stackPos = item:getPosition(), item:getId(), item:getStackPos()
    local count = item:getCount()
    if count == 1 then
        g_game.stashStowItem(position, itemId, count, stackPos, 0)
        return
    end

    openCountWindow({
        itemId = itemId,
        count = count,
        onAccept = function(amount)
            g_game.stashStowItem(position, itemId, amount, stackPos, 0)
        end
    })
end

function moveStackableItem(item, toPos)
    if g_keyboard.isShiftPressed() then
        g_game.move(item, toPos, 1)
        return
    elseif g_keyboard.isCtrlPressed() ~= modules.client_options.getOption('moveStack') then
        g_game.move(item, toPos, item:getCount())
        return
    end

    openCountWindow({
        itemId = item:getId(),
        count = item:getCount(),
        onAccept = function(amount)
            g_game.move(item, toPos, amount)
        end
    })
end

function onSelectPanel(self, checked)
    if checked then
        for k, v in pairs(panelsList) do
            if v.checkbox == self then
                gameSelectedPanel = v.panel
                break
            end
        end
    end
end

function getRootPanel()
    return gameRootPanel
end

function getMapPanel()
    return gameMapPanel
end

function getRightPanel()
    return gameRightPanel
end

function getMainRightPanel()
    return gameMainRightPanel
end

function getLeftPanel()
    return gameLeftPanel
end

function getRightExtraPanel()
    return gameRightExtraPanel
end

function getLeftExtraPanel()
    return gameLeftExtraPanel
end

function getSelectedPanel()
    return gameSelectedPanel
end

function getBottomPanel()
    return gameBottomPanel
end

function getShowTopMenuButton()
    return showTopMenuButton
end

function getGameTopStatsBar()
    return gameTopPanel
end

function getGameBottomStatsBar()
    return gameBottomStatsBarPanel
end

function getGameMapPanel()
    return gameMapPanel
end

function getBottomActionPanel()
    return gameBottomActionPanel
end

function getLeftActionPanel()
    return gameLeftActionPanel
end

function getRightActionPanel()
    return gameRightActionPanel
end

function getBottomLockPanel()
    return gameBottomLockPanel
end

function getRightLockPanel()
    return gameRightLockPanel
end

function getLeftLockPanel()
    return gameLeftLockPanel
end

function getBottomSplitter()
    return bottomSplitter
end

function findContentPanelAvailable(child, minContentHeight)
    if gameSelectedPanel and gameSelectedPanel:isVisible() and gameSelectedPanel:fits(child, minContentHeight, 0) >= 0 then
        return gameSelectedPanel
    end

    for k, v in pairs(panelsList) do
        if v.panel ~= gameSelectedPanel and v.panel:isVisible() and v.panel:fits(child, minContentHeight, 0) >= 0 then
            return v.panel
        end
    end

    return gameSelectedPanel
end

-- Free height of a side panel, not counting "window" itself.
local function panelFreeHeight(panel, window)
    local used = 0
    for _, child in ipairs(panel:getChildren()) do
        if child ~= window and child:isExplicitlyVisible() then
            used = used + child:getHeight()
        end
    end
    return panel:getHeight() - panel:getPaddingTop() - panel:getPaddingBottom() - used
end

-- Chooses the side panel where a mini window is going to be shown. A window keeps its last panel even while
-- closed, so on reopening that panel may be full or hidden: the window stays there when it fits, otherwise it
-- goes to a visible panel with room (selected panel first), and only then is shrunk to the room that is left.
-- With no room anywhere it stays where it is (the panel then closes other windows, as before).
-- "exclude" is a panel that is about to be hidden. Returns the panel, or nil for a window that is not docked.
function placeMiniWindow(window, exclude)
    local current = window:getParent()
    if current and current:getClassName() ~= 'UIMiniWindowContainer' then
        return nil
    end
    if window.moveOnlyToMain then
        return current
    end

    local candidates = {}
    local function add(panel)
        if panel and panel ~= exclude and not panel.ignoreFillAll and not panel.onlyPhantomDrop and
            panel:isVisible() and panel:getWidth() > 0 and not table.find(candidates, panel) then
            table.insert(candidates, panel)
        end
    end
    add(current)
    add(gameSelectedPanel)
    for _, v in ipairs(panelsList) do
        add(v.panel)
    end

    local height = window:getHeight()
    local target, shrinkTo
    for _, panel in ipairs(candidates) do
        if panelFreeHeight(panel, window) >= height then
            target = panel
            break
        end
    end
    if not target and not window:isOn() and window:isResizeable() then
        local minimum = window:getMinimumHeight()
        for _, panel in ipairs(candidates) do
            local free = panelFreeHeight(panel, window)
            if free >= minimum then
                target = panel
                shrinkTo = free
                break
            end
        end
    end
    if not target then
        -- no free room: a panel where shrinking the other windows makes room (the panel does it when showing)
        local minimum = (not window:isOn() and window:isResizeable()) and window:getMinimumHeight() or height
        for _, panel in ipairs(candidates) do
            local room = panelFreeHeight(panel, window)
            for _, child in ipairs(panel:getChildren()) do
                if child ~= window and child:isExplicitlyVisible() and child.isResizeable and not child:isOn() and
                    child:isResizeable() then
                    room = room + child:getHeight() - child:getMinimumHeight()
                end
            end
            if room >= minimum then
                target = panel
                break
            end
        end
    end
    if not target then
        return current
    end

    if target ~= current then
        if current then
            current:removeChild(window)
        end
        target:addChild(window)
        window:saveParent(target)
    end
    if shrinkTo then
        window:setHeight(shrinkTo)
    end
    return target
end

function nextViewMode()
    setupViewMode((currentViewMode + 1) % 3)
end

function setupViewMode(mode)
    if mode == currentViewMode then
        return
    end

    updateSidePanelButtons()

    if currentViewMode == 2 then
        gameMapPanel:addAnchor(AnchorLeft, 'gameLeftPanel', AnchorRight)
        gameMapPanel:addAnchor(AnchorRight, 'gameRightPanel', AnchorLeft)
        gameMapPanel:addAnchor(AnchorBottom, 'bottomSplitter', AnchorTop)
        gameMapPanel:addAnchor(AnchorTop, 'gameTopPanel', AnchorBottom)
        gameRootPanel:addAnchor(AnchorTop, 'parent', AnchorTop)
        gameLeftPanel:setOn(modules.client_options.getOption('showLeftPanel'))
        gameRightExtraPanel:setOn(modules.client_options.getOption('showRightExtraPanel'))
        gameLeftExtraPanel:setOn(modules.client_options.getOption('showLeftExtraPanel'))
        gameLeftPanel:setImageColor('white')
        gameRightPanel:setImageColor('white')
        gameRightExtraPanel:setImageColor('white')
        gameLeftExtraPanel:setImageColor('white')
        gameLeftPanel:setMarginTop(0)
        gameRightPanel:setMarginTop(0)
        gameRightExtraPanel:setMarginTop(0)
        gameLeftExtraPanel:setMarginTop(0)
        gameBottomPanel:setImageColor('white')
    end

    if mode == 0 then
        gameMapPanel:setKeepAspectRatio(true)
        gameMapPanel:setLimitVisibleRange(false)
        gameMapPanel:setZoom(11)
        gameMapPanel:setVisibleDimension({
            width = 15,
            height = 11
        })
    elseif mode == 1 then
        gameMapPanel:setKeepAspectRatio(false)
        gameMapPanel:setLimitVisibleRange(true)
        gameMapPanel:setZoom(11)
        gameMapPanel:setVisibleDimension({
            width = 15,
            height = 11
        })
    elseif mode == 2 then
        local limit = limitedZoom
        gameMapPanel:setLimitVisibleRange(limit)
        gameMapPanel:setZoom(11)
        gameMapPanel:setVisibleDimension({
            width = 15,
            height = 11
        })
        gameMapPanel:fill('parent')
        gameRootPanel:fill('parent')
        gameLeftPanel:setImageColor('alpha')
        gameRightPanel:setImageColor('alpha')
        gameRightExtraPanel:setImageColor('alpha')
        gameLeftExtraPanel:setImageColor('alpha')
        gameLeftPanel:setOn(true)
        gameLeftPanel:setVisible(true)
        gameRightPanel:setOn(true)
        gameRightExtraPanel:setOn(false)
        gameRightExtraPanel:setVisible(false)
        gameLeftExtraPanel:setOn(false)
        gameLeftExtraPanel:setVisible(false)
        gameMapPanel:setOn(true)
        gameBottomPanel:setImageColor('#ffffff88')
    end

    applyMobileMargins()
    currentViewMode = mode
    applyExtendedViewLayout(mode == 2)
    addEvent(updateMapFrame)
end

function limitZoom()
    limitedZoom = true
end

-- What absorbs a change of height (client window resized, bottom action bar
-- shown or hidden): the chat, both, or the game window
local RESIZE_MODES = {
    { id = 'chat', icon = '/images/ui/icon-resize-chat', tooltip = 'This will resize the chat first.' },
    { id = 'both', icon = '/images/ui/icon-resize-mapwindow-and-chat',
      tooltip = 'This will resize chat and screen at the same time.' },
    { id = 'map', icon = '/images/ui/icon-resize-mapwindow', tooltip = 'This will resize the screen image first.' }
}
local DEFAULT_RESIZE_MODE = 'both'
local MIN_ROOT_HEIGHT = 300 -- smaller means the window is minimized

-- height asked for and the one the splitter accepted: keeping the first one
-- (unrounded and unclamped) makes a change and its reverse end where it began
local wantedBottomHeight = nil
local appliedBottomHeight = nil

local function getResizeModeIndex()
    local stored = g_settings.getString('resizeMode')
    if stored == '' then
        stored = DEFAULT_RESIZE_MODE
    end
    for index, mode in ipairs(RESIZE_MODES) do
        if mode.id == stored then
            return index
        end
    end
    return 2
end

function getResizeMode()
    return RESIZE_MODES[getResizeModeIndex()].id
end

function setResizeMode(id)
    g_settings.set('resizeMode', id)
end

local function setBottomHeight(height)
    wantedBottomHeight = height
    appliedBottomHeight = bottomSplitter:canUpdateMargin(math.floor(height + 0.5))
    bottomSplitter:setMarginBottom(appliedBottomHeight)
end

local function currentBottomHeight()
    local margin = bottomSplitter:getMarginBottom()
    -- the player dragged the splitter since: start from what is on screen
    if margin ~= appliedBottomHeight then
        return margin
    end
    return wantedBottomHeight
end

local function canApplyResizeMode()
    return g_game.isOnline() and currentViewMode ~= 2 and
        not modules.client_options.getOption('dontStretchShrink')
end

-- the whole game screen changed its height
function applyResizeMode(newHeight, oldHeight)
    if not canApplyResizeMode() or newHeight == oldHeight or newHeight < MIN_ROOT_HEIGHT or
        oldHeight < MIN_ROOT_HEIGHT then
        return
    end

    local mode = getResizeMode()
    local height = currentBottomHeight()
    if mode == 'chat' then
        -- the game window keeps its size
        setBottomHeight(height + newHeight - oldHeight)
    elseif mode == 'both' then
        setBottomHeight(height * newHeight / oldHeight)
    end
    -- 'map': the chat keeps its height, nothing to do
end

-- the action bars below the game window grew or shrank by `delta` pixels
function onBottomContentChange(delta)
    if not canApplyResizeMode() or delta == 0 then
        return
    end

    local mode = getResizeMode()
    local height = currentBottomHeight()
    if mode == 'map' then
        height = height + delta
    elseif mode == 'both' then
        height = height + delta / 2
    end
    -- 'chat': the same bottom height, the chat gets the difference
    setBottomHeight(height)
end

-- The engine draws a black line around the game view (UIMap::drawSelf). This
-- covers it with the sunken frame of the interface, as in the official client.
-- The rectangle is computed as in UIMap::updateMapSize.
local mapFrame = nil

function updateMapFrame()
    if not mapFrame or mapFrame:isDestroyed() then
        return
    end
    if currentViewMode == 2 then
        mapFrame:hide()
        return
    end

    local padding = gameMapPanel:getPaddingRect()
    local width, height = padding.width - 2, padding.height - 2
    if currentViewMode == 0 then
        local dimension = gameMapPanel:getVisibleDimension()
        local scaled = math.floor(height * dimension.width / dimension.height)
        if scaled <= width then
            width = scaled
        else
            height = math.floor(width * dimension.height / dimension.width)
        end
    end
    local left = math.floor((padding.width - 1) / 2) - math.floor((width - 1) / 2)
    local top = math.floor((padding.height - 1) / 2) - math.floor((height - 1) / 2)

    mapFrame:setSize({ width = width + 2, height = height + 2 })
    mapFrame:setMarginLeft(left - 1)
    mapFrame:setMarginTop(top - 1)
    mapFrame:show()
end

function setupMapFrame()
    mapFrame = g_ui.createWidget('GameMapFrame', gameMapPanel)
    gameMapPanel:moveChildToIndex(mapFrame, 1) -- below everything drawn over the map

    local function later()
        addEvent(updateMapFrame)
    end
    connect(gameMapPanel, {
        onGeometryChange = later,
        onZoomChange = later
    })
    connect(g_game, { onGameStart = later })
    later()
end

-- popup of the bottom splitter: size of the game window (100% is the 15x11 view
-- at 32px per tile) and the button that switches the resize mode
function setupMapScaleIndicator()
    local splitter = gameRootPanel:getChildById('bottomSplitter')
    local popup = g_ui.createWidget('MapScalePopup', gameRootPanel)
    local label = popup:getChildById('scale')
    local button = popup:getChildById('mode')
    local dragging = false
    local hideEvent = nil

    local function showMode()
        local mode = RESIZE_MODES[getResizeModeIndex()]
        button:setIcon(mode.icon)
        button:setTooltip(tr(mode.tooltip))
    end

    local function refreshScale()
        local padding = gameMapPanel:getPaddingRect()
        local scale = math.min(padding.width / (15 * 32), padding.height / (11 * 32))
        label:setText(math.floor(scale * 100) .. '%')
    end

    local function follow()
        local x = g_window.getMousePosition().x - math.floor(popup:getWidth() / 2) - gameRootPanel:getX()
        popup:breakAnchors()
        popup:addAnchor(AnchorLeft, 'parent', AnchorLeft)
        popup:addAnchor(AnchorTop, 'bottomSplitter', AnchorTop)
        popup:setMarginLeft(math.max(0, math.min(x, gameRootPanel:getWidth() - popup:getWidth())))
        popup:setMarginTop(-label:getHeight())
        refreshScale()
        popup:raise()
    end

    local function stopHiding()
        removeEvent(hideEvent)
        hideEvent = nil
    end

    -- stays open while the mouse is on its way to the button or over it
    local function hideWhenLeft()
        stopHiding()
        hideEvent = scheduleEvent(function()
            hideEvent = nil
            if popup:isDestroyed() or not popup:isVisible() then
                return
            end
            if dragging or splitter:isHovered() or popup:containsPoint(g_window.getMousePosition()) then
                refreshScale()
                hideWhenLeft()
            else
                popup:hide()
            end
        end, 150)
    end

    button.onClick = function()
        setResizeMode(RESIZE_MODES[getResizeModeIndex() % #RESIZE_MODES + 1].id)
        showMode()
    end

    connect(splitter, {
        onHoverChange = function(_, hovered)
            if hovered and not popup:isVisible() then
                showMode()
                popup:show()
                follow()
            end
            hideWhenLeft()
        end,
        onMousePress = function()
            dragging = true
        end,
        onMouseMove = function()
            if popup:isVisible() then
                -- the map takes its new size on the next layout pass
                addEvent(follow)
            end
        end,
        onMouseRelease = function()
            dragging = false
        end
    })

    connect(g_game, {
        onGameEnd = function()
            stopHiding()
            popup:hide()
        end
    })
end

function updateStatsBar(dimension, placement)
    StatsBar.updateStatsBarOption(dimension, placement)
end

function onIncreaseLeftPanels()
    if not modules.client_options.getOption('showLeftPanel') then
        modules.client_options.setOption('showLeftPanel', true)
    elseif not modules.client_options.getOption('showLeftExtraPanel') then
        modules.client_options.setOption('showLeftExtraPanel', true)
    end

    -- setOption is a no-op when the value is unchanged, so resync explicitly
    updateSidePanelButtons()
end

-- Exposed as a module function so the side panel options can relocate the mini
-- windows of a panel that is being hidden.
function movePanel(mainpanel)
    for _, widget in pairs(mainpanel:getChildren()) do
        if widget and widget.UIMiniWindowContainer then
            local wasOpen = widget:isExplicitlyVisible()
            local panel = wasOpen and placeMiniWindow(widget, mainpanel) or nil
            if not panel or panel == mainpanel then
                -- closed, or open with no room anywhere: park it (closed) in the right panel
                if wasOpen then
                    widget:close()
                end
                mainpanel:removeChild(widget)
                gameRightPanel:addChild(widget)
                widget:saveParent(gameRightPanel)
            end
        end
    end
end

function onDecreaseLeftPanels()
    if modules.client_options.getOption('showLeftExtraPanel') then
        modules.client_options.setOption('showLeftExtraPanel', false)
    elseif not g_platform.isMobile() and modules.client_options.getOption('showLeftPanel') then
        modules.client_options.setOption('showLeftPanel', false)
    end

    -- setOption is a no-op when the value is unchanged, so resync explicitly
    updateSidePanelButtons()
end

function onIncreaseRightPanels()
    modules.client_options.setOption('showRightExtraPanel', true)
    updateSidePanelButtons()
end

function onDecreaseRightPanels()
    modules.client_options.setOption('showRightExtraPanel', false)
    updateSidePanelButtons()
end

function setupOptionsMainButton()
    if logOutMainButton then
        return
    end

    logOutMainButton = modules.game_mainpanel.addSpecialToggleButton('logoutButton', tr('Exit'),
        '/images/options/button_logout',
        tryLogout)
end

function checkAndOpenLeftPanel()
    if not modules.client_options.getOption('showLeftPanel') then
        modules.client_options.setOption('showLeftPanel', true)
    end
end

function applyExtendedViewLayout(extendedView)
    if extendedView == isExtendedViewActive then return end
    isExtendedViewActive = extendedView

    local buttons = { leftIncreaseSidePanels, rightIncreaseSidePanels,
        rightDecreaseSidePanels, leftDecreaseSidePanels }

    if extendedView then
        for _, btn in ipairs(buttons) do
            btn:hide()
        end

        if not g_platform.isMobile() then
            gameBottomPanel:breakAnchors()
            gameBottomPanel:bindRectToParent()
            gameBottomPanel:setDraggable(true)
        else
            gameBottomPanel:setWidth(g_window.getWidth() - mobileConfig.mobileWidthJoystick -
                mobileConfig.mobileWidthShortcuts)
            gameBottomPanel:setPosition({
                x = mobileConfig.mobileWidthJoystick,
                y = gameBottomPanel:getY()
            })
        end
        gameBottomPanel:getChildById('rightResizeBorder'):setMaximum(gameBottomPanel:getWidth())
        gameBottomPanel:getChildById('bottomResizeBorder'):enable()
        gameBottomPanel:getChildById('rightResizeBorder'):enable()
        gameMainRightPanel:setHeight(0)
        gameMainRightPanel:setImageColor('alpha')
        gameBottomPanel:addAnchor(AnchorTop, 'gameBottomActionPanel', AnchorBottom)
        gameBottomPanel:addAnchor(AnchorBottom, 'parent', AnchorBottom)
        gameLeftActionPanel:setImageSource(nil)
        gameRightActionPanel:setImageSource(nil)
        gameLeftActionPanel:setBorderWidthRight(0)
        gameRightActionPanel:setBorderWidthLeft(0)
    else
        -- Reset to normal view
        gameMainRightPanel:setHeight(200)
        gameMainRightPanel:setMarginTop(0)
        gameMainRightPanel:setImageColor('white')
        gameLeftActionPanel:setImageSource('/images/ui/actionbar/actionbar_background-light')
        gameRightActionPanel:setImageSource('/images/ui/actionbar/actionbar_background-light')
        gameLeftActionPanel:setBorderWidthRight(1)
        gameRightActionPanel:setBorderWidthLeft(1)
        for _, btn in ipairs(buttons) do
            btn:setMarginTop(0)
            btn:show()
        end

        -- Reset bottom panel
        gameBottomPanel:setDraggable(false)

        -- Set anchors
        if not g_platform.isMobile() then
            gameBottomPanel:breakAnchors()
            gameBottomPanel:addAnchor(AnchorLeft, 'gameLeftExtraPanel', AnchorRight)
            gameBottomPanel:addAnchor(AnchorRight, 'gameRightExtraPanel', AnchorLeft)
            gameBottomPanel:addAnchor(AnchorTop, 'gameBottomCooldownPanel', AnchorBottom)
            gameBottomPanel:addAnchor(AnchorBottom, 'parent', AnchorBottom)
        end
        gameBottomPanel:getChildById('bottomResizeBorder'):disable()
        gameBottomPanel:getChildById('rightResizeBorder'):disable()

        -- Move children back to gameMainRightPanel
        local children = gameRightPanel:getChildren()
        for _, child in ipairs(children) do
            if child.moveOnlyToMain then
                child:setParent(gameMainRightPanel)
            end
        end
    end

    addEvent(function()
        modules.game_console.setExtendedView(extendedView)
        modules.game_minimap.extendedView(extendedView)
        modules.game_healthinfo.extendedView(extendedView)
        modules.game_inventory.extendedView(extendedView)
        modules.client_topmenu.extendedView(extendedView)
        modules.game_mainpanel.toggleExtendedViewButtons(extendedView)
    end)
end

function toggleInternalFocus()
    for reason, _ in pairs(focusReason) do
        if reason == 'bosscooldown' then
            modules.game_analyser.toggleBossCDFocus(false)
        end
    end
end

function isInternalLocked()
    if not focusReason or table.empty(focusReason) then
        return false
    end
    return true
end

function toggleFocus(value, reason)
    if not reason then
        reason = ''
    end
    if not value then
        getBottomPanel():focus()
        if not reason then
            reason = ''
        end

        focusReason[reason] = nil
    else
        focusReason[reason] = true
    end

    if not value and #focusReason ~= 0 then
        return
    end

    gameRightPanel:setFocusable(value)
    gameLeftPanel:setFocusable(value)
    gameRightExtraPanel:setFocusable(value)
    gameLeftExtraPanel:setFocusable(value)
end
