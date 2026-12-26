-- Stockade: the interface kit. Parchment and oak, ink and iron. Drawing helpers and vgui controls.
SK = SK or {}
SK.UI = SK.UI or {}
local UI = SK.UI
local floor, max, min = math.floor, math.max, math.min

UI.INK = Color(34, 22, 12)
UI.INK2 = Color(74, 52, 32)
UI.INK3 = Color(108, 84, 56)
UI.PAPER = Color(238, 224, 188)
UI.PAPER2 = Color(206, 186, 146)
UI.GOLD = Color(232, 190, 90)
UI.RED = Color(146, 30, 22)
UI.GREEN = Color(44, 100, 36)
UI.DIM = Color(0, 0, 0, 150)
-- on dark leather
UI.SAND = Color(214, 196, 158)
UI.SAND2 = Color(164, 146, 112)
UI.ROSE = Color(238, 128, 104)
UI.MINT = Color(150, 214, 122)
UI.SKY = Color(146, 192, 240)

function UI.S(v) return floor(v * SK.UIScale() + 0.5) end

---------------------------------------------------------------- immediate drawing

-- how thick the oak frame is on screen; whatever sits inside a window starts after it
function UI.Edge() return UI.S(22) end

-- oak frame with iron corners around a parchment
function UI.Window(x, y, w, h)
    local e = UI.Edge()
    UI.Parchment(x + e * 0.7, y + e * 0.7, w - e * 1.4, h - e * 1.4)
    UI.Nine("frame", x, y, w, h, 62, e / 44, true)
end
-- stitched leather: everything on screen while commanding
function UI.Leather(x, y, w, h) UI.Nine("leather", x, y, w, h, 34, 0.5 * SK.UIScale()) end
-- a dark recess
function UI.Wood(x, y, w, h) UI.Nine("slot", x, y, w, h, 14, 0.5 * SK.UIScale()) end
-- near-black plate with a thin gold line: tooltips, notices, labels over the field
function UI.Plate(x, y, w, h) UI.Nine("tip", x, y, w, h, 18, 0.5 * SK.UIScale()) end
-- a loose sheet of paper with a torn edge
function UI.Sheet(x, y, w, h) UI.Nine("sheet", x, y, w, h, 40, 0.5 * SK.UIScale()) end
-- a cloth ribbon in any colour
function UI.Ribbon(x, y, w, h, col)
    local k = h / 64
    local e = floor(40 * k)
    UI.Part("ribbon", x, y, e, h, 0, 0, 40, 64, col)
    UI.Part("ribbon", x + e, y, w - e * 2, h, 40, 0, 176, 64, col)
    UI.Part("ribbon", x + w - e, y, e, h, 216, 0, 40, 64, col)
end
function UI.Rule(x, y, w, col)
    surface.SetDrawColor(col or Color(120, 86, 48, 150))
    surface.DrawRect(x, y, w, max(1, UI.S(1)))
end

-- an hourglass at work: the sand runs down, then the glass is turned over and it runs again.
-- Drawn from shapes, not from a picture, because the sand has to move. x, y = its centre.
local function turned(list, x, y, c, s)
    local o = {}
    for i, p in ipairs(list) do o[i] = {x = x + p[1] * c - p[2] * s, y = y + p[1] * s + p[2] * c} end
    -- polygons must go clockwise on screen or they are not drawn
    local a = 0
    for i = 1, #o do local p, q = o[i], o[i % #o + 1] a = a + p.x * q.y - q.x * p.y end
    if a < 0 then
        local r = {}
        for i = #o, 1, -1 do r[#r + 1] = o[i] end
        o = r
    end
    surface.DrawPoly(o)
