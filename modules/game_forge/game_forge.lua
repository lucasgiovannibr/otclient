ForgeController = Controller:new()
ForgeButton = nil

local cloneValue = Helpers.cloneValue
local replaceTableContents = Helpers.replaceTableContents
local normalizeClassPriceEntries = Helpers.normalizeClassPriceEntries
local normalizeTierPriceEntries = Helpers.normalizeTierPriceEntries
-- Don't cache formatHistoryDate as a local since it may be updated
-- local formatHistoryDate = Helpers.formatHistoryDate

-- Store all callback references to prevent garbage collection
ForgeController.callbacks = {}

-- scheduleEvent holds callbacks weakly; cancel every pending event before callbacks is dropped
-- (not "events": that field belongs to Controller and holds the registered event lists)
ForgeController.timers = {}

local function scheduleForgeEvent(name, callback, delay)
    removeEvent(ForgeController.timers[name])
    local event = scheduleEvent(callback, delay)
    ForgeController.timers[name] = event
    return event
end

local function removeForgeEvents()
    for name, event in pairs(ForgeController.timers) do
        removeEvent(event)
        ForgeController.timers[name] = nil
    end
end

ForgeController.showResult = false
ForgeController.showBonus = false

local rightArrow = Helpers.rightArrow
local filledRightArrow = Helpers.filledRightArrow
ForgeController.result = cloneValue(Helpers.baseResult)
ForgeController.baseResult = Helpers.baseResult

function ForgeController:onGameStart()
    self:updateResourceBalances()
        
    -- Store event callbacks to prevent garbage collection
    self.callbacks.onBrowseForgeHistory = onBrowseForgeHistory
    self.callbacks.onOpenForge = onOpenForge
    self.callbacks.forgeResultData = forgeResultData
    self.callbacks.onResourcesBalanceChange = function() self:updateResourceBalances() end
    self.callbacks.onCloseForgeCloseWindows = onCloseForge

    self:registerEvents(g_game, {
        onBrowseForgeHistory = self.callbacks.onBrowseForgeHistory,
        onOpenForge = self.callbacks.onOpenForge,
        onResourcesBalanceChange = self.callbacks.onResourcesBalanceChange,
        forgeResultData = self.callbacks.forgeResultData,
        onCloseForgeCloseWindows = self.callbacks.onCloseForgeCloseWindows
    })

    if not ForgeButton then
        ForgeButton = modules.game_mainpanel.addToggleButton('ForgeButton', tr('Open Exaltation Forge'),
            '/images/options/button-exaltation-forge.png', function()
                self:toggle()
            end)
    end
    self.currentTab = 'conversion'
end

-- unchecks the exalted core options of the fusion and puts their labels back
local function resetCoreOptions()
    local fusion = ForgeController.fusion
    fusion.chanceImprovedChecked = false
    fusion.reduceTierLossChecked = false
    fusion.chanceImprovedLabel = tostring(fusion.chanceBase) .. "%"
    fusion.reduceTierLossLabel = tostring(fusion.reduceTierLossBase) .. "%"
end

-- the item lists are only valid while the server keeps the forge open (it sends them again on each use)
local function clearForgeItems()
    ForgeController.rawOpenForgeData = nil
    ForgeController.fusion.items = {}
    ForgeController.fusion.convergenceItems = {}
    ForgeController.transfer.items = { donors = {}, receivers = {} }
    ForgeController.transfer.convergenceItems = { donors = {}, receivers = {} }
end

local function resetInfo()
    ForgeController.transfer.exaltedCoresLabel = "???"
    ForgeController.transfer.necessaryExaltedCores = 0
    ForgeController.transfer.selected = cloneValue(ForgeController.baseSelected)
    ForgeController.transfer.selectedTarget = cloneValue(ForgeController.baseSelected)
    ForgeController.rawPrice = 0
    ForgeController.formattedPrice = "???"
    ForgeController.transfer.canTransfer = false
    ForgeController.transfer.isConvergence = false
    ForgeController.transfer.title = "Transfer Requirements"
    ForgeController.transfer.dustLabel = ForgeController.transfer.dust
    replaceTableContents(ForgeController.transfer.currentList, ForgeController.transfer.items)
    ForgeController.fusion.title = "Further Items Needed For Fusion"
    ForgeController.fusion.selected = cloneValue(ForgeController.baseSelected)
    ForgeController.fusion.selectedTarget = cloneValue(ForgeController.baseSelected)
    ForgeController.fusion.isConvergence = false
    ForgeController.fusion.canTransfer = false
    ForgeController.fusion.canFusion = false
    resetCoreOptions()
    ForgeController.fusion.dustLabel = ForgeController.fusion.dust
    replaceTableContents(ForgeController.fusion.currentList, ForgeController.fusion.items)
    ForgeController.showResult = false
    ForgeController.showBonus = false
    ForgeController.result = cloneValue(Helpers.baseResult)
    ForgeController.description = ""
    ForgeController.waitingForResult = false
    if ForgeController.resultTimeout then
        removeEvent(ForgeController.resultTimeout)
        ForgeController.resultTimeout = nil
    end
end

function ForgeController:handleDescription(currentType)
    Helpers.handleDescription(ForgeController, currentType)
end

function ForgeController:show(skipRequest)
    resetInfo()
    local needsReload = not self.ui or self.ui:isDestroyed()
    if needsReload then
        self:loadHtml('game_forge.html')
    end
    self:setupTabs()

    if not self.ui then
        return
    end

    if not skipRequest then
        g_game.openPortableForgeRequest()
    end

    self.ui:centerIn('parent')
    self.ui:show()
    self.ui:raise()
    self.ui:focus()

    if ForgeButton then
        ForgeButton:setOn(true)
    end

    self:updateResourceBalances()
end

function ForgeController:hide(keepItems)
    if not keepItems then
        clearForgeItems()
    end
    resetInfo()
    if not self.ui then
        return
    end

    self.ui:hide()

    if ForgeButton then
        ForgeButton:setOn(false)
    end
    if self.ui and not self.ui:isDestroyed() then
        self.ui:destroy()
    end
    self.ui = nil
end

function ForgeController:toggle()
    ForgeController:toggleConversionMenu()
    resetInfo()
    if ForgeController.rawData then
        forgeData(ForgeController.rawData)
    end
    if not self.ui or self.ui:isDestroyed() then
        self:show()
        return
    end

    if self.ui:isVisible() then
        self:hide()
    else
        self:show()
    end
end

ForgeController.currentDust = 0
ForgeController.currentSlivers = 0
ForgeController.currentExaltedCores = 0
ForgeController.rawCurrentGold = 0
ForgeController.currentGold = 0

