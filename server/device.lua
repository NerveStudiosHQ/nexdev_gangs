-- Per-character tablet: first-run setup, the device PIN, and the lock.
--
-- The PIN is verified HERE, not in the UI, and the panel payload is only
-- returned once it checks out — so a locked tablet genuinely withholds the gang
-- data rather than hiding a screen the player could skip past. That is the only
-- reason this is worth having on the server at all.
--
-- It is still an in-character device code, not a credential: it is four digits,
-- stored as entered so staff can reset it, and it protects roleplay rather than
-- an account. Players should not use a PIN they use anywhere real.

Device = {}

local cache = {} -- [identifier] = row, for the length of a session

local function pinLength()
    local n = tonumber(Config.Tablet.PinLength) or 4
    return math.max(4, math.min(8, math.floor(n)))
end

--- Digits only, exactly the configured length. Rejects everything else.
local function sanitizePin(pin)
    if type(pin) ~= 'string' then return nil end
    if not pin:match('^%d+$') then return nil end
    if #pin ~= pinLength() then return nil end
    return pin
end

local function fetch(identifier)
    if cache[identifier] ~= nil then return cache[identifier] or nil end
    local rows = MySQL.query.await(
        'SELECT * FROM `nexdev_gangs_devices` WHERE `identifier` = ?', { identifier })
    local row = rows and rows[1] or nil
    cache[identifier] = row or false
    return row
end

local function store(row)
    cache[row.identifier] = row
    DB.Transaction({
        {
            query = 'INSERT INTO `nexdev_gangs_devices` (`identifier`, `pin`, `created`, `updated`, '
                 .. '`fails`, `locked_until`) VALUES (?, ?, ?, ?, ?, ?) '
                 .. 'ON DUPLICATE KEY UPDATE `pin` = VALUES(`pin`), `updated` = VALUES(`updated`), '
                 .. '`fails` = VALUES(`fails`), `locked_until` = VALUES(`locked_until`)',
            values = {
                row.identifier, row.pin, row.created, row.updated, row.fails, row.locked_until,
            },
        },
    })
end

AddEventHandler('playerDropped', function()
    local identifier = Bridge.GetIdentifier(source)
    if identifier then cache[identifier] = nil end
end)

--- True when the tablet is not PIN-gated at all, so every other path is skipped.
local function lockDisabled()
    return Config.Tablet.Lock ~= true
end

--- What the client needs to decide which screen to open on.
function Device.State(src)
    local identifier = Bridge.GetIdentifier(src)
    if not identifier then return nil end
    if lockDisabled() then
        return { stage = 'open', pinLength = pinLength() }
    end

    local row = fetch(identifier)
    if not row then
        return { stage = 'setup', pinLength = pinLength() }
    end

    local wait = math.max(0, (row.locked_until or 0) - os.time())
    return {
        stage = 'lock',
        pinLength = pinLength(),
        lockedFor = wait > 0 and wait or nil,
        triesLeft = wait > 0 and 0 or math.max(0, (Config.Tablet.MaxPinFails or 5) - (row.fails or 0)),
    }
end

Callback.Register('device:state', function(src, _)
    local state = Device.State(src)
    if not state then return { ok = false, error = 'generic' } end
    -- No PIN in play: hand over the panel immediately, same as before.
    if state.stage == 'open' then
        return { ok = true, state = state, data = Gangs.PayloadFor(src) }
    end
    return { ok = true, state = state }
end)

Callback.Register('device:setup', function(src, payload)
    if type(payload) ~= 'table' then return { ok = false, error = 'bad_request' } end
    if lockDisabled() then return { ok = false, error = 'bad_request' } end
    if not Util.RateLimit(src, 'deviceSetup', 1000) then return { ok = false, error = 'slow_down' } end

    local identifier = Bridge.GetIdentifier(src)
    if not identifier then return { ok = false, error = 'generic' } end
    -- Setup is first-run only. Changing an existing PIN goes through
    -- device:changePin, which requires the current one.
    if fetch(identifier) then return { ok = false, error = 'pin_exists' } end

    local pin = sanitizePin(payload.pin)
    if not pin then return { ok = false, error = 'pin_invalid' } end
    if pin ~= payload.confirm then return { ok = false, error = 'pin_mismatch' } end

    local now = os.time()
    store({
        identifier = identifier, pin = pin,
        created = now, updated = now, fails = 0, locked_until = 0,
    })
    Util.Debug(('device set up for %s'):format(identifier))
    return { ok = true, data = Gangs.PayloadFor(src) }
end)

