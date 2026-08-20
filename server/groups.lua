Groups = {}

local allGroups

-- Resolves a player's Discord role IDs to a single in-game group, using Config.RoleGroups
-- in order (first match wins) and falling back to Config.DefaultGroup.
function Groups.Resolve(roleIds)
    local roleSet = {}
    for _, id in ipairs(roleIds) do
        roleSet[id] = true
    end

    for _, entry in ipairs(Config.RoleGroups) do
        if roleSet[entry.role] then
            return entry.group
        end
    end

    return Config.DefaultGroup
end

-- Every group name referenced anywhere in the config, deduplicated. Bridges use this to know
-- which groups to strip from a player before applying the newly resolved one.
function Groups.All()
    if allGroups then
        return allGroups
    end

    local seen = { [Config.DefaultGroup] = true }
    allGroups = { Config.DefaultGroup }

    for _, entry in ipairs(Config.RoleGroups) do
        if not seen[entry.group] then
            seen[entry.group] = true
            allGroups[#allGroups + 1] = entry.group
        end
    end

    return allGroups
end
