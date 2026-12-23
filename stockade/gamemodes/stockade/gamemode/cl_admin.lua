-- Stockade: the server's staff. Nothing here replaces an admin addon: it finds the one that is running
-- (Praetor, SAM or ULX) and hands it the job, with its own permissions, logs and messages.
-- With none installed, admins still get the four things a match cannot do without.
SK = SK or {}
SK.Admin = SK.Admin or {}
local AD = SK.Admin
local UI = SK.UI
local C = SK.C
local S = UI.S
local T = function(...) return SK.T(...) end

-- id, icon, needs a reason or a time
AD.ACTIONS = {
    {"goto", "i_goto"}, {"bring", "i_bring"}, {"return", "i_undo"}, {"spectate", "i_eye"}, {"freeze", "i_freeze"},
    {"mute", "i_chat"}, {"gag", "i_mute"}, {"kick", "i_kick", true}, {"ban", "i_ban", true},
}
-- actions with an opposite, and how to tell which way they stand now
local TOGGLE = {freeze = "unfreeze", mute = "unmute", gag = "ungag"}
local STATE = {freeze = "pr_frozen", mute = "pr_muted", gag = "pr_gagged"}

local SYS = {}

SYS.Praetor = {
    can = function(id) return Praetor.CanRunId(id) end,
    run = function(id, ply, big)
        local sid = ply:SteamID64()
        -- its own window asks for the reason and the time
        if (big or id == "mute" or id == "gag") and Praetor.RunDialog then Praetor.RunDialog(id, sid) return end
        Praetor.RunCmd(id, {sid})
    end,
    open = function() Praetor.OpenMenu() end,
    asks = true,
}

SYS.SAM = {
    can = function(id) return LocalPlayer():HasPermission(id) end,
    run = function(id, ply, _, time, reason)
        if id == "ban" then RunConsoleCommand("sam", "ban", ply:SteamID(), tostring(time or 60), reason or "")
        elseif id == "kick" then RunConsoleCommand("sam", "kick", ply:SteamID(), reason or "")
        else RunConsoleCommand("sam", id, ply:SteamID()) end
    end,
    open = function() RunConsoleCommand("sam", "menu") end,
}

SYS.ULX = {
    can = function(id)
        local ply = LocalPlayer()
        return ply.query and ply:query("ulx " .. id) or false
    end,
    run = function(id, ply, _, time, reason)
        local who = "$" .. ply:SteamID()
        if id == "ban" then RunConsoleCommand("ulx", "ban", who, tostring(time or 60), reason or "")
        elseif id == "kick" then RunConsoleCommand("ulx", "kick", who, reason or "")
        else RunConsoleCommand("ulx", id, who) end
    end,
    open = function() RunConsoleCommand("ulx", "menu") end,
}

-- no admin addon at all: the gamemode's own short arm, for the game's admins
local OWN = {["goto"] = true, bring = true, freeze = true, kick = true}
SYS.groups = {
    can = function(id) return OWN[id] and LocalPlayer():IsAdmin() or false end,
    run = function(id, ply, _, _, reason)
        net.Start("sk_admin")
        net.WriteString(id)
        net.WriteEntity(ply)
        net.WriteString(reason or "")
        net.SendToServer()
    end,
}
SYS.CAMI = SYS.groups

function AD.System()
    local n = SK.PermSystem()
    return SYS[n] or SYS.groups, n
end

function AD.SystemName()
    local _, n = AD.System()
    return (n == "groups" or n == "CAMI") and T("ad_own") or n
end

function AD.Can(id)
    local ok, res = pcall(AD.System().can, id)
    return ok and res and true or false
end

local staffAt, staff = 0, false
function AD.IsStaff()
    if RealTime() > staffAt then
        staffAt = RealTime() + 2
        staff = false
        for _, a in ipairs(AD.ACTIONS) do if AD.Can(a[1]) then staff = true break end end
    end
    return staff
end

local function isOn(id, ply)
    if id == "freeze" and ply:IsFrozen() then return true end
    return STATE[id] and ply:GetNW2Bool(STATE[id]) or false
end

