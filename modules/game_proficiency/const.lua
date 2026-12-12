-- Weapon Proficiency Constants
-- Based on Canary server proficiency system (Summer Update 2025)

PROFICIENCY_IMAGE_PATH = "/modules/game_proficiency/images/"

-- official sheets of the perk icons, 32x32 cells (images/proficiency of graphics_resources.rcc)
PERK_IMAGE_PATH = "/images/proficiency/"
AUGMENT_IMAGE = "/images/game/wheel/icons-skillwheel-smallperks"

function proficiencyImage(asset)
    return PROFICIENCY_IMAGE_PATH .. asset
end

-- Weapon Perk Types
PERK_WEAPON_ATTACK = 0
PERK_SHIELD_DEFENSE = 1
PERK_WEAPON_DEFENSE = 2
PERK_SKILL_BONUS = 3
PERK_MAGIC_BONUS = 4
PERK_SPELL_AUGMENT = 5
PERK_BESTIARY_DAMAGE = 6
PERK_POWERFUL_FOE_DAMAGE = 7
PERK_CRITICAL_CHANCE = 8
PERK_ELEMENTAL_CRITICAL_CHANCE = 9
PERK_RUNE_CRITICAL_CHANCE = 10
PERK_MELEE_CRITICAL_CHANCE = 11
PERK_CRITICAL_DAMAGE = 12
PERK_ELEMENTAL_CRITICAL_DAMAGE = 13
PERK_RUNE_CRITICAL_DAMAGE = 14
PERK_MELEE_CRITICAL_DAMAGE = 15
PERK_MANA_LEECH = 16
PERK_LIFE_LEECH = 17
PERK_MANA_ON_HIT = 18
PERK_LIFE_ON_HIT = 19
PERK_MANA_ON_KILL = 20
PERK_LIFE_ON_KILL = 21
PERK_PERFECT_SHOT = 22
PERK_HIT_CHANCE = 23
PERK_ATTACK_RANGE = 24
PERK_MELEE_SKILL_FLAT_DAMAGE = 25
PERK_SPELL_SKILL_FLAT_DAMAGE = 26
PERK_HEALING_SKILL_FLAT_DAMAGE = 27
-- Numbers confirmed against the 1540 JSON (31 carries ElementId = pierce, 28/29/30 carry only Value),
-- the icon sheet order (full HP, low HP, armor penetration) and the Canary enum.
PERK_DAMAGE_VS_FULL_HP = 28
PERK_DAMAGE_VS_LOW_HP = 29
PERK_ARMOR_PENETRATION = 30
PERK_PIERCE = 31
-- 15.40 (Moonsilver, Rat Claws). Texts are the official ones (client.en.qm).
PERK_HOMING_MISSILE = 32
PERK_HIGHEST_SKILL_AUTO_ATTACK = 33

-- Perk Augment Types
AUGMENT_NONE = 0
AUGMENT_BASE_BASE = 2
AUGMENT_HEALING = 3
AUGMENT_CHAIN_LENGTH = 5
AUGMENT_COOLDOWN = 6
AUGMENT_LIFE_LEECH = 14
AUGMENT_MANA_LEECH = 15
AUGMENT_CRITICAL_DAMAGE = 16
AUGMENT_CRITICAL_CHANCE = 17

-- Experience Table (XP required for each level)
ExperienceTable = {
    [1] = { regular = 1750,     knight = 1250,     crossbow = 600 },
    [2] = { regular = 25000,    knight = 20000,    crossbow = 8000 },
    [3] = { regular = 100000,   knight = 80000,    crossbow = 30000 },
    [4] = { regular = 400000,   knight = 300000,   crossbow = 150000 },
    [5] = { regular = 2000000,  knight = 1500000,  crossbow = 650000 },
    [6] = { regular = 8000000,  knight = 6000000,  crossbow = 2500000 },
    [7] = { regular = 30000000, knight = 20000000, crossbow = 10000000 },
    [8] = { regular = 60000000, knight = 40000000, crossbow = 20000000 }, -- only for visual mastery
    [9] = { regular = 90000000, knight = 60000000, crossbow = 30000000 }, -- only for visual mastery
}

