-- Auxiliar miniWindows
local acceptWindow = nil
local changeNameWindow = nil
local transferPointsWindow = nil
local processingWindow = nil
local messageBox = nil


local coinPacketSize = 25 -- coins are gifted in multiples of it; the server sends it at login
local openingShortcut = false -- the Store is being opened on the page of a shortcut

local offerDescriptions = {}
local reasonCategory = {}
local bannersHome = {}

local currentIndex = 1

-- /*=============================================
-- =            To-do                  =
-- =============================================*/
-- - Fix filter functionality
-- - Correct HTML string syntax
-- - cache
-- - try on outfit
-- - improve homePanel/hystoryPanel

GameStore = {}
-- == Enums ==--
GameStore.website = {
    --IMAGES_URL =  "http://localhost/images/store/" --./game_store --https://docs.opentibiabr.com/opentibiabr/downloads/website-applications/applications#store-for-client-13-1
}

GameStore.CoinType = {
    Coin = 0,
    Transferable = 1
}

GameStore.ClientOfferTypes = {
	CLIENT_STORE_OFFER_OTHER = 0,
	CLIENT_STORE_OFFER_NAMECHANGE = 1,
	CLIENT_STORE_OFFER_WORLD_TRANSFER = 2,
	CLIENT_STORE_OFFER_HIRELING = 3, --idk
	CLIENT_STORE_OFFER_CHARACTER = 4,--idk
	CLIENT_STORE_OFFER_TOURNAMENT = 5,--idk
	CLIENT_STORE_OFFER_CONFIRM = 6,--idk
}

GameStore.States = {
    STATE_NONE = 0,
    STATE_NEW = 1,
    STATE_SALE = 2,
    STATE_TIMED = 3
}

GameStore.SendingPackets = {
    S_CoinBalance = 0xDF, -- 223
    S_StoreError = 0xE0, -- 224
    S_RequestPurchaseData = 0xE1, -- 225
    S_CoinBalanceUpdating = 0xF2, -- 242
    S_OpenStore = 0xFB, -- 251
    S_StoreOffers = 0xFC, -- 252
    S_OpenTransactionHistory = 0xFD, -- 253
    S_CompletePurchase = 0xFE -- 254
}

GameStore.RecivedPackets = {
    C_StoreEvent = 0xE9, -- 233
    C_TransferCoins = 0xEF, -- 239
    C_ParseHirelingName = 0xEC, -- 236
    C_OpenStore = 0xFA, -- 250
    C_RequestStoreOffers = 0xFB, -- 251
    C_BuyStoreOffer = 0xFC, -- 252
    C_OpenTransactionHistory = 0xFD, -- 253
    C_RequestTransactionHistory = 0xFE -- 254
}

-- /*=============================================
-- =            Local Function auxiliaries      =
-- =============================================*/

local function showPanel(panel)
    if panel == "HomePanel" then
        controllerShop.ui.HomePanel:setVisible(true)
        controllerShop.ui.panelItem:setVisible(false)
        controllerShop.ui.transferHistory:setVisible(false)
    elseif panel == "transferHistory" then
        controllerShop.ui.HomePanel:setVisible(false)
        controllerShop.ui.panelItem:setVisible(false)
        controllerShop.ui.transferHistory:setVisible(true)
    elseif panel == "panelItem" then
        controllerShop.ui.HomePanel:setVisible(false)
        controllerShop.ui.panelItem:setVisible(true)
        controllerShop.ui.transferHistory:setVisible(false)
    end
end

local function destroyWindow(windows)
    if type(windows) == "table" then
        for _, window in ipairs(windows) do
            if window and not window:isDestroyed() then
                window:destroy()
                window = nil
            end
        end
    else
        if windows and not windows:isDestroyed() then
            windows:destroy()
            windows = nil
        end
    end
end

-- A dialog of the Store never lies on top of it: the Store is hidden while any dialog is open and comes
-- back when the last one is destroyed.
local storeDialogs = {}
local restoreStore = false

local function openOverStore(window)
    if next(storeDialogs) == nil then
        restoreStore = controllerShop.ui:isVisible()
    end
    storeDialogs[window] = true
    controllerShop.ui:hide()
    connect(window, {
        onDestroy = function()
            storeDialogs[window] = nil
            if next(storeDialogs) == nil and restoreStore and g_game.isOnline() then
                controllerShop.ui:show()
                controllerShop.ui:raise()
                controllerShop.ui:focus()
            end
        end
    })
    window:raise()
    window:focus()
    return window
end

-- message of the Store: bold text, as wide as the text needs
local function showStoreMessage(title, message)
    local box = displayErrorBox(title, message)
    local content = box.content
    content:setFont('Verdana Bold-11px')
    content:setTextAutoResize(false)
    content:setTextWrap(false)
    content:resizeToText()
    local width = math.max(246, math.min(600, content:getTextSize().width + 36))
    box:setWidth(width)
    content:setWidth(width - 32)
    content:setTextWrap(true)
    content:setText(message) -- wraps again, now with the final width
    content:resizeToText()
    content:setWidth(width - 32)
    content:setMarginTop(28) -- the text sits 4px higher than in the other message boxes
    box:setHeight(content:getHeight() + 84)
    return openOverStore(box)
end

local function getPageLabelHistory()
    local text = controllerShop.ui.transferHistory.lblPage:getText()
    local currentPage, pageCount = text:match("Page (%d+)/(%d+)")
    return tonumber(currentPage), tonumber(pageCount)
end

-- the pictures of the products, categories and banners all come from the address that the server
-- sends at login (coinImagesURL in its config.lua)
local function setImagenHttp(widget, url, isIcon)
    local function apply(path)
        if isIcon then
            widget:setIcon(path)
        else
            widget:setIcon("")
            widget:setImageSource(path)
        end
    end
    -- the "loading" and "error" figures keep their own size in the middle, they are not stretched
    local function placeholder(path)
        if isIcon then
            widget:setIcon(path)
        else
            widget:setImageSource("")
            widget:setIconAlign(AlignCenter)
            widget:setIcon(path)
        end
    end

    local errorImage = "/game_store/images/dynamic-image-error" .. (isIcon and "_13x13" or "")
    local base = GameStore.website.IMAGES_URL
    if not base or not base:find("^http") then
        widget.imageAddress = nil
        return placeholder(errorImage)
    end

    local address = base:gsub("/+$", "") .. "/" .. (url:gsub("^/+", ""))
    -- a widget can be given another picture before the first one arrives (banners)
    widget.imageAddress = address
    if not isIcon then
        placeholder("/images/ui/dynamic-image-loading")
    end
    HTTP.downloadImage(address, function(downloaded, err)
        if widget:isDestroyed() or widget.imageAddress ~= address then
            return
        end
        if err then
            g_logger.warning("HTTP error: " .. err .. " - " .. address)
            return placeholder(errorImage)
        end
        apply(downloaded)
    end)
end

-- banners of the Home: they change by themselves, after the seconds sent by the server, and open the
-- offer they announce when the server tells which one it is
local bannerEvent = nil
local bannerSeconds = 0

local function showBanner(index)
    local widget = controllerShop.ui.HomePanel.bannerFrame.HomeImagen
    local banner = bannersHome[index]
    currentIndex = banner and index or 1
    if banner then
        setImagenHttp(widget, banner.image, false)
    else
        widget.imageAddress = nil
        widget:setIcon("")
        widget:setImageSource("")
    end
end

local function stopBannerRotation()
    if bannerEvent then
        removeEvent(bannerEvent)
        bannerEvent = nil
    end
end

