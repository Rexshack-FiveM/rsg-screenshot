fx_version 'cerulean'
game 'gta5'
name 'rsg-screenshot'
author 'RexShack'
version '1.0.0'
repository 'https://github.com/Rexshack-FiveM/rsg-screenshot'
description 'RSG screenshot for FiveM for GTA V Enhanced: capture a player screen from the server, save it, post it to a Discord webhook, and a staff /screenshot command'
shared_scripts { '@rsg-core/shared/locale.lua', 'shared/config.lua' }
client_script 'client/main.lua'
server_script 'server/main.lua'
ui_page 'html/index.html'
files { 'html/*', 'locales/*.json' }
dependencies { 'rsg-core' }
