assert(loadstring(PYCENA))()
local C = SK.C
MATCH(6, 4, 1)
C.toasts = {}
C.factions[4].alive = false
SK.LobbyUI.Open() Settle(8) Shot("menu", "Stockade_HUD")
for f in pairs(SK.UI.open) do f:Close() end
local fs = {}
for i, F in ipairs(M.factions) do
    F.stats.timeline = {} for k = 0, 20 do F.stats.timeline[k + 1] = {k * 60, k * k * (3 + i), k * i, k * 4} end
    fs[i] = {name = F.name, col = F.col, team = 0, kind = i == 1 and "human" or "ai", ai = "hard", alive = i ~= 3, sid = i == 1 and PLAYERS[1].sid or "", stats = F.stats, score = 3000 - i * 400, diedAt = i == 3 and 700 or -1}
end
C.results = {winners = {1}, t = 1290, map = "gm_construct", factions = fs}
C.lobby.phase = "results"
SK.ResultsUI.Open() Settle(8) Shot("fim")
for f in pairs(SK.UI.open) do f:Close() end
C.lobby.phase = "loading" C.lobby.status = "st_survey" Settle(1) Shot("carregando", "Stockade_HUD")
C.lobby.phase = "match" C.mode = "walk" C.alive = true
EYE, EYEA = Vector(3000, 2600, 50), Angle(5, 40, 0)
local n = 0 C.sel = {} for id, u in pairs(C.units) do if u.f == 1 and n < 6 then C.sel[id] = true n = n + 1 end end
SK.Walk.Target = function() for _, b in pairs(C.blds) do if b.f == 2 and b.t == "keep" then return {kind = "b", e = b} end end end
Settle(1) Shot("ape", "Stockade_HUD")