-- time and reason, for the addons that do not ask by themselves
local function ask(id, ply)
    local sys = AD.System()
    local fr = vgui.Create("SKFrame")
    fr:SetSize(S(520), S(id == "ban" and 290 or 236))
    fr:Center()
    fr:MakePopup()
    fr.dim = true
    fr:SetHeading(T("ad_" .. id), SK.Nick(ply))
    local time = 60
    if id == "ban" then
        local r = vgui.Create("DPanel", fr)
        r:Dock(TOP)
        r:SetTall(S(38))
        r:DockMargin(0, 0, 0, S(10))
        r.Paint = function(_, w, h) UI.Text(T("ad_time"), SK.F(18), 0, h / 2, UI.INK, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER) end
        local ch = vgui.Create("SKChoice", r)
        ch:Dock(RIGHT)
        ch:SetWide(S(240))
        local o = {}
        for _, v in ipairs({30, 60, 180, 720, 1440, 4320, 10080, 43200, 0}) do o[#o + 1] = {v, T("ad_t_" .. v)} end
        ch:SetOptions(o, 60)
        ch.OnChange = function(_, v) time = v end
    end
    local e = vgui.Create("SKEntry", fr)
    e:Dock(TOP)
    e:SetTall(S(38))
    e.hint = T("ad_reason")
    local foot = vgui.Create("DPanel", fr)
    foot:Dock(BOTTOM)
    foot:SetTall(S(42))
    foot.Paint = nil
    local go = vgui.Create("SKButton", foot)
    go:Dock(RIGHT)
    go:SetWide(S(180))
    go:SetLabel(T("ad_" .. id), SK.F(17, "B"))
    go:SetIcon(id == "ban" and "i_ban" or "i_kick")
    go.DoClick = function()
        if IsValid(ply) then sys.run(id, ply, true, time, string.sub(string.Trim(e:GetText() or ""), 1, 120)) end
        fr:Close()
    end
    e.OnEnter = go.DoClick
end

function AD.Run(id, ply)
    if not IsValid(ply) then return end
    local sys = AD.System()
    local big
    for _, a in ipairs(AD.ACTIONS) do if a[1] == id then big = a[3] end end
    if big and not sys.asks then ask(id, ply) return end
    if TOGGLE[id] and isOn(id, ply) and sys ~= SYS.groups then id = TOGGLE[id] end
    sys.run(id, ply, big)
end

---------------------------------------------------------------- the staff's page

-- A sheet with everyone on the server: what they rule, and what this member of the staff may do about it.
function AD.Open()
    if IsValid(AD.frame) then AD.frame:Close() return end
    local sys, name = AD.System()
    local fr = vgui.Create("SKFrame")
    AD.frame = fr
    fr:SetSkinName("ledger")
    fr:SetSize(math.min(S(860), ScrW() - S(20)), math.Clamp(S(230) + #player.GetHumans() * S(62), S(420), ScrH() - S(20)))
    fr:Center()
    fr:MakePopup()
    fr:SetKeyboardInputEnabled(false)
    fr:SetHeading(T("ad_title"), AD.SystemName())
    if sys.open then
        local foot = vgui.Create("DPanel", fr)
        foot:Dock(BOTTOM)
        foot:SetTall(S(44))
        foot:DockMargin(S(14), S(10), S(14), S(6))
        foot.Paint = nil
        local b = vgui.Create("SKButton", foot)
        b:Dock(RIGHT)
        b:SetWide(S(260))
        b:SetIcon("i_staff")
        b:SetLabel(T("ad_open", name), SK.F(17, "B"))
        b.DoClick = function() fr:Close() sys.open() end
    end
    local list = UI.Scroll(fr)
    list:Dock(FILL)
    list:DockMargin(S(14), S(4), S(14), 0)
    local function fill()
        list:Clear()
        for _, p in ipairs(player.GetHumans()) do
            local row = vgui.Create("DPanel", list)
            row:Dock(TOP)
            row:SetTall(S(62))
            local F, fi
            for i, f in ipairs(C.factions or {}) do if f.sid ~= "" and f.sid == p:SteamID64() then F, fi = f, i end end
            row.Paint = function(_, w, h)
                if not IsValid(p) then return end
                UI.Rule(0, h - 1, w, Color(120, 86, 48, 80))
                UI.Text(UI.Fit(SK.Nick(p), SK.F(19, "B"), S(220)), SK.F(19, "B"), S(56), h / 2 - S(10), UI.INK, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
                local sub = F and (F.realm or F.name) or T("sb_watching")
                UI.Text(UI.Fit(sub .. "  ·  " .. p:Ping() .. " ms", SK.F(15), S(220)), SK.F(15), S(56), h / 2 + S(12), UI.INK2, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
                if F then
                    local c = SK.COLORS[F.col]
                    surface.SetDrawColor(c[1], c[2], c[3])
                    surface.DrawRect(0, S(9), S(4), h - S(18))
                end
            end
            local av = vgui.Create("AvatarImage", row)
            av:SetPos(S(10), S(12))
            av:SetSize(S(38), S(38))
            av:SetPlayer(p, 64)
            for k = #AD.ACTIONS, 1, -1 do
                local a = AD.ACTIONS[k]
                if AD.Can(a[1]) and not (p == LocalPlayer() and a[1] ~= "return") then
                    local b = vgui.Create("SKButton", row)
                    b:Dock(RIGHT)
                    b:DockMargin(S(5), S(11), 0, S(11))
                    b:SetWide(S(40))
                    b:SetLabel("")
                    b:SetIcon(a[2])
                    b.Think = function(s)
                        if not IsValid(p) then return end
                        s.active = isOn(a[1], p)
                        s:SetHelp(T("ad_" .. (s.active and TOGGLE[a[1]] or a[1])), T("ad_" .. a[1] .. "_d"))
                    end
                    b.DoClick = function() AD.Run(a[1], p) end
                end
            end
        end
    end
    fill()
    local n = #player.GetHumans()
    fr.Think = function(s)
        baseclass.Get("SKFrame").Think(s)
        if #player.GetHumans() ~= n then n = #player.GetHumans() fill() end
    end
end
