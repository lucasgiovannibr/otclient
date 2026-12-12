local bottomMenu
local calendarWindow
local activeScheduleEvent
local upcomingScheduleEvent
local calendarCurrentMonth
local calendarPrevButton
local calendarNextButton
local calendarCurrentDate
local showOffWindow
local hintCache = {}
local lastHintText

local eventSchedulerTimestamp
local eventSchedulerCalendar
-- the events of the web service in the order they are shown, nil until it answers
local scheduledEvents
-- month shown in the calendar, counted from the current one
local calendarMonthOffset = 0

local boostedWindow
local monsterOutfit
local monsterImage
local bossOutfit
local bossImage

local CREATURE_BONUS_TEXT = "Today's boosted creature: %s\n\nBoosted creatures yield more experience\npoints, carry more loot than usual and\nrespawn at a faster rate."
local BOSS_BONUS_TEXT = "Today's boosted boss: %s\n\nBoosted bosses contain more loot and\ncount more kills for your Bosstiary."

local default_info = {
    -- hint 1
    {
        image = "images/randomhint",
        Title = "Enabling Boosted Creature Panel",
        description = "Boosted creatures panel requires configuring a webservice (init.lua) and having the assets of the selected client version installed.\n\nFor more hints, visit:\t\t https://github.com/mehah/otclient/wiki"
    },

    -- hint 2
    -- {image = "image of label", Title = "title", description = "your hint here"},
}

function init()
    g_ui.importStyle('calendar')
    bottomMenu = g_ui.displayUI('bottommenu')

    calendarWindow = g_ui.createWidget('CalendarGrid', rootWidget)
    calendarCurrentMonth = calendarWindow:recursiveGetChildById('calendarCurrentMonth')
    calendarCurrentDate = calendarWindow:recursiveGetChildById('calendarCurrentDate')
    calendarPrevButton = calendarWindow:recursiveGetChildById('calendarPrevButton')
    calendarNextButton = calendarWindow:recursiveGetChildById('calendarNextButton')
    calendarWindow:hide()

    showOffWindow = bottomMenu:recursiveGetChildById('showOffWindow')
    showOffWindow.title = showOffWindow:recursiveGetChildById('showOffWindowText')
    local contents = showOffWindow:getChildById('contentsPanel')
    contents:setMarginLeft(5)
    contents:setMarginTop(18)
    contents:setMarginRight(4)
    activeScheduleEvent = bottomMenu:recursiveGetChildById('activeScheduleEvent')
    upcomingScheduleEvent = bottomMenu:recursiveGetChildById('upcomingScheduleEvent')
    activeScheduleEvent:setDay({ today = true, visibleMonth = true })
    upcomingScheduleEvent:setDay({})
    boostedWindow = bottomMenu:recursiveGetChildById('boostedWindow')
    monsterOutfit = boostedWindow:recursiveGetChildById('creature')
    bossOutfit = boostedWindow:recursiveGetChildById('boss')

