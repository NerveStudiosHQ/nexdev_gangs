Interact = {
    carrying   = nil,
    mode       = nil,
    heldBy     = nil,
    trunkNetId = nil,
    ziptied    = false,
    bagged     = false,
    throwing   = false,
}

local TRUNK_DOOR = 5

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

local function loadModel(model)
    if HasModelLoaded(model) then return true end
    RequestModel(model)
    local deadline = GetGameTimer() + 5000
    while not HasModelLoaded(model) do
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
    EnableControlAction(0, 1, true)
    EnableControlAction(0, 2, true)
    EnableControlAction(0, 249, true)
end

local function displayHelp(text)
    BeginTextCommandDisplayHelp('STRING')
    AddTextComponentSubstringPlayerName(text)
    EndTextCommandDisplayHelp(0, false, false, -1)
end

function Interact.CanBeVictim(ped)
    if Config.Interact.GangOnly and not GangSelf.inGang then return false end
    local serverId = Interact.ServerId(ped)
    if not serverId then return false end
    if not Config.Interact.RequireRestrained then return true end
    local ok, restrained = pcall(Config.IsRestrained, serverId, ped)
    return ok and restrained == true
end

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

local CARRY_DICT, CARRY_ANIM = 'missfinale_c2mcs_1', 'fin_c2_mcs_1_camman'
local HOSTAGE_DICT = 'anim@gangops@hostage@'
local HOSTAGE_PERP, HOSTAGE_VICTIM = 'perp_idle', 'victim_idle'
local HOSTAGE_PERP_END = { kill = 'perp_fail', free = 'perp_success' }
local HOSTAGE_VICTIM_END = { kill = 'victim_fail', free = 'victim_success' }

local function endCarrierLocal()
    if not Interact.carrying then return end
    local mode = Interact.mode
    Interact.carrying = nil
    Interact.mode = nil
    if mode == 'hostage' then
        StopAnimTask(PlayerPedId(), HOSTAGE_DICT, HOSTAGE_PERP, 4.0)
    else
        StopAnimTask(PlayerPedId(), CARRY_DICT, CARRY_ANIM, 4.0)
    end
end

local function carrierAnimLoop(mode, dict, anim)
    if not loadAnim(dict) then return end
    CreateThread(function()
        local ped = PlayerPedId()
        while Interact.carrying and Interact.mode == mode do
            if not Interact.throwing and not IsEntityPlayingAnim(ped, dict, anim, 3) then
                TaskPlayAnim(ped, dict, anim, 8.0, -8.0, -1, 49, 0, false, false, false)
            end
            if IsEntityDead(ped) then
                Interact.Release()
                break
            end
            Wait(250)
            ped = PlayerPedId()
        end
    end)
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

    if mode == 'carry' then
        carrierAnimLoop('carry', CARRY_DICT, CARRY_ANIM)
    end
end

function Interact.Release()
    if not Interact.carrying then return end
    if Interact.mode == 'hostage' then
        Interact.HostageEnd(false)
        return
    end
    Callback.Await('interact:stop')
    endCarrierLocal()
end

local THROW_DICT, THROW_ANIM = 'pickup_object', 'pickup_low'

local KIDNAP = {
    dict          = 'random@kidnap_girl',
    carrier       = 'ig_1_guy1_drag_into_van',
    victim        = 'ig_1_girl_drag_into_van',
    helper        = 'ig_1_guy2_drag_into_van',
    offset        = vec3(0.0, 0.0, 0.08),
    headingOffset = 0.0,
    cutoff        = 0.75,
    maxMs         = 12000,
}

local function kidnapUsable(anim)
    return loadAnim(KIDNAP.dict) and GetAnimDuration(KIDNAP.dict, anim) > 0
end

