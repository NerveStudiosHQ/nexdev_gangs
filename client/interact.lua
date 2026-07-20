-- Carry / escort / trunk mechanics. The server owns the pairing state; this
-- file does the world work (attach, anims, doors) on both sides of every
-- interaction. Victims run their own attach logic because entity attachment
-- must happen on the entity's owning client.
Interact = {
    carrying   = nil, -- serverId I am carrying/escorting
    mode       = nil, -- 'carry' | 'escort'
    heldBy     = nil, -- serverId carrying/escorting me
    trunkNetId = nil, -- vehicle netId whose trunk I am in
}

local TRUNK_DOOR = 5

-- ── Helpers ─────────────────────────────────────────────────────────────────
function Interact.ServerId(ped)
    if not ped or ped == 0 or not IsPedAPlayer(ped) then return nil end
    local idx = NetworkGetPlayerIndexFromPed(ped)
    if idx == -1 then return nil end
    return GetPlayerServerId(idx)
end

local function loadAnim(dict)
    if HasAnimDictLoaded(dict) then return true end
    RequestAnimDict(dict)
    local deadline = GetGameTimer() + 5000
    while not HasAnimDictLoaded(dict) do
        if GetGameTimer() > deadline then return false end
        Wait(10)
    end
    return true
end

local function pedFromServerId(serverId, timeoutMs)
    local deadline = GetGameTimer() + (timeoutMs or 2000)
    while GetGameTimer() < deadline do
        local idx = GetPlayerFromServerId(serverId)
        if idx ~= -1 then
            local ped = GetPlayerPed(idx)
            if ped and ped ~= 0 then return ped end
        end
        Wait(50)
    end
    return nil
end

local function disableControls()
    DisableAllControlActions(0)
    EnableControlAction(0, 1, true) -- look left/right
    EnableControlAction(0, 2, true) -- look up/down
    EnableControlAction(0, 249, true) -- push to talk
end

local function displayHelp(text)
    BeginTextCommandDisplayHelp('STRING')
    AddTextComponentSubstringPlayerName(text)
    EndTextCommandDisplayHelp(0, false, false, -1)
end

--- True when `ped` may be grabbed under the current config.
function Interact.CanBeVictim(ped)
    if Config.Interact.GangOnly and not GangSelf.inGang then return false end
    local serverId = Interact.ServerId(ped)
    if not serverId then return false end
    if not Config.Interact.RequireRestrained then return true end
    local ok, restrained = pcall(Config.IsRestrained, serverId, ped)
    return ok and restrained == true
end

--- Nearest vehicle with a boot bone and a free trunk, within reach.
function Interact.FindTrunkVehicle()
    local pos = GetEntityCoords(PlayerPedId())
    local best, bestDist = nil, Config.Interact.MaxVehicleDistance
    for _, veh in ipairs(GetGamePool('CVehicle')) do
        local dist = #(GetEntityCoords(veh) - pos)
        if dist < bestDist
            and GetEntityBoneIndexByName(veh, 'boot') ~= -1
            and not Entity(veh).state.trunkOccupant
            and NetworkGetEntityIsNetworked(veh) then
            best, bestDist = veh, dist
        end
    end
    return best
end

-- ── Carrier side ────────────────────────────────────────────────────────────
local CARRY_DICT, CARRY_ANIM = 'missfinale_c2mcs_1', 'fin_c2_mcs_1_camman'

local function endCarrierLocal()
    if not Interact.carrying then return end
    Interact.carrying = nil
    Interact.mode = nil
    StopAnimTask(PlayerPedId(), CARRY_DICT, CARRY_ANIM, 4.0)
end

RegisterNetEvent('nexdev_gangs:client:carryEnded', endCarrierLocal)

