-- Gem Atelier: the eight vessels, the revealed gems and the gem revelation.
GemAtelier = {}

GemRevealPrice = {
    [0] = 125000,  -- Lesser
    [1] = 1000000, -- Regular
    [2] = 6000000  -- Greater
}

-- Reshape rerolls one mod of a gem. Cost per mod: gold and lesser or greater fragments.
-- One click, no confirmation: 0xE7 action 2 with the gem id and the mod (0..2). The server rolls
-- the new mod and sends the wheel window again.
local ACTION_RESHAPE = 2
GemReshapeCost = {
    [0] = { gold = 125000, fragments = 1, greater = false },
    [1] = { gold = 1000000, fragments = 2, greater = false },
    [2] = { gold = 5000000, fragments = 3, greater = true }
}

local GEMS_PER_PAGE = 12 -- 3 rows of 4, as the official window
local MAX_GEMS = 600
local VESSEL_X = { 5, 59, 166, 326, 380, 539, 646, 806 }
local VESSEL_WIDTH = { 52, 105, 158 }
local SOCKET_COLUMNS = 3
local SOCKET_EMPTY_GROUP = 5

local selectedGem = nil
local selectedVessel = nil
local page = 1
local destroyBox = nil

function GemAtelier.init()
    local quality = gemAtelierWindow:getChildById('qualityBox')
    quality:addOption(tr('All Qualities'))
    quality:addOption(tr('Lesser'))
    quality:addOption(tr('Regular'))
    quality:addOption(tr('Greater'))

    local function filterChanged()
        page = 1
        GemAtelier.refresh()
    end
    quality.onOptionChange = filterChanged
    gemAtelierWindow:getChildById('searchText').onTextChange = filterChanged
    gemAtelierWindow:getChildById('lockedOnly').onCheckChange = filterChanged
    gemAtelierWindow:getChildById('leftArrow').onClick = function()
        page = page - 1
        GemAtelier.refresh()
    end
    gemAtelierWindow:getChildById('rightArrow').onClick = function()
        page = page + 1
        GemAtelier.refresh()
    end
end

function GemAtelier.show()
    selectedGem = nil
    selectedVessel = nil
    page = 1
    gemAtelierWindow:getChildById('searchText'):clearText()
    gemAtelierWindow:getChildById('lockedOnly'):setChecked(false)
    gemAtelierWindow:getChildById('qualityBox'):setCurrentIndex(1, true)
    GemAtelier.refresh()
end

function GemAtelier.terminate()
    GemAtelier.closeReshapeDialog()
    if destroyBox then
        destroyBox:destroy()
        destroyBox = nil
    end
end

function GemAtelier.getGemDataById(id)
    if type(id) ~= 'number' or id < 0 then
        return nil
    end
    for _, gem in pairs(WheelOfDestiny.atelierGems or {}) do
        if gem.gemID == id then
            return gem
        end
    end
    return nil
end

-- the highest unlocked grade of a mod applies, whatever the grades before it
function GemAtelier.getEffectiveLevel(gemData, modID, supreme)
    local upgrades = supreme and WheelOfDestiny.supremeModsUpgrade or WheelOfDestiny.basicModsUpgrade
    return upgrades[modID] or 0
end

-- each filled Gem Vessel perk grants one point of damage and healing
function GemAtelier:getDamageAndHealing()
    return GemVessels.unlockedVessels()
end

-- ---------------------------------------------------------------- helpers

local function gemName(quality)
    local info = GemVocations[WheelOfDestiny.vocationId]
    return info and info[quality].name:gsub(' %(x 0%)', '') or ''
end

local function gemItemId(quality)
    local info = GemVocations[WheelOfDestiny.vocationId]
    return info and info[quality].id or 0
end

local function gemMods(gem)
    local mods = { { id = gem.lesserBonus, supreme = false } }
    if gem.gemType >= 1 then
        table.insert(mods, { id = gem.regularBonus, supreme = false })
    end
    if gem.gemType >= 2 then
        table.insert(mods, { id = gem.supremeBonus, supreme = true })
    end
    return mods
