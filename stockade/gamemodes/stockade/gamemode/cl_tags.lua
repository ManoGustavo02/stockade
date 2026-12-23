-- Stockade: the tag over a commander's head. Most servers already have one (Praetor, a nametag addon...),
-- and two tags on the same head help nobody: this one looks for another first and steps aside for it.
-- The server's settings can also force it on or off.
SK = SK or {}
SK.Tags = SK.Tags or {}
local TG = SK.Tags
local UI = SK.UI
local C = SK.C
local S = UI.S
local T = function(...) return SK.T(...) end
local max, floor = math.max, math.floor

-- names other addons give to the hooks that draw a tag over a player
local WORDS = {"overhead", "over_head", "nametag", "name_tag", "nameplate", "name_plate", "playertag", "player_tag", "headtag",
    "head_tag", "headname", "head_name", "abovehead", "above_head", "playernames", "player_names", "3d2dname", "drawname"}
-- PostPlayerDraw is left out on purpose: commanders are drawn as kings, the game never gets to it here
local PLACES = {"PostDrawTranslucentRenderables", "PostDrawOpaqueRenderables", "HUDPaint", "PostDrawHUD", "HUDPaintBackground", "PreDrawEffects"}

local function praetor()
    if not Praetor then return false end
    local cv = GetConVar("praetor_overhead")
    if not cv or not cv:GetBool() then return false end
    if Praetor.Setting and Praetor.Setting("overhead") == false then return false end
    if Praetor.HiddenIdentityMode and Praetor.HiddenIdentityMode() then return false end
    return true
end

-- the name of whoever already draws tags on this server, or nil
function TG.Other()
    local ok, yes = pcall(praetor)
    if ok and yes then return "Praetor" end
    local all = hook.GetTable()
    for _, place in ipairs(PLACES) do
        for id in pairs(all[place] or {}) do
            if isstring(id) then
                local n = string.lower(id)
                if not string.StartWith(n, "stockade") and not string.StartWith(n, "praetor") then
                    for _, w in ipairs(WORDS) do
                        if string.find(n, w, 1, true) then return id end
                    end
                end
            end
        end
    end
    return nil
end

-- any addon can also ask for it: hook.Add("StockadeOverhead", "my_tags", function() return false end)
local nextLook, show = 0, false
function TG.Wanted()
    if RealTime() < nextLook then return show end
    nextLook = RealTime() + 1
    local mode = C.lobby and C.lobby.cfg and C.lobby.cfg.tags or "auto"
    local said = hook.Run("StockadeOverhead")
    if mode == "on" then show = true
    elseif mode == "off" or said == false then show = false
    else show = TG.Other() == nil end
    return show
end

---------------------------------------------------------------- drawing it

local faces = {}
local function face(ply)
    local sid = ply:SteamID64()
    if not sid or ply:IsBot() then return nil end
    local av = faces[sid]
    if not IsValid(av) then
        av = vgui.Create("AvatarImage")
        av:SetSize(S(36), S(36))
        av:SetPlayer(ply, 64)
        av:SetPaintedManually(true)
        av:SetMouseInputEnabled(false)
        av:SetKeyboardInputEnabled(false)
        faces[sid] = av
    end
    return av
end

-- the rank in plain words; ordinary players have none
local function rankOf(ply)
    local g = ply:GetUserGroup() or "user"
    if g == "" or g == "user" or g == "guest" or g == "default" then return nil end
    g = string.gsub(g, "[_%-]+", " ")
    return string.upper(string.sub(g, 1, 1)) .. string.sub(g, 2)
end

