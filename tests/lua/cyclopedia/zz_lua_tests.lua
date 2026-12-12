-- Cyclopedia character offline tests: the Offence, Defence and Misc views (0xDA types 13, 14 and 15) go through
-- the C++ reader (parseCyclopediaCharacterInfo) with the bytes of the official 15.40 layout, the ones the
-- Canary writes in sendCyclopediaCharacterOffenceStats / DefenceStats / MiscStats.
--   powershell -File tools\run_lua_tests.ps1 -Suite cyclopedia
-- Each result goes to the log as "LUATEST PASS|FAIL <name>". Nothing here talks to a real server.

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
    report(name, pcall(fn))
end

local function eq(actual, expected, label)
    if actual ~= expected then
        error((label or 'value') .. ': expected ' .. tostring(expected) .. ', got ' .. tostring(actual), 2)
    end
end

local function near(actual, expected, label)
    if type(actual) ~= 'number' or math.abs(actual - expected) > 0.00001 then
        error((label or 'value') .. ': expected ' .. tostring(expected) .. ', got ' .. tostring(actual), 2)
    end
end

local function b8(v) return string.char(v % 256) end
local function b16(v) return b8(v) .. b8(math.floor(v / 256)) end
local function b32(v) return b16(v % 65536) .. b16(math.floor(v / 65536)) end
local function bstr(s) return b16(#s) .. s end
local function bdouble(v) return b8(4) .. b32(math.floor(v * 10000 + 0.5) + 2147483647) end
local function doubles(...)
    local out = {}
    for _, v in ipairs({ ... }) do
        out[#out + 1] = bdouble(v)
    end
    return table.concat(out)
end

local function defence(armor, resistances)
    local out = {
        b8(0xDA), b8(14), b8(0),
        doubles(0.065, 0.02, 0.005, 0, 0.01, 0.03), -- dodge; the sixth is the Reward of the Month
        b32(300), b16(200), bdouble(0.5),        -- magic shield capacity
        b16(12), b16(armor), b16(7),             -- reflect physical, armor, mantra
        b16(38), b16(30), b8(6), b16(110), b16(4),
        doubles(0.1234, 0, 0.003, 0.0456, 0.02), -- mitigation
        b8(#resistances)
    }
    for _, entry in ipairs(resistances) do
        out[#out + 1] = b8(4) .. b8(entry[1]) .. bdouble(entry[2])
    end
    return table.concat(out)
end

local function offence()
    return table.concat({
        b8(0xDA), b8(13), b8(0),
        doubles(0.15, 0.1, 0.03, 0.01, 0.01, 0, 0), -- critical chance, 7 values
        doubles(0.6, 0.5, 0.05, 0.03, 0.02, 0),     -- critical damage
        doubles(0.08, 0.05, 0.02, 0.01, 0),         -- life leech
        doubles(0.04, 0.02, 0.01, 0.01, 0),         -- mana leech
        doubles(0.11, 0.05, 0.02, 0, 0.04),         -- onslaught; the fifth is the Reward of the Month
        bdouble(0.25),                              -- cleave
        b16(1), b16(2), b16(3), b16(4), b16(5), b16(6), b16(7), -- perfect shot
        b16(40), b16(30), b16(10),                  -- flat damage and healing
        b16(321), b16(40), b16(52), b8(8), b16(120), b16(9), b8(0),
        bdouble(0.1), b8(1),                        -- converted damage
        b8(1), b8(1), bdouble(0.9),                 -- accuracy
        bdouble(0.05),                              -- powerful foes
        b16(1), bstr('Dragons'), bdouble(0.02),
        b8(1), b8(2), bdouble(0.03),                -- critical chance by element
        doubles(0.01, 0.02),
        b8(0),
        doubles(0.03, 0.04),
        b16(11), b16(12), b16(13), b16(14),         -- life/mana on hit and kill
        b8(1), b8(8), doubles(0.1, 12),
        b8(0), b8(0),
        doubles(0.01, 0.02, 0.03),                  -- full hp, low hp, armor penetration
        b8(1), b8(3), bdouble(0.04)                 -- elemental pierce
    })
end

local function misc()
    return table.concat({
        b8(0xDA), b8(15), b8(0),
        doubles(0.22, 0.05, 0.01, 0.03, 0, 0.13), -- momentum, 6 values
        doubles(0.07, 0.05, 0.01, 0.02, 0.01),    -- transcendence, 5 values
        doubles(0.36, 0.1, 0.01, 0.25),           -- amplification, 4 values
        b8(5), b8(7),
        b8(1), b16(36723), b8(0), b8(0), b32(600),
        b8(0),
        b8(1), b16(105), b8(2), bdouble(0.08),
        b8(0), b8(0)
    })
end

local function feed(bytes)
    local got = { offence = {}, defence = {}, misc = {} }
    local handlers = {
        onCyclopediaCharacterOffenceStats = function(data) table.insert(got.offence, data) end,
        onCyclopediaCharacterDefenceStats = function(data) table.insert(got.defence, data) end,
        onCyclopediaCharacterMiscStats = function(data) table.insert(got.misc, data) end
    }
    connect(g_game, handlers)
    local ok, err = pcall(function() ProtocolGame.create():parseTestBuffer(bytes) end)
    disconnect(g_game, handlers)
    assert(ok, err)
    return got
end

-- every packet is followed by a Defence one: a byte too many or too few in the first reader spoils the second
local function sentinel(got, index)
    local data = got.defence[index]
    assert(data, 'the packet after it was not read')
    eq(data.armor, 777, 'armor of the next packet')
    eq(#data.resistances, 1, 'resistances of the next packet')
    near(data.resistances[1].value, -0.05, 'resistance of the next packet')
end

local function run(done)
    g_game.setClientVersion(g_game.getFixedClientVersion())
    g_game.setProtocolVersion(1540)
    local tail = defence(777, { { 6, -0.05 } })

    test('defence: size of the official layout', function()
        eq(#defence(45, {}), 85, 'without resistances')
        eq(#defence(45, { { 1, 0.08 }, { 6, -0.05 } }), 85 + 14, 'with two resistances')
    end)

    test('defence: every field', function()
        local got = feed(defence(45, { { 1, 0.08 }, { 6, -0.05 } }) .. tail)
        local data = got.defence[1]
        assert(data, 'no onCyclopediaCharacterDefenceStats')
        near(data.dodgeTotal, 0.065, 'dodgeTotal')
        near(data.dodgeReward, 0.03, 'dodge from Reward of the Month')
        near(data.dodgeBase, 0.02, 'dodgeBase')
        near(data.dodgeBonus, 0.005, 'dodgeBonus')
        near(data.dodgeWheel, 0.01, 'dodgeWheel')
        eq(data.magicShieldCapacity, 300, 'magicShieldCapacity')
        eq(data.magicShieldCapacityFlat, 200, 'magicShieldCapacityFlat')
        near(data.magicShieldCapacityPercent, 0.5, 'magicShieldCapacityPercent')
        eq(data.reflectPhysical, 12, 'reflectPhysical')
        eq(data.armor, 45, 'armor')
        eq(data.defense, 38, 'defense')
        eq(data.defenseEquipment, 30, 'defenseEquipment')
        eq(data.defenseSkillType, 6, 'defenseSkillType')
        eq(data.shieldingSkill, 110, 'shieldingSkill')
        eq(data.defenseWheel, 4, 'defenseWheel')
        near(data.mitigation, 0.1234, 'mitigation')
        near(data.mitigationBase, 0, 'mitigationBase')
        near(data.mitigationEquipment, 0.003, 'mitigationEquipment')
        near(data.mitigationShield, 0.0456, 'mitigationShield')
        near(data.mitigationWheel, 0.02, 'mitigationWheel')
        eq(#data.resistances, 2, 'resistances')
        eq(data.resistances[1].element, 1, 'first element')
        near(data.resistances[1].value, 0.08, 'first value')
        eq(data.resistances[2].element, 6, 'second element')
        near(data.resistances[2].value, -0.05, 'negative value')
        sentinel(got, 2)
    end)

    test('defence: no resistance', function()
        local got = feed(defence(45, {}) .. tail)
        eq(#got.defence[1].resistances, 0, 'resistances')
        sentinel(got, 2)
    end)

    test('offence: every group and the packet after it', function()
        local got = feed(offence() .. tail)
        local data = got.offence[1]
        assert(data, 'no onCyclopediaCharacterOffenceStats')
        near(data.critChanceTotal, 0.15, 'critChanceTotal')
        near(data.critChanceConcoction, 0, 'critChanceConcoction')
        near(data.critDamageTotal, 0.6, 'critDamageTotal')
        near(data.lifeLeechTotal, 0.08, 'lifeLeechTotal')
        near(data.manaLeechTotal, 0.04, 'manaLeechTotal')
        near(data.onslaught, 0.11, 'onslaught')
        near(data.onslaughtReward, 0.04, 'onslaught from Reward of the Month')
        near(data.onslaughtBase, 0.05, 'onslaughtBase')
        near(data.onslaughtBonus, 0.02, 'onslaughtBonus')
        near(data.cleavePercent, 0.25, 'cleavePercent')
        eq(#data.perfectShotDamage, 7, 'perfect shot ranges')
        eq(data.perfectShotDamage[7], 7, 'perfect shot at 7')
        eq(data.flatDamage, 40, 'flatDamage')
        eq(data.weaponAttack, 321, 'weaponAttack')
        eq(data.weaponSkillType, 8, 'weaponSkillType')
        eq(data.weaponSkillLevel, 120, 'weaponSkillLevel')
        near(data.weaponElementDamage, 0.1, 'weaponElementDamage')
        eq(data.weaponElementType, 1, 'weaponElementType')
        near(data.weaponAccuracy[1].chance, 0.9, 'accuracy')
        near(data.damagePowerfulFoes, 0.05, 'damagePowerfulFoes')
        eq(data.damageSpecificTargets[1].name, 'Dragons', 'bestiary name')
        near(data.damageElements[1].value, 0.03, 'element critical chance')
        eq(data.manaGainKill, 14, 'manaGainKill')
        near(data.extraDamageSkills[1].valueB, 12, 'auto attack skill value')
        near(data.armorPenetration, 0.03, 'armorPenetration')
        near(data.elementalPierce[1].value, 0.04, 'elemental pierce')
        sentinel(got, 1)
    end)

    test('misc: every group and the packet after it', function()
        local got = feed(misc() .. tail)
        local data = got.misc[1]
        assert(data, 'no onCyclopediaCharacterMiscStats')
        near(data.momentumTotal, 0.22, 'momentumTotal')
        near(data.momentumReward, 0.13, 'momentum from Reward of the Month')
        near(data.momentumBase, 0.05, 'momentumBase')
        near(data.momentumBonus, 0.01, 'momentumBonus')
        near(data.momentumWheel, 0.03, 'momentumWheel')
        near(data.dodgeTotal, 0.07, 'transcendence total')
        near(data.dodgeReward, 0.01, 'transcendence from Reward of the Month')
        near(data.dodgeBase, 0.05, 'transcendence base')
        near(data.dodgeBonus, 0.01, 'transcendence bonus')
        near(data.damageReflectionTotal, 0.36, 'amplification total')
        near(data.damageReflectionReward, 0.25, 'amplification from Reward of the Month')
        near(data.damageReflectionBase, 0.1, 'amplification base')
        near(data.damageReflectionBonus, 0.01, 'amplification bonus')
        sentinel(got, 1)
    end)

    done()
end

function init()
    scheduleEvent(function()
        local ok, err = pcall(run, function()
            g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
            scheduleEvent(function() g_app.exit() end, 300)
        end)
        if not ok then
            failed = failed + 1
            g_logger.info('LUATEST FAIL setup ' .. tostring(err))
            g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
            scheduleEvent(function() g_app.exit() end, 300)
        end
    end, 3000)
end