-- Elemental Damage Masks
ElementalMask = {
    [4]       = {name = "Physical", imageOffset = "0 0"},
    [8]       = {name = "Fire", imageOffset = "32 0"},
    [16]      = {name = "Earth", imageOffset = "96 0"},
    [32]      = {name = "Energy", imageOffset = "64 0"},
    [64]      = {name = "Ice", imageOffset = "128 0"},
    [128]     = {name = "Holy", imageOffset = "192 0"},
    [256]     = {name = "Death", imageOffset = "160 0"},
    [512]     = {name = "Healing", imageOffset = "0 0"},
    [1024]    = {name = "Drown", imageOffset = "0 0"},
    [2048]    = {name = "Lifedrain", imageOffset = "0 0"},
    [4096]    = {name = "Manadrain", imageOffset = "0 0"},
    [8192]    = {name = "Agony", imageOffset = "0 0"},
    [16384]   = {name = "Undefined", imageOffset = "0 0"},
    [1048576] = {name = "Healing", imageOffset = "0 0"}
}

PierceElementMask = {
    [0]       = {name = "Physical", imageOffset = "0 0"},
    [8]       = {name = "Fire", imageOffset = "32 0"},
    [16]      = {name = "Earth", imageOffset = "96 0"},
    [32]      = {name = "Energy", imageOffset = "64 0"},
    [64]      = {name = "Ice", imageOffset = "128 0"},
    [128]     = {name = "Holy", imageOffset = "192 0"},
    [256]     = {name = "Death", imageOffset = "160 0"}
}

-- Magic Boost Masks
MagicBoostMask = {
    [8]        = {name = "Fire", imageOffset = "0 0"},
    [16]       = {name = "Earth", imageOffset = "64 0"},
    [32]       = {name = "Energy", imageOffset = "96 0"},
    [64]       = {name = "Ice", imageOffset = "32 0"},
    [128]      = {name = "Holy", imageOffset = "160 0"},
    [256]      = {name = "Death", imageOffset = "128 0"},
    [1048576]  = {name = "Healing", imageOffset = "192 0"}
}

-- Skill Types
SkillTypes = {
    [1]  = {name = "Magic Level", imageOffset = "128 0"},
    [6]  = {name = "Shielding", imageOffset = "160 0"},
    [7]  = {name = "Distance Fighting", imageOffset = "192 0"},
    [8]  = {name = "Sword Fighting", imageOffset = "0 0"},
    [9]  = {name = "Club Fighting", imageOffset = "64 0"},
    [10] = {name = "Axe Fighting", imageOffset = "32 0"},
    [11] = {name = "Fist Fighting", imageOffset = "96 0"},
    [13] = {name = "Fishing", imageOffset = "224 0"}
}

-- Bestiary Categories
BestiaryCategories = {
    ["Amphibic"]           = {imageOffset = "0 0"},
    ["Aquatic"]            = {imageOffset = "32 0"},
    ["Bird"]               = {imageOffset = "64 0"},
    ["Construct"]          = {imageOffset = "96 0"},
    ["Demon"]              = {imageOffset = "128 0"},
    ["Dragon"]             = {imageOffset = "160 0"},
    ["Elemental"]          = {imageOffset = "192 0"},
    ["Extra Dimensional"]  = {imageOffset = "608 0"},
    ["Fey"]                = {imageOffset = "224 0"},
    ["Giant"]              = {imageOffset = "256 0"},
    ["Human"]              = {imageOffset = "288 0"},
    ["Humanoid"]           = {imageOffset = "320 0"},
    ["Inkborn"]            = {imageOffset = "640 0"},
    ["Lycanthrope"]        = {imageOffset = "352 0"},
    ["Magical"]            = {imageOffset = "384 0"},
    ["Mammal"]             = {imageOffset = "416 0"},
    ["Plant"]              = {imageOffset = "448 0"},
    ["Reptile"]            = {imageOffset = "480 0"},
    ["Slime"]              = {imageOffset = "512 0"},
    ["Undead"]             = {imageOffset = "544 0"},
    ["Vermin"]             = {imageOffset = "576 0"}
}

