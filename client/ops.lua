local mission = nil
local missionBlip = nil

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

local function stagePrompt(m)
    if m.type == 'delivery' then
        return m.stage == 'pickup' and 'Hold ~INPUT_CONTEXT~ to grab the package'
            or 'Hold ~INPUT_CONTEXT~ to drop the package'
    end
    if m.type == 'cartheft' then
        return 'Hold ~INPUT_CONTEXT~ to hand over the car'
    end
    return 'Hold ~INPUT_CONTEXT~ to shake down the store'
end

local function holdFor(m)
    if m.type == 'extortion' then return (m.holdSeconds or 10) * 1000 end
    return 3000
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
        local sending = false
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

            local canAct = dist2 < 36.0 and not sending
            if canAct and m.type == 'cartheft' and not IsPedInAnyVehicle(ped, false) then
                canAct = false
                BeginTextCommandDisplayHelp('STRING')
                AddTextComponentSubstringPlayerName('Bring a vehicle to the marker')
                EndTextCommandDisplayHelp(0, false, false, -1)
            end

            if canAct then
                BeginTextCommandDisplayHelp('STRING')
                AddTextComponentSubstringPlayerName(stagePrompt(m))
                EndTextCommandDisplayHelp(0, false, false, -1)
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
                            sending = false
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
                        end)
                    end
                else
                    holdMs = 0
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
end)
