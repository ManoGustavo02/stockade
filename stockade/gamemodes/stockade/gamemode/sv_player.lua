-- Stockade: the commanders themselves. Hidden while commanding, on foot while walking the field.
SK = SK or {}
local L = SK.Lobby

local MODELS = {"models/player/group01/male_02.mdl", "models/player/group01/male_07.mdl", "models/player/group01/female_02.mdl",
    "models/player/group01/male_04.mdl", "models/player/group01/female_04.mdl"}

function GM:PlayerInitialSpawn(ply)
    ply.SKMode = "command"
end

function GM:PlayerLoadout(ply)
    ply:StripWeapons()
    return true
end

-- Nobody carries anything here: no weapons, no ammunition, nothing off the ground. The gamemode says no, and so
-- does a hook of its own; what another addon hands over all the same is gone a moment later.
function GM:PlayerCanPickupWeapon() return false end
function GM:PlayerCanPickupItem() return false end
function GM:AllowPlayerPickup() return false end
local function no() return false end
for _, what in ipairs({"PlayerCanPickupWeapon", "PlayerCanPickupItem", "AllowPlayerPickup"}) do hook.Add(what, "Stockade_BareHands", no) end

local function bareHands(ply)
    if not IsValid(ply) then return end
    if #ply:GetWeapons() > 0 then ply:StripWeapons() end
    if next(ply:GetAmmo()) then ply:RemoveAllAmmo() end
end
hook.Add("WeaponEquip", "Stockade_BareHands", function(_, ply) timer.Simple(0, function() bareHands(ply) end) end)
timer.Create("Stockade_BareHands", 0.5, 0, function()
    for _, p in ipairs(player.GetAll()) do bareHands(p) end
end)

function GM:PlayerSetModel(ply)
    local idx = (tonumber(ply:SteamID64() or "0") or 0) % #MODELS + 1
    ply:SetModel(MODELS[idx] or MODELS[1])
end

function GM:PlayerSpawn(ply, transition)
    player_manager.SetPlayerClass(ply, "player_default")
    self:PlayerSetModel(ply)
    self:PlayerLoadout(ply)
    ply:SetupHands()
    ply:GodEnable()
    ply:SetCustomCollisionCheck(true)
    ply:SetAvoidPlayers(false)
    ply:AllowFlashlight(true)
    ply.SKHome, ply.SKSpawnAt = nil, CurTime()
    timer.Simple(0, function() if IsValid(ply) then SK.PlaceCommander(ply) end end)
end

-- commanders never block each other or the camera
function GM:ShouldCollide(a, b)
    if a:IsPlayer() and b:IsPlayer() then return false end
    return true
end

local function fieldPoint(fx, fy)
    local M = SK.M
    if not M then return nil end
    local G = M.G
    return Vector(G.ox + fx * SK.CELL, G.oy + fy * SK.CELL, G:Height(fx, fy) + 4)
end

local function inMatch() return L.phase == "match" and SK.M ~= nil end

-- frozen or jailed by the staff: no orders, no changing views until they are let go
function SK.Held(ply)
    if ply:IsFrozen() or ply.PraetorJail or ply.jail then return true end
    if ply.sam_get_nwvar then
        local ok, j = pcall(ply.sam_get_nwvar, ply, "jailed")
        if ok and j then return true end
    end
    return hook.Run("StockadeHeld", ply) == true
end

-- on foot a commander is the size of the troops they command, so the field looks right from the ground
local function bodySize(ply, small)
    if small then
        ply:SetHull(SK.WALK.mins, SK.WALK.maxs)
        ply:SetHullDuck(SK.WALK.mins, SK.WALK.duck)
        ply:SetViewOffset(Vector(0, 0, SK.WALK.eye))
        ply:SetViewOffsetDucked(Vector(0, 0, SK.WALK.eyeDuck))
        ply:SetWalkSpeed(SK.WALK.walk)
        ply:SetSlowWalkSpeed(SK.WALK.slow)
        ply:SetRunSpeed(SK.WALK.run)
        ply:SetJumpPower(SK.WALK.jump)
        ply:SetStepSize(SK.WALK.step)
    else
        ply:ResetHull()
        ply:SetViewOffset(Vector(0, 0, 64))
        ply:SetViewOffsetDucked(Vector(0, 0, 28))
        ply:SetWalkSpeed(200)
        ply:SetSlowWalkSpeed(100)
        ply:SetRunSpeed(320)
        ply:SetJumpPower(200)
        ply:SetStepSize(18)
    end
