fx_version 'cerulean'
game 'rdr3'
rdr3_warning 'I acknowledge that this is a prerelease build of RedM, and I am aware my resources *will* become incompatible once RedM ships.'
lua54 'yes'
name 'frontier_market'
description 'Economy V2 observation-only regional simulation'
version '0.3.0'
server_scripts {'@oxmysql/lib/MySQL.lua','config.lua','rules.lua','funding_rules.lua','clock.lua','funding.lua','retail_rules.lua','retail.lua','server.lua'}
dependencies {'oxmysql','frontier_economy','frontier_trade','frontier_inventory'}
