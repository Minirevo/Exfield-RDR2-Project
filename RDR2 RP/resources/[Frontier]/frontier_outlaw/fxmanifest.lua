fx_version 'cerulean'
game 'rdr3'
rdr3_warning 'I acknowledge that this is a prerelease build of RedM, and I am aware my resources *will* become incompatible once RedM ships.'
lua54 'yes'
dependencies {'/onesync','oxmysql','frontier_core','frontier_economy','frontier_inventory','frontier_skills','frontier_interaction','frontier_ui'}
shared_scripts {'config.lua','rules.lua','underworld_rules.lua'}
server_scripts {'@oxmysql/lib/MySQL.lua', '@frontier_lib/server/state.lua','server/world.lua','server/underworld.lua','server/main.lua'}

client_script '@frontier_ui/client_locale.lua'
client_scripts {'client.lua','@frontier_ui/bridge.lua'}
ui_page 'html/index.html'
files {'html/index.html','html/app.js','html/style.css'}

dependency 'frontier_lib'
