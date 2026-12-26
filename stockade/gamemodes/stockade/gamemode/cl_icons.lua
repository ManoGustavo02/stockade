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
        local own = ci and SK.COLORS[ci]
        ci = own and own.em or ci
        if ci and SK.UIR["seal" .. ci] then name = "seal" .. ci end
    end
    local r = SK.UIR[name]
    if not r then return end
    UI.Part(name, x, y, size or r[3] * 0.5, size or r[4] * 0.5, nil, nil, nil, nil, col)
end

-- nine-slice: corner size in sheet pixels (b), drawn k times that size on screen. The same panels come back every
-- frame, so how one is cut is worked out once for each size and kept.
local cuts, cutsN = {}, 0
local function cutOf(name, w, h, b, k, skipCenter)
    local r = SK.UIR[name]
    if not r then return end
    local L = {b = b, k = k, skip = skipCenter}
    local function part(x, y, pw, ph, sx, sy, sw, sh)
        if pw <= 0 or ph <= 0 then return end
        local n = #L
        L[n + 1], L[n + 2], L[n + 3], L[n + 4] = floor(x), floor(y), floor(pw), floor(ph)
        L[n + 5], L[n + 6], L[n + 7], L[n + 8] = (r[1] + sx) / UW, (r[2] + sy) / UH, (r[1] + sx + sw) / UW, (r[2] + sy + sh) / UH
    end
    local rw, rh = r[3], r[4]
    -- a panel smaller than its own corners gets smaller corners
    local B = max(1, min(floor(b * k + 0.5), floor(w / 2), floor(h / 2)))
    k = B / b
    part(0, 0, B, B, 0, 0, b, b)
    part(w - B, 0, B, B, rw - b, 0, b, b)
    part(0, h - B, B, B, 0, rh - b, b, b)
    part(w - B, h - B, B, B, rw - b, rh - b, b, b)
    -- edges: laid piece after piece at their own scale, never stretched (stretching smears the grain)
    local ew, eh = rw - 2 * b, rh - 2 * b
    local sw, sh = max(1, floor(ew * k)), max(1, floor(eh * k))
    local xx = B
    while xx < w - B do
        local cw = min(sw, w - B - xx)
        part(xx, 0, cw, B, b, 0, cw / sw * ew, b)
        part(xx, h - B, cw, B, b, rh - b, cw / sw * ew, b)
        xx = xx + cw
    end
    local yy = B
    while yy < h - B do
        local ch = min(sh, h - B - yy)
        part(0, yy, B, ch, 0, b, b, ch / sh * eh)
        part(w - B, yy, B, ch, rw - b, b, b, ch / sh * eh)
        yy = yy + ch
    end
    if not skipCenter then part(B, B, w - 2 * B, h - 2 * B, b, b, ew, eh) end
    return L
end
function UI.Nine(name, x, y, w, h, b, k, skipCenter, col)
    k = k or 0.5 * SK.UIScale()
    x, y, w, h = floor(x), floor(y), floor(w), floor(h)
    if w <= 0 or h <= 0 then return end
    local T = cuts[name]
    if not T then T = {} cuts[name] = T end
    local at = w * 8192 + h
    local L = T[at]
    if not L or L.b ~= b or L.k ~= k or L.skip ~= skipCenter then
        L = cutOf(name, w, h, b, k, skipCenter)
        if not L then return end
        -- things that grow and shrink leave many sizes behind
        cutsN = cutsN + 1
        if cutsN > 800 then cuts, cutsN = {[name] = {}}, 1 T = cuts[name] end
        T[at] = L
    end
    surface.SetMaterial(UI.Mat())
    if col then surface.SetDrawColor(col) else surface.SetDrawColor(255, 255, 255, 255) end
    local draw = surface.DrawTexturedRectUV
    for n = 1, #L, 8 do draw(x + L[n], y + L[n + 1], L[n + 2], L[n + 3], L[n + 4], L[n + 5], L[n + 6], L[n + 7]) end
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