end
local SAND, TURN = 2.6, 0.75        -- seconds the sand runs, seconds the glass takes to turn
function UI.Hourglass(x, y, size)
    local t = RealTime() % (SAND + TURN)
    local run = min(1, t / SAND)
    local k = max(0, (t - SAND) / TURN)
    -- slow start, quick middle, a soft stop a hair past upright and back
    local e = k * k * (3 - 2 * k)
    local a = math.pi * (e + math.sin(k * math.pi) * 0.06 * k)
    local c, s = math.cos(a), math.sin(a)
    local u = size / 34
    local function shape(...)
        local l = {...}
        for i, p in ipairs(l) do l[i] = {p[1] * u, p[2] * u} end
        turned(l, x, y, c, s)
    end
    draw.NoTexture()
    local W, H, N = 9.4, 12.6, 1.3      -- half width of a bulb, height of one, half width of the neck
    -- glass: the two bulbs with their bright edge
    for q = -1, 1, 2 do
        surface.SetDrawColor(70, 46, 26, 255)
        shape({-W - 1, q * H}, {-W - 1, q * 9}, {-N - 1.2, q * 0.2}, {N + 1.2, q * 0.2}, {W + 1, q * 9}, {W + 1, q * H})
        surface.SetDrawColor(226, 232, 226, 255)
        shape({-W, q * H}, {-W, q * 9}, {-N, q * 0.2}, {N, q * 0.2}, {W, q * 9}, {W, q * H})
    end
    -- how wide the inside is at a height, 0 at the neck
    local function wide(h) return h >= 9 and W - 0.9 or N + (W - 0.9 - N) * h / 9 end
    surface.SetDrawColor(214, 150, 54, 255)
    -- what is left above, its top sinking; volume goes faster near the neck
    local left = 10.6 * math.sqrt(max(0, 1 - run))
    if left > 0.3 then
        if left > 9 then shape({-wide(left), -left}, {-wide(9), -9}, {-N, 0}, {N, 0}, {wide(9), -9}, {wide(left), -left})
        else shape({-wide(left), -left}, {-N, 0}, {N, 0}, {wide(left), -left}) end
    end
    -- what has fallen: a mound growing from the bottom
    local up = 9.6 * (1 - math.sqrt(max(0, 1 - run)))
    if up > 0.2 then
        local b = H - 0.4
        local edge = b - up * 0.72
        shape({-wide(b), b}, {-wide(max(0, edge)), edge}, {0, b - up * 1.12}, {wide(max(0, edge)), edge}, {wide(b), b})
    end
    -- the thread of sand
    if run < 1 and t > 0.05 then shape({-0.7, 0}, {0.7, 0}, {0.7, H - 1}, {-0.7, H - 1}) end
    -- a shine on the glass
    surface.SetDrawColor(255, 255, 255, 120)
    shape({-W + 1.4, -11.4}, {-W + 2.8, -11.4}, {-W + 2.8, -8.6}, {-W + 1.4, -8.6})
    -- turned wooden ends with a brass line, and the two posts
    for q = -1, 1, 2 do
        surface.SetDrawColor(50, 28, 14, 255)
        shape({-12.6, q * H}, {12.6, q * H}, {12.6, q * (H + 4.2)}, {-12.6, q * (H + 4.2)})
        surface.SetDrawColor(136, 82, 40, 255)
        shape({-11.8, q * (H + 0.8)}, {11.8, q * (H + 0.8)}, {11.8, q * (H + 3.4)}, {-11.8, q * (H + 3.4)})
        surface.SetDrawColor(226, 176, 80, 255)
        shape({-11.8, q * (H + 0.8)}, {11.8, q * (H + 0.8)}, {11.8, q * (H + 1.5)}, {-11.8, q * (H + 1.5)})
        surface.SetDrawColor(112, 66, 32, 255)
        shape({q * 10.6, -H}, {q * 11.9, -H}, {q * 11.9, H}, {q * 10.6, H})
    end
end

function UI.Btn(x, y, w, h, state)
    UI.Nine("btn_" .. (state or "n"), x, y, w, h, 22, 0.5 * SK.UIScale())
end

function UI.Text(text, font, x, y, col, ax, ay, shadow)
    if shadow then
        draw.SimpleText(text, font, x + 1, y + 1, shadow == true and Color(0, 0, 0, 160) or shadow, ax, ay)
    end
    return draw.SimpleText(text, font, x, y, col or UI.INK, ax, ay)
end

function UI.Bar(x, y, w, h, frac, kind)
    frac = math.Clamp(frac or 0, 0, 1)
    UI.Nine("bar_back", x, y, w, h, 8, h / 24)
    if frac > 0 then
        local p = max(1, floor(h * 0.16))
        UI.Part("bar_" .. kind, x + p, y + p, max(1, (w - p * 2) * frac), h - p * 2)
    end
end

