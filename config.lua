Config = {}

-- ═══════════════════════════════════════════════════════════════════════════
-- FRAMEWORK
-- ═══════════════════════════════════════════════════════════════════════════
-- 'auto' detects qbx_core > qb-core > es_extended at runtime.
Config.Framework = 'auto' -- 'auto' | 'esx' | 'qb' | 'qbx'

Config.Debug = false

Config.CurrencySymbol = '$'

-- Command / keybind that opens the gang panel. Players can rebind the key in
-- GTA settings > Key Bindings > FiveM.
Config.OpenCommand = 'gang'
Config.OpenKey     = 'F7' -- '' disables the default binding

-- Staff panel (create gangs with an RGB color picker, recolor, disband).
-- Opening is validated server side against the ace `nexdev_gangs.admin`.
Config.AdminCommand = 'gangadmin'

-- The panel plays as a tablet: prop in hand + animation while it is open.
Config.Tablet = {
    Enabled = true,
    Prop    = 'prop_cs_tablet',

    -- Which skin the panel wears. All eight ship with the resource — this only
    -- picks the one the UI renders, and every tab works the same in each.
    --   'blacksite'  — dark tactical firmware. Amber on near-black, dense rows.
    --                  The default.
    --   'syndicate'  — frosted glass over a lit gradient. Rounded and airy.
    --   'burner'     — stolen hardware. Green phosphor CRT with scanlines.
    --   'vice'       — purple neon. Violet-black glass, hot magenta signage with
    --                  a real bloom and a cold cyan reflection.
    --   'money'      — black and gold. Obsidian and brushed brass, champagne
    --                  accent, serif headings. A private bank, not a casino.
    --   'broadsheet' — the light one. Warm off-white paper, ink-black serif and
    --                  a deep navy accent. Calm and editorial.
    --   'oldblood'   — oxblood and charcoal. Leather and brass, heavy and quiet,
    --                  nothing glows.
    --   'drydock'    — bead-blasted steel. Cold blue-grey glass with arc-light
    --                  cyan readouts and chunky machined hardware.
    Theme = 'blacksite',

    -- Power-on / power-off sequences: a loading cogwheel with the device's own
    -- startup and shutdown copy, styled to whichever Theme is set above. ESC
    -- runs the shutdown (there is no close button — that is deliberate).
    -- Set false for an instant open and close with no ceremony.
    Boot = true,

    -- Device PIN. When true, a character opening the tablet for the first time
    -- is walked through setup and picks their own code; after that the tablet
    -- asks for it on every open. The PIN is stored per CHARACTER (it survives
    -- joining, leaving and disbanding gangs) and is checked on the SERVER — the
    -- panel data is not sent until it matches, so a locked tablet really is
    -- locked.
    --
    -- It is an in-character device code, not a credential: four digits, stored
    -- as entered so staff can reset it with `gangs_pin_reset <serverId>`. Tell
    -- players not to reuse a PIN that means anything to them in real life.
    Lock            = false,
    PinLength       = 4,   -- 4–8 digits
    MaxPinFails     = 5,   -- wrong entries before the device locks out
    LockoutSeconds  = 300, -- how long it stays locked out
}

-- ═══════════════════════════════════════════════════════════════════════════
-- GANGS (all rules enforced SERVER SIDE)
-- ═══════════════════════════════════════════════════════════════════════════
Config.Gang = {
    MaxMembers    = 20,
    -- Seconds an invite stays valid.
    InviteExpiry  = 120,
    -- Max distance (m) between inviter and invitee at the moment of inviting.
    InviteRadius  = 5.0,
}

Config.Creation = {
    -- When false (the default) players cannot found gangs themselves — only
    -- admins create them: `gangs_create <serverId> <tag> <name...>` from the
    -- server console / txAdmin, or in game with the ace permission
    -- `nexdev_gangs.admin` (e.g. add_ace group.admin nexdev_gangs.admin allow).
    Enabled         = false,
    Cost            = 5000,
    PayFrom         = 'cash', -- 'cash' | 'bank'
    TryBankFallback = true,
    NameMin         = 3,
    NameMax         = 24,
    TagMin          = 2,
    TagMax          = 5,
}

