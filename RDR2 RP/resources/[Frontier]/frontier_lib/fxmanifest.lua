fx_version 'cerulean'
game 'rdr3'
rdr3_warning 'I acknowledge that this is a prerelease build of RedM, and I am aware my resources *will* become incompatible once RedM ships.'
lua54 'yes'

name 'frontier_lib'
description 'Shared utilities for the Frontier framework'
version '0.1.0'

shared_scripts {
    'shared/utils.lua',
}

server_scripts {
    'server/logger.lua',
}

server_script 'server/diagnostics.lua'
files {'server/state.lua'}

server_scripts {'server/db_queue.lua','server/db_gate.lua'}
