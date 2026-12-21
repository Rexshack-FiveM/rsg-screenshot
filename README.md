# rsg-screenshot

Screenshots for the RSG FiveM framework (FiveM for GTA V **Enhanced**). The server asks a player's game for a picture and gets it back as a data URI, a file in `captures/`, or a post to a Discord webhook. It works like `screenshot-basic`, but the picture comes back to the server through a normal game event, so no web address or open port is needed.

> Not tested in game yet. The capture page uses the same game-view texture method as screenshot-basic and itschip's screencapture, which work on your server, but this resource has not been run.

## Install
- Needs `rsg-core`. Start it after rsg-core: `ensure rsg-screenshot`. The txAdminRecipe does this.
- Optional: `set rsg_screenshot_webhook "https://discord.com/api/webhooks/..."` in server.cfg (use `set`, never `setr`) so `/screenshot` posts the picture to Discord.
- The folder `captures/` must exist (it ships with the resource).

## Staff command
`/screenshot [player id]` (ACE `rsg.admin` or `rsg.mod`, or the console). The picture goes to the webhook, or into `captures/` when no webhook is set. Every use is logged to the Discord admin log (channel `screenshot`).

## Exports for other resources
Server:
```lua
exports['rsg-screenshot']:RequestClientScreenshot(src, { encoding = 'jpg', quality = 0.85, maxWidth = 1280, maxHeight = 720 }, function(data, err) end)
exports['rsg-screenshot']:Save(src, { fileName = 'optional_name' }, function(path, err) end)
exports['rsg-screenshot']:Upload(src, webhookUrl, { content = 'text with the picture' }, function(ok, status) end)
```
Client:
```lua
exports['rsg-screenshot']:Capture({ encoding = 'png' }, function(data, err) end)
```
`data` is a `data:image/...;base64,` string. `err` is one of `offline`, `timeout`, `dropped`, `too_big`, `invalid`, `save` or a message from the game.

See DOCS.md for options, limits and security.

## Credits
The capture page bundles `@citizenfx/three` (MIT, see `html/THREE-LICENSE.txt`) and draws the game view the way citizenfx/screenshot-basic (MIT) does. The code itself is new.

Support: https://buymeacoffee.com/rexshack and https://rexshack.tebex.store

## Notifications (1.1.0)
Messages to the player now use rsg-core's notification system (needs rsg-core 2.11.0 or newer): each one has a type (info, success, warning or error) and, where it helps, an icon, and players can review them with `/notifications` or silence the quiet ones with `/dnd`. No settings or behaviour changed.
