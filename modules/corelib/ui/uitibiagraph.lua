-- @docclass
-- TibiaGraph (data/styles/components/graph.otui): line graph with grid, scales and axis names, laid out as the onPaint of
-- TibiaGraph.qml. The x axis is time in minutes and ends now (xMax 0); the y axis starts at 0.
--   graph:addSample(value[, series])   value of this moment; a second series is kept without being shown
--   graph:setSeries(name)              which series is drawn (nil: the main one)
--   graph:setMinutes(60)               how far back the x axis goes
--   graph:setScale(10)                 fixed top of the y axis; without it, the highest value shown
--   graph:clear()

UITibiaGraph = extends(UIWidget, 'UITibiaGraph')

local FONT_SIZE = 10      -- base of Verdana10px.fnt: fontHeight() of the official text renderer
local MARGIN = 2          -- TibiaStyle.marginNarrow
local SLOTS = 4           -- points per pixel handed to the line, so a peak narrower than a pixel is still drawn
local KEEP_MS = 60 * 60 * 1000
local MERGE_MS = 500      -- samples closer than this replace each other

-- formatNumberWith3DecimalPlacesAndTibiaThousandsUnits of TibiaStyle.qml
local function round(value)
    return math.floor(value + 0.5)
end

function UITibiaGraph.formatValue(value)
    if value < 100 then
        return tostring(round(value * 10) / 10)
    elseif value < 1000 then
        return tostring(round(value))
    elseif value < 1000000 then
        return round(value / 1000) .. 'k'
    elseif value < 1000000000 then
        return round(value / 1000000) .. 'kk'
    end
    return round(value / 1000000000) .. 'kkk'
end

local function createState(self)
    self.series = self.series or {}
    self.minutes = self.minutes or 60
    self.labelCountX = self.labelCountX or 5
    self.labelCountY = self.labelCountY or 4
end

function UITibiaGraph:onStyleApply(styleName, styleNode)
    signalcall(UIWidget.onStyleApply, self, styleName, styleNode)
    createState(self)
    for name, value in pairs(styleNode) do
        if name == 'minutes' then
            self.minutes = tonumber(value)
        elseif name == 'label-count-x' then
            self.labelCountX = tonumber(value)
        elseif name == 'label-count-y' then
            self.labelCountY = tonumber(value)
        elseif name == 'line-color' then
            self.lineColor = value
        elseif name == 'line-width' then
            self.lineWidth = tonumber(value)
        elseif name == 'x-label' then
            self.xLabel = value
        elseif name == 'y-label' then
            self.yLabel = value
        end
    end
end

function UITibiaGraph:onSetup()
    self.ready = true
    -- by call: show-labels in the .otui does not reach the engine graph
    self.line:setShowLabels(false)
    self.line:setShowInfo(false)
    self:update()
end

function UITibiaGraph:onDestroy()
    removeEvent(self.updateEvent)
    self.updateEvent = nil
end

function UITibiaGraph:onGeometryChange()
    self:update()
end

function UITibiaGraph:onVisibilityChange(visible)
    if visible then
        self:update()
    end
end