ForgeController.currentTab = 'conversion'
function ForgeController:updateResourceBalances()
    if not self.ui then
        return
    end

    local player = g_game.getLocalPlayer()
    self.currentDust = player:getResourceBalance(ResourceTypes.FORGE_DUST or 70)
    self.currentSlivers = player:getResourceBalance(ResourceTypes.FORGE_SLIVER)
    self.currentExaltedCores = player:getResourceBalance(ResourceTypes.FORGE_CORES)
    self.rawCurrentGold = player:getTotalMoney() or 0
    self.currentGold = comma_value(self.rawCurrentGold)
    -- the conversion buttons depend on the balances
    self.conversion.handleButtons()
end

-- dust spent by the current mode (convergence costs more)
local function requiredDust(data)
    if data.isConvergence then
        return data.convergenceDust or data.dust or 0
    end
    return data.dust or 0
end

-- exalted cores the checked fusion options cost
local function requiredFusionCores()
    local fusion = ForgeController.fusion
    return (fusion.chanceImprovedChecked and 1 or 0) + (fusion.reduceTierLossChecked and 1 or 0)
end

ForgeController.baseSelected = {
    id = -1,
    tier = 0,
    clip = {},
    count = 0,
    countLabel = "0/1",
    key = "",
    targetTier = 0
}

function ForgeController:onInit()
    g_ui.importStyle('forge_values')
    -- The forge data (0x86) comes in the same network message as the login. The controller connects the events of
    -- onGameStart only on the next cycle, so a listener registered there never saw it: the limit of the dust of the
    -- character (and every other value of the config) stayed at the default, or at the one of the previous character.
    self.callbacks.forgeData = forgeData
    self:registerEvents(g_game, { forgeData = self.callbacks.forgeData })
end

-- Everything the server told about the character who just left. The next one must not see it.
function ForgeController:onGameEnd()
    self:resetCharacterData()
    if self.ui and not self.ui:isDestroyed() then
        self:hide()
    end
end

function ForgeController:resetCharacterData()
    local conversion = self.conversion
    self.rawData = nil
    self.rawOpenForgeData = nil
    self.currentDust = 0
    self.currentSlivers = 0
    self.currentExaltedCores = 0
    self.rawCurrentGold = 0
    self.currentGold = 0
    conversion.dustMax = 100
    conversion.dustCap = 325
    conversion.dustMaxIncreaseCost = dustLimitStageCost(100, 75)
    conversion.dustMaxFrom = nil
    self.showResult = false
    self.showBonus = false
    self.waitingForResult = false
    conversion.handleButtons()
end

-- The value boxes of forge_values.otui. The color goes with the value (first byte 1: red, 2: grey)
-- because the color inherited from the CSS would override one bound in the HTML.
local RED_MARK = ""
local GREY_MARK = ""
-- scheduleEvent holds callbacks weakly: kept here until they run
local pendingPlacements = {}

function ForgeController:forgeValue(value, colorType)
    local red = self:getColor(colorType) == Helpers.red
    -- marked in both colors: the bound text then differs from the shown one and every change reaches the box
    return (red and RED_MARK or GREY_MARK) .. tostring(value)
end

-- text and icon side by side in the middle of a value box
local function placeForgeValue(widget)
    widget:setColor(widget.forgeRed and Helpers.red or Helpers.grey)
    local iconWidth = widget:getIconClip().width
    if iconWidth <= 0 then
        return
    end
    if widget:getStyleName():find('Balance$') then
        -- the balances end next to their icon, at the right side of the box
        widget:setTextOffset({ x = -(iconWidth + 4), y = 2 })
        widget:setIconOffset({ x = math.floor(widget:getWidth() / 2) - math.ceil(iconWidth / 2) - 2, y = 0 })
        return
    end
    local isInline = widget:getStyleName() == 'ForgeDustInline'
    widget:setTextOffset({ x = -math.floor((iconWidth + 2) / 2), y = 1 })
    -- the bare inline values have no box: the icon goes down to the middle of the digits
    widget:setIconOffset({ x = math.floor(widget:getTextSize().width / 2) + (isInline and 3 or 1), y = isInline and 2 or 0 })
end

function layoutForgeValue(widget)
    local text = widget:getText()
    local mark = text:sub(1, 1)
    if mark == RED_MARK or mark == GREY_MARK then
        widget.marked = true
        widget.markedRed = mark == RED_MARK
        widget:setText(text:sub(2))
        return
    end
    if widget.lastText ~= text or widget.marked then
        widget.forgeRed = widget.markedRed == true
        widget.marked = false
        widget.markedRed = false
        widget.lastText = text
    end
    placeForgeValue(widget)
    -- the icon is loaded, the box gets its size and the CSS its color only after this: place it again then
    if not widget.placePending then
        widget.placePending = true
        local callback
        callback = function()
            pendingPlacements[callback] = nil
            widget.placePending = false
            if not widget:isDestroyed() then
                placeForgeValue(widget)
            end
        end
        pendingPlacements[callback] = true
        scheduleEvent(callback, 50)
    end
end

function ForgeController:terminate()
    -- Clean up any pending events
    removeForgeEvents()
    ForgeController.resultTimeout = nil

    -- Clean up all stored callbacks
    if ForgeController.callbacks then
        for key, _ in pairs(ForgeController.callbacks) do
            ForgeController.callbacks[key] = nil
        end
        ForgeController.callbacks = {}
    end
    
    -- Reset flags
    ForgeController.waitingForResult = false
    ForgeController.showResult = false
    ForgeController.showBonus = false
    
    -- Hide UI
    if self.ui and not self.ui:isDestroyed() then
        self:hide()
    end
    
    -- Remove button
    if ForgeButton then
        ForgeButton:destroy()
        ForgeButton = nil
    end
end

function ForgeController:getPrice(prices, itemId, currentTier, isConvergence, isTransfer)
    -- The tables are indexed by the tier the server charges for (see Helpers.normalizeTierPriceEntries):
    -- fusion and convergence fusion: the tier the item reaches (current + 1); transfer: the tier of the
    -- donor item. The convergence transfer charges by the donor tier too, but the server sends that table
    -- without the "- 1" of the others, so it also sits at current + 1.
    local price = 0
    local tier = tonumber(currentTier) or 0

    if isConvergence then
        price = tonumber(prices[tier + 1]) or 0
    else
        local itemPtr = Item.create(itemId, 1)
        local classification = itemPtr and itemPtr.getClassification and itemPtr:getClassification() or 0
        if classification <= 0 then
            self.rawPrice = 0
            self.formattedPrice = "???"
            return self.formattedPrice
        end

        local tiers = prices[classification] or {}
        price = tonumber(tiers[isTransfer and tier or (tier + 1)]) or 0
    end

    -- Guard against negative prices from server data (e.g. uint64 overflow in pushInteger).
    -- A zero price will block forgeAction() via the rawPrice <= 0 check, which is intentional:
    -- the client should not allow forging when the server sends invalid pricing.
    if price < 0 then price = 0 end

    self.rawPrice = price
    self.formattedPrice = comma_value(price)
    return self.formattedPrice
