-----------------------------------
-- Elite Training (Fields of Valor) -- DATA  [ANT: Navigation / data]
-- XI: Forever Offline custom content.  Built 2026-12-04.
--
-- Era target: the level-75 era. Elite Training launched 2009-04-08 (Introduction + Chapters
-- 1-4, 21 zones, equip cap Lv50) and the July 2009 update added Chapters 5-7 (9 more zones,
-- equip cap rising to Lv75). The level cap stayed 75 until Dec 2010, so ALL of Intro-Ch7 is
-- period-correct. We implement the full Intro-Ch7 (option B).
--
-- This file is DATA ONLY. The engine (../late/elite_training.lua) reads it and never the
-- reverse. Edit numbers here to tune; no code change needed. (ANT: Tools don't decide.)
--
-- Mechanic: at a zone's Field Manual, once you hold the matching Elite Training rank (bought
-- with tabs), trade Beastmen's Seals (-> XP), gil (-> 2x gil back), OR a piece of equipment
-- (-> the item returns AUGMENTED) to pop that zone's Elite NM under Confrontation. Kill it
-- inside the time limit to claim the reward.
-----------------------------------
xi          = xi or {}
xi.regime   = xi.regime or {}
xi.regime.elite = {}
local E     = xi.regime.elite

-----------------------------------
-- Tiers.  0 = Introduction, 1..7 = Chapter 1..7.
-- 'tabs' = cost of that rank's key item (bought from any Field Manual).
-- The Field Manual menu options that select each rank (client CSID options, already present
-- in the book menu -- see the stub in scripts/globals/regimes.lua) :
--   36 Intro, 52 Ch1, 68 Ch2, 84 Ch3, 100 Ch4, 116 Ch5, 132 Ch6, 148 Ch7
-----------------------------------
E.tier =
{
    [0] = { name = 'Introduction', tabs = 100, option =  36 },
    [1] = { name = 'Chapter 1',    tabs = 150, option =  52 },
    [2] = { name = 'Chapter 2',    tabs = 200, option =  68 },
    [3] = { name = 'Chapter 3',    tabs = 250, option =  84 },
    [4] = { name = 'Chapter 4',    tabs = 300, option = 100 },
    [5] = { name = 'Chapter 5',    tabs = 350, option = 116 },
    [6] = { name = 'Chapter 6',    tabs = 400, option = 132 },
    [7] = { name = 'Chapter 7',    tabs = 450, option = 148 },
}

-- option id -> tier, for the menu handler
E.optionToTier = {}
for t, d in pairs(E.tier) do
    E.optionToTier[d.option] = t
end