function UITibiaGraph:addSample(value, series)
    local now = g_clock.millis()
    series = series or 'main'
    local samples = self.series[series]
    if not samples then
        samples = {}
        self.series[series] = samples
    end
    value = tonumber(value) or 0
    if value ~= value or value < 0 or value == math.huge then
        value = 0
    end
    local last = samples[#samples]
    if last and now - last.time < MERGE_MS then
        last.value = value
    else
        table.insert(samples, { time = now, value = value })
    end
    while samples[1].time < now - KEEP_MS do
        table.remove(samples, 1)
    end
    if series == (self.currentSeries or 'main') then
        self:update()
    end
end

function UITibiaGraph:setSeries(series)
    self.currentSeries = series
    self:update()
end

function UITibiaGraph:setMinutes(minutes)
    self.minutes = minutes
    self:update()
end

function UITibiaGraph:setScale(scale)
    self.scale = scale
    self:update()
end

function UITibiaGraph:setYLabel(text)
    self.yLabel = text
    self:update()
end

function UITibiaGraph:clear()
    self.series = {}
    self:update()
end

-- the samples shown, { time (ms ago), value }
function UITibiaGraph:getShownSamples()
    local shown, now = {}, g_clock.millis()
    for _, sample in ipairs(self.series[self.currentSeries or 'main'] or {}) do
        if now - sample.time <= self.minutes * 60000 then
            table.insert(shown, { age = now - sample.time, value = sample.value })
        end
    end
    return shown
end

-- one redraw however many changes there were; a hidden graph waits until it shows
function UITibiaGraph:update()
    if not self.ready or self.updateEvent then
        return
    end
    self.updateEvent = addEvent(function()
        self.updateEvent = nil
        if not self:isDestroyed() and self:isVisible() then
            self:redraw()
        end
    end)
end

local function place(widget, left, top, width, height)
    widget:setMarginLeft(left)
    widget:setMarginTop(top)
    if width then
        widget:setSize({ width = width, height = height })
    end
end

-- the font cells have one column more than the official advance, before the first letter
local function measure(widget)
    return widget:getTextSize().width - 1
end

-- text centred on x, with the given baseline
local function placeText(widget, x, baseline)
    place(widget, x - math.ceil(measure(widget) / 2) - 1, baseline - FONT_SIZE)
end

-- text that reads upwards, centred on y. The engine turns around a whole pixel, hence the two halves
local function placeRotatedText(widget, baseline, y)
    local width, height = widget:getWidth(), widget:getHeight()
    local halfWidth, halfHeight = math.floor((width - 1) / 2), math.floor((height - 1) / 2)
    local bottom = y + math.ceil(measure(widget) / 2) + 1
    place(widget, baseline - FONT_SIZE - halfWidth + halfHeight, bottom - halfWidth - halfHeight)
end

-- widgets of the grid, created once and reused
local function pooled(self, pool, style, index)
    self[pool] = self[pool] or {}
    local widget = self[pool][index]
    if not widget then
        widget = g_ui.createWidget(style, self)
        widget:addAnchor(AnchorLeft, 'parent', AnchorLeft)
        widget:addAnchor(AnchorTop, 'parent', AnchorTop)
        self[pool][index] = widget
    end
    return widget
end

function UITibiaGraph:redraw()
    local samples = self:getShownSamples()
    local yMax = self.scale
    if not yMax then
        -- ASSUMED(15.40): the official controllers compute the top of the scale in C++ (not read)
        yMax = 1
        for _, sample in ipairs(samples) do
            yMax = math.max(yMax, sample.value)
        end
    end
    self.yMax = yMax

    local columns, rows = self.labelCountX - 1, self.labelCountY - 1
    for i = 0, rows do
        pooled(self, 'yTexts', 'TibiaGraphRotatedText', i):setText(self.formatValue(yMax * (rows - i) / rows))
    end
    for i = 0, columns do
        pooled(self, 'xTexts', 'TibiaGraphText', i):setText(self.formatValue(self.minutes * (i - columns) / columns))
    end

    -- plot area, as onPaint measures it: half a label stays out of the grid on the top and on the right
    local xTextWidth = math.max(measure(self.xTexts[0]), measure(self.xTexts[columns]))
    local yTextWidth = math.max(measure(self.yTexts[0]), measure(self.yTexts[rows]))
    local left = FONT_SIZE + MARGIN
    local top = math.ceil(yTextWidth / 2)
    local stepY = math.floor((self:getHeight() - left - top) / rows)
    local stepX = math.floor(math.floor(self:getWidth() - left - xTextWidth / 2) / columns)
    if stepX < 1 or stepY < 1 then
        return
    end
    local right = left + stepX * columns
    local bottom = math.floor(yTextWidth / 2 + stepY * rows)
    self.plot = { left = left, top = top, right = right, bottom = bottom }

    place(self.backdrop, left, top, right - left, bottom - top)
    for i = 0, rows do
        local y = top + stepY * i
        place(pooled(self, 'yLines', 'TibiaGraphGridLine', i), left, y, right - left + 1, 1)
        placeRotatedText(self.yTexts[i], FONT_SIZE - MARGIN, y)
    end
    for i = 0, columns do
        local x = left + stepX * i
        place(pooled(self, 'xLines', 'TibiaGraphGridLine', i), x, top, 1, bottom - top)
        placeText(self.xTexts[i], x, self:getHeight())
    end

    self.yTitle:setText(self.yLabel or '')
    self.xTitle:setText(self.xLabel or '')
    placeRotatedText(self.yTitle, left + FONT_SIZE + MARGIN, math.ceil(top + (bottom - top) / 2))
    placeText(self.xTitle, math.floor(left + (right - left) / 2), bottom - MARGIN)
    self.yTitle:raise()
    self.xTitle:raise()
    self:drawLine(samples, yMax)
end

-- UIGraph spreads its values evenly and stretches them from the lowest to the highest: it gets heights in pixels, one for
-- each quarter of a pixel, and exactly the rectangle they cover.
function UITibiaGraph:drawLine(samples, yMax)
    local line, plot = self.line, self.plot
    local width = plot.right - plot.left
    local height = plot.bottom - plot.top - 3
    local range = self.minutes * 60000

    local slots, first, last = {}, nil, nil
    for _, sample in ipairs(samples) do
        local slot = math.floor((1 - sample.age / range) * width * SLOTS)
        slots[slot] = math.ceil(height * math.min(1, sample.value / yMax))
        first, last = first or slot, slot
    end
    if not first or first == last then
        line:hide()
        return
    end

    local from, to = math.floor(first / SLOTS) * SLOTS, math.ceil(last / SLOTS) * SLOTS
    local values, lowest, highest = {}, math.huge, 0
    local previous, nextSlot = first, first
    for slot = from, to do
        local value
        if slot <= first then
            value = slots[first]
        elseif slot >= last then
            value = slots[last]
        else
            if slots[slot] then
                previous = slot
            end
            if nextSlot <= slot then
                nextSlot = slot + 1
                while not slots[nextSlot] do
                    nextSlot = nextSlot + 1
                end
            end
            value = round(slots[previous] + (slots[nextSlot] - slots[previous]) * (slot - previous) / (nextSlot - previous))
        end
        values[#values + 1] = value
        lowest, highest = math.min(lowest, value), math.max(highest, value)
    end

    line:clear()
    line:setCapacity(#values)
    line:createGraph()
    line:setLineWidth(1, self.lineWidth)
    line:setLineColor(1, self.lineColor)
    for _, value in ipairs(values) do
        line:addValue(1, value)
    end
    local rise = math.max(1, highest - lowest)
    place(line, plot.left + 1 + from / SLOTS, plot.bottom - 1 - lowest - rise, (to - from) / SLOTS, rise)
    line:show()
    line:raise()
end
