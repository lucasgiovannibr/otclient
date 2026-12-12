-- Select Character and Create a new Character offline tests: fake account and characters, no server.
--   powershell -File tools\run_lua_tests.ps1 -Suite charlist
-- Screenshots go to the client config folder as wtest_charN.png.

local passed, failed = 0, 0
local function report(name, ok, detail)
    if ok then passed = passed + 1; g_logger.info('LUATEST PASS ' .. name)
    else failed = failed + 1; g_logger.info('LUATEST FAIL ' .. name .. ' ' .. tostring(detail or '')) end
end
local function test(name, fn) report(name, pcall(fn)) end
local function eq(a, b, label)
    if a ~= b then error((label or 'value') .. ': expected ' .. tostring(b) .. ', got ' .. tostring(a), 2) end
end
local function info(msg) g_logger.info('WTEST ' .. msg) end

local function char(name, level, vocation, outfit, extra)
    local c = {
        name = name, level = level, vocation = vocation, outfitid = outfit, headcolor = 78, torsocolor = 69,
        legscolor = 58, detailcolor = 76, addonsflags = 0, worldName = 'Lobera', worldIp = '127.0.0.1',
        worldPort = 7172, pvptype = 0, dailyreward = 1, hidden = false, main = false
    }
    for k, v in pairs(extra or {}) do c[k] = v end
    return c
end

local CHARS = {
    char('Roxzin Tenebroso', 282, 'Knight', 131, { dailyreward = 0 }),
    char('Ardo Zoxas', 2, 'None', 128, { main = true }),
    char('Arin Cardox', 16, 'Druid', 130, { worldName = 'Ombra' }),
    char('Prreta Gil', 23, 'Knight', 131, { hidden = true }),
    char('Roxzin Belor', 16, 'Sorcerer', 129, { worldName = 'Belobra', hidden = true, pvptype = 1 }),
}
local ACCOUNT = { status = AccountStatus.Ok, premDays = 0, subStatus = SubscriptionStatus.Free }

