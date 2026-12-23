-- Roda os caminhos de código que não são tela: reis a pé, ordens do chão, câmera de guerra, pincéis do criador.
assert(loadstring(PYCENA))()
local function try(n, f) local ok, e = xpcall(f, function(x) return tostring(x) .. "\n" .. debug.traceback("", 2) end) print(ok and "ok   " .. n or "ERRO " .. n .. ": " .. e) end
FrameTime = function() return 0.016 end
MATCH(8, 4, 1)
MX, MY = 900, 500
local C, Cam, WK = SK.C, SK.Cam, SK.Walk
try("reis", function() for _ = 1, 3 do NOW = NOW + 0.1 hook.Run("PostDrawOpaqueRenderables", false, false, false) end end)
try("nomes", function() C.mode = "walk" for _, f in pairs(HOOKS.HUDPaint) do f() end end)
try("chamar", function() PLAYERS[1].GetPos = function() local s = M.factions[1].start return Vector(s[1] * 48, s[2] * 48, 0) end WK.Call() print("   tropa", #WK.Troop()) end)
try("apontar", function() EYE, EYEA = Vector(1000, 1000, 60), Angle(12, 30, 0) print("   ponto", WK.Spot()) WK.Point() end)
try("seguir", function() WK.Follow() for _ = 1, 3 do NOW = NOW + 1 hook.Run("Think") end end)
try("teclas", function() for _, b in ipairs({"+use", "+attack", "+attack2", "+reload", "noclip", "slot1", "say !menu"}) do hook.Run("PlayerBindPress", PLAYERS[1], b, true) end end)
try("diretor", function() C.mode, C.myF = "command", nil for k = 1, 30 do Cam.Warm(60, 40, 3) end Cam.director = true for _ = 1, 40 do NOW = NOW + 0.05 HOOKS.Think.Stockade_Cam() end print("   camera", Cam.Cell()) end)
try("seguir jogador", function() SK.Watch(PLAYERS[2]) Cam.followAt = {v = Vector(500, 500, 0), yaw = 10, dist = 900} for _ = 1, 10 do HOOKS.Think.Stockade_Cam() end end)
try("corpo a pe", function()
    local G = C.G
    local me = PLAYERS[1]
    local function mv(a, b) local o, v = a, b - a return {GetOrigin = function() return o end, SetOrigin = function(_, x) o = x end, GetVelocity = function() return v end, SetVelocity = function(_, x) v = x end} end
    local k for _, b in pairs(C.blds) do if b.t == "keep" and b.f == 1 then k = b end end
    print("   dentro do castelo bloqueia", SK.WalkBlocked(me, G, (k.x + 3) * 48, (k.y + 3) * 48), "livres perto", (function() local n = 0 for y = 5, 12 do for x = -6, 12 do if not SK.WalkBlocked(me, G, (k.x + x + 0.5) * 48, (k.y + y + 0.5) * 48) then n = n + 1 end end end return n end)(), "de 152")
end)
try("mundo", function() SK.World.OnInit() for _ = 1, 10 do NOW = NOW + 0.1 hook.Run("Think") end hook.Run("PostDrawOpaqueRenderables", false, false, false) end)
C.G = nil
LOBBY()
local W, H = 90, 80
local h, t = {}, {}
for i = 1, W * H do h[i], t[i] = 0, 0 end
local E = SK.Editor
try("abrir criador", function() SK.BigHandlers.edit({op = "field", rect = {ox = 0, oy = 0, oz = 0, W = W, H = H}, hz = table.concat(h, ","), ter = table.concat(t), tall = {}, head = {}}) end)
Cam.Pick = function() return PX, PY_ end
input.IsMouseDown = function() return true end
for _, tool in ipairs({"mountain", "lower", "smooth", "boulder", "block", "tree", "stone", "iron", "berries", "chest", "start", "erase"}) do
    try("pincel " .. tool, function()
        E.tool, E.mirror = tool, 3
        PX, PY_ = 20 + #tool, 18
        E.Press(1, 1, MOUSE_LEFT)
        for _ = 1, 20 do NOW = NOW + 0.02 HOOKS.Think.Stockade_Editor() end
        E.Release(MOUSE_LEFT)
    end)
end
try("desfazer", function() for _ = 1, 5 do E.Undo() end for _ = 1, 3 do E.Redo() end end)
try("gerado", function()
    local G = SK.NewGrid(W, H, 0, 0, 0, h, t)
    local r = SK.Rng(3)
    local s = SK.PickStarts(G, 4, r)
    local m = SK.RaiseMountains(G, s, r, 2)
    SK.ApplyMountains(G, m)
    local nd = {} for _, n in ipairs(SK.GrowResources(G, s, r, {})) do nd[#nd + 1] = SK.NODE_IDX[n[1]] nd[#nd + 1] = n[2] nd[#nd + 1] = n[3] end
    SK.BigHandlers.edit({op = "grown", starts = s, mt = SK.PackMountains(m, G.N), nodes = nd})
    E.Check()
    for _, x in ipairs(E.report) do print("   aviso", x[1], x[2]) end
    local function diff(w) local n, ex = 0, "" for i = 1, G.N do if (E.G.mt[i] or 0) ~= (m[i] or 0) then n = n + 1 ex = i .. ": " .. tostring(E.G.mt[i]) .. " x " .. tostring(m[i]) .. " alto " .. tostring(E.high[i]) .. " pedra " .. tostring(E.rocks[i]) end end print("   diferencas", w, n, ex) end
    diff("gerado") E.Undo() E.Redo() diff("refeito")
    print("   montanhas iguais depois de desfazer e refazer", SK.PackMountains(E.G.mt, G.N) == SK.PackMountains(m, G.N))
end)
try("desenhar criador", function() E.Draw() for _, f in pairs(HOOKS.HUDPaint) do f() end end)