--  if not Services.status and default_info then
    if default_info then
        math.randomseed(os.time())
        local randomItem = default_info[math.random(1, #default_info)]
        setHint({ title = tr(randomItem.Title), text = tr(randomItem.description), image = randomItem.image })
        monsterOutfit:setVisible(false)
        bossOutfit:setVisible(false)

        monsterImage = boostedWindow:recursiveGetChildById('monsterImage')
        bossImage = boostedWindow:recursiveGetChildById('bossImage')

        monsterImage:setImageSource("/images/icons/icon-questionmark")
        monsterImage:setVisible(true)
        bossImage:setImageSource("/images/icons/icon-questionmark")
        bossImage:setVisible(true)
    end
    if g_game.isOnline() then
        hide()
    else
        addEvent(refreshHint)
    end
end

function terminate()
    bottomMenu:destroy()
    bottomMenu = nil
    calendarWindow:destroy()
end

function hide()
    bottomMenu:hide()
    bottomMenu:lower()

    if not calendarWindow:isHidden() then
        onClickCloseCalendar()
    end
end

function show()
    local wasHidden = not bottomMenu:isVisible()
    bottomMenu:show()
    bottomMenu:raise()
    bottomMenu:focus()

    -- a new hint every time the login screen comes back
    if wasHidden then
        refreshHint()
    end
end

-- @ Hints (the left window)
-- Same format as the official hints.json: [{ title, richText, displayAfter?, displayUntil? }].
-- richText is a small HTML table with the picture and the text; the dates are unix times.

local HINT_ROW_HEIGHT = 80
local HINT_IMAGE_MAX = 96
local HINT_IMAGE_GAP = 3

local ENTITIES = { amp = '&', lt = '<', gt = '>', quot = '"', apos = "'", nbsp = ' ' }
-- punctuation outside Latin-1, as UTF-8 bytes
local PUNCTUATION = {
    ['\226\128\152'] = "'", ['\226\128\153'] = "'", ['\226\128\156'] = '"', ['\226\128\157'] = '"',
    ['\226\128\147'] = '-', ['\226\128\148'] = '-', ['\226\128\166'] = '...'
}

-- the client fonts are Latin-1 and the web sends UTF-8
local function toLatin1(text)
    text = text:gsub('\226\128[\128-\191]', PUNCTUATION)
    text = text:gsub('([\194\195])([\128-\191])', function(lead, rest)
        return string.char((lead:byte() - 194) * 64 + rest:byte())
    end)
    return text
end

local function decodeEntities(text)
    return (text:gsub('&(#?)(%w+);', function(isNumber, name)
        if isNumber == '' then
            return ENTITIES[name]
        end
        local code = tonumber(name:match('^[xX](%x+)$') or '', 16) or tonumber(name)
        if code and code < 256 then
            return string.char(code)
        end
    end))
end

local function parseHint(entry)
    if type(entry) ~= 'table' or type(entry.title) ~= 'string' or type(entry.richText) ~= 'string' then
        return nil
    end

    local html = entry.richText
    local tag = html:match('<[iI][mM][gG][^>]*>') or ''
    local text = html:gsub('<[iI][mM][gG][^>]*>', '')
    text = text:gsub('[\r\n\t ]+', ' ')
    text = text:gsub('<[bB][rR]%s*/?>', '\n')
    text = text:gsub('</[pP]>%s*<[pP][^>]*>', '\n\n')
    text = text:gsub('<[^>]+>', '')
    text = decodeEntities(toLatin1(text))
    text = text:gsub(' *\n *', '\n'):match('^%s*(.-)%s*$')

    return {
        title = decodeEntities(toLatin1(entry.title)),
        text = text,
        image = tag:match('src%s*=%s*"([^"]+)"') or tag:match("src%s*=%s*'([^']+)'"),
        width = tonumber(tag:match('width%s*=%s*["\']?(%d+)')),
        height = tonumber(tag:match('height%s*=%s*["\']?(%d+)'))
    }
end

-- hints of the current period, already parsed
local function availableHints()
    local now = os.time()
    local list = {}
    for _, entry in ipairs(hintCache) do
        local hint = parseHint(entry)
        if hint then
            local after, till = tonumber(entry.displayAfter), tonumber(entry.displayUntil)
            if (not after or now >= after) and (not till or now <= till) then
                table.insert(list, hint)
            end
        end
    end
    return list
end

-- hint: { title, text, image?, width?, height? }
function setHint(hint)
    local panel = showOffWindow:getChildById('contentsPanel')
    panel:destroyChildren()
    showOffWindow:getChildById('miniwindowScrollBar'):setValue(0)

    local widget = g_ui.createWidget('ShowOffWidget', panel)
    local image = widget:getChildById('image')
    local description = widget:getChildById('description')
    -- no tr() here: texts from the web may contain '%'
    showOffWindow.title:setText(hint.title)
    description:setText(hint.text)

    local imageWidth, imageHeight = 0, 0

    -- picture and text side by side, centred on each other; long texts scroll
    local function fit()
        if widget:isDestroyed() then
            return
        end
        local textLeft = imageWidth > 0 and imageWidth + HINT_IMAGE_GAP or HINT_IMAGE_GAP
        description:setMarginLeft(textLeft)

        -- the text edit only measures what is visible, so a hidden label does the measuring
        local probe = g_ui.createWidget('Label', rootWidget)
        probe:setVisible(false)
        probe:setFont(description:getFont())
        probe:setWidth(panel:getWidth() - textLeft)
        probe:setTextWrap(true)
        probe:setText(hint.text)
        local textHeight = probe:getTextSize().height
        probe:destroy()

        local rowHeight = math.max(HINT_ROW_HEIGHT, imageHeight, textHeight + 6)
        image:setSize({ width = imageWidth, height = imageHeight })
        image:setMarginTop(math.floor((rowHeight - imageHeight) / 2))
        description:setMarginTop(math.floor((rowHeight - textHeight) / 2))
        description:setHeight(textHeight + 6)
        widget:setHeight(rowHeight)
        -- resizing a child does not tell the scroll area by itself
        panel:updateLayout()
        panel:updateScrollBars()
    end

    -- the picture keeps its own size, unless the hint gives one
    local function showImage(source)
        image:setImageSource(source)
        local width = hint.width or image:getImageTextureWidth()
        local height = hint.height or image:getImageTextureHeight()
        local scale = math.min(1, HINT_IMAGE_MAX / math.max(width, height, 1))
        imageWidth, imageHeight = math.floor(width * scale), math.floor(height * scale)
        fit()
    end

    -- the width is only known after the layout
    addEvent(function()
        if widget:isDestroyed() then
            return
        end
        fit()

        local source = hint.image
        if not source then
            return
        end
        if source:sub(1, 4):lower() ~= 'http' then
            showImage(source)
            return
        end
        HTTP.downloadImage(source, function(path, err)
            if err then
                g_logger.warning('HTTP error: ' .. err .. ' - ' .. source)
            elseif not widget:isDestroyed() then
                showImage(path)
            end
        end)
    end)
end

local function showRandomHint()
    local list = availableHints()
    if #list == 0 then
        return
    end

    local index = math.random(1, #list)
    if #list > 1 and list[index].text == lastHintText then
        index = index % #list + 1
    end
    lastHintText = list[index].text
    setHint(list[index])
end

-- downloads hints.json and shows one at random; on failure the last good list is used
function refreshHint()
    if not Services or not Services.hints or Services.hints == '' then
        return
    end

    HTTP.get(Services.hints, function(data, err)
        if not bottomMenu then
            return
        end
        local ok, list = false, nil
        if not err then
            ok, list = pcall(json.decode, data)
        end
        if ok and type(list) == 'table' then
            hintCache = list
        else
            g_logger.warning('[hints] Could not read ' .. Services.hints)
        end
        showRandomHint()
    end)
end

-- @ Calendar/Events scheduler
-- The month grid and the two columns of the login screen are TibiaCalendarDay (data/styles/components/calendar.otui).

local MONTHS = { 'January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October',
    'November', 'December' }
-- how far the arrows go, in months from the current one
local FIRST_MONTH_OFFSET = -1
local LAST_MONTH_OFFSET = 11
local MARKER_SEASONAL = 0

-- noon of a day, so that adding 86400 never skips or repeats one
local function noonOf(timestamp)
    local date = os.date('*t', timestamp)
    return os.time({ year = date.year, month = date.month, day = date.day, hour = 12 })
end

local function dayKey(timestamp)
    return os.date('%Y%m%d', timestamp)
end

-- events of the web service with the official keys, the lower displaypriority on top and then by name
local function sortedEvents(events)
    local list = {}
    for _, info in ipairs(events or {}) do
        local first, last = tonumber(info.startdate), tonumber(info.enddate)
        if first and last and first > 0 and last >= first then
            local marker
            if type(info.markertype) == 'number' then
                marker = math.max(0, math.floor(info.markertype))
            elseif info.isseasonal == true or info.isseasonal == 1 then
                -- our web service (events.json of Canary) still has the key from before markertype
                marker = MARKER_SEASONAL
            end
            table.insert(list, {
                name = info.name or '',
                description = info.description or '',
                primary = info.colorlight,
                secondary = info.colordark,
                priority = math.max(0, tonumber(info.displaypriority) or 0),
                marker = marker,
                first = noonOf(first),
                last = noonOf(last)
            })
        end
    end
    table.sort(list, function(a, b)
        if a.priority ~= b.priority then
            return a.priority < b.priority
        end
        return a.name < b.name
    end)
    return list
end

-- "Name:" underlined, the description and an empty line between the events
local function eventsToolTip(events)
    local list = {}
    for index, event in ipairs(events) do
        if index > 1 then
            table.insert(list, { cells = {} })
        end
        table.insert(list, { header = event.name .. ':', info = event.description })
    end
    return list
end

-- what a TibiaCalendarDay shows: an event with a marker is only an icon (one for each type), the others are a line
-- and every line has the tooltip of the whole day
local function dayData(events)
    local lines, byType = {}, {}
    for _, event in ipairs(events) do
        if event.marker then
            byType[event.marker] = byType[event.marker] or {}
            table.insert(byType[event.marker], event)
        else
            table.insert(lines, event)
        end
    end
    local types, markers = {}, {}
    for markerType in pairs(byType) do
        table.insert(types, markerType)
    end
    table.sort(types)
    for _, markerType in ipairs(types) do
        table.insert(markers, { type = markerType, tooltip = eventsToolTip(byType[markerType]) })
    end
    return { events = lines, markers = markers, tooltip = eventsToolTip(lines) }
end

local function eventsOfDay(noon)
    local key, events = dayKey(noon), {}
    for _, event in ipairs(scheduledEvents or {}) do
        local firstKey, lastKey = dayKey(event.first), dayKey(event.last)
        if firstKey <= key and key <= lastKey then
            local entry = table.copy(event)
            entry.mark = key == firstKey or key == lastKey
            table.insert(events, entry)
        end
    end
    return events
end

local function isAfterServerSave(now)
    local date = os.date('*t', now)
    return now >= ServerTime.saveOf(date.year, date.month, date.day)
end

-- login screen. Active: running at this moment, an event starts and ends at the server save of its days.
-- Upcoming: the events of the next day that has any starting
function getLoginEvents(now)
    local today, saved = dayKey(now), isAfterServerSave(now)
    local active, upcoming, nextStart = {}, {}, nil
    for _, event in ipairs(scheduledEvents or {}) do
        local firstKey, lastKey = dayKey(event.first), dayKey(event.last)
        local started = firstKey < today or firstKey == today and saved
        local ended = lastKey < today or lastKey == today and saved
        if started and not ended then
            table.insert(active, event)
        elseif not started and (not nextStart or firstKey < nextStart) then
            nextStart = firstKey
        end
    end
    for _, event in ipairs(scheduledEvents or {}) do
        local firstKey = dayKey(event.first)
        if firstKey == nextStart and (firstKey > today or not saved) then
            table.insert(upcoming, event)
        end
    end
    return active, upcoming
end

function reloadEventsSchedulerCurrentPage()
    local today = os.date('*t')
    -- os.time takes care of months outside 1..12
    local month = os.date('*t', os.time({ year = today.year, month = today.month + calendarMonthOffset, day = 1,
        hour = 12 }))
    -- no highlight on today: the official window compares noon with midnight, so it never happens (seen in its prints)
    calendarWindow.calendar:setMonth(month.year, month.month, function(noon)
        return dayData(eventsOfDay(noon))
    end)

    calendarCurrentMonth:setText(tr(MONTHS[month.month]) .. ' ' .. month.year)
    calendarPrevButton:setEnabled(calendarMonthOffset > FIRST_MONTH_OFFSET)
    calendarNextButton:setEnabled(calendarMonthOffset < LAST_MONTH_OFFSET)
end

function onClickOnCalendar()
    -- nothing to show before the web service answers
    if not scheduledEvents then
        return
    end

    calendarMonthOffset = 0
    reloadEventsSchedulerCurrentPage()
    calendarWindow:show()
    calendarWindow:raise()
    calendarWindow:focus()
    local root = calendarWindow:getParent()
    calendarWindow:setPosition({
        x = math.floor((root:getWidth() - calendarWindow:getWidth()) / 2),
        y = math.floor((root:getHeight() - calendarWindow:getHeight()) / 2)
    })
end

function onClickCloseCalendar()
    calendarWindow:hide()
    calendarWindow:lower()
end

function setEventsSchedulerTimestamp(time)
    eventSchedulerTimestamp = time
    calendarCurrentDate:setText(os.date("%Y-%m-%d, %H:%M CET", eventSchedulerTimestamp))
end

function reloadEventsSchedulerCalender()
    scheduledEvents = sortedEvents(eventSchedulerCalendar)

    local active, upcoming = getLoginEvents(os.time())
    local data = dayData(active)
    data.today, data.visibleMonth = true, true
    activeScheduleEvent:setDay(data)
    upcomingScheduleEvent:setDay(dayData(upcoming))

    if calendarWindow:isVisible() then
        reloadEventsSchedulerCurrentPage()
    end
end

function setEventsSchedulerCalender(calender)
    eventSchedulerCalendar = calender
    reloadEventsSchedulerCalender()
end

function onClickOnPreviousCalendar()
    if calendarMonthOffset > FIRST_MONTH_OFFSET then
        calendarMonthOffset = calendarMonthOffset - 1
        reloadEventsSchedulerCurrentPage()
    end
end

function onClickOnNextCalendar()
    if calendarMonthOffset < LAST_MONTH_OFFSET then
        calendarMonthOffset = calendarMonthOffset + 1
        reloadEventsSchedulerCurrentPage()
    end
end

-- (internal)
-- set creature/boss to boosted slot
local function applyToBoostedSlot(raceId, outfitWidget, imageWidget, fileName, tooltipText)
    -- check if raceId was provided in the JSON response
    if not raceId then
        return
    end

    -- fetch race data
    local raceData = g_things.getRaceData(raceId)

    -- check if race id is present in the staticdata
    if raceData.raceId == 0 then
        local msg = string.format("[%s] Creature with race id %s was not found.", fileName,tostring(raceId))
        g_logger.warning(msg)
        return
    end

    -- apply to selected widget
    outfitWidget:setOutfit(raceData.outfit)
    outfitWidget:getCreature():setStaticWalking(1000)
    outfitWidget:setVisible(true)
    imageWidget:setVisible(false)
    outfitWidget:setTooltip(tr(tooltipText, raceData.name or "Unknown"))
end

function setBoostedCreatureAndBoss(data)
    if not modules.game_things.isLoaded() then
        return
    end

    -- file name for error reporting
    local fileName = debug.getinfo(1, "S").source -- current file name - bottommenu.lua

    -- boosted creature
    -- before bosstiary was introduced, the webservice was sending creature race in 'raceid' field
    -- after bosstiary was added, it was changed to 'creatureraceid'
    -- this 'or' statement ensures backwards compatibility
    applyToBoostedSlot(data.creatureraceid or data.raceid, monsterOutfit, monsterImage, fileName, CREATURE_BONUS_TEXT)

    -- boosted boss
    applyToBoostedSlot(data.bossraceid, bossOutfit, bossImage, fileName, BOSS_BONUS_TEXT)
end
