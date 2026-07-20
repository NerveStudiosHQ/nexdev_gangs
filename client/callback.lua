-- Client side of the callback layer.
Callback = {}

local pending = {}
local counter = 0

---@param name string
---@param payload any
---@param timeoutMs? number defaults to 5000
---@return any result (nil on timeout)
function Callback.Await(name, payload, timeoutMs)
    counter += 1
    local reqId = ('%s:%s'):format(GetGameTimer(), counter)
    local p = promise.new()
    pending[reqId] = p
    TriggerServerEvent('nexdev_gangs:server:cbRequest', name, reqId, payload)

    SetTimeout(timeoutMs or 5000, function()
        if pending[reqId] then
            pending[reqId] = nil
            p:resolve(nil)
        end
    end)

    return Citizen.Await(p)
end

RegisterNetEvent('nexdev_gangs:client:cbResponse', function(reqId, result)
    local p = pending[reqId]
    if not p then return end
    pending[reqId] = nil
    p:resolve(result)
end)
