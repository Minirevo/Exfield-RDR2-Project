fx_version 'cerulean'
game 'rdr3'
rdr3_warning 'I acknowledge that this is a prerelease build of RedM, and I am aware my resources *will* become incompatible once RedM ships.'
lua54 'yes'
description 'Frontier Medical: guarded native damage adapter and persistent physiology'
dependencies {'/onesync','oxmysql','frontier_core','frontier_inventory','frontier_needs','frontier_skills','frontier_economy'}
shared_scripts {'config.lua','hospital_config.lua','model.lua','professional.lua','qte.lua','rescue_rules.lua'}
server_scripts {'@oxmysql/lib/MySQL.lua', '@frontier_lib/server/state.lua','dispatch.lua','hospital_rules.lua','hospital.lua','rescue_server.lua','server.lua'}

client_script '@frontier_ui/client_locale.lua'
client_scripts {'damage_rules.lua','damage_client.lua','client.lua','rescue_client.lua'}
ui_page 'html/index.html'
files {'html/index.html','html/style.css','html/app.js','html/hospital.js'}

-- Shared ledger navigation bridge.
dependency 'frontier_ui'
client_script '@frontier_ui/bridge.lua'

dependency 'frontier_interaction'

dependency 'frontier_lib'
