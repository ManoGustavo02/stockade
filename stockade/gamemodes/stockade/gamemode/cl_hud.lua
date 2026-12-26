-- Stockade: the commander's table. Resources, minimap, selection, command card, notices.
SK = SK or {}
SK.HUD = SK.HUD or {}
local HUD = SK.HUD
local C = SK.C
local UI = SK.UI
local I = SK.Input
local Cam = SK.Cam
local W = SK.World
local S = UI.S
local floor, min, max, abs, cos, sin, rad = math.floor, math.min, math.max, math.abs, math.cos, math.sin, math.rad
local T = function(...) return SK.T(...) end

HUD.hits, HUD.areas = {}, {}
local hits, areas = {}, {}

local function area(x, y, w, h) areas[#areas + 1] = {x = x, y = y, w = w, h = h} end
local function hit(x, y, w, h, t)
    t = t or {}
    t.x, t.y, t.w, t.h = x, y, w, h
    hits[#hits + 1] = t
    return t
end
local function inside(mx, my, r) return mx >= r.x and my >= r.y and mx < r.x + r.w and my < r.y + r.h end
local function mouse() return input.GetCursorPos() end
local function shiftDown() return input.IsKeyDown(KEY_LSHIFT) or input.IsKeyDown(KEY_RSHIFT) end

local function clock(sec)
    sec = max(0, floor(sec))
    local h = floor(sec / 3600)
    if h > 0 then return string.format("%d:%02d:%02d", h, floor(sec / 60) % 60, sec % 60) end
    return string.format("%02d:%02d", floor(sec / 60), sec % 60)
end
HUD.Clock = clock

local function facCol(f, a)
    local F = C.factions and C.factions[f]
    local c = F and SK.COLORS[F.col] or {200, 200, 200}
    local col = Color(c[1], c[2], c[3], a or 255)
    col.ci = F and F.col
    return col
end
HUD.FacCol = facCol

-- Chinese has no spaces to break a line at: there a line may end after any letter (but no line begins with a comma)
local plainWrap = UI.Wrap
local NOSTART = {["，"] = true, ["。"] = true, ["、"] = true, ["！"] = true, ["？"] = true, ["："] = true, ["；"] = true, ["）"] = true, ["”"] = true, ["》"] = true}
function UI.Wrap(text, font, width)
    text = tostring(text or "")
    if not string.find(text, "[\228-\233][\128-\191][\128-\191]") then return plainWrap(text, font, width) end
    surface.SetFont(font)
    local out = {}
    for para in string.gmatch(text .. "\n", "(.-)\n") do
        local line = ""
        -- a word in our letters stays whole, a Chinese one stands alone
        local i, pieces = 1, {}
        while i <= #para do
            local c = string.byte(para, i)
            if c >= 0xE0 then
                local s = string.sub(para, i, i + (c >= 0xF0 and 3 or 2))
                if NOSTART[s] and #pieces > 0 then pieces[#pieces] = pieces[#pieces] .. s else pieces[#pieces + 1] = s end
                i = i + #s
            else
                local s = string.match(para, "^[^\224-\255%s]+%s*", i) or string.match(para, "^%s+", i) or string.sub(para, i, i)
                pieces[#pieces + 1] = s
                i = i + #s
            end
        end
        for _, s in ipairs(pieces) do
            if line ~= "" and surface.GetTextSize(string.TrimRight(line .. s)) > width then
                out[#out + 1] = string.TrimRight(line)
                line = string.TrimLeft(s)
            else line = line .. s end
        end
        out[#out + 1] = string.TrimRight(line)
    end
    return out
end

---------------------------------------------------------------- clicks from the catcher

function HUD.Click(mx, my, mc)
    for k = #HUD.hits, 1, -1 do
        local h = HUD.hits[k]
        if inside(mx, my, h) then
            if h.disabled then
                SK.Snd.Play("deny", 0.6)
                return true
            end
            if mc == MOUSE_LEFT and h.fn then
                SK.Snd.Play("click", 0.7)
                h.fn(shiftDown())
            elseif mc == MOUSE_RIGHT and h.rfn then
                h.rfn(shiftDown())
            end
            return true
        end
    end
    if HUD.mm and inside(mx, my, HUD.mm) then
        HUD.MinimapPress(mx, my, mc)
        return true
    end
    for _, a in ipairs(HUD.areas) do
        if inside(mx, my, a) then return true end
    end
    return false
end

function HUD.Over(mx, my)
    if HUD.mm and inside(mx, my, HUD.mm) then return true end
    for _, a in ipairs(HUD.areas) do if inside(mx, my, a) then return true end end
    for _, h in ipairs(HUD.hits) do if inside(mx, my, h) then return true end end
    return false
end

function HUD.Wheel() return false end

---------------------------------------------------------------- minimap

local MM = {rt = nil, mat = nil, next = 0, rot = 0}
HUD.MM = MM

local PAL = {
    grass = {Color(74, 98, 50), Color(86, 110, 56), Color(100, 122, 62), Color(118, 132, 74)},
    block = Color(66, 62, 58), tall = Color(46, 44, 42), nobuild = Color(124, 112, 82), steep = Color(110, 98, 78),
    tree = Color(34, 64, 32), stone = Color(176, 174, 166), iron = Color(176, 100, 60), berries = Color(176, 50, 70),
    water = Color(46, 86, 118), gold = Color(232, 184, 58), ford = Color(92, 128, 134), road = Color(166, 150, 116), bridge = Color(148, 104, 62), rock = {},
}
-- mountains by height, lit from the upper left like on a drawn map
for k = 0, 7 do
    PAL.rock[k] = {}
    for l = 0, 4 do
        local b = (0.62 + k * 0.055) * (0.72 + l * 0.15)
        PAL.rock[k][l] = Color(math.min(255, 158 * b), math.min(255, 148 * b), math.min(255, 136 * b))
    end
end
HUD.PAL = PAL

local function ensureRT()
    if MM.rt then return end
    MM.rt = GetRenderTargetEx("sk_minimap_v2", 512, 512, RT_SIZE_NO_CHANGE, MATERIAL_RT_DEPTH_NONE, 0, 0, IMAGE_FORMAT_RGBA8888)
    MM.mat = CreateMaterial("sk_minimap_v2", "UnlitGeneric", {["$basetexture"] = MM.rt:GetName(), ["$vertexcolor"] = 1})
end

-- the plain colour of a cell of the land (shared tables, so equal neighbours can be drawn in one go)
function HUD.LandColor(G, i, lo, span)
    if G.under and G.under[i] then return PAL.bridge end
    if G.road and G.road[i] then return PAL.road end
    local v = G.mt and G.mt[i]
    if v and v > SK.ROCK_MAX then
        local up = (G.mt[i - 1] or 0) + (G.mt[i + G.W] or 0)
        local dn = (G.mt[i + 1] or 0) + (G.mt[i - G.W] or 0)
        return PAL.rock[min(7, floor(v / 7))][math.Clamp(floor(2.5 + (dn - up) / 9), 0, 4)]
    end
    local t = G.ter[i]
    if t == 1 then return (G.tall and G.tall[i] or v) and PAL.tall or PAL.block end
    if t == 3 then return PAL.water end
    if t == 2 then return G.gw and G.gw[i] and PAL.ford or PAL.nobuild end
    if t == 4 then return PAL.steep end
    return PAL.grass[min(4, floor((G.hz[i] - lo) / span * 4) + 1)]
end

function HUD.LandSpan(G)
    local lo, hi = math.huge, -math.huge
    for i = 1, G.N do
        if G.ter[i] ~= 1 then lo, hi = min(lo, G.hz[i]), max(hi, G.hz[i]) end
    end
    if lo > hi then lo, hi = 0, 1 end
    return lo, max(1, hi - lo)
end

-- out of sight: the same land, in the shade
local fogShade = {}
local function fogged(col)
    local c = fogShade[col]
    if not c then
        c = Color(col.r * 0.6 + 8, col.g * 0.6 + 9, col.b * 0.63 + 13)
        fogShade[col] = c
    end
    return c
end

-- The sheet of the map is painted a few rows every frame, round and round: big fields never hitch.
local function stepMinimap()
    local G = C.G
    ensureRT()
    if MM.G ~= G then
        MM.G, MM.row, MM.lo, MM.span = G, 0, HUD.LandSpan(G)
        MM.fresh, MM.base = true, {}
    end
    local Wd, Ht = G.W, G.H
    local kx, ky = 512 / Wd, 512 / Ht
    local nodeAt = C.nodeAt or {}
    local lo, span = MM.lo, MM.span
    -- the land itself never changes, only what is laid over it
    local base, under, road, nodes = MM.base, G.under or {}, G.road or {}, C.nodes
    local vis, stamp, explored = C.visible, C.visStamp, C.explored
    local all, once = C.fogOff, not C.set.refog
    local function cellCol(i)
        local n = nodeAt[i] and nodes[nodeAt[i]]
        local col = n and PAL[n.t]
        if not col then
            if under[i] or road[i] then col = HUD.LandColor(G, i, lo, span)
            else
                col = base[i]
                if not col then col = HUD.LandColor(G, i, lo, span) base[i] = col end
            end
        end
        if all or vis[i] == stamp or (once and explored[i] == true) then return col end
        return fogShade[col] or fogged(col)
    end
    render.PushRenderTarget(MM.rt)
    if MM.fresh then render.Clear(18, 14, 10, 255, true, true) end
    cam.Start2D()
    local t0 = SysTime()
    local rows = MM.fresh and Ht or max(2, floor(Ht / 45))
    for _ = 1, rows do
        local y = MM.row
        local py0, py1 = floor((Ht - 1 - y) * ky), floor((Ht - y) * ky)
        local runCol, runX = nil, 0
        for x = 0, Wd do
            local col = x < Wd and cellCol(y * Wd + x + 1) or nil
            if col ~= runCol then
                if runCol then
                    surface.SetDrawColor(runCol)
                    local px0 = floor(runX * kx)
                    surface.DrawRect(px0, py0, max(1, floor(x * kx) - px0), max(1, py1 - py0))
                end
                runCol, runX = col, x
            end
        end
        MM.row = (y + 1) % Ht
        if not MM.fresh and SysTime() - t0 > 0.001 then break end
    end
    MM.fresh = false
    cam.End2D()
    render.PopRenderTarget()
end

-- orientation follows the camera, snapped to quarter turns
local function mmFrame(G, x, y, side)
    local ys = math.Round(Cam.yaw / 90) * 90
    local r = rad(ys)
    local quarter = math.Round(ys / 90) % 2 == 0   -- looking along x: the long side lies across
    local vw, vh = G.W, G.H
    if quarter then vw, vh = G.H, G.W end
    local scale = min(side / vw, side / vh)
    local w, h = floor(vw * scale), floor(vh * scale)
    -- the map hangs from the lower left corner of its place and fills its frame completely
    y = y + side - h
    return {x = x, y = y, w = w, h = h, side = side, cx = x + w / 2, cy = y + h / 2, scale = scale,
        fx = cos(r), fy = sin(r), rx = sin(r), ry = -cos(r), rot = 90 - ys, G = G}
end

local function mmPoint(F, x, y)
    local dx, dy = x - F.G.W / 2, y - F.G.H / 2
    local u = dx * F.rx + dy * F.ry
    local v = -(dx * F.fx + dy * F.fy)
    return F.cx + u * F.scale, F.cy + v * F.scale
end
HUD.MMPoint = mmPoint

local function mmCell(F, mx, my)
    local u, v = (mx - F.cx) / F.scale, (my - F.cy) / F.scale
    local dx = u * F.rx - v * F.fx
    local dy = u * F.ry - v * F.fy
    return dx + F.G.W / 2, dy + F.G.H / 2
end

function HUD.MinimapPress(mx, my, mc)
    local F = HUD.mmF
    if not F then return end
    local cx, cy = mmCell(F, mx, my)
    if mc == MOUSE_LEFT then
        if C.placing or I.cmd == "amove" then
            if I.cmd == "amove" then I.AttackMove(cx, cy, shiftDown()) I.cmd = nil end
            return
        end
        Cam.LookAtCell(cx, cy)
        HUD.mmDrag = true
    elseif mc == MOUSE_RIGHT then
        local ids = I.OwnSelectedUnits()
        if #ids > 0 then
            I.Order("smart", function()
                SK.WriteIds(ids)
                net.WriteUInt(math.Clamp(floor(cx * SK.POS_SCALE), 0, 65535), 16)
                net.WriteUInt(math.Clamp(floor(cy * SK.POS_SCALE), 0, 65535), 16)
                net.WriteUInt(0, SK.ID_BITS)
                net.WriteBool(shiftDown())
            end)
            SK.Snd.Play("ack_move", 0.5)
        end
    end
end

local function groundHit(o, d, z)
    if d.z > -0.02 then d = Vector(d.x, d.y, -0.02) d:Normalize() end
    local t = (z - o.z) / d.z
    return o + d * t
end

local function drawMinimap(x, y, side)
    local G = C.G
    stepMinimap()
    local F = mmFrame(G, x, y, side)
    local w, h = F.w, F.h
    y = F.y
    HUD.mmF = F
    HUD.mm = {x = x, y = y, w = w, h = h}
    local pad = S(12)
    UI.Leather(x - pad, y - pad, w + pad * 2, h + pad * 2)
    surface.SetDrawColor(12, 8, 5)
    surface.DrawRect(x - 2, y - 2, w + 4, h + 4)
    render.SetScissorRect(x, y, x + w, y + h, true)
    surface.SetMaterial(MM.mat)
    surface.SetDrawColor(255, 255, 255)
    surface.DrawTexturedRectRotated(F.cx, F.cy, G.W * F.scale, G.H * F.scale, F.rot)
    -- buildings; what we saw once and the fog took back stays marked here, fainter
    for _, b in pairs(C.blds or {}) do
        -- roads and bridges are part of the land: they are painted with it
        if not b.def.line then
            local x0, y0 = mmPoint(F, b.x, b.y)
            local x1, y1 = mmPoint(F, b.x + b.w, b.y + b.h)
            local col = facCol(b.f)
            if SK.Hidden(b) then col = Color(col.r * 0.55, col.g * 0.55, col.b * 0.55) end
            surface.SetDrawColor(20, 14, 10)
            surface.DrawRect(min(x0, x1) - 1, min(y0, y1) - 1, max(2, abs(x1 - x0)) + 2, max(2, abs(y1 - y0)) + 2)
            surface.SetDrawColor(col)
            surface.DrawRect(min(x0, x1), min(y0, y1), max(2, abs(x1 - x0)), max(2, abs(y1 - y0)))
        end
    end
    -- chests: small gold diamonds with a dark edge, gently pulsing so they catch the eye
    local cs = max(3, S(4))
    local pulse = 0.75 + 0.25 * math.sin(CurTime() * 3)
    draw.NoTexture()
    for _, c in pairs(C.chests or {}) do
        if not c.opened and (c.found or C.fogOff) then
            local px, py = mmPoint(F, c.x + 0.5, c.y + 0.5)
            surface.SetDrawColor(30, 20, 8, 230)
            surface.DrawPoly({{x = px, y = py - cs - 1}, {x = px + cs + 1, y = py}, {x = px, y = py + cs + 1}, {x = px - cs - 1, y = py}})
            surface.SetDrawColor(250 * pulse, 206 * pulse, 96 * pulse, 255)
            surface.DrawPoly({{x = px, y = py - cs}, {x = px + cs, y = py}, {x = px, y = py + cs}, {x = px - cs, y = py}})
        end
    end
    -- villages: the little roofs, in the colours of whoever holds them; ringed while they change hands
    for _, v in ipairs(C.villages or {}) do
        local px, py = mmPoint(F, v.x, v.y)
        local vs = S(17)
        UI.Icon("seal", px - vs / 2, py - vs / 2, vs, facCol(v.f))
        UI.Icon("i_village", px - vs * 0.36, py - vs * 0.36, vs * 0.72)
        if v.prog > 0 then
            local c = facCol(v.by)
            surface.DrawCircle(px, py, vs * 0.62 + math.sin(CurTime() * 6) * S(1.5), c.r, c.g, c.b, 255)
        end
    end
    -- units; animals of the woods are small and brown, a wolf a little redder than a deer
    local ds = max(2, S(3))
    for _, u in pairs(C.units or {}) do
        local px, py = mmPoint(F, u.x, u.y)
        local d = SK.Units[u.t]
        if d and d.beast then
            surface.SetDrawColor(d.tame and 196 or 214, d.tame and 164 or 92, d.tame and 110 or 60)
            surface.DrawRect(px - 1, py - 1, max(2, ds - 1), max(2, ds - 1))
        else
            surface.SetDrawColor(C.sel[u.id] and Color(255, 250, 220) or facCol(u.f))
            surface.DrawRect(px - ds / 2, py - ds / 2, ds, ds)
        end
    end
    -- alerts
    local now = CurTime()
    for _, a in ipairs(C.alerts) do
        local age = now - a.t
        if age < 5 then
            local px, py = mmPoint(F, a.x, a.y)
            local r = S(6) + (age % 1) * S(18)
            surface.DrawCircle(px, py, r, 230, 60, 40, 255 * (1 - (age % 1)))
        end
    end
    -- what the camera sees
    local cz = Cam.z
    local pts = {}
    for k, c in ipairs({{0, 0}, {ScrW(), 0}, {ScrW(), ScrH()}, {0, ScrH()}}) do
        local o, d = Cam.Ray(c[1], c[2])
        local p = groundHit(o, d, cz)
        local gx, gy = (p.x - G.ox) / SK.CELL, (p.y - G.oy) / SK.CELL
        local ax, ay = mmPoint(F, gx, gy)
        pts[k] = {ax, ay}
    end
    surface.SetDrawColor(250, 240, 210, 220)
    for k = 1, 4 do
        local a, b = pts[k], pts[k % 4 + 1]
        surface.DrawLine(a[1], a[2], b[1], b[2])
    end
    render.SetScissorRect(0, 0, 0, 0, false)
    -- north arrow: which way the map is turned
    local nx, ny = mmPoint(F, G.W / 2, G.H + 2)
    local dx, dy = nx - F.cx, ny - F.cy
    local len = math.sqrt(dx * dx + dy * dy)
    if len > 0 then
        local ex, ey = F.cx + dx / len * (w / 2 - S(9)), F.cy + dy / len * (h / 2 - S(10))
        UI.Text("N", SK.F(17, "t"), ex, ey, UI.GOLD, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, true)
    end
    -- drag the camera around on the map
    if HUD.mmDrag then
        if input.IsMouseDown(MOUSE_LEFT) then
            local mx, my = mouse()
            local cx, cy = mmCell(F, math.Clamp(mx, x, x + w), math.Clamp(my, y, y + h))
            Cam.LookAtCell(cx, cy)
        else
            HUD.mmDrag = false
        end
    end
end

---------------------------------------------------------------- top bar

local function topButton(x, y, s, icon, title, key, fn)
    local mx, my = mouse()
    local hov = mx >= x and my >= y and mx < x + s and my < y + s
    UI.Btn(x, y, s, s, hov and (input.IsMouseDown(MOUSE_LEFT) and "p" or "h") or "n")
    UI.Icon(icon, x + (s - S(28)) / 2, y + (s - S(28)) / 2, S(28))
    hit(x, y, s, s, {fn = fn})
    if hov then UI.SetTip({{title, SK.F(18, "B")}, key and {key, SK.F(16), UI.INK2} or nil}) end
end

local function watching() return not C.myF or not C.alive end
HUD.Watching = watching

local function topMenu(y)
    local s = S(46)
    local x = ScrW() - S(14) - s
    local function add(icon, title, key, fn)
        topButton(x, y, s, icon, title, key, fn)
        x = x - s - S(6)
    end
    add("i_flag", T("hud_lobby"), "F1", function() hook.Run("StockadeOpen", "lobby") end)
    add("i_gear", T("hud_settings"), "F4", function() hook.Run("StockadeOpen", "settings") end)
    add("i_book", T("hud_manual"), T("hud_manual_sub"), function() hook.Run("StockadeOpen", "manual") end)
    if SK.Admin and SK.Admin.IsStaff() then
        add("i_staff", T("hud_staff"), SK.Admin.SystemName(), function() SK.Admin.Open() end)
    end
    if C.lobby and C.lobby.cfg and C.lobby.cfg.walkMode then
        add("i_eye", T("hud_walk_btn"), "F2", function() SK.SetMode("walk", Cam.Cell()) end)
    end
    return x
end

-- one entry of the strip at the top: icon and number, a thin line before the next
local function stripCell(x, y, w, h, icon, text, col, last, beat)
    local is = S(30)
    -- something came in: the icon swells for a moment
    local big = S(7) * (beat or 0)
    UI.Icon(icon, x + S(12) - big / 2, y + (h - is - big) / 2, is + big)
    UI.Text(text, SK.F(22, "B"), x + S(12) + is + S(8), y + h / 2, col or UI.PAPER, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER, true)
    if not last then
        surface.SetDrawColor(204, 162, 84, 70)
        surface.DrawRect(x + w, y + S(13), 1, h - S(26))
    end
    local mx, my = mouse()
    return mx >= x and mx < x + w and my >= y and my < y + h
end

-- each load handed over tells what it brought, right where it was set down
local GAIN_COL = {wood = Color(240, 202, 142), stone = Color(232, 230, 220), iron = Color(206, 216, 228), food = Color(250, 170, 150), gold = Color(255, 214, 96)}
local GAIN_LIFE = 2.3
local function drawGains()
    local G = C.G
    if not G or not C.gains or #C.gains == 0 then return end
    local now, keep = CurTime(), {}
    local sw, sh = ScrW(), ScrH()
    for _, o in ipairs(C.gains) do
        local age = now - o.t
        if age < GAIN_LIFE then
            keep[#keep + 1] = o
            local x, y = math.Clamp(o.x, 0, G.W - 1), math.Clamp(o.y, 0, G.H - 1)
            local wp = Vector(G.ox + o.x * SK.CELL, G.oy + o.y * SK.CELL, G:Height(x, y) + 66)
            local sx, sy, ok
            if Cam.Active() then sx, sy, ok = Cam.ToScreen(wp)
            else
                local sc = wp:ToScreen()
                sx, sy, ok = sc.x, sc.y, sc.visible
                if wp:DistToSqr(EyePos()) > 1800 * 1800 then ok = false end
            end
            if ok and sx > -60 and sy > -40 and sx < sw + 60 and sy < sh + 40 then
                local k = age / GAIN_LIFE
                -- quick to appear, slow to rise, gone softly
                local a = math.Clamp(age / 0.12, 0, 1) * math.Clamp((1 - k) / 0.35, 0, 1)
                local rise = S(46) * (1 - (1 - k) ^ 2) + (o.lane or 0) * S(30)
                local f, is = SK.F(34, "B"), S(36)
                local text = "+" .. o.n
                surface.SetFont(f)
                local tw = surface.GetTextSize(text)
                local x0, cy = floor(sx - (is + S(5) + tw) / 2), floor(sy - rise)
                surface.SetAlphaMultiplier(a)
                UI.Icon("i_" .. o.res, x0, cy - is / 2, is)
                draw.SimpleTextOutlined(text, f, x0 + is + S(5), cy, GAIN_COL[o.res] or UI.PAPER, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER,
                    1, Color(24, 15, 8, 200))
                surface.SetAlphaMultiplier(1)
            end
        end
    end
    C.gains = keep
end
HUD.DrawGains = drawGains

-- and the counter it went to answers: the number warms up and the amount shows under it for a moment
local function counterGain(r)
    local g = C.gained and C.gained[r]
    local age = g and CurTime() - g.t
    if not age or age > 1.4 or age < 0 then return 0 end
    return math.Clamp(1 - age / 0.45, 0, 1), g.n, math.Clamp((1.4 - age) / 0.5, 0, 1) * math.Clamp(age / 0.1, 0, 1)
end

local function atPeace()
    local peace = (C.set and C.set.peace or 0) * 60
    return peace > 0 and SK.Now() < peace and peace
end

local function peaceRibbon(y)
    local peace = atPeace()
    if not peace then return end
    local text, f = T("hud_peace", clock(peace - SK.Now())), SK.F(17, "B")
    surface.SetFont(f)
    local w = surface.GetTextSize(text) + S(80)
    UI.Ribbon(ScrW() / 2 - w / 2, y, w, S(34), Color(96, 128, 74))
    UI.Text(text, f, ScrW() / 2, y + S(17), UI.PAPER, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, true)
end

-- which part of the day it is, and what comes next: icon and the lines of the tooltip
local function dayCell()
    if not C.set or C.set.night == false then return "i_clock", nil end
    local t = SK.Now()
    local c = t % SK.CYCLE
    local n, day = SK.NightAt(t)
    local dark = c >= SK.DAY + SK.DUSK * 0.5 and c < SK.DAY + SK.DUSK * 1.5 + SK.NIGHTFALL
    local left = dark and SK.DAY + SK.DUSK * 1.5 + SK.NIGHTFALL - c or (c < SK.DAY + SK.DUSK * 0.5 and SK.DAY + SK.DUSK * 0.5 - c or SK.CYCLE - c + SK.DAY)
    return dark and "i_moon" or "i_sun", {{T("hud_day", day), SK.F(18, "B")},
        {T(dark and "hud_night_left" or "hud_day_left", clock(left)), SK.F(16), UI.INK2}, {T(dark and "hud_night_d" or "hud_day_d"), SK.F(15), UI.INK3}}, dark, c
end

-- nightfall and daybreak are told once, in passing
local function dayRibbon(y)
    local _, tip, _, c = dayCell()
    if not tip then return end
    local a0, a1 = SK.DAY + SK.DUSK * 0.4, SK.CYCLE - SK.DUSK * 0.6
    local k, key
    if c >= a0 and c < a0 + 7 then k, key = c - a0, "hud_nightfall"
    elseif c >= a1 and c < a1 + 7 then k, key = c - a1, "hud_daybreak" end
    if not key then return end
    local a = math.Clamp(min(k * 2, (7 - k) * 1.2), 0, 1)
    local text, f = T(key), SK.F(18, "B")
    surface.SetFont(f)
    local w = surface.GetTextSize(text) + S(112)
    surface.SetAlphaMultiplier(a)
    UI.Ribbon(ScrW() / 2 - w / 2, y, w, S(38), key == "hud_nightfall" and Color(62, 74, 116) or Color(176, 124, 52))
    UI.Icon(key == "hud_nightfall" and "i_moon" or "i_sun", ScrW() / 2 - w / 2 + S(28), y + S(7), S(24))
    UI.Text(text, f, ScrW() / 2 + S(12), y + S(19), UI.PAPER, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, true)
    surface.SetAlphaMultiplier(1)
end

-- the race for points: every side with what it has, the leader first. Returns the height it took.
local function pointsBar(y)
    local mode = C.set and C.set.victory
    if mode ~= "dom" and mode ~= "time" then return 0 end
    local sides, seen = {}, {}
    for i, F in ipairs(C.factions) do
        local key = (F.team or 0) > 0 and "t" .. F.team or i
        local s = seen[key]
        if not s then s = {f = i, n = 0, alive = false, names = {}} seen[key] = s sides[#sides + 1] = s end
        s.n = s.n + (C.points[i] or 0)
        if i == C.myF then s.f = i end
        s.alive = s.alive or F.alive ~= false
        s.names[#s.names + 1] = F.realm or F.name
    end
    table.sort(sides, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.f < b.f end)
    local f, cw, h = SK.F(17, "B"), S(92), S(34)
    local n = min(#sides, 5)
    local left = mode == "time" and max(0, (C.set.minutes or 30) * 60 - SK.Now())
    local head = left and clock(left) or tostring(SK.DOM_GOAL)
    local w = S(98) + n * cw + S(14)
    local x = floor(ScrW() / 2 - w / 2)
    UI.Plate(x, y, w, h)
    area(x, y, w, h)
    UI.Icon(left and "i_hourglass" or "i_trophy", x + S(12), y + S(6), S(22))
    UI.Text(head, f, x + S(40), y + h / 2, UI.GOLD, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER, true)
    local mx, my = mouse()
    for k = 1, n do
        local s = sides[k]
        local cx = x + S(98) + (k - 1) * cw
        surface.SetDrawColor(204, 162, 84, 60)
        surface.DrawRect(cx - S(4), y + S(8), 1, h - S(16))
        UI.Icon("seal", cx + S(4), y + S(5), S(24), facCol(s.f, s.alive and 255 or 110))
        UI.Text(tostring(s.n), f, cx + S(33), y + h / 2, seen[s.f] == s and s.f == C.myF and UI.GOLD or UI.PAPER, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER, true)
        if mx >= cx and mx < cx + cw and my >= y and my < y + h then UI.SetTip({{table.concat(s.names, ", "), SK.F(17, "B")}, {T("hud_points", s.n), SK.F(15), UI.INK2}}) end
    end
    if mx >= x and mx < x + S(94) and my >= y and my < y + h then
        UI.SetTip({{T("set_vic_" .. mode), SK.F(17, "B")}, {T(left and "hud_time_tip" or "hud_dom_tip", SK.DOM_GOAL), SK.F(15), UI.INK2}})
    end
    return h + S(4)
end

-- what is asked of the realm: three errands, the harder the richer, under the seal on the left
local cvMis = CreateClientConVar("stockade_missions", "1", true, false, "Show the missions list")
local TIER = {Color(112, 158, 78), Color(204, 152, 58), Color(188, 66, 46)}
local function drawMissions(x, y)
    local list = C.missions or {}
    if #list == 0 or not C.set or C.set.missions == false then return y end
    local open = cvMis:GetBool()
    local w, hh, rh = S(276), S(38), S(62)
    local h = hh + (open and #list * rh + S(10) or 0)
    local mx, my = mouse()
    UI.Leather(x, y, w, h)
    area(x, y, w, h)
    UI.Icon("i_quest", x + S(13), y + S(7), S(24))
    UI.Text(T("hud_missions"), SK.F(18, "t"), x + S(44), y + hh / 2, UI.GOLD, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER, true)
    UI.Icon(open and "i_lower" or "i_right", x + w - S(34), y + S(10), S(18), open and Color(0, 0, 0, 0) or nil)
    if open then UI.Text("–", SK.F(22, "B"), x + w - S(25), y + hh / 2 - S(1), UI.SAND, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER) end
    hit(x, y, w, hh, {fn = function() cvMis:SetBool(not open) end})
    if mx >= x and mx < x + w and my >= y and my < y + hh then UI.SetTip({{T("hud_missions_tip"), SK.F(15), UI.INK2}}) end
    if not open then return y + h end
    local f, fs = SK.F(16, "B"), SK.F(15, "B")
    for k, m in ipairs(list) do
        local ry = y + hh + (k - 1) * rh
        local iw = w - S(28)
        UI.Wood(x + S(14), ry, iw, rh - S(6))
        surface.SetDrawColor(TIER[m.w] or TIER[1])
        surface.DrawRect(x + S(14), ry + S(2), S(4), rh - S(10))
        local tx, right = x + S(26), x + S(14) + iw - S(8)
        local have = min(m.have, m.n)
        local count = have .. "/" .. m.n
        surface.SetFont(fs)
        local cw = surface.GetTextSize(count)
        UI.Text(UI.Fit(SK.MissionText(m.kind, m.n), f, right - tx - cw - S(8)), f, tx, ry + S(6), UI.PAPER, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
        UI.Text(count, fs, right, ry + S(7), have >= m.n and UI.GREEN or UI.SAND, TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP)
        UI.Bar(tx, ry + S(26), right - tx, S(7), have / max(1, m.n), "prog")
        local px = tx
        for _, r in ipairs(SK.RES) do
            if (m.pay[r] or 0) > 0 then
                UI.Icon("i_" .. r, px, ry + S(35), S(17))
                local t = "+" .. m.pay[r]
                UI.Text(t, fs, px + S(20), ry + S(43), UI.SAND, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
                surface.SetFont(fs)
                px = px + S(28) + surface.GetTextSize(t)
            end
        end
        if mx >= x + S(14) and mx < x + S(14) + iw and my >= ry and my < ry + rh - S(6) then
            UI.SetTip({{SK.MissionText(m.kind, m.n), SK.F(17, "B")}, {T("ms_tier" .. m.w), SK.F(15, "B"), TIER[m.w]}, {T("hud_mission_pay"), SK.F(15), UI.INK2}})
        end
    end
    return y + h
end

-- the realm's own colours, hanging at the upper left
local function realmPlate(x, y, F, f, maxW)
    local col = facCol(f)
    local fT, fS = SK.F(23, "t"), SK.F(15, "B")
    local name = UI.Fit(F.realm or F.name or "", fT, maxW - S(76))
    local sub = UI.Fit(F.king or F.name or "", fS, maxW - S(76))
    surface.SetFont(fT)
    local tw = surface.GetTextSize(name)
    surface.SetFont(fS)
    tw = max(tw, (surface.GetTextSize(sub)))
    local w, h = tw + S(82), S(54)
    UI.Leather(x, y, w, h)
    area(x, y, w, h)
    UI.Icon("seal", x + S(11), y + S(7), S(40), col)
    UI.Text(name, fT, x + S(60), y + S(6), UI.PAPER, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP, true)
    UI.Text(sub, fS, x + S(60), y + S(30), UI.SAND)
end

local function drawTopBar()
    local F = SK.MyFaction()
    local h, y = S(54), S(8)
    local bx = topMenu(S(12))
    if watching() then return end
    local cell, popW, clockW = S(104), S(126), S(112)
    local w = cell * #SK.RES + popW + clockW + S(16)
    local x = floor(ScrW() / 2 - w / 2)
    -- narrow screens: the strip moves aside before it touches the buttons
    if x + w > bx then x = max(S(8), floor(bx - w)) end
    UI.Leather(x, y, w, h)
    area(x, y, w, h)
    local xx = x + S(8)
    for _, r in ipairs(SK.RES) do
        local beat, got, show = counterGain(r)
        local col = beat > 0 and Color(Lerp(beat, UI.PAPER.r, 255), Lerp(beat, UI.PAPER.g, 214), Lerp(beat, UI.PAPER.b, 120)) or nil
        if got then
            surface.SetAlphaMultiplier(show)
            draw.SimpleTextOutlined("+" .. got, SK.F(26, "B"), xx + S(50), y + h + S(atPeace() and 52 or 12), GAIN_COL[r], TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER,
                max(1, floor(S(2))), Color(24, 15, 8, 220))
            surface.SetAlphaMultiplier(1)
        end
        if stripCell(xx, y, cell, h, "i_" .. r, tostring(C.res and C.res[r] or 0), col, nil, beat) then
            UI.SetTip({{T("r_" .. r), SK.F(18, "B")}, {T("hud_res_tip_" .. r), SK.F(16), UI.INK2}})
        end
        xx = xx + cell
    end
    local full = (C.pop or 0) >= (C.cap or 0)
    local capMax = C.set and C.set.popCap or 200
    if stripCell(xx, y, popW, h, "i_pop", string.format("%d/%d", C.pop or 0, min(C.cap or 0, capMax)), full and UI.ROSE or nil) then
        UI.SetTip({{T("hud_pop"), SK.F(18, "B")}, {T("hud_pop_tip", capMax), SK.F(16), UI.INK2}})
    end
    xx = xx + popW
    local dayIcon, dayTip = dayCell()
    if stripCell(xx, y, clockW, h, dayIcon, clock(SK.Now()), nil, true) and dayTip then UI.SetTip(dayTip) end
    local yy = y + h + S(4)
    yy = yy + pointsBar(yy)
    peaceRibbon(yy)
    dayRibbon(yy + (atPeace() and S(38) or 0))
    if F and x > S(150) then realmPlate(S(14), y, F, C.myF, x - S(26)) end
    HUD.leftY = drawMissions(S(14), S(70)) + S(8)
end

---------------------------------------------------------------- the command card

local TECH_KEYS = {"C", "V", "B", "N", "M", "G", "H", "J", "K"}
local ECO = {"keep", "house", "lumbercamp", "minecamp", "mill", "farm", "coop", "fishery", "market", "infirmary", "palisade", "pgate", "road", "bridge"}
local MIL = {"barracks", "range", "stable", "workshop", "smithy", "tower", "wall", "sgate", "port", "foundry"}
HUD.ECO, HUD.MIL = ECO, MIL

local function costTip(cost)
    return {"", SK.F(16), icons = UI.CostIcons(cost, C.res)}
end

local function trainTarget(blds, ut)
    local best
    for _, b in ipairs(blds) do
        if b.done and b.def.trains and table.HasValue(b.def.trains, ut) then
            if not best or #(b.q or {}) < #(best.q or {}) then best = b end
        end
    end
    return best
end

local function techState(t)
    if C.techs[t] then return "done" end
    if C.researching[t] then return "busy" end
    local d = SK.Techs[t]
    if d.req and not C.techs[d.req] then return "locked" end
    return "ok"
end

-- builds the card: list of {icon, key, fn, rfn, tip, disabled, active, badge}
local function buildCard()
    local card = {}
    local units = I.OwnSelectedUnits()
    local blds = I.OwnSelectedBuildings()
    if #units > 0 then
        local peasants = #I.Peasants() > 0
        if I.page and peasants then
            local list = I.page == "eco" and ECO or MIL
            for _, t in ipairs(list) do
                local d = SK.Buildings[t]
                local lack = d.need and not C.techs[d.need]
                local afford = SK.CanAfford(d.cost) and not lack
                local up, most
                if t == "tower" then up, most = I.Towers() end
                local shut = most and up >= most
                card[#card + 1] = {icon = "p_" .. t, key = d.key, fn = function() I.StartPlace(t) end, disabled = not afford or shut, locked = lack,
                    badge = most and up .. "/" .. most or nil,
                    active = C.placing and C.placing.t == t, portrait = true,
                    tip = {{T("b_" .. t), SK.F(19, "B")}, costTip(d.cost), {T("d_" .. t), SK.F(15), UI.INK2, wrap = true},
                        most and {T("s_towers", up, most), SK.F(15), shut and UI.RED or UI.INK2} or d.pop and {T("s_pop_add", d.pop), SK.F(15), UI.GREEN} or (lack and {T("s_req", T("t_" .. d.need)), SK.F(15), UI.RED}) or nil}}
            end
            while #card < 14 do card[#card + 1] = false end
            card[15] = {icon = "i_back", key = "Esc", fn = function() I.page = nil C.placing = nil end,
                tip = {{T("c_back"), SK.F(18, "B")}}}
            return card
        end
        card[1] = {icon = "i_attack", key = "Z", fn = function() I.cmd = "amove" C.placing = nil end, active = I.cmd == "amove",
            tip = {{T("c_amove"), SK.F(19, "B")}, {T("d_amove"), SK.F(15), UI.INK2, wrap = true}}}
        card[2] = {icon = "i_stop", key = "X", fn = function() I.Stop() end,
            tip = {{T("c_stop"), SK.F(19, "B")}, {T("d_stop"), SK.F(15), UI.INK2, wrap = true}}}
        card[3] = false
        card[4] = false
        card[5] = false
        -- formation for soldiers and ships
        local army, loaded = false, false
        for _, id in ipairs(units) do
            local u = C.units[id]
            local d = u and SK.Units[u.t]
            if d and d.class ~= "worker" and d.class ~= "healer" and not d.trade then army = true end
            if d and d.cargo and (u.carry or 0) > 0 then loaded = true end
        end
        if army then
            local forms = {{"line", "C"}, {"box", "F"}, {"loose", "G"}}
            for k, m in ipairs(forms) do
                card[2 + k] = {icon = "i_f_" .. m[1], key = m[2], active = (C.form or "line") == m[1],
                    fn = function() I.Form(m[1]) end,
                    tip = {{T("c_f_" .. m[1]), SK.F(19, "B")}, {T("d_f_" .. m[1]), SK.F(15), UI.INK2, wrap = true}}}
            end
        end
        if loaded then
            card[9] = {icon = "i_unload", key = "U", fn = function() I.Unload() end,
                tip = {{T("c_unload"), SK.F(19, "B")}, {T("d_unload"), SK.F(15), UI.INK2, wrap = true}}}
        end
        if peasants then
            card[6] = {icon = "i_build", key = "B", fn = function() I.page = "eco" end,
                tip = {{T("c_eco"), SK.F(19, "B")}, {T("d_eco"), SK.F(15), UI.INK2, wrap = true}}}
            card[7] = {icon = "i_military", key = "V", fn = function() I.page = "mil" end,
                tip = {{T("c_mil"), SK.F(19, "B")}, {T("d_mil"), SK.F(15), UI.INK2, wrap = true}}}
            card[8] = {icon = "i_repair", key = nil, fn = nil, passive = true,
                tip = {{T("c_repair"), SK.F(19, "B")}, {T("d_repair"), SK.F(15), UI.INK2, wrap = true}}}
        end
        -- what the king calls to those around him: one of the two always holds
        local king = SK.KingOf(C.myF)
        if king and C.sel[king.id] then
            local wait, at = math.ceil(I.KingWait(king)), peasants and 10 or 5
            for k, m in ipairs({{"war", "i_attack", "R", SK.KING_WAR}, {"guard", "i_shield", "T", SK.KING_GUARD}}) do
                local on = (king.cmd or "guard") == m[1]
                card[at + k] = {icon = m[2], key = m[3], crown = true, active = on, disabled = not on and wait > 0, badge = not on and wait > 0 and tostring(wait) or nil,
                    fn = function() I.KingCmd(m[1]) end,
                    tip = {{T("c_k_" .. m[1]), SK.F(19, "B")}, {T("d_k_" .. m[1], floor(m[4] * 100 + 0.5)), SK.F(15), UI.INK2, wrap = true},
                        on and {T("s_k_on"), SK.F(15), UI.GREEN} or (wait > 0 and {T("s_k_wait", wait), SK.F(15), UI.RED}) or nil}}
            end
        end
        for k = 1, 14 do if card[k] == nil then card[k] = false end end
        card[15] = {icon = "i_delete", key = "Del", fn = function() I.Delete() end, danger = true,
            tip = {{T("c_delete"), SK.F(19, "B")}, {T("d_delete_units"), SK.F(15), UI.INK2, wrap = true}}}
        return card
    end
    if #blds > 0 then
        local b = blds[1]
        local same = {}
        for _, o in ipairs(blds) do if o.t == b.t then same[#same + 1] = o end end
        local def = b.def
        if def.hall then return nil end      -- a village is held, not commanded
        if b.done and b.t == "house" then
            -- every picked house that can still grow, the lowest ones first
            local lo, up = 9, {}
            for _, o in ipairs(same) do
                local l = o.lvl or 0
                if o.done and l < #SK.HouseUp and #(o.q or {}) == 0 then
                    if l < lo then lo, up = l, {} end
                    if l == lo then up[#up + 1] = o end
                end
            end
            local step = SK.HouseUp[lo + 1]
            local busy = b.q and b.q[1] and b.q[1].k == "h"
            if step then
                card[1] = {icon = "i_houseup", key = "F", disabled = not SK.CanAfford(step.cost), badge = #up > 1 and "x" .. #up or nil,
                    fn = function() I.HouseUp(up) end,
                    tip = {{T("c_houseup_" .. (lo + 1)), SK.F(19, "B")}, costTip(step.cost), {T("d_houseup"), SK.F(15), UI.INK2, wrap = true},
                        {T("s_pop_add", step.pop), SK.F(15), UI.GREEN}, #up > 1 and {T("s_houseup_each"), SK.F(14), UI.INK3} or nil}}
            else
                card[1] = {icon = busy and "i_houseup" or "p_house_l3", portrait = not busy, passive = true, done = not busy,
                    tip = {{T(busy and "s_houseup_busy" or "s_houseup_max"), SK.F(18, "B")}}}
            end
        end
        if b.done then
            for _, ut in ipairs(def.trains or {}) do
                local d = SK.Units[ut]
                local tgt = trainTarget(same, ut)
                local afford = SK.CanAfford(d.cost)
                local popOk = (C.pop or 0) + d.pop <= min(C.cap or 0, C.set and C.set.popCap or 200)
                local queued = 0
                for _, o in ipairs(same) do for _, it in ipairs(o.q or {}) do if it.id == ut then queued = queued + 1 end end end
                card[#card + 1] = {icon = "p_" .. ut, key = d.key, portrait = true, disabled = not afford or not tgt,
                    badge = queued > 0 and tostring(queued) or nil,
                    fn = function(shift) local t = trainTarget(same, ut) if t then I.Train(t, ut, shift and 5 or 1) end end,
                    rfn = function()
                        for _, o in ipairs(same) do
                            local q = o.q or {}
                            for j = #q, 1, -1 do if q[j].id == ut then I.CancelQ(o, j) return end end
                        end
                    end,
                    tip = {{T("u_" .. ut), SK.F(19, "B")}, costTip(d.cost),
                        {T("s_train_stats", d.hp, d.atk, d.arm[1], d.arm[2], d.time), SK.F(15), UI.INK},
                        {T("d_" .. ut), SK.F(15), UI.INK2, wrap = true},
                        not popOk and {T("s_pop_full"), SK.F(15), UI.RED} or nil,
                        {T("s_train_keys"), SK.F(14), UI.INK3}}}
            end
            while #card < 5 do card[#card + 1] = false end
            -- the letters that train somebody here are taken
            local keys, taken = {}, {}
            for _, ut in ipairs(def.trains or {}) do taken[SK.Units[ut].key or ""] = true end
            for _, l in ipairs(TECH_KEYS) do if not taken[l] then keys[#keys + 1] = l end end
            for k, t in ipairs(def.techs or {}) do
                local d = SK.Techs[t]
                local st = techState(t)
                local tip = {{T("t_" .. t), SK.F(19, "B")}}
                if st == "ok" then tip[#tip + 1] = costTip(d.cost) end
                tip[#tip + 1] = {T("d_" .. t), SK.F(15), UI.INK2, wrap = true}
                if st == "done" then tip[#tip + 1] = {T("s_researched"), SK.F(15), UI.GREEN}
                elseif st == "busy" then tip[#tip + 1] = {T("s_researching"), SK.F(15), UI.INK}
                elseif st == "locked" then tip[#tip + 1] = {T("s_req", T("t_" .. d.req)), SK.F(15), UI.RED} end
                card[5 + k] = {icon = "t_" .. t, key = keys[k], portrait = true,
                    done = st == "done", disabled = st ~= "ok" or not SK.CanAfford(d.cost),
                    fn = function() I.Research(b, t) end, tip = tip}
            end
            if def.gate then
                local modes = {{"auto", "i_gate_auto", "Z"}, {"open", "i_gate_open", "X"}, {"locked", "i_gate_lock", "C"}}
                for k, m in ipairs(modes) do
                    card[k] = {icon = m[2], key = m[3], active = b.mode == m[1],
                        fn = function() for _, o in ipairs(same) do I.Gate(o, m[1]) end end,
                        tip = {{T("c_gate_" .. m[1]), SK.F(19, "B")}, {T("d_gate_" .. m[1]), SK.F(15), UI.INK2, wrap = true}}}
                end
            end
            if def.trains then
                card[13] = {icon = "i_rally", key = "R", active = I.cmd == "rally", fn = function() I.cmd = "rally" end,
                    tip = {{T("c_rally"), SK.F(19, "B")}, {T("d_rally"), SK.F(15), UI.INK2, wrap = true}}}
            end
        end
        for k = 1, 14 do if card[k] == nil then card[k] = false end end
        card[15] = {icon = "i_delete", key = "Del", danger = true, fn = function() I.Delete() end,
            tip = {{T(b.done and "c_demolish" or "c_cancel_build"), SK.F(19, "B")},
                {T(b.done and "d_demolish" or "d_cancel_build"), SK.F(15), UI.INK2, wrap = true}}}
        return card
    end
    return nil
end

-- which of the card's three rows hold at least one button
local function cardRows(card, cols, rows)
    local used = {}
    if not card then return used end
    for r = 0, rows - 1 do
        for c = 1, cols do
            if card[r * cols + c] then used[#used + 1] = r break end
        end
    end
    return used
end

local function wrapTip(it)
    local lines = {}
    for _, l in ipairs(it.tip) do
        if l then
            if l.wrap then
                for _, s in ipairs(UI.Wrap(l[1], l[2], S(330))) do lines[#lines + 1] = {s, l[2], l[3]} end
            elseif l.icons then
                if #l.icons > 0 then lines[#lines + 1] = l end
            else
                lines[#lines + 1] = l
            end
        end
    end
    if it.key then lines[#lines + 1] = {T("s_hotkey", it.key), SK.F(14), UI.INK3} end
    return lines
end

local function drawCard(card, used, x, y, cols, bs, gap)
    I.cardKeys = {}
    if not card then return end
    local mx, my = mouse()
    for vr, r in ipairs(used) do
        for c = 1, cols do
            local it = card[r * cols + c]
            local cx, cy = x + (c - 1) * (bs + gap), y + (vr - 1) * (bs + gap)
            if it then
                local hov = mx >= cx and my >= cy and mx < cx + bs and my < cy + bs
                local st = it.disabled and "d" or ((it.active or hov) and "h" or "n")
                if it.passive then st = "d" end
                if hov and input.IsMouseDown(MOUSE_LEFT) and not it.disabled and not it.passive then st = "p" end
                UI.Btn(cx, cy, bs, bs, st)
                local pad = it.portrait and S(5) or S(13)
                UI.Icon(it.icon, cx + pad, cy + pad, bs - pad * 2, (it.disabled or it.passive) and Color(138, 130, 122) or nil)
                if it.locked then UI.Icon("i_lock", cx + bs - S(25), cy + bs - S(27), S(21)) end
                if it.done then UI.Icon("i_check", cx + bs - S(26), cy + S(3), S(23)) end
                if it.crown then UI.Icon("i_crown", cx + bs - S(26), cy + S(3), S(22), it.disabled and Color(138, 130, 122) or nil) end
                if it.badge then
                    local bf = SK.F(15, "B")
                    surface.SetFont(bf)
                    local bw = max(S(22), surface.GetTextSize(it.badge) + S(10))
                    draw.RoundedBox(S(10), cx + bs - bw - S(4), cy + bs - S(25), bw, S(21), Color(20, 10, 6, 240))
                    draw.RoundedBox(S(9), cx + bs - bw - S(3), cy + bs - S(24), bw - S(2), S(19), Color(168, 44, 30))
                    UI.Text(it.badge, bf, cx + bs - bw / 2 - S(4), cy + bs - S(15), Color(255, 240, 210), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
                end
                if it.key then
                    local kf = SK.F(13, "B")
                    surface.SetFont(kf)
                    local kw = max(S(18), surface.GetTextSize(it.key) + S(9))
                    draw.RoundedBox(S(4), cx + S(5), cy + S(5), kw, S(18), Color(18, 11, 6, 215))
                    UI.Text(it.key, kf, cx + S(5) + kw / 2, cy + S(14), it.disabled and UI.SAND2 or UI.GOLD, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
                    if #it.key == 1 and not it.disabled and it.fn then
                        I.cardKeys[it.key] = it.fn
                    elseif #it.key == 1 and it.disabled then
                        I.cardKeys[it.key] = function() SK.Snd.Play("deny", 0.6) end
                    end
                end
                hit(cx, cy, bs, bs, {fn = it.fn, rfn = it.rfn, disabled = it.disabled})
                if hov and it.tip then UI.SetTip(wrapTip(it), {ScrW() - HUD.Layout().pad, y - HUD.Layout().rim - (I.page and S(28) or S(6)), true, true}) end
            end
        end
    end
end

---------------------------------------------------------------- selection panel

local function watching() return HUD.Watching() end

-- a row of small recessed plates: icon, number, and the name of the number when the mouse asks
local function statRow(x, y, list, right)
    local f = SK.F(17, "B")
    local mx, my = mouse()
    local h = S(30)
    for _, st in ipairs(list) do
        surface.SetFont(f)
        local w = S(34) + surface.GetTextSize(st.wide or st[2]) + S(10)
        if x + w > right then break end
        UI.Wood(x, y, w, h)
        if st.frac then
            -- fills up while the next shot is being made ready
            local ready = st.frac >= 1
            surface.SetDrawColor(20, 10, 6, 200)
            surface.DrawRect(x + S(4), y + h - S(6), w - S(8), S(3))
            surface.SetDrawColor(ready and 126 or 226, ready and 176 or 168, ready and 92 or 74)
            surface.DrawRect(x + S(4), y + h - S(6), (w - S(8)) * st.frac, S(3))
        end
        UI.Icon(st[1], x + S(6), y + (h - S(21)) / 2, S(21))
        UI.Text(st[2], f, x + S(32), y + h / 2, UI.PAPER, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        if st[3] and mx >= x and my >= y and mx < x + w and my < y + h then
            UI.SetTip({{st[3], SK.F(17, "B")}, st[4] and {st[4], SK.F(15), UI.INK2} or nil})
        end
        x = x + w + S(6)
    end
end

-- how often it shoots and, while it reloads, the seconds left until it can shoot again
local function reloadStat(id, cd)
    local sp = (C.set and C.set.speed) or 1
    local at = C.shots and C.shots[id]
    local left = at and max(0, cd - (SK.Now() - at)) or 0
    local whole = string.format("%.1f s", cd / sp)
    return {"i_hourglass", left > 0 and string.format("%.1f / %s", left / sp, whole) or whole, T("st_rate"), T(left > 0 and "st_rate_wait" or "st_rate_d", whole),
        wide = string.format("%.1f / %s", cd / sp, whole), frac = 1 - left / cd}
end

local PS = 116
-- the portrait with a strip of the realm's cloth under it
local function portrait(icon, f, x, y)
    local ps = S(PS)
    UI.Wood(x, y, ps, ps)
    UI.Icon(icon, x + S(5), y + S(3), ps - S(10))
    if f then UI.Ribbon(x - S(4), y + ps - S(6), ps + S(8), S(16), facCol(f)) end
    return x + ps + S(18)
end

local function relColor(f)
    if f == 0 then return UI.SAND end
    if f == C.myF then return UI.GOLD end
    if watching() then
        -- the realm's colour, light enough to read on leather
        local c = facCol(f)
        return Color(c.r * 0.55 + 112, c.g * 0.55 + 108, c.b * 0.55 + 100)
    end
    return SK.Allied(f) and UI.SKY or UI.ROSE
end

local function titleAndLife(name, f, hp, maxhp, tx, y, right)
    UI.Text(UI.Fit(name, SK.F(26, "t"), right - tx), SK.F(26, "t"), tx, y - S(4), UI.PAPER, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP, true)
    local F = C.factions[f]
    UI.Text(UI.Fit(F and (F.realm or F.name) or "", SK.F(16, "B"), right - tx), SK.F(16, "B"), tx, y + S(26), relColor(f))
    local bw = min(S(230), right - tx - S(96))
    UI.Bar(tx, y + S(49), bw, S(16), hp / max(1, maxhp), hp / max(1, maxhp) < 0.35 and "hpbad" or "hp")
    UI.Text(hp .. " / " .. maxhp, SK.F(15, "B"), tx + bw + S(10), y + S(57), UI.SAND, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
end

local ANIM_STATE = {[0] = "s_idle", "s_moving", "s_fighting", "s_working", "s_working", "s_building", "s_working", "s_working"}

local function drawUnitInfo(u, x, y, w, h)
    local d = SK.Units[u.t]
    local tx, right = portrait("p_" .. u.t, u.f, x, y), x + w
    titleAndLife(T("u_" .. u.t), u.f, floor(d.hp * (u.hp or 100) / 100 + 0.5), d.hp, tx, y, right)
    local list = {}
    if d.heal then list[#list + 1] = {"i_heal", tostring(d.heal), T("st_heal"), T("st_heal_d")} end
    -- a galley with guns fights with those; an archer on a wall reaches farther
    local arms = u.t == "warship" and u.f == C.myF and C.techs.shipguns and SK.ShipGuns or d
    local reach = arms.range + (u.up and SK.TALL_WALL or 0)
    if arms.atk > 0 then list[#list + 1] = {"i_attack", tostring(arms.atk), T("st_attack"), T("st_attack_d")} end
    if d.range >= 1 then list[#list + 1] = {"i_range", string.format("%g", reach), T("st_range"), T("st_range_d")} end
    if d.range >= 1 and d.atk > 0 then list[#list + 1] = reloadStat(u.id, arms.cd) end
    list[#list + 1] = {"i_shield", d.arm[1] .. " / " .. d.arm[2], T("st_armour"), T("st_armour_d")}
    if u.t == "peasant" and u.carry and u.carry > 0 then
        list[#list + 1] = {"i_" .. SK.RES[u.carry], tostring(u.load or 0), T("s_carrying"), T("s_carrying_d", u.load or 0, SK.Lower(T("r_" .. SK.RES[u.carry])))}
    elseif d.cargo then
        local room = I.CargoRoom(u)
        list[#list + 1] = {"i_pop", (u.carry or 0) .. " / " .. room, T(d.horse and "s_inside" or "s_aboard", u.carry or 0, room)}
    end
    statRow(tx, y + S(74), list, right)
    local state = ANIM_STATE[u.anim or 0] or "s_idle"
    if d.heal and state == "s_fighting" then state = "s_healing" end
    if d.beast then state = d.tame and "s_tame" or "s_wild" end
    if u.idle and u.f == C.myF then state = "s_idle" end
    if u.up then state = "s_onwall" end
    if d.trade then state = (u.anim or 0) == 0 and "s_cart_idle" or "s_cart" end
    local line = T(state)
    local led = u.t == "king" and (u.cmd or "guard") or SK.LedBy(u)
    if led then
        local what = T((u.t == "king" and "s_k_" or "s_led_") .. led, floor((led == "war" and SK.KING_WAR or SK.KING_GUARD) * 100 + 0.5))
        line = u.t == "king" and what or line .. "   ·   " .. what
    elseif arms.bonus and not u.up then
        local parts = {}
        for cls, v in SortedPairs(arms.bonus) do parts[#parts + 1] = "+" .. v .. " " .. T("cls_" .. cls) end
        line = line .. "   ·   " .. T("s_bonus") .. " " .. table.concat(parts, ", ")
    end
    UI.Text(UI.Fit(line, SK.F(16), right - tx), SK.F(16), tx, y + S(112), UI.SAND)
end

local function villageOf(b)
    for _, v in ipairs(C.villages or {}) do if v.id == b.id then return v end end
end

local function drawBuildingInfo(b, x, y, w, h)
    local def = b.def
    local lvl = b.t == "house" and (b.lvl or 0) or 0
    local tx, right = portrait("p_" .. b.t .. (lvl > 0 and "_l" .. min(3, lvl + 1) or ""), b.f, x, y), x + w
    if def.hall then
        -- whose it is, who is taking it and what it is worth
        local v = villageOf(b)
        UI.Text(UI.Fit(T("b_hall"), SK.F(26, "t"), right - tx), SK.F(26, "t"), tx, y - S(4), UI.PAPER, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP, true)
        local F = C.factions[b.f]
        UI.Text(b.f == 0 and T("vl_free") or T("vl_held", F and (F.realm or F.name) or "?"), SK.F(16, "B"), tx, y + S(26), b.f == 0 and UI.SAND or relColor(b.f))
        local ly = y + S(50)
        if v and v.prog > 0 then
            local B = C.factions[v.by]
            UI.Bar(tx, ly, min(S(230), right - tx - S(52)), S(16), v.prog / 100, "prog")
            UI.Text(v.prog .. "%", SK.F(15, "B"), tx + min(S(230), right - tx - S(52)) + S(10), ly + S(8), UI.SAND, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            UI.Text(UI.Fit(T("vl_taking", B and (B.realm or B.name) or "?"), SK.F(16), right - tx), SK.F(16), tx, ly + S(20), relColor(v.by))
        else
            for k, l in ipairs(UI.Wrap(T(b.f ~= 0 and SK.Allied(b.f) and "vl_ours" or "vl_how"), SK.F(16), right - tx)) do
                if k <= 4 then UI.Text(l, SK.F(16), tx, ly + (k - 1) * S(21), UI.SAND) end
            end
        end
        return
    end
    titleAndLife(T(lvl > 0 and "b_house_l" .. min(3, lvl + 1) or "b_" .. b.t), b.f, b.hp, b.maxhp, tx, y, right)
    local ly = y + S(74)
    if not b.done then
        UI.Text(T("s_building", floor(b.prog * 100)), SK.F(17), tx, ly, UI.PAPER)
        UI.Bar(tx, ly + S(26), min(S(230), right - tx), S(14), b.prog, "prog")
        return
    end
    local q = b.own and b.q or {}
    if #q > 0 then
        -- what is being made, first in line first
        local qs = S(50)
        local mx, my = mouse()
        for j, it in ipairs(q) do
            local qx = tx + (j - 1) * (qs + S(5)) + (j > 1 and S(8) or 0)
            if qx + qs > right then break end
            local hov = mx >= qx and my >= ly and mx < qx + qs and my < ly + qs
            UI.Btn(qx, ly, qs, qs, hov and "h" or "n")
            UI.Icon(it.k == "h" and "i_houseup" or (it.k == "t" and "t_" or "p_") .. it.id, qx + S(4), ly + S(4), qs - S(8))
            if hov then UI.Icon("i_delete", qx + qs - S(22), ly + S(2), S(20)) end
            hit(qx, ly, qs, qs, {fn = function() I.CancelQ(b, j) end})
            if hov then
                UI.SetTip({{T(it.k == "h" and "s_houseup_busy" or (it.k == "t" and "t_" or "u_") .. it.id), SK.F(18, "B")}, {T("s_cancel_refund"), SK.F(15), UI.INK2}})
            end
        end
        local first = q[1]
        local whole = first.k == "h" and (SK.HouseUp[lvl + 1] or SK.HouseUp[1]).time or (first.k == "t" and SK.Techs[first.id].time or SK.Units[first.id].time)
        local secs = whole * (1 - (b.qprog or 0))
        local bw = min(S(230), right - tx - S(70))
        UI.Bar(tx, ly + qs + S(6), bw, S(12), b.qprog or 0, "prog")
        UI.Text(clock(secs / ((C.set and C.set.speed) or 1)), SK.F(15, "B"), tx + bw + S(10), ly + qs + S(12), UI.SAND, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        return
    end
    -- what it does
    local info = {}
    if def.pop then
        local n = def.pop
        for k = 1, lvl do n = n + (SK.HouseUp[k] and SK.HouseUp[k].pop or 0) end
        info[#info + 1] = T("s_pop_add", n)
    end
    if def.ward then info[#info + 1] = T("s_ward", def.ward) end
    if def.drop then
        local rs = {}
        for _, r in ipairs(SK.RES) do if def.drop[r] then rs[#rs + 1] = T("r_" .. r) end end
        info[#info + 1] = T("s_accepts", table.concat(rs, ", "))
    end
    if def.shoot then
        local manned = b.t == "tower" and b.linked
        local atk = def.shoot.atk + ((b.f == C.myF and C.techs.arrowslits) and 3 or 0)
        statRow(tx, ly, {{"i_attack", tostring(atk), T("st_attack"), T("st_attack_d")},
            {"i_range", tostring(def.shoot.range + (manned and SK.LINK_RANGE or 0)), T("st_range"), T("st_range_d")}, reloadStat(b.id, def.shoot.cd)}, right)
        ly = ly + S(37)
        if b.t == "tower" then info[#info + 1] = T(manned and "s_tower_manned" or "s_tower_alone") end
    end
    if def.wall or def.gate then info[#info + 1] = T(b.linked and "s_wall_linked" or "s_wall_alone") end
    if def.gate then info[#info + 1] = T("s_gate_mode", T("c_gate_" .. (b.mode or "auto"))) end
    if def.road then info[#info + 1] = T("s_road", floor((SK.ROAD_SPEED - 1) * 100 + 0.5)) end
    if def.deck then info[#info + 1] = T("s_bridge") end
    if def.coop then info[#info + 1] = T("s_coop", SK.COOP_FOOD, SK.COOP_EVERY) end
    if def.fish then
        info[#info + 1] = T("s_fish")
        if b.own or b.f == C.myF then
            local n, room = SK.FarmHands(b)
            info[#info + 1] = T("fish_hands", min(n, room), room)
        end
    elseif def.farm then
        info[#info + 1] = T("s_farm")
        if b.own or b.f == C.myF then
            local n, room = SK.FarmHands(b)
            info[#info + 1] = T("farm_hands", min(n, room), room)
            if SK.MillNear(b.x + b.w / 2, b.y + b.h / 2, b.f) then info[#info + 1] = T("farm_mill", floor(SK.MILL_BONUS * 100 + 0.5)) end
        end
    end
    local lines = UI.Wrap(table.concat(info, "  ·  "), SK.F(16), right - tx)
    for k = 1, min(4, #lines) do UI.Text(lines[k], SK.F(16), tx, ly + (k - 1) * S(21), UI.SAND) end
end

local function drawMulti(units, x, y, w, h)
    local cs, gap = S(52), S(5)
    local cols = max(1, floor((w + gap) / (cs + gap)))
    local rows = max(1, floor((h + gap) / (cs + S(9) + gap)))
    local mx, my = mouse()
    -- order: by type, then id
    table.sort(units, function(a, b)
        local oa, ob = SK.Units[a.t].order, SK.Units[b.t].order
        if oa ~= ob then return oa < ob end
        return a.id < b.id
    end)
    local room = cols * rows
    for k, u in ipairs(units) do
        local cx = x + ((k - 1) % cols) * (cs + gap)
        local cy = y + floor((k - 1) / cols) * (cs + S(9) + gap)
        if k == room and #units > room then
            UI.Wood(cx, cy, cs, cs)
            UI.Text("+" .. (#units - room + 1), SK.F(19, "B"), cx + cs / 2, cy + cs / 2, UI.GOLD, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            break
        end
        local hov = mx >= cx and my >= cy and mx < cx + cs and my < cy + cs
        UI.Btn(cx, cy, cs, cs, hov and "h" or "n")
        UI.Icon("p_" .. u.t, cx + S(4), cy + S(4), cs - S(8))
        UI.Bar(cx + S(2), cy + cs + S(1), cs - S(4), S(8), (u.hp or 100) / 100, (u.hp or 100) < 35 and "hpbad" or "hp")
        hit(cx, cy, cs, cs, {fn = function(shift)
            if shift then C.sel[u.id] = nil
            elseif input.IsKeyDown(KEY_LCONTROL) then
                C.sel = {}
                for _, o in ipairs(units) do if o.t == u.t then C.sel[o.id] = true end end
            else C.sel = {[u.id] = true} end
        end})
        if hov then
            UI.SetTip({{T("u_" .. u.t), SK.F(18, "B")}, {T("s_multi_tip"), SK.F(15), UI.INK3}})
        end
    end
end

local function drawNodeInfo(n, x, y, w)
    local d = SK.Nodes[n.t]
    local tx = portrait("i_" .. d.res, nil, x, y)
    local right = x + w
    UI.Text(T("nd_" .. n.t), SK.F(26, "t"), tx, y - S(4), UI.PAPER, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP, true)
    UI.Bar(tx, y + S(36), min(S(230), right - tx), S(16), (n.amt or d.amt) / d.amt, "prog")
    UI.Text(T("s_amount", n.amt or d.amt, T("r_" .. d.res)), SK.F(17, "B"), tx, y + S(60), UI.SAND)
    for k, l in ipairs(UI.Wrap(T("d_node"), SK.F(16), right - tx)) do UI.Text(l, SK.F(16), tx, y + S(84) + (k - 1) * S(21), UI.SAND2) end
end

---------------------------------------------------------------- the market: goods for gold

-- one button of the market: what it does, for how much gold
local function dealButton(x, y, w, h, word, wf, amount, ok, tip, fn)
    local mx, my = mouse()
    local hov = mx >= x and my >= y and mx < x + w and my < y + h
    UI.Btn(x, y, w, h, not ok and "d" or (hov and (input.IsMouseDown(MOUSE_LEFT) and "p" or "h") or "n"))
    local f, is = SK.F(15, "B"), S(19)
    local dim = Color(168, 158, 146)
    surface.SetFont(f)
    local ax = x + w - S(9) - is
    UI.Icon("i_gold", ax, y + (h - is) / 2, is, not ok and Color(150, 144, 136) or nil)
    UI.Text(amount, f, ax - S(4), y + h / 2, ok and UI.PAPER or dim, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER, true)
    if wf then UI.Text(word, wf, x + S(9), y + h / 2, ok and UI.SAND or dim, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER, true) end
    hit(x, y, w, h, {fn = fn, disabled = not ok})
    if hov then UI.SetTip(tip) end
end

HUD.MARKET_H = 172
local function drawMarket(x, bottom, w)
    local h = S(HUD.MARKET_H)
    local y = bottom - h
    UI.Leather(x, y, w, h)
    area(x, y, w, h)
    local pad, gap = S(24), S(8)
    UI.Icon("i_trade", x + pad, y + S(17), S(24))
    UI.Text(T("b_market"), SK.F(20, "t"), x + pad + S(32), y + S(29), UI.GOLD, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER, true)
    surface.SetFont(SK.F(20, "t"))
    local tw = surface.GetTextSize(T("b_market"))
    UI.Text(UI.Fit(T("mk_lot", SK.TRADE_LOT, SK.TRADE_LOT * 5), SK.F(15), w - pad * 2 - tw - S(48)), SK.F(15), x + w - pad, y + S(29), UI.SAND, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
    local goods = {}
    for _, r in ipairs(SK.RES) do if SK.PRICES[r] then goods[#goods + 1] = r end end
    local cw = floor((w - pad * 2 - gap * (#goods - 1)) / #goods)
    local off = C.techs and C.techs.coinage and 0.15 or 0
    local lots = shiftDown() and 5 or 1
    local mx, my = mouse()
    -- one size of word for the eight buttons, the largest that fits beside a price of three digits; on a
    -- table too narrow for that, the two words stand once each, at the head of their rows
    surface.SetFont(SK.F(15, "B"))
    local room, wf = cw - S(9) - S(19) - S(4) - surface.GetTextSize(lots > 1 and "+0000" or "+000") - S(13), nil
    for fs = 15, 12, -1 do
        surface.SetFont(SK.F(fs, "B"))
        if max(surface.GetTextSize(T("mk_sell")), (surface.GetTextSize(T("mk_buy")))) <= room then wf = SK.F(fs, "B") break end
    end
    local gx = x + pad
    if not wf then
        local f = SK.F(15, "B")
        surface.SetFont(f)
        local head = max(surface.GetTextSize(T("mk_sell")), (surface.GetTextSize(T("mk_buy")))) + S(12)
        UI.Text(T("mk_sell"), f, gx, y + S(96), UI.SAND, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER, true)
        UI.Text(T("mk_buy"), f, gx, y + S(132), UI.SAND, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER, true)
        gx = gx + head
        cw = floor((w - pad * 2 - head - gap * (#goods - 1)) / #goods)
    end
    for k, r in ipairs(goods) do
        local cx, cy = gx + (k - 1) * (cw + gap), y + S(50)
        local p = C.prices and C.prices[r] or 1
        -- every lot moves the price: the sum is what really changes hands
        local sell, buy, ps, pb = 0, 0, p, p
        for _ = 1, lots do
            sell, ps = sell + SK.DealGold(r, ps, false, off), max(0.35, ps * (1 - SK.TRADE_STEP))
            buy, pb = buy + SK.DealGold(r, pb, true, off), min(3, pb * (1 + SK.TRADE_STEP))
        end
        local n, have, gold = SK.TRADE_LOT * lots, C.res and C.res[r] or 0, C.res and C.res.gold or 0
        UI.Icon("i_" .. r, cx + S(2), cy, S(24))
        local pc = floor(p * 100 + 0.5)
        UI.Text(pc .. "%", SK.F(16, "B"), cx + S(32), cy + S(12), pc > 103 and UI.MINT or (pc < 97 and UI.ROSE or UI.SAND), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        if mx >= cx and mx < cx + cw and my >= cy and my < cy + S(26) then
            UI.SetTip({{T("r_" .. r), SK.F(18, "B")}, {T("mk_price", pc), SK.F(15), UI.INK2}})
        end
        local name = SK.Lower(T("r_" .. r))
        dealButton(cx, cy + S(30), cw, S(32), T("mk_sell"), wf, "+" .. sell, have >= n,
            {{T("mk_sell_d", n, name, sell), SK.F(17, "B")}, {T("mk_keys", SK.TRADE_LOT * 5), SK.F(14), UI.INK3}}, function() I.Deal(r, false, lots) end)
        dealButton(cx, cy + S(66), cw, S(32), T("mk_buy"), wf, "-" .. buy, gold >= buy,
            {{T("mk_buy_d", n, name, buy), SK.F(17, "B")}, {T("mk_keys", SK.TRADE_LOT * 5), SK.F(14), UI.INK3}}, function() I.Deal(r, true, lots) end)
    end
end

local function drawSelection(x, y, w, h)
    local units, blds = I.SelList()
    local inner = S(26)
    local cx, cy, cw, ch = x + inner, y + inner, w - inner * 2, h - inner * 2
    if #units == 1 and #blds == 0 then
        drawUnitInfo(units[1], cx, cy, cw, ch)
    elseif #units > 1 then
        drawMulti(units, cx, cy, cw, ch)
    elseif #blds >= 1 then
        drawBuildingInfo(blds[1], cx, cy, cw, ch)
        if #blds > 1 then
            UI.Text("x" .. #blds, SK.F(21, "B"), x + w - inner, cy, UI.GOLD, TEXT_ALIGN_RIGHT)
        end
    elseif I.nodeInfo and C.nodes and C.nodes[I.nodeInfo.id] then
        drawNodeInfo(I.nodeInfo, cx, cy, cw)
    end
end

---------------------------------------------------------------- small helpers on the field

local function lifeColor(f, frac)
    if watching() then return facCol(f) end
    if f == 0 then return Color(196, 150, 86) end
    if f == C.myF then return frac < 0.35 and Color(226, 92, 50) or Color(118, 206, 84) end
    return SK.Allied(f) and Color(110, 170, 230) or Color(222, 64, 50)
end

local function lifeBar(sx, sy, bw, bh, frac, col)
    surface.SetDrawColor(10, 7, 4, 225)
    surface.DrawRect(sx - bw / 2 - 1, sy - 1, bw + 2, bh + 2)
    surface.SetDrawColor(col.r * 0.26, col.g * 0.26, col.b * 0.26, 235)
    surface.DrawRect(sx - bw / 2, sy, bw, bh)
    surface.SetDrawColor(col.r, col.g, col.b)
    surface.DrawRect(sx - bw / 2, sy, max(1, bw * frac), bh)
    surface.SetDrawColor(255, 255, 255, 60)
    surface.DrawRect(sx - bw / 2, sy, max(1, bw * frac), max(1, floor(bh * 0.35)))
end

local HEADZ = {peasant = 54, spearman = 64, swordsman = 56, archer = 56, knight = 84, ram = 92, catapult = 104, cannon = 74, doctor = 62, musketeer = 64, king = 70, wolf = 40, bear = 62, deer = 82, transport = 150, warship = 160, trojan = 190, cart = 74}
local BARW = {trojan = 54, cart = 42, knight = 38, ram = 54, catapult = 54, cannon = 54, bear = 42, wolf = 24, deer = 24, transport = 64, warship = 70}

local function drawFieldBars()
    local hov = I.hover
    local G = C.G
    local CS = SK.CELL
    local sw, sh = ScrW(), ScrH()
    for _, u in pairs(C.units or {}) do
        if u.t == "king" then
            -- over every king: what he is calling right now
            local sx, sy, ok = Cam.ToScreen(W.UnitPos(u) + Vector(0, 0, HEADZ.king))
            if ok and sx > -50 and sy > -50 and sx < sw + 50 and sy < sh + 50 then
                local r, cmd = S(28), u.cmd or "guard"
                UI.Icon("seal", sx - r / 2, sy - r - S(5), r, facCol(u.f))
                UI.Icon(cmd == "war" and "i_attack" or "i_shield", sx - r * 0.31, sy - r * 0.81 - S(5), r * 0.62)
            end
        end
        local ci = G.head and G:Idx(floor(u.x), floor(u.y))
        local indoors = ci and G.head[ci]
        -- with the king picked, everybody who hears him shows it
        local led = SK.LedBy(u)
        local heard = led and u.f == C.myF and C.sel[SK.KingOf(u.f).id]
        if (u.hp or 100) < 100 or C.sel[u.id] or hov == u or indoors or heard then
            local sx, sy, ok = Cam.ToScreen(W.UnitPos(u) + Vector(0, 0, HEADZ[u.t] or 56))
            if ok and sx > -50 and sy > -50 and sx < sw + 50 and sy < sh + 50 then
                if indoors then
                    -- under a roof of the map: their badge shows through it
                    local r = S(30)
                    UI.Icon("seal", sx - r / 2, sy - r - S(2), r, facCol(u.f, C.sel[u.id] and 255 or 215))
                    UI.Icon("p_" .. u.t, sx - r * 0.36, sy - r * 0.86 - S(2), r * 0.72)
                end
                if (u.hp or 100) < 100 or C.sel[u.id] or hov == u or heard then
                    local frac = (u.hp or 100) / 100
                    lifeBar(sx, sy, S(BARW[u.t] or 30), S(5), frac, lifeColor(u.f, frac))
                    -- a soldier who hears his king carries the sign of the command beside the bar
                    if led then
                        local r = S(15)
                        UI.Icon(led == "war" and "i_attack" or "i_shield", sx - S(BARW[u.t] or 30) / 2 - r - S(2), sy + S(5) / 2 - r / 2, r)
                    end
                end
            end
        end
    end
    for _, b in pairs(C.blds or {}) do
        local show = not b.def.hall and not SK.World.Waiting(b) and (C.sel[b.id] or hov == b or b.hp < b.maxhp * 0.98 or not b.done) and not SK.Hidden(b)
        -- a long road under way would be a forest of little bars: only the pieces somebody is working on
        if b.def.line and not b.done and b.prog <= 0 and not C.sel[b.id] and hov ~= b then show = false end
        if show and not ((b.def.wall or b.def.line) and b.done and not C.sel[b.id] and hov ~= b and b.hp >= b.maxhp * 0.5) then
            local cx, cy = b.x + b.w / 2, b.y + b.h / 2
            local sx, sy, ok = Cam.ToScreen(Vector(G.ox + cx * CS, G.oy + cy * CS, G:Height(cx, cy) + (b.def.tall or 100) + 16))
            if ok and sx > -80 and sy > -50 and sx < sw + 80 and sy < sh + 50 then
                local bw = S(b.def.line and 24 or b.def.wall and 32 or (b.t == "keep" and 96 or 66))
                local frac = b.hp / max(1, b.maxhp)
                lifeBar(sx, sy, bw, S(6), frac, lifeColor(b.f, frac))
                if not b.done then lifeBar(sx, sy + S(9), bw, S(4), b.prog, UI.GOLD) end
            end
        end
    end
end

-- over a village: whose it is, and while somebody stands in it, how much of it is won
local function drawVillages()
    local G = C.G
    if not G then return end
    local CS = SK.CELL
    local eye = (Cam.view and Cam.view[1]) or EyePos()
    for _, v in ipairs(C.villages or {}) do
        local wp = Vector(G.ox + v.x * CS, G.oy + v.y * CS, G:Height(math.Clamp(v.x, 0, G.W - 1), math.Clamp(v.y, 0, G.H - 1)) + 214)
        local sx, sy, ok
        if C.mode == "walk" then
            local sc = wp:ToScreen()
            sx, sy, ok = sc.x, sc.y, sc.visible
        else sx, sy, ok = Cam.ToScreen(wp) end
        local a = v.prog > 0 and 1 or math.Clamp((4200 - eye:Distance(wp)) / 1400, 0, 1)
        if ok and a > 0.02 and sx > -100 and sx < ScrW() + 100 and sy > S(40) and sy < ScrH() - S(190) then
            local F, taking = C.factions[v.f], v.prog > 0 and C.factions[v.by]
            local f, f2 = SK.F(18, "B"), SK.F(14, "B")
            local name = v.f == 0 and T("vl_free") or (F and (F.realm or F.name) or "?")
            local sub = taking and T("vl_taking", taking.realm or taking.name) or T(v.f == 0 and "vl_free_sub" or "b_hall")
            surface.SetFont(f)
            local tw = surface.GetTextSize(name)
            surface.SetFont(f2)
            tw = max(tw, (surface.GetTextSize(sub)))
            local w, h = min(S(320), tw + S(66)), S(taking and 58 or 46)
            a = a * math.Clamp((sy - h - S(64)) / S(26), 0, 1)
            local x, y = floor(sx - w / 2), floor(sy - h)
            surface.SetAlphaMultiplier(a)
            UI.Plate(x, y, w, h)
            UI.Icon("seal", x + S(9), y + S(6), S(34), facCol(v.f))
            UI.Icon("i_village", x + S(15), y + S(12), S(22))
            UI.Text(UI.Fit(name, f, w - S(62)), f, x + S(50), y + S(14), v.f == 0 and UI.PAPER or relColor(v.f), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER, true)
            UI.Text(UI.Fit(sub, f2, w - S(62)), f2, x + S(50), y + S(32), UI.SAND, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER, true)
            if taking then lifeBar(sx, y + S(45), w - S(24), S(7), v.prog / 100, facCol(v.by)) end
            surface.SetAlphaMultiplier(1)
        end
    end
end

---------------------------------------------------------------- realm banners over each keep

HUD.avatars = HUD.avatars or {}
local function avatarFor(sid)
    if not sid or sid == "" then return nil end
    local av = HUD.avatars[sid]
    if not IsValid(av) then
        av = vgui.Create("AvatarImage")
        av:SetPaintedManually(true)
        av:SetSize(64, 64)
        av:SetSteamID(sid, 64)
        HUD.avatars[sid] = av
    end
    return av
end

local function drawRealms()
    local G = C.G
    if not G or not C.factions then return end
    local CS = SK.CELL
    local eye = (Cam.view and Cam.view[1]) or LocalPlayer():EyePos()
    for _, b in pairs(C.blds or {}) do
        local F = b.t == "keep" and b.done and C.factions[b.f]
        if F and not SK.Hidden(b) then
            local cx, cy = b.x + b.w / 2, b.y + b.h / 2
            local wp = Vector(G.ox + cx * CS, G.oy + cy * CS, G:Height(cx, cy) + 365)
            local sx, sy, ok
            if C.mode == "walk" then
                local sc = wp:ToScreen()
                sx, sy, ok = sc.x, sc.y, sc.visible
            else
                sx, sy, ok = Cam.ToScreen(wp)
            end
            -- fade in as the camera comes closer, out when the card would cover the HUD bars
            local d = eye:Distance(wp)
            local a = math.Clamp((5200 - d) / 1600, 0, 1)
            if C.sel[b.id] or I.hover == b then a = 1 end
            if ok and a > 0.02 and sx > -200 and sx < ScrW() + 200 and sy > S(40) and sy < ScrH() - S(200) then
                local col = facCol(b.f)
                local mine = b.f == C.myF
                local ai = F.kind == "ai"
                local king = ai and T("kb_lord", F.king or "?") or (F.king or F.name or "?")
                local sub, relCol
                if watching() then
                    sub, relCol = ai and T("kb_ai", T("ai_" .. (F.ai or "normal"))) or T("l_human"), UI.SAND
                else
                    sub = mine and T("kb_you") or (SK.Allied(b.f) and T("kb_ally") or T("kb_enemy"))
                    relCol = mine and UI.GOLD or (SK.Allied(b.f) and UI.SKY or UI.ROSE)
                    if ai then sub = sub .. "  ·  " .. T("ai_" .. (F.ai or "normal")) end
                end
                if (F.team or 0) > 0 then sub = sub .. "  ·  " .. T("kb_team", F.team) end
                local fT, fK, fS = SK.F(23, "t"), SK.F(16, "B"), SK.F(15, "B")
                local name = F.realm or F.name or "?"
                surface.SetFont(fT)
                local tw = surface.GetTextSize(name)
                surface.SetFont(fK)
                tw = max(tw, (surface.GetTextSize(king)))
                surface.SetFont(fS)
                tw = max(tw, (surface.GetTextSize(sub)))
                local pic, pad = S(58), S(14)
                local w = min(S(400), pic + pad * 3 + tw)
                local h = pic + pad * 2
                -- it is gone before it slips behind the strip at the top of the screen
                a = a * math.Clamp((sy - h - S(64)) / S(26), 0, 1)
                local x, y = floor(sx - w / 2), floor(sy - h)
                surface.SetAlphaMultiplier(a)
                -- the pole it hangs on, down to the roofs of the keep
                surface.SetDrawColor(20, 13, 8, 230)
                surface.DrawRect(sx - S(2), y + h - S(3), S(4), S(26))
                surface.SetDrawColor(150, 104, 62, 255)
                surface.DrawRect(sx - S(1), y + h - S(3), max(1, S(1)), S(25))
                UI.Plate(x, y, w, h)
                local px, py = x + pad, y + pad
                surface.SetDrawColor(col.r, col.g, col.b, 255)
                surface.DrawRect(px - S(3), py - S(3), pic + S(6), pic + S(6))
                surface.SetDrawColor(14, 9, 6, 255)
                surface.DrawRect(px - 1, py - 1, pic + 2, pic + 2)
                local av = not ai and avatarFor(F.sid)
                if av then
                    av:SetSize(pic, pic)
                    av:SetAlpha(255 * a)
                    av:PaintAt(px, py)
                else
                    -- a computer lord: the arms of the house
                    surface.SetDrawColor(col.r * 0.5, col.g * 0.5, col.b * 0.5, 255)
                    surface.DrawRect(px, py, pic, pic)
                    UI.Icon("seal", px + S(2), py + S(2), pic - S(4), col)
                end
                local tx = px + pic + pad
                local avail = x + w - pad - tx
                UI.Text(UI.Fit(name, fT, avail), fT, tx, py - S(5), UI.PAPER, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP, true)
                UI.Text(UI.Fit(king, fK, avail), fK, tx, py + S(20), UI.SAND, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP, true)
                UI.Text(UI.Fit(sub, fS, avail), fS, tx, py + S(40), relCol, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP, true)
                surface.SetAlphaMultiplier(1)
            end
        end
    end
end

local function drawDragBox()
    local d = I.drag
    if not d then return end
    local mx, my = mouse()
    if abs(mx - d[1]) + abs(my - d[2]) <= 8 then return end
    local x, y = min(mx, d[1]), min(my, d[2])
    local w, h = abs(mx - d[1]), abs(my - d[2])
    surface.SetDrawColor(240, 220, 160, 30)
    surface.DrawRect(x, y, w, h)
    surface.SetDrawColor(240, 220, 160, 220)
    surface.DrawOutlinedRect(x, y, w, h, max(1, S(1.5)))
end

local function drawCursorHint()
    local mx, my = mouse()
    local text, sub
    if C.placing then
        local t = C.placing.t
        local d = SK.Buildings[t]
        if d.wall or d.line then
            local n = C.placing.wallFrom and (C.placing.wallCount or 1) or 1
            local kind = d.wall and "p_wall_" or "p_" .. t .. "_"
            local cost = {}
            for r, v in pairs(d.cost) do cost[r] = v * n end
            text = T("b_" .. t) .. (C.placing.wallFrom and (" x" .. n) or "")
            sub = T(kind .. (C.placing.wallFrom and "end" or "start"))
            local tip = {{text, SK.F(18, "B")}, {"", SK.F(15), icons = UI.CostIcons(cost, C.res)}, {sub, SK.F(15), UI.INK2}}
            if C.placing.why then tip[#tip + 1] = {T("pl_" .. C.placing.why), SK.F(16, "B"), UI.RED} end
            if C.placing.wallFrom and C.placing.wallLinks then tip[#tip + 1] = {T("p_wall_link"), SK.F(14, "B"), UI.GREEN} end
            UI.SetTip(tip)
        else
            local why = C.placing.why
            local tip = {{T("b_" .. t), SK.F(18, "B")}, {"", SK.F(15), icons = UI.CostIcons(d.cost, C.res)},
                why and {T("pl_" .. why), SK.F(17, "B"), UI.RED} or {T("pl_ok"), SK.F(17, "B"), UI.GREEN}}
            if d.farm and not d.fish then
                local pc = floor(SK.MILL_BONUS * 100 + 0.5)
                tip[#tip + 1] = C.placing.mill and {T("farm_mill", pc), SK.F(15, "B"), UI.GREEN} or {T("farm_nomill", pc), SK.F(15), UI.INK2}
            end
            tip[#tip + 1] = {T("p_place"), SK.F(14), UI.INK2}
            UI.SetTip(tip)
        end
        return
    end
    if I.cmd == "amove" then
        UI.SetTip({{T("c_amove"), SK.F(17, "B"), UI.RED}, {T("p_amove"), SK.F(14), UI.INK2}})
        return
    end
    if I.cmd == "rally" then
        UI.SetTip({{T("c_rally"), SK.F(17, "B")}, {T("p_rally"), SK.F(14), UI.INK2}})
        return
    end
    -- name of what is under the mouse, with whose it is
    local e, k = I.hover, I.hoverKind
    if e and not input.IsMouseDown(MOUSE_LEFT) then
        if k == "u" then
            local F, d = C.factions[e.f], SK.Units[e.t]
            if d and d.beast then
                UI.SetTip({{T("u_" .. e.t), SK.F(16, "B")}, {T(d.tame and "s_tame" or "s_wild"), SK.F(15, "B"), d.tame and UI.INK2 or UI.RED}, {T("s_meat", d.meat), SK.F(14), UI.INK2}})
                return
            end
            -- our transport with people picked: what the right button does, and how much room is left
            local cargo = d and d.cargo and e.f == C.myF and I.CargoRoom(e)
            if cargo and I.hoverFerry then
                local full = (e.carry or 0) >= cargo
                UI.SetTip({{T("u_" .. e.t), SK.F(16, "B")}, {T(d.horse and "s_inside" or "s_aboard", e.carry or 0, cargo), SK.F(15, "B"), full and UI.RED or UI.INK2},
                    {T(full and "p_board_full" or (d.horse and "p_inside" or "p_board")), SK.F(14), UI.INK2}})
                return
            end
            UI.SetTip({{T("u_" .. e.t), SK.F(16, "B")}, {F and (F.realm or F.name) or "", SK.F(15, "B"), relColor(e.f)}})
        elseif k == "b" then
            local F = C.factions[e.f]
            if e.def.hall then
                UI.SetTip({{T("b_hall"), SK.F(16, "B")}, {e.f == 0 and T("vl_free") or T("vl_held", F and (F.realm or F.name) or "?"), SK.F(15, "B"), UI.INK2},
                    not SK.Allied(e.f) and {T("vl_click"), SK.F(14), UI.INK2} or nil})
                return
            end
            -- a stone wall of ours with archers picked, somebody's market with a cart picked: what the click does there
            local use = I.hoverUse
            UI.SetTip({{T("b_" .. e.t), SK.F(16, "B")}, {F and (F.realm or F.name) or "", SK.F(15, "B"), relColor(e.f)},
                use and {T("p_" .. use), SK.F(14), UI.INK2} or nil})
        elseif k == "n" then
            local d = SK.Nodes[e.t]
            local grown = SK.Growth(e)
            if grown then
                UI.SetTip({{T(e.t == "tree" and "nd_sapling" or "nd_seam"), SK.F(16, "B")}, {T("s_growing", floor(grown * 100)), SK.F(14), UI.INK2}})
                return
            end
            UI.SetTip({{T("nd_" .. e.t), SK.F(16, "B")}, {T("s_amount", e.amt or d.amt, T("r_" .. d.res)), SK.F(14), UI.INK2}})
        elseif k == "c" then
            UI.SetTip({{T("nd_chest"), SK.F(16, "B")}, {T("p_chest"), SK.F(14), UI.INK2}})
        end
    end
end

-- cursor shape follows what a right click would do
local function updateCursor()
    if not IsValid(I.catcher) or I.look then return end
    local want = "arrow"
    if C.placing then want = "crosshair"
    elseif I.cmd then want = "crosshair"
    elseif I.hover then
        local e, k = I.hover, I.hoverKind
        if (k == "u" or k == "b") and not SK.Allied(e.f) and #I.OwnSelectedUnits() > 0 then want = "crosshair"
        elseif k == "u" or k == "b" or k == "n" or k == "c" then want = "hand" end
    end
    if I.catcher.skCursor ~= want then
        I.catcher:SetCursor(want)
        I.catcher.skCursor = want
    end
end

---------------------------------------------------------------- notices

local TOAST = {alert = {"i_attack", Color(176, 50, 36)}, bad = {"i_lock", Color(150, 84, 40)}, done = {"i_check", Color(74, 122, 58)},
    info = {"i_flag", Color(64, 96, 136)}}
local function drawToasts()
    local now = CurTime()
    local y = HUD.toastY or S(70)
    local x = ScrW() - S(16)
    local keep = {}
    for _, t in ipairs(C.toasts) do
        local age = now - t.t
        local life = t.kind == "alert" and 7 or 5
        if age < life then
            keep[#keep + 1] = t
            local a = math.Clamp(min(age * 6, (life - age) * 2), 0, 1)
            local e = 1 - (1 - a) ^ 3
            local font = SK.F(17, "B")
            local k = TOAST[t.kind] or TOAST.info
            local lines = UI.Wrap(t.text, font, S(380))
            surface.SetFont(font)
            local tw = 0
            for _, l in ipairs(lines) do tw = max(tw, (surface.GetTextSize(l))) end
            local lh = S(23)
            local w, h = tw + S(74), max(S(44), #lines * lh + S(22))
            local bx = floor(x - w + (1 - e) * S(60))
            surface.SetAlphaMultiplier(a)
            UI.Plate(bx, y, w, h)
            UI.Icon("seal", bx + S(9), y + (h - S(34)) / 2, S(34), k[2])
            UI.Icon(k[1], bx + S(16), y + (h - S(20)) / 2, S(20))
            for j, l in ipairs(lines) do
                UI.Text(l, font, bx + S(54), y + h / 2 + (j - (#lines + 1) / 2) * lh, UI.PAPER, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER, true)
            end
            surface.SetAlphaMultiplier(1)
            if t.at then
                local mx, my = mouse()
                if mx >= bx and my >= y and mx < bx + w and my < y + h then UI.SetTip({{T("hud_goto"), SK.F(16)}}) end
                hit(bx, y, w, h, {fn = function() Cam.LookAtCell(t.at.x, t.at.y) end})
            end
            y = y + (h + S(5)) * e
        end
    end
    C.toasts = keep
end

local function banner(title, sub, col, alpha)
    local f = SK.F(40, "t")
    surface.SetFont(f)
    local w = max(S(520), surface.GetTextSize(title) + S(160))
    local sf = SK.F(18)
    surface.SetFont(sf)
    local pw = sub and surface.GetTextSize(sub) + S(60) or 0
    local cx, y = ScrW() / 2, floor(ScrH() * 0.2)
    -- a long ledger of realms on the left: beside it, not over it
    local L, half = HUD.ledger, max(w, pw) / 2
    if L and L.at == FrameNumber() and L.b > y and L.r > cx - half then cx = min(L.r + S(12) + half, ScrW() - half) end
    local x = cx - w / 2
    if alpha then surface.SetAlphaMultiplier(alpha) end
    if sub then
        UI.Plate(cx - pw / 2, y + S(58), pw, S(52))
        UI.Text(sub, sf, cx, y + S(90), UI.SAND, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end
    UI.Ribbon(x, y, w, S(72), col)
    UI.Text(title, f, cx, y + S(35), UI.PAPER, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, true)
    surface.SetAlphaMultiplier(1)
end

---------------------------------------------------------------- loading screen

local STEPS = {"st_finding", "st_survey", "st_building"}
local TIPS = 11
local tipN = math.random(1, TIPS)
local function drawLoading()
    local sw, sh = ScrW(), ScrH()
    UI.Cover("stockade/table.jpg", 0, 0, sw, sh, 1536, 1024)
    surface.SetDrawColor(8, 5, 3, 90)
    surface.DrawRect(0, 0, sw, sh)
    local w, h = S(760), S(400)
    local x, y = floor(sw / 2 - w / 2), floor(sh / 2 - h / 2)
    UI.Sheet(x, y, w, h)
    UI.Text("Stockade", SK.F(62, "t"), sw / 2, y + S(34), UI.INK, TEXT_ALIGN_CENTER)
    UI.Rule(x + S(120), y + S(116), w - S(240))
    local st = C.lobby and C.lobby.status
    local at = #STEPS
    for k, n in ipairs(STEPS) do if n == st then at = k end end
    -- the three steps of drawing the field, the current one with the sand running
    for k, n in ipairs(STEPS) do
        local yy = y + S(140) + (k - 1) * S(42)
        if k == at then UI.Hourglass(sw / 2 - S(175), yy + S(12), S(34))
        elseif k < at then UI.Icon("i_check", sw / 2 - S(190), yy - S(3), S(30)) end
        UI.Text(T(n), SK.F(21, k == at and "B" or "b"), sw / 2 - S(146), yy + S(12), k > at and UI.INK3 or UI.INK, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    end
    UI.Rule(x + S(120), y + S(278), w - S(240))
    for k, l in ipairs(UI.Wrap(T("tip_" .. tipN), SK.F(18), w - S(150))) do
        UI.Text(l, SK.F(18), sw / 2, y + S(292) + (k - 1) * S(25), UI.INK2, TEXT_ALIGN_CENTER)
    end
end
hook.Add("StockadeLobby", "Stockade_Tips", function(L, old) if old and old.phase ~= L.phase then tipN = math.random(1, TIPS) end end)

---------------------------------------------------------------- watching a match

local function flyTo(i)
    local F = C.factions[i]
    if not F then return end
    Cam.director = false
    SK.Watch(nil)
    for _, b in pairs(C.blds or {}) do
        if b.f == i and b.t == "keep" then Cam.LookAtCell(b.x + b.w / 2, b.y + b.h / 2) return end
    end
    Cam.LookAtCell(F.sx, F.sy)
end
HUD.FlyTo = flyTo

local function drawSpectator()
    local sw, sh = ScrW(), ScrH()
    local mx, my = mouse()
    local N = #C.factions
    -- the ledger of the realms
    local wide = sw > S(1500)
    local cols = wide and {{"pop", "i_pop", 78}, {"army", "i_attack", 54}, {"wood", "i_wood", 64}, {"stone", "i_stone", 64}, {"iron", "i_iron", 64}, {"food", "i_food", 64}, {"gold", "i_gold", 64}}
        or {{"pop", "i_pop", 84}, {"army", "i_attack", 62}}
    local nameW = S(212)
    local w = nameW + S(36)
    for _, c in ipairs(cols) do w = w + S(c[3]) end
    -- sixteen realms still end above the map in the corner
    local rowH = math.Clamp(floor((HUD.Layout().mmY - S(90)) / max(1, N)), S(24), S(40))
    local sl = min(S(30), rowH - S(4))
    local h = S(42) + N * rowH + S(20)
    local x, y = S(14), S(8)
    UI.Leather(x, y, w, h)
    area(x, y, w, h)
    HUD.ledger = {at = FrameNumber(), r = x + w, b = y + h}
    UI.Text(T("sp_realms"), SK.F(21, "t"), x + S(24), y + S(14), UI.GOLD)
    local cx = x + nameW + S(18)
    for _, c in ipairs(cols) do
        UI.Icon(c[2], cx + S(c[3]) / 2 - S(11), y + S(15), S(22))
        cx = cx + S(c[3])
    end
    for i, F in ipairs(C.factions) do
        local yy = y + S(42) + (i - 1) * rowH
        local hov = mx >= x + S(12) and mx < x + w - S(12) and my >= yy and my < yy + rowH
        local player_
        for _, q in ipairs(player.GetHumans()) do if F.sid ~= "" and q:SteamID64() == F.sid then player_ = q end end
        if hov then
            surface.SetDrawColor(232, 190, 90, 34)
            surface.DrawRect(x + S(16), yy, w - S(32), rowH)
            UI.SetTip({{F.realm or F.name, SK.F(18, "B")}, {F.kind == "ai" and T("l_ai", T("ai_" .. (F.ai or "normal"))) or F.name, SK.F(16), UI.INK2},
                {T(player_ and "sp_row_tip2" or "sp_row_tip"), SK.F(15), UI.INK3}}, {x + w + S(8), max(S(70), yy)})
        end
        local dead = F.alive == false
        UI.Icon("seal", x + S(20), yy + (rowH - sl) / 2, sl, facCol(i, dead and 110 or 255))
        if dead then UI.Icon("i_skull", x + S(20) + sl * 0.17, yy + rowH / 2 - sl * 0.33, sl * 0.66) end
        UI.Text(UI.Fit(F.realm or F.name or "?", SK.F(18, "B"), nameW - S(46)), SK.F(18, "B"), x + S(58), yy + rowH / 2, dead and UI.SAND2 or UI.PAPER, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        local R = C.realms and C.realms[i]
        cx = x + nameW + S(18)
        for _, c in ipairs(cols) do
            local v = R and (c[1] == "pop" and (R.pop .. "/" .. R.cap) or tostring(R[c[1]] or 0)) or "-"
            UI.Text(v, SK.F(17, "B"), cx + S(c[3]) / 2, yy + rowH / 2, dead and UI.SAND2 or UI.SAND, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            cx = cx + S(c[3])
        end
        hit(x + S(12), yy, w - S(24), rowH, {fn = function() flyTo(i) end, rfn = function() if player_ then SK.Watch(player_) end end})
    end
    -- the clock at the top, kept clear of the ledger
    local cw = S(132)
    local ccx = max(floor(sw / 2 - cw / 2), x + w + S(10))
    UI.Leather(ccx, S(8), cw, S(54))
    local dayIcon, dayTip = dayCell()
    if stripCell(ccx + S(4), S(8), cw - S(8), S(54), dayIcon, clock(SK.Now()), nil, true) and dayTip then UI.SetTip(dayTip) end
    local yy = S(66) + pointsBar(S(66))
    peaceRibbon(yy)
    dayRibbon(yy + (atPeace() and S(38) or 0))
    HUD.leftY = y + h + S(8)
    -- how the camera behaves
    local modes = {{"free", "i_eye", T("sp_free"), T("sp_free_d"), "F"}, {"action", "i_attack", T("sp_action"), T("sp_action_d"), "G"}}
    local humans = {}
    for _, p in ipairs(player.GetHumans()) do
        for i, F in ipairs(C.factions) do
            if F.sid ~= "" and F.sid == p:SteamID64() and F.alive ~= false and p ~= LocalPlayer() then humans[#humans + 1] = p end
        end
    end
    if #humans > 0 then modes[#modes + 1] = {"follow", "i_follow", T("sp_follow"), T("sp_follow_d"), "H"} end
    local cur = Cam.follow and "follow" or (Cam.director and "action" or "free")
    local bw, bh = S(206), S(46)
    local tw = #modes * (bw + S(8)) - S(8) + S(40)
    local bx, by = floor(sw / 2 - tw / 2), sh - bh - S(40) - S(12)
    UI.Leather(bx, by, tw, bh + S(40))
    area(bx, by, tw, bh + S(40))
    I.cardKeys = {}
    for k, m in ipairs(modes) do
        local xx, yy = bx + S(20) + (k - 1) * (bw + S(8)), by + S(20)
        local hov = mx >= xx and my >= yy and mx < xx + bw and my < yy + bh
        UI.Btn(xx, yy, bw, bh, (cur == m[1] or hov) and "h" or "n")
        local label = m[3]
        if m[1] == "follow" and IsValid(Cam.follow) then label = SK.Nick(Cam.follow) end
        UI.Icon(m[2], xx + S(12), yy + S(10), S(26))
        UI.Text(UI.Fit(label, SK.F(17, "B"), bw - S(54)), SK.F(17, "B"), xx + S(46), yy + bh / 2, UI.PAPER, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER, true)
        local fn = function()
            if m[1] == "free" then
                Cam.director = false
                SK.Watch(nil)
            elseif m[1] == "action" then
                SK.Watch(nil)
                Cam.director = true
            else
                -- the next commander in line
                local at = 0
                for j, e in ipairs(humans) do if e == Cam.follow then at = j end end
                SK.Watch(humans[at % #humans + 1])
            end
        end
        hit(xx, yy, bw, bh, {fn = fn})
        I.cardKeys[m[5]] = fn
        if hov then UI.SetTip({{m[3], SK.F(18, "B")}, {m[4], SK.F(16), UI.INK2}, {T("s_hotkey", m[5]), SK.F(14), UI.INK3}}) end
    end
    local label, lf = C.myF and T("hud_fallen") or T("hud_spectating"), SK.F(17, "B")
    surface.SetFont(lf)
    local lw = surface.GetTextSize(label) + S(80)
    UI.Ribbon(sw / 2 - lw / 2, by - S(26), lw, S(34), Color(92, 78, 62))
    UI.Text(label, lf, sw / 2, by - S(9), UI.PAPER, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, true)
end

HUD.DrawRealms = function() drawVillages() drawRealms() end

---------------------------------------------------------------- paint

function HUD.Layout()
    local L = {}
    local sw, sh = ScrW(), ScrH()
    L.mmSide = S(236)
    L.pad = S(12)
    L.mmX = L.pad + S(12)
    L.mmY = sh - L.mmSide - L.pad - S(12)
    L.bs = S(62)
    L.gap = S(6)
    L.rim = S(24)                        -- leather rim and stitches around the buttons
    L.cardW = L.bs * 5 + L.gap * 4 + L.rim * 2
    L.cardX = sw - L.cardW - L.pad
    L.selX = L.mmX + L.mmSide + S(12) + S(10)
    L.selH = S(186)
    L.selW = min(S(620), L.cardX - S(10) - L.selX)
    L.selY = sh - L.selH - L.pad
    if L.selW < S(380) then L.selW = max(S(300), L.cardX - S(6) - L.selX) end
    return L
end

-- idle peasants, the keep, the last alarm: a short row standing on the map's frame
local function roundButtons(Ly)
    if watching() then return end
    local idle = 0
    for _, u in pairs(C.units) do if u.f == C.myF and u.t == "peasant" and u.idle then idle = idle + 1 end end
    local alarm = C.alerts[1] and CurTime() - C.alerts[1].t < 30
    local list = {
        {"i_idle", T("hud_idle", idle), ".", function() I.NextIdle() end, idle > 0 and "n" or "d", idle > 0 and tostring(idle)},
        {"i_home", T("hud_keep"), "Home", function() I.GoKeep() end, "n"},
        {"i_attack", T("hud_alert"), T("k_space"), function() local a = C.alerts[1] if a then Cam.LookAtCell(a.x, a.y) end end, alarm and "n" or "d"},
        {"i_gift", T("tb_title"), nil, function() SK.Arms.Tribute() end, "n", tip = T("tb_tip")},
    }
    local s = S(44)
    local top = (HUD.mmF and HUD.mmF.y or Ly.mmY) - S(12) - s - S(6)
    local mx, my = mouse()
    for k, b in ipairs(list) do
        local x = Ly.mmX - S(12) + (k - 1) * (s + S(6))
        local hov = mx >= x and my >= top and mx < x + s and my < top + s
        UI.Btn(x, top, s, s, hov and "h" or b[5])
        UI.Icon(b[1], x + S(8), top + S(8), s - S(16), b[5] == "d" and not hov and Color(150, 144, 136) or nil)
        if b[6] then
            local f = SK.F(15, "B")
            surface.SetFont(f)
            local w = max(S(20), surface.GetTextSize(b[6]) + S(8))
            draw.RoundedBox(S(9), x + s - w + S(4), top - S(5), w, S(19), Color(168, 44, 30))
            UI.Text(b[6], f, x + s - w / 2 + S(4), top + S(4), UI.PAPER, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end
        hit(x, top, s, s, {fn = b[4]})
        if hov then UI.SetTip({{b[2], SK.F(17, "B")}, b.tip and {b.tip, SK.F(15), UI.INK2} or {T("s_hotkey", b[3]), SK.F(15), UI.INK3}}) end
    end
end

function HUD.Paint()
    hits, areas = {}, {}
    HUD.mm = nil
    local L = C.lobby
    if not L then return end
    if SK.Editor and SK.Editor.open and not C.G then
        HUD.hits, HUD.areas = hits, areas
        return
    end
    if L.phase == "loading" or (L.phase == "match" and not C.G) then
        drawLoading()
        HUD.hits, HUD.areas = hits, areas
        return
    end
    if L.phase ~= "match" or not C.G then
        HUD.hits, HUD.areas = hits, areas
        return
    end
    HUD.toastY = nil
    if C.mode == "walk" or not Cam.Active() then
        if SK.Walk and SK.Walk.Active() then
            drawGains()
            SK.Walk.Paint()
        end
        drawToasts()
        HUD.hits, HUD.areas = hits, areas
        UI.DrawTip()
        return
    end
    if HUD.hidden then
        HUD.hits, HUD.areas = hits, areas
        return
    end
    drawVillages()
    drawRealms()
    drawFieldBars()
    drawGains()
    drawDragBox()
    local Ly = HUD.Layout()
    drawTopBar()
    if watching() then drawSpectator() end
    drawMinimap(Ly.mmX, Ly.mmY, Ly.mmSide)
    roundButtons(Ly)
    -- selection and orders only appear when there is something selected and something to do
    local hasSel = next(C.sel) ~= nil or (I.nodeInfo and C.nodes and C.nodes[I.nodeInfo.id]) and true or false
    if hasSel then
        local selW = watching() and min(Ly.selW, S(560)) or Ly.selW
        local selX = watching() and ScrW() - selW - Ly.pad or Ly.selX
        UI.Leather(selX, Ly.selY, selW, Ly.selH)
        area(selX, Ly.selY, selW, Ly.selH)
        drawSelection(selX, Ly.selY, selW, Ly.selH)
        local mk = not watching() and I.OwnSelectedUnits()[1] == nil and I.OwnSelectedBuildings()[1]
        if mk and mk.def.market and mk.done then drawMarket(selX, Ly.selY - S(6), selW) end
    end
    if not watching() then
        local card = buildCard()
        local used = cardRows(card, 5, 3)
        if #used > 0 then
            -- the card grows upward from the bottom edge with the rows it needs; the grid sits in its middle
            local ch = Ly.bs * #used + Ly.gap * (#used - 1) + Ly.rim * 2
            local cy = ScrH() - ch - Ly.pad
            UI.Leather(Ly.cardX, cy, Ly.cardW, ch)
            area(Ly.cardX, cy, Ly.cardW, ch)
            drawCard(card, used, Ly.cardX + Ly.rim, cy + Ly.rim, 5, Ly.bs, Ly.gap)
            if I.page then
                local lt, lf = T(I.page == "eco" and "c_eco" or "c_mil"), SK.F(17, "B")
                surface.SetFont(lf)
                local lw = surface.GetTextSize(lt) + S(70)
                UI.Ribbon(Ly.cardX + Ly.cardW / 2 - lw / 2, cy - S(22), lw, S(34), facCol(C.myF))
                UI.Text(lt, lf, Ly.cardX + Ly.cardW / 2, cy - S(5), UI.PAPER, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, true)
            end
        else
            I.cardKeys = {}
        end
    end
    drawToasts()
    -- states
    if C.paused then banner(T("hud_paused"), T("hud_paused_sub"), Color(84, 104, 132)) end
    if C.myF and not C.alive then
        -- the fall is told once, then the rest of the war can be watched in peace
        HUD.fellAt = HUD.fellAt or CurTime()
        local a = math.Clamp(8 - (CurTime() - HUD.fellAt), 0, 1)
        if a > 0 then banner(T("hud_defeated"), T("hud_defeated_sub"), Color(156, 40, 30), a) end
    else
        HUD.fellAt = nil
    end
    -- what the mouse is over and the tooltip on top of everything
    local mx, my = mouse()
    if not UI.tip and not HUD.Over(mx, my) and not UI.AnyOpen() then drawCursorHint() end
    updateCursor()
    HUD.hits, HUD.areas = hits, areas
    UI.DrawTip()
end

HUD.DrawToasts = drawToasts
hook.Add("HUDPaint", "Stockade_HUD", function() HUD.Paint() end)

-- the stock HUD has nothing to say in a strategy game
local HIDE = {CHudHealth = true, CHudBattery = true, CHudAmmo = true, CHudSecondaryAmmo = true, CHudCrosshair = true,
    CHudWeaponSelection = true, CHudDamageIndicator = true, CHudZoom = true, CHudPoisonDamageIndicator = true,
    CHudSquadStatus = true, CHudSuitPower = true}
hook.Add("HUDShouldDraw", "Stockade_HUD", function(name)
    if HIDE[name] and (Cam.Active() or C.mode == "walk" or (C.lobby and C.lobby.phase ~= "match")) then return false end
end)

hook.Add("HUDDrawTargetID", "Stockade_HUD", function() if Cam.Active() then return false end end)
hook.Add("DrawDeathNotice", "Stockade_HUD", function() return false end)

