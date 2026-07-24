Gangs = {}

local gangs       = {}
local memberIndex = {}
local invites     = {}

local KVP_DATA = 'nexdev_gangs:data'

local BOSS_RANK = #Config.Ranks

local saveQueued = false
local function save()
    if saveQueued then return end
    saveQueued = true
    SetTimeout(500, function()
        saveQueued = false
        SetResourceKvp(KVP_DATA, json.encode(gangs))
    end)
end

local function load()
    local raw = GetResourceKvpString(KVP_DATA)
    if not raw or raw == '' then return end
    local ok, data = pcall(json.decode, raw)
    if not ok or type(data) ~= 'table' then
        print('^1[nexdev_gangs] Stored gang data could not be parsed — starting empty^0')
        return
    end
    gangs = data
    for id, gang in pairs(gangs) do
        for identifier, m in pairs(gang.members or {}) do
            if type(m.rank) ~= 'number' or m.rank < 1 then m.rank = 1 end
            if m.rank > BOSS_RANK then m.rank = BOSS_RANK end
            memberIndex[identifier] = id
        end
    end
end
load()

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    SetResourceKvp(KVP_DATA, json.encode(gangs))
end)

local function rankPerms(rank)
    local def = Config.Ranks[rank]
    return def and def.perms or {}
end

local function rankName(rank)
    local def = Config.Ranks[rank]
    return def and def.name or ('Rank %d'):format(rank)
end

local onlineCache, onlineCacheAt = {}, 0
local function onlineMap()
    local now = GetGameTimer()
    if now - onlineCacheAt < 2000 then return onlineCache end
    local map = {}
    for _, srcStr in ipairs(GetPlayers()) do
        local src = tonumber(srcStr)
        local identifier = src and Bridge.GetIdentifier(src)
        if identifier then map[identifier] = src end
    end
    onlineCache, onlineCacheAt = map, now
    return map
end

local function memberCount(gang)
    local n = 0
    for _ in pairs(gang.members) do n = n + 1 end
    return n
end

local function gangOf(identifier)
    local id = identifier and memberIndex[identifier]
    return id and gangs[id] or nil
end

function Gangs.GangIdOf(src)
    local identifier = Bridge.GetIdentifier(src)
    return identifier and memberIndex[identifier] or nil
end

function Gangs.Get(id)
    return id and gangs[id] or nil
end

local FALLBACK_COLORS = {
    { r = 224, g = 50,  b = 50 },  { r = 255, g = 133, b = 85 },  { r = 240, g = 200, b = 80 },
    { r = 114, g = 204, b = 114 }, { r = 0,   g = 150, b = 150 }, { r = 93,  g = 182, b = 229 },
    { r = 171, g = 60,  b = 230 }, { r = 255, g = 105, b = 180 },
}

