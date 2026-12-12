local UI = nil
Cyclopedia.House = {}

-- packets and request types (see src/client/const.h)
local OPCODE_AUCTION_MESSAGE, OPCODE_HOUSE_LIST = 195, 199
local STATE_AVAILABLE, STATE_UNOCCUPIED, STATE_RENTED, STATE_TRANSFER, STATE_MOVEOUT = 0, 1, 2, 3, 4
local ACTION_LIST, ACTION_BID, ACTION_MOVEOUT, ACTION_TRANSFER = 0, 1, 2, 3
local ACTION_CANCEL_MOVEOUT, ACTION_CANCEL_TRANSFER, ACTION_ACCEPT_TRANSFER, ACTION_REJECT_TRANSFER = 4, 5, 6, 7

local OWN_HOUSES = "Own Houses"
local STATES = { "All States", "Auctioned", "Rented" }
local SORTS = { "Sort by name", "Sort by size", "Sort by rent", "Sort by bid", "Sort by auction end" }

-- Why an action is not possible, by the code of the server (0 = it is possible). The three lists and their order are
-- the ones of client.exe 15.40 (houses_error_message_*). The official texts 4, 12 and 13 of the bid also say until when
-- and how many houses, which come in the packet 0xC6 that the engine drops: here they are without the numbers.
local BID_ERRORS = {
    [1] = "Incorrect character name or password.",
    [2] = "Your character does not live on this game world.",
    [3] = "Characters on the beginner's island are not allowed to rent houses.",
    [4] = "You have been excluded from any auction because you still owe your old landlord the rent for the last month.",
    [5] = "Houses can only be rented by characters on Premium accounts.",
    [6] = "A guildhall may only be rented by a leader of an active guild.",
    [7] = "You cannot bid for a house as long as one of your characters has still an open house transfer.",
    [8] = "This house is not auctioned.",
    [9] = "Auction has already ended.",
    [10] = "Your bid limit must be higher than the current highest bid.",
    [11] = "A character of your account already holds the highest bid for another house. You may only bid for one house at the same time.",
    [12] = "The characters of your account may not own more houses.",
    [13] = "The characters of your account may not own more houses on this world.",
    [14] = "A character of your account already owns a guildhall. You cannot own more than one guildhall per account.",
    [15] = "A character of your account already owns a guildhall. You cannot own more than one guildhall per account.",
    [16] = "You may not raise bids while you are online. Please log out first.",
    [17] = "Your character's bank account balance is too low to pay the bid and the rent for the first month.",
    [18] = "You cannot bid for a house as long as there is a pending Character World Transfer for this character.",
    [19] = "You cannot bid for a house as long as your account is frozen.",
    [20] = "This house is scheduled for renovation and cannot be rented.",
    [21] = "The balances of your guild bank account and your character's bank account are too low to pay the bid and the rent for the first month.",
    [22] = "You need to wait until your current house transfer has been completed before you can bid for another house.",
    [23] = "You cannot bid for a house while your character is listed on the character bazaar."
}

local OWN_HOUSE_ERRORS = {
    [1] = "Incorrect password.",
    [2] = "You are not the owner of this house.",
    [3] = "You cannot change the status of this guildhall because you are no longer the leader of an active guild.",
    [4] = "A character with this name does not exist.",
    [5] = "This character does not live on this game world.",
    [6] = "This character is currently excluded from all auctions and may not rent any new houses.",
    [7] = "Houses may only be transferred to characters on Premium accounts.",
    [8] = "A guildhall may only be transferred to a leader of an active guild.",
    [9] = "A character of this account already owns a guildhall. It is not possible to own more than one guildhall per account.",
    [10] = "The characters of this account may not rent more houses.",
    [11] = "The characters of this account may not rent more houses on this world.",
    [12] = "This character cannot accept a house transfer because a character of this account is currently bidding for a house.",
    [13] = "A character of this account has already accepted a house transfer. You need to wait until the first transfer has been completed before you can transfer this house.",
    [14] = "Internal error.",
    [15] = "The transfer has already been accepted.",
    [16] = "Characters on the beginner's island are not allowed to rent houses.",
    [17] = "Please select a date in the future.",
    [18] = "Please select a date within the next 30 days.",
    [19] = "You already own this house.",
    [20] = "You cannot accept a transfer of a guildhall if you are about to resign from leadership.",
    [21] = "Internal error.",
    [22] = "You cannot transfer the house to another account because your account is scheduled for deletion or already deleted.",
    [23] = "You have an unacknowledged rule violation record in your account.",
    [24] = "Your account is frozen.",
    [25] = "You can only transfer one house at a time.",
    [26] = "You may not transfer this house as long as you are bidding for a house.",
    [27] = "You cannot transfer or terminate this house, or cancel a pending transfer while your character is listed on the character bazaar.",
    [28] = "You cannot transfer this house to a character which is currently listed on the character bazaar."
}

local INCOMING_TRANSFER_ERRORS = {
    [1] = "Incorrect password.",
    [2] = "This character is not the designated new owner of this house.",
    [3] = "You cannot accept a house transfer as long as one of your characters is bidding for a house.",
    [4] = "A character of your account has already accepted a house transfer. You need to wait until the first transfer has been completed before you can accept a further transfer.",
    [5] = "You cannot accept a transfer of a guildhall because you are not the leader of an active guild.",
    [6] = "You may not rent any new houses as long as you are banished.",
    [7] = "The transfer has already been accepted.",
    [8] = "Characters on the beginner's island are not allowed to rent houses.",
    [9] = "Houses may only be transferred to characters on Premium accounts.",
    [10] = "You are currently excluded from all auctions.",
    [11] = "You may not rent more houses.",
    [12] = "You may not rent more houses on this world.",
    [13] = "You cannot rent more than one guildhall on an account.",
    [14] = "You cannot accept a transfer of a guildhall if you want to resign from leadership.",
    [15] = "You may not rent any new houses as long as your account is frozen.",
    [16] = "The house is scheduled for renovation and can not be rented.",
    [17] = "You may not rent any new houses as long as you have an unacknowledged rule violation record in your account.",
    [18] = "You cannot rent a new house while your character is listed on the character bazaar."
}

local INTERNAL_ERROR = "Internal error"

local function reasonOf(errors, code)
    if not code or code == 0 then
        return nil
    end
    return tr(errors[code] or INTERNAL_ERROR)
end

local data = nil          -- fixed data from the assets
local entries = {}        -- list received from the server, merged with the fixed data
local filters = { town = OWN_HOUSES, state = "All States", sort = "Sort by name", guildhalls = false }
local selectedId = nil
local preview = { widgets = {}, floor = 7 }
local footer = {}

