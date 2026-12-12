-- @docclass
-- TibiaProficiencyPerk (data/styles/components/proficiencyperk.otui): icon of a Weapon Proficiency perk, as the
-- component of the official client (QML 0x1c598c0). It only draws states; the rules belong to the window.
--   icon:setPerkImage(source, clip)      32x32 cell of an official sheet, drawn at 2x
--   icon:setAugmentImage(source, clip)   16x16 seal on the top right corner; nil hides it
--   icon:setActive(on)                   colour, or grey with the dark frame
--   icon:setHighlighted(on)              animated glow: green, or magenta when shaped
--   icon:setShaped(on), setRank(rank)    badge on the bottom left corner
--   icon:setSelected(on)                 arrows around the frame
--   icon:setLocked(on)                   padlock on the bottom edge
--   icon:setInteractive(on)              hand cursor, tooltip (setPerkTooltip) and onPerkPressed(icon)

-- saturation -1 of the official MultiEffect; also used by the Wheel of Destiny
g_shaders.createFragmentShader('widget_grayscale', '/corelib/shaders/grayscale.frag', false)

UIProficiencyPerk = extends(UIWidget, 'UIProficiencyPerk')

-- SequentialAnimation of the official component: 27 steps of 150 ms over a strip of 40x40 frames
local GLOW_FRAMES = 27
local GLOW_FRAME_MS = 150
local GLOW_SIZE = 40
local GLOW_IMAGE = '/images/proficiency/backdrop_weaponmastery_highlight'
local GLOW_IMAGE_SHAPED = '/images/proficiency/backdrop_weaponmastery_manipulate_highlight'

-- the grey copy covers the colour one; under the mouse it is half transparent (saturation -0.5)
local function drawColours(self)
    local tint = self.hovered and not self.active
    for _, id in ipairs({ 'image', 'augment' }) do
        local colour, grey = self:getChildById(id), self:getChildById(id .. 'Grey')
        local used = id == 'image' or self.hasAugment
        colour:setVisible(used and (self.active or tint))
        grey:setVisible(used and not self.active)
        grey:setOpacity(tint and 0.5 or 1)
    end
end

local function showGlowFrame(self)
    self:getChildById('highlight'):setImageClip({ x = self.glowFrame * GLOW_SIZE, y = 0, width = GLOW_SIZE,
        height = GLOW_SIZE })
end

function UIProficiencyPerk:onSetup()
    self.active = true
    self.glowFrame = 0
    local image = self:getChildById('image')
    image.onClick = function() signalcall(self.onPerkPressed, self) end
    image.onHoverChange = function(widget, hovered)
        self.hovered = hovered
        drawColours(self)
        UIButton.onHoverChange(widget, hovered)
    end
    image.onDestroy = UIButton.onDestroy
end

function UIProficiencyPerk:onDestroy()
    removeEvent(self.glowEvent)
    self.glowEvent = nil
end

function UIProficiencyPerk:setPerkImage(source, clip)
    for _, id in ipairs({ 'image', 'imageGrey' }) do
        local widget = self:getChildById(id)
        widget:setImageSource(source)
        widget:setImageClip(clip)
    end
end

function UIProficiencyPerk:setAugmentImage(source, clip)
    self.hasAugment = source ~= nil
    if source then
        for _, id in ipairs({ 'augment', 'augmentGrey' }) do
            local widget = self:getChildById(id)
            widget:setImageSource(source)
            widget:setImageClip(clip)
        end
    end
    drawColours(self)
end

function UIProficiencyPerk:setActive(active)
    self.active = active and true or false
    self:getChildById('border'):setOn(self.active)
    self:getChildById('rank'):setOn(self.active)
    drawColours(self)
end

function UIProficiencyPerk:isActive()
    return self.active
end

function UIProficiencyPerk:setHighlighted(on)
    on = on and true or false
    self:getChildById('highlight'):setVisible(on)
    if on == (self.glowEvent ~= nil) then
        return
    end
    removeEvent(self.glowEvent)
    self.glowEvent = nil
    self.glowFrame = 0
    showGlowFrame(self)
    if on then
        self.glowEvent = cycleEvent(function()
            self.glowFrame = (self.glowFrame + 1) % GLOW_FRAMES
            showGlowFrame(self)
        end, GLOW_FRAME_MS)
    end
end

function UIProficiencyPerk:setShaped(shaped)
    self:getChildById('rank'):setVisible(shaped and true or false)
    self:getChildById('highlight'):setImageSource(shaped and GLOW_IMAGE_SHAPED or GLOW_IMAGE)
    showGlowFrame(self)
end

function UIProficiencyPerk:setRank(rank)
    self:getChildById('rank'):getChildById('value'):setText(tostring(rank or 0))
end

function UIProficiencyPerk:setSelected(on)
    self:getChildById('selection'):setVisible(on and true or false)
end

function UIProficiencyPerk:setLocked(on)
    self:getChildById('lock'):setVisible(on and true or false)
end

function UIProficiencyPerk:setInteractive(on)
    self:getChildById('image'):setPhantom(not on)
    self:getChildById('imageGrey'):setPhantom(true)
end

function UIProficiencyPerk:setPerkTooltip(text)
    self:getChildById('image'):setTooltip(text)
end
