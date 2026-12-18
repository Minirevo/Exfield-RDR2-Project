fx_version 'cerulean'
game 'rdr3'
rdr3_warning 'I acknowledge that this is a prerelease build of RedM, and I am aware my resources *will* become incompatible once RedM ships.'
lua54 'yes'
description 'Disposable admin-only farming asset preview tool'

server_script '@frontier_ui/server_chat.lua'
server_script 'server.lua'

client_script '@frontier_ui/client_locale.lua'
client_script 'fieldtest.lua'
client_script 'client.lua'
ui_page 'html/index.html'
files {'html/index.html'}

client_script 'editor.lua'
files {'html/editor.js'}

-- Share the same per-player language as all Frontier menus.
dependency 'frontier_ui'
client_script '@frontier_ui/bridge.lua'
