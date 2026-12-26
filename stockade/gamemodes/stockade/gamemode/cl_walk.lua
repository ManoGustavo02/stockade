-- Stockade: the field in first person. A compass with every keep you know of, the realm's stores, a card
-- for whatever you look at, and your voice: call the soldiers around you, point where they should go,
-- have them follow. Other commanders on foot are seen as kings in the colours of their realm.
SK = SK or {}
SK.Walk = SK.Walk or {}
local WK = SK.Walk
local C = SK.C
local UI = SK.UI
local S = UI.S
local T = function(...) return SK.T(...) end
local floor, min, max, abs, cos, sin, rad = math.floor, math.min, math.max, math.abs, math.cos, math.sin, math.rad

function WK.Active()
    return C.mode == "walk" and C.lobby ~= nil and C.lobby.phase == "match" and C.G ~= nil and not SK.Cam.Yield()
end

---------------------------------------------------------------- kings on foot

local kings = {}

function SK.ColourOf(ply)
    local sid = ply:SteamID64()
    for _, F in ipairs(C.factions or {}) do if F.sid ~= "" and F.sid == sid then return F.col, F end end
    for _, s in ipairs(C.lobby and C.lobby.slots or {}) do if s.sid ~= "" and s.sid == sid then return s.col end end
    return 7
end

-- hidden by the game or by the staff's invisibility
function SK.Unseen(p) return p:GetNoDraw() or p:GetNW2Bool("pr_cloak") or p:GetColor().a < 30 end

-- planks and paving are ours, the map knows nothing of them: how far above its ground somebody walks here
function WK.Lift(pos)
    local g = C.G
    if not g or not next(g.under) then return 0 end
    local x, y = (pos.x - g.ox) / SK.CELL, (pos.y - g.oy) / SK.CELL
    local i = g:Idx(math.floor(x), math.floor(y))
    if not i or not g.under[i] then return 0 end
    return math.Clamp(g:Height(x, y) - pos.z, 0, 90)
end

-- called by cl_world.lua in the same pass as the rest of the field
function SK.DrawKings()
    local me = LocalPlayer()
    if not SK.A.RigOf("king") then return end
    SK.KingsAt = RealTime()
    local now, dt = CurTime(), FrameTime()
    local eye = EyePos()
    for _, p in ipairs(player.GetAll()) do
        local walking = p:Alive() and not SK.Unseen(p) and not p:IsDormant() and p:GetObserverMode() == OBS_MODE_NONE
        if walking and (p ~= me or p:ShouldDrawLocalPlayer()) and p:GetPos():DistToSqr(eye) < 4200 * 4200 then
            local k = kings[p]
            if not k then k = {buf = {}, from = {}, step = 0, yaw = p:EyeAngles().y} kings[p] = k end
            local r = SK.A.RigOf("king")
            if not r then return end
            SK.A.Materials()
            local pos = p:GetPos()
            k.lift = Lerp(math.min(1, dt * 10), k.lift or 0, WK.Lift(pos))
            pos.z = pos.z + k.lift
            local vel = p:GetVelocity()
            local speed = vel:Length2D()
            local small = p:GetNWString("SKMode", "") == "walk"
            local scale = small and 0.98 or 1.42
            k.step = k.step + speed * dt / SK.CELL / scale
            -- the body turns with the steps, and follows the eyes when standing
            local want = speed > 20 and vel:Angle().y or p:EyeAngles().y
            if speed > 20 or math.abs(math.AngleDifference(want, k.yaw)) > 50 then k.turn = true end
            if k.turn then
                k.yaw = math.ApproachAngle(k.yaw, want, dt * 420)
                if math.abs(math.AngleDifference(want, k.yaw)) < 4 then k.turn = false end
            end
            local name = speed > 16 and "walk" or "idle"
            -- he points the way with his sword while he calls the order
            local order = r.anims.order and "order" or "attack"
            if p.SKPointAt and now - p.SKPointAt < r.anims[order].dur then name = order end
            local an = SK.A.Anim("king", name)
            local t
            if name == order then t = (now - p.SKPointAt) / an.dur
            elseif name == "walk" and an.stride then t = (k.step / an.stride) % 1
            else t = (now + p:EntIndex() * 0.7) / an.dur % 1 end
            if k.name ~= name then k.name, k.mixT, k.from, k.buf = name, now, k.buf, k.from end
            local hid = SK.A.Pose(r, an, t, k.buf)
            local m = k.mixT and (now - k.mixT) / 0.2 or 1
            if m < 1 then
                for j = 1, r.np * 6 do
                    local a = k.from[j] or 0
                    k.buf[j] = a + (k.buf[j] - a) * m
                end
            end
            -- soft shadow under the feet, then the figure
            render.SetMaterial(SK.A.shadow)
            render.OverrideDepthEnable(true, false)
            local q = 20 * scale
            render.DrawQuad(pos + Vector(-q, -q, 1.2), pos + Vector(q, -q, 1.2), pos + Vector(q, q, 1.2), pos + Vector(-q, q, 1.2), Color(255, 255, 255, 190))
            render.OverrideDepthEnable(false)
            render.SetMaterial(SK.A.mat)
            render.SetColorModulation(1, 1, 1)
            SK.A.DrawRig("king", k.buf, hid, (SK.ColourOf(p)), pos.x, pos.y, pos.z, k.yaw, scale)
        end
    end
    for p in pairs(kings) do if not IsValid(p) then kings[p] = nil end end
