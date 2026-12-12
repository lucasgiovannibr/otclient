wheelWindow = nil
wheelOfDestinyWindow = nil
gemAtelierWindow = nil
fragmentWindow = nil
newPresetWindow = nil
renamePresetWindow = nil
exportCodeWindow = nil
deletePresetWindow = nil
checkSavePresetWindow = nil
selectedNewPresetRadio = nil
local summaryVisible = false

wheelPanel = nil
centerReferencePoint = nil

if not SkillwheelStringsLibrary then
  SkillwheelStringsLibrary = {}
end

local function onGameStart()
  local ret = WheelOfDestiny.loadWheelPresets()
  if not ret then
    print("[wheel] Error loading wheel presets")
  end
end

-- widget shader used by the locked mod grades (Fragment Workshop) and by gems in locked vessels
WHEEL_GREY_SHADER = 'widget_grayscale' -- registered by corelib/ui/uiproficiencyperk.lua
-- Slice colours, taken from the official planner (tibia.com, wheelofdestinyplanner.min.js): every slice is drawn
-- over the backdrop with the canvas operation "lighter" (additive). An available slice gets the whole shape in
-- the "unlocked" colour, and the filled part (from the centre outwards) gets the "fill" colour on top of it.
-- The hovered slice gets WHEEL_HOVER_COLOR the same way. Format: #rrggbbaa.
WHEEL_MASK_SHADER = 'wheel_mask'
WHEEL_SLICE_COLORS = {
  top_left = { unlocked = '#46b21c31', fill = '#94c4126b' },
  top_right = { unlocked = '#ae143431', fill = '#ef1a386b' },
  bottom_left = { unlocked = '#198d4031', fill = '#18cd8f6b' },
  bottom_right = { unlocked = '#841d9e31', fill = '#e618da6b' },
}
WHEEL_HOVER_COLOR = '#80808067'
WHEEL_FILL_OPACITY = 1 -- the alpha is in the colours above

-- the slice images only give the shape: colour and additive blending are set here
local function setupSliceColors()
  for index, button in pairs(WheelButtons) do
    local colors = WHEEL_SLICE_COLORS[button.colorImageBase:match('wheel%-colors/([%a_]+)/')]
    for id, color in pairs({ ['fullColorWheel_'] = colors and colors.unlocked, ['colorWheel_'] = colors and colors.fill }) do
      local slice = wheelOfDestinyWindow:recursiveGetChildById(id .. index)
      if slice and color then
        slice:setShader(WHEEL_MASK_SHADER)
        slice:setImageColor(color)
      end
    end
  end
  local focus = wheelOfDestinyWindow:recursiveGetChildById('focusSelectedWheel')
  if focus then
    focus:setShader(WHEEL_MASK_SHADER)
    focus:setImageColor(WHEEL_HOVER_COLOR)
  end
end

