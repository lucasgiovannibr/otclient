WheelOfDestiny = {}
WheelOfDestiny.__index = WheelOfDestiny
WheelOfDestiny.pointInvested = {}
WheelOfDestiny.clickIndex = {}

WheelOfDestiny.equipedGems = {}
WheelOfDestiny.atelierGems = {}
WheelOfDestiny.basicModsUpgrade =  {}
WheelOfDestiny.supremeModsUpgrade =  {}
WheelOfDestiny.vocationId = 0
WheelOfDestiny.changeState = 0
WheelOfDestiny.extraGemPoints = 0
WheelOfDestiny.fromAchievementType = 0

WheelOfDestiny.passivePoints = {}
WheelOfDestiny.extraPassivePoints = {}

WheelOfDestiny.basicModCount = {}
WheelOfDestiny.supremeModCount = {}


WheelOfDestiny.equipedGemBonuses = {}

WheelOfDestiny.externalPreset = {}
WheelOfDestiny.internalPreset = {}
WheelOfDestiny.currentPreset = {}

WheelOfDestiny.mouseIndex = 0

WheelOfDestiny.revealedGems = {}

local openWheel = nil

local defaultExportString = {
  [0] = "",
  [1] = "K0AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
  [2] = "P0AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
  [3] = "S0AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
  [4] = "D0AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
  [5] = "M0AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
}

-- equipedGems holds the gem of each of the eight vessels, -1 for an empty one
local function normalizeEquipedGems(equipedGems)
  local normalized = {}
  for i = 1, #GemVessels.QUALITY do
    local value = type(equipedGems) == "table" and tonumber(equipedGems[i]) or nil
    normalized[i] = value or -1
  end
  return normalized
end
WheelOfDestiny.normalizeEquipedGems = normalizeEquipedGems
WheelOfDestiny.defaultExportString = defaultExportString

function WheelOfDestiny.getSliceIndex(position)
  local x = centerReferencePoint:getX()
  local y = centerReferencePoint:getY()

  
  local wheelClick = WheelSettings.topLeft
  if position.x <= x then
    
    if position.y > y then
      wheelClick = WheelSettings.bottomLeft
    else
      wheelClick = WheelSettings.topLeft
    end
    
  else
    
    if position.y > y then
      wheelClick = WheelSettings.bottomRight
    else
      wheelClick = WheelSettings.topRight
    end
  end

  local bigLargeCircle = Circle.new(x, y, BIG_LARGE_CIRCLE)
  local largeCircle = Circle.new(x, y, LARGE_CIRCLE)
  local bigMediumCircle = Circle.new(x, y, BIG_MEDIUM_CIRCLE)
  local mediumCircle = Circle.new(x, y, MEDIUM_CIRCLE)
  local smallCircle = Circle.new(x, y, SMALL_CIRCLE)

  for _, index in pairs(wheelClick) do
    repeat
    if WheelButtons[index] then
      local radius = WheelButtons[index].radius
      local circle = Circle.new(x, y, radius)
      if radius == BIG_LARGE_CIRCLE and (largeCircle:inArea(position) or bigMediumCircle:inArea(position) or mediumCircle:inArea(position) or smallCircle:inArea(position)) then
        break
      elseif radius == BIG_LARGE_CIRCLE then
        circle = bigLargeCircle
      elseif radius == LARGE_CIRCLE and (bigMediumCircle:inArea(position) or mediumCircle:inArea(position) or smallCircle:inArea(position)) then
        break
      elseif radius == LARGE_CIRCLE then
        circle = largeCircle
      elseif radius == BIG_MEDIUM_CIRCLE and (mediumCircle:inArea(position) or smallCircle:inArea(position)) then
        break
      elseif radius == BIG_MEDIUM_CIRCLE then
        circle = bigMediumCircle
      elseif radius == MEDIUM_CIRCLE and smallCircle:inArea(position) then
        break
      elseif radius == MEDIUM_CIRCLE then
        circle = mediumCircle
      elseif radius == SMALL_CIRCLE then
        circle = smallCircle
      end

      if circle:inArea(position) then
        if circle:isPointInSlice(position, WheelButtons[index].slice, WheelButtons[index].totalSlice) then
          return index
        end
      end

    end
    until true
  end

  return 0
end

function WheelOfDestiny.canAddPoints(index, ignoreMaxPoint)
  if WheelOfDestiny.vocationId == 0 then
    return false
  end

  if ignoreMaxPoint == nil then
    ignoreMaxPoint = false
  end

  local bonus = WheelBonus[index - 1]
  if not ignoreMaxPoint then
    if WheelOfDestiny.pointInvested[index] >= bonus.maxPoints then
      return false
    end
  end

  if not WheelOfDestiny.points then
    WheelOfDestiny.points = 0
  end

  local totalPoints = WheelOfDestiny.points + (WheelOfDestiny.extraGemPoints + WheelOfDestiny.scrollPoints)

  if not ignoreMaxPoint then
    if totalPoints - WheelOfDestiny.usedPoints <= 0 then
      return false
    end
  end

  if bonus.maxPoints == 50 then
    return true
  end

  local iconInfo = WheelNodes[index]
  if #iconInfo.connecteds == 0 then
    return true
  end

  for _, id in pairs(iconInfo.connecteds) do
    local bonus = WheelBonus[id - 1]
    local pointInvested = WheelOfDestiny.pointInvested[id]
    if pointInvested >= bonus.maxPoints then
      return true
    end
  end

  return false
end

-- what the player may do now: state 1 adds and removes (protection zone), 2 only adds; canAddPoints alone is the rule of
-- the slices, used also to check the points that come from the server
function WheelOfDestiny.canIncrease(index)
  return (WheelOfDestiny.changeState == 1 or WheelOfDestiny.changeState == 2) and WheelOfDestiny.canAddPoints(index)
end

function WheelOfDestiny.canRemovePoints(index)
  if not WheelOfDestiny.isLit(index) then
    return false
  end

  if WheelOfDestiny.changeState ~= 1 then
    return false
  end

  if WheelButtons[index].radius == BIG_LARGE_CIRCLE then
    return true
  end

  local iconInfo = WheelNodes[index]
  if not iconInfo.connections or #iconInfo.connections == 0 then
    return true
  end

  local c = WheelNodes[index].connections
  for _, id in pairs(c) do
    if WheelOfDestiny.isLit(id) and not canReachRootNodeFromNode(id, index) then
        return false
    end
  end

  return true
end

function WheelOfDestiny.isLit(index)
  return WheelOfDestiny.pointInvested[index] > 0
end

function WheelOfDestiny.isLitFull(index)
  return WheelOfDestiny.pointInvested[index] ==  WheelBonus[index - 1].maxPoints
end

function WheelOfDestiny.insertUnlockedThe(index)
  local iconInfo = WheelNodes[index]
  if #iconInfo.connections == 0 then
    return false
  end

  local bonus = WheelBonus[index - 1]
  local pointInvested = WheelOfDestiny.pointInvested[index]
  if pointInvested < bonus.maxPoints then
    return false
  end

  for _, id in pairs(iconInfo.connections) do
    local widgetFull = wheelPanel:recursiveGetChildById('fullColorWheel_'..id)
    widgetFull:setVisible(true)
    widgetFull:setOpacity(1)
  end
end

