-- dps_npc, on a player's game: people who behave like people.
--
-- A script hands over a ped and says who they are. From then on that person rests in a stance, and
-- every few seconds does something small once: looks down the road, checks the time, rubs an eye,
-- reads a message and puts the phone away. Nothing is held for minutes.
--
-- Which thing comes when is rolled from the seed and the server's clock, so every player's game
-- shows the same person doing the same thing, with nothing sent over the network.

local LIFE = lib.load('data.life')
local BLOCK = 120000        -- ms planned at a time; the stance can change with each
local LATE = 900            -- ms after which something missed is left out
local TICK = 200
local APART = 6000         -- ms between two people near each other starting the same thing
local NEAR = 25.0           -- metres that count as near each other
local PHONES = 2            -- people near each other who may be on the phone at once
local UPPER_ONCE, UPPER_LOOP, FULL_LOOP, FULL_ONCE = 48, 49, 1, 2

local lives = {}            -- [ped] = who they are and what they are doing
local uses = {}             -- [clip set] = how many people need it now
local running = false

-- Dice that fall the same in every player's game. Stirred well: people in one crowd have seeds that
-- lie close together, and must still not do the same thing at the same time.
local function stir(s)
    s = ((s ~ (s >> 16)) * 0x7feb352d) & 0xFFFFFFFF
    s = ((s ~ (s >> 15)) * 0x846ca68b) & 0xFFFFFFFF
    return s ~ (s >> 16)
end

local function dice(...)
    local s = 2166136261
    for _, seed in ipairs({ ... }) do s = stir((s ~ (seed & 0xFFFFFFFF)) + 0x9e3779b9 & 0xFFFFFFFF) end
    return function(a, b)
        if not b then a, b = 1, a end
        s = (s + 0x9e3779b9) & 0xFFFFFFFF
        return a + stir(s) % (b - a + 1)
    end
end

-- ============================================
-- The plan for one block: a list of things with the moment each starts
-- ============================================
local function clipOf(move, sex)
    return move.both or move[sex]
end

local function canDo(move, sex, stance)
    if move.idle or move.turn then return true end
    if stance.carry then return false end
    return move.hold ~= nil or clipOf(move, sex) ~= nil
end

