Bridge = {}

local ESX
local QBCore

local function getEsx()
    if not ESX then
        ESX = exports['es_extended']:getSharedObject()
    end
    return ESX
end

local function getQbCore()
    if not QBCore then
        QBCore = exports['qb-core']:GetCoreObject()
    end
    return QBCore
end

local function applyEsx(source, _discordId, group)
    local xPlayer = getEsx().GetPlayerFromId(source)
    if not xPlayer then
        return
    end

    xPlayer.setGroup(group)
end

local function applyQbCore(source, _discordId, group)
    local core = getQbCore()

    for _, groupName in ipairs(Groups.All()) do
        if groupName ~= group then
            core.Functions.RemovePermission(source, groupName)
        end
    end

    core.Functions.AddPermission(source, group)
end

-- Shared by standalone and QBox: both are driven by FiveM's native ACE system.
-- Keyed to the Discord identifier when we have one, so the group survives reconnects.
-- Falls back to the session-only player.<source> principal when Discord isn't linked,
-- so Config.DefaultGroup still applies for that connection.
local function applyAce(source, discordId, group)
    local principal = discordId and ('identifier.discord:%s'):format(discordId) or ('player.%s'):format(source)

    for _, groupName in ipairs(Groups.All()) do
        if groupName ~= group then
            ExecuteCommand(('remove_principal %s group.%s'):format(principal, groupName))
        end
    end

    ExecuteCommand(('add_principal %s group.%s'):format(principal, group))
end

local appliers = {
    esx = applyEsx,
    qbcore = applyQbCore,
    qbox = applyAce,
    standalone = applyAce,
}

function Bridge.Apply(framework, source, discordId, group)
    local applier = appliers[framework]
    if not applier then
        return
    end

    applier(source, discordId, group)
end
