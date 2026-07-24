fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'nexdev_gangs'
author 'nex.dev'
description 'Gang system: tablet panel with turf heat map + wars, and third-eye player interactions (carry, escort, trunk, ziptie, head bag)'
version '1.0.0'

ui_page 'web/dist/index.html'

shared_scripts {
    'config.lua',
}

client_scripts {
    'client/bridge.lua',
    'client/callback.lua',
    'client/panel.lua',
    'client/interact.lua',
    'client/turfs.lua',
    'client/ops.lua',
    'client/main.lua',
}

server_scripts {
    'server/util.lua',
    'server/bridge.lua',
    'server/callback.lua',
    'server/gangs.lua',
    'server/turfs.lua',
    'server/ops.lua',
    'server/interact.lua',
}

files {
    'web/dist/index.html',
    'web/dist/assets/*',
}