function Interact.KidnapScene(veh)
    local pos = GetEntityCoords(veh)
    local rot = GetEntityRotation(veh, 2)
    rot = vector3(rot.x, rot.y, (rot.z + KIDNAP.headingOffset) % 360.0)

    local shift = vector3(0.0, 0.0, 0.0)
    if loadAnim(KIDNAP.dict) then
        local dims = GetModelDimensions(GetEntityModel(veh))
        local want = GetOffsetFromEntityInWorldCoords(veh, 0.0, dims.y - 0.4, 0.0)
        local got = GetAnimInitialOffsetPosition(KIDNAP.dict, KIDNAP.victim,
            pos.x, pos.y, pos.z, rot.x, rot.y, rot.z, KIDNAP.cutoff, 2)
        local sx, sy = want.x - got.x, want.y - got.y
        local sz = 0.0
        local start = GetAnimInitialOffsetPosition(KIDNAP.dict, KIDNAP.victim,
            pos.x, pos.y, pos.z, rot.x, rot.y, rot.z, 0.0, 2)
        local found, groundZ = GetGroundZFor_3dCoord(start.x + sx, start.y + sy, start.z + 1.5, false)
        if found then
            sz = (groundZ + 1.0) - start.z
        end
        shift = vector3(sx, sy, sz)
    end
    local tweak = GetOffsetFromEntityInWorldCoords(veh, KIDNAP.offset.x, KIDNAP.offset.y, 0.0) - pos
    local origin = pos + shift + vector3(tweak.x, tweak.y, KIDNAP.offset.z)
    if Config.Debug then
        print(('[nexdev_gangs] kidnap anchor: shift %.2f,%.2f,%.2f origin %.1f,%.1f,%.1f')
            :format(shift.x, shift.y, shift.z, origin.x, origin.y, origin.z))
    end
    return origin, rot
end

local function kidnapPlay(ped, veh, anim, helperPed)
    local pos, rot = Interact.KidnapScene(veh)
    local scene = NetworkCreateSynchronisedScene(pos.x, pos.y, pos.z, rot.x, rot.y, rot.z,
        2, false, false, 1.0, 0.0, 1.0)
    NetworkAddPedToSynchronisedScene(ped, scene, KIDNAP.dict, anim,
        1000.0, -1000.0, 1, 16, 1000.0, 0)
    if helperPed then
        NetworkAddPedToSynchronisedScene(helperPed, scene, KIDNAP.dict, KIDNAP.helper,
            1000.0, -1000.0, 1, 16, 1000.0, 0)
    end
    NetworkStartSynchronisedScene(scene)
    if Config.Debug then
        print(('[nexdev_gangs] kidnap netscene %d: %s @ %.1f,%.1f,%.1f rotZ %.0f (dur %.1fs)')
            :format(scene, anim, pos.x, pos.y, pos.z, rot.z, GetAnimDuration(KIDNAP.dict, anim)))
    end
    return scene
end

function Interact.KidnapStart(veh)
    local pos, rot = Interact.KidnapScene(veh)
    return GetAnimInitialOffsetPosition(KIDNAP.dict, KIDNAP.carrier,
        pos.x, pos.y, pos.z, rot.x, rot.y, rot.z, 0.0, 2)
end

