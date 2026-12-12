local function createActionBars()
    local bottomPanel = modules.game_interface.getBottomActionPanel()
    local leftPanel = modules.game_interface.getLeftActionPanel()
    local rightPanel = modules.game_interface.getRightActionPanel()

    for i = 1, 9 do
        local parent, index, layout, isVertical
        if i <= 3 then
            parent = bottomPanel
            index = i
            layout = '/modules/game_actionbar/otui/actionbar'
            isVertical = false
        elseif i <= 6 then
            parent = leftPanel
            index = i - 3
            layout = '/modules/game_actionbar/otui/sideactionbar'
            isVertical = true
        else
            parent = rightPanel
            index = i - 6
            layout = '/modules/game_actionbar/otui/sideactionbar'
            isVertical = true
        end

        actionBars[i] = g_ui.loadUI(layout, parent)
        actionBars[i]:setId("actionbar." .. i)
        actionBars[i].n = i
        actionBars[i].isVertical = isVertical
        parent:moveChildToIndex(actionBars[i], index)
    end
end

function onCreateActionBars()
    if #actionBars ~= 0 then
        return true
    end
    local gameMapPanel = modules.game_interface.gameMapPanel
    if not gameMapPanel then
        return true
    end
    if #actionBars == 0 then
        createActionBars()
    end
    activeActionBars = {}
    for i = 1, #actionBars do
        local actionbar = actionBars[i]
        local barState = ApiJson.getActionBar(i) or {}
        local enabled = barState.isVisible and true or false
        actionbar:setVisible(enabled)
        actionbar:setOn(enabled)
        setupActionBar(i)
        if enabled then
            addActiveActionBar(actionbar)
        end
    end
    resizeLockButtons()
end

local function updateLockIcon(button, optionKey)
    if not button then
        return
    end
    local locked = ApiJson.getClientOption(optionKey) and true or false
    button:setIcon(locked and "/images/icons/icon-locked" or "/images/icons/icon-unlocked")
    -- the text of the locked state of the official client is not known yet
    if locked then
        button:removeTooltip()
    else
        button:setTooltip(tr('Action Bars Unlocked: You can assign actions to or switch actions on action buttons by "drag&drop".'))
    end
end

local function getFirstVisibleButton(actionBar)
    for _, button in ipairs(actionBar.tabBar:getChildren()) do
        if button:isVisible() then
            return button
        end
    end
    return nil
end

local function getPrevInvisibleButton(actionBar)
    local lastButton = nil
    for _, button in ipairs(actionBar.tabBar:getChildren()) do
        if button:isVisible() then
            return lastButton
        end
        lastButton = button
    end
    return nil
end

local function getLastVisibleButton(actionBar)
    for _, button in ipairs(actionBar.tabBar:getReverseChildren()) do
        if button:isVisible() then
            return button
        end
    end
    return nil
end

local function getNextInvisibleChild(actionBar, firstIndex)
    for i, button in ipairs(actionBar.tabBar:getChildren()) do
        if i >= firstIndex and not button:isVisible() then
            return button
        end
    end
    return nil
end