local ICONS = "/game_cyclopedia/images/houses/"

local function formatThousands(value)
    if value >= 1000 then
        return comma_value(math.floor(value / 1000)) .. " k"
    end
    return comma_value(value)
end

-- server times, in Central European time: whole, or short where it does not fit (paidUntilStringMulti of the QML)
local function dateTexts(timestamp)
    return { ServerTime.format(timestamp), ServerTime.formatShort(timestamp) }
end

local function formatRemaining(timestamp)
    local left = math.max(0, timestamp - os.time())
    return string.format("%dh %dmin", math.floor(left / 3600), math.floor(left % 3600 / 60))
end

local function request(action, houseId, timestamp, value, name)
    if g_game.isOnline() then
        g_game.sendCyclopediaHouseAuction(action, houseId or 0, timestamp or 0, value or 0, name or "")
    end
end

function Cyclopedia.houseRefresh()
    Cyclopedia.requestBalances()
    request(ACTION_LIST, 0, 0, 0, filters.town == OWN_HOUSES and "" or filters.town)
end

-- server packets -----------------------------------------------------------------------------------
-- the engine reads the house list and drops it, so it is read here (same layout as
-- ProtocolGame::parseCyclopediaHouseList). The error bytes are in the order of the fields of client.exe.
-- ASSUMED(15.40): the first one of the owner is the move out and the second the transfer (Canary always sends 0)
local function readHouseList(protocol, msg)
    local list = {}
    local count = msg:getU16()
    for _ = 1, count do
        local house = { id = msg:getU32() }
        house.rentable = msg:getU8() ~= 0 -- 0 = scheduled for renovation
        house.state = msg:getU8()
        if house.state == STATE_AVAILABLE then
            house.bidder = msg:getString()
            house.isBidder = msg:getU8() == 1
            house.bidError = msg:getU8()
            if house.bidder ~= "" then
                house.bidEnd = msg:getU32()
                house.highestBid = msg:getU64()
                if house.isBidder then
                    house.bidLimit = msg:getU64()
                end
            end
        elseif house.state == STATE_RENTED then
            house.owner = msg:getString()
            house.paidUntil = msg:getU32()
            house.isOwner = msg:getU8() == 1
            if house.isOwner then
                house.moveOutError = msg:getU8()
                house.transferError = msg:getU8()
            end
        elseif house.state == STATE_TRANSFER then
            house.owner = msg:getString()
            house.paidUntil = msg:getU32()
            house.isOwner = msg:getU8() == 1
            if house.isOwner then
                house.moveOutError = msg:getU8()
                house.transferError = msg:getU8()
            end
            house.transferDate = msg:getU32()
            house.newOwner = msg:getString()
            msg:getU8()
            house.transferPrice = msg:getU64()
            house.isNewOwner = msg:getU8() == 1
            if house.isNewOwner then
                house.acceptError = msg:getU8()
                house.rejectError = msg:getU8()
            end
            if house.isOwner then
                house.cancelTransferError = msg:getU8()
            end
        elseif house.state == STATE_MOVEOUT then
            house.owner = msg:getString()
            house.paidUntil = msg:getU32()
            house.isOwner = msg:getU8() == 1
            if house.isOwner then
                house.moveOutError = msg:getU8()
                house.transferError = msg:getU8()
                house.moveDate = msg:getU32()
                house.cancelMoveOutError = msg:getU8()
            else
                house.moveDate = msg:getU32()
            end
        end
        table.insert(list, house)
    end
    Cyclopedia.loadHouseList(list)
end

-- success and failure of each action, and the list of reasons of the failure
local RESULTS = {
    [ACTION_BID] = { "Your bid was successful. You are currently holding the highest bid.", "Bid failed.", BID_ERRORS },
    [ACTION_MOVEOUT] = { "You have successfully initiated your move out.", "Setting up your move out failed.",
        OWN_HOUSE_ERRORS },
    [ACTION_TRANSFER] = { "You have successfully initiated the transfer of your house.",
        "Setting up a house transfer failed.", OWN_HOUSE_ERRORS },
    [ACTION_CANCEL_MOVEOUT] = { "You have successfully cancelled your move out. You will keep the house.",
        "Cancelling your move out failed.", OWN_HOUSE_ERRORS },
    [ACTION_CANCEL_TRANSFER] = { "You have successfully cancelled the transfer. You will keep the house.",
        "Cancelling the transfer failed.", OWN_HOUSE_ERRORS },
    [ACTION_ACCEPT_TRANSFER] = { "You have successfully accepted the transfer.", "Accepting the transfer failed.",
        INCOMING_TRANSFER_ERRORS },
    [ACTION_REJECT_TRANSFER] = { "You rejected the house transfer successfully. The old owner will keep the house.",
        "Rejecting the transfer failed.", INCOMING_TRANSFER_ERRORS }
}
local OUTBID = "You have successfully placed a bid but you are not holding the highest bid. Another character's bid limit was higher than your maximum."

-- outbid: the bid was accepted, but the limit of another character is higher
function Cyclopedia.houseActionResult(action, code, outbid)
    local result = RESULTS[action]
    if result then
        local text
        if code ~= 0 then
            text = tr(result[2]) .. "\n" .. reasonOf(result[3], code)
        else
            text = tr(outbid and OUTBID or result[1])
        end
        displayInfoBox(tr("Summary"), text)
    end
    Cyclopedia.houseRefresh()
end

local function readAuctionMessage(protocol, msg)
    msg:getU32() -- house id
    local action = msg:getU8()
    local code = msg:getU8()
    -- only a successful bid has one more byte
    local outbid = action == ACTION_BID and code == 0 and msg:getU8() ~= 0
    Cyclopedia.houseActionResult(action, code, outbid)
end

local function registerPackets()
    for opcode, handler in pairs({ [OPCODE_HOUSE_LIST] = readHouseList,
        [OPCODE_AUCTION_MESSAGE] = readAuctionMessage }) do
        ProtocolGame.unregisterOpcode(opcode)
        ProtocolGame.registerOpcode(opcode, handler)
    end
end

-- preview --------------------------------------------------------------------------------------------
local function clearPreview()
    for _, widget in ipairs(preview.widgets) do
        widget:destroy()
    end
    preview.widgets = {}
end

local function previewMap()
    return UI.LateralBase.Preview.map
end

