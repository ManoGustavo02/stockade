-- Stockade: the commander's book. How to play, every unit, building and technology (numbers read from the game itself).
SK = SK or {}
SK.Manual = SK.Manual or {}
local MN = SK.Manual
local UI = SK.UI
local S = UI.S
local T = function(...) return SK.T(...) end
local max, min = math.max, math.min

MN.CHAPTERS = {"start", "economy", "trade", "buildings", "army", "techs", "walls", "wilds", "keys", "modes", "editor", "server"}

local function textBlock(parent, text, font, col)
    local p = vgui.Create("DPanel", parent)
    p:Dock(TOP)
    p:DockMargin(0, 0, 0, S(10))
    p.PerformLayout = function(s, w, h)
        if s.lw == w then return end
        s.lw = w
        s.lines = UI.Wrap(text, font, w - S(22))
        s:SetTall(#s.lines * S(26) + S(2))
    end
    p.Paint = function(s, w, h)
        for i, l in ipairs(s.lines or {}) do
            local bullet = string.sub(l, 1, 2) == "- "
            if bullet then
                UI.Text("•", font, S(2), (i - 1) * S(26), UI.RED)
                UI.Text(string.sub(l, 3), font, S(16), (i - 1) * S(26), col or UI.INK)
            else
                UI.Text(l, font, 0, (i - 1) * S(26), col or UI.INK)
            end
        end
    end
    p:SetTall(S(25))
    return p
end

local function costString(cost)
    local parts = {}
    for _, r in ipairs(SK.RES) do if cost[r] then parts[#parts + 1] = cost[r] .. " " .. T("r_" .. r) end end
    return table.concat(parts, ", ")
end

-- one entry with a portrait: name, cost, numbers, text
local function entry(parent, icon, name, lines, desc)
    local p = vgui.Create("DPanel", parent)
    p:Dock(TOP)
    p:DockMargin(0, 0, S(4), S(4))
    local pic = S(104)
    p.Paint = function(s, w, h)
        -- the portrait stands on the page itself, with its shadow, like a plate in an old book
        surface.SetDrawColor(120, 86, 48, 120)
        surface.DrawOutlinedRect(0, S(8), pic, pic, max(1, S(1)))
        surface.SetDrawColor(120, 86, 48, 26)
        surface.DrawRect(0, S(8), pic, pic)
        UI.Icon(icon, S(6), S(13), pic - S(12))
        local tx = pic + S(16)
        UI.Text(name, SK.F(23, "t"), tx, S(4), UI.INK, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
        local y = S(34)
        for _, l in ipairs(s.sl or {}) do
            UI.Text(l, SK.F(16, "B"), tx, y, UI.RED)
            y = y + S(22)
        end
        for _, l in ipairs(s.dl or {}) do
            UI.Text(l, SK.F(17), tx, y, UI.INK2)
            y = y + S(23)
        end
        UI.Rule(0, h - S(5), w, Color(120, 86, 48, 60))
    end
    p.PerformLayout = function(s, w, h)
        if s.lw == w then return end
        s.lw = w
        local room = w - pic - S(20)
        s.sl = {}
        for _, l in ipairs(lines) do for _, q in ipairs(UI.Wrap(l, SK.F(16, "B"), room)) do s.sl[#s.sl + 1] = q end end
        s.dl = UI.Wrap(desc or "", SK.F(17), room)
        s:SetTall(max(pic + S(22), S(34) + #s.sl * S(22) + #s.dl * S(23) + S(16)))
    end
    p:SetTall(S(120))
    return p
end

local function unitEntry(body, ut)
    local d = SK.Units[ut]
    local l1 = d.from and T("man_cost", costString(d.cost)) .. "   ·   " .. T("man_from", T("b_" .. d.from)) .. "   ·   " .. T("man_time", d.time)
        or (d.meat and T("s_meat", d.meat) or T("set_vic_king"))
    local l2 = d.atk > 0 and T("man_stats", d.hp, d.atk, d.arm[1], d.arm[2], d.range >= 1 and d.range or T("man_melee"), d.speed)
        or T("man_stats_p", d.hp, d.arm[1], d.arm[2], d.speed)
    if d.cargo then l2 = l2 .. "   ·   " .. T("man_cargo", d.cargo) end
    if d.range >= 1 and d.atk > 0 then l2 = l2 .. "   ·   " .. T("man_rate", d.cd) end
    local bonus = {}
    for cls, v in SortedPairs(d.bonus or {}) do bonus[#bonus + 1] = "+" .. v .. " " .. T("cls_" .. cls) end
    local lines = {l1, l2}
    if #bonus > 0 then lines[3] = T("s_bonus") .. " " .. table.concat(bonus, ", ") end
    entry(body, "p_" .. ut, T("u_" .. ut), lines, T("d_" .. ut))
end

local function buildingEntry(body, bt)
    local d = SK.Buildings[bt]
    local lines = {T("man_cost", costString(d.cost)) .. "   ·   " .. T("man_bhp", d.hp) .. "   ·   " .. T("man_size", d.w, d.h)}
    local extra = {}
    if d.need then extra[#extra + 1] = T("s_req", T("t_" .. d.need)) end
    if d.pop then extra[#extra + 1] = T("s_pop_add", d.pop) end
    if d.trains then
        local u = {}
        for _, t in ipairs(d.trains) do u[#u + 1] = T("u_" .. t) end
        extra[#extra + 1] = T("man_trains", table.concat(u, ", "))
    end
    if d.shoot then extra[#extra + 1] = T("s_shoots", d.shoot.atk, d.shoot.range) .. "   ·   " .. T("man_rate", d.shoot.cd) end
    if #extra > 0 then lines[2] = table.concat(extra, "   ·   ") end
    entry(body, "p_" .. bt, T("b_" .. bt) .. "  [" .. d.key .. "]", lines, T("d_" .. bt))
end

local function techEntry(body, t)
    local d = SK.Techs[t]
    local lines = {T("man_cost", costString(d.cost)) .. "   ·   " .. T("man_at", T("b_" .. d.at)) .. "   ·   " .. T("man_time", d.time)}
    if d.req then lines[2] = T("s_req", T("t_" .. d.req)) end
    entry(body, "t_" .. t, T("t_" .. t), lines, T("d_" .. t))
end

local function chapter(body, key)
    body:Clear()
    MN.text:Clear()
    local head = UI.Heading(MN.text, T("man_" .. key))
    head:Dock(TOP)
    head:DockMargin(0, 0, 0, S(8))
    textBlock(MN.text, T("man_" .. key .. "_body"), SK.F(18))
    if key == "army" or key == "wilds" then
        if key == "wilds" then entry(body, "p_hall", T("b_hall"), {T("s_pop_add", SK.Buildings.hall.pop)}, T("d_hall")) end
        for _, ut in ipairs(SK.UnitList) do
          if (SK.Units[ut].beast or false) == (key == "wilds") then unitEntry(body, ut) end
        end
    elseif key == "buildings" or key == "walls" then
        for _, bt in ipairs(SK.BuildingList) do
            local d = SK.Buildings[bt]
            local isWall = d.wall or d.gate or bt == "tower"
            if (key == "walls") == isWall and not d.hall then
                buildingEntry(body, bt)
            end
        end
    elseif key == "techs" then
        for _, t in ipairs(SK.TechList) do
            techEntry(body, t)
        end
    elseif key == "trade" then
        buildingEntry(body, "market")
        unitEntry(body, "cart")
        techEntry(body, "coinage")
        techEntry(body, "guild")
        buildingEntry(body, "road")
        buildingEntry(body, "bridge")
    elseif key == "economy" then
        for _, n in ipairs(SK.NodeList) do
            local d = SK.Nodes[n]
            entry(body, "i_" .. d.res, T("nd_" .. n), {T("man_node", d.amt, T("r_" .. d.res))}, T("d_nd_" .. n))
        end
    elseif key == "keys" then
        local keys = {
            {"LMB", "k_select"}, {T("k_drag"), "k_box"}, {"Shift + LMB", "k_add"}, {T("k_double"), "k_same"},
            {"RMB", "k_order"}, {"Shift + RMB", "k_queue"}, {"Alt + LMB", "k_line"}, {"Ctrl + RMB / Z", "k_amove"}, {"X", "k_stop"},
            {"B / V", "k_menus"}, {"C / F / G", "k_forms"}, {"U", "k_unload"}, {"R", "k_rotate"}, {"Ctrl + 1-9", "k_group_set"}, {"1-9", "k_group"},
            {".", "k_idle"}, {"Home", "k_home"}, {T("k_space"), "k_alert"}, {"Delete", "k_delete"},
            {"WASD / " .. T("k_arrows"), "k_pan"}, {"Q / E", "k_turn"}, {T("k_wheel"), "k_zoom"}, {T("k_mmb"), "k_dragcam"},
            {"Esc", "k_esc"}, {"F1", "k_f1"}, {"F2", "k_f2"}, {"F3", "k_f3"}, {"F4", "k_f4"}, {"F7", "k_f7"},
        }
        local list = vgui.Create("DPanel", body)
        list:Dock(TOP)
        local x0, f = S(176), SK.F(17)
        list.PerformLayout = function(s, w)
            if s.lw == w then return end
            s.lw = w
            local y = 0
            for _, k in ipairs(keys) do
                k.l = UI.Wrap(T(k[2]), f, w - x0 - S(8))
                k.y, k.h = y, #k.l * S(23) + S(9)
                y = y + k.h
            end
            s:SetTall(y + S(6))
        end
        list.Paint = function(s, w, h)
            for i, k in ipairs(keys) do
                if k.l then
                    if i % 2 == 0 then
                        surface.SetDrawColor(120, 90, 50, 30)
                        surface.DrawRect(0, k.y, w, k.h)
                    end
                    UI.Text(UI.Fit(k[1], SK.F(17, "B"), x0 - S(14)), SK.F(17, "B"), S(8), k.y + S(4), UI.RED)
                    for n, l in ipairs(k.l) do UI.Text(l, f, x0, k.y + S(4) + (n - 1) * S(23), UI.INK) end
                end
            end
        end
    end
end

-- chapters without plates fill the right page with one big drawing
local FULL = {start = 0, modes = 1, editor = 2, server = 3}

function MN.Open(which)
    if IsValid(MN.frame) then
        MN.frame:Close()
        if not which then return end
    end
    local fr = vgui.Create("SKFrame")
    fr:SetSkinName("book")
    local w = min(S(1380), ScrW() - S(190))
    fr:SetSize(w, min(S(920), ScrH() - S(24)))
    fr:Center()
    fr:MakePopup()
    fr:SetKeyboardInputEnabled(false)
    fr:SetHeading(T("man_title"), "Stockade " .. (SK.Version or ""))
    MN.frame = fr
    -- left page: the words; right page: the plates
    local left = UI.Scroll(fr)
    local right = UI.Scroll(fr)
    MN.text = left
    local old = fr.PerformLayout
    fr.PerformLayout = function(s, fw, fh)
        old(s, fw, fh)
        local pw = fw / 2 - S(74) - S(46)
        left:SetPos(S(80), S(104))
        left:SetSize(pw, fh - S(104) - S(66))
        right:SetPos(fw / 2 + S(44), S(70))
        right:SetSize(pw, fh - S(70) - S(66))
    end
    local cur
    local paint = fr.Paint
    fr.Paint = function(s, fw, fh)
        paint(s, fw, fh)
        local big = FULL[cur]
        if big then
            -- a plate drawn for the whole page (plates.png: four pictures in a row)
            local z = min(S(560), fw * 0.4)
            surface.SetMaterial(UI.Pic("stockade/plates.png"))
            surface.SetDrawColor(255, 255, 255, 255)
            surface.DrawTexturedRectUV(math.floor(fw * 0.748 - z / 2), math.floor(fh * 0.5 - z / 2), math.floor(z), math.floor(z), big / 4, 0, (big + 1) / 4, 1)
        end
    end
    -- ribbons sticking out of the right edge of the book, one per chapter
    local tabs = {}
    local tw, th = S(222), S(42)
    local function open(key)
        cur = key
        MN.last = key
        chapter(right, key)
        left:GetVBar():SetScroll(0)
        right:GetVBar():SetScroll(0)
    end
    local bar = vgui.Create("DPanel")
    bar:SetSize(tw, #MN.CHAPTERS * (th + S(5)))
    bar.Paint = nil
    bar:MakePopup()
    bar:SetKeyboardInputEnabled(false)
    bar.Think = function(s)
        if not IsValid(fr) then s:Remove() return end
        local x, y = fr:GetPos()
        s:SetPos(x + fr:GetWide() - S(14), y + S(54))
        s:SetAlpha(fr:GetAlpha())
        if not fr:IsVisible() then s:SetVisible(false) end
    end
    fr.OnRemove = function(s) UI.open[s] = nil if IsValid(bar) then bar:Remove() end end
    fr:SetPos((ScrW() - w - tw + S(24)) / 2, (ScrH() - fr:GetTall()) / 2)
    local RED, DIM = Color(168, 52, 40), Color(122, 92, 62)
    for k, key in ipairs(MN.CHAPTERS) do
        local b = vgui.Create("DButton", bar)
        b:SetText("")
        b:SetPos(0, (k - 1) * (th + S(5)))
        b:SetSize(tw, th)
        b.out = 0
        b.Paint = function(s, bw, bh)
            local on = cur == key
            s.out = Lerp(min(1, FrameTime() * 14), s.out, (on or s:IsHovered()) and 1 or 0)
            local ww = bw - S(34) * (1 - s.out)
            UI.Part("ribbon", -S(20), 0, ww + S(20), bh, 0, 0, 256, 64, on and RED or DIM)
            UI.Text(UI.Fit(T("man_" .. key), SK.F(17, "B"), ww - S(38)), SK.F(17, "B"), S(14), bh / 2, UI.PAPER, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER, true)
        end
        b.DoClick = function() SK.Snd.Play("click", 0.7) open(key) end
        b.OnCursorEntered = function() SK.Snd.Play("hover", 0.35) end
        tabs[key] = b
    end
    open(which or MN.last or "start")
end
