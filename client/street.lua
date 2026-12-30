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
local SHELTER <const> = 122.0                   -- metres on foot: a roof further away is not looked for
local HURRY <const> = 2.0                       -- pace in the rain
local START <const>, STOP <const> = { 10000, 32000 }, { 15000, 70000 }  -- ms after the change: when each of them moves
local BROLLY <const>, HOLD <const> = `p_amb_brolly_01`, 'amb@world_human_drinking@coffee@male@base'
local STUCK <const> = 3500                      -- ms on one spot while walking: another way is taken
-- The game's own way to walk in the rain without an umbrella: arms up over the head. `base` is the loop.
local COVER <const> = { m = { 'amb@code_human_wander_rain@male_a@base', 'amb@code_human_wander_rain@male_b@base' }, f = { 'amb@code_human_wander_rain@female@base' } }
local GESTURES <const> = { m = 'gestures@m@standing@casual', f = 'gestures@f@standing@casual' }
-- What the first drops get out of somebody, and what they do once they are under a roof: { clip, ms }.
local DROPS <const> = { { 'gesture_damn', 2000 }, { 'gesture_why', 1000 }, { 'gesture_shrug_hard', 1000 }, { 'gesture_displeased', 2000 } }
local SHAKE <const> = { 'reaction@shake_it_off@', 'dustoff', 2000 }
local WORLD <const>, THINGS <const> = 1, 16
-- Feeling for a chair is slow work. One try a frame, this many in a round, and this long (ms) before
-- somebody whose chair or floor has not loaded is tried again.
local TRIES <const>, AGAIN <const> = 4, 2000
local SHARE <const> = 12                        -- people looked after in one frame
-- Going home: spread over this long (ms), given up after that long, and % of the passers-by who live here.
local SPREAD <const>, LATE <const>, STAYS <const> = 45000, 240000, 35

-- People who live on the street do not live on this one.
local ROUGH <const> = { 'a_f_m_tramp_01', 'a_f_m_trampbeac_01', 'a_m_m_tramp_01', 'a_m_m_trampbeac_01', 'a_m_o_tramp_01',
    'a_f_m_skidrow_01', 'a_m_m_skidrow_01', 'a_m_y_methhead_01', 'a_f_y_rurmeth_01', 'a_m_m_rurmeth_01' }

-- Never made by the game itself, anywhere (Damon, December 2026).
local NEVER <const> = { `a_m_m_stlat_02` }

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

local function fold(p)
    if not p.brolly then return end
    if DoesEntityExist(p.brolly) then DeleteEntity(p.brolly) end
    p.brolly = nil
    if p.ped and DoesEntityExist(p.ped) then StopAnimTask(p.ped, HOLD, 'base', 2.0) end
end

-- One thing done once with the upper body, over whatever the rest of them does.
local function doOnce(ped, dict, clip, ms)
    CreateThread(function()
        if not lib.requestAnimDict(dict, 2000) then return end
        if DoesEntityExist(ped) then TaskPlayAnim(ped, dict, clip, 4.0, -4.0, ms, 48, 0.0, false, false, false) end
        RemoveAnimDict(dict)
    end)
end

local function sexOf(ped)
    return IsPedMale(ped) and 'm' or 'f'
end

