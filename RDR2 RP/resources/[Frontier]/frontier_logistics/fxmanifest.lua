fx_version 'cerulean'
game 'rdr3'
rdr3_warning 'I acknowledge that this is a prerelease build of RedM, and I am aware my resources *will* become incompatible once RedM ships.'
lua54 'yes'
version '0.2.0'
dependencies {'/onesync','oxmysql','frontier_core','frontier_inventory','frontier_economy','frontier_property','frontier_business','frontier_skills','frontier_production','frontier_horses'}
shared_scripts {'config.lua','shared/rules.lua'}

server_script '@frontier_ui/server_chat.lua'
server_scripts {'@oxmysql/lib/MySQL.lua', '@frontier_lib/server/state.lua','@frontier_lib/server/impound.lua','server/modeltest.lua','server/runtime.lua','server/wagons.lua','server/cargo.lua','server/contracts.lua','server/trade.lua','server/employment.lua','server/transport.lua','server/main.lua'}

client_script '@frontier_ui/client_locale.lua'
client_scripts {'client/modeltest.lua','client/main.lua'}
ui_page 'html/index.html'
files {'html/index.html','html/style.css','html/app.js'}

-- Shared ledger navigation bridge.
dependency 'frontier_ui'
client_script '@frontier_ui/bridge.lua'

dependency 'frontier_interaction'

dependency 'frontier_lib'
