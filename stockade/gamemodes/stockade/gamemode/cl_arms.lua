-- Stockade: a realm's arms. Its name, its colour (any colour, not only the sixteen of the table) and its emblem.
SK = SK or {}
SK.Arms = SK.Arms or {}
local AR = SK.Arms
local C = SK.C
local UI = SK.UI
local S = UI.S
local floor, min, max = math.floor, math.min, math.max
local T = function(...) return SK.T(...) end

---------------------------------------------------------------- the colours in use

-- A realm with a colour or an emblem of its own gets a place past the end of the common colours, so that everything
-- that paints by number (banners, coats, seals, the little map) needs to know nothing about it.
local worn = {}
function SK.Dress(list, base)
    local changed = false
    for k, e in ipairs(list or {}) do
        e.base = e.base or e.col
        local rgb = type(e.rgb) == "table" and e.rgb or nil
        if rgb or e.em then
            local c = rgb or SK.COLORS[e.base] or SK.COLORS[1]
            local ci = base + k
            local sig = c[1] .. ":" .. c[2] .. ":" .. c[3] .. ":" .. (e.em or e.base)
            if worn[ci] ~= sig then worn[ci] = sig changed = true end
            SK.COLORS[ci] = {c[1], c[2], c[3], em = e.em or e.base}
            e.col = ci
        else e.col = e.base end
    end
    return changed
end

---------------------------------------------------------------- remembered from one evening to the next

local FILE = "stockade_arms.json"
function AR.Saved()
    if AR.mine == nil then
        local raw = file.Read(FILE, "DATA")
        AR.mine = raw and util.JSONToTable(raw) or false
    end
    return AR.mine or nil
end
local function keep(t)
    AR.mine = t
    file.Write(FILE, util.TableToJSON(t))
end

local function mySlot(L)
    local sid = L and L.you and L.you.sid
    for k, s in ipairs(L and L.slots or {}) do if s.kind == "human" and s.sid == sid then return k, s end end
end

-- taking a seat brings the arms along
hook.Add("StockadeLobby", "Stockade_Arms", function(L, old)
    if L.phase ~= "lobby" then return end
    local k = mySlot(L)
    if not k then AR.seated = nil return end
    if AR.seated then return end
    AR.seated = true
    local a = AR.Saved()
    if a and not (old and mySlot(old)) then
        SK.LobbyAct("slot", {slot = k, realm = a.realm or "", em = a.em or 0, rgb = a.rgb or false, col = not a.rgb and a.col or nil})
    end
end)

---------------------------------------------------------------- the workshop where banners are sewn

local function slider(parent, fn, paint)
    local p = vgui.Create("DPanel", parent)
    p.v = 0
    p:SetCursor("hand")
    p.Paint = function(s, w, h)
        local y, bh = floor(h / 2 - S(6)), S(12)
        surface.SetDrawColor(58, 38, 20)
        surface.DrawRect(0, y - S(2), w, bh + S(4))
        local n = max(8, floor(w / S(4)))
        for q = 0, n - 1 do
            local x0, x1 = S(2) + floor((w - S(4)) * q / n), S(2) + floor((w - S(4)) * (q + 1) / n)
            surface.SetDrawColor(paint((q + 0.5) / n))
            surface.DrawRect(x0, y, x1 - x0, bh)
        end
        local kw = S(12)
        local kx = floor((w - kw) * s.v)
        UI.Btn(kx, 0, kw, h, (s:IsHovered() or s.held) and "h" or "n")
    end
    local function take(s)
        local x = s:CursorPos()
        s.v = math.Clamp((x - S(6)) / max(1, s:GetWide() - S(12)), 0, 1)
        fn(s.v)
    end
    p.OnMousePressed = function(s) s.held = true s:MouseCapture(true) take(s) end
    p.OnMouseReleased = function(s) s.held = false s:MouseCapture(false) end
    p.OnCursorMoved = function(s) if s.held then take(s) end end
    return p
end

