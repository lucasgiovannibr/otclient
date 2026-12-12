-- Calendar offline tests: TibiaCalendarDay and TibiaCalendar (data/styles/components/calendar.otui,
-- modules/corelib/ui/uitibiacalendar.lua) with the formulas of the official TibiaCalendarDay.qml, and the Event
-- Schedule (window and login columns) that uses them. The calendar of the Character Auction is in charactertradewindow.
--   powershell -File tools\run_lua_tests.ps1 -Suite calendarday
-- Each result goes to the log as "LUATEST PASS|FAIL <name>". Nothing here talks to a server.

local passed, failed = 0, 0
local root

local function report(name, ok, detail)
    if ok then
        passed = passed + 1
        g_logger.info('LUATEST PASS ' .. name)
    else
        failed = failed + 1
        g_logger.info('LUATEST FAIL ' .. name .. ' ' .. tostring(detail or ''))
    end
end

local function eq(actual, expected, label)
    if actual ~= expected then
        error((label or 'value') .. ': expected ' .. tostring(expected) .. ', got ' .. tostring(actual), 2)
    end
end

local function test(name, fn)
    local ok, err = pcall(fn)
    report(name, ok, err)
end

local DAY = 86400

local function newDay(width, height)
    local day = g_ui.createWidget('TibiaCalendarDay', root)
    day:setSize({ width = width or 107, height = height or 69 })
    return day
end

local function events(count)
    local list = {}
    for i = 1, count do
        list[i] = { name = 'Event ' .. i, primary = '#112233', secondary = '#445566', mark = i == 1 }
    end
    return list
end

local function visibleRows(day)
    local count = 0
    for _, row in ipairs(day.eventRows) do
        count = count + (row:isExplicitlyVisible() and 1 or 0)
    end
    return count
end

local function serverEvent(name, from, to, priority, marker, extra)
    local date = os.date('*t')
    local noon = os.time({ year = date.year, month = date.month, day = date.day, hour = 12 })
    local event = { name = name, description = name .. ' text', startdate = noon + from * DAY, enddate = noon + to * DAY,
        displaypriority = priority, colorlight = '#4f713a', colordark = '#3a4f2a', markertype = marker }
    for key, value in pairs(extra or {}) do
        event[key] = value
    end
    return event
end