end

---------------------------------------------------------------- haze

local HAZE = {176, 184, 192}
hook.Add("SetupWorldFog", "Stockade_Walk", function()
    if not WK.Active() then return end
    render.FogMode(MATERIAL_FOG_LINEAR)
    render.FogStart(1600)
    render.FogEnd(12000)
    render.FogMaxDensity(0.5)
    render.FogColor(HAZE[1], HAZE[2], HAZE[3])
    return true
end)

hook.Add("SetupSkyboxFog", "Stockade_Walk", function(scale)
    if not WK.Active() then return end
    render.FogMode(MATERIAL_FOG_LINEAR)
    render.FogStart(1600 * scale)
    render.FogEnd(12000 * scale)
    render.FogMaxDensity(0.4)
    render.FogColor(HAZE[1], HAZE[2], HAZE[3])
    return true
end)

---------------------------------------------------------------- sway

local sway = {t = 0, roll = 0, amp = 0, lift = 0}
hook.Add("CalcView", "Stockade_Walk", function(ply, origin, angles, fov)
    if not WK.Active() or ply:InVehicle() or ply:GetViewEntity() ~= ply then return end
    local dt = FrameTime()
    local vel = ply:GetVelocity()
    local speed = vel:Length2D()
    local ground = ply:IsOnGround()
    local want = ground and math.Clamp(speed / 200, 0, 1) or 0
    sway.amp = Lerp(math.min(1, dt * 6), sway.amp, want)
    sway.t = sway.t + dt * (4 + speed / 60)
    -- lean a touch into sideways steps
    local side = vel:Dot(angles:Right())
    sway.roll = Lerp(math.min(1, dt * 5), sway.roll, math.Clamp(side / 220, -1, 1) * 1.4)
    local bob = sin(sway.t * 2) * 1.1 * sway.amp
    local lat = cos(sway.t) * 0.7 * sway.amp
    sway.lift = Lerp(math.min(1, dt * 10), sway.lift, WK.Lift(ply:GetPos()))
    local view = {
        origin = origin + angles:Up() * bob + angles:Right() * lat + Vector(0, 0, sway.lift),
        angles = Angle(angles.p + sin(sway.t * 2) * 0.25 * sway.amp, angles.y, angles.r + sway.roll),
        fov = fov,
    }
    return view
end)

---------------------------------------------------------------- what is in front of you

local function viewRay()
    return EyePos(), EyeAngles():Forward()
end

-- distance from the eye ray to a point, and how far along it
local function rayHit(eye, fwd, p, radius)
    local d = p - eye
    local along = d:Dot(fwd)
    if along < 20 then return nil end
    local perp = (d - fwd * along):Length()
    if perp > radius then return nil end
    return along + perp * 2
end

