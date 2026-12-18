fx_version 'cerulean'
game 'rdr3'
rdr3_warning 'I acknowledge that this is a prerelease build of RedM, and I am aware my resources *will* become incompatible once RedM ships.'
lua54 'yes'
description 'Frontier status HUD'
dependencies {'frontier_core','frontier_economy','frontier_needs'}
client_script 'client.lua'
server_script 'server.lua'
ui_page 'html/index.html'
files {'html/index.html','html/style.css','html/app.js'}

dependency 'frontier_ui'
client_script '@frontier_ui/bridge.lua'