end

local forgeActions = {
    FUSION = 0,
    TRANSFER = 1
}

-- Named callback functions to prevent garbage collection issues
ForgeController.callbacks.closeResultCallback = function()
    ForgeController.showResult = false
    ForgeController.showBonus = false

    -- the server sends the forge again with the result: reopen it with the new items
    local openData = ForgeController.rawOpenForgeData
    ForgeController:hide(true)
    if openData then
        onOpenForge(openData)
    end
end

ForgeController.callbacks.updateBonusButton = function()
    ForgeController.result.buttonLabel = "Close"
    ForgeController.result.bonusAction = ForgeController.callbacks.closeResultCallback
end

ForgeController.callbacks.showBonusCallback = function()
    ForgeController.showResult = false
    ForgeController.showBonus = true

    -- Use the stored callback
    scheduleForgeEvent('updateBonusButton', ForgeController.callbacks.updateBonusButton, 150)
end

function ForgeController:closeResult()
    ForgeController.callbacks.closeResultCallback()
end

function ForgeController:forgeAction(isTransfer)
    local data = isTransfer and ForgeController.transfer or ForgeController.fusion
    local canDoAction = isTransfer and data.canTransfer or data.canFusion
    if data.selected.id == -1 then return end
    if data.selectedTarget.id == -1 then return end
    if not canDoAction then return end

    if ForgeController.rawPrice <= 0 then return end
    if ForgeController.rawCurrentGold < ForgeController.rawPrice then return end
    if ForgeController.currentDust < requiredDust(data) then return end

    if isTransfer then
        if ForgeController.currentExaltedCores < data.necessaryExaltedCores then return end
    elseif not data.isConvergence then
        if ForgeController.currentExaltedCores < requiredFusionCores() then return end
    end

    local actionType = isTransfer and forgeActions.TRANSFER or forgeActions.FUSION

    local chanceImproved = false
    local reduceTierLoss = false

    -- the convergence fusion never uses exalted cores (the server does not read these bytes for it)
    if not isTransfer and not data.isConvergence then
        chanceImproved = data.chanceImprovedChecked
        reduceTierLoss = data.reduceTierLossChecked
    end

    -- Set a flag to indicate we're waiting for a result
    ForgeController.waitingForResult = true
    
    -- Set a timeout to show an error if no result is received
    if ForgeController.resultTimeout then
        removeEvent(ForgeController.resultTimeout)
    end
    
    -- Store the callback function to maintain a reference
    ForgeController.callbacks.timeoutCallback = function()
        if ForgeController.waitingForResult then
            ForgeController.waitingForResult = false
            -- If no result received after 5 seconds, refresh the forge window
            if ForgeController.rawOpenForgeData then
                onOpenForge(ForgeController.rawOpenForgeData)
            end
        end
    end

    -- remembered for the result screen: the packet says what was done, these say with which costs
    ForgeController.lastAction = {
        isTransfer = isTransfer,
        isConvergence = data.isConvergence,
        dust = requiredDust(data),
        price = ForgeController.rawPrice
    }
    
    ForgeController.resultTimeout = scheduleForgeEvent('timeoutCallback', ForgeController.callbacks.timeoutCallback,
        5000)

    g_game.forgeRequest(actionType, data.isConvergence, data.selected.id, data.selected.tier,
        data.selectedTarget.id, chanceImproved, reduceTierLoss)
end

-- Result animation, as in the official client (one tick every RESULT_TICK ms):
-- 1. the arrows fill one by one; 2. the item put in blinks; 3. the arrows empty and both items blink,
-- the right one already with its new tier; 4. the outcome is shown and the button is enabled.
local RESULT_TICK = 125
local RESULT_ARROW_TICKS = 6 -- between two arrows
local RESULT_BLINK_TICKS = 12 -- each blinking phase
local FLASH_SHADER = "Outfit - ForgeFlash"
local HIDDEN_SHADER = "Outfit - cyclopedia-black"

local function resultArrows(filled)
    local arrows = {}
    for i = 1, 3 do
        arrows[i] = { arrow = i <= filled and Helpers.filledRightArrow or Helpers.rightArrow }
    end
    return arrows
end

local function setResultTier(side, tier)
    local result = ForgeController.result
    result[side .. "ShownTier"] = tier
    result[side .. "Clip"] = tier > 0 and Helpers.getBigTierClip(tier) or nil
end

local function finishResult()
    local result = ForgeController.result
    result.arrows = resultArrows(0)
    result.leftShader = ""
    result.rightShader = ""
    if (result.bonus or 0) > 0 then
        result.buttonLabel = "Next"
    end

    if result.success then
        -- the item put in is gone: it was consumed (transfer) or became the result (fusion)
        result.leftItemId = -1
        setResultTier("left", 0)
        setResultTier("right", result.rightTier or 0)
        result.labelResult = "successful"
        result.color = Helpers.resultGreen
    else
        -- failed fusion: the first item stays as it was, the second one lost its tier or was consumed
        result.rightItemId = -1
        setResultTier("right", 0)
        result.labelResult = "failed"
        result.color = Helpers.red
    end
    result.label = result.actionName == "transfer" and "Your transfer was" or "Your fusion attempt was"
    result.finished = true
end

function ForgeController:resultSystemEvent()
    if not ForgeController.ui or ForgeController.ui:isDestroyed() or not ForgeController.showResult then
        return
    end

    local result = ForgeController.result
    local tick = result.tick or 0
    local fillEnd = RESULT_ARROW_TICKS * 2
    local blinkEnd = fillEnd + RESULT_BLINK_TICKS
    local bothEnd = blinkEnd + RESULT_BLINK_TICKS
    -- blinks every two ticks
    local lit = math.floor(tick / 2) % 2 == 0

    if tick < fillEnd then
        result.arrows = resultArrows(math.floor(tick / RESULT_ARROW_TICKS) + 1)
    elseif tick < blinkEnd then
        result.arrows = resultArrows(3)
        result.leftShader = lit and FLASH_SHADER or ""
    elseif tick < bothEnd then
        if tick == blinkEnd then
            result.arrows = resultArrows(0)
            if result.success then
                setResultTier("right", result.rightTier or 0)
                result.rightRevealed = true
            end
        end
        result.leftShader = lit and FLASH_SHADER or ""
        result.rightShader = lit and FLASH_SHADER or (result.rightRevealed and "" or HIDDEN_SHADER)
    else
        finishResult()
        return
    end

    result.tick = tick + 1
    ForgeController.callbacks.continueAnimation = function()
        ForgeController:resultSystemEvent()
    end
    scheduleForgeEvent('continueAnimation', ForgeController.callbacks.continueAnimation, RESULT_TICK)
