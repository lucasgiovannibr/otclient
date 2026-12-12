-- @docclass
-- TibiaGauge (data/styles/components/gauge.otui): how far a value is from its target, with the formulas of TibiaGauge.qml.
--   gauge:setValues(current, target)   moves the arrow and writes the tooltip
--   gauge:setMirrored(true)            green on the left: going over the target is bad

UITibiaGauge = extends(UIWidget, 'UITibiaGauge')

local IMAGE_WIDTH = 111      -- gauge.png
local PILL = 5               -- pillArchWidth: ends of the bar, outside the way of the arrow
local MAX_DEVIATION = 0.5    -- maxDeviationPercentage: the arrow reaches the end 50% away from the target

local function toNumber(value)
    value = tonumber(value) or 0
    if value ~= value or math.abs(value) == math.huge then
        return 0
    end
    return value
end

-- -1 (half of the target or less) .. 0 (on the target) .. 1 (one and a half times the target or more)
function UITibiaGauge.getDeviation(current, target)
    local full = math.max(0.01, target * MAX_DEVIATION)
    return math.min(1, math.max(-1, (current - target) / full))
end

function UITibiaGauge:onStyleApply(styleName, styleNode)
    signalcall(UIWidget.onStyleApply, self, styleName, styleNode)
    if styleNode.mirrored ~= nil then
        self.mirrored = toboolean(styleNode.mirrored)
    end
end

function UITibiaGauge:onSetup()
    self.ready = true
    self:updateBar()
    self:setValues(0, 0)
end

function UITibiaGauge:onGeometryChange()
    self:updateBar()
    self:updateArrow()
end

function UITibiaGauge:setMirrored(mirrored)
    self.mirrored = mirrored
    self:updateBar()
end

function UITibiaGauge:setValues(current, target)
    self.current, self.target = toNumber(current), toNumber(target)
    self:setTooltip(tr('Current: %s\nTarget: %s', comma_value(math.floor(self.current)), comma_value(math.floor(self.target))))
    self:updateArrow()
end

local function setPart(part, x, width, height, mirrored, shownWidth)
    part:setIconClip({ x = x, y = 0, width = width, height = height })
    part:setIconSize({ width = shownWidth, height = height })
    part:setIconMirrored(mirrored)
end

function UITibiaGauge:updateBar()
    local width, height = self:getWidth(), self:getHeight()
    if not self.ready or width <= 2 * PILL then
        return
    end
    local mirrored = self.mirrored or false
    local first, last = 0, IMAGE_WIDTH - PILL
    if mirrored then
        first, last = last, first
    end
    setPart(self.leftCap, first, PILL, height, mirrored, PILL)
    setPart(self.rightCap, last, PILL, height, mirrored, PILL)
    setPart(self.middle, PILL, IMAGE_WIDTH - 2 * PILL, height, mirrored, width - 2 * PILL)
    -- centerIn of a 1 pixel wide item
    self.targetLine:setMarginLeft(math.floor((width + 1) / 2) - 1)
end

function UITibiaGauge:updateArrow()
    if not self.ready or not self.current then
        return
    end
    local slide = self:getWidth() - 2 * PILL
    local middle = PILL + slide * 0.5 - self.arrow:getWidth() * 0.5
    local range = math.floor(slide * 0.5)
    local x = math.floor(middle + self.getDeviation(self.current, self.target) * range)
    self.arrow:setMarginLeft(math.max(1, x))
end