function Interact.PutInTrunk(targetPed, veh)
    local serverId = targetPed and Interact.ServerId(targetPed) or Interact.carrying
    if not serverId then return end
    veh = veh or Interact.FindTrunkVehicle()
    if not veh then
        Bridge.Notify('No vehicle with a free trunk nearby', 'error')
        return
    end

    local style = Config.Interact.TrunkThrowAnim
    if style == true then style = 'kidnap' end
    local held = Interact.carrying == serverId

    local kidnap = style == 'kidnap' and not Interact.throwing
        and kidnapUsable(KIDNAP.carrier) and kidnapUsable(KIDNAP.victim)
    local choreographed = kidnap or (held and style and not Interact.throwing)
    local heaved = false
    local choreo = false

    if Config.Debug then
        print(('[nexdev_gangs] trunk stash: style=%s held=%s kidnap=%s choreographed=%s')
            :format(tostring(style), tostring(held), tostring(kidnap), tostring(choreographed)))
    end

    if choreographed then
        choreo = true
        CreateThread(function()
            while choreo do
                disableControls()
                Wait(0)
            end
        end)

        local ped = PlayerPedId()
        local dims = GetModelDimensions(GetEntityModel(veh))
        local stand = kidnap and Interact.KidnapStart(veh)
            or GetOffsetFromEntityInWorldCoords(veh, 0.0, dims.y - 0.9, 0.0)
        if #(GetEntityCoords(ped) - stand) > 1.2 then
            TaskFollowNavMeshToCoord(ped, stand.x, stand.y, stand.z, 1.0, 4000, 0.3, false, 0.0)
            local deadline = GetGameTimer() + 4000
            while GetGameTimer() < deadline
                and (not held or Interact.carrying == serverId)
                and #(GetEntityCoords(PlayerPedId()) - stand) > 1.2 do
                Wait(100)
            end
        end
        if held and Interact.carrying ~= serverId then
            choreo = false
            return
        end

        ped = PlayerPedId()
        if not kidnap then
            TaskTurnPedToFaceEntity(ped, veh, 500)
            Wait(550)
        end
        SetVehicleDoorOpen(veh, TRUNK_DOOR, false, false)
        Wait(150)

        if not kidnap then
            heaved = true
            Interact.throwing = true
            if loadAnim(THROW_DICT) then
                TaskPlayAnim(ped, THROW_DICT, THROW_ANIM, 4.0, -4.0, 1400, 0, 0.0, false, false, false)
            end
            Wait(600)
        end
    end

    local res = Callback.Await('interact:trunkPut', {
        target = serverId,
        netId = NetworkGetNetworkIdFromEntity(veh),
        style = kidnap and 'kidnap' or nil,
    })
    if res and res.ok then
        if Interact.carrying == serverId then endCarrierLocal() end
        if kidnap then
            Interact.throwing = true
            local ped = PlayerPedId()

            local helper
            if Config.Interact.TrunkThrowNpc and kidnapUsable(KIDNAP.helper) then
                local model = joaat(Config.Interact.TrunkThrowNpc)
                if loadModel(model) then
                    local pos, rot = Interact.KidnapScene(veh)
                    local start = GetAnimInitialOffsetPosition(KIDNAP.dict, KIDNAP.helper,
                        pos.x, pos.y, pos.z, rot.x, rot.y, rot.z, 0.0, 2)
                    helper = CreatePed(4, model, start.x, start.y, start.z, rot.z, true, true)
                    SetEntityInvincible(helper, true)
                    SetBlockingOfNonTemporaryEvents(helper, true)
                    SetModelAsNoLongerNeeded(model)
                    Interact.kidnapHelper = helper
                end
            end

            local scene = kidnapPlay(ped, veh, KIDNAP.carrier, helper)
            local ms = math.min(KIDNAP.maxMs,
                math.floor(GetAnimDuration(KIDNAP.dict, KIDNAP.carrier) * 1000) - 200)
            local deadline = GetGameTimer() + ms
            while GetGameTimer() < deadline do
                disableControls()
                Wait(0)
            end
            NetworkStopSynchronisedScene(scene)
            ClearPedTasks(PlayerPedId())
            if helper and DoesEntityExist(helper) then DeleteEntity(helper) end
            Interact.kidnapHelper = nil
        elseif heaved then
            Wait(800)
        end
    else
        if heaved then
            StopAnimTask(PlayerPedId(), THROW_DICT, THROW_ANIM, 4.0)
        end
        if choreographed and DoesEntityExist(veh) then
            SetVehicleDoorShut(veh, TRUNK_DOOR, false)
        end
        local msg = 'You cannot do that right now'
        if res then
            if res.error == 'trunk_occupied' then msg = 'That trunk is already occupied'
            elseif res.error == 'too_far' then msg = 'Too far away'
            elseif res.error == 'busy' then msg = 'That player is already being moved' end
        end
        Bridge.Notify(msg, 'error')
    end
    choreo = false
    Interact.throwing = false
end

