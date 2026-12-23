assert(loadstring(PYCENA))()
for _, n in ipairs({16, 11, 4}) do
    LOBBY() MORE(n)
    SK.LobbyUI.Open() Settle(8) Shot("lobby" .. n)
    for f in pairs(SK.UI.open) do f:Close() end
end
MATCH(0.2, 4, nil)
local C = SK.C
local F4, R4 = {}, {}
for i = 1, 16 do F4[i] = table.Copy(C.factions[(i - 1) % 4 + 1]) F4[i].col = i F4[i].i = i R4[i] = C.realms[(i - 1) % 4 + 1] end
F4[5].alive = false
C.factions, C.realms, C.toasts = F4, R4, {}
Settle(2) Shot("spec16", "Stockade_HUD")
SK.LobbyUI.Open() Settle(8) Shot("menu16")
for f in pairs(SK.UI.open) do f:Close() end
local fs = {}
for i = 1, 16 do
    local st = table.Copy(M.factions[(i - 1) % 4 + 1].stats)
    st.timeline = {} for k = 0, 20 do st.timeline[k + 1] = {k * 60, k * k * (3 + i), k * i, k * 4} end
    fs[i] = {name = "Reino " .. i, col = i, team = 0, kind = "ai", ai = "hard", alive = i < 4, sid = "", stats = st, score = 9000 - i * 400, diedAt = i > 3 and 700 or -1}
end
C.results = {winners = {1}, t = 1290, map = "gm_flatgrass", factions = fs}
C.lobby.phase = "results" SK.ResultsUI.Open() Settle(8) Shot("fim16")
