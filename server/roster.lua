-- dps_npc, server side: which recurring characters are around.
--
-- A recurring character who was jailed or killed is away for a while, for every NPC script at
-- once. Kept in memory only for now: a restart brings everyone back.

local CORE <const> = 'dps_core'
---The longest a character can be away, in minutes. One week.
local MAX_MINUTES <const> = 10080
---How often the list is checked for characters whose time is up, in milliseconds.
local CHECK_EVERY <const> = 30000

---@type table<string, { state: 'jailed' | 'dead', back: integer, minutes: integer }> character id -> why and until when
local away = {}
local watching = false

---@param kind string
---@param data table
local function report(kind, data)
    if GetResourceState(CORE) ~= 'started' then return end
    pcall(function() exports[CORE]:Report(kind, data) end)
end

---@param id string
---@return string name
local function nameOf(id)
    local character = DpsNpc.Roster.GetById(id)
    return ('%s %s'):format(character.firstname, character.lastname)
end

---@param id string
local function release(id)
    local entry = away[id]
    if not entry then return end

    away[id] = nil
    report('npc.character_released', { character = id, name = nameOf(id), was = entry.state })
end

---Checks the list while anyone is on it, and stops when it is empty.
local function watch()
    if watching then return end
    watching = true

    CreateThread(function()
        while next(away) do
            Wait(CHECK_EVERY)

            local now = os.time()
            for id, entry in pairs(away) do
                if now >= entry.back then release(id) end
            end
        end

        watching = false
    end)
end

---@param id any
---@param minutes any
---@param state 'jailed' | 'dead'
---@return boolean set
---@return string? reason why not
local function sendAway(id, minutes, state)
    if type(id) ~= 'string' or not DpsNpc.Roster.GetById(id) then return false, 'id is not a known character' end

    minutes = type(minutes) == 'number' and math.tointeger(minutes) or nil
    if not minutes or minutes < 1 or minutes > MAX_MINUTES then
        return false, ('minutes must be a whole number from 1 to %d'):format(MAX_MINUTES)
    end

    local now = away[id]
    if state == 'jailed' and now and now.state == 'dead' and now.back > os.time() then
        return false, 'that character is dead'
    end

    away[id] = { state = state, back = os.time() + minutes * 60, minutes = minutes }
    watch()

    return true
end

---@return integer count how many characters are away right now
local function awayCount()
    local now, count = os.time(), 0
    for _, entry in pairs(away) do
        if now < entry.back then count += 1 end
    end
    return count
end

---What the rest of this resource uses.
DpsNpc.RosterState = { AwayCount = awayCount }

---@param id string a character id from shared/roster.lua
---@return boolean available false when the character is jailed, dead or not known
---@return string? reason 'jailed', 'dead', or why the id was refused
exports('IsCharacterAvailable', function(id)
    if type(id) ~= 'string' or not DpsNpc.Roster.GetById(id) then return false, 'id is not a known character' end

    local entry = away[id]
    if not entry then return true end

    if os.time() >= entry.back then
        release(id)
        return true
    end

    return false, entry.state
end)

---Marks a character as jailed. They are back when the time has passed.
---@param id string
---@param minutes integer 1 to 10080
---@return boolean set
---@return string? reason why not
exports('SetCharacterJailed', function(id, minutes)
    local set, reason = sendAway(id, minutes, 'jailed')
    if not set then return false, reason end

    report('npc.character_jailed', {
        character = id,
        name = nameOf(id),
        minutes = away[id].minutes,
        by = GetInvokingResource() or GetCurrentResourceName(),
    })

    return true
end)

---Marks a character as dead. They are back when the time has passed.
---@param id string
---@param minutes integer 1 to 10080
---@return boolean set
---@return string? reason why not
exports('SetCharacterDead', function(id, minutes)
    return sendAway(id, minutes, 'dead')
end)

---@return string[] ids the characters who are around right now, in roster order
exports('ActiveCharacters', function()
    local now, ids = os.time(), {}

    for _, character in ipairs(DpsNpc.Roster.pool) do
        local entry = away[character.id]
        if not entry or now >= entry.back then ids[#ids + 1] = character.id end
    end

    return ids
end)