function Interact.StartHold(targetPed, mode)
    if Interact.carrying then return end
    local serverId = Interact.ServerId(targetPed)
    if not serverId then return end

    local res = Callback.Await('interact:start', { target = serverId, mode = mode })
    if not res or not res.ok then
        Bridge.Notify(res and res.error == 'busy' and 'That player is already being moved'
            or 'You cannot do that right now', 'error')
        return
    end

    Interact.carrying = serverId
    Interact.mode = mode

    if mode == 'carry' and loadAnim(CARRY_DICT) then
        CreateThread(function()
            local ped = PlayerPedId()
            while Interact.carrying and Interact.mode == 'carry' do
                if not IsEntityPlayingAnim(ped, CARRY_DICT, CARRY_ANIM, 3) then
                    TaskPlayAnim(ped, CARRY_DICT, CARRY_ANIM, 8.0, -8.0, -1, 49, 0, false, false, false)
                end
                -- Dying while carrying drops the victim.
                if IsEntityDead(ped) then
                    Interact.Release()
                    break
                end
                Wait(250)
                ped = PlayerPedId()
            end
        end)
    end
end

function Interact.Release()
    if not Interact.carrying then return end
    Callback.Await('interact:stop')
    endCarrierLocal()
end

--- Puts `targetPed` (or the player currently carried) into `veh`'s trunk.
function Interact.PutInTrunk(targetPed, veh)
    local serverId = targetPed and Interact.ServerId(targetPed) or Interact.carrying
    if not serverId then return end
    veh = veh or Interact.FindTrunkVehicle()
    if not veh then
        Bridge.Notify('No vehicle with a free trunk nearby', 'error')
        return
    end
    local res = Callback.Await('interact:trunkPut', {
        target = serverId,
        netId = NetworkGetNetworkIdFromEntity(veh),
    })
    if res and res.ok then
        if Interact.carrying == serverId then endCarrierLocal() end
    else
        local msg = 'You cannot do that right now'
        if res then
            if res.error == 'trunk_occupied' then msg = 'That trunk is already occupied'
            elseif res.error == 'too_far' then msg = 'Too far away'
            elseif res.error == 'busy' then msg = 'That player is already being moved' end
        end
        Bridge.Notify(msg, 'error')
    end
end

function Interact.FreeFromTrunk(veh)
    if not Entity(veh).state.trunkOccupant then return end
    local res = Callback.Await('interact:trunkOut', { netId = NetworkGetNetworkIdFromEntity(veh) })
    if not res or not res.ok then
        Bridge.Notify('Nobody is in that trunk', 'error')
    end
end

-- ── Victim side: carried / escorted ─────────────────────────────────────────
local function endHeldVisuals()
    local ped = PlayerPedId()
    DetachEntity(ped, true, false)
    ClearPedTasks(ped)
end

RegisterNetEvent('nexdev_gangs:client:held', function(carrierId, mode)
    if not carrierId then
        Interact.heldBy = nil -- the hold loop detaches on its way out
        return
    end
    if Interact.heldBy then return end
    Interact.heldBy = carrierId

    CreateThread(function()
        local carrierPed = pedFromServerId(carrierId)
        if not carrierPed or not Interact.heldBy then
            Interact.heldBy = nil
            return
        end

        local ped = PlayerPedId()
        local dict, anim
        if mode == 'carry' then
            dict, anim = 'nm', 'firemans_carry'
            AttachEntityToEntity(ped, carrierPed, 0, 0.27, 0.15, 0.63, 0.5, 0.5, 0.0,
                false, false, false, false, 2, false)
        else
            dict, anim = 'mp_arresting', 'idle'
            AttachEntityToEntity(ped, carrierPed, 11816, 0.54, 0.54, 0.0, 0.0, 0.0, 0.0,
                false, false, false, false, 2, true)
        end
        if loadAnim(dict) then
            TaskPlayAnim(ped, dict, anim, 8.0, -8.0, -1, mode == 'carry' and 33 or 49, 0, false, false, false)
        end

        while Interact.heldBy == carrierId do
            disableControls()
            ped = PlayerPedId()
            if not IsEntityPlayingAnim(ped, dict, anim, 3) and loadAnim(dict) then
                TaskPlayAnim(ped, dict, anim, 8.0, -8.0, -1, mode == 'carry' and 33 or 49, 0, false, false, false)
            end
            Wait(0)
        end
        endHeldVisuals()
    end)
end)

-- ── Victim side: trunk ──────────────────────────────────────────────────────
local TRUNK_DICT, TRUNK_ANIM = 'timetable@floyd@cryingonbed@base', 'base'

