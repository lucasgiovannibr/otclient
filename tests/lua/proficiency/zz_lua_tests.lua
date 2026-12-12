-- Weapon Proficiency unit tests (pure logic of the client). Runs inside the client's own LuaJIT:
--   powershell -File tools\run_lua_tests.ps1
-- Each result goes to the log as "LUATEST PASS|FAIL <name>"; the runner turns them into an exit code.

local passed, failed = 0, 0

local function report(name, ok, detail)
    if ok then
        passed = passed + 1
        g_logger.info('LUATEST PASS ' .. name)
    else
        failed = failed + 1
        g_logger.info('LUATEST FAIL ' .. name .. ' ' .. tostring(detail or ''))
    end
end

local function test(name, fn)
    local ok, err = pcall(fn)
    report(name, ok, err)
end

local function eq(actual, expected, label)
    if actual ~= expected then
        error((label or 'value') .. ': expected ' .. tostring(expected) .. ', got ' .. tostring(actual), 2)
    end
end

local function near(actual, expected, label)
    if type(actual) ~= 'number' or math.abs(actual - expected) > 1e-9 then
        error((label or 'value') .. ': expected ' .. tostring(expected) .. ', got ' .. tostring(actual), 2)
    end
end

local function run()
    local mod = modules.game_proficiency
    local ShapedPerks = mod.ShapedPerks
    local ProficiencyData = mod.ProficiencyData
    assert(ShapedPerks, 'ShapedPerks not loaded')
    assert(ProficiencyData, 'ProficiencyData not loaded')
    -- constants live in the sandbox of the module
    local PERK_SPELL_AUGMENT, PERK_BESTIARY_DAMAGE = mod.PERK_SPELL_AUGMENT, mod.PERK_BESTIARY_DAMAGE
    local PERK_RUNE_CRITICAL_CHANCE, PERK_LIFE_ON_HIT, PERK_ARMOR_PENETRATION =
        mod.PERK_RUNE_CRITICAL_CHANCE, mod.PERK_LIFE_ON_HIT, mod.PERK_ARMOR_PENETRATION
    local AUGMENT_CRITICAL_CHANCE, AUGMENT_CRITICAL_DAMAGE, AUGMENT_BASE_BASE, AUGMENT_MANA_LEECH,
        AUGMENT_LIFE_LEECH = mod.AUGMENT_CRITICAL_CHANCE, mod.AUGMENT_CRITICAL_DAMAGE, mod.AUGMENT_BASE_BASE,
        mod.AUGMENT_MANA_LEECH, mod.AUGMENT_LIFE_LEECH
    assert(PERK_SPELL_AUGMENT and AUGMENT_LIFE_LEECH, 'constants not reachable')

    test('constants', function()
        eq(ShapedPerks.MAX_RANK, 10)
        eq(ShapedPerks.MAX_SHAPED, 2)
        eq(ShapedPerks.ORB_ITEM_ID, 53695)
        eq(ShapedPerks.RESHAPE_COST, 250)
    end)

    test('shape cost: 250 then 1000', function()
        eq(ShapedPerks.getShapeCost(0), 250)
        eq(ShapedPerks.getShapeCost(1), 1000)
        eq(ShapedPerks.getShapeCost(2), nil)
    end)

    test('refine cost table 125..800 in steps of 75', function()
        local expected = {125, 200, 275, 350, 425, 500, 575, 650, 725, 800}
        for rank = 0, 9 do
            eq(ShapedPerks.getRefineCost(rank), expected[rank + 1], 'rank ' .. rank)
        end
        eq(ShapedPerks.getRefineCost(10), nil, 'rank 10 has no refine')
    end)

    test('184 valid options', function()
        eq(#ShapedPerks.listAll(), 184)
    end)

    test('invalid X are rejected', function()
        for _, x in ipairs({-5, 0, 272, 280, 288, 294, 320, 324, 1000}) do
            eq(ShapedPerks.describe(x), nil, 'X=' .. x)
            eq(ShapedPerks.getPerk(x, 0), nil, 'X=' .. x)
        end
    end)

    test('X=1 is the first knight critical chance augment', function()
        local info = ShapedPerks.describe(1)
        eq(info.perk.Type, PERK_SPELL_AUGMENT)
        eq(info.perk.AugmentType, AUGMENT_CRITICAL_CHANCE)
        eq(info.perk.SpellId, 80)
        near(info.first, 0.01)
        near(info.last, 0.03)
    end)

    test('augment X layout: 50 per vocation, 10 per type', function()
        -- 1 + 50*vocation + 10*type + spell
        eq(ShapedPerks.describe(1 + 10).perk.AugmentType, AUGMENT_CRITICAL_DAMAGE)
        eq(ShapedPerks.describe(1 + 20).perk.AugmentType, AUGMENT_BASE_BASE)
        eq(ShapedPerks.describe(1 + 30).perk.AugmentType, AUGMENT_MANA_LEECH)
        eq(ShapedPerks.describe(1 + 40).perk.AugmentType, AUGMENT_LIFE_LEECH)
        eq(ShapedPerks.describe(1 + 50).perk.SpellId, 124, 'paladin first spell')
        eq(ShapedPerks.describe(1 + 100).perk.SpellId, 13, 'sorcerer first spell')
        eq(ShapedPerks.describe(1 + 150).perk.SpellId, 43, 'druid first spell')
        eq(ShapedPerks.describe(1 + 200).perk.SpellId, 289, 'monk first spell')
    end)

    test('spell index above 5 inside a group is invalid', function()
        eq(ShapedPerks.describe(1 + 6), nil)
        eq(ShapedPerks.describe(1 + 9), nil)
    end)

    test('Greater Flurry of Blows has base damage up to 5%', function()
        local info = ShapedPerks.describe(1 + 200 + 20)  -- monk, base damage, first spell
        eq(info.perk.SpellId, 289)
        near(info.last, 0.05)
    end)

    test('bestiary classes 251..271', function()
        local first = ShapedPerks.describe(251)
        eq(first.perk.Type, PERK_BESTIARY_DAMAGE)
        eq(first.perk.BestiaryName, 'Amphibic')
        eq(ShapedPerks.describe(271).perk.BestiaryName, 'Inkborn')
        near(first.first, 0.005)
        near(first.last, 0.025)
    end)

    test('general options exist and map to the right type', function()
        eq(ShapedPerks.describe(281).perk.Type, PERK_RUNE_CRITICAL_CHANCE)
        eq(ShapedPerks.describe(285).perk.Type, PERK_LIFE_ON_HIT)
        eq(ShapedPerks.describe(323).perk.Type, PERK_ARMOR_PENETRATION)
        -- 292/293 reuse the "highest combat skill" text and icon
        local damage = ShapedPerks.describe(292).perk
        eq(damage.IconOffset, '256 0')
        assert(damage.TextName and damage.TextDesc, 'texts of 292')
    end)

    test('values are linear between rank 0 and rank 10', function()
        near(ShapedPerks.getPerk(1, 0).Value, 0.01)
        near(ShapedPerks.getPerk(1, 5).Value, 0.02)
        near(ShapedPerks.getPerk(1, 10).Value, 0.03)
        near(ShapedPerks.getPerk(285, 0).Value, 2)
        near(ShapedPerks.getPerk(285, 10).Value, 12)
    end)

    test('rank is clamped to 0..10 and nil counts as 0', function()
        near(ShapedPerks.getPerk(1, 99).Value, 0.03)
        near(ShapedPerks.getPerk(1, -4).Value, 0.01)
        near(ShapedPerks.getPerk(1, nil).Value, 0.01)
        eq(ShapedPerks.getPerk(1, nil).ShapedRank, 0)
    end)

    test('no float noise in values', function()
        for rank = 0, 10 do
            local value = ShapedPerks.getPerk(1, rank).Value
            eq(tostring(value):len() <= 6, true, 'rank ' .. rank .. ' = ' .. tostring(value))
        end
    end)

    test('getPerk marks the perk as modified and does not touch the template', function()
        local a = ShapedPerks.getPerk(1, 3)
        eq(a.ShapedX, 1)
        eq(a.ShapedRank, 3)
        local b = ShapedPerks.getPerk(1, 7)
        eq(a.ShapedRank, 3, 'first result unchanged')
        eq(b.ShapedRank, 7)
    end)

    test('every option has name, text and an icon', function()
        local bad = {}
        for _, x in ipairs(ShapedPerks.listAll()) do
            local low = ShapedPerks.getPerk(x, 0)
            local high = ShapedPerks.getPerk(x, 10)
            local name, text = ProficiencyData:getBonusNameAndTooltip(low)
            local _, textHigh = ProficiencyData:getBonusNameAndTooltip(high)
            local path, clip = ProficiencyData:getImageSourceAndClip(low)
            if not name or name == '' or not text or text == '' or text:find('Unknown') or name:find('Unknown') then
                bad[#bad + 1] = 'X=' .. x .. ' text [' .. tostring(name) .. ' / ' .. tostring(text) .. ']'
            elseif textHigh == text then
                bad[#bad + 1] = 'X=' .. x .. ' same text at rank 10'
            elseif not path or not clip or not clip:match('%-?%d+%s+%-?%d+') then
                bad[#bad + 1] = 'X=' .. x .. ' no icon'
            elseif not (g_resources.fileExists(path .. '.png') or g_resources.fileExists(path)) then
                bad[#bad + 1] = 'X=' .. x .. ' image missing ' .. tostring(path)
            end
        end
        assert(#bad == 0, #bad .. ' option(s) broken: ' .. table.concat(bad, '; '))
    end)

    test('augment seal clip exists for every augment type', function()
        for _, x in ipairs({1, 11, 21, 31, 41}) do
            local perk = ShapedPerks.getPerk(x, 0)
            local clip = ProficiencyData:getAugmentIconClip(perk)
            assert(tonumber(clip:match('(%d+)')), 'clip of X=' .. x)
            assert(clip ~= '0 0', 'seal of X=' .. x .. ' falls back to the default clip')
        end
    end)

    -- TibiaProficiencyPerk: what each state shows
    local function visible(icon, id) return icon:getChildById(id):isExplicitlyVisible() end

    test('perk icon: seal only for a Spell Augment, rank only when modified', function()
        local icon = g_ui.createWidget('TibiaProficiencyPerk', rootWidget)
        mod.setPerkIcon(icon, ShapedPerks.getPerk(1, 7))
        eq(visible(icon, 'augment'), true, 'augment seal')
        eq(visible(icon, 'rank'), true, 'rank badge')
        eq(icon:getChildById('rank'):getChildById('value'):getText(), '7')
        mod.setPerkIcon(icon, ShapedPerks.getPerk(251, 0))
        eq(visible(icon, 'augment'), false, 'bestiary seal')
        mod.setPerkIcon(icon, {Type = mod.PERK_WEAPON_ATTACK, Value = 1})
        eq(visible(icon, 'rank'), false, 'rank of an original perk')
        icon:destroy()
    end)

    test('perk icon: active is coloured, inactive is grey and half coloured under the mouse', function()
        local icon = g_ui.createWidget('TibiaProficiencyPerk', rootWidget)
        mod.setPerkIcon(icon, ShapedPerks.getPerk(1, 0))
        eq(visible(icon, 'image'), true, 'active colour')
        eq(visible(icon, 'imageGrey'), false, 'active grey')
        icon:setActive(false)
        eq(visible(icon, 'image'), false, 'inactive colour')
        eq(visible(icon, 'imageGrey'), true, 'inactive grey')
        eq(visible(icon, 'augmentGrey'), true, 'inactive seal')
        local image = icon:getChildById('image')
        image.onHoverChange(image, true)
        eq(visible(icon, 'image'), true, 'hover colour')
        near(icon:getChildById('imageGrey'):getOpacity(), 0.5, 'hover grey')
        image.onHoverChange(image, false)
        eq(visible(icon, 'image'), false, 'colour after hover')
        icon:destroy()
    end)

    test('perk icon: glow, arrows and padlock follow their states', function()
        local icon = g_ui.createWidget('TibiaProficiencyPerk', rootWidget)
        for id, set in pairs({highlight = 'setHighlighted', selection = 'setSelected', lock = 'setLocked'}) do
            eq(visible(icon, id), false, id .. ' at start')
            icon[set](icon, true)
            eq(visible(icon, id), true, id .. ' on')
            icon[set](icon, false)
            eq(visible(icon, id), false, id .. ' off')
        end
        eq(icon.glowEvent, nil, 'the glow timer stops')
        icon:destroy()
    end)

    test('a level with a saved perk is only edited inside a protection zone', function()
        local W = mod.WeaponProficiency
        local oldCache, oldItem, oldReset = W.cacheList, W.selectedItemId, W.pendingReset
        local oldOnline, oldPlayer = g_game.isOnline, g_game.getLocalPlayer
        local states = 0
        W.cacheList, W.selectedItemId, W.pendingReset = {[1] = {perks = {{2, 1}}}}, 1, false
        g_game.isOnline = function() return true end
        g_game.getLocalPlayer = function() return {getStates = function() return states end} end
        local outside, free = W:canEditLevel(2), W:canEditLevel(3)
        states = PlayerStates.Pz
        local inside = W:canEditLevel(2)
        g_game.isOnline, g_game.getLocalPlayer = oldOnline, oldPlayer
        W.cacheList, W.selectedItemId, W.pendingReset = oldCache, oldItem, oldReset
        eq(outside, false, 'saved, outside')
        eq(free, true, 'nothing saved, outside')
        eq(inside, true, 'saved, inside')
    end)

    -- the styles come with the main window of the module
    g_ui.importStyle('/modules/game_proficiency/proficiency.otui')

    test('Shape/Reshape card shows the seal for a Spell Augment only', function()
        local dialog = g_ui.loadUI('/modules/game_proficiency/proficiency_shape.otui', rootWidget)
        local card = dialog:recursiveGetChildById('card')
        assert(card, 'shape dialog has no card')
        local perk = ShapedPerks.getPerk(1, 3)
        local name, text = ProficiencyData:getBonusNameAndTooltip(perk)
        mod.fillPerkCard(card, perk, name, text, 3)
        local seal = card:getChildById('perk'):getChildById('augment')
        assert(seal, 'card has no augment widget')
        eq(seal:isVisible(), true, 'seal visible on augment')
        eq(card:getChildById('perk'):getChildById('rank'):getChildById('value'):getText(), '3')
        local bestiary = ShapedPerks.getPerk(251, 0)
        mod.fillPerkCard(card, bestiary, 'x', 'y', 0)
        eq(seal:isVisible(), false, 'seal hidden on bestiary')
        dialog:destroy()
    end)

    test('Options row has the perk icon', function()
        local dialog = g_ui.loadUI('/modules/game_proficiency/proficiency_options.otui', rootWidget)
        local row = g_ui.createWidget('ProficiencyOptionRow', dialog:recursiveGetChildById('list'))
        assert(row:getChildById('perk'), 'row has no perk icon')
        dialog:destroy()
    end)

    test('the look text answer is recognised so the Inspect window stays closed', function()
        local W = mod.WeaponProficiency
        local oldOnline, oldInspect = g_game.isOnline, g_game.inspectionObject
        local asked
        g_game.isOnline = function() return true end
        g_game.inspectionObject = function(kind, id) asked = {kind, id} end
        W:updateItemHelp(3264, 3264, 'sword')
        g_game.isOnline, g_game.inspectionObject = oldOnline, oldInspect
        assert(asked and asked[2] == 3264, 'no inspection was requested')
        eq(mod.isItemTooltipReply({item = Item.create(3264)}), true, 'own answer')
        eq(mod.isItemTooltipReply({item = Item.create(3265)}), false, 'other item')
        eq(mod.isItemTooltipReply({}), false, 'no item')
    end)

    test('glow images are the official strips (1080x40, 27 frames)', function()
        for _, name in ipairs({'backdrop_weaponmastery_highlight', 'backdrop_weaponmastery_manipulate_highlight'}) do
            local file = '/images/proficiency/' .. name .. '.png'
            assert(g_resources.fileExists(file), 'image missing ' .. name)
            local widget = g_ui.createWidget('UIWidget', rootWidget)
            widget:setImageSource(file)
            local width, height = widget:getImageTextureWidth(), widget:getImageTextureHeight()
            widget:destroy()
            eq(width, 1080)
            eq(height, 40)
        end
    end)
end

function init()
    scheduleEvent(function()
        local ok, err = pcall(run)
        if not ok then
            failed = failed + 1
            g_logger.info('LUATEST FAIL setup ' .. tostring(err))
        end
        g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
        g_app.exit()
    end, 2000)
end
