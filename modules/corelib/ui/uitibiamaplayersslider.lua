-- @docclass
-- TibiaMapLayersSlider (data/styles/components/maplayersslider.otui): the floor selector of the minimap and of the
-- Cyclopedia maps, with the behaviour of the official TibiaMapLayersSlider.qml.
-- "onLayerChange(slider, layer)" is called only when the user changes the floor, not by setLayer.
UITibiaMapLayersSlider = extends(UIWidget, 'UITibiaMapLayersSlider')

local LAYERS = 16
local SEA_LAYER = 7
local SPACING = 4 -- pixels from one floor to the next
local DRAG_THRESHOLD = 4 -- TibiaStyle.dragThreshold
local LAYER_WIDTH, LAYER_HEIGHT = 14, 8
local NORMAL, SELECTED, DISABLED = 0, 1, 2 -- rows of maplayers.png

function UITibiaMapLayersSlider.create()
    local slider = UITibiaMapLayersSlider.internalCreate()
    slider:setFocusable(false)
    slider.layer = SEA_LAYER
    slider.minimumLayer = 0
    slider.maximumLayer = LAYERS - 1
    slider.noLayers = false
    return slider
end

function UITibiaMapLayersSlider:onSetup()
    self.layers = {}
    -- the deepest first, so that the higher floors are drawn over it
    for layer = LAYERS - 1, 0, -1 do
        local widget = g_ui.createWidget('TibiaMapLayer', self)
        widget:setMarginTop(layer * SPACING)
        self.layers[layer] = widget
    end
    self:updateLayers()
end

function UITibiaMapLayersSlider:getLayer()
    return self.layer
end

function UITibiaMapLayersSlider:setLayer(layer)
    self.layer = math.max(self.minimumLayer, math.min(self.maximumLayer, layer))
    self:updateLayers()
end

-- floors outside the range are grey and cannot be chosen
function UITibiaMapLayersSlider:setLayerRange(minimum, maximum)
    self.minimumLayer = math.max(0, minimum)
    self.maximumLayer = math.max(self.minimumLayer, math.min(maximum, LAYERS - 1))
    self:setLayer(self.layer)
end

-- no map at all: every floor grey, no line and no mark
function UITibiaMapLayersSlider:setNoLayers(noLayers)
    self.noLayers = noLayers
    self:updateLayers()
end

function UITibiaMapLayersSlider:updateLayers()
    if not self.layers then
        return
    end
    self.line:setVisible(not self.noLayers)
    self.indicator:setVisible(not self.noLayers)
    self.indicator:setMarginTop(self.layer * SPACING)
    for layer = 0, LAYERS - 1 do
        local state = layer == self.layer and SELECTED or NORMAL
        if self.noLayers or layer < self.minimumLayer or layer > self.maximumLayer then
            state = DISABLED
        end
        self.layers[layer]:setImageClip({
            x = layer * LAYER_WIDTH, y = state * LAYER_HEIGHT, width = LAYER_WIDTH, height = LAYER_HEIGHT
        })
    end
end

function UITibiaMapLayersSlider:changeLayer(layer)
    if self.noLayers then
        return
    end
    local previous = self.layer
    self:setLayer(layer)
    if self.layer ~= previous then
        signalcall(self.onLayerChange, self, self.layer)
    end
end

function UITibiaMapLayersSlider:getLayerAt(mousePos)
    local y = math.max(0, math.min(self:getHeight(), mousePos.y - self:getY()))
    return math.floor(math.max(0, y - 3) / SPACING)
end

function UITibiaMapLayersSlider:onMousePress(mousePos, button)
    if button == MouseLeftButton then
        self.pressPoint = mousePos
        self.dragged = false
    end
    return true
end

function UITibiaMapLayersSlider:onMouseMove(mousePos)
    if not self.pressPoint then
        return false
    end
    local x, y = mousePos.x - self.pressPoint.x, mousePos.y - self.pressPoint.y
    if self.dragged or math.sqrt(x * x + y * y) >= DRAG_THRESHOLD then
        self.dragged = true
        self:changeLayer(self:getLayerAt(mousePos))
    end
    return true
end

function UITibiaMapLayersSlider:onMouseRelease(mousePos, button)
    if button ~= MouseLeftButton or not self.pressPoint then
        return true
    end
    self.pressPoint = nil
    if not self.dragged then
        local layer = self:getLayerAt(mousePos)
        if layer < SEA_LAYER then
            self:changeLayer(self.layer - 1)
        elseif layer > SEA_LAYER then
            self:changeLayer(self.layer + 1)
        end
    end
    return true
end

function UITibiaMapLayersSlider:onMouseWheel(mousePos, direction)
    self:changeLayer(self.layer + (direction == MouseWheelUp and -1 or 1))
    return true
end
