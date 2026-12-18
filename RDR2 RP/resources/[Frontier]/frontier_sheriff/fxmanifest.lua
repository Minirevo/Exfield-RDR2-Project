fx_version 'cerulean'
game 'rdr3'
rdr3_warning 'I acknowledge that this is a prerelease build of RedM, and I am aware my resources *will* become incompatible once RedM ships.'
lua54 'yes'
version '1.0.0'
dependencies {'/onesync','oxmysql','frontier_core','frontier_economy','frontier_inventory','frontier_medical','frontier_interaction','frontier_ui'}
shared_scripts {'config.lua','rules.lua','crime_config.lua','crime_rules.lua'}
server_scripts {'@oxmysql/lib/MySQL.lua', '@frontier_lib/server/state.lua','crime_server.lua','npc_law_server.lua','server.lua'}

client_script '@frontier_ui/client_locale.lua'
client_scripts {'crime_client.lua','crime_detection_client.lua','npc_law_client.lua','client.lua','@frontier_ui/bridge.lua'}
ui_page 'html/index.html'
files {'html/index.html','html/app.js','html/field.js','html/style.css'}

dependency 'frontier_lib'