-- DEFAULT rank ladder, lowest first — copied into each gang at creation, and
-- from then on the boss edits their own gang's ranks (names, permissions,
-- add/remove) from the tablet's Ranks tab. The LAST entry is the boss rank.
-- Permission keys:
--   invite    invite players                kick      kick members
--   promote   promote/demote + callsigns?   disband   disband the gang
--   war       declare/accept/deny/surrender turf      claim/abandon turfs
--   deposit   deposit into the gang bank    withdraw  withdraw from the bank
--   logs      view the activity log         missions  start/abandon missions
--   contracts place/cancel contracts        manage    callsigns/notes/strikes
--   ranks     edit the rank ladder
Config.Ranks = {
    { name = 'Prospect',    perms = {} },
    { name = 'Member',      perms = { deposit = true } },
    { name = 'Veteran',     perms = { deposit = true, missions = true } },
    { name = 'Shot Caller', perms = { deposit = true, missions = true, invite = true, contracts = true } },
    { name = 'Enforcer',    perms = { deposit = true, missions = true, invite = true, contracts = true, kick = true, logs = true, manage = true } },
    { name = 'Underboss',   perms = { deposit = true, withdraw = true, missions = true, invite = true, contracts = true, kick = true, logs = true, manage = true, promote = true, war = true } },
    { name = 'Boss',        perms = { invite = true, kick = true, promote = true, disband = true, war = true, turf = true, deposit = true, withdraw = true, logs = true, missions = true, contracts = true, manage = true, ranks = true } },
}

-- ═══════════════════════════════════════════════════════════════════════════
-- BANK, REPUTATION, LOGS
-- ═══════════════════════════════════════════════════════════════════════════
Config.Bank = {
    -- Passive income per OWNED turf, credited to the gang bank in chunks.
    TurfIncomePerHour = 200,
    IncomeChunk       = 100,
    MaxTx             = 50, -- transaction history length
}

Config.Rep = {
    WarKill     = 5,   -- rep per war kill
    TurfCapture = 25,  -- rep for becoming a turf's owner
    -- Levels, lowest first. Each level above the first grants extra member
    -- slots on top of Config.Gang.MaxMembers.
    Levels = {
        { rep = 0,    name = 'Street Crew' },
        { rep = 150,  name = 'Hustlers' },
        { rep = 400,  name = 'Made Crew' },
        { rep = 900,  name = 'Syndicate' },
        { rep = 1800, name = 'Cartel' },
    },
    MemberSlotsPerLevel = 2,
}

Config.Log = {
    Max = 80, -- activity log entries kept per gang
}

-- ═══════════════════════════════════════════════════════════════════════════
-- MISSIONS & CONTRACTS (all validation SERVER SIDE)
-- ═══════════════════════════════════════════════════════════════════════════
Config.Missions = {
    Enabled     = true,
    Cooldown    = 300, -- seconds between missions per gang
    OfferRotate = 600, -- offered jobs reroll this often
    OfferCount  = 3,
    TimeLimit   = 900, -- seconds to finish a started mission
    -- Rewards are paid into the GANG BANK, rep to the gang.
    Types = {
        {
            id = 'delivery', label = 'Package run', rep = 10,
            desc = 'Pick up a package and get it across town.',
            reward = { min = 800, max = 1500 },
            pickups = { vec3(101.0, -1073.5, 29.4), vec3(1135.2, -982.3, 46.4), vec3(-1487.0, -378.3, 40.2), vec3(816.4, -2154.4, 29.6) },
            drops   = { vec3(1972.2, 3818.3, 33.4), vec3(2683.6, 3286.5, 55.2), vec3(-2196.7, 4289.4, 49.2), vec3(-421.3, 6136.2, 31.9) },
        },
        {
            id = 'cartheft', label = 'Boost a car', rep = 15,
            desc = 'Bring any car to the chop spot. No questions.',
            reward = { min = 1200, max = 2200 },
            drops = { vec3(868.5, -2969.3, 5.9), vec3(-449.9, -1693.3, 19.0), vec3(2340.5, 3049.5, 48.1) },
        },
        {
            id = 'extortion', label = 'Shake down a store', rep = 12,
            desc = 'Pay a store a visit and remind them who runs this block.',
            reward = { min = 600, max = 1200 },
            stores = { vec3(-48.5, -1757.5, 29.4), vec3(1163.4, -323.8, 69.2), vec3(-707.5, -914.3, 19.2), vec3(374.4, 325.6, 103.6), vec3(28.2, -1346.9, 29.5) },
            holdSeconds = 10,
        },
    },
}

