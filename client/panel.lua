Panel = { open = false }

-- Keep in step with the keys in web/src/themes.js. Listed rather than derived
-- because the UI bundle is not readable from Lua.
local VALID_THEMES = {
    blacksite = true, syndicate = true, burner = true,
    vice = true, money = true, broadsheet = true, oldblood = true, drydock = true,
}

-- Resolved once: an unknown theme in the config is a typo, and silently falling
-- back without saying so makes it look like the setting does nothing.
local theme = Config.Tablet.Theme
if not VALID_THEMES[theme] then
    if theme ~= nil then
        print(('^1[nexdev_gangs] Unknown Config.Tablet.Theme %q — using \'blacksite\'. '
            .. 'Valid: blacksite, syndicate, burner^0'):format(tostring(theme)))
    end
    theme = 'blacksite'
end

-- Boot plays on every open, because every close runs the matching power-off
-- sequence — the tablet is genuinely off in between, so booting it again is the
-- honest behaviour.
local function skin(state)
    return {
        theme     = theme,
        boot      = Config.Tablet.Boot == true,
        -- 'open' (no PIN configured on the server), 'setup' (first run) or
        -- 'lock'. The UI never decides this for itself.
        stage     = state and state.stage or 'open',
        pinLength = state and state.pinLength or 4,
        lockedFor = state and state.lockedFor or nil,
        triesLeft = state and state.triesLeft or nil,
    }
end

local function updateSelf(data)
    if type(data) ~= 'table' then return end
    GangSelf.inGang = data.inGang == true
    GangSelf.perms = data.inGang and data.gang and data.gang.myPerms or {}
end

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

    local function spawnTablet(networked)
        local p = GetEntityCoords(PlayerPedId())
        local obj = CreateObject(model, p.x, p.y, p.z + 0.2, networked, networked, false)
        if not obj or obj == 0 or not DoesEntityExist(obj) then return nil end
        SetEntityVisible(obj, true, false)
        SetEntityCollision(obj, false, false)
        AttachEntityToEntity(obj, PlayerPedId(), GetPedBoneIndex(PlayerPedId(), 60309),
            0.03, 0.002, -0.0, 10.0, 160.0, 0.0, true, false, false, false, 2, true)
        return obj
    end

    tabletObj = spawnTablet(true)
    TaskPlayAnim(ped, TABLET_DICT, TABLET_ANIM, 3.0, 3.0, -1, 49, 0, false, false, false)
    if Config.Debug then
        print(('[nexdev_gangs] tablet prop: %s (networked)'):format(tostring(tabletObj)))
    end

    SetTimeout(600, function()
        if not Panel.open then
            SetModelAsNoLongerNeeded(model)
            return
        end
        if not tabletObj or not DoesEntityExist(tabletObj)
            or not IsEntityAttachedToEntity(tabletObj, PlayerPedId()) then
            if tabletObj and DoesEntityExist(tabletObj) then DeleteEntity(tabletObj) end
            tabletObj = spawnTablet(false)
            if Config.Debug then
                print(('[nexdev_gangs] tablet prop fallback: %s (local)'):format(tostring(tabletObj)))
            end
        end
        SetModelAsNoLongerNeeded(model)
    end)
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
    if Interact.heldBy or Interact.trunkNetId or Interact.ziptied then return end

    -- Ask what the device wants first. When a PIN is configured the server
    -- withholds the panel payload until it is entered, so there is nothing to
    -- fetch here — `res.data` only comes back when the tablet is already open.
    local res = Callback.Await('device:state')
    if not res or not res.ok then
        Bridge.Notify('Gang service unavailable — try again', 'error')
        return
    end

    if res.data then updateSelf(res.data) end
    Panel.open = true
    SetNuiFocus(true, true)
    SendNUIMessage({ action = 'open', data = res.data, shell = skin(res.state) })
    tabletOn()
end

--- `fromNui` is set when the UI itself asked to close (ESC). In that case it is
--- already playing its power-off sequence, and echoing `close` back would cut
--- the sequence short — so only tell the UI to close when something else did it
--- (death, restraints, resource stop).
function Panel.Close(fromNui)
    if not Panel.open then return end
    Panel.open = false
    SetNuiFocus(false, false)
    if not fromNui then
        SendNUIMessage({ action = 'close' })
    end
    tabletOff()
end

RegisterNUICallback('close', function(_, cb)
    Panel.Close(true)
    cb({ ok = true })
end)

local actions = {
    deviceSetup   = 'device:setup',
    deviceUnlock  = 'device:unlock',
    deviceChangePin = 'device:changePin',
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
    bankDeposit   = 'bank:deposit',
    bankWithdraw  = 'bank:withdraw',
    setCallsign   = 'member:setCallsign',
    addNote       = 'member:addNote',
    delNote       = 'member:delNote',
    addStrike     = 'member:addStrike',
    clearStrikes  = 'member:clearStrikes',
    updateRanks   = 'ranks:update',
    startMission  = 'ops:startMission',
    abandonMission = 'ops:abandonMission',
    placeContract = 'ops:placeContract',
    cancelContract = 'ops:cancelContract',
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

function Panel.OpenAdmin()
    if Panel.open then return end
    local res = Callback.Await('admin:getPanel')
    if not res or not res.ok then
        Bridge.Notify('You do not have permission to do that', 'error')
        return
    end
    Panel.open = true
    SetNuiFocus(true, true)
    -- Staff tools skip setup and the lock (they are already ace-gated) but keep
    -- the power sequences, so ESC behaves the same everywhere.
    SendNUIMessage({
        action = 'openAdmin',
        data = res.adminData,
        shell = { theme = theme, boot = Config.Tablet.Boot == true, stage = 'open' },
    })
    tabletOn()
end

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

RegisterNetEvent('nexdev_gangs:client:gangRefresh', function(data)
    updateSelf(data)
    if Panel.open then
        SendNUIMessage({ action = 'update', data = data })
    end
end)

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
