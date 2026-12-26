-- Estado de exemplo: um lobby cheio e, quando pedido, uma partida de verdade jogada pela IA.
CVARS.stockade_language.v = os.getenv("GMOCK_LANG") or LANG or "pt"
local C = SK.C
NewPlayer({nick = "Mano Fulano", ping = 18})
NewPlayer({nick = "Fulano da Silva Sauro Pereira", ping = 64})
NewPlayer({nick = "ana", ping = 33})
NewPlayer({nick = "xXx_Cavaleiro_2013_xXx", ping = 120})
local P = PLAYERS
P[1].IsAdmin = function() return true end
local function slot(kind, col, team, name, sid, ai) return {kind = kind, col = col, team = team, name = name or "", sid = sid or "", ai = ai or "normal"} end
function LOBBY(phase)
    local set = SK.DefaultSettings()
    C.lobby = {phase = phase or "lobby", map = "gm_construct", set = set, scenario = SCEN or "random", status = STATUS or "",
        slots = {slot("human", 1, 1, "Mano Fulano", P[1].sid), slot("ai", 2, 0, "Brennick", nil, "brutal"), slot("human", 3, 1, "Fulano da Silva Sauro Pereira", P[2].sid),
            slot("ai", 4, 2, "Kestrel Ford", nil, "hard"), slot("open", 5, 0), slot("ai", 6, 0, "Dunmere", nil, "easy"), slot("closed", 7, 0), slot("closed", 8, 0)},
        scenarios = THUMB and {{id = "vale", name = "O Vale dos Dois Rios", desc = "Quatro reinos separados por uma serra, com um só passo no meio.", players = 4, size = 256, size2 = 220, author = "Mano Fulano", thumb = THUMB}} or {},
        cfg = {walkMode = true, openHost = true, maxRealms = 16}, you = {host = HOST ~= false, trueHost = HOST ~= false, edit = true, settings = true, sid = P[1].sid}}
end
function MATCH(min, n, me)
    LOBBY("match")
    local W, H = 110, 90
    local hz, ter = {}, {}
    for y = 0, H - 1 do for x = 0, W - 1 do hz[y * W + x + 1] = math.sin(x / 13) * 18 + math.cos(y / 17) * 14 ter[y * W + x + 1] = ((x - 96) ^ 2 + (y - 12) ^ 2 < 160) and 3 or 0 end end
    G0 = SK.NewGrid(W, H, 0, 0, 0, hz, ter)
    G0.tall = {}
    local nm = {"Ravenmarch", "Brennick", "Stonereach", "Kestrel Ford"}
    local sl = {}
    for k = 1, n or 4 do sl[k] = {name = nm[k], realm = nm[k], king = k == 1 and "Mano Fulano" or (k == 3 and "Fulano da Silva Sauro Pereira" or "Godfrey"), col = k, team = 0, kind = "ai", ai = "hard"} end
    M = SK.SetupMatch(G0, nil, sl, SK.DefaultSettings(), 7)
    while M.t < min * 60 do M:Step(SK.TICK) M.ev = {} end
    C.G, C.set, C.t, C.tAt = G0, M.set, M.t, CurTime()
    C.units, C.blds, C.nodes, C.chests, C.factions, C.sel, C.occ, C.alerts, C.groups = {}, {}, {}, {}, {}, {}, {}, {}, {}
    C.myF = me
    C.alive, C.mode, C.fogOff, C.explored, C.visible, C.visStamp, C.techs, C.researching, C.toasts = true, "command", true, {}, {}, 0, {}, {}, {}
    for i, F in ipairs(M.factions) do C.factions[i] = {name = F.name, realm = F.realm, king = F.king, col = F.col, sx = F.start[1], sy = F.start[2], i = i, kind = (i == 1 or i == 3) and "human" or "ai", ai = "hard", sid = i == 1 and P[1].sid or (i == 3 and P[2].sid or ""), team = 0, alive = true} end
    C.realms = {}
    for i, F in ipairs(M.factions) do C.realms[i] = {wood = math.floor(F.res.wood), stone = math.floor(F.res.stone), iron = math.floor(F.res.iron), food = math.floor(F.res.food), gold = math.floor(F.res.gold), pop = F.pop, cap = F.cap, army = 12} end
    local F = M.factions[me or 1]
    C.res = {} for r, v in pairs(F.res) do C.res[r] = math.floor(v) end
    C.prices = {wood = 0.85, stone = 1.1, iron = 1.35, food = 1}
    C.pop, C.cap = F.pop, F.cap
    for id, b in pairs(M.blds) do C.blds[id] = setmetatable({own = b.f == me}, {__index = b}) for y = b.y, b.y + b.h - 1 do for x = b.x, b.x + b.w - 1 do C.occ[G0:Idx(x, y)] = id end end end
    for id, u in pairs(M.units) do C.units[id] = {id = id, t = u.t, f = u.f, x = u.x, y = u.y, hp = math.floor(u.hp / u.maxhp * 100), anim = u.anim, carry = 0, idle = false, def = u.def, yaw = 0, ryaw = 0, phase = id % 7 / 7, at = CurTime()} end
    C.nodeAt = {}
    for id, nd in pairs(M.nodes) do C.nodes[id] = {id = id, t = nd.t, x = nd.x, y = nd.y, amt = nd.amt} C.nodeAt[G0:Idx(nd.x, nd.y)] = id end
    SK.Cam.LookAtCell(M.factions[me or 1].start[1], M.factions[me or 1].start[2], true)
    SK.Cam.dist, SK.Cam.wantDist = 1500, 1500
    SK.Cam.yaw, SK.Cam.wantYaw = -90, -90
    hook.Run("CalcView", LocalPlayer(), Vector(), Angle(), 75)
end
function PICK(t, f)
    C.sel = {}
    for id, b in pairs(C.blds) do if b.t == t and b.f == f then C.sel[id] = true return b end end
    for id, u in pairs(C.units) do if u.t == t and u.f == f then C.sel[id] = true return u end end
end

function MORE(n)
    local S = C.lobby.slots
    for k = #S + 1, n do S[k] = slot(k % 4 == 0 and "open" or "ai", k, 0, SK.AI_NAMES and SK.AI_NAMES[k] or "Thistledown", nil, "hard") end
    for k = #S, n + 1, -1 do S[k] = nil end
end
