-- dps_npc, server side: the NPC registry.
--
-- A script that spawns a ped the other NPC scripts should know about writes it down here, by
-- network id. The others then ask one place: is this ped managed, by whom, may it be looted,
-- is another script busy with it right now.
--
-- Nothing here listens to a net event. Only a server script can register, hold or remove a ped,
-- and who is asking is read from the call itself, never from what the caller says.
--
-- The registry is the truth. The state value `dps_npc` on the ped is a copy for a player's game
-- to read. A player's game can write to state values on a ped it controls, so nothing on the
-- server ever reads that copy back.

local RESOURCE <const> = GetCurrentResourceName()

---@class DpsNpcRecord
---@field netId integer
---@field entity integer
---@field owner string the resource that registered the ped
---@field type string
---@field gang string?
---@field characterId string?
---@field lootable boolean
---@field friskable boolean
---@field lootProfile string?
---@field busy string? the resource that holds the ped right now
---@field busyFor string? what for, in one word
---@field at integer when it was registered, as os.time()

---@type table<integer, DpsNpcRecord>
local records = {}
---@type table<integer, integer> entity -> network id
local netIdOf = {}

---@param value any
---@return integer? netId nil when it is not a usable network id
local function toNetId(value)
    local netId = type(value) == 'number' and math.tointeger(value) or nil
    return netId and netId > 0 and netId or nil
end

---The ped behind a network id, when it is a real ped and not a player.
---@param value any
---@return integer? ped
---@return string|integer reasonOrNetId why not, or the network id as a whole number
local function pedOf(value)
    local netId = toNetId(value)
    if not netId then return nil, 'netId must be a whole number above 0' end

    local entity = NetworkGetEntityFromNetworkId(netId)
    if not entity or entity == 0 or not DoesEntityExist(entity) then return nil, 'no entity has that network id' end
    if GetEntityType(entity) ~= 1 then return nil, 'that entity is not a ped' end
    if IsPedAPlayer(entity) then return nil, 'that ped is a player' end

    return entity, netId
end

---Writes the copy a player's game can read.
---@param record DpsNpcRecord
local function publish(record)
    if not DoesEntityExist(record.entity) then return end

    Entity(record.entity).state:set('dps_npc', {
        owner = record.owner,
        type = record.type,
        gang = record.gang,
        characterId = record.characterId,
        lootable = record.lootable,
        friskable = record.friskable,
        busy = record.busy,
    }, true)
end

---@param netId integer
---@param clearState boolean true to take the copy off the ped as well
local function drop(netId, clearState)
    local record = records[netId]
    if not record then return end

    records[netId] = nil
    netIdOf[record.entity] = nil

    if clearState and DoesEntityExist(record.entity) then
        Entity(record.entity).state:set('dps_npc', nil, true)
    end
end

---The record for a network id, when the ped it was made for is still there. The game hands a
---network id out again once its entity is gone, so an old record must never answer for a new ped.
---@param value any
---@return DpsNpcRecord?
local function live(value)
    local netId = toNetId(value)
    local record = netId and records[netId]
    if not record then return nil end

    if not DoesEntityExist(record.entity) or NetworkGetEntityFromNetworkId(netId) ~= record.entity then
        drop(netId, false)
        return nil
    end

    return record
end

---What the rest of this resource uses. Not exports: these hand out the real record.
DpsNpc.Registry = {
    PedOf = pedOf,
    Live = live,
    Count = function()
        local count = 0
        for netId in pairs(records) do
            if live(netId) then count += 1 end
        end
        return count
    end,
}