end

-- 0x89: the server refused the action (it shows the reason in a message box) and closes the forge
function onCloseForge()
    ForgeController.waitingForResult = false
    if ForgeController.resultTimeout then
        removeEvent(ForgeController.resultTimeout)
        ForgeController.resultTimeout = nil
    end
    -- a result being shown stays until the player closes it
    if ForgeController.showResult or ForgeController.showBonus then
        return
    end
    ForgeController:hide()
end

function forgeResultData(rawData)
    -- Clear the waiting flag and timeout
    ForgeController.waitingForResult = false
    if ForgeController.resultTimeout then
        removeEvent(ForgeController.resultTimeout)
        ForgeController.resultTimeout = nil
    end
    
    -- Ensure UI is loaded before showing results
    if not ForgeController.ui or ForgeController.ui:isDestroyed() then
        ForgeController:show(true)
    end
    
    if not ForgeController.ui then
        -- UI failed to load, abort
        return
    end
    
    ForgeController.result = cloneValue(Helpers.baseResult)
    ForgeController.showResult = true
    ForgeController.showBonus = false
    local data = cloneValue(rawData)
    if type(data) == 'table' then
        for key, value in pairs(data) do
            ForgeController.result[key] = value
        end
    end

    ForgeController.result.buttonLabel = "Close"
    ForgeController.result.bonusLabel = "-"


    ForgeController.result.label = ""

    -- the packet says what was done (0 fusion, 1 transfer) and whether it was a convergence
    local isTransfer = tonumber(ForgeController.result.actionType) == forgeActions.TRANSFER
    local isConvergence = ForgeController.result.convergence == true
    ForgeController.result.actionName = isTransfer and "transfer" or "fusion"
    ForgeController.result.title = string.format("%s%s Result", isConvergence and "Convergence " or "",
        isTransfer and "Tier Transfer" or "Fusion")

    local lastAction = ForgeController.lastAction or {}
    local bonus = tonumber(ForgeController.result.bonus) or 0
    local bonusItem, bonusTier, bonusLabel = Helpers.describeFusionBonus(ForgeController.result, bonus, lastAction)

    if not bonusItem then
        ForgeController.result.bonus = 0
        ForgeController.result.bonusAction = ForgeController.callbacks.closeResultCallback
    else
        ForgeController.result.buttonLabel = "Next"
        ForgeController.result.bonusItem = bonusItem
        ForgeController.result.bonusTier = bonusTier
        if bonusTier > 0 then
            ForgeController.result.bonusItemClip = Helpers.getBigTierClip(bonusTier)
        end
        ForgeController.result.bonusLabel = bonusLabel
        ForgeController.result.bonusLines = Helpers.wrapLines(bonusLabel, 52)
        ForgeController.result.bonusAction = ForgeController.callbacks.showBonusCallback
    end

    -- start: the item put in with its tier; on the right the receiver of a transfer as it is (tier 0),
    -- or the fusion result still in shadow
    local result = ForgeController.result
    result.finished = false
    result.tick = 0
    result.leftShader = ""
    result.rightRevealed = isTransfer
    result.rightShader = isTransfer and "" or HIDDEN_SHADER
    setResultTier("left", tonumber(result.leftTier) or 0)
    setResultTier("right", 0)
    result.arrows = resultArrows(0)
    ForgeController.callbacks.startResultAnimation = function()
        ForgeController:resultSystemEvent()
    end
    scheduleForgeEvent('startResultAnimation', ForgeController.callbacks.startResultAnimation, RESULT_TICK)
end

local buttonClip = { x = 0, y = 0, width = 43, height = 20 }
local buttonClipPressed = { x = 0, y = 20, width = 43, height = 20 }
-- FUSION MENU
ForgeController.fusion = {
    prices = {},
    convergencePrices = {},
    grades = {},
    dust = 100,
    convergenceDust = 130,
    reduceTierLoss = 50,
    reduceTierLossLabel = "100%",
    reduceTierLossButtonClip = buttonClip,
    reduceTierLossChecked = false,
    reduceTierLossBase = 100,
    chanceImprovedLabel = "50%",
    improveButtonLabel = "Improve to 65%",
    reduceButtonLabel = "Reduce to 50%",
    chanceImprovedButtonClip = buttonClip,
    chanceImprovedChecked = false,
    chanceImproved = 15,
    chanceBase = 50,
    dustLabel = 100,
    hasConvergence = false,
    isConvergence = false,
    title = "Further Items Needed For Fusion",

    items = {},
    selected = cloneValue(ForgeController.baseSelected),
    selectedTarget = cloneValue(ForgeController.baseSelected),
    canFusion = false,
    currentList = {},
}

-- Store callback in ForgeController to prevent garbage collection
ForgeController.fusion.handleSelect = function(item)
    ForgeController.fusion.selectedTarget = cloneValue(ForgeController.baseSelected)
    ForgeController:handleSelect(ForgeController.fusion, item, false)
end

-- Store callback in ForgeController to prevent garbage collection
ForgeController.fusion.exaltedCoreImprovements = function(currentType)
    if currentType == 'improve-chance' then
        ForgeController.fusion.chanceImprovedChecked = not ForgeController.fusion.chanceImprovedChecked
        if ForgeController.fusion.chanceImprovedChecked then
            ForgeController.fusion.chanceImprovedButtonClip = buttonClipPressed
            ForgeController.fusion.chanceImprovedLabel = tostring(ForgeController.fusion.chanceBase +
                ForgeController.fusion.chanceImproved) .. "%"
        else
            ForgeController.fusion.chanceImprovedButtonClip = buttonClip
            ForgeController.fusion.chanceImprovedLabel = tostring(ForgeController.fusion.chanceBase) .. "%"
        end
    elseif currentType == 'reduce-loss' then
        ForgeController.fusion.reduceTierLossChecked = not ForgeController.fusion.reduceTierLossChecked
        if ForgeController.fusion.reduceTierLossChecked then
            ForgeController.fusion.reduceTierLossButtonClip = buttonClipPressed
            ForgeController.fusion.reduceTierLossLabel = tostring(ForgeController.fusion.reduceTierLoss) .. "%"
        else
            ForgeController.fusion.reduceTierLossButtonClip = buttonClip
            ForgeController.fusion.reduceTierLossLabel = tostring(ForgeController.fusion.reduceTierLossBase) .. "%"
        end
    end
