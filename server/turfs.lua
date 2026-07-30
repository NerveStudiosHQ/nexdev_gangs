Turfs = {}

if not Config.Turf.Enabled then
    function Turfs.PanelPayload() return nil end
    function Turfs.OnGangRemoved() end
    function Turfs.Broadcast() end
    function Turfs.OwnedCount() return 0 end
    return
end

local influence     = {}
local wars          = {}
local cooldowns     = {}
local warCounter    = 0
local customZones   = {}
local customCounter = 0

local zones = {}
local function rebuildZones()
    zones = {}
    for _, z in ipairs(Config.Turf.Zones) do zones[#zones + 1] = z end
    for _, z in ipairs(customZones) do zones[#zones + 1] = z end
end

rebuildZones()

-- Owner of each zone as of the last capture check, so a change of hands is only
-- announced once. Seeded from stored influence when the data loads — seeding it
-- empty would re-announce every held turf on the next tick after a restart.
local prevOwner = {}

-- Same coalescing model as the gang store: mark what changed, flush it 500ms
-- later in one transaction. See server/gangs.lua for the full rationale.
local dirtyInfluence = {} -- [zoneId]  = true → rewrite that zone's rows
local dirtyWars      = {} -- [warId]   = true → upsert
local deletedWars    = {} -- [warId]   = true → delete
local dirtyCooldowns = {} -- [pairKey] = true → upsert, or delete once it is gone
local dirtyZones     = {} -- [zoneId]  = true → upsert a claimed turf
local deletedZones   = {} -- [zoneId]  = true → delete it and its influence
local dirtyCounters  = {} -- [name]    = true
local flushQueued    = false

local flush

local function save()
    if flushQueued then return end
    flushQueued = true
    SetTimeout(500, function()
        flushQueued = false
        flush()
    end)
end

local function saveInfluence(zoneId) dirtyInfluence[zoneId] = true save() end
local function saveWar(warId)        dirtyWars[warId] = true        save() end
local function saveCooldown(key)     dirtyCooldowns[key] = true     save() end
local function saveCounter(name)     dirtyCounters[name] = true     save() end

local function deleteWar(warId)
    dirtyWars[warId] = nil
    deletedWars[warId] = true
    save()
end

local function saveZone(zoneId)
    deletedZones[zoneId] = nil
    dirtyZones[zoneId] = true
    save()
end

local function deleteZone(zoneId)
    dirtyZones[zoneId] = nil
    dirtyInfluence[zoneId] = nil
    deletedZones[zoneId] = true
    save()
end

local function customZoneById(zoneId)
    for _, z in ipairs(customZones) do
        if z.id == zoneId then return z end
    end
    return nil
end

--- Every row below points at a gang, so rows for gangs that no longer exist are
--- skipped rather than left to trip a foreign key and abort the whole flush.
--- Their stored rows are already gone: deleting a gang cascades to them.
local function buildFlush(infSet, warSet, warDel, cdSet, zoneSet, zoneDel, counterSet)
    local q = {}

    for warId in pairs(warDel) do
        q[#q + 1] = { query = 'DELETE FROM `nexdev_gangs_wars` WHERE `id` = ?', values = { warId } }
    end
    for zoneId in pairs(zoneDel) do
        q[#q + 1] = { query = 'DELETE FROM `nexdev_gangs_turf_zones` WHERE `id` = ?', values = { zoneId } }
        q[#q + 1] = { query = 'DELETE FROM `nexdev_gangs_turf_influence` WHERE `zone_id` = ?', values = { zoneId } }
    end

    for zoneId in pairs(zoneSet) do
        local z = customZoneById(zoneId)
        if z and Gangs.Get(z.createdBy) then
            q[#q + 1] = {
                query = 'INSERT INTO `nexdev_gangs_turf_zones` (`id`, `label`, `x`, `y`, `z`, `radius`, '
                     .. '`created_by`) VALUES (?, ?, ?, ?, ?, ?, ?) ON DUPLICATE KEY UPDATE '
                     .. '`label` = VALUES(`label`), `radius` = VALUES(`radius`)',
                values = { z.id, z.label, z.coords.x, z.coords.y, z.coords.z, z.radius, z.createdBy },
            }
        end
    end

    for zoneId in pairs(infSet) do
        q[#q + 1] = {
            query = 'DELETE FROM `nexdev_gangs_turf_influence` WHERE `zone_id` = ?',
            values = { zoneId },
        }
        for gangId, pts in pairs(influence[zoneId] or {}) do
            if Gangs.Get(gangId) then
                q[#q + 1] = {
                    query = 'INSERT INTO `nexdev_gangs_turf_influence` (`zone_id`, `gang_id`, `points`) '
                         .. 'VALUES (?, ?, ?)',
                    values = { zoneId, gangId, pts },
                }
            end
        end
    end

    for warId in pairs(warSet) do
        local war = wars[warId]
        if war and Gangs.Get(war.attacker) and Gangs.Get(war.defender) then
            q[#q + 1] = {
                query = 'INSERT INTO `nexdev_gangs_wars` (`id`, `attacker`, `defender`, `state`, '
                     .. '`proposed_by`, `proposed_at`, `started_at`, `ends_at`, `attacker_kills`, '
                     .. '`defender_kills`) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?) '
                     .. 'ON DUPLICATE KEY UPDATE `state` = VALUES(`state`), '
                     .. '`started_at` = VALUES(`started_at`), `ends_at` = VALUES(`ends_at`), '
                     .. '`attacker_kills` = VALUES(`attacker_kills`), '
                     .. '`defender_kills` = VALUES(`defender_kills`)',
                values = {
                    war.id, war.attacker, war.defender, war.state, war.proposedBy,
                    war.proposedAt, war.startedAt, war.endsAt,
                    war.kills[war.attacker] or 0, war.kills[war.defender] or 0,
                },
            }
        end
    end

    for key in pairs(cdSet) do
        local until_t = cooldowns[key]
        if not until_t then
            q[#q + 1] = {
                query = 'DELETE FROM `nexdev_gangs_war_cooldowns` WHERE `pair_key` = ?',
                values = { key },
            }
        else
            local a, b = key:match('^(.-)|(.*)$')
            if a and Gangs.Get(a) and Gangs.Get(b) then
                q[#q + 1] = {
                    query = 'INSERT INTO `nexdev_gangs_war_cooldowns` (`pair_key`, `gang_a`, `gang_b`, '
                         .. '`until_t`) VALUES (?, ?, ?, ?) ON DUPLICATE KEY UPDATE `until_t` = VALUES(`until_t`)',
                    values = { key, a, b, until_t },
                }
            end
        end
    end

    for name in pairs(counterSet) do
        q[#q + 1] = DB.CounterQuery(name, name == 'war' and warCounter or customCounter)
    end

    return q
end

function flush()
    local infSet, warSet, warDel = dirtyInfluence, dirtyWars, deletedWars
    local cdSet, zoneSet, zoneDel, counterSet = dirtyCooldowns, dirtyZones, deletedZones, dirtyCounters
    dirtyInfluence, dirtyWars, deletedWars = {}, {}, {}
    dirtyCooldowns, dirtyZones, deletedZones, dirtyCounters = {}, {}, {}, {}

    local q = buildFlush(infSet, warSet, warDel, cdSet, zoneSet, zoneDel, counterSet)
    if not DB.Transaction(q) then
        for k in pairs(infSet) do dirtyInfluence[k] = true end
        for k in pairs(warSet) do dirtyWars[k] = true end
        for k in pairs(warDel) do deletedWars[k] = true end
        for k in pairs(cdSet) do dirtyCooldowns[k] = true end
        for k in pairs(zoneSet) do dirtyZones[k] = true end
        for k in pairs(zoneDel) do deletedZones[k] = true end
        for k in pairs(counterSet) do dirtyCounters[k] = true end
    end
end

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    if DB.Ready() then flush() end
end)

local function pairKey(a, b)
    if a < b then return a .. '|' .. b end
    return b .. '|' .. a
end

local function inZone(z, coords)
    local dx, dy = coords.x - z.coords.x, coords.y - z.coords.y
    return dx * dx + dy * dy <= z.radius * z.radius
end

local function ownerOf(zoneId)
    local inf = influence[zoneId]
    if not inf then return nil end
    local bestGang, bestPts = nil, 0
    for gangId, pts in pairs(inf) do
        if pts >= Config.Turf.MinOwnInfluence and pts > bestPts then
            bestGang, bestPts = gangId, pts
        end
    end
    return bestGang, bestPts
end

DB.OnLoad(function()
    for _, r in ipairs(MySQL.query.await('SELECT * FROM `nexdev_gangs_turf_zones`') or {}) do
        customZones[#customZones + 1] = {
            id        = r.id,
            label     = r.label,
            coords    = { x = r.x, y = r.y, z = r.z },
            radius    = r.radius,
            custom    = true,
            createdBy = r.created_by,
        }
    end

    for _, r in ipairs(MySQL.query.await('SELECT * FROM `nexdev_gangs_turf_influence`') or {}) do
        influence[r.zone_id] = influence[r.zone_id] or {}
        influence[r.zone_id][r.gang_id] = r.points
    end

    for _, r in ipairs(MySQL.query.await('SELECT * FROM `nexdev_gangs_wars`') or {}) do
        wars[r.id] = {
            id         = r.id,
            attacker   = r.attacker,
            defender   = r.defender,
            state      = r.state,
            proposedBy = r.proposed_by,
            proposedAt = r.proposed_at,
            startedAt  = r.started_at,
            endsAt     = r.ends_at,
            kills      = { [r.attacker] = r.attacker_kills, [r.defender] = r.defender_kills },
        }
    end

    for _, r in ipairs(MySQL.query.await('SELECT * FROM `nexdev_gangs_war_cooldowns`') or {}) do
        cooldowns[r.pair_key] = r.until_t
    end

    local counters = DB.LoadCounters()
    warCounter    = counters.war or 0
    customCounter = counters.turf or 0

    rebuildZones()
    for _, z in ipairs(zones) do prevOwner[z.id] = ownerOf(z.id) end
end)

local function warBetween(a, b)
    for _, war in pairs(wars) do
        if (war.attacker == a and war.defender == b)
            or (war.attacker == b and war.defender == a) then
            return war
        end
    end
    return nil
end

local function activeWarBetween(a, b)
    local war = warBetween(a, b)
    return (war and war.state == 'active') and war or nil
end

local function mapSnapshot()
    local out = {}
    for i, z in ipairs(zones) do
        local owner, pts = ownerOf(z.id)
        local g = owner and Gangs.Get(owner) or nil
        out[i] = {
            id     = z.id,
            x      = z.coords.x,
            y      = z.coords.y,
            z      = z.coords.z,
            radius = z.radius,
            owner  = g and owner or nil,
            tag    = g and g.tag or nil,
            color  = g and Gangs.ColorOf(owner) or nil,
            heat   = g and math.min(1.0, pts / Config.Turf.MaxInfluence) or 0.0,
        }
    end
    return out
end

local function broadcastMap()
    TriggerClientEvent('nexdev_gangs:client:turfs', -1, mapSnapshot())
end

function Turfs.Broadcast()
    broadcastMap()
end

function Turfs.OwnedCount(gangId)
    local n = 0
    for _, z in ipairs(zones) do
        if ownerOf(z.id) == gangId then n = n + 1 end
    end
    return n
end

Callback.Register('turf:getMap', function(_, _)
    return mapSnapshot()
end)

function Turfs.PanelPayload(viewerGangId, perms)
    local now = os.time()
    local canWar = perms.war == true
    local canTurf = perms.turf == true

    local zonesOut = {}
    for i, z in ipairs(zones) do
        local owner, ownerPts = ownerOf(z.id)
        local standings = {}
        for gangId, pts in pairs(influence[z.id] or {}) do
            local g = Gangs.Get(gangId)
            if g then
                standings[#standings + 1] = {
                    id = gangId, name = g.name, tag = g.tag,
                    color = Gangs.ColorOf(gangId),
                    pts = math.floor(pts + 0.5),
                    max = Config.Turf.MaxInfluence,
                }
            end
        end
        table.sort(standings, function(a, b) return a.pts > b.pts end)
        while #standings > 4 do table.remove(standings) end

        local og = owner and Gangs.Get(owner) or nil
        zonesOut[i] = {
            id = z.id, label = z.label,
            x = z.coords.x, y = z.coords.y, radius = z.radius,
            heat = og and math.min(1.0, ownerPts / Config.Turf.MaxInfluence) or 0.0,
            owner = og and { id = owner, name = og.name, tag = og.tag, color = Gangs.ColorOf(owner) } or nil,
            mine = og ~= nil and owner == viewerGangId,
            custom = z.custom == true,
            mineCreated = z.createdBy ~= nil and z.createdBy == viewerGangId,
            standings = standings,
        }
    end

    local cfgCustom = Config.Turf.Custom
    local myClaims = 0
    for _, z in ipairs(customZones) do
        if z.createdBy == viewerGangId then myClaims = myClaims + 1 end
    end
    local customOut = {
        enabled   = cfgCustom.Enabled,
        cost      = cfgCustom.Cost,
        radius    = cfgCustom.Radius,
        max       = cfgCustom.MaxPerGang,
        count     = myClaims,
        canManage = canTurf,
        canCreate = canTurf and cfgCustom.Enabled and myClaims < cfgCustom.MaxPerGang,
    }

    local warsOut = {}
    for _, war in pairs(wars) do
        if war.attacker == viewerGangId or war.defender == viewerGangId then
            local role = war.attacker == viewerGangId and 'attacker' or 'defender'
            local otherId = role == 'attacker' and war.defender or war.attacker
            local og = Gangs.Get(otherId)
            if og then
                warsOut[#warsOut + 1] = {
                    id = war.id, state = war.state, role = role,
                    other = { id = otherId, name = og.name, tag = og.tag },
                    proposedBy = war.proposedBy,
                    expiresIn = war.state == 'proposed'
                        and math.max(0, war.proposedAt + Config.Turf.War.ProposalExpiryMinutes * 60 - now) or nil,
                    endsIn = war.state == 'active'
                        and (war.endsAt and math.max(0, war.endsAt - now) or -1) or nil,
                    myKills = war.kills[viewerGangId] or 0,
                    theirKills = war.kills[otherId] or 0,
                    canRespond = (canWar and role == 'defender' and war.state == 'proposed') or false,
                }
            end
        end
    end
    table.sort(warsOut, function(a, b)
        if a.state ~= b.state then return a.state == 'active' end
        return a.id < b.id
    end)

    local rivals = {}
    for gangId, g in pairs(Gangs.All()) do
        if gangId ~= viewerGangId then
            local war = warBetween(gangId, viewerGangId)
            local cd = cooldowns[pairKey(gangId, viewerGangId)]
            rivals[#rivals + 1] = {
                id = gangId, name = g.name, tag = g.tag,
                status = war and war.state or ((cd and cd > now) and 'cooldown' or nil),
            }
        end
    end
    table.sort(rivals, function(a, b) return a.name < b.name end)

    return { canWar = canWar, zones = zonesOut, wars = warsOut, rivals = rivals, custom = customOut }
end

Callback.Register('turf:create', function(src, payload)
    local cfg = Config.Turf.Custom
    if type(payload) ~= 'table' or type(payload.label) ~= 'string' then
        return { ok = false, error = 'bad_request' }
    end
    if not cfg.Enabled then return { ok = false, error = 'turf_disabled' } end
    if not Util.RateLimit(src, 'turfClaim', 2000) then return { ok = false, error = 'slow_down' } end
    local myGang = Gangs.GangIdOf(src)
    if not myGang then return { ok = false, error = 'no_gang' } end
    if not Gangs.HasPerm(src, 'turf') then return { ok = false, error = 'no_permission' } end

    local label = Util.SanitizeGangName(payload.label, cfg.NameMin, cfg.NameMax)
    if not label then return { ok = false, error = 'bad_name' } end
    for _, z in ipairs(zones) do
        if z.label:lower() == label:lower() then return { ok = false, error = 'name_taken' } end
    end

    local myClaims = 0
    for _, z in ipairs(customZones) do
        if z.createdBy == myGang then myClaims = myClaims + 1 end
    end
    if myClaims >= cfg.MaxPerGang then return { ok = false, error = 'turf_limit' } end

    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return { ok = false, error = 'generic' } end
    local coords = GetEntityCoords(ped)
    for _, z in ipairs(zones) do
        local dx, dy = coords.x - z.coords.x, coords.y - z.coords.y
        if math.sqrt(dx * dx + dy * dy) < z.radius + cfg.Radius + cfg.MinGap then
            return { ok = false, error = 'turf_too_close' }
        end
    end

    if cfg.Cost > 0 then
        local account = cfg.PayFrom or 'cash'
        if not Bridge.RemoveMoney(src, cfg.Cost, account) then
            if not (cfg.TryBankFallback and account ~= 'bank' and Bridge.RemoveMoney(src, cfg.Cost, 'bank')) then
                return { ok = false, error = 'no_money' }
            end
        end
    end

    customCounter = customCounter + 1
    local zone = {
        id        = ('custom-%d'):format(customCounter),
        label     = label,
        coords    = { x = coords.x, y = coords.y, z = coords.z },
        radius    = cfg.Radius + 0.0,
        custom    = true,
        createdBy = myGang,
    }
    customZones[#customZones + 1] = zone
    rebuildZones()
    influence[zone.id] = { [myGang] = Config.Turf.MinOwnInfluence }
    saveZone(zone.id)
    saveInfluence(zone.id)
    saveCounter('turf')
    broadcastMap()
    Gangs.PushRefresh(myGang)
    Util.Debug(('turf claimed: %s (%s) by %s'):format(zone.id, label, myGang))
    return { ok = true, data = Gangs.PayloadFor(src) }
end)

Callback.Register('turf:remove', function(src, payload)
    if type(payload) ~= 'table' or type(payload.zoneId) ~= 'string' then
        return { ok = false, error = 'bad_request' }
    end
    if not Util.RateLimit(src, 'turfClaim', 2000) then return { ok = false, error = 'slow_down' } end
    local myGang = Gangs.GangIdOf(src)
    if not myGang then return { ok = false, error = 'no_gang' } end
    if not Gangs.HasPerm(src, 'turf') then return { ok = false, error = 'no_permission' } end

    for i, z in ipairs(customZones) do
        if z.id == payload.zoneId then
            if z.createdBy ~= myGang then return { ok = false, error = 'no_permission' } end
            table.remove(customZones, i)
            influence[z.id] = nil
            rebuildZones()
            deleteZone(z.id)
            broadcastMap()
            Gangs.PushRefresh(myGang)
            Util.Debug(('turf abandoned: %s by %s'):format(z.id, myGang))
            return { ok = true, data = Gangs.PayloadFor(src) }
        end
    end
    return { ok = false, error = 'bad_request' }
end)

RegisterCommand('gangs_turf_list', function(source)
    if source ~= 0 then return end
    for _, z in ipairs(customZones) do
        print(('%s — %s (by %s) @ %.1f, %.1f r%.0f'):format(
            z.id, z.label, z.createdBy, z.coords.x, z.coords.y, z.radius))
    end
end, true)

RegisterCommand('gangs_turf_delete', function(source, args)
    if source ~= 0 then return end
    for i, z in ipairs(customZones) do
        if z.id == (args[1] or '') then
            table.remove(customZones, i)
            influence[z.id] = nil
            rebuildZones()
            deleteZone(z.id)
            broadcastMap()
            print(('removed %s'):format(z.id))
            return
        end
    end
    print('unknown claimed turf id (see gangs_turf_list)')
end, true)

local function endWar(war, message)
    local key = pairKey(war.attacker, war.defender)
    wars[war.id] = nil
    cooldowns[key] = os.time() + Config.Turf.War.CooldownMinutes * 60
    deleteWar(war.id)
    saveCooldown(key)
    Gangs.NotifyGang(war.attacker, message, 'info')
    Gangs.NotifyGang(war.defender, message, 'info')
    Gangs.PushRefresh(war.attacker)
    Gangs.PushRefresh(war.defender)
end

local function warResultMessage(war)
    local ga, gd = Gangs.Get(war.attacker), Gangs.Get(war.defender)
    local aName = ga and ga.name or 'Unknown'
    local dName = gd and gd.name or 'Unknown'
    local ak = war.kills[war.attacker] or 0
    local dk = war.kills[war.defender] or 0
    local result
    if ak > dk then result = ('%s takes it %d:%d'):format(aName, ak, dk)
    elseif dk > ak then result = ('%s takes it %d:%d'):format(dName, dk, ak)
    else result = ('a %d:%d draw'):format(ak, dk) end
    return ('The war between %s and %s is over — %s'):format(aName, dName, result)
end

Callback.Register('turf:proposeWar', function(src, payload)
    if type(payload) ~= 'table' or type(payload.target) ~= 'string' then
        return { ok = false, error = 'bad_request' }
    end
    if not Util.RateLimit(src, 'war', 2000) then return { ok = false, error = 'slow_down' } end
    local myGang = Gangs.GangIdOf(src)
    if not myGang then return { ok = false, error = 'no_gang' } end
    if not Gangs.HasPerm(src, 'war') then return { ok = false, error = 'no_permission' } end

    local target = payload.target
    if target == myGang or not Gangs.Get(target) then return { ok = false, error = 'bad_request' } end
    if warBetween(myGang, target) then return { ok = false, error = 'war_exists' } end
    local cd = cooldowns[pairKey(myGang, target)]
    if cd and cd > os.time() then return { ok = false, error = 'war_cooldown' } end

    warCounter = warCounter + 1
    local id = ('war-%d'):format(warCounter)
    wars[id] = {
        id = id, attacker = myGang, defender = target, state = 'proposed',
        proposedBy = Bridge.GetCharName(src), proposedAt = os.time(), kills = {},
    }
    saveWar(id)
    saveCounter('war')

    local me = Gangs.Get(myGang)
    Gangs.NotifyGang(target, ('%s [%s] has proposed a war — respond on your tablet'):format(me.name, me.tag),
        'info', 'war')
    Gangs.PushRefresh(myGang)
    Gangs.PushRefresh(target)
    Util.Debug(('war proposed: %s -> %s (%s)'):format(myGang, target, id))
    return { ok = true, data = Gangs.PayloadFor(src) }
end)

Callback.Register('turf:respondWar', function(src, payload)
    if type(payload) ~= 'table' or type(payload.warId) ~= 'string' then
        return { ok = false, error = 'bad_request' }
    end
    if not Util.RateLimit(src, 'war', 1000) then return { ok = false, error = 'slow_down' } end
    local myGang = Gangs.GangIdOf(src)
    if not myGang then return { ok = false, error = 'no_gang' } end
    if not Gangs.HasPerm(src, 'war') then return { ok = false, error = 'no_permission' } end

    local war = wars[payload.warId]
    if not war or war.state ~= 'proposed' or war.defender ~= myGang then
        return { ok = false, error = 'war_gone' }
    end

    local ga, gd = Gangs.Get(war.attacker), Gangs.Get(war.defender)
    if payload.accept == true then
        war.state = 'active'
        war.startedAt = os.time()
        local dur = Config.Turf.War.DurationMinutes
        war.endsAt = dur > 0 and (os.time() + dur * 60) or nil
        saveWar(war.id)
        local msg = ('WAR: %s vs %s — kills in turfs count'):format(ga.name, gd.name)
        Gangs.NotifyGang(war.attacker, msg, 'error')
        Gangs.NotifyGang(war.defender, msg, 'error')
        Gangs.PushRefresh(war.attacker)
        Gangs.PushRefresh(war.defender)
    else
        local key = pairKey(war.attacker, war.defender)
        wars[war.id] = nil
        cooldowns[key] = os.time() + Config.Turf.War.CooldownMinutes * 60
        deleteWar(war.id)
        saveCooldown(key)
        Gangs.NotifyGang(war.attacker, ('%s declined your war proposal'):format(gd.name), 'info', 'war')
        Gangs.PushRefresh(war.attacker)
        Gangs.PushRefresh(war.defender)
    end
    return { ok = true, data = Gangs.PayloadFor(src) }
end)

Callback.Register('turf:cancelWar', function(src, payload)
    if type(payload) ~= 'table' or type(payload.warId) ~= 'string' then
        return { ok = false, error = 'bad_request' }
    end
    local myGang = Gangs.GangIdOf(src)
    if not myGang then return { ok = false, error = 'no_gang' } end
    if not Gangs.HasPerm(src, 'war') then return { ok = false, error = 'no_permission' } end

    local war = wars[payload.warId]
    if not war or war.state ~= 'proposed' or war.attacker ~= myGang then
        return { ok = false, error = 'war_gone' }
    end
    wars[war.id] = nil
    deleteWar(war.id)
    Gangs.PushRefresh(war.attacker)
    Gangs.PushRefresh(war.defender)
    return { ok = true, data = Gangs.PayloadFor(src) }
end)

Callback.Register('turf:surrenderWar', function(src, payload)
    if type(payload) ~= 'table' or type(payload.warId) ~= 'string' then
        return { ok = false, error = 'bad_request' }
    end
    local myGang = Gangs.GangIdOf(src)
    if not myGang then return { ok = false, error = 'no_gang' } end
    if not Gangs.HasPerm(src, 'war') then return { ok = false, error = 'no_permission' } end

    local war = wars[payload.warId]
    if not war or war.state ~= 'active' or (war.attacker ~= myGang and war.defender ~= myGang) then
        return { ok = false, error = 'war_gone' }
    end
    local winnerId = war.attacker == myGang and war.defender or war.attacker
    local loser, winner = Gangs.Get(myGang), Gangs.Get(winnerId)
    endWar(war, ('%s surrendered — %s wins the war'):format(
        loser and loser.name or 'Unknown', winner and winner.name or 'Unknown'))
    return { ok = true, data = Gangs.PayloadFor(src) }
end)

RegisterNetEvent('nexdev_gangs:server:warDeath', function(killerId)
    local src = source
    if type(killerId) ~= 'number' or killerId == src then return end
    if not Util.RateLimit(src, 'warDeath', 5000) then return end

    local victimGang = Gangs.GangIdOf(src)
    if not victimGang then return end
    if not GetPlayerName(killerId) then return end
    local killerGang = Gangs.GangIdOf(killerId)
    if not killerGang or killerGang == victimGang then return end

    local war = activeWarBetween(victimGang, killerGang)
    if not war then return end
    if Util.PlayerGap(src, killerId) > 400.0 then return end

    war.kills[killerGang] = (war.kills[killerGang] or 0) + 1
    Gangs.Stat(killerGang, 'kills')
    Gangs.Stat(victimGang, 'deaths')
    Gangs.AddRep(killerGang, Config.Rep.WarKill)

    local ped = GetPlayerPed(src)
    local coords = (ped and ped ~= 0) and GetEntityCoords(ped) or nil
    if coords then
        for _, z in ipairs(zones) do
            if inZone(z, coords) then
                local inf = influence[z.id] or {}
                influence[z.id] = inf
                local k = Config.Turf.War.KillInfluence
                inf[killerGang] = math.min(Config.Turf.MaxInfluence, (inf[killerGang] or 0) + k)
                local rest = (inf[victimGang] or 0) - k
                inf[victimGang] = rest > 0 and rest or nil
                saveInfluence(z.id)
                broadcastMap()
                break
            end
        end
    end
    saveWar(war.id)
    Util.Debug(('war kill: %d (%s) killed %d (%s)'):format(killerId, killerGang, src, victimGang))
end)

local function tick()
    local now = os.time()
    local cfg = Config.Turf

    local expired, finished = {}, {}
    for _, war in pairs(wars) do
        if war.state == 'proposed'
            and now > war.proposedAt + cfg.War.ProposalExpiryMinutes * 60 then
            expired[#expired + 1] = war
        elseif war.state == 'active' and war.endsAt and now > war.endsAt then
            finished[#finished + 1] = war
        end
    end
    for _, war in ipairs(expired) do
        wars[war.id] = nil
        deleteWar(war.id)
        local gd = Gangs.Get(war.defender)
        Gangs.NotifyGang(war.attacker,
            ('Your war proposal to %s expired'):format(gd and gd.name or 'Unknown'), 'info', 'war')
        Gangs.PushRefresh(war.attacker)
        Gangs.PushRefresh(war.defender)
    end
    for _, war in ipairs(finished) do
        endWar(war, warResultMessage(war))
    end

    local present = {}
    for _, srcStr in ipairs(GetPlayers()) do
        local src = tonumber(srcStr)
        local gangId = src and Gangs.GangIdOf(src)
        if gangId then
            local ped = GetPlayerPed(src)
            if ped and ped ~= 0 then
                local coords = GetEntityCoords(ped)
                for _, z in ipairs(zones) do
                    if inZone(z, coords) then
                        present[z.id] = present[z.id] or {}
                        present[z.id][gangId] = true
                    end
                end
            end
        end
    end

    for _, z in ipairs(zones) do
        local here = present[z.id]
        local owner = ownerOf(z.id)
        local changed = false
        if here then
            local inf = influence[z.id] or {}
            influence[z.id] = inf
            for gangId in pairs(here) do
                local gain = cfg.PresencePerTick
                if owner and owner ~= gangId and activeWarBetween(owner, gangId) then
                    gain = gain * cfg.WarPresenceBoost
                end
                local pts = math.min(cfg.MaxInfluence, (inf[gangId] or 0) + gain)
                if pts ~= inf[gangId] then
                    inf[gangId] = pts
                    changed = true
                end
            end
        end
        local inf = influence[z.id]
        if inf then
            for gangId, pts in pairs(inf) do
                if not Gangs.Get(gangId) then
                    inf[gangId] = nil
                    changed = true
                elseif not (here and here[gangId]) then
                    local rest = pts - cfg.DecayPerTick
                    inf[gangId] = rest > 0 and rest or nil
                    changed = true
                end
            end
            if next(inf) == nil then influence[z.id] = nil end
        end
        if changed then saveInfluence(z.id) end
    end

    broadcastMap()
end

local function captureCheck()
    for _, z in ipairs(zones) do
        local o = ownerOf(z.id)
        local prev = prevOwner[z.id]
        if o ~= prev then
            if o then
                Gangs.AddRep(o, Config.Rep.TurfCapture)
                Gangs.Stat(o, 'captures')
                Gangs.Log(o, 'turf', ('Captured %s'):format(z.label))
                Gangs.NotifyGang(o, ('Your gang now controls %s'):format(z.label), 'success')
            end
            if prev and Gangs.Get(prev) then
                Gangs.Log(prev, 'turf', ('Lost control of %s'):format(z.label))
                Gangs.NotifyGang(prev, ('Your gang lost control of %s'):format(z.label), 'error')
            end
            prevOwner[z.id] = o
        end
    end
end

local incomeAcc = {}

local function incomeTick()
    local perTick = Config.Bank.TurfIncomePerHour * (Config.Turf.TickSeconds / 3600)
    for _, z in ipairs(zones) do
        local o = ownerOf(z.id)
        if o then incomeAcc[o] = (incomeAcc[o] or 0) + perTick end
    end
    for gangId, acc in pairs(incomeAcc) do
        if not Gangs.Get(gangId) then
            incomeAcc[gangId] = nil
        elseif acc >= Config.Bank.IncomeChunk then
            local chunk = math.floor(acc / Config.Bank.IncomeChunk) * Config.Bank.IncomeChunk
            incomeAcc[gangId] = acc - chunk
            Gangs.BankAdd(gangId, chunk, 'territory', nil)
        end
    end
end

CreateThread(function()
    while true do
        Wait(Config.Turf.TickSeconds * 1000)
        if DB.Ready() then
            tick()
            captureCheck()
            incomeTick()
        end
    end
end)

function Turfs.OnGangRemoved(gangId)
    local kept = {}
    for _, z in ipairs(customZones) do
        if z.createdBy == gangId then
            influence[z.id] = nil
            -- The zone row itself cascades with the gang, but influence rows are
            -- keyed on a zone id that may not be a claimed turf, so they have no
            -- foreign key and have to go explicitly.
            deleteZone(z.id)
        else
            kept[#kept + 1] = z
        end
    end
    if #kept ~= #customZones then
        customZones = kept
        rebuildZones()
    end

    for zoneId, inf in pairs(influence) do
        inf[gangId] = nil
        if next(inf) == nil then influence[zoneId] = nil end
    end
    local ended = {}
    for _, war in pairs(wars) do
        if war.attacker == gangId or war.defender == gangId then
            ended[#ended + 1] = war
        end
    end
    for _, war in ipairs(ended) do
        wars[war.id] = nil
        local otherId = war.attacker == gangId and war.defender or war.attacker
        Gangs.NotifyGang(otherId, 'Your war is over — the other gang no longer exists', 'info')
        Gangs.PushRefresh(otherId)
    end
    -- Wars, cooldowns and the gang's own influence rows cascade with the gang.
    broadcastMap()
end
