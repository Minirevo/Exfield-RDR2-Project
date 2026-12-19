fx_version 'cerulean'
game 'rdr3'
rdr3_warning 'I acknowledge that this is a prerelease build of RedM, and I am aware my resources *will* become incompatible once RedM ships.'
lua54 'yes'
version '1.0.0'
description 'Frontier character ledger and player navigation'
dependencies {'frontier_core','frontier_ui','oxmysql'}
shared_scripts {'living_config.lua','quest_config.lua'}
server_scripts {'@oxmysql/lib/MySQL.lua', '@frontier_lib/server/state.lua','news.lua','quest_server.lua','living_server.lua','social_rules.lua','social_storage.lua','social_server.lua','server.lua'}
client_scripts {'services.lua','client.lua'}
ui_page 'html/index.html'
files {'html/index.html','html/app.js','html/billing.js','html/style.css','html/wiki.js','html/living.js','html/social.js','html/quests.js','html/quests.css'}

dependency 'frontier_lib'

client_script '@frontier_ui/bridge.lua'