end

local function modTier(mod)
    local upgrades = mod.supreme and WheelOfDestiny.supremeModsUpgrade or WheelOfDestiny.basicModsUpgrade
    return upgrades and upgrades[mod.id] or 0
end

local function modText(mod)
    local data = Workshop.getDataByBonus(mod.id, mod.supreme)
    if data then
        -- the highest unlocked grade of a mod always applies
        return Workshop.getBonusDescription(data, modTier(mod))
    end
    local list = mod.supreme and SupremeGemDescription or RegularGemDescription
    return list[mod.id] and list[mod.id].text or ''
end

-- Supreme mods 0..3 are drawn 30x30 in the bottom-left of their 35x35 cell, so they need their own
-- crop to sit centered like the others. Returns widget size and image-clip string.
function SupremeIconClip(id)
    if id <= 3 then
        return 30, (id * 35) .. ' 5 30 30'
    end
    return 35, (id * 35) .. ' 0 35 35'
end

-- Applies size, crop and the centering margins of a supreme icon widget. Icons 4+ carry the grade badge
-- in the art, so their circle is bottom-left of the cell and needs the nudge; 0..3 are already cropped.
function SetSupremeIcon(widget, id)
    local size, clip = SupremeIconClip(id)
    widget:setSize({ width = size, height = size })
    widget:setImageClip(clip)
    widget:setMarginLeft(size == 35 and 3 or 0)
    widget:setMarginBottom(size == 35 and 2 or 0)
end

local function drawMod(parent, mod, grey)
    local widget = g_ui.createWidget('AtelierMod', parent)
    widget:setImageClip((modTier(mod) * 50) .. ' 0 50 50')
    local icon = widget:getChildById('icon')
    icon:setImageSource('/images/game/wheel/icons-skillwheel-' .. (mod.supreme and 'suprememods' or 'basicmods'))
    if mod.supreme then
        SetSupremeIcon(icon, mod.id)
    else
        icon:setSize({ width = 30, height = 30 })
        icon:setImageClip((mod.id * 30) .. ' 0 30 30')
    end
    widget:setTooltip(modText(mod))
    if grey then
        widget:setShader(WHEEL_GREY_SHADER)
        icon:setShader(WHEEL_GREY_SHADER)
    end
    return widget
end

-- the row of mods is centered: 50 for each mod and 2 between them
local function fitMods(panel)
    local count = panel:getChildCount()
    panel:setWidth(math.max(0, count * 50 + (count - 1) * 2))
end

local function matchesSearch(gem, text)
    if text == '' then
        return true
    end
    text = text:lower()
    if gemName(gem.gemType):lower():find(text, 1, true) then
        return true
    end
    for _, mod in ipairs(gemMods(gem)) do
        if modText(mod):lower():find(text, 1, true) then
            return true
        end
    end
    return false
end

local function filteredGems()
    local widget = gemAtelierWindow
    local quality = widget:getChildById('qualityBox').currentIndex - 2
    local lockedOnly = widget:getChildById('lockedOnly'):isChecked()
    local text = widget:getChildById('searchText'):getText()
    local gems = {}
    for _, gem in ipairs(WheelOfDestiny.atelierGems or {}) do
        local matches = (quality < 0 or gem.gemType == quality) and (not lockedOnly or gem.locked == 1)
        if matches and matchesSearch(gem, text) then
            table.insert(gems, gem)
        end
    end
    return gems
end

-- the vessel a gem goes to: the selected one if it fits, else the first free one of its quality
local function targetVessel(gem)
    local unlocked = GemVessels.unlockedVessels()
    if selectedVessel and selectedVessel <= unlocked and GemVessels.QUALITY[selectedVessel] == gem.gemType then
        return selectedVessel
    end
    for index = 1, unlocked do
        if GemVessels.QUALITY[index] == gem.gemType and (WheelOfDestiny.equipedGems[index] or -1) < 0 then
            return index
        end
    end
    return nil