function Gangs.ColorOf(id)
    local gang = id and gangs[id] or nil
    if gang and type(gang.color) == 'table' and tonumber(gang.color.r) then
        return gang.color
    end
    if not id then return FALLBACK_COLORS[1] end
    local sum = 0
    for i = 1, #id do sum = sum + id:byte(i) end
    return FALLBACK_COLORS[(sum % #FALLBACK_COLORS) + 1]
end

function Gangs.All()
    return gangs
end

function Gangs.HasPerm(src, perm)
    local identifier = Bridge.GetIdentifier(src)
    local gang = gangOf(identifier)
    if not gang then return false end
    return rankPerms(gang.members[identifier].rank)[perm] == true
end

function Gangs.NotifyGang(gangId, message, ntype, permFilter)
    local gang = gangs[gangId]
    if not gang then return end
    local online = onlineMap()
    for identifier, m in pairs(gang.members) do
        local src = online[identifier]
        if src and (not permFilter or rankPerms(m.rank)[permFilter] == true) then
            Bridge.Notify(src, message, ntype)
        end
    end
end

local function pruneInvites(identifier)
    local list = invites[identifier]
    if not list then return nil end
    local now = os.time()
    for gangId, inv in pairs(list) do
        if now - inv.time > Config.Gang.InviteExpiry or not gangs[gangId] then
            list[gangId] = nil
        end
    end
    if next(list) == nil then
        invites[identifier] = nil
        return nil
    end
    return list
end

local function memberPayload(gang, viewerIdentifier)
    local online = onlineMap()
    local list = {}
    for identifier, m in pairs(gang.members) do
        list[#list + 1] = {
            key      = identifier,
            name     = m.name,
            rank     = m.rank,
            rankName = rankName(m.rank),
            online   = online[identifier] ~= nil,
            self     = identifier == viewerIdentifier,
            boss     = m.rank == BOSS_RANK,
        }
    end
    table.sort(list, function(a, b)
        if a.rank ~= b.rank then return a.rank > b.rank end
        return a.name < b.name
    end)
    return list
end

local function payloadFor(src)
    local identifier = Bridge.GetIdentifier(src)
    if not identifier then return nil end

    local gang = gangOf(identifier)
    if gang then
        local me = gang.members[identifier]
        local members = memberPayload(gang, identifier)
        local onlineCount = 0
        for _, m in ipairs(members) do
            if m.online then onlineCount = onlineCount + 1 end
        end
        local ranks = {}
        for i, r in ipairs(Config.Ranks) do ranks[i] = r.name end
        return {
            inGang   = true,
            currency = Config.CurrencySymbol,
            turf     = Turfs and Turfs.PanelPayload(gang.id, rankPerms(me.rank)) or nil,
            gang = {
                id          = gang.id,
                name        = gang.name,
                tag         = gang.tag,
                color       = Gangs.ColorOf(gang.id),
                created     = gang.created,
                maxMembers  = Config.Gang.MaxMembers,
                memberCount = #members,
                onlineCount = onlineCount,
                myRank      = me.rank,
                myPerms     = rankPerms(me.rank),
                ranks       = ranks,
                members     = members,
            },
        }
    end

    local list = pruneInvites(identifier)
    local invitePayload = {}
    if list then
        local now = os.time()
        for gangId, inv in pairs(list) do
            local g = gangs[gangId]
            invitePayload[#invitePayload + 1] = {
                gangId    = gangId,
                gangName  = g.name,
                tag       = g.tag,
                by        = inv.by,
                expiresIn = math.max(0, Config.Gang.InviteExpiry - (now - inv.time)),
            }
        end
        table.sort(invitePayload, function(a, b) return a.gangName < b.gangName end)
    end
    return {
        inGang   = false,
        currency = Config.CurrencySymbol,
        creation = { enabled = Config.Creation.Enabled, cost = Config.Creation.Cost },
        invites  = invitePayload,
    }
end

local function pushRefresh(gang, extraSrcs)
    local online = onlineMap()
    local sent = {}
    if gang then
        for identifier in pairs(gang.members) do
            local src = online[identifier]
            if src then
                sent[src] = true
                TriggerClientEvent('nexdev_gangs:client:gangRefresh', src, payloadFor(src))
            end
        end
    end
    for _, src in ipairs(extraSrcs or {}) do
        if not sent[src] then
            TriggerClientEvent('nexdev_gangs:client:gangRefresh', src, payloadFor(src))
        end
    end
end

function Gangs.PayloadFor(src)
    return payloadFor(src)
end

function Gangs.PushRefresh(gangId)
    local gang = gangId and gangs[gangId] or nil
    if gang then pushRefresh(gang) end
end

local idCounter = 0
local function newGangId(name)
    local slug = name:lower():gsub('[^%w]+', '-'):gsub('^%-', ''):gsub('%-$', '')
    if slug == '' then slug = 'gang' end
    local id = slug
    while gangs[id] do
        idCounter = idCounter + 1
        id = ('%s-%d'):format(slug, idCounter)
    end
    return id
end

local function createGang(founderIdentifier, founderName, name, tag, color)
    local id = newGangId(name)
    gangs[id] = {
        id      = id,
        name    = name,
        tag     = tag,
        color   = color,
        created = os.time(),
        members = {
            [founderIdentifier] = { name = founderName, rank = BOSS_RANK, joined = os.time() },
        },
    }
    memberIndex[founderIdentifier] = id
    invites[founderIdentifier] = nil
    save()
    return gangs[id]
end

Callback.Register('getGangData', function(src, _)
    return payloadFor(src)
end)

Callback.Register('createGang', function(src, payload)
    if type(payload) ~= 'table' then return { ok = false, error = 'bad_request' } end
    if not Config.Creation.Enabled then return { ok = false, error = 'creation_disabled' } end
    if not Util.RateLimit(src, 'create', 2000) then return { ok = false, error = 'slow_down' } end

    local identifier = Bridge.GetIdentifier(src)
    if not identifier then return { ok = false, error = 'generic' } end
    if memberIndex[identifier] then return { ok = false, error = 'already_in_gang' } end

    local c = Config.Creation
    local name = Util.SanitizeGangName(payload.name, c.NameMin, c.NameMax)
    local tag = Util.SanitizeTag(payload.tag, c.TagMin, c.TagMax)
    if not name or not tag then return { ok = false, error = 'bad_name' } end

    for _, g in pairs(gangs) do
        if g.name:lower() == name:lower() or g.tag == tag then
            return { ok = false, error = 'name_taken' }
        end
    end

    if c.Cost > 0 then
        local account = c.PayFrom or 'cash'
        if not Bridge.RemoveMoney(src, c.Cost, account) then
            if not (c.TryBankFallback and account ~= 'bank' and Bridge.RemoveMoney(src, c.Cost, 'bank')) then
                return { ok = false, error = 'no_money' }
            end
        end
    end

    local gang = createGang(identifier, Bridge.GetCharName(src), name, tag)
    Util.Debug(('gang created: %s [%s] by %s'):format(gang.name, gang.tag, identifier))
    return { ok = true, data = payloadFor(src) }
end)

Callback.Register('invitePlayer', function(src, payload)
    if type(payload) ~= 'table' or type(payload.target) ~= 'number' then
        return { ok = false, error = 'bad_request' }
    end
    if not Util.RateLimit(src, 'invite', 1000) then return { ok = false, error = 'slow_down' } end

    local identifier = Bridge.GetIdentifier(src)
    local gang = gangOf(identifier)
    if not gang then return { ok = false, error = 'no_gang' } end
    if not rankPerms(gang.members[identifier].rank).invite then
        return { ok = false, error = 'no_permission' }
    end
    if memberCount(gang) >= Config.Gang.MaxMembers then return { ok = false, error = 'gang_full' } end

    local target = payload.target
    if target == src or not GetPlayerName(target) then return { ok = false, error = 'bad_request' } end
    local targetIdentifier = Bridge.GetIdentifier(target)
    if not targetIdentifier then return { ok = false, error = 'generic' } end
    if memberIndex[targetIdentifier] then return { ok = false, error = 'target_in_gang' } end
    if Util.PlayerGap(src, target) > Config.Gang.InviteRadius then
        return { ok = false, error = 'too_far' }
    end

    invites[targetIdentifier] = invites[targetIdentifier] or {}
    invites[targetIdentifier][gang.id] = { by = Bridge.GetCharName(src), time = os.time() }
    Bridge.Notify(target, ('You have been invited to join %s [%s] — open /%s'):format(
        gang.name, gang.tag, Config.OpenCommand), 'info')
    TriggerClientEvent('nexdev_gangs:client:gangRefresh', target, payloadFor(target))
    Util.Debug(('invite: %s -> %s (%s)'):format(identifier, targetIdentifier, gang.id))
    return { ok = true }
end)

Callback.Register('acceptInvite', function(src, payload)
    if type(payload) ~= 'table' or type(payload.gangId) ~= 'string' then
        return { ok = false, error = 'bad_request' }
    end
    local identifier = Bridge.GetIdentifier(src)
    if not identifier then return { ok = false, error = 'generic' } end
    if memberIndex[identifier] then return { ok = false, error = 'already_in_gang' } end

    local list = pruneInvites(identifier)
    local inv = list and list[payload.gangId] or nil
    if not inv then return { ok = false, error = 'invite_expired' } end

    local gang = gangs[payload.gangId]
    if not gang then return { ok = false, error = 'invite_expired' } end
    if memberCount(gang) >= Config.Gang.MaxMembers then return { ok = false, error = 'gang_full' } end

    gang.members[identifier] = { name = Bridge.GetCharName(src), rank = 1, joined = os.time() }
    memberIndex[identifier] = gang.id
    invites[identifier] = nil
    save()
    pushRefresh(gang)
    Util.Debug(('join: %s -> %s'):format(identifier, gang.id))
    return { ok = true, data = payloadFor(src) }
end)

Callback.Register('declineInvite', function(src, payload)
    if type(payload) ~= 'table' or type(payload.gangId) ~= 'string' then
        return { ok = false, error = 'bad_request' }
    end
    local identifier = Bridge.GetIdentifier(src)
    local list = identifier and pruneInvites(identifier) or nil
    if list then
        list[payload.gangId] = nil
        if next(list) == nil then invites[identifier] = nil end
    end
    return { ok = true, data = payloadFor(src) }
end)

Callback.Register('setRank', function(src, payload)
    if type(payload) ~= 'table' or type(payload.member) ~= 'string' or type(payload.rank) ~= 'number' then
        return { ok = false, error = 'bad_request' }
    end
    local identifier = Bridge.GetIdentifier(src)
    local gang = gangOf(identifier)
    if not gang then return { ok = false, error = 'no_gang' } end

    local myRank = gang.members[identifier].rank
    if not rankPerms(myRank).promote then return { ok = false, error = 'no_permission' } end

    local target = gang.members[payload.member]
    if not target or payload.member == identifier then return { ok = false, error = 'bad_request' } end

    local newRank = math.floor(payload.rank)
    if target.rank >= myRank or newRank >= myRank or newRank >= BOSS_RANK or newRank < 1 then
        return { ok = false, error = 'no_permission' }
    end
    if newRank == target.rank then return { ok = true, data = payloadFor(src) } end

    local promoted = newRank > target.rank
    target.rank = newRank
    save()

    local targetSrc = onlineMap()[payload.member]
    if targetSrc then
        Bridge.Notify(targetSrc, ('You were %s to %s'):format(
            promoted and 'promoted' or 'demoted', rankName(newRank)), promoted and 'success' or 'error')
    end
    pushRefresh(gang)
    return { ok = true, data = payloadFor(src) }
end)

Callback.Register('kickMember', function(src, payload)
    if type(payload) ~= 'table' or type(payload.member) ~= 'string' then
        return { ok = false, error = 'bad_request' }
    end
    local identifier = Bridge.GetIdentifier(src)
    local gang = gangOf(identifier)
    if not gang then return { ok = false, error = 'no_gang' } end

    local myRank = gang.members[identifier].rank
    if not rankPerms(myRank).kick then return { ok = false, error = 'no_permission' } end

    local target = gang.members[payload.member]
    if not target or payload.member == identifier then return { ok = false, error = 'bad_request' } end
    if target.rank >= myRank then return { ok = false, error = 'no_permission' } end

    gang.members[payload.member] = nil
    memberIndex[payload.member] = nil
    save()

    local targetSrc = onlineMap()[payload.member]
    if targetSrc then
        Bridge.Notify(targetSrc, ('You were kicked from %s'):format(gang.name), 'error')
    end
    pushRefresh(gang, targetSrc and { targetSrc } or nil)
    Util.Debug(('kick: %s from %s by %s'):format(payload.member, gang.id, identifier))
    return { ok = true, data = payloadFor(src) }
end)

Callback.Register('leaveGang', function(src, _)
    local identifier = Bridge.GetIdentifier(src)
    local gang = gangOf(identifier)
    if not gang then return { ok = false, error = 'no_gang' } end

    local me = gang.members[identifier]
    if me.rank == BOSS_RANK and memberCount(gang) > 1 then
        return { ok = false, error = 'boss_cannot_leave' }
    end

    gang.members[identifier] = nil
    memberIndex[identifier] = nil
    if memberCount(gang) == 0 then
        local removedId = gang.id
        gangs[removedId] = nil
        gang = nil
        if Turfs then Turfs.OnGangRemoved(removedId) end
    end
    save()
    pushRefresh(gang, { src })
    return { ok = true, data = payloadFor(src) }
end)

Callback.Register('disbandGang', function(src, _)
    local identifier = Bridge.GetIdentifier(src)
    local gang = gangOf(identifier)
    if not gang then return { ok = false, error = 'no_gang' } end
    if not rankPerms(gang.members[identifier].rank).disband then
        return { ok = false, error = 'no_permission' }
    end

    local online = onlineMap()
    local affected = {}
    for memberId in pairs(gang.members) do
        memberIndex[memberId] = nil
        local memberSrc = online[memberId]
        if memberSrc then
            affected[#affected + 1] = memberSrc
            if memberSrc ~= src then
                Bridge.Notify(memberSrc, ('%s has been disbanded'):format(gang.name), 'error')
            end
        end
    end
    gangs[gang.id] = nil
    if Turfs then Turfs.OnGangRemoved(gang.id) end
    save()
    pushRefresh(nil, affected)
    Util.Debug(('disband: %s by %s'):format(gang.id, identifier))
    return { ok = true, data = payloadFor(src) }
end)

local function forceDisband(gang)
    local online = onlineMap()
    local affected = {}
    for memberId in pairs(gang.members) do
        memberIndex[memberId] = nil
        local memberSrc = online[memberId]
        if memberSrc then
            affected[#affected + 1] = memberSrc
            Bridge.Notify(memberSrc, ('%s has been disbanded'):format(gang.name), 'error')
        end
    end
    gangs[gang.id] = nil
    if Turfs then Turfs.OnGangRemoved(gang.id) end
    save()
    pushRefresh(nil, affected)
end

local function adminPayload()
    local players = {}
    for _, srcStr in ipairs(GetPlayers()) do
        local psrc = tonumber(srcStr)
        if psrc then
            local identifier = Bridge.GetIdentifier(psrc)
            players[#players + 1] = {
                id     = psrc,
                name   = Bridge.GetCharName(psrc),
                inGang = (identifier and memberIndex[identifier] ~= nil) or false,
            }
        end
    end
    table.sort(players, function(a, b) return a.id < b.id end)

    local list = {}
    for id, g in pairs(gangs) do
        list[#list + 1] = {
            id      = id,
            name    = g.name,
            tag     = g.tag,
            color   = Gangs.ColorOf(id),
            members = memberCount(g),
        }
    end
    table.sort(list, function(a, b) return a.name < b.name end)
    return { players = players, gangs = list }
end

local function adminAllowed(src)
    return IsPlayerAceAllowed(src, 'nexdev_gangs.admin')
end

Callback.Register('admin:getPanel', function(src, _)
    if not adminAllowed(src) then return { ok = false, error = 'no_permission' } end
    return { ok = true, adminData = adminPayload() }
end)

Callback.Register('admin:createGang', function(src, payload)
    if not adminAllowed(src) then return { ok = false, error = 'no_permission' } end
    if type(payload) ~= 'table' then return { ok = false, error = 'bad_request' } end
    if not Util.RateLimit(src, 'admin', 500) then return { ok = false, error = 'slow_down' } end

    local target = tonumber(payload.target)
    local c = Config.Creation
    local name = Util.SanitizeGangName(payload.name, c.NameMin, c.NameMax)
    local tag = Util.SanitizeTag(payload.tag, c.TagMin, c.TagMax)
    local color = Util.SanitizeColor(payload.color)
    if not target or not name or not tag then return { ok = false, error = 'bad_name' } end
    if not GetPlayerName(target) then return { ok = false, error = 'bad_request' } end

    for _, g in pairs(gangs) do
        if g.name:lower() == name:lower() or g.tag == tag then
            return { ok = false, error = 'name_taken' }
        end
    end

    local identifier = Bridge.GetIdentifier(target)
    if not identifier then return { ok = false, error = 'generic' } end
    if memberIndex[identifier] then return { ok = false, error = 'target_in_gang' } end

    local gang = createGang(identifier, Bridge.GetCharName(target), name, tag, color)
    pushRefresh(gang)
    Bridge.Notify(target, ('You are now the boss of %s [%s]'):format(gang.name, gang.tag), 'success')
    Util.Debug(('admin create: %s by src %d'):format(gang.id, src))
    return { ok = true, adminData = adminPayload() }
end)

Callback.Register('admin:setColor', function(src, payload)
    if not adminAllowed(src) then return { ok = false, error = 'no_permission' } end
    if type(payload) ~= 'table' then return { ok = false, error = 'bad_request' } end
    local gang = gangs[payload.gangId or '']
    local color = Util.SanitizeColor(payload.color)
    if not gang or not color then return { ok = false, error = 'bad_request' } end

    gang.color = color
    save()
    pushRefresh(gang)
    if Turfs then Turfs.Broadcast() end
    return { ok = true, adminData = adminPayload() }
end)

Callback.Register('admin:disband', function(src, payload)
    if not adminAllowed(src) then return { ok = false, error = 'no_permission' } end
    if type(payload) ~= 'table' then return { ok = false, error = 'bad_request' } end
    local gang = gangs[payload.gangId or '']
    if not gang then return { ok = false, error = 'bad_request' } end
    forceDisband(gang)
    Util.Debug(('admin disband: %s by src %d'):format(payload.gangId, src))
    return { ok = true, adminData = adminPayload() }
end)

local function isAdmin(source)
    return source == 0 or IsPlayerAceAllowed(source, 'nexdev_gangs.admin')
end

local function reply(source, message)
    if source == 0 then
        print(message)
    else
        Bridge.Notify(source, message, 'info')
    end
end

RegisterCommand('gangs_list', function(source)
    if source ~= 0 then return end
    for id, g in pairs(gangs) do
        print(('%s — %s [%s], %d member(s)'):format(id, g.name, g.tag, memberCount(g)))
    end
end, true)

RegisterCommand('gangs_create', function(source, args)
    if not isAdmin(source) then return end
    local target = tonumber(args[1])
    local tag = Util.SanitizeTag(args[2] or '', Config.Creation.TagMin, Config.Creation.TagMax)
    local name = Util.SanitizeGangName(table.concat(args, ' ', 3), Config.Creation.NameMin, Config.Creation.NameMax)
    if not target or not tag or not name then
        reply(source, 'usage: gangs_create <serverId> <tag> <name...>')
        return
    end
    local identifier = Bridge.GetIdentifier(target)
    if not identifier then reply(source, 'player not found') return end
    if memberIndex[identifier] then reply(source, 'player already in a gang') return end
    local gang = createGang(identifier, Bridge.GetCharName(target), name, tag)
    pushRefresh(gang)
    Bridge.Notify(target, ('You are now the boss of %s [%s]'):format(gang.name, gang.tag), 'success')
    reply(source, ('created %s — %s [%s]'):format(gang.id, gang.name, gang.tag))
end, true)

RegisterCommand('gangs_disband', function(source, args)
    if not isAdmin(source) then return end
    local gang = gangs[args[1] or '']
    if not gang then reply(source, 'unknown gang id (see gangs_list)') return end
    local id = gang.id
    forceDisband(gang)
    reply(source, ('disbanded %s'):format(id))
end, true)
