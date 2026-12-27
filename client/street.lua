-- dps_npc, on a player's game: life on the street.
--
-- The server says who is out (server/street.lua). Every game makes the same people from that list, a
-- few at a time and only near the player. What they do is rolled from the seed and the server's
-- clock, so everybody sees the same person at the same table or on the same corner.

local STREETS <const> = { 'little_italy' }
local IN <const>, OUT <const> = 62.0, 78.0      -- metres from you: made inside the first, taken away beyond the second
local ROUND <const> = 600000                    -- ms in one round of a walker
local PACE <const>, RUN <const> = 1.25, 2.6     -- metres a second, to plan with
local POP <const> = 22.0                        -- metres: nobody appears or goes this close in plain sight
local PATIENCE <const> = 20000                  -- ms after which it happens anyway, softly
local SCARED <const> = 60.0                     -- metres from a gun
local SIT_BACK <const> = 0.09                   -- metres the animation sits further forward than the seat
local WORLD <const>, THINGS <const> = 1, 16

-- People who live on the street do not live on this one.
local ROUGH <const> = { 'a_f_m_tramp_01', 'a_f_m_trampbeac_01', 'a_m_m_tramp_01', 'a_m_m_trampbeac_01', 'a_m_o_tramp_01',
    'a_f_m_skidrow_01', 'a_m_m_skidrow_01', 'a_m_y_methhead_01', 'a_f_y_rurmeth_01', 'a_m_m_rurmeth_01' }

-- ============================================
-- Small tools
-- ============================================
local function probe(ax, ay, az, bx, by, bz, what)
    local ray = StartExpensiveSynchronousShapeTestLosProbe(ax, ay, az, bx, by, bz, what or WORLD, 0, 7)
    local _, hit, at = GetShapeTestResult(ray)
    return hit == true or hit == 1, at
end

-- The ground at a measured place. nil while the game only has the rough ground there.
local function floorAt(x, y, known)
    local hit, at = probe(x, y, known + 0.9, x, y, known - 0.9)
    return hit and math.abs(at.z - known) < 0.3 and at.z or nil
end

-- The floor of a truck or a stand. nil until it has loaded.
local function floorInside(x, y, known)
    local hit, at = probe(x, y, known + 0.5, x, y, known - 0.5, WORLD + THINGS)
    return hit and math.abs(at.z - known) < 0.12 and at.z or nil
end

-- Face, hair, clothes and colours differ. `face` and `clothes` are dice of their own, so a regular keeps
-- the face in other clothes. Without `clothes` the cut stays the one in the photo: the kids.
local CLOTHES <const> = { [3] = true, [4] = true, [6] = true, [11] = true }
local function dress(ped, face, clothes)
    for part = 0, 11 do
        local kinds = GetNumberOfPedDrawableVariations(ped, part)
        if kinds > 0 then
            local head = part == 0 or part == 2
            local roll = not head and clothes or face
            local kind = (head or clothes and CLOTHES[part]) and roll(0, kinds - 1) or 0
            local colours = GetNumberOfPedTextureVariations(ped, part, kind)
            local colour = colours > 0 and roll(0, colours - 1) or 0
            if colours > 0 and IsPedComponentVariationValid(ped, part, kind, colour) then
                SetPedComponentVariation(ped, part, kind, colour, 0)
            else
                SetPedComponentVariation(ped, part, 0, 0, 0)
            end
        end
    end
    ClearAllPedProps(ped)
end

local function show(ped)
    SetEntityAlpha(ped, 0, false)
    SetEntityVisible(ped, true, false)
    CreateThread(function()
        for alpha = 51, 204, 51 do
            Wait(60)
            if not DoesEntityExist(ped) then return end
            SetEntityAlpha(ped, alpha, false)
        end
        Wait(60)
        if DoesEntityExist(ped) then ResetEntityAlpha(ped) end
    end)
end

local function remove(p)
    if p.ped then
        Life.Rest(p.ped)
        if DoesEntityExist(p.ped) then DeleteEntity(p.ped) end
    end
    p.ped, p.shown, p.running, p.wants = nil, false, nil, nil
