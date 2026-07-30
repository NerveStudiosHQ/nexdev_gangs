-- Persistence. Every bit of gang state lives in MySQL through oxmysql; the
-- schema is created on first start and every table is prefixed `nexdev_gangs_`.
--
-- Loading is asynchronous, so the modules that own state (gangs, turfs, ops)
-- register a loader here instead of reading at file scope. DB.Ready() stays
-- false until the schema is up, any legacy KVP data has been migrated and every
-- loader has run — nothing may read or write gang state before then.

DB = {}

local ready   = false
local loaders = {}

--- Registers a loader, run once in registration order once the schema is up.
function DB.OnLoad(fn)
    loaders[#loaders + 1] = fn
end

--- True once stored state has been loaded into memory and writes are safe.
function DB.Ready()
    return ready
end

-- ═══════════════════════════════════════════════════════════════════════════
-- SCHEMA
-- ═══════════════════════════════════════════════════════════════════════════
-- Timestamps are unix seconds (os.time). Identifiers are the framework's
-- citizenid / ESX identifier / license, all comfortably inside VARCHAR(64).

local SCHEMA = {
    [[
    CREATE TABLE IF NOT EXISTS `nexdev_gangs_gangs` (
        `id`             VARCHAR(64)      NOT NULL,
        `name`           VARCHAR(64)      NOT NULL,
        `tag`            VARCHAR(16)      NOT NULL,
        `color_r`        TINYINT UNSIGNED          DEFAULT NULL,
        `color_g`        TINYINT UNSIGNED          DEFAULT NULL,
        `color_b`        TINYINT UNSIGNED          DEFAULT NULL,
        `created`        INT UNSIGNED     NOT NULL DEFAULT 0,
        `bank`           BIGINT           NOT NULL DEFAULT 0,
        `rep`            INT              NOT NULL DEFAULT 0,
        `ranks`          LONGTEXT         NOT NULL,
        `stat_kills`     INT              NOT NULL DEFAULT 0,
        `stat_deaths`    INT              NOT NULL DEFAULT 0,
        `stat_captures`  INT              NOT NULL DEFAULT 0,
        `stat_missions`  INT              NOT NULL DEFAULT 0,
        `stat_contracts` INT              NOT NULL DEFAULT 0,
        `stat_earned`    BIGINT           NOT NULL DEFAULT 0,
        PRIMARY KEY (`id`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
    ]],
    [[
    CREATE TABLE IF NOT EXISTS `nexdev_gangs_members` (
        `identifier` VARCHAR(64)      NOT NULL,
        `gang_id`    VARCHAR(64)      NOT NULL,
        `name`       VARCHAR(64)      NOT NULL,
        `callsign`   VARCHAR(32)               DEFAULT NULL,
        `rank`       TINYINT UNSIGNED NOT NULL DEFAULT 1,
        `joined`     INT UNSIGNED     NOT NULL DEFAULT 0,
        `last_seen`  INT UNSIGNED     NOT NULL DEFAULT 0,
        `playtime`   INT UNSIGNED     NOT NULL DEFAULT 0,
        PRIMARY KEY (`identifier`),
        KEY `gang_id` (`gang_id`),
        CONSTRAINT `fk_nexdev_gangs_members_gang` FOREIGN KEY (`gang_id`)
            REFERENCES `nexdev_gangs_gangs` (`id`) ON DELETE CASCADE ON UPDATE CASCADE
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
    ]],
    [[
    CREATE TABLE IF NOT EXISTS `nexdev_gangs_member_notes` (
        `id`         INT UNSIGNED NOT NULL AUTO_INCREMENT,
        `identifier` VARCHAR(64)  NOT NULL,
        `t`          INT UNSIGNED NOT NULL DEFAULT 0,
        `author`     VARCHAR(64)  NOT NULL DEFAULT '',
        `text`       VARCHAR(255) NOT NULL DEFAULT '',
        PRIMARY KEY (`id`),
        KEY `identifier` (`identifier`),
        CONSTRAINT `fk_nexdev_gangs_notes_member` FOREIGN KEY (`identifier`)
            REFERENCES `nexdev_gangs_members` (`identifier`) ON DELETE CASCADE ON UPDATE CASCADE
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
    ]],
    [[
    CREATE TABLE IF NOT EXISTS `nexdev_gangs_member_strikes` (
        `id`         INT UNSIGNED NOT NULL AUTO_INCREMENT,
        `identifier` VARCHAR(64)  NOT NULL,
        `t`          INT UNSIGNED NOT NULL DEFAULT 0,
        `author`     VARCHAR(64)  NOT NULL DEFAULT '',
        `text`       VARCHAR(255) NOT NULL DEFAULT '',
        PRIMARY KEY (`id`),
        KEY `identifier` (`identifier`),
        CONSTRAINT `fk_nexdev_gangs_strikes_member` FOREIGN KEY (`identifier`)
            REFERENCES `nexdev_gangs_members` (`identifier`) ON DELETE CASCADE ON UPDATE CASCADE
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
    ]],
    [[
    CREATE TABLE IF NOT EXISTS `nexdev_gangs_logs` (
        `id`      BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
        `gang_id` VARCHAR(64)     NOT NULL,
        `t`       INT UNSIGNED    NOT NULL DEFAULT 0,
        `kind`    VARCHAR(24)     NOT NULL DEFAULT '',
        `text`    VARCHAR(255)    NOT NULL DEFAULT '',
        PRIMARY KEY (`id`),
        KEY `gang_id` (`gang_id`, `id`),
        CONSTRAINT `fk_nexdev_gangs_logs_gang` FOREIGN KEY (`gang_id`)
            REFERENCES `nexdev_gangs_gangs` (`id`) ON DELETE CASCADE ON UPDATE CASCADE
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
    ]],
    [[
    CREATE TABLE IF NOT EXISTS `nexdev_gangs_transactions` (
        `id`      BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
        `gang_id` VARCHAR(64)     NOT NULL,
        `t`       INT UNSIGNED    NOT NULL DEFAULT 0,
        `kind`    VARCHAR(24)     NOT NULL DEFAULT '',
        `actor`   VARCHAR(64)              DEFAULT NULL,
        `amount`  BIGINT          NOT NULL DEFAULT 0,
        `balance` BIGINT          NOT NULL DEFAULT 0,
        PRIMARY KEY (`id`),
        KEY `gang_id` (`gang_id`, `id`),
        CONSTRAINT `fk_nexdev_gangs_tx_gang` FOREIGN KEY (`gang_id`)
            REFERENCES `nexdev_gangs_gangs` (`id`) ON DELETE CASCADE ON UPDATE CASCADE
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
    ]],
    [[
    CREATE TABLE IF NOT EXISTS `nexdev_gangs_turf_zones` (
        `id`         VARCHAR(64) NOT NULL,
        `label`      VARCHAR(64) NOT NULL,
        `x`          DOUBLE      NOT NULL DEFAULT 0,
        `y`          DOUBLE      NOT NULL DEFAULT 0,
        `z`          DOUBLE      NOT NULL DEFAULT 0,
        `radius`     DOUBLE      NOT NULL DEFAULT 0,
        `created_by` VARCHAR(64) NOT NULL,
        PRIMARY KEY (`id`),
        KEY `created_by` (`created_by`),
        CONSTRAINT `fk_nexdev_gangs_zones_gang` FOREIGN KEY (`created_by`)
            REFERENCES `nexdev_gangs_gangs` (`id`) ON DELETE CASCADE ON UPDATE CASCADE
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
    ]],
    -- zone_id is deliberately not a foreign key: most zones come from
    -- Config.Turf.Zones and only claimed ones exist in nexdev_gangs_turf_zones.
    [[
    CREATE TABLE IF NOT EXISTS `nexdev_gangs_turf_influence` (
        `zone_id` VARCHAR(64) NOT NULL,
        `gang_id` VARCHAR(64) NOT NULL,
        `points`  DOUBLE      NOT NULL DEFAULT 0,
        PRIMARY KEY (`zone_id`, `gang_id`),
        KEY `gang_id` (`gang_id`),
        CONSTRAINT `fk_nexdev_gangs_influence_gang` FOREIGN KEY (`gang_id`)
            REFERENCES `nexdev_gangs_gangs` (`id`) ON DELETE CASCADE ON UPDATE CASCADE
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
    ]],
    [[
    CREATE TABLE IF NOT EXISTS `nexdev_gangs_wars` (
        `id`             VARCHAR(32)  NOT NULL,
        `attacker`       VARCHAR(64)  NOT NULL,
        `defender`       VARCHAR(64)  NOT NULL,
        `state`          VARCHAR(16)  NOT NULL DEFAULT 'proposed',
        `proposed_by`    VARCHAR(64)           DEFAULT NULL,
        `proposed_at`    INT UNSIGNED NOT NULL DEFAULT 0,
        `started_at`     INT UNSIGNED          DEFAULT NULL,
        `ends_at`        INT UNSIGNED          DEFAULT NULL,
        `attacker_kills` INT          NOT NULL DEFAULT 0,
        `defender_kills` INT          NOT NULL DEFAULT 0,
        PRIMARY KEY (`id`),
        KEY `attacker` (`attacker`),
        KEY `defender` (`defender`),
        CONSTRAINT `fk_nexdev_gangs_wars_attacker` FOREIGN KEY (`attacker`)
            REFERENCES `nexdev_gangs_gangs` (`id`) ON DELETE CASCADE ON UPDATE CASCADE,
        CONSTRAINT `fk_nexdev_gangs_wars_defender` FOREIGN KEY (`defender`)
            REFERENCES `nexdev_gangs_gangs` (`id`) ON DELETE CASCADE ON UPDATE CASCADE
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
    ]],
    [[
    CREATE TABLE IF NOT EXISTS `nexdev_gangs_war_cooldowns` (
        `pair_key` VARCHAR(160) NOT NULL,
        `gang_a`   VARCHAR(64)  NOT NULL,
        `gang_b`   VARCHAR(64)  NOT NULL,
        `until_t`  INT UNSIGNED NOT NULL DEFAULT 0,
        PRIMARY KEY (`pair_key`),
        KEY `gang_a` (`gang_a`),
        KEY `gang_b` (`gang_b`),
        CONSTRAINT `fk_nexdev_gangs_cooldowns_a` FOREIGN KEY (`gang_a`)
            REFERENCES `nexdev_gangs_gangs` (`id`) ON DELETE CASCADE ON UPDATE CASCADE,
        CONSTRAINT `fk_nexdev_gangs_cooldowns_b` FOREIGN KEY (`gang_b`)
            REFERENCES `nexdev_gangs_gangs` (`id`) ON DELETE CASCADE ON UPDATE CASCADE
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
    ]],
    [[
    CREATE TABLE IF NOT EXISTS `nexdev_gangs_contracts` (
        `id`                VARCHAR(32)  NOT NULL,
        `gang_id`           VARCHAR(64)  NOT NULL,
        `placed_by`         VARCHAR(64)           DEFAULT NULL,
        `target_identifier` VARCHAR(64)  NOT NULL,
        `target_name`       VARCHAR(64)  NOT NULL DEFAULT '',
        `reward`            BIGINT       NOT NULL DEFAULT 0,
        `reason`            VARCHAR(120) NOT NULL DEFAULT '',
        `placed_at`         INT UNSIGNED NOT NULL DEFAULT 0,
        `expires_at`        INT UNSIGNED NOT NULL DEFAULT 0,
        PRIMARY KEY (`id`),
        KEY `gang_id` (`gang_id`),
        KEY `target_identifier` (`target_identifier`),
        CONSTRAINT `fk_nexdev_gangs_contracts_gang` FOREIGN KEY (`gang_id`)
            REFERENCES `nexdev_gangs_gangs` (`id`) ON DELETE CASCADE ON UPDATE CASCADE
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
    ]],
    -- Per-character tablet: the device PIN set during first-run setup, plus the
    -- failed-attempt counter behind the lockout. Keyed on the character
    -- identifier and deliberately NOT tied to a gang — the tablet belongs to the
    -- character and survives joining, leaving or disbanding.
    [[
    CREATE TABLE IF NOT EXISTS `nexdev_gangs_devices` (
        `identifier`   VARCHAR(64)      NOT NULL,
        `pin`          VARCHAR(12)      NOT NULL,
        `created`      INT UNSIGNED     NOT NULL DEFAULT 0,
        `updated`      INT UNSIGNED     NOT NULL DEFAULT 0,
        `fails`        SMALLINT UNSIGNED NOT NULL DEFAULT 0,
        `locked_until` INT UNSIGNED     NOT NULL DEFAULT 0,
        PRIMARY KEY (`identifier`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
    ]],
    -- Sequences behind the `war-N` / `custom-N` / `contract-N` ids. They cannot
    -- be AUTO_INCREMENT columns because the ids are strings the UI round-trips,
    -- and they must never reuse a number after a row is deleted.
    [[
    CREATE TABLE IF NOT EXISTS `nexdev_gangs_counters` (
        `name`  VARCHAR(32) NOT NULL,
        `value` BIGINT      NOT NULL DEFAULT 0,
        PRIMARY KEY (`name`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
    ]],
}

--- Reads every counter as a { name = value } map.
function DB.LoadCounters()
    local rows = MySQL.query.await('SELECT `name`, `value` FROM `nexdev_gangs_counters`') or {}
    local out = {}
    for _, r in ipairs(rows) do out[r.name] = tonumber(r.value) or 0 end
    return out
end

--- Query + values pair that persists a counter, for use inside a transaction.
function DB.CounterQuery(name, value)
    return {
        query = 'INSERT INTO `nexdev_gangs_counters` (`name`, `value`) VALUES (?, ?) '
             .. 'ON DUPLICATE KEY UPDATE `value` = VALUES(`value`)',
        values = { name, value },
    }
end

--- Runs a list of { query = , values = } statements as one transaction.
--- Returns true on success; logs and returns false on failure so a bad flush
--- cannot take the resource down mid-tick.
function DB.Transaction(queries)
    if #queries == 0 then return true end
    local ok, err = pcall(MySQL.transaction.await, queries)
    if not ok then
        print(('^1[nexdev_gangs] Database write failed: %s^0'):format(err))
        return false
    end
    return true
end

-- ═══════════════════════════════════════════════════════════════════════════
-- ONE-TIME MIGRATION FROM THE OLD KVP STORE
-- ═══════════════════════════════════════════════════════════════════════════
-- Versions up to 1.0.0 kept everything as JSON in resource KVPs. Move it into
-- MySQL once, then leave the KVP untouched as a cold backup — this only writes
-- when the gang table is still empty, so it can never clobber live data.

local KVP_DATA  = 'nexdev_gangs:data'
local KVP_TURFS = 'nexdev_gangs:turfs'
local KVP_OPS   = 'nexdev_gangs:ops'
local KVP_DONE  = 'nexdev_gangs:migrated'

local function readKvp(key)
    local raw = GetResourceKvpString(key)
    if not raw or raw == '' then return nil end
    local ok, data = pcall(json.decode, raw)
    if not ok or type(data) ~= 'table' then return nil end
    return data
end

local function migrateGangs(data, queries)
    local gangs = 0
    for id, gang in pairs(data) do
        if type(gang) == 'table' and type(gang.name) == 'string' then
            gangs = gangs + 1
            local color = type(gang.color) == 'table' and gang.color or {}
            local stats = type(gang.stats) == 'table' and gang.stats or {}
            queries[#queries + 1] = {
                query = 'INSERT INTO `nexdev_gangs_gangs` (`id`, `name`, `tag`, `color_r`, `color_g`, '
                     .. '`color_b`, `created`, `bank`, `rep`, `ranks`, `stat_kills`, `stat_deaths`, '
                     .. '`stat_captures`, `stat_missions`, `stat_contracts`, `stat_earned`) '
                     .. 'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
                values = {
                    id, gang.name, gang.tag or '', color.r, color.g, color.b,
                    gang.created or os.time(), gang.bank or 0, gang.rep or 0,
                    json.encode(type(gang.ranks) == 'table' and gang.ranks or {}),
                    stats.kills or 0, stats.deaths or 0, stats.captures or 0,
                    stats.missions or 0, stats.contracts or 0, stats.earned or 0,
                },
            }

            for identifier, m in pairs(type(gang.members) == 'table' and gang.members or {}) do
                queries[#queries + 1] = {
                    query = 'INSERT INTO `nexdev_gangs_members` (`identifier`, `gang_id`, `name`, '
                         .. '`callsign`, `rank`, `joined`, `last_seen`, `playtime`) '
                         .. 'VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
                    values = {
                        identifier, id, m.name or 'Unknown', m.callsign, m.rank or 1,
                        m.joined or 0, m.lastSeen or m.joined or 0, m.playtime or 0,
                    },
                }
                for _, n in ipairs(type(m.notes) == 'table' and m.notes or {}) do
                    queries[#queries + 1] = {
                        query = 'INSERT INTO `nexdev_gangs_member_notes` (`identifier`, `t`, `author`, `text`) '
                             .. 'VALUES (?, ?, ?, ?)',
                        values = { identifier, n.t or 0, n.by or '', n.text or '' },
                    }
                end
                for _, s in ipairs(type(m.strikes) == 'table' and m.strikes or {}) do
                    queries[#queries + 1] = {
                        query = 'INSERT INTO `nexdev_gangs_member_strikes` (`identifier`, `t`, `author`, `text`) '
                             .. 'VALUES (?, ?, ?, ?)',
                        values = { identifier, s.t or 0, s.by or '', s.text or '' },
                    }
                end
            end

            -- Both lists are stored newest-first in the KVP; insert oldest-first
            -- so the auto-increment id keeps the same ordering.
            local log = type(gang.log) == 'table' and gang.log or {}
            for i = #log, 1, -1 do
                local l = log[i]
                queries[#queries + 1] = {
                    query = 'INSERT INTO `nexdev_gangs_logs` (`gang_id`, `t`, `kind`, `text`) VALUES (?, ?, ?, ?)',
                    values = { id, l.t or 0, l.kind or '', l.text or '' },
                }
            end
            local tx = type(gang.tx) == 'table' and gang.tx or {}
            for i = #tx, 1, -1 do
                local t = tx[i]
                queries[#queries + 1] = {
                    query = 'INSERT INTO `nexdev_gangs_transactions` (`gang_id`, `t`, `kind`, `actor`, '
                         .. '`amount`, `balance`) VALUES (?, ?, ?, ?, ?, ?)',
                    values = { id, t.t or 0, t.kind or '', t.by, t.amount or 0, t.bal or 0 },
                }
            end
        end
    end
    return gangs
end

local function migrateTurfs(data, queries, known)
    for _, z in ipairs(type(data.customZones) == 'table' and data.customZones or {}) do
        local c = type(z.coords) == 'table' and z.coords or {}
        if known[z.createdBy] then
            queries[#queries + 1] = {
                query = 'INSERT INTO `nexdev_gangs_turf_zones` (`id`, `label`, `x`, `y`, `z`, `radius`, '
                     .. '`created_by`) VALUES (?, ?, ?, ?, ?, ?, ?)',
                values = { z.id, z.label or z.id, c.x or 0, c.y or 0, c.z or 0, z.radius or 0, z.createdBy },
            }
        end
    end
    for zoneId, inf in pairs(type(data.influence) == 'table' and data.influence or {}) do
        for gangId, pts in pairs(inf) do
            if known[gangId] then
                queries[#queries + 1] = {
                    query = 'INSERT INTO `nexdev_gangs_turf_influence` (`zone_id`, `gang_id`, `points`) '
                         .. 'VALUES (?, ?, ?)',
                    values = { zoneId, gangId, pts },
                }
            end
        end
    end
    for id, war in pairs(type(data.wars) == 'table' and data.wars or {}) do
        local kills = type(war.kills) == 'table' and war.kills or {}
        if known[war.attacker] and known[war.defender] then
            queries[#queries + 1] = {
                query = 'INSERT INTO `nexdev_gangs_wars` (`id`, `attacker`, `defender`, `state`, '
                     .. '`proposed_by`, `proposed_at`, `started_at`, `ends_at`, `attacker_kills`, '
                     .. '`defender_kills`) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
                values = {
                    id, war.attacker, war.defender, war.state or 'proposed', war.proposedBy,
                    war.proposedAt or 0, war.startedAt, war.endsAt,
                    kills[war.attacker] or 0, kills[war.defender] or 0,
                },
            }
        end
    end
    for pairKey, until_t in pairs(type(data.cooldowns) == 'table' and data.cooldowns or {}) do
        local a, b = pairKey:match('^(.-)|(.*)$')
        if a and known[a] and known[b] then
            queries[#queries + 1] = {
                query = 'INSERT INTO `nexdev_gangs_war_cooldowns` (`pair_key`, `gang_a`, `gang_b`, `until_t`) '
                     .. 'VALUES (?, ?, ?, ?)',
                values = { pairKey, a, b, until_t },
            }
        end
    end
    if type(data.warCounter) == 'number' then
        queries[#queries + 1] = DB.CounterQuery('war', data.warCounter)
    end
    if type(data.customCounter) == 'number' then
        queries[#queries + 1] = DB.CounterQuery('turf', data.customCounter)
    end
end

local function migrateOps(data, queries, known)
    for id, c in pairs(type(data.contracts) == 'table' and data.contracts or {}) do
        if known[c.gangId] then
            queries[#queries + 1] = {
                query = 'INSERT INTO `nexdev_gangs_contracts` (`id`, `gang_id`, `placed_by`, '
                     .. '`target_identifier`, `target_name`, `reward`, `reason`, `placed_at`, `expires_at`) '
                     .. 'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)',
                values = {
                    id, c.gangId, c.by, c.targetIdentifier, c.targetName or '', c.reward or 0,
                    c.reason or '', c.placedAt or 0, c.expiresAt or 0,
                },
            }
        end
    end
    if type(data.contractCounter) == 'number' then
        queries[#queries + 1] = DB.CounterQuery('contract', data.contractCounter)
    end
end

local function migrate()
    if GetResourceKvpString(KVP_DONE) then return end

    local data = readKvp(KVP_DATA)
    if not data or next(data) == nil then
        SetResourceKvp(KVP_DONE, '1')
        return
    end

    local existing = MySQL.scalar.await('SELECT COUNT(*) FROM `nexdev_gangs_gangs`') or 0
    if existing > 0 then
        -- Someone already has MySQL data. Never merge a stale KVP into it.
        SetResourceKvp(KVP_DONE, '1')
        return
    end

    local queries = {}
    local gangs = migrateGangs(data, queries)

    -- Everything below points at a gang, so drop rows whose gang is gone rather
    -- than letting a foreign key abort the whole migration.
    local known = {}
    for id, gang in pairs(data) do
        if type(gang) == 'table' and type(gang.name) == 'string' then known[id] = true end
    end

    local turfs = readKvp(KVP_TURFS)
    if turfs then migrateTurfs(turfs, queries, known) end
    local ops = readKvp(KVP_OPS)
    if ops then migrateOps(ops, queries, known) end

    print(('^3[nexdev_gangs] Migrating %d gang(s) from the old KVP store into MySQL…^0'):format(gangs))
    if not DB.Transaction(queries) then
        print('^1[nexdev_gangs] Migration failed — the KVP data is untouched. '
           .. 'Fix the error above and restart the resource.^0')
        return
    end

    SetResourceKvp(KVP_DONE, '1')
    print(('^2[nexdev_gangs] Migration complete — %d gang(s) now live in MySQL. '
        .. 'The old KVP data is kept as a backup.^0'):format(gangs))
end

-- ═══════════════════════════════════════════════════════════════════════════
-- BOOTSTRAP
-- ═══════════════════════════════════════════════════════════════════════════

if GetResourceState('oxmysql') ~= 'started' then
    print('^1[nexdev_gangs] oxmysql is not started — nexdev_gangs stores all gang data in MySQL '
       .. 'and cannot run without it. Add `ensure oxmysql` before this resource.^0')
    return
end

MySQL.ready(function()
    for _, statement in ipairs(SCHEMA) do
        local ok, err = pcall(MySQL.query.await, statement)
        if not ok then
            print(('^1[nexdev_gangs] Could not create the database schema: %s^0'):format(err))
            print('^1[nexdev_gangs] Gang data will NOT be saved. Check the database user\'s permissions.^0')
            return
        end
    end

    migrate()

    for _, loader in ipairs(loaders) do
        local ok, err = pcall(loader)
        if not ok then
            print(('^1[nexdev_gangs] Failed to load stored data: %s^0'):format(err))
            print('^1[nexdev_gangs] Refusing to start with partial data — gang state stays untouched.^0')
            return
        end
    end

    ready = true
    Util.Debug('database ready')
end)
