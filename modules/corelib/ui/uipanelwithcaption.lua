-- @docclass
-- TibiaPanelWithCaption (data/styles/components/frame.otui): titled panel that opens and closes by its caption.
--   expanded: false      starts closed
--   collapsible: false   no button and no click on the caption
--   panel:setExpanded(bool), panel:isExpanded(), panel.onExpandedChange(panel, expanded)
-- Closed, the panel keeps its children and is only cut at the caption (the style has `clipping: true`).

UIPanelWithCaption = extends(UICaptionFrame, 'UIPanelWithCaption')

-- official preferredHeight without content: captionHeight + 2
local COLLAPSED_HEIGHT = 19

function UIPanelWithCaption:onStyleApply(styleName, styleNode)
    UICaptionFrame.onStyleApply(self, styleName, styleNode)
    if styleNode['collapsible'] ~= nil then
        self.collapsible = toboolean(styleNode['collapsible'])
    end
    if styleNode['expanded'] ~= nil and self.expanded == nil then
        self.expanded = toboolean(styleNode['expanded'])
    end
end

function UIPanelWithCaption:onSetup()
    local collapsible = self.collapsible ~= false
    self:getChildById('captionArea'):setVisible(collapsible)
    self:getChildById('expandButton'):setVisible(collapsible)
    local expanded = self.expanded ~= false
    self.expanded = true
    self:getChildById('expandButton'):setChecked(true)
    self:setExpanded(expanded)
end

function UIPanelWithCaption:isExpanded()
    return self.expanded ~= false
end

function UIPanelWithCaption:setExpanded(expanded)
    expanded = expanded and true or false
    if expanded == self.expanded then
        return
    end
    self.expanded = expanded
    self:getChildById('expandButton'):setChecked(expanded)
    if expanded then
        self:setHeight(self.expandedHeight)
    else
        self.expandedHeight = self:getHeight()
        self:setHeight(COLLAPSED_HEIGHT)
    end
    signalcall(self.onExpandedChange, self, expanded)
end

function UIPanelWithCaption:toggleExpanded()
    self:setExpanded(not self:isExpanded())
end
