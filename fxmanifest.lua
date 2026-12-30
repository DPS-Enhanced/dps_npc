fx_version 'cerulean'
games { 'gta5', 'gta5enhanced' }
lua54 'yes'

name 'dps_npc'
author 'DPS'
description 'The shared core for DPS NPC scripts: one gang list, one roster of recurring characters, a registry of managed peds, natural behaviour, one pocket generator, rate limited alerts and one ped budget.'
version '0.6.11'
license 'GPL-3.0'

shared_scripts {
    '@ox_lib/init.lua',
    'shared/util.lua',
    'shared/gangs.lua',
    'shared/roster.lua',
}

server_scripts {
    'data/pedmodels.lua',
    'data/pockets.lua',
    'server/registry.lua',
    'server/pockets.lua',
    'server/alerts.lua',
    'server/budget.lua',
    'server/roster.lua',
    'server/status.lua',
    'shared/street.lua',
    'server/street.lua',
}

client_scripts {
    'client/registry.lua',
    'client/life.lua',
    'shared/street.lua',
    'client/density.lua',
    'client/street.lua',
}

files {
    'data/life.lua',
    'data/streets/*.lua',
}

dependencies {
    'ox_lib',
    'ox_inventory',
    'dps_core',
}
