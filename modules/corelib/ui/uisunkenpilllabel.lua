-- TibiaSunkenPillLabel (QML 15.40): a sunken plate with one centred line of text. The text takes the width of the plate
-- minus TibiaStyle.marginUnrelated (10) on each side; a longer one is cut with "..." (elide ElideRight of TibiaText) and
-- the whole text becomes the tooltip, as TibiaText does when it is truncated.
-- Style: data/styles/components/text.otui. Use setText; getFullText returns the text before the cut.

-- @docclass
UISunkenPillLabel = extends(UIWidget, 'UISunkenPillLabel')

local TEXT_MARGIN = 10

function UISunkenPillLabel.create()
    local label = UISunkenPillLabel.internalCreate()
    label:setPhantom(true)
    label:setFocusable(false)
    return label
end

local function fit(self)
    local text = self.fullText or ''
    local room = self:getWidth() - 2 * TEXT_MARGIN
    self.fitting = true
    local cut = self:setElidedText(text, room)
    self.fitting = false
    self:setPhantom(not cut) -- only a cut text has a tooltip
    if cut then
        self:setTooltip(text)
    else
        self:removeTooltip()
    end
end

function UISunkenPillLabel:onTextChange(text)
    if self.fitting then
        return
    end
    self.fullText = text
    fit(self)
end

function UISunkenPillLabel:onGeometryChange(oldRect, newRect)
    if self.fullText and oldRect.width ~= newRect.width then
        fit(self)
    end
end

function UISunkenPillLabel:getFullText()
    return self.fullText or ''
end
