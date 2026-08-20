Config = {}

-- 'esx', 'qbcore', 'qbox' or 'standalone'
Config.Framework = 'auto'

Config.Discord = {
    -- Bot token from the Discord Developer Portal. The bot only needs to be a member of your
    -- server, no privileged intents required.
    BotToken = 'YOUR_BOT_TOKEN_HERE',
    -- The Discord server (guild) ID
    GuildId = 'YOUR_GUILD_ID_HERE',
}

-- Which Discord role gives which in-game group. Checked top to bottom, first match wins,
-- so put your highest ranking roles first. Role IDs, not role names.
Config.RoleGroups = {
    { role = 'ROLE_ID_HERE', group = 'admin' },
    { role = 'ROLE_ID_HERE', group = 'moderator' },
}

-- Group applied when a player has none of the roles above, or has no Discord linked at all.
Config.DefaultGroup = 'user'

-- How often (in minutes) online players get re-checked against Discord, in case their
-- roles change while they're connected. Set to 0 to only sync on join.
Config.SyncInterval = 15

Config.Debug = false
