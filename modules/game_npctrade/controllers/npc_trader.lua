function controllerNpcTrader:onOpenNpcTrade(items, currencyId, currencyName)
    local ui = controllerNpcTrader.ui
    if not ui or not ui:isVisible() then
        controllerNpcTrader:initNpcWindow()
    end
    local isNewSession = not controllerNpcTrader.isTradeOpen
    if isNewSession then
        controllerNpcTrader.isTradeOpen = true
        controllerNpcTrader:updateDialogGeometry() -- the trade addon widens the dialog by 202
        controllerNpcTrader:updateFlagWidth()
        controllerNpcTrader.buyItems = {}
        controllerNpcTrader.sellItems = {}
        controllerNpcTrader.currencyId = currencyId or controllerNpcTrader.DEFAULT_CURRENCY_ID
        controllerNpcTrader.currencyName = currencyName or controllerNpcTrader.DEFAULT_CURRENCY_NAME
    else
        if currencyId then
            controllerNpcTrader.currencyId = currencyId
        end
        if currencyName then
            controllerNpcTrader.currencyName = currencyName
        end
    end

    if items and type(items) == "table" then
        controllerNpcTrader.buyItems = {}
        controllerNpcTrader.sellItems = {}
        controllerNpcTrader.selectedItem = nil
        for _, itemData in ipairs(items) do
            local ptr = itemData[1]
            local name = itemData[2]
            local weight = itemData[3] / 100
            local buyPrice = itemData[4]
            local sellPrice = itemData[5]
            if buyPrice > 0 then
                table.insert(controllerNpcTrader.buyItems, {
                    ptr = ptr,
                    name = name,
                    weight = weight,
                    price = buyPrice,
                    count = 1
                })
            end
            if sellPrice > 0 then
                table.insert(controllerNpcTrader.sellItems, {
                    ptr = ptr,
                    name = name,
                    weight = weight,
                    price = sellPrice,
                    count = 1
                })
            end
        end
    end

    -- currency: a pile of 250 (cumulativeCount: 250), no count drawn. animated: true needs nothing here:
    -- the item draws its phases with the appearance durations (tibia coin 12 phases; the gold coin has a
    -- single phase in 15.40, so it is still in the official client too)
    local currencyIcon = controllerNpcTrader:findWidget("#tradeCurrencyIcon")
    if currencyIcon then
        local item = Item.create(controllerNpcTrader.currencyId)
        if item then
            item:setCount(250)
            currencyIcon:setItem(item)
        else
            currencyIcon:setItemId(controllerNpcTrader.currencyId)
        end
        currencyIcon:setShowCount(false)
    end
    controllerNpcTrader:setupTradeWidgets()

    if isNewSession then
        -- Initial State
        local initialMode = controllerNpcTrader.BUY
        if #controllerNpcTrader.buyItems > 0 then
            initialMode = controllerNpcTrader.BUY
        elseif #controllerNpcTrader.sellItems > 0 then
            initialMode = controllerNpcTrader.SELL
        end

        controllerNpcTrader.tradeMode = initialMode
        controllerNpcTrader.searchText = ""
        controllerNpcTrader.itemBatchSize = controllerNpcTrader.ITEM_BATCH_SIZE
        controllerNpcTrader.loadedItems = 0
        controllerNpcTrader.currentList = {}

        -- the trade options are kept between sessions (g_settings 'npcTrade')
        controllerNpcTrader:loadTradeSettings()
        controllerNpcTrader:updateDialogGeometry()

        controllerNpcTrader:setTradeMode(initialMode)
    else
        controllerNpcTrader.allTradeItems = (controllerNpcTrader.tradeMode == controllerNpcTrader.BUY) and
                                                controllerNpcTrader.buyItems or controllerNpcTrader.sellItems
        controllerNpcTrader:filterTradeList(controllerNpcTrader.searchText or "")
        controllerNpcTrader:refreshPlayerGoods(true)
    end
end

function controllerNpcTrader:setTradeMode(mode)
    self.tradeMode = mode
    self.selectedItem = nil

    -- Buy / Sell are a ButtonGroup, but the official print shows both raised: the mode is only
    -- told by the tooltips. Nothing is selected when the list opens or the mode changes (print:
    -- empty preview, empty Amount, Price 0). client.exe 15.40: switchToBuyItems / switchToSellItems call
    -- FUN_1404524d0(this, 0, 0), selectedTypeId 0, so Sell also opens with nothing selected.
    self:updateListSource()
    self:refreshPlayerGoods(true)
end

-- Buy / Sell clicked: clear the search and go back to the top of the list (NpcTrade.qml)
function controllerNpcTrader:onTradeTabClick(mode)
    local input = self:findWidget("#tradeSearchInput")
    if input then
        input:setText("")
    end
    self.searchText = ""
    local list = self:findWidget("#tradeListScroll")
    if list and list.setVirtualOffset then
        list:setVirtualOffset({ x = 0, y = 0 })
    end
    self:setTradeMode(mode)
end

function controllerNpcTrader:updateListSource()
    if self.tradeMode == controllerNpcTrader.BUY then
        self.allTradeItems = self.buyItems
    else
        self.allTradeItems = self.sellItems
    end
    self:filterTradeList(self.searchText or "")
end

function controllerNpcTrader:loadNextBatch()
    if not self.currentList then
        return
    end

    local total = #self.currentList
    local current = self.loadedItems
    if current >= total then
        return
    end

    local limit = math.min(total, current + self.itemBatchSize)
    for i = current + 1, limit do
        table.insert(self.tradeItems, self.currentList[i])
    end
    self.loadedItems = limit
