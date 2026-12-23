assert(loadstring(PYCENA))()
LOBBY()
local function one(name, open, fr)
    open()
    Settle(8)
    Shot(name)
    for f in pairs(SK.UI.open) do if IsValid(f) then f:Close() end end
    Settle(1)
end
SK.AI_LORDS = SK.AI_LORDS or {}
one("manual1", function() SK.Manual.Open("army") end)
one("manual2", function() SK.Manual.Open("keys") end)
one("manual3", function() SK.Manual.Open("editor") end)
local cfg = {ranks = {host = "admin", edit = "admin", settings = "superadmin"}, openHost = true, aiTakeover = true, walkMode = true, maxField = 320, fieldMode = "whole", autoReturn = 90, system = "SAM"}
for k = 1, 4 do one("cfg" .. k, function() SK.Settings.page = k SK.Settings.Build(cfg) end) end
one("staff", function() SK.Admin.Open() end)
one("ask", function() SK.UI.Ask(SK.T("m_resign"), SK.T("m_resign_ask"), SK.T("m_resign"), function() end) end)
