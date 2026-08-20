local Framework

local function log(message)
    print(('[md_discord] %s'):format(message))
end

local function debugLog(message)
    if Config.Debug then
        log(message)
    end
end

local function isConfigured()
    return Config.Discord.BotToken ~= '' and Config.Discord.BotToken ~= 'YOUR_BOT_TOKEN_HERE'
        and Config.Discord.GuildId ~= '' and Config.Discord.GuildId ~= 'YOUR_GUILD_ID_HERE'
end

local function detectFramework()
    if Config.Framework ~= 'auto' then
        return Config.Framework
    end

    if GetResourceState('es_extended') == 'started' then
        return 'esx'
    elseif GetResourceState('qbx_core') == 'started' then
        return 'qbox'
    elseif GetResourceState('qb-core') == 'started' then
        return 'qbcore'
    end

    return 'standalone'
end

-- Assumes the default FiveM "chat" resource, whose built-in template bolds/colors args[1]
-- and leaves args[2] in its normal (white) text color.
local function notifyGroup(source, group)
    TriggerClientEvent('chat:addMessage', source, {
        color = { 255, 0, 0 },
        multiline = true,
        args = { '[ ! ]', ('You have loaded in with the group: %s'):format(group) },
    })
end

-- Resolves and applies a player's group. Safe to call for any already-connected player
-- (join, periodic resync, manual command) since it only needs a stable server id.
-- notify (optional) sends the "loaded in with group X" chat message, only meant for
-- the initial join sync, not periodic resyncs or manual admin resyncs.
local function syncPlayer(source, notify)
    local discordId = Discord.GetIdentifier(source)

    if not discordId then
        debugLog(('player %s has no linked Discord identifier, applying default group'):format(source))
        Bridge.Apply(Framework, source, nil, Config.DefaultGroup)
        if notify then
            notifyGroup(source, Config.DefaultGroup)
        end
        return
    end

    Discord.FetchMemberRoles(discordId, function(ok, roleIds)
        local group = Config.DefaultGroup

        if ok then
            group = Groups.Resolve(roleIds)
        else
            debugLog(('failed to fetch Discord roles for %s, applying default group'):format(discordId))
        end

        debugLog(('player %s (discord %s) -> group %s'):format(source, discordId, group))
        Bridge.Apply(Framework, source, discordId, group)
        if notify then
            notifyGroup(source, group)
        end
    end)
end

-- Standalone has no framework "player loaded" event to hook, so the sync happens during
-- playerConnecting instead: defer the connection, wait for the Discord lookup, then let
-- them in. If they have no Discord identifier yet there is nothing safe to key an ACE
-- principal to at this stage, so it's left for the periodic resync once they have a
-- final server id.
local function bindStandaloneConnecting()
    AddEventHandler('playerConnecting', function(_playerName, _setKickReason, deferrals)
        local src = source
        local discordId = Discord.GetIdentifier(src)

        if not discordId then
            debugLog(('player %s connecting with no linked Discord, skipping'):format(src))
            return
        end

        deferrals.defer()
        Wait(0)
        deferrals.update('Checking your Discord roles...')

        local finished = false
        local resolvedGroup = Config.DefaultGroup

        Discord.FetchMemberRoles(discordId, function(ok, roleIds)
            if ok then
                resolvedGroup = Groups.Resolve(roleIds)
            end
            finished = true
        end)

        while not finished do
            Wait(0)
        end

        Bridge.Apply('standalone', src, discordId, resolvedGroup)
        deferrals.done()

        -- The chat resource hasn't started on the client yet at this point in the connection
        -- sequence, so the notification can't be sent immediately. This delay is best-effort,
        -- not a guarantee, since standalone has no reliable "client fully loaded" event to hook.
        SetTimeout(5000, function()
            notifyGroup(src, resolvedGroup)
        end)
    end)
end

local function bindFrameworkEvents()
    if Framework == 'esx' then
        AddEventHandler('esx:playerLoaded', function(playerId)
            syncPlayer(playerId, true)
        end)
    elseif Framework == 'qbcore' or Framework == 'qbox' then
        -- QBox still fires QBCore:Server:PlayerLoaded for compatibility, so both
        -- frameworks share this hook. The applied group differs in bridge.lua.
        AddEventHandler('QBCore:Server:PlayerLoaded', function(Player)
            syncPlayer(Player.PlayerData.source, true)
        end)
    else
        bindStandaloneConnecting()
    end
end

local function startResyncLoop()
    if Config.SyncInterval <= 0 then
        return
    end

    CreateThread(function()
        while true do
            Wait(Config.SyncInterval * 60000)

            for _, playerId in ipairs(GetPlayers()) do
                syncPlayer(tonumber(playerId))
            end
        end
    end)
end

local function registerCommands()
    RegisterCommand('discordsync', function(source, args)
        local targetId = tonumber(args[1]) or source

        if targetId == 0 then
            log('usage: discordsync <server id>')
            return
        end

        syncPlayer(targetId)
    end, true)
end

local function start()
    if not isConfigured() then
        log('Config.Discord.BotToken / GuildId are not set, resource will not start. Edit config.lua first.')
        return
    end

    Framework = detectFramework()
    log(('framework detected: %s'):format(Framework))

    Discord.VerifyToken(function(valid)
        if not valid then
            log('could not authenticate with Discord, check Config.Discord.BotToken and Config.Discord.GuildId')
            return
        end

        log('Discord bot token verified, syncing is active')
        bindFrameworkEvents()
        startResyncLoop()
        registerCommands()
    end)
end

start()
