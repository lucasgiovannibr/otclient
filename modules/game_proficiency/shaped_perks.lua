-- Shaped perks (15.40): the server sends only an effect id X (1..323) and a rank (0..10) for a perk that was
-- modified. The meaning of X was read from the official 15.40 client (FUN_140f19a60) and is described in
-- docs/funcionalidades/proficiencia/reshape.md. Values at rank 0 and rank 10 come from the TibiaWiki page "Perk Shaping
-- Options" (11/07/2026); ranks in between are ASSUMED(15.40) to be linear.

ShapedPerks = {}

ShapedPerks.MAX_RANK = 10
ShapedPerks.MAX_SHAPED = 2          -- perks that can be modified per weapon
ShapedPerks.SHAPE_COST = {250, 1000}  -- first and second modification, in dust
ShapedPerks.RESHAPE_COST = 250
ShapedPerks.ORB_ITEM_ID = 53695      -- item "lunar ascension orb" (appearances.dat); the server takes it from the inventory
ShapedPerks.MAXIMISE_ORBS = 1        -- Lunar Ascension Orbs (seen in the official client video)
-- cost of reaching rank N with Refine (index = new rank)
ShapedPerks.REFINE_COST = {125, 200, 275, 350, 425, 500, 575, 650, 725, 800}

-- Spell Augment: X = 1 + 50 * vocation + 10 * type + spell (spell 0..5)
local AUGMENT_TYPES = {
    {type = AUGMENT_CRITICAL_CHANCE, first = 0.01, last = 0.03},
    {type = AUGMENT_CRITICAL_DAMAGE, first = 0.05, last = 0.20},
    {type = AUGMENT_BASE_BASE,       first = 0.01, last = 0.03},
    {type = AUGMENT_MANA_LEECH,      first = 0.01, last = 0.06},
    {type = AUGMENT_LIFE_LEECH,      first = 0.01, last = 0.12},
}

-- official spell ids (spells.json of client.exe 15.40); the list itself comes from the shaped perk data
local AUGMENT_SPELLS = {
    {80, 105, 106, 59, 316, 261},      -- Knight
    {124, 302, 303, 258, 57, 122},     -- Paladin
    {13, 24, 240, 260, 310, 23},       -- Sorcerer
    {43, 120, 263, 262, 317, 318},     -- Druid
    {289, 288, 294, 287, 301, 290},    -- Monk
}

local BESTIARY_NAMES = {
    "Amphibic", "Aquatic", "Bird", "Construct", "Demon", "Dragon", "Elemental", "Fey", "Giant", "Human",
    "Humanoid", "Lycanthrope", "Magical", "Mammal", "Plant", "Reptile", "Slime", "Undead", "Vermin",
    "Extra Dimensional", "Inkborn"
}

-- Greater Flurry of Blows has a higher rank 10 base damage
local SPECIAL_LAST = {[289] = {[AUGMENT_BASE_BASE] = 0.05}}

-- general perks: first = value at rank 0, last = value at rank 10
local GENERAL = {
    [281] = {Type = PERK_RUNE_CRITICAL_CHANCE,   first = 0.005, last = 0.015},
    [282] = {Type = PERK_MELEE_CRITICAL_CHANCE,  first = 0.005, last = 0.025},
    [283] = {Type = PERK_RUNE_CRITICAL_DAMAGE,   first = 0.02,  last = 0.15},
    [284] = {Type = PERK_MELEE_CRITICAL_DAMAGE,  first = 0.03,  last = 0.20},
    [285] = {Type = PERK_LIFE_ON_HIT,            first = 2,     last = 12},
    [286] = {Type = PERK_MANA_ON_KILL,           first = 4,     last = 24},
    [287] = {Type = PERK_LIFE_ON_KILL,           first = 10,    last = 50},
    [291] = {Type = PERK_HIGHEST_SKILL_AUTO_ATTACK, first = 0.02, last = 0.10},
    [292] = {Type = PERK_SPELL_SKILL_FLAT_DAMAGE,   first = 0.01, last = 0.08, highest = "spellDamage"},
    [293] = {Type = PERK_HEALING_SKILL_FLAT_DAMAGE, first = 0.02, last = 0.10, highest = "spellHealing"},
    [321] = {Type = PERK_DAMAGE_VS_FULL_HP,      first = 0.02,  last = 0.10},
    [322] = {Type = PERK_DAMAGE_VS_LOW_HP,       first = 0.005, last = 0.025},
    [323] = {Type = PERK_ARMOR_PENETRATION,      first = 0.04,  last = 0.10},
}