function WheelOfDestiny.removeUnlockedThe(index)
  local iconInfo = WheelNodes[index]
  if #iconInfo.connections == 0 then
    return false
  end

  for _, unlocked_point in pairs(iconInfo.connections) do
    local skipUnlock = {}
    for _alternative, alternative_unlocker in ipairs(WheelNodes[unlocked_point].connecteds) do
      if alternative_unlocker ~= index and WheelOfDestiny.isLit(alternative_unlocker) then
        skipUnlock[#skipUnlock + 1] = unlocked_point
      end
    end

    if not table.isIn(skipUnlock, unlocked_point) then
      local widgetFull = wheelPanel:recursiveGetChildById('fullColorWheel_'..unlocked_point)
      widgetFull:setVisible(false)
      widgetFull:setOpacity(1)
    end
  end

end

function WheelOfDestiny.onWheelClick(position)
  local index = WheelOfDestiny.getSliceIndex(position)
  if index == 0 then
    return
  end

  WheelOfDestiny.resetPassiveFocus()

  local pointInvested = WheelOfDestiny.pointInvested[index]
  if not pointInvested then
    return
  end

  if not wheelWindow:recursiveGetChildById('tabContent'):isVisible() then
    wheelWindow:recursiveGetChildById('tabContent'):setVisible(true)
  end

  WheelOfDestiny.clickIndex = index
  wheelPanel.borderSelectedWheel:setVisible(true)
  wheelPanel.borderSelectedWheel:setImageSource(WheelButtons[index].borderImageBase)

  local bonus = WheelBonus[index - 1]
  wheelOfDestinyWindow.selection.tabContent.information1:setTooltip(ConvictionTooltip)

  WheelOfDestiny.setSliceProgress(pointInvested, bonus.maxPoints)

  wheelOfDestinyWindow.selection.tabContent.dedicationTitle:setText("Dedication Perk")
  wheelOfDestinyWindow.selection.tabContent.convictionTitle:setText("Conviction Perk")
  wheelOfDestinyWindow.selection.tabContent.convictionTitle:setTextAlign(AlignCenter)

  WheelOfDestiny.configureDedication(index)
  WheelOfDestiny.configureConviction(index)
  WheelOfDestiny.checkManagerPointsButtons(index)
end

function WheelOfDestiny.onRemoveClick()
  wheelOfDestinyWindow.selection.tabContent.openAtelier:setVisible(false)
  WheelOfDestiny.clickIndex = 0
  wheelPanel.borderSelectedWheel:setVisible(false)
  wheelOfDestinyWindow:recursiveGetChildById('addArea'):setVisible(false)
  wheelOfDestinyWindow:recursiveGetChildById('rmvArea'):setVisible(false)

end

-- why the two buttons of one side are disabled (whyNoReduceTooltip and whyNoIncreaseTooltip of the official QML)
local function getDisabledReason(index, adding)
  local player = g_game.getLocalPlayer()
  local allowed = WheelOfDestiny.changeState == 1 or (adding and WheelOfDestiny.changeState == 2)
  if not allowed and player and not player:isPremium() then
    return tr("Only Premium players can use the Wheel of Destiny.\n\nGet Premium to benefit from the numerous advantages of the Wheel of Destiny.")
  end
  if not adding then
    if not allowed and WheelOfDestiny.isLit(index) then
      return tr("You need to be in a protection zone to change the Wheel of Destiny.")
    end
    return WheelOfDestiny.isLit(index) and
      tr("You cannot remove promotion points from this slice, as this would interrupt the connection to an adjacent slice.") or
      tr("This slice does not contain any promotion points that could be removed.")
  end
  if WheelOfDestiny.isLitFull(index) then
    return tr("This slice is already filled.")
  end
  if WheelOfDestiny.canAddPoints(index, true) and WheelOfDestiny.getFreePoints() == 0 then
    return tr("You have no promotion points left to spend.")
  end
  return tr("There must be a connected path from one of the central slices to this slice in order to be able to spend promotion points here.")
end

function WheelOfDestiny.checkManagerPointsButtons(index)
  for side, enabled in pairs({ add = WheelOfDestiny.canIncrease(index), rmv = WheelOfDestiny.canRemovePoints(index) }) do
    local area = wheelOfDestinyWindow:recursiveGetChildById(side .. 'Area')
    area:setVisible(true)
    area:getChildById(side .. 'Max'):setEnabled(enabled)
    area:getChildById(side .. 'One'):setEnabled(enabled)
    area:setTooltip(enabled and '' or getDisabledReason(index, side == 'add'))
  end
end

function WheelOfDestiny.onMouseRelease(self, mousePosition, mouseButton)
  if mouseButton ~= MouseRightButton then
    return
  end

  local index = WheelOfDestiny.getSliceIndex(mousePosition)
  if index == 0 then
    return
  end

  -- right click (onGridTileRightClicked of the official client): without keys fills the slice, with Shift and Ctrl adds
  -- the same as +1; a slice that can take no more (full, or no free points) is emptied
  if WheelOfDestiny.canIncrease(index) then
    local modifiers = g_keyboard.getModifiers()
    addPoints(index, modifiers == KeyboardNoModifier and math.huge or getPointStep(modifiers))
  elseif WheelOfDestiny.isLit(index) and (WheelOfDestiny.isLitFull(index) or WheelOfDestiny.getFreePoints() == 0) then
    removePoints(index, math.huge)
  else
    return
  end
  WheelOfDestiny.onWheelClick(mousePosition)
  return true
end

function WheelOfDestiny.onMouseMove(widget, position, offset)
  local index = WheelOfDestiny.getSliceIndex(position)
  if index == 0 then
    wheelPanel.focusSelectedWheel:setVisible(false)
    if WheelOfDestiny.mouseIndex ~= 0 then
      WheelOfDestiny.mouseIndex = 0
      showInformationIdle(true)
    end
    return
  end

  if WheelOfDestiny.mouseIndex == index then
    return
  end

  local bonus = WheelBonus[index - 1]
  local pointInvested = WheelOfDestiny.pointInvested[index]
  if not pointInvested then
    wheelPanel.focusSelectedWheel:setVisible(false)
    return
  end

  WheelOfDestiny.mouseIndex = index
  showInformationIdle(false)

  local bar = wheelOfDestinyWindow.info.tabContent.information.tabContent.dedicationPB2

  bar:setValue(pointInvested, 0, bonus.maxPoints)
  bar:setText(pointInvested.." / ".. bonus.maxPoints)
  -- no 1 px stub while the slice is empty (see WheelOfDestiny.setSliceProgress)
  bar:setImageSource(pointInvested > 0 and "/game_cyclopedia/images/ui/mosnter-bar" or "")
  bar:setPercent((pointInvested * 100 / bonus.maxPoints))

  wheelOfDestinyWindow.info.tabContent.information.tabContent.dedication2:setText(getDedicationBonus(index))
  if WheelOfDestiny.pointInvested[index] > 0 then
    wheelOfDestinyWindow.info.tabContent.information.tabContent.dedication2:setColor("#c0c0c0")
  else
    wheelOfDestinyWindow.info.tabContent.information.tabContent.dedication2:setColor("#707070")
  end

  local conviction = convictionParagraph(getConvictionBonus(index, true))
  if type(conviction) == "string" then
    wheelOfDestinyWindow.info.tabContent.information.tabContent.conviction2:setText(conviction)
    if WheelOfDestiny.pointInvested[index] >= bonus.maxPoints then
      wheelOfDestinyWindow.info.tabContent.information.tabContent.conviction2:setColor("#c0c0c0")
    else
      wheelOfDestinyWindow.info.tabContent.information.tabContent.conviction2:setColor("#707070")
    end
  elseif type(conviction) == "table" then
    wheelOfDestinyWindow.info.tabContent.information.tabContent.conviction2:setColoredText(conviction)
  end

  wheelPanel.focusSelectedWheel:setVisible(true)
  wheelPanel.focusSelectedWheel:setOpacity(1) -- the alpha is in WHEEL_HOVER_COLOR
  wheelPanel.focusSelectedWheel:setImageSource(WheelButtons[index].focusImageBase)
end

function WheelOfDestiny.insertPoint(index, points)
  local bonus = WheelBonus[index - 1]
  if points > 0 then
    wheelPanel:recursiveGetChildById('fullColorWheel_'..index):setVisible(true)
    wheelPanel:recursiveGetChildById('fullColorWheel_'..index):setOpacity(1)
    wheelPanel:recursiveGetChildById('colorWheel_'..index):setVisible(true)
    local button = WheelButtons[index]
    if points >= bonus.maxPoints then
      local maxcolor = 20
      if button.radius == BIG_LARGE_CIRCLE then
        maxcolor = 20
      elseif button.radius == LARGE_CIRCLE then
        maxcolor = 15
      elseif button.radius == BIG_MEDIUM_CIRCLE then
        maxcolor = 10
      elseif button.radius == MEDIUM_CIRCLE then
        maxcolor = 8
      elseif button.radius == SMALL_CIRCLE then
        maxcolor = 5
      end
      wheelPanel:recursiveGetChildById('colorWheel_'..index):setImageSource(button.colorImageBase .. maxcolor)
      wheelPanel:recursiveGetChildById('colorWheel_'..index):setOpacity(WHEEL_FILL_OPACITY)
      WheelOfDestiny.insertUnlockedThe(index)

      local widget = wheelPanel:recursiveGetChildById("icon"..index)
      local modIcon = widget:recursiveGetChildById("modIcon"..index)
      local iconInfo = WheelIcons[WheelOfDestiny.vocationId][index]

      widget:setImageClip(iconInfo.iconRect)
    else
      local maxcolor = math.floor(points / 10) + 1
      if maxcolor > 0 then
        wheelPanel:recursiveGetChildById('colorWheel_'..index):setImageSource(button.colorImageBase .. maxcolor)
        wheelPanel:recursiveGetChildById('colorWheel_'..index):setOpacity(WHEEL_FILL_OPACITY)
      end
    end
  elseif index ~= 15 and index ~= 16 and index ~= 21 and index ~= 22 then
    wheelPanel:recursiveGetChildById('fullColorWheel_'..index):setVisible(false)
    wheelPanel:recursiveGetChildById('colorWheel_'..index):setVisible(false)
  end

end


function WheelOfDestiny.removePoint(index, points)
  local bonus = WheelBonus[index - 1]
  if points > 0 then
    wheelPanel:recursiveGetChildById('fullColorWheel_'..index):setVisible(true)
    wheelPanel:recursiveGetChildById('fullColorWheel_'..index):setOpacity(1)
    wheelPanel:recursiveGetChildById('colorWheel_'..index):setVisible(true)
    local button = WheelButtons[index]
    if points >= bonus.maxPoints then
      local maxcolor = 20
      if button.radius == BIG_LARGE_CIRCLE then
        maxcolor = 20
      elseif button.radius == LARGE_CIRCLE then
        maxcolor = 15
      elseif button.radius == BIG_MEDIUM_CIRCLE then
        maxcolor = 10
      elseif button.radius == MEDIUM_CIRCLE then
        maxcolor = 8
      elseif button.radius == SMALL_CIRCLE then
        maxcolor = 5
      end

      wheelPanel:recursiveGetChildById('colorWheel_'..index):setImageSource(button.colorImageBase .. maxcolor)
      wheelPanel:recursiveGetChildById('colorWheel_'..index):setOpacity(WHEEL_FILL_OPACITY)
      WheelOfDestiny.insertUnlockedThe(index)
    else

      local maxcolor = math.floor(points / 10) + 1
      if maxcolor > 0 then
        wheelPanel:recursiveGetChildById('colorWheel_'..index):setImageSource(button.colorImageBase .. maxcolor)
        wheelPanel:recursiveGetChildById('colorWheel_'..index):setOpacity(WHEEL_FILL_OPACITY)
      end
    end
  else

    wheelPanel:recursiveGetChildById('fullColorWheel_'..index):setVisible(true)
    wheelPanel:recursiveGetChildById('colorWheel_'..index):setVisible(false)
  end
end

function WheelOfDestiny.onDestinyWheel(playerId, canView, changeState, vocationId, points, scrollPoints, pointInvested, usedPromotionScrolls, equipedGems, atelierGems, basicUpgraded, supremeUpgraded, earnedFromAchievements)
  if not table.isIn({1, 2, 3, 4, 5}, vocationId) then
    local cancelFunc = function()
      if openWheel then
        openWheel:destroy()
        openWheel = nil
      end
    end

    if not openWheel then
      openWheel = displayGeneralBox(tr('Info'), tr("To be able to use the Wheel of Destiny, a character must be at least level 51, be promoted and have active\nPremium Time."),
      { { text=tr('Ok'), callback=cancelFunc }}, cancelFunc)
      wheelWindow:hide()
    end
    return
  end

  if table.empty(WheelOfDestiny.internalPreset) then
    WheelOfDestiny.loadWheelPresets()
  end

  if not wheelWindow:isVisible() then
    wheelWindow:show()
    WheelOfDestiny.resetPassiveFocus()
  end

  resetWheel(true)

  -- moneyPanel and the fragment panels are TibiaCurrentBalanceView: they read the balances by themselves

  WheelOfDestiny.create(playerId, canView, changeState, vocationId, points, scrollPoints, pointInvested, usedPromotionScrolls, equipedGems, atelierGems, basicUpgraded, supremeUpgraded, earnedFromAchievements)
  WheelOfDestiny.rememberServerState()

  if gemAtelierWindow:isVisible() then
    GemAtelier.refresh()
  end

  wheelPanel.onMouseRelease = WheelOfDestiny.onMouseRelease

  local presetEnabled = (changeState == 1)
  local managePresetsButton = wheelWindow.mainPanel.wheelMenu.info.presetTabBar:getChildById('managePresetsButton')
  if not presetEnabled then
    toggleTabBarButtons('informationButton')
  end

  managePresetsButton:setEnabled(presetEnabled)

  if vocationId == 1 then
    wheelPanel.vocationWheel:setImageSource('/images/game/wheel/wheel-vocations/backdrop_skillwheel_knight')
    wheelPanel:recursiveGetChildById("perkIconTopLeft"):setImageClip("0 0 34 34")
    wheelPanel:recursiveGetChildById("perkIconTopRight"):setImageClip("34 0 34 34")
    wheelPanel:recursiveGetChildById("perkIconBottomLeft"):setImageClip("68 0 34 34")
    wheelPanel:recursiveGetChildById("perkIconBottomRight"):setImageClip("102 0 34 34")
  elseif vocationId == 2 then
    wheelPanel.vocationWheel:setImageSource('/images/game/wheel/wheel-vocations/backdrop_skillwheel_paladin')
    wheelPanel:recursiveGetChildById("perkIconTopLeft"):setImageClip("0 0 34 34")
    wheelPanel:recursiveGetChildById("perkIconTopRight"):setImageClip("136 0 34 34")
    wheelPanel:recursiveGetChildById("perkIconBottomLeft"):setImageClip("170 0 34 34")
    wheelPanel:recursiveGetChildById("perkIconBottomRight"):setImageClip("204 0 34 34")
  elseif vocationId == 3 then
    wheelPanel.vocationWheel:setImageSource('/images/game/wheel/wheel-vocations/backdrop_skillwheel_sorcerer')
    wheelPanel:recursiveGetChildById("perkIconTopLeft"):setImageClip("0 0 34 34")
    wheelPanel:recursiveGetChildById("perkIconTopRight"):setImageClip("238 0 34 34")
    wheelPanel:recursiveGetChildById("perkIconBottomLeft"):setImageClip("272 0 34 34")
    wheelPanel:recursiveGetChildById("perkIconBottomRight"):setImageClip("306 0 34 34")
  elseif vocationId == 4 then
    wheelPanel.vocationWheel:setImageSource('/images/game/wheel/wheel-vocations/backdrop_skillwheel_druid')
    wheelPanel:recursiveGetChildById("perkIconTopLeft"):setImageClip("0 0 34 34")
    wheelPanel:recursiveGetChildById("perkIconTopRight"):setImageClip("374 0 34 34")
    wheelPanel:recursiveGetChildById("perkIconBottomLeft"):setImageClip("340 0 34 34")
    wheelPanel:recursiveGetChildById("perkIconBottomRight"):setImageClip("408 0 34 34")
  elseif vocationId == 5 then
    wheelPanel.vocationWheel:setImageSource('/images/game/wheel/wheel-vocations/backdrop_skillwheel_monk')
    wheelPanel:recursiveGetChildById("perkIconTopLeft"):setImageClip("0 0 34 34")
    wheelPanel:recursiveGetChildById("perkIconTopRight"):setImageClip("442 0 34 34")
    wheelPanel:recursiveGetChildById("perkIconBottomLeft"):setImageClip("476 0 34 34")
    wheelPanel:recursiveGetChildById("perkIconBottomRight"):setImageClip("510 0 34 34")
  end
	
  WheelOfDestiny.updateFooterButtons()

	WheelOfDestiny.onCreate(vocationId)
	WheelOfDestiny.checkApplyButton()

	WheelOfDestiny.determinateCurrentPreset()
	WheelOfDestiny.updateCurrentPreset()
  WheelOfDestiny.configureVessels()
end

function WheelOfDestiny.onCreate(vocationId)
	for id, iconInfo in pairs(WheelIcons[vocationId]) do
    local widget = wheelPanel:recursiveGetChildById("icon"..id)
    local modIcon = widget:recursiveGetChildById("modIcon"..id)
		
    if widget then
      local pointInvested = WheelOfDestiny.pointInvested[id]
      local bonus = WheelBonus[id - 1]
      widget:setImageClip(iconInfo.iconRect)
    end

    local widget = wheelPanel:recursiveGetChildById("smallicon"..id)
    if widget then
      widget:setImageClip(iconInfo.miniIconRect)
    end
  end
	
  local totalPoints = WheelOfDestiny.points + (WheelOfDestiny.extraGemPoints + WheelOfDestiny.scrollPoints)
  wheelOfDestinyWindow.selection.points:setText(totalPoints - WheelOfDestiny.usedPoints .. " / ".. totalPoints)
	
  wheelPanel:recursiveGetChildById('fullColorWheel_15'):setVisible(true)
  wheelPanel:recursiveGetChildById('fullColorWheel_16'):setVisible(true)
  wheelPanel:recursiveGetChildById('fullColorWheel_21'):setVisible(true)
  wheelPanel:recursiveGetChildById('fullColorWheel_22'):setVisible(true)

  WheelOfDestiny.configureDedicationPerk()
  WheelOfDestiny.configureConvictionPerk()
  WheelOfDestiny.configureVessels()
  WheelOfDestiny.configureSummary()
  WheelOfDestiny.configurePassives()
	
  if gemAtelierWindow:isVisible() then
	  GemAtelier.refresh()
  end
	
  if fragmentWindow:isVisible() then
    -- Preserve current search text and filter when refreshing after enhance
    local searchWidget = fragmentWindow:recursiveGetChildById('searchText')
    local currentSearch = searchWidget and searchWidget:getText() or ""
    Workshop.showFragmentList(false, false, true, currentSearch)
  end
end

-- Points of one click on +1/-1 (TSkillWheelPageController of the 15.40 client): Shift 10, Ctrl 100, both 1000.
function getPointStep(modifiers)
  local step = bit.band(modifiers, KeyboardShiftModifier) ~= 0 and 10 or 1
  if bit.band(modifiers, KeyboardCtrlModifier) ~= 0 then
    step = step * 100
  end
  return step
end

function WheelOfDestiny.getFreePoints()
  local total = (WheelOfDestiny.points or 0) + WheelOfDestiny.extraGemPoints + WheelOfDestiny.scrollPoints
  return math.max(total - WheelOfDestiny.usedPoints, 0)
end

local function setSlicePoints(index, points)
  local added = points > WheelOfDestiny.pointInvested[index]
  WheelOfDestiny.pointInvested[index] = points

  WheelOfDestiny.setSliceProgress(points, WheelBonus[index - 1].maxPoints)
  WheelOfDestiny.configureDedication(index)
  WheelOfDestiny.configureConviction(index)

  if added then
    WheelOfDestiny.insertPoint(index, points)
    WheelOfDestiny.insertUnlockedThe(index)
  else
    WheelOfDestiny.removePoint(index, points)
    WheelOfDestiny.removeUnlockedThe(index)
  end

  WheelOfDestiny.passivePoints = table.reserve(4, 0)

  local usedPoints = 0
  for id, invested in pairs(WheelOfDestiny.pointInvested) do
    usedPoints = usedPoints + invested
    local bonus = WheelBonus[id - 1]
    WheelOfDestiny.passivePoints[bonus.domain] = WheelOfDestiny.passivePoints[bonus.domain] + invested
  end

  WheelOfDestiny.usedPoints = usedPoints

  local totalPoints = WheelOfDestiny.points + (WheelOfDestiny.extraGemPoints + WheelOfDestiny.scrollPoints)
  wheelOfDestinyWindow.selection.points:setText(totalPoints - WheelOfDestiny.usedPoints .. " / ".. totalPoints)

  WheelOfDestiny.checkManagerPointsButtons(index)
  WheelOfDestiny.configureDedicationPerk()
  WheelOfDestiny.configureConvictionPerk()
  WheelOfDestiny.configureVessels()
  WheelOfDestiny.configureSummary()
  WheelOfDestiny.configurePassives()

  if added and WheelOfDestiny.changeState == 2 then
    onWheelOfDestinyApply(false, false)
  end

  WheelOfDestiny.checkApplyButton()
end

-- count is limited by the points still free and by what fits in the slice
function addPoints(index, count)
  if index == 0 then
    return
  end
  local invested = WheelOfDestiny.pointInvested[index]
  count = math.min(count, WheelOfDestiny.getFreePoints(), WheelBonus[index - 1].maxPoints - invested)
  if count > 0 and WheelOfDestiny.canIncrease(index) then
    setSlicePoints(index, invested + count)
  end
end

function removePoints(index, count)
  if index == 0 then
    return
  end
  local invested = WheelOfDestiny.pointInvested[index]
  if WheelOfDestiny.canRemovePoints(index) then
    setSlicePoints(index, invested - math.min(count, invested))
  end
end

function onAddMax()
  addPoints(WheelOfDestiny.clickIndex, math.huge)
end

function onRmvMax()
  removePoints(WheelOfDestiny.clickIndex, math.huge)
end

-- What the server has (last 0x5F packet or last Apply): the footer buttons compare against it.
function WheelOfDestiny.rememberServerState()
  WheelOfDestiny.serverState = {
    pointInvested = table.copy(WheelOfDestiny.pointInvested or {}),
    equipedGems = normalizeEquipedGems(WheelOfDestiny.equipedGems)
  }
end

function WheelOfDestiny.hasPendingChanges()
  local state = WheelOfDestiny.serverState
  if not state then
    return false
  end
  for index = 1, #WheelNodes do
    if (WheelOfDestiny.pointInvested[index] or 0) ~= (state.pointInvested[index] or 0) then
      return true
    end
  end
  local gems = normalizeEquipedGems(WheelOfDestiny.equipedGems)
  for index, gem in ipairs(state.equipedGems) do
    if gems[index] ~= gem then
      return true
    end
  end
  return false
end

-- Ok, Apply and Reset only work while there is something to send or to undo; Close is always enabled.
-- The tooltip is the official text (client.en.qm 15.40, skill_wheel_dialog_no_changes).
-- ASSUMED(15.40): Reset undoes the changes not applied yet (it is not a "remove all points" button).
function WheelOfDestiny.updateFooterButtons()
  if not wheelWindow then
    return
  end
  local allowed = WheelOfDestiny.changeState == 1 or WheelOfDestiny.changeState == 2
  local changed = allowed and WheelOfDestiny.hasPendingChanges()
  local hint = (allowed and not changed) and tr("You haven't made any changes in the Wheel of Destiny.") or ''
  for _, id in ipairs({'ok', 'apply', 'reset'}) do
    local button = wheelWindow:getChildById(id)
    if button then
      button:setEnabled(changed)
      button:setTooltip(hint)
    end
  end
  local close = wheelWindow:getChildById('close')
  if close then
    close:setText(tr('Close'))
  end
end

-- Reset button: back to what the server has, without sending anything.
function revertWheelChanges()
  local state = WheelOfDestiny.serverState
  if not state or not WheelOfDestiny.hasPendingChanges() then
    return
  end
  local points = table.copy(state.pointInvested)
  local gems = table.copy(state.equipedGems)
  local preset = WheelOfDestiny.currentPreset
  local oldPoints = preset and preset.pointInvested and table.copy(preset.pointInvested)
  local oldGems = preset and preset.equipedGems and table.copy(preset.equipedGems)

  resetWheel(true)

  if preset then
    preset.pointInvested = oldPoints
    preset.equipedGems = oldGems
  end
  WheelOfDestiny.create(WheelOfDestiny.playerId, WheelOfDestiny.canView, WheelOfDestiny.changeState, WheelOfDestiny.vocationId,
    WheelOfDestiny.levelPoints or WheelOfDestiny.points or 0, WheelOfDestiny.scrollPoints, points, WheelOfDestiny.usedPromotionScrolls,
    gems, WheelOfDestiny.atelierGems, WheelOfDestiny.basicModsUpgrade, WheelOfDestiny.supremeModsUpgrade, WheelOfDestiny.fromAchievementType)
  if gemAtelierWindow and gemAtelierWindow:isVisible() then
    GemAtelier.refresh()
  end
  WheelOfDestiny.updateFooterButtons()
end

function resetWheel(ignoreprotocol)
  WheelOfDestiny.passivePoints = table.reserve(4, 0)

  for index, connection in ipairs(WheelNodes) do
    repeat
    if WheelOfDestiny.vocationId ~= 0 then
      local widget = wheelPanel:recursiveGetChildById("icon"..index)
      local modIcon = widget:recursiveGetChildById("modIcon"..index)
      local iconInfo = WheelIcons[WheelOfDestiny.vocationId][index]
      widget:setImageSource("/images/game/wheel/icons-skillwheel-mediumperks")
      widget:setImageClip(iconInfo.iconRect)
      widget:setSize(tosize("30 30"))
      if modIcon then
        modIcon:setVisible(false)
      end
    end

    if WheelButtons[index].radius == SMALL_CIRCLE then
      wheelPanel:recursiveGetChildById('fullColorWheel_'..index):setVisible(true)
      wheelPanel:recursiveGetChildById('colorWheel_'..index):setVisible(false)
      break
    end

    wheelPanel:recursiveGetChildById('fullColorWheel_'..index):setVisible(false)
    wheelPanel:recursiveGetChildById('colorWheel_'..index):setVisible(false)

    until true

    WheelOfDestiny.pointInvested[index] = 0
  end

  -- the gems stay in their vessels (as in the official client): a gem in a locked vessel has no effect, and it
  -- works again as soon as the Gem Vessel perk is filled. The server keeps them the same way.
  WheelOfDestiny.equipedGemBonuses = {}

  WheelOfDestiny.configureDedicationPerk()
  WheelOfDestiny.configureConvictionPerk()
  WheelOfDestiny.configureVessels()
  WheelOfDestiny.configureSummary()
  onWheelOfDestinyApply(false, ignoreprotocol)
end

function WheelOfDestiny.configureDedication(index)
  wheelOfDestinyWindow.selection.tabContent.dedication:setWidth("185")
  wheelOfDestinyWindow.selection.tabContent.dedication:setHeight(26)
  wheelOfDestinyWindow.selection.tabContent.dedication:setText(getDedicationBonus(index))
  wheelOfDestinyWindow.selection.tabContent.information:setTooltip(getDedicationTooltip(index))
  if WheelOfDestiny.pointInvested[index] > 0 then
    wheelOfDestinyWindow.selection.tabContent.dedication:setColor("#c0c0c0")
  else
    wheelOfDestinyWindow.selection.tabContent.dedication:setColor("#707070")
  end
end

-- Conviction text of the Selection and Information panels: the first line is the title, the rest becomes one
-- paragraph that the label wraps (the fixed line breaks of the texts were made for the wider tooltip)
function convictionParagraph(text)
  if type(text) ~= "string" then
    return text
  end
  local title, rest = text:match("^([^\n]*)\n(.+)$")
  if not rest then
    return text
  end
  return title .. "\n" .. rest:gsub("%s*\n%s*", " ")
end

-- progress bar of the selected slice; UIProgressBarSD always draws at least 1 px, so the bar image is
-- removed while the slice has no points
function WheelOfDestiny.setSliceProgress(points, maxPoints)
  local bar = wheelOfDestinyWindow.selection.tabContent.dedicationPb
  bar:setValue(points, 0, maxPoints)
  bar:setText(points .. " / " .. maxPoints)
  bar:setImageSource(points > 0 and "/images/game/wheel/progressBar" or "")
end

function WheelOfDestiny.configureConviction(index)
  local bonus = WheelBonus[index - 1]
  wheelOfDestinyWindow.selection.tabContent.openAtelier:setVisible(bonus.conviction == "vessel")
  local conviction = convictionParagraph(getConvictionBonus(index))

  local tooltip = getConvictionBonusTooltip(index)
  if type(conviction) == "string" then
    wheelOfDestinyWindow.selection.tabContent.conviction:setTooltip(tooltip)
    wheelOfDestinyWindow.selection.tabContent.conviction:setText(conviction)

    if WheelOfDestiny.pointInvested[index] >= bonus.maxPoints then
      wheelOfDestinyWindow.selection.tabContent.conviction:setColor("#c0c0c0")
    else
      wheelOfDestinyWindow.selection.tabContent.conviction:setColor("#707070")
    end
  elseif type(conviction) == "table" then
    wheelOfDestinyWindow.selection.tabContent.conviction:setTooltip(tooltip)
    wheelOfDestinyWindow.selection.tabContent.conviction:setColoredText(conviction)
  end

end

function WheelOfDestiny.configureDedicationPerk()
  local health = 0
  local mana = 0
  local cap = 0
  local mitigation = 0

  local vocation = WheelOfDestiny.vocationId

  for id, bonus in pairs(WheelBonus) do
    repeat
    local index = id + 1
    if not WheelOfDestiny.isLit(index) then
      break
    end
    local points = WheelOfDestiny.pointInvested[index]
    local attribute = WheelConsts[bonus.dedication]

    if bonus.dedication ==  "capacity" then
      cap = cap + (points * attribute[vocation])
    elseif bonus.dedication ==  "mana" then
      mana = mana + (points * attribute[vocation])
    elseif bonus.dedication ==  "health" then
      health = health +  (points * attribute[vocation])
    elseif bonus.dedication ==  "mitigation" then
      mitigation = mitigation +  (points * attribute)
    elseif bonus.dedication ==  "lifemana" then
      health = health +  (points * attribute["life"][vocation])
      mana = mana +  (points * attribute["mana"][vocation])
    end

    until true
  end

  wheelOfDestinyWindow.dedicationPerks.tabContent.hitPoints.value:setText((health > 0 and "+" or "") .. health)
  wheelOfDestinyWindow.dedicationPerks.tabContent.manaPoints.value:setText((mana > 0 and "+" or "") .. mana)
  wheelOfDestinyWindow.dedicationPerks.tabContent.capPoints.value:setText((cap > 0 and "+" or "") .. cap)
  -- the official window shows a plain "0%" while no mitigation perk is filled
  wheelOfDestinyWindow.dedicationPerks.tabContent.mitigationPoints.value:setText(mitigation == 0 and "0%" or string.format("%.2f%%", mitigation))
end

function WheelOfDestiny.configureConvictionPerk()
  wheelOfDestinyWindow.convictionPerks.tabContent:destroyChildren()
  wheelOfDestinyWindow.convictionPerks.tabContentScroll:setVisible(false)

  local convictions = getConvictionPerks()

  if #convictions > 8 then
    wheelOfDestinyWindow.convictionPerks.tabContentScroll:setVisible(true)
  end

  for _, i in pairs(convictions) do
    local widget = g_ui.createWidget("PerksPanel", wheelOfDestinyWindow.convictionPerks.tabContent)
    widget.perk:setText(i.perk)
    if i.stringPoint then
      widget.value:setText(i.stringPoint)
    else
      widget.value:setVisible(false)
    end
    if i.tooltip then
      widget.info:setTooltip(i.tooltip)
    else
      widget.info:setVisible(false)
    end
  end
end

-- value column of the Vessels list: always signed; percent for augments, mitigation and the supreme
-- percent mods; a value that already carries its unit (resistances, "-2s") is shown as it is
local function vesselValueText(data)
  local value = data.value
  if value == -1 or value == nil then
    return nil
  end
  local number = tonumber(value)
  if not number then
    return tostring(value)
  end
  local text = string.format("%.2f", math.abs(number)):gsub("0+$", ""):gsub("%.$", "")
  local percent = data.bonusType == "augment" or data.bonusType == "mitigation" or data.bonusType == "special"
  return (number < 0 and "-" or "+") .. text .. (percent and "%" or "")
end

function WheelOfDestiny.configureVessels()
  GemVessels.rebuildBonuses()
  local container = wheelOfDestinyWindow.vessels.tabContent
  local scrollBar = wheelOfDestinyWindow.vessels.tabContentScroll

  container:destroyChildren()
  scrollBar:setVisible(false)

  local bonus = getVesselBonus()
  for i, data in ipairs(bonus) do
    local widget = g_ui.createWidget("PerksPanel", container)
    widget:setHeight(16)

    if not data.text or data.text == "" then
      data.text = "(Unknown)"
    end

    local valueText = vesselValueText(data)
    widget.value:setVisible(valueText ~= nil)
    if valueText then
      widget.value:setText(valueText)
    end

    -- the name takes what the value and the help icon leave free, and is shortened only if it does not fit
    local free = widget:getWidth() - (valueText and widget.value:getTextSize().width + 6 or 0) - 16
    local name = data.fullText or data.text
    widget.perk:setText(name)
    local cut = #name
    while widget.perk:getTextSize().width > free and cut > 4 do
      cut = cut - 1
      widget.perk:setText(name:sub(1, cut) .. "...")
    end

    if data.tooltip then
      widget.info:setVisible(true)
      widget.info:setTooltip(data.tooltip)
    end
  end

  if scrollBar:getMaximum() > 0 then
    scrollBar:setVisible(true)
  end
end


function WheelOfDestiny.configureSummary()
  if not wheelOfDestinyWindow.summary.tabContent:isVisible() then
    return
  end

  wheelOfDestinyWindow.summary.tabContent:destroyChildren()

  local health = 0
  local mana = 0
  local cap = 0
  local mitigation = 0

  local vocation = WheelOfDestiny.vocationId

  for id, bonus in pairs(WheelBonus) do
    repeat
    local index = id + 1
    if not WheelOfDestiny.isLit(index) then
      break
    end
    local points = WheelOfDestiny.pointInvested[index]
    local attribute = WheelConsts[bonus.dedication]

    if bonus.dedication ==  "capacity" then
      cap = cap + (points * attribute[vocation])
    elseif bonus.dedication ==  "mana" then
      mana = mana + (points * attribute[vocation])
    elseif bonus.dedication ==  "health" then
      health = health +  (points * attribute[vocation])
    elseif bonus.dedication ==  "mitigation" then
      mitigation = mitigation +  (points * attribute)
    elseif bonus.dedication ==  "lifemana" then
      health = health +  (points * attribute["life"][vocation])
      mana = mana +  (points * attribute["mana"][vocation])
    end

    until true
  end

  -- normal gem bonusses
  for i, k in pairs(WheelOfDestiny.equipedGemBonuses) do
		repeat
		if k.bonusID == -1 then
			break
		end

		local bonus = k.supreme and SupremeGemDescription[k.bonusID] or RegularGemDescription[k.bonusID]
    if not k.supreme then
      if bonus.type1 == "life" or bonus.type2 == "life" then
        local type1 = getValueByVocation(bonus.type1, bonus.step)
        local type2 = getValueByVocation(bonus.type2, bonus.step)
        health = health + (type1 + type2)
      end

      if bonus.type1 == "capacity" or bonus.type2 == "capacity" then
        local type1 = getValueByVocation(bonus.type1, bonus.step)
        local type2 = getValueByVocation(bonus.type2, bonus.step)
        cap = cap + (type1 + type2)
      end

      if bonus.type1 == "mana" or bonus.type2 == "mana" then
        local type1 = getValueByVocation(bonus.type1, bonus.step)
        local type2 = getValueByVocation(bonus.type2, bonus.step)
        mana = mana + (type1 + type2)
      end

      if bonus.type1 == "mitigation" or bonus.type2 == "mitigation" then
        local type1 = getValueByVocation(bonus.type1, bonus.step)
        local type2 = getValueByVocation(bonus.type2, bonus.step)
        mitigation = mitigation + (type1 + type2)
      end
    end
    until true
  end

  -- damage and healing
  local damage = 0

  -- wheel damage
  for _, points in ipairs(WheelOfDestiny.passivePoints) do
    if points >= 1000 then
      damage = damage + 20
    elseif points >= 500 then
      damage = damage + 9
    elseif points >= 250 then
      damage = damage + 4
    end
  end

  damage = damage + GemAtelier:getDamageAndHealing()

  if damage > 0 then
    local widget = g_ui.createWidget("PerksPanel", wheelOfDestinyWindow.summary.tabContent)
    widget.perk:setText("Damage and Healing")
    widget.value:setText("+" .. damage)
    widget.info:setVisible(false)
    g_ui.createWidget("HorizontalSeparator", wheelOfDestinyWindow.summary.tabContent)
  end
  -- separator

  local f_table = {
    [1] = "Hit Points",
    [2] = "Mana",
    [3] = "Capacity",
    [4] = "Mitigation Mult.",
    [5] = "Life Leech",
    [6] = "Mana Leech",
  }

  local convictions = getConvictionPerks()
  for _, t in ipairs(f_table) do
    repeat
    local widget = g_ui.createWidget("PerksPanel", wheelOfDestinyWindow.summary.tabContent)
    widget.perk:setText(t)
    widget.info:setVisible(false)
    if t == "Hit Points" then
      widget.value:setText((health > 0 and "+" or "") .. health)
    elseif t == "Mana" then
      widget.value:setText((mana > 0 and "+" or "") .. mana)
    elseif t == "Capacity" then
      widget.value:setText((cap > 0 and "+" or "") .. cap)
    elseif t == "Mitigation Mult." then
      widget.value:setText(string.format("%.2f%%", mitigation))
      widget.info:setTooltip('Increase your mitigation multiplicatively.')
      widget.info:setVisible(true)
    elseif t == "Life Leech" then
      local lifeleech = convictions[WheelConvictionOrder["lifeleech"]]
      if not lifeleech or lifeleech.points == 0 then
        widget:destroy()
        break
      end

      widget.value:setText(lifeleech.stringPoint)
      widget.info:setVisible(false)
    elseif t == "Mana Leech" then
      local manaleech = convictions[WheelConvictionOrder["manaleech"]]
      if not manaleech or manaleech.points == 0 then
        widget:destroy()
        break
      end

      widget.value:setText(manaleech.stringPoint)
      widget.info:setVisible(false)
    else
      widget:destroy()
    end
    until true
  end

  -- separator
  g_ui.createWidget("HorizontalSeparator", wheelOfDestinyWindow.summary.tabContent)

  -- special and skill
  local f_table = {
    [1] = "special_1",
    [2] = "special_2",
    [3] = "special_3",
    [4] = "special_4",
    [5] = "skill",
  }

  local hasCreated = false
  for _, t in ipairs(f_table) do
    repeat
    local widget = g_ui.createWidget("PerksPanel", wheelOfDestinyWindow.summary.tabContent)
    local c = convictions[WheelConvictionOrder[t]]
    if not c then
      widget:destroy()
      break
    end

    widget.perk:setText(c.perk)
    if t == "skill" then
      widget.value:setText(c.stringPoint)
    else
      widget.value:setVisible(false)
    end
    widget.info:setVisible(true)
    widget.info:setTooltip(c.tooltip)
    hasCreated = true
    until true
  end

  if hasCreated then
    g_ui.createWidget("HorizontalSeparator", wheelOfDestinyWindow.summary.tabContent)
  end

  local f_table = {
    [1] = "spell_1",
    [2] = "spell_2",
    [3] = "spell_3",
    [4] = "spell_4",
    [5] = "spell_5",
  }

  --- Convictions
  local hasCreated = false
  for _, t in ipairs(f_table) do
    repeat
    local widget = g_ui.createWidget("PerksPanel", wheelOfDestinyWindow.summary.tabContent)
    local c = convictions[WheelConvictionOrder[t]]
    if not c then
      widget:destroy()
      break
    end

    widget.perk:setText(c.perk)
    widget.value:setText(c.stringPoint)
    widget.info:setTooltip(c.tooltip)
    widget.info:setVisible(true)
    hasCreated = true
    until true
  end

  local bonus = getVesselBonus()
  for _, data in pairs(bonus) do
    repeat
    if data.bonusType ~= "augment" then
      break
    end

    local widget = g_ui.createWidget("PerksPanel", wheelOfDestinyWindow.summary.tabContent)
    widget.perk:setText(data.text)
    if data.value == -1 then
      widget.value:setVisible(false)
    end

    if data.tooltip then
      widget.info:setVisible(true)
      widget.info:setTooltip(data.tooltip)
    end

    local value = tostring(data.value)
    if not value:match("[+-I]") then
      if tonumber(data.value) < 15 then
        widget.value:setText("+" .. value .. "%")
      else
        widget.value:setText("+" .. value)
      end
    else
      widget.value:setText(data.value)
    end

    hasCreated = true
    until true
  end

  if hasCreated then
    g_ui.createWidget("HorizontalSeparator", wheelOfDestinyWindow.summary.tabContent)
  end


  local avatarName = "Avatar Of Nature"
  local spell1, tooltip1 = "Blessing of the Gr...", "Blessing of the Grave"
  local spell2, tooltip2 = "Blessing of the Gr...", "Blessing of the Grave"
  local vocation = WheelOfDestiny.vocationId
  if vocation == KNIGHT then
    avatarName = "Avatar of Steel"
    spell1 = "Executioner's T..."
    tooltip1 = "Executioner's Throw"
    spell2 = "Combat Mastery"
    tooltip2 = "Combat Mastery"
  elseif vocation == PALADIN then
    avatarName = "Avatar of Light"
    spell1 = "Divine Grenade"
    tooltip1 = "Divine Grenade"
    spell2 = "Divine Empowerment"
    tooltip2 = "Divine Empowerment"
  elseif vocation == SORCERER then
    avatarName = "Avatar of Storm"
    spell1 = "Beam Mastery"
    tooltip1 = "Beam Mastery"
    spell2 = "Lord of Destruction"
    tooltip2 = "Lord of Destruction"
  elseif vocation == DRUID then
    avatarName = "Avatar of Nature"
    spell1 = "Blessing of the Gr..."
    tooltip1 = "Blessing of the Grave"
    spell2 = "Twin Bursts"
    tooltip2 = "Twin Bursts"
  elseif vocation == MONK then
    avatarName = "Avatar of Balance"
    spell1 = "Spiritual Outburst"
    tooltip1 = "Spiritual Outburst"
    spell2 = "Ascetic"
    tooltip2 = "Ascetic"
  end

  local m1, m2 = getPassiveInfo(4)
  local passive = WheelOfDestiny.passivePoints[4]

  local widget = g_ui.createWidget("PerksPanel", wheelOfDestinyWindow.summary.tabContent)
  widget.perk:setText(avatarName)
  if passive >= 1000 then
    widget.value:setText("Stage 3")
  elseif passive >= 500 then
    widget.value:setText("Stage 2")
  elseif passive >= 250 then
    widget.value:setText("Stage 1")
  else
    widget.value:setText("Locked")
  end
  widget.info:setTooltip(m2)

  local m1, m2 = getPassiveInfo(2)
  local passive = WheelOfDestiny.passivePoints[2]

  local widget = g_ui.createWidget("PerksPanel", wheelOfDestinyWindow.summary.tabContent)
  widget.perk:setText(spell1)
  widget.perk:setTooltip(tooltip1)
  if passive >= 1000 then
    widget.value:setText("Stage 3")
  elseif passive >= 500 then
    widget.value:setText("Stage 2")
  elseif passive >= 250 then
    widget.value:setText("Stage 1")
  else
    widget.value:setText("Locked")
  end
  widget.info:setTooltip(m2)
  ------------------
  local m1, m2 = getPassiveInfo(1)
  local passive = WheelOfDestiny.passivePoints[1]

  local widget = g_ui.createWidget("PerksPanel", wheelOfDestinyWindow.summary.tabContent)
  widget.perk:setText("Gift of Life")
  if passive >= 1000 then
    widget.value:setText("Stage 3")
  elseif passive >= 500 then
    widget.value:setText("Stage 2")
  elseif passive >= 250 then
    widget.value:setText("Stage 1")
  else
    widget.value:setText("Locked")
  end
  widget.info:setTooltip(m2)
  ------------------
  local m1, m2 = getPassiveInfo(3)
  local passive = WheelOfDestiny.passivePoints[3]

  local widget = g_ui.createWidget("PerksPanel", wheelOfDestinyWindow.summary.tabContent)
  widget.perk:setText(spell2)
  widget.perk:setTooltip(tooltip2)
  if passive >= 1000 then
    widget.value:setText("Stage 3")
  elseif passive >= 500 then
    widget.value:setText("Stage 2")
  elseif passive >= 250 then
    widget.value:setText("Stage 1")
  else
    widget.value:setText("Locked")
  end
  widget.info:setTooltip(m2)

  local bonus = getVesselBonus()
  for _, data in pairs(bonus) do
    repeat
    if data.bonusType ~= "revelation" then
      break
    end

    local widget = g_ui.createWidget("PerksPanel", wheelOfDestinyWindow.summary.tabContent)
    widget.perk:setText(data.text)
    if data.value == -1 then
      widget.value:setVisible(false)
    end

    if data.tooltip then
      widget.info:setVisible(true)
      widget.info:setTooltip(data.tooltip)
    end

    local value = tostring(data.value)
    if not value:match("[+-I]") then
      if tonumber(data.value) < 15 then
        widget.value:setText("+" .. value .. "%")
      else
        widget.value:setText("+" .. value)
      end
    else
      widget.value:setText(data.value)
    end
    until true
  end

  ----------------------------
  g_ui.createWidget("HorizontalSeparator", wheelOfDestinyWindow.summary.tabContent)

  -- defenses
  local hasDefense = false
  local bonus = getVesselBonus()
  for _, data in pairs(bonus) do
    repeat
    if data.bonusType ~= "defense" then
      break
    end

    local widget = g_ui.createWidget("PerksPanel", wheelOfDestinyWindow.summary.tabContent)
    widget.perk:setText(data.text)
    if data.value == -1 then
      widget.value:setVisible(false)
    end

    if data.tooltip then
      widget.info:setVisible(true)
      widget.info:setTooltip(data.tooltip)
    end

    local value = tostring(data.value)
    if not value:match("[+-I]") then
      if tonumber(data.value) < 15 then
        widget.value:setText("+" .. value .. "%")
      else
        widget.value:setText("+" .. value)
      end
    else
      widget.value:setText(data.value)
    end

    hasDefense = true
    until true
  end

  if hasDefense then
    g_ui.createWidget("HorizontalSeparator", wheelOfDestinyWindow.summary.tabContent)
  end
  -----------------------------------------------------------------------------------

  local f_table = {
    [1] = "vessel",
  }

  local hasCreated = false
  for _, t in ipairs(f_table) do
    repeat
    local widget = g_ui.createWidget("PerksPanel", wheelOfDestinyWindow.summary.tabContent)
    local c = convictions[WheelConvictionOrder[t]]
    if not c then
      widget:destroy()
      break
    end
    widget.perk:setText(c.perk)
    widget.value:setText(c.stringPoint)
    widget.info:setTooltip(c.tooltip)
    widget.info:setVisible(true)
    hasCreated = true
    until true
  end

  if hasCreated then
    g_ui.createWidget("HorizontalSeparator", wheelOfDestinyWindow.summary.tabContent)
  end

end

function WheelOfDestiny.create(playerId, canView, changeState, vocationId, points, scrollPoints, pointInvested, usedPromotionScrolls, equipedGems, atelierGems, basicUpgraded, supremeUpgraded, earnedFromAchievements)
  WheelOfDestiny.playerId = playerId
  WheelOfDestiny.canView = canView
  WheelOfDestiny.changeState = changeState
  WheelOfDestiny.vocationId = vocationId
  WheelOfDestiny.points = points
  WheelOfDestiny.levelPoints = points
  WheelOfDestiny.scrollPoints = scrollPoints
  WheelOfDestiny.usedPromotionScrolls = usedPromotionScrolls
  WheelOfDestiny.equipedGems = normalizeEquipedGems(equipedGems)
  WheelOfDestiny.atelierGems = atelierGems
  
  WheelOfDestiny.basicModsUpgrade = basicUpgraded
  WheelOfDestiny.supremeModsUpgrade = supremeUpgraded
  WheelOfDestiny.extraGemPoints = 0
  WheelOfDestiny.fromAchievementType = earnedFromAchievements

  WheelOfDestiny.passivePoints = table.reserve(4, 0)

  if WheelOfDestiny.vocationId == 0 then
    local player = g_game.getLocalPlayer()
    if player then
      WheelOfDestiny.vocationId = translateWheelVocation[player:getVocation()]
    end
  end

  -- order
  local orderned = {
    15, 9, 14, 3, 8, 13, 2, 7, 1, 16, 10, 17, 4, 11, 18, 5, 12, 6, 22, 23, 28, 24, 29, 34, 30, 35, 36, 21, 20, 27, 19, 26, 33, 25, 32, 31
  }

  -- Extra points by gem upgraded
  for _, tier in pairs(WheelOfDestiny.basicModsUpgrade) do
    if tier == 3 then
      WheelOfDestiny.extraGemPoints = WheelOfDestiny.extraGemPoints + 1
    end
  end

  for _, tier in pairs(WheelOfDestiny.supremeModsUpgrade) do
    if tier == 3 then
      WheelOfDestiny.extraGemPoints = WheelOfDestiny.extraGemPoints + 1
    end
  end

  WheelOfDestiny.setupPointsTooltip()

	local a = 0
	for k, v in pairs(pointInvested) do
		a = a + v
	end

  WheelOfDestiny.usedPoints = 0
  for _, id in pairs(orderned) do
    _points = pointInvested[id]
    local bonus = WheelBonus[id - 1]
    WheelOfDestiny.pointInvested[id] = 0
    for i = 1, _points do
      WheelOfDestiny.usedPoints = WheelOfDestiny.usedPoints + 1
      WheelOfDestiny.passivePoints[bonus.domain] = WheelOfDestiny.passivePoints[bonus.domain] + 1
      WheelOfDestiny.pointInvested[id] = WheelOfDestiny.pointInvested[id] + 1
    end
  end

	local b = 0
	for k, v in pairs(WheelOfDestiny.pointInvested) do
		b = b + v
	end

  -- check integrity
  for id, _points in pairs(WheelOfDestiny.pointInvested) do
    if not WheelOfDestiny.canAddPoints(id, true) and _points > 0 then
      local bonus = WheelBonus[id - 1]
      WheelOfDestiny.usedPoints = WheelOfDestiny.usedPoints - _points
      WheelOfDestiny.passivePoints[bonus.domain] = WheelOfDestiny.passivePoints[bonus.domain] - _points
      _points = 0
    end
  end


  for id, _points in pairs(WheelOfDestiny.pointInvested) do
    WheelOfDestiny.insertPoint(id, _points)
  end

  for id, _points in pairs(WheelOfDestiny.pointInvested) do
    local bonus = WheelBonus[id - 1]
    if bonus.maxPoints <= _points then
      WheelOfDestiny.insertUnlockedThe(id)
    end
  end

  local function incrementBonusCount(bonus, bonusType)
    -- Ignores invalid or null values (0 and -1 mean "no bonus")
    if type(bonus) ~= "number" or bonus <= 0 then

      return
    end
  
    local key = tostring(bonus)
    bonusType[key] = (bonusType[key] or 0) + 1
  end

  WheelOfDestiny.basicModCount = {}
  WheelOfDestiny.supremeModCount = {}
  for _, info in pairs(WheelOfDestiny.atelierGems) do
    local function dumpCounts(title, t)

    end
    dumpCounts("basicModCount", WheelOfDestiny.basicModCount)
    dumpCounts("supremeModCount", WheelOfDestiny.supremeModCount)

    incrementBonusCount(info.lesserBonus, WheelOfDestiny.basicModCount)
    incrementBonusCount(info.regularBonus, WheelOfDestiny.basicModCount)
    incrementBonusCount(info.supremeBonus, WheelOfDestiny.supremeModCount)
  end

  local totalPoints = WheelOfDestiny.points + (WheelOfDestiny.extraGemPoints + WheelOfDestiny.scrollPoints)
  wheelOfDestinyWindow.selection.points:setText("[7]" ..  totalPoints - WheelOfDestiny.usedPoints .. " / ".. totalPoints)

  wheelPanel:recursiveGetChildById("perkIconTopLeft").onClick = function() WheelOfDestiny.onWheelPassiveClick(1) end
  wheelPanel:recursiveGetChildById("perkIconTopRight").onClick = function() WheelOfDestiny.onWheelPassiveClick(2) end
  wheelPanel:recursiveGetChildById("perkIconBottomLeft").onClick = function() WheelOfDestiny.onWheelPassiveClick(3) end
  wheelPanel:recursiveGetChildById("perkIconBottomRight").onClick = function() WheelOfDestiny.onWheelPassiveClick(4) end

	WheelOfDestiny.onCreate(vocationId)
end

function WheelOfDestiny.resetPassiveFocus()
  for i = 1, 4 do
    local widget = wheelPanel:recursiveGetChildById("selectPassive"..i)
    if widget then
      widget:setVisible(false)
    end
  end
end



function onWheelOfDestinyApply(close, ignoreprotocol)
  if not ignoreprotocol then
    local vessels = normalizeEquipedGems(WheelOfDestiny.equipedGems)
    if WheelOfDestiny.currentPreset then
      WheelOfDestiny.currentPreset.equipedGems = table.copy(vessels)
    end
    g_game.sendApplyWheelVessels(WheelOfDestiny.pointInvested, vessels)
    WheelOfDestiny.rememberServerState()
    WheelOfDestiny.updateFooterButtons()
  end

  -- Update and save current preset (only if local player is available)
  local player = g_game.getLocalPlayer()
  if player then
    WheelOfDestiny.updateCurrentPreset()
    WheelOfDestiny.saveWheelPresets()
  end

  if close then
    scheduleEvent(function()
      wheelWindow:hide()
      wheelWindow:ungrabMouse()
      wheelWindow:ungrabKeyboard()
    end, 100)
  end
end


function WheelOfDestiny.configurePassives()
  WheelOfDestiny.extraPassivePoints = table.reserve(4, 0)

  GemVessels.addRevelationPoints(WheelOfDestiny.extraPassivePoints)

  local passivel = "TL"
  for domain, points in ipairs(WheelOfDestiny.passivePoints) do
    if domain == 1 then
      passivel = "TL"
    elseif domain == 2 then
      passivel = "TR"
    elseif domain == 3 then
      passivel = "BL"
    elseif domain == 4 then
      passivel = "BR"
    end

    local extraPoints = WheelOfDestiny.extraPassivePoints[domain] or 0
    points = points + extraPoints

    local widget = wheelPanel:recursiveGetChildById("wheelPassive"..domain)
    local widgetPercent = wheelPanel:recursiveGetChildById("revelationPerk"..passivel)
    if points < 250 then
      widget:setImageSource("/images/game/wheel/backdrop_skillwheel_largebonus_front0_"..passivel)
      widgetPercent:setPercent(math.floor(((points - 0) / (250 - 0)) * 100))
    elseif points < 500 then
      widget:setImageSource("/images/game/wheel/backdrop_skillwheel_largebonus_front1_"..passivel)
      widgetPercent:setPercent(math.floor(((points - 250) / (500 - 250)) * 100))
    elseif points < 1000 then
      widget:setImageSource("/images/game/wheel/backdrop_skillwheel_largebonus_front2_"..passivel)
      widgetPercent:setPercent(math.floor(((points - 500) / (1000 - 500)) * 100))
    else
      widget:setImageSource("/images/game/wheel/backdrop_skillwheel_largebonus_front3_"..passivel)
      widgetPercent:setPercent(100)
    end
  end

  WheelOfDestiny.configureRevelationPerks()
end

function WheelOfDestiny.onWheelPassiveClick(domain)
  if not wheelWindow:recursiveGetChildById('tabContent'):isVisible() then
    wheelWindow:recursiveGetChildById('tabContent'):setVisible(true)
  end

  WheelOfDestiny.resetPassiveFocus()
  wheelPanel:recursiveGetChildById("selectPassive"..domain):setVisible(true)

  wheelOfDestinyWindow.selection.tabContent.dedicationTitle:setText("Revelation Perk")
  wheelOfDestinyWindow.selection.tabContent.convictionTitle:setText("More details: ")
  wheelOfDestinyWindow.selection.tabContent.convictionTitle:setTextAlign(AlignLeft)
  wheelOfDestinyWindow.selection.tabContent.information:setTooltip("To unlock a Revelation Perk, you need to distribute promotion \npoints in the corresponding domain.\nTo unlock stage 1 of a Revelation Perk, you need 250 promotion \npoints. Stage 2 requires 500 promotion points. As soon as you have \ndistributed 1000 promotion points, stage 3 is unlocked.\nRevelation Mastery, which can be found on some gems, provides \nadditional points to unlock Revelation Perks.\n\nUnlocked Revelation Perks grant a bonus to all damage and \nhealing:\n* Stage 1 grants a bonus of +4 damage and healing\n* Stage 2 increases this bonus to +9\n* Stage 3 increases this bonus to +20")

  local passive = WheelOfDestiny.passivePoints[domain]
  local maximum = 250
  
  local extraPoints = WheelOfDestiny.extraPassivePoints[domain] or 0
  passive = passive + extraPoints

  if passive >= 1000 then
    maximum = 1000
  elseif passive >= 500 then
    maximum = 1000
  elseif passive >= 250 then
    maximum = 500
  end

  if passive < 0 then
    passive = 0
  end

  wheelOfDestinyWindow.selection.tabContent.dedicationPb:setValue(passive, 0, maximum)
  wheelOfDestinyWindow.selection.tabContent.dedicationPb:setText(passive.." / ".. maximum)
  wheelPanel.borderSelectedWheel:setVisible(false)

  wheelOfDestinyWindow:recursiveGetChildById('addArea'):setVisible(false)
  wheelOfDestinyWindow:recursiveGetChildById('rmvArea'):setVisible(false)

  local m1, m2 = getPassiveInfo(domain)

  local panelHeight = WheelDedicationHeight[WheelOfDestiny.vocationId] or {}
  local height = panelHeight[domain] or 0

  wheelOfDestinyWindow.selection.tabContent.dedication:setHeight(height)
  wheelOfDestinyWindow.selection.tabContent.dedication:setText(m1)
  wheelOfDestinyWindow.selection.tabContent.information1:setTooltip(m2)

  if passive == 1000 then
    wheelOfDestinyWindow.selection.tabContent.dedication:setColor("#c0c0c0")
  else
    wheelOfDestinyWindow.selection.tabContent.dedication:setColor("#707070")
  end

  wheelOfDestinyWindow.selection.tabContent.conviction:setText("Locked")
  wheelOfDestinyWindow.selection.tabContent.conviction:setColor("#c0c0c0")

  if passive >= 1000 then
    wheelOfDestinyWindow.selection.tabContent.conviction:setText("Stage 3")
  elseif passive >= 500 then
    wheelOfDestinyWindow.selection.tabContent.conviction:setText("Stage 2")
  elseif passive >= 250 then
    wheelOfDestinyWindow.selection.tabContent.conviction:setText("Stage 1")
  end
end

function WheelOfDestiny.configureRevelationPerks()
  -- damage and healing
  local damage = 0
  for domain, points in ipairs(WheelOfDestiny.passivePoints) do
    local extraPoints = WheelOfDestiny.extraPassivePoints[domain] or 0
    points = points + extraPoints

    if points >= 1000 then
      damage = damage + 20
    elseif points >= 500 then
      damage = damage + 9
    elseif points >= 250 then
      damage = damage + 4
    end
  end

  wheelOfDestinyWindow.revelationPerks.tabContent.damage.value:setText("+"..damage)

  -- domains: 1 Gift of Life, 2 and 3 the vocation perks, 4 the avatar
  local names = {
    [KNIGHT] = { "Executioner's Throw", "Combat Mastery", "Avatar of Steel" },
    [PALADIN] = { "Divine Grenade", "Divine Empowerment", "Avatar of Light" },
    [SORCERER] = { "Beam Mastery", "Lord of Destruction", "Avatar of Storm" },
    [DRUID] = { "Blessing of the Grove", "Twin Bursts", "Avatar of Nature" },
    [MONK] = { "Spiritual Outburst", "Ascetic", "Avatar of Balance" }
  }
  local vocationNames = names[WheelOfDestiny.vocationId] or names[DRUID]
  local perks = {
    { name = "Gift of Life", domain = 1 },
    { name = vocationNames[1], domain = 2 },
    { name = vocationNames[2], domain = 3 },
    { name = vocationNames[3], domain = 4 }
  }
  -- the official window lists them in alphabetical order
  table.sort(perks, function(a, b) return a.name < b.name end)

  local stageTexts = { [0] = tr("Locked"), tr("Stage 1"), tr("Stage 2"), tr("Stage 3") }
  for index, perk in ipairs(perks) do
    local row = wheelOfDestinyWindow.revelationPerks.tabContent["perk" .. index]
    local points = WheelOfDestiny.passivePoints[perk.domain] + (WheelOfDestiny.extraPassivePoints[perk.domain] or 0)
    local stage = points >= 1000 and 3 or points >= 500 and 2 or points >= 250 and 1 or 0
    row.value:setText(stageTexts[stage])
    -- the name gives way to the value (a translated stage can be wider than "Locked")
    local nameWidth = math.min(REVELATION_NAME_WIDTH, 200 - 18 - row.value:getTextSize().width - 5)
    WheelOfDestiny.setShortText(row.name, perk.name, nameWidth)
    row.info:setTooltip((getPassiveInfo(perk.domain)))
  end
end

-- Writes a text that must fit a width: cut with "..." (the whole text goes to the tooltip), as the
-- official window does with "Executioner's Thr...".
REVELATION_NAME_WIDTH = 132
function WheelOfDestiny.setShortText(label, text, maxWidth)
  label:setText(text)
  label:removeTooltip()
  if label:getTextSize().width <= maxWidth then
    return
  end
  local short = text
  repeat
    short = short:sub(1, -2)
    label:setText(short .. "...")
  until #short <= 1 or label:getTextSize().width <= maxWidth
  label:setTooltip(text)
end

function WheelOfDestiny.setupPointsTooltip()
  local modCount = #Workshop.getFragmentList()
  local tooltip = tr(WheelPointTooltip, WheelOfDestiny.levelPoints, WheelOfDestiny.extraGemPoints, modCount > 0 and modCount or 69, WheelOfDestiny.scrollPoints)
  if WheelOfDestiny.scrollPoints > 0 then
    tooltip = tooltip .. "\nYou have received bonus promotion points by using the following items: "
    for k, v in pairs(WheelOfDestiny.usedPromotionScrolls) do
      local item = Item.create(k)
      local marketData = item:getMarketData()
      if marketData then
        tooltip = tooltip .. "\n" .. string.format("%s (%s points)", marketData.name, v)
      end
    end
  end

  if WheelOfDestiny.fromAchievementType and WheelOfDestiny.fromAchievementType > 0 then
    tooltip = tooltip .. "\nYou were rewarded 10 bonus promotion points for earning the achievement \"Path of Insight\"."
  end

  wheelOfDestinyWindow.selection.pointsDesc:setTooltip(tooltip)
  wheelOfDestinyWindow.selection.points:setTooltip(tooltip)
end
