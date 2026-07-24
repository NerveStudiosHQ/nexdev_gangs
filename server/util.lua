Util = {}

local rateBuckets = {}

--- Simple per-player rate limiter. Returns true when the call is allowed.
---@param src number
---@param key string
---@param cooldownMs number
function Util.RateLimit(src, key, cooldownMs)
    local id = ('%s:%s'):format(src, key)
    local now = GetGameTimer()
    local last = rateBuckets[id]
    if last and (now - last) < cooldownMs then
        return false
    end
    rateBuckets[id] = now
    return true
end

AddEventHandler('playerDropped', function()
    local src = tostring(source)
    for id in pairs(rateBuckets) do
        if id:sub(1, #src + 1) == src .. ':' then
            rateBuckets[id] = nil
        end
    end
end)

--- Gang names: letters, digits, spaces, ' and -. Collapses whitespace.
function Util.SanitizeGangName(str, min, max)
    if type(str) ~= 'string' then return nil end
    str = str:gsub('[^%w%s\'%-]', ''):gsub('%s+', ' '):gsub('^%s', ''):gsub('%s$', '')
    if #str < min or #str > max then return nil end
    return str
end

--- RGB color table { r, g, b } with each channel clamped to 0..255.
function Util.SanitizeColor(c)
    if type(c) ~= 'table' then return nil end
    local r, g, b = tonumber(c.r), tonumber(c.g), tonumber(c.b)
    if not r or not g or not b then return nil end
    local function clamp(v) return math.max(0, math.min(255, math.floor(v))) end
    return { r = clamp(r), g = clamp(g), b = clamp(b) }
end

--- Gang tags: alphanumeric only, uppercased.
function Util.SanitizeTag(str, min, max)
    if type(str) ~= 'string' then return nil end
    str = str:gsub('[^%w]', ''):upper()
    if #str < min or #str > max then return nil end
    return str
end

--- Distance between two players' server-side peds (huge when either missing).
function Util.PlayerGap(srcA, srcB)
    local pedA, pedB = GetPlayerPed(srcA), GetPlayerPed(srcB)
    if not pedA or pedA == 0 or not pedB or pedB == 0 then return math.huge end
    return #(GetEntityCoords(pedA) - GetEntityCoords(pedB))
end

--- Distance between a player's ped and an entity.
function Util.PlayerEntityGap(src, entity)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 or not entity or entity == 0 or not DoesEntityExist(entity) then
        return math.huge
    end
    return #(GetEntityCoords(ped) - GetEntityCoords(entity))
end

function Util.Debug(...)
    if Config.Debug then
        print('^3[nexdev_gangs]^0', ...)
    end
end

math.randomseed(os.time())
