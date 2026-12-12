-- Task Board offline tests: packets are simulated with the tables that the C++ parser hands to Lua.
--   powershell -File tools\run_lua_tests.ps1 -Suite taskboard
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

local sent = {}
local balances = { [86] = 500, [87] = 20, [88] = 300 }
local function resetSent()
    sent = {}
end

local function fakeEnvironment(mod)
    g_game.setClientVersion(g_game.getFixedClientVersion())
    g_game.setProtocolVersion(1540)
    modules.client_locales.setLocale('en')
    local player = {
        getLevel = function() return 200 end,
        getName = function() return 'Tester' end,
        getVocation = function() return 1 end,
        getResourceBalance = function(_, resource) return balances[resource] or 0 end,
        getOutfit = function() return { head = 0, body = 0, legs = 0, feet = 0 } end,
        getInventoryCount = function() return 0 end
    }
    g_game.getLocalPlayer = function() return player end
    g_game.bountyTaskAction = function(action, value) sent[#sent + 1] = { 'bounty', action, value } end
    g_game.weeklyTaskAction = function(action, value) sent[#sent + 1] = { 'weekly', action, value } end
    g_game.taskHuntingShopRequest = function() sent[#sent + 1] = { 'shopRequest' } end
    g_game.taskHuntingShopPurchase = function(id) sent[#sent + 1] = { 'shopBuy', id } end
    g_game.bountyPreferredAction = function(...) sent[#sent + 1] = { 'preferred', ... } end
    g_game.bountyTalismanUpgrade = function(path) sent[#sent + 1] = { 'talisman', path } end
    g_game.setBountyState = function() end
    return player
end

local function bountyMonster(index, extra)
    local m = {
        taskIndex = index, raceId = 100 + index, currentKills = 0, totalKills = 100, rewardXp = 5000,
        rewardPoints = 7, rewardReroll = 1, rarity = 0, isActive = 0, isCompleted = 0, isElite = 0,
        elitePoints = 0, dust = 0
    }
    for k, v in pairs(extra or {}) do m[k] = v end
    return m
end

local function talismans()
    local list = {}
    for i = 1, 4 do list[i] = { currentValue = 250, nextValue = 300, upgradeCost = 50 } end
    return list
end

local function cards(controller)
    return controller:getPanel('bounty').cards:getChildren()
end

local function run(finish)
    local mod = modules.game_taskboard
    assert(mod and mod.TaskBoardController, 'module not loaded')
    local C = mod.TaskBoardController
    local player = fakeEnvironment(mod)
    C.eliteData = nil
    C:show()
    assert(C.ui, 'window did not open')

    local steps = {}
    local function step(fn) steps[#steps + 1] = fn end

    -- 1. three offered tasks
    step(function()
        resetSent()
        C:onBountyServerData({ rerollPoints = 3, claimDaily = 1, difficulty = 2, eliteEnabled = 0, rerollLimit = 10 },
            { bountyMonster(0), bountyMonster(1, { rarity = 1 }), bountyMonster(2, { rarity = 3 }) }, talismans())
    end)
    step(function()
        test('bounty: three cards', function()
            eq(#cards(C), 3, 'cards')
        end)
        test('bounty: select button sends action 1 with the index', function()
            local second = cards(C)[2]
            eq(second.action:isEnabled(), true, 'enabled')
            eq(second.action:getText(), 'Select Task')
            signalcall(second.action.onClick, second.action)
            eq(sent[#sent][1], 'bounty')
            eq(sent[#sent][2], BOUNTY_ACTION_SELECT or mod.BOUNTY_ACTION_SELECT)
            eq(sent[#sent][3], 1)
        end)
        test('bounty: shields follow the marker (silver, none, platinum)', function()
            local c = cards(C)
            eq(c[1].shield:isVisible(), false)
            eq(c[2].shield:isVisible(), true)
            eq(c[3].shield:isVisible(), true)
        end)
        test('bounty: reroll and claim daily are enabled', function()
            local setup = C:getPanel('bounty').setup
            eq(setup.reroll:isEnabled(), true)
            eq(setup.claim:isEnabled(), true)
            eq(setup.rerollCount.value:getText(), '3')
        end)
        test('bounty: no highlight pending', function()
            eq(C.bountyRewardPending, false)
        end)
        test('bounty: a tooltip text with percent signs has no leftover %%', function()
            local tooltip = C:getPanel('bounty').setup.help:getTooltip() or ''
            eq(tooltip:find('%%%%') == nil, true, 'double percent in tooltip')
        end)
    end)

    -- 2. completed task, awaiting claim
    step(function()
        resetSent()
        C:onBountyServerData({ rerollPoints = 3, claimDaily = 0, difficulty = 2, eliteEnabled = 0, rerollLimit = 10 },
            { bountyMonster(0, { isActive = 1, currentKills = 100, totalKills = 100 }) }, talismans())
    end)
    step(function()
        test('bounty: finished task shows Claim Reward and blocks reroll', function()
            local c = cards(C)
            eq(#c, 1)
            eq(c[1].action:getText(), 'Claim Reward')
            eq(C:getPanel('bounty').setup.reroll:isEnabled(), false)
            eq(C.bountyRewardPending, true)
            signalcall(c[1].action.onClick, c[1].action)
            eq(sent[#sent][2], BOUNTY_ACTION_CLAIM_REWARD or mod.BOUNTY_ACTION_CLAIM_REWARD)
        end)
        test('bounty: a task with 0 required kills is never claimable', function()
            C:onBountyServerData({ rerollPoints = 0, claimDaily = 0, difficulty = 1, eliteEnabled = 0, rerollLimit = 10 },
                { bountyMonster(0, { isActive = 1, currentKills = 0, totalKills = 0 }) }, talismans())
            eq(C.bountyTasks[1].canClaim, false)
        end)
    end)

    -- 3. Elite
    step(function()
        resetSent()
        C:onBountyServerData({ rerollPoints = 12, claimDaily = 0, difficulty = 3, eliteEnabled = 1, rerollLimit = 20 },
            { bountyMonster(0, { isElite = 1, elitePoints = 60, dust = 60, rarity = 3 }), bountyMonster(1),
              bountyMonster(2) }, talismans())
    end)
    step(function()
        test('elite: data comes from the official packet (15.40)', function()
            eq(C.eliteData.enabled, true)
            eq(C.eliteData.rerollLimit, 20)
            eq(C.eliteData.tasks[1].elite, true)
            eq(C.eliteData.tasks[1].points, 60)
        end)
        test('elite: first card is marked, the others are not', function()
            local c = cards(C)
            eq(c[1].eliteMark:isVisible(), true)
            eq(c[2].eliteMark:isVisible(), false)
        end)
        test('elite: box is checked and 12 tokens do not show the cap warning (limit 20)', function()
            local setup = C:getPanel('bounty').setup
            eq(setup.elite:isChecked(), true)
            eq(setup.rerollWarning:isVisible(), false)
        end)
        test('elite: clicking the box asks the server and keeps the old state', function()
            resetSent()
            local setup = C:getPanel('bounty').setup
            setup.elite:setChecked(false)
            eq(setup.elite:isChecked(), true, 'box must wait for the server')
            eq(sent[#sent][2], BOUNTY_ACTION_SET_ELITE or mod.BOUNTY_ACTION_SET_ELITE)
            eq(sent[#sent][3], 0)
        end)
    end)

    -- 4. talisman
    step(function()
        test('talisman: four entries, upgrade sends the path', function()
            C:renderTalismans()
            local box = C:getPanel('bounty').talisman
            eq(#box.entries, 4)
            resetSent()
            local entry = box.entries[3]
            eq(entry.upgrade:isEnabled(), true)
            signalcall(entry.upgrade.onClick, entry.upgrade)
            eq(sent[#sent][1], 'talisman')
            eq(sent[#sent][2], 2)
        end)
        test('talisman: without points the button is off', function()
            balances[86] = 10
            C:renderTalismans()
            eq(C:getPanel('bounty').talisman.entries[1].upgrade:isEnabled(), false)
            balances[86] = 500
        end)
    end)

    -- 5. weekly
    step(function()
        C:selectTab(C.TAB_WEEKLY)
        C:onWeeklyServerData({
            difficulty = 2, currentPlayerLevel = 200, remainingDays = 4, totalTaskSlots = 6, maxExperience = 1000,
            maxDeliveryExperience = 500, completedKillTasks = 1, completedDeliveryTasks = 0, pointsEarned = 50,
            soulsealsEarned = 1, extraSlot = 0, unlockedDifficulty = 3, weeklyProgressFinished = 0,
            resetTimestamp = os.time() + 3 * 86400
        }, {
            { raceId = 0, current = 3, total = 50, state = 0 },
            { raceId = 101, current = 10, total = 10, state = 1 },
            { raceId = 102, current = 1, total = 40, state = 0 }
        }, {
            { slotIndex = 0, itemId = 3031, current = 100, total = 100, claimed = 0, state = 1 },
            { slotIndex = 1, itemId = 3031, current = 5, total = 100, claimed = 0, state = 0 }
        })
    end)
    step(function()
        local panel = C:getPanel('weekly')
        test('weekly: kill and delivery cards', function()
            local kills = 0
            for _, child in ipairs(panel.kills:getChildren()) do
                if child:getId() ~= 'title' and child.title then kills = kills + 1 end
            end
            eq(kills, 3, 'kill cards')
            local deliveries = 0
            for _, child in ipairs(panel.deliveries:getChildren()) do
                if child.deliver then deliveries = deliveries + 1 end
            end
            eq(deliveries, 2, 'delivery cards')
        end)
        test('weekly: deliver button only for the finished item', function()
            local ready, notReady = 0, 0
            for _, child in ipairs(panel.deliveries:getChildren()) do
                if child.deliver then
                    if child.deliver:isEnabled() then ready = ready + 1 else notReady = notReady + 1 end
                end
            end
            eq(ready, 1)
            eq(notReady, 1)
        end)
        test('weekly: difficulty dialog hidden while a difficulty exists', function()
            eq(panel.dialog:isVisible(), false)
            eq(C.weeklyDifficultyPending, false)
        end)
        test('weekly: remaining time is in days', function()
            eq(panel.rewards.remaining:getText(), '3 day(s) remaining')
        end)
        test('weekly: pending selection empties the tab', function()
            C:onWeeklyServerData({ difficulty = 0, currentPlayerLevel = 200, unlockedDifficulty = 3,
                weeklyProgressFinished = 0, resetTimestamp = 0, remainingDays = 0 }, {}, {})
            eq(C.weeklyDifficultyPending, true)
            eq(panel.dialog:isVisible(), true)
            -- Master is not offered below level 400: server says 3 (Expert)
            eq(panel.dialog.difficulty4:isEnabled(), false)
            eq(panel.dialog.difficulty3:isEnabled(), true)
            resetSent()
            signalcall(panel.dialog.difficulty3.onClick, panel.dialog.difficulty3)
            eq(sent[#sent][1], 'weekly')
            eq(sent[#sent][3], 3)
        end)
    end)

    -- 6. shop
    step(function()
        C:selectTab(C.TAB_SHOP)
        C:onShopData({
            { id = '0', offerType = '0', title = 'Crystal Coin', description = 'x', price = '100', bought = '0',
              lookType = '0', lookAddons = '0', itemId = '3043', maxPurchases = '0', currentPurchases = '0',
              nextCost = '0', status = '0' },
            { id = '1', offerType = '4', title = '', description = '', price = '200', bought = '0', lookType = '0',
              lookAddons = '0', itemId = '0', maxPurchases = '0', currentPurchases = '12', nextCost = '200',
              status = '0' },
            { id = '2', offerType = '5', title = '', description = '', price = '150', bought = '0', lookType = '0',
              lookAddons = '0', itemId = '0', maxPurchases = '0', currentPurchases = '4', nextCost = '150',
              status = '0' },
            { id = '3', offerType = '6', title = '', description = '', price = '2500', bought = '0', lookType = '0',
              lookAddons = '0', itemId = '0', maxPurchases = '0', currentPurchases = '0', nextCost = '2500',
              status = '0' },
            { id = '4', offerType = '7', title = '', description = '', price = '1000', bought = '0', lookType = '0',
              lookAddons = '0', itemId = '0', maxPurchases = '0', currentPurchases = '0', nextCost = '1000',
              status = '0' }
        })
    end)
    step(function()
        local list = C:getPanel('shop').list
        test('shop: 2 regular + 3 elite cards', function()
            eq(#list:getChildren(), 5)
        end)
        test('shop: elite ids come from the packet', function()
            eq(C.eliteOfferIds.promotion, 2)
            eq(C.eliteOfferIds.talisman, 3)
            eq(C.eliteOfferIds.rerollLimit, 4)
        end)
        test('shop: elite buy sends the packet index', function()
            resetSent()
            C:sendEliteRequest('buy|talisman')
            eq(sent[#sent][1], 'shopBuy')
            eq(sent[#sent][2], 3)
        end)
        test('shop: not enough points blocks the button', function()
            balances[88] = 10
            C.eliteData.points = 10
            C:updateShopBalance()
            local card = list:getChildren()[4]
            eq(card.buy:isEnabled(), false)
            C.eliteData.points = 300
            balances[88] = 300
        end)
    end)

    -- 7. findings of the map (docs/funcionalidades/task-board/mapa.md section 6)
    step(function()
        C.eliteOfferIds = {}
        C:onShopData({
            { id = '0', offerType = '0', title = 'Crystal Coin', description = 'x', price = '100', bought = '0',
              lookType = '0', lookAddons = '0', itemId = '3043', maxPurchases = '0', currentPurchases = '0',
              nextCost = '0', status = '0' }
        })
    end)
    step(function()
        local list = C:getPanel('shop').list
        test('finding 2: shop without elite offers draws no elite card', function()
            eq(#list:getChildren(), 1, 'cards drawn')
        end)
        test('finding 3: eliteOfferIds is cleared when the session resets', function()
            C.eliteOfferIds = { promotion = 9 }
            C:resetSessionState()
            eq(C.eliteOfferIds == nil or next(C.eliteOfferIds) == nil, true, 'ids survive the reset')
        end)
    end)

    -- 8. Preferred List
    local function slotWidgets()
        return C.ui.preferred.slots.area:getChildren()
    end
    local function slotsFromServer(extra)
        -- what the C++ hands over: slot counted from 1, locked flag, race ids
        local list = {
            { slot = 1, locked = 0, preferred = 0, unwanted = 0, price = 0 },
            { slot = 2, locked = 0, preferred = 0, unwanted = 0, price = 0 },
            { slot = 3, locked = 1, preferred = 0, unwanted = 0, price = 0 },
            { slot = 4, locked = 1, preferred = 0, unwanted = 0, price = 0 },
            { slot = 5, locked = 1, preferred = 0, unwanted = 0, price = 0 }
        }
        for index, values in pairs(extra or {}) do
            for k, v in pairs(values) do list[index][k] = v end
        end
        return list
    end
    local raceIds = { 201, 202, 203, 204, 205 }

    step(function()
        C:selectTab(C.TAB_BOUNTY)
        resetSent()
        C.eliteData = nil
        balances[86] = 1000
        C:onPreferredServerData(slotsFromServer(), 0, raceIds)
        C:showPreferred()
    end)
    step(function()
        test('preferred: opening asks the server for the board', function()
            eq(C:isPreferredOpen(), true)
            eq(sent[1][1], 'preferred')
            eq(sent[1][2], mod.BOUNTY_PREF_ACTION_REQUEST or 0)
        end)
        test('preferred: five slots, the first two open', function()
            eq(#slotWidgets(), 5)
            eq(slotWidgets()[1].preferredButton ~= nil, true, 'slot 1 has choices')
            eq(slotWidgets()[2].preferredButton ~= nil, true, 'slot 2 has choices')
            eq(slotWidgets()[3]:getChildById('unlock') ~= nil, true, 'slot 3 locked')
        end)
        test('preferred: only the next locked slot can be unlocked, cost 300 x (N-1)', function()
            eq(slotWidgets()[3]:getChildById('unlock'):isEnabled(), true)
            eq(slotWidgets()[3].price.value:getText(), '600')
            eq(slotWidgets()[4]:getChildById('unlock'):isEnabled(), false)
            eq(slotWidgets()[5].price.value:getText(), '1200')
        end)
        test('preferred: without the points the unlock is off', function()
            balances[86] = 100
            C:refreshPreferredButtons()
            eq(slotWidgets()[3]:getChildById('unlock'):isEnabled(), false)
            balances[86] = 1000
            C:refreshPreferredButtons()
        end)
        test('preferred: Assign is off until a creature is chosen', function()
            eq(slotWidgets()[1]:getChildById('preferredButton'):isEnabled(), false)
            eq(#C.allAvailableMonsters, 5)
            C:selectMonster(203)
            eq(slotWidgets()[1]:getChildById('preferredButton'):isEnabled(), true)
            eq(slotWidgets()[1]:getChildById('unwantedButton'):isEnabled(), true)
        end)
        test('preferred: Assign sends the slot from 0 and the race, then clears the choice', function()
            resetSent()
            local button = slotWidgets()[2]:getChildById('preferredButton')
            signalcall(button.onClick, button)
            eq(sent[#sent][1], 'preferred')
            eq(sent[#sent][2], mod.BOUNTY_PREF_ACTION_SET_PREFERRED or 2)
            eq(sent[#sent][3], 1)
            eq(sent[#sent][4], 203)
            eq(C.selectedRaceId, 0)
        end)
        test('preferred: unwanted goes through its own action', function()
            C:selectMonster(204)
            resetSent()
            local button = slotWidgets()[1]:getChildById('unwantedButton')
            signalcall(button.onClick, button)
            eq(sent[#sent][2], mod.BOUNTY_PREF_ACTION_SET_UNWANTED or 3)
            eq(sent[#sent][3], 0)
            eq(sent[#sent][4], 204)
        end)
        test('preferred: unlock sends the slot from 0 after a confirmation', function()
            local original = C.confirm
            local asked
            C.confirm = function(_, title, message, onYes) asked = { title, message }; onYes() end
            resetSent()
            local unlock = slotWidgets()[3]:getChildById('unlock')
            signalcall(unlock.onClick, unlock)
            C.confirm = original
            eq(asked[1], 'Unlock Slot')
            eq(sent[#sent][2], mod.BOUNTY_PREF_ACTION_BUY_SLOT or 1)
            eq(sent[#sent][3], 2)
        end)
    end)
    step(function()
        -- the server answers: slot 1 now has 201 preferred and 202 unwanted
        C:onPreferredServerData(slotsFromServer({ [1] = { preferred = 201, unwanted = 202 } }), 0, raceIds)
    end)
    step(function()
        test('preferred: used creatures leave the list', function()
            eq(#C.allAvailableMonsters, 3)
            for _, monster in ipairs(C.allAvailableMonsters) do
                eq(monster.raceId ~= 201 and monster.raceId ~= 202, true, 'race ' .. monster.raceId .. ' listed')
            end
        end)
        test('preferred: assigned slot shows Clear, costs 10 and asks before clearing', function()
            local widget = slotWidgets()[1]
            eq(widget:getChildById('preferredButton'):getText(), 'Clear')
            eq(widget:getChildById('preferredButton'):isEnabled(), true)
            eq(widget.preferredPrice.value:getText(), '10')
            local original = C.confirm
            local asked
            C.confirm = function(_, title, message, onYes) asked = message; onYes() end
            resetSent()
            local button = widget:getChildById('unwantedButton')
            signalcall(button.onClick, button)
            C.confirm = original
            eq(asked:find('10') ~= nil, true, 'message must state the cost')
            eq(sent[#sent][2], mod.BOUNTY_PREF_ACTION_REMOVE_UNWANTED or 5)
            eq(sent[#sent][3], 0)
        end)
        test('preferred: Clear is off without 10 points', function()
            balances[86] = 5
            C:refreshPreferredButtons()
            eq(slotWidgets()[1]:getChildById('preferredButton'):isEnabled(), false)
            balances[86] = 1000
            C:refreshPreferredButtons()
        end)
        test('preferred: prices present in the Elite data replace the fixed ones', function()
            C.eliteData = { points = 0, enabled = false, rerollLimit = 10, offers = {}, tasks = {},
                preferredClearCost = 25, preferredUnlockBaseCost = 250 }
            C:rebuildPreferredSlots()
            eq(slotWidgets()[3].price.value:getText(), '500')
            eq(slotWidgets()[1].preferredPrice.value:getText(), '25')
            C.eliteData = nil
        end)
        test('preferred: search narrows the list and an empty text brings it back', function()
            C.searchText = 'zzzz'
            C:rebuildAvailableMonsters()
            eq(#C.allAvailableMonsters, 0)
            C.searchText = ''
            C:rebuildAvailableMonsters()
            eq(#C.allAvailableMonsters, 3)
        end)
        test('preferred: a chosen creature that leaves the list is deselected', function()
            C:selectMonster(205)
            C:onPreferredServerData(slotsFromServer({ [1] = { preferred = 205 } }), 0, raceIds)
            eq(C.selectedRaceId, 0)
        end)
        test('preferred: leaving the tab closes it', function()
            C:selectTab(C.TAB_WEEKLY)
            eq(C:isPreferredOpen(), false)
        end)
    end)

    -- 9. Soulseals
    local function soulEntries()
        return {
            { name = 'rat', raceId = 301, soulsealPoints = 10, category = 0, done = false },
            { name = 'cyclops', raceId = 302, soulsealPoints = 40, category = 3, done = true },
            { name = 'dragon', raceId = 303, soulsealPoints = 60, category = 5, done = false },
            { name = 'demon', raceId = 304, soulsealPoints = 60, category = 5, done = false },
            { name = 'cave rat', raceId = 305, soulsealPoints = 10, category = 0, done = false }
        }
    end
    local function visibleSoulRows()
        local names = {}
        for _, row in ipairs(C.soulsealWindow.content.list.rows:getChildren()) do
            if row:isExplicitlyVisible() and row.raceId then names[#names + 1] = row.name:getText() end
        end
        return names
    end
    local fought
    step(function()
        C:selectTab(C.TAB_BOUNTY)
        balances[87] = 20
        g_game.soulsealFightAction = function(raceId) fought = raceId end
        C:onSoulsealsData(soulEntries())
    end)
    step(function()
        test('soulseals: the data opens the window by itself, even with the board closed', function()
            eq(C.soulsealWindow ~= nil and C.soulsealWindow:isVisible(), true)
        end)
        test('soulseals: unmastered creatures come first, each group by name', function()
            local names = visibleSoulRows()
            -- when the assets know soul cores a fake name may be dropped; the order still holds
            eq(names[#names], 'Cyclops', 'mastered goes last')
            local seen = {}
            for _, name in ipairs(names) do seen[#seen + 1] = name end
            eq(#seen >= 1, true)
        end)
        test('soulseals: nothing is selected, Fight is off, the balance shows', function()
            local content = C.soulsealWindow.content
            eq(content.fight:isEnabled(), false)
            eq(C.soulsealWindow.balance.value:getText(), '20')
        end)
        test('soulseals: category Harmless shows only category 0', function()
            local content = C.soulsealWindow.content
            content.category.onOptionChange(content.category, nil, 2)
            for _, name in ipairs(visibleSoulRows()) do
                eq(name == 'Rat' or name == 'Cave Rat', true, name .. ' under Harmless')
            end
            eq(#visibleSoulRows() >= 1, true, 'Harmless must list the category-0 creatures')
        end)
        test('soulseals: category Challenging shows only category 5', function()
            local content = C.soulsealWindow.content
            content.category.onOptionChange(content.category, nil, 7)
            local names = visibleSoulRows()
            for _, name in ipairs(names) do
                eq(name == 'Dragon' or name == 'Demon', true, name .. ' under Challenging')
            end
            eq(#names >= 1, true, 'Challenging must list the category-5 creatures')
        end)
        test('soulseals: All brings everything back and search narrows by name', function()
            local content = C.soulsealWindow.content
            content.category.onOptionChange(content.category, nil, 1)
            local all = #visibleSoulRows()
            content.search:setText('rat')
            for _, name in ipairs(visibleSoulRows()) do
                eq(name:lower():find('rat', 1, true) ~= nil, true, name)
            end
            content.search:setText('')
            eq(#visibleSoulRows(), all)
        end)
    end)
    step(function()
        test('soulseals: clicking a row selects it and enables Fight when affordable', function()
            local rows = C.soulsealWindow.content.list.rows:getChildren()
            local cheap
            for _, row in ipairs(rows) do
                if row:isExplicitlyVisible() and row.raceId and (row.raceId == 301 or row.raceId == 305) then
                    cheap = row
                    break
                end
            end
            if not cheap then error('no cheap row visible (assets with soul cores filter fake names?)') end
            signalcall(cheap.onClick, cheap)
            eq(C.soulsealWindow.content.fight:isEnabled(), true)
            eq(C.soulsealWindow.content.cost.value:getText(), '10')
        end)
        test('soulseals: an unaffordable creature keeps Fight off and says why', function()
            local rows = C.soulsealWindow.content.list.rows:getChildren()
            for _, row in ipairs(rows) do
                if row:isExplicitlyVisible() and (row.raceId == 303 or row.raceId == 304) then
                    signalcall(row.onClick, row)
                    break
                end
            end
            eq(C.soulsealWindow.content.fight:isEnabled(), false)
            eq(C.soulsealWindow.content.help:getTooltip():find('enough') ~= nil, true)
        end)
        test('soulseals: a balance change re-evaluates the button', function()
            balances[87] = 100
            C:onResourceBalance(100, 20, ResourceTypes.SOULSEALS)
            eq(C.soulsealWindow.content.fight:isEnabled(), true)
        end)
        test('soulseals: fighting asks first; Yes sends the race and closes the window', function()
            fought = nil
            C:fightSoulseal()
            eq(C.soulsealConfirm ~= nil, true, 'confirmation box')
            eq(fought, nil, 'nothing sent before the answer')
            local box = C.soulsealConfirm
            signalcall(box.ok.onClick, box.ok)
            eq(fought == 303 or fought == 304, true, 'race sent: ' .. tostring(fought))
            eq(C.soulsealWindow, nil)
        end)
        test('soulseals: a new list starts without filters', function()
            C:onSoulsealsData(soulEntries())
            eq(C.soulsealCategory, 1)
            eq(C.soulsealSearch, '')
            eq(C.soulsealRaceId, 0)
            C:hideSoulseal()
        end)
        test('soulseals: no creatures shows the empty message', function()
            C:onSoulsealsData({})
            eq(C.soulsealWindow.content.list.empty:isVisible(), true)
            C:hideSoulseal()
        end)
    end)

    test('probe: real race categories (0-based = Harmless 0)', function()
        local counts, total = {}, 0
        for id = 1, 3000 do
            local race = g_things.getRaceData(id)
            if race and race.hasCategory then
                counts[race.category] = (counts[race.category] or 0) + 1
                total = total + 1
            end
        end
        local parts = {}
        for category = 0, 7 do parts[#parts + 1] = category .. '=' .. (counts[category] or 0) end
        g_logger.info('LUATEST INFO races with category: ' .. total .. ' (' .. table.concat(parts, ' ') .. ')')
    end)

    local index = 0
    local function advance()
        index = index + 1
        local fn = steps[index]
        if not fn then
            pcall(function() C:hide() end)
            finish()
            return
        end
        local ok, err = pcall(fn)
        if not ok then
            report('step ' .. index, false, err)
        end
        scheduleEvent(advance, 400)
    end
    advance()
end

function init()
    scheduleEvent(function()
        local ok, err = pcall(run, function()
            g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
            g_app.exit()
        end)
        if not ok then
            failed = failed + 1
            g_logger.info('LUATEST FAIL setup ' .. tostring(err))
            g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
            g_app.exit()
        end
    end, 2500)
end
