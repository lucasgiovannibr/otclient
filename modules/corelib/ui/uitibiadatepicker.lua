-- TibiaDatePicker (QML 15.40): year, month and day in three combo boxes. It starts at tomorrow, offers this year and the
-- next one, and the days follow the month: a day the new month does not have goes back to 1.
-- Style: data/styles/components/datepicker.otui.
--   years: 2                       number of years offered, from the year of tomorrow (numberOfPossibleYears)
--   picker:getDate()               year, month, day
--   picker:getTimestamp()          00:00 of the day in the time of the PC (selectedDate)
--   picker:setDate(y, m, d)
--   onDateChange(picker, timestamp)
-- What is valid (future, within 30 days) is checked by who uses it, as in the QML.

-- @docclass
UITibiaDatePicker = extends(UIWidget, 'UITibiaDatePicker')

local SPACING = 2

function UITibiaDatePicker.create()
    local picker = UITibiaDatePicker.internalCreate()
    picker:setFocusable(false)
    picker.numberOfYears = 2
    return picker
end

function UITibiaDatePicker:onStyleApply(styleName, styleNode)
    signalcall(UIWidget.onStyleApply, self, styleName, styleNode)
    if styleNode['years'] then
        self.numberOfYears = tonumber(styleNode['years'])
    end
end

local function selected(combo)
    return tonumber(combo:getText())
end

-- the parts one after the other, 2 px apart; the dashes take the width of their text
function UITibiaDatePicker:onSetup()
    local x = 0
    for _, id in ipairs({ 'yearPicker', 'yearDash', 'monthPicker', 'monthDash', 'dayPicker' }) do
        local part = self:getChildById(id)
        if part:getClassName() ~= 'UIComboBox' then
            part:setWidth(part:getTextSize().width)
        end
        part:setMarginLeft(x)
        x = x + part:getWidth() + SPACING
    end
    self:setWidth(x - SPACING)

    local tomorrow = os.date('*t', os.time() + 86400)
    self.changing = true
    for i = 0, self.numberOfYears - 1 do
        self.yearPicker:addOption(tostring(tomorrow.year + i))
    end
    for month = 1, 12 do
        self.monthPicker:addOption(tostring(month))
    end
    self.changing = false
    self:setDate(tomorrow.year, tomorrow.month, tomorrow.day)

    local function monthChanged() self:updateDays() end
    self.yearPicker.onOptionChange = monthChanged
    self.monthPicker.onOptionChange = monthChanged
    self.dayPicker.onOptionChange = function() self:dateChanged() end
end

function UITibiaDatePicker:dateChanged()
    if not self.changing then
        signalcall(self.onDateChange, self, self:getTimestamp())
    end
end

function UITibiaDatePicker:updateDays(day)
    if self.changing then
        return
    end
    self.changing = true
    local year, month = selected(self.yearPicker), selected(self.monthPicker)
    -- day 0 of the next month is the last one of this month
    local count = os.date('*t', os.time({ year = year, month = month + 1, day = 0, hour = 12 })).day
    day = day or selected(self.dayPicker) or 1
    if #self.dayPicker.options ~= count then
        self.dayPicker:clearOptions()
        for i = 1, count do
            self.dayPicker:addOption(tostring(i))
        end
    end
    self.dayPicker:setCurrentOption(tostring(day <= count and day or 1))
    self.changing = false
    self:dateChanged()
end

function UITibiaDatePicker:setDate(year, month, day)
    self.changing = true
    self.yearPicker:setCurrentOption(tostring(year))
    self.monthPicker:setCurrentOption(tostring(month))
    self.changing = false
    self:updateDays(day)
end

function UITibiaDatePicker:getDate()
    return selected(self.yearPicker), selected(self.monthPicker), selected(self.dayPicker)
end

function UITibiaDatePicker:getTimestamp()
    local year, month, day = self:getDate()
    return os.time({ year = year, month = month, day = day, hour = 0 })
end
