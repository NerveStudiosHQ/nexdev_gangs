local mission = nil
local missionBlip = nil
local sending = false

local function clearBlip()
    if missionBlip and DoesBlipExist(missionBlip) then RemoveBlip(missionBlip) end
    missionBlip = nil
end

local function setBlip(point)
    clearBlip()
    missionBlip = AddBlipForCoord(point.x, point.y, point.z)
    SetBlipSprite(missionBlip, 478)
    SetBlipColour(missionBlip, 5)
    SetBlipRoute(missionBlip, true)
    SetBlipRouteColour(missionBlip, 5)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName('Gang mission')
    EndTextCommandSetBlipName(missionBlip)
end

local function help(text)
    BeginTextCommandDisplayHelp('STRING')
    AddTextComponentSubstringPlayerName(text)
    EndTextCommandDisplayHelp(0, false, false, -1)
end

local function stagePrompt(m)
    if m.type == 'delivery' then
        return m.stage == 'pickup' and 'Hold ~INPUT_CONTEXT~ to grab the package'
            or 'Hold ~INPUT_CONTEXT~ to drop the package'
    end
    return 'Hold ~INPUT_CONTEXT~ to shake down the store'
end

local function holdFor(m)
    if m.type == 'extortion' then return (m.holdSeconds or 10) * 1000 end
    return 3000
end

local function cinWait(ms)
    local deadline = GetGameTimer() + ms
    while GetGameTimer() < deadline do
        DisableAllControlActions(0)
        Wait(0)
    end
end

local function applyStageResult(res)
    if res and res.ok then
        if res.done then
            mission = nil
            clearBlip()
        elseif res.next then
            mission = res.next
            setBlip(res.next.point)
        end
    elseif res and res.error == 'mission_no_vehicle' then
        Bridge.Notify('You need to be in a vehicle', 'error')
    elseif res and res.error == 'mission_gone' then
        mission = nil
        clearBlip()
    end
end

local function deliverVehicle(m, veh)
    local point = m.point
    FreezeEntityPosition(veh, true)

    local camPos = GetOffsetFromEntityInWorldCoords(veh, -3.2, 4.5, 1.8)
    local cam = CreateCam('DEFAULT_SCRIPTED_CAMERA', true)
    SetCamCoord(cam, camPos.x, camPos.y, camPos.z)
    PointCamAtEntity(cam, veh, 0.0, 0.0, 0.0, true)
    SetCamActive(cam, true)
    RenderScriptCams(true, true, 900, true, true)
    cinWait(1600)

    DoScreenFadeOut(500)
    cinWait(550)

    local res = Callback.Await('ops:missionStage')
    local ped = PlayerPedId()
    if res and res.ok then
        SetEntityCoords(ped, point.x + 2.0, point.y + 1.0, point.z, false, false, false, false)
    else
        if DoesEntityExist(veh) then FreezeEntityPosition(veh, false) end
    end

    RenderScriptCams(false, false, 0, true, true)
    DestroyCam(cam, false)
    applyStageResult(res)
    cinWait(300)
    DoScreenFadeIn(600)
    sending = false
end

RegisterNetEvent('nexdev_gangs:client:mission', function(data)
    if not data then
        mission = nil
        clearBlip()
        return
    end
    local starting = mission == nil
    mission = data
    setBlip(data.point)
    if not starting then return end

    CreateThread(function()
        local holdMs = 0
        while mission do
            local m = mission
            local ped = PlayerPedId()
            local pos = GetEntityCoords(ped)
            local dx, dy, dz = pos.x - m.point.x, pos.y - m.point.y, pos.z - m.point.z
            local dist2 = dx * dx + dy * dy + dz * dz

            if dist2 < 2500.0 then
                DrawMarker(1, m.point.x, m.point.y, m.point.z - 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0,
                    2.0, 2.0, 1.0, 255, 255, 255, 120, false, false, 2, false, nil, nil, false)
            end

            if not sending and dist2 < 36.0 then
                if m.type == 'cartheft' then
                    local veh = GetVehiclePedIsIn(ped, false)
                    if veh == 0 then
                        help('Bring a vehicle to the marker')
                        holdMs = 0
                    else
                        sending = true
                        CreateThread(function() deliverVehicle(m, veh) end)
                    end
                else
                    help(stagePrompt(m))
                    if IsControlPressed(0, 38) then
                        holdMs = holdMs + GetFrameTime() * 1000
                        local pct = math.min(1.0, holdMs / holdFor(m))
                        DrawRect(0.5, 0.92, 0.16, 0.014, 20, 20, 20, 180)
                        DrawRect(0.5 - 0.08 * (1.0 - pct), 0.92, 0.16 * pct, 0.014, 255, 255, 255, 220)
                        if pct >= 1.0 then
                            holdMs = 0
                            sending = true
                            CreateThread(function()
                                local res = Callback.Await('ops:missionStage')
                                applyStageResult(res)
                                sending = false
                            end)
                        end
                    else
                        holdMs = 0
                    end
                end
            else
                holdMs = 0
            end
            Wait(0)
        end
        clearBlip()
    end)
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    clearBlip()
    if not IsScreenFadedIn() then DoScreenFadeIn(0) end
    RenderScriptCams(false, false, 0, true, true)
end)