end

local function vesselsChanged()
    WheelOfDestiny.configureVessels()
    WheelOfDestiny.configurePassives()
    WheelOfDestiny.updateFooterButtons()
    GemAtelier.refresh()
end

-- ---------------------------------------------------------------- vessels

local function drawVessels()
    local panel = gemAtelierWindow:getChildById('vessels')
    panel:destroyChildren()
    local unlocked = GemVessels.unlockedVessels()
    for index, quality in ipairs(GemVessels.QUALITY) do
        local box = g_ui.createWidget('AtelierVessel', panel)
        box:setMarginLeft(VESSEL_X[index])
        box:setWidth(VESSEL_WIDTH[quality + 1])

        local id = WheelOfDestiny.equipedGems and WheelOfDestiny.equipedGems[index] or -1
        local gem = id >= 0 and GemAtelier.getGemDataById(id) or nil
        local group = gem and 0 or SOCKET_EMPTY_GROUP
        local socket = box:getChildById('socket')
        socket:setImageSource('/images/game/wheel/icons-skillwheel-sockets')
        socket:setImageClip(((group * SOCKET_COLUMNS + quality) * 34) .. ' 0 34 39')

        local item = box:getChildById('gem')
        item:setVisible(gem ~= nil)
        local mods = box:getChildById('mods')
        if gem then
            item:setItemId(gemItemId(quality))
            for _, mod in ipairs(gemMods(gem)) do
                drawMod(mods, mod, index > unlocked)
            end
        else
            for _ = 1, quality + 1 do
                g_ui.createWidget('AtelierModSlot', mods)
            end
        end
        fitMods(mods)

        box:getChildById('locked'):setVisible(index > unlocked)
        box:getChildById('selection'):setVisible(index == selectedVessel)
        if index > unlocked then
            box:setTooltip(tr('Fill another Gem Vessel perk in the Wheel of Destiny to unlock this vessel.'))
        else
            box:setTooltip(gem and gemName(quality) or '')
            box.onClick = function()
                selectedVessel = index
                if gem then
                    selectedGem = gem.gemID
                end
                gemAtelierWindow:getChildById('qualityBox'):setCurrentIndex(quality + 2, true)
                page = 1
                GemAtelier.refresh()
            end
        end
    end
end

-- ---------------------------------------------------------------- selected gem

local function playerGold()
    local player = g_game.getLocalPlayer()
    return player:getResourceBalance(ResourceTypes.BANK_BALANCE) + player:getResourceBalance(ResourceTypes.GOLD_EQUIPPED)
end

local function shortGold(value)
    if value >= 1000000 then
        return (value / 1000000) .. ' kk'
    end
    return (value / 1000) .. 'k'
end

-- Reshape dialog (official 15.40: "Current Mod" / "New Mod", "Keep" / "Replace").
-- ASSUMED(15.40): action 2 asks for the new mod (the server charges and answers with 0xC5 type 1, the gem as it
-- would become); "Replace" sends action 5 (same gem and slot) and "Keep" sends nothing. Names in the client.exe:
-- attemptReshapeGem, temporaryReshapedGem, chooseNewMod, cancelReshape. No packet capture of this flow yet.
local ACTION_CONFIRM_RESHAPE = 5
local reshapeDialog = nil
local pendingReshape = nil

local reshapeShineEvent = nil

-- Light running along the golden frame of the Replace button, as seen in the official client.
-- ASSUMED(15.40): no asset or QML for it was found in client.exe (TibiaRectangleHighlight is a static BorderImage),
-- so length, speed and colour are an approximation from the user's description and the official print (where the
-- left and top edges of the frame are almost white). The frame itself is the official rectangle-highlight.png.
local LIGHT_LENGTH = 48 -- px of the frame lit at a time
local LIGHT_LAP_MS = 2000 -- one full turn
local LIGHT_STEP_MS = 30
local LIGHT_PEAK = 0.9 -- opacity in the middle of the stretch; it fades linearly to 0 at both ends

