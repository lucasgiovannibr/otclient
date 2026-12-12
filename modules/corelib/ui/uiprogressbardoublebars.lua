-- @docclass
-- TibiaProgressBarDoubleBars (data/styles/components/progressbar.otui): two progress bars in one frame, the mana over
-- the mana shield. Each fill keeps the size of its image across the bar (6 + 5 px in the 12 px inside the frame).
--   bar:setPercents(top, bottom)                0 to 100; in a vertical bar "top" is the left column
--   bar:setFillSources(topImage, bottomImage)
-- Style: fill-source-top, fill-source-bottom, right-to-left: true, vertical: true (fills from the bottom up)

UIProgressBarDoubleBars = extends(UIWidget, 'UIProgressBarDoubleBars')

local FRAME = 1

function UIProgressBarDoubleBars:onStyleApply(styleName, styleNode)
    signalcall(UIWidget.onStyleApply, self, styleName, styleNode)
    for name, value in pairs(styleNode) do
        if name == 'fill-source-top' then
            self.fillSourceTop = value
        elseif name == 'fill-source-bottom' then
            self.fillSourceBottom = value
        elseif name == 'right-to-left' then
            self.rightToLeft = toboolean(value)
        elseif name == 'vertical' then
            self.vertical = toboolean(value)
        end
    end
end

function UIProgressBarDoubleBars:onSetup()
    self:setFillSources(self.fillSourceTop, self.fillSourceBottom)
end

local function place(self, fill, source, percent, first)
    if not fill or not source then
        return
    end
    fill:setImageSource(source)
    fill:breakAnchors()
    local length
    if self.vertical then
        length = math.floor((self:getHeight() - 2 * FRAME) * percent / 100)
        fill:addAnchor(AnchorBottom, 'parent', AnchorBottom)
        fill:addAnchor(first and AnchorLeft or AnchorRight, 'parent', first and AnchorLeft or AnchorRight)
        fill:setSize({ width = fill:getImageTextureWidth(), height = math.max(0, length) })
    else
        length = math.floor((self:getWidth() - 2 * FRAME) * percent / 100)
        local side = self.rightToLeft and AnchorRight or AnchorLeft
        fill:addAnchor(side, 'parent', side)
        fill:addAnchor(first and AnchorTop or AnchorBottom, 'parent', first and AnchorTop or AnchorBottom)
        fill:setSize({ width = math.max(0, length), height = fill:getImageTextureHeight() })
    end
    fill:setVisible(length > 0)
end

function UIProgressBarDoubleBars:updateFills()
    place(self, self:getChildById('fillTop'), self.fillSourceTop, self.percentTop or 0, true)
    place(self, self:getChildById('fillBottom'), self.fillSourceBottom, self.percentBottom or 0, false)
end

function UIProgressBarDoubleBars:setFillSources(top, bottom)
    self.fillSourceTop = top
    self.fillSourceBottom = bottom
    self:updateFills()
end

function UIProgressBarDoubleBars:setVertical(vertical)
    self.vertical = vertical
    self:updateFills()
end

function UIProgressBarDoubleBars:setPercents(top, bottom)
    self.percentTop = math.max(0, math.min(100, top))
    self.percentBottom = math.max(0, math.min(100, bottom))
    self:updateFills()
end

function UIProgressBarDoubleBars:onGeometryChange()
    self:updateFills()
end
