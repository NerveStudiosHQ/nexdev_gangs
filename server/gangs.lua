Gangs = {}

local gangs       = {}
local memberIndex = {}
local invites     = {}

local PERM_KEYS = {
    invite = true, kick = true, promote = true, disband = true, war = true, turf = true,
    deposit = true, withdraw = true, logs = true, missions = true, contracts = true,
    manage = true, ranks = true,
}

-- Writes are coalesced. A mutation flags what changed and a flush 500ms later
-- persists everything in one transaction, so a busy tick costs a single round
-- trip instead of one per change.
--
-- A row can legitimately be flagged deleted AND dirty in the same window: gang
-- ids are slugs of the name, so disbanding "Vagos" and founding a new "Vagos"
-- seconds later reuses the id. The flush emits deletes before upserts, which
-- makes that sequence land correctly — the old gang's members and history are
-- cascaded away first, and the new gang is written on top of a clean slate.
local dirtyGangs   = {} -- [gangId]     = true  → upsert the gang row
local deletedGangs = {} -- [gangId]     = true  → delete it (cascades)
local dirtyMembers = {} -- [identifier] = true  → upsert the member row
local deletedMembers = {} -- [identifier] = true → delete the member row
local dirtyNotes   = {} -- [identifier] = true  → rewrite the member's notes
local dirtyStrikes = {} -- [identifier] = true  → rewrite the member's strikes
local pendingLogs  = {} -- [gangId]     = { entry, ... } awaiting insert
local pendingTx    = {}
local trimLogs     = {} -- [gangId]     = how many oldest rows to drop
local trimTx       = {}
local flushQueued  = false

local flush

local function save(gangId)
    if gangId then dirtyGangs[gangId] = true end
    if flushQueued then return end
    flushQueued = true
    SetTimeout(500, function()
        flushQueued = false
        flush()
    end)
end

local function saveMember(identifier)
    dirtyMembers[identifier] = true
    save()
end

local function saveNotes(identifier)
    dirtyNotes[identifier] = true
    save()
end

local function saveStrikes(identifier)
    dirtyStrikes[identifier] = true
    save()
end

--- Cancels every queued write for a gang that is being deleted.
local function dropGangWrites(gangId)
    dirtyGangs[gangId] = nil
    pendingLogs[gangId] = nil
    pendingTx[gangId]   = nil
    trimLogs[gangId]    = nil
    trimTx[gangId]      = nil
end

--- Cancels every queued write for a member that is being deleted.
local function dropMemberWrites(identifier)
    dirtyMembers[identifier] = nil
    dirtyNotes[identifier]   = nil
    dirtyStrikes[identifier] = nil
end

local GANG_UPSERT = [[
INSERT INTO `nexdev_gangs_gangs`
    (`id`, `name`, `tag`, `color_r`, `color_g`, `color_b`, `created`, `bank`, `rep`, `ranks`,
     `stat_kills`, `stat_deaths`, `stat_captures`, `stat_missions`, `stat_contracts`, `stat_earned`)
VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
ON DUPLICATE KEY UPDATE
    `name` = VALUES(`name`), `tag` = VALUES(`tag`),
    `color_r` = VALUES(`color_r`), `color_g` = VALUES(`color_g`), `color_b` = VALUES(`color_b`),
    `bank` = VALUES(`bank`), `rep` = VALUES(`rep`), `ranks` = VALUES(`ranks`),
    `stat_kills` = VALUES(`stat_kills`), `stat_deaths` = VALUES(`stat_deaths`),
    `stat_captures` = VALUES(`stat_captures`), `stat_missions` = VALUES(`stat_missions`),
    `stat_contracts` = VALUES(`stat_contracts`), `stat_earned` = VALUES(`stat_earned`)
]]

local MEMBER_UPSERT = [[
INSERT INTO `nexdev_gangs_members`
    (`identifier`, `gang_id`, `name`, `callsign`, `rank`, `joined`, `last_seen`, `playtime`)
VALUES (?, ?, ?, ?, ?, ?, ?, ?)
ON DUPLICATE KEY UPDATE
    `gang_id` = VALUES(`gang_id`), `name` = VALUES(`name`), `callsign` = VALUES(`callsign`),
    `rank` = VALUES(`rank`), `joined` = VALUES(`joined`),
    `last_seen` = VALUES(`last_seen`), `playtime` = VALUES(`playtime`)
]]