end

function ForgeController:toggleFusionMenu()
    self:showTab('fusion')
end

-- TRANSFER MENU
ForgeController.transfer = {
    prices = {},
    convergencePrices = {},
    grades = {},
    dust = 100,
    convergenceDust = 160,
    hasConvergence = false,
    title = "Transfer Requirements",
    dustLabel = 100,
    exaltedCoresLabel = "???",
    necessaryExaltedCores = 0,
    isConvergence = false,
    items = {
        donors = {},
        receivers = {}
    },
    convergenceItems = {
        donors = {},
        receivers = {}
    },
    currentList = {
        donors = {},
        receivers = {}
    },
    selected = cloneValue(ForgeController.baseSelected),
    selectedTarget = cloneValue(ForgeController.baseSelected),
    canTransfer = false
}
function ForgeController:toggleTransferMenu()
    self:showTab('transfer')
end

local function handleFusionItems(data)
    local currentList = {}

    for i, item in pairs(data) do
        item.key = ("%d_%d"):format(item.id, item.tier)
        if item.tier > 0 then
            item.clip = ItemsDatabase.getTierClip(item.tier)
            item.bigClip = Helpers.getBigTierClip(item.tier)
        end


        item.countLabel = string.format("%d/%d", item.count, 1)
        table.insert(currentList, item)
    end

    table.sort(currentList, function(a, b)
        if a.tier == b.tier then
            return a.id < b.id
        end
        return a.tier > b.tier
    end)

    return currentList
end

-- the four item grids (TibiaItemSelectionGrid). The HTML compares the list by reference, so the same table is
-- returned until an item really changes
local gridSources = {
    fusion = function()
        return ForgeController.fusion.currentList
    end,
    -- convergence fusion: another item of the same slot and tier, or a second copy of the same one
    fusionTarget = function()
        local selected, items = ForgeController.fusion.selected, {}
        for _, item in ipairs(selected.id ~= -1 and ForgeController.fusion.convergenceItems or {}) do
            if item.tier == selected.tier and item.slot == selected.slot and
                (item.key ~= selected.key or item.count >= 2) then
                table.insert(items, item)
            end
        end
        return items
    end,
    donors = function()
        return ForgeController.transfer.currentList.donors
    end,
    receivers = function()
        local selected, items = ForgeController.transfer.selected, {}
        for _, item in ipairs(selected.id ~= -1 and ForgeController.transfer.currentList.receivers or {}) do
            if item.id ~= selected.id and item.slot == selected.slot then
                table.insert(items, item)
            end
        end
        return items
    end
}
local gridCache = {}

function ForgeController:gridItems(name)
    local items, parts = gridSources[name]() or {}, {}
    for _, item in ipairs(items) do
        table.insert(parts, string.format('%s:%s:%s', item.key, item.count, tostring(item.slot)))
    end
    local signature = table.concat(parts, ',')
    local cached = gridCache[name]
    if not cached or cached.signature ~= signature then
        cached = { signature = signature, entries = {} }
        for _, item in ipairs(items) do
            table.insert(cached.entries, {
                id = item.id, tier = item.tier, key = item.key, countText = tostring(item.count), item = item
            })
        end
        gridCache[name] = cached
    end
    return cached.entries
end

ForgeController.gridClick = {
    fusion = function(entry)
        ForgeController.fusion.handleSelect(entry.item)
    end,
    fusionTarget = function(entry)
        ForgeController:handleSelectTarget(entry.item, false)
    end,
    donors = function(entry)
        ForgeController.transfer.handleSelect(entry.item)
    end,
    receivers = function(entry)
        ForgeController:handleSelectTarget(entry.item, true)
    end
}

function ForgeController:handleSelect(data, item, isTransfer)
    data.selected = cloneValue(ForgeController.baseSelected)
    data.selectedTarget = cloneValue(ForgeController.baseSelected)
    data.canFusion = false
    data.canTransfer = false
    local isConvergence = data.isConvergence

    if isTransfer then
        data.selected = item
        data.exaltedCoresLabel = "???"
        data.necessaryExaltedCores = 0
        local targetTier = isConvergence and item.tier or (item.tier - 1)
        for _, values in pairs(data.grades) do
            if values.tier == targetTier then
                data.exaltedCoresLabel = values.exaltedCores
                data.necessaryExaltedCores = values.exaltedCores
                break
            end
        end

        local list = isConvergence and data.convergenceItems or data.items
        local receivers = {}
        for _, _item in pairs(list.receivers) do
            if item.id ~= _item.id then
                table.insert(receivers, _item)
            end
        end

        data.currentList.receivers = receivers
    else
        data.selected = cloneValue(item)
        data.selected.targetTier = data.selected.tier + 1
        data.selected.targetClip = ItemsDatabase.getTierClip(data.selected.targetTier)
        data.selected.targetBigClip = Helpers.getBigTierClip(data.selected.targetTier)

        if not isConvergence then
            data.selectedTarget = cloneValue(item)
            data.selectedTarget.targetTier = data.selectedTarget.tier + 1
            data.selectedTarget.targetClip = ItemsDatabase.getTierClip(data.selectedTarget.targetTier)
        end
    end

    local prices = isConvergence and data.convergencePrices or data.prices
    ForgeController:getPrice(prices, item.id, data.selected.tier, isConvergence, isTransfer)

    -- a regular fusion has its partner already (the same item); transfers and convergence fusions wait
    -- for the second item to be chosen
    if isTransfer or isConvergence then
        return
    end
    if ForgeController.rawPrice > 0 and ForgeController.rawCurrentGold >= ForgeController.rawPrice and
        ForgeController.currentDust >= requiredDust(data) then
        data.canFusion = true
    end
end

-- Store callback in ForgeController to prevent garbage collection
ForgeController.transfer.handleSelect = function(item)
    ForgeController.transfer.exaltedCoresLabel = "???"
    if not item then
        return
    end
    ForgeController:handleSelect(ForgeController.transfer, item, true)
end

