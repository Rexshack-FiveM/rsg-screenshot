# rsg-screenshot documentation (1.0.0)

## Overview
Capture a player's game screen on request of the server. Nothing in the client can start a capture of another player: the server sends `rsg-screenshot:client:capture` with a one-time token, the game takes the picture, and sends it back with a latent event `rsg-screenshot:server:result`.

## How it works
1. `html/capture.js` runs in a hidden NUI page. It copies the game view into a WebGL render target (`CfxTexture` from `@citizenfx/three`), reads the pixels, scales them down to `maxWidth` and `maxHeight` and encodes them (jpg, png or webp).
2. The page posts the data URI to the client script (NUI callback `result`).
3. The client sends it to the server with `TriggerLatentServerEvent` at `Config.Limits.bps` bytes a second, so a big picture does not block other traffic.
4. The server accepts it only from the player it asked, only once per token, only as `data:image/...;base64,` and only up to `Config.Limits.maxKB`.

## Config (`shared/config.lua`)
| Setting | Meaning |
|---|---|
| `Config.Defaults` | encoding, quality (0.1 to 1), maxWidth, maxHeight used when a caller gives none. 0 keeps the full size |
| `Config.Limits.timeout` | seconds to wait for the game to answer |
| `Config.Limits.maxKB` | largest picture accepted, in kilobytes of base64 text |
| `Config.Limits.bps` | bytes a second the picture is sent at |
| `Config.Folder` | folder in the resource where `Save` writes (`captures`) |
| `Config.Command` | `/screenshot`: on or off, name, ACEs allowed, cooldown in seconds |
| `Config.LogCommand` | log each `/screenshot` to Discord |

## Exports (server)
- `RequestClientScreenshot(src, options, cb)`: `cb(data, err)`.
- `Save(src, options, cb)`: writes the file in `Config.Folder`. `options.fileName` may use letters, digits, `_` and `-`; otherwise a name with the time is made. `cb(path, err)`, the path is relative to the resource.
- `Upload(src, url, options, cb)`: posts the picture to a Discord webhook (https only) with `options.content` as the text. `cb(ok, status)`.
`options`: `encoding` (`jpg`, `png`, `webp`), `quality`, `maxWidth`, `maxHeight`. Everything is checked and clamped on the server before it is sent to the player.

## Exports (client)
- `Capture(options, cb)`: takes a picture on this client only. `cb(data, err)`.

## Security
- Only the server starts a capture of a player; a token is valid for one answer from one player.
- Webhook addresses are never in a config file: use the convar `rsg_screenshot_webhook`.
- Base64 decoding of a large picture takes the server a moment (about half a second for 1.5 MB), so keep the sizes small; the defaults give a few hundred KB.
- Staff screenshots show everything on the player's screen. Use the command for moderation only. It is logged with the staff member's name.

## Database
None.

## Discord log
Channel `screenshot` (`set rsg_webhook_screenshot "..."`, or the default `rsg_webhook`). Event `capture` (level `admin`): the player, and who took it (`Config.LogCommand`). The picture itself goes only to `rsg_screenshot_webhook`.

## Building `html/capture.js`
The built file is included. To rebuild after changing `build/capture.js`: `cd build && npm install && npm run build`.

## Known limits
- Not tested in game yet.
- A player who blocks the capture page simply does not answer; the staff member sees "no answer".
- Discord webhooks accept pictures up to about 10 MB (the defaults are far below that).
- It does not provide `screenshot-basic`, so it can run next to itschip's screencapture.

## Support
https://buymeacoffee.com/rexshack and https://rexshack.tebex.store

## Notifications (1.1.0)
Messages to the player now use rsg-core's notification system (needs rsg-core 2.11.0 or newer): each one has a type (info, success, warning or error) and, where it helps, an icon, and players can review them with `/notifications` or silence the quiet ones with `/dnd`. No settings or behaviour changed.