function Interact.FreeFromTrunk(veh)
    local occupant = Entity(veh).state.trunkOccupant
    if not occupant then return end
    local res = Callback.Await('interact:trunkOut', { netId = NetworkGetNetworkIdFromEntity(veh) })
    if not res or not res.ok then
        Bridge.Notify('Nobody is in that trunk', 'error')
        return
    end
    if res.hostage then
        Interact.carrying = occupant
        Interact.mode = 'hostage'
        carrierAnimLoop('hostage', HOSTAGE_DICT, HOSTAGE_PERP)
        local keys = Config.Interact.Hostage
        if keys and keys.KillEnabled then
            Bridge.Notify(('Hostage taken — [%s] let go, [%s] execute'):format(keys.ReleaseKey, keys.KillKey), 'success')
        elseif keys then
            Bridge.Notify(('Hostage taken — [%s] to let go'):format(keys.ReleaseKey), 'success')
        end
    end
end

function Interact.HostageEnd(kill)
    if Interact.mode ~= 'hostage' or Interact.throwing then return end
    local victimId = Interact.carrying
    local res = Callback.Await('interact:hostageEnd', { kill = kill })
    if not res or not res.ok then return end
    endCarrierLocal()
    if not loadAnim(HOSTAGE_DICT) then return end
    local anim = HOSTAGE_PERP_END[kill and 'kill' or 'free']
    local ped = PlayerPedId()
    TaskPlayAnim(ped, HOSTAGE_DICT, anim, 8.0, -8.0, -1, 0, 0, false, false, false)
    if kill then
        Wait(700)
        ped = PlayerPedId()
        local victimPed = victimId and pedFromServerId(victimId, 200)
        local from = GetPedBoneCoords(ped, 57005, 0.0, 0.0, 0.0)
        local to = victimPed and GetPedBoneCoords(victimPed, 31086, 0.0, 0.0, 0.0)
            or GetOffsetFromEntityInWorldCoords(ped, 0.0, 1.0, 0.4)
        ShootSingleBulletBetweenCoords(from.x, from.y, from.z, to.x, to.y, to.z,
            0, true, `WEAPON_PISTOL`, ped, true, false, 1000.0)
    end
end

local function endHeldVisuals()
    local ped = PlayerPedId()
    DetachEntity(ped, true, false)
    ClearPedTasks(ped)
end

RegisterNetEvent('nexdev_gangs:client:held', function(carrierId, mode)
    if not carrierId then
        Interact.heldEnd = mode
        Interact.heldBy = nil
        return
    end
    if Interact.heldBy then return end
    Interact.heldBy = carrierId
    Interact.heldEnd = nil

    CreateThread(function()
        local carrierPed = pedFromServerId(carrierId)
        if not carrierPed or not Interact.heldBy then
            Interact.heldBy = nil
            return
        end

        local ped = PlayerPedId()
        local dict, anim, flag
        if mode == 'carry' then
            dict, anim, flag = 'nm', 'firemans_carry', 33
            AttachEntityToEntity(ped, carrierPed, 0, 0.27, 0.15, 0.63, 0.5, 0.5, 0.0,
                false, false, false, false, 2, false)
        elseif mode == 'hostage' then
            dict, anim, flag = HOSTAGE_DICT, HOSTAGE_VICTIM, 49
            local deadline = GetGameTimer() + 2000
            while Interact.trunkNetId and GetGameTimer() < deadline do Wait(0) end
            Wait(200)
            ped = PlayerPedId()
            AttachEntityToEntity(ped, carrierPed, 0, -0.24, 0.11, 0.0, 0.5, 0.5, 0.0,
                false, false, false, false, 2, false)
        else
            dict, anim, flag = 'mp_arresting', 'idle', 49
            AttachEntityToEntity(ped, carrierPed, 11816, 0.54, 0.54, 0.0, 0.0, 0.0, 0.0,
                false, false, false, false, 2, true)
        end
        if loadAnim(dict) then
            TaskPlayAnim(ped, dict, anim, 8.0, -8.0, -1, flag, 0, false, false, false)
        end

        while Interact.heldBy == carrierId do
            disableControls()
            ped = PlayerPedId()
            if not IsEntityPlayingAnim(ped, dict, anim, 3) and loadAnim(dict) then
                TaskPlayAnim(ped, dict, anim, 8.0, -8.0, -1, flag, 0, false, false, false)
            end
            Wait(0)
        end
        endHeldVisuals()

        local endStyle = Interact.heldEnd
        Interact.heldEnd = nil
        local endAnim = mode == 'hostage' and HOSTAGE_VICTIM_END[endStyle]
        if endAnim and loadAnim(HOSTAGE_DICT) then
            ped = PlayerPedId()
            if endStyle == 'kill' then
                TaskPlayAnim(ped, HOSTAGE_DICT, endAnim, 8.0, -8.0, -1, 2, 0, false, false, false)
                Wait(math.max(math.floor(GetAnimDuration(HOSTAGE_DICT, endAnim) * 1000) - 200, 500))
                SetEntityHealth(PlayerPedId(), 0)
            else
                TaskPlayAnim(ped, HOSTAGE_DICT, endAnim, 8.0, -8.0, -1, 0, 0, false, false, false)
            end
        end
    end)
end)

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