function WK.Target()
    local g = C.G
    if not g then return nil end
    local eye, fwd = viewRay()
    local best, bestD
    local CS = SK.CELL
    for _, u in pairs(C.units or {}) do
        local d = SK.Units[u.t]
        local p = SK.World.UnitPos(u) + Vector(0, 0, d and d.naval and 24 or 32)
        if p:DistToSqr(eye) < 2600 * 2600 then
            local r = (d and d.radius or 0.3) * CS + 16
            local s = rayHit(eye, fwd, p, r)
            if s and (not bestD or s < bestD) then best, bestD = {kind = "u", e = u}, s end
        end
    end
    for _, b in pairs(C.blds or {}) do
        -- (a plank or a paving stone is nothing to look at)
        local cx, cy = b.x + b.w / 2, b.y + b.h / 2
        local p = Vector(g.ox + cx * CS, g.oy + cy * CS, g:Height(cx, cy) + 70)
        if not b.def.line and p:DistToSqr(eye) < 3200 * 3200 and not SK.Hidden(b) then
            local s = rayHit(eye, fwd, p, max(b.w, b.h) * CS * 0.5)
            -- buildings are big: let a unit standing in front win
            if s and (not bestD or s + 120 < bestD) then best, bestD = {kind = "b", e = b}, s + 120 end
        end
    end
    if not best then
        for _, n in pairs(C.nodes or {}) do
            local p = Vector(g.ox + (n.x + 0.5) * CS, g.oy + (n.y + 0.5) * CS, 0)
            if abs(p.x - eye.x) < 1400 and abs(p.y - eye.y) < 1400 then
                p.z = g:Height(math.Clamp(n.x, 0, g.W - 1), math.Clamp(n.y, 0, g.H - 1)) + 30
                local s = rayHit(eye, fwd, p, 34)
                if s and (not bestD or s < bestD) then best, bestD = {kind = "n", e = n}, s end
            end
        end
    end
    return best
end

-- where on the field the eyes rest, in cells: the first rock or ground along the look
function WK.Spot()
    local g = C.G
    local eye, fwd = viewRay()
    local CS = SK.CELL
    for k = 2, 260 do
        local p = eye + fwd * (k * 16)
        local cx, cy = (p.x - g.ox) / CS, (p.y - g.oy) / CS
        if cx < 0 or cy < 0 or cx >= g.W or cy >= g.H then return nil end
        if p.z <= g:Top(cx, cy) + 2 then return cx, cy, p end
    end
    return nil
end

---------------------------------------------------------------- your voice on the field

WK.follow = false
local CALL = 13     -- how many cells away soldiers still hear the call