local function stopReshapeShine()
    if reshapeShineEvent then
        removeEvent(reshapeShineEvent)
        reshapeShineEvent = nil
    end
end

local function startReshapeShine(dialog)
    stopReshapeShine()
    local button = dialog:getChildById('replace')
    -- the golden frame (TibiaRectangleHighlight) is 1 px outside the button
    local w, h = button:getWidth() + 2, button:getHeight() + 2
    local perimeter = 2 * (w + h) - 4
    -- pixel of the frame at a distance p along it, clockwise from the top left corner
    local function pixelAt(p)
        p = p % perimeter
        if p < w then return p, 0 end
        p = p - w
        if p < h - 1 then return w - 1, p + 1 end
        p = p - (h - 1)
        if p < w - 1 then return w - 2 - p, h - 1 end
        p = p - (w - 1)
        return 0, h - 2 - p
    end
    -- one white pixel per px of the stretch, each with its own opacity: a linear gradient with the peak in the middle
    local dots = {}
    local half = (LIGHT_LENGTH - 1) / 2
    for i = 1, LIGHT_LENGTH do
        local dot = g_ui.createWidget('UIWidget', dialog)
        dot:setSize({ width = 1, height = 1 })
        dot:setBackgroundColor('#ffffff')
        dot:setOpacity(LIGHT_PEAK * (1 - math.abs(i - 1 - half) / (half + 1)))
        dot:setPhantom(true)
        dot:addAnchor(AnchorTop, 'replace', AnchorTop)
        dot:addAnchor(AnchorLeft, 'replace', AnchorLeft)
        dots[i] = dot
    end
    local started = g_clock.millis()
    local function step()
        reshapeShineEvent = nil
        if dialog:isDestroyed() then
            return
        end
        local head = math.floor(((g_clock.millis() - started) % LIGHT_LAP_MS) / LIGHT_LAP_MS * perimeter)
        for i, dot in ipairs(dots) do
            local x, y = pixelAt(head - (i - 1))
            dot:setMarginLeft(x - 1)
            dot:setMarginTop(y - 1)
        end
        reshapeShineEvent = scheduleEvent(step, LIGHT_STEP_MS)
    end
    step()
end

-- restoreWheel: bring the wheel window back (Keep / Replace); false when the wheel itself is closing
local function closeReshapeDialog(restoreWheel)
    stopReshapeShine()
    local wasOpen = reshapeDialog ~= nil
    if reshapeDialog then
        reshapeDialog:destroy()
        reshapeDialog = nil
    end
    pendingReshape = nil
    if wasOpen and restoreWheel then
        wheelWindow:show(true)
        wheelWindow:focus()
    end
end

local function showReshapeDialog(request, newMod)
    closeReshapeDialog()
    pendingReshape = request

    -- the dialog takes the place of the wheel window (windows never overlap), as the
    -- "unsaved changes" box of wheel.lua does
    wheelWindow:hide()

    reshapeDialog = g_ui.createWidget('ReshapeDialog', rootWidget)
    local function fill(id, title, mod)
        local card = reshapeDialog:getChildById(id)
        card:getChildById('title'):setText(title)
        drawMod(card:getChildById('holder'), mod, false)
        card:getChildById('text'):setText(modText(mod))
    end
    fill('current', tr('Current Mod'), request.mod)
    fill('new', tr('New Mod'), newMod)

    local function keep()
        closeReshapeDialog(true)
    end
    local function replace()
        g_game.gemAction(ACTION_CONFIRM_RESHAPE, request.gemID, request.slot)
        closeReshapeDialog(true)
    end
    reshapeDialog:getChildById('keep').onClick = keep
    reshapeDialog:getChildById('replace').onClick = replace
    reshapeDialog.onEscape = keep
    reshapeDialog.onEnter = replace
    startReshapeShine(reshapeDialog)
    reshapeDialog:raise()
    reshapeDialog:focus()
end

