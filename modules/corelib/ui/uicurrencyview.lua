-- @docclass
-- TibiaCurrencyView (data/styles/components/currencyview.otui): value box with the currency icon, as the official
-- TibiaCurrencyView: price on the widget text, icon by iconId with the currency name as tooltip, red text when
-- tooLowBalance, the text+icon row at the right (rightAligned) or centred.
-- setBasePrice(text) is the sale of the official one (price + discountPrice): the old price struck out before the
-- widget text, which stays the price to pay; nil takes it away.
-- Style keys: "icon-id: GoldCoin", "right-aligned: true", "too-low-balance: true".
UICurrencyView = extends(UIWidget, 'UICurrencyView')

-- official CURRENCY_DETAILS (images from graphics_resources.rcc, tooltips from client.en.qm)
CurrencyDetails = {
    GoldCoin = { '/images/icons/icon-goldcoin', 'Gold Coins' },
    TibiaCoin = { '/images/icons/icon-tibiacoin', 'Tibia Coins' },
    TibiaCoinTransferable = { '/images/icons/icon-tibiacointransferable', 'Transferable Tibia Coins' },
    PreyWildcards = { '/images/game/prey/official/prey-wildcards-icon', 'Prey Wildcards' },
    InstantRewardAccess = { '/game_rewardwall/images/instant-reward-access-icon', 'Instant Reward Access' },
    CosmeticToken = { '/images/icons/icon-cosmetic-token', 'Cosmetic Tokens' },
    DailyRewardJoker = { '/game_rewardwall/images/icon-daily-reward-joker', 'Daily Reward Jokers' },
    -- ASSUMED(15.40): the .qm text of these two was not read cleanly; the name is the item's
    MonsterBonusPoints = { '/game_cyclopedia/images/charms/charm-points', 'Charm Points' },
    MinorCharmEchoes = { '/game_cyclopedia/images/minor-charm-echoes', 'Minor Charm Echoes' },
    BankGoldCoin = { '/game_cyclopedia/images/houses/icon-bankaccount', 'Gold stored in your bank' },
    GuildBankGoldCoin = { '/images/icons/icon-guildaccount', 'Gold stored in your guild bank' },
    PreyHuntingTaskTokens = { '/images/icons/preyhuntingtask-tokens', 'Hunting Task Points' },
    Dust = { '/images/icons/icon-currency-dust', 'Dust' },
    Slivers = { '/game_forge/images/icon-currency-sliver', 'Slivers' },
    ExaltedCore = { '/game_forge/images/icon-currency-exaltedcore', 'Exalted Core' },
    LesserFragments = { '/images/game/wheel/icon-fragments-lesser', 'Lesser Fragments' },
    GreaterFragments = { '/images/game/wheel/icon-fragments-greater', 'Greater Fragments' },
    BountyPoints = { '/game_taskboard/assets/images/icon-currency-bountypoints', 'Bounty Points' },
    TaskReroll = { '/game_taskboard/assets/images/icon-currency-taskreroll', 'Bounty Reroll Token' },
    SoulSeals = { '/game_taskboard/assets/images/icon-currency-soulseals', 'Soulseals' },
    EliteBountyPoints = { '/game_taskboard/assets/images/icon-currency-elite-bountypoints', 'Elite Bounty Points' },
    LunarAscensionOrbs = { '/images/icons/icon_lunar_ascension_orb_currency', 'Lunar Ascension Orbs' },
}

-- the last digit ends 1 px before the icon and starts 7 px under the top of the box (official prints of the Store, Forge
-- and Wheel)
local TEXT_TO_ICON = 1
local TEXT_TOP = 1
-- official Layout.leftMargin of discountPriceText: marginRelated
local BASE_TO_PRICE = 5

function UICurrencyView.create()
    local view = UICurrencyView.internalCreate()
    view:setFocusable(false)
    view.rightAligned = false
    view.tooLowBalance = false
    return view
end

function UICurrencyView:setIconId(iconId)
    self.iconId = iconId
    local icon = self:getChildById('icon')
    if not icon then
        return
    end
    local detail = CurrencyDetails[iconId]
    icon:setImageSource(detail and detail[1] or '')
    icon:setVisible(detail ~= nil)
    icon:setTooltip(detail and tr(detail[2]) or '')
    self:updateLayout()
end

function UICurrencyView:getIconId()
    return self.iconId
end

function UICurrencyView:setRightAligned(rightAligned)
    self.rightAligned = rightAligned
    self:updateLayout()
end

