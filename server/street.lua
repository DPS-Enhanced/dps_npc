-- dps_npc, server side: life on the street.
--
-- The server says who is out in a neighbourhood and where; every player's game makes the same people
-- (client/street.lua). Only that list and an alarm are sent, nothing for each person.

local STREETS <const> = { 'little_italy' }
local CHECK <const> = 30000         -- ms between looks at the clock and at who is near
local FRESH <const> = 10            -- after this many looks everybody changes, if nobody is near
local CALM <const> = 90000          -- ms after the last gun was seen before people come back
local PAUSE <const> = 5000          -- ms between two alarms from one player
local WET <const> = { RAIN = true, THUNDER = true, RAIN_HALLOWEEN = true }
local WEATHER <const> = 'night_natural_disasters'
local BUSY <const> = 5             -- tables taken on the terrace from which on it counts as busy
local UNARMED <const> = joaat('WEAPON_UNARMED') & 0xFFFFFFFF

local streets = {}      -- [id] = { data =, time =, looks =, calmAt = }
local lastCall = {}     -- [player] = when their game last raised an alarm

-- The time players see, `/noon` and `/time` included: dps_core keeps the clock.
local function minutesNow() return exports.dps_core:GameMinutes() end
local function hourNow() return minutesNow() % 1440 // 60 end

local function isBetween(hour, from, till)
    return from < till and hour >= from and hour < till or from > till and (hour >= from or hour < till)
end

local function shuffled(list)
    local out = { table.unpack(list) }
    for i = #out, 2, -1 do
        local j = math.random(i)
        out[i], out[j] = out[j], out[i]
    end
    return out
end

