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
    -- Allow players to found gangs from the panel. When false only invites
    -- into existing gangs work (seed gangs via server console: gangs_create).
    Enabled         = true,
    Cost            = 5000,
    PayFrom         = 'cash', -- 'cash' | 'bank'
    TryBankFallback = true,
    NameMin         = 3,
    NameMax         = 24,
    TagMin          = 2,
    TagMax          = 5,
}

-- Rank ladder, lowest first. The LAST entry is the boss rank — exactly one
-- member (the founder) holds it and it cannot be granted via promote.
-- Permissions: invite, kick, promote (covers demote), disband (boss-only by
-- convention, but configurable).
Config.Ranks = {
    { name = 'Recruit',   perms = {} },
    { name = 'Member',    perms = {} },
    { name = 'Enforcer',  perms = { invite = true } },
    { name = 'Underboss', perms = { invite = true, kick = true, promote = true } },
    { name = 'Boss',      perms = { invite = true, kick = true, promote = true, disband = true } },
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

    -- Victim can hold E to break out of a trunk.
    TrunkEscape = {
        Enabled     = true,
        HoldSeconds = 8,
    },
}

-- Returns true when `ped` (another player's ped) counts as restrained.
-- Runs CLIENT SIDE on the acting player. Extend for your cuff resource.
Config.IsRestrained = function(serverId, ped)
    if IsEntityDead(ped) or IsPedDeadOrDying(ped, true) then return true end

    -- Common handcuff state bags (qb-policejob / qbx / wasabi / ox flavors).
    local ps = Player(serverId).state
    if ps.isCuffed or ps.cuffed or ps.ishandcuffed or ps.handcuffed then return true end

    -- Cuffed / hands-up animations.
    if IsEntityPlayingAnim(ped, 'mp_arresting', 'idle', 3) then return true end
    if IsEntityPlayingAnim(ped, 'missminuteman_1ig_2', 'handsup_base', 3) then return true end
    if IsEntityPlayingAnim(ped, 'random@mugging3', 'handsup_standing_base', 3) then return true end

    return false
end