end

function controllerNpcTrader:onTradeScroll(widget, offset)
    if self.loadedItems >= #self.currentList then
        return
    end
    local rowHeight = controllerNpcTrader.ITEM_ROW_HEIGHT
    local contentHeight = self.loadedItems * rowHeight
    local viewportHeight = widget:getHeight()
    local maxScroll = math.max(0, contentHeight - viewportHeight)
    local value = offset.y
    if value >= maxScroll - controllerNpcTrader.SCROLL_THRESHOLD then
        self:loadNextBatch()
    end
end

-- The reactive *for engine repaints each row's data in place via __for_values on
-- reorder but never physically moves widgets (watchlist.lua: "no move callbacks"),
-- and the one-shot *trade-item attribute is not re-evaluated. So child.tradeItem
-- goes stale once the sell list re-sorts and the row shown no longer matches the
-- one clicked. The live item is always __for_values[1]; child.tradeItem is a fallback.
function controllerNpcTrader:getRowItem(child)
    return (child.__for_values and child.__for_values[1]) or child.tradeItem
end

function controllerNpcTrader:onTradeListRendered()
    local list = self:findWidget("#tradeListScroll")
    if list then
        if not list.onScrollEventConnected then
            list.onScrollChange = function(widget, offset)
                self:onTradeScroll(widget, offset)
            end
            list.onScrollEventConnected = true
        end
        for i = 1, list:getChildCount() do
            local child = list:getChildByIndex(i)
            local item = self:getRowItem(child)
            if item then
                -- canBeTraded: the TibiaText colour (#C0C0C0 on the official print), otherwise "Disabled" (grey3)
                local canTrade = self:canTradeItem(item)
                local color = canTrade and '#c0c0c0' or '#707070'
                local infoBlock = child:getChildByIndex(2)
                if infoBlock then
                    local nameLabel = infoBlock:getChildById("nameLabel")
                    local infoLabel = infoBlock:getChildById("infoLabel")
                    if nameLabel then
                        nameLabel:setColor(color)
                    end
                    if infoLabel then
                        infoLabel:setColor(color)
                    end
                end

                child.onMouseRelease = function(widget, mousePos, mouseButton)
                    -- resolve live at click time: the row may have been repainted
                    -- to a different item since this handler was bound.
                    self:onTradeItemMouseRelease(self:getRowItem(widget), widget, mousePos, mouseButton)
                end
            end
        end
        self:refreshRowHighlight()
    end
end

-- tableViewSelectionColor (#585858) on the selected good only; rows are recycled, so this runs
-- after every render and every selection
function controllerNpcTrader:refreshRowHighlight()
    local list = self:findWidget("#tradeListScroll")
    if not list then
        return
    end
    for i = 1, list:getChildCount() do
        local child = list:getChildByIndex(i)
        local selected = self.selectedItem ~= nil and self:getRowItem(child) == self.selectedItem
        child:setBackgroundColor(selected and '#585858' or 'alpha')
    end
end

function controllerNpcTrader:onTradeItemMouseRelease(item, widget, mousePos, mouseButton)
    if mouseButton == MouseRightButton then
        self:openGoodsMenu(item, mousePos)
        return true
    elseif mouseButton == MouseLeftButton then
        self:selectTradeItem(item, widget)
        return true
    end
    return false
end

function controllerNpcTrader:selectTradeItem(item, widget)
    self.selectedItem = item
    self:refreshRowHighlight()

    -- When selling, default the amount to the full sellable stack so a single Sell dumps
    -- everything; buying starts at 1. client.exe 15.40: traderObjectSelected -> FUN_140454410(reset) sets
    -- amountPreselected to 1 when buying and to maximumTradeAmount when selling.
    local defaultAmount = 1
    if item and self.tradeMode == controllerNpcTrader.SELL then
        defaultAmount = self:getMaxTradeAmount(item)
    end
    self:updateAmount(defaultAmount)
end

-- maximumTradeAmount of a good: 100 per trade, 10000 for stackable items; buying is also limited
-- by money and (unless "Ignore capacity") by free capacity, selling by what the player carries.
function controllerNpcTrader:getMaxTradeAmount(item)
    if not item then
        return 0
    end
    local cap = (item.ptr and item.ptr:isStackable()) and controllerNpcTrader.MAX_AMOUNT_STACKABLE or
                    controllerNpcTrader.MAX_AMOUNT_NORMAL
    if self.tradeMode == controllerNpcTrader.SELL then
        return math.max(0, math.min(cap, self:getSellQuantity(item.ptr)))
    end
    local maxAmount = cap
    if item.price and item.price > 0 then
        maxAmount = math.min(maxAmount, math.floor(self:getPlayerMoney() / item.price))
    end
    local weight = tonumber(item.weight) or 0
    if not self.ignoreCapacity and weight > 0 then
        local player = g_game.getLocalPlayer()
        local freeCapacity = player and player:getFreeCapacity() or 0
        maxAmount = math.min(maxAmount, math.floor(freeCapacity / weight))
    end
    return math.max(0, maxAmount)
end

-- TibiaSliderNonLinear: QML inside client.exe 15.40 (zlib resource at 0x15d4b7c), used by NpcTrade.qml with
-- linearUntilValue 50, relativeLinearWidth 0.5, exponentialMidpointPercent 0.1 and the step sizes of SLIDER_STEPS.
-- The slider runs from 0 to 1 in steps of 1 / maximum, so here it has `maximum` positions. Modes:
--   nonLinear (10% of the maximum > 100): left half linear from the minimum to 50, right half
--     a + b * exp(c * x) through 50, 10% of the maximum and the maximum;
--   biLinear (maximum > 100): left half the same, right half linear from 50 to the maximum;
--   linear: the whole slider from the minimum to the maximum.
-- Between the ends the value is rounded to the step of its range, also in the linear modes.
local SLIDER_LINEAR_WIDTH = 0.5
local SLIDER_MIDPOINT_PERCENT = 0.1
local SLIDER_WHEEL_STEP = 0.10    -- TibiaWheelHandler: slider.value +/- 0.10
local SLIDER_MODIFIER_SHIFT = 10  -- TibiaStyle.sliderModifierShift
local SLIDER_MODIFIER_CONTROL = 100 -- TibiaStyle.sliderModifierControl

local function sliderStep(value)
    for _, step in ipairs(controllerNpcTrader.SLIDER_STEPS) do
        if value > step[1] then
            return step[2]
        end
    end
    return 1
end

-- getNextStepSizeThresholdForValue: threshold of the range the value is in (1 below every threshold)
local function sliderThreshold(value)
    for _, step in ipairs(controllerNpcTrader.SLIDER_STEPS) do
        if value > step[1] then
            return step[1]
        end
    end
    return 1
end

-- JavaScript Math.round: halves go up
local function jsRound(value)
    return math.floor(value + 0.5)
end

local function sliderCurve(maxAmount)
    local minAmount = math.min(controllerNpcTrader.MIN_AMOUNT, maxAmount)
    local linear = controllerNpcTrader.SLIDER_LINEAR_UNTIL
    local curve = { minValue = minAmount, maxValue = maxAmount, linear = linear }
    if maxAmount > 0 then
        local x, z = math.max(linear, minAmount), maxAmount
        local y = z * SLIDER_MIDPOINT_PERCENT
        local divisor = x - 2 * y + z
        if divisor ~= 0 and y ~= x then
            curve.a = (x * z - y * y) / divisor
            curve.b = (y - x) * (y - x) / divisor
            curve.c = 2 * math.log((z - y) / (y - x))
        end
        if y > 2 * linear then
            curve.mode = 'nonLinear'
        elseif maxAmount > 2 * linear then
            curve.mode = 'biLinear'
        else
            curve.mode = 'linear'
        end
    else
        curve.mode = 'linear'
    end
    return curve
end

-- valueForSliderPosition, position from 0 to 1
function controllerNpcTrader:sliderValueForPosition(position, maxAmount)
    local curve = sliderCurve(maxAmount)
    local minValue, linear = curve.minValue, curve.linear
    local right = (position - SLIDER_LINEAR_WIDTH) / (1 - SLIDER_LINEAR_WIDTH)
    local leftPart = minValue + (linear - minValue) * position / SLIDER_LINEAR_WIDTH
    local value
    if curve.mode == 'nonLinear' then
        value = position < SLIDER_LINEAR_WIDTH and leftPart or curve.a + curve.b * math.exp(curve.c * right)
    elseif curve.mode == 'biLinear' then
        value = position < SLIDER_LINEAR_WIDTH and leftPart or linear + (maxAmount - linear) * right
    else
        value = minValue + position * (maxAmount - minValue)
    end
    -- toFixed(10): a position of 0.999... counts as the end
    local rounded = math.floor(position * 1e10 + 0.5) / 1e10
    if position > 0 and rounded < 1 then
        local step = sliderStep(value)
        value = jsRound(value / step) * step
    end
    return jsRound(value)
end

-- sliderPositionForValue, position from 0 to 1
function controllerNpcTrader:sliderPositionForValue(value, maxAmount)
    local curve = sliderCurve(maxAmount)
    local minValue, linear = curve.minValue, curve.linear
    if maxAmount == minValue then
        return 0
    end
    local position
    if curve.mode == 'nonLinear' then
        if value < linear then
            position = (value - minValue) * SLIDER_LINEAR_WIDTH / (linear - minValue)
        else
            local exp = math.log((value - curve.a) / curve.b) / curve.c
            position = exp * (1 - SLIDER_LINEAR_WIDTH) + SLIDER_LINEAR_WIDTH
        end
    elseif curve.mode == 'biLinear' then
        if value < linear then
            position = (value - minValue) * SLIDER_LINEAR_WIDTH / (linear - minValue)
        else
            position = SLIDER_LINEAR_WIDTH + (value - linear) / (maxAmount - linear) * (1 - SLIDER_LINEAR_WIDTH)
        end
    else
        position = (value - minValue) / (maxAmount - minValue)
    end
    if position ~= position then -- NaN
        position = 0
    end
    return math.max(0, math.min(1, position))
end

-- scroll bar positions: 0 .. maximum (the official stepSize is 1 / maximum)
function controllerNpcTrader:sliderValueAt(position, maxAmount)
    if maxAmount <= 0 then
        return 0
    end
    return self:sliderValueForPosition(position / maxAmount, maxAmount)
end

function controllerNpcTrader:sliderPositionOf(value, maxAmount)
    if maxAmount <= 0 then
        return 0
    end
    return math.floor(self:sliderPositionForValue(value, maxAmount) * maxAmount + 0.5)
end

-- leftRightPressed: the arrows (and Left / Right) move the value by the step of its range; going down
-- into a lower range stops at its threshold. With Shift the step is 10, with Ctrl 100, both 1000.
function controllerNpcTrader:sliderArrowValue(value, plus, shift, ctrl)
    local direction = plus and 1 or -1
    local newValue
    if shift or ctrl then
        local step = 1
        if shift then
            step = step * SLIDER_MODIFIER_SHIFT
        end
        if ctrl then
            step = step * SLIDER_MODIFIER_CONTROL
        end
        newValue = value + direction * step
    else
        newValue = value + direction * sliderStep(plus and value + 1 or value)
        local oldThreshold, newThreshold = sliderThreshold(value), sliderThreshold(newValue)
        if direction < 0 and oldThreshold > newThreshold then
            newValue = oldThreshold
        else
            local step = sliderStep(newValue)
            newValue = jsRound(newValue / step) * step
        end
    end
    return newValue
end

-- modifiers: the keys of the click, 0 in the repetitions of a held arrow (g_mouse.bindAutoRepeat)
function controllerNpcTrader:stepAmountSlider(plus, modifiers)
    if not self.selectedItem then
        return
    end
    self:updateAmount(self:sliderArrowValue(self.amount or 0, plus,
        bit.band(modifiers or 0, KeyboardShiftModifier) ~= 0, bit.band(modifiers or 0, KeyboardCtrlModifier) ~= 0))
end

-- the arrows and the wheel of the scroll bar follow the official slider, not one position per click
function controllerNpcTrader:hookAmountSlider(scroll)
    if scroll.npcSliderHooked then
        return
    end
    scroll.npcSliderHooked = true
    scroll.onDecrement = function(_, modifiers)
        controllerNpcTrader:stepAmountSlider(false, modifiers)
    end
    scroll.onIncrement = function(_, modifiers)
        controllerNpcTrader:stepAmountSlider(true, modifiers)
    end
    scroll.onMouseWheel = function(widget, mousePos, mouseWheel)
        local maxAmount = controllerNpcTrader.maxTradeAmount or 0
        if not controllerNpcTrader.selectedItem or maxAmount <= 0 then
            return false
        end
        local direction = mouseWheel == MouseWheelUp and 1 or -1
        local position = controllerNpcTrader:sliderPositionForValue(controllerNpcTrader.amount or 0, maxAmount)
        position = math.max(0, math.min(1, position + direction * SLIDER_WHEEL_STEP))
        controllerNpcTrader:updateAmount(controllerNpcTrader:sliderValueForPosition(position, maxAmount))
        return true
    end
end

-- amount: wanted value; fromSlider: the slider is already in place
function controllerNpcTrader:updateAmount(amount, fromSlider)
    amount = tonumber(amount) or 0
    local maxAmount = self.selectedItem and self:getMaxTradeAmount(self.selectedItem) or 0
    local minAmount = math.min(controllerNpcTrader.MIN_AMOUNT, maxAmount)
    amount = math.max(minAmount, math.min(maxAmount, math.floor(amount)))
    self.maxTradeAmount = maxAmount
    self.amount = amount

    local scroll = self:findWidget("#amountScrollBar")
    if scroll and not fromSlider then
        self.updatingSlider = true
        self:hookAmountSlider(scroll)
        scroll:setMinimum(0)
        scroll:setMaximum(maxAmount)
        scroll:setValue(self:sliderPositionOf(amount, maxAmount))
        scroll:setEnabled(maxAmount > 0)
        self.updatingSlider = false
    end
    -- the official Amount field is empty while no good is selected
    local amountText = self.selectedItem and tostring(amount) or ""
    local input = self:findWidget("#amountInput")
    if input and input:getText() ~= amountText and not input:isFocused() then
        input:setText(amountText)
    end

    if self.selectedItem then
        self.totalPrice = self.selectedItem.price * amount
        self.totalWeight = string.format("%.2f", self.selectedItem.weight * amount)
    else
        self.totalPrice = 0
        self.totalWeight = "0.00"
    end
end

function controllerNpcTrader:onAmountScrollBarChange(position)
    position = tonumber(position) or 0
    -- setting the slider from the amount (typed value) must not round that amount again
    if self.updatingSlider or self:sliderPositionOf(self.amount or 0, self.maxTradeAmount or 0) == position then
        return
    end
    self:updateAmount(self:sliderValueAt(position, self.maxTradeAmount or 0), true)
end

function controllerNpcTrader:onAmountInputChange(event)
    local input = event.target
    local text = input:getText()
    local cleanText = text:gsub("[^%d]", "")
    if cleanText ~= text then
        input:setText(cleanText)
        text = cleanText
    end
    if text == "" then
        return
    end
    local wanted = tonumber(text) or 0
    self:updateAmount(wanted)
    if wanted ~= self.amount then
        input:setText(tostring(self.amount))
    end
end

-- Qt elides the row texts at 113 px ("Price 10, 18.00 ..."); the engine only cuts by letters,
-- so the text is measured with a label of the same font. Results are cached: the bindings are
-- evaluated again every frame.
-- 113 px in the QML; the bitmap font is 2-3 px narrower than Qt on these texts ("Price 1, 0.10 oz": 98 px
-- on the official print, 96 here), so the limit is 110 to cut the same texts as the print
-- ("Price 10, 18.00 oz" becomes "Price 10, 18.00 ...", "Price 5, 0.50 oz" stays). ASSUMED(15.40) calibration.
local TRADE_TEXT_WIDTH = 110
local TRADE_TEXT_FONT = 'Verdana Bold-11px' -- defaultTextFont
local elideCache = {}
local measureLabel

-- one-line width of a text: a label on screen may already wrap it, so a hidden one measures
function controllerNpcTrader:measureTextWidth(text, font)
    if not measureLabel then
        measureLabel = g_ui.createWidget('UILabel')
        measureLabel:hide()
    end
    measureLabel:setFont(font or TRADE_TEXT_FONT)
    measureLabel:setText(tostring(text or ""))
    return measureLabel:getTextSize().width
end

function controllerNpcTrader:elideText(text, width)
    text = tostring(text or "")
    width = width or TRADE_TEXT_WIDTH
    local key = width .. "|" .. text
    if elideCache[key] then
        return elideCache[key]
    end
    local result = text
    if self:measureTextWidth(text) > width then
        local length = #text
        repeat
            length = length - 1
            -- Qt keeps the space before the ellipsis ("Price 10, 18.00 ...")
            result = text:sub(1, length) .. "..."
        until length <= 1 or self:measureTextWidth(result) <= width
    end
    elideCache[key] = result
    return result
end

-- "Price %1, %2 oz" (npc_trade_item_price_and_weight); a good without weight shows only "Price %1"
-- (npc_trade_item_price). client.exe 15.40, model data role 0x107 (FUN_140450450).
function controllerNpcTrader:formatPriceAndWeight(item)
    if not item then
        return ""
    end
    if (tonumber(item.weight) or 0) == 0 then
        return tr('Price %s', comma_value(item.price))
    end
    return tr('Price %s, %s oz', comma_value(item.price), comma_value(string.format('%.2f', tonumber(item.weight) or 0)))
end

function controllerNpcTrader:isGoldCurrency()
    return (self.currencyId or controllerNpcTrader.DEFAULT_CURRENCY_ID) == controllerNpcTrader.DEFAULT_CURRENCY_ID
end

-- "Gold:" for gold, "Stock:" for any other currency
function controllerNpcTrader:getBalanceLabel()
    return self:isGoldCurrency() and tr('Gold:') or tr('Stock:')
end

-- numbers with the thousands separator of the official client ("195,256")
function controllerNpcTrader:getBalanceText()
    return comma_value(self:getPlayerMoney())
end

-- gold_balance_tooltip: "Cash: %1 / Bank: %2" (the official one draws the coin icon after each value)
function controllerNpcTrader:getBalanceTooltip()
    if not self:isGoldCurrency() then
        return ""
    end
    local player = g_game.getLocalPlayer()
    local cash = player and player:getResourceBalance(ResourceTypes.GOLD_EQUIPPED) or 0
    local bank = player and player:getResourceBalance(ResourceTypes.BANK_BALANCE) or 0
    return tr('Cash: %s\nBank: %s', comma_value(cash), comma_value(bank))
end

-- npc_trade_ok_buy_tooltip / npc_trade_ok_sell_tooltip, or the "select an item" text
function controllerNpcTrader:getOkTooltip()
    local selling = self.tradeMode == controllerNpcTrader.SELL
    if not self.selectedItem or (self.amount or 0) <= 0 then
        return selling and tr('Please select an item you want to sell') or tr('Please select an item you want to buy')
    end
    local currency = self:isGoldCurrency() and tr('gold') or (self.currencyName or '')
    return tr(selling and 'Sell %dx %s for %s %s' or 'Buy %dx %s for %s %s', self.amount, self.selectedItem.name,
        comma_value(self.totalPrice), currency)
end

-- left click on the selected item looks at it, right click opens the goods menu
-- Amount field (official RowLayout: "Amount:", marginNarrow 2, the field fills the rest of the 127 px).
-- On the official print the field starts 56 px in; the bitmap font measures "Amount:" a little narrower
-- than Qt, so other languages start 56 px plus the extra width of their text. HTML inputs are
-- box-sizing: border-box (data/styles/html.css): the width given is the whole field.
local AMOUNT_ROW_WIDTH = 127
local AMOUNT_FIELD_LEFT = 56
local amountFieldCache = {}
function controllerNpcTrader:getAmountFieldWidth()
    local text = tr('Amount:')
    local width = amountFieldCache[text]
    if not width then
        local extra = math.max(0, self:measureTextWidth(text, TRADE_TEXT_FONT) - self:measureTextWidth('Amount:', TRADE_TEXT_FONT))
        width = AMOUNT_ROW_WIDTH - (AMOUNT_FIELD_LEFT + extra)
        amountFieldCache[text] = width
    end
    return width
end

function controllerNpcTrader:setupTradeWidgets()
    -- the CSS placeholder is fixed text; the translated one is set here
    local search = self:findWidget("#tradeSearchInput")
    if search then
        search:mergeStyle({ placeholder = tr('Type to search') })
    end
    self:setupTradeFocusFrame()
    self:updateOkButtonTutorialMarker() -- kept while okButtonTutorialMarker is set
    local preview = self:findWidget("#tradePreview")
    if preview and not preview.npcTradeBound then
        preview.npcTradeBound = true
        preview.onMouseRelease = function(widget, mousePos, mouseButton)
            if mouseButton == MouseLeftButton then
                if self.selectedItem and self.selectedItem.ptr then
                    g_game.inspectNpcTrade(self.selectedItem.ptr)
                end
                return true
            elseif mouseButton == MouseRightButton then
                self:openGoodsMenu(self.selectedItem, mousePos)
                return true
            end
            return false
        end
    end
end

-- NpcDialog.qml highlightFrame: the white frame shows while the trade has the focus. NpcTrade.qml asks
-- for it (requestTakeFocus) when the search or the amount field gets the active focus, and gives it back
-- (requestReleaseFocus) on ESC in those fields; how the official releases it on a click is below.
local TRADE_FOCUS_FIELDS = { "#tradeSearchInput", "#amountInput" }

-- client.exe 15.40: tradeHasFocus belongs to a TUiFocusManager (TNpcDialogController +0x160). The search
-- or amount field taking the active focus calls onTradeRequestTakeFocus; ESC in them calls
-- onTradeRequestReleaseFocus. While it has the focus a TClickAreaEventFilter watches every mouse press,
-- release and double click of the application: inside the trade area it keeps the focus, outside it
-- releases it. The engine has no global mouse hook for Lua, so here the focus is kept while the focused
-- chain stays inside the trade panel (a mouse press focuses the clicked widget and its parents) and is
-- released when it leaves the panel or the dialog loses the focus (a click elsewhere).
function controllerNpcTrader:updateTradeFocus()
    local focused = false
    if self.isTradeOpen and self.ui and not self.ui:isDestroyed() then
        for _, id in ipairs(TRADE_FOCUS_FIELDS) do
            local field = self:findWidget(id)
            if field and field:isVisible() and field:isActive() then
                focused = true
                break
            end
        end
        if not focused and self.tradeHasFocus then
            local panel = self:findWidget("#tradePanel")
            focused = panel ~= nil and panel:isVisible() and panel:isActive()
        end
    end
    self.tradeHasFocus = focused
    local frame = self:findWidget("#tradeFocusFrame")
    if frame then
        frame:setVisible(focused)
    end
end

-- focus changes come in pieces (new child first, then the old one, then the parents): read the
-- final state on the next frame
function controllerNpcTrader:scheduleTradeFocusUpdate()
    if self.tradeFocusEventPending then
        return
    end
    self.tradeFocusEventPending = true
    addEvent(function()
        self.tradeFocusEventPending = false
        self:updateTradeFocus()
    end)
end

-- ESC in the search or amount field: the focus goes back to the chat line (keepChatInputFocus) or,
-- with the chat off, out of the trade addon
function controllerNpcTrader:releaseTradeFocus()
    self.tradeHasFocus = false
    local input = self:findWidget(".inputConsole")
    if input and input:isEnabled() and input:isVisible() then
        -- the input and its parents, as a mouse press does (UIWidget::recursiveFocus)
        local widget = input
        while widget and widget ~= self.ui do
            widget:focus()
            widget = widget:getParent()
        end
    else
        local panel = self:findWidget("#tradePanel")
        local parent = panel and panel:getParent()
        if parent and parent:getFocusedChild() == panel then
            parent:focusChild(nil, ActiveFocusReason)
        end
    end
    self:updateTradeFocus()
end

function controllerNpcTrader:setupTradeFocusFrame()
    local frame = self:findWidget("#tradeFocusFrame")
    if frame then
        frame:setPhantom(true) -- the list, buttons and fields under it keep their clicks
    end
    for _, id in ipairs(TRADE_FOCUS_FIELDS) do
        local field = self:findWidget(id)
        if field and not field.npcTradeFocusBound then
            field.npcTradeFocusBound = true
            connect(field, { onFocusChange = function() self:scheduleTradeFocusUpdate() end })
            g_keyboard.bindKeyPress('Escape', function() self:releaseTradeFocus() end, field)
        end
    end
    local panel = self:findWidget("#tradePanel")
    if panel and not panel.npcTradeFocusBound then
        panel.npcTradeFocusBound = true
        connect(panel, { onFocusChange = function() self:scheduleTradeFocusUpdate() end })
    end
    self:updateTradeFocus()
end

-- NpcTrade.qml: the Buy/Sell button carries a TibiaTutorialMarker while okButtonTutorialMarker is not
-- 0 (TibiaStyle.noTutorialMarker). The official client only sets it from its built-in tutorial (a
-- recorded session with TGameActionAddGUITutorialMarker); no server packet does, so nothing calls
-- setOkButtonTutorialMarker yet: it is here for a tutorial of ours.
function controllerNpcTrader:setOkButtonTutorialMarker(markerId)
    self.okButtonTutorialMarker = tonumber(markerId) or 0
    self:updateOkButtonTutorialMarker()
end

function controllerNpcTrader:removeOkButtonTutorialMarker()
    if self.tutorialMarkerWidget and not self.tutorialMarkerWidget:isDestroyed() then
        self.tutorialMarkerWidget:destroy()
    end
    self.tutorialMarkerWidget = nil
end

function controllerNpcTrader:updateOkButtonTutorialMarker()
    local button = self:findWidget("#toggleButton")
    local show = (self.okButtonTutorialMarker or 0) ~= 0 and self.isTradeOpen and self.ui
        and not self.ui:isDestroyed() and button ~= nil
    if not show then
        self:removeOkButtonTutorialMarker()
        return
    end
    if not self.tutorialMarkerWidget or self.tutorialMarkerWidget:isDestroyed() then
        self.tutorialMarkerWidget = g_ui.createWidget('TibiaTutorialMarker', self.ui)
        self.tutorialMarkerWidget:setId('okButtonTutorialMarker')
    end
    self.tutorialMarkerWidget:setTarget(button)
end

function controllerNpcTrader:getPlayerMoney()
    if self.playerMoney ~= nil then
        return self.playerMoney
    end
    local player = g_game.getLocalPlayer()
    if not player then
        return 0
    end
    return player:getTotalMoney()
end

-- Equipped items with an active imbuement are already excluded from the goods
-- count the server sends (Item::hasMarketAttributes), so subtracting them again
-- here would hide sellable copies the player carries in containers.
function controllerNpcTrader:onUpdateEquippedImbuements(items)
    local counts = {}
    for _, entry in ipairs(items or {}) do
        local ptr = entry.item
        if ptr then
            local hasActiveImbuement = false
            for _, slot in pairs(entry.slots or {}) do
                if slot.duration and slot.duration > 0 then
                    hasActiveImbuement = true
                    break
                end
            end
            if hasActiveImbuement then
                local id = ptr:getId()
                counts[id] = (counts[id] or 0) + ptr:getCount()
            end
        end
    end
    self.equippedImbuedCounts = counts

    if self.isTradeOpen then
        self:refreshPlayerGoods()
    end
end

function controllerNpcTrader:getEquippedImbuedCount(itemId)
    return (self.equippedImbuedCounts and self.equippedImbuedCounts[itemId]) or 0
end

function controllerNpcTrader:startEquippedImbuementsTracking()
    self.equippedImbuedCounts = {}
    g_game.imbuementDurations(true)
end

function controllerNpcTrader:stopEquippedImbuementsTracking()
    self.equippedImbuedCounts = {}
    if not g_game.isOnline() then
        return
    end
    local tracker = modules.game_imbuementtracker
    local trackerOn = tracker and tracker.imbuementTrackerButton and tracker.imbuementTrackerButton:isOn() or false
    g_game.imbuementDurations(trackerOn)
end

function controllerNpcTrader:getSellQuantity(itemPtr)
    if not itemPtr then
        return 0
    end
    local id = itemPtr:getId()
    local subType = itemPtr:getSubType()
    local key = id .. "_" .. subType
    local inventoryTotal = self.playerItems and self.playerItems[key] or 0

    local player = g_game.getLocalPlayer()
    if self.ignoreEquipped and player then
        local equippedCount = 0
        for i = 1, 10 do
            local item = player:getInventoryItem(i)
            if item and item:getId() == id and item:getSubType() == subType then
                equippedCount = equippedCount + item:getCount()
            end
        end
        equippedCount = math.max(0, equippedCount - self:getEquippedImbuedCount(id))
        return math.max(0, inventoryTotal - equippedCount)
    end

    return inventoryTotal
end

-- canBeTraded: at least one can be bought (money, capacity) or sold (carried)
function controllerNpcTrader:canTradeItem(item)
    return self:getMaxTradeAmount(item) > 0
end

-- repaints the grey / white colour of the rows after a change of money, capacity or goods
function controllerNpcTrader:refreshTradeRows()
    if self.ui and self.isTradeOpen then
        self:onTradeListRendered()
    end
end

function controllerNpcTrader:onPlayerGoods(money, items)
    if not items or type(items) ~= "table" then
        return
    end
    self.playerMoney = money
    local newPlayerItems = {}
    for _, itemData in ipairs(items) do
        local ptr = itemData[1]
        local key = ptr:getId() .. "_" .. ptr:getSubType()
        local count = itemData[2]
        newPlayerItems[key] = (newPlayerItems[key] or 0) + count
    end
    self.playerItems = newPlayerItems
    self:refreshPlayerGoods()
end

function controllerNpcTrader:refreshPlayerGoods(skipFilter)
    local money = self:getPlayerMoney()
    local display = self:findWidget("#playerMoneyDisplay")
    if display then
        display:setText(comma_value(money))
    end
    if not skipFilter and (self.tradeMode == controllerNpcTrader.SELL or self:getSortBy() == 'amount') then
        self:filterTradeList(self.searchText or "")
    else
        self:refreshTradeRows()
    end
    if self.selectedItem then
        self:updateAmount(self.amount)
    end
end

function controllerNpcTrader:sendTrade(item, amount, mode)
    if mode == controllerNpcTrader.BUY then
        g_game.buyItem(item.ptr, amount, self.ignoreCapacity, self.buyWithBackpack)
    else
        g_game.sellItem(item.ptr, amount, self.ignoreEquipped)
    end
end

-- OK button: nothing without an item or amount; more than 100 asks first (unless turned off in
-- the menu); the button stays disabled for 100 ms after a click (clickDelayTimer).
function controllerNpcTrader:executeTrade()
    local item, amount, mode = self.selectedItem, self.amount or 0, self.tradeMode
    if not item or amount <= 0 or self.okButtonLocked then
        return
    end
    local button = self:findWidget("#toggleButton")
    self.okButtonLocked = true
    if button then
        button:setEnabled(false)
    end
    scheduleEvent(function()
        self.okButtonLocked = false
        local okButton = self:findWidget("#toggleButton")
        if okButton then
            okButton:setEnabled(true)
        end
    end, controllerNpcTrader.OK_BUTTON_DELAY)

    if amount > controllerNpcTrader.LARGE_TRADE_AMOUNT and not self.noLargeTradeWarning then
        self:confirmLargeTrade(item, amount, mode)
        return
    end
    self:sendTrade(item, amount, mode)
end

-- Warning before a large trade. client.exe 15.40 (TNPCTradeController, FUN_140452800): amounts from 101
-- to 10000 open GenericConfirmWithDontShowAgainDialog with caption "Warning" (qtTrId warning), the text
-- npc_trade_allow_large_trades_without_warning (%1 = buy/sell in lower case, %2 = amount), the checkbox
-- "Do not show this dialog again!" and Yes/No. Yes (or Enter) trades and saves the checkbox in the same
-- option as the menu entry (onLargeTradeConfirmed, allowLargeTradesWithoutWarning); No (or Escape) closes.
local largeTradeStyleLoaded = false
function controllerNpcTrader:closeLargeTradeWarning()
    if self.largeTradeBox then
        self.largeTradeBox:destroy()
        self.largeTradeBox = nil
    end
end

function controllerNpcTrader:confirmLargeTrade(item, amount, mode)
    self:closeLargeTradeWarning()
    if not largeTradeStyleLoaded then
        g_ui.importStyle('/game_npctrade/styles/largetrade')
        largeTradeStyleLoaded = true
    end
    local verb = mode == controllerNpcTrader.BUY and tr('buy') or tr('sell')
    local window = g_ui.createWidget('NpcLargeTradeWindow', rootWidget)
    self.largeTradeBox = window
    window:getChildById('message'):setText(
        tr('You are about to %s %d items.\nDo you really want to proceed?', verb, amount))
    local checkBox = window:recursiveGetChildById('dontShowAgain')
    -- the official RowLayout gives the checkbox the width of its text; the frame (221 px, measured with the
    -- English text) grows with longer translations, up to the Yes button
    local frame = window:getChildById('dontShowAgainFrame')
    local checkWidth = math.max(212, checkBox:getTextSize().width + 18)
    checkBox:setWidth(math.min(checkWidth, 260))
    frame:setWidth(checkBox:getWidth() + 9)
    local function close()
        self:closeLargeTradeWarning()
    end
    local function yes()
        if checkBox:isChecked() then
            self.noLargeTradeWarning = true
            self:saveTradeSettings()
        end
        close()
        if self.isTradeOpen and self.tradeMode == mode then
            self:sendTrade(item, amount, mode)
        end
    end
    window:getChildById('yesButton').onClick = yes
    window:getChildById('noButton').onClick = close
    window.onEnter = yes
    window.onEscape = close
    window:raise()
    window:focus()
    return window
end

function controllerNpcTrader:clearSearch()
    local input = self:findWidget("#tradeSearchInput")
    if input then
        input:setText("")
        self:filterTradeList("")
    end
end

function controllerNpcTrader:filterTradeList(searchText)
    if not self.allTradeItems then
        return
    end

    self.searchText = searchText
    local lowerSearch = searchText:lower()
    local filteredItems = {}

    for _, item in ipairs(self.allTradeItems) do
        local includeItem = true
        if searchText ~= "" and not item.name:lower():find(lowerSearch, 1, true) then
            includeItem = false
        end

        if includeItem then
            table.insert(filteredItems, item)
        end
    end

    -- the official list follows only the chosen sort (name, price, weight or amount)
    self:sortTradeItems(filteredItems)

    self.currentList = filteredItems
    self.tradeItems = {}
    self.loadedItems = 0
    self:loadNextBatch()

    if #self.currentList > 0 then
        local found = false
        if self.selectedItem then
            for _, item in ipairs(self.currentList) do
                if item == self.selectedItem then
                    found = true;
                    break
                end
            end
        end
        -- When selling, don't keep a selection that has nothing left to sell: move to the first
        -- good that can still be sold, so spamming Sell drains each stack in turn.
        self.drainedSelection = false
        if found and self.tradeMode == controllerNpcTrader.SELL and self.selectedItem
                and self:getSellQuantity(self.selectedItem.ptr) <= 0 then
            found = false
            self.drainedSelection = true
        end
        if not found and not self.drainedSelection then
            -- nothing selected, or the selected good was filtered out: no selection, like the
            -- official list
            self.selectedItem = nil
            self:updateAmount(0)
        elseif not found then
            local first = self.currentList[1]
            for _, item in ipairs(self.currentList) do
                if self:canTradeItem(item) then
                    first = item
                    break
                end
            end
            self:selectTradeItem(first)
        else
            self:updateAmount(self.amount)
        end
    else
        self.selectedItem = nil
        self:updateAmount(0)
    end
end

function controllerNpcTrader:sellAll(delayed, exceptions)
    if type(delayed) == "table" then
        exceptions = delayed
        delayed = false
    end
    exceptions = exceptions or {}

    if self.sellAllWithDelayEvent then
        removeEvent(self.sellAllWithDelayEvent)
        self.sellAllWithDelayEvent = nil
    end

    local queue = {}
    if not self.sellItems or #self.sellItems == 0 then
        return
    end

    for _, entry in ipairs(self.sellItems or {}) do
        local id = entry.ptr:getId()
        if not table.find(exceptions, id) then
            local sellQuantity = self:getSellQuantity(entry.ptr)
            while sellQuantity > 0 do
                local maxPossible = 10000
                local maxAmount = math.min(sellQuantity, maxPossible)

                if delayed then
                    g_game.sellItem(entry.ptr, maxAmount, self.ignoreEquipped)
                    self.sellAllWithDelayEvent = scheduleEvent(function()
                        self:sellAll(true, exceptions)
                    end, 1100)
                    return
                end

                table.insert(queue, {entry.ptr, maxAmount, self.ignoreEquipped})
                sellQuantity = sellQuantity - maxAmount
            end
        end
    end

    for _, entry in ipairs(queue) do
        g_game.sellItem(entry[1], entry[2], entry[3])
    end
end
