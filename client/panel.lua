-- Gang panel lifecycle. All decisions (ranks, invites, membership, wars)
-- happen server side — this file only moves data between the server and the
-- NUI, and dresses the panel up as a tablet in the player's hands.
Panel = { open = false }

local function updateSelf(data)
    if type(data) ~= 'table' then return end
    GangSelf.inGang = data.inGang == true
    GangSelf.perms = data.inGang and data.gang and data.gang.myPerms or {}
end

-- ── Tablet prop + animation ─────────────────────────────────────────────────
local TABLET_DICT, TABLET_ANIM = 'amb@code_human_in_bus_passenger_idles@female@tablet@base', 'base'
local tabletObj

local function tabletOn()
    if not Config.Tablet.Enabled then return end
    local ped = PlayerPedId()
    if IsPedInAnyVehicle(ped, true) then return end

    RequestAnimDict(TABLET_DICT)
    local model = joaat(Config.Tablet.Prop)
    RequestModel(model)
    local deadline = GetGameTimer() + 5000
    while (not HasAnimDictLoaded(TABLET_DICT) or not HasModelLoaded(model))
        and GetGameTimer() < deadline do
        Wait(10)
    end
    if not HasAnimDictLoaded(TABLET_DICT) or not HasModelLoaded(model) then return end

    local pos = GetEntityCoords(ped)
    tabletObj = CreateObject(model, pos.x, pos.y, pos.z + 0.2, false, false, false)
    AttachEntityToEntity(tabletObj, ped, GetPedBoneIndex(ped, 28004),
        0.03, 0.002, 0.0, 10.0, 160.0, 0.0, true, true, false, true, 1, true)
    SetModelAsNoLongerNeeded(model)
    TaskPlayAnim(ped, TABLET_DICT, TABLET_ANIM, 3.0, 3.0, -1, 49, 0, false, false, false)
end

local function tabletOff()
    StopAnimTask(PlayerPedId(), TABLET_DICT, TABLET_ANIM, 1.0)
    if tabletObj and DoesEntityExist(tabletObj) then DeleteEntity(tabletObj) end
    tabletObj = nil
end

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    if tabletObj and DoesEntityExist(tabletObj) then DeleteEntity(tabletObj) end
end)

function Panel.Open()
    if Panel.open then return end
    -- Not while restrained/carried/in a trunk (tied hands can't hold a tablet).
    if Interact.heldBy or Interact.trunkNetId or Interact.ziptied then return end
    local data = Callback.Await('getGangData')
    if not data then
        Bridge.Notify('Gang service unavailable — try again', 'error')
        return
    end
    updateSelf(data)
    Panel.open = true
    SetNuiFocus(true, true)
    SendNUIMessage({ action = 'open', data = data })
    tabletOn()
end

function Panel.Close()
    if not Panel.open then return end
    Panel.open = false
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
    tabletOff()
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
    proposeWar    = 'turf:proposeWar',
    respondWar    = 'turf:respondWar',
    cancelWar     = 'turf:cancelWar',
    surrenderWar  = 'turf:surrenderWar',
    createTurf    = 'turf:create',
    removeTurf    = 'turf:remove',
}

for nuiName, cbName in pairs(actions) do
    RegisterNUICallback(nuiName, function(data, cb)
        local res = Callback.Await(cbName, data) or { ok = false, error = 'generic' }
        if res.data then updateSelf(res.data) end
        cb(res)
    end)
end

-- ── Admin panel (ace-gated server side) ─────────────────────────────────────
function Panel.OpenAdmin()
    if Panel.open then return end
    local res = Callback.Await('admin:getPanel')
    if not res or not res.ok then
        Bridge.Notify('You do not have permission to do that', 'error')
        return
    end
    Panel.open = true
    SetNuiFocus(true, true)
    SendNUIMessage({ action = 'openAdmin', data = res.adminData })
    tabletOn()
end

-- Admin NUI actions skip updateSelf: their responses carry adminData, not the
-- player's own gang payload.
local adminActions = {
    adminCreate  = 'admin:createGang',
    adminColor   = 'admin:setColor',
    adminDisband = 'admin:disband',
}

for nuiName, cbName in pairs(adminActions) do
    RegisterNUICallback(nuiName, function(data, cb)
        cb(Callback.Await(cbName, data) or { ok = false, error = 'generic' })
    end)
end

RegisterCommand(Config.AdminCommand, function()
    Panel.OpenAdmin()
end, false)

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
