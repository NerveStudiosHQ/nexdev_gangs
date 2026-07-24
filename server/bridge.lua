Bridge = {}

local framework = Config.Framework
if framework == 'auto' then
    if GetResourceState('qbx_core') == 'started' then framework = 'qbx'
    elseif GetResourceState('qb-core') == 'started' then framework = 'qb'
    elseif GetResourceState('es_extended') == 'started' then framework = 'esx'
    else
        print('^1[nexdev_gangs] No supported framework found (qbx_core / qb-core / es_extended)^0')
        framework = 'none'
    end
end
Bridge.Framework = framework

local ESX, QBCore
if framework == 'esx' then
    ESX = exports.es_extended:getSharedObject()
elseif framework == 'qb' then
    QBCore = exports['qb-core']:GetCoreObject()
end

local function getPlayer(src)
    if framework == 'esx' then return ESX.GetPlayerFromId(src) end
    if framework == 'qb' then return QBCore.Functions.GetPlayer(src) end
    if framework == 'qbx' then return exports.qbx_core:GetPlayer(src) end
    return nil
end
Bridge.GetPlayer = getPlayer

--- Durable per-character identifier gang membership is keyed on.
function Bridge.GetIdentifier(src)
    local p = getPlayer(src)
    if not p then return nil end
    if framework == 'esx' then return p.identifier end
    if framework == 'none' then
        -- Standalone fallback: license identifier (per account, not per char).
        return GetPlayerIdentifierByType(src, 'license')
    end
    return p.PlayerData.citizenid
end

--- Character display name (falls back to the connection name).
function Bridge.GetCharName(src)
    local p = getPlayer(src)
    if p then
        if framework == 'esx' then
            local name = p.getName and p.getName() or nil
            if name and name ~= '' then return name end
        else
            local ci = p.PlayerData and p.PlayerData.charinfo or nil
            if ci and ci.firstname then
                return ('%s %s'):format(ci.firstname, ci.lastname or '')
            end
        end
    end
    return GetPlayerName(src) or 'Unknown'
end

local function getAccountMoney(p, account)
    if framework == 'esx' then
        local acc = p.getAccount(account == 'cash' and 'money' or account)
        return acc and acc.money or 0
    end
    return p.PlayerData.money[account] or 0
end

--- Takes `amount` from `account` ('cash' | 'bank'). Returns true on success.
function Bridge.RemoveMoney(src, amount, account)
    local p = getPlayer(src)
    if not p then return false end
    amount = math.floor(amount)
    if amount <= 0 then return true end
    if getAccountMoney(p, account) < amount then return false end
    if framework == 'esx' then
        p.removeAccountMoney(account == 'cash' and 'money' or account, amount, 'gang-creation')
    else
        p.Functions.RemoveMoney(account, amount, 'gang-creation')
    end
    return true
end

function Bridge.AddMoney(src, amount, account)
    local p = getPlayer(src)
    if not p then return false end
    amount = math.floor(amount)
    if amount <= 0 then return false end
    if framework == 'esx' then
        p.addAccountMoney(account == 'cash' and 'money' or account, amount, 'gang-refund')
    else
        p.Functions.AddMoney(account, amount, 'gang-refund')
    end
    return true
end

--- True when the player carries at least one of `item`. The standalone
--- fallback has no inventory, so item requirements pass there.
function Bridge.HasItem(src, item)
    local p = getPlayer(src)
    if not p then return false end
    if framework == 'esx' then
        local it = p.getInventoryItem(item)
        return (it and it.count or 0) >= 1
    elseif framework == 'qb' or framework == 'qbx' then
        local it = p.Functions.GetItemByName(item)
        return (it and it.amount or 0) >= 1
    end
    return true
end

function Bridge.RemoveItem(src, item, count)
    local p = getPlayer(src)
    if not p then return false end
    if framework == 'esx' then
        p.removeInventoryItem(item, count or 1)
    elseif framework == 'qb' or framework == 'qbx' then
        p.Functions.RemoveItem(item, count or 1)
    end
    return true
end

function Bridge.Notify(src, message, ntype)
    TriggerClientEvent('nexdev_gangs:client:notify', src, message, ntype or 'info')
end
