-- @docclass
-- TibiaIconButton (data/styles/components/iconbutton.otui): a button that is only an image, like the official
-- TibiaIconButton (Button with background Image, fillMode Pad, padding 0, NoFocus): sourceDown while pressed or
-- checked (sourceChecked = sourceDown), sourceUp otherwise; no image of its own for disabled.
-- Style keys: "source: <path>" (uses <path>-up and <path>-down) or "source-up", "source-down", "source-checked";
-- "tooltip-checked" is the tooltip while checked (official tooltipTextChecked); "checkable: true" makes a click
-- toggle the checked state (official checkable); "source-disabled" for the few icons that ship a disabled image
-- (button-expert), since the official component has none.
UIIconButton = extends(UIButton, 'UIIconButton')

function UIIconButton.create()
    local button = UIIconButton.internalCreate()
    button:setFocusable(false)
    button:setClickSound(2774)
    button.cursorPushed = false
    return button
end

function UIIconButton:setSource(source)
    self.sourceUp = source .. '-up'
    self.sourceDown = source .. '-down'
    self:updateIconSource()
end

function UIIconButton:updateIconSource()
    local source = self.sourceUp
    if not self:isEnabled() and self.sourceDisabled then
        source = self.sourceDisabled
    elseif self:isPressed() then
        source = self.sourceDown or source
    elseif self:isChecked() or self:isOn() then
        source = self.sourceChecked or self.sourceDown or source
    end
    if source and source ~= self.currentSource then
        self.currentSource = source
        self:setImageSource(source)
    end
    if self.tooltipChecked then
        if not self.tooltipUnchecked then
            self.tooltipUnchecked = self:getTooltip()
        end
        self:setTooltip(self:isChecked() and self.tooltipChecked or self.tooltipUnchecked)
    end
end

function UIIconButton:onClick()
    if self.checkable then
        self:setChecked(not self:isChecked())
    end
end

-- the style is applied again on every state change (pressed, checked, on), so the image follows the state;
-- a state block that sets image-source itself (as the minimise button's $on) wins over source-up/-down
function UIIconButton:onStyleApply(styleName, node)
    -- the class field hides the handlers connected to UIWidget (g_tooltip reads "tooltip" there)
    signalcall(UIWidget.onStyleApply, self, styleName, node)
    local explicitImage = false
    for name, value in pairs(node) do
        if name == 'source' then
            self.sourceUp = value .. '-up'
            self.sourceDown = value .. '-down'
        elseif name == 'source-up' then
            self.sourceUp = value
        elseif name == 'source-down' then
            self.sourceDown = value
        elseif name == 'source-checked' then
            self.sourceChecked = value
        elseif name == 'source-disabled' then
            self.sourceDisabled = value
        elseif name == 'tooltip-checked' then
            self.tooltipChecked = value
        elseif name == 'checkable' then
            self.checkable = toboolean(value)
        elseif name == 'image-source' then
            explicitImage = true
        end
    end
    if explicitImage then
        self.currentSource = nil
        return
    end
    self:updateIconSource()
end

-- @docclass
-- TibiaAutorepeatIconButton (data/styles/components/iconbutton.otui): icon button that repeats while held, as the
-- official TibiaAutorepeatIconButton.qml (350 ms, then every 60 ms; see g_mouse.bindAutoRepeat).
--   button.onTrigger(button, modifiers)   official triggerFunction: the click (with the keys held) and each
--                                         repetition (modifiers 0)
UIAutorepeatIconButton = extends(UIIconButton, 'UIAutorepeatIconButton')

function UIAutorepeatIconButton.create()
    local button = UIAutorepeatIconButton.internalCreate()
    button:setFocusable(false)
    button:setClickSound(2774)
    button.cursorPushed = false
    g_mouse.bindAutoRepeat(button, function(self, modifiers)
        signalcall(self.onTrigger, self, modifiers)
    end)
    return button
end
