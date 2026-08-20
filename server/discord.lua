Discord = {}

local API_BASE = 'https://discord.com/api/v10'
local MAX_ATTEMPTS = 3

local function authHeaders()
    return {
        ['Authorization'] = 'Bot ' .. Config.Discord.BotToken,
        ['Content-Type'] = 'application/json',
    }
end

-- Wraps PerformHttpRequest with 429 handling: Discord tells us how long to wait via
-- retry_after in the response body, so we honor that instead of guessing a backoff.
local function request(method, endpoint, cb, attempt)
    attempt = attempt or 1

    PerformHttpRequest(API_BASE .. endpoint, function(status, body, _headers)
        if status == 200 then
            local ok, decoded = pcall(json.decode, body)
            cb(ok, ok and decoded or nil, status)
            return
        end

        if status == 429 and attempt < MAX_ATTEMPTS then
            local retryAfter = 1.0
            local ok, decoded = pcall(json.decode, body or '')
            if ok and decoded and decoded.retry_after then
                retryAfter = decoded.retry_after
            end

            SetTimeout(math.ceil(retryAfter * 1000), function()
                request(method, endpoint, cb, attempt + 1)
            end)
            return
        end

        cb(false, nil, status)
    end, method, '', authHeaders())
end

-- Pulls the player's Discord user ID out of their FiveM identifiers. Only present if the
-- player had the Discord desktop client running while connecting.
function Discord.GetIdentifier(source)
    for _, identifier in ipairs(GetPlayerIdentifiers(source)) do
        local discordId = identifier:match('^discord:(%d+)$')
        if discordId then
            return discordId
        end
    end

    return nil
end

-- Returns the role ID list for a guild member. cb(true, roleIds) on success,
-- cb(false, nil, statusCode) if the member couldn't be resolved (left the guild, bad ID, etc).
function Discord.FetchMemberRoles(discordId, cb)
    local endpoint = ('/guilds/%s/members/%s'):format(Config.Discord.GuildId, discordId)

    request('GET', endpoint, function(ok, data, status)
        if not ok or not data then
            cb(false, nil, status)
            return
        end

        cb(true, data.roles or {})
    end)
end

-- Startup sanity check so a bad token/guild ID fails loudly in the console instead of
-- silently never assigning any groups.
function Discord.VerifyToken(cb)
    request('GET', '/users/@me', function(ok, data, status)
        cb(ok and data ~= nil, status)
    end)
end
