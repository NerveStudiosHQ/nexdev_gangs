-- Turf heat map on the pause-menu map (colored radius blips) and war-death
-- reporting. Ownership/heat AND zone geometry come from server broadcasts —
-- boss-claimed turfs are not in the client config, so blips are built purely
-- from snapshots. The tablet re-pulls fresh panel data on every broadcast.
if not Config.Turf.Enabled then return end

-- ── Blips ───────────────────────────────────────────────────────────────────
local blips = {} -- zoneId -> blip handle

-- SetBlipColour only accepts GTA's palette indices, so a gang's RGB maps to
-- the nearest one. Approximate RGB per index.
local BLIP_COLORS = {
    { 1, 224, 50, 50 },   { 6, 194, 80, 80 },    { 17, 255, 133, 85 },  { 5, 240, 200, 80 },
    { 46, 235, 190, 90 }, { 2, 114, 204, 114 },  { 25, 45, 110, 45 },   { 30, 0, 150, 150 },
    { 3, 93, 182, 229 },  { 29, 32, 60, 120 },   { 27, 171, 60, 230 },  { 7, 132, 102, 226 },
    { 8, 255, 105, 180 }, { 4, 255, 255, 255 },  { 40, 90, 90, 90 },    { 21, 130, 100, 70 },
}

local function nearestBlipColor(c)
    local best, bestDist = 1, math.huge
    for _, e in ipairs(BLIP_COLORS) do
        local dr, dg, db = c.r - e[2], c.g - e[3], c.b - e[4]
        local d = dr * dr + dg * dg + db * db
        if d < bestDist then best, bestDist = e[1], d end
    end
    return best
end

--- Fallback for snapshots without a color (shouldn't happen, but cheap).
local function hashColor(gangId)
    local colors = Config.Turf.Blips.Colors
    local sum = 0
    for i = 1, #gangId do sum = sum + gangId:byte(i) end
    return colors[(sum % #colors) + 1]
end

local function applySnapshot(snapshot)
    if not Config.Turf.Blips.Enabled then return end
    local cfg = Config.Turf.Blips
    local seen = {}
    for _, entry in ipairs(snapshot) do
        if type(entry.x) == 'number' then
            seen[entry.id] = true
            local blip = blips[entry.id]
            if not blip or not DoesBlipExist(blip) then
                blip = AddBlipForRadius(entry.x, entry.y, entry.z or 30.0, entry.radius + 0.0)
                blips[entry.id] = blip
            end
            if entry.owner then
                SetBlipColour(blip, entry.color and nearestBlipColor(entry.color) or hashColor(entry.owner))
                SetBlipAlpha(blip, math.floor(cfg.MinAlpha + (cfg.MaxAlpha - cfg.MinAlpha) * entry.heat))
            else
                SetBlipColour(blip, 40) -- unclaimed: neutral gray, barely there
                SetBlipAlpha(blip, cfg.MinAlpha)
            end
        end
    end
    -- Zones that vanished (abandoned/admin-deleted claims) lose their blip.
    for id, blip in pairs(blips) do
        if not seen[id] then
            if DoesBlipExist(blip) then RemoveBlip(blip) end
            blips[id] = nil
        end
    end
end

RegisterNetEvent('nexdev_gangs:client:turfs', function(snapshot)
    if type(snapshot) ~= 'table' then return end
    applySnapshot(snapshot)
    -- Keep the open tablet live: heat and war scores move on server ticks.
    if Panel.open then
        CreateThread(function()
            local data = Callback.Await('getGangData')
            if data and Panel.open then
                SendNUIMessage({ action = 'update', data = data })
            end
        end)
    end
end)

-- Prime the blips on join (broadcasts only reach clients already connected).
CreateThread(function()
    for _ = 1, 6 do
        Wait(2000)
        local snapshot = Callback.Await('turf:getMap')
        if snapshot then
            applySnapshot(snapshot)
            return
        end
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for _, blip in pairs(blips) do
        if DoesBlipExist(blip) then RemoveBlip(blip) end
    end
end)

-- ── War death reporting ─────────────────────────────────────────────────────
-- The victim reports their own death plus the killer; the server checks both
-- gangs, the active war, and that the killer is actually nearby.
CreateThread(function()
    local reported = false
    while true do
        Wait(500)
        local ped = PlayerPedId()
        if IsEntityDead(ped) then
            if not reported then
                reported = true
                local killer = GetPedSourceOfDeath(ped)
                if killer ~= 0 and killer ~= ped and IsPedAPlayer(killer) then
                    local idx = NetworkGetPlayerIndexFromPed(killer)
                    if idx and idx ~= -1 then
                        TriggerServerEvent('nexdev_gangs:server:warDeath', GetPlayerServerId(idx))
                    end
                end
            end
        else
            reported = false
        end
    end
end)