-----------------------------------
-- The 30 Elite zones (one NM per zone). Keyed by zone id.
--   tier     = which chapter rank the zone's parchment requires
--   nm       = display name of the Elite NM (the mob we seed; see elite_training_nms.sql)
--   equipLvl = max item level you may trade here to be augmented
--   sealCap  = (LEGACY, ignored) -- actual seal cap is now E.sealCapFor(z), derived from equipLvl
--   gilCap   = (LEGACY, ignored) -- actual gil cap is now E.gilCapFor(z), derived from equipLvl
--   mapref   = retail map grid of the NM, for reference only (we pop at the book)
-- Trade caps are computed from equipLvl (E.gilCapFor/E.sealCapFor) so they scale to ~30k gil / ~30
-- seals at Lv75; the per-row gilCap/sealCap numbers below are retained only as loose documentation.
-----------------------------------
E.zone =
{
    -- Introduction (Lv5/Lv10)
    [106] = { tier = 0, nm = 'Deathly Stinger',    family = 'Bees',       equipLvl =  5, sealCap =  3, gilCap =  150, mapref = 'J-7'  }, -- North Gustaberg
    [107] = { tier = 0, nm = 'Grylio',             family = 'Lizards',    equipLvl = 10, sealCap =  4, gilCap =  200, mapref = 'E-8'  }, -- South Gustaberg
    [100] = { tier = 0, nm = 'Gougetooth Ganzaga', family = 'Rabbit',     equipLvl =  5, sealCap =  3, gilCap =  150, mapref = 'I-9'  }, -- West Ronfaure
    [101] = { tier = 0, nm = 'Gawky Gawain',       family = 'Beetles',    equipLvl = 10, sealCap =  4, gilCap =  200, mapref = 'I-11' }, -- East Ronfaure
    [115] = { tier = 0, nm = 'Bakru',              family = 'Mandragora', equipLvl =  5, sealCap =  3, gilCap =  150, mapref = 'J-6'  }, -- West Sarutabaruta
    [116] = { tier = 0, nm = 'Bolster',            family = 'Crawlers',   equipLvl = 10, sealCap =  4, gilCap =  200, mapref = 'H-5'  }, -- East Sarutabaruta

    -- Chapter 1 (Lv15/Lv20)
    [102] = { tier = 1, nm = 'Zagh',               family = 'Bird',       equipLvl = 15, sealCap =  6, gilCap =  300, mapref = 'I-7'  }, -- La Theine Plateau
    [108] = { tier = 1, nm = 'Thunderhead',        family = 'Sheep',      equipLvl = 15, sealCap =  6, gilCap =  300, mapref = 'F-7'  }, -- Konschtat Highlands
    [117] = { tier = 1, nm = 'Allocamelus',        family = 'Dhalmels',   equipLvl = 15, sealCap =  6, gilCap =  300, mapref = 'H-4'  }, -- Tahrongi Canyon
    [118] = { tier = 1, nm = 'Ketos',              family = 'Pugil',      equipLvl = 20, sealCap =  8, gilCap =  400, mapref = 'I-6'  }, -- Buburimu Peninsula
    [103] = { tier = 1, nm = 'Blue Bascinet',      family = 'Crab',       equipLvl = 20, sealCap =  8, gilCap =  400, mapref = 'D-7'  }, -- Valkurm Dunes

    -- Chapter 2 (Lv25/Lv30)
    [104] = { tier = 2, nm = 'Kumbaba',            family = 'Treants',    equipLvl = 25, sealCap = 10, gilCap =  500, mapref = 'H-7'  }, -- Jugner Forest
    [119] = { tier = 2, nm = 'Tsaagan',            family = 'Raptors',    equipLvl = 25, sealCap = 10, gilCap =  500, mapref = 'H-7'  }, -- Meriphataud Mountains
    [109] = { tier = 2, nm = 'Ballistosporer',     family = 'Funguar',    equipLvl = 25, sealCap = 10, gilCap =  500, mapref = 'I-6'  }, -- Pashhow Marshlands
    [126] = { tier = 2, nm = 'Malefic Fencer',     family = 'Weapons',    equipLvl = 30, sealCap = 12, gilCap =  600, mapref = 'F-5'  }, -- Qufim Island

    -- Chapter 3 (Lv35/Lv40)
    [105] = { tier = 3, nm = 'Lanky Lenglen',      family = 'Fly',        equipLvl = 35, sealCap = 14, gilCap =  700, mapref = 'H-5'  }, -- Batallia Downs
    [110] = { tier = 3, nm = 'Urayuli',            family = 'Goobbue',    equipLvl = 35, sealCap = 14, gilCap =  700, mapref = 'G-9'  }, -- Rolanberry Fields
    [120] = { tier = 3, nm = 'Balam-Agab',         family = 'Coeurl',     equipLvl = 35, sealCap = 14, gilCap =  700, mapref = 'I-7'  }, -- Sauromugue Champaign
    [111] = { tier = 3, nm = 'Plumbago',           family = 'Tiger',      equipLvl = 40, sealCap = 16, gilCap =  800, mapref = 'H-7'  }, -- Beaucedine Glacier

    -- Chapter 4 (Lv45/Lv50)
    [112] = { tier = 4, nm = 'Kulili',             family = 'Dragons',    equipLvl = 45, sealCap = 18, gilCap =  900, mapref = 'H-9'  }, -- Xarcabard
    [127] = { tier = 4, nm = 'Gudanna',            family = 'Behemoths',  equipLvl = 50, sealCap = 20, gilCap = 1000, mapref = 'E-8'  }, -- Behemoth's Dominion

    -- Chapter 5 (Lv55/Lv60)  [caps interpolated]
    [114] = { tier = 5, nm = 'Satyral',            family = 'Manticores', equipLvl = 55, sealCap = 22, gilCap = 1100, mapref = 'I-10' }, -- Eastern Altepa Desert
    [123] = { tier = 5, nm = 'Nutcracker',         family = 'Opo-opo',    equipLvl = 60, sealCap = 24, gilCap = 1200, mapref = 'F-10' }, -- Yuhtunga Jungle
    [121] = { tier = 5, nm = 'Ruebezahl',          family = 'Golems',     equipLvl = 60, sealCap = 24, gilCap = 1200, mapref = 'G-8'  }, -- The Sanctuary of Zi'Tah

    -- Chapter 6 (Lv65/Lv70)  [caps interpolated]
    [125] = { tier = 6, nm = 'Monarca de Altepa',  family = 'Sabotender', equipLvl = 65, sealCap = 26, gilCap = 1300, mapref = 'I-9'  }, -- Western Altepa Desert
    [124] = { tier = 6, nm = 'Kedgebelly Kate',    family = 'Morbols',    equipLvl = 65, sealCap = 26, gilCap = 1300, mapref = 'F-10' }, -- Yhoator Jungle
    [113] = { tier = 6, nm = 'Kaneakeluh',         family = 'Cockatrices',equipLvl = 70, sealCap = 28, gilCap = 1400, mapref = 'I-8'  }, -- Cape Teriggan
    [122] = { tier = 6, nm = 'Jackpot',            family = 'MagicPot',   equipLvl = 70, sealCap = 28, gilCap = 1400, mapref = 'N-10' }, -- Ro'Maeve

    -- Chapter 7 (Lv75)  [caps interpolated]
    [128] = { tier = 7, nm = 'Skahnowa',           family = 'Adamantoise',equipLvl = 75, sealCap = 30, gilCap = 1500, mapref = 'I-7'  }, -- Valley of Sorrows
    [130] = { tier = 7, nm = 'Eraser',             family = 'Dolls',      equipLvl = 75, sealCap = 32, gilCap = 1600, mapref = 'H-9'  }, -- Ru'Aun Gardens
}

