local carriers = {}
local heldBy   = {}
local trunks   = {}
local inTrunk  = {}
local ziptied  = {}
local bagged   = {}

local function isBusy(src)
    return carriers[src] ~= nil or heldBy[src] ~= nil or inTrunk[src] ~= nil
end

local function vehicleFromNetId(netId)
    if type(netId) ~= 'number' then return nil end
    local ok, ent = pcall(NetworkGetEntityFromNetworkId, netId)
    if not ok or not ent or ent == 0 or not DoesEntityExist(ent) then return nil end
    if GetEntityType(ent) ~= 2 then return nil end
    return ent
end

local function gangAllowed(src)
    if not Config.Interact.GangOnly then return true end
    return Gangs.GangIdOf(src) ~= nil
end

local function releaseHeld(carrier, endStyle)
    local hold = carriers[carrier]
    if not hold then return end
    carriers[carrier] = nil
    heldBy[hold.victim] = nil
    TriggerClientEvent('nexdev_gangs:client:held', hold.victim, nil, endStyle)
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

    local style = payload.style == 'kidnap' and 'kidnap' or nil

    trunks[netId] = target
    inTrunk[target] = netId
    Entity(veh).state:set('trunkOccupant', target, true)
    TriggerClientEvent('nexdev_gangs:client:trunk', target, netId, style)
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
    if Config.Interact.TrunkPullHostage and not isBusy(src) and not isBusy(victim) then
        carriers[src] = { victim = victim, mode = 'hostage' }
        heldBy[victim] = src
        TriggerClientEvent('nexdev_gangs:client:held', victim, src, 'hostage')
        Util.Debug(('hostage: %d -> %d'):format(src, victim))
        return { ok = true, hostage = true }
    end
    return { ok = true }
end)

Callback.Register('interact:hostageEnd', function(src, payload)
    local hold = carriers[src]
    if not hold or hold.mode ~= 'hostage' then return { ok = false } end
    if not Util.RateLimit(src, 'interact', 500) then return { ok = false, error = 'slow_down' } end
    local kill = type(payload) == 'table' and payload.kill == true
    local cfg = Config.Interact.Hostage
    if kill and not (cfg and cfg.KillEnabled) then return { ok = false } end
    releaseHeld(src, kill and 'kill' or 'free')
    Util.Debug(('hostage %s: %d -> %d'):format(kill and 'kill' or 'free', src, hold.victim))
    return { ok = true }
end)

Callback.Register('interact:trunkEscape', function(src, _)
    local netId = inTrunk[src]
    if not netId then return { ok = false } end
    local veh = vehicleFromNetId(netId)
    if veh and not Config.Interact.TrunkEscape.Enabled then return { ok = false } end
    clearTrunkState(netId, src)
    TriggerClientEvent('nexdev_gangs:client:trunk', src, nil)
    return { ok = true }
end)

local function setRestraint(map, key, target, on)
    map[target] = on and true or nil
    Player(target).state:set(key, on and true or nil, true)
end

local function checkApply(src, payload, cfg)
    if type(payload) ~= 'table' or type(payload.target) ~= 'number' then return nil, 'bad_request' end
    if not cfg.Enabled then return nil, 'bad_request' end
    if not Util.RateLimit(src, 'interact', 500) then return nil, 'slow_down' end
    if not gangAllowed(src) then return nil, 'no_gang' end
    local target = payload.target
    if target == src or not GetPlayerName(target) then return nil, 'bad_request' end
    if Util.PlayerGap(src, target) > Config.Interact.MaxTargetDistance then return nil, 'too_far' end
    if cfg.Item and not Bridge.HasItem(src, cfg.Item) then return nil, 'no_item' end
    return target
end

Callback.Register('interact:ziptie', function(src, payload)
    local cfg = Config.Interact.Ziptie
    local target, err = checkApply(src, payload, cfg)
    if not target then return { ok = false, error = err } end
    if ziptied[target] then return { ok = false, error = 'already' } end

    if cfg.Item then Bridge.RemoveItem(src, cfg.Item, 1) end
    setRestraint(ziptied, 'nexdev_gangs_ziptied', target, true)
    TriggerClientEvent('nexdev_gangs:client:ziptied', target, true)
    Util.Debug(('ziptie: %d -> %d'):format(src, target))
    return { ok = true }
end)

Callback.Register('interact:unziptie', function(src, payload)
    if type(payload) ~= 'table' or type(payload.target) ~= 'number' then
        return { ok = false, error = 'bad_request' }
    end
    if not Util.RateLimit(src, 'interact', 500) then return { ok = false, error = 'slow_down' } end
    local target = payload.target
    if not ziptied[target] then return { ok = false, error = 'not_restrained' } end
    if Util.PlayerGap(src, target) > Config.Interact.MaxTargetDistance then
        return { ok = false, error = 'too_far' }
    end

    setRestraint(ziptied, 'nexdev_gangs_ziptied', target, false)
    TriggerClientEvent('nexdev_gangs:client:ziptied', target, false)
    return { ok = true }
end)

Callback.Register('interact:ziptieEscape', function(src, _)
    if not ziptied[src] then return { ok = false } end
    if not Config.Interact.Ziptie.Escape.Enabled then return { ok = false } end
    setRestraint(ziptied, 'nexdev_gangs_ziptied', src, false)
    TriggerClientEvent('nexdev_gangs:client:ziptied', src, false)
    return { ok = true }
end)

Callback.Register('interact:bag', function(src, payload)
    local cfg = Config.Interact.Bag
    local target, err = checkApply(src, payload, cfg)
    if not target then return { ok = false, error = err } end
    if bagged[target] then return { ok = false, error = 'already' } end

    if cfg.Item then Bridge.RemoveItem(src, cfg.Item, 1) end
    setRestraint(bagged, 'nexdev_gangs_bagged', target, true)
    TriggerClientEvent('nexdev_gangs:client:bagged', target, true)
    Util.Debug(('bag: %d -> %d'):format(src, target))
    return { ok = true }
end)

Callback.Register('interact:unbag', function(src, payload)
    if type(payload) ~= 'table' or type(payload.target) ~= 'number' then
        return { ok = false, error = 'bad_request' }
    end
    if not Util.RateLimit(src, 'interact', 500) then return { ok = false, error = 'slow_down' } end
    local target = payload.target
    if not bagged[target] then return { ok = false, error = 'not_restrained' } end
    if Util.PlayerGap(src, target) > Config.Interact.MaxTargetDistance then
        return { ok = false, error = 'too_far' }
    end

    setRestraint(bagged, 'nexdev_gangs_bagged', target, false)
    TriggerClientEvent('nexdev_gangs:client:bagged', target, false)
    return { ok = true }
end)

AddEventHandler('playerDropped', function()
    local src = source

    releaseHeld(src)

    local carrier = heldBy[src]
    if carrier then
        heldBy[src] = nil
        carriers[carrier] = nil
        TriggerClientEvent('nexdev_gangs:client:carryEnded', carrier)
    end

    local netId = inTrunk[src]
    if netId then
        clearTrunkState(netId, src)
    end

    ziptied[src] = nil
    bagged[src] = nil
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for src in pairs(ziptied) do Player(src).state:set('nexdev_gangs_ziptied', nil, true) end
    for src in pairs(bagged) do Player(src).state:set('nexdev_gangs_bagged', nil, true) end
end)
