-- dps_npc, server side: what a ped has in its pockets.
--
-- One generator for every script that loots, robs or frisks an NPC, so a ped has the same things
-- on it whoever looks. Pockets are made once, the first time anyone asks, and kept until the ped
-- is gone from the game.
--
-- They are kept here, by network id, and not on the registry record or on the ped. So taking a
-- ped off the registry cannot fill its pockets again, and nothing a player's game can write to
-- decides whether they have been emptied.

local INVENTORY <const> = 'ox_inventory'
---The heaviest thing that fits in a pocket, in grams.
local MAX_WEIGHT <const> = 500
---How many different things a ped carries, at least and at most.
local MIN_ITEMS <const>, MAX_ITEMS <const> = 1, 2

---Never in a pocket, whatever the tables in data/pockets.lua say.
local REFUSED <const> = {
    weed_brick = true, coke_bag = true, meth_baggy = true, joint = true, cocaine_baggy = true,
    crack_baggy = true, crackpipe = true,
    armor = true, laptop = true, creditcard = true, markedbills = true, phone = true,
    casino_chips = true, medkit = true, painkillers = true, ifak = true,
    weed = true, weed_packaged = true, cocaine = true, cocaine_cut = true, cocaine_packaged = true,
    meth = true, meth_packaged = true, bankcard = true, phone_black = true,
    money = true, black_money = true,
}

---@class DpsNpcPockets
---@field entity integer the ped these were made for
---@field items { name: string, count: integer }[]
---@field claimed boolean
---@field claimedBy integer? the player they were handed to
---@field claimedAt integer? when, as os.time()

---@type table<integer, DpsNpcPockets>
local pockets = {}
---@type table<integer, integer> entity -> network id
local netIdOf = {}
---@type table<string, boolean> item name -> small enough and known to the inventory
local itemFits = {}

