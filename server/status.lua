-- dps_npc, server side: the staff command and the boot line.

local RESOURCE <const> = GetCurrentResourceName()

---@return string line the numbers staff ask for, in one line
local function statusLine()
    local budget = DpsNpc.Budget.Status()

    return ('%d peds registered, budget %d of %d used, %d of %d characters away'):format(
        DpsNpc.Registry.Count(), budget.used, budget.totalCap,
        DpsNpc.RosterState.AwayCount(), DpsNpc.Roster.GetCount())
end

lib.addCommand('npcstatus', {
    help = 'Shows how many NPCs are registered, the ped budget in use and the characters away',
    restricted = 'group.admin',
}, function(source)
    local line = statusLine()

    -- From the server console there is no screen to show it on.
    if not source or source == 0 then
        print(('[%s] %s'):format(RESOURCE, line))
        return
    end

    lib.notify(source, { title = 'NPC status', description = line, type = 'inform' })
end)

CreateThread(function()
    -- Other resources start after this one, so give the server a moment before reporting.
    Wait(5000)

    local gangs, categories = 0, 0
    for _ in pairs(DpsNpc.Gangs) do gangs += 1 end
    for _ in pairs(DpsNpc.PocketTables) do categories += 1 end

    print(('^2[%s]^7 v%s ready: %d gangs, %d characters, %d pocket categories'):format(
        RESOURCE, GetResourceMetadata(RESOURCE, 'version', 0), gangs, DpsNpc.Roster.GetCount(), categories))
end)
