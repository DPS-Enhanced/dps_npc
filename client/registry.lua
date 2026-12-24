-- dps_npc, on a player's game: peds that exist only here.
--
-- A ped spawned on one player's game has no network id, so the server cannot know it. The script
-- that spawned it writes it down here, and the other scripts on this game ask here before they
-- act on a ped. For a networked ped the answer is the copy the server put on it.
--
-- A ped that exists only here has no pockets: those are kept on the server, by network id.

---@type table<integer, { owner: string, type: string, gang: string?, characterId: string?, lootable: boolean, friskable: boolean, lootProfile: string? }>
local locals = {}
local sweeping = false

---Forgets peds that are gone. Runs only while there is something to check.
local function sweep()
    if sweeping then return end
    sweeping = true

    CreateThread(function()
        while next(locals) do
            Wait(10000)

            for entity in pairs(locals) do
                if not DoesEntityExist(entity) then locals[entity] = nil end
            end
        end

        sweeping = false
    end)
end

---@param entity any
---@return boolean isPed true for a ped that exists and is not a player
local function isNpc(entity)
    return type(entity) == 'number' and DoesEntityExist(entity) and IsEntityAPed(entity) and not IsPedAPlayer(entity)
end

---Registers a ped that is not networked. Registering it again, from the same resource, updates it.
---@param entity integer the ped
---@param info { type: string, gang: string?, characterId: string?, lootable: boolean?, friskable: boolean?, lootProfile: string? } the same as the server's Register takes
---@return boolean registered
---@return string? reason why not
exports('RegisterLocal', function(entity, info)
    local owner = GetInvokingResource()
    if not owner then return false, 'only another resource can register a ped' end

    if not isNpc(entity) then return false, 'entity must be a ped that is not a player' end
    if NetworkGetEntityIsNetworked(entity) then return false, 'that ped is networked: register it on the server' end

    local clean, reason = DpsNpc.CleanInfo(info)
    if not clean then return false, reason end

    local existing = locals[entity]
    if existing and existing.owner ~= owner then
        return false, ('that ped is already registered by %s'):format(existing.owner)
    end

    clean.owner = owner
    locals[entity] = clean

    sweep()
    return true
end)

---Takes a ped off the list. Only the resource that registered it may.
---@param entity integer
---@return boolean removed
---@return string? reason why not
exports('RemoveLocal', function(entity)
    local caller = GetInvokingResource()
    if not caller then return false, 'only another resource can remove a ped' end

    local existing = type(entity) == 'number' and locals[entity]
    if not existing then return false, 'that ped is not registered here' end
    if existing.owner ~= caller then return false, ('that ped belongs to %s'):format(existing.owner) end

    locals[entity] = nil
    return true
end)

---What is known about a ped, or nil when no DPS script manages it.
---@param entity integer
---@return { owner: string, type: string, gang: string?, characterId: string?, lootable: boolean, friskable: boolean, lootProfile: string?, busy: string? }? info
exports('IsManaged', function(entity)
    if not isNpc(entity) then return nil end

    local info = locals[entity]
    if info then
        -- A copy, so the caller cannot change what is kept here.
        local copy = {}
        for key, value in pairs(info) do copy[key] = value end
        return copy
    end

    if NetworkGetEntityIsNetworked(entity) then
        return Entity(entity).state.dps_npc
    end

    return nil
end)

AddEventHandler('onResourceStop', function(resource)
    for entity, info in pairs(locals) do
        if info.owner == resource then locals[entity] = nil end
    end
end)