-----------------------------------
-- NM spawning.  The Elite NM is NOT pre-seeded in the DB -- it is spawned at runtime with
-- zone:insertDynamicEntity (the same mechanism as /fafnir and Garrison), cloning an existing
-- same-family mob group for its model, skills, spells and resists.  No SQL, no restart.
--
-- E.template maps each family to a live (groupZoneId, groupId) to clone.  XIFO's early classic
-- overworld has no standard mobs in its DB (it is an AI-bot server), so templates are drawn
-- from the nearest same-family group that exists (mostly Aht Urhgan-era zones -- still 75-cap
-- content -- which share the family model).  Seven classic families have NO group anywhere in
-- the DB; those fall back to a same-TYPE template, marked [TYPE-FALLBACK] -- swap the (zone,
-- group) here if a better group is added.  Verify each clone's look/moves on first live pop.
-----------------------------------
E.template =
{
    Bees        = { zone =  75, group =   211 },  -- Hunting Wasp
    Lizards     = { zone =  66, group =     3 },  -- Mamool Ja Lizard
    Rabbit      = { zone =  69, group =     7 },  -- Coney
    Beetles     = { zone =  77, group =    78 },  -- Fungus Beetle
    Mandragora  = { zone =  74, group =    40 },  -- Korrigan
    Crawlers    = { zone =  73, group =   134 },  -- Crawler
    Bird        = { zone =  75, group =   311 },  -- Colibri
    Sheep       = { zone =  77, group =    30 },  -- Wild Karakul
    Dhalmels    = { zone =  73, group =   103 },  -- [TYPE-FALLBACK Beast] Greater Manticore
    Pugil       = { zone =  55, group =    17 },  -- Kelp Pugil
    Crab        = { zone =  55, group =     7 },  -- Carrion Crab
    Treants     = { zone =  74, group =    38 },  -- Seasonal Treant
    Raptors     = { zone =  76, group =    31 },  -- Deinonychus
    Funguar     = { zone =  93, group =  4675 },  -- Dinky Funguar
    Weapons     = { zone =  77, group =     9 },  -- Killing Weapon (Arcana)
    Fly         = { zone =  75, group =   211 },  -- [TYPE-FALLBACK Vermin] Hunting Wasp
    Goobbue     = { zone =  74, group =    37 },  -- Goobbue Wanderer
    Coeurl      = { zone =  73, group =    56 },  -- [TYPE-FALLBACK Beast] Wajaom Tiger
    Tiger       = { zone =  73, group =    56 },  -- Wajaom Tiger
    Dragons     = { zone =  66, group =     6 },  -- Puk Executioner
    Behemoths   = { zone =  77, group =   161 },  -- Behemoth
    Manticores  = { zone =  73, group =   103 },  -- Greater Manticore
    ['Opo-opo'] = { zone =  77, group =   188 },  -- Edacious Opo-opo
    Golems      = { zone =  77, group =     9 },  -- [TYPE-FALLBACK Arcana] Killing Weapon
    Sabotender  = { zone =  74, group =     2 },  -- Sabotender Maestro
    Morbols     = { zone =  93, group =  4675 },  -- [TYPE-FALLBACK Plantoid] Dinky Funguar
    Cockatrices = { zone = 129, group =  7013 },  -- Peckish Cockatrice
    MagicPot    = { zone =  77, group =     9 },  -- [TYPE-FALLBACK Arcana] Killing Weapon
    Adamantoise = { zone =  77, group =   260 },  -- Adamantoise
    Dolls       = { zone =  77, group =     9 },  -- [TYPE-FALLBACK Arcana] Killing Weapon
}

