Callback = {}

local handlers = {}

function Callback.Register(name, fn)
    handlers[name] = fn
end

RegisterNetEvent('nexdev_gangs:server:cbRequest', function(name, reqId, payload)
    local src = source
    if type(name) ~= 'string' or type(reqId) ~= 'string' then return end
    if not Util.RateLimit(src, 'cb:' .. name, 150) then return end
    local fn = handlers[name]
    if not fn then return end
    -- Stored state has not been read back yet (a restart with players online, or
    -- the database is down). Answering nil is what every client path already
    -- treats as "service unavailable" — it retries or shows an error instead of
    -- acting on, and then saving over, empty state.
    local result = DB.Ready() and fn(src, payload) or nil
    TriggerClientEvent('nexdev_gangs:client:cbResponse', src, reqId, result)
end)