function resizeLockButtons()
    local rightLockPanel = modules.game_interface.getRightLockPanel()
    local rightCount = getActiveRightBars()
    rightLockPanel:setVisible(true)
    updateLockIcon(rightLockPanel, "actionBarRightLocked")
    if rightCount >= 1 and rightCount <= 3 then
        rightLockPanel:setWidth(35 + (rightCount - 1) * 36 - 1)
        rightLockPanel:getParent():setWidth(((36 + (rightCount - 1) * 36)) + 1)
    else
        rightLockPanel:setWidth(0)
        rightLockPanel:getParent():setWidth(0)
        rightLockPanel:setVisible(false)
    end
    local bottomLockPanel = modules.game_interface.getBottomLockPanel()
    local bottomCount = getActiveBottomBars()
    bottomLockPanel:setVisible(true)
    updateLockIcon(bottomLockPanel, "actionBarBottomLocked")
    if bottomCount >= 1 and bottomCount <= 3 then
        bottomLockPanel:setHeight(34 + (bottomCount - 1) * 36)
    else
        bottomLockPanel:setHeight(0)
        bottomLockPanel:setVisible(false)
    end
    local leftLockPanel = modules.game_interface.getLeftLockPanel()
    local leftCount = getActiveLeftBars()
    leftLockPanel:setVisible(true)
    updateLockIcon(leftLockPanel, "actionBarLeftLocked")
    if leftCount >= 1 and leftCount <= 3 then
        leftLockPanel:setWidth(35 + (leftCount - 1) * 36 - 1)
        leftLockPanel:getParent():setWidth(((36 + (leftCount - 1) * 36)) + 1)
    else
        leftLockPanel:setWidth(0)
        leftLockPanel:getParent():setWidth(0)
        leftLockPanel:setVisible(false)
    end
end

-- arrows at the ends of the bar: disabled when there is nothing more in that direction
local function setScrollButtons(actionBar, prevEnabled, nextEnabled)
    actionBar.prevPanel.prev:setEnabled(prevEnabled)
    actionBar.prevPanel.first:setEnabled(prevEnabled)
    actionBar.nextPanel.next:setEnabled(nextEnabled)
    actionBar.nextPanel.last:setEnabled(nextEnabled)
end

function updateVisibleWidgets()
    for _, actionBar in pairs(actionBars) do
        if actionBar:isVisible() then
            local tabBar = actionBar.tabBar
            local children = tabBar:getChildren()
            local dimension = actionBar.isVertical and tabBar:getHeight() or tabBar:getWidth()
            local visibleCount = math.max(1, math.floor(dimension / 36))
            local firstIndex = actionBar.firstVisibleIndex or 1
            local totalChildren = #children
            
            -- If we can show all buttons, start from the beginning
            if visibleCount >= totalChildren then
                firstIndex = 1
            else
                -- Check if we're currently at or past the end
                local currentLastVisible = firstIndex + visibleCount - 1
                
                if currentLastVisible > totalChildren then
                    -- We're past the end, pull back to show the last N buttons
                    firstIndex = math.max(1, totalChildren - visibleCount + 1)
                elseif currentLastVisible < totalChildren then
                    -- We're not at the end yet, but check if window got bigger
                    -- and we can show more buttons by moving forward
                    local optimalFirstIndex = math.max(1, totalChildren - visibleCount + 1)
                    
                    -- If we were previously at the end and window got bigger,
                    -- or if we can move forward to show more without losing current view
                    if firstIndex > optimalFirstIndex then
                        -- Keep current position, we have space ahead
                    else
                        -- Try to show more at the end if we have space
                        local newFirstIndex = math.min(firstIndex, optimalFirstIndex)
                        firstIndex = newFirstIndex
                    end
                end
                
                -- Final bounds check
                firstIndex = math.max(1, math.min(firstIndex, totalChildren - visibleCount + 1))
            end
            
            -- Update the action bar's stored indices
            actionBar.firstVisibleIndex = firstIndex
            
            -- Apply visibility to buttons
            for i, button in ipairs(children) do
                if i >= firstIndex and i < firstIndex + visibleCount then
                    -- Lazy instantiation check: if button is a placeholder (no item property), inflate it
                    if not button.item then
                         modules.game_actionbar.updateButton(button)
                         -- updateButton replaces the widget in the hierarchy but 'button' var is now stale/destroyed.
                         -- We need to get the new widget which replaced it at the same index.
                         -- Since tabBar layout order matches child order (usually), and updateButton used moveChildToIndex,
                         -- the new button should be at index 'i'.
                         
                         -- Refresh children list might be expensive, so just get by index if possible
                         local newButton = tabBar:getChildByIndex(i)
                         if newButton then
                             newButton:setVisible(true)
                             actionBar.lastVisibleIndex = i
                         end
                    else
                        button:setVisible(true)
                        actionBar.lastVisibleIndex = i
                    end
                else
                    button:setVisible(false)
                end
            end
            -- Update navigation button states
            local prevEnabled = firstIndex > 1
            local nextEnabled = (firstIndex + visibleCount - 1) < totalChildren
            
            setScrollButtons(actionBar, prevEnabled, nextEnabled)
        end
    end