local function sortedKeys(t)
    local keys = {}
    for key in pairs(t) do keys[#keys + 1] = key end
    table.sort(keys)
    return keys
end

-- What is in one thing somebody does: its steps with their lengths, or nil when they can not.
local function stepsOf(what, sex, stance, roll)
    local steps = {}
    for _, name in ipairs(type(what) == 'table' and what or { what }) do
        local move = LIFE.moves[name]
        if not canDo(move, sex, stance) then return nil end
        local step = { name = name }
        if move.idle then
            local keys = sortedKeys(stance.idles)
            step.full, step.dict, step.clip = true, stance.set, keys[roll(#keys)]
            step.ms = stance.idles[step.clip]
        elseif move.turn then
            step.look, step.down, step.ms = move.turn, move.down or 0.0, move.ms
        elseif move.hold then
            local hold = LIFE.holds[move.hold]
            step.hold, step.dict = hold, hold.dict
            step.ms = roll(move.from, move.to) + hold.take[2] + hold.away[2]
        else
            local clip = clipOf(move, sex)
            step.dict, step.clip, step.ms, step.prop = clip[1], clip[2], clip[3], move.prop
        end
        steps[#steps + 1] = step
    end
    return steps
end

local function talkPlan(p, block)
    local roll, list, at = dice(p.seed, block, 77), {}, 1500
    local dict = LIFE.talk[p.sex]
    while true do
        local speaker, turns = roll(2), roll(2, 4)
        for _ = 1, turns do
            local say, hear, gap, nods = roll(#LIFE.talk.says), roll(#LIFE.talk.hears), roll(700, 2400), roll(100) <= 45
            local mine = speaker == p.side and LIFE.talk.says[say] or nods and LIFE.talk.hears[hear] or nil
            local ms = LIFE.talk.says[say][2]
            if at + ms + 2500 > BLOCK then return list end
            if mine then
                list[#list + 1] = { at = at + (speaker == p.side and 0 or 600), ms = mine[2], dict = dict, clip = mine[1], says = speaker == p.side }
            end
            at = at + ms + gap
        end
        at = at + roll(1500, 5000)
    end
end

local function makePlan(p, block)
    local role = LIFE.roles[p.role]
    local own = dice(p.seed, 5, p.side or 0)
    local names = role[p.sex]
    -- two stances of their own; the one with something in hand is kept, a cup does not vanish
    local first = names[own(#names)]
    local second = names[own(#names)]
    if LIFE.stances[first].carry or LIFE.stances[second].carry then second = first end
    local roll = dice(p.seed, block, p.side or 0)
    local stance = LIFE.stances[roll(2) == 1 and first or second]
    if role.talk then return { block = block, stance = stance, list = talkPlan(p, block) } end

    local total = 0
    for _, d in ipairs(role.does) do total = total + d[2] end
    local list, last, beforeLast, at = {}, nil, nil, roll(600, 5000)
    local once = {}     -- done already, and not again in this block
    while true do
        local n, steps
        for _ = 1, 12 do
            local pick = roll(total)
            n = 0
            repeat n = n + 1 pick = pick - role.does[n][2] until pick <= 0
            -- not the same thing again right away; small changes of weight may come back sooner
            local again = n == last or n == beforeLast and role.does[n][1] ~= 'idle'
            steps = not again and stepsOf(role.does[n][1], p.sex, stance, roll) or nil
            for _, step in ipairs(steps or {}) do
                if once[step.name] then steps = nil break end
            end
            if steps and not steps[1].full and #list > 0 and list[#list].name == steps[1].name then steps = nil end
            if steps then break end
        end
        if not steps then
            n, steps = nil, stepsOf('idle', p.sex, stance, roll)
        end
        beforeLast, last = last, n
        for _, step in ipairs(steps) do
            if at + step.ms + 1500 > BLOCK then return { block = block, stance = stance, list = list } end
            step.at = at
            list[#list + 1] = step
            once[step.name] = LIFE.moves[step.name].once
            at = at + step.ms + 300
        end
        at = at + roll(role.rest[1], role.rest[2])
    end
end

-- ============================================
-- Not two people doing the same thing together
-- ============================================
local function keyOf(step)
    return step.full and step.dict .. step.clip or step.hold and 'phone' or step.name
end

-- Did one of the others just start this too? Read from the plans, so it comes out the same in every
-- player's game. The one who starts first, or has the lower seed, goes ahead.
local function isTaken(p, step, others)
    local mine, key, phones = p.plan.block * BLOCK + step.at - p.offset, keyOf(step), 0
    for _, q in ipairs(others) do
        for _, s in ipairs(q.plan and not LIFE.roles[q.role].talk and q.plan.list or {}) do
            if keyOf(s) == key then
                local ahead = mine - (q.plan.block * BLOCK + s.at - q.offset)
                if ahead > 0 or ahead == 0 and q.seed < p.seed then
                    if ahead < APART then return true end
                    if step.hold and ahead < s.ms then phones = phones + 1 end
                end
            end
        end
    end
    return phones >= PHONES
end

-- Something else instead, that fits in the same time: nil when there is nothing.
local function insteadOf(p, step, others)
    local roll, stance = dice(p.seed, p.plan.block, step.at), p.plan.stance
    local names = { 'idle', 'left', 'right', 'down', 'around', 'idle', 'nose', 'hair', 'back' }
    local first = roll(#names)
    for i = 0, #names - 1 do
        local steps = stepsOf(names[(first + i) % #names + 1], p.sex, stance, roll)
        local other = steps and steps[1]
        if other and other.ms <= step.ms + 1500 and (not other.dict or p.dicts[other.dict]) then
            other.at = step.at
            if not isTaken(p, other, others) then return other end
        end
    end
end

-- ============================================
-- Clip sets: loaded once, however many people use them
-- ============================================
local function need(p, dict)
    if p.dicts[dict] or not DoesAnimDictExist(dict) then return end
    p.dicts[dict] = true
    uses[dict] = (uses[dict] or 0) + 1
    RequestAnimDict(dict)
end

local function letGo(dicts, keep)
    for dict in pairs(dicts) do
        if not (keep and keep[dict]) then
            uses[dict] = uses[dict] - 1
            if uses[dict] <= 0 then
                uses[dict] = nil
                RemoveAnimDict(dict)
            end
        end
    end
end

local function takePlan(p, block)
    p.plan, p.next = makePlan(p, block), 1
    local before = p.dicts
    p.dicts = {}
    need(p, p.plan.stance.dict)
    for _, step in ipairs(p.plan.list) do
        if step.dict then need(p, step.dict) end
        local prop = step.hold and step.hold.prop or step.prop
        if prop then for _, part in ipairs(LIFE.props[prop]) do RequestModel(joaat(part[1])) end end
    end
    if p.plan.stance.carry then
        for _, part in ipairs(LIFE.props[p.plan.stance.carry]) do RequestModel(joaat(part[1])) end
    end
    letGo(before)
end

-- ============================================
-- Hands
-- ============================================
local function dropProps(list)
    for _, obj in ipairs(list or {}) do
        if DoesEntityExist(obj) then DeleteEntity(obj) end
    end
end

local function give(ped, name)
    local made = {}
    for _, part in ipairs(LIFE.props[name]) do
        local hash = joaat(part[1])
        if not HasModelLoaded(hash) then
            RequestModel(hash)
            dropProps(made)
            return nil
        end
        local at = GetEntityCoords(ped)
        local obj = CreateObjectNoOffset(hash, at.x, at.y, at.z, false, false, false)
        if obj ~= 0 then
            local pos, turn = part[3] or vec3(0.0, 0.0, 0.0), part[4] or vec3(0.0, 0.0, 0.0)
            SetEntityCollision(obj, false, false)
            AttachEntityToEntity(obj, ped, GetPedBoneIndex(ped, part[2]), pos.x, pos.y, pos.z, turn.x, turn.y, turn.z,
                true, true, false, true, 1, true)
            made[#made + 1] = obj
        end
    end
    return made
end

-- ============================================
-- Doing it
-- ============================================
local function play(ped, dict, clip, ms, flag, speed)
    TaskPlayAnim(ped, dict, clip, speed or 2.5, -(speed or 2.5), ms, flag, 0.0, false, false, false)
end

local function rest(p, ped)
    local stance = p.plan.stance
    if not HasAnimDictLoaded(stance.dict) then return end
    if not IsEntityPlayingAnim(ped, stance.dict, stance.clip, 3) then
        play(ped, stance.dict, stance.clip, -1, FULL_LOOP, p.ready and 2.0 or 8.0)
    end
    p.ready, p.stance, p.looked = true, stance, GetGameTimer()
    if p.carrying ~= stance.carry then
        dropProps(p.carried)
        p.carried, p.carrying = nil, nil
        if stance.carry then
            p.carried = give(ped, stance.carry)
            p.carrying = p.carried and stance.carry or nil
        end
    end
end

local function finish(p, ped)
    local step = p.step
    if not step then return end
    p.step = nil
    dropProps(p.inHand)
    p.inHand = nil
    if step.full and not (p.queue and p.queue[1]) then rest(p, ped) end
end

local function begin(p, ped, step, now)
    if step.look then
        local h, at = math.rad(GetEntityHeading(ped) + step.look), GetPedBoneCoords(ped, 31086, 0.0, 0.0, 0.0)
        local far = step.down > 0.0 and 1.2 or 12.0
        TaskLookAtCoord(ped, at.x - math.sin(h) * far, at.y + math.cos(h) * far, at.z - step.down, step.ms, 2048, 3)
    else
        if not HasAnimDictLoaded(step.dict) then return false end
        local prop = step.hold and step.hold.prop or step.prop
        if prop then
            p.inHand = give(ped, prop)
            if not p.inHand then return false end
        end
        if step.hold then
            play(ped, step.dict, step.hold.take[1], step.hold.take[2], UPPER_ONCE)
            p.stage = 1
        elseif step.full then
            play(ped, step.dict, step.clip, -1, FULL_ONCE, 2.0)
        else
            play(ped, step.dict, step.clip, step.ms, UPPER_ONCE)
            if step.says and HasAnimDictLoaded('mp_facial') then PlayFacialAnim(ped, 'mic_chatter', 'mp_facial') end
        end
    end
    p.step, p.began = step, now
    return true
end

local function carryOn(p, ped, now)
    local step, into = p.step, now - p.began
    if step.hold then
        local hold = step.hold
        if p.stage == 1 and into >= hold.take[2] - 150 then
            p.stage = 2
            play(ped, step.dict, hold.use, -1, UPPER_LOOP)
        elseif p.stage == 2 and into >= step.ms - hold.away[2] then
            p.stage = 3
            play(ped, step.dict, hold.away[1], hold.away[2], UPPER_ONCE)
        end
    end
    -- a change of weight goes back to the stance just before its last frame
    if into >= step.ms - (step.full and 350 or 0) then finish(p, ped) end
end

local function forget(ped, keep)
    local p = lives[ped]
    if not p then return end
    lives[ped] = nil
    dropProps(p.inHand)
    if not keep then dropProps(p.carried) end
    letGo(p.dicts)
end

-- The steps of an act, one after the other. Nothing else is done until it is over.
local function doQueue(p, ped, now)
    if p.step then return carryOn(p, ped, now) end
    local step = p.queue[1]
    if not step then
        p.queue = nil
    elseif begin(p, ped, step, now) then
        table.remove(p.queue, 1)
        p.asked = now
    elseif now - p.asked > 3000 then
        p.queue = nil       -- it does not load: leave it out
    end
end

local function live(p, ped, clock, now)
    if p.paused then return end
    if IsPedRagdoll(ped) or IsPedFleeing(ped) or IsPedInCombat(ped, 0) then
        dropProps(p.inHand)
        p.step, p.inHand, p.queue = nil, nil, nil
        return
    end
    if p.queue and p.ready then return doQueue(p, ped, now) end
    local t = clock + p.offset
    local block, into = t // BLOCK, t % BLOCK
    if not p.plan or p.plan.block ~= block then
        finish(p, ped)
        takePlan(p, block)
    end
    if p.step then return carryOn(p, ped, now) end
    if p.stance ~= p.plan.stance or p.carrying ~= p.plan.stance.carry or now - p.looked > 1500 then rest(p, ped) end
    if not p.ready then return end
    local list = p.plan.list
    while list[p.next] and into > list[p.next].at + LATE do p.next = p.next + 1 end
    local step = list[p.next]
    if not step or into < step.at then return end
    if not LIFE.roles[p.role].talk and not step.sure then
        local at, others = GetEntityCoords(ped), {}
        for other, q in pairs(lives) do
            if other ~= ped and DoesEntityExist(other) and #(GetEntityCoords(other) - at) < NEAR then others[#others + 1] = q end
        end
        if isTaken(p, step, others) then
            step = insteadOf(p, step, others)
            if not step then
                p.next = p.next + 1
                return
            end
            list[p.next] = step
        end
        step.sure = true
    end
    if begin(p, ped, step, now) then p.next = p.next + 1 end
end

local function run()
    if running then return end
    running = true
    CreateThread(function()
        RequestAnimDict('mp_facial')
        while next(lives) do
            local clock, now = GetNetworkTimeAccurate(), GetGameTimer()
            local gone
            for ped, p in pairs(lives) do
                if DoesEntityExist(ped) and not IsEntityDead(ped) then
                    live(p, ped, clock, now)
                else
                    gone = gone or {}
                    gone[#gone + 1] = ped
                end
            end
            for _, ped in ipairs(gone or {}) do forget(ped) end
            Wait(TICK)
        end
        RemoveAnimDict('mp_facial')
        running = false
    end)
end

-- ============================================
-- For the other scripts
-- ============================================

---Lets a ped live: a stance, and small things done now and then. Calling it again changes who they are.
---@param ped integer
---@param who { role: string, seed: integer, side: integer? } side: 1 or 2, for two talkers with the same seed
---@return boolean ok
---@return string? reason why not
local function liveAs(owner, ped, who)
    if type(ped) ~= 'number' or not DoesEntityExist(ped) or not IsEntityAPed(ped) or IsPedAPlayer(ped) then return false, 'ped must be a ped that is not a player' end
    if type(who) ~= 'table' or not LIFE.roles[who.role] then return false, 'who.role is not a known role' end
    if math.type(who.seed) ~= 'integer' then return false, 'who.seed must be a whole number' end
    local talks = LIFE.roles[who.role].talk
    if talks and who.side ~= 1 and who.side ~= 2 then return false, 'somebody who talks needs side 1 or 2' end
    local before = lives[ped]
    if before and before.owner ~= owner then return false, ('that ped belongs to %s'):format(before.owner) end
    if before and before.role == who.role and before.seed == who.seed and before.side == who.side then
        before.paused, before.ready = false, false     -- as before the walk
        before.looked = 0
        return true
    end
    forget(ped, true)
    lives[ped] = { owner = owner, role = who.role, seed = who.seed, side = who.side, sex = IsPedMale(ped) and 'm' or 'f',
        offset = talks and 0 or dice(who.seed, 3)(0, BLOCK - 1), dicts = {}, looked = 0,
        carried = before and before.carried, carrying = before and before.carrying }
    run()
    return true
end
exports('Live', function(ped, who)
    local owner = GetInvokingResource()
    if not owner then return false, 'only another resource can do this' end
    return liveAs(owner, ped, who)
end)

---Stops it, and takes away what is in their hands. The stance stays until the ped is given something else.
---@param ped integer
---@param keep boolean? true: what they always carry stays in the hand, for a walk; `Live` picks it up again
---@return boolean stopped
local function restAs(owner, ped, keep)
    local p = lives[ped]
    if not p or p.owner ~= owner then return false end
    if DoesEntityExist(ped) then
        ClearPedSecondaryTask(ped)
        TaskClearLookAt(ped)
    end
    if keep and DoesEntityExist(ped) then
        dropProps(p.inHand)
        p.step, p.inHand, p.queue, p.paused, p.ready = nil, nil, nil, true, false
    else
        forget(ped)
    end
    return true
end
exports('Rest', function(ped, keep) return restAs(GetInvokingResource(), ped, keep) end)

---Does something now, once, and goes back to living. The ped must live already.
---@param ped integer
---@param name string an act from data/life.lua: machine or buttons
---@return integer|false ms how long it takes
exports('Act', function(ped, name)
    local p, act = lives[ped], LIFE.acts[name]
    if not p or p.owner ~= GetInvokingResource() or not act or p.queue then return false end
    local queue, ms = {}, 0
    for n, s in ipairs(act[p.sex]) do
        need(p, s[1])
        if s[4] then for _, part in ipairs(LIFE.props[s[4]]) do RequestModel(joaat(part[1])) end end
        queue[n] = { name = name, full = true, dict = s[1], clip = s[2], ms = s[3], prop = s[4] }
        ms = ms + s[3]
    end
    if p.step then finish(p, ped) end
    p.queue, p.asked = queue, GetGameTimer()
    return ms
end)

---True once the ped is in their stance: the moment to show somebody made out of sight.
---@param ped integer
---@return boolean ready
local function isLiving(ped)
    local p = lives[ped]
    return p ~= nil and p.ready == true
end
exports('IsLiving', isLiving)

-- The same for client/street.lua, which is part of this resource.
local OWN = GetCurrentResourceName()
Life = {
    Live = function(ped, who) return liveAs(OWN, ped, who) end,
    Rest = function(ped, keep) return restAs(OWN, ped, keep) end,
    IsLiving = isLiving,
    Dice = dice,
}

AddEventHandler('onResourceStop', function(resource)
    for ped, p in pairs(lives) do
        if p.owner == resource or resource == GetCurrentResourceName() then forget(ped) end
    end
end)
