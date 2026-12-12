local UI = nil

local PROFILE = 'Default'
-- offsets of images/icons/icons-vocations (9x9 each), by base vocation id
local VOCATION_ICONS = { { id = 4, x = 0, name = 'Knight' }, { id = 3, x = 9, name = 'Paladin' },
    { id = 1, x = 18, name = 'Sorcerer' }, { id = 2, x = 27, name = 'Druid' }, { id = 9, x = 36, name = 'Monk' } }
local BASE_VOCATION = { [5] = 1, [6] = 2, [7] = 3, [8] = 4, [10] = 9 }

-- official filter (QML 0x192bcf0): every check box is one property of the list; "All ..." drives its group
local FILTER_VOCATIONS = { druid = 2, knight = 4, paladin = 3, sorcerer = 1, monk = 9 }
local FILTER_GROUPS = { attack = 1, healing = 2, support = 3 }
local FILTER_CLOSE_MS = 400 -- official delayedCloseTimer: the panel closes this long after the mouse leaves it
local FILTER_POLL_MS = 100

local filter = { search = '' }
local filterCloseEvent = nil
local selected = nil
local pendingSpell = nil

MagicalArchive = MagicalArchive or {}

local function contains(list, value)
    for _, item in ipairs(list or {}) do
        if item == value then
            return true
        end
    end
    return false
end