end

function moveActionButtons(widget)
    local dir = widget:getId()
    local actionBar = widget:getParent():getParent()
    local scroll = actionBar.actionScroll
    local tabBar = actionBar.tabBar
    local children = tabBar:getChildren()
    local reverseChildren = tabBar.getReverseChildren and tabBar:getReverseChildren() or {}
    local dimension = actionBar.isVertical and tabBar:getHeight() or tabBar:getWidth()
    local visibleCount = math.max(1, math.floor(dimension / 36))
    if dir == "next" then
        local firstVisible = getFirstVisibleButton(actionBar)
        if not firstVisible then
            return
        end
        local firstIndex = tabBar:getChildIndex(firstVisible)
        local nextInvisible = getNextInvisibleChild(actionBar, firstIndex)
        if not nextInvisible then
            return
        end
        firstVisible:setVisible(false)
        nextInvisible:setVisible(true)
        scroll:increment(36)
        actionBar.firstVisibleIndex = tabBar:getChildIndex(firstVisible) + 1
        actionBar.lastVisibleIndex = tabBar:getChildIndex(nextInvisible)
    elseif dir == "prev" then
        local prevInvisible = getPrevInvisibleButton(actionBar)
        local lastVisible = getLastVisibleButton(actionBar)
        if not prevInvisible then
            return
        end
        prevInvisible:setVisible(true)
        lastVisible:setVisible(false)
        scroll:decrement(36)
        actionBar.firstVisibleIndex = tabBar:getChildIndex(prevInvisible)
        actionBar.lastVisibleIndex = tabBar:getChildIndex(lastVisible) - 1
    elseif dir == "first" then
        for i, button in ipairs(children) do
            button:setVisible(i <= visibleCount)
        end
        actionBar.firstVisibleIndex = 1
        actionBar.lastVisibleIndex = tabBar:getChildIndex(getLastVisibleButton(actionBar))
        scroll:setValue(scroll:getMinimum())
    elseif dir == "last" then
        for i, button in ipairs(reverseChildren) do
            button:setVisible(i <= visibleCount)
        end
        actionBar.firstVisibleIndex = tabBar:getChildIndex(getFirstVisibleButton(actionBar))
        actionBar.lastVisibleIndex = #children
        scroll:setValue(scroll:getMaximum())
    end

    local prevEnabled = actionBar.firstVisibleIndex ~= 1
    local nextEnabled = actionBar.lastVisibleIndex ~= #children
    setScrollButtons(actionBar, prevEnabled, nextEnabled)
end

function changeLockStatus(button, barType)
    local barData = {
        ["Bottom"] = {
            option = "actionBarBottomLocked",
            startPos = 1,
            endPos = 3
        },
        ["Left"] = {
            option = "actionBarLeftLocked",
            startPos = 4,
            endPos = 6
        },
        ["Right"] = {
            option = "actionBarRightLocked",
            startPos = 7,
            endPos = 9
        }
    }
    local data = barData[barType]
    if not data then
        return true
    end
    ApiJson.toggleLockGroup(data.option, data.startPos, data.endPos)
    for i = data.startPos, data.endPos do
        actionBars[i].locked = ApiJson.isBarLocked(i)
    end
    updateLockIcon(button, data.option)
end

function unbindActionBarEvent(actionbar)
    for _, button in pairs(actionbar.tabBar:getChildren()) do
        if button.cache then
             if button.cache.hotkey then
                 unbindHotkey(button.cache.hotkey)
             end
             if button.cache.cooldownEvent then
                 removeEvent(button.cache.cooldownEvent)
             end
             resetButtonCache(button)
        end
    end
end

