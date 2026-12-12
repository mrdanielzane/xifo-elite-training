-----------------------------------
-- Elite Training (Fields of Valor) -- ENGINE  [ANT: Tools / deterministic execution]
-- XI: Forever Offline custom content.  Built 2026-12-04.
--
-- Reads elite_training_data.lua (loaded first via modules/init.txt).
--
-- Retail-faithful loop:
--   * BUY at the Field Manual: select the area's Elite Training chapter -> it charges that
--     chapter's tab cost and records an active regime (xi.regime.eliteAccept, via an override of
--     the stock bookOnEventFinish). The native Field Parchment NPC already exists in every FoV
--     zone's npcs.yaml; this build gives it a script (scripts/zones/<Zone>/npcs/Field_Parchment.lua).
--   * REDEEM at the Field Parchment (???): trade Beastmen's Seals / gil / a piece of equipment ->
--     it consumes the regime and spawns the zone's Elite NM, claimed to you.
--   * Defeat the NM -> a treasure chest appears where it fell; examine it to claim the reward:
--       gear  -> the SAME item back, AUGMENTED        (scale mail in -> scale mail augmented out)
--       seals -> EXP (75 per seal, up to the cap)
--       gil   -> 2x gil (up to the cap)
--   * Lose or time out -> the NM vanishes and your item / fee is refunded (no chest).
--
-- Modes (a game feature; orthogonal to any NOAH approval rule):
--   * NORMAL 75-era character  -> categories 1-5, 1-3 small POSITIVE augments, non-scaling.
--   * Random Playstyle (xi.hardcore.RANDOM) -> categories 1-6 (incl. Double/Triple/Quadruple
--     Attack, Quick Magic), truly random, value SCALED by chapter, low chance of a cursed one.
-----------------------------------
xi        = xi or {}
xi.regime = xi.regime or {}

-- The casket globals are lazily required by zone scripts, so force-load them now; otherwise
-- xi.caskets does not yet exist when this module installs its reward-casket override below.
require('modules/module_utils')
require('scripts/globals/caskets')

local E = xi.regime.elite  -- populated by elite_training_data.lua (listed before this file)

local BEASTMENS_SEAL = 1126

-- All player-facing text goes through SYSTEM_3 (the yellow "basic system message" line) so it
-- actually renders in the client log -- a bare printToPlayer with no channel does not show for a
-- normal player.
local function tell(entity, text)
    entity:printToPlayer(text, xi.msg.channel.SYSTEM_3)
end

-- id -> human label, for reporting what augments a reward rolled (built from the data pools).
local labelById = {}
local multById  = {}   -- augment id -> server multiplier (0 unless the augment scales, e.g. 200)
local pctById   = {}   -- augment id -> true if it reads as a "-N%" reduction (defensive)
for _, list in pairs(E.pool) do
    for _, e in ipairs(list) do
        labelById[e.id] = e.label
        multById[e.id]  = e.mult or 0
        pctById[e.id]   = e.pct or false
    end
end
for _, e in ipairs(E.negativePool) do labelById[e.id] = e.label end

-- The client shows an augment as (power + 1) * scale, where scale = mult/100 (mult 0 or 100 -> x1,
-- mult 200 -> x2). So to DISPLAY value v we store power = round(v/scale) - 1, and the real displayed
-- value is (power+1)*scale (which may round v for the x2 augments). Returns packedValue, shownValue.
local function packAug(id, v)
    -- v is always a POSITIVE magnitude now (cursed/stat-down augments carry the "down" id + a positive
    -- value; see E.negativePool). The old `if v <= 0 then return v, v` shortcut stored a raw negative
    -- into the 5-bit unsigned potency field, which wrapped (-2 -> +31) and turned a penalty into a buff.
    -- The power < 0 clamp below is kept as a backstop so any stray negative pins to magnitude 1, never wraps.
    local scale = (multById[id] or 0) >= 200 and (multById[id] / 100) or 1
    local power = math.floor(v / scale + 0.5) - 1
    if power < 0  then power = 0  end
    if power > 31 then power = 31 end
    return power, (power + 1) * scale
end

