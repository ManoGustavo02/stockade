-- Stockade: the war table. A banner for every realm hangs over it (as many as the host asks for), the map lies open on the left, the rules of the war
-- beside it. While a match runs the same key unrolls a scroll with the realms and what can be done.
SK = SK or {}
SK.LobbyUI = SK.LobbyUI or {}
local LU = SK.LobbyUI
local C = SK.C
local UI = SK.UI
local S = UI.S
local floor, min, max = math.floor, math.min, math.max
local T = function(...) return SK.T(...) end

local AI_LEVELS = SK.AI_LEVELS

local function act(name, data) SK.LobbyAct(name, data) end

-- the emblem a banner flies: its own, or the one that goes with its colour
local function emblem(s)
    local c = SK.COLORS[s.col]
    return c and c.em or s.col
end

local function teamOptions(short)
    local o = {{0, short and "-" or T("l_team_none")}}
    for k = 1, SK.MAX_REALMS / 2 do o[#o + 1] = {k, short and T("l_team_s", k) or T("l_team_n", k)} end
    return o
end

---------------------------------------------------------------- the little map on the table

-- what a raised map may look like, for when the land is left to chance
local SAMPLE
local INKS = {
    ["."] = Color(206, 190, 146), m = Color(128, 104, 78), M = Color(98, 76, 56), t = Color(116, 128, 74), s = Color(150, 142, 128),
    i = Color(168, 98, 60), b = Color(164, 62, 58), g = Color(202, 152, 44),
}
local function sample()
    if SAMPLE then return SAMPLE end
    local n = 40
    local a, b = SK.NoiseFn(412), SK.NoiseFn(97)
    local g = {}
    for y = 0, n - 1 do
        for x = 0, n - 1 do
            local r = 1 - math.abs(2 * a(x / 8, y / 8) - 1)
            g[y * n + x + 1] = r > 0.86 and "m" or (b(x / 4, y / 4) > 0.66 and "t" or ".")
        end
    end
    SAMPLE = table.concat(g)
    return SAMPLE
end

-- ink on paper: mountains as small peaks, woods as tufts, realms as wax seals
function UI.MapThumb(x, y, size, thumb, slots)
    if not thumb or #thumb < 1600 then return end
    local n = 40
    local c = size / n
    surface.SetDrawColor(120, 86, 48, 210)
    surface.DrawOutlinedRect(x - S(3), y - S(3), size + S(6), size + S(6), max(1, S(2)))
    surface.SetDrawColor(INKS["."])
    surface.DrawRect(x, y, size, size)
    draw.NoTexture()
    local seals = {}
    for k = 1, n * n do
        local ch = string.sub(thumb, k, k)
        if ch ~= "." then
            local gx, gy = (k - 1) % n, n - 1 - floor((k - 1) / n)
            local px, py = x + gx * c, y + gy * c
            if ch == "_" then
                surface.SetDrawColor(232, 214, 174)
                surface.DrawRect(floor(px), floor(py), math.ceil(c) + 1, math.ceil(c) + 1)
            elseif ch == "m" then
                surface.SetDrawColor(INKS.m)
                surface.DrawPoly({{x = px - c * 0.35, y = py + c}, {x = px + c * 0.5, y = py - c * 0.55}, {x = px + c * 1.35, y = py + c}})
                surface.SetDrawColor(INKS.M)
                surface.DrawPoly({{x = px + c * 0.5, y = py - c * 0.55}, {x = px + c * 1.35, y = py + c}, {x = px + c * 0.55, y = py + c}})
            elseif ch ~= "M" and INKS[ch] then
                -- tufts and stones: small uneven blots, never a grid of squares
                local h1, h2 = (k * 7919) % 17 / 17, (k * 104729) % 23 / 23
                local r = c * (ch == "t" and 0.5 + h1 * 0.3 or 0.42)
                local mx, my = px + c / 2 + (h1 - 0.5) * c * 0.5, py + c / 2 + (h2 - 0.5) * c * 0.5
                local ink = INKS[ch]
                surface.SetDrawColor(ink.r * (0.88 + h2 * 0.2), ink.g * (0.88 + h2 * 0.2), ink.b * (0.88 + h2 * 0.2))
                local o = {}
                for q = 0, 6 do
                    local a = q / 7 * math.pi * 2 + h1 * 3
                    o[q + 1] = {x = mx + math.cos(a) * r, y = my + math.sin(a) * r}
                end
                surface.DrawPoly(o)
            elseif SK.RealmOfMark(ch) then
                seals[#seals + 1] = {SK.RealmOfMark(ch), px + c / 2, py + c / 2}
            end
        end
    end
    for _, s in ipairs(seals) do
        local sl = slots and slots[s[1]]
        local col = SK.COLORS[sl and sl.col or s[1]] or {200, 200, 200}
        local r = max(S(26), c * 4)
        UI.Icon("seal", s[2] - r / 2, s[3] - r / 2, r, Color(col[1], col[2], col[3]), sl and sl.col or s[1])
        UI.Text(tostring(s[1]), SK.F(15, "B"), s[2], s[3], color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, true)
    end
end

---------------------------------------------------------------- a banner

-- a long name is written smaller before it is cut
local function nameFont(text, from, to, width)
    for fs = from, to, -1 do
        surface.SetFont(SK.F(fs, "B"))
        if surface.GetTextSize(text) <= width then return SK.F(fs, "B") end
    end
    return SK.F(to, "B")
end

local function bannerCard(parent, k, s, L)
    local you = L.you or {}
    local host = you.host
    local mine = s.kind == "human" and s.sid == you.sid
    local active = s.kind == "human" or s.kind == "ai"
    local c = SK.COLORS[s.col] or {200, 200, 200}
    local cloth = active and Color(c[1], c[2], c[3]) or (s.kind == "open" and Color(176, 164, 138) or Color(74, 64, 54))
    local p = vgui.Create("DPanel", parent)
    p.Paint = function(_, w, h)
        UI.Part("banner", S(8), S(10), w - S(16), h - S(12), nil, nil, nil, nil, cloth)
        UI.Part("pole", 0, 0, w, S(22))
        local mid = w / 2
        if active and s.col and h > S(250) then
            local e = S(48)
            UI.Icon("em" .. emblem(s), mid - e / 2, h - S(102), e, Color(255, 255, 255, 235))
        end
        if active then
            -- the seal with its number, or the player's own picture in its place (a panel of its own)
            local r = S(64)
            if s.kind == "ai" then
                UI.Icon("seal", mid - r / 2, S(36), r, Color(min(255, c[1] * 0.7 + 60), min(255, c[2] * 0.7 + 60), min(255, c[3] * 0.7 + 60)), s.col)
            else
                surface.SetDrawColor(24, 15, 9)
                surface.DrawRect(mid - r / 2 - S(3), S(33), r + S(6), r + S(6))
                surface.SetDrawColor(mine and UI.GOLD or UI.SAND)
                surface.DrawOutlinedRect(mid - r / 2 - S(3), S(33), r + S(6), r + S(6), max(1, S(2)))
            end
            local name = s.realm or (s.name ~= "" and s.name) or "?"
            local f = nameFont(name, 20, 14, w - S(30))
            UI.Text(UI.Fit(name, f, w - S(30)), f, mid, S(118), UI.PAPER, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, true)
            local sub = s.kind == "ai" and T("l_ai", T("ai_" .. (s.ai or "normal"))) or (s.realm and s.name or (mine and T("l_you") or T("l_human")))
            local sf = nameFont(sub, 15, 11, w - S(24))
            surface.SetFont(sf)
            -- on a small screen a computer lord keeps only the word that matters, how hard it plays
            if s.kind == "ai" and surface.GetTextSize(sub) > w - S(24) then sub = T("ai_" .. (s.ai or "normal")) end
            UI.Text(UI.Fit(sub, sf, w - S(24)), sf, mid, S(140), Color(255, 240, 206, 220), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, true)
        else
            UI.Icon(s.kind == "open" and "i_flag" or "i_lock", mid - S(24), S(46), S(48), s.kind == "closed" and Color(140, 130, 118) or nil)
            UI.Text(T(s.kind == "open" and "l_open" or "l_closed"), SK.F(18, "B"), mid, S(118), s.kind == "open" and UI.PAPER or UI.SAND2, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, true)
        end
    end
    if s.kind == "human" and s.sid ~= "" then
        local av = vgui.Create("AvatarImage", p)
        av:SetSize(S(64), S(64))
        av:SetSteamID(s.sid, 64)
        p.av = av
    end
    -- the controls sit in a column on the cloth
    local col = vgui.Create("DPanel", p)
    col.Paint = nil
    local n = 0
    local function add(class, tall)
        local e = vgui.Create(class, col)
        e:Dock(TOP)
        e:SetTall(tall or S(32))
        e:DockMargin(0, 0, 0, S(5))
        n = n + (tall or S(32)) + S(5)
        return e
    end
    if s.kind == "open" then
        local b = add("SKButton", S(36))
        b:SetLabel(T("l_join"), SK.F(17, "B"))
        b.active = true
        b.DoClick = function() act("join", {slot = k}) end
    end
    if host and s.kind ~= "human" then
        -- what holds the banner and how clever the computer is, in one choice
        local opts = {{"open", T("l_kind_open")}}
        for _, a in ipairs(AI_LEVELS) do opts[#opts + 1] = {"ai:" .. a, T("ai_" .. a)} end
        opts[#opts + 1] = {"closed", T("l_kind_closed")}
        local ch = add("SKChoice")
        ch.font = SK.F(16)
        ch:SetOptions(opts, s.kind == "ai" and ("ai:" .. (s.ai or "normal")) or s.kind)
        ch.OnChange = function(_, v)
            if string.StartWith(v, "ai:") then
                act("slot", {slot = k, kind = s.kind ~= "ai" and "ai" or nil, ai = string.sub(v, 4)})
            else
                act("slot", {slot = k, kind = v})
            end
        end
    end
    if active then
        local ch = add("SKChoice")
        ch.font = SK.F(16)
        ch:SetOptions(teamOptions(), s.team or 0)
        ch:SetEnabled(host or mine)
        ch.OnChange = function(_, v) act("slot", {slot = k, team = v}) end
        if host or mine then
            local cc = add("SKButton")
            cc:SetLabel(T("ar_button"), SK.F(16, "B"))
            cc:SetIcon("i_feather")
            cc.DoClick = function() SK.Arms.Open(k) end
        end
    end
    if mine or (host and s.kind == "human") then
        local b = add("SKButton")
        b:SetLabel(T(mine and "l_leave" or "l_kick"), SK.F(16, "B"))
        b.DoClick = function() if mine then act("leave") else act("slot", {slot = k, kind = "open"}) end end
    end
    p.PerformLayout = function(_, w, h)
        if IsValid(p.av) then p.av:SetPos(w / 2 - S(32), S(36)) end
        col:SetPos(S(17), S(158))
        col:SetSize(w - S(34), n)
    end
    return p
end

-- the same banner cut short, for a table of more than eight: picture and name side by side, two rows of controls
local function smallCard(parent, k, s, L)
    local you = L.you or {}
    local host = you.host
    local mine = s.kind == "human" and s.sid == you.sid
    local active = s.kind == "human" or s.kind == "ai"
    local c = SK.COLORS[s.col] or {200, 200, 200}
    local cloth = active and Color(c[1], c[2], c[3]) or (s.kind == "open" and Color(176, 164, 138) or Color(74, 64, 54))
    local p = vgui.Create("DPanel", parent)
    local pic = S(36)
    p.Paint = function(_, w, h)
        UI.Part("banner", S(6), S(8), w - S(12), h - S(8), nil, nil, nil, nil, cloth)
        UI.Part("pole", 0, 0, w, S(18))
        local x, y = S(18), S(26)
        if s.kind == "ai" then
            UI.Icon("seal", x, y, pic, Color(min(255, c[1] * 0.7 + 60), min(255, c[2] * 0.7 + 60), min(255, c[3] * 0.7 + 60)), s.col)
        elseif s.kind == "human" then
            surface.SetDrawColor(mine and UI.GOLD or UI.SAND)
            surface.DrawRect(x - S(2), y - S(2), pic + S(4), pic + S(4))
        else
            UI.Icon(s.kind == "open" and "i_flag" or "i_lock", x, y, pic, s.kind == "closed" and Color(140, 130, 118) or nil)
        end
        local tx = x + pic + S(8)
        local room = w - S(16) - tx
        local name = active and (s.realm or (s.name ~= "" and s.name) or "?") or T(s.kind == "open" and "l_open" or "l_closed")
        local f = SK.F(17, "B")
        UI.Text(UI.Fit(name, f, room), f, tx, y + pic / 2 - (active and S(9) or 0), s.kind == "closed" and UI.SAND2 or UI.PAPER, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER, true)
        if active then
            local sub = s.kind == "ai" and T("ai_" .. (s.ai or "normal")) or (s.realm and s.name or (mine and T("l_you") or T("l_human")))
            UI.Text(UI.Fit(sub, SK.F(14, "B"), room), SK.F(14, "B"), tx, y + pic / 2 + S(10), Color(255, 240, 206, 220), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER, true)
        end
    end
    if s.kind == "human" and s.sid ~= "" then
        local av = vgui.Create("AvatarImage", p)
        av:SetSize(pic, pic)
        av:SetPos(S(18), S(26))
        av:SetSteamID(s.sid, 64)
    end
    local rows = {}
    local function choice(opts, value, on, fn)
        local ch = vgui.Create("SKChoice", p)
        ch.font = SK.F(14)
        ch:SetOptions(opts, value)
        ch:SetEnabled(on)
        ch.OnChange = function(_, v) fn(v) end
        return ch
    end
    local function button(text, fn, main)
        local b = vgui.Create("SKButton", p)
        b:SetLabel(text, SK.F(14, "B"))
        b.active = main
        b.DoClick = fn
        return b
    end
    if s.kind == "open" then rows[#rows + 1] = {button(T("l_join"), function() act("join", {slot = k}) end, true)} end
    if host and s.kind ~= "human" then
        local opts = {{"open", T("l_kind_open")}}
        for _, a in ipairs(AI_LEVELS) do opts[#opts + 1] = {"ai:" .. a, T("ai_" .. a)} end
        opts[#opts + 1] = {"closed", T("l_kind_closed")}
        rows[#rows + 1] = {choice(opts, s.kind == "ai" and ("ai:" .. (s.ai or "normal")) or s.kind, true, function(v)
            if string.StartWith(v, "ai:") then act("slot", {slot = k, kind = s.kind ~= "ai" and "ai" or nil, ai = string.sub(v, 4)})
            else act("slot", {slot = k, kind = v}) end
        end)}
    end
    if active then
        rows[#rows + 1] = {choice(teamOptions(true), s.team or 0, host or mine, function(v) act("slot", {slot = k, team = v}) end),
            (host or mine) and button(T("ar_button"), function() SK.Arms.Open(k) end) or nil}
    end
    if mine or (host and s.kind == "human") then
        rows[#rows + 1] = {button(T(mine and "l_leave" or "l_kick"), function() if mine then act("leave") else act("slot", {slot = k, kind = "open"}) end end)}
    end
    p.PerformLayout = function(_, w, h)
        local x0, rh = S(12), S(27)
        for r, list in ipairs(rows) do
            -- the colour needs more room than the number of a team
            local all = w - x0 * 2 - S(4) * (#list - 1)
            local x = x0
            for n, e in ipairs(list) do
                local cw = #list == 1 and all or floor(all * (n == 1 and 0.36 or 0.64))
                e:SetPos(x, S(72) + (r - 1) * (rh + S(4)))
                e:SetSize(cw, rh)
                x = x + cw + S(4)
            end
        end
    end
    return p
end

---------------------------------------------------------------- the rules

local function settingRow(parent, label, build, wide)
    local row = vgui.Create("DPanel", parent)
    row:SetTall(S(35))
    row:Dock(TOP)
    row:DockMargin(0, 0, 0, S(3))
    row.Paint = function(p, w, h)
        UI.Text(label, SK.F(18), 0, h / 2, UI.INK, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    end
    local holder = vgui.Create("DPanel", row)
    holder:Dock(RIGHT)
    holder:SetWide(wide or S(196))
    holder:DockMargin(0, S(1), 0, S(1))
    holder.Paint = nil
    build(holder)
    return row
end

local function choiceSetting(parent, L, key, opts, label)
    local host = L.you and L.you.host
    settingRow(parent, T(label or "set_" .. key), function(h)
        local ch = vgui.Create("SKChoice", h)
        ch:Dock(FILL)
        local v = L.set[key]
        if v == nil then v = SK.DefaultSettings()[key] end
        ch:SetOptions(opts, v)
        ch:SetEnabled(host)
        ch.OnChange = function(_, n) act("set", {key = key, value = n}) end
    end)
end

local function checkSetting(parent, L, key)
    local c = vgui.Create("SKCheck", parent)
    c:SetTall(S(30))
    c:Dock(TOP)
    c:DockMargin(0, 0, 0, S(3))
    c.font = SK.F(18)
    c:SetLabel(T("set_" .. key))
    local on = L.set[key]
    if on == nil then on = SK.DefaultSettings()[key] end
    c:SetOn(on)
    c.enabled = L.you and L.you.host
    c.OnChange = function(_, v) act("set", {key = key, value = v}) end
    return c
end

-- a sheet of paper lying on the table
local function sheet(parent, title)
    local p = vgui.Create("DPanel", parent)
    p:DockPadding(S(34), S(22), S(34), S(24))
    p.Paint = function(_, w, h) UI.Sheet(0, 0, w, h) end
    local head = UI.Heading(p, title)
    head:Dock(TOP)
    head:DockMargin(0, 0, 0, S(6))
    return p
end

---------------------------------------------------------------- building the table

local function fill(fr, L)
    if IsValid(fr.realms) then
        local o = {}
        local top = L.you and L.you.trueHost and (L.cfg and L.cfg.maxRealms or SK.MAX_REALMS) or SK.STD_REALMS
        for k = 2, max(top, #(L.slots or {})) do o[#o + 1] = {k, tostring(k)} end
        fr.realms:SetOptions(o, #(L.slots or {}))
        fr.realms:SetEnabled(L.you and L.you.host)
    end
    local scroll = IsValid(fr.rules) and fr.rules:GetVBar():GetScroll() or 0
    fr.body:Clear()
    local body = fr.body
    local you = L.you or {}
    -- the banners
    local hang = vgui.Create("DPanel", body)
    hang:Dock(TOP)
    hang.Paint = nil
    local cards = {}
    local total = #(L.slots or {})
    local many = total > 8
    for k, s in ipairs(L.slots or {}) do cards[k] = (many and smallCard or bannerCard)(hang, k, s, L) end
    body.PerformLayout = function(_, w, h)
        hang:SetTall(min(S(380), floor(h * 0.5)))
    end
    hang.PerformLayout = function(_, w, h)
        -- up to eight in one row; more hang in two, the first never shorter than the second
        local gap = S(6)
        local per = many and math.ceil(total / 2) or max(1, total)
        local cw = min(S(230), floor((w - gap * (per - 1)) / per))
        local ch = many and floor((h - gap) / 2) or h
        for k, c in ipairs(cards) do
            local r = floor((k - 1) / per)
            local inRow = min(per, total - r * per)
            local x0 = floor((w - inRow * cw - (inRow - 1) * gap) / 2)
            c:SetPos(x0 + ((k - 1) % per) * (cw + gap), r * (ch + gap))
            c:SetSize(cw, ch)
        end
    end
    local low = vgui.Create("DPanel", body)
    low:Dock(FILL)
    low:DockMargin(0, S(8), 0, 0)
    low.Paint = nil
    -- the map
    local cur
    for _, sc in ipairs(L.scenarios or {}) do if sc.id == L.scenario then cur = sc end end
    local map = sheet(low, T("l_field"))
    map:Dock(LEFT)
    map:SetWide(S(660))
    local pic = vgui.Create("DPanel", map)
    pic:Dock(LEFT)
    pic:DockMargin(S(3), S(6), S(22), S(3))
    pic.Paint = function(_, w, h)
        local z = min(w, h) - S(8)
        UI.MapThumb(S(4), S(4), z, cur and cur.thumb or sample(), L.slots)
        if not cur then
            local r = S(64)
            UI.Icon("i_dice", S(4) + z / 2 - r / 2, S(4) + z / 2 - r / 2, r)
        end
    end
    map.PerformLayout = function(_, w, h) pic:SetWide(min(S(300), h - S(100))) end
    local side = UI.Scroll(map)
    side:Dock(FILL)
    local scOpts = {{"random", T("l_sc_random")}}
    for _, sc in ipairs(L.scenarios or {}) do scOpts[#scOpts + 1] = {sc.id, sc.name} end
    local ch = vgui.Create("SKChoice", side)
    ch:Dock(TOP)
    ch:SetTall(S(36))
    ch:DockMargin(0, S(6), 0, S(8))
    ch:SetOptions(scOpts, L.scenario or "random")
    ch:SetEnabled(you.host)
    ch.OnChange = function(_, v) act("scenario", {id = v}) end
    local text = T("l_sc_random_desc")
    if cur then
        text = (cur.desc ~= "" and cur.desc or T("l_sc_nodesc")) .. "\n" .. T("l_sc_players", cur.players) .. "\n"
            .. T("l_sc_by", cur.author ~= "" and cur.author or "?", cur.size, cur.size2 or cur.size)
    end
    local note = UI.Note(side, text, 16)
    note:Dock(TOP)
    if not cur then
        local lab = UI.Note(side, T("set_mountains"), 18, UI.INK)
        lab:Dock(TOP)
        lab:DockMargin(0, S(8), 0, 0)
        local ch2 = vgui.Create("SKChoice", side)
        ch2:Dock(TOP)
        ch2:SetTall(S(36))
        local v = L.set.mountains
        ch2:SetOptions({{0, T("set_mt_0")}, {1, T("set_mt_1")}, {2, T("set_mt_2")}}, v == nil and 1 or v)
        ch2:SetEnabled(you.host)
        ch2.OnChange = function(_, n) act("set", {key = "mountains", value = n}) end
        lab = UI.Note(side, T("set_water"), 18, UI.INK)
        lab:Dock(TOP)
        lab:DockMargin(0, S(6), 0, 0)
        local ch3 = vgui.Create("SKChoice", side)
        ch3:Dock(TOP)
        ch3:SetTall(S(36))
        v = L.set.water
        ch3:SetOptions({{0, T("set_water_0")}, {1, T("set_water_1")}, {2, T("set_water_2")}}, v == nil and 1 or v)
        ch3:SetEnabled(you.host)
        ch3.OnChange = function(_, n) act("set", {key = "water", value = n}) end
    end
    if you.edit then
        local b = vgui.Create("SKButton", side)
        b:Dock(TOP)
        b:SetTall(S(40))
        b:DockMargin(0, S(10), 0, 0)
        b:SetLabel(T(cur and "l_edit_this" or "l_editor"), SK.F(17, "B"))
        b:SetIcon("i_map")
        b.DoClick = function()
            fr:Close()
            SK.Editor.Start(cur and cur.id or nil)
        end
    end
    -- actions on the right
    local right = vgui.Create("DPanel", low)
    right:Dock(RIGHT)
    right:SetWide(S(290))
    right:DockPadding(S(22), S(22), S(22), S(22))
    right.Paint = function(_, w, h) UI.Leather(0, 0, w, h) end
    local function btn(label, icon, fn, on, dock, tall)
        local b = vgui.Create("SKButton", right)
        b:Dock(dock or BOTTOM)
        b:SetTall(tall or S(40))
        b:DockMargin(0, dock == TOP and 0 or S(6), 0, 0)
        b:SetLabel(label, SK.F(17, "B"))
        b:SetIcon(icon)
        b:SetDisabled(not on)
        b.DoClick = fn
        return b
    end
    local start = btn(T("l_start"), "i_crown", function() act("start") end, you.host, TOP, S(58))
    start.font = SK.F(22, "B")
    start.active = you.host
    local fillb = btn(T("l_fillai"), "i_military", function() act("fillai") end, you.host, TOP)
    fillb:DockMargin(0, S(6), 0, 0)
    local row = vgui.Create("DPanel", right)
    row:Dock(BOTTOM)
    row:SetTall(S(48))
    row:DockMargin(0, S(6), 0, 0)
    row.Paint = nil
    local tools = {{"i_book", "l_manual", function() hook.Run("StockadeOpen", "manual") end}, {"i_gear", "hud_settings", function() hook.Run("StockadeOpen", "settings") end}}
    if SK.Admin.IsStaff() then tools[#tools + 1] = {"i_staff", "hud_staff", function() SK.Admin.Open() end} end
    for _, t in ipairs(tools) do
        local b = vgui.Create("SKButton", row)
        b:SetLabel("")
        b:SetIcon(t[1])
        b:SetHelp(T(t[2]))
        b.DoClick = t[3]
        t.b = b
    end
    row.PerformLayout = function(_, w, h)
        local bw = floor((w - S(6) * (#tools - 1)) / #tools)
        for k, t in ipairs(tools) do t.b:SetPos((k - 1) * (bw + S(6)), 0) t.b:SetSize(bw, h) end
    end
    -- who is in the room without a banner
    local who = vgui.Create("DPanel", right)
    who:Dock(FILL)
    who:DockMargin(0, S(12), 0, S(4))
    local held = {}
    for _, s in ipairs(L.slots or {}) do if s.sid and s.sid ~= "" then held[s.sid] = true end end
    local loose = {}
    for _, p in ipairs(player.GetHumans()) do if not held[p:SteamID64()] then loose[#loose + 1] = p end end
    who.Paint = function(_, w, h)
        local f = SK.F(16)
        if not you.host then
            for i, l in ipairs(UI.Wrap(T("l_not_host"), f, w)) do UI.Text(l, f, 0, (i - 1) * S(21), UI.SAND) end
            return
        end
        UI.Text(T("l_watching", #loose), SK.F(16, "B"), 0, 0, UI.GOLD)
        local y = S(24)
        for _, p in ipairs(loose) do
            if y + S(20) > h then break end
            if IsValid(p) then UI.Text(UI.Fit(SK.Nick(p), f, w), f, 0, y, UI.SAND) end
            y = y + S(20)
        end
    end
    -- the rules fill what is left between the two
    local rules = sheet(low, T("l_rules"))
    rules:Dock(FILL)
    rules:DockMargin(S(4), 0, S(8), 0)
    local rs = UI.Scroll(rules)
    rs:Dock(FILL)
    fr.rules = rs
    local modes = {}
    for _, m in ipairs(SK.MODES) do modes[#modes + 1] = {m, T("set_vic_" .. m)} end
    choiceSetting(rs, L, "victory", modes)
    local vn = UI.Note(rs, T("set_vic_" .. (L.set.victory or "conquest") .. "_desc"), 15, UI.INK3)
    vn:Dock(TOP)
    vn:DockMargin(0, 0, 0, S(2))
    if L.set.victory == "time" then
        local len = {}
        for _, v in ipairs({15, 20, 30, 45, 60, 90}) do len[#len + 1] = {v, T("set_minutes", v)} end
        choiceSetting(rs, L, "minutes", len, "set_minutes_key")
    end
    choiceSetting(rs, L, "startRes", {{"low", T("set_res_low")}, {"standard", T("set_res_standard")}, {"high", T("set_res_high")}})
    local pops = {}
    for _, v in ipairs(SK.POP_CAPS) do pops[#pops + 1] = {v, tostring(v)} end
    local function three(k) return {{0, T(k .. "_0")}, {1, T(k .. "_1")}, {2, T(k .. "_2")}} end
    choiceSetting(rs, L, "resources", three("set_rs"))
    choiceSetting(rs, L, "popCap", pops)
    local caps = {}
    for _, v in ipairs(SK.TOWER_CAPS) do caps[#caps + 1] = {v, v == 0 and T("set_towers_0") or tostring(v)} end
    choiceSetting(rs, L, "towers", caps)
    choiceSetting(rs, L, "speed", {{1, T("set_speed_1")}, {1.5, T("set_speed_15")}, {2, T("set_speed_2")}})
    local peace = {}
    for _, v in ipairs({0, 3, 5, 10, 15, 20, 30}) do peace[#peace + 1] = {v, v == 0 and T("set_peace_none") or T("set_minutes", v)} end
    if L.set.victory ~= "colony" then
        choiceSetting(rs, L, "peace", peace)
        choiceSetting(rs, L, "pace", three("set_pace"))
    end
    choiceSetting(rs, L, "wild", three("set_wild"))
    choiceSetting(rs, L, "voice", {{"all", T("set_voice_all")}, {"allies", T("set_voice_allies")}})
    checkSetting(rs, L, "fog")
    if L.set.fog then checkSetting(rs, L, "refog") end
    checkSetting(rs, L, "reveal")
    checkSetting(rs, L, "chests")
    if L.set.victory ~= "dom" then checkSetting(rs, L, "villages") end
    checkSetting(rs, L, "caravans")
    checkSetting(rs, L, "missions")
    checkSetting(rs, L, "night")
    checkSetting(rs, L, "autodef")
    if scroll > 0 then timer.Simple(0, function() if IsValid(rs) then rs:GetVBar():SetScroll(scroll) end end) end
end

---------------------------------------------------------------- the match menu (F1 while playing)

local function fillMatch(fr, L)
    fr.body:Clear()
    local you = L.you or {}
    local body = fr.body
    local N = #(C.factions or {})
    local pair = N > 8
    local list_ = vgui.Create("DPanel", body)
    list_:Dock(TOP)
    list_:SetTall((pair and math.ceil(N / 2) or N) * S(46))
    list_.Paint = nil
    local lines = {}
    list_.PerformLayout = function(_, w)
        local cw = pair and floor((w - S(20)) / 2) or w
        local per = pair and math.ceil(N / 2) or N
        for k, r in ipairs(lines) do
            r:SetPos(floor((k - 1) / per) * (cw + S(20)), ((k - 1) % per) * S(46))
            r:SetSize(cw, S(46))
        end
    end
    for i, F in ipairs(C.factions or {}) do
        local row = vgui.Create("DPanel", list_)
        lines[i] = row
        row.Paint = function(p, w, h)
            local c = SK.COLORS[F.col] or {200, 200, 200}
            local dead = F.alive == false
            UI.Icon("seal", 0, S(4), S(38), Color(c[1], c[2], c[3], dead and 120 or 255), F.col)
            if dead then UI.Icon("i_skull", S(8), S(12), S(22)) end
            local x = S(50)
            UI.Text(UI.Fit(F.realm or F.name or "?", SK.F(20, "t"), w * 0.5), SK.F(20, "t"), x, h / 2 - S(9), dead and UI.INK3 or UI.INK, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            local who = F.kind == "ai" and T("l_ai", T("ai_" .. (F.ai or "normal"))) or F.name
            UI.Text(UI.Fit(who or "", SK.F(15), w * 0.5), SK.F(15), x, h / 2 + S(11), UI.INK2, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            local right = {}
            if i == C.myF then right[#right + 1] = T("l_you") elseif C.myF and SK.Allied(i) then right[#right + 1] = T("kb_ally") end
            if F.team and F.team > 0 then right[#right + 1] = T("l_team_n", F.team) end
            if dead then right[#right + 1] = T("m_fallen") end
            UI.Text(table.concat(right, "  ·  "), SK.F(16, "B"), w, h / 2, dead and UI.RED or (i == C.myF and UI.GREEN or UI.INK2), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
            UI.Rule(0, h - 1, w, Color(120, 86, 48, 70))
        end
    end
    local info = vgui.Create("DPanel", body)
    info:Dock(TOP)
    info:SetTall(S(34))
    info:DockMargin(0, S(8), 0, S(8))
    info.Paint = function(p, w, h)
        local set = C.set or {}
        UI.Text(T("m_time", SK.HUD.Clock(SK.Now())) .. "   ·   " .. T("set_vic_" .. (set.victory or "conquest"))
            .. "   ·   " .. T(set.speed == 2 and "set_speed_2" or (set.speed == 1.5 and "set_speed_15" or "set_speed_1")),
            SK.F(16), w / 2, h / 2, UI.INK2, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end
    -- everything that can be done, two in a row
    local list = {}
    local function add(label, icon, fn, on, main)
        if on == false then return end
        list[#list + 1] = {label, icon, fn, main}
    end
    local function leave(fn) return function() fr:Close() fn() end end
    add(T("m_back"), "i_play", function() fr:Close() end, true, true)
    if C.lobby.cfg and C.lobby.cfg.walkMode then
        add(T(C.mode == "walk" and "m_command" or "m_walk"), "i_eye", leave(function()
            if C.mode == "walk" then SK.SetMode("command") else SK.SetMode("walk", SK.Cam.Cell()) end
        end))
    end
    add(T("tb_title"), "i_gift", leave(function() SK.Arms.Tribute() end), C.myF ~= nil and C.alive == true)
    add(T("l_manual"), "i_book", leave(function() hook.Run("StockadeOpen", "manual") end))
    add(T("hud_settings"), "i_gear", leave(function() hook.Run("StockadeOpen", "settings") end))
    add(T("hud_staff"), "i_staff", leave(function() SK.Admin.Open() end), SK.Admin.IsStaff())
    add(T(L.paused and "m_resume" or "m_pause"), L.paused and "i_play" or "i_hourglass", function() act("pause") end, you.host == true)
    add(T("m_resign"), "i_skull", function()
        UI.Ask(T("m_resign"), T("m_resign_ask"), T("m_resign"), function() act("resign") if IsValid(fr) then fr:Close() end end)
    end, C.myF ~= nil and C.alive == true)
    add(T("m_stop"), "i_stop", function()
        UI.Ask(T("m_stop"), T("m_stop_ask"), T("m_stop"), function() act("stop") if IsValid(fr) then fr:Close() end end)
    end, you.host == true)
    local grid = vgui.Create("DPanel", body)
    grid:Dock(TOP)
    grid:SetTall(math.ceil(#list / 2) * S(50))
    grid.Paint = nil
    local bs = {}
    for k, e in ipairs(list) do
        local b = vgui.Create("SKButton", grid)
        b:SetLabel(e[1], SK.F(17, "B"))
        b:SetIcon(e[2])
        b.DoClick = e[3]
        b.active = e[4]
        bs[k] = b
    end
    grid.PerformLayout = function(_, w)
        local bw = floor((w - S(8)) / 2)
        for k, b in ipairs(bs) do
            b:SetPos(((k - 1) % 2) * (bw + S(8)), floor((k - 1) / 2) * S(50))
            b:SetSize(k == #bs and #bs % 2 == 1 and w or bw, S(42))
        end
    end
end

---------------------------------------------------------------- open / refresh

function LU.Open()
    local L = C.lobby
    if not L then SK.LobbyAct("hello") return end
    if L.phase == "results" then
        if SK.ResultsUI then SK.ResultsUI.Open() end
        return
    end
    if IsValid(LU.frame) then LU.frame:Remove() end
    local inMatch = L.phase == "match" or L.phase == "loading"
    local fr = vgui.Create("SKFrame")
    fr:SetSkinName(inMatch and "scroll" or "table")
    if inMatch then
        local n = #(C.factions or {})
        fr:SetSize(min(S(n > 8 and 980 or 760), ScrW() - S(20)), min(S(238 + 50 + 5 * 50 + 24) + (n > 8 and math.ceil(n / 2) or n) * S(46), ScrH() - S(20)))
        fr.dim = true
    else
        fr:SetSize(min(S(1560), ScrW() - S(24)), min(S(980), ScrH() - S(24)))
    end
    fr:Center()
    fr:MakePopup()
    fr:SetKeyboardInputEnabled(false)
    fr:SetHeading(inMatch and T("m_title") or T("l_title"), inMatch and game.GetMap() or (GetHostName() .. "  ·  " .. game.GetMap()))
    local body = vgui.Create("DPanel", fr)
    body:Dock(FILL)
    body.Paint = nil
    fr.body = body
    fr.inMatch = inMatch
    if not inMatch then
        -- how many realms this war is for, up where the banners hang
        local r = vgui.Create("DPanel", fr)
        r:SetSize(S(330), S(38))
        r:SetPos(fr:GetWide() - S(40 + 34 + 20 + 330), S(34))
        r.Paint = function(_, w, h)
            UI.Text(T("l_realms"), SK.F(18, "B"), w - S(160), h / 2, UI.SAND, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER, true)
        end
        local ch = vgui.Create("SKChoice", r)
        ch:Dock(RIGHT)
        ch:SetWide(S(150))
        ch.font = SK.F(19, "B")
        ch.OnChange = function(_, v) act("realms", {n = v}) end
        fr.realms = ch
    end
    LU.frame = fr
    if inMatch then fillMatch(fr, L) else fill(fr, L) end
    -- F1 closes it again
    fr.OnKeyCodePressed = function(s, key) if key == KEY_F1 then s:Close() end end
end

function LU.Refresh()
    local fr = LU.frame
    if not IsValid(fr) then return end
    local L = C.lobby
    local inMatch = L.phase == "match" or L.phase == "loading"
    if L.phase == "results" or inMatch ~= fr.inMatch then
        fr:Close()
        if L.phase == "lobby" then LU.Open() end
        return
    end
    if inMatch then fillMatch(fr, L) else fill(fr, L) end
end

-- one screen at a time: while the book or the settings are open the table waits behind them
hook.Add("Think", "Stockade_LobbyUI", function()
    local fr = LU.frame
    if not IsValid(fr) then return end
    local other = false
    for f in pairs(UI.open) do
        if IsValid(f) and f ~= fr and f:IsVisible() and not f.dim then other = true end
    end
    if fr:IsVisible() == other then fr:SetVisible(not other) end
end)

local seenFirst = false
hook.Add("StockadeLobby", "Stockade_LobbyUI", function(L, old)
    if not seenFirst then
        seenFirst = true
        -- just arrived: show the table unless a match is already running
        if L.phase == "lobby" then timer.Simple(0.5, LU.Open) end
        return
    end
    if old and old.phase ~= L.phase then
        if L.phase == "loading" or L.phase == "match" then
            -- the table and whatever lies on it go away at once: the loading screen takes over
            for f in pairs(UI.open) do if IsValid(f) then f:SetVisible(false) f:Close() end end
            if IsValid(LU.frame) then LU.frame:Remove() end
            if old.phase == "lobby" then SK.Snd.Play("start") end
        elseif L.phase == "lobby" and old.phase ~= "lobby" then
            if SK.ResultsUI then SK.ResultsUI.Close() end
            LU.Open()
        end
        return
    end
    LU.Refresh()
end)

---------------------------------------------------------------- the screens the F keys open

hook.Add("StockadeOpen", "Stockade_Router", function(which)
    if which == "lobby" then
        if IsValid(LU.frame) then LU.frame:Close() else LU.Open() end
    elseif which == "mode" then
        local L = C.lobby
        if L and L.phase == "match" then
            if C.mode == "walk" then SK.SetMode("command") else SK.SetMode("walk", SK.Cam.Cell()) end
        else
            LU.Open()
        end
    elseif which == "editor" then
        if SK.Editor then SK.Editor.Toggle() end
    elseif which == "settings" then
        if SK.Settings then SK.Settings.Open() end
    elseif which == "manual" then
        if SK.Manual then SK.Manual.Open() end
    end
end)

-- The F keys are answered right here and go no further: the game (or the server) would otherwise get the
-- same key and could open a window of its own behind ours.
local FKEY = {gm_showhelp = "lobby", gm_showteam = "mode", gm_showspare1 = "editor", gm_showspare2 = "settings"}
hook.Add("PlayerBindPress", "Stockade_FKeys", function(_, bind, down)
    local which = FKEY[string.lower(string.Trim(bind or ""))]
    if not which then return end
    if down then hook.Run("StockadeOpen", which) end
    return true
end)

-- the game's empty "Web Browser" window has been seen coming up with the match menu: it is closed on sight
local BROWSER = {webbrowser = true, ["web browser"] = true}
hook.Add("Think", "Stockade_NoBrowser", function()
    if not UI.AnyOpen() or (LU.nextLook or 0) > RealTime() then return end
    LU.nextLook = RealTime() + 0.1
    for _, p in ipairs(vgui.GetWorldPanel():GetChildren()) do
        if IsValid(p) and p:IsVisible() and not UI.open[p] then
            local name = string.lower(tostring(p:GetName() or ""))
            local title = p.GetTitle and string.lower(tostring(p:GetTitle() or "")) or ""
            if BROWSER[name] or BROWSER[title] then p:SetVisible(false) end
        end
    end
end)

-- in the lobby the commanders walk around; a small sign says where the table is
hook.Add("HUDPaint", "Stockade_LobbyHint", function()
    local L = C.lobby
    if not L or L.phase ~= "lobby" or UI.AnyOpen() or (SK.Editor and SK.Editor.open) then return end
    local n, total = 0, 0
    for _, s in ipairs(L.slots or {}) do
        if s.kind == "human" or s.kind == "ai" then n = n + 1 end
        if s.kind ~= "closed" then total = total + 1 end
    end
    local text = T("l_hint", n, total)
    local font = SK.F(19, "B")
    surface.SetFont(font)
    local w, h = surface.GetTextSize(text) + S(84), S(52)
    local x, y = floor(ScrW() / 2 - w / 2), S(14)
    UI.Plate(x, y, w, h)
    UI.Icon("i_flag", x + S(18), y + (h - S(28)) / 2, S(28))
    UI.Text(text, font, x + S(58), y + h / 2, UI.PAPER, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER, true)
end)