end

local function tellMode(ply)
    -- everyone learns who is out on the field (their figure is drawn there)
    ply:SetNWString("SKMode", inMatch() and (ply.SKMode or "command") or "lobby")
    net.Start("sk_mode")
    net.WriteString(ply.SKMode or "command")
    net.Send(ply)
end

local function show(ply, on)
    ply:SetNoDraw(not on)
    ply:DrawShadow(on)
    ply:SetNotSolid(not on)
end

-- put the player where their mode wants them. stay = leave them where they stand
function SK.PlaceCommander(ply, stay)
    if not IsValid(ply) or not ply:Alive() then return end
    local M = SK.M
    local playing = inMatch()
    local col = Vector(0.8, 0.8, 0.8)
    local f = SK.FactionOf(ply)
    if playing and f then
        local c = SK.COLORS[M.factions[f].col]
        col = Vector(c[1] / 255, c[2] / 255, c[3] / 255)
    end
    ply:SetPlayerColor(col)
    ply.SKHome = nil
    if ply.SKMode == "walk" and playing then
        ply:SetMoveType(MOVETYPE_WALK)
        show(ply, true)
        bodySize(ply, true)
        if not stay then
            local F = f and M.factions[f]
            local spot
            if ply.SKWalkAt then spot = SK.WalkSpot(ply.SKWalkAt[1], ply.SKWalkAt[2]) end
            if not spot and F then spot = SK.WalkSpot(F.start[1], F.start[2] + 4.5) end
            if not spot then spot = SK.WalkSpot(M.G.W / 2, M.G.H / 2) end
            if spot then ply:SetPos(spot) end
            ply:SetLocalVelocity(Vector(0, 0, 0))
        end
    elseif playing then
        -- commanding: the body waits out of sight, above the place the camera looks at
        ply:SetMoveType(MOVETYPE_NOCLIP)
        ply:SetLocalVelocity(Vector(0, 0, 0))
        show(ply, false)
        bodySize(ply, false)
        -- a map's or an addon's camera left behind would show its own picture instead of the field from above
        if ply:GetViewEntity() ~= ply then ply:SetViewEntity(ply) end
        local F = f and M.factions[f]
        local p = F and fieldPoint(F.start[1], F.start[2]) or fieldPoint(M.G.W / 2, M.G.H / 2)
        if p then
            ply:SetPos(p + Vector(0, 0, 120))
            ply.SKHome = ply:GetPos()
        end
    else
        -- lobby: walk around normally
        ply:SetMoveType(MOVETYPE_WALK)
        show(ply, true)
        bodySize(ply, false)
    end
    tellMode(ply)
end

-- open ground next to the wanted cell, never inside a building or a rock
function SK.WalkSpot(fx, fy)
    local M = SK.M
    if not M then return nil end
    local G = M.G
    local bx, by = math.Clamp(math.floor(fx), 0, G.W - 1), math.Clamp(math.floor(fy), 0, G.H - 1)
    for r = 0, 14 do
        for dy = -r, r do
            for dx = -r, r do
                if math.max(math.abs(dx), math.abs(dy)) == r then
                    local i = G:Idx(bx + dx, by + dy)
                    if i and not SK.Solid(G.ter[i]) and G.occ[i] == 0 then
                        return fieldPoint(bx + dx + 0.5, by + dy + 0.5)
                    end
                end
            end
        end
    end
    return fieldPoint(fx, fy)
end

