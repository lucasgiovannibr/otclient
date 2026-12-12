-- /*=============================================
-- =            Spells html Windows             =
-- =============================================*/
local function string_empty(str)
    return #str == 0
end

function ActionBarController:onSearchTextChange(event)
    for _, child in pairs(ActionBarController:findWidget("#spellList"):getChildren()) do
        local name = child:getText():lower()
        if name:find(event.value:lower()) or event.value == '' or #event.value < 3 then
            child:setVisible(true)
        else
            child:setVisible(false)
        end
    end
end

function ActionBarController:onClearSearchText()
    local search = ActionBarController:findWidget("#searchText")
    search:setText('')
end

-- `custom` (optional) assigns to something that is not an action button:
-- { words, parameter, onAccept(words, parameter), onClose() }
function assignSpell(button, multiSlotIndex, custom)
    if not custom and button:getParent():getParent().locked then
        alert('Action bar is locked')
        return
    end
    if ActionBarController.ui then
        ActionBarController:unloadHtml()
    end
    ActionBarController:loadHtml('html/spells.html')
    local ui = ActionBarController.ui
    ui:show()
    ui:raise()
    ui:focus()
    if custom then
        ui:setTitle(tr('Assign Spell'))
        connect(ui, { onDestroy = function() addEvent(custom.onClose) end })
    else
        local titleSuffix = multiSlotIndex and (" (" .. tr('Slot') .. " " .. multiSlotIndex .. ")") or ""
        ui:setTitle(tr('Assign Spell to Action Button') .. " " .. button:getId() .. titleSuffix)
    end
    ui:setColor('#909090') -- title colour of the reference; setTitle forces its own

    -- the HTML has fixed English text: translate it here
    ActionBarController:findWidget("#preview"):setText(tr('No spell selected'))
    ActionBarController:findWidget("#searchText"):mergeStyle({ ['placeholder'] = tr('Type to search') })
    ActionBarController:findWidget("#learnt"):setText(tr('Only show learnt spells'))
    ActionBarController:findWidget("#paramLabel"):setText(tr('Parameter:'))
    ActionBarController:findWidget("#aimLabel"):setText(tr('Target Options:'))
    ActionBarController:findWidget("#buttonClose"):setText(tr('Cancel'))
    ActionBarController:findWidget("#buttonApply"):setText(tr('Apply'))
    ActionBarController:findWidget("#buttonOk"):setText(tr('Ok'))

    local spellList = ActionBarController:findWidget("#spellList")
    local previewWidget = ActionBarController:findWidget("#preview")
    local imageWidget = ActionBarController:findWidget("#image")
    local paramLabel = ActionBarController:findWidget("#paramLabel")
    local paramText = ActionBarController:findWidget("#paramText")
    local learntBox = ActionBarController:findWidget("#learnt")
    -- 15.40 Target Options: how the spell is aimed (see game_spellaim); saved with the button
    local aimLabel = ActionBarController:findWidget("#aimLabel")
    local aimOptions = ActionBarController:findWidget("#aimOptions")
    local aimGroup
    -- outside the game there is no character to filter by
    local localPlayer = g_game.getLocalPlayer()
    local playerVocation = localPlayer and translateVocation(localPlayer:getVocation()) or 0
    local playerLevel = localPlayer and localPlayer:getLevel() or 0
    local spells = modules.gamelib.SpellInfo['Default']
    local defaultIconsFolder = SpelllistSettings['Default'].iconFile
    local radio

    local preselectSpellData, preselectCastParam, preselectAimOption = nil, nil, nil
    if custom then
        if custom.words then
            preselectSpellData = Spells.getSpellDataByParamWords(custom.words:lower())
            preselectCastParam = custom.parameter
        end
    elseif multiSlotIndex and button.cache and button.cache.multiActions then
        local slot = button.cache.multiActions[multiSlotIndex]
        if slot and slot["chatText"] then
            local spellData, param = Spells.getSpellDataByParamWords(slot["chatText"]:lower())
            if spellData then
                preselectSpellData = spellData
                preselectAimOption = slot["aimOption"]
                if param then
                    preselectCastParam = param:gsub('"', '')
                end
            end
        end
    elseif button.cache.spellData and not button.cache.isRuneSpell then
        preselectSpellData = button.cache.spellData
        preselectCastParam = button.cache.castParam
        preselectAimOption = button.cache.aimOption
    end

    -- Target Options of the selected spell: radios for the spells that can be aimed, "None" for the others.
    -- The saved option only applies to the spell that was saved on the button.
    local function showAimOptions(selected)
        if aimGroup then
            aimGroup:destroy()
            aimGroup = nil
        end
        aimOptions:destroyChildren()
        local words = selected:getText():match("\n(.*)")
        local options = (not custom and words) and modules.game_spellaim.getAimOptions(words) or nil
        aimLabel:setColor(options and '#c0c0c0' or '#707070')
        if not options then
            local none = g_ui.createWidget('Label', aimOptions)
            none:setText(tr('None'))
            none:setFont('Verdana Bold-11px')
            none:setColor('#707070')
            none:setHeight(18)
            return
        end

        local wanted = modules.game_spellaim.getDefaultAimOption(words)
        if preselectSpellData and selected:getId() == tostring(preselectSpellData.id) and preselectAimOption and
            modules.game_spellaim.isValidAimOption(words, preselectAimOption) then
            wanted = preselectAimOption
        end
        aimGroup = UIRadioGroup.create()
        for _, option in ipairs(options) do
            local widget = g_ui.createWidget('CheckBoxCircle', aimOptions)
            widget:setText(tr(option.text))
            widget:setFont('Verdana Bold-11px')
            widget:setColor('#c0c0c0')
            widget:setWidth(300)
            widget:setHeight(18)
            widget.aimValue = option.value
            aimGroup:addWidget(widget)
            if option.value == wanted then
                aimGroup:selectWidget(widget)
            end
        end
        if not aimGroup:getSelectedWidget() then
            aimGroup:selectWidget(aimOptions:getFirstChild())
        end
    end

    local function showSelected(selected)
        showAimOptions(selected)
        previewWidget:setText(selected:getText())
        imageWidget:setImageSource(selected.source)
        imageWidget:setImageClip(selected.clip)
        paramLabel:setOn(selected.param)
        paramLabel:setColor(selected.param and '#c0c0c0' or '#707070')
        paramText:setEnabled(selected.param)
        paramText:clearText()
        paramText:mergeStyle({ ['placeholder'] = selected.param and '""name""' or '' })
        if selected:getText():lower():find("levitate") then
            paramText:setText("up|down")
        end
    end

    -- "learnt" lists what the character can already cast: vocation and level
    local function populate(onlyLearnt)
        spellList:destroyChildren()
        radio = UIRadioGroup.create()
        for spellName, spellData in pairs(spells) do
            local usable = playerVocation == 0 or (table.contains(spellData.vocations, playerVocation) and
                               (not spellData.level or playerLevel >= spellData.level))
            if not onlyLearnt or usable then
                local widget = g_ui.createWidget('SpellPreview', spellList)
                radio:addWidget(widget)
                widget:setId(spellData.id)
                widget:setText(spellName .. "\n" .. spellData.words)
                widget.voc = spellData.vocations
                widget.param = spellData.parameter
                widget.source = defaultIconsFolder
                widget.clip = Spells.getImageClip(spellData.clientId)
                widget.image:setImageSource(widget.source)
                widget.image:setImageClip(widget.clip)
                if spellData.level then
                    widget.levelLabel:setVisible(true)
                    widget.levelLabel:setText(string.format("Level: %d", spellData.level))
                    widget.image.gray:setVisible(playerVocation ~= 0 and playerLevel < spellData.level)
                end
                local primaryGroup = Spells.getPrimaryGroup(spellData)
                if primaryGroup ~= -1 then
                    local offSet = (primaryGroup == 2 and 20) or (primaryGroup == 3 and 40) or 0
                    widget.imageGroup:setImageClip(offSet .. " 0 20 20")
                    widget.imageGroup:setVisible(true)
                end
            end
        end

        local widgets = spellList:getChildren()
        table.sort(widgets, function(a, b)
            return a:getText() < b:getText()
        end)
        for i, widget in ipairs(widgets) do
            spellList:moveChildToIndex(widget, i)
        end

        radio.onSelectionChange = function(_, selected)
            if selected then
                showSelected(selected)
            end
        end

        for _, widget in ipairs(widgets) do
            if preselectSpellData and widget:getId() == tostring(preselectSpellData.id) then
                radio:selectWidget(widget)
                spellList:ensureChildVisible(widget)
                if preselectSpellData.parameter and preselectCastParam then
                    paramText:setText(preselectCastParam)
                    paramText:setCursorPos(#preselectCastParam)
                end
                return
            end
        end
        if widgets[1] then
            radio:selectWidget(widgets[1])
        end
    end

    learntBox:setChecked(true)
    learntBox.onCheckChange = function(_, checked)
        populate(checked)
        -- the rebuilt list keeps what is typed in the search field
        local search = ActionBarController:findWidget("#searchText")
        ActionBarController:onSearchTextChange({ value = search:getText() })
    end
    populate(true)

    local function cancelFunc()
        ActionBarController:unloadHtml()
    end

    local function okFunc(destroy)
        local selected = radio:getSelectedWidget()
        if not selected then
            cancelFunc()
            return
        end

        local param = string.match(selected:getText(), "\n(.*)")
        local paramValue = paramText:getText()
        local check = param .. " " .. paramValue
        if check:find("utevo res ina") then
            param = "utevo res ina"
            paramValue = paramValue:gsub("ina ", "")
        end
        if paramValue:lower():find("up|down") then
            paramValue = ""
        end

        if custom then
            custom.onAccept(param, (paramValue:gsub('"', '')))
        else
            if not string_empty(paramValue) then
                param = param .. ' "' .. paramValue:gsub('"', '') .. '"'
            end
            local aimSelected = aimGroup and aimGroup:getSelectedWidget()
            local aimOption = aimSelected and aimSelected.aimValue or nil
            local barID, buttonID = string.match(button:getId(), "(.*)%.(.*)")
            if multiSlotIndex then
                if not button.cache.multiActions then button.cache.multiActions = {{}, {}, {}} end
                button.cache.multiActions[multiSlotIndex] = {chatText = param, sendAutomatically = true, aimOption = aimOption}
                ApiJson.createOrUpdateMultiText(tonumber(barID), tonumber(buttonID), multiSlotIndex, param, true, aimOption)
                if updateMultiButtonState then updateMultiButtonState(button) end
                if assignMultiAction then assignMultiAction(button, true) end
            else
                ApiJson.createOrUpdateText(tonumber(barID), tonumber(buttonID), param, true, aimOption)
                updateButton(button)
            end
        end

        if destroy then
            ActionBarController:unloadHtml()
        end
    end
    ActionBarController:findWidget("#buttonOk").onClick = function()
        okFunc(true)
    end
    ActionBarController:findWidget("#buttonApply").onClick = function()
        okFunc(false)
    end
    ActionBarController:findWidget("#buttonClose").onClick = cancelFunc
    ui.onEnter = function()
        okFunc(true)
    end
    ui.onEscape = cancelFunc
end
-- /*=============================================
-- =            SetText html Windows             =
-- =============================================*/
-- `custom` (optional): { text, sendAutomatically, onAccept(text, sendAutomatically), onClose() }
function assignText(button, multiSlotIndex, custom)
    if not custom and button:getParent():getParent().locked then
        alert('Action bar is locked')
        return
    end
    if ActionBarController.ui then
        ActionBarController:unloadHtml()
    end
    ActionBarController:loadHtml('html/text.html')
    local ui = ActionBarController.ui
    ActionBarController:scheduleEvent(function()
        ui:centerIn('parent')
    end, 1, "lazyHtml")
    ui:show()
    ui:raise()
    ui:focus()
    if custom then
        ui:setTitle(tr('Assign Text'))
        connect(ui, { onDestroy = function() addEvent(custom.onClose) end })
    else
        local titleSuffix = multiSlotIndex and (" (Slot " .. multiSlotIndex .. ")") or ""
        ui:setTitle("Assign Text" .. titleSuffix)
    end
    ui:setColor('#909090') -- title colour of the reference; setTitle forces its own
    local textWidget = ui:recursiveGetChildById("text")
    local tickWidget = ui:recursiveGetChildById("tick")
    local buttonOk = ui:recursiveGetChildById("buttonOk")
    local buttonApply = ui:recursiveGetChildById("buttonApply")
    local param = ''
    local sendAuto = false
    if custom then
        param = custom.text or ''
        sendAuto = custom.sendAutomatically
    elseif multiSlotIndex and button.cache and button.cache.multiActions then
        local slot = button.cache.multiActions[multiSlotIndex]
        if slot and slot["chatText"] then
            param = slot["chatText"]
            sendAuto = slot["sendAutomatically"] or false
        end
    else
        param = button.cache.param or ''
        sendAuto = button.cache.sendAutomatic or false
    end
    textWidget:setText(param)
    textWidget:setCursorPos(#param)
    textWidget.onTextChange = function(_, text)
        buttonOk:setEnabled(#text > 0)
        buttonApply:setEnabled(#text > 0)
    end
    textWidget:focus()
    local hasText = #param > 0
    -- a new text is sent automatically by default
    tickWidget:setChecked(not hasText or sendAuto or false)
    buttonOk:setEnabled(hasText)
    buttonApply:setEnabled(hasText)
    local function saveText(closeAfter)
        local autoSay = tickWidget:isChecked()
        local text = textWidget:getText()
        local formattedText = Spells.getSpellFormatedName(text)
        if custom then
            if text == '' then
                return
            end
            custom.onAccept(text, autoSay)
            if closeAfter then
                ActionBarController:unloadHtml()
            end
            return
        end
        local barID, buttonID = string.match(button:getId(), "(.*)%.(.*)")
        if multiSlotIndex then
            if not button.cache.multiActions then button.cache.multiActions = {{}, {}, {}} end
            button.cache.multiActions[multiSlotIndex] = {chatText = formattedText, sendAutomatically = autoSay}
            ApiJson.createOrUpdateMultiText(tonumber(barID), tonumber(buttonID), multiSlotIndex, formattedText, autoSay)
            if updateMultiButtonState then updateMultiButtonState(button) end
            if assignMultiAction then assignMultiAction(button, true) end
        else
            ApiJson.createOrUpdateText(tonumber(barID), tonumber(buttonID), formattedText, autoSay)
            updateButton(button)
        end
        if closeAfter then
            ActionBarController:unloadHtml()
        end
    end
    buttonOk.onClick = function()
        saveText(true)
    end
    buttonApply.onClick = function()
        saveText(false)
    end
    local function cancelFunc()
        ActionBarController:unloadHtml()
    end
    ui:recursiveGetChildById("buttonClose").onClick = cancelFunc
    ui.onEnter = function()
        if buttonOk:isEnabled() then
            saveText(true)
        end
    end
    ui.onEscape = cancelFunc
end

-- /*=============================================
-- =            SetObject html Windows             =
-- =============================================*/
local function canEquipItem(item)
    if item:isContainer() then
        return false
    end
    if item:getClothSlot() == 0 and (item:getClassification() > 0 or item:isAmmo()) then
        return true
    end

    if item:getClothSlot() > 0 or (item:getClothSlot() == 0 and item:hasWearout()) then
        return true
    end
    return false
end

function assignItem(button, itemId, itemTier, dragEvent, multiSlotIndex)
    if not isLoaded then
        return true
    end
    if not button.item then
        local parent = button:getParent()
        local id = button:getId()
        updateButton(button)
        button = parent:getChildById(id)
        if not button or not button.item then
            return
        end
    end
    local item = button.item:getItem()
    local actionbar = button:getParent():getParent()
    if dragEvent and actionbar.locked or actionbar.locked then
        updateButton(button)
        return
    end
    if dragEvent and not multiSlotIndex then
        updateButton(button)
        return
    end
    if ActionBarController.ui then
        ActionBarController:unloadHtml()
    end
    ActionBarController:loadHtml('html/object.html')
    local ui = ActionBarController.ui
    ActionBarController:scheduleEvent(function()
        ui:centerIn('parent')
    end, 1, "lazyHtml")
    ui:show()
    ui:raise()
    ui:focus()
    local titleSuffix = multiSlotIndex and (" (Slot " .. multiSlotIndex .. ")") or ""
    ui:setTitle("Assign Object" .. titleSuffix)
    ui:setColor('#909090') -- title colour of the reference; setTitle forces its own
    local itemWidget = ui:recursiveGetChildById("item")
    local selectButton = ui:recursiveGetChildById("buttonSelect")
    local checkbox1 = ui:recursiveGetChildById("UseOnYourself")
    local checkbox2 = ui:recursiveGetChildById("UseOnTarget")
    local checkbox3 = ui:recursiveGetChildById("UseAtCursorPosition")
    local checkbox4 = ui:recursiveGetChildById("SelectUseTarget")
    local checkbox5 = ui:recursiveGetChildById("Equip")
    local checkbox6 = ui:recursiveGetChildById("Use")
    local buttonOk = ui:recursiveGetChildById("buttonOk")
    local buttonApply = ui:recursiveGetChildById("buttonApply")
    local buttonClose = ui:recursiveGetChildById("buttonClose")
    if selectButton then
        selectButton.onClick = function()
            ActionBarController:unloadHtml()
            assignItemEvent(button, multiSlotIndex)
        end
    end
    local preselectActionType = nil
    local preselectItemId = nil
    if multiSlotIndex and button.cache and button.cache.multiActions then
        local slot = button.cache.multiActions[multiSlotIndex]
        if slot and slot["useObject"] then
            preselectItemId = slot["useObject"]
            preselectActionType = slot["useType"]
        end
    end
    local fromSelect
    if multiSlotIndex then
        fromSelect = preselectItemId and preselectItemId ~= itemId or false
    else
        fromSelect = button.item:getItemId() > 0 and button.item:getItemId() ~= itemId
    end
    itemWidget:setItemId(itemId)
    if not item or item:getId() == 0 then
        item = itemWidget:getItem()
    end
    if item:getClassification() == 0 then
        itemTier = 0
    end
    if itemWidget:getItem() then
        ItemsDatabase.setTier(itemWidget, itemTier, false)
    end
    local checkboxWidgets = {{
        widget = checkbox1,
        useType = "UseOnYourself"
    }, {
        widget = checkbox2,
        useType = "UseOnTarget"
    }, {
        widget = checkbox3,
        useType = "UseAtCursorPosition"
    }, {
        widget = checkbox4,
        useType = "SelectUseTarget"
    }, {
        widget = checkbox5,
        useType = "Equip"
    }, {
        widget = checkbox6,
        useType = "Use"
    }}

    local activeActionType = multiSlotIndex and preselectActionType or button.cache.actionType
    local selectedCheckbox = nil
    for _, cbData in ipairs(checkboxWidgets) do
        if cbData.widget then
            cbData.widget:setEnabled(false)
            cbData.widget:setChecked(false)
        end
    end

    -- UseTypes: UseOnYourself=1, UseOnTarget=2, SelectUseTarget=3, UseAtCursorPosition=9
    if item:isMultiUse() then
        for _, cbData in ipairs(checkboxWidgets) do
            local useTypeIndex = UseTypes[cbData.useType]
            if (useTypeIndex <= UseTypes["SelectUseTarget"] or useTypeIndex == UseTypes["UseAtCursorPosition"]) and
                cbData.widget then
                cbData.widget:setEnabled(true)

                if not selectedCheckbox and
                    not (item:getClothSlot() > 0 or (item:getClothSlot() == 0 and item:getClassification() > 0)) then
                    if fromSelect or activeActionType == 0 or activeActionType == cbData.useType or
                        activeActionType == UseTypes[cbData.useType] then
                        selectedCheckbox = cbData.widget
                    end
                end
            end
        end
    end

    -- UseTypes: Equip=4
    if canEquipItem(item) then
        checkbox5:setEnabled(true)

        if not selectedCheckbox then
            if fromSelect or activeActionType == 0 or activeActionType == "Equip" or
                activeActionType == UseTypes["Equip"] then
                selectedCheckbox = checkbox5
            end
        end
    end

    -- UseTypes: Use=5 (items usables no-multiuso)
    if (item:isUsable() and not item:isMultiUse()) or item:isContainer() then
        checkbox6:setEnabled(true)

        if not selectedCheckbox then
            if fromSelect or activeActionType == 0 or activeActionType == "Use" or activeActionType ==
                UseTypes["Use"] then
                selectedCheckbox = checkbox6
            end
        end
    end
    buttonOk:setEnabled(item and item:getId() > 100)
    buttonApply:setEnabled(item and item:getId() > 100)
    if not selectedCheckbox then
        for _, cbData in ipairs(checkboxWidgets) do
            if cbData.widget and cbData.widget:isEnabled() then
                selectedCheckbox = cbData.widget
                break
            end
        end
    end
    if selectedCheckbox then
        selectedCheckbox:setChecked(true)
    end
    for _, cbData in ipairs(checkboxWidgets) do
        if cbData.widget then
            cbData.widget.onCheckChange = function(widget, checked)
                if checked then
                    for _, otherCbData in ipairs(checkboxWidgets) do
                        if otherCbData.widget and otherCbData.widget ~= widget and otherCbData.widget:isChecked() then
                            otherCbData.widget:setChecked(false)
                        end
                    end
                end
            end
        end
    end
    local function okFunc(destroy)
        local selected = nil
        for _, cbData in ipairs(checkboxWidgets) do
            if cbData.widget and cbData.widget:isChecked() then
                selected = cbData.useType
                break
            end
        end
        if not selected then
            return
        end
        local barID, buttonID = string.match(button:getId(), "^(%d+)%.(%d+)$")
        if not barID or not buttonID then
            return
        end
        local cache = getButtonCache(button)
        local cachedItem = cachedItemWidget[cache.itemId]
        if cachedItem then
            for index, widget in pairs(cachedItem) do
                if button == widget then
                    table.remove(cachedItem, index)
                    break
                end
            end
        end
        if multiSlotIndex then
            if not button.cache.multiActions then button.cache.multiActions = {{}, {}, {}} end
            button.cache.multiActions[multiSlotIndex] = {useObject = itemId, useType = selected, upgradeTier = itemTier, useEquipSmartMode = false}
            ApiJson.createOrUpdateMultiAction(tonumber(barID), tonumber(buttonID), multiSlotIndex, selected, itemId, itemTier, false)
            if updateMultiButtonState then updateMultiButtonState(button) end
            if assignMultiAction then assignMultiAction(button, true) end
        else
            ApiJson.createOrUpdateAction(tonumber(barID), tonumber(buttonID), selected, itemId, itemTier)
            updateButton(button)
        end

        if destroy then
            ActionBarController:unloadHtml()
        end
    end
    buttonOk.onClick = function()
        okFunc(true)
    end
    buttonApply.onClick = function()
        okFunc(false)
    end
    buttonClose.onClick = function()
        updateButton(button)
        ActionBarController:unloadHtml()
    end
    ui.onEnter = function()
        okFunc(true)
    end
    ui.onEscape = function()
        updateButton(button)
        ActionBarController:unloadHtml()
    end
    if actionbar.locked then
        ActionBarController:unloadHtml()
    end
end
-- /*=============================================
-- =            Passive html Windows          =
-- =============================================*/

function assignPassive(button)
    local actionbar = button:getParent():getParent()
    if actionbar.locked then
        alert('Action bar is locked')
        return
    end
    local radio = UIRadioGroup.create()
    if ActionBarController.ui then
        ActionBarController:unloadHtml()
    end
    ActionBarController:loadHtml('html/passive.html')
    local ui = ActionBarController.ui
    ActionBarController:scheduleEvent(function()
        ui:centerIn('parent')
    end, 1, "lazyHtml")
    ui:show()
    ui:raise()
    ui:focus()
    ui:setTitle(tr('Assign Passive'))
    ui:setColor('#909090') -- title colour of the reference; setTitle forces its own
    local passiveList = ui:recursiveGetChildById("passiveList")
    local previewWidget = ui:recursiveGetChildById("preview")
    -- the rows have an "image" too, so take the one of the body
    local image = passiveList:getParent():getChildById("image")
    for id, passiveData in pairs(PassiveAbilities) do
        local widget = g_ui.createWidget('PassivePreview', passiveList)
        radio:addWidget(widget)
        widget:setId(id)
        widget:setText(passiveData.name)
        widget.image:setImageSource(passiveData.icon)
        widget.source = passiveData.icon
    end
    radio.onSelectionChange = function(widget, selected)
        if selected then
            previewWidget:setText(selected:getText())
            image:setImageSource(selected.source)
            passiveList:ensureChildVisible(widget)
        end
    end
    local passiveChildren = passiveList:getChildren()
    if #passiveChildren > 0 then
        radio:selectWidget(passiveChildren[1])
    end
    local function okFunc(destroy)
        local selected = radio:getSelectedWidget()
        if not selected then
            return
        end
        local barID, buttonID = string.match(button:getId(), "(.*)%.(.*)")
        ApiJson.createOrUpdatePassive(tonumber(barID), tonumber(buttonID), tonumber(selected:getId()))
        updateButton(button)
        if destroy then
            ActionBarController:unloadHtml()
        end
    end
    local function cancelFunc()
        ActionBarController:unloadHtml()
    end
    ui:recursiveGetChildById("buttonOk").onClick = function()
        okFunc(true)
    end
    ui:recursiveGetChildById("buttonApply").onClick = function()
        okFunc(false)
    end
    ui:recursiveGetChildById("buttonClose").onClick = cancelFunc
    ui.onEnter = function()
        okFunc(true)
    end
    ui.onEscape = cancelFunc
end

function assignSpecialAction(button, mousePos)
    local actionbar = button:getParent():getParent()
    if actionbar.locked then
        alert('Action bar is locked')
        return
    end

    local menu = g_ui.createWidget('PopupMenu')
    menu:setGameMenu(true)

    for _, specialAction in ipairs(ActionBarSpecialActions) do
        menu:addOption(specialAction.text, function()
            local barID, buttonID = string.match(button:getId(), "(.*)%.(.*)")
            ApiJson.createOrUpdateSpecialAction(tonumber(barID), tonumber(buttonID), specialAction.id)
            updateButton(button)
        end)
    end

    if button.cache and button.cache.specialAction then
        menu:addSeparator()
        menu:addOption(tr("Clear Assigned Action"), function()
            clearButton(button, true)
        end)
    end

    menu:display(mousePos)
end

-- /*=============================================
-- =            item Event external          =
-- =============================================*/
-- id and tier of the object picked with the crosshair, nil when it cannot be assigned
local function getPickedObject(target)
    local thing = target and (target.item or (target.tile and target.tile:getTopUseThing()))
    if not thing or not thing:isItem() then
        return nil
    end
    local itemType = g_things.getThingType(thing:getId(), ThingCategoryItem)
    if not itemType or not itemType:isPickupable() then
        return nil
    end
    return thing:getId(), target.item and thing:getTier() or 0
end

function assignItemEvent(button, multiSlotIndex)
    TargetSelection.start(function(target, reason)
        if reason == 'cancelled' then
            return
        end
        local itemId, itemTier = getPickedObject(target)
        if not itemId then
            modules.game_textmessage.displayFailureMessage(tr('Invalid object'))
            return
        end
        assignItem(button, itemId, itemTier, false, multiSlotIndex)
    end)
end

-- /*=============================================
-- =      Custom hotkeys (options window)        =
-- =============================================*/
function assignCustomSpell(words, parameter, onAccept, onClose)
    assignSpell(nil, nil, { words = words, parameter = parameter, onAccept = onAccept, onClose = onClose })
    return ActionBarController.ui ~= nil
end

function assignCustomText(text, sendAutomatically, onAccept, onClose)
    assignText(nil, nil, { text = text, sendAutomatically = sendAutomatically, onAccept = onAccept, onClose = onClose })
    return ActionBarController.ui ~= nil
end

-- same window the action bar uses, for an object picked with the crosshair
function showCustomObjectWindow(itemId, onAccept, onClose)
    if ActionBarController.ui then
        ActionBarController:unloadHtml()
    end
    ActionBarController:loadHtml('html/object.html')
    local ui = ActionBarController.ui
    ActionBarController:scheduleEvent(function()
        ui:centerIn('parent')
    end, 1, "lazyHtml")
    ui:show()
    ui:raise()
    ui:focus()
    ui:setTitle(tr('Assign Object'))
    ui:setColor('#909090') -- title colour of the reference; setTitle forces its own
    local reselecting = false
    connect(ui, { onDestroy = function()
        if not reselecting then
            addEvent(onClose)
        end
    end })

    local itemWidget = ui:recursiveGetChildById("item")
    itemWidget:setItemId(itemId)
    local item = itemWidget:getItem()
    local usable = {
        UseOnYourself = item:isMultiUse(),
        UseOnTarget = item:isMultiUse(),
        SelectUseTarget = item:isMultiUse(),
        UseAtCursorPosition = false, -- not supported by custom hotkeys
        Equip = canEquipItem(item),
        Use = (item:isUsable() and not item:isMultiUse()) or item:isContainer()
    }
    local order = { 'UseOnYourself', 'UseOnTarget', 'SelectUseTarget', 'UseAtCursorPosition', 'Equip', 'Use' }
    local boxes = {}
    local selectedType = nil
    for _, useType in ipairs(order) do
        boxes[useType] = ui:recursiveGetChildById(useType)
        boxes[useType]:setEnabled(usable[useType] == true)
        boxes[useType]:setChecked(false)
        if usable[useType] and not selectedType then
            selectedType = useType
        end
    end
    if selectedType then
        boxes[selectedType]:setChecked(true)
    end
    for _, useType in ipairs(order) do
        boxes[useType].onCheckChange = function(widget, checked)
            if not checked then
                return
            end
            selectedType = useType
            for _, other in ipairs(order) do
                if boxes[other] ~= widget and boxes[other]:isChecked() then
                    boxes[other]:setChecked(false)
                end
            end
        end
    end

    local function okFunc(destroy)
        if selectedType then
            onAccept(itemId, selectedType)
        end
        if destroy then
            ActionBarController:unloadHtml()
        end
    end
    local buttonOk, buttonApply = ui:recursiveGetChildById("buttonOk"), ui:recursiveGetChildById("buttonApply")
    buttonOk:setEnabled(selectedType ~= nil)
    buttonApply:setEnabled(selectedType ~= nil)
    buttonOk.onClick = function() okFunc(true) end
    buttonApply.onClick = function() okFunc(false) end
    ui:recursiveGetChildById("buttonClose").onClick = function() ActionBarController:unloadHtml() end
    ui:recursiveGetChildById("buttonSelect").onClick = function()
        reselecting = true
        ActionBarController:unloadHtml()
        if not assignCustomObject(onAccept, onClose) then
            addEvent(onClose)
        end
    end
end

-- returns false when the crosshair cannot be used (outside the game)
function assignCustomObject(onAccept, onClose)
    if not g_game.isOnline() then
        return false
    end

    return TargetSelection.start(function(target, reason)
        local itemId = getPickedObject(target)
        if itemId then
            showCustomObjectWindow(itemId, onAccept, onClose)
            return
        end
        if reason ~= 'cancelled' then
            modules.game_textmessage.displayFailureMessage(tr('Invalid object'))
        end
        addEvent(onClose)
    end)
end

-- /*=============================================
-- =            Windows hotkeys html             =
-- =============================================*/
-- in modules\game_actionbar\html\hotkeys.html
