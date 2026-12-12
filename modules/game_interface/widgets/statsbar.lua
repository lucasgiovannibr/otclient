local statsBarTop
local statsBarBottom
local currentStats

local statsBars = {}
local statsBarDeepInfo = {}

-- If you want to add more placements/dimensions, you'll need to add them here.
-- This is used in getStatsBarMenuOptions(), createStatsBarWidgets(),
--                         hideAll() and destroyAllIcons() functions.
local statsBarsPlacements = {
    "Top",
    "Bottom"
}

-- This is used in constructStatsBar(), getStatsBarMenuOptions(),
--                   reloadCurrentTab(), createStatsBarWidgets(),
--                       hideAll() and destroyALlIcons functions.
local statsBarsDimensions = {
    Large = {
        height = 52
    },
    Default = {
        height = 52
    },
    Parallel = {
        height = 55
    },
    Compact = {
        height = 20
    }
}

-- Geometry of the large layout, which depends on the GameProficiency feature.
-- `on` mirrors 30-statsbar.otui; `off` closes the gap left by the hidden proficiency
-- Supported properties: right (anchor right edge to <id>.left), marginLeft, marginRight, width.
local largeProficiencyLayout = {
    on  = { health = { right = 'proficiencyIcon' }, icons = { width = 52, marginLeft = 16 } },
    off = { health = { right = 'icons' },           icons = { width = 75, marginLeft = 0 } }
}
local proficiencyLayouts = {
    largeOnTop = largeProficiencyLayout,
    largeOnBottom = largeProficiencyLayout
}

local DEFAULT_DIMENSION = "default"
local DEFAULT_PLACEMENT = "top"

local isWarriorVocation = false

currentStats = {
    dimension = "hide",
    placement = "hide"
}

local skillsLineHeight = 20
-- measured on the official client: the second line starts 19px below the first
-- one and the following ones 22px apart
local SECOND_LINE_OFFSET = 19
local NEXT_LINE_PITCH = 22
-- height of the default style with no level / skill line and with one line; the
-- other styles differ from it by a fixed amount (same on top and bottom)
local EMPTY_HEIGHT = 39
local ONE_LINE_HEIGHT = 54
local STYLE_METRICS = {
    compact = { heightOffset = -15, skillsTop = 19 },
    default = { heightOffset = 0, skillsTop = 19 },
    large = { heightOffset = -2, skillsTop = 32 },
    parallel = { heightOffset = 16, skillsTop = 35 }
}

local VALUE_COLOR = '#c0c0c0'
local VALUE_BOOSTED_COLOR = '#5c9c47'
local VALUE_REDUCED_COLOR = '#b22222'

local function getLineOffset(line)
    if line == 0 then
        return 0
    end
    return SECOND_LINE_OFFSET + (line - 1) * NEXT_LINE_PITCH
end

local function getSkillState(skillTuple, player)
    local value, base, percent
    if skillTuple.key == 'experience' then
        value, percent = player:getLevel(), player:getLevelPercent()
    elseif skillTuple.key == 'magic' then
        value, base, percent = player:getMagicLevel(), player:getBaseMagicLevel(), player:getMagicLevelPercent()
    else
        value = player:getSkillLevel(skillTuple.skill)
        base = player:getSkillBaseLevel(skillTuple.skill)
        percent = player:getSkillLevelPercent(skillTuple.skill)
    end

    local color = VALUE_COLOR
    if base and base > 0 and value ~= base then
        color = value > base and VALUE_BOOSTED_COLOR or VALUE_REDUCED_COLOR
    end

    return value, color, percent
end

local function updateSkillElement(widget, skillTuple, player)
    local value, color, percent = getSkillState(skillTuple, player)
    widget.level:setText(value)
    widget.level:setColor(color)
    widget.bar:setValue(percent, 100)
end
local skillsTuples = {
    { skill = nil,             key = 'experience', icon = '/images/icons/icon_experience', placement = 'center', order = 0, name = "Level" },
    { skill = nil,             key = 'magic',      icon = '/images/icons/icon_magic',      placement = 'left',   order = 1, name = "Magic Level" },
    { skill = Skill.Axe,       key = 'axe',        icon = '/images/icons/icon_axe',        placement = 'right',  order = 1, name = "Axe Fighting Skill" },
    { skill = Skill.Club,      key = 'club',       icon = '/images/icons/icon_club',       placement = 'left',   order = 2, name = "Club Fighting Skill" },
    { skill = Skill.Distance,  key = 'distance',   icon = '/images/icons/icon_distance',   placement = 'right',  order = 2, name = "Distance Fighting Skill" },
    { skill = Skill.Fist,      key = 'fist',       icon = '/images/icons/icon_fist',       placement = 'left',   order = 3, name = "Fist Fighting Skill" },
    { skill = Skill.Shielding, key = 'shielding',  icon = '/images/icons/icon_shielding',  placement = 'right',  order = 3, name = "Shielding Skill" },
    { skill = Skill.Sword,     key = 'sword',      icon = '/images/icons/icon_sword',      placement = 'left',   order = 4, name = "Sword Fighting Skill" },
    { skill = Skill.Fishing,   key = 'fishing',    icon = '/images/icons/icon_fishing',    placement = 'right',  order = 4, name = "Fishing Skill" },
}

