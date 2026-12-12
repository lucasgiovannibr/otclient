-- Boss Difficulty System (Summer Update 2026): window to choose the difficulty of a boss fight.
-- The server opens it when the leader pulls the lever of a boss (packet 0x2F) and the client answers with 0xC2.
-- Layout and meaning read from client.exe 15.40 (docs/funcionalidades/boss-difficulty/sistema.md): parser 14065e240, translator
-- 1402e7050 (protobuf -> TBossDifficultySelectionDialogData) and the dialog controller 140146cf0/140343960.
-- Type 0: u32 selection id (sent back in every 0xC2), bool (0 = this player is the leader), u16 race id,
-- u16 lowestDifficulty, u16 highestDifficultyOfGroup, u16 personalHighestDifficulty, u32 bad luck bonus x1000, 5 strings.
-- ASSUMED(15.40): the five strings are the names of the players on the lever fields.

bossDifficultyController = Controller:new()

local OPCODE_WINDOW = 0x2F
local OPCODE_ACTION = 0xC2
local OPCODE_COOLDOWN = 229 -- extended opcode (EXTENSION of our server): cooldown mask, apart from the official 0x2F

local WINDOW_FULL = 0
local WINDOW_CLOSE = 1 -- official: the translator closes the dialog on type 1 (no payload)
local WINDOW_UPDATE = 2

-- 0xC2 actions of the official controller: Start Fight (leader only) sends 0 with the level, Cancel sends 1 (any
-- player), changing the level sends 2 with the level (leader, after a short timer). 3 is never sent.
local ACTION_START = 0
local ACTION_CANCEL = 1
local ACTION_SELECT = 2

local PITY_SCALE = 1000 -- the official client divides the u32 by 1000.0

-- plate (player1..player5, left to right) that shows each string of the packet, from BossDifficultySelectionDialog.qml:
-- playerNames[0] bottom centre, [1] upper left, [2] upper right, [3] lower left, [4] lower right.
local PLATE_OF_STRING = { 3, 1, 5, 2, 4 }
local COLOR_COOLDOWN_BORDER = '#d33c3c'

local FLAME_FRAMES = 9 -- animation-fire-bowl.png (288x48): 9 frames of 32x48 (measured on the opaque columns)
local FLAME_WIDTH = 32
local FLAME_INTERVAL = 110

local ICON_CON = '/game_bossdifficulty/images/bds_con_icon'
local ICON_PRO = '/game_bossdifficulty/images/bds_pro_icon'
local ICON_START_ON = '/game_bossdifficulty/images/bds_start_fight_icon_enabled'
local ICON_START_OFF = '/game_bossdifficulty/images/bds_start_fight_icon_disabled'

local window
local state -- { selectionId, bossId, leader, minLevel, groupCap, personalCap, pity, players, bossName, level, effects, rewards }
local updating = false
local flameEvent
local flameFrame = 0

-- ---------------------------------------------------------------- sending

local function sendAction(action, level)
    local protocol = g_game.getProtocolGame()
    if not protocol or not state then
        return
    end
    local msg = OutputMessage.create()
    msg:addU8(OPCODE_ACTION)
    msg:addU32(state.selectionId)
    msg:addU8(action)
    if action == ACTION_START or action == ACTION_SELECT then
        msg:addU16(level or state.level)
    end
    protocol:send(msg)
end

-- ---------------------------------------------------------------- drawing

local function fillList(list, lines, icon)
    list:destroyChildren()
    for _, line in ipairs(lines) do
        local widget = g_ui.createWidget('BossDifficultyLine', list)
        widget.icon:setImageSource(icon)
        widget.text:setText(line)
    end
end

-- the TibiaSpinBox keeps the limits and enables its four buttons; the value set here does not go to the server
local function setLevelText(value)
    local spin = window.content.level
    updating = true
    spin:setMinimum(state.minLevel)
    spin:setMaximum(state.groupCap)
    spin:setValue(value, true)
    spin:setText(tostring(value))
    updating = false
end

local function stopFlames()
    if flameEvent then
        removeEvent(flameEvent)
        flameEvent = nil
    end
end

local function startFlames()
    stopFlames()
    local content = window.content
    flameEvent = cycleEvent(function()
        flameFrame = (flameFrame + 1) % FLAME_FRAMES
        local clip = torect(string.format('%d 0 %d 48', flameFrame * FLAME_WIDTH, FLAME_WIDTH))
        content.flameLeft:setImageClip(clip)
        -- the right bowl runs half a cycle ahead so that the two flames do not move together
        content.flameRight:setImageClip(torect(string.format('%d 0 %d 48', ((flameFrame + 4) % FLAME_FRAMES) * FLAME_WIDTH, FLAME_WIDTH)))
    end, FLAME_INTERVAL)
end

local function drawBoss(content)
    local raceData = state.bossId and g_things.getRaceData and g_things.getRaceData(state.bossId)
    local name = ''
    if raceData and raceData.name and raceData.name ~= '' then
        name = raceData.name:capitalizeWords()
        if raceData.outfit then
            content.creature:setOutfit(raceData.outfit)
            local creature = content.creature:getCreature()
            if creature and creature.setStaticWalking then
                creature:setStaticWalking(1000)
            end
        end
    end
    state.bossName = name
    content.bossBox.title:setText(name)
end