-- shorten text with an ellipsis so it fits a width
function UI.Fit(text, font, width)
    text = tostring(text or "")
    surface.SetFont(font)
    if surface.GetTextSize(text) <= width then return text end
    local out = text
    while #out > 1 do
        out = string.sub(out, 1, -2)
        -- never cut a multi-byte letter in half
        while #out > 0 and bit.band(string.byte(out, -1), 0xC0) == 0x80 do out = string.sub(out, 1, -2) end
        if #out > 0 and string.byte(out, -1) >= 0xC0 then out = string.sub(out, 1, -2) end
        if surface.GetTextSize(out .. "...") <= width then return out .. "..." end
    end
    return "..."
end

-- wrap text into lines that fit a width
function UI.Wrap(text, font, width)
    surface.SetFont(font)
    local out = {}
    for para in string.gmatch(text .. "\n", "(.-)\n") do
        local line = ""
        for word in string.gmatch(para, "%S+") do
            local try = line == "" and word or (line .. " " .. word)
            if surface.GetTextSize(try) > width and line ~= "" then
                out[#out + 1] = line
                line = word
            else
                line = try
            end
            -- a stretch wider than the plate on its own (Chinese has no spaces): cut between two letters
            while surface.GetTextSize(line) > width do
                local cut
                for a in string.gmatch(line, "()[%z\1-\127\194-\244][\128-\191]*") do
                    if a > 1 then
                        if surface.GetTextSize(string.sub(line, 1, a - 1)) > width then break end
                        cut = a
                    end
                end
                if not cut then break end
                out[#out + 1] = string.sub(line, 1, cut - 1)
                line = string.sub(line, cut)
            end
        end
        out[#out + 1] = line
    end
    return out
end

-- tooltip: list of {text, font, col} drawn near the cursor (call last in HUDPaint).
-- The plate is as wide as its longest line plus a margin on every side: no line ever touches the rim.
-- place = {x, y, right, bottom}: pin it to a corner instead of the mouse, so it never covers what it explains
UI.tip = nil
function UI.SetTip(lines, place) UI.tip, UI.tipPlace = lines, place end
local ONDARK = {}
local function onDark(col)
    -- the same colours people know from the parchment, bright enough for the dark plate
    if not col or col == UI.INK then return UI.PAPER end
    if col == UI.INK2 then return UI.SAND end
    if col == UI.INK3 then return UI.SAND2 end
    if col == UI.RED then return UI.ROSE end
    if col == UI.GREEN then return UI.MINT end
    return col
end
UI.OnDark = onDark
function UI.DrawTip(x0, y0)
    local lines = UI.tip
    local place = UI.tipPlace
    UI.tip, UI.tipPlace = nil, nil
    if not lines or #lines == 0 then return end
    local S = UI.S
    local mx, my = input.GetCursorPos()
    if x0 then mx, my = x0, y0 end
    local padX, padY, gap = S(18), S(14), S(3)
    local w, h = 0, 0
    local sizes = {}
    for i, l in ipairs(lines) do
        local font = l[2] or SK.F(17)
        surface.SetFont(font)
        local tw, th = surface.GetTextSize(l[1])
        if l.icons then
            for _, ic in ipairs(l.icons) do tw = tw + S(28) + surface.GetTextSize(ic[2]) + S(14) end
            th = max(th, S(26))
        end
        sizes[i] = th
        w = max(w, tw)
        h = h + th + gap + (i == 1 and #lines > 1 and S(5) or 0)
    end
    w, h = w + padX * 2, h + padY * 2 - gap
    local x, y = mx + S(20), my - h - S(10)
    if x + w > ScrW() - S(6) then x = mx - w - S(14) end
    if y < S(6) then y = my + S(26) end
    if place then x, y = place[3] and place[1] - w or place[1], place[4] and place[2] - h or place[2] end
    x, y = floor(math.Clamp(x, S(6), max(S(6), ScrW() - w - S(6)))), floor(math.Clamp(y, S(6), max(S(6), ScrH() - h - S(6))))
    UI.Plate(x, y, w, h)
    local yy = y + padY
    for i, l in ipairs(lines) do
        local xx = x + padX
        local font = l[2] or SK.F(17)
        local mid = yy + sizes[i] / 2
        if l.icons then
            for _, ic in ipairs(l.icons) do
                UI.Icon(ic[1], xx, mid - S(12), S(24))
                xx = xx + S(28)
                UI.Text(ic[2], font, xx, mid, onDark(ic[3] or l[3]), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
                surface.SetFont(font)
                xx = xx + surface.GetTextSize(ic[2]) + S(14)
            end
        end
        UI.Text(l[1], font, xx, mid, i == 1 and not l[3] and UI.GOLD or onDark(l[3]), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        yy = yy + sizes[i] + gap
        if i == 1 and #lines > 1 then
            UI.Rule(x + padX, yy, w - padX * 2, Color(204, 162, 84, 90))
            yy = yy + S(5)
        end
    end
end

-- cost line for tooltips: {{icon, text, colour}}
function UI.CostIcons(cost, have)
    local out = {}
    for _, r in ipairs(SK.RES) do
        local v = cost and cost[r]
        if v and v > 0 then
            local short = have and (have[r] or 0) < v
            out[#out + 1] = {"i_" .. r, tostring(v), short and UI.RED or UI.INK}
        end
    end
    return out
end

---------------------------------------------------------------- vgui controls

local function clickSound() SK.Snd.Play("click", 0.7) end
local function hoverSound() SK.Snd.Play("hover", 0.35) end

-- Every screen of the game is one of these. The skin decides what it is made of:
--   frame  oak frame and parchment       scroll  a hanging roll of parchment
--   book   an open book (two pages)      ledger  stitched leather with a sheet of paper in it
--   table  the war table
UI.open = UI.open or {}
function UI.AnyOpen()
    for f in pairs(UI.open) do
        -- a screen waiting behind another one is still open: only what is gone leaves the list
        if not IsValid(f) then UI.open[f] = nil
        elseif f:IsVisible() then return f end
    end
    return nil
end

local SKINS = {
    frame = {pad = {40, 84, 40, 36}, head = function(w) return UI.S(42), UI.S(30), w - UI.S(84) end, close = {34, 30}},
    scroll = {pad = {112, 138, 112, 100}, head = function(w) return UI.S(112), UI.S(78), w - UI.S(224) end, close = {100, 78}},
    book = {pad = {74, 104, 74, 66}, head = function(w) return UI.S(80), UI.S(50), w - UI.S(160) end, close = {20, 18}},
    ledger = {pad = {50, 100, 50, 44}, head = function(w) return UI.S(48), UI.S(36), w - UI.S(96) end, close = {28, 26}},
    table = {pad = {46, 92, 46, 42}, head = function(w) return UI.S(52), UI.S(36), w - UI.S(104) end, close = {40, 34}},
}

local FRAME = {}
function FRAME:Init()
    self:SetTitle("")
    self:ShowCloseButton(false)
    self:SetDraggable(false)
    self.title = ""
    self:SetSkinName("frame")
    local close = vgui.Create("DButton", self)
    close:SetText("")
    close:SetSize(UI.S(34), UI.S(34))
    close.Paint = function(s, w, h)
        UI.Btn(0, 0, w, h, s:IsDown() and "p" or (s:IsHovered() and "h" or "n"))
        UI.Icon("i_close", (w - UI.S(20)) / 2, (h - UI.S(20)) / 2, UI.S(20))
    end
    close.DoClick = function() clickSound() self:Close() end
    close.OnCursorEntered = hoverSound
    self.closeBtn = close
    self.born = RealTime()
    UI.open[self] = true
end
function FRAME:SetSkinName(name)
    self.skin = name
    local p = SKINS[name].pad
    self:DockPadding(UI.S(p[1]), UI.S(p[2]), UI.S(p[3]), UI.S(p[4]))
end
function FRAME:SetHeading(t, sub) self.title = t self.sub = sub end
function FRAME:OnRemove() UI.open[self] = nil end
function FRAME:PerformLayout(w, h)
    local c = SKINS[self.skin].close
    if IsValid(self.closeBtn) then self.closeBtn:SetPos(w - UI.S(34 + c[1]), UI.S(c[2])) end
end
function FRAME:Think()
    -- a short rise as the screen opens
    local k = math.Clamp((RealTime() - self.born) / 0.16, 0, 1)
    if self.risen ~= 1 then self:SetAlpha(255 * k) self.risen = k end
end
function FRAME:Paint(w, h)
    local S = UI.S
    local skin = self.skin
    if self.dim then
        local x, y = self:LocalToScreen(0, 0)
        DisableClipping(true)
        surface.SetDrawColor(8, 6, 4, 150)
        surface.DrawRect(-x, -y, ScrW(), ScrH())
        DisableClipping(false)
    end
    local ink, ink2 = UI.INK, UI.INK2
    if skin == "frame" then UI.Window(0, 0, w, h)
    elseif skin == "scroll" then
        -- the rollers keep their size however long the scroll hangs; only the sheet between them grows
        local e = min(S(96), floor(h / 3))
        surface.SetMaterial(UI.Pic("stockade/scroll.png"))
        surface.SetDrawColor(255, 255, 255, 255)
        local v = 136 / 1024
        surface.DrawTexturedRectUV(0, e, w, h - e * 2, 0, v, 1, 1 - v)
        surface.DrawTexturedRectUV(0, 0, w, e, 0, 0, 1, v)
        surface.DrawTexturedRectUV(0, h - e, w, e, 0, 1 - v, 1, 1)
    elseif skin == "book" then UI.Picture("stockade/book.png", 0, 0, w, h)
    elseif skin == "table" then
        UI.Picture("stockade/table.jpg", 0, 0, w, h)
        ink, ink2 = UI.PAPER, UI.SAND
    elseif skin == "ledger" then
        UI.Leather(0, 0, w, h)
        UI.Sheet(S(24), S(78), w - S(48), h - S(98))
        ink, ink2 = UI.GOLD, UI.SAND
    end
    local x, y, hw = SKINS[skin].head(w)
    local f = SK.F(34, "t")
    surface.SetFont(f)
    local tw = surface.GetTextSize(self.title or "")
    if skin == "scroll" then
        UI.Text(self.title or "", f, w / 2, y, ink, TEXT_ALIGN_CENTER)
        if self.sub then UI.Text(self.sub, SK.F(16), w / 2, y + S(38), ink2, TEXT_ALIGN_CENTER) end
    else
        UI.Text(self.title or "", f, x, y, ink, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP, skin == "table" or skin == "ledger")
        if self.sub then UI.Text(UI.Fit(self.sub, SK.F(17), hw - tw - S(80)), SK.F(17), x + tw + S(16), y + S(13), ink2) end
    end
    if skin == "frame" then UI.Rule(x, y + S(42), hw) end
end
vgui.Register("SKFrame", FRAME, "DFrame")

-- button
local BTN = {}
function BTN:Init()
    self:SetText("")
    self.label = ""
    self.font = SK.F(18, "B")
    self.icon = nil
end
function BTN:SetLabel(t, font) self.label = t if font then self.font = font end end
function BTN:SetIcon(i) self.icon = i end
function BTN:Paint(w, h)
    local st = self:GetDisabled() and "d" or (self:IsDown() and "p" or ((self:IsHovered() or self.active) and "h" or "n"))
    UI.Btn(0, 0, w, h, st)
    local col = self:GetDisabled() and Color(176, 168, 158) or UI.PAPER
    local dy = st == "p" and UI.S(1) or 0
    local shade = Color(20, 12, 6, 200)
    if self.icon then
        local is = min(UI.S(self.label == "" and 30 or 24), h - UI.S(8))
        if self.label == "" then
            UI.Icon(self.icon, (w - is) / 2, (h - is) / 2 + dy, is, self:GetDisabled() and Color(150, 145, 138) or nil)
        else
            local room = w - is - UI.S(30)
            local text = UI.Fit(self.label, self.font, room)
            surface.SetFont(self.font)
            local total = is + UI.S(8) + surface.GetTextSize(text)
            local x = (w - total) / 2
            UI.Icon(self.icon, x, (h - is) / 2 + dy, is, self:GetDisabled() and Color(150, 145, 138) or nil)
            UI.Text(text, self.font, x + is + UI.S(8), h / 2 + dy, col, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER, shade)
        end
    else
        UI.Text(UI.Fit(self.label, self.font, w - UI.S(20)), self.font, w / 2, h / 2 + dy, col, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, shade)
    end
    if self.help and self:IsHovered() then UI.VTip(self.help) end
end
-- a hint over any control: {title, text}
function BTN:SetHelp(title, text) self.help = {title, text} end
function BTN:OnCursorEntered() if not self:GetDisabled() then hoverSound() end end
function BTN:OnMousePressed(mc)
    if self:GetDisabled() then SK.Snd.Play("deny", 0.6) return end
    clickSound()
    baseclass.Get("DButton").OnMousePressed(self, mc)
end
vgui.Register("SKButton", BTN, "DButton")

-- a cycling choice: < value >
local CHO = {}
function CHO:Init()
    self.opts = {}
    self.idx = 1
    self.font = SK.F(17)
    self.enabled = true
    self:SetCursor("hand")
end
function CHO:SetOptions(opts, value)
    self.opts = opts
    self.idx = 1
    for i, o in ipairs(opts) do if o[1] == value then self.idx = i end end
end
function CHO:SetEnabled(b) self.enabled = b self:SetCursor(b and "hand" or "arrow") end
function CHO:Value() local o = self.opts[self.idx] return o and o[1] end
function CHO:OnMousePressed(mc)
    if not self.enabled or #self.opts == 0 then return end
    clickSound()
    local mx = self:CursorPos()
    local back = mc == MOUSE_RIGHT or mx < self:GetWide() * 0.35
    self.idx = (self.idx - 1 + (back and -1 or 1)) % #self.opts + 1
    if self.OnChange then self:OnChange(self:Value()) end
end
function CHO:Paint(w, h)
    local S = UI.S
    UI.Wood(0, 0, w, h)
    local o = self.opts[self.idx]
    local col = self.enabled and UI.PAPER or Color(170, 160, 150)
    local ar = self.enabled and #self.opts > 1 and min(S(18), h - S(12)) or 0
    -- a narrow box gives its room to what it says; a click still turns it
    if w < S(o and o.col and 112 or 76) then ar = 0 end
    local edge = o and o.col and S(4) or S(6)
    if ar > 0 then
        if o and o.col then ar = min(ar, S(15)) end
        -- the arrows are always there: a choice has to look like one before the mouse finds it
        local mx = self:CursorPos()
        local hov = self:IsHovered()
        local dim = Color(170, 160, 146)
        UI.Icon("i_left", edge, (h - ar) / 2, ar, hov and mx < w * 0.35 and color_white or dim)
        UI.Icon("i_right", w - edge - ar, (h - ar) / 2, ar, hov and mx >= w * 0.35 and color_white or dim)
    end
    local side = ar + (o and o.col and (ar > 0 and S(8) or S(9)) or S(10))
    local x0, room = side, w - side * 2
    if o and o.col then
        -- a colour is always the same small square with its name beside it, whichever colour it is:
        -- one size of letter that fits the longest name of the list
        local b = min(S(15), h - S(12))
        local gap = S(6)
        if self.fitW ~= w then
            self.fitW = w
            for _, size in ipairs({16, 15, 14, 13, 12}) do
                self.colFont = SK.F(size)
                surface.SetFont(self.colFont)
                local most = 0
                for _, p in ipairs(self.opts) do most = max(most, (surface.GetTextSize(p[2]))) end
                self.colW = most
                if most <= room - b - gap then break end
            end
        end
        local tw = min(self.colW, room - b - gap)
        local x = floor(w / 2 - (b + gap + tw) / 2)
        surface.SetDrawColor(14, 9, 5)
        surface.DrawRect(x - 1, floor((h - b) / 2) - 1, b + 2, b + 2)
        surface.SetDrawColor(o.col)
        surface.DrawRect(x, floor((h - b) / 2), b, b)
        UI.Text(UI.Fit(o[2], self.colFont, room - b - gap), self.colFont, x + b + gap, h / 2, col, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        return
    end
    UI.Text(UI.Fit(o and o[2] or "", self.font, room), self.font, x0 + room / 2, h / 2, col, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
end
vgui.Register("SKChoice", CHO, "DPanel")

-- on / off
local CHK = {}
function CHK:Init() self.on = false self.label = "" self.font = SK.F(17) self.enabled = true self:SetCursor("hand") end
function CHK:SetLabel(t) self.label = t end
function CHK:SetOn(b) self.on = b and true or false end
function CHK:OnMousePressed()
    if not self.enabled then return end
    clickSound()
    self.on = not self.on
    if self.OnChange then self:OnChange(self.on) end
end
function CHK:Paint(w, h)
    local s = min(h - UI.S(4), UI.S(26))
    local y = (h - s) / 2
    UI.Wood(0, y, s, s)
    if self:IsHovered() and self.enabled then
        surface.SetDrawColor(232, 190, 90, 40)
        surface.DrawRect(UI.S(3), y + UI.S(3), s - UI.S(6), s - UI.S(6))
    end
    if self.on then UI.Icon("i_check", UI.S(2), y + UI.S(1), s - UI.S(3)) end
    UI.Text(UI.Fit(self.label, self.font, w - s - UI.S(12)), self.font, s + UI.S(10), h / 2, self.dark and UI.PAPER or (self.enabled and UI.INK or UI.INK3), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
end
vgui.Register("SKCheck", CHK, "DPanel")

-- text entry
local ENT = {}
function ENT:Init()
    self:SetFont(SK.F(17))
    self:SetTextColor(UI.PAPER)
    self:SetCursorColor(UI.GOLD)
    self:SetHighlightColor(Color(200, 150, 60, 120))
    self:SetPaintBackground(false)
end
function ENT:Paint(w, h)
    UI.Wood(0, 0, w, h)
    self:DrawTextEntryText(UI.PAPER, Color(200, 150, 60, 120), UI.GOLD)
    if self:GetText() == "" and self.hint and not self:HasFocus() then
        UI.Text(self.hint, self:GetFont(), UI.S(8), h / 2, Color(150, 136, 110), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    end
end
vgui.Register("SKEntry", ENT, "DTextEntry")

-- scrolling list with an oak scrollbar
function UI.Scroll(parent)
    local sp = vgui.Create("DScrollPanel", parent)
    local bar = sp:GetVBar()
    bar:SetWide(UI.S(12))
    bar:SetHideButtons(true)
    bar.Paint = function(s, w, h)
        surface.SetDrawColor(60, 40, 22, 90)
        surface.DrawRect(floor(w / 2) - 1, UI.S(4), 2, h - UI.S(8))
    end
    bar.btnGrip.Paint = function(s, w, h) UI.Btn(0, 0, w, h, (s:IsHovered() or s.Depressed) and "h" or "n") end
    sp.Paint = nil
    return sp
end

-- simple text label
function UI.Label(parent, text, font, col)
    local l = vgui.Create("DLabel", parent)
    l:SetText(text or "")
    l:SetFont(font or SK.F(17))
    l:SetTextColor(col or UI.INK)
    return l
end

-- section heading inside a window: red ink, a hairline and a small diamond at its end
function UI.Heading(parent, text, dark)
    local p = vgui.Create("DPanel", parent)
    p:SetTall(UI.S(36))
    p.Paint = function(s, w, h)
        local f = SK.F(23, "t")
        UI.Text(text, f, 0, h / 2, dark and UI.GOLD or UI.RED, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        surface.SetFont(f)
        local tw = surface.GetTextSize(text)
        local x = tw + UI.S(12)
        local col = dark and Color(204, 162, 84, 110) or Color(120, 86, 48, 150)
        UI.Rule(x, floor(h / 2), w - x - UI.S(8), col)
        draw.NoTexture()
        surface.SetDrawColor(col)
        local cx, cy, r = w - UI.S(5), floor(h / 2), UI.S(4)
        surface.DrawPoly({{x = cx, y = cy - r}, {x = cx + r, y = cy}, {x = cx, y = cy + r}, {x = cx - r, y = cy}})
    end
    return p
end

-- wrapped text that takes the height it needs
function UI.Note(parent, text, size, col, lh)
    local p = vgui.Create("DPanel", parent)
    size = size or 16
    local line = UI.S(lh or size * 1.35)
    p:SetTall(line)
    p.PerformLayout = function(s, w)
        if s.lw == w then return end
        s.lw = w
        s.lines = UI.Wrap(text, SK.F(size), w - UI.S(4))
        s:SetTall(#s.lines * line + UI.S(4))
    end
    p.Paint = function(s)
        for i, l in ipairs(s.lines or {}) do UI.Text(l, SK.F(size), 0, (i - 1) * line, col or UI.INK2) end
    end
    return p
end

-- hints for controls in windows, drawn above everything in the same style as on the field
function UI.VTip(help)
    UI.vtip = help
    UI.vtipAt = FrameNumber()
end
hook.Add("DrawOverlay", "Stockade_VTip", function()
    local h = UI.vtip
    if not h or FrameNumber() - (UI.vtipAt or 0) > 1 then UI.vtip = nil return end
    local lines = {{h[1], SK.F(18, "B")}}
    if h[2] and h[2] ~= "" then
        for _, l in ipairs(UI.Wrap(h[2], SK.F(16), UI.S(340))) do lines[#lines + 1] = {l, SK.F(16), UI.SAND} end
    end
    local keep = UI.tip
    UI.tip = lines
    UI.DrawTip()
    UI.tip = keep
end)

-- a question with two answers, above whatever is open
function UI.Ask(title, text, yes, fn, no)
    local S = UI.S
    local fr = vgui.Create("SKFrame")
    local w = S(520)
    local lines = UI.Wrap(text, SK.F(18), w - S(90))
    fr:SetSize(w, S(84 + 36 + 60) + #lines * S(25))
    fr:Center()
    fr:MakePopup()
    fr:SetHeading(title)
    fr.dim = true
    local note = UI.Note(fr, text, 18, UI.INK, 25)
    note:Dock(TOP)
    local foot = vgui.Create("DPanel", fr)
    foot:Dock(BOTTOM)
    foot:SetTall(S(42))
    foot.Paint = nil
    local a = vgui.Create("SKButton", foot)
    a:Dock(RIGHT)
    a:SetWide(S(180))
    a:SetLabel(yes, SK.F(17, "B"))
    a.active = true
    a.DoClick = function() fr:Close() fn() end
    local b = vgui.Create("SKButton", foot)
    b:Dock(RIGHT)
    b:DockMargin(0, 0, S(10), 0)
    b:SetWide(S(150))
    b:SetLabel(no or SK.T("cfg_cancel"), SK.F(17, "B"))
    b.DoClick = function() fr:Close() end
    return fr
end

-- Screens leave the world running: a key that was down when one opened must not keep the body moving,
-- and the noclip key still works with a screen on top.
local MOVE = {["+forward"] = IN_FORWARD, ["+back"] = IN_BACK, ["+moveleft"] = IN_MOVELEFT, ["+moveright"] = IN_MOVERIGHT,
    ["+jump"] = IN_JUMP, ["+duck"] = IN_DUCK, ["+speed"] = IN_SPEED}
local function keyOf(bind)
    local n = input.LookupBinding(bind, true)
    return n and input.GetKeyCode(n)
end
hook.Add("CreateMove", "Stockade_Screens", function(cmd)
    if not UI.AnyOpen() then return end
    local typing = vgui.GetKeyboardFocus() ~= nil and IsValid(vgui.GetKeyboardFocus()) and vgui.GetKeyboardFocus():GetClassName() == "TextEntry"
    local held = {}
    for bind, key in pairs(MOVE) do
        local k = keyOf(bind)
        held[bind] = k and not typing and input.IsButtonDown(k) or false
        if not held[bind] then cmd:RemoveKey(key) end
    end
    if not held["+forward"] and not held["+back"] then cmd:SetForwardMove(0) end
    if not held["+moveleft"] and not held["+moveright"] then cmd:SetSideMove(0) end
    if not held["+jump"] and not held["+duck"] then cmd:SetUpMove(0) end
end)
local noclipDown, noclipAt, noclipWas
hook.Add("Think", "Stockade_Screens", function()
    local k = UI.AnyOpen() and keyOf("noclip")
    if not k then noclipDown, noclipAt = nil, nil return end
    local typing = IsValid(vgui.GetKeyboardFocus()) and vgui.GetKeyboardFocus():GetClassName() == "TextEntry"
    local down = input.IsButtonDown(k) and not typing
    if down and noclipDown == false then noclipAt, noclipWas = RealTime() + 0.12, LocalPlayer():GetMoveType() end
    noclipDown = down
    -- if the game itself already answered the key there is nothing left to do
    if noclipAt and RealTime() > noclipAt then
        noclipAt = nil
        if LocalPlayer():GetMoveType() == noclipWas then RunConsoleCommand("noclip") end
    end
end)