Config.Contracts = {
    Enabled     = true,
    MinReward   = 1000,  -- escrowed from the placing gang's bank
    MaxOpen     = 15,    -- open contracts server-wide
    ExpiryHours = 24,    -- unclaimed contracts refund to the placer's bank
    Rep         = 20,    -- rep for the claiming gang
}

-- ═══════════════════════════════════════════════════════════════════════════
-- PLAYER INTERACTIONS (third eye)
-- ═══════════════════════════════════════════════════════════════════════════
Config.Interact = {
    CarryEnabled  = true,
    EscortEnabled = true,
    TrunkEnabled  = true,

    -- When true, the hostile options (carry / escort / trunk) only show for
    -- players that are in a gang. Gang panel + invites work regardless.
    GangOnly = true,

    -- When true, a player can only be escorted / carried / trunked while
    -- restrained: dead, handcuffed (state bag) or hands-up. See IsRestrained
    -- below. NOTE: restraint is checked on the acting client (anims and death
    -- replicate to nearby players); the server validates distance, occupancy
    -- and rate limits.
    RequireRestrained = true,

    MaxTargetDistance  = 3.0, -- m, player-to-player
    MaxVehicleDistance = 4.5, -- m, player-to-trunk

    -- When stashing a player you are holding (carry/escort), play the full
    -- sequence: walk to the boot, trunk pops, then the throw.
    --   'kidnap' — paired drag-into-van scene (random@kidnap_girl): both
    --              players play matching halves and stay aligned.
    --   'heave'  — simple bend-and-dump on the carrier only.
    --   false    — instant, no choreography.
    TrunkThrowAnim = 'kidnap',

    -- The kidnap scene was authored for TWO kidnappers: spawn a temporary
    -- NPC to play the second half so it looks like the original event.
    -- Model name, or false for no helper.
    TrunkThrowNpc = 'g_m_m_chicold_01',

    -- Victim can hold E to break out of a trunk.
    TrunkEscape = {
        Enabled     = true,
        HoldSeconds = 8,
    },

    -- Pulling a player out of a trunk takes them hostage: the victim is held
    -- from behind with the GTA hostage scene (anim@gangops@hostage@,
    -- perp_idle / victim_idle). Let them go with the keybind below, the
    -- "Release" third-eye option or /release, or stuff them straight back
    -- into a trunk.
    TrunkPullHostage = true,

    -- Keybinds while holding a hostage (each player can rebind them in GTA
    -- settings > Key Bindings > FiveM; '' = no default key). Release shoves
    -- them free, Kill executes them — both play the matching halves of the
    -- gangops hostage scene. KillEnabled = false disables executions and the
    -- kill keybind entirely. The release key also drops carried / escorted
    -- players.
    Hostage = {
        ReleaseKey  = 'G',
        KillKey     = 'H',
        KillEnabled = true,
    },

    -- Zipties: restrain a player where they stand. A ziptied player counts as
    -- restrained for carry/escort/trunk (state bag `nexdev_gangs_ziptied`), cannot use
    -- weapons or fight, and can only walk. Applying follows the same
    -- RequireRestrained rule above (hands-up / dead / cuffed), so the flow is
    -- "at gunpoint, hands up, then ziptie".
    Ziptie = {
        Enabled      = true,
        -- Inventory item required and consumed per use (qb / qbx / esx).
        -- false = no item needed.
        Item         = false, -- e.g. 'ziptie'
        ApplySeconds = 2.5,   -- progress time to apply
        CutSeconds   = 2.5,   -- progress time to cut someone free
        -- Victim can hold E to struggle free (not while carried / in a trunk).
        Escape = {
            Enabled     = true,
            HoldSeconds = 20,
        },
    },

    -- Bag over the head: blacks out the victim's screen and attaches a bag
    -- prop everyone can see (state bag `nexdev_gangs_bagged`).
    Bag = {
        Enabled      = true,
        Item         = false, -- e.g. 'headbag'; consumed on use
        ApplySeconds = 1.0,
        Prop         = 'prop_money_bag_01',
    },
}