-- NM level per tier (a little above that tier's equipment cap so the fight has teeth).
E.tierLevel = { [0] = 12, [1] = 20, [2] = 30, [3] = 40, [4] = 50, [5] = 60, [6] = 70, [7] = 78 }

-----------------------------------
-- The augment pool, grouped into Joe's six categories.  Each entry:
--   { id = <client augment id>, mod = <modId, for reference>, label = <text> }
-- Every id below is a real, client-displayable augment taken from sql/augments.sql, so the
-- text the player sees matches the stat applied. The VALUE is set per-item at reward time
-- (confirmed: the Abyssea Sturdy Pyxis stores a random value in exdata and the server applies
-- it), which is how a single id scales from +1 to +9 across the tiers.
--
-- 'band' names the scaling band in E.scale used for this entry's value.
-- 'neg = true' means the stat is BENEFICIAL but stored as a negative number (damage-taken
--   reduction): the engine negates the rolled value for these.
-----------------------------------
E.pool =
{
    -- 1. Weapon Damage
    weaponDmg =
    {
        { id = 740, mod = 287, label = 'DMG+',               band = 'weaponDmg' },
    },

    -- 2. Main stats
    mainStat =
    {
        { id = 512, mod =  8, label = 'STR+', band = 'mainStat' },
        { id = 513, mod =  9, label = 'DEX+', band = 'mainStat' },
        { id = 514, mod = 10, label = 'VIT+', band = 'mainStat' },
        { id = 515, mod = 11, label = 'AGI+', band = 'mainStat' },
        { id = 516, mod = 12, label = 'INT+', band = 'mainStat' },
        { id = 517, mod = 13, label = 'MND+', band = 'mainStat' },
        { id = 518, mod = 14, label = 'CHR+', band = 'mainStat' },
    },

    -- 3. Sub stats
    subStat =
    {
        { id =  23, mod = 25, label = 'Accuracy+',          band = 'subStat' },
        { id =  25, mod = 23, label = 'Attack+',            band = 'subStat' },
        { id =  31, mod = 68, label = 'Evasion+',           band = 'subStat' },
        { id =  35, mod = 30, label = 'Magic Accuracy+',    band = 'subStat' },  -- mod 30 = MACC (augments.sql id 35)
        { id = 133, mod = 28, label = 'Magic Atk. Bonus+',  band = 'subStat' },  -- mod 28 = MAB  (augments.sql id 133, player/non-pet)
    },

    -- 4. Resists -- only the ids VERIFIED consistent against the retail client DAT (Windower
    --    Resources augments.lua) are enabled. For ids 176-180 the client display, the augments.sql
    --    effect (mods 240-244) and our label all agree, so these are safe and self-contained (no
    --    core augments.sql edit needed). Ids 181+ are mis-mapped in this build's augments.sql vs the
    --    client (181 client=Petrify but sql=Virus; 182 client=Virus but sql=Petrify; 183=Curse,
    --    184=Stun, 185=Bind, 186=Gravity, 187=Slow per the client) and are OMITTED here -- enabling
    --    them correctly requires fixing the augments.sql mod rows so effect+display+echo agree
    --    (see notes.md "Augment id mapping"). Keeping only 176-180 keeps the mod portable.
    resist =
    {
        { id = 176, mod = 240, label = 'Resist Sleep+',    band = 'resist' },
        { id = 177, mod = 241, label = 'Resist Poison+',   band = 'resist' },
        { id = 178, mod = 242, label = 'Resist Paralyze+', band = 'resist' },
        { id = 179, mod = 243, label = 'Resist Blind+',    band = 'resist' },
        { id = 180, mod = 244, label = 'Resist Silence+',  band = 'resist' },
    },

    -- 5. Defensive (damage-taken % reduction). The augment id itself encodes the "-%" direction
    --    (augments.value = -1), so we store a POSITIVE magnitude; 'pct' formats the echo as "-N%".
    --    'mult' is the augment's server multiplier: the client shows (power+1) * (mult/100), so the
    --    two mult=200 augments only land on EVEN percentages. giveAugmented packs for this.
    defensive =
    {
        { id =   71, mod = 160, label = 'Damage Taken',          band = 'defensive', pct = true },
        { id = 1155, mod = 161, label = 'Physical Damage Taken', band = 'defensive', pct = true, mult = 200 },
        { id = 1156, mod = 163, label = 'Magic Damage Taken',    band = 'defensive', pct = true, mult = 200 },
    },

    -- 6. Trait enhancement (Random Playstyle only).  Split into % traits and flat traits so
    --    they scale sensibly (a Double Attack +9% is a trophy; a Dual Wield +9 would be absurd).
    traitPct =
    {
        { id = 143, mod = 288, label = 'Double Attack+%',    band = 'traitPct' },
        { id = 144, mod = 302, label = 'Triple Attack+%',    band = 'traitPct' },
        { id = 354, mod = 430, label = 'Quadruple Attack+%', band = 'traitPct' },
        { id = 351, mod = 909, label = 'Quick Magic+%',      band = 'traitPct' },
        { id =  49, mod = 384, label = 'Haste+%',            band = 'traitPct' },
        { id = 140, mod = 170, label = 'Fast Cast+%',        band = 'traitPct' },
    },
    traitFlat =
    {
        { id = 142, mod =  73, label = 'Store TP+',    band = 'traitFlat' },
        { id = 146, mod = 259, label = 'Dual Wield+',  band = 'traitFlat' },
        { id = 198, mod = 306, label = 'Zanshin+',     band = 'traitFlat' },
        { id = 195, mod = 289, label = 'Subtle Blow+', band = 'traitFlat' },
    },
}

-- Which pools each mode draws from. 'defensive' is multiplier-aware now (giveAugmented packs the
-- power per the augment's mult so the displayed % matches the roll; the two mult=200 augments land
-- on even %s only).
-- 'resist' holds only the client-verified ids (176-180); see the resist block for why 181+ are omitted.
-- NOTE (2026-12-12): 'resist' dropped from both pools as a PRECAUTION -- its id<->client-display mapping
-- is UNVERIFIED on this build and we chose not to ship an unproven category. notes.md documents that
-- resist ids 181+ are scrambled against the real client DAT, and we have NO in-game confirmation that
-- even 176-180 render on proper (augment-capable) gear. (The test that first looked like a resist
-- failure was later traced to a junk item -- rusty greatsword, flags 2052 -- that can't display ANY
-- augment, so it proved nothing about resist either way.) The other categories are confirmed working
-- in-game. Re-enable 'resist' only after an in-game test on REAL gear confirms 176-180 actually display
-- (do not trust Windower's augments.lua mirror for this -- it disagrees with the client DAT here).
E.NORMAL_POOLS = { 'weaponDmg', 'mainStat', 'subStat', 'defensive' }                          -- cats 1-4 (resist dropped, see note)
E.RANDOM_POOLS = { 'weaponDmg', 'mainStat', 'subStat', 'defensive', 'traitPct', 'traitFlat' }  -- cats 1-6 (resist dropped, see note)

-- Negative ("cursed") augments, used only by Random Playstyle at a low roll.  Each uses the client's
-- dedicated STAT-DOWN augment id (whose augments.sql row carries value = -1, so the server applies the
-- mod as a PENALTY) paired with a small POSITIVE magnitude -- the SAME pattern the 'defensive' category
-- uses and which is confirmed to render.
--
-- Do NOT store a negative 'value' here. The augment potency field is a 5-bit UNSIGNED integer, so a
-- negative wraps around (e.g. -2 -> +31): the "cursed" roll then becomes a huge BUFF instead of a
-- penalty -- the VIT-2 => VIT+31 exploit players reported. The stat-UP ids are 512/513/514; the
-- stat-DOWN ids (used here) are 519/520/521. id 46 is itself the DMG-down augment (augments.sql
-- value=-1), so it also takes a positive magnitude. (Verify the client renders 519-521 as "STR/DEX/VIT
-- -N" in-game before trusting -- same caveat as resist; the defensive down-ids make it likely good.)
E.negativePool =
{
    { id =  46, mod = 287, label = 'DMG-',  value = 1 },  -- DMG down (id 46, augments.sql value=-1)
    { id = 519, mod =   8, label = 'STR-',  value = 2 },  -- STR down (was 512 = STR-UP id + negative = the bug)
    { id = 520, mod =   9, label = 'DEX-',  value = 2 },  -- DEX down (was 513)
    { id = 521, mod =  10, label = 'VIT-',  value = 2 },  -- VIT down (was 514)
    { id =  50, mod = 384, label = 'Slow+', value = 1 },  -- Slow (Haste-down id 50); positive magnitude already correct
}

-- [TESTING TOGGLE] Force EVERY Random-Playstyle augment to roll cursed, so the stat-down augments can be
-- verified without waiting on the 8% natural chance. Flip to true ONLY for a test session, then back to
-- false. Requirements to see it: use Random Playstyle mode, on augment-capable gear (e.g. a bronze cap --
-- NOT a rusty item). The cursed system stays fully wired regardless of this flag; this only changes the
-- roll frequency. Has no effect in Normal mode (cursed augments are Random-only).
E.FORCE_CURSED = false

-----------------------------------
-- Scaling bands.  Value is rolled between [lo, hi], each linearly interpolated from the
-- Introduction value (tier 0) to the Chapter 7 value (tier 7):
--   lo = round( lo0 + (lo7 - lo0) * tier/7 )  ;  hi likewise.
-- band = { lo0, hi0, lo7, hi7 }
-- Example (traitPct): tier 0 -> +1-2%, tier 7 -> +7-9%  (Joe's Double Attack spec).
-----------------------------------
E.scale =
{
    weaponDmg = { 1, 2,  8, 15 },
    mainStat  = { 1, 2,  7, 12 },
    subStat   = { 2, 4, 12, 20 },
    resist    = { 1, 3, 10, 20 },
    defensive = { 1, 2,  6,  8 },  -- % damage-taken reduction (Introduction ~1-2%, Chapter 7 ~6-8%)
    traitPct  = { 1, 2,  7,  9 },  -- the headline trait scaling
    traitFlat = { 1, 1,  3,  5 },
}

-- Fixed (non-scaling) value caps for NORMAL 75-era mode: small, retail-feel, per band.
E.normalCap =
{
    weaponDmg = 3, mainStat = 3, subStat = 5, resist = 3, defensive = 2,
}

-----------------------------------
-- Tunable rules.
-----------------------------------
E.rules =
{
    timeLimit         = 1800,  -- seconds to kill the NM (retail 30 min)
    distanceLimit     = 20,    -- yalms from the book before Confrontation fails
    cooldownHours     = 20,    -- one pop per parchment per ~Earth day (per player)
    augMinNormal      = 1,     -- normal mode: 1-3 positive augments
    augMaxNormal      = 3,
    augMinRandom      = 1,     -- Random Playstyle: 1-3 augments (small chance of a 4th)
    augMaxRandom      = 3,
    random4thChance   = 15,    -- % chance Random Playstyle rolls a 4th augment
    negativeChancePct = 8,     -- % chance (Random Playstyle only) any one augment is cursed
    uncapped          = true,  -- no Level Restriction on the fight (Joe's call; 75-era server)
    chestTimeout      = 300,   -- seconds the reward chest lingers before it vanishes
    keepRegimeOnRedeem = false, -- redeeming CONSUMES the regime: one pop per purchase (ship default).
                               -- Set true only for testing (auto-refill; no need to re-buy at the book).
    parchmentReturnDelay = 60, -- seconds after the NM dies before the Field Parchment reappears
                               -- (retail-style: the parchment vanishes while the NM is up).
    sealReturnMult    = 2,     -- seal reward ratio (1:2 -- you get double your seal offering back)
    gilReturnMult     = 2,     -- gil  reward ratio (1:2 -- you get double your gil  offering back)
    sealXpEach        = 75,    -- (LEGACY, unused) EXP per seal, from the old seals->EXP reward
}

-- Trade caps, derived from the zone's item level so they scale cleanly to the retail-style target
-- of ~30,000 gil / ~30 seals at Lv75 (Joe's spec; retail has no published rate for these). These
-- SUPERSEDE the per-row gilCap/sealCap columns below, which are kept only as rough documentation.
function E.gilCapFor(z)
    return (z.equipLvl or 5) * 400                       -- Lv75 -> 30000, Lv5 -> 2000
end
function E.sealCapFor(z)
    return math.max(1, math.floor((z.equipLvl or 5) * 0.4 + 0.5))  -- Lv75 -> 30, Lv5 -> 2
end

-- The reward chest model (a treasure crate; modelId 961 is the Temenos/Apollyon crate look).
E.chestModelId = 961

return E
