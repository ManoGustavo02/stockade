-- Stockade: who is talking. The game's own list sits in the lower right corner, right over the orders of the
-- selected troops, so here it lives on the left, under the seal of the realm, out of the way of anything you click.
SK = SK or {}
local floor, min, max = math.floor, math.min, math.max
local UI = SK.UI
local S = UI.S

local talking = {}   -- player -> {since, fade}
local list

function GM:PlayerStartVoice(ply)
    if not IsValid(ply) then return end
    local t = talking[ply]
    if t then t.out = nil else talking[ply] = {since = RealTime()} end
end

function GM:PlayerEndVoice(ply)
    local t = talking[ply]
    if t then t.out = RealTime() end
end

-- the stock list is never shown while Stockade runs
local function hideStock()
    if IsValid(g_VoicePanelList) and g_VoicePanelList:IsVisible() then g_VoicePanelList:SetVisible(false) end
end

local ROW, AV = 40, 30

local function build()
    if IsValid(list) then return list end
    list = vgui.Create("DPanel")
    list:SetMouseInputEnabled(false)
    list:SetKeyboardInputEnabled(false)
    list:ParentToHUD()
    list.rows = {}
    list.Paint = nil
    return list
end

local function row(ply)
    local r = list.rows[ply]
    if IsValid(r) then return r end
    r = vgui.Create("DPanel", list)
    r:SetMouseInputEnabled(false)
    r.ply = ply
    r.av = vgui.Create("AvatarImage", r)
    r.av:SetPlayer(ply, 64)
    r.av:SetMouseInputEnabled(false)
    r.Paint = function(p, w, h)
        local pl = p.ply
        if not IsValid(pl) then return end
        local a = p.alpha or 1
        surface.SetAlphaMultiplier(a)
        UI.Plate(0, 0, w, h)
        -- the cloth of the realm he plays for, down the left edge
        local col = SK.ColourOf and SK.ColourOf(pl)
        local c = SK.COLORS[col or 7] or {200, 200, 200}
        surface.SetDrawColor(c[1], c[2], c[3], 255)
        surface.DrawRect(S(4), S(5), S(4), h - S(10))
        local x = S(12) + S(AV) + S(8)
        -- the voice itself: three small bars that move with how loud he speaks
        local v = min(1, (pl:VoiceVolume() or 0) * 2.2)
        local bw, gap = S(3), S(2)
        local bx = w - S(10) - bw * 3 - gap * 2
        for k = 1, 3 do
            local lv = max(0.18, min(1, v * (1.25 - k * 0.18) + math.sin(RealTime() * (9 + k * 3)) * 0.08 * v))
            local bh = floor((h - S(16)) * lv)
            surface.SetDrawColor(232, 196, 112, 255)
            surface.DrawRect(bx + (k - 1) * (bw + gap), h - S(8) - bh, bw, bh)
        end
        local name = SK.Nick(pl)
        UI.Text(UI.Fit(name, SK.F(17, "B"), bx - x - S(6)), SK.F(17, "B"), x, h / 2, UI.PAPER, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER, true)
        surface.SetAlphaMultiplier(1)
    end
    list.rows[ply] = r
    return r
end

-- under the seal of the realm, the same corner in every view
local function top() return SK.HUD and SK.HUD.leftY or S(70) end

hook.Add("Think", "Stockade_Voice", function()
    hideStock()
    local now = RealTime()
    local order = {}
    for ply, t in pairs(talking) do
        if not IsValid(ply) or (t.out and now - t.out > 0.35) then
            talking[ply] = nil
            if list and IsValid(list.rows[ply]) then list.rows[ply]:Remove() list.rows[ply] = nil end
        else
            order[#order + 1] = ply
        end
    end
    if #order == 0 then
        if IsValid(list) then list:SetVisible(false) end
        return
    end
    build()
    list:SetVisible(true)
    table.sort(order, function(a, b) return talking[a].since < talking[b].since end)
    local w, h = S(250), S(ROW)
    local n = min(#order, 8)
    list:SetPos(S(14), top())
    list:SetSize(w, n * (h + S(4)))
    for k = 1, #order do
        local ply = order[k]
        local r = row(ply)
        if k > n then r:SetVisible(false) else
            r:SetVisible(true)
            r:SetPos(0, (k - 1) * (h + S(4)))
            r:SetSize(w, h)
            r.av:SetPos(S(12), (h - S(AV)) / 2)
            r.av:SetSize(S(AV), S(AV))
            local t = talking[ply]
            r.alpha = t.out and max(0, 1 - (now - t.out) / 0.35) or min(1, (now - t.since) / 0.12)
            r.av:SetAlpha(r.alpha * 255)
        end
    end
end)