-- Spells of the augment perks; the icon is the cell of the official spell sheet (SpellInfo.clientId)
SpellAugmentIcons = {
    [1]   = {name = "Light Healing"},
    [2]   = {name = "Intense Healing"},
    [13]  = {name = "Energy Wave"},
    [19]  = {name = "Fire Wave"},
    [21]  = {name = "Sudden Death Rune"},
    [22]  = {name = "Energy Beam"},
    [23]  = {name = "Great Energy Beam"},
    [24]  = {name = "Hell's Core"},
    [43]  = {name = "Strong Ice Wave"},
    [57]  = {name = "Strong Ethereal Spear"},
    [59]  = {name = "Front Sweep"},
    [61]  = {name = "Brutal Strike"},
    [62]  = {name = "Annihilation"},
    [80]  = {name = "Berserk"},
    [84]  = {name = "Heal Friend"},
    [87]  = {name = "Death Strike"},
    [88]  = {name = "Energy Strike"},
    [89]  = {name = "Flame Strike"},
    [105] = {name = "Fierce Berserk"},
    [106] = {name = "Groundshaker"},
    [107] = {name = "Whirlwind Throw"},
    [112] = {name = "Ice Strike"},
    [113] = {name = "Terra Strike"},
    [118] = {name = "Eternal Winter"},
    [119] = {name = "Rage of the Skies"},
    [120] = {name = "Terra Wave"},
    [121] = {name = "Ice Wave"},
    [122] = {name = "Divine Missile"},
    [123] = {name = "Wound Cleansing"},
    [124] = {name = "Divine Caldera"},
    [125] = {name = "Divine Healing"},
    [141] = {name = "Inflict Wound"},
    [148] = {name = "Physical Strike"},
    [150] = {name = "Strong Flame Strike"},
    [153] = {name = "Strong Terra Strike"},
    [154] = {name = "Ultimate Flame Strike"},
    [155] = {name = "Ultimate Energy Strike"},
    [156] = {name = "Ultimate Ice Strike"},
    [157] = {name = "Ultimate Terra Strike"},
    [158] = {name = "Intense Wound Cleansing"},
    [169] = {name = "Apprentice's Strike"},
    [173] = {name = "Chill Out"},
    [177] = {name = "Buzz"},
    [178] = {name = "Scorch"},
    [238] = {name = "Divine Dazzle"},
    [240] = {name = "Great Fire Wave"},
    [258] = {name = "Divine Grenade"},
    [260] = {name = "Great Death Beam"},
    [261] = {name = "Executioner Throw"},
    [263] = {name = "Ice Burst"},
    [262] = {name = "Terra Burst"},
    [264] = {name = "Avatar of Steel"},
    [265] = {name = "Avatar of Light"},
    [266] = {name = "Avatar of Storm"},
    [267] = {name = "Avatar of Nature"},
    [268] = {name = "Divine Empowerment"},
    [270] = {name = "Lesser Ethereal Spear"},
    [271] = {name = "Lesser Front Sweep"},
    [283] = {name = "Avatar of Balance"},
    [287] = {name = "Flurry of Blows"},
    [288] = {name = "Chained Penance"},
    [289] = {name = "Greater Flurry of Blows"},
    [290] = {name = "Mystic Repulse"},
    [292] = {name = "Greater Tiger Clash"},
    [293] = {name = "Devastating Knockout"},
    [294] = {name = "Sweeping Takedown"},
    [56]  = {name = "Wrath of Nature"},
    -- ids and names from the official spells.json of client.exe 15.40 (guide 26, section 4.3)
    [301] = {name = "Thousand Fist Blows"},
    [302] = {name = "Divine Barrage"},
    [303] = {name = "Ethereal Barrage"},
    [310] = {name = "Death Echo"},
    [316] = {name = "Shield Slam"},
    [317] = {name = "Forked Glacier"},
    [318] = {name = "Forked Thorns"},
}

-- Augment Perk Icons
AugmentPerkIcons = {
    [AUGMENT_HEALING]         = {desc = "+%s%% healing for %s", imageOffset = "96 0"},
    [AUGMENT_COOLDOWN]        = {desc = "%ds cooldown for %s", imageOffset = "80 0"},
    [AUGMENT_BASE_BASE]       = {desc = "+%s%% base damage for %s", imageOffset = "96 0"},
    [AUGMENT_LIFE_LEECH]      = {desc = "+%s%% life leech for %s", imageOffset = "176 0"},
    [AUGMENT_MANA_LEECH]      = {desc = "+%s%% mana leech for %s", imageOffset = "192 0"},
    [AUGMENT_CRITICAL_DAMAGE] = {desc = "+%s%% critical extra damage for %s", imageOffset = "112 0"},
    [AUGMENT_CRITICAL_CHANCE] = {desc = "+%s%% critical hit chance for %s", imageOffset = "112 0"}
}

