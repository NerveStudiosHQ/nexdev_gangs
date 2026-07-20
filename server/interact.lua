-- Server arbitration for player-on-player interactions. The server owns who
-- is carrying/escorting whom and which trunk holds whom; clients only do the
-- world work (attach, anims) after approval. Restraint state (dead / cuffed /
-- hands-up) is checked on the acting client — anims and death replicate —
-- while distance, occupancy and rate limits are enforced here.
--   carriers[src]    = { victim = src, mode = 'carry'|'escort' }
--   heldBy[victim]   = carrier src
--   trunks[netId]    = victim src
--   inTrunk[victim]  = netId
local carriers = {}
local heldBy   = {}
local trunks   = {}
local inTrunk  = {}

local function isBusy(src)
    return carriers[src] ~= nil or heldBy[src] ~= nil or inTrunk[src] ~= nil
end

local function vehicleFromNetId(netId)
    if type(netId) ~= 'number' then return nil end
    local ok, ent = pcall(NetworkGetEntityFromNetworkId, netId)
    if not ok or not ent or ent == 0 or not DoesEntityExist(ent) then return nil end
    if GetEntityType(ent) ~= 2 then return nil end -- vehicles only
    return ent
end

local function gangAllowed(src)
    if not Config.Interact.GangOnly then return true end
    return Gangs.GangIdOf(src) ~= nil
end

--- Ends a carry/escort pair from either side. Notifies both clients.
local function releaseHeld(carrier)
    local hold = carriers[carrier]
    if not hold then return end
    carriers[carrier] = nil
    heldBy[hold.victim] = nil
    TriggerClientEvent('nexdev_gangs:client:held', hold.victim, nil)
    TriggerClientEvent('nexdev_gangs:client:carryEnded', carrier)
end

local function clearTrunkState(netId, victim)
    trunks[netId] = nil
    inTrunk[victim] = nil
    local veh = vehicleFromNetId(netId)
    if veh then
        Entity(veh).state:set('trunkOccupant', nil, true)
    end
end

-- ── Carry / escort ──────────────────────────────────────────────────────────
Callback.Register('interact:start', function(src, payload)
    if type(payload) ~= 'table' or type(payload.target) ~= 'number' then
        return { ok = false, error = 'bad_request' }
    end
    local mode = payload.mode
    if mode ~= 'carry' and mode ~= 'escort' then return { ok = false, error = 'bad_request' } end
    if mode == 'carry' and not Config.Interact.CarryEnabled then return { ok = false, error = 'bad_request' } end
    if mode == 'escort' and not Config.Interact.EscortEnabled then return { ok = false, error = 'bad_request' } end
    if not Util.RateLimit(src, 'interact', 500) then return { ok = false, error = 'slow_down' } end
    if not gangAllowed(src) then return { ok = false, error = 'no_gang' } end

    local target = payload.target
    if target == src or not GetPlayerName(target) then return { ok = false, error = 'bad_request' } end
    if isBusy(src) or isBusy(target) then return { ok = false, error = 'busy' } end
    if Util.PlayerGap(src, target) > Config.Interact.MaxTargetDistance then
        return { ok = false, error = 'too_far' }
    end

    carriers[src] = { victim = target, mode = mode }
    heldBy[target] = src
    TriggerClientEvent('nexdev_gangs:client:held', target, src, mode)
    Util.Debug(('%s: %d -> %d'):format(mode, src, target))
    return { ok = true }
end)

Callback.Register('interact:stop', function(src, _)
    releaseHeld(src)
    return { ok = true }
end)

-- ── Trunk ───────────────────────────────────────────────────────────────────
Callback.Register('interact:trunkPut', function(src, payload)
    if type(payload) ~= 'table' or type(payload.target) ~= 'number' then
        return { ok = false, error = 'bad_request' }
    end
    if not Config.Interact.TrunkEnabled then return { ok = false, error = 'bad_request' } end
    if not Util.RateLimit(src, 'interact', 500) then return { ok = false, error = 'slow_down' } end
    if not gangAllowed(src) then return { ok = false, error = 'no_gang' } end

    local target = payload.target
    if target == src or not GetPlayerName(target) then return { ok = false, error = 'bad_request' } end

    local veh = vehicleFromNetId(payload.netId)
    if not veh then return { ok = false, error = 'no_vehicle' } end
    local netId = payload.netId
    if trunks[netId] then return { ok = false, error = 'trunk_occupied' } end
    if Util.PlayerEntityGap(src, veh) > Config.Interact.MaxVehicleDistance then
        return { ok = false, error = 'too_far' }
    end

    -- Either the victim is being carried by the requester (attached, so no
    -- distance check between them), or they are free-standing nearby.
    local hold = carriers[src]
    local carryingTarget = hold and hold.victim == target
    if not carryingTarget then
        if isBusy(target) then return { ok = false, error = 'busy' } end
        if Util.PlayerGap(src, target) > Config.Interact.MaxTargetDistance then
            return { ok = false, error = 'too_far' }
        end
    else
        releaseHeld(src)
    end
    if inTrunk[target] then return { ok = false, error = 'busy' } end

    trunks[netId] = target
    inTrunk[target] = netId
    Entity(veh).state:set('trunkOccupant', target, true)
    TriggerClientEvent('nexdev_gangs:client:trunk', target, netId)
    Util.Debug(('trunk: %d -> veh %d'):format(target, netId))
    return { ok = true }
end)

Callback.Register('interact:trunkOut', function(src, payload)
    if type(payload) ~= 'table' or type(payload.netId) ~= 'number' then
        return { ok = false, error = 'bad_request' }
    end
    if not Util.RateLimit(src, 'interact', 500) then return { ok = false, error = 'slow_down' } end

    local netId = payload.netId
    local victim = trunks[netId]
    if not victim then return { ok = false, error = 'trunk_empty' } end

    local veh = vehicleFromNetId(netId)
    if veh and Util.PlayerEntityGap(src, veh) > Config.Interact.MaxVehicleDistance then
        return { ok = false, error = 'too_far' }
    end

    clearTrunkState(netId, victim)
    TriggerClientEvent('nexdev_gangs:client:trunk', victim, nil)
    return { ok = true }
end)

-- Victim frees themselves: allowed when escape is enabled, or unconditionally
-- when the vehicle no longer exists server-side (despawned/destroyed) so
-- nobody stays soft-locked in a ghost trunk.
Callback.Register('interact:trunkEscape', function(src, _)
    local netId = inTrunk[src]
    if not netId then return { ok = false } end
    local veh = vehicleFromNetId(netId)
    if veh and not Config.Interact.TrunkEscape.Enabled then return { ok = false } end
    clearTrunkState(netId, src)
    TriggerClientEvent('nexdev_gangs:client:trunk', src, nil)
    return { ok = true }
end)

-- ── Cleanup ─────────────────────────────────────────────────────────────────
AddEventHandler('playerDropped', function()
    local src = source

    releaseHeld(src) -- src was carrying someone

    local carrier = heldBy[src] -- src was being carried
    if carrier then
        heldBy[src] = nil
        carriers[carrier] = nil
        TriggerClientEvent('nexdev_gangs:client:carryEnded', carrier)
    end

    local netId = inTrunk[src] -- src was in a trunk
    if netId then
        clearTrunkState(netId, src)
    end
end)