net.Receive("sk_mode", function(_, ply)
    local want = net.ReadString()
    local fx, fy = net.ReadFloat(), net.ReadFloat()
    if want ~= "walk" and want ~= "command" then return end
    if SK.Held(ply) then SK.Notice(ply, "n_held") return end
    if want == "walk" and not SK.Config.walkMode then
        SK.Notice(ply, "n_walk_off")
        return
    end
    -- nan never compares equal to itself
    if fx ~= fx or fy ~= fy then return end
    ply.SKMode = want
    ply.SKWalkAt = (fx > 0 or fy > 0) and {fx, fy} or nil
    SK.PlaceCommander(ply)
    if want == "walk" and inMatch() and SK.FactionOf(ply) then SK.Notice(ply, "n_onfoot") end
end)

-- The staff can move a commander like anyone else (goto, bring, jail, a teleport from any admin mod): whoever
-- they put next to somebody standing on the field, or hold, stands there on foot. Anything else that moves the
-- hidden body (the map, a spawn point, another addon) is no reason to take the view from above away: the body
-- simply stays hidden, and follows the camera again a moment later.
local function takenAway(p)
    if SK.Held(p) then return true end
    if CurTime() - (p.SKSpawnAt or -9) < 3 then return false end
    for _, q in ipairs(player.GetAll()) do
        if q ~= p and q:Alive() and not q:GetNoDraw() and q:GetPos():DistToSqr(p:GetPos()) < 260 * 260 then return true end
    end
    return false
end

timer.Create("Stockade_Bodies", 0.3, 0, function()
    if not inMatch() then return end
    for _, p in ipairs(player.GetHumans()) do
        if p:Alive() and p.SKMode ~= "walk" and p.SKHome and p:GetObserverMode() == OBS_MODE_NONE and not p:InVehicle() then
            local away = p:GetPos():DistToSqr(p.SKHome) > 170 * 170
            if away and takenAway(p) then
                p.SKMode = "walk"
                SK.PlaceCommander(p, true)
                SK.Notice(p, "n_moved")
            elseif away then
                p.SKHome = p:GetPos()
                p:SetMoveType(MOVETYPE_NOCLIP)
                p:SetLocalVelocity(Vector(0, 0, 0))
                show(p, false)
            elseif p:GetMoveType() ~= MOVETYPE_NOCLIP or not p:GetNoDraw() then
                p:SetMoveType(MOVETYPE_NOCLIP)
                show(p, false)
            end
        end
    end
end)

-- the team chat key speaks to your allies. It is the game's own chat, so mutes, filters and logs of any
-- admin addon keep working on it.
function GM:PlayerCanSeePlayersChat(text, teamOnly, listener, speaker)
    if not teamOnly or not IsValid(speaker) or not IsValid(listener) or listener == speaker then return true end
    local M = SK.M
    local f, g = SK.FactionOf(speaker), SK.FactionOf(listener)
    if not (inMatch() and M) then return true end
    -- those watching talk among themselves
    if not f or not g then return f == g end
    return f == g or not M:Enemy(f, g)
end

-- Voice. "Everyone": the whole server hears the whole server. "Allies only": during a match you hear your own
-- realm and its allies, never the enemy; those watching talk among themselves and hear everyone, but nobody
-- still playing hears them. Admin addons that mute someone answer first through their own hook.
function GM:PlayerCanHearPlayersVoice(listener, talker)
    if not IsValid(listener) or not IsValid(talker) or listener == talker then return true, false end
    local M = SK.M
    local mode = (M and M.set and M.set.voice) or (L.set and L.set.voice) or "all"
    if mode ~= "allies" or not (inMatch() and M) then return true, false end
    local f, g = SK.FactionOf(talker), SK.FactionOf(listener)
    local fa, ga = f and M.factions[f] and M.factions[f].alive, g and M.factions[g] and M.factions[g].alive
    if not ga then return true, false end           -- out of the game: hears everyone
    if not fa then return false, false end           -- the fallen cannot whisper to those still playing
    return f == g or not M:Enemy(f, g), false
end

