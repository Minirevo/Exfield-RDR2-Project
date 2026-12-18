fx_version 'cerulean'
game 'rdr3'
rdr3_warning 'I acknowledge that this is a prerelease build of RedM, and I am aware my resources *will* become incompatible once RedM ships.'
lua54 'yes'

name 'frontier_admin'
description 'Frontier staff utilities'
version '2.0.0'

shared_script 'config.lua'
server_script 'server/main.lua'

client_script '@frontier_ui/client_locale.lua'
client_script 'client/main.lua'

server_script 'server/menu.lua'
client_script 'client/menu.lua'
ui_page 'html/index.html'
files {'html/index.html','html/style.css','html/app.js'}

server_scripts {'server/testing_rules.lua','server/testing.lua'}
client_script 'client/testing.lua'

dependency 'frontier_ui'

client_script '@frontier_ui/bridge.lua'
