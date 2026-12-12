-- TibiaKeyValueRowLayout (QML 15.40): one line "key: value": the key in "Caption" and, 5 px after it (marginRelated), the
-- value in "Dialog", with an optional icon (a coin) after the value.
-- Style: data/styles/components/keyvaluerow.otui. OTUI keys and setters:
--   key: <text>            setKey(text)
--   key-width: 100         setKeyTextWidth(width)    fixed width, text at the right; without it the key takes its own width
--   value: <text>          setValue(text or list)    a list goes from the longest to the shortest: the first that fits
--   value-width: 100       setValueTextWidth(width)  fixed width of the value
--   value-fill: false      setValueFillWidth(bool)   the value takes its own width, not the rest of the line
--   value-align: right     setValueAlignment(align)  'left' or 'right'
--   value-tooltip: <text>  setValueTooltip(text)     without it, a value cut with "..." shows the whole text
--   value-icon: <image>    setValueIcon(image, margin)    margin before the icon (5)

-- @docclass
UIKeyValueRowLayout = extends(UIWidget, 'UIKeyValueRowLayout')

local SPACING = 5

function UIKeyValueRowLayout.create()
    local row = UIKeyValueRowLayout.internalCreate()
    row:setPhantom(true)
    row:setFocusable(false)
    row.keyTextWidth = -1
    row.valueTextWidth = -1
    row.valueFillWidth = true
    row.valueAlignment = 'left'
    row.valueTexts = { '' }
    row.iconMargin = SPACING
    return row
end

function UIKeyValueRowLayout:updateLayout()
    local key, value, icon = self:getChildById('keyLabel'), self:getChildById('valueLabel'), self:getChildById('icon')
    if not icon then
        return -- the children come after the style
    end
    key:setText(self.keyText or '')
    key:setTextAlign(self.keyTextWidth > 0 and AlignTopRight or AlignTopLeft)
    local keyWidth = self.keyTextWidth > 0 and self.keyTextWidth or key:getTextSize().width
    key:setWidth(keyWidth)

    icon:setVisible(self.iconSource ~= nil)
    icon:setImageSource(self.iconSource or '')
    local iconRoom = self.iconSource and icon:getImageTextureWidth() + self.iconMargin or 0

    local left = keyWidth + SPACING
    local room = math.max(0, self:getWidth() - left - iconRoom)
    if self.valueTextWidth > 0 then
        room = math.min(room, self.valueTextWidth)
    end
    local cut = false
    for i, text in ipairs(self.valueTexts) do
        cut = value:setElidedText(text, room)
        if not cut then
            break
        end
    end
    local width = room
    if not self.valueFillWidth and self.valueTextWidth <= 0 then
        width = math.min(room, value:getTextSize().width)
    end
    value:setTextAlign(self.valueAlignment == 'right' and AlignTopRight or AlignTopLeft)
    value:setMarginLeft(left)
    value:setWidth(width)
    icon:setMarginLeft(left + width + self.iconMargin)

    local tooltip = self.valueTooltip or (cut and self.valueTexts[#self.valueTexts]) or ''
    value:setPhantom(tooltip == '')
    if tooltip ~= '' then
        value:setTooltip(tooltip)
    else
        value:removeTooltip()
    end
end

function UIKeyValueRowLayout:onSetup()
    self:updateLayout()
end

function UIKeyValueRowLayout:onGeometryChange(oldRect, newRect)
    if oldRect.width ~= newRect.width then
        self:updateLayout()
    end
end

function UIKeyValueRowLayout:setKey(text)
    self.keyText = text
    self:updateLayout()
end

function UIKeyValueRowLayout:getKey()
    return self.keyText or ''
end

function UIKeyValueRowLayout:setKeyTextWidth(width)
    self.keyTextWidth = width
    self:updateLayout()
end

function UIKeyValueRowLayout:setValue(value)
    self.valueTexts = type(value) == 'table' and value or { tostring(value or '') }
    self:updateLayout()
end

-- the text on the screen (cut or in its short form when the line is narrow)
function UIKeyValueRowLayout:getValue()
    local value = self:getChildById('valueLabel')
    return value and value:getText() or self.valueTexts[1]
end

function UIKeyValueRowLayout:setValueTextWidth(width)
    self.valueTextWidth = width
    self:updateLayout()
end

function UIKeyValueRowLayout:setValueFillWidth(fill)
    self.valueFillWidth = fill
    self:updateLayout()
end

function UIKeyValueRowLayout:setValueAlignment(alignment)
    self.valueAlignment = alignment
    self:updateLayout()
end

function UIKeyValueRowLayout:setValueTooltip(text)
    self.valueTooltip = text
    self:updateLayout()
end

function UIKeyValueRowLayout:setValueIcon(image, margin)
    self.iconSource = image
    self.iconMargin = margin or SPACING
    self:updateLayout()
end

function UIKeyValueRowLayout:onStyleApply(styleName, styleNode)
    signalcall(UIWidget.onStyleApply, self, styleName, styleNode)
    for name, value in pairs(styleNode) do
        if name == 'key' then
            self:setKey(value)
        elseif name == 'key-width' then
            self:setKeyTextWidth(tonumber(value))
        elseif name == 'value' then
            self:setValue(value)
        elseif name == 'value-width' then
            self:setValueTextWidth(tonumber(value))
        elseif name == 'value-fill' then
            self:setValueFillWidth(toboolean(value))
        elseif name == 'value-align' then
            self:setValueAlignment(value)
        elseif name == 'value-tooltip' then
            self:setValueTooltip(value)
        elseif name == 'value-icon' then
            self:setValueIcon(value, self.iconMargin)
        end
    end
end
