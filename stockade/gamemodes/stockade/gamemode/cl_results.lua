-- Stockade: after the battle. Who won, what everyone did, and how the match went over time.
SK = SK or {}
SK.ResultsUI = SK.ResultsUI or {}
local R = SK.ResultsUI
local C = SK.C
local UI = SK.UI
local S = UI.S
local T = function(...) return SK.T(...) end
local floor, max, min = math.floor, math.max, math.min

local COLS = {
    {"score", function(F) return F.score or 0 end},
    {"gathered", function(F) local g, n = F.stats.gathered or {}, 0 for _, r in ipairs(SK.RES) do n = n + (g[r] or 0) end return floor(n) end},
    {"trained", function(F) return F.stats.trained or 0 end},
    {"kills", function(F) return F.stats.kills or 0 end},
    {"lost", function(F) return F.stats.lost or 0 end},
    {"built", function(F) return F.stats.built or 0 end},
    {"razed", function(F) return F.stats.razed or 0 end},
    {"techs", function(F) return F.stats.techs or 0 end},
}

local function nameOf(F) return F and (F.realm or F.name) or "?" end

local function won(d, idx)
    for _, w in ipairs(d.winners or {}) do if w == idx then return true end end
    return false
end

local function myIndex(d)
    local sid = LocalPlayer():SteamID64()
    for i, F in ipairs(d.factions or {}) do if F.sid == sid then return i end end
    return nil
end

