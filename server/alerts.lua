-- dps_npc, server side: police alerts about NPCs.
--
-- Every NPC script raises its calls through here, so a busy corner cannot flood the dispatch
-- board. The map is cut into squares, and each square gets a few calls and then a rest.

local CORE <const> = 'dps_core'
---The side of one square of the map, in metres.
local CELL_SIZE <const> = 200.0
---How long a call counts against its square, in seconds, and how many may count at once.
local WINDOW <const> = 600
local MAX_IN_WINDOW <const> = 3
---The shortest time between two calls from one square, in seconds.
local MIN_GAP <const> = 120
---The priority of a call that names none. On the board 1 is the most urgent.
local DEFAULT_PRIORITY <const> = 3

---@type table<string, integer[]> square -> when its recent calls were raised, oldest first
local cells = {}
local lastSweep = os.time()

---Drops the calls that no longer count, and the squares left with none.
---@param now integer
local function sweep(now)
    lastSweep = now

    for key, times in pairs(cells) do
        while times[1] and now - times[1] >= WINDOW do table.remove(times, 1) end
        if not times[1] then cells[key] = nil end
    end
end

---Raises a call on the dispatch board, unless its part of the map has had its share.
---
---Only for an alert a server script decided on by itself, the same as dps_core's Dispatch.
---@param call { coords: vector3, code: string?, type: string?, priority: integer?, location: string?, suspect: string?, weapon: string?, direction: string?, domain: string? }
---  coords    where it is. Needed: it decides which square the call counts against.
---  priority  1 is the most urgent. 3 when left out.
---  The other fields are the ones dps_core's Dispatch takes.
---@return string|false callId false when no call was raised
---@return string? reason why not
exports('Alert', function(call)
    if type(call) ~= 'table' then return false, 'call must be a table' end

    local coords = DpsNpc.Coords(call.coords)
    if not coords then return false, 'call.coords must be a position' end

    if GetResourceState(CORE) ~= 'started' then return false, 'dps_core is not running' end

    local now = os.time()
    if now - lastSweep >= WINDOW then sweep(now) end

    local key = ('%d:%d'):format(math.floor(coords.x / CELL_SIZE), math.floor(coords.y / CELL_SIZE))
    local times = cells[key] or {}

    while times[1] and now - times[1] >= WINDOW do table.remove(times, 1) end

    if #times >= MAX_IN_WINDOW then return false, 'that area has had its calls for now' end
    if times[#times] and now - times[#times] < MIN_GAP then return false, 'the last call from that area was too recent' end

    -- A copy, so the caller's table is not changed.
    local clean = {}
    for field, value in pairs(call) do clean[field] = value end

    local priority = type(call.priority) == 'number' and math.tointeger(call.priority) or nil
    clean.priority = priority and priority >= 1 and priority or DEFAULT_PRIORITY
    clean.coords = coords

    -- Counted before the board is asked, so two calls at once cannot both get through. Only a
    -- call that reached the board stays counted against its square.
    times[#times + 1] = now
    cells[key] = times

    local ok, callId = pcall(function() return exports[CORE]:Dispatch(clean) end)
    if not ok or not callId then
        for i = #times, 1, -1 do
            if times[i] == now then
                table.remove(times, i)
                break
            end
        end
        return false, 'the dispatch board took no call'
    end

    return callId
end)
