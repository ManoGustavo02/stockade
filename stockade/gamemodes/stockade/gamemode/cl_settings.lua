-- Stockade: settings. Your own preferences for everyone; server rules and permissions for those allowed.
SK = SK or {}
SK.Settings = SK.Settings or {}
local ST = SK.Settings
local C = SK.C
local UI = SK.UI
local S = UI.S
local T = function(...) return SK.T(...) end

local RANKS = {{"user", ""}, {"admin", ""}, {"superadmin", ""}}

local function row(parent, label, wide, build, help)
    local r = vgui.Create("DPanel", parent)
    r:Dock(TOP)
    r:SetTall(S(38))
    r:DockMargin(0, 0, S(6), S(5))
    r.Paint = function(p, w, h)
        UI.Text(label, SK.F(18), 0, h / 2, UI.INK, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    end
    local holder = vgui.Create("DPanel", r)
    holder:Dock(RIGHT)
    holder:SetWide(S(250))
    holder:DockMargin(0, S(1), 0, S(1))
    holder.Paint = nil
    build(holder)
    return r
end

local function note(parent, text, col)
    local p = UI.Note(parent, text, 16, col or UI.INK2)
    p:Dock(TOP)
    p:DockMargin(0, 0, S(6), S(10))
    return p
end

local function check(parent, label, on, fn)
    local c = vgui.Create("SKCheck", parent)
    c:Dock(TOP)
    c:SetTall(S(34))
    c:DockMargin(0, 0, S(6), S(3))
    c.font = SK.F(18)
    c:SetLabel(label)
    c:SetOn(on)
    c.OnChange = function(_, v) fn(v) end
    return c
end

local function heading(body, key)
    local h = UI.Heading(body, T(key))
    h:Dock(TOP)
    h:DockMargin(0, 0, S(6), S(8))
end

---------------------------------------------------------------- yours

local function personal(body)
    heading(body, "cfg_personal")
    check(body, T("cfg_edgescroll"), GetConVar("stockade_edgescroll"):GetBool(), function(v)
        RunConsoleCommand("stockade_edgescroll", v and "1" or "0")
    end)
    check(body, T("cfg_invertdrag"), GetConVar("stockade_invertdrag"):GetBool(), function(v)
        RunConsoleCommand("stockade_invertdrag", v and "1" or "0")
    end)
    check(body, T("cfg_blood"), GetConVar("stockade_blood"):GetBool(), function(v)
        RunConsoleCommand("stockade_blood", v and "1" or "0")
    end)
    local speeds = {{"0.5", "50%"}, {"0.75", "75%"}, {"1", "100%"}, {"1.25", "125%"}, {"1.5", "150%"}, {"2", "200%"}}
    row(body, T("cfg_camspeed"), S(200), function(hd)
        local ch = vgui.Create("SKChoice", hd)
        ch:Dock(FILL)
        local cur = GetConVar("stockade_camspeed"):GetString()
        local best = "1"
        for _, o in ipairs(speeds) do if math.abs(tonumber(o[1]) - (tonumber(cur) or 1)) < 0.01 then best = o[1] end end
        ch:SetOptions(speeds, best)
        ch.OnChange = function(_, v) RunConsoleCommand("stockade_camspeed", v) end
    end)
    local vols = {}
    for k = 0, 10 do vols[#vols + 1] = {tostring(k / 10), (k * 10) .. "%"} end
    row(body, T("cfg_volume"), S(200), function(hd)
        local ch = vgui.Create("SKChoice", hd)
        ch:Dock(FILL)
        local cur = math.Round(GetConVar("stockade_volume"):GetFloat() * 10) / 10
        ch:SetOptions(vols, tostring(cur))
        ch.OnChange = function(_, v)
            RunConsoleCommand("stockade_volume", v)
            timer.Simple(0.05, function() SK.Snd.Play("ready") end)
        end
    end)
    row(body, T("cfg_language"), S(200), function(hd)
        local ch = vgui.Create("SKChoice", hd)
        ch:Dock(FILL)
        local langs = {{"auto", T("cfg_lang_auto")}}
        for _, l in ipairs(SK.LANGS) do langs[#langs + 1] = {l[1], l[2]} end
        ch:SetOptions(langs, GetConVar("stockade_language"):GetString())
        ch.OnChange = function(_, v)
            RunConsoleCommand("stockade_language", v)
            -- reopen so every label switches at once
            timer.Simple(0.1, function() if IsValid(ST.frame) then ST.frame:Remove() ST.Open() end end)
        end
    end)
    note(body, T("cfg_personal_note"))
end

---------------------------------------------------------------- the server's

local function permissions(body, cfg, want)
    heading(body, "cfg_server")
    local sys = cfg.system or "groups"
    note(body, T("cfg_perm_system", sys), UI.INK)
    note(body, T(sys == "groups" and "cfg_perm_groups" or "cfg_perm_admin"))
    for _, key in ipairs(SK.PermOrder) do
        local p = SK.Perms[key]
        row(body, T("perm_" .. key), S(200), function(hd)
            local opts = {}
            for _, r in ipairs(RANKS) do opts[#opts + 1] = {r[1], T("rank_" .. r[1])} end
            local ch = vgui.Create("SKChoice", hd)
            ch:Dock(FILL)
            ch:SetOptions(opts, want.ranks[key] or p.def)
            ch.OnChange = function(_, v) want.ranks[key] = v end
        end, p.name)
    end
    if sys ~= "groups" then
        local names = {}
        for _, key in ipairs(SK.PermOrder) do names[#names + 1] = "\"" .. SK.Perms[key].name .. "\"" end
        note(body, T("cfg_perm_names", table.concat(names, ", ")), UI.INK3)
    end
    if SK.Admin.IsStaff() then
        local b = vgui.Create("SKButton", body)
        b:Dock(TOP)
        b:SetTall(S(42))
        b:DockMargin(0, S(6), S(330), 0)
        b:SetLabel(T("hud_staff"), SK.F(17, "B"))
        b:SetIcon("i_staff")
        b.DoClick = function() if IsValid(ST.frame) then ST.frame:Close() end SK.Admin.Open() end
    end
end

local function rules(body, cfg, want)
    heading(body, "cfg_rules")
    for _, key in ipairs({"openHost", "aiTakeover", "walkMode"}) do
        if want[key] == nil then want[key] = cfg[key] end
        check(body, T("cfg_" .. key), want[key], function(v) want[key] = v end)
        note(body, T("cfg_" .. key .. "_desc"), UI.INK3)
    end
    want.tags = want.tags or cfg.tags or "auto"
    row(body, T("cfg_tags"), S(200), function(hd)
        local ch = vgui.Create("SKChoice", hd)
        ch:Dock(FILL)
        ch:SetOptions({{"auto", T("cfg_tags_auto")}, {"on", T("cfg_tags_on")}, {"off", T("cfg_tags_off")}}, want.tags)
        ch.OnChange = function(_, v) want.tags = v end
    end)
    local other = SK.Tags.Other()
    note(body, other and T("cfg_tags_found", other) or T("cfg_tags_none"), UI.INK3)
    local most = {}
    for v = 2, SK.MAX_REALMS do most[#most + 1] = {v, tostring(v)} end
    want.maxRealms = want.maxRealms or cfg.maxRealms or SK.MAX_REALMS
    row(body, T("cfg_maxRealms"), S(200), function(hd)
        local ch = vgui.Create("SKChoice", hd)
        ch:Dock(FILL)
        ch:SetOptions(most, want.maxRealms)
        ch.OnChange = function(_, v) want.maxRealms = v end
    end)
    note(body, T("cfg_maxRealms_desc"), UI.INK3)
    local rets = {}
    for _, v in ipairs({30, 60, 90, 120, 180, 300, 600}) do rets[#rets + 1] = {v, T("cfg_seconds", v)} end
    want.autoReturn = want.autoReturn or cfg.autoReturn
    row(body, T("cfg_autoReturn"), S(200), function(hd)
        local ch = vgui.Create("SKChoice", hd)
        ch:Dock(FILL)
        ch:SetOptions(rets, want.autoReturn)
        ch.OnChange = function(_, v) want.autoReturn = v end
    end)
end

local function land(body, cfg, want)
    heading(body, "cfg_field")
    want.fieldMode = want.fieldMode or cfg.fieldMode or "whole"
    row(body, T("cfg_fieldMode"), S(200), function(hd)
        local ch = vgui.Create("SKChoice", hd)
        ch:Dock(FILL)
        ch:SetOptions({{"whole", T("cfg_fm_whole")}, {"open", T("cfg_fm_open")}}, want.fieldMode)
        ch.OnChange = function(_, v) want.fieldMode = v end
    end)
    note(body, T("cfg_fieldMode_desc"), UI.INK3)
    local sizes = {}
    for _, v in ipairs({64, 96, 128, 160, 192, 224, 256, 288, 320, 360}) do sizes[#sizes + 1] = {v, T("cfg_cells", v)} end
    want.maxField = want.maxField or cfg.maxField
    row(body, T("cfg_maxField"), S(200), function(hd)
        local ch = vgui.Create("SKChoice", hd)
        ch:Dock(FILL)
        ch:SetOptions(sizes, want.maxField)
        ch.OnChange = function(_, v) want.maxField = v end
    end)
    note(body, T("cfg_maxField_desc"), UI.INK3)
    note(body, T("cfg_field_desc"))
    local forget = vgui.Create("SKButton", body)
    forget:Dock(TOP)
    forget:SetTall(S(42))
    forget:DockMargin(0, 0, S(330), S(8))
    forget:SetLabel(T(want.forgetField and "cfg_forget_done" or "cfg_forget"), SK.F(17, "B"))
    forget:SetIcon("i_map")
    forget:SetDisabled(want.forgetField == true)
    forget.DoClick = function()
        want.forgetField = true
        forget:SetDisabled(true)
        forget:SetLabel(T("cfg_forget_done"), SK.F(17, "B"))
    end
end

---------------------------------------------------------------- window

local function send(want)
    local json = util.TableToJSON(want)
    net.Start("sk_cfg")
    net.WriteString("set")
    net.WriteUInt(#json, 16)
    net.WriteData(json, #json)
    net.SendToServer()
end

function ST.Build(cfg)
    if IsValid(ST.frame) then ST.frame:Remove() end
    local fr = vgui.Create("SKFrame")
    fr:SetSkinName("ledger")
    fr:SetSize(math.min(S(1000), ScrW() - S(20)), math.min(S(660), ScrH() - S(20)))
    fr:Center()
    fr:MakePopup()
    fr:SetKeyboardInputEnabled(false)
    fr:SetHeading(T("cfg_title"), "Stockade " .. (SK.Version or ""))
    ST.frame = fr
    local want = cfg and {ranks = table.Copy(cfg.ranks or {})}
    local foot = vgui.Create("DPanel", fr)
    foot:Dock(BOTTOM)
    foot:SetTall(S(46))
    foot:DockMargin(S(12), S(10), S(12), S(6))
    foot.Paint = nil
    local side = vgui.Create("DPanel", fr)
    side:Dock(LEFT)
    side:SetWide(S(220))
    side:DockMargin(S(10), S(6), S(24), 0)
    side.Paint = function(_, w, h)
        surface.SetDrawColor(120, 86, 48, 90)
        surface.DrawRect(w - 1, S(4), 1, h - S(8))
    end
    local body = UI.Scroll(fr)
    body:Dock(FILL)
    body:DockMargin(0, S(6), S(12), 0)
    local pages = {{"cfg_tab_you", "i_follow", function() personal(body) end}}
    if cfg then
        pages[2] = {"cfg_tab_perm", "i_staff", function() permissions(body, cfg, want) end}
        pages[3] = {"cfg_tab_rules", "i_crown", function() rules(body, cfg, want) end}
        pages[4] = {"cfg_tab_land", "i_mountain", function() land(body, cfg, want) end}
    end
    local btns = {}
    local function open(k)
        ST.page = k
        for j, b in ipairs(btns) do b.active = j == k end
        body:Clear()
        pages[k][3]()
        body:GetVBar():SetScroll(0)
    end
    for k, pg in ipairs(pages) do
        local b = vgui.Create("SKButton", side)
        b:Dock(TOP)
        b:SetTall(S(46))
        b:DockMargin(0, 0, S(18), S(6))
        b:SetLabel(T(pg[1]), SK.F(17, "B"))
        b:SetIcon(pg[2])
        b.DoClick = function() open(k) end
        btns[k] = b
    end
    open(pages[ST.page or 1] and (ST.page or 1) or 1)
    local close = vgui.Create("SKButton", foot)
    close:Dock(RIGHT)
    close:SetWide(S(170))
    close:SetLabel(T(cfg and "cfg_cancel" or "r_close"), SK.F(17, "B"))
    close.DoClick = function() fr:Close() end
    if cfg then
        local save = vgui.Create("SKButton", foot)
        save:Dock(RIGHT)
        save:DockMargin(0, 0, S(8), 0)
        save:SetWide(S(220))
        save:SetLabel(T("cfg_save"), SK.F(17, "B"))
        save:SetIcon("i_check")
        save.active = true
        save.DoClick = function() send(want) fr:Close() end
    end
end

function ST.Open()
    if IsValid(ST.frame) then ST.frame:Close() return end
    local you = SK.You()
    if you.settings then
        net.Start("sk_cfg")
        net.WriteString("get")
        net.SendToServer()
        ST.waiting = CurTime()
        -- if the answer is slow, show what we can
        timer.Create("Stockade_CfgWait", 1.5, 1, function()
            if ST.waiting then ST.waiting = nil ST.Build(nil) end
        end)
    else
        ST.Build(nil)
    end
end

SK.BigHandlers = SK.BigHandlers or {}
SK.BigHandlers.cfg = function(t)
    ST.waiting = nil
    timer.Remove("Stockade_CfgWait")
    ST.Build(t)
end