Callback.Register('device:unlock', function(src, payload)
    if type(payload) ~= 'table' then return { ok = false, error = 'bad_request' } end
    if lockDisabled() then return { ok = true, data = Gangs.PayloadFor(src) } end
    -- Deliberately slow: four digits is a small space, so the throttle plus the
    -- lockout below are what actually make guessing impractical.
    if not Util.RateLimit(src, 'deviceUnlock', 600) then return { ok = false, error = 'slow_down' } end

    local identifier = Bridge.GetIdentifier(src)
    local row = identifier and fetch(identifier) or nil
    if not row then return { ok = false, error = 'generic' } end

    local now = os.time()
    local wait = (row.locked_until or 0) - now
    if wait > 0 then
        return { ok = false, error = 'pin_locked', lockedFor = wait }
    end

    if type(payload.pin) ~= 'string' or payload.pin ~= row.pin then
        row.fails = (row.fails or 0) + 1
        local max = Config.Tablet.MaxPinFails or 5
        if row.fails >= max then
            row.fails = 0
            row.locked_until = now + (Config.Tablet.LockoutSeconds or 300)
            store(row)
            return { ok = false, error = 'pin_locked', lockedFor = Config.Tablet.LockoutSeconds or 300 }
        end
        store(row)
        return { ok = false, error = 'pin_wrong', triesLeft = max - row.fails }
    end

    if (row.fails or 0) ~= 0 or (row.locked_until or 0) ~= 0 then
        row.fails, row.locked_until = 0, 0
        store(row)
    end
    return { ok = true, data = Gangs.PayloadFor(src) }
end)

Callback.Register('device:changePin', function(src, payload)
    if type(payload) ~= 'table' then return { ok = false, error = 'bad_request' } end
    if lockDisabled() then return { ok = false, error = 'bad_request' } end
    if not Util.RateLimit(src, 'devicePin', 1000) then return { ok = false, error = 'slow_down' } end

    local identifier = Bridge.GetIdentifier(src)
    local row = identifier and fetch(identifier) or nil
    if not row then return { ok = false, error = 'generic' } end
    if type(payload.current) ~= 'string' or payload.current ~= row.pin then
        return { ok = false, error = 'pin_wrong' }
    end

    local pin = sanitizePin(payload.pin)
    if not pin then return { ok = false, error = 'pin_invalid' } end
    if pin ~= payload.confirm then return { ok = false, error = 'pin_mismatch' } end

    row.pin, row.updated, row.fails, row.locked_until = pin, os.time(), 0, 0
    store(row)
    return { ok = true, data = Gangs.PayloadFor(src) }
end)

-- ═══════════════════════════════════════════════════════════════════════════
-- STAFF
-- ═══════════════════════════════════════════════════════════════════════════
-- Players forget PINs. Wiping the row sends them back through first-run setup
-- the next time they open the tablet, which is the only recovery path.

local function resetFor(identifier)
    cache[identifier] = nil
    DB.Transaction({
        {
            query = 'DELETE FROM `nexdev_gangs_devices` WHERE `identifier` = ?',
            values = { identifier },
        },
    })
end

RegisterCommand('gangs_pin_reset', function(source, args)
    if source ~= 0 and not IsPlayerAceAllowed(source, 'nexdev_gangs.admin') then return end
    local function reply(msg)
        if source == 0 then print(msg) else Bridge.Notify(source, msg, 'info') end
    end

    local target = args[1]
    if not target then
        reply('usage: gangs_pin_reset <serverId | identifier>')
        return
    end

    -- A bare number is a server id; anything else is treated as an identifier so
    -- offline characters can be reset too.
    local identifier = target
    local asId = tonumber(target)
    if asId and GetPlayerName(asId) then
        identifier = Bridge.GetIdentifier(asId) or target
    end

    resetFor(identifier)
    reply(('tablet PIN reset for %s — they will be asked to set a new one'):format(identifier))
end, true)
