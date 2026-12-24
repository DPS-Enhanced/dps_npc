-- dps_npc, both sides: the checks every part of the resource uses.

DpsNpc = DpsNpc or {}

---A position as a vector3, from a vector or a plain table.
---@param value any
---@return vector3? coords nil when it is not a usable position
function DpsNpc.Coords(value)
    local ok, x, y, z = pcall(function() return value.x, value.y, value.z end)
    if not ok then return nil end

    x, y, z = tonumber(x), tonumber(y), tonumber(z) or 0.0
    if not x or not y then return nil end

    for _, number in ipairs({ x, y, z }) do
        if number ~= number or math.abs(number) == math.huge then return nil end
    end

    return vector3(x + 0.0, y + 0.0, z + 0.0)
end

---A short name: a letter first, then letters, digits and underscores, 32 characters at most.
---@param value any
---@return string? word nil when it is not one
function DpsNpc.Word(value)
    if type(value) ~= 'string' or #value > 32 or not value:match('^%a[%w_]*$') then return nil end
    return value
end

---Checks what a script says about a ped it registers, and fills in what was left out.
---@param info any
---@return { type: string, gang: string?, characterId: string?, lootable: boolean, friskable: boolean, lootProfile: string? }? clean
---@return string? reason why it was refused
function DpsNpc.CleanInfo(info)
    if type(info) ~= 'table' then return nil, 'info must be a table' end

    local kind = DpsNpc.Word(info.type)
    if not kind then return nil, 'info.type must be a short name, such as gang_member' end

    local gang
    if info.gang ~= nil then
        gang = DpsNpc.GangId(info.gang)
        if not gang then return nil, 'info.gang is not a known gang' end
    end

    local characterId
    if info.characterId ~= nil then
        local character = type(info.characterId) == 'string' and DpsNpc.Roster.GetById(info.characterId)
        if not character then return nil, 'info.characterId is not a known character' end

        characterId = character.id
        -- A recurring character who belongs to a gang keeps it, unless the caller named one.
        gang = gang or character.gang
    end

    if info.lootable ~= nil and type(info.lootable) ~= 'boolean' then return nil, 'info.lootable must be true or false' end
    if info.friskable ~= nil and type(info.friskable) ~= 'boolean' then return nil, 'info.friskable must be true or false' end

    local lootProfile
    if info.lootProfile ~= nil then
        lootProfile = DpsNpc.Word(info.lootProfile)
        if not lootProfile then return nil, 'info.lootProfile must be a short name' end
    end

    return {
        type = kind,
        gang = gang,
        characterId = characterId,
        lootable = info.lootable ~= false,
        friskable = info.friskable ~= false,
        lootProfile = lootProfile,
    }
end
