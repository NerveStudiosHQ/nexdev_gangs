-- Turf influence + gang wars. Zones come from Config.Turf.Zones; each zone
-- tracks influence per gang. A server tick awards influence to gangs with a
-- member standing inside and decays absent gangs; the gang with the most
-- influence (>= MinOwnInfluence) owns the turf. Wars are proposed from the
-- tablet and accepted/denied by the defender; while active, presence gains
-- against the owner are boosted and war kills inside a zone move influence.
--   influence[zoneId] = { [gangId] = pts }
--   wars[warId]       = { id, attacker, defender, state = 'proposed'|'active',
--                         proposedBy, proposedAt, startedAt, endsAt, kills = { [gangId] = n } }
--   cooldowns[pair]   = os.time() before which those two gangs cannot war again
Turfs = {}

if not Config.Turf.Enabled then
    function Turfs.PanelPayload() return nil end
    function Turfs.OnGangRemoved() end
    function Turfs.Broadcast() end
    return
end

local influence     = {}
local wars          = {}
local cooldowns     = {}
local warCounter    = 0
local customZones   = {} -- boss-claimed turfs, persisted alongside the rest
local customCounter = 0

-- Config zones + claimed zones, rebuilt whenever a claimed turf changes.
-- Claimed entries carry plain {x,y,z} coords (vec3 does not survive JSON)
-- plus `custom = true` and `createdBy = gangId`.
local zones = {}
local function rebuildZones()
    zones = {}
    for _, z in ipairs(Config.Turf.Zones) do zones[#zones + 1] = z end
    for _, z in ipairs(customZones) do zones[#zones + 1] = z end
end

local KVP_TURFS = 'nexdev_gangs:turfs'

-- ── Persistence (same debounce pattern as gangs.lua) ────────────────────────
local saveQueued = false
local function save()
    if saveQueued then return end
    saveQueued = true
    SetTimeout(500, function()
        saveQueued = false
        SetResourceKvp(KVP_TURFS, json.encode({
            influence     = influence,
            wars          = wars,
            cooldowns     = cooldowns,
            warCounter    = warCounter,
            customZones   = customZones,
            customCounter = customCounter,
        }))
    end)
end

local function load()
    local raw = GetResourceKvpString(KVP_TURFS)
    if not raw or raw == '' then return end
    local ok, data = pcall(json.decode, raw)
    if not ok or type(data) ~= 'table' then
        print('^1[nexdev_gangs] Stored turf data could not be parsed — starting empty^0')
        return
    end
    -- json turns empty Lua maps into arrays; only accept real maps.
    if type(data.influence) == 'table' then influence = data.influence end
    if type(data.wars) == 'table' then wars = data.wars end
    if type(data.cooldowns) == 'table' then cooldowns = data.cooldowns end
    if type(data.warCounter) == 'number' then warCounter = data.warCounter end
    if type(data.customZones) == 'table' then customZones = data.customZones end
    if type(data.customCounter) == 'number' then customCounter = data.customCounter end
end
load()
rebuildZones()

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    SetResourceKvp(KVP_TURFS, json.encode({
        influence = influence, wars = wars, cooldowns = cooldowns, warCounter = warCounter,
        customZones = customZones, customCounter = customCounter,
    }))
end)

-- ── Helpers ─────────────────────────────────────────────────────────────────
local function pairKey(a, b)
    if a < b then return a .. '|' .. b end
    return b .. '|' .. a
end

local function inZone(z, coords)
    local dx, dy = coords.x - z.coords.x, coords.y - z.coords.y
    return dx * dx + dy * dy <= z.radius * z.radius
end

--- Gang with the highest influence at or above MinOwnInfluence.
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

--- Any war (proposed or active) between two gangs.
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

-- ── Map broadcast (drives the client blips) ─────────────────────────────────
-- Carries zone geometry too: claimed turfs are not in the client's config, so
-- blips are built entirely from these snapshots.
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

--- Public: gangs.lua re-broadcasts after admin recolors a gang.
function Turfs.Broadcast()
    broadcastMap()
end

Callback.Register('turf:getMap', function(_, _)
    return mapSnapshot()
end)

-- ── Panel payload (tablet Turf Map + Wars tabs) ─────────────────────────────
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
                    -- -1 means "until surrender"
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

-- ── Claimed turfs ───────────────────────────────────────────────────────────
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
    -- Planting the flag: the claiming gang owns its new turf outright.
    influence[zone.id] = { [myGang] = Config.Turf.MinOwnInfluence }
    save()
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
            save()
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
            save()
            broadcastMap()
            print(('removed %s'):format(z.id))
            return
        end
    end
    print('unknown claimed turf id (see gangs_turf_list)')
end, true)