-- Perk Visual Data (icon sources and offsets)
PerkVisualData = {
    [PERK_WEAPON_ATTACK]             = {source = "icons-weaponmastery", offset = "0 0"},
    [PERK_SHIELD_DEFENSE]            = {source = "icons-weaponmastery", offset = "32 0"},
    [PERK_WEAPON_DEFENSE]            = {source = "icons-weaponmastery", offset = "64 0"},
    [PERK_SKILL_BONUS]               = {source = "icons-weaponmastery-offensiveBonusSkill", offset = "0 0"},
    [PERK_MAGIC_BONUS]               = {source = "icon-weaponsmastery-specializedMagicLevel", offset = "0 0"},
    [PERK_SPELL_AUGMENT]             = {}, -- icon of the spell
    [PERK_BESTIARY_DAMAGE]           = {source = "icons-weaponmastery-damagaAgainstBestiary", offset = "0 0"},
    [PERK_POWERFUL_FOE_DAMAGE]       = {source = "icons-weaponmastery", offset = "96 0"},
    [PERK_CRITICAL_CHANCE]           = {source = "icons-weaponmastery", offset = "128 0"},
    [PERK_ELEMENTAL_CRITICAL_CHANCE] = {source = "icons-weaponmastery-criticalHitChanceElement", offset = "0 0"},
    [PERK_RUNE_CRITICAL_CHANCE]      = {source = "icons-weaponmastery", offset = "160 0"},
    [PERK_MELEE_CRITICAL_CHANCE]     = {source = "icons-weaponmastery", offset = "192 0"},
    [PERK_CRITICAL_DAMAGE]           = {source = "icons-weaponmastery", offset = "224 0"},
    [PERK_ELEMENTAL_CRITICAL_DAMAGE] = {source = "icons-weaponmastery-criticalExtraDamageElement", offset = "0 0"},
    [PERK_RUNE_CRITICAL_DAMAGE]      = {source = "icons-weaponmastery", offset = "256 0"},
    [PERK_MELEE_CRITICAL_DAMAGE]     = {source = "icons-weaponmastery", offset = "288 0"},
    [PERK_LIFE_LEECH]                = {source = "icons-weaponmastery", offset = "320 0"},
    [PERK_MANA_LEECH]                = {source = "icons-weaponmastery", offset = "352 0"},
    [PERK_LIFE_ON_HIT]               = {source = "icons-weaponmastery", offset = "384 0"},
    [PERK_MANA_ON_HIT]               = {source = "icons-weaponmastery", offset = "416 0"},
    [PERK_LIFE_ON_KILL]              = {source = "icons-weaponmastery", offset = "448 0"},
    [PERK_MANA_ON_KILL]              = {source = "icons-weaponmastery", offset = "480 0"},
    [PERK_PERFECT_SHOT]              = {source = "icons-weaponmastery", offset = "512 0"},
    [PERK_HIT_CHANCE]                = {source = "icons-weaponmastery", offset = "544 0"},
    [PERK_ATTACK_RANGE]              = {source = "icons-weaponmastery", offset = "576 0"},
    [PERK_MELEE_SKILL_FLAT_DAMAGE]   = {source = "icons-weaponmastery-gainExtraDamageAutoAttack", offset = "0 0"},
    [PERK_SPELL_SKILL_FLAT_DAMAGE]   = {source = "icons-weaponmastery-gainExtraDamageSpells", offset = "0 0"},
    [PERK_HEALING_SKILL_FLAT_DAMAGE] = {source = "icons-weaponmastery-gainExtraHealingSpells", offset = "0 0"},
    [PERK_ARMOR_PENETRATION]         = {source = "icons-weaponmastery", offset = "672 0"},
    [PERK_PIERCE]                    = {source = "icons-weaponmastery-elementalPiercing", offset = "0 0"},
    [PERK_DAMAGE_VS_FULL_HP]         = {source = "icons-weaponmastery", offset = "608 0"},
    [PERK_DAMAGE_VS_LOW_HP]          = {source = "icons-weaponmastery", offset = "640 0"},
    [PERK_HOMING_MISSILE]            = {source = "icons-weaponmastery-homingMissile", offset = "0 0"},
    [PERK_HIGHEST_SKILL_AUTO_ATTACK] = {source = "icons-weaponmastery-gainExtraDamageAutoAttack", offset = "256 0"}
}