local function draw()
    if not window or not state then
        return
    end
    local content = window.content
    drawBoss(content)
    content.modBox.title:setText(tr('Difficulty Modifiers'))
    content.groupValue:setText(tostring(state.groupCap))
    content.personalValue:setText(tostring(state.personalCap))
    content.bonusValue:setText(string.format('%g%%', state.pity / PITY_SCALE))
    setLevelText(state.level)

    local editable = state.leader
    -- the official client shows "Selected Difficulty:" to the four players who are not the leader
    -- (boss_difficulty_selection_difficulty_selection_passive in client.en.qm 15.40)
    content.selectLabel:setText(editable and tr('Select Difficulty:') or tr('Selected Difficulty:'))
    content.level:setEnabled(editable) -- disabled, the buttons of the spin box are disabled too

    local start = content.startButton
    start.label:setText(tr('Start Fight'))

    local cooldownNames = {}
    for i = 1, 5 do
        local plate = content['player' .. PLATE_OF_STRING[i]]
        local name = state.players[i] or ''
        local cooldown = name ~= '' and state.cooldown[i] == true
        if cooldown then
            cooldownNames[#cooldownNames + 1] = name
        end
        plate:setText(name)
        plate:setEnabled(not cooldown)
        plate:setBorderWidth(cooldown and 1 or 0)
        plate:setBorderColor(COLOR_COOLDOWN_BORDER)
    end
    state.blocked = #cooldownNames > 0
    start:setEnabled(editable and not state.blocked)
    start.icon:setImageSource((editable and not state.blocked) and ICON_START_ON or ICON_START_OFF)
    start.label:setColor((editable and not state.blocked) and '#c0c0c0' or '#707070')
    if state.blocked then
        start:setTooltip(tr('The fight cannot start: %s must wait before facing this boss again.', table.concat(cooldownNames, ', ')))
    else
        start:removeTooltip()
    end

    fillList(content.effectsList, state.effects, ICON_CON)
    fillList(content.rewardsList, state.rewards, ICON_PRO)
end

local function showWindow()
    window:show()
    window:raise()
    window:focus()
    startFlames()
end

local function hideWindow()
    stopFlames()
    if window then
        window:hide()
    end
end

-- ---------------------------------------------------------------- user input

-- a value above the limit snaps back to the highest allowed one, as in the official window
local function changeLevel(value)
    if not state or not state.leader then
        return
    end
    value = math.max(state.minLevel, math.min(state.groupCap, value))
    if value ~= state.level then
        state.level = value
        sendAction(ACTION_SELECT, value) -- the answer of the server brings the texts of the new level
    end
end

-- buttons, mouse wheel and typing of the spin box (it already keeps the value inside the limits)
local function onLevelValueChange(_, value)
    if updating then
        return
    end
    changeLevel(value)
end

function bossDifficultyController:requestClose()
    if state then
        sendAction(ACTION_CANCEL) -- the official Cancel does not check for the leader
    end
    hideWindow()
end

function bossDifficultyController:start()
    if state and state.leader and not state.blocked then
        sendAction(ACTION_START, state.level)
    end
end

-- ---------------------------------------------------------------- packet

local function readLines(msg)
    local lines = {}
    for _ = 1, msg:getU8() do
        lines[#lines + 1] = msg:getString()
    end
    return lines
end

local function onWindowPacket(_, msg)
    local kind = msg:getU8()
    if kind == WINDOW_CLOSE then
        hideWindow()
        state = nil
        return true
    end
    if kind ~= WINDOW_FULL and kind ~= WINDOW_UPDATE then
        return true
    end
    local data = state
    if kind == WINDOW_FULL then
        data = {
            selectionId = msg:getU32(),
            leader = msg:getU8() == 0, -- the official translator sets isActiveUser = (bool == 0)
            bossId = msg:getU16(),
            minLevel = msg:getU16(),
            groupCap = msg:getU16(),
            personalCap = msg:getU16(),
            pity = msg:getU32(),
            players = {}
        }
        for i = 1, 5 do
            data.players[i] = msg:getString()
        end
    elseif not data then
        -- an update with no open window: read it to keep the stream in step and ignore it
        data = {}
    end
    data.level = msg:getU16()
    data.effects = readLines(msg)
    data.rewards = readLines(msg)
    if kind == WINDOW_FULL then
        data.cooldown = {} -- filled by the extended opcode that follows the window
    end
    if not window or kind == WINDOW_UPDATE and not state then
        return true
    end
    state = data
    draw()
    if kind == WINDOW_FULL then
        showWindow()
    end
    return true
end

local function setCooldownMask(mask)
    if not state then
        return
    end
    state.cooldown = {}
    for i = 1, 5 do
        state.cooldown[i] = (math.floor(mask / 2 ^ (i - 1)) % 2) == 1
    end
    draw()
end

local function onCooldownOpcode(_, _, buffer)
    setCooldownMask(tonumber(buffer) or 0)
end

-- ---------------------------------------------------------------- lifecycle

function bossDifficultyController:onInit()
    bossDifficultyController:loadUI('bossdifficulty')
    window = bossDifficultyController.ui
    if not window then
        g_logger.error('[game_bossdifficulty] failed to load bossdifficulty.otui')
        return
    end
    window:hide()
    local content = window.content
    content.level.onValueChange = onLevelValueChange
    content.startButton.onClick = function() bossDifficultyController:start() end
    content.cancelButton.onClick = function() bossDifficultyController:requestClose() end
    ProtocolGame.unregisterOpcode(OPCODE_WINDOW)
    ProtocolGame.registerOpcode(OPCODE_WINDOW, onWindowPacket)
    pcall(ProtocolGame.unregisterExtendedOpcode, OPCODE_COOLDOWN)
    ProtocolGame.registerExtendedOpcode(OPCODE_COOLDOWN, onCooldownOpcode)
end

function bossDifficultyController:onGameEnd()
    state = nil
    hideWindow()
end

function bossDifficultyController:onTerminate()
    stopFlames()
    ProtocolGame.unregisterOpcode(OPCODE_WINDOW)
    pcall(ProtocolGame.unregisterExtendedOpcode, OPCODE_COOLDOWN)
    window = nil
    state = nil
end