local function names(list)
    local result = {}
    for _, event in ipairs(list) do
        result[#result + 1] = event.name
    end
    return table.concat(result, ',')
end

local function run()
    root = g_ui.createWidget('UIWidget', rootWidget)
    root:setSize({ width = 800, height = 600 })
    local schedule = modules.client_bottommenu

    test('background: other month, visible month, today, selected', function()
        local day = newDay()
        for _, case in ipairs({ { {}, '#414141ff' }, { { visibleMonth = true }, '#484848ff' },
            { { visibleMonth = true, today = true }, '#585858ff' }, { { selected = true }, '#585858ff' } }) do
            day:setDay(case[1])
            eq(colortostring(day:getBackgroundColor()), case[2])
        end
    end)

    test('number: normal, today, selected, invalid and back', function()
        local day = newDay()
        for _, case in ipairs({ { { number = 7 }, '#c0c0c0ff' }, { { number = 7, today = true }, '#ffffffff' },
            { { number = 7, selected = true }, '#ffffffff' }, { { number = 7, valid = false }, '#707070ff' },
            { { number = 7 }, '#c0c0c0ff' } }) do
            day:setDay(case[1])
            eq(colortostring(day.number:getColor()), case[2])
        end
        eq(day:isEnabled(), true)
    end)

    test('events: color and text of the month and outside of it', function()
        local day = newDay()
        day:setDay({ number = 1, visibleMonth = true, events = events(2) })
        eq(colortostring(day.eventRows[1]:getBackgroundColor()), '#112233ff')
        eq(colortostring(day.eventRows[1]:getColor()), '#c0c0c0ff')
        eq(day.eventRows[1]:getText(), '*Event 1'); eq(day.eventRows[2]:getText(), 'Event 2')
        day:setDay({ number = 1, events = events(2) })
        eq(#day.eventRows, 2, 'the old lines are gone')
        eq(colortostring(day.eventRows[1]:getBackgroundColor()), '#445566ff')
        eq(colortostring(day.eventRows[1]:getColor()), '#909090ff')
    end)

    test('only the events that fit are shown (maxVisibleEvents)', function()
        local day = newDay(107, 69)
        day:setDay({ number = 1, events = events(6) })
        eq(visibleRows(day), 3, '69 px'); eq(#day.eventRows, 6)
        day:setHeight(68); day:onGeometryChange(); eq(visibleRows(day), 3, '68 px')
        day:setHeight(61); day:onGeometryChange(); eq(visibleRows(day), 2, '61 px')
        day:setDay({ events = events(6) }); eq(visibleRows(day), 3, 'without the number')
    end)

    test('place of the events, with and without the separator', function()
        local day = newDay()
        day:setDay({ number = 1, events = events(2) })
        eq(day.eventRows[1]:getMarginTop(), 17); eq(day.eventRows[2]:getMarginTop(), 33)
        eq(day.eventRows[1]:getMarginRight(), 2)
        day:setRightFrameVisible(false); day:updateLayout()
        eq(day.eventRows[1]:getMarginRight(), 0)
    end)

    test('a long name is cut inside the day', function()
        local day = newDay(107)
        day:setDay({ number = 1, events = { { name = 'A very long name that does not fit', primary = '#112233', secondary = '#112233' } } })
        local row = day.eventRows[1]
        eq(row:getText():sub(-3), '...')
        eq(row:getTextSize().width <= 104, true, 'width')
    end)

    test('markers: both pictures, an unknown type shows nothing', function()
        local day = newDay()
        day:setDay({ number = 1, markers = { { type = 0 }, { type = 1 }, { type = 9 } } })
        eq(#day.markerIcons, 2)
        eq(day.markerIcons[1]:getImageSource():find('seasonal') ~= nil, true)
        eq(day.markerIcons[2]:getImageSource():find('reward') ~= nil, true)
        eq(day.markerIcons[1]:getMarginLeft(), 13, 'as in the official print'); eq(day.markerIcons[1]:getMarginTop(), 3)
        eq(day.markerIcons[2]:getMarginLeft(), 29)
    end)

    test('day outside a calendar: margin of 2 around the markers', function()
        local day = newDay(112, 67)
        day:setEntryOfCalendar(false)
        day:setDay({ events = events(6) })
        eq(day.eventRows[1]:getMarginTop(), 2); eq(visibleRows(day), 4)
        day:setDay({ events = events(6), markers = { { type = 0 } } })
        eq(day.markerIcons[1]:getMarginLeft(), 2); eq(day.markerIcons[1]:getMarginTop(), 4)
        eq(day.eventRows[1]:getMarginTop(), 19); eq(visibleRows(day), 3)
    end)

    test('a click on an event is a click on the day', function()
        local day, clicks = newDay(), 0
        day.onClick = function(widget) eq(widget, day); clicks = clicks + 1 end
        day:setDay({ number = 1, events = events(1), markers = { { type = 0 } } })
        day.eventRows[1]:onClick({ x = 0, y = 0 }); day.markerIcons[1]:onClick({ x = 0, y = 0 })
        eq(clicks, 2)
    end)

    test('hand cursor only over a day that can be picked', function()
        local day = newDay()
        day:setPickable(false); day:onHoverChange(true); eq(day.cursorPushed or false, false)
        day:setPickable(true); day:onHoverChange(true)
        local pushed = day.cursorPushed or false
        day:setPickable(false); eq(day.cursorPushed or false, false, 'released')
        local options = modules.client_options
        eq(pushed, options.getOption('showAnimatedCursor') or options.getOption('nativeCursor') or false)
    end)

    local calendar
    test('calendar: 7 + 42 cells, the left over pixels go to the first ones', function()
        calendar = g_ui.createWidget('TibiaCalendar', root)
        calendar:setSize({ width = 747, height = 424 }); calendar:onGeometryChange()
        eq(#calendar.captions, 7); eq(#calendar.cells, 42)
        eq(calendar.cells[5]:getWidth(), 107); eq(calendar.cells[6]:getWidth(), 106)
        eq(calendar.cells[7]:getMarginLeft(), 641); eq(calendar.cells[7]:getMarginLeft() + calendar.cells[7]:getWidth(), 747)
        eq(calendar.cells[1]:getHeight(), 69); eq(calendar.cells[15]:getHeight(), 68)
        eq(calendar.cells[36]:getMarginTop() + calendar.cells[36]:getHeight(), 424)
        eq(calendar.captions[7].rightFrame:isExplicitlyVisible(), false)
        eq(calendar.cells[14].rightFrame:isExplicitlyVisible(), false)
        eq(calendar.cells[13].rightFrame:isExplicitlyVisible(), true)
    end)

    test('calendar: weeks start on Monday, months of any length', function()
        -- 2026-12-01 is a Tuesday; 2027-02-01 a Monday
        calendar:setMonth(2026, 12, function(noon) return { today = os.date('%d', noon) == '15' } end)
        eq(calendar.cells[1].number:getText(), '30'); eq(calendar.cells[2].number:getText(), '1')
        eq(calendar.cells[1]:isOn(), false); eq(calendar.cells[2]:isOn(), true); eq(calendar.cells[32]:isOn(), true)
        eq(calendar.cells[33]:isOn(), false); eq(calendar.cells[16]:isChecked(), true)
        calendar:setMonth(2027, 2, function() end)
        eq(calendar.cells[1].number:getText(), '1'); eq(calendar.cells[28].number:getText(), '28')
        eq(calendar.cells[16]:isChecked(), false)
    end)

    local window = rootWidget:recursiveGetChildById('calendarCurrentMonth'):getParent()
    local function todayCell()
        local date = os.date('*t')
        for _, cell in ipairs(window.calendar.cells) do
            if cell:isOn() and cell.number:getText() == tostring(date.day) then return cell end
        end
    end

    test('schedule: order by priority and name, markers without a line', function()
        schedule.setEventsSchedulerTimestamp(os.time())
        schedule.setEventsSchedulerCalender({ serverEvent('Zeta', -1, 1, 5), serverEvent('Beta', -1, 1, 5),
            serverEvent('Alpha', -1, 1, 9), serverEvent('First', 0, 1, 1), serverEvent('Season', -1, 1, 0, 0),
            serverEvent('Reward', 0, 0, 0, 1), serverEvent('Broken', 3, 1, 0), { name = 'No date' } })
        schedule.onClickOnCalendar()
        local cell = todayCell()
        eq(cell:isChecked(), false, 'today is not highlighted, as in the official window')
        local texts = {}
        for i, row in ipairs(cell.eventRows) do texts[i] = row.eventText end
        eq(table.concat(texts, ','), '*First,Beta,Zeta,Alpha'); eq(#cell.markerIcons, 2)
    end)

    test('schedule: every line has the tooltip of the whole day, a marker its own', function()
        local cell = todayCell()
        for _, row in ipairs({ cell.eventRows[1], cell.eventRows[4] }) do
            local tip = row:getSpecialTooltip()
            eq(#tip, 7, '4 events and 3 empty lines')
            eq(tip[1].header, 'First:'); eq(tip[1].info, 'First text'); eq(tip[7].header, 'Alpha:')
        end
        eq(#cell.markerIcons[2]:getSpecialTooltip(), 1); eq(cell.markerIcons[2]:getSpecialTooltip()[1].header, 'Reward:')
        g_tooltip.displaySpecial(cell.eventRows[1]:getSpecialTooltip()); g_tooltip.hideSpecial()
    end)

    test('schedule: isseasonal of our web service is marker 0', function()
        schedule.setEventsSchedulerCalender({ serverEvent('Old', 0, 0, 0, nil, { isseasonal = true }),
            serverEvent('Line', 0, 0, 0, nil, { isseasonal = false }) })
        local cell = todayCell()
        eq(#cell.markerIcons, 1); eq(#cell.eventRows, 1); eq(cell.eventRows[1].eventText, '*Line')
    end)

    test('schedule: arrows go from the last month to 11 ahead', function()
        eq(window.calendarPrevButton:isEnabled(), true)
        schedule.onClickOnPreviousCalendar(); eq(window.calendarPrevButton:isEnabled(), false)
        for _ = 1, 20 do schedule.onClickOnNextCalendar() end
        eq(window.calendarNextButton:isEnabled(), false)
        schedule.onClickCloseCalendar(); eq(window:isVisible(), false)
    end)

    test('login: starts and ends at the server save (10:00 in Berlin)', function()
        schedule.setEventsSchedulerCalender({ serverEvent('Ends', -1, 0, 1), serverEvent('Starts', 0, 2, 2),
            serverEvent('Runs', -1, 1, 3), serverEvent('Next', 2, 3, 4), serverEvent('Later', 5, 6, 5) })
        -- the save of today on the local clock
        local now = os.time()
        local date = os.date('*t', now)
        local save = ServerTime.saveOf(date.year, date.month, date.day)
        local active, upcoming = schedule.getLoginEvents(save - 60)
        eq(names(active), 'Ends,Runs', 'active before'); eq(names(upcoming), 'Starts', 'upcoming before')
        active, upcoming = schedule.getLoginEvents(save + 60)
        eq(names(active), 'Starts,Runs', 'active after'); eq(names(upcoming), 'Next', 'upcoming after')
    end)

    test('login: the columns are days without number and mark', function()
        local menu = rootWidget:recursiveGetChildById('activeScheduleEvent')
        eq(menu:isChecked(), true); eq(menu.number:getText(), ''); eq(menu.eventRows[1].eventText:sub(1, 1) ~= '*', true)
        local other = rootWidget:recursiveGetChildById('upcomingScheduleEvent')
        eq(other:isChecked(), false); eq(other.rightFrame:isExplicitlyVisible(), false)
        eq(rootWidget:recursiveGetChildById('upcomingCaption').rightFrame:isExplicitlyVisible(), false)
        eq(rootWidget:recursiveGetChildById('activeCaption').rightFrame:isExplicitlyVisible(), true)
        menu.eventRows[1]:onClick({ x = 0, y = 0 }); eq(window:isVisible(), true, 'opens the window')
        schedule.onClickCloseCalendar()
    end)

    test('login: no event at all', function()
        schedule.setEventsSchedulerCalender({})
        eq(#rootWidget:recursiveGetChildById('activeScheduleEvent').eventRows, 0)
        schedule.setEventsSchedulerCalender(nil)
    end)
end

function init()
    scheduleEvent(function()
        local ok, err = pcall(run)
        if not ok then
            failed = failed + 1
            g_logger.info('LUATEST FAIL setup ' .. tostring(err))
        end
        g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
        scheduleEvent(function() g_app.exit() end, 300)
    end, 3000)
end