-- the style's $on state paints the text in $text-currency-low-balance
function UICurrencyView:setTooLowBalance(tooLow)
    self.tooLowBalance = tooLow
    self:setOn(tooLow)
end

-- price before a sale, or nil; the box shows it only when it differs from the price
function UICurrencyView:setBasePrice(text)
    self.basePriceText = text
    if text and not self:getChildById('basePrice') then
        local base = g_ui.createWidget('TibiaStrikeoutText', self)
        base:setId('basePrice')
        base:setPhantom(true)
        base:addAnchor(AnchorRight, 'parent', AnchorRight)
        base:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
        base:setMarginTop(TEXT_TOP)
    end
    self:updateLayout()
end

function UICurrencyView:getBasePrice()
    return self.basePriceText
end

-- places the old price before the row (its right edge rowWidth from the right of the box) and returns the width it
-- takes; official elide ElideRight when it does not fit
local function layoutBasePrice(view, room)
    local base = view:getChildById('basePrice')
    if not base then
        return 0
    end
    local text = view.basePriceText
    local shown = text ~= nil and text ~= view:getText()
    base:setVisible(shown)
    if not shown then
        return 0
    end
    base:setElidedText(text, room)
    return base:getTextSize().width + BASE_TO_PRICE
end

-- the official row is price + icon; the text is the widget text, so only its offset moves
function UICurrencyView:updateLayout()
    local icon = self:getChildById('icon')
    if not icon then
        return
    end
    local margin = 3
    local iconWidth = icon:isVisible() and icon:getImageTextureWidth() or 0
    local iconBlock = iconWidth > 0 and iconWidth + TEXT_TO_ICON or 0
    local textWidth = self:getTextSize().width
    local baseWidth = layoutBasePrice(self, self:getWidth() - 2 * margin - iconBlock - textWidth - BASE_TO_PRICE)
    local base = self:getChildById('basePrice')
    if self.rightAligned then
        self:setTextAlign(AlignRightCenter)
        self:setTextOffset({ x = -(margin + iconBlock), y = TEXT_TOP })
        icon:setMarginRight(margin)
        if base then
            base:setMarginRight(margin + iconBlock + textWidth + BASE_TO_PRICE)
        end
        return
    end
    local rowWidth = baseWidth + textWidth + iconBlock
    local left = math.max(margin, math.floor((self:getWidth() - rowWidth) / 2))
    self:setTextAlign(AlignLeftCenter)
    self:setTextOffset({ x = left + baseWidth, y = TEXT_TOP })
    local right = math.max(margin, self:getWidth() - left - rowWidth)
    icon:setMarginRight(right)
    if base then
        base:setMarginRight(right + iconBlock + textWidth + BASE_TO_PRICE)
    end
end

-- the style is read before the children exist: apply the icon once they do
function UICurrencyView:onSetup()
    if self.iconId then
        self:setIconId(self.iconId)
    end
    self:updateLayout()
end

function UICurrencyView:onTextChange()
    self:updateLayout()
end

function UICurrencyView:onResize()
    self:updateLayout()
end

function UICurrencyView:onStyleApply(styleName, node)
    -- the class field hides the handlers connected to UIWidget (g_tooltip reads "tooltip" there)
    signalcall(UIWidget.onStyleApply, self, styleName, node)
    for name, value in pairs(node) do
        if name == 'icon-id' then
            if value ~= self.iconId then
                self:setIconId(value)
            end
        elseif name == 'right-aligned' then
            self.rightAligned = toboolean(value)
            self:updateLayout()
        elseif name == 'too-low-balance' then
            self:setTooLowBalance(toboolean(value))
        end
    end
end

-- TibiaCurrentBalanceView (data/styles/components/currencyview.otui): the player's current balance of one currency,
-- as the official TibiaCurrentBalanceView: a TibiaCurrencyView whose value, icon and tooltip come from
-- `balance-type` (GoldCoin = inventory + bank, TibiaCoin, TibiaCoinTransferable, Dust, ...) and follow every
-- resource balance the server sends. The screen only places it.
UICurrentBalanceView = extends(UICurrencyView, 'UICurrentBalanceView')

-- a strong list, emptied in onDestroy: a weak key would keep a collected widget a while longer, and touching it
-- crashes the client
local liveBalanceViews = {}

local function groupThousands(n)
    local s = tostring(math.floor(n))
    local sign, digits = s:match('^(-?)(%d+)$')
    if not digits then
        return s
    end
    return sign .. digits:reverse():gsub('(%d%d%d)', '%1,'):reverse():gsub('^,', '')
end

