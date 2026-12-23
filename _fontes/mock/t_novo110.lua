-- 1.1.0: dicas de construção, estandartes com insígnia, janela que fecha ao começar, botão direito
assert(loadstring(PYCENA))()
local C = SK.C
LOBBY() hook.Run("StockadeLobby", C.lobby, nil) SK.Lobby = SK.Lobby or {}
local LU = SK.LobbyUI
hook.Run("StockadeOpen", "lobby") Settle(6) Shot("lobby110")
SK.Manual.Open("keys") Settle(4) Shot("teclas110") SK.UI.AnyOpen()
for f in pairs(SK.UI.open) do if IsValid(f) and f.sections then f:Close() end end
local old = {} for k, v in pairs(C.lobby) do old[k] = v end
C.lobby.phase, C.lobby.status = "loading", "st_survey"
hook.Run("StockadeLobby", C.lobby, old) Settle(3)
local n = 0 for f in pairs(SK.UI.open) do if IsValid(f) and f:IsVisible() then n = n + 1 end end
print("janelas abertas depois de iniciar:", n) assert(n == 0)
Shot("carregando110")
MATCH(5, 4, 1)
C.sprouts, C.toasts = {}, {}
PICK("peasant", 1) SK.Input.page = "eco"
for k, w in ipairs({false, "tree", "cost"}) do C.placing = {t = "house", rot = 2, why = w or nil} MX, MY = 900, 420 Settle(2) Shot("colocar" .. k, "Stockade_HUD") end
C.placing = nil PICK("barracks", 1) SK.Input.page = nil MX, MY = 1600, 1000 Settle(2) Shot("quartel110", "Stockade_HUD")
print("ok 110")