function MagicalArchive.buildSpellNames(spellInfo)
    local names = {}
    for name in pairs(spellInfo) do
        names[#names + 1] = name
    end
    table.sort(names)
    return names
end

-- base vocation id (1-4, 9) matches its promotion too; 0 means every vocation
function MagicalArchive.matchesVocation(info, vocationId)
    if vocationId == 0 or contains(info.vocations, vocationId) then
        return true
    end
    return contains(info.vocations, vocationId == 9 and 10 or vocationId + 4)
end

function MagicalArchive.matchesSearch(name, info, searchText)
    if not searchText or searchText == '' then
        return true
    end
    local needle = searchText:lower()
    return name:lower():find(needle, 1, true) ~= nil or (info.words or ''):lower():find(needle, 1, true) ~= nil
end

local function matchesAny(options, filter, test)
    for option, id in pairs(options) do
        if filter[option] and test(id) then
            return true
        end
    end
    return false
end

-- ASSUMED(15.40): how the options combine is C++ in the client.exe and was not read: one option of each block
-- is enough, and every block has to match
function MagicalArchive.matchesFilter(name, info, filter, player)
    local vocation = player and BASE_VOCATION[translateVocation(player:getVocation())] or 0
    if filter.currentVocation and not MagicalArchive.matchesVocation(info, vocation) then
        return false
    end
    if filter.currentLevel and player and player:getLevel() < (info.level or 0) then
        return false
    end
    if filter.learnt and not Spells.canCast(info, player) then
        return false
    end
    if not matchesAny(FILTER_VOCATIONS, filter, function(id) return MagicalArchive.matchesVocation(info, id) end) then
        return false
    end
    -- for a rune, the group of the rune itself, as the header of the page shows
    local group = Spells.getUsageInfo(info).group
    if not matchesAny(FILTER_GROUPS, filter, function(id)
        return group == id or type(group) == 'table' and group[id] ~= nil
    end) then
        return false
    end
    if not filter[info.premium and 'premium' or 'free'] then
        return false
    end
    return filter[Spells.isRuneName(name) and 'rune' or 'instant'] == true
end

local function setShown(widgetId, visible)
    UI:recursiveGetChildById(widgetId):setVisible(visible)
end

local function showTab(name)
    for _, tab in ipairs({ 'combat', 'additional', 'rune' }) do
        UI:recursiveGetChildById(tab .. 'Tab'):setOn(tab == name)
        setShown(tab .. 'Page', tab == name)
    end
end

local function setColumn(id, lines)
    local label = UI:recursiveGetChildById(id):getChildById('text')
    label:setText('')
    local fitted = {}
    for _, line in ipairs(lines) do
        Spells.fitText(label, tostring(line), label:getWidth())
        fitted[#fitted + 1] = label:getText()
    end
    label:setText(table.concat(fitted, '\n'))
end

-- vocation icons of the rune spell tab, from the left
local function setRuneVocations(info)
    local panel = UI:recursiveGetChildById('runeVocations')
    panel:destroyChildren()
    local left = 0
    for _, vocation in ipairs(VOCATION_ICONS) do
        if MagicalArchive.matchesVocation(info, vocation.id) then
            local widget = g_ui.createWidget('UIWidget', panel)
            widget:addAnchor(AnchorTop, 'parent', AnchorTop)
            widget:addAnchor(AnchorLeft, 'parent', AnchorLeft)
            widget:setMarginLeft(left)
            widget:setSize({ width = 9, height = 9 })
            widget:setImageSource('/images/icons/icons-vocations')
            widget:setImageClip(vocation.x .. ' 0 9 9')
            widget:setTooltip(tr(vocation.name))
            left = left + 14
        end
    end
end

-- "mana" or "mana / soul points", as the official window writes it
local function manaText(info, emptyAsDash)
    local soul = info.soul or 0
    if emptyAsDash and info.mana == 0 and soul == 0 then
        return '-'
    end
    return info.mana .. (soul > 0 and (' / ' .. soul) or '')
end

-- vocation icons, a divider and the premium crown, aligned to the right
local function setVocations(info, premium)
    local panel = UI:recursiveGetChildById('vocations')
    panel:destroyChildren()
    local right = 0
    local function add(style, width, height, source, clip)
        local widget = g_ui.createWidget(style, panel)
        widget:addAnchor(AnchorTop, 'parent', AnchorTop)
        widget:addAnchor(AnchorRight, 'parent', AnchorRight)
        widget:setMarginTop(math.floor((12 - height) / 2))
        widget:setMarginRight(right)
        widget:setSize({ width = width, height = height })
        if source then
            widget:setImageSource(source)
        end
        if clip then
            widget:setImageClip(clip)
        end
        right = right + width + 5
        return widget
    end

    if premium then
        add('UIWidget', 12, 12, '/images/icons/pic-premium'):setTooltip(tr('Premium'))
        add('VerticalSeparator', 2, 12)
    end
    for i = #VOCATION_ICONS, 1, -1 do
        local vocation = VOCATION_ICONS[i]
        if MagicalArchive.matchesVocation(info, vocation.id) then
            add('UIWidget', 9, 9, '/images/icons/icons-vocations', vocation.x .. ' 0 9 9')
                :setTooltip(tr(vocation.name))
        end
    end
end

local function selectSpell(name)
    local info = SpellInfo[PROFILE][name]
    if not info then
        return
    end
    selected = name
    local isRune = Spells.isRuneName(name)

    local header = UI:recursiveGetChildById('header')
    local icon = header:getChildById('icon')
    icon:setImageSource(SpelllistSettings[PROFILE].iconFile)
    icon:setImageClip(Spells.getImageClip(tonumber(info.clientId), PROFILE))
    header:getChildById('name'):setText(name)
    header:getChildById('words'):setText(info.words)
    -- official rule (client 15.40, Magical Archive QML): the header and the combat stats show the data of the
    -- use (for a rune, the rune itself); the rune spell tab shows the spell that conjures it
    local usage = Spells.getUsageInfo(info)
    isRune = isRune and usage ~= info
    if isRune then
        header:getChildById('level'):setText(tr('Magic Level %s', usage.maglevel))
    elseif (info.level or 0) > 0 then
        header:getChildById('level'):setText(tr('Level %s', info.level))
    else
        header:getChildById('level'):setText(tr('No Restriction'))
    end
    setVocations(usage, info.premium)

    local group, groupCooldown = Spells.getGroupTexts(usage)
    local basePower, scalesWith, magicType = Spells.getCombatStatTexts(info)
    setColumn('leftNames', { (usage.soul or 0) > 0 and tr('Mana / SP') or tr('Mana'), tr('Spell group'),
        tr('Base Power'), tr('Scales with') })
    setColumn('leftValues', { manaText(usage, true), group, basePower, scalesWith })
    -- the whole text when the column cuts it
    UI:recursiveGetChildById('leftValues'):setTooltip(scalesWith ~= '-' and scalesWith or '')
    setColumn('rightNames', { tr('Cooldown'), tr('Group Cooldown'), tr('Magic Type'), tr('Range') })
    setColumn('rightValues', { Spells.formatCooldown(usage.exhaustion), groupCooldown, magicType,
        info.range > 0 and info.range or '-' })

    SpellPreviewArea.show(UI:recursiveGetChildById('area'), name, info)

    local source = UI:recursiveGetChildById('sourceValue'):getChildById('text')
    source:setText(Spells.getSourceText(info))
    UI:recursiveGetChildById('description'):setText(SpellDescriptions[name] or info.description or '')
    UI:recursiveGetChildById('descriptionScrollBar'):setValue(0)

    setShown('runeTab', isRune)
    if isRune then
        local runeGroup, runeGroupCooldown = Spells.getGroupTexts(info)
        setColumn('runeNames', { tr('Mana / SP'), tr('Spell group'), tr('Restriction'), tr('Amount') })
        setColumn('runeValues', { manaText(info), runeGroup, tr('Level %s', info.level),
            SpellRuneParams[info.id].amount })
        setColumn('runeRightNames', { tr('Cooldown'), tr('Group Cooldown'), tr('Vocations') })
        setColumn('runeRightValues', { Spells.formatCooldown(info.exhaustion), runeGroupCooldown })
        setRuneVocations(info)
    elseif UI:recursiveGetChildById('runeTab'):isOn() then
        showTab('combat')
    end
end

local function rebuildList()
    local list = UI:recursiveGetChildById('spellList')
    list:destroyChildren()
    local player = g_game.getLocalPlayer()
    for _, name in ipairs(MagicalArchive.buildSpellNames(SpellInfo[PROFILE])) do
        local info = SpellInfo[PROFILE][name]
        local learnt = Spells.canCast(info, player)
        if MagicalArchive.matchesFilter(name, info, filter, player) and
            MagicalArchive.matchesSearch(name, info, filter.search) then
            local row = g_ui.createWidget('ArchiveSpellRow', list)
            row:setId(name)
            local icon = row:getChildById('icon')
            icon:setImageSource(SpelllistSettings[PROFILE].iconFile)
            icon:setImageClip(Spells.getImageClip(tonumber(info.clientId), PROFILE))
            icon:getChildById('gray'):setVisible(not learnt)
            Spells.fitText(row:getChildById('name'), name, 118)
            row.onFocusChange = function(_, focused)
                row:getChildById('name'):setColor(focused and '#f4f4f4' or '#c0c0c0')
                if focused then
                    selectSpell(name)
                end
            end
        end
    end

    local current = selected and list:getChildById(selected)
    if current then
        current:focus()
        list:ensureChildVisible(current)
    end
end

local function allOn(options)
    for option in pairs(options) do
        if not filter[option] then
            return false
        end
    end
    return true
end

local function refreshFilterBoxes()
    local boxes = UI:recursiveGetChildById('filterOptions')
    boxes.refreshing = true
    for _, box in ipairs(boxes:getChildren()) do
        local id = box:getId()
        if id == 'allVocations' then
            box:setChecked(allOn(FILTER_VOCATIONS))
        elseif id == 'allGroups' then
            box:setChecked(allOn(FILTER_GROUPS))
        elseif filter[id] ~= nil then
            box:setChecked(filter[id])
        end
    end
    boxes.refreshing = false
end

local function onFilterBox(box, checked)
    if box:getParent().refreshing then
        return
    end
    local id = box:getId()
    local group = id == 'allVocations' and FILTER_VOCATIONS or id == 'allGroups' and FILTER_GROUPS
    if group then
        for option in pairs(group) do
            filter[option] = checked
        end
    else
        filter[id] = checked
    end
    refreshFilterBoxes()
    rebuildList()
end

-- closes the open filter once the mouse has been out of it for FILTER_CLOSE_MS
local function watchFilter(panel, outside)
    filterCloseEvent = scheduleEvent(function()
        filterCloseEvent = nil
        if panel:isDestroyed() or not panel:isExpanded() then
            return
        end
        outside = panel:containsPoint(g_window.getMousePosition()) and 0 or outside + FILTER_POLL_MS
        if outside >= FILTER_CLOSE_MS then
            panel:setExpanded(false)
        else
            watchFilter(panel, outside)
        end
    end, FILTER_POLL_MS)
end

local function setupFilter()
    local panel = UI:recursiveGetChildById('filterPanel')
    panel.onExpandedChange = function(_, expanded)
        setShown('listFrame', not expanded)
        setShown('search', not expanded)
        removeEvent(filterCloseEvent)
        filterCloseEvent = nil
        if expanded then
            watchFilter(panel, 0)
        end
    end
    refreshFilterBoxes()
    for _, box in ipairs(UI:recursiveGetChildById('filterOptions'):getChildren()) do
        if box:getId():len() > 0 and box:getClassName() == 'UICheckBox' then
            box.onCheckChange = onFilterBox
        end
    end
end

function showMagicalArchives()
    g_ui.importStyle('magicalArchives_styles')
    UI = g_ui.loadUI('magicalArchives', contentContainer)
    controllerCyclopedia.ui.CharmsBase:setVisible(false)
    controllerCyclopedia.ui.GoldBase:setVisible(false)
    controllerCyclopedia.ui.BestiaryTrackerButton:setVisible(false)
    controllerCyclopedia.ui.CharmsBase1410:setVisible(false)

    -- the list starts with the spells of the character's vocation
    local player = g_game.getLocalPlayer()
    local vocation = player and translateVocation(player:getVocation()) or 0
    -- ASSUMED(15.40): initial state of the boxes; the official one comes from the C++ model
    filter = { search = '', currentVocation = vocation ~= 0, currentLevel = false, learnt = false, premium = true,
        free = true, rune = true, instant = true }
    for _, options in ipairs({ FILTER_VOCATIONS, FILTER_GROUPS }) do
        for option in pairs(options) do
            filter[option] = true
        end
    end
    selected = pendingSpell
    pendingSpell = nil
    -- a spell of another vocation (opened from the Spell List) is only listed with every vocation
    local pendingInfo = selected and SpellInfo[PROFILE][selected]
    if pendingInfo and not MagicalArchive.matchesFilter(selected, pendingInfo, filter, player) then
        filter.currentVocation = false
    end

    setupFilter()
    local search = UI:recursiveGetChildById('search')
    search.onTextChange = function(_, text)
        filter.search = text
        rebuildList()
    end
    search:getChildById('searchClear').onClick = function()
        search:clearText()
    end

    for tab, image in pairs({ combat = 'combatstats', additional = 'additionalinfo', rune = 'runeinfo' }) do
        local button = UI:recursiveGetChildById(tab .. 'Tab')
        button:getChildById('icon'):setImageSource('/images/ui/spells/icon-magicalarchive-' .. image)
        button.onClick = function()
            showTab(tab)
        end
    end

    UI:recursiveGetChildById('assignButton').onClick = function()
        local actionBar = modules.game_actionbar
        if selected and actionBar and actionBar.assignSpellToFreeButton then
            actionBar.assignSpellToFreeButton(SpellInfo[PROFILE][selected].words)
        end
    end

    showTab('combat')
    rebuildList()
    if selected then
        selectSpell(selected)
    else
        local first = UI:recursiveGetChildById('spellList'):getChildByIndex(1)
        if first then
            first:focus()
        end
    end
end

-- "Show More" of the Spell List window
function openMagicalArchive(spellName)
    if not controllerCyclopedia.ui then
        return
    end
    pendingSpell = spellName
    if controllerCyclopedia.ui:isVisible() then
        SelectWindow('magicalArchives', false)
        controllerCyclopedia.ui:raise()
    else
        modules.game_cyclopedia.show('magicalArchives')
    end
end
