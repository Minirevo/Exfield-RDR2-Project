fx_version 'cerulean'
game 'rdr3'
rdr3_warning 'I acknowledge that this is a prerelease build of RedM, and I am aware my resources *will* become incompatible once RedM ships.'
lua54 'yes'
dependencies {'oxmysql','frontier_core'}
shared_scripts {'rules.lua','guide.lua'}
server_scripts {'@oxmysql/lib/MySQL.lua', '@frontier_lib/server/state.lua','server.lua'}
client_script 'client.lua'
ui_page 'html/index.html'
dependency 'frontier_ui'
files {'html/index.html','html/app.js','html/style.css'}

dependency 'frontier_lib'

client_script '@frontier_ui/bridge.lua'