local function trunkExitVisuals(veh)
    local ped = PlayerPedId()
    if veh and DoesEntityExist(veh) then
        SetVehicleDoorOpen(veh, TRUNK_DOOR, false, false)
        DetachEntity(ped, true, false)
        ClearPedTasksImmediately(ped)
        local min = GetModelDimensions(GetEntityModel(veh))
        local out = GetOffsetFromEntityInWorldCoords(veh, 0.0, min.y - 1.0, 0.5)
        SetEntityCoords(ped, out.x, out.y, out.z, false, false, false, false)
        SetTimeout(1200, function()
            if DoesEntityExist(veh) then SetVehicleDoorShut(veh, TRUNK_DOOR, false) end
        end)
    else
        DetachEntity(ped, true, false)
        ClearPedTasksImmediately(ped)
    end
end

RegisterNetEvent('nexdev_gangs:client:trunk', function(netId)
    if not netId then
        Interact.trunkNetId = nil -- the trunk loop exits and detaches
        return
    end
    if Interact.trunkNetId then return end
    Interact.trunkNetId = netId

    CreateThread(function()
        local deadline = GetGameTimer() + 3000
        while not NetworkDoesNetworkIdExist(netId) and GetGameTimer() < deadline do Wait(50) end
        local veh = NetworkDoesNetworkIdExist(netId) and NetworkGetEntityFromNetworkId(netId) or 0
        if veh == 0 or not DoesEntityExist(veh) then
            Callback.Await('interact:trunkEscape')
            Interact.trunkNetId = nil
            return
        end

        local ped = PlayerPedId()
        SetVehicleDoorOpen(veh, TRUNK_DOOR, false, false)
        Wait(250)
        local min = GetModelDimensions(GetEntityModel(veh))
        AttachEntityToEntity(ped, veh, 0, 0.0, min.y + 0.85, min.z + 0.85, 5.0, 0.0, 0.0,
            true, true, false, true, 1, true)
        if loadAnim(TRUNK_DICT) then
            TaskPlayAnim(ped, TRUNK_DICT, TRUNK_ANIM, 8.0, -8.0, -1, 1, 0, false, false, false)
        end
        Wait(450)
        SetVehicleDoorShut(veh, TRUNK_DOOR, false)

        local escape = Config.Interact.TrunkEscape
        local holdMs, escaping = 0, false

        while Interact.trunkNetId == netId do
            disableControls()
            ped = PlayerPedId()

            if not DoesEntityExist(veh) then
                -- Vehicle despawned/destroyed under us — the server frees us
                -- unconditionally in this case.
                if not escaping then
                    escaping = true
                    CreateThread(function() Callback.Await('interact:trunkEscape') end)
                end
            elseif escape.Enabled and not escaping then
                displayHelp('Hold ~INPUT_CONTEXT~ to break out of the trunk')
                if IsDisabledControlPressed(0, 38) then -- E
                    holdMs = holdMs + GetFrameTime() * 1000
                    local pct = math.min(1.0, holdMs / (escape.HoldSeconds * 1000))
                    DrawRect(0.5, 0.92, 0.16, 0.014, 20, 20, 20, 180)
                    DrawRect(0.5 - 0.08 * (1.0 - pct), 0.92, 0.16 * pct, 0.014, 255, 255, 255, 220)
                    if pct >= 1.0 then
                        escaping = true
                        CreateThread(function()
                            local res = Callback.Await('interact:trunkEscape')
                            -- The server replies with the release event; if it
                            -- refused (config changed mid-hold), allow retrying.
                            if not res or not res.ok then escaping = false end
                        end)
                    end
                else
                    holdMs = 0
                end
            end

            if not IsEntityPlayingAnim(ped, TRUNK_DICT, TRUNK_ANIM, 3) and HasAnimDictLoaded(TRUNK_DICT) then
                TaskPlayAnim(ped, TRUNK_DICT, TRUNK_ANIM, 8.0, -8.0, -1, 1, 0, false, false, false)
            end
            Wait(0)
        end
        trunkExitVisuals(DoesEntityExist(veh) and veh or nil)
    end)
end)

-- Manual release for the carrier ('/release' as a fallback next to the
-- third-eye option on the carried player).
RegisterCommand('release', function()
    Interact.Release()
end, false)