-- text of the "highest combat skill" perks that share a type with the skill-specific ones
local HIGHEST_TEXT = {
    spellDamage = {name = "Highest Combat Skill Percentage Spell Damage",
        icon = "icons-weaponmastery-gainExtraDamageSpells",
        desc = "+%s%% of your highest combat skill as extra damage for your spells"},
    spellHealing = {name = "Highest Combat Skill Percentage Spell Healing",
        icon = "icons-weaponmastery-gainExtraHealingSpells",
        desc = "+%s%% of your highest combat skill as extra healing for your spells, except heal-over-time spells"},
}

local function lerp(first, last, rank)
    rank = math.max(0, math.min(ShapedPerks.MAX_RANK, rank or 0))
    local value = first + (last - first) * rank / ShapedPerks.MAX_RANK
    -- avoid float noise such as 0.030000000000000002
    return math.floor(value * 1e6 + 0.5) / 1e6
end

-- Describes X: returns {perk = <perk template>, first, last} or nil for an unknown X
function ShapedPerks.describe(x)
    if x >= 1 and x <= 250 then
        local index = x - 1
        local group = math.floor(index / 10)
        local spellIndex = index % 10
        local vocation = math.floor(group / 5)
        local typeIndex = group % 5
        local spells = AUGMENT_SPELLS[vocation + 1]
        local augment = AUGMENT_TYPES[typeIndex + 1]
        if not spells or not augment or spellIndex > 5 then
            return nil
        end
        local spellId = spells[spellIndex + 1]
        local last = augment.last
        if SPECIAL_LAST[spellId] and SPECIAL_LAST[spellId][augment.type] then
            last = SPECIAL_LAST[spellId][augment.type]
        end
        return {perk = {Type = PERK_SPELL_AUGMENT, AugmentType = augment.type, SpellId = spellId},
                first = augment.first, last = last}
    end
    if x >= 251 and x <= 271 then
        local class = x - 250
        return {perk = {Type = PERK_BESTIARY_DAMAGE, BestiaryId = class, BestiaryName = BESTIARY_NAMES[class]},
                first = 0.005, last = 0.025}
    end
    local general = GENERAL[x]
    if general then
        local perk = {Type = general.Type}
        if general.highest then
            local text = HIGHEST_TEXT[general.highest]
            perk.TextName = text.name
            perk.TextDesc = text.desc
            perk.IconSource = text.icon
            perk.IconOffset = "256 0"
        end
        return {perk = perk, first = general.first, last = general.last}
    end
    return nil
end

-- Perk data in the same format as the entries of the proficiency JSON
function ShapedPerks.getPerk(x, rank)
    local info = ShapedPerks.describe(x)
    if not info then
        return nil
    end
    local perk = {}
    for key, value in pairs(info.perk) do
        perk[key] = value
    end
    perk.Value = lerp(info.first, info.last, rank)
    perk.ShapedX = x
    perk.ShapedRank = rank or 0
    return perk
end

-- Value at rank 0 and rank 10, to show both ends like the official dialog
function ShapedPerks.getPerkAtRank(x, rank)
    return ShapedPerks.getPerk(x, rank)
end

function ShapedPerks.getRefineCost(currentRank)
    return ShapedPerks.REFINE_COST[(currentRank or 0) + 1]
end

function ShapedPerks.getShapeCost(shapedCount)
    return ShapedPerks.SHAPE_COST[(shapedCount or 0) + 1]
end

-- every valid X, in the order of the official list (Spell Augment, Bestiary, then the general ones)
function ShapedPerks.listAll()
    local list = {}
    for x = 1, 323 do
        if ShapedPerks.describe(x) then
            list[#list + 1] = x
        end
    end
    return list
end