function init()
  g_shaders.createFragmentShader(WHEEL_MASK_SHADER, '/game_wheel/shaders/mask.frag', false)
  wheelWindow = g_ui.displayUI('wheel')
  mainPanel = wheelWindow:getChildById('mainPanel')

  wheelOfDestinyWindow = g_ui.loadUI('styles/wheelMenu', mainPanel)
  wheelOfDestinyWindow:hide()
  setupSliceColors()

  gemAtelierWindow = g_ui.loadUI('styles/gemMenu', mainPanel)
  gemAtelierWindow:hide()
  GemAtelier.init()

  fragmentWindow = g_ui.loadUI('styles/fragmentMenu', mainPanel)
  fragmentWindow:hide()

  newPresetWindow = g_ui.displayUI('styles/newPreset')
  newPresetWindow:hide()

  renamePresetWindow = g_ui.displayUI('styles/renamePreset')
  renamePresetWindow:hide()

  loadConfigJson()

  selectedNewPresetRadio = UIRadioGroup.create()
  selectedNewPresetRadio:addWidget(newPresetWindow.contentPanel.useEmpty)
  selectedNewPresetRadio:addWidget(newPresetWindow.contentPanel.copyPreset)
  selectedNewPresetRadio:addWidget(newPresetWindow.contentPanel.import)
  selectedNewPresetRadio:selectWidget(newPresetWindow.contentPanel.import)
  selectedNewPresetRadio.onSelectionChange = WheelOfDestiny.onNewPresetSelectionChange

  wheelOfDestinyWindow:recursiveGetChildById('addOne').onTrigger = function(_, modifiers)
    addPoints(WheelOfDestiny.clickIndex, getPointStep(modifiers))
  end
  wheelOfDestinyWindow:recursiveGetChildById('rmvOne').onTrigger = function(_, modifiers)
    removePoints(WheelOfDestiny.clickIndex, getPointStep(modifiers))
  end

  GemPerks.install()
  loadMenu('wheelMenu')
  toggleTabBarButtons('informationButton')
  hide()
  connect(g_game, {
    onGameEnd = onGameEnd,
    onGameStart = onGameStart,
    onDestinyWheelVessels = GemVessels.onDestinyWheel,
    onGemAtelierMods = GemAtelier.onReshapeOffer,
  })
  
  if modules.game_mainpanel then
    wheelButton = modules.game_mainpanel.addToggleButton('wheelButton', tr('Wheel of Destiny'),   
      '/images/options/button_skillwheeldialog', toggle, false, 10)  
    wheelButton:setOn(false)
  end
  -- the button follows the window: the server may not answer the open request (level, promotion, premium)
  wheelWindow.onVisibilityChange = function(_, visible)
    if wheelButton then
      wheelButton:setOn(visible)
    end
  end
end

function terminate()
  disconnect(g_game, {
    onGameEnd = onGameEnd,
    onGameStart = onGameStart,
    onDestinyWheelVessels = GemVessels.onDestinyWheel,
    onGemAtelierMods = GemAtelier.onReshapeOffer
  })

  GemAtelier.terminate()

  if wheelWindow then
    wheelWindow:destroy()
    wheelWindow = nil
  end
  if wheelButton then
    wheelButton:destroy()
    wheelButton = nil
  end
end

function toggle()
  if GemAtelier.isReshapeOpen() then
    return -- the Reshape dialog must be answered first
  end
  if wheelWindow:isVisible() then
    wheelWindow:hide()
    wheelWindow:ungrabMouse()
    wheelWindow:ungrabKeyboard()
    if wheelButton then
      wheelButton:setOn(false)
    end
  else
    wheelWindow:focus()
    loadMenu('wheelMenu')
    if gemAtelierWindow:isVisible() then
      gemAtelierWindow:hide()
    end
    if fragmentWindow:isVisible() then
      fragmentWindow:hide()
    end

    g_game.openWheel(g_game.getLocalPlayer():getId())
    wheelWindow:recursiveGetChildById('tabContent'):setVisible(false)
    WheelOfDestiny.onRemoveClick()
  end
end

function hide()
  GemAtelier.closeReshapeDialog()
  wheelWindow:ungrabMouse()
  wheelWindow:ungrabKeyboard()
  wheelWindow:hide()
  if wheelButton then
    wheelButton:setOn(false)
  end
end

-- Ok button and Enter: send the changes, if any, and close.
function okWheel()
  if WheelOfDestiny.hasPendingChanges() and (WheelOfDestiny.changeState == 1 or WheelOfDestiny.changeState == 2) then
    onWheelOfDestinyApply(true)
  else
    hide()
  end
end

