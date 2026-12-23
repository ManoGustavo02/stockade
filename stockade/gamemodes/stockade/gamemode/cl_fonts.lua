-- Stockade: fonts. IM Fell English SC for titles, Alegreya Sans for everything else (both OFL, shipped).
SK = SK or {}
SK.Fonts = SK.Fonts or {}

function SK.UIScale()
    return math.Clamp(ScrH() / 1080, 0.7, 2)
end

local FAMILY = {t = "IM FELL English SC", b = "Alegreya Sans", B = "Alegreya Sans"}

-- SK.F(size, kind): kind "t" title, "b" body, "B" bold body. size in 1080p pixels.
function SK.F(size, kind)
    kind = kind or "b"
    -- body text is set a little larger than the layout size and never below 14 px:
    -- Alegreya is a slender face and reads poorly when small
    local boost = kind == "t" and 1 or 1.1
    local px = math.max(kind == "t" and 12 or 14, math.floor(size * boost * SK.UIScale() + 0.5))
    local name = "SK_" .. kind .. "_" .. px
    if not SK.Fonts[name] then
        surface.CreateFont(name, {
            font = FAMILY[kind] or FAMILY.b, size = px, weight = kind == "B" and 700 or (kind == "t" and 400 or 500),
            antialias = true, extended = true,
        })
        SK.Fonts[name] = true
    end
    return name
end

hook.Add("OnScreenSizeChanged", "Stockade_Fonts", function()
    SK.Fonts = {}
end)