-- line graph of one series over the match
local function graph(parent, d)
    local p = vgui.Create("DPanel", parent)
    p.series = 2 -- 2 score, 3 army, 4 population
    p.Paint = function(s, w, h)
        UI.Wood(0, 0, w, h)
        local pad = S(18)
        local gx, gy, gw, gh = pad + S(30), pad, w - pad * 2 - S(30), h - pad * 2 - S(18)
        local maxT, maxV = max(60, d.t or 60), 1
        for _, F in ipairs(d.factions) do
            for _, e in ipairs(F.stats.timeline or {}) do maxV = max(maxV, e[s.series] or 0) end
        end
        -- grid
        surface.SetDrawColor(255, 240, 200, 25)
        for k = 0, 4 do
            local yy = gy + gh - gh * k / 4
            surface.DrawLine(gx, yy, gx + gw, yy)
            UI.Text(tostring(floor(maxV * k / 4)), SK.F(13), gx - S(6), yy, Color(200, 180, 140), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
        end
        local steps = max(1, floor(maxT / 300))
        for k = 0, steps do
            local tt = maxT * k / steps
            local xx = gx + gw * k / steps
            UI.Text(SK.HUD.Clock(tt), SK.F(13), xx, gy + gh + S(4), Color(200, 180, 140), TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)
        end
        -- lines, thick
        for _, F in ipairs(d.factions) do
            local c = SK.COLORS[F.col] or {200, 200, 200}
            local tl = F.stats.timeline or {}
            local px, py = gx, gy + gh
            for _, e in ipairs(tl) do
                local x = gx + gw * (e[1] / maxT)
                local y = gy + gh - gh * ((e[s.series] or 0) / maxV)
                for o = -1, 1 do
                    surface.SetDrawColor(20, 12, 6, 200)
                    surface.DrawLine(px, py + o + 1, x, y + o + 1)
                end
                for o = -1, 1 do
                    surface.SetDrawColor(c[1], c[2], c[3])
                    surface.DrawLine(px, py + o, x, y + o)
                end
                px, py = x, y
            end
        end
        if #(d.factions[1] and d.factions[1].stats.timeline or {}) == 0 then
            UI.Text(T("r_short"), SK.F(16), w / 2, h / 2, Color(210, 190, 150), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end
    end
    return p
end

function R.Close()
    if IsValid(R.frame) then R.frame:Remove() end
end

function R.Open()
    local d = C.results
    if not d then return end
    R.Close()
    local fr = vgui.Create("SKFrame")
    fr:SetSize(min(S(1220), ScrW() - S(20)), min(S(#d.factions > 8 and 1030 or 860), ScrH() - S(20)))
    fr.dim = true
    fr:Center()
    fr:MakePopup()
    fr:SetKeyboardInputEnabled(false)
    R.frame = fr
    local me = myIndex(d)
    local title
    if #(d.winners or {}) == 0 then title = T("r_draw")
    elseif me and won(d, me) then title = T("r_victory")
    elseif me then title = T("r_defeat")
    else
        local names = {}
        for _, w in ipairs(d.winners) do names[#names + 1] = nameOf(d.factions[w]) end
        title = T("r_won", table.concat(names, ", "))
    end
    -- the outcome on a ribbon across the top of the frame
    local ribbon = Color(96, 92, 86)
    if #(d.winners or {}) > 0 then
        if me then ribbon = won(d, me) and Color(62, 112, 54) or Color(150, 42, 32)
        else local c = SK.COLORS[(d.factions[d.winners[1]] or {}).col or 1] ribbon = Color(c[1], c[2], c[3]) end
    end
    fr:DockPadding(S(44), S(142), S(44), S(38))
    local paint = fr.Paint
    fr.Paint = function(s, w, h)
        fr.title, fr.sub = "", nil
        if s.dim then
            local x, y = s:LocalToScreen(0, 0)
            DisableClipping(true)
            surface.SetDrawColor(8, 6, 4, 170)
            surface.DrawRect(-x, -y, ScrW(), ScrH())
            DisableClipping(false)
        end
        UI.Window(0, 0, w, h)
        local f = SK.F(46, "t")
        surface.SetFont(f)
        local rw = math.Clamp(surface.GetTextSize(title) + S(190), S(460), w - S(140))
        UI.Ribbon(w / 2 - rw / 2, S(26), rw, S(76), ribbon)
        UI.Text(UI.Fit(title, f, rw - S(110)), f, w / 2, S(62), UI.PAPER, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, true)
        UI.Text(T("r_sub", SK.HUD.Clock(d.t or 0), d.map or game.GetMap()) .. "   ·   " .. T("set_vic_" .. (C.set and C.set.victory or "conquest")), SK.F(17), w / 2, S(118), UI.INK2, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end
    -- foot
    local foot = vgui.Create("DPanel", fr)
    foot:Dock(BOTTOM)
    foot:SetTall(S(44))
    foot:DockMargin(0, S(12), 0, 0)
    foot.Paint = function(p, w, h)
        if d.reason == "host" then UI.Text(T("r_stopped"), SK.F(15), 0, h / 2, UI.INK2, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER) end
    end
    local you = SK.You()
    local back = vgui.Create("SKButton", foot)
    back:Dock(RIGHT)
    back:SetWide(S(290))
    back:SetLabel(T("r_back"), SK.F(17, "B"))
    back:SetIcon("i_flag")
    back:SetDisabled(not you.host)
    back.DoClick = function() SK.LobbyAct("back") end
    local close = vgui.Create("SKButton", foot)
    close:Dock(RIGHT)
    close:DockMargin(0, 0, S(8), 0)
    close:SetWide(S(170))
    close:SetLabel(T("r_close"), SK.F(17, "B"))
    close.DoClick = function() fr:Close() end
    -- table
    local tbl = vgui.Create("DPanel", fr)
    tbl:Dock(TOP)
    local slim = #d.factions > 8      -- a long list keeps one line each, so the graph still fits
    local rowH = S(slim and 27 or 46)
    tbl:SetTall(S(36) + rowH * #d.factions)
    local order = {}
    for i, F in ipairs(d.factions) do order[#order + 1] = i end
    table.sort(order, function(a, b)
        local wa, wb = won(d, a), won(d, b)
        if wa ~= wb then return wa end
        return (d.factions[a].score or 0) > (d.factions[b].score or 0)
    end)
    tbl.Paint = function(p, w, h)
        local nameW = math.min(S(330), w * 0.3)
        local cw = (w - nameW) / #COLS
        for k, c in ipairs(COLS) do
            UI.Text(UI.Fit(T("r_col_" .. c[1]), SK.F(15, "B"), cw - S(4)), SK.F(15, "B"), nameW + cw * (k - 0.5), S(14), UI.INK2, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end
        local best = {}
        for k, c in ipairs(COLS) do
            best[k] = 0
            for _, F in ipairs(d.factions) do best[k] = max(best[k], c[2](F)) end
        end
        for r, i in ipairs(order) do
            local F = d.factions[i]
            local y = S(30) + (r - 1) * rowH
            local col = SK.COLORS[F.col] or {200, 200, 200}
            if i == me then
                surface.SetDrawColor(196, 150, 60, 46)
                surface.DrawRect(0, y, w, rowH)
            end
            UI.Rule(0, y + rowH - 1, w, Color(120, 86, 48, 80))
            local sl = rowH - S(6)
            UI.Icon("seal", S(4), y + S(3), sl, Color(col[1], col[2], col[3]), F.col)
            UI.Icon(won(d, i) and "i_crown" or (F.alive and "i_flag" or "i_skull"), S(4) + sl * 0.24, y + S(3) + sl * 0.24, sl * 0.52)
            local who = F.kind == "ai" and T("l_ai", T("ai_" .. (F.ai or "normal"))) or T("l_human")
            if i == me then who = T("l_you") elseif F.realm and F.kind ~= "ai" then who = F.name or who end
            UI.Text(UI.Fit(nameOf(F), SK.F(19, "B"), nameW - S(60)), SK.F(19, "B"), S(52), y + rowH / 2 - (slim and 0 or S(9)), UI.INK, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            if not slim then UI.Text(UI.Fit(who .. ((F.diedAt or -1) >= 0 and (" · " .. T("r_fell", SK.HUD.Clock(F.diedAt))) or ""), SK.F(15), nameW - S(60)), SK.F(15), S(52),
                y + rowH / 2 + S(11), UI.INK2, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER) end
            for k, c in ipairs(COLS) do
                local v = c[2](F)
                local top = v == best[k] and v > 0
                UI.Text(tostring(v), SK.F(19, top and "B" or "b"), nameW + cw * (k - 0.5), y + rowH / 2, top and UI.RED or UI.INK, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            end
        end
    end
    -- graph and its switches
    local gh = UI.Heading(fr, T("r_timeline"))
    gh:Dock(TOP)
    gh:DockMargin(0, S(12), 0, S(4))
    local sw = vgui.Create("DPanel", fr)
    sw:Dock(TOP)
    sw:SetTall(S(34))
    sw:DockMargin(0, 0, 0, S(6))
    sw.Paint = nil
    local g = graph(fr, d)
    g:Dock(FILL)
    local btns = {}
    for k, key in ipairs({"score", "army", "pop"}) do
        local b = vgui.Create("SKButton", sw)
        b:Dock(LEFT)
        b:DockMargin(0, 0, S(6), 0)
        b:SetWide(S(150))
        b:SetLabel(T("r_g_" .. key), SK.F(16, "B"))
        b.active = k == 1
        b.DoClick = function()
            g.series = k + 1
            for _, o in ipairs(btns) do o.active = false end
            b.active = true
        end
        btns[k] = b
    end
end

hook.Add("StockadeResults", "Stockade_Results", function(d)
    local me = myIndex(d)
    if me and won(d, me) then SK.Snd.Play("victory") elseif me then SK.Snd.Play("defeat") end
    if SK.LobbyUI and IsValid(SK.LobbyUI.frame) then SK.LobbyUI.frame:Close() end
    timer.Simple(me and 1.5 or 0.5, R.Open)
end)