local function resource(id)
    local player = g_game.getLocalPlayer()
    return player and player:getResourceBalance(id) or 0
end

-- maximum of a balance that the server sends in another packet (Dust: the dust limit of the Forge); a module sets
-- BalanceMaximums.Dust = function() return limit end and calls UICurrentBalanceView.refreshAll() when it changes
BalanceMaximums = BalanceMaximums or {}

local function maximumOf(balanceType)
    local provider = BalanceMaximums[balanceType]
    return provider and provider() or nil
end

-- balanceType -> function returning value, tooltip (nil keeps the currency name), an optional maximum and the
-- separator before it
-- (official strings from client.en.qm; the icons of the tooltips become plain text)
BalanceSources = {
    GoldCoin = function()
        local cash, bank = resource(ResourceTypes.GOLD_EQUIPPED), resource(ResourceTypes.BANK_BALANCE)
        return cash + bank, tr('Cash: %s\nBank: %s', groupThousands(cash), groupThousands(bank))
    end,
    BankGoldCoin = function() return resource(ResourceTypes.BANK_BALANCE) end,
    TibiaCoin = function()
        -- ASSUMED(15.40): COIN_NORMAL is the total, the transferable ones included (as the Store reads it)
        local total, transferable = resource(ResourceTypes.COIN_NORMAL), resource(ResourceTypes.COIN_TRANSFERRABLE)
        return total, tr('Total Tibia Coins: %s\nIncluded transferable Tibia Coins: %s', groupThousands(total),
            groupThousands(transferable))
    end,
    TibiaCoinTransferable = function()
        local reserved = resource(ResourceTypes.COIN_AUCTION)
        local tip = reserved > 0 and
            tr('Transferable Tibia Coins\n(%s of your Tibia Coins are currently reserved\nfor e.g. character auctions or other features.)',
                groupThousands(reserved)) or nil
        return resource(ResourceTypes.COIN_TRANSFERRABLE), tip
    end,
    PreyWildcards = function() return resource(ResourceTypes.PREY_WILDCARDS) end,
    PreyHuntingTaskTokens = function() return resource(ResourceTypes.TASK_HUNTING) end,
    -- official "%1/%2" (formatTwoNumbersWithThousandSeparators...: exaltedDustBalance / exaltedDustMaximum)
    Dust = function() return resource(ResourceTypes.FORGE_DUST), nil, maximumOf('Dust'), '/' end,
    Slivers = function() return resource(ResourceTypes.FORGE_SLIVER) end,
    ExaltedCore = function() return resource(ResourceTypes.FORGE_CORES) end,
    LesserFragments = function() return resource(ResourceTypes.LESSER_FRAGMENT) end,
    GreaterFragments = function() return resource(ResourceTypes.GREATER_FRAGMENT) end,
    CosmeticToken = function() return resource(ResourceTypes.COSMETIC_TOKENS) end,
    DailyRewardJoker = function() return resource(ResourceTypes.DAILYREWARD_JOKERS) end,
    BountyPoints = function() return resource(ResourceTypes.BOUNTY_POINTS) end,
    SoulSeals = function() return resource(ResourceTypes.SOULSEALS) end,
    EliteBountyPoints = function() return resource(ResourceTypes.ELITE_BOUNTY_POINTS) end,
    -- not in the official list: the Cyclopedia shows "points / maximum"
    MonsterBonusPoints = function() return resource(ResourceTypes.CHARM), nil, resource(ResourceTypes.MAX_CHARM) end,
    MinorCharmEchoes = function()
        return resource(ResourceTypes.MINOR_CHARM), nil, resource(ResourceTypes.MAX_MINOR_CHARM)
    end,
}

function UICurrentBalanceView.create()
    local view = UICurrentBalanceView.internalCreate()
    view:setFocusable(false)
    view.rightAligned = false
    view.tooLowBalance = false
    liveBalanceViews[view] = true
    return view
end

function UICurrentBalanceView:setBalanceType(balanceType)
    self.balanceType = balanceType
    self:setIconId(balanceType)
    self:refreshBalance()
end

function UICurrentBalanceView:getBalanceType()
    return self.balanceType
end

function UICurrentBalanceView:getBalance()
    return self.balance or 0
end