-- Model hash -> category, built once from the game's ped names. The longest matching pattern
-- wins, so the answer never depends on the order of a table.
---@type table<integer, string>
local categoryByModel = {}
do
    local flat = {}
    for category, data in pairs(DpsNpc.PocketTables) do
        for _, pattern in ipairs(data.patterns or {}) do
            flat[#flat + 1] = { pattern = pattern, category = category }
        end
    end

    table.sort(flat, function(a, b)
        if #a.pattern ~= #b.pattern then return #a.pattern > #b.pattern end
        return a.pattern < b.pattern
    end)

    for _, name in ipairs(DpsNpc.PedModelNames) do
        for _, entry in ipairs(flat) do
            if name:find(entry.pattern, 1, true) then
                -- The game gives a model hash signed in one place and unsigned in another.
                categoryByModel[joaat(name) & 0xFFFFFFFF] = entry.category
                break
            end
        end
    end
end

---@param ped integer
---@param netId integer
---@return string category a key of DpsNpc.PocketTables
local function categoryOf(ped, netId)
    local record = DpsNpc.Registry.Live(netId)

    if record then
        if record.lootProfile and DpsNpc.PocketTables[record.lootProfile] then return record.lootProfile end
        if record.gang then return 'gang' end
    end

    return categoryByModel[GetEntityModel(ped) & 0xFFFFFFFF] or 'default'
end

---@param name string
---@return boolean fits true when the item may sit in a pocket
local function fits(name)
    local lower = name:lower()
    if REFUSED[lower] or lower:sub(1, 7) == 'weapon_' or lower:find('ammo', 1, true) then return false end

    if itemFits[name] == nil then
        local ok, item = pcall(function() return exports[INVENTORY]:Items(name) end)
        -- A lookup that failed is asked again next time: the inventory may not be up yet.
        if not ok then return false end
        itemFits[name] = type(item) == 'table' and (tonumber(item.weight) or 0) <= MAX_WEIGHT
    end

    return itemFits[name]
end

---One or two different things from a category, picked by their chances.
---@param category string
---@return { name: string, count: integer }[]
local function generate(category)
    local data = DpsNpc.PocketTables[category] or DpsNpc.PocketTables.default

    -- One chance per item. Where the category lists an item the pocket lint also has, the
    -- category's own chance is the one used.
    local chance, order = {}, {}
    local function add(list)
        for _, entry in ipairs(list) do
            if type(entry.item) == 'string' and (tonumber(entry.chance) or 0) > 0 and fits(entry.item) then
                if not chance[entry.item] then order[#order + 1] = entry.item end
                chance[entry.item] = entry.chance
            end
        end
    end

    if data.junk then add(DpsNpc.PocketJunk) end
    add(data.loot or {})

    local total = 0
    for _, name in ipairs(order) do total += chance[name] end

    local items = {}
    for _ = 1, math.min(#order, math.random(MIN_ITEMS, MAX_ITEMS)) do
        local roll, running = math.random() * total, 0

        for i, name in ipairs(order) do
            running += chance[name]

            if roll <= running or i == #order then
                items[#items + 1] = { name = name, count = 1 }
                total -= chance[name]
                table.remove(order, i)
                break
            end
        end
    end

    return items
end

---@param items { name: string, count: integer }[]
---@return { name: string, count: integer }[] copy
local function copy(items)
    local list = {}
    for i = 1, #items do list[i] = { name = items[i].name, count = items[i].count } end
    return list
end

---@param netId integer
local function forget(netId)
    local entry = pockets[netId]
    if not entry then return end

    pockets[netId] = nil
    netIdOf[entry.entity] = nil
end

---The pockets of a ped, made now if nobody has asked before.
---@param value any a network id
---@return DpsNpcPockets? entry
---@return string|integer reasonOrNetId why not, or the network id
local function pocketsOf(value)
    local ped, netId = DpsNpc.Registry.PedOf(value)
    if not ped then return nil, netId end

    local entry = pockets[netId]

    -- The game hands a network id out again once its entity is gone.
    if entry and entry.entity ~= ped then
        forget(netId)
        entry = nil
    end

    if not entry then
        -- Without the inventory there is no telling which items exist, so nothing is made and
        -- nothing is kept: the next ask tries again.
        if GetResourceState(INVENTORY) ~= 'started' then return nil, 'the inventory is not running' end

        entry = { entity = ped, items = generate(categoryOf(ped, netId)), claimed = false }
        pockets[netId] = entry
        netIdOf[ped] = netId
    end

    return entry, netId
end

---What a ped was carrying when its pockets were made. The same answer every time, also after
---they have been emptied.
---@param netId integer the ped's network id. It does not have to be registered.
---@return { name: string, count: integer }[]? items nil when the ped cannot have pockets
---@return boolean|string claimedOrReason true when they have been emptied, or why there are none
exports('Pockets', function(netId)
    local entry, reason = pocketsOf(netId)
    if not entry then return nil, reason end

    return copy(entry.items), entry.claimed
end)

---What is in a ped's pockets right now, for a frisk. Takes nothing. An empty list once they
---have been emptied.
---@param netId integer
---@return { name: string, count: integer }[]? items nil when the ped may not be frisked
---@return string? reason why not
exports('PeekPockets', function(netId)
    local entry, id = pocketsOf(netId)
    if not entry then return nil, id end

    local record = DpsNpc.Registry.Live(id)
    if record and not record.friskable then return nil, 'that ped may not be frisked' end

    return entry.claimed and {} or copy(entry.items)
end)

---Empties a ped's pockets, once. The first call gets what was in them, and every call after
---that gets nil. The caller hands the items out, and checks first that the player is really
---next to the ped and may take from it: this call believes its caller.
---@param netId integer
---@param src integer the player the items are for
---@return { name: string, count: integer }[]? items nil when they were already emptied, or may not be
---@return string? reason why not
exports('ClaimPockets', function(netId, src)
    local caller = GetInvokingResource()
    if not caller then return nil, 'only another resource can empty pockets' end

    src = type(src) == 'number' and math.tointeger(src) or nil
    if not src or src <= 0 or not GetPlayerName(src) then return nil, 'src is not a player on the server' end

    local entry, id = pocketsOf(netId)
    if not entry then return nil, id end

    local record = DpsNpc.Registry.Live(id)
    if record then
        if not record.lootable then return nil, 'that ped may not be looted' end
        if record.busy and record.busy ~= caller then
            return nil, ('that ped is held by %s'):format(record.busy)
        end
    end

    -- The check and the mark sit together with nothing between them that could wait, so two
    -- calls can never both get the items.
    if entry.claimed then return nil, 'those pockets have been emptied' end
    entry.claimed = true
    entry.claimedBy = src
    entry.claimedAt = os.time()

    return copy(entry.items)
end)

AddEventHandler('entityRemoved', function(entity)
    local netId = netIdOf[entity]
    if netId then forget(netId) end
end)

-- The inventory's item list can change over its restart, so what was learnt about it goes.
AddEventHandler('onResourceStart', function(resource)
    if resource == INVENTORY then itemFits = {} end
end)
