fx_version 'cerulean'
game 'rdr3'
rdr3_warning 'I acknowledge that this is a prerelease build of RedM, and I am aware my resources *will* become incompatible once RedM ships.'
lua54 'yes'
description 'Frontier NPC retail stores'
version '1.0.0'
dependencies {'/onesync','oxmysql','frontier_core','frontier_inventory','frontier_economy','frontier_market'}
shared_scripts {'@frontier_inventory/weapons.lua','config.lua','rules.lua'}
server_scripts {'@oxmysql/lib/MySQL.lua', '@frontier_lib/server/state.lua','@frontier_market/catalog_v3.lua','server.lua'}

client_script '@frontier_ui/client_locale.lua'
client_script 'client.lua'
ui_page 'html/index.html'
files {'html/index.html','html/app.js','html/style.css','html/icons/*.png'}

dependency 'frontier_ui'

dependency 'frontier_interaction'

dependency 'frontier_lib'

client_script '@frontier_ui/bridge.lua'
