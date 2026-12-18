fx_version 'cerulean'
game 'rdr3'
rdr3_warning 'I acknowledge that this is a prerelease build of RedM, and I am aware my resources *will* become incompatible once RedM ships.'
lua54 'yes'
version '2.0.0'
dependencies { '/onesync', 'oxmysql', 'frontier_core', 'frontier_inventory', 'frontier_economy', 'frontier_assets' }
shared_scripts { 'config.lua', 'shared/rules.lua' }
server_scripts { '@oxmysql/lib/MySQL.lua', '@frontier_lib/server/state.lua', 'server/database.lua', 'server/bootstrap.lua', 'server/runtime.lua', 'server/permissions.lua', 'server/transactions.lua', 'server/construction.lua', 'server/interface.lua', 'server/interiors.lua', 'server/placement.lua', 'server/actions.lua', 'server/streaming.lua', 'server/maintenance.lua', 'server/lifecycle.lua' }

client_script '@frontier_ui/client_locale.lua'
client_script 'client/main.lua'
ui_page 'html/index.html'
files { 'html/index.html','html/style.css','html/app.js' }

-- Shared ledger navigation bridge.
dependency 'frontier_ui'
dependency 'frontier_interaction'
client_script '@frontier_ui/bridge.lua'

dependency 'frontier_lib'
