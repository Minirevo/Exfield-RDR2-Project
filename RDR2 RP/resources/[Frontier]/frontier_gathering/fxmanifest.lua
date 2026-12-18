fx_version 'cerulean'
game 'rdr3'
rdr3_warning 'I acknowledge that this is a prerelease build of RedM, and I am aware my resources *will* become incompatible once RedM ships.'
lua54 'yes'
dependencies {'/onesync','oxmysql','frontier_core','frontier_inventory','frontier_skills','frontier_production','vorp_core'}
shared_scripts {'config.lua','rules.lua'}
server_scripts {'@oxmysql/lib/MySQL.lua', '@frontier_lib/server/state.lua','server.lua'}

client_script '@frontier_ui/client_locale.lua'
client_scripts {'@vorp_core/client/dataview.lua','client.lua'}
ui_page 'html/index.html'
files {'html/index.html'}

dependency 'frontier_ui'

dependency 'frontier_interaction'

dependency 'frontier_lib'

client_script '@frontier_ui/bridge.lua'