-- Perk Text Data (names and descriptions)
PerkTextData = {
    [PERK_WEAPON_ATTACK]             = {name = "Attack Damage", desc = "+%d attack"},
    [PERK_SHIELD_DEFENSE]            = {name = "Defence", desc = "+%d defence"},
    [PERK_WEAPON_DEFENSE]            = {name = "Weapon Shield Mod", desc = "+%d defence modifier"},
    [PERK_SKILL_BONUS]               = {name = "Skill Bonus", desc = "+%d %s"},
    [PERK_MAGIC_BONUS]               = {name = "Special Magic Boost", desc = "+%d %s Magic Level"},
    [PERK_SPELL_AUGMENT]             = {name = "Spell Augment", desc = "Variable..."}, -- augment have dynamic data
    [PERK_BESTIARY_DAMAGE]           = {name = "Bestiary Damage", desc = "+%s%% damage against %s"},
    [PERK_POWERFUL_FOE_DAMAGE]       = {name = "Powerful Foe Bonus", desc = "+%s%% damage against bosses and Sinister Embraced"},
    [PERK_CRITICAL_CHANCE]           = {name = "Critical Hit Chance", desc = "+%s%% critical hit chance"},
    [PERK_ELEMENTAL_CRITICAL_CHANCE] = {name = "Element Critical Hit Chance", desc = "+%s%% critical hit chance for %s spells and runes"},
    [PERK_RUNE_CRITICAL_CHANCE]      = {name = "Rune Critical Hit Chance", desc = "+%s%% critical hit chance for offensive runes"},
    [PERK_MELEE_CRITICAL_CHANCE]     = {name = "Auto-Attack Critical Hit Chance", desc = "+%s%% critical hit chance for auto-attacks"},
    [PERK_CRITICAL_DAMAGE]           = {name = "Critical Extra Damage", desc = "+%s%% critical extra damage"},
    [PERK_ELEMENTAL_CRITICAL_DAMAGE] = {name = "Element Critical Extra Damage", desc = "+%s%% critical extra damage for %s spells and runes"},
    [PERK_RUNE_CRITICAL_DAMAGE]      = {name = "Rune Critical Extra Damage", desc = "+%s%% critical extra damage for offensive runes"},
    [PERK_MELEE_CRITICAL_DAMAGE]     = {name = "Auto-Attack Critical Extra Damage", desc = "+%s%% critical extra damage for auto-attacks"},
    [PERK_LIFE_LEECH]                = {name = "Life Leech", desc = "+%s%% life leech"},
    [PERK_MANA_LEECH]                = {name = "Mana Leech", desc = "+%s%% mana leech"},
    [PERK_LIFE_ON_HIT]               = {name = "Life Gain on Hit", desc = "+%d hit points on hit"},
    [PERK_MANA_ON_HIT]               = {name = "Mana Gain on Hit", desc = "+%d mana on hit"},
    [PERK_LIFE_ON_KILL]              = {name = "Life Gain on Kill", desc = "+%d hit points on kill"},
    [PERK_MANA_ON_KILL]              = {name = "Mana Gain on Kill", desc = "+%d mana on kill"},
    [PERK_PERFECT_SHOT]              = {name = "Perfect Shot Damage", desc = "+%d damage at range %d"},
    [PERK_HIT_CHANCE]                = {name = "Ranged Hit Chance", desc = "+%s%% hit chance"},
    [PERK_ATTACK_RANGE]              = {name = "Attack Range", desc = "+%d range"},
    [PERK_MELEE_SKILL_FLAT_DAMAGE]   = {name = "Skill Percentage Auto-Attack Damage", desc = "+%s%% of your %s as extra damage for auto-attacks"},
    [PERK_SPELL_SKILL_FLAT_DAMAGE]   = {name = "Skill Percentage Spell Damage", desc = "+%s%% of your %s as extra damage for your spells"},
    [PERK_HEALING_SKILL_FLAT_DAMAGE] = {name = "Skill Percentage Spell Healing", desc = "+%s%% of your %s as extra healing for your spells, except heal-over-time spells"},
    [PERK_ARMOR_PENETRATION]         = {name = "Armor Penetration", desc = "+%s%% armor penetration"},
    [PERK_PIERCE]                    = {name = "Elemental Pierce", desc = "+%s%% %s pierce"},
    [PERK_DAMAGE_VS_FULL_HP]         = {name = "Alpha Strike Extra Damage", desc = "+%s%% damage against targets above 95%% hit points"},
    [PERK_DAMAGE_VS_LOW_HP]          = {name = "Omega Strike Extra Damage", desc = "+%s%% damage against targets below 30%% hit points"},
    -- Official 15.40 strings, read from client.en.qm of the official client
    [PERK_HOMING_MISSILE]            = {name = "Homing Missile", desc = "Offensive spells have a %s%% chance to fire a homing missile that deals %s damage equal to %s%% of your level to a nearby target."},
    [PERK_HIGHEST_SKILL_AUTO_ATTACK] = {name = "Highest Combat Skill Percentage Auto-Attack Damage", desc = "+%s%% of your highest combat skill as extra damage for auto-attacks"}
}