end

-- The seat, felt from its front edge back to the backrest: how far ahead of the middle the hips go,
-- and its height. nil when nothing there can be felt.
local function feelSeat(x, y, floor, ahead)
    local front, back, z
    for step = 0, 22 do
        local d = 0.7 - step * 0.05
        local px, py = x + ahead.x * d, y + ahead.y * d
        local hit, at = probe(px, py, floor + 1.6, px, py, floor + 0.15, WORLD + THINGS)
        local up = hit and at.z - floor or 0.0
        if up > 0.3 and up < 0.62 then
            front, back, z = front or d, d, at.z
        elseif front then
            break
        end
    end
    if front then return math.max(back + 0.2, front - 0.45), z end
end

-- ============================================
-- The ways: the shortest walk between two points
-- ============================================
local function joinWays(ways)
    ways.next = {}
    for i = 1, #ways.points do ways.next[i] = {} end
    for _, link in ipairs(ways.links) do
        local a, b = link[1], link[2]
        local p, q = ways.points[a], ways.points[b]
        local long = #(vec2(p[1], p[2]) - vec2(q[1], q[2]))
        ways.next[a][#ways.next[a] + 1] = { b, long }
        ways.next[b][#ways.next[b] + 1] = { a, long }
    end
    ways.known = {}
    -- which points can be reached from each other: a terrace of its own is another part
    ways.part = {}
    for i = 1, #ways.points do
        local queue = not ways.part[i] and { i } or {}
        if queue[1] then ways.part[i] = i end
        while #queue > 0 do
            for _, n in ipairs(ways.next[table.remove(queue)]) do
                if not ways.part[n[1]] then
                    ways.part[n[1]] = i
                    queue[#queue + 1] = n[1]
                end
            end
        end
    end
end

local function wayBetween(ways, from, to)
    local key = from * 10000 + to
    if ways.known[key] then return ways.known[key] end
    local best, came, heap = { [from] = 0.0 }, {}, { { 0.0, from } }
    while #heap > 0 do
        local top, last = heap[1], table.remove(heap)
        if #heap > 0 then
            local i = 1
            while true do
                local kid = i * 2
                if kid > #heap then break end
                if heap[kid + 1] and heap[kid + 1][1] < heap[kid][1] then kid = kid + 1 end
                if heap[kid][1] >= last[1] then break end
                heap[i], i = heap[kid], kid
            end
            heap[i] = last
        end
        local at = top[2]
        if at == to then break end
        if top[1] <= best[at] then
            for _, n in ipairs(ways.next[at]) do
                local long = top[1] + n[2]
                if long < (best[n[1]] or math.huge) then
                    best[n[1]], came[n[1]] = long, at
                    local i = #heap + 1
                    while i > 1 and heap[i // 2][1] > long do heap[i], i = heap[i // 2], i // 2 end
                    heap[i] = { long, n[1] }
                end
            end
        end
    end
    local way, at = {}, to
    while at do
        local p = ways.points[at]
        table.insert(way, 1, vec3(p[1], p[2], p[3]))
        at = came[at]
    end
    ways.known[key] = way
    return way
end

-- ============================================
-- Rounds: where a walker is at any moment
-- ============================================
local function planRound(street, w, round)
    local roll, list, t = Life.Dice(w.seed, round), {}, 0
    local at, home = w.stops[1], w.stops[1]
    local function walk(from, to)
        local points = {}
        if w.hub then
            -- along the hub's lane, and in or out of it at the hub
            local hub, across = w.hub, w.lane == 'x' and 'x' or 'y'
            if math.abs(from.at[across] - hub[across]) > 0.3 or math.abs(to.at[across] - hub[across]) > 0.3 then points[1] = hub end
        else
            for i, p in ipairs(wayBetween(street.ways, from.point, to.point)) do points[i] = p end
        end
        points[#points + 1] = to.at.xyz
        local long, last = 0.0, from.at.xy
        for _, p in ipairs(points) do long, last = long + #(p.xy - last), p.xy end
        return points, math.floor(long / (w.run and RUN or PACE) * 1000) + 1500
    end
    local function go(to, points, ms)
        list[#list + 1] = { from = t, till = t + ms, points = points, start = at.at, place = to, role = to.role or w.role }
        t, at = t + ms, to
    end
    local function stay(ms)
        list[#list + 1] = { from = t, till = t + ms, place = at, role = at.role or w.role }
        t = t + ms
    end
    stay(roll(w.ms[1], w.ms[2]))
    local missed = 0
    while missed < 16 do
        local n = roll(#w.stops - 1)
        local to = w.stops[n]
        if to == at then to = w.stops[#w.stops] end
        local points, ms = walk(at, to)
        local _, back = walk(to, home)
        local long = roll(w.ms[1], w.ms[2])
        if t + ms + long + back + 2000 > ROUND then
            missed = missed + 1     -- too far for the time left: perhaps another place is not
        else
            go(to, points, ms)
            stay(long)
        end
    end
    if at ~= home then go(home, walk(at, home)) end
    list[#list + 1] = { from = t, till = ROUND, place = home, role = home.role or w.role }
    return list
end

local function partAt(street, w, clock)
    local t = clock + w.offset
    local round, into = t // ROUND, t % ROUND
    if w.round ~= round then w.round, w.list = round, planRound(street, w, round) end
    for _, part in ipairs(w.list) do
        if into < part.till then return part, into - part.from end
    end
    return w.list[#w.list], 0
end

-- Where on a walk somebody is after so many ms, and the next point to go to.
local function along(part, into)
    local long, last = 0.0, part.start.xyz
    for _, p in ipairs(part.points) do long, last = long + #(p.xy - last.xy), p end
    local left = into / (part.till - part.from) * long
    last = part.start.xyz
    for n, p in ipairs(part.points) do
        local leg = #(p.xy - last.xy)
        if left <= leg then return last + (p - last) * (leg > 0.0 and left / leg or 0.0), n end
        left, last = left - leg, p
    end
    return last, #part.points
end

-- ============================================
-- Who is out: the server's list made ready
-- ============================================
local ROLES <const> = { 'waiting', 'waiting', 'commuter', 'coffee' }

local function personOf(street, entry, seed, day)
    local data, hash = street.data, joaat(entry.m) & 0xFFFFFFFF
    local regular = entry.k == 'regular' or entry.k == 'round' or entry.k == 'toddler'
    local p = { kind = entry.k, model = entry.m, seed = (regular and hash or hash ~ seed) & 0x7FFFFFFF }
    local kid = entry.k == 'toddler' or entry.r == 'boy'
    if not kid then p.clothes = regular and (hash ~ (day or 0) * 7919) & 0x7FFFFFFF or p.seed end
    local function place(at, sits, talk, side)
        p.at, p.sits = at, sits
        if talk then p.role, p.talk, p.side = sits and 'diner' or 'talker', talk, side
        else p.role = sits and 'seated' or p.role or 'waiting' end
        p.spot = ('%.1f %.1f'):format(at.x, at.y)
    end
    if entry.k == 'regular' then
        local r = data.regulars[entry.i]
        p.role, p.inside = r.role, r.inside
        if r.uniform then p.clothes = nil end
        place(r.seat or r.bench or r.stand, not r.stand, r.talk, r.side)
    elseif entry.k == 'family' then
        local s = data.family.seats[entry.i]
        place(s.at, true, s.talk, s.side)
    elseif entry.k == 'parent' then
        place(data.family.parent)
    elseif entry.k == 'toddler' then
        p.role = 'kid'
        place(data.family.toddler.at)
    elseif entry.k == 'pair' then
        place(data.pairs[entry.i][entry.s], true, (seed + 101 * entry.i) & 0x7FFFFFFF, entry.s)
    elseif entry.k == 'table' then
        place(data.restaurant[entry.i][entry.s], true, not entry.a and (seed + 307 * entry.i) & 0x7FFFFFFF or nil, entry.s)
    elseif entry.k == 'square' then
        place(data.square[entry.i][entry.s], true, (seed + 503 * entry.i) & 0x7FFFFFFF, entry.s)
    elseif entry.k == 'waiting' then
        place(data.restaurant.waiting[entry.s], false, (seed + 401) & 0x7FFFFFFF, entry.s)
    elseif entry.k == 'bench' then
        place(data.benches[entry.i], true)
    elseif entry.k == 'group' then
        place(data.groups[entry.i][entry.s], false, (seed + 211 * entry.i) & 0x7FFFFFFF, entry.s)
    elseif entry.k == 'curb' then
        p.role = 'hustler'
        place(data.curb.spots[entry.i])
    elseif entry.k == 'line' then
        place(data.line[entry.i])
    elseif entry.k == 'walker' then
        p.stops, p.ms = {}, { 15000, 50000 }
        for i, n in ipairs(entry.p) do p.stops[i] = data.places[n] end
        p.role = entry.m:find('tourist') and 'tourist' or ROLES[Life.Dice(p.seed, 21)(#ROLES)]
    elseif entry.k == 'round' then
        local r = data.rounds[entry.r]
        p.hub, p.lane, p.ms, p.run, p.role, p.stops = r.hub, r.lane, r.ms, r.run, r.role, r.places
        if r.walk then
            p.stops = {}
            for _, name in ipairs(r.walk) do
                for _, one in ipairs(data.places) do if one.name == name then p.stops[#p.stops + 1] = one end end
            end
        end
    end
    p.offset = p.stops and Life.Dice(p.seed, 11)(0, ROUND - 1) or 0
    p.key = ('%s %s %s %d %d'):format(p.kind, p.model, p.spot or '', p.seed, p.clothes or 0)
    return p
end

-- ============================================
-- One person
-- ============================================
local function make(street, p, clock)
    local at, leg, part = p.at, 1, nil
    local heading, x, y, known
    if p.stops then
        local into
        part, into = partAt(street, p, clock)
        at = part.place.at
        x, y, known, heading = at.x, at.y, at.z, at.w
        if part.points then
            local spot
            spot, leg = along(part, into)
            local to = part.points[leg] - spot
            x, y, known, heading = spot.x, spot.y, spot.z, GetHeadingFromVector_2d(to.x, to.y)
        end
    else
        x, y, known, heading = at.x, at.y, at.z, at.w
    end
    local floor = p.inside and floorInside(x, y, known) or not p.inside and floorAt(x, y, known)
    if not floor then return end
    local z = floor + 1.0
    if p.sits then
        local h = math.rad(heading)
        local ahead = vec2(-math.sin(h), math.cos(h))
        local out, seat = feelSeat(x, y, floor, ahead)
        -- chairs load after the walls: wait for them, unless you are right there
        if not out and #(GetEntityCoords(PlayerPedId()) - at.xyz) > 15.0 then return end
        out, seat = out or 0.05, seat or floor + 0.45
        x, y, z = x + ahead.x * (out - SIT_BACK), y + ahead.y * (out - SIT_BACK), seat
    end
    local hash = lib.requestModel(p.model, 3000)
    if not hash then return end
    local ped = CreatePed(4, hash, x, y, p.sits and z or floor, heading, false, false)
    SetModelAsNoLongerNeeded(hash)
    if not DoesEntityExist(ped) then return end
    SetEntityVisible(ped, false, false)     -- until they sit or stand as they should
    dress(ped, Life.Dice(p.seed, 7), p.clothes and Life.Dice(p.clothes, 8))
    RemoveAllPedWeapons(ped, true)
    SetPedRelationshipGroupHash(ped, IsPedMale(ped) and `CIVMALE` or `CIVFEMALE`)
    SetEntityInvincible(ped, true)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetPedDropsWeaponsWhenDead(ped, false)
    if p.sits then
        SetEntityCollision(ped, false, false)
        FreezeEntityPosition(ped, true)     -- held on the seat; the body itself moves
    end
    SetEntityCoordsNoOffset(ped, x, y, z, false, false, false)
    SetEntityHeading(ped, heading)
    p.ped, p.floor, p.made, p.shown = ped, floor, GetGameTimer(), false
    p.part, p.leg, p.told, p.turned = part, leg, nil, nil
    p.there = not (part and part.points)
    p.points = part and part.points
    if not p.stops then Life.Live(ped, { role = p.role, seed = p.talk or p.seed, side = p.side }) end
end

-- Keeps a walker on their round.
local function walkOn(street, p, clock)
    local ped, now = p.ped, GetGameTimer()
    local at = GetEntityCoords(ped)
    local part, into = partAt(street, p, clock)
    if part ~= p.part then
        p.part = part
        if part.points then
            p.points, p.leg, p.told, p.turned, p.there = part.points, 1, nil, nil, false
            Life.Rest(ped, true)
            ClearPedTasks(ped)
        end
    end
    local goal = part.place.at
    if not p.there then
        local points = p.points or { goal.xyz }
        while p.leg < #points and #(at.xy - points[p.leg].xy) < 0.7 do p.leg, p.told = p.leg + 1, nil end
        local last = p.leg >= #points
        if last and #(at.xy - goal.xy) < 0.35 then
            p.there, p.told = true, nil
        elseif not p.told or now - p.told > 6000 then
            p.told = now
            local to = points[math.min(p.leg, #points)]
            TaskGoStraightToCoord(ped, to.x, to.y, to.z + 1.0, p.run and 2.0 or 1.0, 20000, last and goal.w or 40000.0, 0.1)
        end
        -- held up for long: put right when nobody can see it
        if not part.points and into > 15000 and not IsEntityOnScreen(ped) then
            local floor = floorAt(goal.x, goal.y, goal.z)
            if floor then
                SetEntityCoordsNoOffset(ped, goal.x, goal.y, floor + 1.0, false, false, false)
                p.there, p.told = true, nil
            end
        end
        return
    end
    if p.told == 'done' then return end
    if not p.turned then
        p.turned = now
        ClearPedTasks(ped)
        TaskAchieveHeading(ped, goal.w, 1200)
    elseif now - p.turned > 1200 then
        p.told = 'done'
        Life.Live(ped, { role = part.role, seed = p.seed })
    end
end

-- Away from a gun: up from the seat if need be, and along the ways to somewhere far from it.
local function runFrom(street, p, alarm)
    local ped, ways = p.ped, street.ways
    local at = GetEntityCoords(ped)
    Life.Rest(ped)
    if p.sits then
        for _, thing in ipairs(GetGamePool('CObject')) do
            if #(GetEntityCoords(thing) - at) < 3.0 then SetEntityNoCollisionEntity(ped, thing, false) end
        end
        ClearPedTasksImmediately(ped)
        SetEntityCoordsNoOffset(ped, at.x, at.y, p.floor + 1.0, false, false, false)
        FreezeEntityPosition(ped, false)
        SetEntityCollision(ped, true, true)
    else
        ClearPedTasks(ped)
    end
    local from, near = 1, math.huge
    for i, q in ipairs(ways.points) do
        local far = #(vec3(q[1], q[2], q[3] + 1.0) - at)
        if far < near then from, near = i, far end
    end
    -- of a few places, the one that gets furthest from the gun; not the same one for everybody
    local roll, to, best, same = Life.Dice(p.seed, 31), from, -1.0, {}
    for i, part in ipairs(ways.part) do if part == ways.part[from] then same[#same + 1] = i end end
    for _ = 1, 6 do
        local n = same[roll(#same)]
        local far = #(vec2(ways.points[n][1], ways.points[n][2]) - alarm)
        if far > best then to, best = n, far end
    end
    p.running = { points = wayBetween(ways, from, to), leg = 1, since = GetGameTimer() }
end

local function keepRunning(p)
    local r, ped, now = p.running, p.ped, GetGameTimer()
    local at = GetEntityCoords(ped)
    while r.leg < #r.points and #(at.xy - r.points[r.leg].xy) < 1.2 do r.leg, r.told = r.leg + 1, nil end
    if not r.told or now - r.told > 4000 then
        r.told = now
        local to = r.points[r.leg]
        TaskGoStraightToCoord(ped, to.x, to.y, to.z + 1.0, 3.0, 10000, 40000.0, 0.1)
    end
end

-- May this person come or go without being seen to? After a while it happens anyway, softly.
local function unseen(p, me, spot, ped)
    local seen = #(me - spot) < POP
    if seen and ped then seen = IsEntityOnScreen(ped)
    elseif seen then seen = IsSphereVisible(spot.x, spot.y, spot.z + 1.0, 1.0) end
    if not seen then return true end
    p.wants = p.wants or GetGameTimer()
    return GetGameTimer() - p.wants > PATIENCE
end

local function lookAt(p, me)
    if p.looked and GetGameTimer() - p.looked < 2000 then return end
    p.looked = GetGameTimer()
    local at = GetEntityCoords(p.ped)
    if #(at - me) > 40.0 then return end
    for _, player in ipairs(GetActivePlayers()) do
        local other = GetPlayerPed(player)
        if other ~= 0 and #(GetEntityCoords(other) - at) < 4.0 then
            TaskLookAtEntity(p.ped, other, 2000, 2048, 3)
            return
        end
    end
end

-- Returns true when somebody was made: one at a time, so it never costs a frame.
local function tend(street, p, me, clock, alarm, taken)
    if not p.ped then
        if p.leaving or p.spot and taken[p.spot] then return false end
        local spot = p.at and p.at.xyz
        if not spot then
            local part, into = partAt(street, p, clock)
            spot = part.points and along(part, into) or part.place.at.xyz
        end
        if #(me - spot) > IN or alarm and #(spot.xy - alarm) < SCARED + 10.0 then return false end
        if not street.fresh and not unseen(p, me, spot) then return false end
        make(street, p, clock)
        return p.ped ~= nil
    end
    local ped = p.ped
    if not DoesEntityExist(ped) then
        remove(p)
        return false
    end
    local at = GetEntityCoords(ped)
    local far = #(me - at)
    if far > OUT then
        remove(p)
    elseif not p.shown then
        if p.sits then
            p.shown = Life.IsLiving(ped)
        else
            local low = at.z - p.floor
            if low > 0.85 and low < 1.2 and not IsEntityInAir(ped) then
                if p.stops then walkOn(street, p, clock) end
                p.shown = not p.there or Life.IsLiving(ped)
            end
        end
        if p.shown then
            p.wants = nil
            if not p.sits then SetBlockingOfNonTemporaryEvents(ped, false) end
            show(ped)
        elseif GetGameTimer() - p.made > 8000 then
            lib.print.info(('street: %s (%s) did not stand or sit at %.1f, %.1f, %.2f m above the floor'):format(p.model, p.kind, at.x, at.y, at.z - p.floor))
            remove(p)
        end
    elseif p.running then
        keepRunning(p)
        if not IsEntityOnScreen(ped) or far > 50.0 or GetGameTimer() - p.running.since > 30000 then remove(p) end
    elseif alarm and #(at.xy - alarm) < SCARED then
        runFrom(street, p, alarm)
    elseif p.leaving then
        if unseen(p, me, at, ped) then remove(p) end
    elseif IsPedFleeing(ped) then
        Life.Rest(ped)
        if not IsEntityOnScreen(ped) or far > 50.0 then remove(p) end
    else
        if p.stops then
            walkOn(street, p, clock)
        elseif not p.sits and #(at.xy - p.at.xy) > 0.8 and not IsPedRagdoll(ped) then
            -- pushed off their place: walk back
            if not p.told or GetGameTimer() - p.told > 6000 then
                p.told = GetGameTimer()
                Life.Rest(ped, true)
                TaskGoStraightToCoord(ped, p.at.x, p.at.y, p.at.z + 1.0, 1.0, 6000, p.at.w, 0.2)
            end
        elseif p.told and not p.sits then
            p.told = nil
            ClearPedTasks(ped)
            SetEntityHeading(ped, p.at.w)
            Life.Live(ped, { role = p.role, seed = p.talk or p.seed, side = p.side })
        end
        lookAt(p, me)
    end
    return false
end

-- ============================================
-- The street
-- ============================================
local function readList(street, state)
    if street.state == state.seed .. state.time .. (state.day or 0) and street.count == json.encode(state.people) then return end
    street.state, street.count = state.seed .. state.time .. (state.day or 0), json.encode(state.people)
    local new, keep = {}, {}
    for _, entry in ipairs(state.people) do
        local p = personOf(street, entry, state.seed, state.day)
        new[p.key] = p
    end
    for _, p in ipairs(street.people) do
        if new[p.key] and not p.leaving then
            keep[#keep + 1], new[p.key] = p, nil
        elseif p.ped then
            p.leaving = true
            keep[#keep + 1] = p
        end
    end
    for _, p in pairs(new) do keep[#keep + 1] = p end
    street.people = keep
    street.models = {}
    for _, p in ipairs(keep) do street.models[joaat(p.model)] = true end
    for _, model in ipairs(ROUGH) do street.models[joaat(model)] = true end
end

-- The game's own people who look like one of ours go when nobody looks.
local function sendDoublesAway(street, me)
    for _, ped in ipairs(GetGamePool('CPed')) do
        if street.models[GetEntityModel(ped)] and not IsPedAPlayer(ped) then
            local kind, at = GetEntityPopulationType(ped), GetEntityCoords(ped)
            if kind >= 2 and kind <= 5 and #(at - street.data.centre) < 130.0 and (not IsEntityOnScreen(ped) or #(at - me) > 60.0)
                and (not NetworkGetEntityIsNetworked(ped) or NetworkHasControlOfEntity(ped)) then
                SetEntityAsMissionEntity(ped, true, true)
                DeleteEntity(ped)
            end
        end
    end
end

local open = {}

local function runStreet(id, street)
    street.people, street.state, street.fresh = {}, nil, true
    local since, tick, called = GetGameTimer(), 0, 0
    while #(GetEntityCoords(PlayerPedId()) - street.data.centre) < street.data.reach do
        local ped = PlayerPedId()
        local me, clock = GetEntityCoords(ped), GetNetworkTimeAccurate()
        local state, alarm = GlobalState['street:' .. id], GlobalState['streetAlarm:' .. id]
        if state and tick % 7 == 0 then readList(street, state) end
        alarm = alarm and vec2(alarm.x, alarm.y)
        if #(me - street.data.centre) < 130.0 and IsPedArmed(ped, 4) and GetGameTimer() - called > 6000 then
            called = GetGameTimer()
            TriggerServerEvent('dps_npc:streetAlarm', id)
        end
        local taken = {}
        for _, p in ipairs(street.people) do if p.ped and p.spot then taken[p.spot] = true end end
        local made = 0
        for i = #street.people, 1, -1 do
            local p = street.people[i]
            if p.ped or made < 2 then
                if tend(street, p, me, clock, alarm, taken) then made = made + 1 end
            end
            if p.leaving and not p.ped then table.remove(street.people, i) end
        end
        if tick % 10 == 0 and street.models then sendDoublesAway(street, me) end
        -- somebody who starts right here sees everybody come in at once, not one by one
        if street.fresh and GetGameTimer() - since > 15000 then street.fresh = false end
        tick = tick + 1
        Wait(300)
    end
    for _, p in ipairs(street.people) do remove(p) end
    street.people = {}
end

CreateThread(function()
    for _, id in ipairs(STREETS) do
        local data = lib.load('data.streets.' .. id)
        local ways = lib.load('data.streets.' .. data.ways)
        joinWays(ways)
        open[id] = { data = data, ways = ways, people = {} }
    end
    while true do
        local me = GetEntityCoords(PlayerPedId())
        for id, street in pairs(open) do
            if not street.busy and #(me - street.data.centre) < street.data.reach - 20.0 then
                street.busy = true
                CreateThread(function()
                    runStreet(id, street)
                    street.busy = false
                end)
            end
        end
        Wait(2000)
    end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    for _, street in pairs(open) do
        for _, p in ipairs(street.people) do remove(p) end
    end
end)
