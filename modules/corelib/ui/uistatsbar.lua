-- @docclass
UIStatsBar = extends(UIWidget, 'UIStatsBar')

function UIStatsBar.create()
    local stats = UIStatsBar.internalCreate()
    stats.bar = stats:getChildById('bar')
    stats.text = stats:getChildById('text')
    stats.onGeometryChange = function()
        stats:setValue(stats.currentValue, stats.currentTotal)
        stats:reloadBorder()
    end
    return stats
end

function UIStatsBar:reloadBorder()
    if not self.grade then
        -- StatsBarUp and StatsBarUpTransparent only have the horizontal one; its border serves both
        self.grade = self:getChildById(self.statsOrientation == 'vertical' and 'verticalGrade' or 'horizontalGrade') or
            self:getChildById('horizontalGrade')
    end

    for _, child in ipairs(self.grade:getChildren()) do
        if string.len(tostring(child:getId())) >= 6 and string.sub(tostring(child:getId()), 1, 6) == "grade_" then
            child:hide()
        end
    end

    if not self.statsGradeColor then
        self.grade:hide()
        return
    end

    self.grade:show()

    -- Borders
    for _, child in ipairs(self.grade:getChildren()) do
        if string.len(child:getId()) >= 13 and string.sub(child:getId(), 1, 13) == 'grade_border_' then
            child:show()
            child:setBackgroundColor(self.statsGradeColor)
        end
    end

    -- Markers
    local markerOffset = 3
    for _, child in ipairs(self.grade:getChildren()) do
        if self.statsGrade == 3 then
            if child:getId() == 'grade_left_1' then
                child:show()
                if self.statsOrientation == 'horizontal' then
                    child:setMarginLeft(((self:getWidth() - 2) * 0.33) - markerOffset)
                else
                    child:setMarginTop(((self:getHeight() - 2) * 0.33) - markerOffset)
                end
            elseif child:getId() == 'grade_right_1' then
                child:show()
                if self.statsOrientation == 'horizontal' then
                    child:setMarginRight(((self:getWidth() - 2) * 0.33) - markerOffset)
                else
                    child:setMarginBottom(((self:getHeight() - 2) * 0.33) - markerOffset)
                end
            end
        elseif self.statsGrade == 4 then
            if child:getId() == 'grade_left_1' then
                child:show()
                if self.statsOrientation == 'horizontal' then
                    child:setMarginLeft(((self:getWidth() - 2) * 0.25) - markerOffset)
                else
                    child:setMarginTop(((self:getHeight() - 2) * 0.25) - markerOffset)
                end
            elseif child:getId() == 'grade_left_2' then
                child:show()
                if self.statsOrientation == 'horizontal' then
                    child:setMarginLeft(((self:getWidth() - 2) * 0.5) - markerOffset)
                else
                    child:setMarginTop(((self:getHeight() - 2) * 0.5) - markerOffset)
                end
            elseif child:getId() == 'grade_right_1' then
                child:show()
                if self.statsOrientation == 'horizontal' then
                    child:setMarginRight(((self:getWidth() - 2) * 0.25) - markerOffset)
                else
                    child:setMarginBottom(((self:getHeight() - 2) * 0.25) - markerOffset)
                end
            end
        end
    end
end

function UIStatsBar:onStyleApply(styleName, styleNode)
    for name, value in pairs(styleNode) do
        if name == 'statsbar-type' then
            self.statsType = value
        elseif name == 'statsbar-size' then
            self.statsSize = value
        elseif name == 'statsbar-text' then
            self.showText = value
        elseif name == 'statsbar-orientation' then
            self.statsOrientation = value
        elseif name == 'statsbar-right-to-left' then
            self.rightToLeft = toboolean(value)
        elseif name == 'statsbar-grade' then
            self.statsGrade = value
        elseif name == 'statsbar-gradecolor' then
            self.statsGradeColor = value
        end
    end
end

-- the official steps of the health colour (progressbar-<size>-<step>)
local HEALTH_STEPS = { 100, 95, 60, 30, 10 }

local function fillSource(self, percent)
    local vertical = self.statsOrientation == 'vertical'
    if self.statsType == 'health' then
        local step = 4
        for _, limit in ipairs(HEALTH_STEPS) do
            if percent >= limit then
                step = limit
                break
            end
        end
        if vertical then
            return '/images/bars/progressbar-' .. self.statsSize .. '-' .. step .. '-vertical'
        end
        return '/images/bars/horizontal_health_progressbar_' .. self.statsSize .. '_' .. step
    elseif self.statsType == 'mana' and vertical then
        return '/images/bars/progressbar-blue-' .. self.statsSize .. '-vertical'
    elseif self.statsType == 'manashield' then
        return '/images/bars/progressbar-manashield-' .. self.statsSize .. (vertical and '-vertical' or '')
    end
    -- the experience and skill images are a single colour: the same one serves both orientations
    return '/images/bars/horizontal_' .. self.statsType .. '_progressbar_' .. self.statsSize
end

-- from the left, from the right (official rightToLeft) or, in a vertical bar, from the bottom up
local function anchorBar(self)
    local from = self.statsOrientation == 'vertical' and 'bottom' or self.rightToLeft and 'right' or 'left'
    if self.fillsFrom == from then
        return
    end
    self.fillsFrom = from
    local bar = self.bar
    bar:breakAnchors()
    bar:addAnchor(AnchorBottom, 'parent', AnchorBottom)
    if from ~= 'bottom' then
        bar:addAnchor(AnchorTop, 'parent', AnchorTop)
    end
    if from ~= 'right' then
        bar:addAnchor(AnchorLeft, 'parent', AnchorLeft)
    end
    if from ~= 'left' then
        bar:addAnchor(AnchorRight, 'parent', AnchorRight)
    end
end

function UIStatsBar:setValue(value, total)
    if not (value) or not (total) or total == 0 or not (self.statsType) or not (self.statsSize) or not (self.statsOrientation) then
        return
    end

    value = math.min(total, math.max(0, value))
    self.currentValue = value
    self.currentTotal = total

    anchorBar(self)
    local vertical = self.statsOrientation == 'vertical'
    local length = math.floor(((vertical and self:getHeight() or self:getWidth()) - 2) * value / total)
    if vertical then
        self.bar:setHeight(length)
    else
        self.bar:setWidth(length)
    end
    -- with size 0 the image would be drawn in its own size
    self.bar:setVisible(length > 0)
    self.bar:setImageSource(fillSource(self, (value * 100) / total))

    -- Text
    if self.showText then
        self.text:show()
        self.text:setText(value .. '/' .. total)
    else
        self.text:hide()
    end
end
