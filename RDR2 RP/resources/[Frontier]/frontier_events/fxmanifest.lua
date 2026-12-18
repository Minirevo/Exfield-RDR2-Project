fx_version 'cerulean'
game 'rdr3'
rdr3_warning 'I acknowledge that this is a prerelease build of RedM, and I am aware my resources *will* become incompatible once RedM ships.'
lua54 'yes'
dependencies {'/onesync','oxmysql','frontier_core','frontier_economy','frontier_inventory','frontier_interaction','frontier_character'}
shared_scripts {'config.lua','locations.lua','scene_rules.lua'}
server_scripts {'@oxmysql/lib/MySQL.lua', '@frontier_lib/server/state.lua','fugitive_server.lua','regional.lua','server.lua'}

client_script '@frontier_ui/client_locale.lua'
client_scripts {'fugitive_client.lua','client.lua'}

ui_page 'html/fear.html'
files {'html/fear.html'}

dependency 'frontier_lib'

dependency 'frontier_ui'

client_script '@frontier_ui/bridge.lua'