-- Close button and Escape: with changes not applied yet, asks before closing (official text,
-- client.en.qm 15.40, skill_wheel_warning_closing_without_saving).
function closeWheel()
  local canApply = WheelOfDestiny.changeState == 1 or WheelOfDestiny.changeState == 2
  if not canApply or not WheelOfDestiny.hasPendingChanges() then
    hide()
    return
  end
  if closeWheelBox then
    return
  end

  local function done()
    if closeWheelBox then
      closeWheelBox:destroy()
      closeWheelBox = nil
    end
  end
  local function yes()
    done()
    onWheelOfDestinyApply(false)
    hide()
  end
  local function no()
    done()
    revertWheelChanges()
    hide()
  end
  local function cancel()
    done()
    wheelWindow:show(true)
    wheelWindow:focus()
  end

  wheelWindow:hide()
  closeWheelBox = displayGeneralBox(tr('Wheel of Destiny'),
    tr('You did not save the changes you have made to the Wheel of Destiny.\n\nWould you like to save your Wheel of Destiny changes?'),
    { { text = tr('Yes'), callback = yes }, { text = tr('No'), callback = no }, { text = tr('Cancel'), callback = cancel } },
    yes, cancel)
end

-- store button of the footer, as in the official window
function openStore()
  if modules.game_store and modules.game_store.toggle then
    hide()
    modules.game_store.show()
  end
end

-- Information panel while no slice is under the mouse: the Premium notice for free accounts
-- (official text), else the help text.
function showInformationIdle(idle)
  local information = wheelWindow.mainPanel.wheelMenu.info.tabContent.information
  local player = g_game.getLocalPlayer()
  local premium = not player or not player.isPremium or player:isPremium()
  information.tabContent:setVisible(not idle)
  information.help:setVisible(idle and premium)
  information.premiumNotice:setVisible(idle and not premium)
  -- the Store button of the footer is the "Get Premium" shortcut: only free accounts see it
  wheelWindow:getChildById('storeButton'):setVisible(not premium)
end

function onGameEnd()
  hide()
  WheelOfDestiny.saveWheelPresets()

  newPresetWindow:hide()
  renamePresetWindow:hide()

  if exportCodeWindow then
    exportCodeWindow:destroy()
    exportCodeWindow = nil
  end

  if checkSavePresetWindow then
    checkSavePresetWindow:destroy()
    checkSavePresetWindow = nil
  end

  WheelOfDestiny.currentPreset = {}
  wheelWindow:ungrabMouse()
  wheelWindow:ungrabKeyboard()
end

function show()
  g_game.openWheel(g_game.getLocalPlayer():getId())
end

-- check click point
function onWheelClick(position)
  WheelOfDestiny.onWheelClick(position)
end

function loadMenu(menuId)
  wheelWindow:ungrabMouse()
  wheelWindow:ungrabKeyboard()
  
  if wheelOfDestinyWindow:isVisible() then
    wheelOfDestinyWindow:hide()
  end
  if gemAtelierWindow:isVisible() then
    gemAtelierWindow:hide()
  end
  if newPresetWindow:isVisible() then
    newPresetWindow:hide()
  end
  if fragmentWindow:isVisible() then
    fragmentWindow:hide()
  end

  -- the tab bar (TibiaDialogTabBar) shows the page; a click on it already called this
  wheelWindow.optionsTabBar:setActiveTab(menuId)

  if menuId == 'wheelMenu' then
    gemAtelierWindow:hide()
    fragmentWindow:hide()
    wheelPanel = wheelOfDestinyWindow:getChildById('wheelPanel')

    wheelPanel.onMouseMove = WheelOfDestiny.onMouseMove

    centerReferencePoint = wheelOfDestinyWindow:recursiveGetChildById('centerReferencePoint')
    local informationButton = wheelWindow.mainPanel.wheelMenu.info.presetTabBar:getChildById('informationButton')
    local managePresetsButton = wheelWindow.mainPanel.wheelMenu.info.presetTabBar:getChildById('managePresetsButton')
    local summaryButton = wheelWindow.mainPanel.wheelMenu.dedicationPerks:getChildById('summaryButton')
    local summaryOpenedButton = wheelWindow.mainPanel.wheelMenu.summary:getChildById('summaryButton')
    informationButton.onClick = function() toggleTabBarButtons('informationButton') end
    managePresetsButton.onClick = function() 
      toggleTabBarButtons('managePresetsButton')
      scheduleEvent(function() WheelOfDestiny.configurePresets() end, 50)
    end
    summaryButton.onClick = function() toggleSummary() end
    summaryOpenedButton.onClick = function() toggleSummary() end
    toggleTabBarButtons('informationButton')
    showInformationIdle(true)
    WheelOfDestiny.mouseIndex = 0

    Workshop.createFragments()
    wheelOfDestinyWindow:show(true)
  elseif menuId == 'gemMenu' then
    Workshop.createFragments()
    gemAtelierWindow:show(true)
    GemAtelier.show()
  elseif menuId == 'fragmentMenu' then
    Workshop.createFragments()
    Workshop.showFragmentList(true)
    fragmentWindow:show(true)
  end
