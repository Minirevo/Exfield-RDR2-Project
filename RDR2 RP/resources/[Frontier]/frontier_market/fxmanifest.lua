fx_version 'cerulean'
game 'rdr3'
rdr3_warning 'I acknowledge that this is a prerelease build of RedM, and I am aware my resources *will* become incompatible once RedM ships.'
lua54 'yes'
name 'frontier_market'
description 'Economy V4 independent NPC stock'
version '5.0.0'

server_script '@frontier_ui/server_chat.lua'
server_scripts {'@oxmysql/lib/MySQL.lua', '@frontier_lib/server/state.lua','@frontier_inventory/weapons.lua','config.lua','catalog_v3.lua','rules.lua','funding_rules.lua','clock.lua','funding.lua','retail_rules.lua','retail.lua','supply_rules.lua','supply.lua','exchange_rules.lua','exchange.lua','commercial.lua','specialty_rules.lua','specialty.lua','v3_rules.lua','v3.lua','simple.lua','server.lua'}
dependencies {'oxmysql','frontier_economy','frontier_trade','frontier_inventory','frontier_production','frontier_gathering','frontier_farming'}

client_script '@frontier_ui/client_locale.lua'
client_script 'depots_client.lua'

dependency 'frontier_interaction'

dependency 'frontier_lib'

dependency 'frontier_ui'