RegisterNetEvent('nexdev_gangs:client:trunk', function(netId, style)
    if not netId then
        Interact.trunkNetId = nil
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

        local dragged = false
        if style == 'kidnap' and kidnapUsable(KIDNAP.victim) then
            dragged = true
            Wait(250)
            SetVehicleDoorOpen(veh, TRUNK_DOOR, false, false)
            ped = PlayerPedId()
            DetachEntity(ped, true, false)
            local scene = kidnapPlay(ped, veh, KIDNAP.victim)
            local ms = math.min(KIDNAP.maxMs,
                math.floor(GetAnimDuration(KIDNAP.dict, KIDNAP.victim) * KIDNAP.cutoff * 1000))
            local deadline = GetGameTimer() + ms
            while GetGameTimer() < deadline and Interact.trunkNetId == netId do
                disableControls()
                Wait(0)
            end
            NetworkStopSynchronisedScene(scene)
            ClearPedTasks(PlayerPedId())
            if Interact.trunkNetId ~= netId then
                if DoesEntityExist(veh) then SetVehicleDoorShut(veh, TRUNK_DOOR, false) end
                return
            end
        end

        ped = PlayerPedId()
        SetVehicleDoorOpen(veh, TRUNK_DOOR, false, false)
        Wait(dragged and 0 or 150)
        local min = GetModelDimensions(GetEntityModel(veh))
        if not dragged then
            AttachEntityToEntity(ped, veh, 0, 0.0, min.y + 0.85, min.z + 1.15, 20.0, 0.0, 0.0,
                true, true, false, true, 1, true)
            if loadAnim(TRUNK_DICT) then
                TaskPlayAnim(ped, TRUNK_DICT, TRUNK_ANIM, 8.0, -8.0, -1, 1, 0, false, false, false)
            end
            Wait(280)
        end
        AttachEntityToEntity(ped, veh, 0, 0.0, min.y + 0.85, min.z + 0.85, 5.0, 0.0, 0.0,
            true, true, false, true, 1, true)
        if loadAnim(TRUNK_DICT) then
            TaskPlayAnim(ped, TRUNK_DICT, TRUNK_ANIM, 8.0, -8.0, -1, 1, 0, false, false, false)
        end
        Wait(500)
        SetVehicleDoorShut(veh, TRUNK_DOOR, false)

        local escape = Config.Interact.TrunkEscape
        local holdMs, escaping = 0, false

        while Interact.trunkNetId == netId do
            disableControls()
            ped = PlayerPedId()

            if not DoesEntityExist(veh) then
                if not escaping then
                    escaping = true
                    CreateThread(function() Callback.Await('interact:trunkEscape') end)
                end
            elseif escape.Enabled and not escaping then
                displayHelp('Hold ~INPUT_CONTEXT~ to break out of the trunk')
                if IsDisabledControlPressed(0, 38) then
                    holdMs = holdMs + GetFrameTime() * 1000
                    local pct = math.min(1.0, holdMs / (escape.HoldSeconds * 1000))
                    DrawRect(0.5, 0.92, 0.16, 0.014, 20, 20, 20, 180)
                    DrawRect(0.5 - 0.08 * (1.0 - pct), 0.92, 0.16 * pct, 0.014, 255, 255, 255, 220)
                    if pct >= 1.0 then
                        escaping = true
                        CreateThread(function()
                            local res = Callback.Await('interact:trunkEscape')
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

local APPLY_DICT, APPLY_ANIM = 'mp_arresting', 'a_uncuff'

local function actionProgress(ms)
    local ped = PlayerPedId()
    if loadAnim(APPLY_DICT) then
        TaskPlayAnim(ped, APPLY_DICT, APPLY_ANIM, 8.0, -8.0, -1, 49, 0, false, false, false)
    end
    local deadline = GetGameTimer() + ms
    while GetGameTimer() < deadline do
        local pct = 1.0 - (deadline - GetGameTimer()) / ms
        DisableControlAction(0, 24, true)
        DisableControlAction(0, 25, true)
        DrawRect(0.5, 0.92, 0.16, 0.014, 20, 20, 20, 180)
        DrawRect(0.5 - 0.08 * (1.0 - pct), 0.92, 0.16 * pct, 0.014, 255, 255, 255, 220)
        Wait(0)
    end
    StopAnimTask(ped, APPLY_DICT, APPLY_ANIM, 4.0)
end

local function restraintAction(targetPed, cbName, seconds, messages)
    local serverId = Interact.ServerId(targetPed)
    if not serverId then return end
    actionProgress(math.floor((seconds or 0) * 1000))
    local res = Callback.Await(cbName, { target = serverId })
    if res and res.ok then
        Bridge.Notify(messages.ok, 'success')
    else
        local msg = messages[res and res.error] or 'You cannot do that right now'
        Bridge.Notify(msg, 'error')
    end
end

function Interact.Ziptie(targetPed)
    restraintAction(targetPed, 'interact:ziptie', Config.Interact.Ziptie.ApplySeconds, {
        ok      = 'Zipties on',
        already = 'They are already ziptied',
        too_far = 'Too far away',
        no_item = 'You need a ziptie',
    })
end

function Interact.CutZiptie(targetPed)
    restraintAction(targetPed, 'interact:unziptie', Config.Interact.Ziptie.CutSeconds, {
        ok             = 'Zipties cut',
        not_restrained = 'They are not ziptied',
        too_far        = 'Too far away',
    })
end

function Interact.BagHead(targetPed)
    restraintAction(targetPed, 'interact:bag', Config.Interact.Bag.ApplySeconds, {
        ok      = 'Bag on',
        already = 'They already have a bag on',
        too_far = 'Too far away',
        no_item = 'You need a bag',
    })
end

function Interact.UnbagHead(targetPed)
    restraintAction(targetPed, 'interact:unbag', Config.Interact.Bag.ApplySeconds, {
        ok             = 'Bag removed',
        not_restrained = 'They have no bag on',
        too_far        = 'Too far away',
    })
end

local ZIPTIE_DICT, ZIPTIE_ANIM = 'mp_arresting', 'idle'

RegisterNetEvent('nexdev_gangs:client:ziptied', function(on)
    if not on then
        Interact.ziptied = false
        return
    end
    if Interact.ziptied then return end
    Interact.ziptied = true

    CreateThread(function()
        local escape = Config.Interact.Ziptie.Escape
        local holdMs, escaping = 0, false

        while Interact.ziptied do
            local ped = PlayerPedId()

            DisablePlayerFiring(PlayerId(), true)
            DisableControlAction(0, 24, true)
            DisableControlAction(0, 25, true)
            DisableControlAction(0, 21, true)
            DisableControlAction(0, 22, true)
            DisableControlAction(0, 23, true)
            DisableControlAction(0, 75, true)
            DisableControlAction(0, 37, true)
            DisableControlAction(0, 44, true)
            DisableControlAction(0, 45, true)
            DisableControlAction(0, 140, true)
            DisableControlAction(0, 141, true)
            DisableControlAction(0, 142, true)
            DisableControlAction(0, 143, true)
            DisableControlAction(0, 38, true)
            SetCurrentPedWeapon(ped, `WEAPON_UNARMED`, true)

            local free = not Interact.heldBy and not Interact.trunkNetId
            if free and not IsEntityDead(ped) then
                if not IsPedInAnyVehicle(ped, true)
                    and not IsEntityPlayingAnim(ped, ZIPTIE_DICT, ZIPTIE_ANIM, 3)
                    and loadAnim(ZIPTIE_DICT) then
                    TaskPlayAnim(ped, ZIPTIE_DICT, ZIPTIE_ANIM, 8.0, -8.0, -1, 49, 0, false, false, false)
                end

                if escape.Enabled and not escaping then
                    displayHelp('Hold ~INPUT_CONTEXT~ to struggle out of the zipties')
                    if IsDisabledControlPressed(0, 38) then
                        holdMs = holdMs + GetFrameTime() * 1000
                        local pct = math.min(1.0, holdMs / (escape.HoldSeconds * 1000))
                        DrawRect(0.5, 0.92, 0.16, 0.014, 20, 20, 20, 180)
                        DrawRect(0.5 - 0.08 * (1.0 - pct), 0.92, 0.16 * pct, 0.014, 255, 255, 255, 220)
                        if pct >= 1.0 then
                            escaping = true
                            CreateThread(function()
                                local res = Callback.Await('interact:ziptieEscape')
                                if not res or not res.ok then escaping = false end
                            end)
                        end
                    else
                        holdMs = 0
                    end
                end
            end
            Wait(0)
        end
        StopAnimTask(PlayerPedId(), ZIPTIE_DICT, ZIPTIE_ANIM, 4.0)
    end)
end)

RegisterNetEvent('nexdev_gangs:client:bagged', function(on)
    if not on then
        Interact.bagged = false
        return
    end
    if Interact.bagged then return end
    Interact.bagged = true

    CreateThread(function()
        while Interact.bagged do
            DrawRect(0.5, 0.5, 2.0, 2.0, 0, 0, 0, 250)
            Wait(0)
        end
    end)
end)

local bagProps = {}
local BAG_BONE = 12844

local function removeBagProp(idx)
    local obj = bagProps[idx]
    bagProps[idx] = nil
    if obj and DoesEntityExist(obj) then DeleteEntity(obj) end
end

CreateThread(function()
    if not Config.Interact.Bag.Enabled then return end
    local model = joaat(Config.Interact.Bag.Prop)
    while true do
        Wait(500)
        local seen = {}
        for _, idx in ipairs(GetActivePlayers()) do
            seen[idx] = true
            local ped = GetPlayerPed(idx)
            local isBagged = Player(GetPlayerServerId(idx)).state.nexdev_gangs_bagged == true
            local obj = bagProps[idx]
            if isBagged and ped ~= 0 then
                if (not obj or not DoesEntityExist(obj) or not IsEntityAttachedToEntity(obj, ped))
                    and loadModel(model) then
                    removeBagProp(idx)
                    local pos = GetEntityCoords(ped)
                    obj = CreateObject(model, pos.x, pos.y, pos.z + 0.2, false, false, false)
                    AttachEntityToEntity(obj, ped, GetPedBoneIndex(ped, BAG_BONE),
                        0.2, 0.04, 0.0, 0.0, 270.0, 60.0, true, true, false, true, 1, true)
                    SetModelAsNoLongerNeeded(model)
                    bagProps[idx] = obj
                end
            elseif obj then
                removeBagProp(idx)
            end
        end
        for idx in pairs(bagProps) do
            if not seen[idx] then removeBagProp(idx) end
        end
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for idx in pairs(bagProps) do removeBagProp(idx) end
    if Interact.kidnapHelper and DoesEntityExist(Interact.kidnapHelper) then
        DeleteEntity(Interact.kidnapHelper)
    end
end)

RegisterCommand('release', function()
    Interact.Release()
end, false)

RegisterCommand('executehostage', function()
    local keys = Config.Interact.Hostage
    if keys and keys.KillEnabled then
        Interact.HostageEnd(true)
    end
end, false)

CreateThread(function()
    local keys = Config.Interact.Hostage
    if not keys then return end
    RegisterKeyMapping('release', 'Gangs: let go of held player', 'keyboard', keys.ReleaseKey or '')
    if keys.KillEnabled then
        RegisterKeyMapping('executehostage', 'Gangs: execute your hostage', 'keyboard', keys.KillKey or '')
    end
end)
