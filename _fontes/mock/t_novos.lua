assert(loadstring(PYCENA))()
LOBBY()
local C = SK.C
-- a ampulheta em doze instantes, grande
hook.Add("HUDPaint", "TesteAmp", function()
    local t0 = NOW
    for k = 0, 15 do
        NOW = 3.35 * 1000 + k * 3.35 / 16
        SK.UI.Hourglass(140 + (k % 8) * 190, 160 + math.floor(k / 8) * 220, 110)
        SK.UI.Hourglass(220 + (k % 8) * 190, 160 + math.floor(k / 8) * 220, 34)
    end
    NOW = t0
end)
Settle(1) Shot("ampulheta", "TesteAmp")
hook.Remove("HUDPaint", "TesteAmp")
C.lobby.phase = "loading" C.lobby.status = "st_survey" Settle(1) Shot("carregando", "Stockade_HUD")
C.lobby.phase = "lobby"
-- as etiquetas
local pos = {{420, 300}, {900, 300}, {1380, 300}, {420, 560}, {900, 560}, {1380, 560}}
local k = 0
VMT = getmetatable(Vector(0, 0, 0))
VMT.ToScreen = function() k = k + 1 return {x = pos[(k - 1) % #pos + 1][1], y = pos[(k - 1) % #pos + 1][2], visible = true} end
SK.Cam.Active = function() return false end
print("outra etiqueta:", SK.Tags.Other(), SK.Tags.Wanted())
for i = 1, 12 do k = 0 NOW = NOW + 0.1 hook.GetTable().HUDPaint.Stockade_Tags() end
k = 0 Shot("etiquetas", "Stockade_Tags")
hook.Add("HUDPaint", "my_NameTags_draw", function() end)
print("com outro addon:", SK.Tags.Other())
NOW = NOW + 2 print("mostra:", SK.Tags.Wanted())
for _, s in ipairs({"_.𝓝𝔂𝓻𝓿𝓮𝓷__", "Ｍａｎｏ", "João da Silva", "ⓃⓄⒷ", "🔥🔥", "ɴʏʀ ツ"}) do print(s, "=>", SK.CleanName(s)) end