-- Types that require elemental critical calculation
ElementalCritical_t = {
    [PERK_ELEMENTAL_CRITICAL_CHANCE] = true,
    [PERK_ELEMENTAL_CRITICAL_DAMAGE] = true
}

-- Types with flat damage bonus
FlatDamageBonus_t = {
    [PERK_MELEE_SKILL_FLAT_DAMAGE] = true,
    [PERK_SPELL_SKILL_FLAT_DAMAGE] = true,
    [PERK_HEALING_SKILL_FLAT_DAMAGE] = true,
    [PERK_SKILL_BONUS] = true
}

-- Weapon Category String to ID mapping
WeaponStringToCategory = {
    ["Weapons: Axes"] = 17,
    ["Weapons: Clubs"] = 18,
    ["Weapons: Distance"] = 19,
    ["Weapons: Fist"] = 27,
    ["Weapons: Swords"] = 20,
    ["Weapons: Wands"] = 21,
    ["Weapons: All"] = 32,
}

-- Weapon Category ID to String mapping
WeaponCategoryToString = {
    [17] = "Weapons: Axes",
    [18] = "Weapons: Clubs",
    [19] = "Weapons: Distance",
    [27] = "Weapons: Fist",
    [20] = "Weapons: Swords",
    [21] = "Weapons: Wands",
    [32] = "Weapons: All",
}

-- Vocation bitmask per weapon category (Bit.bit: Knight=1, Paladin=2, Sorcerer=4, Druid=8, Monk=16)
WeaponCategoryVocation = {
    [17] = 1,   -- Axes: Knight
    [18] = 1,   -- Clubs: Knight
    [19] = 2,   -- Distance: Paladin
    [20] = 1,   -- Swords: Knight
    [21] = 12,  -- Wands/Rods: Sorcerer + Druid
    [27] = 16,  -- Fist: Monk
}

-- Types that use percentage format
PercentageTypes = {
    PERK_HIT_CHANCE,
    PERK_SPELL_AUGMENT,
    PERK_MELEE_CRITICAL_DAMAGE,
    PERK_SPELL_SKILL_FLAT_DAMAGE,
    PERK_MELEE_SKILL_FLAT_DAMAGE,
    PERK_HEALING_SKILL_FLAT_DAMAGE,
    PERK_ARMOR_PENETRATION,
    PERK_PIERCE,
    PERK_DAMAGE_VS_FULL_HP,
    PERK_DAMAGE_VS_LOW_HP,
    PERK_HIGHEST_SKILL_AUTO_ATTACK
}

-- Market Category mappings
MarketCategory = MarketCategory or {}
MarketCategory.Axes = 17
MarketCategory.Clubs = 18
MarketCategory.DistanceWeapons = 19
MarketCategory.FistWeapons = 27
MarketCategory.Swords = 20
MarketCategory.WandsRods = 21
MarketCategory.WeaponsAll = 32

-- Unknown market category fallbacks
UnknownCategories = {
    [17] = MarketCategory.Axes,
    [18] = MarketCategory.Clubs,
    [19] = MarketCategory.DistanceWeapons,
    [20] = MarketCategory.Swords,
    [21] = MarketCategory.WandsRods,
    [27] = MarketCategory.FistWeapons,
    [WEAPON_AXE or 2]     = MarketCategory.Axes,
    [WEAPON_BOW or 7]     = MarketCategory.DistanceWeapons,
    [WEAPON_CLUB or 1]    = MarketCategory.Clubs,
    [WEAPON_FIST or 0]    = MarketCategory.FistWeapons,
    [WEAPON_SWORD or 3]   = MarketCategory.Swords,
    [WEAPON_THROW or 8]   = MarketCategory.DistanceWeapons,
    [WEAPON_WANDROD or 4] = MarketCategory.WandsRods,
    [WEAPON_CROSSBOW or 9]= MarketCategory.DistanceWeapons
}