local saved = {}
local steps = {}
local function step(fn) steps[#steps + 1] = fn end
local function win() return rootWidget:recursiveGetChildById('charactersWindow') end

step(function()
    saved.locale = modules.client_locales.getCurrentLocale and modules.client_locales.getCurrentLocale().name
    modules.client_locales.setLocale('en')
    saved.showOutfits = modules.client_options.getOption('showOutfitsOnList')
    saved.showHidden = g_settings.getBoolean('characterlist-show-hidden', true)
    saved.pinned = g_settings.getNode('characterlist-pinned-characters')
    g_settings.set('characterlist-show-hidden', true)
    g_settings.setNode('characterlist-pinned-characters', { ['Roxzin Tenebroso|Lobera'] = true })
    modules.client_options.setOption('showOutfitsOnList', true)
    if EnterGame and EnterGame.hide then EnterGame.hide() end
    CharacterList.create(CHARS, ACCOUNT)
    CharacterList.show()
end)

step(function()
    local w = win()
    test('window exists', function() assert(w and w:isVisible(), 'not visible') end)
    if w then info('window rect ' .. table.concat({ w:getX(), w:getY(), w:getWidth(), w:getHeight() }, ' ')) end
    g_app.doScreenshot('wtest_char1.png')
end)

step(function()
    modules.client_options.setOption('showOutfitsOnList', false)
    CharacterList.updateCharactersAppearances(false)
end)

step(function()
    g_app.doScreenshot('wtest_char2.png')
    local w = win()
    test('official texts', function()
        eq(w:getText(), 'Select Character', 'title')
        eq(w:recursiveGetChildById('checkBoxOutfit'):getText(), 'Show Outfits', 'outfits checkbox')
        eq(w:getChildById('createCharacterButton'):getText(), 'Create Character', 'create button')
        eq(w:getChildById('manageAccountButton'):getText(), 'Manage Account', 'manage button')
        eq(w:recursiveGetChildById('premiumBenefit1'):getChildById('text'):getText(), 'Cast all powerful spells', 'benefit 1')
        eq(w:getChildById('accountStatusLabel'):getText(), 'Free Account', 'status')
    end)
    test('type to search', function()
        CharacterList.searchByText('a'); CharacterList.searchByText('r'); CharacterList.searchByText('i')
        eq(w:getChildById('characters'):getFocusedChild().characterName, 'Arin Cardox', 'focused')
    end)
    test('top buttons are clickable', function()
        for _, id in ipairs({ 'createCharacterButton', 'manageAccountButton', 'buttonOk', 'buttonCancel' }) do
            local b = w:getChildById(id)
            local hit = rootWidget:recursiveGetChildByPos(b:getRect().x + b:getWidth() / 2 > 0 and
                { x = b:getX() + math.floor(b:getWidth() / 2), y = b:getY() + math.floor(b:getHeight() / 2) }, false)
            eq(hit and hit:getId(), id, id)
        end
    end)
    for _, id in ipairs({ 'createCharacterButton', 'manageAccountButton', 'characters', 'premiumButton', 'buttonHidden', 'buttonOk' }) do
        local r = w:recursiveGetChildById(id):getRect()
        info(id .. ' ' .. (r.x - w:getX()) .. ' ' .. (r.y - w:getY()) .. ' ' .. r.width .. ' ' .. r.height)
    end
end)

step(function()
    CharacterList.create(CHARS, { status = AccountStatus.Frozen, premDays = 5, subStatus = SubscriptionStatus.Premium,
        recoverySetupComplete = false })
    CharacterList.show()
end)

step(function()
    local w = win()
    test('frozen account and recovery warning', function()
        eq(w:getChildById('accountStatusLabel'):getText(), 'Account frozen', 'status')
        assert(w:getChildById('recoveryWarning'):isVisible(), 'recovery warning hidden')
        assert(not w:getChildById('premiumBenefitsPanel'):isVisible(), 'benefits visible for premium')
    end)
    g_app.doScreenshot('wtest_char3.png')
    CharacterList.create(CHARS, ACCOUNT)
    CharacterList.show()
end)

-- Create a new Character with a fake account creation service (official JSON format)
local WORLDS = {
    { Name = 'Ustebra', Region = 'South America', PlayersOnline = 464, PvPType = 'Optional PvP', CreationDate = 1690848000,
      PremiumOnly = 0, BattlEyeInitiallyActive = 1, BattlEyeActivationTimestamp = 1690848000, TransferType = 'Standard' },
    { Name = 'Antica', Region = 'Europe', PlayersOnline = 271, PvPType = 'Open PvP', CreationDate = 852109200,
      PremiumOnly = 0, BattlEyeInitiallyActive = 0, BattlEyeActivationTimestamp = 1503993600, TransferType = 'Standard' },
    { Name = 'Belobra', Region = 'South America', PlayersOnline = 346, PvPType = 'Optional PvP', CreationDate = 1480550400,
      PremiumOnly = 0, BattlEyeInitiallyActive = 0, BattlEyeActivationTimestamp = 1496275200, TransferType = 'Standard' },
    { Name = 'Aethera', Region = 'North America', PlayersOnline = 32, PvPType = 'Open PvP', CreationDate = 1729065600,
      PremiumOnly = 1, BattlEyeInitiallyActive = 1, BattlEyeActivationTimestamp = 1729065600, TransferType = 'Blocked' },
}
local sentBodies = {}
local loginCalls = 0

step(function()
    saved.post = HTTP.post
    saved.createAccount = Services.createAccount
    saved.doLogin = EnterGame.doLogin
    Services.createAccount = 'http://127.0.0.1:1/test'
    HTTP.post = function(url, data, callback)
        local body = json.decode(data)
        sentBodies[#sentBodies + 1] = body
        local kind = body.Type or body.type
        local reply = { Success = true }
        if kind == 'getaccountcreationstatus' then
            reply = { RecommendedWorld = 'Ustebra', IsCaptchaDeactivated = true, Worlds = WORLDS }
        elseif kind == 'CheckCharacterName' then
            reply = { CharacterName = body.CharacterName, IsAvailable = body.CharacterName ~= 'Taken Name' }
            if not reply.IsAvailable then reply.errorCode = 1; reply.errorMessage = 'This name is already used.' end
        elseif kind == 'GenerateCharacterName' then
            reply = { GeneratedName = 'Clafolfus Caride' }
        end
        scheduleEvent(function() callback(json.encode(reply)) end, 50)
    end
    EnterGame.doLogin = function() loginCalls = loginCalls + 1 end
    local w = win()
    w:getChildById('createCharacterButton'):onClick()
end)

step(function()
    local cw = CreateCharacter.getWindow()
    test('create character window opens', function() assert(cw and cw:isVisible(), 'not visible') end)
    test('create character official texts', function()
        eq(cw:getText(), 'Create a new Character', 'title')
        eq(cw.namePanel.title:getText(), 'Choose Name and Sex', 'panel')
        eq(cw.worldSelection.title:getText(), 'Select a Game World to Play on', 'world panel')
        eq(cw.worldSelection.worldInfo.title:getText(), 'Ustebra (Recommended)', 'recommended')
        eq(cw.worldSelection.worldList:getChildIndex(cw.worldSelection.worldList:getFocusedChild()), 1, 'recommended first')
        eq(cw.worldSelection.worldInfo.battleEye:getText(), 'Initially Protected', 'battleye')
        eq(cw.worldSelection.worldInfo.creationDate:getText(), 'Aug 2023', 'date')
        assert(not cw.createButton:isEnabled(), 'create enabled without a name')
        assert(not cw.namePanel.tutorialYes:isEnabled(), 'tutorial selectable')
    end)
    test('name rules', function()
        eq(CreateCharacter.validateName('Clafolfus Caride'), true, 'valid')
        eq(CreateCharacter.validateName('clafolfus'), false, 'lower case')
        eq(CreateCharacter.validateName('Abc Def Ghi Jkl'), false, '4 words')
        eq(CreateCharacter.validateName('Abc1'), false, 'number')
        eq(CreateCharacter.validateName('Abc-Def'), false, 'hyphen')
        eq(CreateCharacter.validateName(string.rep('A', 30)), false, 'too long')
    end)
    local r = cw:getRect()
    info('create window ' .. r.x .. ' ' .. r.y .. ' ' .. r.width .. ' ' .. r.height)
    g_app.doScreenshot('wtest_char4.png')
    cw.namePanel.nameEdit:setText('Taken Name')
end)

step(function()
    local cw = CreateCharacter.getWindow()
    test('taken name is refused', function()
        assert(not cw.namePanel.nameCheck:isOn(), 'check on')
        eq(cw.namePanel.nameCheck:getTooltip(), 'This name is already used.', 'tooltip')
        assert(not cw.createButton:isEnabled(), 'create enabled')
    end)
    cw.namePanel.suggestNameButton:onClick()
end)

step(function()
    local cw = CreateCharacter.getWindow()
    test('suggested name is accepted', function()
        eq(cw.namePanel.nameEdit:getText(), 'Clafolfus Caride', 'name')
        assert(cw.namePanel.nameCheck:isOn(), 'check off')
        assert(cw.createButton:isEnabled(), 'create disabled')
    end)
    g_app.doScreenshot('wtest_char5.png')
    cw.worldSelection.regionFilter:setCurrentOptionByData('Europe')
end)

step(function()
    local cw = CreateCharacter.getWindow()
    test('region filter', function()
        local list = cw.worldSelection.worldList
        eq(list:getChildCount(), 1, 'rows')
        -- the selected world (Ustebra) was filtered out: nothing selected until a row is clicked
        assert(cw.worldSelection.worldInfo.selectWorldHint:isVisible(), 'hint hidden')
        list:focusChild(list:getFirstChild(), MouseFocusReason)
        eq(cw.worldSelection.worldInfo.title:getText(), 'Antica', 'selected')
        eq(cw.worldSelection.worldInfo.battleEye:getText(), 'Protected since Aug 2017.', 'battleye')
    end)
    g_app.doScreenshot('wtest_char6.png')
    cw.worldSelection.regionFilter:setCurrentOptionByData('North America')
    cw.worldSelection.pvpTypeFilter:setCurrentOptionByData('Optional PvP')
end)

step(function()
    local cw = CreateCharacter.getWindow()
    test('no world: hint and create disabled', function()
        eq(cw.worldSelection.worldList:getChildCount(), 0, 'rows')
        assert(cw.worldSelection.worldInfo.selectWorldHint:isVisible(), 'hint hidden')
        assert(not cw.createButton:isEnabled(), 'create enabled')
    end)
    g_app.doScreenshot('wtest_char7.png')
    WorldSelection.reset(cw.worldSelection)
    cw.namePanel.female:onClick()
end)

step(function()
    local cw = CreateCharacter.getWindow()
    sentBodies = {}
    cw.createButton:onClick()
end)

step(function()
    local body = sentBodies[1] or {}
    test('createCharacter request (official body)', function()
        eq(body.Type, 'createCharacter', 'Type')
        eq(body.CharacterName, 'Clafolfus Caride', 'CharacterName')
        eq(body.CharacterSex, 'female', 'CharacterSex')
        eq(body.SelectedWorld, 'Ustebra', 'SelectedWorld')
        eq(body.PlayTutorial, false, 'PlayTutorial')
        eq(body.ClientType, 'Client', 'ClientType')
        eq(body.NameIsGenerated, true, 'NameIsGenerated')
        eq(body.DistributionChannel, 'Regular', 'DistributionChannel')
        assert(body.SessionKey ~= nil, 'SessionKey')
    end)
    test('after creation: window closed and list reloaded', function()
        assert(not CreateCharacter.getWindow(), 'window still open')
        eq(loginCalls, 1, 'login calls')
        eq(g_settings.get('last-used-character'), 'Clafolfus Caride', 'selected next')
    end)
    HTTP.post = saved.post
    Services.createAccount = saved.createAccount
    EnterGame.doLogin = saved.doLogin
end)

-- Start Your Journey (create account + character) with the same fake service
local caLoginCalls = 0
step(function()
    sentBodies = {}
    saved.post2 = HTTP.post
    Services.createAccount = 'http://127.0.0.1:1/test'
    HTTP.post = function(url, data, callback)
        local body = json.decode(data)
        sentBodies[#sentBodies + 1] = body
        local kind = body.Type or body.type
        local reply = { Success = true }
        if kind == 'getaccountcreationstatus' then
            reply = { RecommendedWorld = 'Ustebra', IsCaptchaDeactivated = true, Worlds = WORLDS }
        elseif kind == 'CheckEMail' then
            reply = { EMail = body.EMail, IsValid = body.EMail:find('@', 1, true) ~= nil }
        elseif kind == 'checkpassword' then
            local ok = #body.Password1 >= 10
            reply = { Password1 = body.Password1, PasswordValid = ok, PasswordStrength = ok and 3 or 0,
                      PasswordRequirements = { PasswordLength = ok, InvalidCharacters = true, HasLowerCase = true,
                                               HasUpperCase = true, HasNumber = ok } }
        elseif kind == 'CheckCharacterName' then
            reply = { CharacterName = body.CharacterName, IsAvailable = true }
        end
        scheduleEvent(function() callback(json.encode(reply)) end, 50)
    end
    EnterGame.doLogin = function() caLoginCalls = caLoginCalls + 1 end
    CharacterList.hide(false)
    createWidgetAccount()
end)

local function caWindow() return getCreateAccountWindow() end
local function caEdit(id) return caWindow().createAccount.test[id] end

step(function()
    local w = caWindow()
    test('start your journey opens', function()
        assert(w and w:isVisible(), 'not visible')
        eq(sentBodies[1].type, 'getaccountcreationstatus', 'status request (lower case key)')
        eq(w:getText(), 'Start Your Journey', 'title')
        assert(not w.createAccount.recaptchaNotice:isVisible(), 'reCAPTCHA notice shown without captcha')
        eq(w.createAccount.createYourCharacter.panelRecommendedWorld.worldLabel:getText(), 'Ustebra (South America)',
           'recommended world')
        assert(not w.createAccount.buttonStartPlaying:isEnabled(), 'start enabled on empty form')
    end)
    if not w then return end
    caEdit('textEditPassword'):setText('abcD')
    test('caps lock warning', function()
        assert(w.createAccount.passwordRequirements.capsLockWarning:isVisible(), 'caps warning hidden')
    end)
    caEdit('textEditEmail'):setText('player@example.com')
    caEdit('textEditPassword'):setText('Abcdefgh1j')
    caEdit('textEditRepeatPassword'):setText('Abcdefgh1x')
    test('passwords differ', function()
        assert(not w.createAccount.passwordRequirements.capsLockWarning:isVisible(), 'caps warning still shown')
        local tip = w.createAccount.testToolstips.textEditRepeatPassword
        assert(tip:isVisible(), 'mismatch hidden')
        eq(tip:getText(), 'The two passwords do not match!', 'mismatch text')
    end)
    caEdit('textEditRepeatPassword'):setText('Abcdefgh1j')
    caEdit('textEditCharacter'):setText('Clafolfus Caride')
    w.createAccount.createYourAccount.panelCheckBox.checkboxPrivacy:setChecked(true)
end)

step(function()
    local w = caWindow()
    test('form complete: start playing enabled', function()
        local email
        for _, body in ipairs(sentBodies) do if body.Type == 'CheckEMail' then email = body end end
        assert(email, 'no CheckEMail request')
        eq(email.EMail, 'player@example.com', 'EMail key')
        assert(w.createAccount.buttonStartPlaying:isEnabled(), 'start disabled')
    end)
    g_app.doScreenshot('wtest_ca1.png')
    toggleMainPanels(true)
end)

step(function()
    local w = caWindow()
    local panel = w.mainPanelSelectAGameWorldToPlayOn.worldSelection
    test('change world opens on the chosen world', function()
        eq(panel.worldInfo.title:getText(), 'Ustebra (Recommended)', 'selected')
        assert(w.mainPanelSelectAGameWorldToPlayOn.okButton:isEnabled(), 'ok disabled')
    end)
    g_app.doScreenshot('wtest_ca2.png')
    for _, row in ipairs(panel.worldList:getChildren()) do
        if row.world.Name == 'Antica' then panel.worldList:focusChild(row, MouseFocusReason) end
    end
    onClickOkChangeWorld()
    test('world chosen', function()
        assert(w.createAccount:isVisible(), 'form hidden')
        eq(w.createAccount.createYourCharacter.panelRecommendedWorld.worldLabel:getText(), 'Antica (Europe)', 'label')
    end)
    sentBodies = {}
    w.createAccount.buttonStartPlaying:onClick()
end)

step(function()
    local body = sentBodies[1] or {}
    test('CreateAccountAndCharacter request (official body)', function()
        eq(body.Type, 'CreateAccountAndCharacter', 'Type')
        eq(body.EMail, 'player@example.com', 'EMail')
        eq(body.Password, 'Abcdefgh1j', 'Password')
        eq(body.CharacterName, 'Clafolfus Caride', 'CharacterName')
        eq(body.CharacterSex, 'male', 'CharacterSex')
        eq(body.SelectedWorld, 'Antica', 'SelectedWorld')
        eq(body.ClientType, 'Client', 'ClientType')
        eq(body.DistributionChannel, 'Regular', 'DistributionChannel')
        eq(body.PersonalizedAdsAccepted, false, 'PersonalizedAdsAccepted')
        assert(body.ReCaptcha2Token ~= nil and body.ReCaptcha3Token ~= nil and body.OperatingSystem ~= nil, 'fields')
    end)
    test('after account creation: login sent', function()
        assert(not caWindow(), 'window still open')
        eq(caLoginCalls, 1, 'login calls')
    end)
    HTTP.post = saved.post2
    Services.createAccount = saved.createAccount
    EnterGame.doLogin = saved.doLogin
end)

-- Waiting and error dialogs with the official captions and texts (C7)
local function findBox(title)
    for _, child in ipairs(rootWidget:getChildren()) do
        if child:isVisible() and child.title and child.content and child.title:getText() == title then return child end
    end
end
local function boxText(box) return box.content:getText() end

step(function()
    CharacterList.create(CHARS, ACCOUNT)
    CharacterList.show()
    saved.requestId = G.requestId
    G.requestId = 77
    EnterGame.loginFailed(77, 'HTTP 500 - Internal Server Error', 500)
end)

step(function()
    local box = findBox('Sorry')
    test('web login failure: official caption and text', function()
        assert(box, 'no Sorry box')
        local text = boxText(box)
        assert(text:find('Login failed. Tibia might currently be down for maintenance', 1, true), 'text: ' .. text)
    end)
    g_app.doScreenshot('wtest_dlg1.png')
    if box then box:destroy() end
    G.requestId = 78
    EnterGame.loginFailed(78, 'Account email or password is not correct.', 3)
end)

step(function()
    local box = findBox('Sorry')
    test('service error message kept', function()
        assert(box and boxText(box) == 'Account email or password is not correct.', 'text: ' .. (box and boxText(box) or 'no box'))
    end)
    if box then box:destroy() end
    G.requestId = saved.requestId
    EnterGame.hide()
    test('connection texts', function()
        local title, text = CharacterList.getConnectionErrorText(true, 'Connection refused.', 111)
        eq(title, 'Connection failed', 'failed caption')
        eq(text, 'Cannot connect to the game server.\n\nError: Connection refused.\n\nThe game server is offline.', 'failed text')
        title, text = CharacterList.getConnectionErrorText(false, '', 104)
        eq(title, 'Connection lost', 'lost caption')
        assert(text:find('The connection to the game server was lost.', 1, true), 'lost text')
    end)
    onGameConnectionError('Connection refused', 111)
end)

step(function()
    g_app.doScreenshot('wtest_dlg2.png')
    local box = findBox('Connection lost') or findBox('Connection failed')
    test('connection error box', function() assert(box, 'no box') end)
    if box then box:destroy() end
    onGameLoginError('You are banished.')
end)

step(function()
    local box = findBox('Sorry')
    test('game login error caption', function() assert(box, 'no Sorry box') end)
    if box then box:destroy() end
end)

-- Login window with the official 15.40 texts (C6)
local function loginWindowTexts(w)
    return {
        caption = w:getText(),
        email = w:getChildById('emailLabel'):getText(),
        remember = w:getChildById('rememberEmailBox'):getText(),
        stay = w:getChildById('stayLoggedBox'):getText(),
        stayTip = w:getChildById('stayLoggedBox'):getTooltip() or '',
    }
end

step(function()
    CharacterList.hide(false)
    -- a new window: the one built at boot keeps the language saved by the user
    local w = g_ui.displayUI('/client_entergame/entergame')
    saved.loginEn = w
    w:show()
    w:raise()
    local t = loginWindowTexts(w)
    test('login window official texts', function()
        eq(t.caption, 'Journey Onwards', 'caption')
        eq(t.email, 'Email:', 'email label')
        eq(t.remember, 'Remember Email', 'remember')
        eq(t.stay, 'Stay Logged In for Session', 'stay logged')
        assert(t.stayTip:find('until server save', 1, true), 'stay tip: ' .. t.stayTip)
    end)
    test('TibiaClickableLink: text, underline, click and hand cursor', function()
        local link = w:getChildById('Forgot_password_email')
        eq(link:getStyleName(), 'TibiaClickableLink', 'style')
        eq(link:getText(), 'Forgot password and/or email', 'text')
        eq(link:getWidth(), link:getTextSize().width, 'only the text is clickable')
        local line = link:getChildById('underline')
        eq(line:getY() - link:getY(), 13, 'underline 1 px under the base line')
        eq(line:getWidth(), link:getWidth(), 'underline width'); eq(line:getHeight(), 1, 'underline height')
        local opened, realOpen = nil, g_platform.openUrl
        g_platform.openUrl = function(url) opened = url end
        local ok, err = pcall(link.onClick, link)
        g_platform.openUrl = realOpen
        assert(ok, err)
        eq(opened, Services.recoverAccount or Services.websites, 'address')
        link:onHoverChange(true)
        eq(link.cursorPushed, true, 'hand')
        link:onHoverChange(false)
        eq(link.cursorPushed, false, 'back to the arrow')
        link:setEnabled(false)
        eq(colortostring(link:getColor()):lower():sub(1, 7), '#707070', 'disabled')
        link:setEnabled(true)
    end)
    info('login window: ' .. w:getWidth() .. 'x' .. w:getHeight())
end)

step(function()
    g_app.doScreenshot('wtest_login_en.png')
    saved.loginEn:destroy()
end)

-- Portuguese captures (texts must fit in the same widths)
step(function()
    modules.client_locales.setLocale('pt')
    CharacterList.destroy()
    CharacterList.create(CHARS, ACCOUNT)
    CharacterList.show()
    CreateCharacter.show()
end)

step(function()
    g_app.doScreenshot('wtest_char_pt_create.png')
    CreateCharacter.hide()
end)

step(function()
    g_app.doScreenshot('wtest_char_pt_list.png')
    CharacterList.hide(false)
    saved.post3 = HTTP.post
    Services.createAccount = 'http://127.0.0.1:1/test'
    HTTP.post = function(url, data, callback)
        scheduleEvent(function()
            callback(json.encode({ RecommendedWorld = 'Ustebra', IsCaptchaDeactivated = true, Worlds = WORLDS }))
        end, 50)
    end
    createWidgetAccount()
end)

step(function()
    caEdit('textEditPassword'):setText('abcD')
    caEdit('textEditPassword'):focus()
    g_app.doScreenshot('wtest_ca_pt1.png')
    toggleMainPanels(true)
end)

step(function()
    g_app.doScreenshot('wtest_ca_pt2.png')
    destroyCreateAccount()
    HTTP.post = saved.post3
    Services.createAccount = saved.createAccount
end)

step(function()
    saved.loginPt = g_ui.displayUI('/client_entergame/entergame')
    saved.loginPt:show()
    saved.loginPt:raise()
    local t = loginWindowTexts(saved.loginPt)
    test('login window texts in pt', function()
        eq(t.caption, tr('Journey Onwards'), 'caption')
        assert(t.caption ~= 'Journey Onwards', 'caption not translated')
        assert(t.remember ~= 'Remember Email', 'remember not translated')
        assert(t.stay ~= 'Stay Logged In for Session', 'stay not translated')
    end)
end)

step(function()
    g_app.doScreenshot('wtest_login_pt.png')
    saved.loginPt:destroy()
end)

step(function()
    if saved.locale then modules.client_locales.setLocale(saved.locale) end
    g_settings.set('characterlist-show-hidden', saved.showHidden)
    g_settings.setNode('characterlist-pinned-characters', saved.pinned or {})
    modules.client_options.setOption('showOutfitsOnList', saved.showOutfits)
    g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
    g_app.exit()
end)

function init()
    local i = 0
    local function nextStep()
        i = i + 1
        if steps[i] then
            local ok, err = pcall(steps[i])
            if not ok then report('step ' .. i, false, err) end
            scheduleEvent(nextStep, 1200)
        end
    end
    scheduleEvent(nextStep, 3000)
end
