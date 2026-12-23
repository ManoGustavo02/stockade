-- Stockade: permissions. Praetor, SAM or ULX when one is running, then any CAMI admin mod, then plain user groups.
SK = SK or {}

SK.Perms = {
    host = {name = "Stockade - Host matches", def = "admin", desc = "Set up, start and end Stockade matches"},
    edit = {name = "Stockade - Edit scenarios", def = "admin", desc = "Use the Stockade scenario editor"},
    settings = {name = "Stockade - Server settings", def = "superadmin", desc = "Change Stockade server settings"},
}
SK.PermOrder = {"host", "edit", "settings"}
SK.RankLevels = {user = 1, admin = 2, superadmin = 3}

local registered = {}
function SK.RegisterPerms()
    for _, key in ipairs(SK.PermOrder) do
        local p = SK.Perms[key]
        local min = (SK.Config and SK.Config.ranks and SK.Config.ranks[key]) or p.def
        if CAMI and CAMI.RegisterPrivilege and not registered["cami" .. key] then
            registered["cami" .. key] = true
            CAMI.RegisterPrivilege({Name = p.name, MinAccess = min == "user" and "user" or min, Description = p.desc})
        end
        local praetor = Praetor and Praetor.Has
        if SERVER and not praetor and sam and sam.permissions and sam.permissions.add and not registered["sam" .. key] then
            registered["sam" .. key] = true
            pcall(sam.permissions.add, p.name, "Stockade", min)
        end
        if SERVER and not praetor and ULib and ULib.ucl and ULib.ucl.registerAccess and not registered["ulx" .. key] then
            registered["ulx" .. key] = true
            local lvl = (min == "superadmin" and ULib.ACCESS_SUPERADMIN) or (min == "admin" and ULib.ACCESS_ADMIN) or ULib.ACCESS_ALL
            pcall(ULib.ucl.registerAccess, p.name, lvl, p.desc, "Stockade")
        end
    end
end
hook.Add("Initialize", "Stockade_Perms", function() SK.RegisterPerms() end)
hook.Add("InitPostEntity", "Stockade_Perms", function() SK.RegisterPerms() end)

-- which system decides (shown in the settings screen). Praetor answers SAM and ULX calls for other addons,
-- so it has to be asked about first.
function SK.PermSystem()
    if Praetor and Praetor.Has then return "Praetor" end
    if sam and sam.permissions then return "SAM" end
    if ULib and ULib.ucl then return "ULX" end
    if CAMI and CAMI.GetPrivilege and CAMI.GetUsergroups then
        local n = 0
        for _ in pairs(CAMI.GetUsergroups() or {}) do n = n + 1 end
        if n > 3 then return "CAMI" end
    end
    return "groups"
end

local function byGroup(ply, min)
    local need = SK.RankLevels[min] or 2
    local have = 1
    if ply:IsSuperAdmin() then have = 3 elseif ply:IsAdmin() then have = 2 end
    return have >= need
end

function SK.Can(ply, key)
    if not IsValid(ply) then return true end -- console
    local p = SK.Perms[key]
    if not p then return false end
    if game.SinglePlayer() or ply:IsListenServerHost() then return true end
    local min = (SK.Config and SK.Config.ranks and SK.Config.ranks[key]) or p.def
    local sys = SK.PermSystem()
    if sys == "SAM" and ply.HasPermission then
        local ok, res = pcall(ply.HasPermission, ply, p.name)
        if ok and res ~= nil then return res and true or false end
    end
    if sys == "ULX" and ULib.ucl.query and SERVER then
        local ok, res = pcall(ULib.ucl.query, ply, p.name, true)
        if ok and res ~= nil then return res and true or false end
    end
    if CAMI and CAMI.PlayerHasAccess and (sys == "CAMI" or sys == "Praetor") then
        local got
        local ok = pcall(CAMI.PlayerHasAccess, ply, p.name, function(b) got = b end)
        if ok and got ~= nil then return got end
    end
    return byGroup(ply, min)
end