local function augString(augs)
    local parts = {}
    for _, a in ipairs(augs) do
        local label = labelById[a.id] or ('aug#' .. a.id)
        if pctById[a.id] then
            parts[#parts + 1] = label .. ' -' .. tostring(a.value) .. '%'   -- damage-taken reduction
        else
            parts[#parts + 1] = label .. tostring(a.value)                  -- label already ends in '+'
        end
    end
    return (#parts > 0) and table.concat(parts, ', ') or 'none'
end

-----------------------------------
-- value rolling
-----------------------------------

-- Linear interpolation of a scaling band from tier 0 (Introduction) to tier 7 (Chapter 7).
local function rollScaled(band, tier)
    local b = E.scale[band] or { 1, 1, 1, 1 }
    local lo = math.floor(b[1] + (b[3] - b[1]) * tier / 7 + 0.5)
    local hi = math.floor(b[2] + (b[4] - b[2]) * tier / 7 + 0.5)
    if lo < 1 then lo = 1 end
    if hi < lo then hi = lo end
    return math.random(lo, hi)
end

-- Small, non-scaling value for NORMAL 75-era mode.
local function rollNormal(band)
    local cap = E.normalCap[band] or 3
    if cap < 1 then cap = 1 end
    return math.random(1, cap)
end

-- Pick one augment entry from the allowed category pools (equal weight per category).
local function pickEntry(poolNames)
    -- pick a category that actually has entries (a disabled/empty category -- e.g. 'resist' while its
    -- ids are being re-mapped -- must never be chosen, or math.random(1, 0) errors)
    for _ = 1, 8 do
        local cat  = poolNames[math.random(1, #poolNames)]
        local list = E.pool[cat]
        if list and #list > 0 then
            return list[math.random(1, #list)]
        end
    end
    -- fallback: first non-empty category in order (guarantees a return even if the random draws miss)
    for _, cat in ipairs(poolNames) do
        local list = E.pool[cat]
        if list and #list > 0 then
            return list[math.random(1, #list)]
        end
    end
    return nil
end

-- Build the augment list ({ { id, value }, ... }) for one reward.
-- isRandom = Random Playstyle (scaled, cats 1-6, cursed chance); else NORMAL (cats 1-5).
function E.rollAugments(tier, isRandom, isWeapon)
    local out    = {}
    local used   = {}

    -- Weapon-only categories (base weapon DMG) are meaningless on armour, so drop them unless the
    -- traded item is actually a weapon. (Joe: "Damage+ on a cap does nothing.")
    local basePools = isRandom and E.RANDOM_POOLS or E.NORMAL_POOLS
    local pools = {}
    for _, cat in ipairs(basePools) do
        if cat ~= 'weaponDmg' or isWeapon then
            pools[#pools + 1] = cat
        end
    end

    local negPool = {}
    for _, e in ipairs(E.negativePool) do
        if isWeapon or e.id ~= 46 then   -- 46 = DMG- (weapon base damage down; weapon-only)
            negPool[#negPool + 1] = e
        end
    end

    local count  = isRandom
        and math.random(E.rules.augMinRandom, E.rules.augMaxRandom)
        or  math.random(E.rules.augMinNormal, E.rules.augMaxNormal)

    if isRandom and math.random(1, 100) <= E.rules.random4thChance then
        count = count + 1
    end

    local guard = 0
    while #out < count and guard < 40 do
        guard = guard + 1

        -- FORCE_CURSED overrides the mode gate too, so cursed augments can be verified from NORMAL mode
        -- (the only mode currently reachable in-game). The natural 8% chance still applies to Random only.
        local cursed = E.FORCE_CURSED or (isRandom and math.random(1, 100) <= E.rules.negativeChancePct)
        local entry, value

        if cursed then
            entry = negPool[math.random(1, #negPool)]
            value = entry.value                      -- explicit, already signed
        else
            entry = pickEntry(pools)
            value = isRandom and rollScaled(entry.band, tier) or rollNormal(entry.band)
            if entry.neg then value = -value end     -- beneficial-but-stored-negative (dmg taken)
        end

        if not used[entry.id] then
            used[entry.id] = true
            table.insert(out, { id = entry.id, value = value })
        end
    end

    return out
end

-----------------------------------
-- helpers
-----------------------------------

local function isRandomMode(player)
    return xi.hardcore ~= nil
        and type(xi.hardcore.mode) == 'function'
        and xi.hardcore.mode(player) == xi.hardcore.RANDOM
end

local function ownsRank(player, tier)
    return bit.band(player:getCharVar('[elite]ranks'), bit.lshift(1, tier)) ~= 0
end

local function grantRank(player, tier)
    player:setCharVar('[elite]ranks', bit.bor(player:getCharVar('[elite]ranks'), bit.lshift(1, tier)))
end

local function cooldownVar(zoneId)
    return '[elite]cd' .. zoneId
end

-- Per-zone "regime bought, waiting to be redeemed" flag. Stored per zone (not a single global
-- active/zone pair) so a player can hold a purchased regime for several areas at once.
local function activeVar(zoneId)
    return '[elite]a' .. zoneId
end

-- Deliver the augmented item (uses addItem directly -- npcUtil.giveItem cannot carry exdata).
-- Returns ok, augsRolled so the caller can report what the player got.
local function giveAugmented(player, itemId, tier, isRandom, isWeapon)
    local rolled = E.rollAugments(tier, isRandom, isWeapon)

    -- Pack each augment for its own multiplier (packAug), and build the "shown" list = the values
    -- the client will actually display, so the echo matches the item exactly (including the even-%
    -- rounding on the x2 defensive augments).
    local packed, shown = {}, {}
    for i, a in ipairs(rolled) do
        local p, s = packAug(a.id, a.value)
        packed[i] = { id = a.id, value = p }
        shown[i]  = { id = a.id, value = s }
    end

    local ok = player:addItem({
        id             = itemId,
        silent         = false,
        exdata         =
        {
            augmentKind    = xi.augment.kind.HAS_AUGMENTS,
            augmentSubKind = xi.augment.subKind.STANDARD,
            augments       = packed,
        },
    })
    return ok, shown   -- echo/report use the actual displayed values
end

-- Pay out one reward. Returns true if delivered (gear can fail on a full inventory).
local function deliverReward(player, r)
    if r.mode == 'gear' then
        local ok, augs = giveAugmented(player, r.gearId, r.tier, r.isRandom, r.isWeapon)
        if ok then
            tell(player, 'Elite Training reward: your item returns AUGMENTED -- ' .. augString(augs))
        end
        return ok
    elseif r.mode == 'seal' then
        -- symmetric with gil: hand back Beastmen's Seals at the 1:2 ratio (your offering x2).
        local mult = E.rules.sealReturnMult or 2
        local back = r.sealQty * mult
        if not player:addItem(BEASTMENS_SEAL, back) then
            return false  -- no room; the chest asks them to make space and examine again
        end
        tell(player, string.format('Elite Training reward: %d Beastmen\'s Seal%s (%dx your %d-seal offering).',
            back, back == 1 and '' or 's', mult, r.sealQty))
        return true
    elseif r.mode == 'gil' then
        local offered = math.min(r.gil, r.gilCap)
        local mult    = E.rules.gilReturnMult or 2
        player:addGil(offered * mult)
        tell(player, string.format('Elite Training reward: %d gil (%dx your %d gil offering).',
            offered * mult, mult, offered))
        return true
    end
    return true
end

-- Eligibility for the gear-trade path (Joe's rule: Rare ok, Ex blocked).  Returns ok, reason.
local function gearEligible(item, equipLvl)
    if item == nil then
        return false, 'no item'
    end

    local flag = item:getFlag() or 0
    if bit.band(flag, xi.itemFlag.EXCLUSIVE) ~= 0 then
        return false, 'That item is Exclusive and cannot be augmented.'
    end

    local reqLvl = item:getReqLvl()
    if reqLvl < 1 then
        return false, 'That item cannot be augmented.'               -- no level req (rods, etc.)
    end
    if reqLvl > equipLvl then
        return false, 'That item exceeds this regime\'s level cap.'
    end

    -- (Retail disallows re-augmenting. This server's getExData() returns a raw byte array, not the
    --  {augments=...} table we first assumed, so we don't block on it for now -- a correct
    --  byte-parse can be added later if Joe wants the re-augment guard back.)
    return true, nil
end

-----------------------------------
-- reward CASKET (gear only): reuse the zone's native Treasure_Casket entities so the player gets
-- the real "Open it. / Take this item?" preview + select, exactly like a FoV/Abyssea chest.
-- The casket event is item-based, so only GEAR rewards use it; gil/seal use the simple chest.
-- The augmented hand-over is done by our xi.caskets.onEventFinish override below.
-----------------------------------
local CASKET_STATUS   = '[caskets]SPAWNSTATUS'   -- 0 DESPAWNED, 1 SPAWNED_CLOSED, 2 SPAWNED_OPEN

-- Reward-casket appearance. ELITE_CASKET_MODEL 966 = brown locked-casket look, 965 = blue. The
-- augment VISUAL preview on examine was proven unachievable on this build (the native FoV casket
-- event sends no client update request, so it can't render augments -- confirmed by execution), so
-- the exact augments are surfaced as a chat echo instead.
local ELITE_CASKET_MODEL = 966

local casketGen = 0   -- bumped per spawn; lets a reused casket slot invalidate a prior generation's leaked timers
local nmGen     = 0   -- bumped per NM spawn; gives each pop's DEATH listener a unique name (reused slots)
local function spawnEliteCasket(owner, zoneObj, pos, r)
    local caskets = zoneObj:queryEntitiesByName('Treasure_Casket') or {}
    if #caskets == 0 then
        return nil                                  -- zone has no casket entities; caller falls back
    end

    -- grab a free casket slot (same scheme the native casket system uses: baseId .. baseId+15)
    local baseId = caskets[1]:getID()
    local npc
    for i = baseId, baseId + 15 do
        local c = GetNPCByID(i)
        if c and c:getLocalVar(CASKET_STATUS) == 0 then
            npc = c
            break
        end
    end
    if not npc then
        return nil                                  -- all slots busy; caller falls back
    end

    npc:clearTimerQueue()   -- CRITICAL: drop any leaked timer from a PREVIOUS reward on this reused
                            -- casket slot. Native removeChest() clears the queue before reuse; our
                            -- claim/expiry path did not, so a prior pop's 300s expiry timer fired
                            -- mid-fight on the NEXT reward and wiped its [elite]aug -> the claim then
                            -- fell through to the native casket handler and returned the gear
                            -- UNAUGMENTED while the examine echo still showed augments. (repeatability bug)
    npc:resetLocalVars()
    npc:setLocalVar('[caskets]PARTYID',   owner:getLeaderID())  -- only the owner may open it
    npc:setLocalVar('[caskets]MOBLVL',    E.tierLevel[r.tier] or 20)
    npc:setLocalVar('[caskets]LOCKED',    0)        -- blue casket, no combination minigame
    npc:setLocalVar('[caskets]LOOT_TYPE', 2)        -- ITEM
    npc:setLocalVar('[caskets]ITEM1',     r.gearId) -- previewed in the "Take this item?" menu
    npc:setLocalVar('[caskets]ITEM2',     0)
    npc:setLocalVar('[caskets]ITEM3',     0)
    npc:setLocalVar('[caskets]ITEM4',     0)
    npc:setLocalVar('[caskets]ITEMS_SET', 1)        -- stop getDrops() rolling random casket loot
    npc:setLocalVar(CASKET_STATUS,        1)        -- SPAWNED_CLOSED
    npc:setLocalVar('[caskets]SPAWNTIME', GetSystemTime())

    -- Roll the reward's augments ONCE now and store them, so the examine-time preview and the
    -- hand-over are identical (no re-roll at claim). pw = packed power (exdata), sv = shown value.
    casketGen = casketGen + 1
    local gen = casketGen
    npc:setLocalVar('[elite]aug',    1)
    npc:setLocalVar('[elite]gen',    gen)
    npc:setLocalVar('[elite]gearId', r.gearId)
    local rolled = E.rollAugments(r.tier, r.isRandom, r.isWeapon)
    npc:setLocalVar('[elite]naug',   #rolled)
    for i, a in ipairs(rolled) do
        local power, shown = packAug(a.id, a.value)
        npc:setLocalVar('[elite]id' .. i, a.id)
        npc:setLocalVar('[elite]pw' .. i, power)
        npc:setLocalVar('[elite]sv' .. i, shown)
    end

    npc:setAnimation(0)
    npc:setAnimationSub(4)                           -- closed-chest pose (matches native caskets)
    npc:setPos(pos.x, pos.y, pos.z, pos.rot or 0)
    npc:setStatus(xi.status.NORMAL)
    npc:setUntargetable(false)
    npc:hideName(false)
    npc:entityAnimationPacket(xi.animationString.STATUS_VISIBLE)
    npc:setModelId(ELITE_CASKET_MODEL)   -- 966 brown look / 965 blue; LOCKED stays 0 (no combo minigame)

    -- retail caskets expire if left unopened. Guarded by generation: a reused casket slot gets a new
    -- [elite]gen, so a leaked expiry timer from a PRIOR reward (if clearTimerQueue ever misses) sees a
    -- mismatched gen and no-ops instead of wiping the current reward.
    npc:timer((E.rules.chestTimeout or 300) * 1000, function(c)
        if c:getLocalVar('[elite]gen') == gen and c:getLocalVar('[elite]aug') == 1 then
            c:clearTimerQueue()
            c:setUntargetable(true)
            c:setStatus(xi.status.DISAPPEAR)
            c:resetLocalVars()
        end
    end)

    return npc
end

-- Read the augments stored on an elite casket at spawn. Returns packed (for exdata) and shown
-- (for the examine-preview and the claim echo) so both always match what the item will carry.
local function readStoredAugs(chest)
    local n = chest:getLocalVar('[elite]naug')
    local packed, shown = {}, {}
    for i = 1, n do
        local id = chest:getLocalVar('[elite]id' .. i)
        packed[#packed + 1] = { id = id, value = chest:getLocalVar('[elite]pw' .. i) }
        shown[#shown + 1]   = { id = id, value = chest:getLocalVar('[elite]sv' .. i) }
    end
    return packed, shown
end

-- Deliver the AUGMENTED item when an elite casket's item is chosen, then clear the casket.
local function eliteCasketFinish(player, option, chest)
    local subOption = bit.band(bit.rshift(option, 16), 0x3)   -- 1 = obtain, 2 = decline, 0 = none
    if subOption ~= 1 then
        return                                        -- player declined; leave the casket
    end
    if chest:getLocalVar('[elite]aug') ~= 1 then
        return
    end
    if player:getFreeSlotsCount() == 0 then
        tell(player, 'Make room in your bags, then examine the casket again.')
        return
    end

    local packed, shown = readStoredAugs(chest)
    local ok = player:addItem({
        id             = chest:getLocalVar('[elite]gearId'),
        silent         = false,
        exdata         =
        {
            augmentKind    = xi.augment.kind.HAS_AUGMENTS,
            augmentSubKind = xi.augment.subKind.STANDARD,
            augments       = packed,
        },
    })

    if ok then
        tell(player, 'Elite Training reward: your item returns AUGMENTED -- ' .. augString(shown))
        chest:setLocalVar('[elite]aug', 0)            -- claimed; stop the expiry from re-messaging
        chest:clearTimerQueue()                       -- drop this casket's own pending expiry timer on claim (native pattern)
        chest:setUntargetable(true)
        chest:entityAnimationPacket(xi.animationString.STATUS_DISAPPEAR)
        chest:timer(2000, function(c)
            c:setStatus(xi.status.DISAPPEAR)
            c:resetLocalVars()
        end)
    end
end

-- Wrap the stock casket event-finish via the module-override framework (module_utils): this is
-- applied AFTER the lazily-required casket global exists and chains cleanly with other casket
-- overrides. Inside the override, `super` is the original handler (injected by applyOverride).
-- Our elite caskets (flagged [elite]aug) deliver the item AUGMENTED; every other casket defers.
local eliteCasketModule = Module:new('elite_training_caskets')
eliteCasketModule:addOverride('xi.caskets.onEventFinish', function(player, csid, option, npc)
    local chest = player:getEventTarget()
    if chest and chest:getLocalVar('[elite]aug') == 1 then
        return eliteCasketFinish(player, option, chest)
    end
    return super(player, csid, option, npc)
end)

-- Preview the augments when an elite casket is examined. The native casket event can only show the
-- item's NAME (its params are item IDs, and the augmented-item preview is an Abyssea-Pyxis-only event
-- flow), so we surface the exact augments as a line of text just as the "Take this item?" menu opens.
eliteCasketModule:addOverride('xi.caskets.onTrigger', function(player, npc)
    if npc:getLocalVar('[elite]aug') == 1 and npc:getLocalVar('[caskets]SPAWNSTATUS') ~= 0 then
        local _, shown = readStoredAugs(npc)
        tell(player, 'This casket holds your reward, AUGMENTED -- ' .. augString(shown))
    end
    return super(player, npc)   -- native startEvent opens the "Take this item?" menu
end)

-- Suppress the ambient "casket on any mob death" for our Elite NMs. The native spawn_casket mixin
-- (scripts/mixins/spawn_casket.lua) adds a DEATH listener that calls xi.caskets.spawnCasket on EVERY
-- mob kill WITHOUT checking our [elite]nm tag, so an elite kill was dropping a second, random blue
-- casket on top of the elite reward (Joe got a Selbina Butter). xi.caskets.spawnCasket is the single
-- function every casket-spawn path funnels through (the mixin, extra_caskets, casket_tweaks), so
-- guarding it here makes all of them respect the tag. Our own reward casket drives Treasure_Casket
-- entities directly and never calls this, so it is unaffected. NOTE: mob is arg 2 -- read the tag off
-- the DYING mob, not the player; and return super(...) so any value the mixin expects passes through.
eliteCasketModule:addOverride('xi.caskets.spawnCasket', function(player, mob, x, y, z, r)
    if mob and mob:getLocalVar('[elite]nm') == 1 then
        return  -- elite NM: it delivers its own reward casket; no ambient casket
    end
    return super(player, mob, x, y, z, r)
end)

-----------------------------------
-- reward chest (gil/seal, and gear fallback): a simple chest examined to claim the reward
-----------------------------------
local function spawnRewardChest(owner, zoneObj, pos, r)
    -- GEAR -> real treasure casket with the native preview; fall through only if no slot is free
    if r.mode == 'gear' then
        if spawnEliteCasket(owner, zoneObj, pos, r) then
            tell(owner, 'A treasure casket appeared where the NM fell -- examine it to claim your reward.')
            return
        end
    end

    local ownerId = owner:getID()

    local chest = zoneObj:insertDynamicEntity({
        objtype              = xi.objType.NPC,
        name                 = 'Treasure_Chest',
        packetName           = 'Treasure Chest',
        x                    = pos.x,
        y                    = pos.y,
        z                    = pos.z,
        rotation             = pos.rot or 0,
        look                 = E.chestModelId,
        widescan             = 0,
        releaseIdOnDisappear = true,
        onTrigger = function(playerArg, chestNpc)
            if playerArg:getID() ~= ownerId then
                tell(playerArg, 'This Elite Training chest is not yours.')
                return
            end
            if chestNpc:getLocalVar('opened') == 1 then
                return
            end
            if deliverReward(playerArg, r) then
                chestNpc:setLocalVar('opened', 1)
                chestNpc:setStatus(xi.status.INVISIBLE)
            else
                tell(playerArg, 'Make room in your bags, then examine the chest again.')
            end
        end,
    })

    if not chest then
        deliverReward(owner, r)  -- never lose the reward if the chest cannot spawn
        tell(owner, 'Your Elite Training reward was delivered directly.')
        return
    end

    chest:setModelId(E.chestModelId)

    -- the chest vanishes if left unopened (retail chests expire)
    chest:timer((E.rules.chestTimeout or 300) * 1000, function(c)
        if c and c:getLocalVar('opened') ~= 1 then
            c:setStatus(xi.status.INVISIBLE)
        end
    end)

    tell(owner, 'A treasure chest appeared where the NM fell -- examine it to claim your reward.')
end

-----------------------------------
-- the trade handler, called from the Field Parchment (???) onTrade
-----------------------------------
xi.regime.bookOnTrade = function(player, npc, trade)
    local zoneId = player:getZoneID()
    local z      = E.zone[zoneId]
    if not z then
        return false  -- not an Elite zone; nothing to do
    end

    local tier = z.tier
    local gil  = trade:getGil()

    -- Classify by WHAT THE TRADE CONTAINS, never by slot count. GIL occupies a trade slot and
    -- trade:getItem() returns a gil pseudo-item, so a gil-only trade still reports a slot/item --
    -- which is why trading only gil used to fall into the gear path and report "cannot be
    -- augmented". So: look for a real piece of equipment (ARMOR/WEAPON, not a Beastmen's Seal)
    -- first, then seals, then gil.
    local mode, gearItem, gearId, sealQty
    local sealOffered = trade:getItemQty(BEASTMENS_SEAL)

    for slot = 0, trade:getSlotCount() - 1 do
        local it = trade:getItem(slot)
        if it and it:getID() ~= 0 and it:getID() ~= BEASTMENS_SEAL
            and (it:isType(xi.itemType.WEAPON) or it:isType(xi.itemType.ARMOR)) then
            gearItem = it
            gearId   = it:getID()
            break
        end
    end

    if gearItem then
        mode = 'gear'
    elseif sealOffered > 0 then
        mode    = 'seal'
        sealQty = sealOffered          -- consume exactly what's traded (over-cap is rejected below)
    elseif gil > 0 then
        mode = 'gil'
    else
        return false  -- not a recognised elite trade; let anything else handle it
    end

    -- gear eligibility first (before charging anything)
    if mode == 'gear' then
        local ok, why = gearEligible(gearItem, z.equipLvl)
        if not ok then
            tell(player, why or 'That item cannot be used here.')
            return true
        end
    end

    -- seal cap: reject an over-cap trade outright (clearer than silently returning the excess, which
    -- made it look like nothing was deducted). Player re-trades within the cap.
    if mode == 'seal' then
        local cap = E.sealCapFor(z)
        if sealOffered > cap then
            tell(player, string.format('Elite Training here accepts at most %d Beastmen\'s Seal%s per regime -- trade %d or fewer.',
                cap, cap == 1 and '' or 's', cap))
            return true
        end
    end

    -- must hold an active Elite Training regime for THIS area, purchased at the Field Manual.
    -- The tab cost is charged there (retail-style "buy the regime"); the parchment only REDEEMS
    -- it -- so a player sees their tabs drop at the book, which is the confirmation they expect.
    if player:getCharVar(activeVar(zoneId)) ~= 1 then
        tell(player, 'You have no active Elite Training regime for this area.')
        tell(player, string.format('Buy "%s" at the Field Manual first, then trade here.', E.tier[tier].name))
        return true
    end

    -- template for this zone's NM family
    local tmpl = E.template[z.family]
    if not tmpl then
        tell(player, 'Elite Training is misconfigured here (no NM template for ' .. tostring(z.family) .. ').')
        return true
    end

    -- commit: consume the offering, then spend the regime (one NM per purchase).
    -- NOTE: confirmTrade() ONLY removes items that were first confirmed via confirmItem() -- this is
    -- how npcUtil.tradeHas works (it confirmItem's every needed item before the caller confirmTrade's).
    -- So BOTH seals AND gear must be confirmItem'd here, or the traded item is left in the bag and the
    -- reward casket then hands back an augmented copy -> the item duplicates. (Gil is not a slot item;
    -- confirmTrade takes it, and the gil path hands back anything above this zone's cap.)
    if mode == 'seal' then
        trade:confirmItem(BEASTMENS_SEAL, sealOffered)
    elseif mode == 'gear' then
        trade:confirmItem(gearId, 1)   -- consume the traded gear (without this it dupes)
    end
    player:confirmTrade()
    if mode == 'gil' then
        local kept = math.min(gil, E.gilCapFor(z))
        if gil > kept then
            player:addGil(gil - kept)                 -- refund the over-cap overage immediately
        end
    end
    if not E.rules.keepRegimeOnRedeem then
        player:setCharVar(activeVar(zoneId), 0)   -- one pop per purchase (disabled in test mode)
    end

    local reward =
    {
        mode     = mode,
        gearId   = gearId,
        tier     = tier,
        isRandom = isRandomMode(player),
        isWeapon = (mode == 'gear' and gearItem ~= nil and gearItem:isType(xi.itemType.WEAPON)) or false,
        sealQty  = sealQty,
        gil      = gil,
        gilCap   = E.gilCapFor(z),
    }

    local resolved = false  -- guards win vs. timeout

    -- Retail-style: the Field Parchment vanishes while the NM is up and returns a short while after
    -- it dies (or immediately if the fight is aborted). `npc` here IS the parchment.
    local function hideParchment()
        npc:setUntargetable(true)
        npc:setStatus(xi.status.DISAPPEAR)
        npc:entityAnimationPacket(xi.animationString.STATUS_DISAPPEAR)
    end
    local function showParchment()
        npc:setStatus(xi.status.NORMAL)
        npc:setUntargetable(false)
        npc:entityAnimationPacket(xi.animationString.STATUS_VISIBLE)
    end

    local function refund()
        -- never eat the offering on a failed/aborted fight -- hand back exactly what we consumed
        if mode == 'gear' then
            player:addItem(gearId)
        elseif mode == 'seal' then
            player:addItem(BEASTMENS_SEAL, sealQty)
        elseif mode == 'gil' then
            player:addGil(math.min(gil, E.gilCapFor(z)))   -- the kept (post-overage) amount
        end
        player:setCharVar(activeVar(zoneId), 1)        -- give the purchased regime back; retry allowed
        showParchment()                                -- fight aborted: bring the parchment back now
    end

    -- spawn the Elite NM dynamically, cloning its family template (no SQL, no restart)
    local zoneObj        = player:getInstance() or player:getZone()
    local lvl            = E.tierLevel[tier] or 20
    local px, py, pz, pr = npc:getXPos(), npc:getYPos(), npc:getZPos(), npc:getRotPos()

    -- Reward handler. IMPORTANT: this is attached via nm:addListener('DEATH', ...) with a UNIQUE name
    -- AFTER spawn (below) -- NOT via the insertDynamicEntity `onMobDeath` field. That field proved
    -- UNRELIABLE on a reused dynamic-entity slot: it fired on the FIRST elite pop in a zone but was
    -- silently skipped on the SECOND (the NM died -- the native spawn_casket mixin's own DEATH listener
    -- still fired -- but our field callback never ran, so the gear was consumed with no reward casket).
    -- The mixin uses addListener and fires every pop; mirroring it with a per-pop name fixes the repeat bug.
    local function onEliteNMDeath(mobArg, playerArg)
        if resolved then return end
        resolved = true
        -- GEAR needs the casket (it shows the augmented-item preview). GIL/SEAL have nothing to
        -- preview, so pay them out DIRECTLY and reliably here. Only fall back to a chest if the seal
        -- payout can't fit in the player's bags right now.
        if reward.mode == 'gear' then
            spawnRewardChest(player, zoneObj, mobArg:getPos(), reward)
        elseif not deliverReward(player, reward) then
            spawnRewardChest(player, zoneObj, mobArg:getPos(), reward)  -- bags full: claim via chest
        end
        npc:timer((E.rules.parchmentReturnDelay or 60) * 1000, function() showParchment() end)
    end

    local nm = zoneObj:insertDynamicEntity({
        objtype               = xi.objType.MOB,
        allegiance            = xi.allegiance.MOB,
        name                  = z.nm,
        x                     = px,
        y                     = py,
        z                     = pz,
        rotation              = pr,
        groupId               = tmpl.group,
        groupZoneId           = tmpl.zone,
        minLevel              = lvl,
        maxLevel              = lvl,
        releaseIdOnDisappear  = true,
        specialSpawnAnimation = true,
    })

    if not nm then
        refund()
        tell(player, 'The Elite NM could not be spawned; your trade was refunded.')
        return true
    end

    nm:setSpawn(px, py, pz, pr)
    nm:setLocalVar('[elite]nm', 1)   -- mark so the ambient "casket on any kill" systems skip this NM
    nm:setMobMod(xi.mobMod.NO_DROPS, 1)
    nm:spawn()
    nmGen = nmGen + 1
    nm:addListener('DEATH', 'ELITE_REWARD_' .. nmGen, onEliteNMDeath)  -- RELIABLE per-pop death hook (see note above)
    nm:updateClaim(player)        -- the fight is yours
    nm:addEnmity(player, 1, 1000) -- make sure it engages the trader at once
    hideParchment()               -- NM is up: hide the parchment until ~60s after it dies

    -- time limit: despawn + refund if it is still alive when the clock runs out
    nm:timer(E.rules.timeLimit * 1000, function(mobArg)
        if resolved then return end
        if mobArg and mobArg:isAlive() then
            resolved = true
            refund()
            tell(player, 'Time expired -- the Elite NM vanished. Your trade was refunded.')
            DespawnMob(mobArg:getID())
        end
    end)

    tell(player, string.format('Elite Training: %s has appeared! Defeat it within %d minutes.',
        z.nm, math.floor(E.rules.timeLimit / 60)))
    return true
end

-----------------------------------
-- the Field Parchment (???): generic flavour text, shown when you examine it.
-- Each zone's scripts/zones/<Zone>/npcs/Field_Parchment.lua routes onTrigger here and onTrade
-- to xi.regime.bookOnTrade (the native Field Parchment NPC already exists in every FoV zone's
-- npcs.yaml; it simply had no script until this build).
-----------------------------------
xi.regime.eliteParchmentOnTrigger = function(player, npc)
    tell(player, '[ Fields of Valor -- Elite Training ]')
    tell(player, 'Trade Beastmen\'s Seals, gil, or a piece of equipment here to begin a regime.')
    tell(player, 'Defeat the notorious monster that appears, then open its treasure chest for the reward.')
end

-----------------------------------
-- the Field Manual (BUY step).
-- Native scripts/globals/regimes.lua leaves the elite finish-options unhandled
-- ("TODO: implement elite training" -- options 36/52/68/84/100/116/132/148). We intercept those
-- at the book: charge that chapter's tabs and record an active regime for this area, then send the
-- player to the Field Parchment (???) to redeem it. Everything else defers to the stock handler.
-----------------------------------
xi.regime.eliteAccept = function(player, tier)
    local zoneId = player:getZoneID()
    local z      = E.zone[zoneId]
    if not z then
        tell(player, 'Elite Training is not offered in this area.')
        return
    end

    -- each Field Manual offers only its own area's chapter; steer the player to the right one
    if tier ~= z.tier then
        tell(player, string.format('This area offers Elite Training: %s. Please select that regime.', E.tier[z.tier].name))
        return
    end

    local cost = E.tier[tier].tabs
    local tabs = player:getCurrency('valor_point')
    if tabs < cost then
        tell(player, string.format('You need %d tabs for Elite Training: %s (you have %d).', cost, E.tier[tier].name, tabs))
        return
    end

    player:delCurrency('valor_point', cost)
    player:setCharVar(activeVar(zoneId), 1)   -- regime for THIS area is now bought; redeem at its parchment

    tell(player, '[ Fields of Valor -- Elite Training ]')
    tell(player, string.format('Regime accepted: %s. %d tabs spent (%d remaining).', E.tier[tier].name, cost, tabs - cost))
    tell(player, 'Now trade equipment, gil, or Beastmen\'s Seals to the nearby Field Parchment (???) to spawn the notorious monster.')
end

-- Install the interceptor over the stock event-finish handler (loaded first, from globals).
do
    local nativeBookOnEventFinish = xi.regime.bookOnEventFinish
    xi.regime.bookOnEventFinish = function(player, option, regimeType)
        if regimeType == xi.regime.type.FIELDS and E.optionToTier then
            local masked = bit.band(option, 0x7FFFFFFF)
            local tier   = E.optionToTier[masked]
            if tier ~= nil then
                return xi.regime.eliteAccept(player, tier)
            end
        end
        return nativeBookOnEventFinish(player, option, regimeType)
    end
end