StatsBar = {}

function getConfigurations()
    -- This method will return all the stats bar configurations.
    local configs = {}
    for _, statsBar in pairs(statsBars) do
        for _, placement in ipairs(statsBarsPlacements) do
            for dimension, _ in pairs(statsBarsDimensions) do
                local dimensionOnPlacement = tostring(dimension):lower() .. "On" .. placement
                local key = "statsBar" .. placement:gsub("^%l", string.upper)
                if statsBar[key] then
                    table.insert(configs, statsBar[key][dimensionOnPlacement])
                end
            end
        end
    end
    return configs
end

local function getEnabledSkills()
    local tuples = {}
    for i = 1, #skillsTuples do
        local skillTuple = skillsTuples[i]
        if skillTuple and g_settings.getBoolean('top_statsbar_' .. skillTuple.key) then
            table.insert(tuples, skillTuple)
        end
    end
    return tuples
end

-- the level takes a whole line, the skills go two per line and a last one
-- without a pair takes the whole line too. column: 0 whole line, 1 or 2
local function getLineEntries()
    local tuples = getEnabledSkills()
    local entries = {}
    local lines = 0
    local nextColumn = 1
    for i, skillTuple in ipairs(tuples) do
        local line, column
        if skillTuple.placement == 'center' or (i == #tuples and nextColumn == 1) then
            line, column = lines, 0
            lines = lines + 1
        elseif nextColumn == 1 then
            line, column = lines, 1
            lines = lines + 1
            nextColumn = 2
        else
            line, column = lines - 1, 2
            nextColumn = 1
        end
        table.insert(entries, { tuple = skillTuple, line = line, column = column })
    end
    return entries, lines
end

local function getBarThickness(dimension, lines)
    local metrics = STYLE_METRICS[dimension]
    local thickness = EMPTY_HEIGHT
    if lines > 0 then
        thickness = ONE_LINE_HEIGHT + getLineOffset(lines - 1)
        if lines > 1 then
            thickness = thickness + 2
        end
    end
    return thickness + metrics.heightOffset, metrics
end

local function reloadSkillsTab(skills, parent)
    -- This method might need some refactoring if you want to add side stats bars.
    local player = g_game.getLocalPlayer()
    if not player then
        return
    end

    local statsBar = StatsBar.getCurrentStatsBar()
    if not statsBar then
        return
    end

    statsBar:setHeight(statsBar:getHeight() - skills:getHeight())

    parent:setHeight(parent:getHeight() - (40 + skills:getHeight()))
    skills:setHeight(0)
    skills:destroyChildren()
    local entries, lines = getLineEntries()
    for _, entry in ipairs(entries) do
        local skillTuple = entry.tuple
        local widget = g_ui.createWidget('TopStatsSkillElement', skills)
        widget:setId('statsbar_skill_' .. skillTuple.key)
        widget:addAnchor(AnchorTop, 'parent', AnchorTop)
        widget:addAnchor(AnchorLeft, 'parent', entry.column == 2 and AnchorHorizontalCenter or AnchorLeft)
        widget:addAnchor(AnchorRight, 'parent', entry.column == 1 and AnchorHorizontalCenter or AnchorRight)
        if entry.column == 1 then
            widget:setMarginRight(3)
        elseif entry.column == 2 then
            widget:setMarginLeft(3)
        end
        widget:setMarginTop(getLineOffset(entry.line))
        widget.level = widget:getChildById('level')
        widget.icon = widget:getChildById('icon')
        widget.bar = widget:getChildById('bar')
        widget.xpBoostBtn = widget:getChildById('xpBoostBtn')

        widget.icon:setImageSource(skillTuple.icon)
        widget.icon:setTooltip(tr(skillTuple.name))

        widget.bar.statsGrade = 4
        widget.bar.statsGradeColor = '#070707ff'
        widget.bar:reloadBorder()

        widget.bar.showText = false
        widget.bar.statsType = skillTuple.key == 'experience' and 'experience' or 'skill'

        if skillTuple.key == 'experience' then
            widget.bar:removeAnchor(AnchorRight)
            widget.bar:addAnchor(AnchorRight, 'xpBoostBtn', AnchorLeft)
            widget.bar:setMarginRight(6)
            widget.xpBoostBtn:addAnchor(AnchorRight, 'parent', AnchorRight)
            widget.xpBoostBtn:setVisible(true)
            --Activate xpBoost icon in this line only
        end
        -- the compact style shows only the icons
        if parent:getId():find('^compact') then
            widget.level:hide()
            widget.level:setWidth(0)
            widget.level:setMarginLeft(0)
            widget.icon:addAnchor(AnchorLeft, 'parent', AnchorLeft)
            widget.icon:setMarginLeft(0)
            widget.bar:setMarginLeft(5)
        end
        updateSkillElement(widget, skillTuple, player)
    end

    local height, style = getBarThickness(parent:getId():match('^%l+'), lines)
    skills:setHeight(math.max(0, height - style.skillsTop))
    parent:setHeight(height)
    statsBar:setHeight(height)
end

StatsBar.getLineEntries = getLineEntries
StatsBar.getLineOffset = getLineOffset
StatsBar.getBarThickness = getBarThickness
StatsBar.getSkillState = getSkillState

local function isVerticalPlacement(placement)
    return placement == 'left' or placement == 'right'
end

function StatsBar.getAllStatsBarWithPosition()
    -- This method will return all the stats bars based on their placement and dimension.
    -- i.e statsBarTop.largeOnTop, statsBarTop.parallelOnTop, statsBarTop.defaultOnTop, statsBarTop.compactOnTop [..]
    local statsBarsWithPosition = {}
    for _, statsBar in pairs(statsBars) do
        for _, placement in ipairs(statsBarsPlacements) do
            for dimension, _ in pairs(statsBarsDimensions) do
                local dimensionOnPlacement = tostring(dimension):lower() .. "On" .. placement
                if statsBar[dimensionOnPlacement] then
                    statsBarsWithPosition[#statsBarsWithPosition + 1] = statsBar[dimensionOnPlacement]
                end
            end
        end
    end

    return statsBarsWithPosition
end

function StatsBar.getCurrentStatsBarWithPosition()
    -- This method will return the statsbar based on its placement and dimension.
    -- i.e "largeOnTop" will return statsBarTop.largeOnTop.
    -- It's made this way so we can call the current stats bar without having to use a switch statement.
    -- And if it's necessary to add more stats bars like "largeOnLeft" it will be easier to add them
    -- Without changing this code.
    if currentStats.dimension == 'hide' or currentStats.placement == 'hide' or
        isVerticalPlacement(currentStats.placement) then
        return nil
    end
    -- -- Get full position as a single string.
    -- -- i.e. largeOnTop // parallelOnBottom
    local placement = currentStats.placement:gsub("^%l", string.upper)
    local fullPosition = currentStats.dimension .. "On" .. placement
    local statsBar = StatsBar.getCurrentStatsBar()
    if not statsBar then
        return nil
    end

    if statsBar[fullPosition] then
        -- Return the stats bar based on the full position.
        -- i.e. statsBarTop.largeOnTop
        local dimension = currentStats.dimension:gsub("^%l", string.upper)
        local actualName = dimension .. "On" .. placement
        statsBar[fullPosition].actualName = actualName
        return statsBar[fullPosition], actualName
    else
        print("No stats bar with position found for:", statsBar)
    end

    return nil
end

function StatsBar.getCurrentStatsBarWithPositionName()
    if currentStats.dimension == 'hide' or currentStats.placement == 'hide' or
        isVerticalPlacement(currentStats.placement) then
        return nil
    end
    local dimension = currentStats.dimension:gsub("^%l", string.upper)
    local placement = currentStats.placement:gsub("^%l", string.upper)
    return dimension .. "On" .. placement
end

function StatsBar.getCurrentStatsBar()
    -- This method will return the statsbar based on its placement.
    -- i.e statsBarTop // statsBarBottom
    if currentStats.dimension == 'hide' or currentStats.placement == 'hide' or
        isVerticalPlacement(currentStats.placement) then
        return nil
    end
    -- -- Get full placement.
    -- -- i.e. Top // Bottom
    local placement = currentStats.placement:gsub("^%l", string.upper)

    -- -- Get the stats bar based on the placement.
    -- -- i.e. statsBarTop // statsBarBottom
    local statsBar = "statsBar" .. placement

    if statsBars[statsBar] then
        return statsBars[statsBar]
    else
        print("No stats bar found for:", statsBar)
    end

    return nil
end

-- heights of the large style (QML largeManaBarAndShieldComponent: floor(27 / 2), 1 px between the bars)
local LARGE_HEIGHT = 27
local LARGE_HALF_HEIGHT = 13

-- current and total mana shield, or nil when there is none to show
function StatsBar.getManaShield(player)
    if player:isKnight() or player:isPaladin() or player:isMonk() then
        return nil
    end
    local shield, maxShield = player:getManaShield(), player:getMaxManaShield()
    if shield > 0 and maxShield > 0 then
        return shield, maxShield
    end
    return nil
end

local function setManaShieldText(widget, value, tail)
    widget.value:setText(value)
    widget.tail:setText(tail)
    widget:setWidth(widget.value:getTextSize().width + widget.icon:getWidth() + widget.tail:getTextSize().width)
end

function StatsBar.reloadCurrentStatsBarQuickInfo()
    local player = g_game.getLocalPlayer()
    if not player then
        return
    end

    VerticalStatsBar.update()

    local bar = StatsBar.getCurrentStatsBarWithPosition()
    if not bar then
        return
    end

    local mana, maxMana = player:getMana(), player:getMaxMana()
    local shield, maxShield = StatsBar.getManaShield(player)

    bar.health:setValue(player:getHealth(), player:getMaxHealth())

    if bar.manaAndShield then
        bar.mana:setVisible(not shield)
        bar.manaAndShield:setVisible(shield ~= nil)
        if shield then
            bar.manaAndShield:setPercents(maxMana > 0 and mana * 100 / maxMana or 0, shield * 100 / maxShield)
            setManaShieldText(bar.manaAndShield.shieldText,
                string.format('%d/%d (%d/%d', mana, maxMana, shield, maxShield), ')')
        end
    else
        bar.mana.statsSize = shield and 'small' or 'large'
        bar.mana:setHeight(shield and LARGE_HALF_HEIGHT or LARGE_HEIGHT)
        bar.manashield:setVisible(shield ~= nil)
        if shield then
            bar.manashield:setValue(shield, 0, maxShield)
            setManaShieldText(bar.manashield.shieldText, string.format('%d/%d', shield, maxShield), '')
        end
    end
    bar.mana:setValue(mana, maxMana)
end

local function loadIcon(bitChanged, content, topmenu)
    local icon = g_ui.createWidget('ConditionWidget', content)
    icon:setId(Icons[bitChanged].id)
    icon:setImageSource("/images/game/states/player-state-flags")
    icon:setImageClip(((Icons[bitChanged].clip - 1) * 9) .. ' 0 9 9')
    local tooltip = Icons[bitChanged].tooltipBar or Icons[bitChanged].tooltip
    if tooltip == "You are GoshnarTaint" then
        tooltip = "Goshnar's Lairs Penalties:\n" ..
            "- 10% chance of creature teleportation to you\n" ..
            "- 0.5% chance of new creature spawn when hitting another\n" ..
            "- 15% increased damage received\n" ..
            "- 10% chance of creature full heal instead of dying\n" ..
            "- Lose 10% of current HP and mana every 10 seconds"
    end
    icon:setTooltip(tooltip)
    icon:setImageSize(tosize("9 9"))
    icon:setMarginRight(-1)
    if topmenu then
        icon:setMarginTop(5)
        icon:setMarginLeft(2)
        icon:setMarginRight(-2)
    end
    return icon
end

local function getStatsBarsIconContent()
    local iconContents = {}
    local statsBars = StatsBar.getAllStatsBarWithPosition()

    for _, statsBar in ipairs(statsBars) do
        iconContents[#iconContents + 1] = { content = statsBar.icons, loadIconTransparent = true }
    end

    for _, panel in ipairs(VerticalStatsBar.getIconsPanels()) do
        iconContents[#iconContents + 1] = { content = panel, loadIconTransparent = false }
    end

    iconContents[#iconContents + 1] = { content = modules.game_inventory.getIconsPanelOn(), loadIconTransparent = false }
    iconContents[#iconContents + 1] = { content = modules.game_inventory.getIconsPanelOff(), loadIconTransparent = false }

    return iconContents
end

local function toggleIcon(bitChanged)
    local contents = getStatsBarsIconContent()

    local iconId = Icons[bitChanged]
    if not iconId then
        g_logger.warning(string.format("No icon ID %s (%s)  found. Check Icons array in modules/gamelib/player.lua.",
            tostring(bitChanged), tostring(math.log(bitChanged) / math.log(2))))
        return
    end
    for _, contentData in ipairs(contents) do
        local icon = contentData.content:getChildById(iconId.id)
        if icon then
            icon:destroy()
        else
            icon = loadIcon(bitChanged, contentData.content, contentData.loadIconTransparent)
            icon:setParent(contentData.content)
        end
    end
end

function processIcon(id, action, createIfMissing)
    -- game_rewardwall
    for _, contentData in ipairs(getStatsBarsIconContent()) do
        local icon = contentData.content:getChildById(id)
        if icon then
            action(icon)
        elseif createIfMissing then
            icon = loadIcon(id, contentData.content, contentData.loadIconTransparent)
            icon:setParent(contentData.content)
            action(icon)
        end
    end
end

function StatsBar.reloadCurrentStatsBarQuickInfo_state(localPlayer, now, old)
    local player = g_game.getLocalPlayer()
    if not player then
        return
    end

    if now == old then
        return
    end
    Player.iterateChangedStates(now, old, function(bitChanged)
        toggleIcon(bitChanged)
    end)
end

function StatsBar.reloadCurrentStatsBarDeepInfo()
    local player = g_game.getLocalPlayer()
    if not player then
        return
    end

    VerticalStatsBar.update()

    local bar = StatsBar.getCurrentStatsBarWithPosition()
    if not bar then
        return
    end

    for _, skillTuple in ipairs(skillsTuples) do
        local widget = bar:recursiveGetChildById('statsbar_skill_' .. skillTuple.key)
        if widget then
            updateSkillElement(widget, skillTuple, player)
        end
    end
end

function StatsBar.onHarmonyChange(localPlayer, harmony, oldHarmony)
    modules.game_healthcircle.whenMonkHarmonyChange(localPlayer, harmony, oldHarmony)
    local statsBars = StatsBar.getAllStatsBarWithPosition()
    for _, barElement in ipairs(statsBars) do
        local harmonies = barElement:recursiveGetChildById('harmonies')
        if harmonies then
            for i = 1, 5 do
                local tooltip = string.format(
                    "%d/5 Harmony\n\n" ..
                    "Harmony is generated by specific abilities of your characters.\n" ..
                    "The more Harmony you have, the more bonuses you may gain from certain effects.",
                    harmony
                )
                local child = harmonies:getChildByIndex(i)
                if child then
                    child:setTooltip(tooltip)
                    child:setOn(i <= harmony)
                end
            end
        end
    end
end

function StatsBar.onSereneChange(localPlayer, serene, oldSerene)
    modules.game_healthcircle.whenMonkSereneChange(localPlayer, serene, oldSerene)
    local statsBars = StatsBar.getAllStatsBarWithPosition()
    for _, barElement in ipairs(statsBars) do
        local sereneIcon = barElement:recursiveGetChildById('serene')
        if sereneIcon then
            local tooltip
            if serene then
                tooltip = "You are serene.\n\n" ..
                          "You remain serene if no more than 5 monsters or characters are directly beside you,\n" ..
                          "and if no party members are within your sight."
            else
                tooltip = "You are not serene.\n\n" ..
                          "You lose serenity if more than 5 monsters or characters are directly beside you,\n" ..
                          "or if any party members are visible."
            end
            sereneIcon:setTooltip(tooltip)
            sereneIcon:setOn(serene)
        end
    end
end

function StatsBar.onVocationChange(localPlayer, vocation, oldVocation)
    isWarriorVocation = vocation == VocationsClient.Knight or vocation == VocationsClient.EliteKnight or
                        vocation == VocationsClient.Paladin or vocation == VocationsClient.RoyalPaladin or
                        vocation == VocationsClient.Monk or vocation == VocationsClient.ExaltedMonk
    modules.game_healthcircle.checkMonkVocation()
    local statsBars = StatsBar.getAllStatsBarWithPosition()
    local isMonk = localPlayer:isMonk()
    for _, barElement in ipairs(statsBars) do
        local monkStats = barElement:recursiveGetChildById('monkStats')
        if monkStats then
            if isMonk then
                monkStats:enable()
            else
                monkStats:disable()
            end
        end
    end
    StatsBar.reloadCurrentStatsBarQuickInfo()
end

-- Keeps the stats bar selectors on the options panel in sync with the state
-- that is currently applied. Always called with valid values, never with nil,
-- so the combobox handlers never read an empty selection back.
local function syncStatsBarSelectors()
    if modules.game_healthcircle and modules.game_healthcircle.setStatsBarOption then
        modules.game_healthcircle.setStatsBarOption(currentStats.dimension, currentStats.placement)
    end
end

function constructStatsBar(dimension, placement)
    local dimensionString = dimension:gsub("^%u", string.lower)
    StatsBar.updateCurrentStats(dimensionString, placement)

    if isVerticalPlacement(placement) then
        VerticalStatsBar.show(placement, dimensionString)
        syncStatsBarSelectors()
        StatsBar.initProficiencyTopBar()
        return
    end

    local dimensionOnPlacement = dimensionString:gsub("^%u", string.lower) .. "On" .. placement:gsub("^%l", string.upper)
    local statsBar = statsBars["statsBar" .. placement:gsub("^%l", string.upper)]

    if statsBar[dimensionOnPlacement] then
        statsBar:setHeight(statsBarsDimensions[dimension].height)
        statsBar[dimensionOnPlacement]:setHeight(statsBarsDimensions[dimension].height)
        statsBar[dimensionOnPlacement]:show()
        statsBar[dimensionOnPlacement]:setPhantom(false)
        statsBar[dimensionOnPlacement].health = statsBar[dimensionOnPlacement]:getChildById('health')
        statsBar[dimensionOnPlacement].mana = statsBar[dimensionOnPlacement]:getChildById('mana')
        -- the large style has a bar for the shield, the others one bar with both
        statsBar[dimensionOnPlacement].manashield = statsBar[dimensionOnPlacement]:getChildById('manashield')
        statsBar[dimensionOnPlacement].manaAndShield = statsBar[dimensionOnPlacement]:getChildById('manaAndShield')
        statsBar[dimensionOnPlacement].skills = statsBar[dimensionOnPlacement]:getChildById('skills')

        reloadSkillsTab(statsBar[dimensionOnPlacement].skills, statsBar[dimensionOnPlacement])
        StatsBar.reloadCurrentStatsBarQuickInfo()

        syncStatsBarSelectors()

        StatsBar.initProficiencyTopBar()
    else
        print("No stats bar found for:", dimensionOnPlacement .. " on constructStatsBar()")
    end
end

function StatsBar.updateCurrentStats(dimension, placement)
    if dimension then
        currentStats.dimension = dimension
        if dimension ~= 'hide' then
            -- restored by "Show Customisable Status Bars"
            g_settings.set('statsbar_last_dimension', dimension)
        end
    end

    if placement then
        currentStats.placement = placement
    end

    -- Persist immediately, the in-memory state is never re-read from the
    -- settings on a change request, so it can't be rolled back by a later load.
    StatsBar.saveSettings()
end

-- order used by the official menu
local POSITION_OPTIONS = { 'Top', 'Left', 'Right', 'Bottom' }
local STYLE_OPTIONS = { 'Compact', 'Default', 'Large', 'Parallel' }
local MENU_WIDTH = 269
local MENU_SEPARATOR_MARGIN = 3

local function addMenuSeparator(menu)
    menu:addSeparator()
    local separator = menu:getLastChild()
    separator:setMarginTop(MENU_SEPARATOR_MARGIN)
    separator:setMarginBottom(MENU_SEPARATOR_MARGIN)
end

local function openDropMenu(mousePos)
    if currentStats.dimension == 'hide' then
        return
    end

    local menu = g_ui.createWidget('StatusBarMenu')
    menu:setGameMenu(true)

    local dimension = currentStats.dimension
    local placement = currentStats.placement

    for _, position in ipairs(POSITION_OPTIONS) do
        if position:lower() ~= placement then
            menu:addOption(tr('Switch to ' .. position .. ' Position'), function()
                StatsBar.updateStatsBarOption(dimension, position:lower())
            end)
        end
    end

    addMenuSeparator(menu)
    for _, style in ipairs(STYLE_OPTIONS) do
        if style:lower() ~= dimension then
            menu:addOption(tr('Switch to ' .. style .. ' Style'), function()
                StatsBar.updateStatsBarOption(style:lower(), placement)
            end)
        end
    end

    addMenuSeparator(menu)
    for _, skillTuple in ipairs(skillsTuples) do
        local setting = 'top_statsbar_' .. skillTuple.key
        menu:addCheckBox(tr('Show ' .. skillTuple.name), g_settings.getBoolean(setting), function(_, checked)
            g_settings.set(setting, checked)
            StatsBar.updateStatsBarOption(dimension, placement)
        end)
    end

    addMenuSeparator(menu)
    menu:addCheckBox(tr('Show Customisable Status Bars'), true, function()
        StatsBar.updateStatsBarOption('hide', placement)
    end)
    local healthInfo = modules.game_healthinfo
    menu:addCheckBox(tr('Show Status Bars'), healthInfo.isStatusBarsShown(), function(_, checked)
        healthInfo.setStatusBarsShown(checked)
    end)

    menu:setWidth(MENU_WIDTH)
    menu:display(mousePos)
end

local function onStatsMousePress(tab, mousePos, mouseButton)
    if mouseButton == MouseRightButton then
        openDropMenu(mousePos)
        return true
    end
end

function StatsBar.reloadCurrentTab()
    if currentStats.dimension == "hide" or currentStats.placement == "hide" then
        return
    end

    local dimension = currentStats.dimension:gsub("^%l", string.upper)

    if statsBarsDimensions[dimension] then
        return constructStatsBar(dimension, currentStats.placement)
    else
        print("No stats bars dimensions found: ", dimension, " on reloadCurrentTab()")
        return
    end
end

-- height of the two arrows that open and close the side panels
local SIDE_ARROWS_HEIGHT = 54

function StatsBar.updateSideColumns()
    if not statsBarTop then
        return
    end

    local missing = math.max(0, SIDE_ARROWS_HEIGHT - statsBarTop:getHeight())
    local interface = modules.game_interface
    -- on the side of a vertical status bar the arrows are over that bar
    local placement = currentStats.dimension ~= 'hide' and currentStats.placement or nil
    -- padding, not margin: the column keeps its background up to the top bar
    interface.getLeftActionPanel():setPaddingTop(1 + (placement == 'left' and 0 or missing))
    interface.getRightActionPanel():setPaddingTop(placement == 'right' and 0 or missing)
end

-- Applies a dimension/placement request. The in-memory state is the source of
-- truth, it is persisted right away (same behaviour as client_options setOption)
-- and never re-read from the settings, so a change request can't be discarded.
function StatsBar.updateStatsBarOption(dimension, placement)
    if dimension or placement then
        StatsBar.updateCurrentStats(dimension, placement)
    end

    StatsBar.hideAll()

    if currentStats.dimension == "hide" or currentStats.placement == "hide" then
        syncStatsBarSelectors()
        StatsBar.updateSideColumns()
        return
    end

    StatsBar.reloadCurrentTab()
    StatsBar.updateSideColumns()
end

local function getSettingOrDefault(setting, default)
    local value = g_settings.getString(setting)
    return value ~= "" and value or default
end

local function setSetting(setting, value)
    g_settings.set(setting, value)
end

local function isValidDimension(dimension)
    if dimension == "hide" then
        return true
    end
    return statsBarsDimensions[dimension:gsub("^%l", string.upper)] ~= nil
end

local function isValidPlacement(placement)
    if isVerticalPlacement(placement) then
        return true
    end
    for _, knownPlacement in ipairs(statsBarsPlacements) do
        if placement == knownPlacement:lower() then
            return true
        end
    end
    return false
end

function StatsBar.loadSettings()
    local dimension = getSettingOrDefault('statsbar_dimension', DEFAULT_DIMENSION)
    local placement = getSettingOrDefault('statsbar_placement', DEFAULT_PLACEMENT)

    -- fall back to the defaults when the stored values are not known anymore
    if not isValidDimension(dimension) then
        dimension = DEFAULT_DIMENSION
    end
    if not isValidPlacement(placement) then
        placement = DEFAULT_PLACEMENT
    end

    currentStats = {
        dimension = dimension,
        placement = placement
    }
end

function StatsBar.saveSettings()
    setSetting('statsbar_dimension', currentStats.dimension)
    setSetting('statsbar_placement', currentStats.placement)
end

function StatsBar.OnGameEnd()
    StatsBar.saveSettings()
    StatsBar.hideAll()

    modules.game_inventory.getIconsPanelOn():destroyChildren()
    modules.game_inventory.getIconsPanelOff():destroyChildren()

    StatsBar.destroyAllIcons()
end

function StatsBar.OnGameStart()
    StatsBar.loadSettings()
    StatsBar.reloadCurrentTab()
    syncStatsBarSelectors()
    StatsBar.updateSideColumns()

    -- Initialize proficiency topbar widget
    StatsBar.initProficiencyTopBar()
end

local function applyProficiencyLayout(bar, enabled)
    local layout = proficiencyLayouts[bar:getId()]
    if not layout then
        return
    end

    for widgetId, props in pairs(enabled and layout.on or layout.off) do
        local widget = bar:getChildById(widgetId)
        if widget then
            if props.right then
                widget:addAnchor(AnchorRight, props.right, AnchorLeft)
            end
            if props.marginLeft then
                widget:setMarginLeft(props.marginLeft)
            end
            if props.marginRight then
                widget:setMarginRight(props.marginRight)
            end
            if props.width then
                widget:setWidth(props.width)
            end
        end
    end
end

-- The compact, default and parallel bars keep the proficiency widget and the
-- condition icons centered as one group. Without a weapon (and always on the
-- compact bar) only the small button is left.
local PROFICIENCY_BUTTON_WIDTH = 13
local PROFICIENCY_BAR_WIDTH = 113

function StatsBar.layoutProficiency(hasWeapon)
    for _, bar in ipairs(StatsBar.getAllStatsBarWithPosition()) do
        local name = bar:getId()
        if not name:find('^large') then
            local widget = bar:getChildById('proficiencyTopBar')
            local icons = bar:getChildById('icons')
            local wide = hasWeapon and not name:find('^compact')
            local width = wide and PROFICIENCY_BAR_WIDTH or PROFICIENCY_BUTTON_WIDTH
            widget:setWidth(width)
            icons:setMarginLeft(math.floor((width + widget:getMarginRight()) / 2) + 1)
        end
    end
end

-- Initialize proficiency top bar widget
function StatsBar.initProficiencyTopBar()
    local enabled = true
    local currentBar = StatsBar.getCurrentStatsBarWithPosition()

    for _, bar in ipairs(StatsBar.getAllStatsBarWithPosition()) do
        local profWidget = bar:getChildById('proficiencyTopBar')
        if profWidget then
            profWidget:setVisible(enabled and bar == currentBar)
        end

        local proficiencyIcon = bar:getChildById('proficiencyIcon')
        if proficiencyIcon then
            proficiencyIcon:setVisible(enabled)
        end

        applyProficiencyLayout(bar, enabled)
    end

    local player = g_game.getLocalPlayer()
    StatsBar.layoutProficiency(player and player:getInventoryItem(InventorySlotLeft) ~= nil)

    if enabled and currentBar and modules.game_proficiency then
        modules.game_proficiency.updateTopBarProficiency()
    end
end

function createStatsBarWidgets(statsBar)
    -- This method will create the widgets based on the statsBar, statsBarsPlacements and statsBarsDimensions tables.
    local widget = statsBar
    for _, placement in ipairs(statsBarsPlacements) do
        for dimension, _ in pairs(statsBarsDimensions) do
            local elementName = tostring(dimension):gsub("^%u", string.lower) .. "On" .. placement
            widget[elementName] = statsBar:getChildById(elementName)
        end
    end
    widget.onMousePress = onStatsMousePress
    return widget
end

function StatsBar.init()
    g_settings.setDefault('top_statsbar_experience', true)

    statsBarTop = modules.game_interface.getGameTopStatsBar()
    statsBarBottom = modules.game_interface.getGameBottomStatsBar()

    statsBars = {
        statsBarTop = statsBarTop,
        statsBarBottom = statsBarBottom
    }

    if not statsBarTop then
        return
    end

    if not statsBarBottom then
        return
    end

    -- Create widgets based on statsBars table.
    for _, statBar in pairs(statsBars) do
        statBar = createStatsBarWidgets(statBar)
    end

    statsBarDeepInfo = {
        onExperienceChange = StatsBar.reloadCurrentStatsBarDeepInfo,
        onLevelChange = StatsBar.reloadCurrentStatsBarDeepInfo,
        onHealthChange = StatsBar.reloadCurrentStatsBarQuickInfo,
        onManaChange = StatsBar.reloadCurrentStatsBarQuickInfo,
        onManaShieldChange = StatsBar.reloadCurrentStatsBarQuickInfo,
        onMagicLevelChange = StatsBar.reloadCurrentStatsBarDeepInfo,
        onBaseMagicLevelChange = StatsBar.reloadCurrentStatsBarDeepInfo,
        onSkillChange = StatsBar.reloadCurrentStatsBarDeepInfo,
        onBaseSkillChange = StatsBar.reloadCurrentStatsBarDeepInfo,
        onStatesChange = StatsBar.reloadCurrentStatsBarQuickInfo_state,
        onHarmonyChange = StatsBar.onHarmonyChange,
        onSereneChange = StatsBar.onSereneChange,
        onVocationChange = StatsBar.onVocationChange
    }

    VerticalStatsBar.init(modules.game_interface.getRootPanel(), onStatsMousePress)
    StatsBar.hideAll()
    connect(LocalPlayer, statsBarDeepInfo)
    connect(g_game, {
        onGameStart = StatsBar.OnGameStart,
        onGameEnd = StatsBar.OnGameEnd
    })
end

function StatsBar.hideAll()
    VerticalStatsBar.hideAll()
    -- This iterates between the tables: statsBar -> statsBarsPlacements -> statsBarsDimensions
    -- And hides all the stats bars based on these tables.
    for _, bar in pairs(statsBars) do
        for _, placement in pairs(statsBarsPlacements) do
            for dimension, _ in pairs(statsBarsDimensions) do
                local key = tostring(dimension):lower() .. "On" .. placement
                if bar[key] and bar[key].skills then
                    bar[key].skills:destroyChildren()
                    bar[key].skills:setHeight(0)
                    bar[key]:setHeight(0)
                    bar[key]:hide()
                end
            end
        end
        bar:setHeight(0)
    end
end

function StatsBar.destroyAllIcons()
    for _, panel in ipairs(VerticalStatsBar.getIconsPanels()) do
        panel:destroyChildren()
    end
    -- This iterates between the tables: statsBar -> statsBarsPlacements -> statsBarsDimensions
    -- And destroy all icons based on these tables.
    for _, bar in pairs(statsBars) do
        for _, placement in pairs(statsBarsPlacements) do
            for dimension, _ in pairs(statsBarsDimensions) do
                local key = tostring(dimension):lower() .. "On" .. placement
                if bar[key] and bar[key].skills then
                    bar[key].icons:destroyChildren()
                end
            end
        end
        bar:setHeight(0)
    end
end

function StatsBar.destroyAllBars()
    -- This iterates between the tables: statsBars
    -- And destroy all bars based on these tables.
    for _, bar in pairs(statsBars) do
        bar:destroy()
    end
end

function StatsBar.terminate()
    StatsBar.saveSettings()

    disconnect(LocalPlayer, statsBarDeepInfo)
    disconnect(g_game, {
        onGameStart = StatsBar.OnGameStart,
        onGameEnd = StatsBar.OnGameEnd
    })

    VerticalStatsBar.terminate()
    StatsBar.destroyAllBars()
end

function StatsBar.onHungryChange(regenerationTime, alert)
    local contents = getStatsBarsIconContent()
    local info = Icons[PlayerStates.Hungry]
    if regenerationTime <= alert then
        for _, contentData in ipairs(contents) do
            local icon = contentData.content:getChildById(info.id)
            if not icon then
                icon = g_ui.createWidget('ConditionWidget', contentData.content)
                icon:setId(info.id)
                icon:setImageSource("/images/game/states/player-state-flags")
                icon:setImageClip(((info.clip - 1) * 9) .. ' 0 9 9')
                icon:setTooltip(info.tooltip)
                icon:setImageSize(tosize("9 9"))
                if contentData.loadIconTransparent then
                    icon:setMarginTop(5)
                end
            end
        end
    else
        for _, contentData in ipairs(contents) do
            local icon = contentData.content:getChildById(info.id)
            if icon then
                icon:destroy()
                icon = nil
            end
        end
    end
end

function StatsBar.getHeight()
    if currentStats.dimension == 'hide' or not statsBarTop then
        return 0
    end
    if statsBarTop:isVisible() then
        return statsBarTop:getHeight()
    else
        return 0
    end
end