-- sizes follow the zoom: an item widget shows a square of max(32, exact size) pixels, anchored by
-- the bottom right corner of its tile like the map does
local function sizePreviewItems()
    local scale = previewMap():getScale()
    local factor = scale / 32
    -- from the centre of the tile to its bottom right corner. The engine draws the satellite
    -- pictures half a tile further than it places widgets, so they need a whole tile
    local corner = previewMap():isSatelliteMode() and scale or scale / 2
    for _, widget in ipairs(preview.widgets) do
        local side = math.floor(widget.exactSize * factor + 0.5)
        widget:setSize({ width = side, height = side })
        widget:setMarginRight(math.floor(widget.displacement.x * factor - corner))
        widget:setMarginBottom(math.floor(widget.displacement.y * factor - corner))
    end
end

local exactSizes = {}
local function exactSizeOf(itemId)
    if exactSizes[itemId] then
        return exactSizes[itemId]
    end
    -- the picture may still be loading: the size is unknown until then
    local item = Item.create(itemId)
    local size = item and item:getExactSize() or 0
    if size > 0 then
        exactSizes[itemId] = math.max(32, size)
        return exactSizes[itemId]
    end
    return nil
end

local function drawPlan(plan, tries)
    clearPreview()
    local map = previewMap()
    local pending = false
    for _, tile in ipairs(plan.tiles) do
        if tile.z == preview.floor then
            for _, itemId in ipairs(tile.items) do
                local size = exactSizeOf(itemId)
                if not size then
                    pending = true
                    size = 32
                end
                local thing = g_things.getThingType(itemId, ThingCategoryItem)
                local widget = g_ui.createWidget("UIItem")
                map:insertChild(map:getChildCount() + 1, widget)
                widget:setVirtual(true)
                widget:setPhantom(true)
                widget:setItemId(itemId)
                widget.exactSize = size
                widget.displacement = thing and thing:getDisplacement() or { x = 0, y = 0 }
                local pos = { x = tile.x, y = tile.y, z = tile.z }
                -- only the centre of the engine's tile rectangle is reliable
                map:anchorPosition(widget, AnchorRight, pos, AnchorHorizontalCenter)
                map:anchorPosition(widget, AnchorBottom, pos, AnchorVerticalCenter)
                table.insert(preview.widgets, widget)
            end
        end
    end
    sizePreviewItems()

    if pending and (tries or 0) < 15 then
        preview.event = scheduleEvent(function()
            if UI and not UI:isDestroyed() and preview.plan == plan then
                drawPlan(plan, (tries or 0) + 1)
            end
        end, 200)
    end
end

local function showFloor()
    removeEvent(preview.event)
    local map = previewMap()
    local camera = map:getCameraPosition()
    map:setCameraPosition({ x = camera.x, y = camera.y, z = preview.floor })
    local assets = string.format("/data/things/%d", g_game.getClientVersion())
    if preview.floor <= 7 then
        g_satelliteMap.loadFloors(assets, preview.floor, 7)
    end
    map:setSatelliteMode(preview.floor <= 7 and g_satelliteMap.hasChunksForView(preview.floor))
    UI.LateralBase.layersSlider:setLayer(preview.floor)
    if preview.plan then
        drawPlan(preview.plan)
    end
end

local function showPreview(house)
    removeEvent(preview.event)
    clearPreview()
    preview.plan = nil
    UI.LateralBase.Preview.noHouse:setVisible(house == nil)
    UI.LateralBase.minimapRose:setEnabled(house ~= nil)
    for _, id in ipairs({ "ZoomOut", "ZoomIn", "MapButton" }) do
        UI.LateralBase[id]:setEnabled(house ~= nil)
    end
    UI.LateralBase.layersSlider:setNoLayers(house == nil)
    if not house or not house.pos then
        return
    end

    preview.plan = CyclopediaHouseData.plan(data, house.id)
    local center = { x = house.pos.x, y = house.pos.y, z = house.pos.z }
    preview.floor = house.pos.z
    previewMap():setCameraPosition(center)
    -- ASSUMED(15.40): the official minimumHouseLayer and maximumHouseLayer are the floors of the plan
    local plan = preview.plan
    if plan and plan.pos and plan.size then
        UI.LateralBase.layersSlider:setLayerRange(plan.pos.z, plan.pos.z + plan.size.z - 1)
    else
        UI.LateralBase.layersSlider:setLayerRange(0, 15)
    end
    showFloor()
end

function Cyclopedia.houseZoom(direction)
    local map = previewMap()
    if direction > 0 then
        map:zoomIn()
    else
        map:zoomOut()
    end
end

-- floor selector and compass rose; the centre of the rose brings the view back to the house
local function setupNavigation()
    UI.LateralBase.layersSlider.onLayerChange = function(_, layer)
        preview.floor = layer
        showFloor()
    end
    UI.LateralBase.minimapRose.onRoseClick = function(_, offsetX, offsetY)
        local house = selectedId and data.houses[selectedId]
        if offsetX ~= 0 or offsetY ~= 0 then
            previewMap():scrollPixels(offsetX, offsetY, Cyclopedia.ROSE_PIXELS)
        elseif house and house.pos then
            preview.floor = house.pos.z
            previewMap():setCameraPosition({ x = house.pos.x, y = house.pos.y, z = house.pos.z })
            showFloor()
        end
    end
end

-- the items follow the zoom however it is changed (buttons or mouse wheel)
local function setupPreviewMap()
    local map = previewMap()
    -- drag to look around the house; clicking must never walk there
    map.autowalk = false
    map.onMouseRelease = function()
        return true
    end
    map.onZoomChange = function(self, zoom, oldZoom)
        UIMinimap.onZoomChange(self, zoom, oldZoom)
        sizePreviewItems()
    end
    -- the wheel only zooms: floors are changed by the level selector, which redraws the plan
    map.onMouseWheel = function(self, mousePos, direction)
        if direction == MouseWheelUp then
            self:zoomIn()
        else
            self:zoomOut()
        end
        return true
    end
end

function Cyclopedia.houseShowOnMap()
    local house = selectedId and data.houses[selectedId]
    if not house or not house.pos then
        return
    end
    modules.game_cyclopedia.SelectWindow("map")
    Cyclopedia.focusMap(house.pos)
end

-- list and details -----------------------------------------------------------------------------------
local function addIcons(parent, entry)
    parent:destroyChildren()
    local function add(name, tooltip)
        local icon = g_ui.createWidget("HouseIcon", parent)
        icon:setImageSource(ICONS .. name)
        icon:setTooltip(tooltip)
    end
    if entry.isOwner then
        add("icon-house-owned", tr("You rent this house"))
    end
    if entry.state == STATE_TRANSFER and entry.isOwner then
        add("icon-house-transfer", tr("You are about to transfer this house to another character"))
    end
    if entry.state == STATE_TRANSFER and entry.isNewOwner then
        add("icon-house-pending", tr("Another character wants to transfer this house to you"))
    end
    if entry.static.shop then
        add("icon-house-shop", tr("This house is a shop"))
    end
    if entry.rentable == false then
        add("icon-house-renovation", tr("Scheduled for renovation"))
    end
    if entry.static.description ~= "" then
        g_ui.createWidget("TibiaGuiHelpOrange", parent):setTooltip(entry.static.description)
    end
