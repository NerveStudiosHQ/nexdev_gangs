-- Gang panel lifecycle. All decisions (ranks, invites, membership) happen
-- server side — this file only moves data between the server and the NUI.
Panel = { open = false }

local function updateSelf(data)
    if type(data) ~= 'table' then return end
    GangSelf.inGang = data.inGang == true
    GangSelf.perms = data.inGang and data.gang and data.gang.myPerms or {}
end

function Panel.Open()
    if Panel.open then return end
    -- Not while restrained/carried/in a trunk.
    if Interact.heldBy or Interact.trunkNetId then return end
    local data = Callback.Await('getGangData')
    if not data then
        Bridge.Notify('Gang service unavailable — try again', 'error')
        return
    end
    updateSelf(data)
    Panel.open = true
    SetNuiFocus(true, true)
    SendNUIMessage({ action = 'open', data = data })
end

function Panel.Close()
    if not Panel.open then return end
    Panel.open = false
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
end

RegisterNUICallback('close', function(_, cb)
    Panel.Close()
    cb({ ok = true })
end)

-- NUI action → server callback. Handlers validate everything server side;
-- successful mutations return { ok, data } and the UI re-renders from data.
local actions = {
    create        = 'createGang',
    leave         = 'leaveGang',
    disband       = 'disbandGang',
    kick          = 'kickMember',
    setRank       = 'setRank',
    acceptInvite  = 'acceptInvite',
    declineInvite = 'declineInvite',
}

for nuiName, cbName in pairs(actions) do
    RegisterNUICallback(nuiName, function(data, cb)
        local res = Callback.Await(cbName, data) or { ok = false, error = 'generic' }
        if res.data then updateSelf(res.data) end
        cb(res)
    end)
end

-- Server push after any gang mutation: refresh the target-option cache and,
-- when the panel is open, the UI.
RegisterNetEvent('nexdev_gangs:client:gangRefresh', function(data)
    updateSelf(data)
    if Panel.open then
        SendNUIMessage({ action = 'update', data = data })
    end
end)

-- Prime GangSelf so target options work before the panel is ever opened.
-- Retries because the character may not be loaded yet (multichar etc.).
CreateThread(function()
    for _ = 1, 6 do
        Wait(2000)
        local data = Callback.Await('getGangData')
        if data then
            updateSelf(data)
            return
        end
    end
end)

RegisterCommand(Config.OpenCommand, function()
    Panel.Open()
end, false)

if Config.OpenKey and Config.OpenKey ~= '' then
    RegisterKeyMapping(Config.OpenCommand, 'Open gang panel', 'keyboard', Config.OpenKey)
end
