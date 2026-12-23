assert(loadstring(PYCENA))()
LOBBY()
MATCH(0, 4, 1)
local G = G0
local h, t = {}, {}
for i = 1, G.N do h[i] = math.floor(G.hz[i]) t[i] = G.mt[i] and 0 or G.ter[i] end
local nodes, starts = {}, {}
for _, n in pairs(M.nodes) do nodes[#nodes + 1] = SK.NODE_IDX[n.t] nodes[#nodes + 1] = n.x nodes[#nodes + 1] = n.y end
for i, F in ipairs(M.factions) do starts[i] = F.start end
local mt = SK.PackMountains(G.mt, G.N)
SK.C.G = nil LOBBY()
SK.World = setmetatable(SK.World, {}) SK.A.Materials = function() end
SK.BigHandlers.edit({op = "field", rect = {ox = 0, oy = 0, oz = 0, W = G.W, H = G.H}, hz = table.concat(h, ","), ter = table.concat(t), tall = {}, head = {},
    sc = {name = "O Vale dos Dois Rios", id = "vale", starts = starts, nodes = nodes, mt = mt, chests = {{20, 20}}, desc = "Quatro reinos e uma serra."}})
SK.Editor.Check()
Settle(6) Shot("editor", "Stockade_EditorHUD")
SK.Editor.SaveDialog(true) Settle(6) Shot("salvar", "Stockade_EditorHUD")
for f in pairs(SK.UI.open) do f:Close() end
SK.Editor.RulesDialog() Settle(6) Shot("regras", "Stockade_EditorHUD")
for f in pairs(SK.UI.open) do f:Close() end
local th = SK.Editor.Thumb()
SK.Editor.Close()
SK.BigHandlers.edit({op = "list", list = {{id = "vale", name = "O Vale dos Dois Rios", desc = "Quatro reinos separados por uma serra, com um só passo no meio. Quem tomar o passo manda na guerra.", players = 4, size = 110, size2 = 90, author = "Mano Fulano", thumb = th}, {id = "b", name = "Ilhas", desc = "", players = 2, size = 96, size2 = 96, author = "ana", builtin = true, thumb = th}}})
Settle(6) Shot("mapas")
for f in pairs(SK.UI.open) do f:Close() end
THUMB = th SCEN = "vale" LOBBY() SK.LobbyUI.Open() Settle(6) Shot("lobby2")
