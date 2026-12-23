-- Stockade: pieces of the interface sheet (ui.png): icons, portraits, skins. And the big pictures:
-- the war table, the open book, the scroll, the parchment.
SK = SK or {}
SK.UI = SK.UI or {}
local UI = SK.UI
local floor, min, max = math.floor, math.min, math.max

local UW, UH = SK.UISize[1], SK.UISize[2]

local mats = {}
function UI.Pic(path)
    local m = mats[path]
    if not m or m:IsError() then m = Material(path, "noclamp smooth") mats[path] = m end
    return m
end
function UI.Mat() return UI.Pic("stockade/ui.png") end

-- draw part of a sheet region (sub-rectangle in region pixels) into a screen rectangle
function UI.Part(name, x, y, w, h, sx, sy, sw, sh, col)
    local r = SK.UIR[name]
    if not r or w <= 0 or h <= 0 then return end
    sx, sy = sx or 0, sy or 0
    sw, sh = sw or r[3], sh or r[4]
    local u0, v0 = (r[1] + sx) / UW, (r[2] + sy) / UH
    local u1, v1 = (r[1] + sx + sw) / UW, (r[2] + sy + sh) / UH
    surface.SetMaterial(UI.Mat())
    if col then surface.SetDrawColor(col) else surface.SetDrawColor(255, 255, 255, 255) end
    surface.DrawTexturedRectUV(floor(x), floor(y), floor(w), floor(h), u0, v0, u1, v1)
end

-- ci: whose colour it is, for the things that carry a realm's emblem
function UI.Icon(name, x, y, size, col, ci)
    if name == "seal" then
        ci = ci or (col and col.ci)
        if ci and SK.UIR["seal" .. ci] then name = "seal" .. ci end
    end
    local r = SK.UIR[name]
    if not r then return end
    UI.Part(name, x, y, size or r[3] * 0.5, size or r[4] * 0.5, nil, nil, nil, nil, col)
end

-- nine-slice: corner size in sheet pixels (b), drawn k times that size on screen
function UI.Nine(name, x, y, w, h, b, k, skipCenter, col)
    local r = SK.UIR[name]
    if not r then return end
    k = k or 0.5 * SK.UIScale()
    local rw, rh = r[3], r[4]
    x, y, w, h = floor(x), floor(y), floor(w), floor(h)
    -- a panel smaller than its own corners gets smaller corners
    local B = max(1, min(floor(b * k + 0.5), floor(w / 2), floor(h / 2)))
    k = B / b
    UI.Part(name, x, y, B, B, 0, 0, b, b, col)
    UI.Part(name, x + w - B, y, B, B, rw - b, 0, b, b, col)
    UI.Part(name, x, y + h - B, B, B, 0, rh - b, b, b, col)
    UI.Part(name, x + w - B, y + h - B, B, B, rw - b, rh - b, b, b, col)
    -- edges: laid piece after piece at their own scale, never stretched (stretching smears the grain)
    local ew, eh = rw - 2 * b, rh - 2 * b
    local sw, sh = max(1, floor(ew * k)), max(1, floor(eh * k))
    local xx = x + B
    while xx < x + w - B do
        local cw = min(sw, x + w - B - xx)
        UI.Part(name, xx, y, cw, B, b, 0, cw / sw * ew, b, col)
        UI.Part(name, xx, y + h - B, cw, B, b, rh - b, cw / sw * ew, b, col)
        xx = xx + cw
    end
    local yy = y + B
    while yy < y + h - B do
        local ch = min(sh, y + h - B - yy)
        UI.Part(name, x, yy, B, ch, 0, b, b, ch / sh * eh, col)
        UI.Part(name, x + w - B, yy, B, ch, rw - b, b, b, ch / sh * eh, col)
        yy = yy + ch
    end
    if not skipCenter then UI.Part(name, x + B, y + B, w - 2 * B, h - 2 * B, b, b, ew, eh, col) end
end

-- parchment: one big sheet laid under the whole panel at screen scale, so nothing visibly repeats;
-- each panel shows a different part of it
function UI.Parchment(x, y, w, h, tint)
    x, y, w, h = floor(x), floor(y), floor(w), floor(h)
    if w <= 0 or h <= 0 then return end
    surface.SetMaterial(UI.Pic("stockade/paper.jpg"))
    if tint then surface.SetDrawColor(tint) else surface.SetDrawColor(255, 255, 255, 255) end
    local u0, v0 = ((x * 7 + y * 3) % 1024) / 1024, ((y * 5 + x * 11) % 1024) / 1024
    surface.DrawTexturedRectUV(x, y, w, h, u0, v0, u0 + w / 1024, v0 + h / 1024)
    UI.Nine("deckle", x, y, w, h, 44, 0.5 * SK.UIScale(), true)
end

-- a whole picture stretched over a rectangle, keeping its proportions and covering all of it
function UI.Cover(path, x, y, w, h, iw, ih, col)
    local k = max(w / iw, h / ih)
    local uw, vh = w / (iw * k), h / (ih * k)
    surface.SetMaterial(UI.Pic(path))
    if col then surface.SetDrawColor(col) else surface.SetDrawColor(255, 255, 255, 255) end
    surface.DrawTexturedRectUV(floor(x), floor(y), floor(w), floor(h), (1 - uw) / 2, (1 - vh) / 2, (1 + uw) / 2, (1 + vh) / 2)
end
function UI.Picture(path, x, y, w, h)
    surface.SetMaterial(UI.Pic(path))
    surface.SetDrawColor(255, 255, 255, 255)
    surface.DrawTexturedRect(floor(x), floor(y), floor(w), floor(h))
end
