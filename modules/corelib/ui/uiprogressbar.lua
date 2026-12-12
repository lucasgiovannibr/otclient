-- @docclass
UIProgressBar = extends(UIWidget, 'UIProgressBar')

function UIProgressBar.create()
    local progressbar = UIProgressBar.internalCreate()
    progressbar:setFocusable(false)
    progressbar:setOn(true)
    progressbar.min = 0
    progressbar.max = 100
    progressbar.minimum = 0
    progressbar.maximum = 100
    progressbar.fillOffset = 0
    progressbar.value = 0
    progressbar.bgBorderLeft = 0
    progressbar.bgBorderRight = 0
    progressbar.bgBorderTop = 0
    progressbar.bgBorderBottom = 0
    return progressbar
end

function UIProgressBar:setMinimum(minimum)
    self.minimum = minimum
    if self.value < minimum then
        self:setValue(minimum)
    end
end

function UIProgressBar:setMaximum(maximum)
    self.maximum = maximum
    if self.value > maximum then
        self:setValue(maximum)
    end
end

function UIProgressBar:setValue(value, minimum, maximum)
    if minimum then
        self:setMinimum(minimum)
    end

    if maximum then
        self:setMaximum(maximum)
    end

    self.value = math.max(math.min(value, self.maximum), self.minimum)
    self:updateBackground()
end

function UIProgressBar:setPercent(percent)
    self:setValue(percent, 0, 100)
end

function UIProgressBar:getPercent()
    return self.value
end

function UIProgressBar:getPercentPixels()
    return (self.maximum - self.minimum) / self:getWidth()
end

function UIProgressBar:getProgress()
    if self.minimum == self.maximum then
        return 1
    end
    return (self.value - self.minimum) / (self.maximum - self.minimum)
end

-- TibiaProgressBar (data/styles/components/progressbar.otui): the child "fill" (fill image of the official bar) gets
-- the width of the progress inside the frame; with no progress it is hidden
function UIProgressBar:updateFill(fill)
    local inner = self:getWidth() - 2 * self.fillOffset
    local exact = inner * self:getProgress()
    -- the slim bar rounds (official SlimProgressbar: Math.round), the image bar cuts down
    local width = math.max(0, self.fillRound and math.floor(exact + 0.5) or math.floor(exact))
    if (self.rightToLeft or false) ~= (self.fillsFromRight or false) then
        self.fillsFromRight = self.rightToLeft
        fill:removeAnchor(self.rightToLeft and AnchorLeft or AnchorRight)
        local side = self.rightToLeft and AnchorRight or AnchorLeft
        fill:addAnchor(side, 'parent', side)
    end
    fill:setWidth(width)
    fill:setVisible(width > 0)
end

function UIProgressBar:updateBackground()
    local fill = self:getChildById('fill')
    if fill then
        self:updateFill(fill)
        return
    end
    if self:isOn() then
        local width = math.round(math.max((self:getProgress() *
                                              (self:getWidth() - self.bgBorderLeft - self.bgBorderRight)), 1))
        local height = self:getHeight() - self.bgBorderTop - self.bgBorderBottom
        local rect = {
            x = self.bgBorderLeft,
            y = self.bgBorderTop,
            width = width,
            height = height
        }
        self:setBackgroundRect(rect)
    end
end

function UIProgressBar:onSetup()
    local fill = self:getChildById('fill')
    if fill and self.fillSource then
        fill:setImageSource(self.fillSource)
    end
    local backdrop = self:getChildById('backdrop')
    if backdrop and self.backdropSource then
        backdrop:setImageSource(self.backdropSource)
    end
    self:updateBackground()
end

-- solid colour of the fill (TibiaSlimProgressBar)
function UIProgressBar:setFillColor(color)
    local fill = self:getChildById('fill')
    if fill then
        fill:setBackgroundColor(color)
    end
end

-- image of the fill: progressbar-<colour>-large (18 px) or -small (12 px), from data/images/bars
function UIProgressBar:setFillSource(source)
    self.fillSource = source
    local fill = self:getChildById('fill')
    if fill then
        fill:setImageSource(source)
    end
end

function UIProgressBar:onStyleApply(name, node)
    -- the class field hides the handlers connected to UIWidget (g_tooltip reads "tooltip" there)
    signalcall(UIWidget.onStyleApply, self, name, node)
    for name, value in pairs(node) do
        if name == 'background-border-left' then
            self.bgBorderLeft = tonumber(value)
        elseif name == 'background-border-right' then
            self.bgBorderRight = tonumber(value)
        elseif name == 'background-border-top' then
            self.bgBorderTop = tonumber(value)
        elseif name == 'background-border-bottom' then
            self.bgBorderBottom = tonumber(value)
        elseif name == 'fill-source' then
            self:setFillSource(value)
        elseif name == 'backdrop-source' then
            -- background under the fill: backdrop-dark-grey (default) or a bar image such as progressbar-grey-18px
            self.backdropSource = value
            local backdrop = self:getChildById('backdrop')
            if backdrop then
                backdrop:setImageSource(value)
            end
        elseif name == 'fill-round' then
            self.fillRound = toboolean(value)
        elseif name == 'right-to-left' then
            self.rightToLeft = toboolean(value)
        elseif name == 'fill-offset' then
            self.fillOffset = tonumber(value)
        elseif name == 'background-border' then
            self.bgBorderLeft = tonumber(value)
            self.bgBorderRight = tonumber(value)
            self.bgBorderTop = tonumber(value)
            self.bgBorderBottom = tonumber(value)
        end
    end
end

function UIProgressBar:onGeometryChange(newRect, oldRect)
    if not self:isOn() then
        self:setHeight(0)
    end
    self:updateBackground()
end