-- also called after a click on an arrow: the new picture stays the whole time
local function restartBannerRotation()
    stopBannerRotation()
    if #bannersHome < 2 or bannerSeconds <= 0 then
        return
    end
    bannerEvent = cycleEvent(function()
        if controllerShop.ui:isVisible() and controllerShop.ui.HomePanel:isVisible() then
            showBanner(currentIndex % #bannersHome + 1)
        end
    end, bannerSeconds * 1000)
end

local function openBanner()
    local banner = bannersHome[currentIndex]
    if banner and banner.offerId and banner.offerId > 0 then
        g_game.sendRequestStoreOfferById(banner.offerId)
    end
end

local STORE_ICON_PATH = "/game_store/images/store-icons-inline"
local STORE_ICON_TAGS = {
    ["{info}"]                    = {clip = "0 0 13 13",   text = ""},
    ["{character}"]               = {clip = "13 0 13 13",  text = "only usable by purchasing character"},
    ["{charactericon}"]           = {clip = "13 0 13 13",  text = ""},
    ["{usablebyall}"]             = {clip = "26 0 13 13",  text = "can be used by all characters that have access to the house"},
    ["{usablebyallicon}"]         = {clip = "26 0 13 13",  text = ""},
    ["{box}"]                     = {clip = "39 0 13 13",  text = "comes in a box which can only be unwrapped by purchasing character"},
    ["{boxicon}"]                 = {clip = "39 0 13 13",  text = ""},
    ["{storeinbox}"]              = {clip = "52 0 13 13",  text = "will be sent to your Store inbox and can only be stored there and in depot box"},
    ["{storeinboxicon}"]          = {clip = "52 0 13 13",  text = ""},
    ["{house}"]                   = {clip = "65 0 13 13",  text = "can only be unwrapped in a house owned by the purchasing character"},
    ["{houseicon}"]               = {clip = "65 0 13 13",  text = ""},
    ["{once}"]                    = {clip = "78 0 13 13",  text = "can only be purchased once"},
    ["{onceicon}"]                = {clip = "78 0 13 13",  text = ""},
    ["{backtoinbox}"]             = {clip = "91 0 13 13",  text = "will be wrapped back and sent to inbox if the purchasing character is no longer the house owner"},
    ["{backtoinboxicon}"]         = {clip = "91 0 13 13",  text = ""},
    ["{vocationlevelcheck}"]      = {clip = "104 0 13 13", text = "only buyable if fitting vocation and level of purchasing character"},
    ["{vocationlevelcheckicon}"]  = {clip = "104 0 13 13", text = ""},
    ["{speedboost}"]              = {clip = "117 0 13 13", text = "provides character with a speed boost"},
    ["{speedboosticon}"]          = {clip = "117 0 13 13", text = ""},
    ["{activated}"]               = {clip = "130 0 13 13", text = "activated at purchase"},
    ["{activatedicon}"]           = {clip = "130 0 13 13", text = ""},
    ["{battlesign}"]              = {clip = "143 0 13 13", text = "cannot be purchased by characters with protection zone block or battle sign"},
    ["{battlesignicon}"]          = {clip = "143 0 13 13", text = ""},
    ["{capacity}"]                = {clip = "156 0 13 13", text = "cannot be purchased if capacity is exceeded"},
    ["{capacityicon}"]            = {clip = "156 0 13 13", text = ""},
    ["{use}"]                     = {clip = "169 0 13 13", text = "can be used"},
    ["{useicon}"]                 = {clip = "169 0 13 13", text = ""},
    ["{transferableprice}"]       = {clip = "182 0 13 13", text = "can be purchased with transferable Tibia Coins"},
    ["{transferablepriceicon}"]   = {clip = "182 0 13 13", text = ""},
    ["{star}"]                    = {localImg = "/images/icons/icon-star-gold", text = ""},
}

local function matchIconTag(line)
    if line:byte(1) ~= 123 then return nil end -- fast bail if not '{'
    local s, e, cap = line:find("^{limit|(%d+)}")
    if s then
        return {clip = "78 0 13 13", text = "maximum amount that can be owned by character: %s"}, e, cap
    end
    local close = line:find("}", 1, true)
    if close then
        local info = STORE_ICON_TAGS[line:sub(1, close)]
        if info then return info, close, nil end
    end
end

local ICON_INDENT = "     " -- room for the 13px icon at the start of the first line

local function addDescriptionLine(container, lineText, style)
    local widget = g_ui.createWidget('DescriptionLine', container)
    local textWidget = widget:getChildById('text')
    local iconWidget = widget:getChildById('icon')

    local info, tagEnd, cap = nil, nil, nil
    local top = 0 -- lines with an icon take 1px more
    if lineText:byte(1) == 123 then
        info, tagEnd, cap = matchIconTag(lineText)
    end
    if info then
        iconWidget:setVisible(true)
        iconWidget:setMarginTop(1)
        textWidget:setMarginTop(1)
        textWidget:setWidth(261)
        top = 1
        if info.localImg then
            iconWidget:setImageSource(info.localImg)
        else
            iconWidget:setImageSource(STORE_ICON_PATH)
            iconWidget:setImageClip(info.clip)
        end
        local tagText = (cap and info.text:format(cap)) or info.text
        local rest = lineText:sub(tagEnd + 1):match("^%s*(.-)%s*$")
        lineText = ICON_INDENT .. (tagText ~= "" and (tagText .. " " .. rest) or rest)
    end

    if style.italic then
        textWidget:setFont('store-description-italic')
        textWidget:setWidth(261)
    end
    if style.color then
        textWidget:setColor(style.color)
    end
    textWidget:setText(lineText)

    -- the font draws lines 13px apart; the last one still takes its 15px
    local size = textWidget:getTextSize()
    local height = lineText == "" and 13 or math.max(13, size.height - 2)
    textWidget:setHeight(height + 2)
    widget:setHeight(height + top)

    if style.underline and lineText ~= "" then
        local underline = widget:getChildById('underline')
        underline:setWidth(size.width)
        underline:setVisible(true)
    end
end

local function addDescriptionText(container, text, color)
    local italic = false
    text = text:gsub("<br%s*/?>", "\n"):gsub("&nbsp;", " "):gsub("&#8226;", "\149")
    for line in (text .. "\n"):gmatch("([^\n]*)\n") do
        line = line:gsub("\r", "")
        local style = { color = color }
        if line:find("<i>", 1, true) then
            italic = true
        end
        style.italic = italic
        style.underline = line:find("<u>", 1, true) ~= nil
        if line:find("</i>", 1, true) then
            italic = false
        end
        line = line:gsub("<[^>]+>", ""):match("^%s*(.-)%s*$")
        addDescriptionLine(container, line, style)
    end
end

local function renderDescription(panel, text, errorText)
    local descPanel = panel:getChildById('descriptionPanel')
    local container = descPanel and descPanel:getChildById('descriptionScrollArea')
    if not container or container:isDestroyed() then return end
    container:destroyChildren()

    if errorText then
        addDescriptionText(container, errorText, "#d33c3c")
    end

    if text and text ~= "" then
        addDescriptionText(container, text, nil)
    end
end

local function formatNumberWithCommas(value)
    local sign = value < 0 and "-" or ""
    value = math.abs(value)
    local formattedValue = string.format("%d", value)
    formattedValue = formattedValue:reverse():gsub("(%d%d%d)", "%1,")
    formattedValue = formattedValue:reverse():gsub("^,", "")
    return sign .. formattedValue
end

-- total and transferable coins, from the balance the server sends (0xDF), as the footer shows them
local function getCoinsBalance()
    local player = g_game.getLocalPlayer()
    if not player then
        return 0, 0
    end
    return player:getResourceBalance(ResourceTypes.COIN_NORMAL), player:getResourceBalance(ResourceTypes.COIN_TRANSFERRABLE)
end

-- the footer (TibiaCoinBalanceLongView) follows 0xDF by itself; refresh it when a screen asks for the balance
local function fixServerNoSend0xF2()
    if controllerShop.ui and controllerShop.ui.lblCoins then
        controllerShop.ui.lblCoins:refreshBalance()
    end
end

local function convert_timestamp(timestamp)
    local fecha_hora = os.date("%Y-%m-%d, %H:%M:%S", timestamp)
    return fecha_hora
end

-- Beds arrive from the server as a picture name only. They are drawn from the two items instead (the
-- pillow one and, a tile to the south, the blanket one), so the website does not need these pictures.
-- Ids as in the server catalog (gamestore/catalog/beds.lua); a bed missing here uses the picture.
local STORE_BEDS = {
    ["Flower_Bed.png"] = { 39788, 39789 },
    ["Grandiose_Bed.png"] = { 35936, 35937 },
    ["Homely_Bed.png"] = { 34320, 34321 },
    ["Knightly_Bed.png"] = { 39437, 39438 },
    ["Kraken_Bed.png"] = { 37201, 37202 },
    ["Log_Bed.png"] = { 37031, 37032 },
    ["Magnificent_Bed.png"] = { 35859, 35860 },
    ["Opulent_Kline.png"] = { 42359, 42360 },
    ["Ornate_Bed.png"] = { 35871, 35872 },
    ["Seafarer_Bed.png"] = { 42287, 42288 },
    ["Sleeping_Mat.png"] = { 37793, 37794 },
    ["Vengothic_Bed.png"] = { 35883, 35884 },
    ["Verdant_Bed.png"] = { 26096, 26097 },
    ["Wrought-Iron_Bed.png"] = { 35206, 35207 },
}

-- Same for the hireling skills, dresses and changes: drawn as the hireling wearing the dress. Male
-- outfits of HIRELING_OUTFITS_TABLE (server, libs/systems/hireling.lua), in the player's colors.
local STORE_HIRELINGS = {
    ["Hireling_Male.png"] = 1108,
    ["Hireling_Banker.png"] = 1110,
    ["Hireling_Trader.png"] = 1112,
    ["Hireling_Cook.png"] = 1114,
    ["Hireling_Steward.png"] = 1116,
    ["Hireling_Servant.png"] = 1118,
    ["Hireling_Bonelord.png"] = 1124,
    ["Hireling_Dragon.png"] = 1126,
    ["Hireling_Hydra.png"] = 1130,
    ["Hireling_Ferumbras.png"] = 1132,
}

local function getPlayerColors()
    local player = g_game.getLocalPlayer()
    local outfit = player and player:getOutfit() or {}
    return { head = outfit.head, body = outfit.body, legs = outfit.legs, feet = outfit.feet }
end

-- sex of a hireling, as in the offers and in the purchase (HIRELING_SEX on the server)
local SEX_MALE, SEX_FEMALE = 1, 2

-- male and female outfits of a product that shows a hireling, or nil
local function getHirelingOutfits(product)
    if product.maleOutfitId then
        return product.maleOutfitId, product.femaleOutfitId
    end
    local male = product.icon and STORE_HIRELINGS[product.icon]
    if male then
        return male, male - 1 -- the female outfit of a hireling is the id just before the male one
    end
end

-- name of the dress, for the products of "Hireling Dresses"
local function getDressName(product)
    local name = (product.name or ""):match("^(.+) Dress$")
    return name and getHirelingOutfits(product) and name or nil
end

-- "mount" or "outfit" for the products that the character can try on
local function getTryOnKind(product)
    if product.mountId then
        return "mount"
    elseif product.outfitId then
        return "outfit"
    end
end

local function getProductData(product)
    local outfit = product.outfit or {}
    local colors = {
        head = product.outfitHead or outfit.lookHead,
        body = product.outfitBody or outfit.lookBody,
        legs = product.outfitLegs or outfit.lookLegs,
        feet = product.outfitFeet or outfit.lookFeet,
    }
    if product.itemId or product.itemType then
        return { VALOR = "item", ID = product.itemId or product.itemType }
    elseif product.icon then
        local bed = STORE_BEDS[product.icon]
        if bed then
            return { VALOR = "item", ID = bed[1], southID = bed[2] }
        end
        local hireling = STORE_HIRELINGS[product.icon]
        if hireling then
            local _, female = getHirelingOutfits(product)
            return { VALOR = "outfit", ID = product.chosenSex == SEX_FEMALE and female or hireling,
                     colors = getPlayerColors() }
        end
        return { VALOR = "icon", ID = product.icon }
    elseif product.outfitId or product.mountId or product.mountClientId or product.sexId then
        return { VALOR = "outfit", ID = product.outfitId or product.mountId or product.mountClientId or product.sexId,
                 colors = colors }
    elseif product.maleOutfitId then
        local female = (product.chosenSex or product.sex) == SEX_FEMALE
        return { VALOR = "outfit", ID = female and product.femaleOutfitId or product.maleOutfitId, colors = colors }
    end
end

local function createProductImage(imageParent, data)
    local widget
    if data.VALOR == "item" then
        widget = g_ui.createWidget('UIItem', imageParent)
        widget:setVirtual(true)
        widget:setItemId(data.ID)
        widget:setCenterContent(true) -- real size, not stretched over the box
        if data.southID then
            widget:setSouthPartnerId(data.southID)
        end
    elseif data.VALOR == "icon" then
        widget = g_ui.createWidget('UIWidget', imageParent)
        widget:setImageSmooth(false)
        setImagenHttp(widget, "64/" .. data.ID, false)
    else
        widget = g_ui.createWidget('UICreature', imageParent)
        widget:setCenter(true)
        local outfit = { type = data.ID }
        for part, color in pairs(data.colors or {}) do
            outfit[part] = color
        end
        widget:setOutfit(outfit)
        widget:getCreature():setStaticWalking(1000)
    end
    widget.isPicture = true
    widget:setPhantom(true)
    widget:fill('parent')
end

-- The server sends the charges of these products in the same field as the amount of the others:
-- exercise weapons, kegs, casks and gold converters. Their number is not how many items are bought.
local function isChargeProduct(product)
    local name = product.name or ""
    return name:find("Exercise ") ~= nil or name:find("Keg$") ~= nil or name:find("Cask$") ~= nil
        or name:find("Gold Converter$") ~= nil
end

-- the two buttons over the picture of a hireling choose which one is shown and bought
local function createGenderButtons(imagePanel, product)
    local buttons = {}
    local function update()
        for sex, button in pairs(buttons) do
            local selected = (product.chosenSex or product.sex or SEX_MALE) == sex
            button:setImageSource(string.format("/game_store/images/button-gender%s-%s",
                sex == SEX_FEMALE and "female" or "male", selected and "down" or "up"))
        end
    end
    for _, sex in ipairs({ SEX_MALE, SEX_FEMALE }) do
        local button = g_ui.createWidget('StoreGenderButton', imagePanel)
        button:setId(sex == SEX_FEMALE and 'female' or 'male')
        button:addAnchor(sex == SEX_FEMALE and AnchorRight or AnchorLeft, 'parent',
            sex == SEX_FEMALE and AnchorRight or AnchorLeft)
        button:setMarginLeft(5)
        button:setMarginRight(5)
        button.onClick = function()
            product.chosenSex = sex
            for _, child in ipairs(imagePanel:getChildren()) do
                if child.isPicture then
                    child:destroy()
                end
            end
            createProductImage(imagePanel, getProductData(product))
            button:raise()
            for _, other in pairs(buttons) do
                other:raise()
            end
            update()
        end
        buttons[sex] = button
    end
    update()
end

-- true when the number of the offer is charges: nothing shows it, the description already tells it
local function isChargeOffer(product, offer)
    return offer.count ~= nil and offer.count > 1 and isChargeProduct(product)
end

local function isTransferableCoin(offer)
    return offer.coinType == GameStore.CoinType.Transferable
end

-- Same rules as the server (canPayForOffer): an offer of coin type "Transferable" can be paid with both
-- kinds of coins, one of type "Coin" only with the non-transferable ones. The first number of the footer
-- is the total. Casks are the exception of the official game: only transferable coins buy them.
local function canAfford(offer, product)
    local total, transferable = getCoinsBalance()
    local balance
    if product and (product.name or ""):find("Cask$") then
        balance = transferable
    elseif isTransferableCoin(offer) then
        balance = total
    else
        balance = total - transferable
    end
    return balance >= offer.price
end

-- Cosmetic Tokens (Canary fork): the server sends the ids of the offers of a page that accept them
-- (extended opcode, before the page itself) and a buy of this product type pays with them
local COSMETIC_TOKEN_OPCODE = 226
local COSMETIC_TOKEN_PRODUCT = 100
-- coin type of these purchases in the History: STORE_CURRENCY_COSMETIC_TOKENS = 3 in the official client.exe enum
-- (TIBIA_COINS 0, TRUSTED_TIBIA_COINS 1, TOURNAMENT_COINS 2); that the official History lists token rows is still unconfirmed
local COSMETIC_TOKEN_COIN_TYPE = 3
local COSMETIC_TOKEN_ICON = "/images/icons/icon-cosmetic-token"
local tokenOffers = {}

local function getTokenBalance()
    local player = g_game.getLocalPlayer()
    return player and player:getResourceBalance(ResourceTypes.COSMETIC_TOKENS) or 0
end

local function setTokenPrice(widget, offer)
    widget:setText(formatNumberWithCommas(offer.price))
    widget:setIconId(offer.price > 0 and "CosmeticToken" or nil)
    widget:setTooLowBalance(getTokenBalance() < offer.price)
end

-- Discount of an offer as "-20%, 3 d left" (saleStringShort of the 15.40 client, FUN_14058fa50/FUN_14058f6d0); nil when
-- it is not on sale: state SALE, a price below the one before and an end date.
local function getSaleShort(offer)
    if offer.state ~= GameStore.States.STATE_SALE or (offer.validUntil or 0) == 0 or
        offer.price >= (offer.basePrice or 0) then
        return nil
    end
    local percent = math.floor((1 - offer.price / offer.basePrice) * 100 + 0.5)
    local left = offer.validUntil - os.time()
    if left <= 0 then
        return string.format("-%d%%", percent)
    end
    local time = tr("<1 h left")
    if left >= 86400 then
        time = tr("%d d left", math.floor(left / 86400))
    elseif left >= 3600 then
        time = tr("%d h left", math.floor(left / 3600))
    end
    return string.format("-%d%%, %s", percent, time)
end

-- StoreHighlightState/StoreHighlightImage: text, style (colour) and corner flag of each state
local HIGHLIGHTS = {
    [GameStore.States.STATE_NEW] = { text = "New", style = "StoreColorNew", flag = "store-flag-new" },
    [GameStore.States.STATE_SALE] = { text = "Sale", style = "StoreColorSale", flag = "store-flag-sale" },
    [GameStore.States.STATE_TIMED] = { text = "Time", style = "StoreColorTimed", flag = "store-flag-expires" },
}

-- TibiaCurrencyView of StoreOfferDisplay.qml and StoreOfferPage.qml: in a sale the old price struck out before the new
-- one and the discount in the tooltip; only the lists call a price of 0 "Free"
local function setPrice(widget, offer, inList, product)
    local sale = getSaleShort(offer)
    widget:setText(inList and offer.price == 0 and tr("Free") or formatNumberWithCommas(offer.price))
    widget:setIconId(offer.price > 0 and (isTransferableCoin(offer) and "TibiaCoinTransferable" or "TibiaCoin") or nil)
    widget:setBasePrice(sale and formatNumberWithCommas(offer.basePrice) or nil)
    widget:setTooltip(sale or "")
    widget:setTooLowBalance(not canAfford(offer, product))
end

-- product of a list: picture, name and one price per amount
local function createProductRow(list, product, offers)
    local row = g_ui.createWidget('StoreProductRow', list)
    row.product, row.type, row.offers = product, product.type, offers
    row:getChildById('lblName'):setText(product.name)

    local stack = row:getChildById('StackOffers')
    stack:setHeight(#offers * 22 - 2)
    local highlighted -- the first amount with a state gives the flag and the colour of the name
    for _, offer in ipairs(offers) do
        local highlight = HIGHLIGHTS[offer.state]
        highlighted = highlighted or highlight and offer
        local line = g_ui.createWidget('StoreRowPrice', stack)
        line:setId(tostring(offer.id))
        setPrice(line:getChildById('price'), offer, true, product)
        if not isChargeOffer(product, offer) and (#offers > 1 or (offer.count and offer.count > 1)) then
            line:getChildById('count'):setText((offer.count and offer.count > 0 and offer.count or 1) .. "x")
            if highlight then
                line:getChildById('count'):setStyle(highlight.style)
            end
        end
        if offer.disabled then
            row:setOpacity(0.5)
        end
    end

    if highlighted then
        local highlight = HIGHLIGHTS[highlighted.state]
        row:getChildById('lblName'):setStyle(highlight.style)
        local flag = row:getChildById('flag')
        flag:setImageSource('/game_store/images/' .. highlight.flag)
        flag:setTooltip(getSaleShort(highlighted) or "")
        flag:setVisible(true)
    end

    local data = getProductData(product)
    if data then
        createProductImage(row:getChildById('image'), data)
    end
    return row
end

-- /*=============================================
-- =    behavior categories and subcategories    =
-- =============================================*/

local function forEachMenuButton(callback)
    local list = controllerShop.ui.menuPanel.listCategory
    for _, widget in ipairs(list:getChildren()) do
        if widget.Button then
            callback(widget.Button)
            for subId in ipairs(widget.subCategories or {}) do
                local subWidget = widget:getChildById(subId)
                if subWidget and subWidget.Button then
                    callback(subWidget.Button)
                end
            end
        end
    end
end

local function disableAllButtons()
    local panel = controllerShop.ui.panelItem
    panel:getChildById('StackOffers'):destroyChildren()
    panel:getChildById('image'):destroyChildren()
    panel:getChildById('btnTryOn'):setVisible(false)
    forEachMenuButton(function(button) button:setEnabled(false) end)
    offerDescriptions = {}
end

local function enableAllButtons()
    forEachMenuButton(function(button) button:setEnabled(true) end)
end

local function setSelected(button, selected)
    button:setChecked(selected)
end

local function setOpened(widget, opened)
    local count = #(widget.subCategories or {})
    for subId = 1, count do
        local subWidget = widget:getChildById(subId)
        subWidget:setVisible(opened)
        subWidget.Marker:setVisible(false)
        setSelected(subWidget.Button, false)
    end
    widget:setHeight(opened and (22 + count * 20) or 22)
    widget.Button.Arrow:setVisible(count > 0 and not opened)
end

local SEARCH_ID = "SearchResults"

local function resetMenu()
    for _, widget in ipairs(controllerShop.ui.menuPanel.listCategory:getChildren()) do
        -- the entry of the search results only exists while they are shown
        if widget:getId() == SEARCH_ID then
            widget:destroy()
        elseif widget.Button then
            setSelected(widget.Button, false)
            setOpened(widget, false)
        end
    end
end

local function selectSubCategory(widget, subWidget)
    for subId in ipairs(widget.subCategories) do
        local other = widget:getChildById(subId)
        other.Marker:setVisible(other == subWidget)
        setSelected(other.Button, other == subWidget)
    end
end

-- a category with subcategories opens and marks the first one; the others stay pressed
local function selectCategory(widget)
    resetMenu()
    if widget.subCategories then
        setOpened(widget, true)
        selectSubCategory(widget, widget:getChildById(1))
    else
        setSelected(widget.Button, true)
    end
    controllerShop.ui.openedCategory = widget
end

-- "Search Results": last entry of the menu, pressed while the results are on screen
local function showSearchEntry()
    resetMenu()
    local widget = g_ui.createWidget("StoreCategory", controllerShop.ui.menuPanel.listCategory)
    widget:setId(SEARCH_ID)
    widget.open = SEARCH_ID
    widget.Button:setIcon("/game_store/images/icon-store-search-result")
    widget.Button:setText("Search Results")
    setSelected(widget.Button, true)
    controllerShop.ui.openedCategory = widget
end

-- marks the category or subcategory whose products are on screen: they can also be reached from
-- outside the menu (an item of Home, a link of the server)
local function showInMenu(name)
    local list = controllerShop.ui.menuPanel.listCategory
    for _, widget in ipairs(list:getChildren()) do
        if widget:getId() == name then
            -- a group already open keeps its marked subcategory
            if controllerShop.ui.openedCategory ~= widget then
                selectCategory(widget)
            end
            return
        end
        for subId in ipairs(widget.subCategories or {}) do
            local subWidget = widget:getChildById(subId)
            if subWidget and subWidget.open == name then
                selectCategory(widget)
                selectSubCategory(widget, subWidget)
                return
            end
        end
    end
end

local function createSubWidget(parent, subId, subButton)
    local subWidget = g_ui.createWidget("StoreSubCategory", parent)
    subWidget:setId(subId)
    setImagenHttp(subWidget.Button, subButton.icon, true)
    subWidget.Button:setText(subButton.text)
    subWidget.open = subButton.open

    subWidget:addAnchor(AnchorLeft, "parent", AnchorLeft)
    if subId == 1 then
        subWidget:addAnchor(AnchorTop, "Button", AnchorBottom)
    else
        subWidget:addAnchor(AnchorTop, "prev", AnchorBottom)
    end

    function subWidget.Button.onClick()
        disableAllButtons()
        selectCategory(parent)
        selectSubCategory(parent, subWidget)
        if subWidget.open == "Home" then
            g_game.sendRequestStoreHome()
        else
            g_game.requestStoreOffers(subButton.text, "", 0, 1)
        end
    end

    return subWidget
end

-- "Details" of a history row, answered by the server through an extended opcode:
-- "ok|time|coins|piecePrice|totalPrice|character|description", "none|date" or "wait"
local HISTORY_DETAILS_OPCODE = 225
local detailsWindow = nil

local function showTransactionDetails(time, coins, piecePrice, totalPrice, character, description)
    destroyWindow(detailsWindow)
    detailsWindow = g_ui.displayUI('style/transactiondetails')
    detailsWindow.date:setText(convert_timestamp(time))
    detailsWindow.description:setText(description)
    detailsWindow.character:setText(character)
    detailsWindow.coins:setText(formatNumberWithCommas(coins))
    detailsWindow.piecePrice:setText(formatNumberWithCommas(piecePrice))
    detailsWindow.totalPrice:setText(formatNumberWithCommas(totalPrice))

    local window = detailsWindow
    local function close()
        window:destroy()
    end
    window.closeButton.onClick = close
    window.onEnter = close
    window.onEscape = close
    openOverStore(window)
end

local function onHistoryDetails(protocol, opcode, buffer)
    -- the History was closed, or another dialog is already open: nothing to show anymore
    if next(storeDialogs) or not controllerShop.ui:isVisible() then
        return
    end

    local time, coins, piecePrice, totalPrice, character, description =
        buffer:match("^ok|(%d+)|(%d+)|(%d+)|(%d+)|([^|]*)|(.*)$")
    if time then
        return showTransactionDetails(tonumber(time), tonumber(coins), tonumber(piecePrice), tonumber(totalPrice),
            character, description)
    end

    local firstDate = buffer:match("^none|(.*)$")
    if firstDate then
        showStoreMessage(tr('Failed to retrieve Coins History'), firstDate ~= "" and
            tr('No transaction details available for transactions before %s.', firstDate) or
            tr('No transaction details available for this transaction.'))
    end
end

local function requestHistoryDetails(transactionId)
    local protocol = g_game.getProtocolGame()
    if protocol then
        protocol:sendExtendedOpcode(HISTORY_DETAILS_OPCODE, tostring(transactionId))
    end
end

local customiseHirelingWindow = nil

-- "Customise Hireling": a new hireling needs a name and a sex before it is bought
local function displayCustomiseHireling(offer, product)
    destroyWindow(customiseHirelingWindow)
    local window = g_ui.displayUI('style/customisehireling')
    customiseHirelingWindow = window

    local name = window:getChildById('hirelingName')
    local sex = window:getChildById('hirelingSex')
    local buy = window:getChildById('buyButton')
    sex:addOption('Male', SEX_MALE)
    sex:addOption('Female', SEX_FEMALE)
    -- starts with the sex chosen over the picture of the product
    sex:setCurrentOptionByData(product.chosenSex or product.sex or SEX_MALE)

    local function ready()
        return name:getText():trim():len() >= 3
    end
    name.onTextChange = function()
        buy:setEnabled(ready())
    end

    local function close()
        window:destroy()
    end
    local function confirm()
        if not ready() then
            return
        end
        g_game.buyStoreOffer(offer.id, GameStore.ClientOfferTypes.CLIENT_STORE_OFFER_HIRELING, name:getText():trim(),
            sex:getCurrentOption().data)
        close()
    end
    buy.onClick = confirm
    window.onEnter = confirm
    window:getChildById('cancelButton').onClick = close
    window.onEscape = close

    openOverStore(window)
    name:focus()
end

-- /*=============================================
-- =            Controller                   =
-- =============================================*/
controllerShop = Controller:new()
g_ui.importStyle("style/ui.otui")
controllerShop:setUI('game_store')
function controllerShop:onInit()
    controllerShop.ui:hide()
    ProtocolGame.registerExtendedOpcode(HISTORY_DETAILS_OPCODE, onHistoryDetails)

    local combos = controllerShop.ui.panelItem.comboBoxContainer
    for _, name in ipairs({ 'Most Popular First', 'Alphabetically', 'Newest First' }) do
        combos.MostPopularFirst:addOption(name)
    end
    combos.MostPopularFirst.onOptionChange = function()
        renderProductList()
    end
    -- "Show All" menu: the groups of the page (15.40); picking one lists only the products of that group
    combos.showAll.onOptionChange = function()
        renderProductList()
    end

    controllerShop.ui.transferPoints.onClick = transferPoints
    controllerShop.ui.HomePanel.bannerFrame.HomeImagen.onClick = openBanner
    controllerShop.ui.menuPanel.SearchEdit.onKeyPress = onSearchKeyPress
    controllerShop.ui.panelItem.listProduct.onChildFocusChange = chooseOffert
    controllerShop.ui.HomePanel.HomeRecentlyAdded.HomeProductos.onChildFocusChange = chooseHome
    -- /*=============================================
    -- =            Parse                         =
    -- =============================================*/

    ProtocolGame.registerExtendedOpcode(COSMETIC_TOKEN_OPCODE, onTokenOffers)

    controllerShop:registerEvents(g_game, {
        onResourcesBalanceChange = onTokenBalanceChange,
        onParseStoreGetCoin = onParseStoreGetCoin,
        onParseStoreGetCategories = onParseStoreGetCategories,
        onParseStoreCreateHome = onParseStoreCreateHome,
        onParseStoreCreateProducts = onParseStoreCreateProducts,
        onParseStoreGetHistory = onParseStoreGetHistory,
        onParseStoreGetPurchaseStatus = onParseStoreGetPurchaseStatus,
        onParseStoreOfferDescriptions = onParseStoreOfferDescriptions,
        onParseStoreError = onParseStoreError,
        onStoreInit = onStoreInit
    })
end

local shownBalance = nil -- last balance received

function controllerShop:onGameStart()
    shownBalance = nil
    initTokenBox()
end

function controllerShop:onGameEnd()
    restoreStore = false
    resetTokens()
    stopBannerRotation()
    destroyWindow(customiseHirelingWindow)
    destroyWindow(detailsWindow)
    destroyWindow({transferPointsWindow, changeNameWindow, acceptWindow, processingWindow,messageBox})

    if controllerShop.ui:isVisible() then
        controllerShop.ui:hide()
    end
end

function controllerShop:onTerminate()
    restoreStore = false
    stopBannerRotation()
    destroyWindow(customiseHirelingWindow)
    ProtocolGame.unregisterExtendedOpcode(HISTORY_DETAILS_OPCODE)
    ProtocolGame.unregisterExtendedOpcode(COSMETIC_TOKEN_OPCODE)
    destroyWindow(detailsWindow)
    destroyWindow({transferPointsWindow, changeNameWindow, acceptWindow, processingWindow,messageBox})
end

-- /*=============================================
-- =            Parse                           =
-- =============================================*/

function onStoreInit(url, coinsPacketSize)
    if url and url ~= "" then
        GameStore.website.IMAGES_URL = url
    end
    if coinsPacketSize and coinsPacketSize > 0 then
        coinPacketSize = coinsPacketSize
    end
end

-- prices turn red or grey, and the Buy buttons follow, when the balance changes with the Store open
local function refreshAffordability()
    for _, list in ipairs({ controllerShop.ui.panelItem.listProduct,
                            controllerShop.ui.HomePanel.HomeRecentlyAdded.HomeProductos }) do
        for _, row in ipairs(list:getChildren()) do
            local stack = row:getChildById('StackOffers')
            for _, offer in ipairs(row.offers or {}) do
                local line = stack and stack:getChildById(tostring(offer.id))
                if line then
                    setPrice(line:getChildById('price'), offer, true, row.product)
                end
            end
        end
    end

    local focused = controllerShop.ui.panelItem:isVisible() and
        controllerShop.ui.panelItem.listProduct:getFocusedChild()
    if focused then
        chooseOffert(controllerShop.ui.panelItem.listProduct, focused)
    end
end

local shownTokens = nil

local function updateTokenBalance()
    local balance = getTokenBalance()
    controllerShop.ui.lblTokens.value:setText(formatNumberWithCommas(balance))
    if shownTokens ~= balance then
        shownTokens = balance
        refreshAffordability()
    end
end

local function showTokenBox(visible)
    controllerShop.ui.lblTokens:setVisible(visible)
    controllerShop.ui.tokenSeparator:setVisible(visible)
end

-- ids of the offers of the next page that accept Cosmetic Tokens ("1,2,3")
function onTokenOffers(protocol, opcode, buffer)
    tokenOffers = {}
    for id in buffer:gmatch("%d+") do
        tokenOffers[tonumber(id)] = true
    end
    showTokenBox(true)
    updateTokenBalance()
end

function onTokenBalanceChange(value, oldBalance, resourceType)
    if resourceType == ResourceTypes.COSMETIC_TOKENS and controllerShop.ui.lblTokens:isExplicitlyVisible() then
        updateTokenBalance()
    end
    -- prices follow the coins of 0xDF, which can arrive after the 0xF2 notice
    if (resourceType == ResourceTypes.COIN_NORMAL or resourceType == ResourceTypes.COIN_TRANSFERRABLE) and
        controllerShop.ui and controllerShop.ui:isVisible() then
        local coins, transferable = getCoinsBalance()
        local balance = coins .. "/" .. transferable
        if shownBalance ~= balance then
            shownBalance = balance
            refreshAffordability()
        end
    end
end

function resetTokens()
    tokenOffers = {}
    shownTokens = nil
    showTokenBox(false)
end

-- the balance is always next to the History button, as in the official Store
function initTokenBox()
    if controllerShop.ui then
        showTokenBox(true)
        updateTokenBalance()
    end
end

function onParseStoreGetCoin(getTibiaCoins, getTransferableCoins)
    -- the footer (TibiaCoinBalanceLongView) shows the coins and their tooltips by itself

    local coins, transferable = getCoinsBalance()
    local balance = coins .. "/" .. transferable
    if shownBalance ~= balance then
        shownBalance = balance
        refreshAffordability()
    end
end

function onParseStoreOfferDescriptions(offerId, description)
    offerDescriptions[offerId] = {
        id = offerId,
        description = description
    }
end

-- page on screen, asked again after a purchase: the player goes back to where the product was bought
local currentPage = { kind = "home" }
local lastSearchText = ""
local reselectProduct = nil -- name of the product to focus when that page arrives

-- asking the page again also refreshes its buttons (an XP Boost cannot be bought twice in a row)
local function reloadCurrentPage()
    if currentPage.kind == "category" then
        g_game.requestStoreOffers(currentPage.name, "", 0, 1)
    elseif currentPage.kind == "search" then
        g_game.sendRequestStoreSearch(currentPage.text, 0, 1)
    else
        g_game.sendRequestStoreHome()
    end
end

function onParseStoreGetPurchaseStatus(purchaseStatus)
    local focused = controllerShop.ui.panelItem.listProduct:getFocusedChild()
    reselectProduct = currentPage.kind ~= "home" and focused and focused.product.name or nil
    destroyWindow({processingWindow, messageBox})
    controllerShop.ui:hide()
    messageBox = g_ui.createWidget('confirmarSHOP', g_ui.getRootWidget())
    messageBox.Box:setText(purchaseStatus)
    messageBox.buttonAnimation.animation:setImageClip("0 0 108 108")
    messageBox.buttonAnimation.onClick = function(widget)
        messageBox.buttonAnimation:disable()
        local phase = 0
        local animationEvent = periodicalEvent(function()
            if messageBox and messageBox.buttonAnimation and messageBox.buttonAnimation.animation then
                messageBox.buttonAnimation.animation:setImageClip((phase % 13 * 108) .. " 0 108 108")
                phase = phase + 1
                if phase >= 12 then
                    phase = 11
                end
            end
        end, function()
            return messageBox and messageBox.buttonAnimation and messageBox.buttonAnimation.animation
        end, 120, 120)
        controllerShop:scheduleEvent(function()
            destroyWindow({messageBox})
            controllerShop.ui:show()
            if animationEvent then
                removeEvent(animationEvent)
                animationEvent = nil
            end
            fixServerNoSend0xF2()
            reloadCurrentPage()
        end, 2000)
    end
end

local currentProducts = {}

local function sortedProducts()
    local products = {}
    local group = controllerShop.ui.panelItem.comboBoxContainer.showAll:getCurrentOption()
    group = group and group.text
    for index, product in ipairs(currentProducts) do
        if group == nil or group == 'Show All' or product.collectionName == group then
            products[#products + 1] = { product = product, index = index }
        end
    end
    local option = controllerShop.ui.panelItem.comboBoxContainer.MostPopularFirst:getCurrentOption()
    local order = option and option.text or 'Most Popular First'
    if order == 'Alphabetically' then
        table.sort(products, function(a, b)
            return a.product.name:lower() < b.product.name:lower()
        end)
    elseif order == 'Most Popular First' then
        -- the server sends how often each product was bought; equal scores keep the order of the catalog
        table.sort(products, function(a, b)
            local x, y = a.product.popularityScore or 0, b.product.popularityScore or 0
            if x ~= y then
                return x > y
            end
            return a.index < b.index
        end)
    elseif order == 'Newest First' then
        table.sort(products, function(a, b)
            local x, y = a.product.stateNewUntil or 0, b.product.stateNewUntil or 0
            if x ~= y then
                return x > y
            end
            return a.index < b.index
        end)
    end
    return products
end

function renderProductList()
    local listProduct = controllerShop.ui.panelItem.listProduct
    listProduct:destroyChildren()
    fixServerNoSend0xF2()
    if #currentProducts == 0 then
        local panel = controllerShop.ui.panelItem
        panel:getChildById('lblName'):setText("")
        renderDescription(panel, "")
    end
    for _, entry in ipairs(sortedProducts()) do
        local product = entry.product
        createProductRow(listProduct, product, product.subOffers or { product })
    end
end

-- 15.40: each sub-offer says whether it accepts Cosmetic Tokens (no extended opcode)
local function readTokenFlags(storeProducts)
    tokenOffers = {}
    for _, product in ipairs(storeProducts.offers or {}) do
        for _, sub in ipairs(product.subOffers or {}) do
            if sub.acceptsTokens then
                tokenOffers[sub.id] = true
            end
        end
    end
    showTokenBox(true)
    updateTokenBalance()
end

function onParseStoreCreateProducts(storeProducts)
    readTokenFlags(storeProducts)
    if not storeProducts then
        return
    end
    openingShortcut = false
    local comboBox = controllerShop.ui.panelItem.comboBoxContainer.showAll
    comboBox:clearOptions()
    comboBox:addOption("Show All")
    local filters = storeProducts.menuFilter or {}
    for _, filter in ipairs(filters) do
        comboBox:addOption(filter)
    end
    comboBox:setEnabled(#filters > 0)

    if storeProducts.categoryName == "Search" then
        currentPage = { kind = "search", text = lastSearchText }
        showSearchEntry()
    else
        currentPage = { kind = "category", name = storeProducts.categoryName }
        showInMenu(storeProducts.categoryName)
    end

    reasonCategory = storeProducts.disableReasons
    currentProducts = storeProducts.offers
    showPanel("panelItem")
    renderProductList()

    local listProduct = controllerShop.ui.panelItem.listProduct
    controllerShop:scheduleEvent(function()
        local redirectId = storeProducts.redirectId
        local boughtName = reselectProduct
        reselectProduct = nil
        if boughtName then
            for _, child in ipairs(listProduct:getChildren()) do
                if child.product.name == boughtName then
                    listProduct:focusChild(child)
                    listProduct:ensureChildVisible(child)
                    return
                end
            end
        end
        if redirectId and type(redirectId) == "number" and redirectId ~= 0 then -- home behavior
            for _, child in ipairs(listProduct:getChildren()) do
                for _, subOffer in ipairs(child.product.subOffers or { child.product }) do
                    if subOffer.id == redirectId then
                        listProduct:focusChild(child)
                        listProduct:ensureChildVisible(child)
                        return
                    end
                end
            end
        else
            local firstChild = listProduct:getFirstChild()
            if firstChild and firstChild:isEnabled() then
                listProduct:focusChild(firstChild)
                listProduct:ensureChildVisible(firstChild)
            end
        end
    end, 300, 'onParseStoreOfferDescriptionsSafeDelay')

    enableAllButtons()
    fixServerNoSend0xF2()
end

function onParseStoreCreateHome(offer)
    currentPage = { kind = "home" }
    local homeProductos = controllerShop.ui.HomePanel.HomeRecentlyAdded.HomeProductos
    homeProductos:destroyChildren()
    fixServerNoSend0xF2()
    for _, product in ipairs(offer.offers) do
        createProductRow(homeProductos, product, { { id = product.id, price = product.price, coinType = product.coinType,
                                                    disabled = product.disabled, count = product.unknownU16,
                                                    state = product.unknownByte2, basePrice = product.basePrice,
                                                    validUntil = product.validUntil } })
    end

    bannersHome = table.copy(offer.banners or {})
    bannerSeconds = tonumber(offer.bannerDelay) or 0
    showBanner(#bannersHome > 0 and math.random(1, #bannersHome) or 1)
    restartBannerRotation()

    enableAllButtons()
    showPanel("HomePanel")
    fixServerNoSend0xF2()
end

-- rows of one history page: as many as the table shows (the server pages by this number)
local HISTORY_PAGE_SIZE = 26

-- cuts a text that is wider than its cell, ending it with "..."
local function setElidedText(label, text)
    label:setText(text)
    local length = #text
    while length > 0 and label:getTextSize().width > label:getWidth() do
        length = length - 1
        label:setText(text:sub(1, length):gsub("%s+$", "") .. "...")
    end
end

local function selectHistoryRow(row)
    for _, child in ipairs(row:getParent():getChildren()) do
        if child.background then
            local selected = child == row
            child:setBackgroundColor(selected and "#585858" or child.background)
            child.date:setColor(selected and "#f4f4f4" or "#c0c0c0")
            child.Description:setColor(selected and "#f4f4f4" or "#c0c0c0")
        end
    end
end

function onParseStoreGetHistory(currentPage, pageCount, historyData)
    local panel = controllerShop.ui.transferHistory
    local list = panel.historyPanel
    list:destroyChildren()

    local header = g_ui.createWidget("StoreHistoryHeader", list)
    header.date:setText("Date")
    header.Balance:setText("Balance")
    header.Description:setText("Description")

    local page = currentPage + 1
    panel.lblPage:setText(string.format("Page %d/%d", page, pageCount))
    panel.btnPrevPage:setVisible(page > 1)
    panel.btnNextPage:setVisible(page < pageCount)

    local first
    for i, data in ipairs(historyData) do
        local row = g_ui.createWidget("StoreHistoryRow", list)
        row.background = i % 2 == 0 and "#414141" or "#484848"
        row:setBackgroundColor(row.background)
        row.date:setText(convert_timestamp(data[1]))
        local balance = data[3]
        row.Balance:setText((balance > 0 and "+" or "") .. formatNumberWithCommas(balance))
        row.Balance:setColor(balance < 0 and "#d33c3c" or "#3cd33c")
        local icon = data[4] == GameStore.CoinType.Transferable and "/images/icons/icon-tibiacointransferable" or
            "/images/icons/icon-tibiacoin"
        row.Balance:setIcon(data[4] == COSMETIC_TOKEN_COIN_TYPE and COSMETIC_TOKEN_ICON or icon)
        setElidedText(row.Description, data[5])
        local transactionId, hasDetails = data[6], data[7]
        if hasDetails and hasDetails ~= 0 then
            local button = g_ui.createWidget("StoreHistoryDetailsButton", row)
            button:setId("details")
            button.onClick = function()
                requestHistoryDetails(transactionId)
            end
        end
        row.onClick = selectHistoryRow
        first = first or row
    end
    if first then
        selectHistoryRow(first)
    end
    showPanel("transferHistory")
end

function onParseStoreGetCategories(buttons)
    local listCategory = controllerShop.ui.menuPanel.listCategory
    if listCategory:getChildCount() > 0 then
        return
    end

    local categories = {}
    categories = {
        ["Home"] = {
            ["subCategories"] = {},
            ["name"] = "Home",
            ["icons"] = {
                [1] = "icon-store-home.png"
            },
            ["state"] = 0
        }
    }

    local subcategories = {}

    for _, button in ipairs(buttons) do
        if not button.parent then
            categories[button.name] = button
            categories[button.name].subCategories = {}
        else
            table.insert(subcategories, button)
        end
    end

    for _, subcat in ipairs(subcategories) do
        if categories[subcat.parent] then
            table.insert(categories[subcat.parent].subCategories, subcat)
        end
    end

    local orderedCategoryNames = {"Home", "Premium Time", "Consumables", "Bundles", "Cosmetics", "Houses", "Boosts",
                                "Extras", "Tournament"}

    local priority = {}
    for index, name in ipairs(orderedCategoryNames) do
        priority[name] = index
    end

    local categoryArray = {}
    for name, data in pairs(categories) do
        table.insert(categoryArray, data)
    end

    -- Ordenar el array
    table.sort(categoryArray, function(a, b)
        local prioA = priority[a.name] or math.huge
        local prioB = priority[b.name] or math.huge
        return prioA < prioB
    end)

    for _, category in ipairs(categoryArray) do
        local widget = g_ui.createWidget("StoreCategory", listCategory)
        widget:setId(category.name)
        if category.icons[1] == "icon-store-home.png" then
            widget.Button:setIcon("/game_store/images/icon-store-home")
        else
            setImagenHttp(widget.Button, "13/" .. category.icons[1], true)
        end

        widget.Button:setText(category.name)
        widget.open = category.name

        if #category.subCategories > 0 then
            widget.subCategories = category.subCategories
            widget.Button.Arrow:setVisible(true)
            for subId, subButton in ipairs(category.subCategories) do
                createSubWidget(widget, subId, {
                    text = subButton.name,
                    icon = "13/" .. subButton.icons[1],
                    open = subButton.name
                })
            end
        end

        widget.Button.onClick = function()
            disableAllButtons()
            selectCategory(widget)
            if category.name == "Home" then
                g_game.sendRequestStoreHome()
            else
                g_game.requestStoreOffers(category.name, "", 0, 1)
            end
        end
    end

    local firstCategory = listCategory:getChildByIndex(1)
    if controllerShop.ui.openedCategory == nil and firstCategory and not openingShortcut then
        firstCategory.Button:onClick()
    end
end

function onParseStoreError(errorMessage)
    destroyWindow(processingWindow)
    local searched = errorMessage:match('^No results found for "(.*)"%.$')
    if searched then
        return showStoreMessage(tr('Information'), tr("There are no search results for '%s'.", searched))
    end
    showStoreMessage(controllerShop.ui:getText(), errorMessage)
end

-- /*=============================================
-- =            buttons                          =
-- =============================================*/

function hide()
    if not controllerShop.ui then
        return
    end
    controllerShop.ui:hide()
end

function toggle()
    if not controllerShop.ui then
        return
    end

    local dialog = next(storeDialogs)
    if dialog then
        dialog:raise()
        dialog:focus()
        return
    end

    if controllerShop.ui:isVisible() then
        return hide()
    end
    show()
end

-- a shortcut of another window (Prey, Blessings, Reward Wall, Task Board): opens the Store on the page
-- asked by "request", instead of the Home that a first opening clicks by itself
function openShortcut(request)
    if not controllerShop.ui or next(storeDialogs) then
        return
    end
    openingShortcut = true
    show()
    request()
end

function show()
    if not controllerShop.ui then
        return
    end

    controllerShop.ui:show()
    controllerShop.ui:raise()
    controllerShop.ui:focus()

    g_game.openStore()
    controllerShop:scheduleEvent(function()
        if controllerShop.ui.menuPanel.listCategory:getChildCount() == 0 then
            g_game.sendRequestStoreHome() -- fix 13.10
            local packet1 = GameStore.RecivedPackets.C_OpenStore
            g_logger.warning(string.format("[game_store BUG] Check 0x%X (%d) L827", packet1, packet1))
        end
    end, 1000, function() return 'serverNoSendPackets0xF20xFA' end)
end



function getUI()
    return controllerShop.ui
end

function getCoinsWebsite()
    local url = Services and Services.getCoinsUrl
    if url and url ~= "" then
        g_platform.openUrl(url)
    else
        showStoreMessage(controllerShop.ui:getText(), "No data for store URL.")
    end
end
-- /*=============================================
-- =            History                         =
-- =============================================*/

function toggleTransferHistory()
    if controllerShop.ui.transferHistory:isVisible() then
        if controllerShop.ui.openedCategory and controllerShop.ui.openedCategory:getId() == "Home" then
            showPanel("HomePanel")
        else
            showPanel("panelItem")
        end
    else
        g_game.requestTransactionHistory(0, HISTORY_PAGE_SIZE)
    end
end

function requestTransactionHistory(widget)
    local currentPage, pageCount = getPageLabelHistory()
    local newPage = currentPage + (widget:getId() == "btnNextPage" and 1 or -1)
    
    if newPage > 0 and newPage <= pageCount then
        g_game.requestTransactionHistory(newPage - 1, HISTORY_PAGE_SIZE)
    end
end

-- option of client_options (Options > Gameplay); the key used before it existed is moved to it once
local CONFIRM_OPTION = "confirmStorePurchases"
local OLD_SKIP_KEY = "store_skip_purchase_confirmation"

local function confirmPurchases()
    local options = modules.client_options
    if g_settings.getBoolean(OLD_SKIP_KEY) then
        g_settings.remove(OLD_SKIP_KEY)
        if options then
            options.setOption(CONFIRM_OPTION, false)
        end
        return false
    end
    if not options then
        return true
    end
    return options.getOption(CONFIRM_OPTION) ~= false
end

-- StorePurchaseConfirmationDialog.qml; "Buy" (or Enter) calls accept. amounts: how many quantities the product has
local function showPurchaseConfirmation(product, offer, data, accept, useTokens, amounts)
    local window = g_ui.displayUI('style/confirmpurchase')
    local count = offer.count and offer.count > 0 and offer.count or 1
    local name = product.name
    if not isChargeOffer(product, offer) and (count > 1 or amounts > 1) then
        name = count .. "x " .. name
    end

    local question = window:getChildById('question')
    local function updateHeight()
        -- 29 (title) + 16 (bottom) + the fixed blocks and their margins of 10 (8 under the question)
        window:setHeight(question:getHeight() + 29 + 8 + 80 + 10 + 22 + 10 + 2 + 10 + 20 + 16)
    end
    question.onGeometryChange = updateHeight
    question:setText(tr('Do you want to buy the product "%s"?', name))
    updateHeight()

    local lines = window.details.lines
    lines:getChildById('product'):setText(name)
    local highlight = HIGHLIGHTS[offer.state]
    if highlight then
        local state = g_ui.createWidget('TibiaText', lines)
        state:setId('state')
        state:setHeight(15)
        state:setStyle(highlight.style)
        state:setText(tr(highlight.text))
        lines:moveChildToIndex(state, 1)
        local flag = window:getChildById('flag')
        flag:setImageSource('/game_store/images/' .. highlight.flag)
        flag:setVisible(true)
    end

    local price = lines:getChildById('price')
    price:getChildById('value'):setText(formatNumberWithCommas(offer.price))
    local coin = price:getChildById('coin')
    if offer.price == 0 then
        coin:hide()
    elseif useTokens then
        coin:setImageSource(COSMETIC_TOKEN_ICON)
        coin:setTooltip(tr("Cosmetic Tokens"))
    elseif isTransferableCoin(offer) then
        coin:setImageSource("/images/icons/icon-tibiacointransferable")
        coin:setTooltip(tr("Transferable Tibia Coins"))
    else
        coin:setImageSource("/images/icons/icon-tibiacoin")
        coin:setTooltip(tr("Tibia Coins"))
    end

    local sale = getSaleShort(offer)
    if sale then
        local base, saleText = price:getChildById('basePrice'), price:getChildById('sale')
        base:setText(formatNumberWithCommas(offer.basePrice))
        base:setVisible(true)
        saleText:setText("(" .. sale .. ")")
        saleText:setVisible(true)
        price:setTooltip(sale)
        window:getChildById('flag'):setTooltip(sale)
    end
    if data then
        createProductImage(window.image, data)
    end

    local checkbox = window:getChildById('dontShowAgain')
    local function confirm()
        -- only remembered with "Buy", so that a refused purchase never buys by itself later
        if checkbox:isChecked() and modules.client_options then
            modules.client_options.setOption(CONFIRM_OPTION, false)
        end
        accept()
    end
    local function cancel()
        destroyWindow(window)
    end

    window:getChildById('buy').onClick = confirm
    window:getChildById('cancel').onClick = cancel
    window.onEnter = confirm
    window.onEscape = cancel
    return openOverStore(window)
end

-- /*=============================================
-- =            focusedChild                     =
-- =============================================*/

-- widest line of the tooltip of a Buy button, in pixels
local TOOLTIP_WIDTH = 450

-- breaks a text in lines that fit the tooltip, measured with its font
local function wrapTooltipText(text)
    local measure = g_ui.createWidget('Label', g_ui.getRootWidget())
    measure:hide()
    measure:setFont('Verdana Bold-11px-new')
    local lines, line = {}, ""
    for word in text:gmatch("%S+") do
        local candidate = line == "" and word or (line .. " " .. word)
        measure:setText(candidate)
        if line ~= "" and measure:getTextSize().width > TOOLTIP_WIDTH then
            lines[#lines + 1] = line
            line = word
        else
            line = candidate
        end
    end
    lines[#lines + 1] = line
    measure:destroy()
    return table.concat(lines, "\n")
end

-- why the offer cannot be bought: the reasons of the server (one per line) and the missing balance
local function getUnavailableReasons(offer, product, useTokens)
    local reasons = {}
    if offer.disabled and offer.reasonIdDisable then
        local text = reasonCategory[offer.reasonIdDisable + 1]
        for reason in tostring(text or ""):gmatch("[^\n]+") do
            reasons[#reasons + 1] = reason
        end
    end
    if useTokens then
        if getTokenBalance() < offer.price then
            reasons[#reasons + 1] = tr("You do not have enough Cosmetic Tokens.")
        end
    elseif not canAfford(offer, product) then
        reasons[#reasons + 1] = (product.name or ""):find("Cask$") and
            tr("You do not have enough Transferable Tibia Coins.") or tr("You do not have enough Tibia Coins.")
    end
    return reasons
end

-- red list over a disabled Buy button, which does not show tooltips by itself
local function setUnavailableTooltip(offerPanel, button, reasons)
    local lines = { tr("The product is not available for this character:") }
    for _, reason in ipairs(reasons) do
        lines[#lines + 1] = wrapTooltipText("\149 " .. reason) -- the bullet of the client fonts (cp1252)
    end
    local overlay = g_ui.createWidget('UIWidget', offerPanel)
    overlay:setId('tooltipOverlay')
    overlay:setFocusable(false)
    overlay:parseColoreDisplayToolTip("[color=#d33c3c]" .. table.concat(lines, "\n") .. "[/color]")
    overlay:setOpacity(0)
    for _, edge in ipairs({ AnchorLeft, AnchorRight, AnchorTop, AnchorBottom }) do
        overlay:addAnchor(edge, button:getId(), edge)
    end
end

-- the buttons of a product can be taller than the picture: Try On and the description go down with them
local function layoutBuyArea(panel)
    local stack = panel:getChildById('StackOffers')
    local height = 0
    for index, child in ipairs(stack:getChildren()) do
        height = height + child:getHeight() + (index > 1 and 5 or 0)
    end
    stack:setHeight(math.max(135, height))

    local tryOn = panel:getChildById('btnTryOn')
    local tryOnTop = 61 + math.max(110, height + 12)
    tryOn:setMarginTop(tryOnTop)

    local bottom = tryOn:isExplicitlyVisible() and tryOnTop + 20 + 10 or 61 + height + 13
    local top = math.max(201, bottom)
    local description = panel:getChildById('descriptionPanel')
    description:setMarginTop(top)
    description:setHeight(443 - top)
end

function chooseOffert(self, focusedChild)
    if not focusedChild then
        return
    end

    local product = focusedChild.product
    local panel = controllerShop.ui.panelItem
    panel:getChildById('lblName'):setText(product.name)
    local description = product.description or ""
    local subOffers = product.subOffers or {}
    if not table.empty(subOffers) then
        local descriptionInfo = offerDescriptions[subOffers[1].id] or { id = 0xFFFF, description = "" }
        description = descriptionInfo.description
    end

    renderDescription(panel, description)

    local data = getProductData(product)
    local imagePanel = panel:getChildById('image')
    imagePanel:destroyChildren()
    if data then
        createProductImage(imagePanel, data)
        if product.maleOutfitId or getDressName(product) then
            createGenderButtons(imagePanel, product)
        end
    end

    local tryOn = panel:getChildById('btnTryOn')
    local dressName = getDressName(product)
    local kind = getTryOnKind(product)
    tryOn:setVisible(dressName ~= nil or kind ~= nil)
    tryOn.onClick = function()
        if dressName then
            return openOverStore(createTryHirelingWindow(dressName, product.chosenSex or SEX_MALE, getPlayerColors()))
        end

        -- the list of the window: the products of the same kind that are on screen
        local items, selected = {}, nil
        for _, other in ipairs(currentProducts) do
            if getTryOnKind(other) == kind then
                local name = other.name:gsub("^Full ", ""):gsub(" Outfit$", "")
                items[#items + 1] = { name = name, id = other.mountId or other.outfitId }
                selected = other == product and name or selected
            end
        end
        local player = g_game.getLocalPlayer()
        openOverStore(createTryOnWindow(kind, items, selected, player and player:getOutfit() or { type = 128 }))
    end
    fixServerNoSend0xF2()

    local offerStackPanel = panel:getChildById('StackOffers')
    offerStackPanel:destroyChildren()

    local offers = not table.empty(subOffers) and subOffers or { product }
    local anyAvailable = false
    local unavailableButton = nil

    local function addOfferPanel(offer, useTokens)
        local offerPanel = g_ui.createWidget('StoreOfferPanel', offerStackPanel)
        local btnBuy = offerPanel:getChildById('btnBuy')
        local priceLabel = offerPanel:getChildById('lblPrice')
        if useTokens then
            offerPanel:setId('tokenOffer')
            setTokenPrice(priceLabel, offer)
        else
            setPrice(priceLabel, offer, false, product)
        end

        -- changing the sex of a hireling has nothing to configure here: the server asks which one after the purchase
        local configure = product.configurable and product.name ~= "Hireling Sex Change"
        local itemCount = (offer.count and offer.count > 0) and offer.count or 1
        if configure then
            btnBuy:setText(tr("Configure"))
        elseif not isChargeOffer(product, offer) and (itemCount > 1 or #offers > 1) then
            btnBuy:setText(tr("Buy %dx", itemCount))
        else
            btnBuy:setText(tr("Buy"))
        end

        local function affordable()
            if useTokens then
                return getTokenBalance() >= offer.price
            end
            return canAfford(offer, product)
        end

        local reasons = getUnavailableReasons(offer, product, useTokens)
        if offer.disabled or #reasons > 0 then
            btnBuy:disable()
            unavailableButton = configure and "Configure" or "Buy"
            if #reasons > 0 then
                setUnavailableTooltip(offerPanel, btnBuy, reasons)
            end
        else
            anyAvailable = true
            btnBuy:setEnabled(true)
        end

        btnBuy.onClick = function(widget)
            if acceptWindow then
                destroyWindow(acceptWindow)
            end

            if configure and product.maleOutfitId then
                return displayCustomiseHireling(offer, product)
            end

            if configure or product.name == "Character Name Change" then
                return displayChangeName(offer, product)
            end

            local function acceptFunc()
                fixServerNoSend0xF2()
                if affordable() then
                    g_game.buyStoreOffer(offer.id, useTokens and COSMETIC_TOKEN_PRODUCT or
                        GameStore.ClientOfferTypes.CLIENT_STORE_OFFER_OTHER)
                    local closeWindow = function() destroyWindow(processingWindow) end
                    processingWindow = displayGeneralBox(
                        'Processing purchase.',
                        'Your purchase is being processed',
                        {
                          { text = tr('ok'),  callback = closeWindow },
                          anchor = 50
                        },
                        closeWindow,
                        closeWindow
                    )
                    openOverStore(processingWindow)
                else
                    showStoreMessage(controllerShop.ui:getText(), useTokens and
                        tr("You do not have enough Cosmetic Tokens.") or tr("You don't have enough coins"))
                end
                destroyWindow(acceptWindow)
            end

            if not confirmPurchases() then
                return acceptFunc()
            end
            acceptWindow = showPurchaseConfirmation(product, offer, data, acceptFunc, useTokens, #offers)
        end
    end

    for _, offer in ipairs(offers) do
        addOfferPanel(offer, false)
    end

    local separated = false
    for _, offer in ipairs(offers) do
        -- a product that asks for a name or a sex is configured first and paid with coins
        if tokenOffers[offer.id] and not product.configurable then
            if not separated then
                g_ui.createWidget('StoreOrSeparator', offerStackPanel)
                separated = true
            end
            addOfferPanel(offer, true)
        end
    end

    if not anyAvailable and unavailableButton then
        renderDescription(panel, description, tr(
            "The product is currently not available for this character. See the %s button tooltip for details.",
            tr(unavailableButton)))
    end

    layoutBuyArea(panel)
end


-- /*=============================================
-- =            Home                             =
-- =============================================*/

function chooseHome(self, focusedChild)
    if not focusedChild then
        return
    end
    local product = focusedChild.product
    local panel = controllerShop.ui.HomePanel.HomeRecentlyAdded.HomeProductos
    g_game.sendRequestStoreOfferById(product.id)
end

function changeImagenHome(direction)
    if #bannersHome == 0 then
        return
    end
    if direction == "nextImagen" then
        showBanner(currentIndex % #bannersHome + 1)
    elseif direction == "prevImagen" then
        showBanner((currentIndex - 2) % #bannersHome + 1)
    end
    restartBannerRotation()
end

-- /*=============================================
-- =            Behavior  Change Name            =
-- =============================================*/

function displayChangeName(offer, product)
    destroyWindow(changeNameWindow)
    changeNameWindow = g_ui.displayUI('style/changename')
    changeNameWindow:show()
    openOverStore(changeNameWindow)
    local newName = changeNameWindow:getChildById('transferPointsText')
    newName:setText('')
    -- the same window names a hireling: say so instead of talking about the character
    local productName = product and product.name or ""
    if productName:lower():find("hireling") then
        changeNameWindow:getChildById('transferPointsLabel'):setText(tr('Enter Hireling Name'))
        changeNameWindow:getChildById('descriptionText'):setText(tr('Please enter the new name for your hireling:'))
    end
    local function closeWindow()
        destroyWindow(changeNameWindow)
    end
    changeNameWindow.closeButton.onClick = closeWindow
    changeNameWindow.buttonOk.onClick = function()
        local offerType = GameStore.ClientOfferTypes.CLIENT_STORE_OFFER_NAMECHANGE
        g_game.buyStoreOffer(offer.id, offerType, newName:getText())
        closeWindow()
    end
    changeNameWindow.onEscape = function()
        destroyWindow(changeNameWindow)
    end
end

-- /*=============================================
-- =            Button TransferPoints            =
-- =============================================*/

function transferPoints()
    destroyWindow(transferPointsWindow)
    transferPointsWindow = g_ui.displayUI('style/transferpoints')
    transferPointsWindow:show()
    openOverStore(transferPointsWindow)

    local playerBalance = g_game.getLocalPlayer():getResourceBalance(ResourceTypes.COIN_TRANSFERRABLE)
    fixServerNoSend0xF2()

    local normalCoins, transferableCoins = getCoinsBalance()

    if playerBalance == 0 then
        playerBalance = transferableCoins -- temp fix canary 1340
    end

    transferPointsWindow.giftable:setText(formatNumberWithCommas(playerBalance))

    local packet = coinPacketSize
    local initialValue, minimumValue = 0, 0
    if playerBalance >= packet then
        initialValue = packet
        minimumValue = packet
    end

    transferPointsWindow.amountBar:setStep(packet)
    transferPointsWindow.amountBar:setMinimum(minimumValue)
    local maxStep = math.floor(playerBalance / packet) * packet -- multiple of the packet
    transferPointsWindow.amountBar:setMaximum(maxStep)
    transferPointsWindow.amountBar:setValue(initialValue)
    transferPointsWindow.amount:setText(formatNumberWithCommas(initialValue))

    transferPointsWindow.onEscape = function()
        destroyWindow(transferPointsWindow)
    end

    -- "Gift" only works with a recipient and an amount
    local recipient = transferPointsWindow.transferPointsText
    local function updateGiftButton()
        transferPointsWindow.buttonOk:setEnabled(recipient:getText():trim():len() >= 3 and initialValue > 0)
    end
    recipient.onTextChange = updateGiftButton
    updateGiftButton()
    recipient:focus()

    local function toPacket(value)
        -- nearest multiple of the packet, never above what can be gifted
        return math.min(maxStep, math.floor((value + math.floor(packet / 2)) / packet) * packet)
    end

    local lastDisplayedValue = initialValue
    transferPointsWindow.amountBar.onValueChange = function(scrollbar, value)
        local val = toPacket(value)

        -- Only update the display if the value has changed
        if val ~= lastDisplayedValue then
            lastDisplayedValue = val
            transferPointsWindow.amount:setText(formatNumberWithCommas(val))
        end
    end

    transferPointsWindow.closeButton.onClick = function()
        destroyWindow(transferPointsWindow)
    end

    transferPointsWindow.buttonOk.onClick = function()
        local receipient = transferPointsWindow.transferPointsText:getText():trim()
        local amount = toPacket(transferPointsWindow.amountBar:getValue()) -- the amount on screen

        if receipient:len() < 3 then
            return
        end
        if amount < 1 or playerBalance < amount then
            return
        end

        g_game.transferCoins(receipient, amount)
        destroyWindow(transferPointsWindow)
    end
end




-- /*=============================================
-- =            Search Button            =
-- =============================================*/

function search()
    local field = controllerShop.ui.menuPanel.SearchEdit
    local text = field:getText()
    if text == "" then
        return
    end
    lastSearchText = text
    g_game.sendRequestStoreSearch(text, 0, 1)
    field:setText("")
end

function onSearchTextChange(widget)
    local button = controllerShop.ui.menuPanel.SearchButton
    local empty = widget:getText() == ""
    button:setEnabled(not empty)
    button.dither:setVisible(empty)
end

-- connected in onInit: the callbacks written in the OTUI only receive "self"
function onSearchKeyPress(widget, keyCode)
    if keyCode == KeyEnter then
        search()
        return true
    end
    return false
end