local seen = {}
local function tag(ply, sc, k)
    local ci, F = SK.ColourOf(ply)
    local c = SK.COLORS[ci] or {220, 220, 220}
    local f, f2 = SK.F(20, "B"), SK.F(15, "B")
    local name = UI.Fit(SK.Nick(ply), f, S(260))
    local rank, realm = rankOf(ply), F and (F.realm or F.name) or nil
    local sub = realm or rank or nil
    local staff = rank and (ply:IsAdmin() or ply:IsSuperAdmin())
    local pic, pad, gap = S(36), S(11), S(9)
    surface.SetFont(f)
    local tw = surface.GetTextSize(name)
    local st = sub and (realm and rank and realm .. "  ·  " .. rank or sub)
    if st then
        surface.SetFont(f2)
        tw = max(tw, surface.GetTextSize(st) + (staff and S(20) or 0))
    end
    local w, h = pad * 2 + S(7) + pic + gap + tw, pic + pad * 2
    local x, y = floor(sc.x - w / 2), floor(sc.y - h - S(8))
    surface.SetAlphaMultiplier(k)
    UI.Plate(x, y, w, h)
    -- a small point towards the head it belongs to
    draw.NoTexture()
    surface.SetDrawColor(24, 16, 10, 235)
    surface.DrawPoly({{x = sc.x - S(7), y = y + h - S(3)}, {x = sc.x + S(7), y = y + h - S(3)}, {x = sc.x, y = y + h + S(6)}})
    surface.SetDrawColor(c[1], c[2], c[3])
    surface.DrawRect(x + pad - S(3), y + pad, S(4), pic)
    local px, py = x + pad + S(6), y + pad
    surface.SetDrawColor(UI.GOLD.r, UI.GOLD.g, UI.GOLD.b, 200)
    surface.DrawRect(px - 1, py - 1, pic + 2, pic + 2)
    local av = face(ply)
    if av then
        av:SetAlpha(255 * k)
        av:PaintAt(px, py)
        surface.SetAlphaMultiplier(k)
    else
        surface.SetDrawColor(c[1] * 0.5, c[2] * 0.5, c[3] * 0.5)
        surface.DrawRect(px, py, pic, pic)
        UI.Icon("i_crown", px + S(6), py + S(6), pic - S(12))
    end
    local tx = px + pic + gap
    UI.Text(name, f, tx, y + h / 2 - (st and S(9) or 0), UI.PAPER, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    if st then
        if staff then UI.Icon("i_staff", tx, y + h / 2 + S(2), S(16)) end
        UI.Text(st, f2, tx + (staff and S(20) or 0), y + h / 2 + S(11), realm and UI.SAND or UI.GOLD, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    end
    surface.SetAlphaMultiplier(1)
end

local FAR = 1300
hook.Add("HUDPaint", "Stockade_Tags", function()
    if not C.lobby or (SK.Editor and SK.Editor.open) or SK.Cam.Active() or not TG.Wanted() then return end
    local me, eye, now, dt = LocalPlayer(), EyePos(), RealTime(), FrameTime()
    for _, p in ipairs(player.GetAll()) do
        local s = seen[p]
        if not s then s = {a = 0, look = 0} seen[p] = s end
        local near = false
        local at
        if (p ~= me or p:ShouldDrawLocalPlayer()) and p:Alive() and not SK.Unseen(p) and not p:IsDormant() and p:GetObserverMode() == OBS_MODE_NONE then
            at = p:GetPos() + Vector(0, 0, p:GetNWString("SKMode", "") == "walk" and 62 or 88)
            if at:DistToSqr(eye) < FAR * FAR then
                if now > s.look then
                    s.look = now + 0.15
                    s.clear = not util.TraceLine({start = eye, endpos = at, mask = MASK_SOLID_BRUSHONLY}).Hit
                end
                near = s.clear
            end
        end
        s.a = math.Approach(s.a, near and 1 or 0, dt * 5)
        if s.a > 0 and at then
            local sc = at:ToScreen()
            if sc.visible then tag(p, sc, s.a * math.Clamp((FAR - at:Distance(eye)) / 300, 0, 1)) end
        end
    end
    for p in pairs(seen) do if not IsValid(p) then seen[p] = nil end end
end)
hook.Add("OnScreenSizeChanged", "Stockade_Tags", function()
    for sid, av in pairs(faces) do if IsValid(av) then av:Remove() end faces[sid] = nil end
end)

-- the plain name under the crosshair that every gamemode draws: the tag already says it
function GM:HUDDrawTargetID() end