function AR.Open(k)
    local L = C.lobby
    local s = L and L.slots and L.slots[k]
    if not s then return end
    if IsValid(AR.frame) then AR.frame:Remove() end
    local mine = s.kind == "human" and s.sid == (L.you or {}).sid
    local c0 = SK.COLORS[s.col] or SK.COLORS[1]
    -- what is being sewn: pick = one of the sixteen, or nil for a colour mixed by hand
    local w = {pick = not s.rgb and s.base or nil, rgb = {c0[1], c0[2], c0[3]}, em = s.em or 0}
    local function emblem() return w.em > 0 and w.em or w.pick or s.base or 1 end
    local fr = vgui.Create("SKFrame")
    AR.frame = fr
    fr.dim = true
    fr:SetSize(min(S(860), ScrW() - S(20)), min(S(640), ScrH() - S(20)))
    fr:Center()
    fr:MakePopup()
    fr:SetHeading(T("ar_title"))
    local entry
    -- the banner as it will hang
    local look = vgui.Create("DPanel", fr)
    look:Dock(LEFT)
    look:SetWide(S(250))
    look:DockMargin(0, S(4), S(26), 0)
    look.Paint = function(_, pw, ph)
        local col = Color(w.rgb[1], w.rgb[2], w.rgb[3])
        local bh = min(ph - S(4), S(430))
        UI.Part("banner", S(12), S(12), pw - S(24), bh - S(12), nil, nil, nil, nil, col)
        UI.Part("pole", 0, 0, pw, S(24))
        local e = S(132)
        UI.Icon("em" .. emblem(), (pw - e) / 2, S(64), e, Color(255, 255, 255, 240))
        local f = SK.F(24, "t")
        local name = IsValid(entry) and string.Trim(entry:GetText() or "") or ""
        if name == "" then name = s.kind == "ai" and s.name or T("ar_noname") end
        -- a long name takes two lines before it is cut
        local rows = UI.Wrap(name, f, pw - S(64))
        if #rows > 2 then rows = {rows[1], table.concat(rows, " ", 2)} end
        for q, l in ipairs(rows) do
            UI.Text(UI.Fit(l, f, pw - S(60)), f, pw / 2, S(226) + (q - (#rows + 1) / 2) * S(26), UI.PAPER, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, true)
        end
        local r = S(74)
        UI.Icon("seal", (pw - r) / 2, S(262), r, col, emblem())
    end
    local foot = vgui.Create("DPanel", fr)
    foot:Dock(BOTTOM)
    foot:SetTall(S(44))
    foot:DockMargin(0, S(10), 0, 0)
    foot.Paint = nil
    local side = vgui.Create("DPanel", fr)
    side:Dock(FILL)
    side.Paint = nil
    local function label(key)
        local h = UI.Heading(side, T(key))
        h:Dock(TOP)
        h:DockMargin(0, 0, 0, S(4))
    end
    label("ar_name")
    entry = vgui.Create("SKEntry", side)
    entry:Dock(TOP)
    entry:SetTall(S(38))
    entry:DockMargin(0, 0, 0, S(12))
    entry.hint = s.kind == "ai" and s.name or T("ar_name_hint")
    entry:SetText(s.realm or "")
    entry.AllowInput = function(e) return utf8.len(e:GetText() or "") and utf8.len(e:GetText()) >= 24 end
    label("ar_colour")
    local bars = {}
    local function toBars()
        local h, sa, v = ColorToHSV(Color(w.rgb[1], w.rgb[2], w.rgb[3]))
        bars[1].v, bars[2].v, bars[3].v = h / 360, sa, v
    end
    local function mix()
        local m = HSVToColor(min(359.9, bars[1].v * 360), bars[2].v, bars[3].v)
        w.pick, w.rgb = nil, {floor(m.r), floor(m.g), floor(m.b)}
    end
    local function grid(n, tall, paint, click, help)
        local g = vgui.Create("DPanel", side)
        g:Dock(TOP)
        g:SetTall(tall * 2 + S(6))
        g:DockMargin(0, 0, 0, S(8))
        g.Paint = nil
        local bs = {}
        for q = 1, n do
            local b = vgui.Create("DButton", g)
            b:SetText("")
            b.Paint = function(p, bw, bh) paint(q, bw, bh, p:IsHovered()) if p:IsHovered() and help then UI.VTip({help(q)}) end end
            b.DoClick = function() SK.Snd.Play("click", 0.7) click(q) end
            bs[q] = b
        end
        g.PerformLayout = function(_, gw)
            local per = n / 2
            local step = (gw + S(6)) / per
            for q, b in ipairs(bs) do
                local c = (q - 1) % per
                local x = floor(c * step)
                b:SetPos(x, floor((q - 1) / per) * (tall + S(6)))
                b:SetSize(floor((c + 1) * step) - S(6) - x, tall)
            end
        end
    end
    local function rim(bw, bh, on, hot)
        surface.SetDrawColor(on and UI.GOLD or (hot and UI.SAND or Color(58, 38, 20)))
        surface.DrawOutlinedRect(0, 0, bw, bh, on and max(2, S(3)) or max(1, S(2)))
    end
    grid(16, S(30), function(q, bw, bh, hot)
        local c = SK.COLORS[q]
        surface.SetDrawColor(c[1], c[2], c[3])
        surface.DrawRect(0, 0, bw, bh)
        rim(bw, bh, w.pick == q, hot)
    end, function(q)
        local c = SK.COLORS[q]
        w.pick, w.rgb = q, {c[1], c[2], c[3]}
        toBars()
    end, function(q) return T("col_" .. SK.COLOR_KEYS[q]) end)
    for q = 1, 3 do
        bars[q] = slider(side, mix, function(k2)
            if q == 1 then return HSVToColor(k2 * 359.9, 0.75, 0.85) end
            local h = min(359.9, bars[1].v * 360)
            if q == 2 then return HSVToColor(h, k2, max(0.35, bars[3].v)) end
            return HSVToColor(h, bars[2].v, k2)
        end)
        bars[q]:Dock(TOP)
        bars[q]:SetTall(S(24))
        bars[q]:DockMargin(0, 0, 0, S(6))
    end
    toBars()
    label("ar_emblem")
    grid(16, S(56), function(q, bw, bh, hot)
        surface.SetDrawColor(w.rgb[1], w.rgb[2], w.rgb[3])
        surface.DrawRect(0, 0, bw, bh)
        local e = min(bw, bh) - S(8)
        UI.Icon("em" .. q, (bw - e) / 2, (bh - e) / 2, e, Color(255, 255, 255, 240))
        rim(bw, bh, emblem() == q, hot)
    end, function(q) w.em = q end)
    local ok = vgui.Create("SKButton", foot)
    ok:Dock(RIGHT)
    ok:SetWide(S(190))
    ok:SetLabel(T("ar_done"), SK.F(17, "B"))
    ok.active = true
    ok.DoClick = function()
        local realm = string.Trim(entry:GetText() or "")
        local d = {slot = k, realm = realm, em = w.em, rgb = not w.pick and w.rgb or false, col = w.pick}
        SK.LobbyAct("slot", d)
        if mine then keep({realm = realm ~= "" and realm or nil, em = w.em, rgb = d.rgb or nil, col = w.pick}) end
        fr:Close()
    end
    entry.OnEnter = ok.DoClick
    local no = vgui.Create("SKButton", foot)
    no:Dock(RIGHT)
    no:DockMargin(0, 0, S(10), 0)
    no:SetWide(S(150))
    no:SetLabel(T("cfg_cancel"), SK.F(17, "B"))
    no.DoClick = function() fr:Close() end
    return fr
end

---------------------------------------------------------------- goods sent to another realm

-- a gift to a friend, a debt, or the price of being left in peace
local pick = {res = "gold", n = 100}
local LOTS = {50, 100, 250, 500, 0}      -- 0: everything there is

function AR.Tribute(to)
    if IsValid(AR.send) then AR.send:Remove() end
    if not SK.Input.CanAct() then return end
    local list = {}
    for i, F in ipairs(C.factions or {}) do
        if i ~= C.myF and F.alive ~= false then
            list[#list + 1] = i
            if to == i then pick.to = i end
        end
    end
    if #list == 0 then SK.Toast(T("tb_nobody"), "bad") return end
    if not table.HasValue(list, pick.to) then pick.to = list[1] end
    local per = #list > 4 and 3 or 2
    local rows = math.ceil(#list / per)
    local fr = vgui.Create("SKFrame")
    AR.send = fr
    fr.dim = true
    fr:SetSize(min(S(per == 3 and 860 or 680), ScrW() - S(20)), min(S(452) + rows * S(58), ScrH() - S(20)))
    fr:Center()
    fr:MakePopup()
    fr:SetKeyboardInputEnabled(false)
    fr:SetHeading(T("tb_title"))
    local function stock(r) return C.res and C.res[r] or 0 end
    local function amount() return pick.n == 0 and stock(pick.res) or pick.n end
    local function label(key)
        local h = UI.Heading(fr, T(key))
        h:Dock(TOP)
        h:DockMargin(0, 0, 0, S(5))
    end
    -- a row of equal buttons
    local function strip(parent, tall, n, make)
        local g = vgui.Create("DPanel", parent)
        g:Dock(TOP)
        g:SetTall(tall)
        g:DockMargin(0, 0, 0, S(12))
        g.Paint = nil
        local bs = {}
        for k = 1, n do
            bs[k] = vgui.Create("SKButton", g)
            make(bs[k], k)
        end
        g.PerformLayout = function(_, gw, gh)
            local bw = floor((gw - S(8) * (n - 1)) / n)
            for k, b in ipairs(bs) do b:SetPos((k - 1) * (bw + S(8)), 0) b:SetSize(bw, gh) end
        end
        return g
    end
    label("tb_to")
    local who = vgui.Create("DPanel", fr)
    who:Dock(TOP)
    who:SetTall(rows * S(58))
    who:DockMargin(0, 0, 0, S(8))
    who.Paint = nil
    local cards = {}
    for k, i in ipairs(list) do
        local F = C.factions[i]
        local b = vgui.Create("DButton", who)
        b:SetText("")
        b.Paint = function(s, w, h)
            UI.Btn(0, 0, w, h, (pick.to == i or s:IsHovered()) and "h" or "n")
            local z = h - S(14)
            UI.Icon("seal", S(8), S(7), z, SK.HUD.FacCol(i))
            local tx = z + S(18)
            local left = F.truce and F.truce - CurTime() or 0
            local friend = SK.Allied(i)
            local sub = left > 0 and T("tb_truce", SK.HUD.Clock(left)) or T(friend and "kb_ally" or "kb_enemy")
            UI.Text(UI.Fit(F.realm or F.name or "?", SK.F(17, "B"), w - tx - S(10)), SK.F(17, "B"), tx, h / 2 - S(9), UI.PAPER, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER, true)
            UI.Text(UI.Fit(sub, SK.F(14, "B"), w - tx - S(10)), SK.F(14, "B"), tx, h / 2 + S(10), left > 0 and UI.MINT or (friend and UI.SKY or UI.ROSE), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER, true)
            if pick.to == i then UI.Icon("i_check", w - S(26), S(4), S(20)) end
        end
        b.DoClick = function() SK.Snd.Play("click", 0.7) pick.to = i end
        cards[k] = b
    end
    who.PerformLayout = function(_, w)
        local bw = floor((w - S(8) * (per - 1)) / per)
        for k, b in ipairs(cards) do
            b:SetPos(((k - 1) % per) * (bw + S(8)), floor((k - 1) / per) * S(58))
            b:SetSize(bw, S(52))
        end
    end
    label("tb_what")
    strip(fr, S(42), #SK.RES, function(b, k)
        local r = SK.RES[k]
        b:SetIcon("i_" .. r)
        b:SetHelp(T("r_" .. r))
        b.Think = function(s) s.active = pick.res == r s:SetLabel(tostring(stock(r)), SK.F(17, "B")) end
        b.DoClick = function() pick.res = r end
    end)
    strip(fr, S(38), #LOTS, function(b, k)
        local n = LOTS[k]
        b:SetLabel(n == 0 and T("tb_all") or tostring(n), SK.F(17, "B"))
        b.Think = function(s) s.active = pick.n == n s:SetDisabled(n > stock(pick.res) or stock(pick.res) == 0) end
        b.DoClick = function() pick.n = n end
    end)
    local tip = UI.Note(fr, T("tb_note"), 15, UI.INK2)
    tip:Dock(TOP)
    local foot = vgui.Create("DPanel", fr)
    foot:Dock(BOTTOM)
    foot:SetTall(S(44))
    foot.Paint = nil
    local ok = vgui.Create("SKButton", foot)
    ok:Dock(RIGHT)
    ok:SetWide(S(230))
    ok.active = true
    ok:SetIcon("i_gift")
    ok.Think = function(s)
        local n = amount()
        s:SetLabel(T("tb_send", n), SK.F(17, "B"))
        s:SetDisabled(n < 1 or n > stock(pick.res))
    end
    ok.DoClick = function() SK.Input.Tribute(pick.to, pick.res, amount()) end
    local no = vgui.Create("SKButton", foot)
    no:Dock(RIGHT)
    no:DockMargin(0, 0, S(10), 0)
    no:SetWide(S(150))
    no:SetLabel(T("r_close"), SK.F(17, "B"))
    no.DoClick = function() fr:Close() end
    -- the war goes on meanwhile: a realm that falls, or our own, ends the matter
    local think = fr.Think
    fr.Think = function(s)
        think(s)
        local F = C.factions and C.factions[pick.to]
        if not SK.Input.CanAct() and not C.paused or not F or F.alive == false then fr:Close() end
    end
    return fr
end