end

function toggleSummary()
  summaryVisible = not summaryVisible

  local summaryPanel = wheelWindow.mainPanel.wheelMenu:getChildById('summary')
  local dedicationPerksPanel = wheelWindow.mainPanel.wheelMenu:getChildById('dedicationPerks')
  local convictionPerksPanel = wheelWindow.mainPanel.wheelMenu:getChildById('convictionPerks')
  local vesselsPanel = wheelWindow.mainPanel.wheelMenu:getChildById('vessels')
  local revelationPerksPanel = wheelWindow.mainPanel.wheelMenu:getChildById('revelationPerks')

  summaryPanel:setVisible(summaryVisible)
  dedicationPerksPanel:setVisible(not summaryVisible)
  convictionPerksPanel:setVisible(not summaryVisible)
  vesselsPanel:setVisible(not summaryVisible)
  revelationPerksPanel:setVisible(not summaryVisible)
  WheelOfDestiny.configureSummary()
end

function toggleTabBarButtons(selectedButtonId)
  local informationButton = wheelWindow.mainPanel.wheelMenu.info.presetTabBar:getChildById('informationButton')
  local managePresetsButton = wheelWindow.mainPanel.wheelMenu.info.presetTabBar:getChildById('managePresetsButton')
  local tabContent = wheelWindow.mainPanel.wheelMenu.info.tabContent

  if selectedButtonId == 'informationButton' then
    informationButton:setSize(tosize("174 34"))
    informationButton:setImageSource('/images/game/wheel/informationSelection')
    informationButton:setImageClip(torect("0 0 174 34"))
    managePresetsButton:setSize(tosize("34 34"))
    managePresetsButton:setImageSource('/images/game/wheel/small_manage_button')
    managePresetsButton:setImageClip(torect("0 0 34 34"))
    tabContent.manage:setVisible(false)
    tabContent.information:setVisible(true)
  elseif selectedButtonId == 'managePresetsButton' then
    informationButton:setSize(tosize("34 34"))
    informationButton:setImageSource('/images/game/wheel/small_information_button')
    informationButton:setImageClip(torect("0 0 34 34"))
    managePresetsButton:setSize(tosize("174 34"))
    managePresetsButton:setImageSource('/images/game/wheel/manageSelect')
    managePresetsButton:setImageClip(torect("0 0 174 34"))
    tabContent.information:setVisible(false)
    tabContent.manage:setVisible(true)
  end
end

-- moneyPanel and the fragment panels are TibiaCurrentBalanceView: they follow the balances by themselves

function loadConfigJson()
	local file = "/json/SkillwheelStringsJsonLibrary.json"
	if g_resources.fileExists(file) then
		local status, result = pcall(function()
			return json.decode(g_resources.readFileContents(file))
		end)

		if not status then
			return g_logger.debug("Error while reading characterdata file. Details: " .. result)
		end

		SkillwheelStringsLibrary = result
	end
end
