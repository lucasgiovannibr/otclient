-- @docclass
-- TibiaIconSelectionButton (data/styles/components/iconselectionbutton.otui): checkable button of 16x16 that
-- holds an icon, as the official one. The official icon sits in a layout centred on the button whose left and top
-- margins are iconOffset, so the offset takes part in the centring and half a pixel rounds down.
UITibiaIconSelectionButton = extends(UIButton, 'UITibiaIconSelectionButton')

function UITibiaIconSelectionButton.create()
    local button = UITibiaIconSelectionButton.internalCreate()
    button:setFocusable(false)
    button:setClickSound(2774)
    button.cursorPushed = false
    button.offset = { x = 0, y = 0 }
    return button
end

-- the engine adds the offset when it draws, so the rectangle is the centre of "icon plus margins"
function UITibiaIconSelectionButton:updateIconRect()
    local clip = self:getIconClip()
    if clip.width <= 0 or clip.height <= 0 then
        return
    end
    self:setIconRect({
        x = math.floor((self:getWidth() - clip.width - self.offset.x) / 2),
        y = math.floor((self:getHeight() - clip.height - self.offset.y) / 2),
        width = clip.width,
        height = clip.height
    })
end

function UITibiaIconSelectionButton:setIconOffset(offset)
    self.offset = { x = offset.x, y = offset.y }
    UIWidget.setIconOffset(self, offset)
    self:updateIconRect()
end

function UITibiaIconSelectionButton:setIconClip(clip)
    UIWidget.setIconClip(self, clip)
    self:updateIconRect()
end

-- picks an icon of a sheet whose cells stand side by side, with the size of the current clip
function UITibiaIconSelectionButton:setIconCell(index)
    local clip = self:getIconClip()
    self:setIconClip({ x = index * clip.width, y = 0, width = clip.width, height = clip.height })
end

-- alone, a click toggles; inside a UIRadioGroup the group takes the click and keeps one checked
function UITibiaIconSelectionButton:onClick()
    self:setChecked(not self:isChecked())
end

function UITibiaIconSelectionButton:onStyleApply(styleName, node)
    -- the class field hides the handlers connected to UIWidget (g_tooltip reads "tooltip" there)
    signalcall(UIWidget.onStyleApply, self, styleName, node)
    if node['icon-offset'] then
        self.offset = topoint(node['icon-offset'])
    end
    if node['icon-offset'] or node['icon-clip'] then
        self:updateIconRect()
    end
end