function ForgeController:handleSelectTarget(item, isTransfer)
    local data = isTransfer and ForgeController.transfer or ForgeController.fusion
    data.selectedTarget = cloneValue(ForgeController.baseSelected)

    ForgeController.transfer.canTransfer = false
    ForgeController.fusion.canFusion = false
    if not item then
        return
    end

    data.selectedTarget = cloneValue(item)
    local targetTier = 0
    if isTransfer then
        targetTier = data.isConvergence and data.selected.tier or (data.selected.tier - 1)
    else
        targetTier = data.selected.tier + 1
    end

    data.selectedTarget.targetTier = targetTier
    data.selectedTarget.clip = ItemsDatabase.getTierClip(data.selectedTarget.targetTier)

    if ForgeController.currentDust < requiredDust(data) then return end

    if ForgeController.rawPrice > 0 and ForgeController.rawCurrentGold >= ForgeController.rawPrice then
        if isTransfer then
            if ForgeController.currentExaltedCores < ForgeController.transfer.necessaryExaltedCores then
                return
            end
            data.canTransfer = true
        else
            -- convergence fusion: two items of the same slot and tier; picking the selected item itself
            -- needs a second copy of it
            if data.isConvergence then
                if item.key ~= data.selected.key or (tonumber(item.count) or 0) >= 2 then
                    data.canFusion = true
                end
            else
                data.canFusion = true
            end
        end
    end
end

function ForgeController:toggleConvergence(isTransfer)
    local data = isTransfer and ForgeController.transfer or ForgeController.fusion
    data.isConvergence = not data.isConvergence
    data.selected = cloneValue(ForgeController.baseSelected)
    data.selectedTarget = cloneValue(ForgeController.baseSelected)
    ForgeController.formattedPrice = "???"
    ForgeController.rawPrice = 0

    local source = data.isConvergence and data.convergenceItems or data.items

    if isTransfer then
        data.canTransfer = false
        data.exaltedCoresLabel = "???"
        data.necessaryExaltedCores = 0
        if not data.isConvergence then
            data.title = "Transfer Requirements"
            data.dustLabel = data.dust
        else
            data.title = "Convergence Transfer Requirements"
            data.dustLabel = data.convergenceDust
        end
    else
        data.canFusion = false
        if not data.isConvergence then
            data.title = "Further Items Needed For Fusion"
            data.dustLabel = data.dust
        else
            data.dustLabel = data.convergenceDust
            data.title = "Further Items Needed For Convergence Fusion"
        end
    end

    -- Replace contents in-place to preserve the table reference for reactive UI
    replaceTableContents(data.currentList, source)
end

-- TRANSFER MENU

local function handleTransferItems(data)
    local currentList = {
        donors = {},
        receivers = {}
    }
    for slot, currentType in pairs(data) do
        for transferType in pairs(currentType) do
            for __, item in pairs(currentType[transferType]) do
                item.key = string.format("%d_%d", item.id, item.tier)
                item.slot = slot
                if item.tier > 0 then
                    item.clip = ItemsDatabase.getTierClip(item.tier)
                    item.bigClip = Helpers.getBigTierClip(item.tier)
                end
                item.countLabel = string.format("%d/%d", item.count, 1)
                table.insert(currentList[transferType], item)
            end
        end
    end

    table.sort(currentList.donors, function(a, b)
        if a.tier == b.tier then
            return a.id < b.id
        end
        return a.tier > b.tier
    end)


    return currentList
end

local function handleParseConvergenceFusionItems(data)
    local parsedItemsBySlot = {}
    for slot, sloItems in pairs(data) do
        for _, item in pairs(sloItems) do
            item.key = ("%d_%d"):format(item.id, item.tier)
            item.slot = slot
            if item.tier > 0 then
                item.clip = ItemsDatabase.getTierClip(item.tier)
                item.bigClip = Helpers.getBigTierClip(item.tier)
            end


            table.insert(parsedItemsBySlot, item)
        end
    end

    return data, parsedItemsBySlot
end

function onOpenForge(data)
    if type(data) ~= 'table' then
        return
    end
    ForgeController.rawOpenForgeData = data

    -- Don't update if we're showing the result animation or waiting for result
    if ForgeController.showResult or ForgeController.showBonus or ForgeController.waitingForResult then
        return
    end

    resetCoreOptions()
    ForgeController.conversion.dustMax = data.dustLevel or ForgeController.conversion.dustMax or 100
    ForgeController.conversion.dustMaxIncreaseCost = dustLimitStageCost(ForgeController.conversion.dustMax,
        ForgeController.conversion.dustPercentUpgrade or 75)
    ForgeController.conversion.handleButtons()

    -- FUSION ITEMS
    local items = cloneValue(data.fusionItems or {})
    local fusionItems = handleFusionItems(items)
    ForgeController.fusion.items = fusionItems
    replaceTableContents(ForgeController.fusion.currentList, fusionItems)
    local convergenceFusion = cloneValue(data.convergenceFusion or {})
    local _, convergenceItemsBySlot = handleParseConvergenceFusionItems(convergenceFusion)
    ForgeController.fusion.convergenceItems = convergenceItemsBySlot
    -- FUSION ITEMS

    -- TRANSFER ITEMS
    local transfers = cloneValue(data.transfers or {})
    local transferItems = handleTransferItems(transfers)
    ForgeController.transfer.items = transferItems
    replaceTableContents(ForgeController.transfer.currentList, transferItems)

    local convergenceTransfers = cloneValue(data.convergenceTransfers or {})
    local convergenceTransferItems = handleTransferItems(convergenceTransfers)
    ForgeController.transfer.convergenceItems = convergenceTransferItems
    -- TRANSFER ITEMS

    local shouldShow = not ForgeController.ui or ForgeController.ui:isDestroyed() or not ForgeController.ui:isVisible()
    if shouldShow then
        ForgeController:show(true)
        ForgeController:toggleFusionMenu()
    end
end