-- ═══════════════════════════════════════════════════════════════════════════
-- TURFS & WARS (all rules enforced SERVER SIDE)
-- ═══════════════════════════════════════════════════════════════════════════
-- Each zone tracks influence per gang. Members standing inside a turf earn
-- influence on a server tick; gangs with nobody present decay. The gang with
-- the most influence (>= MinOwnInfluence) owns the turf. During an active war
-- presence gains against the owner are boosted and kills inside a turf steal
-- influence. The heat map lives on the tablet (Turf Map tab) and, optionally,
-- as colored radius blips on the pause-menu map.
Config.Turf = {
    Enabled = true,

    TickSeconds      = 60,   -- presence/decay tick
    PresencePerTick  = 2,    -- influence gained per tick with >= 1 member inside
    DecayPerTick     = 1,    -- influence lost per tick with nobody inside
    MaxInfluence     = 100,  -- per gang per turf
    MinOwnInfluence  = 25,   -- influence needed to count as owner
    WarPresenceBoost = 2.0,  -- presence multiplier while at war with the turf owner

    -- Colored radius blips on the pause-menu map: color per gang (stable
    -- hash into Colors), alpha scales with heat.
    Blips = {
        Enabled  = true,
        Colors   = { 1, 2, 3, 5, 17, 27, 29, 46 },
        MinAlpha = 40,
        MaxAlpha = 160,
    },

    War = {
        ProposalExpiryMinutes = 30,
        DurationMinutes       = 60,  -- active war auto-ends; 0 = until surrender
        CooldownMinutes       = 30,  -- between the same two gangs after a war/deny
        KillInfluence         = 6,   -- turf influence moved per war kill inside a zone
    },

    -- Player-claimed turfs: a member with the `turf` rank permission (the
    -- boss by default) claims a new turf from the tablet, centered on where
    -- they are standing. Claimed turfs are stored in the database alongside
    -- the configured zones and start owned by the claiming gang.
    Custom = {
        Enabled         = true,
        Radius          = 150.0, -- meters
        MaxPerGang      = 2,
        -- Minimum clear distance between a new turf's edge and any existing
        -- turf's edge.
        MinGap          = 100.0,
        Cost            = 2500,
        PayFrom         = 'cash', -- 'cash' | 'bank'
        TryBankFallback = true,
        NameMin         = 3,
        NameMax         = 24,
    },

    Zones = {
        { id = 'grove',       label = 'Grove Street',      coords = vec3(105.0, -1940.0, 21.0),   radius = 190.0 },
        { id = 'rancho',      label = 'Rancho',            coords = vec3(430.0, -1720.0, 29.0),   radius = 200.0 },
        { id = 'chamberlain', label = 'Chamberlain Hills', coords = vec3(-190.0, -1650.0, 33.0),  radius = 200.0 },
        { id = 'strawberry',  label = 'Strawberry',        coords = vec3(240.0, -1400.0, 31.0),   radius = 180.0 },
        { id = 'lamesa',      label = 'La Mesa',           coords = vec3(760.0, -950.0, 26.0),    radius = 220.0 },
        { id = 'vespucci',    label = 'Vespucci Beach',    coords = vec3(-1180.0, -1500.0, 4.0),  radius = 220.0 },
        { id = 'mirrorpark',  label = 'Mirror Park',       coords = vec3(1100.0, -640.0, 57.0),   radius = 200.0 },
        { id = 'vinewood',    label = 'East Vinewood',     coords = vec3(400.0, 100.0, 95.0),     radius = 230.0 },
        { id = 'sandy',       label = 'Sandy Shores',      coords = vec3(1850.0, 3680.0, 34.0),   radius = 300.0 },
        { id = 'paleto',      label = 'Paleto Bay',        coords = vec3(-230.0, 6200.0, 31.0),   radius = 280.0 },
    },
}

-- Returns true when `ped` (another player's ped) counts as restrained.
-- Runs CLIENT SIDE on the acting player. Extend for your cuff resource.
Config.IsRestrained = function(serverId, ped)
    if IsEntityDead(ped) or IsPedDeadOrDying(ped, true) then return true end

    -- Our own zipties, plus common handcuff state bags (qb-policejob / qbx /
    -- wasabi / ox flavors).
    local ps = Player(serverId).state
    if ps.nexdev_gangs_ziptied then return true end
    if ps.isCuffed or ps.cuffed or ps.ishandcuffed or ps.handcuffed then return true end

    -- Cuffed / hands-up animations.
    if IsEntityPlayingAnim(ped, 'mp_arresting', 'idle', 3) then return true end
    if IsEntityPlayingAnim(ped, 'missminuteman_1ig_2', 'handsup_base', 3) then return true end
    if IsEntityPlayingAnim(ped, 'random@mugging3', 'handsup_standing_base', 3) then return true end

    return false
end
