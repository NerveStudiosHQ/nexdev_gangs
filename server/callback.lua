-- Minimal server-side callback registry. Clients invoke by name; every handler
-- receives the true source and must do its own validation — nothing from the
-- client payload is trusted.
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
    local result = fn(src, payload)
    TriggerClientEvent('nexdev_gangs:client:cbResponse', src, reqId, result)
end)
