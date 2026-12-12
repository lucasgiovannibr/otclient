-- @docclass
-- TibiaItemSelectionGrid (data/styles/components/itemselectiongrid.otui): the grid where an item is chosen in the
-- Exaltation Forge and in the Weapon Proficiency window, as the official TibiaItemSelectionGrid.qml.
--   grid:setItems(entries, keepScroll)  entries: { id, tier, key, countText, tooltip, proficiencyLevel, mastery }
--   grid:setSelectedKey(key)            the entry with the white border ("key", by default "<id>_<tier>")
--   grid.onItemClick(grid, entry)       a slot was clicked; the screen decides and calls setSelectedKey
-- The pointer over a slot also counts as over the grid (onHoverChange), as slotEntered/slotExited of the QML.
UITibiaItemSelectionGrid = extends(UIWidget, 'UITibiaItemSelectionGrid')

local STAR_STEP = 4 -- the 5 px stars overlap by one

local function keyOf(entry)
    return entry.key or string.format('%d_%d', entry.id, entry.tier or 0)
end

function UITibiaItemSelectionGrid.create()
    local grid = UITibiaItemSelectionGrid.internalCreate()
    grid:setFocusable(false)
    grid.entries = {}
    return grid
end

function UITibiaItemSelectionGrid:getItems()
    return self.entries
end

function UITibiaItemSelectionGrid:getScrollBar()
    return self.slots.verticalScrollBar
end

local function addStars(slot, entry)
    local source = '/images/icons/icon-star-tiny-' .. (entry.mastery and 'gold' or 'silver')
    for index = 1, entry.proficiencyLevel or 0 do
        local star = g_ui.createWidget('TibiaItemSelectionStar', slot)
        star:setImageSource(source)
        star:addAnchor(AnchorLeft, 'parent', AnchorLeft)
        star:addAnchor(AnchorBottom, 'parent', AnchorBottom)
        star:setMarginLeft(2 + (index - 1) * STAR_STEP)
        star:setMarginBottom(2)
    end
end

function UITibiaItemSelectionGrid:addSlot(entry)
    local cell = g_ui.createWidget('TibiaItemSelectionSlot', self.slots)
    cell.key = keyOf(entry)
    local slot = cell.slot
    slot.item:setItemId(entry.id)
    ItemsDatabase.setRarityItem(slot.item, slot.item:getItem())
    ItemsDatabase.setTier(slot.item, entry.tier or 0)
    slot.count:setText(entry.countText or '')
    if entry.tooltip and entry.tooltip ~= '' then
        slot:setTooltip(entry.tooltip)
    end
    addStars(slot, entry)
    slot.onClick = function()
        signalcall(self.onItemClick, self, entry)
    end
    connect(slot, {
        onHoverChange = function(_, hovered)
            signalcall(self.onHoverChange, self, hovered)
        end
    })
    cell:setOn(cell.key == self.selectedKey)
end

-- keepScroll: the same list with new data, the list stays where the user left it
function UITibiaItemSelectionGrid:setItems(entries, keepScroll)
    local scrollBar = self:getScrollBar()
    local scroll = keepScroll and scrollBar and scrollBar:getValue() or 0
    self.entries = entries or {}
    self.slots:destroyChildren()
    for _, entry in ipairs(self.entries) do
        self:addSlot(entry)
    end
    if scrollBar then
        scrollBar:setValue(scroll)
    end
    -- the slots are laid out in the next cycle, and the range of the bar with them
    removeEvent(self.scrollEvent)
    self.scrollEvent = addEvent(function()
        self.scrollEvent = nil
        if self:isDestroyed() then
            return
        end
        if keepScroll and scrollBar and not scrollBar:isDestroyed() then
            scrollBar:setValue(scroll)
        else
            self:showSelected()
        end
    end)
end

function UITibiaItemSelectionGrid:getSelectedSlot()
    for _, cell in ipairs(self.slots:getChildren()) do
        if cell.key == self.selectedKey then
            return cell
        end
    end
end

-- the official view follows the chosen slot
function UITibiaItemSelectionGrid:showSelected()
    local cell = self:getSelectedSlot()
    if cell then
        self.slots:ensureChildVisible(cell)
    end
end

function UITibiaItemSelectionGrid:setSelectedKey(key)
    if self.selectedKey == key then
        return
    end
    self.selectedKey = key
    for _, cell in ipairs(self.slots:getChildren()) do
        cell:setOn(cell.key == key)
    end
    self:showSelected()
end

-- for the HTML screens: *item-click="<function that receives the entry>"
function UITibiaItemSelectionGrid:setItemClick(callback)
    self.onItemClick = function(_, entry)
        callback(entry)
    end
end

function UITibiaItemSelectionGrid:onDestroy()
    removeEvent(self.scrollEvent)
    signalcall(UIWidget.onDestroy, self)
end
