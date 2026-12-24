DpsNpc = DpsNpc or {}

DpsNpc.Gangs = {
    ballas = {
        label = 'Ballas',
        aliases = { 'Ballas', 'BALLAS' },
        models = { 'g_m_y_ballaorig_01', 'g_m_y_ballasout_01', 'g_m_y_ballaeast_01', 'csb_ballasog' },
        vehicles = { 'buccaneer', 'peyote', 'voodoo' },
        weapons = { 'WEAPON_MICROSMG', 'WEAPON_PISTOL', 'WEAPON_BAT', 'WEAPON_KNIFE' },
        scenarios = { 'WORLD_HUMAN_DRUG_DEALER', 'WORLD_HUMAN_HANG_OUT_STREET', 'WORLD_HUMAN_SMOKING' },
        combatStyle = 'aggressive',
        corners = true,
        driveBys = true,
    },
    vagos = {
        label = 'Vagos',
        aliases = { 'Vagos', 'VAGOS' },
        models = { 'g_m_y_mexgoon_01', 'g_m_y_mexgoon_02', 'g_m_y_mexgoon_03', 'csb_ortega' },
        vehicles = { 'tornado3', 'chino', 'buccaneer2' },
        weapons = { 'WEAPON_MICROSMG', 'WEAPON_PISTOL', 'WEAPON_MACHETE', 'WEAPON_CROWBAR' },
        scenarios = { 'WORLD_HUMAN_DRINKING', 'WORLD_HUMAN_SMOKING', 'WORLD_HUMAN_LEANING' },
        combatStyle = 'aggressive',
        corners = true,
        driveBys = true,
    },
    families = {
        label = 'Families',
        aliases = { 'Families', 'FAMILIES' },
        models = { 'g_f_y_families_01', 'g_m_y_famdnf_01', 'g_m_y_famfor_01', 'csb_ramp_gang' },
        vehicles = { 'greenwood', 'manana', 'tornado' },
        weapons = { 'WEAPON_MICROSMG', 'WEAPON_PISTOL', 'WEAPON_HEAVYPISTOL', 'WEAPON_SWITCHBLADE' },
        scenarios = { 'WORLD_HUMAN_STAND_IMPATIENT', 'WORLD_HUMAN_SMOKING_POT', 'WORLD_HUMAN_DRINKING' },
        combatStyle = 'defensive',
        corners = true,
        driveBys = true,
    },
    triads = {
        label = 'Triads',
        aliases = { 'Triads', 'TRIADS' },
        models = { 'g_m_m_chigoon_01', 'g_m_m_chigoon_02', 'g_m_y_korean_01', 'g_m_y_korean_02' },
        vehicles = { 'tailgater', 'sultan', 'schafter2' },
        weapons = { 'WEAPON_ASSAULTSMG', 'WEAPON_APPISTOL', 'WEAPON_KNIFE', 'WEAPON_COMBATPISTOL' },
        scenarios = { 'WORLD_HUMAN_STAND_MOBILE', 'WORLD_HUMAN_SMOKING', 'WORLD_HUMAN_CLIPBOARD' },
        combatStyle = 'balanced',
        corners = true,
        driveBys = true,
    },
    lost_mc = {
        label = 'Lost MC',
        aliases = { 'lostmc', 'lost', 'Lost MC', 'LostMC', 'Lost', 'LOSTMC', 'LOST MC', 'LOST' },
        models = { 'g_m_y_lost_01', 'g_m_y_lost_02', 'g_m_y_lost_03', 'g_f_y_lost_01' },
        vehicles = { 'daemon', 'hexer', 'zombie' },
        weapons = { 'WEAPON_SAWNOFFSHOTGUN', 'WEAPON_PISTOL', 'WEAPON_CROWBAR', 'WEAPON_BOTTLE' },
        scenarios = { 'WORLD_HUMAN_DRINKING', 'WORLD_HUMAN_SMOKING', 'WORLD_HUMAN_STAND_MOBILE' },
        combatStyle = 'aggressive',
        corners = true,
        driveBys = true,
    },
    marabunta = {
        label = 'Marabunta',
        aliases = { 'Marabunta', 'MARABUNTA' },
        models = { 'g_m_y_salvaboss_01', 'g_m_y_salvagoon_01', 'g_m_y_salvagoon_02', 'g_m_y_salvagoon_03' },
        vehicles = { 'tornado', 'buccaneer', 'vigero' },
        weapons = { 'WEAPON_MICROSMG', 'WEAPON_PISTOL', 'WEAPON_MACHETE' },
        scenarios = { 'WORLD_HUMAN_DRUG_DEALER', 'WORLD_HUMAN_HANG_OUT_STREET', 'WORLD_HUMAN_SMOKING' },
        combatStyle = 'aggressive',
        corners = true,
        driveBys = true,
    },
    cartel = {
        label = 'Cartel',
        aliases = { 'Cartel', 'CARTEL' },
        models = { 'g_m_m_mexboss_01', 'g_m_m_mexboss_02', 'g_m_y_mexgoon_01', 'g_m_y_mexgoon_02' },
        vehicles = { 'dubsta2', 'cavalcade2', 'baller3' },
        weapons = { 'WEAPON_ASSAULTRIFLE', 'WEAPON_COMBATPISTOL', 'WEAPON_SMG', 'WEAPON_MACHETE' },
        scenarios = { 'WORLD_HUMAN_GUARD_STAND', 'WORLD_HUMAN_SMOKING', 'WORLD_HUMAN_STAND_MOBILE' },
        combatStyle = 'balanced',
        corners = true,
        driveBys = true,
    },
    mob = {
        label = 'Italian Mob',
        aliases = { 'Mob', 'MOB', 'Italian Mob', 'mafia', 'Mafia' },
        models = {},
        vehicles = {},
        weapons = {},
        scenarios = {},
        corners = false,
        driveBys = false,
    },
}

DpsNpc.Territories = {}

local idByName = {}

for id, gang in pairs(DpsNpc.Gangs) do
    idByName[id] = id
    for i = 1, #gang.aliases do
        idByName[gang.aliases[i]:lower()] = id
    end
end

---The id of a gang, from its id or any name it has gone by. Upper and lower case are the same.
---@param name any
---@return string? id nil when no gang goes by that name
function DpsNpc.GangId(name)
    if type(name) ~= 'string' then return nil end
    return idByName[name:lower():gsub('^%s+', ''):gsub('%s+$', '')]
end
