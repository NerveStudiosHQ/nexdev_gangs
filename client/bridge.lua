Bridge = {}

-- Cached view of "who am I" for target canInteract checks; kept fresh by
-- panel.lua from server pushes.
GangSelf = { inGang = false, perms = {} }

-- ── Framework detection ─────────────────────────────────────────────────────
local framework = Config.Framework
if framework == 'auto' then
    if GetResourceState('qbx_core') == 'started' then framework = 'qbx'
    elseif GetResourceState('qb-core') == 'started' then framework = 'qb'
    elseif GetResourceState('es_extended') == 'started' then framework = 'esx'
    else framework = 'none' end
end
Bridge.Framework = framework

local ESX = framework == 'esx' and exports.es_extended:getSharedObject() or nil

function Bridge.Notify(message, ntype)
    if framework == 'esx' then
        ESX.ShowNotification(message)
    elseif framework == 'qb' then
        exports['qb-core']:GetCoreObject().Functions.Notify(message, ntype)
    elseif framework == 'qbx' then
        exports.qbx_core:Notify(message, ntype)
    else
        BeginTextCommandThefeedPost('STRING')
        AddTextComponentSubstringPlayerName(message)
        EndTextCommandThefeedPostTicker(false, false)
    end
end

RegisterNetEvent('nexdev_gangs:client:notify', function(message, ntype)
    Bridge.Notify(message, ntype)
end)

-- ── Third-eye integration (ox_target preferred, qb-target fallback) ─────────
local target = nil
if GetResourceState('ox_target') == 'started' then target = 'ox'
elseif GetResourceState('qb-target') == 'started' then target = 'qb' end
Bridge.Target = target

-- Normalized option shape used below:
--   { name, label, icon, distance, canInteract = fn(entity), onSelect = fn(entity) }

local function toOx(options)
    local out = {}
    for i, o in ipairs(options) do
        out[i] = {
            name = o.name,
            label = o.label,
            icon = o.icon,
            distance = o.distance or 2.5,
            canInteract = o.canInteract and function(entity) return o.canInteract(entity) end or nil,
            onSelect = function(data) o.onSelect(data.entity) end,
        }
    end
    return out
end

local function toQb(options)
    local out = {}
    for i, o in ipairs(options) do
        out[i] = {
            label = o.label,
            icon = o.icon,
            canInteract = o.canInteract and function(entity) return o.canInteract(entity) end or nil,
            action = function(entity) o.onSelect(entity) end,
        }
    end
    return out
end

--- Adds third-eye options to every other player.
function Bridge.AddPlayerTargets(options)
    if target == 'ox' then
        exports.ox_target:addGlobalPlayer(toOx(options))
    elseif target == 'qb' then
        exports['qb-target']:AddGlobalPlayer({ options = toQb(options), distance = 2.5 })
    end
end

--- Adds third-eye options to every vehicle (ox: restricted to the boot bone).
function Bridge.AddVehicleTargets(options)
    if target == 'ox' then
        local ox = toOx(options)
        for _, o in ipairs(ox) do o.bones = { 'boot' } end
        exports.ox_target:addGlobalVehicle(ox)
    elseif target == 'qb' then
        exports['qb-target']:AddGlobalVehicle({ options = toQb(options), distance = 3.0 })
    end
end
