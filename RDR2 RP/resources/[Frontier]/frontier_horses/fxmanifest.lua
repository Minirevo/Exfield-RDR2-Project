fx_version 'cerulean'
game 'rdr3'
rdr3_warning 'I acknowledge that this is a prerelease build of RedM, and I am aware my resources *will* become incompatible once RedM ships.'
lua54 'yes'
version '1.0.0'
dependencies {'/onesync','oxmysql','frontier_core','frontier_economy','frontier_inventory','frontier_business','frontier_farming'}
shared_scripts {'config.lua','rules.lua'}
server_scripts {'@oxmysql/lib/MySQL.lua', '@frontier_lib/server/state.lua','@frontier_lib/server/impound.lua','server.lua'}

client_script '@frontier_ui/client_locale.lua'
client_script 'client.lua'
ui_page 'html/index.html'
files {'html/index.html','html/app.js','html/style.css'}

-- Shared ledger navigation bridge.
dependency 'frontier_ui'
client_script '@frontier_ui/bridge.lua'

dependency 'frontier_interaction'

dependency 'frontier_lib'