---Registers a ped. Registering it again, from the same resource, updates what is known about it.
---@param netId integer the ped's network id
---@param info { type: string, gang: string?, characterId: string?, lootable: boolean?, friskable: boolean?, lootProfile: string? }
---  type         what kind of NPC it is, as a short name, for example 'gang_member'
---  gang         a gang id from shared/gangs.lua, or any name that gang has gone by
---  characterId  a recurring character's id from shared/roster.lua
---  lootable     false to keep its pockets shut. Default true.
---  friskable    false to refuse a frisk. Default true.
---  lootProfile  a pocket category, for example 'business'. Left out, the gang or the model decides.
---@return boolean registered
---@return string? reason why not
exports('Register', function(netId, info)
    local owner = GetInvokingResource()
    if not owner then return false, 'only another resource can register a ped' end

    local ped, id = pedOf(netId)
    if not ped then return false, id end

    local clean, reason = DpsNpc.CleanInfo(info)
    if not clean then return false, reason end

    if clean.lootProfile and not DpsNpc.PocketTables[clean.lootProfile] then
        return false, 'info.lootProfile is not a known pocket category'
    end

    local record = live(id)
    if record and record.owner ~= owner then
        return false, ('that ped is already registered by %s'):format(record.owner)
    end

    records[id] = {
        netId = id,
        entity = ped,
        owner = owner,
        type = clean.type,
        gang = clean.gang,
        characterId = clean.characterId,
        lootable = clean.lootable,
        friskable = clean.friskable,
        lootProfile = clean.lootProfile,
        busy = record and record.busy or nil,
        busyFor = record and record.busyFor or nil,
        at = record and record.at or os.time(),
    }
    netIdOf[ped] = id

    publish(records[id])
    return true
end)

---What is known about a registered ped. A copy: changing it changes nothing.
---@param netId integer
---@return { netId: integer, owner: string, type: string, gang: string?, characterId: string?, lootable: boolean, friskable: boolean, lootProfile: string?, busy: string?, busyFor: string?, at: integer }? record nil when it is not registered
exports('Get', function(netId)
    local record = live(netId)
    if not record then return nil end

    return {
        netId = record.netId,
        owner = record.owner,
        type = record.type,
        gang = record.gang,
        characterId = record.characterId,
        lootable = record.lootable,
        friskable = record.friskable,
        lootProfile = record.lootProfile,
        busy = record.busy,
        busyFor = record.busyFor,
        at = record.at,
    }
end)

---@param netId integer
---@return boolean managed true when a DPS script has registered that ped
exports('IsManaged', function(netId)
    return live(netId) ~= nil
end)

---Holds a ped for the calling resource, so two scripts do not act on it at once. A resource that
---already holds it may call again.
---@param netId integer
---@param by string? what it is held for, as a short name, for example 'frisk'
---@return boolean held
---@return string? reason why not
exports('SetBusy', function(netId, by)
    local holder = GetInvokingResource()
    if not holder then return false, 'only another resource can hold a ped' end

    local record = live(netId)
    if not record then return false, 'that ped is not registered' end

    if record.busy and record.busy ~= holder then
        return false, ('that ped is held by %s'):format(record.busy)
    end

    local busyFor
    if by ~= nil then
        busyFor = DpsNpc.Word(by)
        if not busyFor then return false, 'by must be a short name' end
    end

    record.busy = holder
    record.busyFor = busyFor

    publish(record)
    return true
end)

---Lets a held ped go. Only the resource that holds it, or the one that registered it, may.
---@param netId integer
---@return boolean cleared true also when it was not held
---@return string? reason why not
exports('ClearBusy', function(netId)
    local caller = GetInvokingResource()
    if not caller then return false, 'only another resource can let a ped go' end

    local record = live(netId)
    if not record then return false, 'that ped is not registered' end
    if not record.busy then return true end

    if caller ~= record.busy and caller ~= record.owner then
        return false, ('that ped is held by %s'):format(record.busy)
    end

    record.busy = nil
    record.busyFor = nil

    publish(record)
    return true
end)

---Takes a ped off the registry. Only the resource that registered it may. The ped itself is
---not touched, and its pockets stay as they are: taking it off does not fill them again.
---@param netId integer
---@return boolean removed
---@return string? reason why not
exports('Remove', function(netId)
    local caller = GetInvokingResource()
    if not caller then return false, 'only another resource can remove a ped' end

    local record = live(netId)
    if not record then return false, 'that ped is not registered' end
    if record.owner ~= caller then return false, ('that ped belongs to %s'):format(record.owner) end

    drop(record.netId, true)
    return true
end)

AddEventHandler('entityRemoved', function(entity)
    local netId = netIdOf[entity]
    if netId then drop(netId, false) end
end)

-- A resource that stops takes its peds off the registry and lets go of any it held. When this
-- resource stops, every copy on a ped is taken off, so nothing stale is left for a restart.
AddEventHandler('onResourceStop', function(resource)
    local all = resource == RESOURCE

    for netId, record in pairs(records) do
        if all or record.owner == resource then
            drop(netId, true)
        elseif record.busy == resource then
            record.busy = nil
            record.busyFor = nil
            publish(record)
        end
    end
end)
