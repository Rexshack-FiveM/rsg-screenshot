-- Takes the picture when the server asks, and for other resources on this client.
local waiting, nextId = {}, 0
local ENCODINGS = { jpg = true, png = true, webp = true }

local function clean(options)
    options = type(options) == 'table' and options or {}
    local D = Config.Defaults
    local enc = ENCODINGS[options.encoding] and options.encoding or D.encoding
    local quality = math.max(0.1, math.min(1.0, tonumber(options.quality) or D.quality))
    local mw = math.max(0, math.min(4096, math.tointeger(tonumber(options.maxWidth)) or D.maxWidth))
    local mh = math.max(0, math.min(4096, math.tointeger(tonumber(options.maxHeight)) or D.maxHeight))
    return { encoding = enc, quality = quality, maxWidth = mw, maxHeight = mh }
end

-- Capture(options, cb): cb(data, err). data is a data: URI (base64) or nil.
local function capture(options, cb)
    nextId = nextId + 1
    local id = nextId
    local req = clean(options)
    req.id = id
    waiting[id] = cb
    SendNUIMessage({ request = req })
    SetTimeout(Config.Limits.timeout * 1000, function()
        if waiting[id] then
            local f = waiting[id]
            waiting[id] = nil
            f(nil, 'timeout')
        end
    end)
end
exports('Capture', capture)

RegisterNUICallback('result', function(data, cb)
    cb(true)
    local f = type(data) == 'table' and waiting[data.id]
    if not f then return end
    waiting[data.id] = nil
    f(type(data.data) == 'string' and data.data or nil, data.err)
end)

-- The server decides when and what: a normal client never starts a capture by itself.
RegisterNetEvent('rsg-screenshot:client:capture', function(token, options)
    if type(token) ~= 'string' then return end
    capture(options, function(data, err)
        TriggerLatentServerEvent('rsg-screenshot:server:result', Config.Limits.bps, token, data or false, err and tostring(err):sub(1, 80) or false)
    end)
end)