--- Rebuilds a member's notes or strikes table from memory (at most 10 rows).
local function rewriteList(q, table_, column, identifier, list)
    q[#q + 1] = {
        query = ('DELETE FROM `%s` WHERE `identifier` = ?'):format(table_),
        values = { identifier },
    }
    -- Stored newest-first in memory; insert oldest-first so the auto-increment
    -- id preserves the order on the way back in.
    for i = #list, 1, -1 do
        local e = list[i]
        q[#q + 1] = {
            query = ('INSERT INTO `%s` (`identifier`, `t`, `author`, `%s`) VALUES (?, ?, ?, ?)')
                :format(table_, column),
            values = { identifier, e.t or 0, e.by or '', e.text or '' },
        }
    end
end

--- Deletes go first, then gang rows, then members, then their children, so
--- foreign keys are always satisfied inside the transaction and a row deleted
--- and recreated inside the same window ends up in the right state.
local function buildFlush(gangSet, gangDel, memberSet, memberDel, noteSet, strikeSet, logs, tx, ltrim, ttrim)
    local q = {}

    for gangId in pairs(gangDel) do
        q[#q + 1] = { query = 'DELETE FROM `nexdev_gangs_gangs` WHERE `id` = ?', values = { gangId } }
    end
    for identifier in pairs(memberDel) do
        q[#q + 1] = {
            query = 'DELETE FROM `nexdev_gangs_members` WHERE `identifier` = ?',
            values = { identifier },
        }
    end

    for gangId in pairs(gangSet) do
        local gang = gangs[gangId]
        if gang then
            local c, s = gang.color or {}, gang.stats
            q[#q + 1] = {
                query = GANG_UPSERT,
                values = {
                    gang.id, gang.name, gang.tag, c.r, c.g, c.b, gang.created,
                    gang.bank, gang.rep, json.encode(gang.ranks),
                    s.kills, s.deaths, s.captures, s.missions, s.contracts, s.earned,
                },
            }
        end
    end

    for identifier in pairs(memberSet) do
        local gangId = memberIndex[identifier]
        local m = gangId and gangs[gangId] and gangs[gangId].members[identifier] or nil
        if m then
            q[#q + 1] = {
                query = MEMBER_UPSERT,
                values = {
                    identifier, gangId, m.name, m.callsign, m.rank,
                    m.joined or 0, m.lastSeen or m.joined or 0, m.playtime or 0,
                },
            }
        end
    end

    for identifier in pairs(noteSet) do
        local gangId = memberIndex[identifier]
        local m = gangId and gangs[gangId] and gangs[gangId].members[identifier] or nil
        if m then rewriteList(q, 'nexdev_gangs_member_notes', 'text', identifier, m.notes) end
    end
    for identifier in pairs(strikeSet) do
        local gangId = memberIndex[identifier]
        local m = gangId and gangs[gangId] and gangs[gangId].members[identifier] or nil
        if m then rewriteList(q, 'nexdev_gangs_member_strikes', 'text', identifier, m.strikes) end
    end

    for gangId, list in pairs(logs) do
        if gangs[gangId] then
            for i = #list, 1, -1 do
                local l = list[i]
                q[#q + 1] = {
                    query = 'INSERT INTO `nexdev_gangs_logs` (`gang_id`, `t`, `kind`, `text`) VALUES (?, ?, ?, ?)',
                    values = { gangId, l.t, l.kind, l.text },
                }
            end
        end
    end
    for gangId, list in pairs(tx) do
        if gangs[gangId] then
            for i = #list, 1, -1 do
                local t = list[i]
                q[#q + 1] = {
                    query = 'INSERT INTO `nexdev_gangs_transactions` (`gang_id`, `t`, `kind`, `actor`, '
                         .. '`amount`, `balance`) VALUES (?, ?, ?, ?, ?, ?)',
                    values = { gangId, t.t, t.kind, t.by, t.amount, t.bal },
                }
            end
        end
    end

    -- The count is ours, never player input, so it is safe to inline — MySQL
    -- does not accept a placeholder for LIMIT in a DELETE.
    for gangId, n in pairs(ltrim) do
        if gangs[gangId] then
            q[#q + 1] = {
                query = ('DELETE FROM `nexdev_gangs_logs` WHERE `gang_id` = ? ORDER BY `id` ASC LIMIT %d')
                    :format(math.floor(n)),
                values = { gangId },
            }
        end
    end
    for gangId, n in pairs(ttrim) do
        if gangs[gangId] then
            q[#q + 1] = {
                query = ('DELETE FROM `nexdev_gangs_transactions` WHERE `gang_id` = ? ORDER BY `id` ASC LIMIT %d')
                    :format(math.floor(n)),
                values = { gangId },
            }
        end
    end

    return q
end

--- Puts a failed batch back in the queue so the next flush retries it. Anything
--- that changed while the transaction was in flight is kept and ordered after.
local function requeue(gangSet, gangDel, memberSet, memberDel, noteSet, strikeSet, logs, tx, ltrim, ttrim)
    for k in pairs(gangSet) do dirtyGangs[k] = true end
    for k in pairs(gangDel) do deletedGangs[k] = true end
    for k in pairs(memberSet) do dirtyMembers[k] = true end
    for k in pairs(memberDel) do deletedMembers[k] = true end
    for k in pairs(noteSet) do dirtyNotes[k] = true end
    for k in pairs(strikeSet) do dirtyStrikes[k] = true end
    for gangId, list in pairs(logs) do
        local now = pendingLogs[gangId]
        if not now then pendingLogs[gangId] = list
        else for _, e in ipairs(list) do now[#now + 1] = e end end
    end
    for gangId, list in pairs(tx) do
        local now = pendingTx[gangId]
        if not now then pendingTx[gangId] = list
        else for _, e in ipairs(list) do now[#now + 1] = e end end
    end
    for gangId, n in pairs(ltrim) do trimLogs[gangId] = (trimLogs[gangId] or 0) + n end
    for gangId, n in pairs(ttrim) do trimTx[gangId] = (trimTx[gangId] or 0) + n end
end

function flush()
    -- Swap the queues out before awaiting so mutations that land mid-transaction
    -- are picked up by the next flush instead of being dropped.
    local gangSet, gangDel = dirtyGangs, deletedGangs
    local memberSet, memberDel = dirtyMembers, deletedMembers
    local noteSet, strikeSet = dirtyNotes, dirtyStrikes
    local logs, tx, ltrim, ttrim = pendingLogs, pendingTx, trimLogs, trimTx
    dirtyGangs, deletedGangs, dirtyMembers, deletedMembers = {}, {}, {}, {}
    dirtyNotes, dirtyStrikes = {}, {}
    pendingLogs, pendingTx, trimLogs, trimTx = {}, {}, {}, {}

    local q = buildFlush(gangSet, gangDel, memberSet, memberDel, noteSet, strikeSet, logs, tx, ltrim, ttrim)
    if not DB.Transaction(q) then
        requeue(gangSet, gangDel, memberSet, memberDel, noteSet, strikeSet, logs, tx, ltrim, ttrim)
    end
end

--- Deletes a gang on the next flush. Foreign keys cascade the members, notes,
--- strikes, logs, transactions, claimed turfs, influence, wars, cooldowns and
--- contracts, so this one statement removes every trace of it.
local function deleteGang(gangId)
    dropGangWrites(gangId)
    deletedGangs[gangId] = true
    save()
end

local function deleteMember(identifier)
    dropMemberWrites(identifier)
    deletedMembers[identifier] = true
    save()
end

local function defaultRanks()
    local out = {}
    for i, r in ipairs(Config.Ranks) do
        local perms = {}
        for k, v in pairs(r.perms) do perms[k] = v end
        out[i] = { name = r.name, perms = perms }
    end
    return out
end

local function ensureGang(gang)
    if type(gang.ranks) ~= 'table' or #gang.ranks < 2 then gang.ranks = defaultRanks() end
    gang.bank = tonumber(gang.bank) or 0
    gang.rep = tonumber(gang.rep) or 0
    gang.stats = type(gang.stats) == 'table' and gang.stats or {}
    local s = gang.stats
    s.kills = s.kills or 0
    s.deaths = s.deaths or 0
    s.captures = s.captures or 0
    s.missions = s.missions or 0
    s.contracts = s.contracts or 0
    s.earned = s.earned or 0
    gang.log = type(gang.log) == 'table' and gang.log or {}
    gang.tx = type(gang.tx) == 'table' and gang.tx or {}
    for _, m in pairs(gang.members or {}) do
        m.lastSeen = m.lastSeen or m.joined
        m.playtime = m.playtime or 0
        m.notes = type(m.notes) == 'table' and m.notes or {}
        m.strikes = type(m.strikes) == 'table' and m.strikes or {}
    end
end

--- Appends to a bounded, newest-first in-memory list. Rows arrive newest-first
--- from the query, so anything past the cap is simply dropped.
local function appendCapped(list, max, entry)
    if #list >= max then return end
    list[#list + 1] = entry
end

local function load()
    for _, r in ipairs(MySQL.query.await('SELECT * FROM `nexdev_gangs_gangs`') or {}) do
        local ok, ranks = pcall(json.decode, r.ranks)
        local gang = {
            id      = r.id,
            name    = r.name,
            tag     = r.tag,
            created = r.created,
            bank    = r.bank,
            rep     = r.rep,
            ranks   = (ok and type(ranks) == 'table') and ranks or nil,
            members = {},
            stats   = {
                kills     = r.stat_kills,
                deaths    = r.stat_deaths,
                captures  = r.stat_captures,
                missions  = r.stat_missions,
                contracts = r.stat_contracts,
                earned    = r.stat_earned,
            },
            log     = {},
            tx      = {},
        }
        if r.color_r then
            gang.color = { r = r.color_r, g = r.color_g, b = r.color_b }
        end
        gangs[r.id] = gang
    end

    for _, r in ipairs(MySQL.query.await('SELECT * FROM `nexdev_gangs_members`') or {}) do
        local gang = gangs[r.gang_id]
        if gang then
            gang.members[r.identifier] = {
                name     = r.name,
                callsign = r.callsign,
                rank     = r.rank,
                joined   = r.joined,
                lastSeen = r.last_seen,
                playtime = r.playtime,
                notes    = {},
                strikes  = {},
            }
            memberIndex[r.identifier] = r.gang_id
        end
    end

    local function memberOf(identifier)
        local gangId = memberIndex[identifier]
        return gangId and gangs[gangId] and gangs[gangId].members[identifier] or nil
    end

    for _, r in ipairs(MySQL.query.await(
        'SELECT * FROM `nexdev_gangs_member_notes` ORDER BY `id` DESC') or {}) do
        local m = memberOf(r.identifier)
        if m then appendCapped(m.notes, 10, { t = r.t, by = r.author, text = r.text }) end
    end
    for _, r in ipairs(MySQL.query.await(
        'SELECT * FROM `nexdev_gangs_member_strikes` ORDER BY `id` DESC') or {}) do
        local m = memberOf(r.identifier)
        if m then appendCapped(m.strikes, 10, { t = r.t, by = r.author, text = r.text }) end
    end

    for _, r in ipairs(MySQL.query.await('SELECT * FROM `nexdev_gangs_logs` ORDER BY `id` DESC') or {}) do
        local gang = gangs[r.gang_id]
        if gang then
            appendCapped(gang.log, Config.Log.Max, { t = r.t, kind = r.kind, text = r.text })
        end
    end
    for _, r in ipairs(MySQL.query.await('SELECT * FROM `nexdev_gangs_transactions` ORDER BY `id` DESC') or {}) do
        local gang = gangs[r.gang_id]
        if gang then
            appendCapped(gang.tx, Config.Bank.MaxTx,
                { t = r.t, kind = r.kind, by = r.actor, amount = r.amount, bal = r.balance })
        end
    end

    for _, gang in pairs(gangs) do
        ensureGang(gang)
        for _, m in pairs(gang.members) do
            if type(m.rank) ~= 'number' or m.rank < 1 then m.rank = 1 end
            if m.rank > #gang.ranks then m.rank = #gang.ranks end
        end
    end
end
DB.OnLoad(load)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    if DB.Ready() then flush() end
end)

local function bossRank(gang)
    return #gang.ranks
end

local function rankPerms(gang, rank)
    local def = gang.ranks[rank]
    return def and def.perms or {}
end

local function rankName(gang, rank)
    local def = gang.ranks[rank]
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

local function repLevel(gang)
    local lvl = 1
    for i, l in ipairs(Config.Rep.Levels) do
        if gang.rep >= l.rep then lvl = i end
    end
    return lvl, Config.Rep.Levels[lvl].name
end

local function maxMembersOf(gang)
    local lvl = repLevel(gang)
    return Config.Gang.MaxMembers + (lvl - 1) * Config.Rep.MemberSlotsPerLevel
end

local function sanitizeText(str, max)
    if type(str) ~= 'string' then return nil end
    str = str:gsub('%c', ''):gsub('%s+', ' '):gsub('^%s', ''):gsub('%s$', '')
    if #str < 1 then return nil end
    return str:sub(1, max)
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
    return rankPerms(gang, gang.members[identifier].rank)[perm] == true
end

function Gangs.NotifyGang(gangId, message, ntype, permFilter)
    local gang = gangs[gangId]
    if not gang then return end
    local online = onlineMap()
    for identifier, m in pairs(gang.members) do
        local src = online[identifier]
        if src and (not permFilter or rankPerms(gang, m.rank)[permFilter] == true) then
            Bridge.Notify(src, message, ntype)
        end
    end
end

function Gangs.Log(gangId, kind, text)
    local gang = gangs[gangId]
    if not gang then return end
    local entry = { t = os.time(), kind = kind, text = text }
    table.insert(gang.log, 1, entry)
    pendingLogs[gangId] = pendingLogs[gangId] or {}
    table.insert(pendingLogs[gangId], 1, entry)
    while #gang.log > Config.Log.Max do
        table.remove(gang.log)
        trimLogs[gangId] = (trimLogs[gangId] or 0) + 1
    end
    save()
end

function Gangs.BankAdd(gangId, amount, kind, actorName)
    local gang = gangs[gangId]
    if not gang then return false end
    amount = math.floor(amount)
    if amount < 0 and gang.bank + amount < 0 then return false end
    gang.bank = gang.bank + amount
    if amount > 0 then gang.stats.earned = gang.stats.earned + amount end
    local entry = { t = os.time(), kind = kind, by = actorName, amount = amount, bal = gang.bank }
    table.insert(gang.tx, 1, entry)
    pendingTx[gangId] = pendingTx[gangId] or {}
    table.insert(pendingTx[gangId], 1, entry)
    while #gang.tx > Config.Bank.MaxTx do
        table.remove(gang.tx)
        trimTx[gangId] = (trimTx[gangId] or 0) + 1
    end
    save(gangId)
    return true
end

function Gangs.AddRep(gangId, amount)
    local gang = gangs[gangId]
    if not gang then return end
    local before = repLevel(gang)
    gang.rep = math.max(0, gang.rep + math.floor(amount))
    local after, name = repLevel(gang)
    if after > before then
        Gangs.NotifyGang(gangId, ('Your gang reached a new level: %s'):format(name), 'success')
        Gangs.Log(gangId, 'rep', ('Reached level %s'):format(name))
    end
    save(gangId)
end

function Gangs.Stat(gangId, key, n)
    local gang = gangs[gangId]
    if not gang then return end
    gang.stats[key] = (gang.stats[key] or 0) + (n or 1)
    save(gangId)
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
            callsign = m.callsign,
            rank     = m.rank,
            rankName = rankName(gang, m.rank),
            online   = online[identifier] ~= nil,
            self     = identifier == viewerIdentifier,
            boss     = m.rank == bossRank(gang),
            joined   = m.joined,
            lastSeen = m.lastSeen,
            playtime = m.playtime,
            notes    = m.notes,
            strikes  = m.strikes,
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
        for i, r in ipairs(gang.ranks) do ranks[i] = r.name end

        local now = os.time()
        local dailyIncome = 0
        local tx = {}
        for i, t in ipairs(gang.tx) do
            if i <= 20 then tx[i] = t end
            if t.amount > 0 and now - t.t <= 86400
                and (t.kind == 'territory' or t.kind == 'mission' or t.kind == 'contract') then
                dailyIncome = dailyIncome + t.amount
            end
        end
        local log = {}
        for i, l in ipairs(gang.log) do
            if i > 30 then break end
            log[i] = l
        end

        local level, levelName = repLevel(gang)
        local nextLevel = Config.Rep.Levels[level + 1]
        local perms = rankPerms(gang, me.rank)

        return {
            inGang   = true,
            currency = Config.CurrencySymbol,
            turf     = Turfs and Turfs.PanelPayload(gang.id, perms) or nil,
            ops      = Ops and Ops.PanelPayload(gang.id, perms) or nil,
            gang = {
                id           = gang.id,
                name         = gang.name,
                tag          = gang.tag,
                color        = Gangs.ColorOf(gang.id),
                created      = gang.created,
                maxMembers   = maxMembersOf(gang),
                memberCount  = #members,
                onlineCount  = onlineCount,
                myRank       = me.rank,
                myPerms      = perms,
                ranks        = ranks,
                ranksFull    = gang.ranks,
                members      = members,
                bank         = gang.bank,
                rep          = gang.rep,
                level        = level,
                levelName    = levelName,
                nextLevelRep = nextLevel and nextLevel.rep or nil,
                dailyIncome  = dailyIncome,
                turfsOwned   = Turfs and Turfs.OwnedCount(gang.id) or 0,
                stats        = gang.stats,
                tx           = tx,
                log          = log,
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
    local gang = {
        id      = id,
        name    = name,
        tag     = tag,
        color   = color,
        created = os.time(),
        members = {},
    }
    ensureGang(gang)
    gang.members[founderIdentifier] = { name = founderName, rank = #gang.ranks, joined = os.time() }
    ensureGang(gang)
    gangs[id] = gang
    memberIndex[founderIdentifier] = id
    invites[founderIdentifier] = nil
    save(id)
    saveMember(founderIdentifier)
    return gang
end

CreateThread(function()
    while true do
        Wait(60000)
        if DB.Ready() then
            for identifier in pairs(onlineMap()) do
                local gang = gangOf(identifier)
                if gang then
                    local m = gang.members[identifier]
                    m.playtime = (m.playtime or 0) + 60
                    m.lastSeen = os.time()
                    saveMember(identifier)
                end
            end
        end
    end
end)

AddEventHandler('playerDropped', function()
    local src = source
    local identifier = Bridge.GetIdentifier(src)
    local gang = identifier and gangOf(identifier) or nil
    if gang then
        gang.members[identifier].lastSeen = os.time()
        saveMember(identifier)
    end
end)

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
    if not rankPerms(gang, gang.members[identifier].rank).invite then
        return { ok = false, error = 'no_permission' }
    end
    if memberCount(gang) >= maxMembersOf(gang) then return { ok = false, error = 'gang_full' } end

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
    if memberCount(gang) >= maxMembersOf(gang) then return { ok = false, error = 'gang_full' } end

    local name = Bridge.GetCharName(src)
    gang.members[identifier] = {
        name = name, rank = 1, joined = os.time(),
        lastSeen = os.time(), playtime = 0, notes = {}, strikes = {},
    }
    memberIndex[identifier] = gang.id
    invites[identifier] = nil
    Gangs.Log(gang.id, 'member', ('%s joined the gang'):format(name))
    saveMember(identifier)
    pushRefresh(gang)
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
    if not rankPerms(gang, myRank).promote then return { ok = false, error = 'no_permission' } end

    local target = gang.members[payload.member]
    if not target or payload.member == identifier then return { ok = false, error = 'bad_request' } end

    local newRank = math.floor(payload.rank)
    if target.rank >= myRank or newRank >= myRank or newRank >= bossRank(gang) or newRank < 1 then
        return { ok = false, error = 'no_permission' }
    end
    if newRank == target.rank then return { ok = true, data = payloadFor(src) } end

    local promoted = newRank > target.rank
    target.rank = newRank
    Gangs.Log(gang.id, 'member', ('%s %s %s to %s'):format(
        gang.members[identifier].name, promoted and 'promoted' or 'demoted',
        target.name, rankName(gang, newRank)))
    saveMember(payload.member)

    local targetSrc = onlineMap()[payload.member]
    if targetSrc then
        Bridge.Notify(targetSrc, ('You were %s to %s'):format(
            promoted and 'promoted' or 'demoted', rankName(gang, newRank)), promoted and 'success' or 'error')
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
    if not rankPerms(gang, myRank).kick then return { ok = false, error = 'no_permission' } end

    local target = gang.members[payload.member]
    if not target or payload.member == identifier then return { ok = false, error = 'bad_request' } end
    if target.rank >= myRank then return { ok = false, error = 'no_permission' } end

    Gangs.Log(gang.id, 'member', ('%s kicked %s'):format(gang.members[identifier].name, target.name))
    gang.members[payload.member] = nil
    memberIndex[payload.member] = nil
    deleteMember(payload.member)

    local targetSrc = onlineMap()[payload.member]
    if targetSrc then
        Bridge.Notify(targetSrc, ('You were kicked from %s'):format(gang.name), 'error')
    end
    pushRefresh(gang, targetSrc and { targetSrc } or nil)
    return { ok = true, data = payloadFor(src) }
end)

Callback.Register('leaveGang', function(src, _)
    local identifier = Bridge.GetIdentifier(src)
    local gang = gangOf(identifier)
    if not gang then return { ok = false, error = 'no_gang' } end

    local me = gang.members[identifier]
    if me.rank == bossRank(gang) and memberCount(gang) > 1 then
        return { ok = false, error = 'boss_cannot_leave' }
    end

    Gangs.Log(gang.id, 'member', ('%s left the gang'):format(me.name))
    gang.members[identifier] = nil
    memberIndex[identifier] = nil
    if memberCount(gang) == 0 then
        local removedId = gang.id
        gangs[removedId] = nil
        gang = nil
        if Turfs then Turfs.OnGangRemoved(removedId) end
        if Ops then Ops.OnGangRemoved(removedId) end
        dropMemberWrites(identifier)
        deleteGang(removedId)
    else
        deleteMember(identifier)
    end
    pushRefresh(gang, { src })
    return { ok = true, data = payloadFor(src) }
end)

Callback.Register('disbandGang', function(src, _)
    local identifier = Bridge.GetIdentifier(src)
    local gang = gangOf(identifier)
    if not gang then return { ok = false, error = 'no_gang' } end
    if not rankPerms(gang, gang.members[identifier].rank).disband then
        return { ok = false, error = 'no_permission' }
    end

    local online = onlineMap()
    local affected = {}
    for memberId in pairs(gang.members) do
        memberIndex[memberId] = nil
        dropMemberWrites(memberId)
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
    if Ops then Ops.OnGangRemoved(gang.id) end
    deleteGang(gang.id)
    pushRefresh(nil, affected)
    return { ok = true, data = payloadFor(src) }
end)

Callback.Register('bank:deposit', function(src, payload)
    if type(payload) ~= 'table' then return { ok = false, error = 'bad_request' } end
    if not Util.RateLimit(src, 'bank', 1000) then return { ok = false, error = 'slow_down' } end
    local identifier = Bridge.GetIdentifier(src)
    local gang = gangOf(identifier)
    if not gang then return { ok = false, error = 'no_gang' } end
    if not rankPerms(gang, gang.members[identifier].rank).deposit then
        return { ok = false, error = 'no_permission' }
    end
    local amount = math.floor(tonumber(payload.amount) or 0)
    if amount < 1 or amount > 10000000 then return { ok = false, error = 'bad_request' } end
    if not Bridge.RemoveMoney(src, amount, 'cash') then return { ok = false, error = 'no_money' } end

    local name = gang.members[identifier].name
    Gangs.BankAdd(gang.id, amount, 'deposit', name)
    Gangs.Log(gang.id, 'bank', ('%s deposited %s%d'):format(name, Config.CurrencySymbol, amount))
    pushRefresh(gang)
    return { ok = true, data = payloadFor(src) }
end)

Callback.Register('bank:withdraw', function(src, payload)
    if type(payload) ~= 'table' then return { ok = false, error = 'bad_request' } end
    if not Util.RateLimit(src, 'bank', 1000) then return { ok = false, error = 'slow_down' } end
    local identifier = Bridge.GetIdentifier(src)
    local gang = gangOf(identifier)
    if not gang then return { ok = false, error = 'no_gang' } end
    if not rankPerms(gang, gang.members[identifier].rank).withdraw then
        return { ok = false, error = 'no_permission' }
    end
    local amount = math.floor(tonumber(payload.amount) or 0)
    if amount < 1 then return { ok = false, error = 'bad_request' } end
    if gang.bank < amount then return { ok = false, error = 'bank_empty' } end

    local name = gang.members[identifier].name
    Gangs.BankAdd(gang.id, -amount, 'withdraw', name)
    Bridge.AddMoney(src, amount, 'cash')
    Gangs.Log(gang.id, 'bank', ('%s withdrew %s%d'):format(name, Config.CurrencySymbol, amount))
    pushRefresh(gang)
    return { ok = true, data = payloadFor(src) }
end)

local function manageTarget(src, memberKey, allowSelf)
    local identifier = Bridge.GetIdentifier(src)
    local gang = gangOf(identifier)
    if not gang then return nil, 'no_gang' end
    local me = gang.members[identifier]
    if not rankPerms(gang, me.rank).manage then return nil, 'no_permission' end
    local target = gang.members[memberKey or '']
    if not target then return nil, 'bad_request' end
    if memberKey ~= identifier and target.rank >= me.rank then return nil, 'no_permission' end
    if memberKey == identifier and not allowSelf then return nil, 'bad_request' end
    return gang, target, me
end

Callback.Register('member:setCallsign', function(src, payload)
    if type(payload) ~= 'table' then return { ok = false, error = 'bad_request' } end
    local gang, target = manageTarget(src, payload.member, true)
    if not gang then return { ok = false, error = target } end
    if payload.callsign == '' or payload.callsign == nil then
        target.callsign = nil
    else
        local cs = sanitizeText(payload.callsign, 14)
        if not cs then return { ok = false, error = 'bad_name' } end
        target.callsign = cs
    end
    saveMember(payload.member)
    pushRefresh(gang)
    return { ok = true, data = payloadFor(src) }
end)

Callback.Register('member:addNote', function(src, payload)
    if type(payload) ~= 'table' then return { ok = false, error = 'bad_request' } end
    local gang, target, me = manageTarget(src, payload.member, false)
    if not gang then return { ok = false, error = target } end
    local text = sanitizeText(payload.text, 100)
    if not text then return { ok = false, error = 'bad_request' } end
    table.insert(target.notes, 1, { t = os.time(), by = me.name, text = text })
    while #target.notes > 10 do table.remove(target.notes) end
    saveNotes(payload.member)
    pushRefresh(gang)
    return { ok = true, data = payloadFor(src) }
end)

Callback.Register('member:delNote', function(src, payload)
    if type(payload) ~= 'table' then return { ok = false, error = 'bad_request' } end
    local gang, target = manageTarget(src, payload.member, false)
    if not gang then return { ok = false, error = target } end
    local idx = math.floor(tonumber(payload.index) or 0)
    if target.notes[idx] then table.remove(target.notes, idx) end
    saveNotes(payload.member)
    pushRefresh(gang)
    return { ok = true, data = payloadFor(src) }
end)

Callback.Register('member:addStrike', function(src, payload)
    if type(payload) ~= 'table' then return { ok = false, error = 'bad_request' } end
    local gang, target, me = manageTarget(src, payload.member, false)
    if not gang then return { ok = false, error = target } end
    local reason = sanitizeText(payload.reason, 100)
    if not reason then return { ok = false, error = 'bad_request' } end
    table.insert(target.strikes, 1, { t = os.time(), by = me.name, text = reason })
    while #target.strikes > 10 do table.remove(target.strikes) end
    Gangs.Log(gang.id, 'member', ('%s gave %s a strike: %s'):format(me.name, target.name, reason))
    saveStrikes(payload.member)

    local targetSrc = onlineMap()[payload.member]
    if targetSrc then
        Bridge.Notify(targetSrc, ('You received a strike: %s'):format(reason), 'error')
    end
    pushRefresh(gang)
    return { ok = true, data = payloadFor(src) }
end)

Callback.Register('member:clearStrikes', function(src, payload)
    if type(payload) ~= 'table' then return { ok = false, error = 'bad_request' } end
    local gang, target = manageTarget(src, payload.member, false)
    if not gang then return { ok = false, error = target } end
    target.strikes = {}
    saveStrikes(payload.member)
    pushRefresh(gang)
    return { ok = true, data = payloadFor(src) }
end)

Callback.Register('ranks:update', function(src, payload)
    if type(payload) ~= 'table' or type(payload.ranks) ~= 'table' then
        return { ok = false, error = 'bad_request' }
    end
    if not Util.RateLimit(src, 'ranks', 1000) then return { ok = false, error = 'slow_down' } end
    local identifier = Bridge.GetIdentifier(src)
    local gang = gangOf(identifier)
    if not gang then return { ok = false, error = 'no_gang' } end
    if not rankPerms(gang, gang.members[identifier].rank).ranks then
        return { ok = false, error = 'no_permission' }
    end

    local list = payload.ranks
    local n = #list
    if n < 2 or n > 10 then return { ok = false, error = 'bad_request' } end

    local newRanks = {}
    for i = 1, n do
        local r = list[i]
        if type(r) ~= 'table' then return { ok = false, error = 'bad_request' } end
        local name = Util.SanitizeGangName(tostring(r.name or ''), 2, 18)
        if not name then return { ok = false, error = 'bad_name' } end
        local perms = {}
        if type(r.perms) == 'table' then
            for k in pairs(PERM_KEYS) do
                if r.perms[k] == true then perms[k] = true end
            end
        end
        newRanks[i] = { name = name, perms = perms }
    end
    for k in pairs(PERM_KEYS) do newRanks[n].perms[k] = true end

    local oldBoss = bossRank(gang)
    gang.ranks = newRanks
    for memberId, m in pairs(gang.members) do
        if m.rank == oldBoss then m.rank = n
        elseif m.rank >= n then m.rank = n - 1 end
        saveMember(memberId)
    end
    Gangs.Log(gang.id, 'member', ('%s updated the rank ladder'):format(gang.members[identifier].name))
    save(gang.id)
    pushRefresh(gang)
    return { ok = true, data = payloadFor(src) }
end)

local function forceDisband(gang)
    local online = onlineMap()
    local affected = {}
    for memberId in pairs(gang.members) do
        memberIndex[memberId] = nil
        dropMemberWrites(memberId)
        local memberSrc = online[memberId]
        if memberSrc then
            affected[#affected + 1] = memberSrc
            Bridge.Notify(memberSrc, ('%s has been disbanded'):format(gang.name), 'error')
        end
    end
    gangs[gang.id] = nil
    if Turfs then Turfs.OnGangRemoved(gang.id) end
    if Ops then Ops.OnGangRemoved(gang.id) end
    deleteGang(gang.id)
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
    return { ok = true, adminData = adminPayload() }
end)

Callback.Register('admin:setColor', function(src, payload)
    if not adminAllowed(src) then return { ok = false, error = 'no_permission' } end
    if type(payload) ~= 'table' then return { ok = false, error = 'bad_request' } end
    local gang = gangs[payload.gangId or '']
    local color = Util.SanitizeColor(payload.color)
    if not gang or not color then return { ok = false, error = 'bad_request' } end

    gang.color = color
    save(gang.id)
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
