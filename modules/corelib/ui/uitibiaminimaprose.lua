-- @docclass
-- TibiaMinimapRose (data/styles/components/minimaprose.otui): the compass rose of the minimap and of the Cyclopedia
-- maps, with the formulas of the official TibiaMinimapRose.qml. "onRoseClick(rose, offsetX, offsetY)" tells the
-- direction of a click (-1, 0 or 1 in each axis; 0,0 is the centre, which brings the map back).
UITibiaMinimapRose = extends(UIWidget, 'UITibiaMinimapRose')

local SKY_WIDTH, SKY_HEIGHT = 124, 31
local BORDER = 6 -- "the automap rose has a border of 6 pixels"
local CENTRE_RADIUS, FIRST_THIRD, LAST_THIRD = 0.33, 0.33, 0.66

local DIRECTIONS = {
    [-1] = { [-1] = 'nw', [0] = 'n', [1] = 'ne' },
    [0] = { [-1] = 'w', [0] = 'idle', [1] = 'e' },
    [1] = { [-1] = 'sw', [0] = 's', [1] = 'se' }
}

-- every rose on the screen shows the same game time. A list, not a table keyed by widget: the engine hands a new
-- userdata for the same widget each time, so only "==" recognises it
local roses = {}
local worldTime = 0.5

function UITibiaMinimapRose.create()
    local rose = UITibiaMinimapRose.internalCreate()
    rose:setFocusable(false)
    rose.direction = 'idle'
    return rose
end

function UITibiaMinimapRose:onSetup()
    table.insert(roses, self)
    self:setTimeOfDay(worldTime)
end

function UITibiaMinimapRose:onDestroy()
    table.removevalue(roses, self)
    signalcall(UIWidget.onDestroy, self)
end

-- game time of every rose, from 0 (midnight) to 1
function UITibiaMinimapRose.setWorldTime(timeOfDay)
    worldTime = timeOfDay % 1
    for _, rose in ipairs(roses) do
        rose:setTimeOfDay(worldTime)
    end
end

-- the strip starts at noon and goes round; "sky" shows it from the current pixel on, "skyWrapped" its beginning again
function UITibiaMinimapRose:setTimeOfDay(timeOfDay)
    self.timeOfDay = timeOfDay
    local first = math.floor(SKY_WIDTH * (timeOfDay + 0.5) % SKY_WIDTH + BORDER) % SKY_WIDTH
    local width = math.min(self:getWidth(), SKY_WIDTH - first)
    self:placeSky(self.sky, 0, first, width)
    self:placeSky(self.skyWrapped, width, 0, self:getWidth() - width)
end

function UITibiaMinimapRose:placeSky(piece, x, first, width)
    piece:setVisible(width > 0)
    if width <= 0 then
        return
    end
    piece:breakAnchors()
    piece:addAnchor(AnchorLeft, 'parent', AnchorLeft)
    piece:addAnchor(AnchorTop, 'parent', AnchorTop)
    piece:setMarginLeft(x)
    piece:setMarginTop((self:getHeight() - SKY_HEIGHT) / 2)
    piece:setSize({ width = width, height = SKY_HEIGHT })
    piece:setImageClip({ x = first, y = 0, width = width, height = SKY_HEIGHT })
end

-- direction under a point of the screen: the centre inside a third of the radius, thirds of the side outside it
function UITibiaMinimapRose:getOffsetAt(mousePos)
    local x = (mousePos.x - self:getX()) / (self:getWidth() - 1)
    local y = (mousePos.y - self:getY()) / (self:getHeight() - 1)
    local fromCentreX, fromCentreY = x * 2 - 1, y * 2 - 1
    if math.sqrt(fromCentreX * fromCentreX + fromCentreY * fromCentreY) < CENTRE_RADIUS then
        return 0, 0
    end
    local function third(value)
        return value >= LAST_THIRD and 1 or value <= FIRST_THIRD and -1 or 0
    end
    return third(x), third(y)
end

function UITibiaMinimapRose:setDirection(direction)
    if self.direction == direction then
        return
    end
    self.direction = direction
    self.frame:setImageSource('/images/automap/automap-rose-' .. direction)
end

function UITibiaMinimapRose:light(mousePos)
    local x, y = self:getOffsetAt(mousePos)
    self:setDirection(DIRECTIONS[y][x])
    return x, y
end

function UITibiaMinimapRose:onMouseMove(mousePos)
    -- the engine also sends the move when another window covers the rose
    if self:isHovered() then
        self:light(mousePos)
    end
    return false
end

function UITibiaMinimapRose:onHoverChange(hovered)
    -- the class field hides the handlers connected to UIWidget (the tooltip opens there)
    signalcall(UIWidget.onHoverChange, self, hovered)
    if not hovered then
        self:setDirection('idle')
    end
end

function UITibiaMinimapRose:onClick(mousePos)
    signalcall(self.onRoseClick, self, self:light(mousePos))
end