-- Arms over the head on the way through the rain. Two in three do it; the others only hurry.
local function duck(p)
    if p.kid then return end
    local roll = Life.Dice(p.seed, 61)
    if roll(3) == 3 then return end
    local sets = COVER[sexOf(p.ped)]
    local dict = sets[roll(#sets)]
    if not HasAnimDictLoaded(dict) then return RequestAnimDict(dict) end
    if not IsEntityPlayingAnim(p.ped, dict, 'base', 3) then
        TaskPlayAnim(p.ped, dict, 'base', 4.0, -4.0, -1, 49, 0.0, false, false, false)
    end
    p.duck = dict
end

local function armsDown(p)
    if not p.duck then return end
    if p.ped and DoesEntityExist(p.ped) then StopAnimTask(p.ped, p.duck, 'base', 3.0) end
    p.duck = nil
end

local function remove(p)
    fold(p)
    p.duck = nil
    if p.ped then
        Life.Rest(p.ped)
        if DoesEntityExist(p.ped) then DeleteEntity(p.ped) end
    end
    p.ped, p.shown, p.running, p.wants = nil, false, nil, nil
    p.trip, p.wet, p.seated, p.here = nil, nil, nil, nil
    p.moved, p.stuck, p.door, p.homing = nil, nil, nil, nil
end

-- The seat, felt from its front edge back to the backrest: how far ahead of the middle the hips go,
-- its height, and how far ahead its middle is. nil when nothing there can be felt.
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
    if front then return math.max(back + 0.2, front - 0.45), z, (front + back) / 2 end
end

-- Where the body goes on a seat. `sure`: do not wait for a chair that has not loaded.
-- A chair does not move: felt once all over, and after that only whether it is there.
local felt = {}
local function onSeat(at, floor, sure)
    local h = math.rad(at.w)
    local ahead = vec2(-math.sin(h), math.cos(h))
    local key = ('%.2f %.2f %.0f'):format(at.x, at.y, at.w)
    local known, out, seat = felt[key], nil, nil
    if known then
        local x, y = at.x + ahead.x * known.mid, at.y + ahead.y * known.mid
        local hit, there = probe(x, y, floor + 1.6, x, y, floor + 0.15, WORLD + THINGS)
        local up = hit and there.z - floor or 0.0
        if sure or up > 0.3 and up < 0.62 then out, seat = known.out, known.seat end
    else
        local mid
        out, seat, mid = feelSeat(at.x, at.y, floor, ahead)
        if out then felt[key] = { out = out, seat = seat, mid = mid } end
    end
    if not out and not sure then return end
    out, seat = out or 0.05, seat or floor + 0.45
    return vec3(at.x + ahead.x * (out - SIT_BACK), at.y + ahead.y * (out - SIT_BACK), seat)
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
    ways.known, ways.walks = {}, {}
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
    p.kid = kid or entry.k == 'family'
    p.homeByDark = p.kid or entry.k == 'parent'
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
        place(data.square[entry.i][entry.s], true, not entry.a and (seed + 503 * entry.i) & 0x7FFFFFFF or nil, entry.s)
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
-- Rain: who goes where. Worked out from the server's list, so it is the same in every game.
-- ============================================
local function nearestPoint(ways, at)
    local own = ways.near and ways.near[('%.1f %.1f'):format(at.x, at.y)]
    if own then return own end
    local best, near = 1, math.huge
    for i, q in ipairs(ways.points) do
        local far = #(vec3(q[1], q[2], q[3]) - at)
        if far < near then best, near = i, far end
    end
    return best
end

-- How far every point within reach of a roof is on foot. Worked out once for each point, one a frame.
local function walksFrom(ways, from)
    local known = ways.walks[from]
    if known then return known end
    local far, queue, n = { [from] = 0.0 }, { from }, 1
    while queue[n] do
        local at = queue[n]
        for _, link in ipairs(ways.next[at]) do
            local long = far[at] + link[2]
            if long < SHELTER and long < (far[link[1]] or math.huge) then
                far[link[1]] = long
                queue[#queue + 1] = link[1]
            end
        end
        n = n + 1
    end
    ways.walks[from] = far
    Wait(0)
    return far
end

-- The nearest free roof on foot. nil when there is none.
local function roofFor(street, at, used)
    local walks = walksFrom(street.ways, nearestPoint(street.ways, at))
    local best, near = nil, SHELTER
    for i, roof in ipairs(street.roofs) do
        local far = walks[roof.point]
        far = far and math.max(far, #(roof.at.xy - at.xy))
        if far and not used[i] and far < near then best, near = i, far end
    end
    if best then used[best] = true end
    return best
end

-- The regulars keep a roof of their own, whether they are out or not: then nobody else has to move
-- when one of them comes or goes.
local function roofsOfRegulars(street)
    local used, own = {}, {}
    for i, r in ipairs(street.data.regulars) do
        if r.role ~= 'guard' and not r.inside then
            local at = r.seat or r.bench or r.stand or street.data.rounds[r.round].hub or street.data.places[1].at
            own[i] = roofFor(street, at.xyz, used)
        end
    end
    return used, own
end

---What each of them does in the rain: { stay } , { brolly }, { roof = a place } or { leave }.
local function planRain(street, seed, entries, people)
    if not street.roofUsed then street.roofUsed, street.roofOwn = roofsOfRegulars(street) end
    local used, plan = {}, {}
    for i in pairs(street.roofUsed) do used[i] = true end
    for n, entry in ipairs(entries) do
        local p, does = people[n], nil
        local family = entry.k == 'family' or entry.k == 'parent' or entry.k == 'toddler' or entry.r == 'boy'
        if family then
            does = { leave = true, seed = seed }        -- together
        elseif entry.k == 'regular' or entry.k == 'round' then
            local r, own = street.data.regulars[entry.i], street.roofOwn[entry.i]
            if r.role == 'guard' or r.inside then does = { stay = true }
            else does = own and { roof = street.roofs[own] } or { leave = true } end
        elseif entry.k == 'curb' or entry.k == 'walker' and Life.Dice(p.seed, 41)(100) <= 45 then
            does = { brolly = true }
        else
            local i = roofFor(street, (p.at or p.stops[1].at).xyz, used)
            does = i and { roof = street.roofs[i] } or { leave = true }
        end
        local roll = Life.Dice(does.seed or p.seed, 43)
        does.start, does.stop = roll(START[1], START[2]), roll(STOP[1], STOP[2])
        plan[p.key] = does
    end
    return plan
end

-- Is this person in their rain mode at this moment?
local function isWet(street, p)
    if not p.rain or p.rain.stay or not street.turned then return false end
    local since = GetGameTimer() - street.turned
    if street.raining then return since > p.rain.start end
    return since < p.rain.stop
end

-- ============================================
-- One person
-- ============================================
local function make(street, p, clock, wet, door)
    local roof = door or wet and p.rain.roof
    local at, leg, part = roof and roof.at or p.at, 1, nil
    local sits = p.sits and not roof
    local heading, x, y, known
    if p.stops and not roof then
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
    if sits then
        -- chairs load after the walls: wait for them, unless you are right there
        local seat = onSeat(at, floor, #(GetEntityCoords(PlayerPedId()) - at.xyz) <= 15.0)
        if not seat then return end
        x, y, z = seat.x, seat.y, seat.z
    end
    local hash = lib.requestModel(p.model, 3000)
    if not hash then return end
    local ped = CreatePed(4, hash, x, y, sits and z or floor, heading, false, false)
    SetModelAsNoLongerNeeded(hash)
    if not DoesEntityExist(ped) then return end
    SetEntityVisible(ped, false, false)     -- until they sit or stand as they should
    dress(ped, Life.Dice(p.seed, 7), p.clothes and Life.Dice(p.clothes, 8))
    RemoveAllPedWeapons(ped, true)
    SetPedRelationshipGroupHash(ped, IsPedMale(ped) and `CIVMALE` or `CIVFEMALE`)
    SetEntityInvincible(ped, true)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetPedDropsWeaponsWhenDead(ped, false)
    if sits then
        SetEntityCollision(ped, false, false)
        FreezeEntityPosition(ped, true)     -- held on the seat; the body itself moves
    end
    SetEntityCoordsNoOffset(ped, x, y, z, false, false, false)
    SetEntityHeading(ped, heading)
    p.ped, p.floor, p.made, p.shown = ped, floor, GetGameTimer(), false
    p.part, p.leg, p.told, p.turned = part, leg, nil, nil
    p.there = not (part and part.points)
    p.points = part and part.points
    p.wet, p.seated, p.here = wet, sits, roof and tostring(roof) or p.spot
    p.door = door
    if door then
        p.there, p.points, p.here = true, nil, p.spot
    elseif roof then
        p.there, p.points = true, nil
        Life.Live(ped, { role = 'shelter', seed = p.seed })
    elseif not p.stops and not (wet and p.rain.brolly) then
        Life.Live(ped, { role = p.role, seed = p.talk or p.seed, side = p.side })
    end
end

-- An umbrella, held up with one arm whatever the legs do. Called again and again.
local function holdBrolly(p)
    local ped = p.ped
    RequestAnimDict(HOLD)
    if not HasModelLoaded(BROLLY) then return RequestModel(BROLLY) end
    if not HasAnimDictLoaded(HOLD) then return end
    if not IsEntityPlayingAnim(ped, HOLD, 'base', 3) then
        TaskPlayAnim(ped, HOLD, 'base', 4.0, -4.0, -1, 49, 0.0, false, false, false)
    end
    if not p.brolly then
        local at = GetEntityCoords(ped)
        local obj = CreateObjectNoOffset(BROLLY, at.x, at.y, at.z, false, false, false)
        if obj == 0 then return end
        SetEntityCollision(obj, false, false)
        AttachEntityToEntity(obj, ped, GetPedBoneIndex(ped, 57005), 0.15, 0.005, 0.0, 87.0, -20.0, 180.0, true, true, false, true, 1, true)
        p.brolly = obj
    end
    -- now and then a look up, or along the road
    local turn = (GetNetworkTimeAccurate() + p.seed % 6000) // 6000
    if p.glance ~= turn then
        p.glance = turn
        local roll = Life.Dice(p.seed, turn)
        local h, at = math.rad(GetEntityHeading(ped) + roll(-70, 70)), GetEntityCoords(ped)
        TaskLookAtCoord(ped, at.x - math.sin(h) * 10.0, at.y + math.cos(h) * 10.0, at.z + roll(0, 4), 2200, 2048, 3)
    end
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
            if not p.wet then
                Life.Rest(ped, true)
                ClearPedTasks(ped)
            end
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
        if not p.wet then ClearPedTasks(ped) end
        TaskAchieveHeading(ped, goal.w, 1200)
    elseif now - p.turned > 1200 then
        p.told = 'done'
        if not p.wet then Life.Live(ped, { role = part.role, seed = p.seed }) end
    end
end

-- Up from the seat, with nothing around the table in the way.
local function passThings(ped, at)
    for _, thing in ipairs(GetGamePool('CObject')) do
        if #(GetEntityCoords(thing) - at) < 3.0 then SetEntityNoCollisionEntity(ped, thing, false) end
    end
end

local function standUp(p)
    local ped = p.ped
    if not p.seated then return ClearPedTasks(ped) end
    local at = GetEntityCoords(ped)
    p.seated = false
    passThings(ped, at)
    ClearPedTasksImmediately(ped)
    SetEntityCoordsNoOffset(ped, at.x, at.y, p.floor + 1.0, false, false, false)
    FreezeEntityPosition(ped, false)
    SetEntityCollision(ped, true, true)
end

local function sitDown(p)
    local ped, at = p.ped, p.at
    local floor = floorAt(at.x, at.y, at.z) or at.z
    local seat = onSeat(at, floor, true)
    p.floor, p.seated = floor, true
    ClearPedTasks(ped)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetEntityCollision(ped, false, false)
    FreezeEntityPosition(ped, true)
    SetEntityCoordsNoOffset(ped, seat.x, seat.y, seat.z, false, false, false)
    SetEntityHeading(ped, at.w)
end

-- The nearest point they can walk to in a straight line: a nearer one behind a wall is no use.
local function openPoint(ways, at)
    local list = {}
    for i, q in ipairs(ways.points) do
        local far = #(vec3(q[1], q[2], q[3] + 1.0) - at)
        if far < 16.0 then list[#list + 1] = { far, i } end
    end
    table.sort(list, function(a, b) return a[1] < b[1] end)
    for n = 1, math.min(#list, 14) do
        local q = ways.points[list[n][2]]
        local side = vec2(q[2] - at.y, at.x - q[1])
        side = side / math.max(#side, 0.01) * 0.25
        if not probe(at.x + side.x, at.y + side.y, at.z - 0.2, q[1] + side.x, q[2] + side.y, q[3] + 0.8)
            and not probe(at.x - side.x, at.y - side.y, at.z - 0.2, q[1] - side.x, q[2] - side.y, q[3] + 0.8) then return list[n][2] end
    end
end

-- Where a walk starts: from a roof the measured point, else what is open from here.
local function startPoint(street, p)
    local at, roof = GetEntityCoords(p.ped), p.rain and p.rain.roof
    if p.door then return p.door.point end
    if roof and #(at.xy - roof.at.xy) < 1.0 then return roof.point end
    if p.at and #(at.xy - p.at.xy) < 1.2 then return nearestPoint(street.ways, p.at.xyz) end
    return openPoint(street.ways, at) or nearestPoint(street.ways, at - vec3(0.0, 0.0, 1.0))
end

-- Has somebody who should be walking stood in one place for this long? Then something is in the way.
local function isStuck(p, at)
    local now = GetGameTimer()
    if not p.moved or #(at.xy - p.moved.at) > 0.6 then p.moved = { at = at.xy, since = now } end
    if now - p.moved.since < STUCK then return false end
    p.moved = nil
    p.stuck = (p.stuck or 0) + 1
    return true
end

-- A walk that is not on their round: to a roof, away, or back.
local function setOff(street, p, goal, point, pace)
    local ways, points = street.ways, {}
    local from = startPoint(street, p)
    p.moved = nil
    for i, q in ipairs(wayBetween(ways, from, point)) do points[i] = q end
    if goal then points[#points + 1] = goal.xyz end
    p.trip = { points = points, leg = 1, goal = goal, point = point, pace = pace, since = GetGameTimer() }
end

-- Returns true once they are there and have turned round.
local function goOn(p)
    local trip, ped, now = p.trip, p.ped, GetGameTimer()
    local at, goal = GetEntityCoords(ped), trip.goal
    if p.wet and trip.pace == HURRY and not trip.turn then duck(p) end
    if trip.turn then return now - trip.turn > 900 end
    while trip.leg < #trip.points and #(at.xy - trip.points[trip.leg].xy) < 1.0 do trip.leg, trip.told = trip.leg + 1, nil end
    local to, last = trip.points[trip.leg], trip.leg >= #trip.points
    local left = #(at.xy - to.xy)
    if last and goal and left < 4.0 and not trip.passed then
        trip.passed = true
        passThings(ped, goal.xyz)
    end
    if last and left < 1.6 then trip.close = trip.close or now end
    if last and (left < (goal and 0.45 or 1.0) or trip.close and now - trip.close > 5000) then
        if not goal then return true end
        trip.turn = now
        armsDown(p)
        ClearPedTasks(ped)
        TaskAchieveHeading(ped, goal.w, 900)
    elseif goal and now - trip.since > 60000 and not IsEntityOnScreen(ped) then
        -- held up for long: put right when nobody can see it
        local floor = floorAt(goal.x, goal.y, goal.z)
        if floor then
            SetEntityCoordsNoOffset(ped, goal.x, goal.y, floor + 1.0, false, false, false)
            SetEntityHeading(ped, goal.w)
            return true
        end
    elseif not trip.told or now - trip.told > 5000 then
        trip.told = now
        TaskGoStraightToCoord(ped, to.x, to.y, to.z + 1.0, trip.pace, 20000, last and goal and goal.w or 40000.0, 0.1)
    end
    return false
end

-- Of a few places, the one that is furthest from there; not the same one for everybody.
local function farFrom(ways, from, away, roll)
    local to, best, same = from, -1.0, {}
    for i, part in ipairs(ways.part) do if part == ways.part[from] then same[#same + 1] = i end end
    for _ = 1, 6 do
        local n = same[roll(#same)]
        local far = #(vec2(ways.points[n][1], ways.points[n][2]) - away)
        if far > best then to, best = n, far end
    end
    return to
end

-- Where they belong when it is dry, at this moment.
local function homeOf(street, p, clock)
    if not p.stops then return p.at end
    local part = partAt(street, p, clock)
    return part.points and part.start or part.place.at, part
end

local function toRain(street, p)
    local ped, rain = p.ped, p.rain
    p.wet = true
    if rain.brolly then
        Life.Rest(ped)      -- the hand is needed for the umbrella
        if not p.stops or p.there then ClearPedTasks(ped) end
        return
    end
    Life.Rest(ped, true)
    standUp(p)
    SetBlockingOfNonTemporaryEvents(ped, false)
    if rain.roof then
        p.here = tostring(rain.roof)
        setOff(street, p, rain.roof.at, rain.roof.point, HURRY)
    else
        local at = GetEntityCoords(ped)
        local away = farFrom(street.ways, startPoint(street, p), at.xy, Life.Dice(rain.seed or p.seed, 47))
        setOff(street, p, nil, away, HURRY)
    end
end

local function toDry(street, p, clock)
    local ped = p.ped
    p.wet = false
    armsDown(p)
    if p.rain.brolly then
        fold(p)
        if p.stops then
            if p.there then p.told, p.turned = nil, nil end
        else
            Life.Live(ped, { role = p.role, seed = p.seed })
        end
        return
    end
    if not p.rain.roof then return end      -- on the way out: let them go
    Life.Rest(ped, true)
    ClearPedTasks(ped)
    p.here = p.spot
    local home = homeOf(street, p, clock)
    setOff(street, p, home, nearestPoint(street.ways, home.xyz), 1.0)
end

-- There: what now?
local function arrive(street, p, clock)
    local ped, goal = p.ped, p.trip.goal
    p.trip, p.stuck = nil, nil
    armsDown(p)
    if p.wet then
        ClearPedTasks(ped)
        Life.Live(ped, { role = 'shelter', seed = p.seed })
        if Life.Dice(p.seed, 67)(100) <= 60 then doOnce(ped, SHAKE[1], SHAKE[2], SHAKE[3]) end
    elseif p.stops then
        local home, part = homeOf(street, p, clock)
        if home ~= goal then return setOff(street, p, home, nearestPoint(street.ways, home.xyz), 1.0) end
        p.part, p.points, p.leg, p.told, p.turned, p.there = part, part.points, 1, nil, nil, not part.points
    else
        if p.sits then sitDown(p) else ClearPedTasks(ped) end
        p.told = nil
        Life.Live(ped, { role = p.role, seed = p.talk or p.seed, side = p.side })
    end
end

-- Away from a gun: up from the seat if need be, and along the ways to somewhere far from it.
local function runFrom(street, p, alarm)
    local ped, ways = p.ped, street.ways
    local at = GetEntityCoords(ped)
    Life.Rest(ped)
    fold(p)
    p.trip = nil
    armsDown(p)
    local from = startPoint(street, p)
    standUp(p)
    p.moved = nil
    local to = farFrom(ways, from, alarm, Life.Dice(p.seed, 31))
    p.running = { points = wayBetween(ways, from, to), leg = 1, since = GetGameTimer() }
end

local function keepRunning(street, p, alarm)
    local r, ped, now = p.running, p.ped, GetGameTimer()
    local at = GetEntityCoords(ped)
    if isStuck(p, at) then
        local from = openPoint(street.ways, at)
        if from then
            local to = farFrom(street.ways, from, alarm or at.xy, Life.Dice(p.seed, 31 + p.stuck))
            r.points, r.leg, r.told = wayBetween(street.ways, from, to), 1, nil
        end
    end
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

-- Fades out, for somebody who has nowhere left to go but is still in sight.
local function vanish(p)
    if p.fading then return end
    p.fading = true
    local ped = p.ped
    CreateThread(function()
        for alpha = 204, 0, -51 do
            if not DoesEntityExist(ped) then break end
            SetEntityAlpha(ped, alpha, false)
            Wait(70)
        end
        p.fading = nil
        if p.ped == ped then remove(p) end
    end)
end

-- ============================================
-- Home: the regulars live in the alley, and so do some of the others
-- ============================================
local function livesHere(street, p)
    if not street.data.homes or p.homeByDark or p.kid or p.inside then return false end
    return p.kind == 'regular' or p.kind == 'round' or Life.Dice(p.seed, 83)(100) <= STAYS
end

local function doorOf(street, p)
    local homes = street.data.homes
    return homes[Life.Dice(p.seed, 97)(#homes)]
end

-- On the way home, not all at once. Returns false for somebody who just leaves the street.
local function goHome(street, p)
    local now, ped = GetGameTimer(), p.ped
    if p.homing == nil then
        p.homing = livesHere(street, p) and 'soon' or false
        p.homeAt = now + (p.stops and 0 or Life.Dice(p.seed, 89)(0, SPREAD))
    end
    if not p.homing then return false end
    if p.homing == 'soon' then
        if now < p.homeAt then return true end
        local door = doorOf(street, p)
        if street.ways.part[startPoint(street, p)] ~= street.ways.part[door.point] then
            p.homing = false
            return false
        end
        Life.Rest(ped, true)
        standUp(p)
        SetBlockingOfNonTemporaryEvents(ped, false)
        p.here, p.homing, p.homeAt = nil, 'going', now
        setOff(street, p, door.at, door.point, 1.0)
    elseif now - p.homeAt > LATE or not p.trip then
        p.homing = false
        return false
    end
    if goOn(p) then vanish(p) end
    return true
end

-- Returns true when somebody was made, and 'later' when their chair or floor has not loaded.
local function tend(street, p, me, clock, alarm, taken)
    if not p.ped then
        local wet = isWet(street, p)
        if wet and p.rain.leave then return false end
        local roof = wet and p.rain.roof
        local here = roof and tostring(roof) or p.spot
        if p.leaving or here and (taken[here] or street.bad[here]) then return false end
        if p.comes then
            -- out of their own door
            local door, late = doorOf(street, p), GetGameTimer() - p.comes
            if late < 0 then return false end
            for _, other in ipairs(street.people) do
                if other.ped and other.model == p.model then return false end
            end
            if not wet and not alarm and late < 60000 and #(me - door.at.xyz) < IN then
                make(street, p, clock, false, door)
                return p.ped ~= nil
            end
            p.comes = nil
        end
        local spot = roof and roof.at.xyz or p.at and p.at.xyz
        if not spot then
            local part, into = partAt(street, p, clock)
            spot = part.points and along(part, into) or part.place.at.xyz
        end
        if #(me - spot) > IN or alarm and #(spot.xy - alarm) < SCARED + 10.0 then return false end
        if p.again and GetGameTimer() < p.again and #(me - spot) > 15.0 then return false end
        if not street.fresh and not unseen(p, me, spot) then return false end
        make(street, p, clock, wet)
        p.again = not p.ped and GetGameTimer() + AGAIN or nil
        return p.ped and true or 'later'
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
    elseif GetEntityVelocity(ped).z < -3.0 then
        -- no floor under them after all: gone before they scream, and nobody is put there again
        lib.print.info(('street: %s (%s) fell at %.1f, %.1f, %.1f'):format(p.model, p.kind, at.x, at.y, at.z))
        if p.here and not p.trip then street.bad[p.here] = true end
        remove(p)
    elseif p.shown and not p.running and (p.trip and not p.trip.turn or p.stops and not p.there and not (p.wet and p.rain.roof)) and isStuck(p, at) then
        -- first another way, then down the street, then gone
        local trip = p.trip
        if p.stuck == 1 then
            if trip then setOff(street, p, trip.goal, trip.point, trip.pace)
            else setOff(street, p, p.part.place.at, p.part.place.point or nearestPoint(street.ways, p.part.place.at.xyz), p.run and 2.0 or 1.0) end
        elseif p.stuck == 2 then
            local from = openPoint(street.ways, at)
            if from then setOff(street, p, nil, farFrom(street.ways, from, at.xy, Life.Dice(p.seed, 53)), trip and trip.pace or 1.0)
            else vanish(p) end
        else
            vanish(p)
        end
    elseif not p.shown then
        local brolly = p.wet and p.rain.brolly
        if brolly then holdBrolly(p) end
        if p.seated then
            p.shown = Life.IsLiving(ped)
        else
            local low = at.z - p.floor
            if low > 0.85 and low < 1.2 and not IsEntityInAir(ped) then
                if p.stops and not p.door and not (p.wet and p.rain.roof) then walkOn(street, p, clock) end
                if p.door then p.shown = true
                elseif brolly then p.shown = p.brolly ~= nil
                else p.shown = not p.there or Life.IsLiving(ped) end
            end
        end
        if p.shown then
            p.wants = nil
            if not p.seated then SetBlockingOfNonTemporaryEvents(ped, false) end
            show(ped)
            if p.door then
                local home = homeOf(street, p, clock)
                setOff(street, p, home, nearestPoint(street.ways, home.xyz), 1.0)
                p.door, p.comes = nil, nil
            end
        elseif GetGameTimer() - p.made > 8000 then
            lib.print.info(('street: %s (%s) did not stand or sit at %.1f, %.1f, %.2f m above the floor'):format(p.model, p.kind, at.x, at.y, at.z - p.floor))
            remove(p)
        end
    elseif p.running then
        keepRunning(street, p, alarm)
        if not IsEntityOnScreen(ped) or far > 50.0 or GetGameTimer() - p.running.since > 30000 then remove(p) end
    elseif alarm and #(at.xy - alarm) < SCARED then
        runFrom(street, p, alarm)
    elseif p.leaving then
        if not goHome(street, p) and unseen(p, me, at, ped) then remove(p) end
    elseif IsPedFleeing(ped) then
        Life.Rest(ped)
        if not IsEntityOnScreen(ped) or far > 50.0 then remove(p) end
    elseif isWet(street, p) ~= (p.wet or false) and not (p.trip and not p.trip.goal) then
        if p.wet then toDry(street, p, clock) else toRain(street, p) end
    elseif p.trip then
        if not p.trip.goal then
            -- on the way out of the rain
            if goOn(p) then p.wants = p.wants or GetGameTimer() end
            local gone = far > 25.0 or GetGameTimer() - p.trip.since > 8000
            if far > 50.0 or gone and not IsEntityOnScreen(ped) then remove(p)
            elseif p.wants and GetGameTimer() - p.wants > 4000 then vanish(p) end
        elseif goOn(p) then
            arrive(street, p, clock)
        end
    elseif p.wet and p.rain.roof then
        -- pushed out from under the roof: back
        if #(at.xy - p.rain.roof.at.xy) > 0.9 and not IsPedRagdoll(ped) then
            Life.Rest(ped, true)
            setOff(street, p, p.rain.roof.at, p.rain.roof.point, 1.0)
        end
        lookAt(p, me)
    else
        if street.raining and p.rain and not p.wet and not p.rain.stay and GetGameTimer() - (p.sky or -60000) > 60000 then
            -- the first drops: a look up before they move
            p.sky = GetGameTimer()
            local ahead = GetOffsetFromEntityInWorldCoords(ped, 0.0, 6.0, 6.0)
            TaskLookAtCoord(ped, ahead.x, ahead.y, ahead.z, 3500, 2048, 3)
            local roll = Life.Dice(p.seed, 71)
            if not p.seated and not p.kid and roll(100) <= 55 then
                local drop = DROPS[roll(#DROPS)]
                doOnce(ped, GESTURES[sexOf(ped)], drop[1], drop[2])
            end
        end
        if p.wet then holdBrolly(p) end
        if p.stops then
            walkOn(street, p, clock)
        elseif not p.sits and #(at.xy - p.at.xy) > 0.8 and not IsPedRagdoll(ped) then
            -- pushed off their place: walk back
            if not p.told or GetGameTimer() - p.told > 6000 then
                p.told = GetGameTimer()
                if not p.wet then Life.Rest(ped, true) end
                TaskGoStraightToCoord(ped, p.at.x, p.at.y, p.at.z + 1.0, 1.0, 6000, p.at.w, 0.2)
            end
        elseif p.told and not p.sits then
            p.told = nil
            ClearPedTasks(ped)
            SetEntityHeading(ped, p.at.w)
            if not p.wet then Life.Live(ped, { role = p.role, seed = p.talk or p.seed, side = p.side }) end
        end
        lookAt(p, me)
    end
    return false
end

-- A driver may still come by: never one with a face of ours.
---@param street table
---@param models table<integer, true>?
local function keepFaces(street, models)
    for hash in pairs(street.models or {}) do
        if not (models and models[hash]) then SetPedModelIsSuppressed(hash, false) end
    end
    for hash in pairs(models or {}) do SetPedModelIsSuppressed(hash, true) end
    for _, hash in ipairs(NEVER) do SetPedModelIsSuppressed(hash, true) end
    street.models = models
end

-- ============================================
-- The street
-- ============================================
local function readList(street, state)
    if street.state == state.seed .. state.time .. (state.day or 0) and street.count == state.people then return end
    street.state, street.count = state.seed .. state.time .. (state.day or 0), state.people
    local entries = StreetList.Unpack(street.data, state.people)
    local new, keep, all = {}, {}, {}
    local changing = not street.fresh and #street.people > 0      -- somebody is here to see it
    for n, entry in ipairs(entries) do
        local p = personOf(street, entry, state.seed, state.day)
        new[p.key], all[n] = p, p
    end
    local rain = planRain(street, state.seed, entries, all)
    for _, p in ipairs(all) do p.rain = rain[p.key] end
    for _, p in ipairs(street.people) do
        if new[p.key] and not p.leaving then
            p.rain = rain[p.key]
            keep[#keep + 1], new[p.key] = p, nil
        elseif p.ped then
            p.leaving = true
            keep[#keep + 1] = p
        end
    end
    for _, p in pairs(new) do
        if changing and (p.kind == 'regular' or p.kind == 'round') and livesHere(street, p) then
            p.comes = GetGameTimer() + Life.Dice(p.seed, 101)(0, SPREAD)
        end
        keep[#keep + 1] = p
    end
    street.people = keep
    local models = {}
    for _, p in ipairs(keep) do models[joaat(p.model)] = true end
    for _, model in ipairs(ROUGH) do models[joaat(model)] = true end
    keepFaces(street, models)
end

-- On one of our streets the game makes no people of its own and fewer cars (client/density.lua). The
-- people already there go in the first seconds, when nobody looks.
local QUIET <const> = 15000

local function sendAmbientAway(street, me)
    for _, ped in ipairs(GetGamePool('CPed')) do
        local kind = not IsPedAPlayer(ped) and GetEntityPopulationType(ped) or 0
        if kind >= 2 and kind <= 5 and IsPedHuman(ped) and not IsPedInAnyVehicle(ped, true) then
            local at = GetEntityCoords(ped)
            if #(at - street.data.centre) < 130.0 and (not IsEntityOnScreen(ped) or #(at - me) > 60.0)
                and (not NetworkGetEntityIsNetworked(ped) or NetworkHasControlOfEntity(ped)) then
                SetEntityAsMissionEntity(ped, true, true)
                DeleteEntity(ped)
            end
        end
    end
end

local open, blocks = {}, {}

local function runStreet(id, street)
    street.people, street.state, street.fresh = {}, nil, true
    street.raining, street.turned, street.bad = nil, nil, {}
    local since, tick, called = GetGameTimer(), 0, 0
    Density.Scene(true)
    while #(GetEntityCoords(PlayerPedId()) - street.data.centre) < street.data.reach do
        local ped = PlayerPedId()
        local me, clock = GetEntityCoords(ped), GetNetworkTimeAccurate()
        local state, alarm = GlobalState['street:' .. id], GlobalState['streetAlarm:' .. id]
        if state and tick % 7 == 0 then readList(street, state) end
        local raining = GlobalState.streetRain == true
        if raining ~= street.raining then
            -- somebody who only comes now finds them under the roofs already
            if street.raining ~= nil then street.turned = GetGameTimer()
            elseif raining then street.turned = GetGameTimer() - START[2] - 1 end
            street.raining = raining
        end
        alarm = alarm and vec2(alarm.x, alarm.y)
        -- The children and their family go by the clock this player sees: the server follows it, but
        -- a moment later when a script or an admin has set another time.
        local hour = GetClockHours()
        if hour < 7 or hour >= 20 then
            for _, p in ipairs(street.people) do if p.homeByDark then p.leaving = true end end
        end
        if #(me - street.data.centre) < 130.0 and IsPedArmed(ped, 4) and GetGameTimer() - called > 6000 then
            called = GetGameTimer()
            TriggerServerEvent('dps_npc:streetAlarm', id)
        end
        local taken = {}
        for _, p in ipairs(street.people) do if p.ped and p.here then taken[p.here] = true end end
        local made, tried, seen = 0, 0, 0
        for i = #street.people, 1, -1 do
            local p = street.people[i]
            if p.ped or made < 2 and tried < TRIES then
                local new = tend(street, p, me, clock, alarm, taken)
                if new then
                    if new == true then made = made + 1 else tried = tried + 1 end
                    if p.here then taken[p.here] = true end
                end
                seen = seen + 1
                -- never all of it in one frame
                if new or seen % SHARE == 0 then Wait(0) end
            end
            if p.leaving and not p.ped then table.remove(street.people, i) end
        end
        if tick % 10 == 0 and GetGameTimer() - since < QUIET then sendAmbientAway(street, me) end
        -- somebody who starts right here sees everybody come in at once, not one by one
        if street.fresh and GetGameTimer() - since > 15000 then street.fresh = false end
        tick = tick + 1
        Wait(300)
    end
    Density.Scene(false)
    keepFaces(street)
    for _, p in ipairs(street.people) do remove(p) end
    street.people = {}
    RemoveAnimDict(HOLD)
    for _, sets in pairs(COVER) do for _, dict in ipairs(sets) do RemoveAnimDict(dict) end end
    SetModelAsNoLongerNeeded(BROLLY)
end

CreateThread(function()
    for _, model in ipairs(NEVER) do SetPedModelIsSuppressed(model, true) end
    for _, id in ipairs(STREETS) do
        local data = lib.load('data.streets.' .. id)
        local ways = lib.load('data.streets.' .. data.ways)
        joinWays(ways)
        local box = data.noScenarios
        if box then
            blocks[#blocks + 1] = AddScenarioBlockingArea(box[1].x, box[1].y, box[1].z, box[2].x, box[2].y, box[2].z, false, true, true, false)
        end
        open[id] = { data = data, ways = ways, roofs = lib.load('data.streets.' .. data.rain), people = {} }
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
        keepFaces(street)
        for _, p in ipairs(street.people) do remove(p) end
    end
    for _, id in ipairs(blocks) do RemoveScenarioBlockingArea(id, false) end
end)