function forgeData(data)
    ForgeController.rawData = data
    ForgeController:updateResourceBalances()
    -- FUSION
    local classPrices = normalizeClassPriceEntries(data.classPrices)
    if next(classPrices) then
        ForgeController.fusion.prices = classPrices
    end

    local convergenceFusion = normalizeTierPriceEntries(data.convergenceFusionPrices)
    if next(convergenceFusion) then
        ForgeController.fusion.convergencePrices = convergenceFusion
    end

    ForgeController.fusion.grades = data.fusionGrades or {}
    ForgeController.fusion.convergenceDust = data.convergenceDustFusion or 130
    ForgeController.fusion.dust = data.normalDustFusion or 100
    ForgeController.fusion.reduceTierLoss = data.fusionReduceTierLoss or 50
    ForgeController.fusion.chanceImproved = data.fusionChanceImproved or 15
    ForgeController.fusion.chanceBase = data.fusionChanceBase or 50
    ForgeController.fusion.hasConvergence = data.hasConvergence or false
    ForgeController.fusion.dustLabel = requiredDust(ForgeController.fusion)
    -- the button texts follow the rates of the server
    ForgeController.fusion.improveButtonLabel = string.format("Improve to %d%%",
        ForgeController.fusion.chanceBase + ForgeController.fusion.chanceImproved)
    ForgeController.fusion.reduceButtonLabel = string.format("Reduce to %d%%", ForgeController.fusion.reduceTierLoss)
    if not ForgeController.fusion.chanceImprovedChecked then
        ForgeController.fusion.chanceImprovedLabel = tostring(ForgeController.fusion.chanceBase) .. "%"
    else
        ForgeController.fusion.chanceImprovedLabel = tostring(ForgeController.fusion.chanceBase +
            ForgeController.fusion.chanceImproved) .. "%"
    end
    if ForgeController.fusion.reduceTierLossChecked then
        ForgeController.fusion.reduceTierLossLabel = tostring(ForgeController.fusion.reduceTierLoss) .. "%"
    end
    -- FUSION

    -- TRANSFER
    ForgeController.transfer.prices = ForgeController.fusion.prices or {}
    local convergenceTransfer = normalizeTierPriceEntries(data.convergenceTransferPrices)
    if next(convergenceTransfer) then
        ForgeController.transfer.convergencePrices = convergenceTransfer
    end
    ForgeController.transfer.convergenceDust = data.convergenceDustTransfer or 160
    ForgeController.transfer.dust = data.normalDustTransfer or 100
    ForgeController.transfer.hasConvergence = data.hasConvergence or false
    ForgeController.transfer.dustLabel = requiredDust(ForgeController.transfer)
    ForgeController.transfer.grades = data.fusionGrades or {}
    -- TRANSFER

    -- CONVERSION
    -- dustPercent: dust per sliver; dustToSliver: slivers per conversion; dustPercentUpgrade: subtracted from
    -- the current limit to get the price of the next one
    local dustPerSliver = tonumber(data.dustPercent) or 0
    local sliversPerConversion = tonumber(data.dustToSliver) or 0
    if sliversPerConversion <= 0 then
        sliversPerConversion = 3
    end
    if dustPerSliver <= 0 then
        dustPerSliver = 20
    end
    ForgeController.conversion.dustToSliver = sliversPerConversion
    ForgeController.conversion.necessaryDustToSliver = dustPerSliver * sliversPerConversion
    ForgeController.conversion.dustToSilverLabel = string.format("Generate %d", sliversPerConversion)
    ForgeController.conversion.sliverToCore = (tonumber(data.sliverToCore) or 0) > 0 and data.sliverToCore or 50
    ForgeController.conversion.sliverToCoreLabel = "Generate 1"
    ForgeController.conversion.dustCap = (tonumber(data.maxDustCap) or 0) > 0 and data.maxDustCap or 325
    ForgeController.conversion.dustPercentUpgrade = (tonumber(data.dustPercentUpgrade) or 0) > 0 and
        data.dustPercentUpgrade or 75
    local dustMax = (tonumber(data.maxDustLevel) or 0) > 0 and data.maxDustLevel or 100
    ForgeController.conversion.dustMax = dustMax
    ForgeController.conversion.dustMaxIncreaseCost = dustLimitStageCost(dustMax, ForgeController.conversion.dustPercentUpgrade)
    ForgeController.conversion.handleButtons()
    -- CONVERSION
end

function ForgeController:getColor(currentType)
    local red = Helpers.red
    local base = Helpers.grey
    local green = Helpers.green

    if currentType == "dustToSilver" then
        if self.currentDust >= self.conversion.necessaryDustToSliver then
            return base
        else
            return red
        end
    end

    if currentType == "sliverToCore" then
        if self.currentSlivers >= self.conversion.sliverToCore then
            return base
        else
            return red
        end
    end

    if currentType == "increaseDustLimit" then
        if self.currentDust >= self.conversion.dustMaxIncreaseCost then
            return base
        else
            return red
        end
    end

    if currentType == "fusion-preview-count-label" then
        if self.fusion.selected.id == -1 then
            return red
        end
    end

    if currentType == "transfer-preview-count-label" then
        if self.transfer.selected.id == -1 then
            return red
        end
    end

    if currentType == "fusion-dust" then
        local necessaryDust = self.fusion.isConvergence and self.fusion.convergenceDust or self.fusion.dust
        if self.fusion.dustLabel ~= necessaryDust then
            self.fusion.dustLabel = necessaryDust
        end

        if self.currentDust < necessaryDust then
            return red
        end
    end

    if currentType == "transfer-dust" or currentType == "transfer-exalted" then
        if self.transfer.selected.id == -1 then
            return red
        end

        if currentType == "transfer-dust" then
            local necessaryDust = self.transfer.isConvergence and self.transfer.convergenceDust or self.transfer.dust
            if self.transfer.dustLabel ~= necessaryDust then
                self.transfer.dustLabel = necessaryDust
            end
            if self.currentDust < necessaryDust then
                return red
            end
        end
        if currentType == "transfer-exalted" then
            if self.currentExaltedCores < self.transfer.necessaryExaltedCores then
                return red
            end
        end
    end

    if currentType == "price" then
        if self.rawPrice == 0 or self.rawPrice > self.rawCurrentGold then
            return red
        end
    end

    if currentType == "improve-chance" then
        if not self.fusion.chanceImprovedChecked then
            return red
        else
            return green
        end
    end

    if currentType == "reduce-loss" then
        if not self.fusion.reduceTierLossChecked then
            return red
        else
            return green
        end
    end

    if currentType == "improve-chance-cost" then
        if self.currentExaltedCores <= 0 then return red end

        if self.fusion.reduceTierLossChecked and self.currentExaltedCores == 1 then return red end
    end

    if currentType == "reduce-loss-cost" then
        if self.currentExaltedCores <= 0 then return red end

        if self.fusion.chanceImprovedChecked and self.currentExaltedCores == 1 then return red end
    end

    return base
end

-- CONVERSION MENU
ForgeController.conversion = {
    fusionPrices = {},
    dustCap = 325,
    dustMax = 100,
    necessaryDustToSliver = 60,
    dustToSliver = 3,
    sliverToCore = 50,
    dustMaxIncreaseCost = 25,
    dustPercentUpgrade = 75,
    dustToSilverLabel = "Generate 3",
    sliverToCoreLabel = "Generate 1",
    dustMaxLabel = "Raise limit from\n100 to 101",
    disableDustConversion = true,
    disableSliverConversion = true,
    disableIncreaseDustLimit = true,
    types = {
        DUST2SLIVER = 2,
        SLIVER2CORE = 3,
        INCREASE_DUST_LIMIT = 4
    },
}

-- cost of the next dust limit stage. Up to 15.33 each stage adds 1 and costs limit - 75. In 15.40 each stage adds 20
-- and "the unlocking cost remains unchanged" (official news 2026-06-22): 25 for the first stage, +1 per stage already
-- bought, i.e. 25 + (limit - 100) / 20 (total 30,825 dust for the 225 stages up to 4600).
function dustLimitStageCost(limit, base)
    return 25 + math.floor(((limit or 100) - 100) / 20)