-- ── War lifecycle ───────────────────────────────────────────────────────────
local function endWar(war, message)
    wars[war.id] = nil
    cooldowns[pairKey(war.attacker, war.defender)] = os.time() + Config.Turf.War.CooldownMinutes * 60
    save()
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
    save()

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
        save()
        local msg = ('WAR: %s vs %s — kills in turfs count'):format(ga.name, gd.name)
        Gangs.NotifyGang(war.attacker, msg, 'error')
        Gangs.NotifyGang(war.defender, msg, 'error')
        Gangs.PushRefresh(war.attacker)
        Gangs.PushRefresh(war.defender)
    else
        wars[war.id] = nil
        cooldowns[pairKey(war.attacker, war.defender)] = os.time() + Config.Turf.War.CooldownMinutes * 60
        save()
        Gangs.NotifyGang(war.attacker, ('%s declined your war proposal'):format(gd.name), 'info', 'war')
        Gangs.PushRefresh(war.attacker)
        Gangs.PushRefresh(war.defender)
    end
    return { ok = true, data = Gangs.PayloadFor(src) }
end)

-- Attacker withdraws a pending proposal (no cooldown).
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
    save()
    Gangs.PushRefresh(war.attacker)
    Gangs.PushRefresh(war.defender)
    return { ok = true, data = Gangs.PayloadFor(src) }
end)

-- Either side concedes an active war; the other side takes the win.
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

-- ── War kills ───────────────────────────────────────────────────────────────
-- Reported by the dying client (death and the killer ped replicate to the
-- victim; the server cannot see kill credit itself). Validated: both sides in
-- gangs, an active war between them, and the killer actually nearby.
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

    -- Dying inside a turf hands influence to the killer's gang.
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
                broadcastMap()
                break
            end
        end
    end
    save()
    Util.Debug(('war kill: %d (%s) killed %d (%s)'):format(killerId, killerGang, src, victimGang))
end)

-- ── Tick: presence, decay, proposal expiry, war end ─────────────────────────
local function tick()
    local now = os.time()
    local cfg = Config.Turf

    -- Wars first (collect, then mutate — endWar edits `wars`).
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
        save()
        local gd = Gangs.Get(war.defender)
        Gangs.NotifyGang(war.attacker,
            ('Your war proposal to %s expired'):format(gd and gd.name or 'Unknown'), 'info', 'war')
        Gangs.PushRefresh(war.attacker)
        Gangs.PushRefresh(war.defender)
    end
    for _, war in ipairs(finished) do
        endWar(war, warResultMessage(war))
    end

    -- Who is standing where (server-side coords; the client is never asked).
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

    local changed = false
    for _, z in ipairs(zones) do
        local here = present[z.id]
        local owner = ownerOf(z.id)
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
    end

    if changed then save() end
    -- Broadcast every tick regardless: cheap, and keeps every client's blips
    -- in sync without join bookkeeping.
    broadcastMap()
end

CreateThread(function()
    while true do
        Wait(Config.Turf.TickSeconds * 1000)
        tick()
    end
end)

-- ── Gang removal (disband / last member leaves) ─────────────────────────────
function Turfs.OnGangRemoved(gangId)
    -- Their claimed turfs go with them (nobody could ever delete them after).
    local kept = {}
    for _, z in ipairs(customZones) do
        if z.createdBy == gangId then
            influence[z.id] = nil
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
    save()
    broadcastMap()
end
