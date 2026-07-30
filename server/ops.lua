Ops = {}

local contracts       = {}
local contractCounter = 0

-- Missions, their cooldowns and the rotating offer board are deliberately not
-- persisted: they are short-lived and a restart should hand out a fresh board.
local missions        = {}
local cooldowns       = {}
local offers          = {}
local offersAt        = 0

-- Coalesced writes, same model as the gang and turf stores.
local dirtyContracts   = {}
local deletedContracts = {}
local dirtyCounter     = false
local flushQueued      = false

local flush

local function save()
    if flushQueued then return end
    flushQueued = true
    SetTimeout(500, function()
        flushQueued = false
        flush()
    end)
end

local function saveContract(id)
    deletedContracts[id] = nil
    dirtyContracts[id] = true
    save()
end

local function deleteContract(id)
    dirtyContracts[id] = nil
    deletedContracts[id] = true
    save()
end

local function saveCounter()
    dirtyCounter = true
    save()
end

function flush()
    local dirty, deleted, counter = dirtyContracts, deletedContracts, dirtyCounter
    dirtyContracts, deletedContracts, dirtyCounter = {}, {}, false

    local q = {}
    for id in pairs(deleted) do
        q[#q + 1] = { query = 'DELETE FROM `nexdev_gangs_contracts` WHERE `id` = ?', values = { id } }
    end
    for id in pairs(dirty) do
        local c = contracts[id]
        -- Skip contracts whose gang is gone; their rows cascaded away with it.
        if c and Gangs.Get(c.gangId) then
            q[#q + 1] = {
                query = 'INSERT INTO `nexdev_gangs_contracts` (`id`, `gang_id`, `placed_by`, '
                     .. '`target_identifier`, `target_name`, `reward`, `reason`, `placed_at`, `expires_at`) '
                     .. 'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?) ON DUPLICATE KEY UPDATE '
                     .. '`reward` = VALUES(`reward`), `expires_at` = VALUES(`expires_at`)',
                values = {
                    c.id, c.gangId, c.by, c.targetIdentifier, c.targetName,
                    c.reward, c.reason, c.placedAt, c.expiresAt,
                },
            }
        end
    end
    if counter then
        q[#q + 1] = DB.CounterQuery('contract', contractCounter)
    end

    if not DB.Transaction(q) then
        for k in pairs(dirty) do dirtyContracts[k] = true end
        for k in pairs(deleted) do deletedContracts[k] = true end
        if counter then dirtyCounter = true end
    end
end

DB.OnLoad(function()
    for _, r in ipairs(MySQL.query.await('SELECT * FROM `nexdev_gangs_contracts`') or {}) do
        contracts[r.id] = {
            id               = r.id,
            gangId           = r.gang_id,
            by               = r.placed_by,
            targetIdentifier = r.target_identifier,
            targetName       = r.target_name,
            reward           = r.reward,
            reason           = r.reason,
            placedAt         = r.placed_at,
            expiresAt        = r.expires_at,
        }
    end
    contractCounter = DB.LoadCounters().contract or 0
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    if DB.Ready() then flush() end
end)

local function typeById(id)
    for _, t in ipairs(Config.Missions.Types) do
        if t.id == id then return t end
    end
    return nil
end

local function pointOf(v)
    return { x = v.x, y = v.y, z = v.z }
end

local function genOffers()
    offers = {}
    local types = Config.Missions.Types
    local n = math.min(Config.Missions.OfferCount, #types)
    local used = {}
    for i = 1, n do
        local idx
        repeat idx = math.random(#types) until not used[idx]
        used[idx] = true
        local t = types[idx]
        offers[i] = {
            id = i, type = t.id, label = t.label, desc = t.desc,
            reward = math.random(t.reward.min, t.reward.max), rep = t.rep,
        }
    end
    offersAt = os.time()
end
genOffers()

local function nearPoint(src, point, range)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return false end
    local c = GetEntityCoords(ped)
    local dx, dy, dz = c.x - point.x, c.y - point.y, c.z - point.z
    return dx * dx + dy * dy + dz * dz <= range * range
end

local function missionClientPayload(m)
    return {
        type = m.type, label = m.label, stage = m.stage,
        point = m.point, holdSeconds = m.holdSeconds,
    }
end

local function clearMission(m, failed)
    missions[m.gangId] = nil
    cooldowns[m.gangId] = os.time() + Config.Missions.Cooldown
    if GetPlayerName(m.starter) then
        TriggerClientEvent('nexdev_gangs:client:mission', m.starter, nil)
    end
    if failed then
        Gangs.NotifyGang(m.gangId, ('Mission failed: %s'):format(m.label), 'error')
        Gangs.Log(m.gangId, 'mission', ('Mission failed: %s'):format(m.label))
    end
end

local function completeMission(m)
    local starterName = Bridge.GetCharName(m.starter)
    Gangs.BankAdd(m.gangId, m.reward, 'mission', starterName)
    Gangs.AddRep(m.gangId, m.rep)
    Gangs.Stat(m.gangId, 'missions')
    Gangs.Log(m.gangId, 'mission', ('%s completed "%s" (+%s%d)'):format(
        starterName, m.label, Config.CurrencySymbol, m.reward))
    Gangs.NotifyGang(m.gangId, ('Mission complete: %s — %s%d to the gang bank'):format(
        m.label, Config.CurrencySymbol, m.reward), 'success')
    missions[m.gangId] = nil
    cooldowns[m.gangId] = os.time() + Config.Missions.Cooldown
    TriggerClientEvent('nexdev_gangs:client:mission', m.starter, nil)
    Gangs.PushRefresh(m.gangId)
end

function Ops.PanelPayload(gangId, perms)
    local now = os.time()
    local m = missions[gangId]

    local contractList = {}
    for _, c in pairs(contracts) do
        contractList[#contractList + 1] = {
            id = c.id,
            targetName = c.targetName,
            reward = c.reward,
            reason = c.reason,
            by = Gangs.Get(c.gangId) and Gangs.Get(c.gangId).tag or '???',
            expiresIn = math.max(0, c.expiresAt - now),
            mine = c.gangId == gangId,
        }
    end
    table.sort(contractList, function(a, b) return a.expiresIn > b.expiresIn end)

    return {
        canMissions = perms.missions == true,
        canContracts = perms.contracts == true,
        missionsEnabled = Config.Missions.Enabled,
        contractsEnabled = Config.Contracts.Enabled,
        contractMin = Config.Contracts.MinReward,
        offers = offers,
        offerResetIn = math.max(0, offersAt + Config.Missions.OfferRotate - now),
        cooldown = math.max(0, (cooldowns[gangId] or 0) - now),
        active = m and {
            label = m.label, stage = m.stage, reward = m.reward,
            timeLeft = math.max(0, m.deadline - now),
            starter = m.starterName,
        } or nil,
        contracts = contractList,
    }
end

Callback.Register('ops:startMission', function(src, payload)
    if type(payload) ~= 'table' then return { ok = false, error = 'bad_request' } end
    if not Config.Missions.Enabled then return { ok = false, error = 'bad_request' } end
    if not Util.RateLimit(src, 'mission', 2000) then return { ok = false, error = 'slow_down' } end
    local gangId = Gangs.GangIdOf(src)
    if not gangId then return { ok = false, error = 'no_gang' } end
    if not Gangs.HasPerm(src, 'missions') then return { ok = false, error = 'no_permission' } end
    if missions[gangId] then return { ok = false, error = 'mission_active' } end
    if (cooldowns[gangId] or 0) > os.time() then return { ok = false, error = 'mission_cooldown' } end

    local offer = offers[math.floor(tonumber(payload.offer) or 0)]
    if not offer then return { ok = false, error = 'mission_gone' } end
    local t = typeById(offer.type)
    if not t then return { ok = false, error = 'mission_gone' } end

    local m = {
        gangId = gangId, starter = src, starterName = Bridge.GetCharName(src),
        type = t.id, label = offer.label, reward = offer.reward, rep = offer.rep,
        deadline = os.time() + Config.Missions.TimeLimit,
    }
    if t.id == 'delivery' then
        m.stage = 'pickup'
        m.point = pointOf(t.pickups[math.random(#t.pickups)])
        m.drop = pointOf(t.drops[math.random(#t.drops)])
    elseif t.id == 'cartheft' then
        m.stage = 'drop'
        m.point = pointOf(t.drops[math.random(#t.drops)])
    elseif t.id == 'extortion' then
        m.stage = 'action'
        m.point = pointOf(t.stores[math.random(#t.stores)])
        m.holdSeconds = t.holdSeconds or 10
    else
        return { ok = false, error = 'mission_gone' }
    end

    missions[gangId] = m
    Gangs.Log(gangId, 'mission', ('%s started "%s"'):format(m.starterName, m.label))
    TriggerClientEvent('nexdev_gangs:client:mission', src, missionClientPayload(m))
    Gangs.PushRefresh(gangId)
    return { ok = true, data = Gangs.PayloadFor(src) }
end)

Callback.Register('ops:missionStage', function(src, _)
    local gangId = Gangs.GangIdOf(src)
    local m = gangId and missions[gangId]
    if not m or m.starter ~= src then return { ok = false, error = 'mission_gone' } end
    if os.time() > m.deadline then
        clearMission(m, true)
        Gangs.PushRefresh(gangId)
        return { ok = false, error = 'mission_gone' }
    end
    if not nearPoint(src, m.point, 10.0) then return { ok = false, error = 'too_far' } end

    if m.type == 'delivery' and m.stage == 'pickup' then
        m.stage = 'drop'
        m.point = m.drop
        return { ok = true, next = missionClientPayload(m) }
    end
    local boosted = nil
    if m.type == 'cartheft' then
        local ped = GetPlayerPed(src)
        local veh = ped and ped ~= 0 and GetVehiclePedIsIn(ped, false) or 0
        if veh == 0 then return { ok = false, error = 'mission_no_vehicle' } end
        boosted = veh
    end
    completeMission(m)
    if boosted and DoesEntityExist(boosted) then
        DeleteEntity(boosted)
    end
    return { ok = true, done = true }
end)

Callback.Register('ops:abandonMission', function(src, _)
    local gangId = Gangs.GangIdOf(src)
    local m = gangId and missions[gangId]
    if not m then return { ok = false, error = 'mission_gone' } end
    if m.starter ~= src and not Gangs.HasPerm(src, 'missions') then
        return { ok = false, error = 'no_permission' }
    end
    Gangs.Log(gangId, 'mission', ('Mission abandoned: %s'):format(m.label))
    clearMission(m, false)
    Gangs.PushRefresh(gangId)
    return { ok = true, data = Gangs.PayloadFor(src) }
end)

Callback.Register('ops:placeContract', function(src, payload)
    if type(payload) ~= 'table' then return { ok = false, error = 'bad_request' } end
    if not Config.Contracts.Enabled then return { ok = false, error = 'bad_request' } end
    if not Util.RateLimit(src, 'contract', 2000) then return { ok = false, error = 'slow_down' } end
    local gangId = Gangs.GangIdOf(src)
    if not gangId then return { ok = false, error = 'no_gang' } end
    if not Gangs.HasPerm(src, 'contracts') then return { ok = false, error = 'no_permission' } end

    local open = 0
    for _ in pairs(contracts) do open = open + 1 end
    if open >= Config.Contracts.MaxOpen then return { ok = false, error = 'contract_limit' } end

    local target = tonumber(payload.target)
    local reward = math.floor(tonumber(payload.reward) or 0)
    if not target or not GetPlayerName(target) then return { ok = false, error = 'contract_target' } end
    if target == src then return { ok = false, error = 'contract_target' } end
    if reward < Config.Contracts.MinReward then return { ok = false, error = 'contract_min' } end

    local targetIdentifier = Bridge.GetIdentifier(target)
    if not targetIdentifier then return { ok = false, error = 'contract_target' } end
    if Gangs.GangIdOf(target) == gangId then return { ok = false, error = 'contract_target' } end

    for _, c in pairs(contracts) do
        if c.targetIdentifier == targetIdentifier then return { ok = false, error = 'contract_exists' } end
    end

    local gang = Gangs.Get(gangId)
    if gang.bank < reward then return { ok = false, error = 'bank_empty' } end

    local reason = payload.reason and payload.reason ~= '' and tostring(payload.reason) or 'No reason given'
    reason = reason:gsub('%c', ''):sub(1, 80)

    contractCounter = contractCounter + 1
    local id = ('contract-%d'):format(contractCounter)
    contracts[id] = {
        id = id, gangId = gangId, by = Bridge.GetCharName(src),
        targetIdentifier = targetIdentifier, targetName = Bridge.GetCharName(target),
        reward = reward, reason = reason,
        placedAt = os.time(), expiresAt = os.time() + Config.Contracts.ExpiryHours * 3600,
    }
    Gangs.BankAdd(gangId, -reward, 'contract_escrow', Bridge.GetCharName(src))
    Gangs.Log(gangId, 'contract', ('%s placed a %s%d contract on %s'):format(
        Bridge.GetCharName(src), Config.CurrencySymbol, reward, contracts[id].targetName))
    saveContract(id)
    saveCounter()
    Gangs.PushRefresh(gangId)
    return { ok = true, data = Gangs.PayloadFor(src) }
end)

Callback.Register('ops:cancelContract', function(src, payload)
    if type(payload) ~= 'table' or type(payload.id) ~= 'string' then
        return { ok = false, error = 'bad_request' }
    end
    local gangId = Gangs.GangIdOf(src)
    if not gangId then return { ok = false, error = 'no_gang' } end
    if not Gangs.HasPerm(src, 'contracts') then return { ok = false, error = 'no_permission' } end

    local c = contracts[payload.id]
    if not c or c.gangId ~= gangId then return { ok = false, error = 'bad_request' } end
    contracts[payload.id] = nil
    deleteContract(payload.id)
    Gangs.BankAdd(gangId, c.reward, 'contract_refund', nil)
    Gangs.Log(gangId, 'contract', ('Contract on %s cancelled'):format(c.targetName))
    Gangs.PushRefresh(gangId)
    return { ok = true, data = Gangs.PayloadFor(src) }
end)

AddEventHandler('nexdev_gangs:server:warDeath', function(killerId)
    local src = source
    if type(killerId) ~= 'number' or killerId == src then return end
    if not Util.RateLimit(src, 'contractDeath', 5000) then return end
    if not GetPlayerName(killerId) then return end

    local victimIdentifier = Bridge.GetIdentifier(src)
    if not victimIdentifier then return end
    local killerGang = Gangs.GangIdOf(killerId)
    if not killerGang then return end
    if Gangs.GangIdOf(src) == killerGang then return end
    if Util.PlayerGap(src, killerId) > 400.0 then return end

    for id, c in pairs(contracts) do
        if c.targetIdentifier == victimIdentifier then
            contracts[id] = nil
            deleteContract(id)
            local killerName = Bridge.GetCharName(killerId)
            Gangs.BankAdd(killerGang, c.reward, 'contract', killerName)
            Gangs.AddRep(killerGang, Config.Contracts.Rep)
            Gangs.Stat(killerGang, 'contracts')
            Gangs.Log(killerGang, 'contract', ('%s claimed the contract on %s (+%s%d)'):format(
                killerName, c.targetName, Config.CurrencySymbol, c.reward))
            Gangs.NotifyGang(killerGang, ('Contract on %s claimed — %s%d to the gang bank'):format(
                c.targetName, Config.CurrencySymbol, c.reward), 'success')
            if Gangs.Get(c.gangId) and c.gangId ~= killerGang then
                Gangs.Log(c.gangId, 'contract', ('Your contract on %s was fulfilled'):format(c.targetName))
                Gangs.NotifyGang(c.gangId, ('Your contract on %s has been fulfilled'):format(c.targetName), 'info')
            end
            Gangs.PushRefresh(killerGang)
            break
        end
    end
end)

function Ops.OnGangRemoved(gangId)
    if missions[gangId] then clearMission(missions[gangId], false) end
    cooldowns[gangId] = nil
    for id, c in pairs(contracts) do
        -- The rows themselves cascade with the gang; just drop any queued write
        -- so a pending flush cannot try to re-insert one.
        if c.gangId == gangId then
            contracts[id] = nil
            dirtyContracts[id] = nil
        end
    end
end

CreateThread(function()
    while true do
        Wait(30000)
        if DB.Ready() then
            local now = os.time()

            if now - offersAt >= Config.Missions.OfferRotate then
                genOffers()
            end

            for gangId, m in pairs(missions) do
                if now > m.deadline then
                    clearMission(m, true)
                    Gangs.PushRefresh(gangId)
                end
            end

            for id, c in pairs(contracts) do
                if now > c.expiresAt then
                    contracts[id] = nil
                    deleteContract(id)
                    if Gangs.Get(c.gangId) then
                        Gangs.BankAdd(c.gangId, c.reward, 'contract_refund', nil)
                        Gangs.Log(c.gangId, 'contract', ('Contract on %s expired — refunded'):format(c.targetName))
                        Gangs.PushRefresh(c.gangId)
                    end
                end
            end
        end
    end
end)