local function myUnits()
    local l = {}
    for id in pairs(C.sel) do
        local u = C.units and C.units[id]
        if u and u.f == C.myF then l[#l + 1] = id end
    end
    table.sort(l)
    return l
end
WK.Troop = myUnits

function WK.Call()
    local g, eye = C.G, LocalPlayer():GetPos()
    local x, y = (eye.x - g.ox) / SK.CELL, (eye.y - g.oy) / SK.CELL
    local l = {}
    for id, u in pairs(C.units or {}) do
        local d = SK.Units[u.t]
        if u.f == C.myF and d.class ~= "worker" and not d.naval and (u.x - x) ^ 2 + (u.y - y) ^ 2 < CALL * CALL then l[id] = true end
    end
    if not next(l) then
        SK.Toast(T("wk_none"), "bad")
        SK.Snd.Play("deny", 0.6)
        return
    end
    C.sel = l
    SK.Toast(T("wk_called", table.Count(l)), "info")
    SK.Snd.Play("ack_move", 0.7)
end

local function orderTo(cx, cy, tid)
    local ids = myUnits()
    if #ids == 0 then return false end
    SK.Input.Order("smart", function()
        SK.WriteIds(ids)
        SK.Input.WritePos(cx, cy)
        net.WriteUInt(tid or 0, SK.ID_BITS)
        net.WriteBool(false)
    end)
    return true
end

function WK.Point()
    if #myUnits() == 0 then SK.Toast(T("wk_first"), "bad") SK.Snd.Play("deny", 0.6) return end
    local tg = WK.Target()
    local foe = tg and tg.kind ~= "n" and not SK.Allied(tg.e.f)
    local cx, cy = WK.Spot()
    local ferry = tg and tg.kind == "u" and tg.e.f == C.myF and SK.Units[tg.e.t].cargo
    if ferry then cx, cy = tg.e.x, tg.e.y end
    if foe then cx, cy = tg.e.x + (tg.e.w or 0) / 2, tg.e.y + (tg.e.h or 0) / 2 end
    if not cx then SK.Snd.Play("deny", 0.5) return end
    WK.follow = false
    if orderTo(cx, cy, (foe or ferry) and tg.e.id or 0) then
        LocalPlayer().SKPointAt = CurTime()
        SK.Input.Mark(cx, cy, foe and "attack" or "move")
        SK.Snd.Play(foe and "ack_attack" or "ack_move", 0.7)
    end
end

function WK.Follow()
    if #myUnits() == 0 then SK.Toast(T("wk_first"), "bad") SK.Snd.Play("deny", 0.6) return end
    WK.follow = not WK.follow
    WK.followAt = nil
    SK.Toast(T(WK.follow and "wk_follow_on" or "wk_follow_off"), "info")
    SK.Snd.Play("ack_move", 0.6)
end

hook.Add("PlayerBindPress", "Stockade_Walk", function(ply, bind, down)
    if not down or not WK.Active() or not C.myF or not C.alive or UI.AnyOpen() or vgui.CursorVisible() then return end
    local b = string.lower(bind)
    if string.find(b, "+attack2", 1, true) then WK.Follow() return true end
    if string.find(b, "+attack", 1, true) then WK.Point() return true end
    if string.find(b, "+use", 1, true) then WK.Call() return true end
    if string.find(b, "+reload", 1, true) then
        C.sel, WK.follow = {}, false
        SK.Snd.Play("click", 0.6)
        return true
    end
end)

-- many laptops keep F2 for themselves: Backspace leads back to the view from above as well
local backDown = false
hook.Add("Think", "Stockade_WalkBack", function()
    local down = input.IsKeyDown(KEY_BACKSPACE)
    local was = backDown
    backDown = down
    if not down or was or not WK.Active() then return end
    if vgui.GetKeyboardFocus() ~= nil or gui.IsGameUIVisible() or SK.Input.chatOpen or UI.AnyOpen() then return end
    SK.Input.Spent(KEY_BACKSPACE)       -- up there the same key tells the picked ones to stop
    SK.SetMode("command")
end)

-- soldiers told to follow are sent after you as you move, a little behind your back
hook.Add("Think", "Stockade_WalkFollow", function()
    if not WK.follow then return end
    if not WK.Active() or #myUnits() == 0 then WK.follow = false return end
    if (WK.followNext or 0) > CurTime() then return end
    WK.followNext = CurTime() + 0.8
    local ply, g = LocalPlayer(), C.G
    local p = ply:GetPos() - ply:EyeAngles():Forward() * 60
    local x, y = (p.x - g.ox) / SK.CELL, (p.y - g.oy) / SK.CELL
    local l = WK.followAt
    if l and (l[1] - x) ^ 2 + (l[2] - y) ^ 2 < 1.4 * 1.4 then return end
    if x < 1 or y < 1 or x > g.W - 1 or y > g.H - 1 then return end
    WK.followAt = {x, y}
    orderTo(x, y)
end)
hook.Add("StockadeMode", "Stockade_Walk", function(m) if m ~= "walk" then WK.follow = false end end)

---------------------------------------------------------------- the screen

local function panel(x, y, w, h) UI.Plate(x, y, w, h) end

local COMPASS = {
    en = {[90] = "N", [45] = "NE", [0] = "E", [-45] = "SE", [-90] = "S", [-135] = "SW", [180] = "W", [135] = "NW"},
    pt = {[90] = "N", [45] = "NE", [0] = "L", [-45] = "SE", [-90] = "S", [-135] = "SO", [180] = "O", [135] = "NO"},
}

local function drawCompass()
    local w, h = S(580), S(44)
    local x, y = floor(ScrW() / 2 - w / 2), S(12)
    panel(x, y, w, h)
    local yaw = EyeAngles().y
    local k = w / 150 -- 150 degrees across the strip
    local cx = x + w / 2
    render.SetScissorRect(x + S(8), y, x + w - S(8), y + h, true)
    local labels = COMPASS[SK.LangCode and SK.LangCode() == "pt" and "pt" or "en"] or COMPASS.en
    for a = -180, 179, 15 do
        local d = math.AngleDifference(a, yaw)
        if abs(d) <= 80 then
            local px = cx - d * k
            local lab = labels[a]
            if lab then
                UI.Text(lab, SK.F(#lab == 1 and 23 or 17, "t"), px, y + h / 2, #lab == 1 and UI.GOLD or UI.SAND,
                    TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            else
                surface.SetDrawColor(226, 210, 176, 120)
                surface.DrawRect(px, y + h / 2 - S(4), 1, S(8))
            end
        end
    end
    -- your keep, and every other keep you know of
    local g = C.G
    local eye = EyePos()
    for _, b in pairs(C.blds or {}) do
        if b.t == "keep" then
            local wx = g.ox + (b.x + b.w / 2) * SK.CELL
            local wy = g.oy + (b.y + b.h / 2) * SK.CELL
            local bearing = math.deg(math.atan2(wy - eye.y, wx - eye.x))
            local d = math.AngleDifference(bearing, yaw)
            if abs(d) <= 75 then
                local px = cx - d * k
                local F = C.factions[b.f]
                local col = F and SK.COLORS[F.col] or {200, 200, 200}
                local r = S(26)
                UI.Icon("seal", px - r / 2, y + (h - r) / 2, r, Color(col[1], col[2], col[3]), F and F.col)
            end
        end
    end
    render.SetScissorRect(0, 0, 0, 0, false)
    -- centre notch
    draw.NoTexture()
    surface.SetDrawColor(232, 190, 90, 240)
    surface.DrawPoly({{x = cx - S(6), y = y + h + S(6)}, {x = cx, y = y + h - S(3)}, {x = cx + S(6), y = y + h + S(6)}})
end

local function drawStores()
    if not C.myF then return end
    local fnt = SK.F(19, "B")
    local items = {}
    for _, r in ipairs(SK.RES) do items[#items + 1] = {"i_" .. r, tostring(C.res and C.res[r] or 0)} end
    items[#items + 1] = {"i_pop", string.format("%d/%d", C.pop or 0, C.cap or 0)}
    -- a column at the upper left, out of the way of the view
    surface.SetFont(fnt)
    local w = 0
    for _, it in ipairs(items) do w = max(w, (surface.GetTextSize(it[2]))) end
    local rh = S(32)
    w = w + S(64)
    local x, y, h = S(14), S(12), #items * rh + S(22)
    panel(x, y, w, h)
    for k, it in ipairs(items) do
        local yy = y + S(11) + (k - 1) * rh
        UI.Icon(it[1], x + S(14), yy + (rh - S(25)) / 2, S(25))
        UI.Text(it[2], fnt, x + S(48), yy + rh / 2, UI.PAPER, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    end
end

-- four short strokes around a dot, edged in black so they show on snow and at night alike. They draw together
-- over something that can be aimed at: gold for what is ours, blue for an ally, red for an enemy.
local AIM, AIM_ALLY, AIM_FOE, AIM_EDGE = Color(246, 238, 220), Color(130, 190, 245), Color(240, 84, 66), Color(0, 0, 0, 170)
local aimGap = 1
local function drawCrosshair(tg)
    local cx, cy = floor(ScrW() / 2), floor(ScrH() / 2)
    local col = AIM
    if tg then
        local f = tg.kind ~= "n" and tg.e.f
        col = (not f or f == C.myF) and UI.GOLD or (SK.Allied(f) and AIM_ALLY or AIM_FOE)
    end
    aimGap = Lerp(min(1, FrameTime() * 12), aimGap, tg and 0 or 1)
    local th = max(2, floor(S(2)))
    local h, len, gap = floor(th / 2), S(8), floor(S(4) + S(4) * aimGap)
    local function bar(x, y, w, t)
        surface.SetDrawColor(AIM_EDGE)
        surface.DrawRect(x - 1, y - 1, w + 2, t + 2)
        surface.SetDrawColor(col)
        surface.DrawRect(x, y, w, t)
    end
    bar(cx - h, cy - h, th, th)
    bar(cx - h - gap - len, cy - h, len, th)
    bar(cx - h + th + gap, cy - h, len, th)
    bar(cx - h, cy - h - gap - len, th, len)
    bar(cx - h, cy - h + th + gap, th, len)
end

local ANIM_STATE = {[0] = "s_idle", "s_moving", "s_fighting", "s_working", "s_working", "s_building", "s_working", "s_working"}

local function drawTargetCard(tg)
    local e = tg.e
    local icon, name, sub, subCol, frac, extra
    if tg.kind == "u" then
        local d = SK.Units[e.t]
        local F = C.factions[e.f]
        icon, name = "p_" .. e.t, T("u_" .. e.t)
        sub = F and (F.realm or F.name) or ""
        subCol = e.f == C.myF and UI.GOLD or (SK.Allied(e.f) and Color(130, 180, 235) or Color(230, 96, 80))
        frac = (e.hp or 100) / 100
        extra = T(ANIM_STATE[e.anim or 0] or "s_idle")
        if d and d.cargo then extra = T("s_aboard", e.carry or 0, d.cargo + (d.naval and e.f == C.myF and C.techs and C.techs.holds and SK.Techs.holds.eff[1][2] or 0)) end
    elseif tg.kind == "b" then
        local F = C.factions[e.f]
        icon, name = "p_" .. e.t, T("b_" .. e.t)
        sub = F and (F.realm or F.name) or ""
        subCol = e.f == C.myF and UI.GOLD or (SK.Allied(e.f) and Color(130, 180, 235) or Color(230, 96, 80))
        frac = (e.maxhp and e.maxhp > 0) and (e.hp or 0) / e.maxhp or 1
        if not e.done then extra = T("s_building") end
    else
        local nd = SK.Nodes[e.t]
        icon, name = "i_" .. (nd and nd.res or "wood"), T("nd_" .. e.t)
        sub = (e.amt or 0) .. " " .. T("r_" .. (nd and nd.res or "wood"))
        subCol = UI.PAPER
    end
    local w, h = S(360), S(96)
    local x, y = floor(ScrW() / 2 - w / 2), floor(ScrH() / 2 + S(56))
    panel(x, y, w, h)
    UI.Icon(icon, x + S(13), y + S(13), S(70))
    local tx, right = x + S(96), x + w - S(16)
    UI.Text(UI.Fit(name, SK.F(23, "t"), right - tx), SK.F(23, "t"), tx, y + S(9), UI.PAPER)
    UI.Text(UI.Fit(sub .. (extra and "  ·  " .. extra or ""), SK.F(16, "B"), right - tx), SK.F(16, "B"), tx, y + S(37), subCol)
    if frac then UI.Bar(tx, y + S(66), right - tx, S(14), frac, frac < 0.35 and "hpbad" or "hp") end
end

-- the keys along the bottom: what your voice can do right now, and the way back to the table
local function drawKeys()
    local n = C.myF and C.alive and #myUnits() or 0
    local keys = {}
    local function key(bind) return string.upper(input.LookupBinding(bind) or "?") end
    if C.myF and C.alive then
        keys[#keys + 1] = {key("+use"), T("wk_k_call")}
        if n > 0 then
            keys[#keys + 1] = {T("wk_lmb"), T("wk_k_point")}
            keys[#keys + 1] = {T("wk_rmb"), T(WK.follow and "wk_k_stay" or "wk_k_follow")}
            keys[#keys + 1] = {key("+reload"), T("wk_k_dismiss")}
        end
    end
    keys[#keys + 1] = {"F2 / Backspace", T("wk_k_table")}
    local fk, ft = SK.F(15, "B"), SK.F(17)
    local w = S(26)
    for _, k in ipairs(keys) do
        surface.SetFont(fk)
        k.kw = max(S(26), surface.GetTextSize(k[1]) + S(14))
        surface.SetFont(ft)
        k.tw = surface.GetTextSize(k[2])
        w = w + k.kw + k.tw + S(26)
    end
    local h = S(46)
    local x, y = floor(ScrW() / 2 - w / 2), ScrH() - h - S(16)
    panel(x, y, w, h)
    local xx = x + S(20)
    for _, k in ipairs(keys) do
        UI.Btn(xx, y + (h - S(28)) / 2, k.kw, S(28), "n")
        UI.Text(k[1], fk, xx + k.kw / 2, y + h / 2, UI.GOLD, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, true)
        UI.Text(k[2], ft, xx + k.kw + S(7), y + h / 2, UI.PAPER, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        xx = xx + k.kw + k.tw + S(26)
    end
    if n > 0 then
        local text = T("wk_troop", n)
        surface.SetFont(SK.F(18, "B"))
        local tw = surface.GetTextSize(text) + S(70)
        local c = C.factions[C.myF] and SK.COLORS[C.factions[C.myF].col] or {120, 120, 120}
        UI.Ribbon(ScrW() / 2 - tw / 2, y - S(40), tw, S(34), Color(c[1], c[2], c[3]))
        UI.Text(text, SK.F(18, "B"), ScrW() / 2, y - S(23), UI.PAPER, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, true)
    end
end

local cached, nextPick = nil, 0
function WK.Paint()
    if SK.HUD and SK.HUD.DrawRealms then SK.HUD.DrawRealms() end
    if CurTime() >= nextPick then
        nextPick = CurTime() + 0.08
        cached = WK.Target()
    end
    drawCompass()
    drawStores()
    drawCrosshair(cached)
    if cached then drawTargetCard(cached) end
    drawKeys()
end