end

local function statusPiece(parent, text, color)
    local label = g_ui.createWidget("HouseCardLabel", parent)
    label:setText(text)
    if color then
        label:setColor(color)
    end
end

local function fillStatus(parent, entry)
    if entry.rentable == false then
        statusPiece(parent, tr("scheduled for renovation"))
    elseif entry.state == STATE_AVAILABLE then
        statusPiece(parent, tr("auctioned"), "#00f000")
        if entry.bidder == "" then
            statusPiece(parent, " " .. tr("(no bid yet)"))
        else
            statusPiece(parent, " " .. tr("(Bid:") .. " " .. formatThousands(entry.highestBid) .. " ")
            local coin = g_ui.createWidget("UIWidget", parent)
            coin:setSize({ width = 9, height = 9 })
            coin:setImageSource("/images/icons/icon-goldcoin")
            coin:setMarginTop(3)
            statusPiece(parent, " " .. tr("Ends in: %s)", formatRemaining(entry.bidEnd)))
        end
    elseif entry.state == STATE_UNOCCUPIED then
        statusPiece(parent, tr("empty"))
    else
        statusPiece(parent, tr("rented by") .. " " .. entry.owner)
    end
end

local ICON_GOLD = "/images/icons/icon-goldcoin"

local function addRow(parent, title, value, color)
    local row = g_ui.createWidget("HouseRow", parent)
    row:setKey(title)
    row:setValue(value)
    if color then
        row.valueLabel:setColor(color)
    end
    return row
end

-- the number as the official client writes it: whole, or with "k" and "kk" when it does not fit
local function goldTexts(amount)
    local texts = { comma_value(amount) }
    if amount >= 10000 then
        texts[2] = comma_value(math.floor(amount / 1000)) .. " k"
        texts[3] = comma_value(math.floor(amount / 1000000)) .. " kk"
    end
    return texts
end

-- bids: the number ends at the right, before the coin; width is the fixed one of the action screens (houseBidWidth)
local function addBidRow(parent, title, amount, width)
    local row = addRow(parent, title, goldTexts(amount))
    row:setValueAlignment("right")
    row:setValueTextWidth(width or -1)
    row:setValueIcon(ICON_GOLD)
    return row
end

-- prices: the coin comes right after the number
local function addPriceRow(parent, title, amount)
    local row = addRow(parent, title, goldTexts(amount))
    row:setValueFillWidth(false)
    row:setValueIcon(ICON_GOLD)
    return row
end

local function addSection(parent, text, marginTop)
    local label = g_ui.createWidget("HouseSection", parent)
    label:setText(text)
    label:setMarginTop(marginTop or 0)
    return label
end

local function addText(parent, text, marginTop)
    local label = g_ui.createWidget("TibiaText", parent)
    label:setTextWrap(true)
    label:setTextAlign(AlignTopLeft)
    label:setText(text)
    label:setTextVerticalAutoResize(true)
    label:setMarginTop(marginTop or 0)
    return label
end

-- TibiaHouseActionButton: the reason why the action is not possible is the tooltip of the disabled button
local function setDisabledReason(area, reason)
    area.button:setEnabled(reason == nil)
    area:setTooltip(reason or "")
end

local function addButton(text, width, onClick, reason)
    local area = g_ui.createWidget("HouseActionButton", UI.LateralBase.Buttons)
    area:setWidth(width)
    area.button:setText(text)
    area.button.onClick = onClick
    setDisabledReason(area, reason)
    return area.button
end

local function confirm(title, message, action)
    local window
    local function close()
        if window then
            window:destroy()
            window = nil
        end
    end
    local function yes()
        close()
        action()
    end
    window = displayGeneralBox(title, message, {
        { text = tr("Yes"), callback = yes },
        { text = tr("No"), callback = close },
        anchor = AnchorHorizontalCenter
    }, yes, close)
end

local openBid, openMoveOut, openTransfer, openCancelMoveOut, openCancelTransfer, openAcceptTransfer, openRejectTransfer
local BUTTON_BROAD, BUTTON_WIDE = 64, 86

local function addRentRows(details, entry)
    addRow(details, tr("Tenant:"), entry.owner)
    addRow(details, tr("Paid until:"), dateTexts(entry.paidUntil))
end

local function showDetails(entry)
    local base = UI.LateralBase
    base.Details:destroyChildren()
    base.Buttons:destroyChildren()
    base.DetailIcons:destroyChildren()
    base.DetailTitle:setVisible(entry ~= nil)
    if not entry then
        showPreview(nil)
        return
    end

    addIcons(base.DetailIcons, entry)
    local details = base.Details

    if entry.state == STATE_AVAILABLE then
        base.DetailTitle:setText(tr("Auction"))
        if entry.bidder == "" then
            addText(details, tr("There is no bid so far.\nBe the first to bid on this house."))
        else
            addRow(details, tr("Highest Bidder:"), entry.bidder)
            addRow(details, tr("End Time:"), dateTexts(entry.bidEnd))
            addBidRow(details, tr("Highest Bid:"), entry.highestBid)
            if entry.isBidder then
                addBidRow(details, tr("Your Limit:"), entry.bidLimit)
            end
        end
        addButton(tr("Bid"), BUTTON_BROAD, function() openBid(entry) end,
            reasonOf(BID_ERRORS, entry.bidError))
    elseif entry.state == STATE_UNOCCUPIED then
        base.DetailTitle:setText(tr("Unrentable"))
        addText(details, tr("The house is currently not rentable. It will either be regularly put up to auction at the next server save or it will be manually assigned to a renter by the CipSoft Team."))
    else
        base.DetailTitle:setText(tr("Rental Details"))
        addRentRows(details, entry)
        if entry.state == STATE_TRANSFER then
            addSection(details, tr("Pending Transfer"), 3)
            addRow(details, tr("New Owner:"), entry.newOwner)
            addRow(details, tr("Date:"), dateTexts(entry.transferDate))
            addPriceRow(details, tr("Price:"), entry.transferPrice)
            if entry.isOwner then
                addButton(tr("Cancel Transfer"), BUTTON_WIDE, function() openCancelTransfer(entry) end,
                    reasonOf(OWN_HOUSE_ERRORS, entry.cancelTransferError))
            end
            if entry.isNewOwner then
                addButton(tr("Accept Transfer"), BUTTON_WIDE, function() openAcceptTransfer(entry) end,
                    reasonOf(INCOMING_TRANSFER_ERRORS, entry.acceptError))
                addButton(tr("Reject Transfer"), BUTTON_WIDE, function() openRejectTransfer(entry) end,
                    reasonOf(INCOMING_TRANSFER_ERRORS, entry.rejectError))
            end
        elseif entry.state == STATE_MOVEOUT then
            addSection(details, tr("Move out Pending"), 3)
            addRow(details, tr("Date:"), dateTexts(entry.moveDate))
            if entry.isOwner then
                addButton(tr("Keep House"), BUTTON_WIDE, function() openCancelMoveOut(entry) end,
                    reasonOf(OWN_HOUSE_ERRORS, entry.cancelMoveOutError))
            end
        elseif entry.isOwner then
            addButton(tr("Move Out"), BUTTON_BROAD, function() openMoveOut(entry) end,
                reasonOf(OWN_HOUSE_ERRORS, entry.moveOutError))
            addButton(tr("Transfer"), BUTTON_BROAD, function() openTransfer(entry) end,
                reasonOf(OWN_HOUSE_ERRORS, entry.transferError))
        end
    end
    showPreview(entry.static)