-- official TextHelper "...WithThousandShortcutsAsMultiString": the full number, or "k"/"kk" when it does not fit
function UICurrentBalanceView:fitBalanceText(value, maximum, separator)
    local function render(v)
        return maximum and (v .. (separator or ' / ') .. groupThousands(maximum)) or v
    end
    local icon = self:getChildById('icon')
    local room = self:getWidth() - 6 - (icon and icon:isVisible() and icon:getImageTextureWidth() + TEXT_TO_ICON or 0)
    local candidates = { groupThousands(value) }
    if not maximum and math.abs(value) >= 10000 then
        candidates[#candidates + 1] = groupThousands(value / 1000) .. 'k'
        candidates[#candidates + 1] = groupThousands(value / 1000000) .. 'kk'
    end
    for i, text in ipairs(candidates) do
        self:setText(render(text))
        if i == #candidates or room <= 0 or self:getTextSize().width <= room then
            return
        end
    end
end

function UICurrentBalanceView:refreshBalance()
    local source = self.balanceType and BalanceSources[self.balanceType]
    if not source or not g_game.isOnline() then
        return
    end
    local value, tooltip, maximum, separator = source()
    self.balance = value
    self:fitBalanceText(value, maximum, separator)
    -- a tooltip of the balance replaces the screen's; once it is gone (no coins reserved any more) the box goes
    -- back to the currency name, so the old note does not stay behind
    local ownTooltip = tooltip ~= nil
    if not ownTooltip and self.ownTooltip then
        local detail = CurrencyDetails[self.balanceType]
        tooltip = detail and tr(detail[2]) or ''
    end
    self.ownTooltip = ownTooltip
    if tooltip then
        self:setTooltip(tooltip)
        local icon = self:getChildById('icon')
        if icon then
            icon:setTooltip(tooltip)
        end
    end
end

function UICurrentBalanceView:onDestroy()
    liveBalanceViews[self] = nil
end

function UICurrentBalanceView:onSetup()
    UICurrencyView.onSetup(self)
    self:refreshBalance()
end

function UICurrentBalanceView:onVisibilityChange(visible)
    if visible then
        self:refreshBalance()
    end
end

function UICurrentBalanceView:onResize()
    UICurrencyView.onResize(self)
    if self.balance then
        self:refreshBalance()
    end
end

function UICurrentBalanceView:onStyleApply(styleName, node)
    UICurrencyView.onStyleApply(self, styleName, node)
    if node['balance-type'] ~= nil and node['balance-type'] ~= self.balanceType then
        self.balanceType = node['balance-type']
        self:setIconId(self.balanceType)
    end
end

local function refreshAllBalanceViews()
    for view in pairs(liveBalanceViews) do
        -- hidden ones too: a window shown later does not tell its children
        if view:isDestroyed() then
            liveBalanceViews[view] = nil
        else
            view:refreshBalance()
        end
    end
end

-- each view follows the balances by itself; the event keeps returning nothing so later modules still get it
connect(g_game, {
    onResourcesBalanceChange = function() refreshAllBalanceViews() end,
    onGameStart = function() refreshAllBalanceViews() end
})

-- TibiaCoinBalanceLongView (balanceType "TibiaCoinLong" of the official Store): "total [coin] (Including:
-- transferable [transferable coin])", the official tooltips on both coins; it follows the coins by itself.
UICoinBalanceLongView = extends(UIWidget, 'UICoinBalanceLongView')

function UICoinBalanceLongView.create()
    local view = UICoinBalanceLongView.internalCreate()
    view:setFocusable(false)
    liveBalanceViews[view] = true
    return view
end

function UICoinBalanceLongView:getBalance()
    return resource(ResourceTypes.COIN_NORMAL), resource(ResourceTypes.COIN_TRANSFERRABLE)
end

function UICoinBalanceLongView:refreshBalance()
    local total, transferableText, transferable = self:getChildById('total'), self:getChildById('transferable')
    if not total or not transferableText or not g_game.isOnline() then
        return
    end
    local coins, transferableCoins = self:getBalance()
    total:setText(groupThousands(coins))
    -- official "(Including:" with the number after one space
    transferableText:setText(tr('(Including:') .. ' ' .. groupThousands(transferableCoins))
    local _, coinTip = BalanceSources.TibiaCoin()
    self:getChildById('coinIcon'):setTooltip(coinTip)
    local _, transferableTip = BalanceSources.TibiaCoinTransferable()
    self:getChildById('transferableIcon'):setTooltip(transferableTip or tr('Transferable Tibia Coins'))
end

function UICoinBalanceLongView:onSetup()
    self:refreshBalance()
end

function UICoinBalanceLongView:onDestroy()
    liveBalanceViews[self] = nil
end

-- for a screen whose balance maximum changed (BalanceMaximums)
function UICurrentBalanceView.refreshAll()
    refreshAllBalanceViews()
end