-- With no admin addon on the server, the game's own admins can still go to someone, bring them, hold them
-- and send them out. With one, this stays silent: that addon does the work.
net.Receive("sk_admin", function(_, ply)
    local op, t, why = net.ReadString(), net.ReadEntity(), net.ReadString()
    local sys = SK.PermSystem()
    if (sys ~= "groups" and sys ~= "CAMI") or not ply:IsAdmin() then return end
    if not IsValid(t) or not t:IsPlayer() or t == ply or (t:IsSuperAdmin() and not ply:IsSuperAdmin()) then return end
    if op == "goto" or op == "bring" then
        local a, b = ply, t
        if op == "bring" then a, b = t, ply end
        a:SetPos(b:GetPos() + Angle(0, b:EyeAngles().y, 0):Forward() * 70 + Vector(0, 0, 4))
        if inMatch() and a.SKMode ~= "walk" then a.SKMode = "walk" SK.PlaceCommander(a, true) end
    elseif op == "freeze" then
        t:Freeze(not t:IsFrozen())
        SK.Notice(t, t:IsFrozen() and "n_frozen" or "n_unfrozen")
    elseif op == "kick" then
        t:Kick(string.sub(why ~= "" and why or "Kicked by an admin", 1, 120))
    end
end)

-- F1..F4 open the gamemode's screens
local function openScreen(ply, which)
    net.Start("sk_notice")
    net.WriteString("@open:" .. which)
    net.WriteUInt(0, 4)
    net.Send(ply)
end
function GM:ShowHelp(ply) openScreen(ply, "lobby") end
function GM:ShowTeam(ply) openScreen(ply, "mode") end
function GM:ShowSpare1(ply) openScreen(ply, "editor") end
function GM:ShowSpare2(ply) openScreen(ply, "settings") end

-- noclip commanders do not need to move by themselves while commanding
hook.Add("StartCommand", "Stockade_Freeze", function(ply, cmd)
    if ply.SKMode ~= "walk" and L.phase == "match" and ply:GetObserverMode() == OBS_MODE_NONE then
        cmd:ClearMovement()
        cmd:ClearButtons()
    end
end)

function GM:PlayerDeathThink(ply)
    if CurTime() > (ply.NextSpawnTime or 0) then ply:Spawn() end
    return true
end

function GM:GetFallDamage() return 0 end

---------------------------------------------------------------- server settings screen

net.Receive("sk_cfg", function(_, ply)
    local op = net.ReadString()
    if op == "get" then
        if not SK.Can(ply, "settings") then return end
        local t = table.Copy(SK.Config)
        t.system = SK.PermSystem()
        SK.SendBig("cfg", t, ply)
        return
    end
    if op == "set" then
        if not SK.Can(ply, "settings") then SK.Notice(ply, "n_no_perm") return end
        local len = net.ReadUInt(16)
        local d = util.JSONToTable(net.ReadData(len) or "") or {}
        local C = SK.Config
        if type(d.ranks) == "table" then
            for k, v in pairs(d.ranks) do
                if SK.Perms[k] and SK.RankLevels[v] then C.ranks[k] = v end
            end
        end
        for _, k in ipairs({"openHost", "aiTakeover", "walkMode"}) do
            if d[k] ~= nil then C[k] = d[k] and true or false end
        end
        if d.maxField then C.maxField = math.Clamp(math.floor(tonumber(d.maxField) or 256), 48, SK.MAX_FIELD) end
        if d.fieldMode == "whole" or d.fieldMode == "open" then
            if C.fieldMode ~= d.fieldMode then SK.ForgetField() end
            C.fieldMode = d.fieldMode
        end
        if d.tags == "auto" or d.tags == "on" or d.tags == "off" then C.tags = d.tags end
        if d.maxRealms then C.maxRealms = math.Clamp(math.floor(tonumber(d.maxRealms) or SK.MAX_REALMS), 2, SK.MAX_REALMS) end
        if d.autoReturn then C.autoReturn = math.Clamp(math.floor(tonumber(d.autoReturn) or 90), 10, 600) end
        if d.forgetField then SK.ForgetField() end
        SK.SaveConfig()
        SK.Notice(ply, "n_saved")
        SK.LobbyChanged()
    end
end)
