-- dps_npc, server side: the ped budget.
--
-- Every NPC script asks here before it spawns, so the scripts together stay inside one number
-- for an area and one for the whole server. A script gets a ticket for what it was granted and
-- hands it back when those peds are gone.

---Peds within this many metres of each other count as one area.
local AREA_RADIUS <const> = 150.0
---The most one ask may be for.
local MAX_ASK <const> = 100

---@class DpsNpcTicket
---@field owner string the resource it was granted to
---@field areaKey string
---@field coords vector3
---@field count integer
---@field at integer when it was granted, as os.time()

---@type table<integer, DpsNpcTicket>
local tickets = {}
-- Starts at the clock, so a ticket from before a restart of this resource never matches a new one.
local lastTicket = os.time()

---@return integer areaCap
---@return integer totalCap
local function caps()
    return math.max(0, GetConvarInt('dps_npc_area_cap', 12)), math.max(0, GetConvarInt('dps_npc_total_cap', 60))
end

---@param areaKey string?
---@param coords vector3?
---@return integer total peds granted on the whole server
---@return integer area peds granted in that area: the same area name, or within reach of coords
local function used(areaKey, coords)
    local total, area = 0, 0

    for _, ticket in pairs(tickets) do
        total += ticket.count
        if coords and (ticket.areaKey == areaKey or #(ticket.coords - coords) <= AREA_RADIUS) then
            area += ticket.count
        end
    end

    return total, area
end

---@return { used: integer, totalCap: integer, areaCap: integer, areaRadius: number, tickets: integer, byResource: table<string, integer>, byArea: table<string, integer> }
local function status()
    local areaCap, totalCap = caps()
    local count, byResource, byArea = 0, {}, {}

    for _, ticket in pairs(tickets) do
        count += 1
        byResource[ticket.owner] = (byResource[ticket.owner] or 0) + ticket.count
        byArea[ticket.areaKey] = (byArea[ticket.areaKey] or 0) + ticket.count
    end

    return {
        used = (used()),
        totalCap = totalCap,
        areaCap = areaCap,
        areaRadius = AREA_RADIUS,
        tickets = count,
        byResource = byResource,
        byArea = byArea,
    }
end

---What the rest of this resource uses.
DpsNpc.Budget = { Status = status }

---Asks for room to spawn peds. Grants as many as fit, which may be fewer than asked, or none.
---@param areaKey string a name for the place, for example 'grove_street'. Asks with one name share one area.
---@param coords vector3 where the peds will be
---@param count integer how many, 1 to 100
---@return { granted: integer, ticket: integer? } grant ticket is there only when granted is above 0
---@return string? reason why nothing was granted
exports('BudgetRequest', function(areaKey, coords, count)
    local owner = GetInvokingResource()
    if not owner then return { granted = 0 }, 'only another resource can ask for budget' end

    if type(areaKey) ~= 'string' or #areaKey == 0 or #areaKey > 64 then
        return { granted = 0 }, 'areaKey must be a name of 1 to 64 characters'
    end

    local where = DpsNpc.Coords(coords)
    if not where then return { granted = 0 }, 'coords must be a position' end

    count = type(count) == 'number' and math.tointeger(count) or nil
    if not count or count < 1 or count > MAX_ASK then
        return { granted = 0 }, ('count must be a whole number from 1 to %d'):format(MAX_ASK)
    end

    local areaCap, totalCap = caps()
    local total, area = used(areaKey, where)
    local granted = math.min(count, areaCap - area, totalCap - total)

    if granted < 1 then
        return { granted = 0 }, area >= areaCap and 'that area is full' or 'the server is full'
    end

    lastTicket += 1
    tickets[lastTicket] = { owner = owner, areaKey = areaKey, coords = where, count = granted, at = os.time() }

    return { granted = granted, ticket = lastTicket }
end)

---Hands budget back. Only the resource the ticket was granted to may.
---@param ticket integer
---@param count integer? how many peds of it to hand back. Left out, the whole ticket.
---@return boolean released
---@return string? reason why not
exports('BudgetRelease', function(ticket, count)
    local caller = GetInvokingResource()
    if not caller then return false, 'only another resource can hand budget back' end

    local id = type(ticket) == 'number' and math.tointeger(ticket) or nil
    local held = id and tickets[id]
    if not held then return false, 'there is no such ticket' end
    if held.owner ~= caller then return false, ('that ticket belongs to %s'):format(held.owner) end

    if count ~= nil then
        count = type(count) == 'number' and math.tointeger(count) or nil
        if not count or count < 1 then return false, 'count must be a whole number above 0' end
    end

    if not count or count >= held.count then
        tickets[id] = nil
    else
        held.count -= count
    end

    return true
end)

---The budget right now, for staff and for a script that wants to know before it asks.
---@return { used: integer, totalCap: integer, areaCap: integer, areaRadius: number, tickets: integer, byResource: table<string, integer>, byArea: table<string, integer> }
exports('BudgetStatus', status)

-- A resource that stops cannot hand its tickets back, so they are taken back for it.
AddEventHandler('onResourceStop', function(resource)
    for id, ticket in pairs(tickets) do
        if ticket.owner == resource then tickets[id] = nil end
    end
end)