end

local function selectEntry(entry)
    selectedId = entry and entry.id or nil
    for _, card in ipairs(UI.ListBase.AuctionList:getChildren()) do
        card.Selection:setVisible(card.entry == entry)
    end
    showDetails(entry)
end

local function matches(entry)
    -- "Own Houses" is everything of the character, houses and guildhalls alike
    if filters.town ~= OWN_HOUSES and (entry.static.guildhall == true) ~= filters.guildhalls then
        return false
    end
    if filters.state == "Auctioned" then
        return entry.state == STATE_AVAILABLE
    elseif filters.state == "Rented" then
        return entry.state ~= STATE_AVAILABLE
    end
    return true
end

local comparators = {
    ["Sort by size"] = function(a, b) return a.static.sqm, b.static.sqm end,
    ["Sort by rent"] = function(a, b) return a.static.rent, b.static.rent end,
    -- highest bid and soonest end first; houses without bids go last
    ["Sort by bid"] = function(a, b) return -(a.highestBid or -1), -(b.highestBid or -1) end,
    ["Sort by auction end"] = function(a, b) return a.bidEnd or math.huge, b.bidEnd or math.huge end
}

local function renderList()
    if not UI or UI:isDestroyed() then
        return
    end
    local visible = {}
    for _, entry in ipairs(entries) do
        if matches(entry) then
            table.insert(visible, entry)
        end
    end
    local compare = comparators[filters.sort]
    table.sort(visible, function(a, b)
        if compare then
            local va, vb = compare(a, b)
            if va ~= vb then
                return va < vb
            end
        end
        return a.static.name:lower() < b.static.name:lower()
    end)

    local list = UI.ListBase.AuctionList
    list:destroyChildren()
    local selected = nil
    for _, entry in ipairs(visible) do
        local card = g_ui.createWidget("HouseCard", list)
        local frame = card.Frame
        card.entry = entry
        card:setId(tostring(entry.id))
        frame:setText(entry.static.name)
        frame.Size:setText(entry.static.sqm .. " sqm")
        frame.Beds:setText(tostring(entry.static.beds))
        frame.Rent:setText(formatThousands(entry.static.rent))
        fillStatus(frame.Status, entry)
        addIcons(card.Icons, entry)
        card.onClick = function()
            selectEntry(entry)
        end
        if entry.id == selectedId then
            selected = entry
        end
    end
    UI.ListBase.Empty:setText(#visible == 0 and tr("No result.") or "")
    UI.ListBase.AuctionListScrollbar:setVisible(#visible > 0)
    selectEntry(selected)
end

-- list sent by the server for the chosen town
function Cyclopedia.loadHouseList(list)
    data = data or CyclopediaHouseData.get(g_game.getClientVersion())
    entries = {}
    for _, entry in ipairs(list) do
        entry.static = data.houses[entry.id]
        if entry.static then
            table.insert(entries, entry)
        end
    end
    renderList()
end

-- action screens --------------------------------------------------------------------------------------
function Cyclopedia.houseCloseAction()
    UI.ActionBase:setVisible(false)
    UI.ListBase:setVisible(true)
end

-- confirmWidth: buttonWidthBroad in the forms, buttonWidthWide in the others
local function openAction(title, entry, confirmText, confirmWidth, onConfirm)
    local action = UI.ActionBase
    action:setText(title)
    action.validate = nil
    action.Rows:destroyChildren()
    action.Confirm:setWidth(confirmWidth)
    action.Confirm.button:setText(confirmText)
    action.Confirm.button.onClick = onConfirm
    setDisabledReason(action.Confirm, nil)
    UI.ListBase:setVisible(false)
    action:setVisible(true)

    local rows = action.Rows
    addSection(rows, tr("House Information"))
    addRow(rows, tr("Name:"), entry.static.name)
    addRow(rows, tr("Size:"), entry.static.sqm .. " sqm")
    addRow(rows, tr("Max. Beds:"), tostring(entry.static.beds))
    local rent = addRow(rows, tr("Rent:"), formatThousands(entry.static.rent))
    rent:setValueFillWidth(false)
    rent:setValueTooltip(comma_value(entry.static.rent))
    rent:setValueIcon(ICON_GOLD, 2)
    return action
end

local BID_WIDTH, FIELD_LEFT, RELATED = 100, 105, 5

-- a key with a field after it, 100 px of key and 5 of space as in the rows. The mark after the field (row.help, TibiaGuiHelp)
-- says what is wrong with it; info is the text of the grey mark at the end of the line
local function addFieldRow(action, title, style, info)
    local row = addRow(action.Rows, title, "")
    row:setPhantom(false)
    local field = g_ui.createWidget(style, row)
    field:addAnchor(AnchorTop, "parent", AnchorTop)
    field:addAnchor(AnchorLeft, "parent", AnchorLeft)
    field:setMarginLeft(FIELD_LEFT)
    row:setHeight(field:getHeight() + 2)
    row.keyLabel:setMarginTop(math.floor((field:getHeight() - row.keyLabel:getHeight()) / 2))

    local function addMark(side, margin)
        local mark = g_ui.createWidget("TibiaGuiHelp", row)
        mark:addAnchor(AnchorTop, "parent", AnchorTop)
        mark:addAnchor(side, "parent", side)
        mark:setMarginTop(math.floor((field:getHeight() - mark:getHeight()) / 2))
        if side == AnchorLeft then
            mark:setMarginLeft(margin)
        end
        return mark
    end
    row.help = addMark(AnchorLeft, FIELD_LEFT + field:getWidth() + RELATED)
    row.help:setVisible(false)
    if info then
        row.info = addMark(AnchorRight)
        row.info:setTooltip(info)
    end
    return field, row
end

-- color: "red" blocks the action, "orange" only warns; nil hides the mark
local function setHelp(row, color, text)
    row.help:setVisible(color ~= nil)
    if color then
        row.help:setImageSource("/images/icons/show-gui-help-" .. color)
        row.help:setTooltip(text)
    end
end

-- number of gold coins, up to 11 digits (RegularExpressionValidator of the QML), with the coin after the field
local function addGoldInput(action, title, style, value, info)
    local edit, row = addFieldRow(action, title, style, info)
    local coin = g_ui.createWidget("UIWidget", row)
    coin:setPhantom(true)
    coin:setSize({ width = 9, height = 9 })
    coin:setImageSource(ICON_GOLD)
    coin:addAnchor(AnchorTop, "parent", AnchorTop)
    coin:addAnchor(AnchorLeft, "parent", AnchorLeft)
    coin:setMarginTop(math.floor((edit:getHeight() - 9) / 2))
    coin:setMarginLeft(FIELD_LEFT + BID_WIDTH + RELATED)
    row.help:setMarginLeft(FIELD_LEFT + BID_WIDTH + RELATED + 9 + RELATED)
    edit.onTextChange = function(self, text, old)
        if text ~= "" and (not text:match("^%d+$") or #text > 11) then
            self:setText(old)
            return
        end
        self:setTextAlign(text ~= "" and AlignRightCenter or AlignLeftCenter)
        if action.validate then
            action.validate()
        end
    end
    edit:setText(tostring(value))
    edit:setTextAlign(AlignRightCenter)
    return edit, row
end

local function addDatePicker(action, title, info)
    local picker, row = addFieldRow(action, title, "TibiaDatePicker", info)
    picker.onDateChange = function()
        if action.validate then
            action.validate()
        end
    end
    return picker, row
end

-- the day must come after the last server save and be at most 30 days away from it.
-- ASSUMED(15.40): in30DaysServerSave is the last server save plus 30 days
local function checkDate(picker, row)
    local date, save = picker:getTimestamp(), ServerTime.lastSave()
    if date <= save then
        setHelp(row, "red", tr("Select a date in the future!"))
        return false
    elseif date > save + 30 * 86400 then
        setHelp(row, "red", tr("Please select a date within the next 30 days."))
        return false
    end
    setHelp(row, nil)
    return true
end

local function checkFilled(edit, row)
    local filled = edit:getText() ~= ""
    setHelp(row, not filled and "red" or nil, tr("Field must be completed."))
    return filled
end

-- check: whether the form can be sent; asked again at every change of a field
local function setValidation(action, check)
    action.validate = function()
        setDisabledReason(action.Confirm, not check() and tr("You need to fill in the form correctly") or nil)
    end
    action.validate()
end

-- the moment the server gets: the server save of the chosen day
local function saveOfDate(picker)
    return ServerTime.saveOf(picker:getDate())
end

local SECTION_TOP, TEXT_TOP = 3, 8

-- official start value: the own limit when it still wins, one more than the highest bid, or 0 without bids
local function startBid(entry)
    local highest = entry.bidder ~= "" and entry.highestBid or 0
    local own = entry.isBidder and entry.bidLimit or 0
    if own > highest then
        return own
    end
    return entry.bidder ~= "" and highest + 1 or 0
end

local MAX_BID = 10000000000 -- houseMaxBid

local function bankBalance()
    local player = g_game.getLocalPlayer()
    return player and player:getResourceBalance(ResourceTypes.BANK_BALANCE) or 0
end

-- the guild balance also counts for a guildhall, but the server does not send it: no warning there
local function checkBid(entry, edit, row)
    local value = tonumber(edit:getText())
    local highest = entry.bidder ~= "" and entry.highestBid or 0
    local own = entry.isBidder and entry.bidLimit or 0
    local color, text
    if not value then
        color, text = "red", tr("Field must be completed.")
    elseif not entry.static.guildhall and value > bankBalance() + own then
        color, text = "red", tr("Your account balance is too low to pay the bid and the rent for the first month.")
    elseif value > MAX_BID then
        color, text = "red", tr("Possible maximum bid: %s gold", comma_value(MAX_BID))
    elseif value > 0 and value <= highest then
        color, text = "orange", tr("Your bid limit must be higher than the current highest bid.")
    end
    setHelp(row, color, text)
    edit:setOn(color == "red")
    edit:setChecked(color == "orange")
    return color ~= "red"
end

openBid = function(entry)
    local limit, limitRow
    local action = openAction(tr("Place Your Bid"), entry, tr("Bid"), BUTTON_BROAD, function()
        local value = tonumber(limit:getText())
        if not value then
            return
        end
        confirm(tr("Confirm House Action"), tr("Do you really want to bid on the house '%s'?\nYou have set your bid limit to %s gold.\nWhen the auction ends, the winning bid plus the rent of %s gold for the first month will be debited from your bank account.",
            entry.static.name, comma_value(value), comma_value(entry.static.rent)), function()
            request(ACTION_BID, entry.id, 0, value)
            Cyclopedia.houseCloseAction()
        end)
    end)
    local rows = action.Rows
    addSection(rows, tr("Auction Information"), SECTION_TOP)
    if entry.bidder == "" then
        addText(rows, tr("There is no bid so far."))
    else
        addRow(rows, tr("Highest Bidder:"), entry.bidder)
        addRow(rows, tr("End Time:"), dateTexts(entry.bidEnd))
        addBidRow(rows, tr("Highest Bid:"), entry.highestBid, BID_WIDTH)
        if entry.isBidder then
            addBidRow(rows, tr("Your Limit:"), entry.bidLimit, BID_WIDTH)
        end
    end
    limit, limitRow = addGoldInput(action, tr("Set bid limit:"), "HouseBidField", startBid(entry),
        tr("Bids increase in steps of 1 gold. If you set a higher bid limit than the current highest bidder, you will automatically outbid the current bid by 1 gold. If you set a lower bid limit, the current highest bidder will still hold the highest bid.\nIf there is no other character who is bidding for the house, your bid will be set to 0 gold."))
    setValidation(action, function() return checkBid(entry, limit, limitRow) end)
    limit:focus()
    addText(rows, tr("When the auction ends%s, the winning bid plus the rent for the first month (%s gold) will be debited to your bank account.",
        entry.bidder ~= "" and tr(" at %s", ServerTime.format(entry.bidEnd)) or "", formatThousands(entry.static.rent)), TEXT_TOP)
end

openMoveOut = function(entry)
    local date, dateRow
    local action = openAction(tr("Select Move Date"), entry, tr("Move Out"), BUTTON_BROAD, function()
        local timestamp = saveOfDate(date)
        confirm(tr("Confirm House Action"), tr("Do you really want to move out of the house '%s'?\nClick on \"Yes\" to move out on %s.",
            entry.static.name, ServerTime.format(timestamp)), function()
                request(ACTION_MOVEOUT, entry.id, timestamp)
                Cyclopedia.houseCloseAction()
            end)
    end)
    addSection(action.Rows, tr("Move Information"), SECTION_TOP)
    addRow(action.Rows, tr("Paid until:"), dateTexts(entry.paidUntil))
    date, dateRow = addDatePicker(action, tr("Move Date:"),
        tr("You will move out at the daily server save of the selected day."))
    setValidation(action, function() return checkDate(date, dateRow) end)
    addText(action.Rows, tr("All items you have left in the house will be automatically sent to your inbox."), TEXT_TOP)
end

openCancelMoveOut = function(entry)
    local action = openAction(tr("Keep House"), entry, tr("Keep House"), BUTTON_WIDE, function()
        confirm(tr("Confirm House Action"), tr("Do you really want to keep your house '%s'?\nYou will no longer move out on %s.",
            entry.static.name, ServerTime.format(entry.moveDate)), function()
                request(ACTION_CANCEL_MOVEOUT, entry.id)
                Cyclopedia.houseCloseAction()
            end)
    end)
    addSection(action.Rows, tr("Move Information"), SECTION_TOP)
    addRow(action.Rows, tr("Paid until:"), dateTexts(entry.paidUntil))
    addRow(action.Rows, tr("Move Date:"), dateTexts(entry.moveDate))
    addText(action.Rows, tr("If you want to keep this house, click on \"%s\".", tr("Keep House")), TEXT_TOP)
end

openTransfer = function(entry)
    local date, dateRow, owner, ownerRow, price, priceRow, read, readRow
    local action = openAction(tr("Configure House Transfer"), entry, tr("Transfer"), BUTTON_BROAD, function()
        local name, value, timestamp = owner:getText(), tonumber(price:getText()), saveOfDate(date)
        if name == "" or not value then
            return
        end
        confirm(tr("Confirm House Action"), tr("Do you really want to transfer your house '%s' to %s?\nThe transfer is scheduled for %s.\nYou have set the transfer price to %s gold.\n\nThe transfer will only take place if %s accepts it!\n\nPlease take all your personal belongings out of the house before the daily server save on the day you move out. Everything that remains in the house becomes the property of the new owner after the transfer.\nThe only exception are items which have been purchased in the Store. They will be wrapped back up and sent to your inbox.",
            entry.static.name, name, ServerTime.format(timestamp), comma_value(value), name), function()
            request(ACTION_TRANSFER, entry.id, timestamp, value, name)
            Cyclopedia.houseCloseAction()
        end)
    end)
    addSection(action.Rows, tr("Transfer Information"), SECTION_TOP)
    addRow(action.Rows, tr("Paid until:"), dateTexts(entry.paidUntil))
    date, dateRow = addDatePicker(action, tr("Transfer Date:"),
        tr("The transfer takes place at the daily server save of the selected day."))
    owner, ownerRow = addFieldRow(action, tr("New Owner:"), "HouseOwnerField",
        tr("Note that the new owner has to accept the transfer."))
    owner:setWidth(date:getWidth())
    ownerRow.help:setMarginLeft(FIELD_LEFT + date:getWidth() + RELATED)
    owner:setMaxLength(29)
    owner.onTextChange = function() action.validate() end
    price, priceRow = addGoldInput(action, tr("Transfer Price:"), "HousePriceField", 0)
    if entry.static.guildhall then
        local line = g_ui.createWidget("HouseGuildhallInfo", action.Rows)
        line.help:setTooltip(tr("You are transferring a guildhall. Do not disband the guild until the other guild leader has received the guildhall. Otherwise the transfer will fail and the guildhall is put up for auction."))
        readRow = g_ui.createWidget("HouseGuildhallRead", action.Rows)
        read = readRow.check
        read.onCheckChange = function() action.validate() end
    end
    setValidation(action, function()
        -- every field shows its own mark, so all of them are checked
        local dateOk, ownerOk, priceOk = checkDate(date, dateRow), checkFilled(owner, ownerRow), checkFilled(price, priceRow)
        local readOk = not read or read:isChecked()
        if readRow then
            setHelp(readRow, not readOk and "red" or nil, tr("Field must be completed."))
        end
        return dateOk and ownerOk and priceOk and readOk
    end)
    for field, other in pairs({ [owner] = price, [price] = owner }) do
        g_keyboard.bindKeyPress("Tab", function() other:focus() end, field)
    end
    owner:focus()
    addText(action.Rows, tr("Please remember to take your personal belongings out of the house before you move out. Items remaining in the house become the property of the new owner after the transfer.\nThe only exception are items which have been purchased in the Store. They will be sent to your inbox."), TEXT_TOP)
end

-- the three screens about a transfer that is already set up show the same lines
local function addTransferInformation(action, entry)
    addSection(action.Rows, tr("Transfer Information"), SECTION_TOP)
    addRow(action.Rows, tr("Paid until:"), dateTexts(entry.paidUntil))
    addRow(action.Rows, tr("New Owner:"), entry.newOwner)
    addRow(action.Rows, tr("Transfer Date:"), dateTexts(entry.transferDate))
    addPriceRow(action.Rows, tr("Price:"), entry.transferPrice)
end

openCancelTransfer = function(entry)
    local action = openAction(tr("Cancel House Transfer"), entry, tr("Cancel Transfer"), BUTTON_WIDE, function()
        confirm(tr("Confirm House Action"), tr("Do you really want to keep your house '%s'?\nYou will no longer transfer the house to %s on %s.",
            entry.static.name, entry.newOwner, ServerTime.format(entry.transferDate)), function()
                request(ACTION_CANCEL_TRANSFER, entry.id)
                Cyclopedia.houseCloseAction()
            end)
    end)
    addTransferInformation(action, entry)
    addText(action.Rows, tr("If you want to keep this house, click on \"%s\".", tr("Cancel Transfer")), TEXT_TOP)
end

openAcceptTransfer = function(entry)
    local action = openAction(tr("Accept House Transfer"), entry, tr("Accept Transfer"), BUTTON_WIDE, function()
        confirm(tr("Confirm House Action"), tr("Do you want to accept the house transfer offered by %s for the property '%s'?\nThe transfer is scheduled for %s.\nThe transfer price was set to %s gold.\n\nMake sure to have enough gold in your bank account to pay the costs for this house transfer and the next rent.\nRemember to edit the door rights as only the guest list will be reset after the transfer!",
            entry.owner, entry.static.name, ServerTime.format(entry.transferDate), comma_value(entry.transferPrice)), function()
                request(ACTION_ACCEPT_TRANSFER, entry.id)
                Cyclopedia.houseCloseAction()
            end)
    end)
    addTransferInformation(action, entry)
    addText(action.Rows, tr("Make sure to have enough gold in your bank account to pay the costs for this house transfer and the next rent.\nRemember to edit the door rights as only the guest list will be reset after the transfer!"), TEXT_TOP)
end

openRejectTransfer = function(entry)
    local action = openAction(tr("Reject House Transfer"), entry, tr("Reject Transfer"), BUTTON_WIDE, function()
        confirm(tr("Confirm House Action"), tr("Do you really want to reject the transfer for the house '%s' offered by %s?\nYou will not get the house. %s will keep the house and can set up a new transfer anytime.",
            entry.static.name, entry.owner, entry.owner), function()
                request(ACTION_REJECT_TRANSFER, entry.id)
                Cyclopedia.houseCloseAction()
            end)
    end)
    addTransferInformation(action, entry)
    addText(action.Rows, tr("Reject the transfer if you do not want the house transferred to you."), TEXT_TOP)
end

-- window ----------------------------------------------------------------------------------------------
local function removeFooter()
    for _, widget in pairs(footer) do
        if not widget:isDestroyed() then
            widget:destroy()
        end
    end
    footer = {}
    if controllerCyclopedia.ui and not controllerCyclopedia.ui:isDestroyed() then
        controllerCyclopedia.ui.GoldBase:setVisible(true)
    end
end

function Cyclopedia.updateHouseBalance()
    local balance = footer[1]
    if balance and not balance:isDestroyed() then
        local player = g_game.getLocalPlayer()
        balance.Value:setText(comma_value(player and player:getResourceBalance(ResourceTypes.BANK_BALANCE) or 0))
    end
end

-- the Houses tab shows the bank balance and a Refresh button in the window footer
local function createFooter()
    removeFooter()
    local window = controllerCyclopedia.ui
    window.GoldBase:setVisible(false)

    local balance = g_ui.createWidget("CharmPriceBox", window)
    balance:addAnchor(AnchorBottom, "parent", AnchorBottom)
    balance:addAnchor(AnchorLeft, "parent", AnchorLeft)
    balance:setSize({ width = 130, height = 20 })
    -- both are released before being anchored the other way round
    balance.Value:breakAnchors()
    balance.Icon:breakAnchors()
    balance.Icon:addAnchor(AnchorVerticalCenter, "parent", AnchorVerticalCenter)
    balance.Icon:addAnchor(AnchorRight, "parent", AnchorRight)
    balance.Value:addAnchor(AnchorVerticalCenter, "parent", AnchorVerticalCenter)
    balance.Value:addAnchor(AnchorRight, "next", AnchorLeft)
    balance.Value:setMarginRight(2)
    balance.Icon:setMarginRight(4)
    balance.Icon:setSize({ width = 12, height = 12 })
    balance.Icon:setImageSource(ICONS .. "icon-bankaccount")

    local refresh = g_ui.createWidget("TibiaButton", window)
    refresh:addAnchor(AnchorBottom, "BackButton", AnchorBottom)
    refresh:addAnchor(AnchorRight, "BackButton", AnchorLeft)
    refresh:setMarginRight(5)
    refresh:setSize({ width = 44, height = 20 })
    refresh:setText(tr("Refresh"))
    refresh.onClick = Cyclopedia.houseRefresh

    footer = { balance, refresh }
    Cyclopedia.updateHouseBalance()
end

local function setupFilters()
    local top = UI.TopBase
    local function fill(combo, options, current, onChange)
        for _, option in ipairs(options) do
            combo:addOption(tr(option), option)
        end
        combo:setCurrentOptionByData(current, true)
        combo.onOptionChange = function(_, _, option)
            onChange(option)
        end
    end

    local towns = { OWN_HOUSES }
    for _, town in ipairs(data.towns) do
        table.insert(towns, town)
    end
    -- the house/guildhall choice only applies to the list of a town
    local function updateTypeChecks()
        local ofTown = filters.town ~= OWN_HOUSES
        top.HousesCheck:setEnabled(ofTown)
        top.GuildhallsCheck:setEnabled(ofTown)
    end
    fill(top.CityOption, towns, filters.town, function(town)
        filters.town = town
        updateTypeChecks()
        selectedId = nil
        entries = {}
        renderList()
        Cyclopedia.houseRefresh()
    end)
    fill(top.StatesOption, STATES, filters.state, function(state)
        filters.state = state
        renderList()
    end)
    fill(top.SortOption, SORTS, filters.sort, function(sort)
        filters.sort = sort
        renderList()
    end)

    local function setType(guildhalls)
        filters.guildhalls = guildhalls
        top.HousesCheck:setChecked(not guildhalls)
        top.GuildhallsCheck:setChecked(guildhalls)
        renderList()
    end
    top.HousesCheck.onClick = function() setType(false) end
    top.GuildhallsCheck.onClick = function() setType(true) end
    top.HousesCheck:setChecked(not filters.guildhalls)
    top.GuildhallsCheck:setChecked(filters.guildhalls)
    updateTypeChecks()
end

function showHouse()
    data = CyclopediaHouseData.get(g_game.getClientVersion())
    registerPackets()
    UI = g_ui.loadUI("house", contentContainer)
    UI:show()

    controllerCyclopedia.ui.CharmsBase:setVisible(false)
    controllerCyclopedia.ui.BestiaryTrackerButton:setVisible(false)
    controllerCyclopedia.ui.CharmsBase1410:setVisible(false)
    createFooter()
    setupPreviewMap()
    setupNavigation()
    UI.onDestroy = function()
        removeEvent(preview.event)
        preview.widgets = {}
        preview.plan = nil
        removeFooter()
    end

    -- opens on the houses of the character
    filters = { town = OWN_HOUSES, state = "All States", sort = "Sort by name", guildhalls = false }
    selectedId = nil
    entries = {}
    setupFilters()
    renderList()
    Cyclopedia.houseRefresh()
end
