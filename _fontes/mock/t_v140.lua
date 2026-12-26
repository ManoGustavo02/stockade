-- 1.4.0: mercado, tributo, brasão, cavalo, carroça, estrada e ponte, capítulo de comércio, resultados com o nome do reino
assert(loadstring(PYCENA))()
local C = SK.C
local ONLY = os.getenv("CENAS")
local function want(n) return not ONLY or string.find("," .. ONLY .. ",", "," .. n .. ",", 1, true) ~= nil end
local function shut() for f in pairs(SK.UI.open) do if IsValid(f) then f:Close() end end Settle(1) end
local function win(n, open) if not want(n) then return end open() Settle(8) Shot(n) shut() end
LOBBY()
C.lobby.slots[1].realm, C.lobby.slots[1].em, C.lobby.slots[1].rgb = "Reino do Vale Encantado", 9, {40, 150, 170}
SK.Dress(C.lobby.slots, 100)
win("brasao", function() SK.Arms.Open(1) end)
win("lobby4", function() SK.LobbyUI.Open() end)
for _, k in ipairs({"trade", "economy", "buildings", "army", "walls", "wilds", "techs", "modes", "start"}) do
    win("m_" .. k, function() SK.Manual.Open(k) end)
end
MATCH(MIN or 5, 4, 1)
C.toasts = {}
local F = M.factions[1]
F.res = {wood = 1840, stone = 960, iron = 420, food = 1315, gold = 285}
for r, v in pairs(F.res) do C.res[r] = v end
C.factions[1].realm = "Reino do Vale Encantado"
C.factions[3].truce = CurTime() + 170
local function put(id, t, x, y, more)
    local d = SK.Buildings[t]
    local b = {id = id, t = t, f = 1, x = x, y = y, w = d.w, h = d.h, hp = 100, maxhp = d.hp, rot = 0, done = true, prog = 1, def = d, own = true, kind = "b"}
    for k, v in pairs(more or {}) do b[k] = v end
    C.blds[id] = b
    return b
end
local function unit(id, t, more)
    local u = {id = id, t = t, f = 1, x = 20, y = 20, hp = 100, anim = 0, carry = 0, idle = false, def = SK.Units[t], yaw = 0, ryaw = 0, phase = 0, at = CurTime()}
    for k, v in pairs(more or {}) do u[k] = v end
    C.units[id] = u
    return u
end
local function hud(n, ids, x, y, page)
    if not want(n) then return end
    C.sel = {} for _, id in ipairs(ids) do C.sel[id] = true end
    SK.Input.page = page
    MX, MY = x or 960, y or 400
    Settle(2) Shot(n, "Stockade_HUD")
end
put(90001, "market", 20, 20) put(90002, "fishery", 26, 20) put(90003, "coop", 30, 20) put(90004, "bridge", 34, 20) put(90005, "road", 38, 20)
put(90006, "smithy", 42, 20) put(90007, "port", 46, 20) put(90008, "workshop", 50, 20) put(90009, "keep", 54, 20)
unit(91001, "trojan", {carry = 6}) unit(91002, "cart") unit(91003, "archer", {wall = true, up = true}) unit(91004, "transport", {carry = 9}) unit(91005, "warship")
hud("mercado", {90001}, 960, 300)
if want("mercado2") then
    hud("mercado2", {90001}, 960, 300)
end
hud("cavalo", {91001}) hud("carroca", {91002}) hud("arqueiro", {91003}) hud("navio", {91004}) hud("gale", {91005})
for _, q in ipairs({{"pesca", 90002}, {"galinheiro", 90003}, {"ponte", 90004}, {"estrada", 90005}, {"ferraria", 90006}, {"porto", 90007}, {"oficina", 90008}, {"castelo", 90009}}) do hud(q[1], {q[2]}, 1600, 1000) end
for id, u in pairs(C.units) do if u.t == "peasant" and u.f == 1 then PEAS = id break end end
hud("eco", {PEAS}, 1700, 900, "eco") hud("mil", {PEAS}, 1700, 900, "mil")
win("tributo", function() SK.Arms.Tribute(3) end)
win("menu4", function() SK.LobbyUI.Open() end)
if want("fim4") then
    local fs = {}
    for i, F in ipairs(M.factions) do
        F.stats.timeline = {} for k = 0, 20 do F.stats.timeline[k + 1] = {k * 60, k * k * (3 + i), k * i, k * 4} end
        fs[i] = {name = i == 1 and "Mano Fulano" or (i == 2 and "Fulano da Silva Sauro Pereira" or F.name), realm = i < 3 and ({"Reino do Vale Encantado", "Ordem da Rosa"})[i] or F.realm, col = F.col, team = 0, kind = i < 3 and "human" or "ai", ai = "hard", alive = i ~= 3, sid = i == 1 and PLAYERS[1].sid or "", stats = F.stats, score = 3000 - i * 400, diedAt = i == 3 and 700 or -1}
    end
    C.results = {winners = {1}, t = 1290, map = "gm_construct", factions = fs}
    C.lobby.phase = "results"
    SK.ResultsUI.Open() Settle(8) Shot("fim4") shut()
end
