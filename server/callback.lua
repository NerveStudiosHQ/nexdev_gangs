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

    local result = DB.Ready() and fn(src, payload) or nil
    TriggerClientEvent('nexdev_gangs:client:cbResponse', src, reqId, result)
end)
