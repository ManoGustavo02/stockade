-- Stockade: fonts. IM Fell English SC for titles, Alegreya Sans for everything else (both OFL, shipped).
-- Languages whose letters they lack borrow a face the system already has.
SK = SK or {}
SK.Fonts = SK.Fonts or {}

-- asked for hundreds of times a frame: measured once, before anything is drawn
local scale
local function measure() scale = math.Clamp(ScrH() / 1080, 0.7, 2) return scale end
function SK.UIScale() return scale or measure() end
hook.Add("Think", "Stockade_Scale", measure)

local FAMILY = {t = "IM FELL English SC", b = "Alegreya Sans", B = "Alegreya Sans"}
-- Alegreya knows Cyrillic, the title face does not, and neither knows Chinese: those come from the player's own system
local win, mac = system.IsWindows(), system.IsOSX()
local CYRILLIC = {id = "cy_", t = win and "Palatino Linotype" or (mac and "Palatino") or "Alegreya Sans", b = FAMILY.b, B = FAMILY.B, tw = 700, ts = 0.92}
local HAN = win and "Microsoft YaHei" or (mac and "PingFang SC") or "Noto Sans CJK SC"
local CHINESE = {id = "zh_", t = HAN, b = HAN, B = HAN, tw = 700, ts = 0.94}
local SETS = {uk = CYRILLIC, ru = CYRILLIC, zh = CHINESE}

-- SK.F(size, kind): kind "t" title, "b" body, "B" bold body. size in 1080p pixels.
local known, knownFor, knownAt = {b = {}, B = {}, t = {}}, nil, nil
function SK.F(size, kind)
    kind = kind or "b"
    local lang, k = SK.LangCode(), SK.UIScale()
    if knownFor ~= lang or knownAt ~= k then known, knownFor, knownAt = {b = {}, B = {}, t = {}}, lang, k end
    local had = known[kind][size]
    if had then return had end
    -- body text is set a little larger than the layout size and never below 14 px:
    -- Alegreya is a slender face and reads poorly when small
    local set = SETS[lang] or FAMILY
    local boost = kind == "t" and (set.ts or 1) or 1.1
    local px = math.max(kind == "t" and 12 or 14, math.floor(size * boost * k + 0.5))
    local name = "SK_" .. (set.id or "") .. kind .. "_" .. px
    if not SK.Fonts[name] then
        surface.CreateFont(name, {
            font = set[kind] or set.b, size = px, weight = kind == "B" and 700 or (kind == "t" and (set.tw or 400) or 500),
            antialias = true, extended = true,
        })
        SK.Fonts[name] = true
    end
    known[kind][size] = name
    return name
end

hook.Add("OnScreenSizeChanged", "Stockade_Fonts", function()
    SK.Fonts, scale, knownFor = {}, nil, nil
end)
