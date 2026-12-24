-- Asks a player's game for a picture and hands it to the caller, a file or a Discord webhook.
local core = exports['rsg-core']
local pending = {} -- token -> { src, cb, done }
local stamps = {}  -- admin src -> last command time
local counter = 0

local ENCODINGS = { jpg = 'image/jpeg', png = 'image/png', webp = 'image/webp' }
local EXT = { ['image/jpeg'] = 'jpg', ['image/png'] = 'png', ['image/webp'] = 'webp' }

---------------------------------------------------------------- base64
local B64 = {}
do
    local chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/'
    for i = 1, #chars do B64[chars:byte(i)] = i - 1 end
end

local function b64decode(s)
    s = s:gsub('[^%w%+/]', '')
    local out, n = {}, 0
    for i = 1, #s - 3, 4 do
        local a, b, c, d = s:byte(i, i + 3)
        local v = B64[a] * 262144 + B64[b] * 4096 + B64[c] * 64 + B64[d]
        n = n + 1
        out[n] = string.char(v // 65536, (v // 256) % 256, v % 256)
    end
    local rest = #s % 4
    if rest >= 2 then
        local a, b = s:byte(#s - rest + 1, #s - rest + 2)
        local c = rest == 3 and s:byte(#s) or nil
        local v = B64[a] * 262144 + B64[b] * 4096 + (c and B64[c] * 64 or 0)
        n = n + 1
        out[n] = rest == 3 and string.char(v // 65536, (v // 256) % 256) or string.char(v // 65536)
    end
    return table.concat(out)
end

---------------------------------------------------------------- options
local function cleanOptions(o)
    o = type(o) == 'table' and o or {}
    local D = Config.Defaults
    return {
        encoding = ENCODINGS[o.encoding] and o.encoding or D.encoding,
        quality = math.max(0.1, math.min(1.0, tonumber(o.quality) or D.quality)),
        maxWidth = math.max(0, math.min(4096, math.tointeger(tonumber(o.maxWidth)) or D.maxWidth)),
        maxHeight = math.max(0, math.min(4096, math.tointeger(tonumber(o.maxHeight)) or D.maxHeight)),
    }
end

---------------------------------------------------------------- requesting
local function finish(token, data, err)
    local p = pending[token]
    if not p or p.done then return end
    p.done = true
    pending[token] = nil
    p.cb(data, err)
end

-- RequestClientScreenshot(src, options, cb): cb(data, err). data is a data: URI string, or nil with err one of
-- 'offline', 'timeout', 'dropped', 'too_big', 'invalid' or a message from the game.
local function request(src, options, cb)
    src = tonumber(src)
    if type(cb) ~= 'function' then return false end
    if not src or not GetPlayerName(src) then cb(nil, 'offline') return false end
    counter = counter + 1
    local token = ('%x%x%08x'):format(os.time(), counter, math.random(0, 0x7fffffff))
    pending[token] = { src = src, cb = cb }
    TriggerClientEvent('rsg-screenshot:client:capture', src, token, cleanOptions(options))
    SetTimeout((Config.Limits.timeout + 5) * 1000, function() finish(token, nil, 'timeout') end)
    return true
end
exports('RequestClientScreenshot', request)

RegisterNetEvent('rsg-screenshot:server:result', function(token, data, err)
    local src = source
    local p = type(token) == 'string' and pending[token]
    if not p or p.src ~= src then return end -- nothing was asked of this player
    if type(data) ~= 'string' then return finish(token, nil, type(err) == 'string' and err or 'invalid') end
    if #data > Config.Limits.maxKB * 1024 then return finish(token, nil, 'too_big') end
    if not data:match('^data:image/%a+;base64,') then return finish(token, nil, 'invalid') end
    finish(token, data)
end)

local function drop(src)
    stamps[src] = nil
    for token, p in pairs(pending) do if p.src == src then finish(token, nil, 'dropped') end end
end
AddEventHandler('playerDropped', function() drop(source) end)
AddEventHandler('rsg-core:server:playerUnloaded', drop)

---------------------------------------------------------------- split a data URI
local function split(data)
    local mime, body = data:match('^data:(image/%a+);base64,(.+)$')
    if not mime or not EXT[mime] then return nil end
    return mime, b64decode(body)
end

---------------------------------------------------------------- saving
-- Save(src, options, cb): options.fileName (letters, digits, _ and -) is optional. cb(path, err); path is relative to this resource.
local function save(src, options, cb)
    local name = type(options) == 'table' and options.fileName
    request(src, options, function(data, err)
        if not data then return cb(nil, err) end
        local mime, bytes = split(data)
        if not mime then return cb(nil, 'invalid') end
        if type(name) ~= 'string' or not name:match('^[%w_%-]+$') or #name > 60 then name = ('shot_%d_%d'):format(os.time(), math.random(1000, 9999)) end
        local path = ('%s/%s.%s'):format(Config.Folder, name, EXT[mime])
        if not SaveResourceFile(GetCurrentResourceName(), path, bytes, #bytes) then return cb(nil, 'save') end
        cb(path)
    end)
end
exports('Save', save)

---------------------------------------------------------------- Discord webhook
local function multipart(fields, fileName, mime, bytes)
    local boundary = ('rsg%x%x'):format(os.time(), math.random(0, 0x7fffffff))
    local parts = {}
    for name, value in pairs(fields) do
        parts[#parts + 1] = ('--%s\r\nContent-Disposition: form-data; name="%s"\r\n\r\n%s\r\n'):format(boundary, name, value)
    end
    parts[#parts + 1] = ('--%s\r\nContent-Disposition: form-data; name="files[0]"; filename="%s"\r\nContent-Type: %s\r\n\r\n'):format(boundary, fileName, mime)
    parts[#parts + 1] = bytes
    parts[#parts + 1] = ('\r\n--%s--\r\n'):format(boundary)
    return table.concat(parts), 'multipart/form-data; boundary=' .. boundary
end

-- Upload(src, webhookUrl, options, cb): options.content is the text that goes with the picture. cb(ok, status). Only https addresses are used.
local function upload(src, url, options, cb)
    cb = type(cb) == 'function' and cb or function() end
    if type(url) ~= 'string' or not url:match('^https://') then return cb(false, 'no_webhook') end
    local content = type(options) == 'table' and tostring(options.content or ''):sub(1, 1800) or ''
    request(src, options, function(data, err)
        if not data then return cb(false, err) end
        local mime, bytes = split(data)
        if not mime then return cb(false, 'invalid') end
        local body, contentType = multipart({ payload_json = json.encode({ content = content, allowed_mentions = { parse = {} } }) }, 'screenshot.' .. EXT[mime], mime, bytes)
        PerformHttpRequest(url, function(status) cb(status >= 200 and status < 300, status) end, 'POST', body, { ['Content-Type'] = contentType })
    end)
end
exports('Upload', upload)

---------------------------------------------------------------- /screenshot
local function reply(src, text, kind)
    if src == 0 then print('[rsg-screenshot] ' .. text) else exports['rsg-core']:Notify(src, text, kind or 'info') end
end

local function allowed(src)
    if src == 0 then return true end
    for _, ace in ipairs(Config.Command.aces) do if IsPlayerAceAllowed(src, ace) then return true end end
    return false
end

local function reason(err)
    local key = 'err_' .. tostring(err)
    local text = L(key)
    return text ~= key and text or tostring(err)
end

if Config.Command.enabled then
    RegisterCommand(Config.Command.name, function(src, args)
        if not allowed(src) then return reply(src, L('shot_denied'), 'error') end
        local target = tonumber(args[1])
        if not target then return reply(src, L('shot_usage', Config.Command.name), 'warn') end
        if not GetPlayerName(target) then return reply(src, L('shot_offline', args[1]), 'warn') end
        local now = os.time()
        if src ~= 0 and stamps[src] and now - stamps[src] < Config.Command.cooldown then return reply(src, L('shot_cooldown'), 'warn') end
        stamps[src] = now
        local name = GetPlayerName(target)
        reply(src, L('shot_working', name))
        local admin = src == 0 and 'console' or GetPlayerName(src)
        local url = GetConvar('rsg_screenshot_webhook', '')
        local function done(ok, detail)
            if not ok then return reply(src, L('shot_failed', name, reason(detail)), 'error') end
            reply(src, url ~= '' and L('shot_sent', name) or L('shot_saved', name, tostring(detail)), 'success')
            if Config.LogCommand then
                core:Log('screenshot', 'capture', { src = src ~= 0 and src or nil, target = target, title = 'Screenshot taken', level = 'admin',
                    fields = { { name = 'Player', value = ('%s (id %d)'):format(name, target) }, { name = 'By', value = admin } } })
            end
        end
        if url ~= '' then
            upload(target, url, { content = ('Screenshot of %s (id %d) taken by %s'):format(name, target, admin) }, done)
        else
            save(target, {}, function(path, err) done(path ~= nil, path or err) end)
        end
    end, false)
end
