fx_version 'cerulean'
game 'rdr3'
rdr3_warning 'I acknowledge that this is a prerelease build of RedM, and I am aware my resources *will* become incompatible once RedM ships.'
lua54 'yes'
description 'Frontier session nutrition, energy and stamina'
dependencies {'/onesync','frontier_core','frontier_inventory'}
shared_scripts {'config.lua','model.lua'}
server_script 'server.lua'

client_script '@frontier_ui/client_locale.lua'
client_script 'client.lua'

dependency 'frontier_ui'