end

function ForgeController.conversion.handleButtons()
    local dustMax = ForgeController.conversion.dustMax or 100
    ForgeController.conversion.disableDustConversion = ForgeController.currentDust <
        ForgeController.conversion.necessaryDustToSliver
    ForgeController.conversion.disableSliverConversion = ForgeController.currentSlivers <
        ForgeController.conversion.sliverToCore
    ForgeController.conversion.disableIncreaseDustLimit = ForgeController.currentDust <
        ForgeController.conversion.dustMaxIncreaseCost
    ForgeController.currentDustAndMaxLabel = string.format("%d/%d", ForgeController.currentDust,
        dustMax)
    if dustMax >= ForgeController.conversion.dustCap then
        ForgeController.conversion.dustMaxLabel = "Maximum Reached"
        ForgeController.conversion.dustMaxFrom = nil
        ForgeController.conversion.disableIncreaseDustLimit = true
    else
        -- the two values go on their own line, each followed by the dust icon
        ForgeController.conversion.dustMaxLabel = "Raise limit from"
        ForgeController.conversion.dustMaxFrom = tostring(dustMax)
        ForgeController.conversion.dustMaxTo = "to " .. (dustMax + 20)
    end
end

function ForgeController.conversion.toggle(conversionType)
    local player = g_game.getLocalPlayer()
    if not player then
        return
    end

    if conversionType == ForgeController.conversion.types.DUST2SLIVER then
        local dustBalance = player:getResourceBalance(ResourceTypes.FORGE_DUST) or 0
        if dustBalance < ForgeController.conversion.necessaryDustToSliver then
            return
        end
        g_game.forgeRequest(conversionType)
        return
    end

    if conversionType == ForgeController.conversion.types.SLIVER2CORE then
        local sliverBalance = player:getResourceBalance(ResourceTypes.FORGE_SLIVER) or 0
        if sliverBalance < ForgeController.conversion.sliverToCore then
            return
        end
        g_game.forgeRequest(conversionType)
        return
    end

    if conversionType == ForgeController.conversion.types.INCREASE_DUST_LIMIT then
        local dustBalance = player:getResourceBalance(ResourceTypes.FORGE_DUST) or 0
        local currentNecessaryDust = ForgeController.conversion.dustMaxIncreaseCost
        local maxDustCap = ForgeController.conversion.dustCap
        local maxDustLevel = ForgeController.conversion.dustMax

        if maxDustCap > 0 and maxDustLevel >= maxDustCap then
            return
        end

        if dustBalance < currentNecessaryDust then
            return
        end
        g_game.forgeRequest(conversionType)
    end
end

-- official tab bar of the Forge (TibiaDialogTabBar): Fusion, Transfer, Conversion, History with the official icons
local FORGE_TABS = {
    { 'fusion', 'Fusion', 'toggleFusionMenu' },
    { 'transfer', 'Transfer', 'toggleTransferMenu' },
    { 'conversion', 'Conversion', 'toggleConversionMenu' },
    { 'history', 'History', 'toggleHistoryMenu' },
}

function ForgeController:setupTabs()
    local bar = self.ui and self.ui:recursiveGetChildById('forgeTabs')
    if not bar or #bar:getTabs() > 0 then
        return
    end
    for _, tab in ipairs(FORGE_TABS) do
        bar:addTab(tab[1], tr(tab[2]), '/game_forge/images/tabs/icon-' .. tab[1], {
            onSelect = function()
                self[tab[3]](self)
            end
        })
    end
    bar:setActiveTab(self.currentTab)
end

function ForgeController:showTab(tabId)
    -- each tab starts with its default text
    self.description = ""
    self.currentTab = tabId
    local bar = self.ui and self.ui:recursiveGetChildById('forgeTabs')
    if bar then
        bar:setActiveTab(tabId)
    end
end

function ForgeController:toggleConversionMenu()
    self:showTab('conversion')
end

-- CONVERSION MENU

-- HISTORY MENU
ForgeController.history = {
    currentPage = 0,
    lastPage = 0,
    showPreviousButton = false,
    showNextButton = false,
    list = {}
}
function ForgeController:toggleHistoryMenu()
    self:showTab('history')
    g_game.sendForgeBrowseHistoryRequest(0)
end

local historyActionLabels = {
    [0] = 'Fusion',
    [1] = 'Transfer',
    [2] = 'Conversion',
    [3] = 'Conversion',
    [4] = 'Conversion'
}

-- The server counts the pages from 0 (the page it sends back and the one it is asked for) and sends the
-- number of pages as the last page. Here the pages are counted from 1, as shown.
function onBrowseForgeHistory(page, lastPage, currentCount, historyList)
    lastPage = math.max(tonumber(lastPage) or 1, 1)
    page = math.min(math.max((tonumber(page) or 0) + 1, 1), lastPage)
    currentCount = tonumber(currentCount) or 0
    historyList = type(historyList) == 'table' and historyList or {}

    ForgeController.history.currentPage = page
    ForgeController.history.lastPage = lastPage

    ForgeController.history.showPreviousButton = page > 1
    ForgeController.history.showNextButton = page < lastPage

    for _, entry in ipairs(historyList) do
        entry.createdAt = Helpers.formatHistoryDate(entry.createdAt)
        -- Convert actionType to number if it's a string, then look up the label
        local actionTypeNum = tonumber(entry.actionType) or entry.actionType
        entry.actionType = historyActionLabels[actionTypeNum] or 'Unknown'
        entry.description = entry.description or ''
        if entry.actionType == historyActionLabels[0] or entry.actionType == historyActionLabels[1] then
            -- the fusion and transfer details come as HTML; the first line is the outcome
            -- ("Successful", "Unsuccessful (convergence)")
            local outcome = entry.description:match('^(.-)%s*<br>') or entry.description
            entry.description = outcome:gsub('<[^>]*>', ''):gsub('^%s+', ''):gsub('%s+$', '')
        end
    end
    ForgeController.history.list = historyList
end

function ForgeController.history.onHistoryPreviousPage()
    local currentPage = ForgeController.history.currentPage or 1
    if currentPage <= 1 then
        return
    end

    -- the page before the current one, counted from 0
    g_game.sendForgeBrowseHistoryRequest(currentPage - 2)
end

function ForgeController.history.onHistoryNextPage()
    local currentPage = ForgeController.history.currentPage or 1
    local lastPage = ForgeController.history.lastPage or currentPage

    if currentPage >= lastPage then
        return
    end

    -- the page after the current one, counted from 0
    g_game.sendForgeBrowseHistoryRequest(currentPage)
end
