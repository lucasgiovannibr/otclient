-- TibiaCalendarDay and the month grid around it (official TibiaCalendarDay.qml and the Calendar of the Event Schedule
-- and of the TibiaCalendarDatePicker). Styles in data/styles/components/calendar.otui.

local CAPTION_HEIGHT = 14       -- calendarDayCaptionHeight
local EVENT_HEIGHT = 14         -- calendarEventEntryHeight
local SEPARATOR = 2
local NARROW = 2                -- marginNarrow
local RELATED = 5               -- marginRelated
local NUMBER_HEIGHT = 13
local MARKER_SIZE = 11
local DIGIT_WIDTH = 7.82        -- digit of Verdana bold 11 px in Qt; the bitmap font has a narrower "1"

-- markertype of an event -> picture and, through it, the kind of mark
local MARKER_IMAGES = { [0] = '/images/icons/icon_seasonalevent', [1] = '/images/icons/icon_rewardevent' }

local WEEKDAYS = { 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday' }
local SHORT_WEEKDAYS = { 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun' }

-- @docclass
UITibiaCalendarDayCaption = extends(UILabel, 'UITibiaCalendarDayCaption')

function UITibiaCalendarDayCaption.create()
    return UITibiaCalendarDayCaption.internalCreate()
end

-- the separator on the right (rightFrameVisible); `right-frame: false` in the .otui
function UITibiaCalendarDayCaption:setRightFrameVisible(visible)
    self.rightFrame:setVisible(visible)
end

function UITibiaCalendarDayCaption:onStyleApply(styleName, styleNode)
    signalcall(UIWidget.onStyleApply, self, styleName, styleNode)
    if styleNode['right-frame'] ~= nil then
        self.rightFrameWanted = toboolean(styleNode['right-frame'])
        if self.rightFrame then
            self:setRightFrameVisible(self.rightFrameWanted)
        end
    end
end

-- the separator does not exist yet when the style is applied for the first time
function UITibiaCalendarDayCaption:onSetup()
    if self.rightFrameWanted ~= nil then
        self:setRightFrameVisible(self.rightFrameWanted)
    end
end

-- @docclass
UITibiaCalendarDay = extends(UIWidget, 'UITibiaCalendarDay')

UITibiaCalendarDay.setRightFrameVisible = UITibiaCalendarDayCaption.setRightFrameVisible
UITibiaCalendarDay.onSetup = UITibiaCalendarDayCaption.onSetup

function UITibiaCalendarDay.create()
    local day = UITibiaCalendarDay.internalCreate()
    day.eventRows = {}
    day.markerIcons = {}
    day.entryOfCalendar = true
    return day
end

-- false for a day outside a month grid (the columns of the login screen): the markers get a margin around them
function UITibiaCalendarDay:setEntryOfCalendar(entry)
    self.entryOfCalendar = entry
end

-- `right-frame: false` and `entry-of-calendar: false` in the .otui
function UITibiaCalendarDay:onStyleApply(styleName, styleNode)
    UITibiaCalendarDayCaption.onStyleApply(self, styleName, styleNode)
    if styleNode['entry-of-calendar'] ~= nil then
        self:setEntryOfCalendar(toboolean(styleNode['entry-of-calendar']))
    end
end

-- data: number (or nil), valid (default true), selected, today, visibleMonth,
--   markers = { { type = 0 | 1, tooltip = special } }, events = { { name, mark, primary, secondary } },
--   tooltip = special tooltip of the whole day, shown over every event
function UITibiaCalendarDay:setDay(data)
    local valid = data.valid ~= false
    local current = (data.selected or data.today) and true or false
    self:setEnabled(valid)
    self:setOn(data.visibleMonth and true or false)
    self:setChecked(current)
    self.number:setChecked(current)
    self.number:setText(data.number and tostring(data.number) or '')

    for _, icon in ipairs(self.markerIcons) do
        icon:destroy()
    end
    for _, row in ipairs(self.eventRows) do
        row:destroy()
    end
    self.markerIcons, self.eventRows = {}, {}

    for _, marker in ipairs(data.markers or {}) do
        local image = MARKER_IMAGES[marker.type]
        if image then
            local icon = g_ui.createWidget('TibiaCalendarDayMarker', self)
            icon:addAnchor(AnchorTop, 'parent', AnchorTop)
            icon:addAnchor(AnchorLeft, 'parent', AnchorLeft)
            icon:setImageSource(image)
            icon:setSpecialToolTip(marker.tooltip)
            self:forwardClick(icon)
            table.insert(self.markerIcons, icon)
        end
    end

    for _, event in ipairs(data.events or {}) do
        local row = g_ui.createWidget('TibiaCalendarDayEvent', self)
        row:addAnchor(AnchorTop, 'parent', AnchorTop)
        row:addAnchor(AnchorLeft, 'parent', AnchorLeft)
        row:addAnchor(AnchorRight, 'parent', AnchorRight)
        row:setOn(data.visibleMonth and true or false)
        row:setBackgroundColor(data.visibleMonth and event.primary or event.secondary)
        row:setSpecialToolTip(data.tooltip)
        row.eventText = (event.mark and '*' or '') .. event.name
        self:forwardClick(row)
        table.insert(self.eventRows, row)
    end
    self:updateLayout()
end

-- the events cover the day, a click on them is a click on it
function UITibiaCalendarDay:forwardClick(child)
    child.onClick = function(_, position)
        if self.onClick then
            signalcall(self.onClick, self, position)
        end
    end
end

-- hand cursor over a day that can be picked (the hover of the buttons, which follows the cursor options)
function UITibiaCalendarDay:setPickable(pickable)
    self.pickable = pickable
    if not pickable and self.cursorPushed then
        UIButton.onHoverChange(self, false)
    end
end

function UITibiaCalendarDay:onHoverChange(hovered)
    if self.pickable or self.cursorPushed then
        return UIButton.onHoverChange(self, hovered)
    end
    UIWidget.onHoverChange(self, hovered)
end

function UITibiaCalendarDay:onDestroy()
    UIButton.onDestroy(self)
end

-- how many events fit; the others are only in the tooltip
function UITibiaCalendarDay:getMaxVisibleEvents()
    local rowHeight = self:getDateRowHeight()
    local used = rowHeight > 0 and rowHeight + NARROW or 0
    return math.max(0, math.floor((self:getHeight() + NARROW - SEPARATOR - used) / (EVENT_HEIGHT + NARROW)))
end

-- height of the line with the number and the markers, 0 without both
function UITibiaCalendarDay:getDateRowHeight()
    if self.number:getText() ~= '' then
        return NUMBER_HEIGHT
    end
    return #self.markerIcons > 0 and MARKER_SIZE or 0
end

function UITibiaCalendarDay:onGeometryChange()
    self:updateLayout()
end

function UITibiaCalendarDay:updateLayout()
    if not self.rightFrame or not self.eventRows then
        return
    end
    local rowHeight = self:getDateRowHeight()
    -- the margin around the markers belongs to the days out of a calendar
    local margin = not self.entryOfCalendar and #self.markerIcons > 0 and NARROW or 0

    local left = margin
    local digits = #self.number:getText()
    if digits > 0 then
        left = left + math.ceil(digits * DIGIT_WIDTH) + RELATED
    end
    for index, icon in ipairs(self.markerIcons) do
        icon:setMarginLeft(left + (index - 1) * (MARKER_SIZE + RELATED))
        icon:setMarginTop(SEPARATOR + margin + math.ceil((rowHeight - MARKER_SIZE) / 2))
    end

    local top = SEPARATOR + (rowHeight > 0 and rowHeight + 2 * margin + NARROW or 0)
    local right = self.rightFrame:isExplicitlyVisible() and SEPARATOR or 0
    local width = self:getWidth() - right
    local shown = self:getMaxVisibleEvents()
    for index, row in ipairs(self.eventRows) do
        row:setMarginTop(top + (index - 1) * (EVENT_HEIGHT + NARROW))
        row:setMarginRight(right)
        row:setVisible(index <= shown)
        if index <= shown and width > 0 then
            row:setElidedText(row.eventText, width - 1)
        end
    end
end

-- @docclass
UITibiaCalendar = extends(UIWidget, 'UITibiaCalendar')

function UITibiaCalendar.create()
    local calendar = UITibiaCalendar.internalCreate()
    calendar.captions = {}
    calendar.cells = {}
    return calendar
end

-- `weekday-format: short` (Mon, Tue...); the default is the whole name
function UITibiaCalendar:onStyleApply(styleName, styleNode)
    signalcall(UIWidget.onStyleApply, self, styleName, styleNode)
    if styleNode['weekday-format'] then
        self.weekdayFormat = styleNode['weekday-format']
    end
end

function UITibiaCalendar:onSetup()
    if #self.cells > 0 then
        return
    end
    for _, name in ipairs(self.weekdayFormat == 'short' and SHORT_WEEKDAYS or WEEKDAYS) do
        local caption = g_ui.createWidget('TibiaCalendarDayCaption', self)
        caption:setText(tr(name))
        table.insert(self.captions, caption)
    end
    self.captions[7]:setRightFrameVisible(false)
    for index = 1, 42 do
        local cell = g_ui.createWidget('TibiaCalendarDay', self)
        cell:setRightFrameVisible(index % 7 ~= 0)
        table.insert(self.cells, cell)
    end
    for _, widget in ipairs(self:getChildren()) do
        widget:addAnchor(AnchorTop, 'parent', AnchorTop)
        widget:addAnchor(AnchorLeft, 'parent', AnchorLeft)
    end
    self:updateLayout()
end

function UITibiaCalendar:onGeometryChange()
    self:updateLayout()
end

-- start and size of a column or row; the pixels left over go one by one to the first ones (as Qt does)
local function slot(index, count, total)
    local base, rest = math.floor(total / count), total % count
    return base * index + math.min(index, rest), base + (index < rest and 1 or 0)
end

function UITibiaCalendar:updateLayout()
    local width, height = self:getWidth(), self:getHeight() - CAPTION_HEIGHT
    if not self.cells or #self.cells == 0 or width <= 0 or height <= 0 then
        return
    end
    for index, caption in ipairs(self.captions) do
        local x, columnWidth = slot(index - 1, 7, width)
        caption:setMarginLeft(x)
        caption:setWidth(columnWidth)
    end
    for index, cell in ipairs(self.cells) do
        local x, columnWidth = slot((index - 1) % 7, 7, width)
        local y, rowHeight = slot(math.floor((index - 1) / 7), 6, height)
        cell:setMarginLeft(x)
        cell:setMarginTop(CAPTION_HEIGHT + y)
        cell:setSize({ width = columnWidth, height = rowHeight })
        cell:updateLayout()
    end
end

-- six weeks from the Monday of the week of day 1. getDay(noon, inMonth, cell) returns the data of setDay without the
-- number and visibleMonth
function UITibiaCalendar:setMonth(year, month, getDay)
    local first = os.date('*t', os.time({ year = year, month = month, day = 1, hour = 12 }))
    local leading = (first.wday + 5) % 7
    for index, cell in ipairs(self.cells) do
        -- noon, so that daylight saving never skips or repeats a day
        local noon = os.time({ year = first.year, month = first.month, day = index - leading, hour = 12 })
        local date = os.date('*t', noon)
        local inMonth = date.month == first.month
        local data = getDay(noon, inMonth, cell) or {}
        data.number, data.visibleMonth = date.day, inMonth
        cell:setDay(data)
    end
end
