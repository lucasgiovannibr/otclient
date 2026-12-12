-- @docclass
-- TibiaRectangleHighlight (data/styles/components/frame.otui): the official golden frame, 1 px outside its parent.
-- The four strips cover the whole frame and only their image is placed on the edge: the engine skips a child that
-- lies completely outside the area of its grandparent, so a strip of 1 px would never be drawn.

UIRectangleHighlight = extends(UIWidget, 'UIRectangleHighlight')

local function place(self)
    local width, height = self:getWidth(), self:getHeight()
    local bottom = self:getChildById('highlightBottom')
    if not bottom or width < 3 or height < 3 then
        return
    end
    self:getChildById('highlightTop'):setImageSize({ width = width, height = 1 })
    bottom:setImageSize({ width = width, height = 1 })
    bottom:setImageOffset({ x = 0, y = height - 1 })
    local left, right = self:getChildById('highlightLeft'), self:getChildById('highlightRight')
    left:setImageSize({ width = 1, height = height - 2 })
    left:setImageOffset({ x = 0, y = 1 })
    right:setImageSize({ width = 1, height = height - 2 })
    right:setImageOffset({ x = width - 1, y = 1 })
end

function UIRectangleHighlight:onSetup()
    -- anchors are relative to the parent without its padding: the frame goes around the whole parent
    local parent = self:getParent()
    if parent then
        self:setMarginTop(self:getMarginTop() - parent:getPaddingTop())
        self:setMarginRight(self:getMarginRight() - parent:getPaddingRight())
        self:setMarginBottom(self:getMarginBottom() - parent:getPaddingBottom())
        self:setMarginLeft(self:getMarginLeft() - parent:getPaddingLeft())
    end
    place(self)
end

function UIRectangleHighlight:onGeometryChange()
    place(self)
end