---Everybody who is out now. Each: k = kind, m = model, and what that kind needs.
local function cast(data, time, hour)
    local met, list = {}, {}
    for _, model in ipairs(data.crew) do met[model] = true end
    for _, r in ipairs(data.regulars) do met[r.model] = true end

    local function somebody(sex)
        local lists = data[sex]
        local first = math.random(100) <= time.mob and 'mob' or 'mix'
        for _, kind in ipairs({ first, first == 'mob' and 'mix' or 'mob' }) do
            for _, model in ipairs(shuffled(lists[kind])) do
                if not met[model] then
                    met[model] = true
                    return model
                end
            end
        end
    end
    -- somebody for the restaurant: first the ones picked for it
    local function guest(sex)
        for _, model in ipairs(shuffled(data.guests[sex])) do
            if not met[model] then
                met[model] = true
                return model
            end
        end
        return somebody(sex)
    end
    local function anybody() return somebody(math.random(100) <= 55 and 'men' or 'women') or somebody('women') or somebody('men') end
    local function add(entry) if entry.m then list[#list + 1] = entry end end

    for i, r in ipairs(data.regulars) do
        if isBetween(hour, r.from, r.till) then add({ k = r.round and 'round' or 'regular', m = r.model, i = i, r = r.round }) end
    end
    if time.family then
        for i, seat in ipairs(data.family.seats) do add({ k = 'family', m = somebody(seat.sex), i = i }) end
        add({ k = 'parent', m = somebody('women') })
        add({ k = 'toddler', m = data.family.toddler.model })
        add({ k = 'round', m = data.family.boy.model, r = data.family.boy.round })
    end

    local order
    -- never two tables at the same restaurant
    local tables = {}
    for i, pair in ipairs(data.pairs) do tables[i] = { i = i, at = pair.at } end
    local taken = {}
    for _ = 1, time.seats do
        local free = {}
        for _, t in ipairs(tables) do if not t.used and not taken[t.at] then free[#free + 1] = t end end
        if #free == 0 then break end
        local t = free[math.random(#free)]
        t.used, taken[t.at] = true, true
        local couple = math.random(100) <= 65
        add({ k = 'pair', m = somebody('men'), i = t.i, s = 1 })
        add({ k = 'pair', m = somebody(couple and 'women' or 'men'), i = t.i, s = 2 })
    end

    -- the restaurant: couples, friends, and now and then somebody on their own
    order = {}
    for i = 1, #data.restaurant do order[i] = i end
    order = shuffled(order)
    for n = 1, math.min(time.restaurant or 0, #order) do
        -- on a busy day one table has somebody on their own and the others are full
        local alone
        if time.restaurant >= BUSY then alone = n == 1 else alone = math.random(100) <= 20 end
        local couple = math.random(100) <= 65
        add({ k = 'table', m = guest(alone and math.random(2) == 1 and 'women' or 'men'), i = order[n], s = 1, a = alone or nil })
        if not alone then add({ k = 'table', m = guest(couple and 'women' or 'men') or anybody(), i = order[n], s = 2 }) end
    end
    order = {}
    for i = 1, #data.square do order[i] = i end
    order = shuffled(order)
    if time.squareAlone and order[(time.square or 0) + 1] then
        add({ k = 'square', m = somebody(math.random(2) == 1 and 'women' or 'men'), i = order[(time.square or 0) + 1], s = 1, a = true })
    end
    for n = 1, math.min(time.square or 0, #order) do
        local couple = math.random(100) <= 65
        add({ k = 'square', m = somebody('men'), i = order[n], s = 1 })
        add({ k = 'square', m = somebody(couple and 'women' or 'men'), i = order[n], s = 2 })
    end
    if (time.restaurant or 0) >= BUSY then
        add({ k = 'waiting', m = somebody('men'), s = 1 })
        add({ k = 'waiting', m = somebody('women'), s = 2 })
    end

    order = {}
    for i = 1, #data.benches do order[i] = i end
    order = shuffled(order)
    for n = 1, math.min(time.benches, #order) do add({ k = 'bench', m = anybody(), i = order[n] }) end

    local first, rest = {}, {}
    for i, group in ipairs(data.groups) do
        if not (group.night == false and time.line > 0) then
            local where = group.club and time.club and first or rest
            where[#where + 1] = i
        end
    end
    local groups = shuffled(first)
    for _, i in ipairs(shuffled(rest)) do groups[#groups + 1] = i end
    for n = 1, math.min(time.groups, #groups) do
        for side = 1, #data.groups[groups[n]] do
            add({ k = 'group', m = side == 1 and somebody('men') or anybody(), i = groups[n], s = side })
        end
    end

    local women, spots = shuffled(data.curb.women), {}
    for i = 1, #data.curb.spots do spots[i] = i end
    spots = shuffled(spots)
    for n = 1, math.min(time.curb or 0, #women, #spots) do add({ k = 'curb', m = women[n], i = spots[n] }) end

    for i = 1, math.min(time.line, #data.line) do add({ k = 'line', m = i % 2 == 1 and somebody('women') or somebody('men'), i = i }) end

    -- three places each, not far apart, nobody else's
    local open = {}
    for i, place in ipairs(data.places) do if not place.name then open[#open + 1] = i end end
    open = shuffled(open)
    for _ = 1, math.min(time.walkers, #open // 3) do
        local own = { table.remove(open) }
        local from = data.places[own[1]].at
        table.sort(open, function(a, b) return #(data.places[a].at.xy - from.xy) < #(data.places[b].at.xy - from.xy) end)
        for _ = 1, 2 do own[#own + 1] = table.remove(open, math.random(math.min(4, #open))) end
        open = shuffled(open)
        add({ k = 'walker', m = anybody(), p = own })
    end
    return list
end

local function timeOf(data, hour)
    for _, t in ipairs(data.times) do
        if isBetween(hour, t.from, t.till) then return t end
    end
    return data.times[#data.times]
end

local function someoneNear(data)
    for _, src in ipairs(GetPlayers()) do
        local ped = GetPlayerPed(src)
        if ped and ped ~= 0 and #(GetEntityCoords(ped) - data.centre) < data.reach then return true end
    end
    return false
end

local function look(id, street)
    local data, hour = street.data, hourNow()
    local time = timeOf(data, hour)
    street.looks = street.looks + 1
    -- a regular who comes or goes at an hour of their own counts as a change as well
    local mark = time.name
    for i, r in ipairs(data.regulars) do if isBetween(hour, r.from, r.till) then mark = mark .. i end end
    local fresh = street.looks >= FRESH and not someoneNear(data)
    if street.mark == mark and not fresh then return end
    local sameTime = street.time == time.name and not fresh
    if fresh then street.looks = 0 end
    street.mark, street.time = mark, time.name

    local people
    if sameTime then
        -- the others stay; only the regulars change
        people = {}
        for _, p in ipairs(street.people) do
            if not (p.k == 'regular' or p.k == 'round' and p.i) then people[#people + 1] = p end
        end
        for i, r in ipairs(data.regulars) do
            if isBetween(hour, r.from, r.till) then
                people[#people + 1] = { k = r.round and 'round' or 'regular', m = r.model, i = i, r = r.round }
            end
        end
    else
        people = cast(data, time, hour)
        street.seed = math.random(1, 0x3FFFFFFF)
    end
    street.people = people
    -- the regulars put on something else every day; the day turns at four in the morning
    local day = (minutesNow() - 4 * 60) // 1440
    GlobalState['street:' .. id] = { seed = street.seed, time = time.name, day = day, people = StreetList.Pack(data, people) }
    lib.print.info(('street %s: %s, %d people out'):format(id, time.name, #people))
end

-- A game says its own player has a gun out. The place and the gun are checked here; all it can do is
-- make people run.
RegisterNetEvent('dps_npc:streetAlarm', function(id)
    local src = source
    local street = type(id) == 'string' and streets[id]
    if not street then return end
    local now = GetGameTimer()
    if lastCall[src] and now - lastCall[src] < PAUSE then return end
    lastCall[src] = now
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return end
    local at = GetEntityCoords(ped)
    if #(at - street.data.centre) > 160.0 or GetSelectedPedWeapon(ped) & 0xFFFFFFFF == UNARMED then return end
    street.calmAt = now + CALM
    GlobalState['streetAlarm:' .. id] = { x = at.x, y = at.y }
end)

AddEventHandler('playerDropped', function() lastCall[source] = nil end)

-- Does it rain? One answer for every player. After rain it drips on for a while (CLEARING): still wet then.
local weather
local function lookUp()
    local now
    if GetResourceState(WEATHER) == 'started' then
        local ok, said = pcall(function() return exports[WEATHER]:GetCurrentWeather() end)
        if ok and type(said) == 'string' then
            now = said:upper()
        elseif weather ~= false then
            weather = false
            lib.print.warn(('street: %s did not say what the weather is: %s'):format(WEATHER, ok and json.encode(said) or said))
        end
    end
    if not now or now == weather then return end
    local first = weather == nil
    weather = now
    local rain = WET[now] or now == 'CLEARING' and GlobalState.streetRain or false
    if first or rain ~= GlobalState.streetRain then
        GlobalState.streetRain = rain
        lib.print.info(('street: %s, %s'):format(now, rain and 'people look for a roof' or 'dry'))
    end
end

CreateThread(function()
    GlobalState.streetRain = false
    for _, id in ipairs(STREETS) do
        streets[id] = { data = lib.load('data.streets.' .. id), looks = 0 }
        GlobalState['streetAlarm:' .. id] = nil
    end
    local wait, hour = 0, nil
    while true do
        lookUp()
        -- a new hour, or somebody set another time
        local now = hourNow()
        if now ~= hour then hour, wait = now, 0 end
        for id, street in pairs(streets) do
            if street.calmAt and GetGameTimer() > street.calmAt then
                street.calmAt = nil
                GlobalState['streetAlarm:' .. id] = nil
            end
            if wait <= 0 then look(id, street) end
        end
        wait = wait <= 0 and CHECK or wait
        Wait(2000)
        wait = wait - 2000
    end
end)
