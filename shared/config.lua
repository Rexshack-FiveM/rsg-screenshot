Config = {}

-- Defaults used when the caller gives no option. encoding: 'jpg', 'png' or 'webp'. quality 0.1 to 1 (jpg and webp only).
-- maxWidth and maxHeight shrink a bigger picture, keeping its shape; 0 keeps the full size.
Config.Defaults = { encoding = 'jpg', quality = 0.85, maxWidth = 1280, maxHeight = 720 }

-- timeout: seconds to wait for the player's game to answer. maxKB: largest picture accepted (base64 text), anything bigger is refused.
-- bps: bytes a second the picture is sent to the server at (a latent event, so it does not stall other traffic).
Config.Limits = { timeout = 20, maxKB = 4096, bps = 262144 }

-- Folder inside this resource where Save puts pictures. It must exist (it ships with the resource).
Config.Folder = 'captures'

-- /screenshot [player id]: staff only. The picture goes to the webhook in the convar rsg_screenshot_webhook (set in server.cfg, never here),
-- or into Config.Folder when no webhook is set. Every use is logged to the Discord admin log (channel 'screenshot').
Config.Command = { enabled = true, name = 'screenshot', aces = { 'rsg.admin', 'rsg.mod' }, cooldown = 5 }
Config.LogCommand = true