-- 0xC5 type 1: quality and mods of the gem after the Reshape that was asked for
function GemAtelier.onReshapeOffer(quality, mods)
    local request = pendingReshape
    if not request or reshapeDialog then
        return
    end
    local id = mods and mods[request.slot + 1]
    if not id then
        pendingReshape = nil
        return
    end
    showReshapeDialog(request, { id = id, supreme = request.mod.supreme })
end

function GemAtelier.closeReshapeDialog()
    closeReshapeDialog(false)
end

function GemAtelier.isReshapeOpen()
    return reshapeDialog ~= nil
end

-- height of the mod list of the Modify Gem panel (gemMenu.otui, 6 px under the button)
local LIST_HEIGHT = 301

local function drawModEntry(list, gem, slot, mod)
    local entry = g_ui.createWidget('AtelierModEntry', list)
    local text = modText(mod)
    local label = entry:getChildById('text')
    label:setTooltip(text)
    -- two lines fit the 29 px of the style; a mod whose text wraps into more lines gets a taller label and
    -- the rest of the entry moves down (the free strip under the costs absorbs the third line)
    local width = (list:getWidth() > 0 and list:getWidth() or 138) + 6 -- the label overhangs the list by 3 px a side
    local lines = 0
    label:setTextWrap(false)
    for part in (text .. '\n'):gmatch('(.-)\n') do
        label:setText(part)
        lines = lines + math.max(1, math.ceil(label:getTextSize().width / width))
    end
    label:setTextWrap(true)
    label:setText(text)
    if lines > 2 then
        local extra = (lines - 2) * 13
        label:setHeight(29 + extra)
        for _, id in ipairs({ 'holder', 'reshape', 'gold' }) do
            local child = entry:getChildById(id)
            child:setMarginTop(child:getMarginTop() + extra)
        end
        entry:setHeight(95 + extra)
    end
    entry.minHeight = label:getHeight() + 53 -- text, 3 px and the 50 px gem
    drawMod(entry:getChildById('holder'), mod, false)

    local cost = GemReshapeCost[slot]
    local gold = playerGold()
    local fragments = g_game.getLocalPlayer():getResourceBalance(cost.greater and ResourceTypes.GREATER_FRAGMENT or
        ResourceTypes.LESSER_FRAGMENT)
    local goldValue = entry:getChildById('gold'):getChildById('value')
    goldValue:setText(shortGold(cost.gold))
    goldValue:setColor(gold >= cost.gold and '#c0c0c0' or '#d33c3c')
    entry:getChildById('gold'):setTooltip(comma_value(cost.gold))

    local fragment = entry:getChildById('fragment')
    fragment:getChildById('icon'):setImageSource('/images/game/wheel/icon-fragments-' ..
        (cost.greater and 'greater' or 'lesser'))
    local fragmentValue = fragment:getChildById('value')
    fragmentValue:setText(cost.fragments)
    fragmentValue:setColor(fragments >= cost.fragments and '#c0c0c0' or '#d33c3c')

    local reasons = {}
    if gold < cost.gold then
        table.insert(reasons, tr('You need at least %s gold to reshape gems at this position.', comma_value(cost.gold)))
    end
    if fragments < cost.fragments then
        table.insert(reasons, tr('You need at least %s %s fragments to reshape gems at this position.', cost.fragments,
            cost.greater and tr('greater') or tr('lesser')))
    end
    if WheelOfDestiny.changeState ~= 1 then
        table.insert(reasons, tr(GemStaticTooltips[4]))
    end
    if gem.locked == 1 then
        table.insert(reasons, tr('Before you can reshape the gem, you must unlock it.'))
    end

    local button = entry:getChildById('reshape')
    button:setEnabled(#reasons == 0)
    button:setTooltip(#reasons > 0 and table.concat(reasons, '\n') or
        tr("Reshaping a gem's mods lets you randomly re-roll each mod of the gem."))
    button.onClick = function()
        pendingReshape = { gemID = gem.gemID, slot = slot, mod = { id = mod.id, supreme = mod.supreme } }
        g_game.gemAction(ACTION_RESHAPE, gem.gemID, slot)
    end
end

local function drawModify()
    local panel = gemAtelierWindow:getChildById('modify')
    local gem = selectedGem and GemAtelier.getGemDataById(selectedGem) or nil
    local place = panel:getChildById('place')
    local dismantle = panel:getChildById('dismantle')
    local list = panel:getChildById('modList')
    list:destroyChildren()

    local vessel = gem and GemVessels.vesselOfGem(gem.gemID) or nil
    local target = gem and not vessel and targetVessel(gem) or nil
    local canChange = WheelOfDestiny.changeState == 1
    place:setText(vessel and tr('Remove from Vessel') or tr('Place in Vessel'))
    place:setEnabled(canChange and (vessel ~= nil or target ~= nil))
    dismantle:setVisible(true)
    dismantle:setEnabled(canChange and gem ~= nil and gem.locked ~= 1 and vessel == nil)
    if gem and not vessel and not target then
        place:setTooltip(tr('There is no free unlocked vessel for this gem.'))
    else
        place:setTooltip('')
    end
    if not gem then
        dismantle:setTooltip('')
    elseif gem.locked == 1 then
        dismantle:setTooltip(tr('Before you can dismantle the gem, you must unlock it.'))
    elseif vessel then
        dismantle:setTooltip(tr('The gem must be removed from its Vessel before it can be dismantled.'))
    elseif not canChange then
        dismantle:setTooltip(tr('You must be inside a protection zone to dismantle gems.'))
    else
        dismantle:setTooltip('')
    end

    place.onClick = function()
        if vessel then
            WheelOfDestiny.equipedGems[vessel] = -1
        elseif target then
            WheelOfDestiny.equipedGems[target] = gem.gemID
            selectedVessel = target
        end
        vesselsChanged()
    end

    dismantle.onClick = function()
        if destroyBox then
            return
        end
        local close = function()
            destroyBox:destroy()
            destroyBox = nil
        end
        local yes = function()
            g_game.gemAction(0, gem.gemID, 0)
            selectedGem = nil
            close()
        end
        destroyBox = displayGeneralBox(tr('Dismantle Gem'), tr('Are you sure you want to dismantle this gem?'),
            { { text = tr('Yes'), callback = yes }, { text = tr('No'), callback = close } }, yes, close)
    end

    if gem then
        for index, mod in ipairs(gemMods(gem)) do
            drawModEntry(list, gem, index - 1, mod)
        end
        -- long mod texts: the entries give up their free strip so the last one stays inside the panel
        local total = 0
        for _, entry in ipairs(list:getChildren()) do
            total = total + entry:getHeight()
        end
        local over = total - LIST_HEIGHT
        for _, entry in ipairs(list:getChildren()) do
            local cut = math.max(0, math.min(over, entry:getHeight() - entry.minHeight))
            entry:setHeight(entry:getHeight() - cut)
            over = over - cut
        end
    end
end

-- ---------------------------------------------------------------- revealed gems

local function drawGems()
    local gems = filteredGems()
    local pages = math.max(1, math.ceil(#gems / GEMS_PER_PAGE))
    page = math.max(1, math.min(page, pages))

    gemAtelierWindow:getChildById('pagesLabel'):setText(tr('Page %s / %s (%s Gems)', page, pages, #gems))
    gemAtelierWindow:getChildById('leftArrow'):setEnabled(page > 1)
    gemAtelierWindow:getChildById('rightArrow'):setEnabled(page < pages)

    local list = gemAtelierWindow:getChildById('gems'):getChildById('list')
    list:destroyChildren()
    for i = (page - 1) * GEMS_PER_PAGE + 1, math.min(page * GEMS_PER_PAGE, #gems) do
        local gem = gems[i]
        local card = g_ui.createWidget('AtelierCard', list)
        local locker = card:getChildById('locker')
        locker:setChecked(gem.locked == 1)
        locker.onClick = function()
            g_game.gemAction(3, gem.gemID, 0)
        end
        card:getChildById('gem'):setItemId(gemItemId(gem.gemType))
        card:getChildById('gem'):setTooltip(gemName(gem.gemType))
        card:getChildById('socketed'):setVisible(GemVessels.vesselOfGem(gem.gemID) ~= nil)
        for _, mod in ipairs(gemMods(gem)) do
            drawMod(card:getChildById('mods'), mod, false)
        end
        fitMods(card:getChildById('mods'))
        card:getChildById('selection'):setVisible(gem.gemID == selectedGem)
        card.onClick = function()
            selectedGem = gem.gemID
            GemAtelier.refresh()
        end
        for _, child in ipairs(card:getChildById('mods'):getChildren()) do
            child.onClick = card.onClick
        end
    end
end

-- ---------------------------------------------------------------- gem revelation

-- "Name (x N)" as the official client writes it: the count never leaves the last word of the name
-- (non-breaking spaces there), so a long text breaks at a space of the name.
local REVEAL_NAME_WIDTH = 138
local function setRevealName(label, name, count)
    local suffix = string.format(' (x %d)', count)
    label:setText(name .. suffix)
    if label:getTextSize().width <= REVEAL_NAME_WIDTH then
        return
    end
    local best = nil
    for pos in name:gmatch('()%s') do
        label:setText(name:sub(pos + 1) .. suffix)
        local secondFits = label:getTextSize().width <= REVEAL_NAME_WIDTH
        label:setText(name:sub(1, pos - 1))
        if secondFits and label:getTextSize().width <= REVEAL_NAME_WIDTH then
            best = pos
        end
    end
    if best then
        label:setText(name:sub(1, best - 1) .. '\n' .. name:sub(best + 1) .. suffix)
    else
        label:setText(name .. suffix)
    end
end

local function drawRevelation()
    local panel = gemAtelierWindow:getChildById('revelation')
    local player = g_game.getLocalPlayer()
    local gold = player:getResourceBalance(ResourceTypes.BANK_BALANCE) + player:getResourceBalance(ResourceTypes.GOLD_EQUIPPED)
    local owned = {
        [0] = player:getResourceBalance(ResourceTypes.LESSER_GEMS),
        [1] = player:getResourceBalance(ResourceTypes.REGULAR_GEMS),
        [2] = player:getResourceBalance(ResourceTypes.GREATER_GEMS)
    }

    for quality = 0, 2 do
        local row = panel:getChildById('reveal' .. quality)
        row:getChildById('item'):setItemId(gemItemId(quality))
        setRevealName(row:getChildById('name'), gemName(quality), owned[quality])

        local price = GemRevealPrice[quality]
        local cost = row:getChildById('cost')
        cost:setText(comma_value(price / 1000) .. ' k')
        cost:setTooLowBalance(gold < price)
        cost:setTooltip(comma_value(price))

        local reasons = {}
        if gold < price then
            table.insert(reasons, tr(GemStaticTooltips[0], comma_value(price)))
        end
        if owned[quality] < 1 then
            table.insert(reasons, tr(GemStaticTooltips[1]))
        end
        if WheelOfDestiny.changeState ~= 1 then
            table.insert(reasons, GemStaticTooltips[2])
        end
        if #(WheelOfDestiny.atelierGems or {}) >= MAX_GEMS then
            table.insert(reasons, GemStaticTooltips[3])
        end

        local button = row:getChildById('button')
        button:setEnabled(#reasons == 0)
        button:setTooltip(table.concat(reasons, '\n'))
        button.onClick = function()
            g_game.gemAction(1, quality, 0)
        end
    end
end

function GemAtelier.refresh()
    if not gemAtelierWindow or not GemVocations[WheelOfDestiny.vocationId] then
        return
    end
    if selectedGem and not GemAtelier.getGemDataById(selectedGem) then
        selectedGem = nil
    end
    drawVessels()
    drawGems()
    drawModify()
    drawRevelation()
end
