-- Stockade: mouse and keyboard. Selecting, ordering, placing buildings, hotkeys.
SK = SK or {}
SK.Input = SK.Input or {}
local I = SK.Input
local C = SK.C
local Cam = SK.Cam
local W = SK.World
local floor, min, max, abs, sqrt = math.floor, math.min, math.max, math.abs, math.sqrt
local PS = SK.POS_SCALE


I.marks = I.marks or {}
I.cmd = nil          -- "amove" | "rally" | nil
I.page = nil         -- build menu page for peasants: "eco" | "mil"

hook.Add("StartChat", "Stockade_Input", function() I.chatOpen = true end)
hook.Add("FinishChat", "Stockade_Input", function() I.chatOpen = false end)

---------------------------------------------------------------- what is ours

function I.SelList()
    local units, blds = {}, {}
    for id in pairs(C.sel) do
        if C.units and C.units[id] then units[#units + 1] = C.units[id]
        elseif C.blds and C.blds[id] then blds[#blds + 1] = C.blds[id]
        else C.sel[id] = nil end
    end
    table.sort(units, function(a, b) return a.id < b.id end)
    return units, blds
end

function I.OwnSelectedUnits()
    local out = {}
    for id in pairs(C.sel) do
        local u = C.units and C.units[id]
        if u and u.f == C.myF then out[#out + 1] = id end
    end
    table.sort(out)
    return out
end

function I.OwnSelectedBuildings()
    local out = {}
    for id in pairs(C.sel) do
        local b = C.blds and C.blds[id]
        if b and b.f == C.myF then out[#out + 1] = b end
    end
    return out
end

function I.Peasants()
    local out = {}
    for id in pairs(C.sel) do
        local u = C.units and C.units[id]
        if u and u.f == C.myF and u.t == "peasant" then out[#out + 1] = id end
    end
    return out
end

function I.CanAct()
    return C.myF and C.alive and C.lobby and C.lobby.phase == "match" and not C.paused
end

---------------------------------------------------------------- sending orders

local function writePos(x, y)
    net.WriteUInt(math.Clamp(floor(x * PS + 0.5), 0, 65535), 16)
    net.WriteUInt(math.Clamp(floor(y * PS + 0.5), 0, 65535), 16)
end

function I.Order(op, fn)
    if not I.CanAct() then return end
    net.Start("sk_order")
    net.WriteUInt(SK.OP_C[op], 5)
    fn()
    net.SendToServer()
end

SK.OP_C = {smart = 1, move = 2, amove = 3, stop = 4, place = 5, wall = 6, train = 7, research = 8, cancel = 9,
    rally = 10, gate = 11, delete = 12, unload = 13, form = 14, house = 15, deal = 16, tribute = 17, king = 18}

function I.Train(b, ut, n)
    I.Order("train", function()
        net.WriteUInt(b.id, SK.ID_BITS)
        net.WriteUInt(SK.UNIT_IDX[ut], 5)
        net.WriteUInt(n or 1, 4)
    end)
end

function I.Research(b, tech)
    I.Order("research", function()
        net.WriteUInt(b.id, SK.ID_BITS)
        net.WriteUInt(SK.TECH_IDX[tech], 5)
    end)
end

-- one more floor on these houses
function I.HouseUp(list)
    local ids = {}
    for _, b in ipairs(list) do ids[#ids + 1] = b.id end
    if #ids > 0 then I.Order("house", function() SK.WriteIds(ids) end) SK.Snd.Play("place", 0.7) end
end

-- at the market: lots of a hundred for gold, or gold for them
function I.Deal(res, buy, lots)
    I.Order("deal", function()
        net.WriteUInt(SK.RESIDX[res], 3)
        net.WriteBool(buy and true or false)
        net.WriteUInt(math.Clamp(lots or 1, 1, 10), 4)
    end)
end

-- goods for another realm, friend or foe
function I.Tribute(to, res, n)
    I.Order("tribute", function()
        net.WriteUInt(to, 5)
        net.WriteUInt(SK.RESIDX[res], 3)
        net.WriteUInt(math.Clamp(floor(n), 1, 1048575), 20)
    end)
end

-- how many a ship or a horse holds: our own ports may have made the holds deeper
function I.CargoRoom(u)
    local d = SK.Units[u.t]
    local n = d.cargo or 0
    if d.naval and n > 0 and u.f == C.myF and C.techs and C.techs.holds then n = n + 8 end
    return n
end

function I.CancelQ(b, idx)
    I.Order("cancel", function()
        net.WriteUInt(b.id, SK.ID_BITS)
        net.WriteUInt(idx or 0, 4)
    end)
end

function I.Gate(b, mode)
    I.Order("gate", function()
        net.WriteUInt(b.id, SK.ID_BITS)
        net.WriteUInt(mode == "open" and 1 or (mode == "locked" and 2 or 0), 2)
    end)
end

function I.Stop()
    local ids = I.OwnSelectedUnits()
    if #ids == 0 then return end
    I.Order("stop", function() SK.WriteIds(ids) end)
end

-- the king changes what he calls to the soldiers around him; false while he has to wait
function I.KingWait(k) return max(0, SK.KING_WAIT - (SK.Now() - (k.cmdAt or -99))) end
function I.KingCmd(cmd)
    local k = SK.KingOf(C.myF)
    if not k or (k.cmd or "guard") == cmd then return end
    if I.KingWait(k) > 0 then SK.Snd.Play("deny", 0.5) return end
    I.Order("king", function() net.WriteUInt(cmd == "war" and 1 or 2, 2) end)
    SK.Snd.Play(cmd == "war" and "ack_attack" or "ack_move", 0.7)
end

-- the formation armies march in; remembered for the whole match
function I.Form(name)
    for k, v in ipairs(SK.FORMS) do
        if v == name then
            C.form = name
            I.Order("form", function() net.WriteUInt(k - 1, 2) end)
            return
        end
    end
end

function I.Unload()
    local ids = {}
    for _, id in ipairs(I.OwnSelectedUnits()) do
        local u = C.units[id]
        if u and SK.Units[u.t].cargo and (u.carry or 0) > 0 then ids[#ids + 1] = id end
    end
    if #ids == 0 then return end
    I.Order("unload", function() SK.WriteIds(ids) end)
end

function I.Delete()
    local ids = {}
    for id in pairs(C.sel) do
        local e = (C.units and C.units[id]) or (C.blds and C.blds[id])
        if e and e.f == C.myF then ids[#ids + 1] = id end
    end
    if #ids == 0 then return end
    -- press twice: a building is a lot of work to lose by accident
    if not I.delArm or CurTime() - I.delArm > 2 then
        I.delArm = CurTime()
        SK.Toast(SK.T("h_delete_again"), "bad")
        return
    end
    I.delArm = nil
    I.Order("delete", function() SK.WriteIds(ids) end)
end

local function mark(x, y, kind)
    I.marks[#I.marks + 1] = {x = x, y = y, kind = kind, t = CurTime()}
    if #I.marks > 12 then table.remove(I.marks, 1) end
end

I.WritePos, I.Mark = writePos, mark

---------------------------------------------------------------- picking

local function unitScreenRadius(pos, worldR)
    local o = Cam.view and Cam.view[1] or EyePos()
    local d = pos:Distance(o)
    return worldR / max(1, d) * ScrH() * 1.25
end

-- how much room each one takes on the screen and on the ground, for the mouse and for the rings
local BIG = {knight = 22, ram = 22, catapult = 22, cannon = 30, bear = 24, transport = 34, warship = 34, trojan = 30, cart = 26}
function I.RingOf(t) return BIG[t] or 14 end

function I.PickUnit(mx, my, onlyOwn)
    local best, bd
    for _, u in pairs(C.units or {}) do
        if not onlyOwn or u.f == C.myF then
            local p = W.UnitPos(u)
            local big = BIG[u.t] ~= nil
            local sx, sy, ok = Cam.ToScreen(p + Vector(0, 0, big and 26 or (u.t == "wolf" and 16 or 24)))
            if ok then
                -- a ship is a big thing: anywhere on the hull will do
                local r = unitScreenRadius(p, SK.Units[u.t].naval and 58 or (big and 34 or 22))
                local d = (sx - mx) ^ 2 + (sy - my) ^ 2
                if d < r * r and (not bd or d < bd) then best, bd = u, d end
            end
        end
    end
    return best
end

-- the transport (or the wooden horse) of ours that a right click here would board: only when people who fit in are
-- picked. It comes before whoever is standing around it, so a crowded beach does not get in the way of the click
function I.PickFerry(mx, my)
    local walkers, small = false, false
    for id in pairs(C.sel) do
        local u = C.units and C.units[id]
        local d = u and u.f == C.myF and SK.Units[u.t]
        if d and not d.naval and not d.cargo then
            walkers = true
            if SK.FitsHorse(d) then small = true break end
        end
    end
    if not walkers then return nil end
    local best, bd
    for _, u in pairs(C.units or {}) do
        local d = SK.Units[u.t]
        if u.f == C.myF and d.cargo and (small or not d.horse) then
            local p = W.UnitPos(u)
            local sx, sy, ok = Cam.ToScreen(p + Vector(0, 0, 30))
            local r = unitScreenRadius(p, 64)
            local d = (sx - mx) ^ 2 + (sy - my) ^ 2
            if ok and d < r * r and (not bd or d < bd) then best, bd = u, d end
        end
    end
    return best
end

local pH = {}
local function propH(b)
    if pH[b.t] then return pH[b.t] end
    if b.def.line then return 6 end
    local h = 40
    for _, d in ipairs(SK.Props[b.t] or SK.Props[(b.t == "wall" and "wall" or "palisade") .. "_post"] or {}) do
        if d.p then h = max(h, d.p[6] or 0) end
    end
    pH[b.t] = h
    return h
end

function I.PickBuilding(mx, my)
    local g = C.G
    if not g or not C.blds then return nil end
    local o, d = Cam.Ray(mx, my)
    local best, bd
    local CS = SK.CELL
    -- people walk on roads and bridges: a click there means the ground, unless Alt asks for the thing itself
    local alt = input.IsKeyDown(KEY_LALT)
    for _, b in pairs(C.blds) do
        local line = b.def.line and b.done and not alt
        local bz = b.def.line and b.done and g.hz[g:Idx(b.x, b.y) or 1] or b.bz or g.hz[g:Idx(b.x, b.y) or 1] or g.oz
        local h = b.done and propH(b) or max(20, propH(b) * b.prog)
        local mins = Vector(g.ox + b.x * CS, g.oy + b.y * CS, bz - 4)
        local maxs = Vector(g.ox + (b.x + b.w) * CS, g.oy + (b.y + b.h) * CS, bz + h)
        local hit = not line and not SK.Hidden(b) and util.IntersectRayWithOBB(o, d * 50000, vector_origin, angle_zero, mins, maxs)
        if hit then
            local dist = hit:DistToSqr(o)
            if not bd or dist < bd then best, bd = b, dist end
        end
    end
    return best
end

function I.PickNode(mx, my, gx, gy)
    local g = C.G
    if not g or not gx or not C.nodes then return nil end
    local o, d = Cam.Ray(mx, my)
    local best, bd
    local CS = SK.CELL
    for _, n in pairs(C.nodes) do
        if abs(n.x + 0.5 - gx) < 3.5 and abs(n.y + 0.5 - gy) < 3.5 then
            local z = g.hz[g:Idx(n.x, n.y)] or g.oz
            local h = n.t == "tree" and 110 or 34
            local mins = Vector(g.ox + n.x * CS + 6, g.oy + n.y * CS + 6, z - 4)
            local maxs = Vector(g.ox + (n.x + 1) * CS - 6, g.oy + (n.y + 1) * CS - 6, z + h)
            local hit = util.IntersectRayWithOBB(o, d * 50000, vector_origin, angle_zero, mins, maxs)
            if hit then
                local dist = hit:DistToSqr(o)
                if not bd or dist < bd then best, bd = n, dist end
            end
        end
    end
    return best
end

-- an unopened chest under the mouse
function I.PickChest(mx, my, gx, gy)
    local g = C.G
    if not g or not gx or not C.chests then return nil end
    local o, d = Cam.Ray(mx, my)
    local best, bd
    local CS = SK.CELL
    for _, c in pairs(C.chests) do
        if not c.opened and not SK.Hidden(c) and abs(c.x + 0.5 - gx) < 3 and abs(c.y + 0.5 - gy) < 3 then
            local z = g.hz[g:Idx(c.x, c.y)] or g.oz
            local mins = Vector(g.ox + c.x * CS + 4, g.oy + c.y * CS + 4, z - 4)
            local maxs = Vector(g.ox + (c.x + 1) * CS - 4, g.oy + (c.y + 1) * CS - 4, z + 30)
            local hit = util.IntersectRayWithOBB(o, d * 50000, vector_origin, angle_zero, mins, maxs)
            if hit then
                local dist = hit:DistToSqr(o)
                if not bd or dist < bd then best, bd = c, dist end
            end
        end
    end
    return best
end

-- what is under the mouse: unit, building, chest or node
function I.Hover(mx, my, plain)
    local gx, gy = Cam.Pick(mx, my)
    local s = not plain and I.PickFerry(mx, my)
    if s then return s, "u", gx, gy, true end
    local u = I.PickUnit(mx, my)
    if u then return u, "u", gx, gy end
    local b = I.PickBuilding(mx, my)
    if b then return b, "b", gx, gy end
    local c = I.PickChest(mx, my, gx, gy)
    if c then return c, "c", gx, gy end
    local n = I.PickNode(mx, my, gx, gy)
    if n then return n, "n", gx, gy end
    return nil, nil, gx, gy
end

---------------------------------------------------------------- placement

function I.StartPlace(t)
    if not I.CanAct() then return end
    local def = SK.Buildings[t]
    if not def then return end
    if def.need and not C.techs[def.need] then
        SK.Snd.Play("deny")
        SK.Toast(SK.T("s_req", SK.T("t_" .. def.need)), "bad")
        return
    end
    if t == "tower" then
        local n, cap = I.Towers()
        if cap and n >= cap then
            SK.Snd.Play("deny")
            SK.Toast(SK.T("n_cant_towers", cap), "bad")
            return
        end
    end
    if not SK.CanAfford(def.cost) then
        SK.Snd.Play("deny")
        SK.Toast(SK.T("n_cant_cost"), "bad")
        return
    end
    C.placing = {t = t, rot = C.placing and C.placing.rot or 0}
    I.cmd = nil
    SK.Snd.Play("click")
end

function SK.CanAfford(cost)
    for r, v in pairs(cost or {}) do
        if (C.res and C.res[r] or 0) < v then return false end
    end
    return true
end

-- how many towers our realm has, going up or standing, and how many the rules allow (nil = no limit)
function I.Towers()
    local n, cap = 0, C.set and C.set.towers or 12
    for _, b in pairs(C.blds or {}) do if b.t == "tower" and b.f == C.myF then n = n + 1 end end
    return n, cap > 0 and cap or nil
end

-- the field a coop here would belong to: the nearest one of ours that has none yet
function I.CoopField(x, y)
    local coops, taken = {}, {}
    for _, b in pairs(C.blds or {}) do if b.def.coop and b.f == C.myF then coops[#coops + 1] = b end end
    table.sort(coops, function(a, b) return a.id < b.id end)
    local function nearest(px, py)
        local best, bd
        for _, b in pairs(C.blds or {}) do
            if b.f == C.myF and b.def.farm and not b.def.fish and b.done and not taken[b.id] then
                local d = max(b.x - (px + 2), px - (b.x + b.w), b.y - (py + 2), py - (b.y + b.h), 0)
                if d <= SK.COOP_NEAR and (not bd or d < bd or (d == bd and b.id < best.id)) then best, bd = b, d end
            end
        end
        return best
    end
    for _, c in ipairs(coops) do
        local b = nearest(c.x, c.y)
        if b then taken[b.id] = true end
    end
    return nearest(x, y)
end

-- the pieces a bridge or a road from here to there would take, planned by the server's own rules
function I.LineCells(t, x0, y0, x1, y1)
    local g, road = C.G, SK.Buildings[t].road
    return SK.LinePlan(t, g, x0, y0, x1, y1, function(i)
        if g.lay[i] or not (SK.CellExplored(i) or (not road and g.ter[i] == 3)) then return false end
        if C.nodeAt and C.nodeAt[i] and C.nodes[C.nodeAt[i]] then return false end
        local b = C.occ[i] and C.blds[C.occ[i]]
        return not b or (road and b.def.gate) or false
    end)
end

-- the same rules the server uses, from what this client knows. Returns whether it can stand there, what is in
-- the way ("tree", "rock", "building"...) and which cells of the plot are the trouble (row by row from 0)
function I.CanPlaceHere(t, x, y, rot)
    local g = C.G
    local def = SK.Buildings[t]
    local w, h = SK.Footprint(t, rot)
    local lo, hi = math.huge, -math.huge
    local bad, why = {}, nil
    local function no(k, r) bad[k] = true why = why or r end
    for yy = y, y + h - 1 do
        for xx = x, x + w - 1 do
            local k = (yy - y) * w + (xx - x)
            local i = g:Idx(xx, yy)
            if not i then no(k, "edge")
            elseif not SK.CellExplored(i) then no(k, "unseen")
            else
                -- a wall climbs where nothing else can stand
                if g.ter[i] ~= 0 and not (def.wall and g.ter[i] == 4) and not ((def.wall or def.gate) and g.under[i]) then no(k, g.ter[i] == 3 and "water" or (g.mt and g.mt[i] and "mountain" or "terrain"))
                elseif g.head and g.head[i] and g.head[i] < (def.tall or 100) then no(k, "ceiling") end
                local o = C.occ[i]
                if o then
                    local b = C.blds[o]
                    if not (def.overWall and b and b.f == C.myF and b.def.wall and b.done) then no(k, "building") end
                end
                local n = C.nodeAt and C.nodeAt[i] and C.nodes[C.nodeAt[i]]
                if n then no(k, n.t == "tree" and "tree" or (n.t == "berries" and "bush" or "rock")) end
                local z = g.hz[i]
                lo, hi = min(lo, z), max(hi, z)
            end
        end
    end
    for _, c in pairs(C.chests or {}) do
        if not c.opened and (c.found or C.fogOff) and c.x >= x and c.x < x + w and c.y >= y and c.y < y + h then
            no((c.y - y) * w + (c.x - x), "chest")
        end
    end
    if why then return false, why, bad end
    if t == "tower" then
        local n, cap = I.Towers()
        if cap and n >= cap then return false, "towers" end
    end
    if (def.port or def.fish) and g:ShoreCount(x, y, w, h) < 3 then return false, "shore" end
    if def.coop and not I.CoopField(x, y) then return false, "field" end
    if hi - lo > (def.wall and 60 or (def.farm and 40 or 34)) then return false, "slope" end
    return true
end

local function placeOrigin(t, gx, gy, rot)
    local w, h = SK.Footprint(t, rot)
    return floor(gx - w / 2 + 0.5), floor(gy - h / 2 + 0.5)
end

function I.DoPlace(gx, gy, keep)
    local P = C.placing
    if not P then return end
    local def = SK.Buildings[P.t]
    local ids = I.Peasants()
    if def.wall or def.line then
        local x, y = floor(gx), floor(gy)
        if not P.wallFrom then
            P.wallFrom = {x, y}
            return
        end
        local from = P.wallFrom
        if def.line and #I.LineCells(P.t, from[1], from[2], x, y) == 0 then
            SK.Snd.Play("deny")
            SK.Toast(SK.T("n_cant_" .. P.t), "bad")
            return
        end
        I.Order("wall", function()
            net.WriteUInt(SK.BLD_IDX[P.t], 5)
            net.WriteUInt(math.Clamp(from[1], 0, 511), 9)
            net.WriteUInt(math.Clamp(from[2], 0, 511), 9)
            net.WriteUInt(math.Clamp(x, 0, 511), 9)
            net.WriteUInt(math.Clamp(y, 0, 511), 9)
            SK.WriteIds(ids)
        end)
        SK.Snd.Play("place")
        P.wallFrom = nil
        if not keep then C.placing = nil end
        return
    end
    local x, y = placeOrigin(P.t, gx, gy, P.rot)
    local ok, why = I.CanPlaceHere(P.t, x, y, P.rot)
    if ok and not SK.CanAfford(def.cost) then ok, why = false, "cost" end
    if not ok then
        SK.Snd.Play("deny")
        SK.Toast(SK.T("pl_" .. why), "bad")
        return
    end
    I.Order("place", function()
        net.WriteUInt(SK.BLD_IDX[P.t], 5)
        net.WriteUInt(math.Clamp(x, 0, 511), 9)
        net.WriteUInt(math.Clamp(y, 0, 511), 9)
        net.WriteUInt((P.rot or 0) % 4, 2)
        SK.WriteIds(ids)
        net.WriteBool(keep and true or false)
    end)
    SK.Snd.Play("place")
    if not keep or not SK.CanAfford(def.cost) then C.placing = nil end
end

---------------------------------------------------------------- selecting

local function selectUnits(list, add)
    if not add then C.sel = {} end
    for _, u in ipairs(list) do C.sel[u.id] = true end
    if #list > 0 then
        I.page = nil
        local u = list[1]
        if u.f == C.myF then SK.Snd.Play("click", 0.5) end
    end
end

function I.BoxSelect(x0, y0, x1, y1, add)
    local ax, bx = min(x0, x1), max(x0, x1)
    local ay, by = min(y0, y1), max(y0, y1)
    local mine, army = {}, {}
    for _, u in pairs(C.units or {}) do
        if u.f == C.myF then
            local sx, sy, ok = Cam.ToScreen(W.UnitPos(u) + Vector(0, 0, 20))
            if ok and sx >= ax and sx <= bx and sy >= ay and sy <= by then
                mine[#mine + 1] = u
                local cls = SK.Units[u.t].class
                if cls ~= "worker" and cls ~= "trade" then army[#army + 1] = u end
            end
        end
    end
    -- soldiers before workers, like a commander would want
    local pick = #army > 0 and not input.IsKeyDown(KEY_LALT) and army or mine
    if #pick == 0 then
        if not add then C.sel = {} end
        return
    end
    selectUnits(pick, add)
end

function I.SelectSameOnScreen(t)
    local list = {}
    for _, u in pairs(C.units or {}) do
        if u.f == C.myF and u.t == t then
            local sx, sy, ok = Cam.ToScreen(W.UnitPos(u))
            if ok and sx > 0 and sy > 0 and sx < ScrW() and sy < ScrH() then list[#list + 1] = u end
        end
    end
    selectUnits(list, false)
end

function I.ClickSelect(mx, my, add, double)
    local e, kind = I.Hover(mx, my, true)
    if kind == "u" then
        if double or input.IsKeyDown(KEY_LCONTROL) then
            if e.f == C.myF then I.SelectSameOnScreen(e.t) return end
        end
        if add and e.f == C.myF then
            if C.sel[e.id] then C.sel[e.id] = nil else C.sel[e.id] = true end
            return
        end
        C.sel = {[e.id] = true}
        I.page = nil
        if e.f == C.myF then SK.Snd.Play(e.t == "knight" and "horse" or "click", 0.6) end
        return
    end
    if kind == "b" then
        if double and e.f == C.myF and not e.def.hall then
            C.sel = {}
            for _, b in pairs(C.blds) do if b.f == C.myF and b.t == e.t then C.sel[b.id] = true end end
            return
        end
        C.sel = {[e.id] = true}
        I.page = nil
        SK.Snd.Play("click", 0.5)
        return
    end
    if kind == "n" then
        C.sel = {}
        I.nodeInfo = e
        return
    end
    if not add then C.sel = {} I.nodeInfo = nil end
end

---------------------------------------------------------------- right click: the order

-- what the picked ones would do with this building besides walking to it: "man" a wall of ours, "trade" at a market
function I.UseOf(b)
    local wall = b.t == "wall" and b.done and b.f == C.myF
    local shop = (b.def.market or b.def.hall) and b.done
    if not wall and not shop then return nil end
    for id in pairs(C.sel) do
        local u = C.units and C.units[id]
        local d = u and u.f == C.myF and SK.Units[u.t]
        if d then
            if shop and d.trade then return "trade" end
            if wall and d.class == "archer" and d.pop <= 1 then return "man" end
        end
    end
    return nil
end

function I.Command(mx, my, queue)
    local e, kind, gx, gy, ferry = I.Hover(mx, my)
    if ferry then gx, gy = e.x, e.y end
    if not gx then return end
    local ids = I.OwnSelectedUnits()
    if #ids > 0 then
        local tid = (kind and e.id) or 0
        -- one of our own people is no target, except the transport that takes the others aboard
        if kind == "u" and SK.Allied(e.f) and not ferry then tid = 0 end
        local use = kind == "b" and I.UseOf(e)
        local attack = (kind == "u" or kind == "b") and not SK.Allied(e.f) and use ~= "trade"
        I.Order("smart", function()
            SK.WriteIds(ids)
            writePos(gx, gy)
            net.WriteUInt(tid, SK.ID_BITS)
            net.WriteBool(queue)
        end)
        mark(gx, gy, attack and "attack" or ((ferry or use or kind == "n" or kind == "c") and "gather" or "move"))
        SK.Snd.Play(attack and "ack_attack" or "ack_move", 0.55)
        return
    end
    local blds = I.OwnSelectedBuildings()
    if #blds > 0 then
        local bids = {}
        for _, b in ipairs(blds) do if b.def.trains then bids[#bids + 1] = b.id end end
        if #bids == 0 then return end
        I.Order("rally", function()
            SK.WriteIds(bids)
            writePos(gx, gy)
            local tid = (kind == "n" or (kind == "b" and e.f == C.myF and e.def.farm)) and e.id or 0
            net.WriteUInt(tid, SK.ID_BITS)
        end)
        mark(gx, gy, "rally")
        SK.Snd.Play("click")
    end
end

function I.AttackMove(gx, gy, queue)
    local ids = I.OwnSelectedUnits()
    if #ids == 0 then return end
    I.Order("amove", function()
        SK.WriteIds(ids)
        writePos(gx, gy)
        net.WriteBool(queue)
    end)
    mark(gx, gy, "attack")
    SK.Snd.Play("ack_attack", 0.55)
end

---------------------------------------------------------------- the catcher: a screen-sized panel under the HUD

local CATCH = {}
function CATCH:Init()
    self:SetMouseInputEnabled(true)
    self:SetKeyboardInputEnabled(false)
    self:SetCursor("arrow")
end
function CATCH:Paint() end

function CATCH:OnMousePressed(mc)
    local mx, my = input.GetCursorPos()
    -- the HUD first
    if SK.HUD and SK.HUD.Click(mx, my, mc) then return end
    if not C.G then
        if SK.Editor and SK.Editor.open then
            if mc == MOUSE_MIDDLE then self:MouseCapture(true) end
            SK.Editor.Press(mx, my, mc)
        end
        return
    end
    local shift = input.IsKeyDown(KEY_LSHIFT) or input.IsKeyDown(KEY_RSHIFT)
    if mc == MOUSE_MIDDLE then
        I.dragCam = {mx, my}
        self:MouseCapture(true)
        return
    end
    if mc == MOUSE_LEFT then
        local gx, gy = Cam.Pick(mx, my)
        if C.placing then
            if gx then I.DoPlace(gx, gy, shift) end
            return
        end
        if I.cmd == "amove" then
            if gx then I.AttackMove(gx, gy, shift) end
            if not shift then I.cmd = nil end
            return
        end
        if I.cmd == "rally" then
            I.cmd = nil
            I.Command(mx, my, false)
            return
        end
        I.drag = {mx, my, CurTime()}
        self:MouseCapture(true)
        return
    end
    if mc == MOUSE_RIGHT then
        -- what it means is known when it comes up again: a click gives the order, a pull looks around
        I.look = {mx, my, 0, shift}
        self:MouseCapture(true)
    end
end

function CATCH:RightClick(mx, my, shift)
    do
        if C.placing then
            if C.placing.wallFrom then C.placing.wallFrom = nil else C.placing = nil end
            return
        end
        if I.cmd then I.cmd = nil return end
        if input.IsKeyDown(KEY_LCONTROL) then
            local gx, gy = Cam.Pick(mx, my)
            if gx then I.AttackMove(gx, gy, shift) end
            return
        end
        I.Command(mx, my, shift)
    end
end

function CATCH:OnMouseReleased(mc)
    self:MouseCapture(false)
    local mx, my = input.GetCursorPos()
    if mc == MOUSE_MIDDLE then I.dragCam = nil return end
    if mc == MOUSE_RIGHT and I.look then
        local l = I.look
        self:EndLook()
        if l[3] < 7 and C.G then self:RightClick(l[1], l[2], l[4]) end
        return
    end
    if not C.G and SK.Editor and SK.Editor.open then SK.Editor.Release(mc) return end
    if mc == MOUSE_LEFT and I.drag then
        local d = I.drag
        I.drag = nil
        local shift = input.IsKeyDown(KEY_LSHIFT) or input.IsKeyDown(KEY_RSHIFT)
        -- a hand that slips a little in a quick click did not mean to draw a box
        local moved = abs(mx - d[1]) + abs(my - d[2])
        if moved > (CurTime() - d[3] < 0.16 and 22 or 10) then
            I.lastClick = nil
            I.BoxSelect(d[1], d[2], mx, my, shift)
        else
            -- twice on the very same one, in the same spot: only that takes everybody of the kind
            local e = I.Hover(d[1], d[2], true)
            local L = I.lastClick
            local double = L and e and L.e == e.id and CurTime() - L.t < 0.28 and abs(d[1] - L.x) + abs(d[2] - L.y) < 12
            I.lastClick = not double and e and {e = e.id, t = CurTime(), x = d[1], y = d[2]} or nil
            I.ClickSelect(d[1], d[2], shift, double)
        end
    end
end

-- the pointer is hidden while the view turns: however that ends, it has to come back
function CATCH:EndLook()
    I.look = nil
    self:SetCursor(self.skCursor or "arrow")
end

function CATCH:OnMouseWheeled(delta)
    if C.placing and input.IsKeyDown(KEY_LSHIFT) then
        C.placing.rot = ((C.placing.rot or 0) + (delta > 0 and 1 or 3)) % 4
        return true
    end
    if SK.HUD and SK.HUD.Wheel and SK.HUD.Wheel(delta) then return true end
    if SK.Editor and SK.Editor.open and SK.Editor.Wheel(delta) then return true end
    Cam.Zoom(delta)
    return true
end

function CATCH:OnCursorMoved(x, y)
    if I.look then
        local l = I.look
        local dx, dy = x - l[1], y - l[2]
        if dx == 0 and dy == 0 then return end
        l[3] = l[3] + abs(dx) + abs(dy)
        if l[3] >= 7 then
            -- the pointer stays where it was: the view can be turned as far as one likes
            self:SetCursor("blank")
            Cam.Turn(dx, dy)
            input.SetCursorPos(l[1], l[2])
        end
        return
    end
    if I.dragCam then
        local dx, dy = x - I.dragCam[1], y - I.dragCam[2]
        I.dragCam = {x, y}
        Cam.Drag(dx, dy)
    end
end
vgui.Register("SKCatcher", CATCH, "Panel")

I.dragging = false
local function catcherWanted()
    return Cam.Active() and not gui.IsGameUIVisible()
end

hook.Add("Think", "Stockade_Catcher", function()
    local want = catcherWanted()
    if want then
        if not IsValid(I.catcher) then
            I.catcher = vgui.Create("SKCatcher")
            I.catcher:SetPos(0, 0)
            -- a window of its own, like every menu: the game shows the pointer over it without being asked
            I.catcher:MakePopup()
            I.catcher:SetKeyboardInputEnabled(false)
        end
        I.catcher:SetSize(ScrW(), ScrH())
        if not I.catcher:IsVisible() then I.catcher:SetVisible(true) end
        I.catcher:MoveToBack()
        -- the button came up somewhere we were not told of (another window, Alt+Tab)
        if I.look and not input.IsMouseDown(MOUSE_RIGHT) then
            I.catcher:MouseCapture(false)
            I.catcher:EndLook()
        end
        -- other addons switch the cursor off for everyone when they close a window (a chat box, a Tab list):
        -- whenever it is gone while the table needs it, it comes back
        if not I.clicker or not vgui.CursorVisible() then gui.EnableScreenClicker(true) I.clicker = true end
    else
        if IsValid(I.catcher) and I.catcher:IsVisible() then I.catcher:SetVisible(false) end
        if I.clicker then gui.EnableScreenClicker(false) I.clicker = false end
        if I.look and IsValid(I.catcher) then
            I.catcher:MouseCapture(false)
            I.catcher:EndLook()
        end
        I.drag, I.dragCam, I.look = nil, nil, nil
    end
    I.dragging = I.drag ~= nil or I.dragCam ~= nil or (I.look ~= nil and I.look[3] >= 7)
    -- hover info for the HUD and the cursor
    if want and C.G and not vgui.GetHoveredPanel() or (want and vgui.GetHoveredPanel() == I.catcher) then
        local mx, my = input.GetCursorPos()
        if not (SK.HUD and SK.HUD.Over(mx, my)) then
            -- twenty looks a second are plenty, unless the mouse is moving
            local now = RealTime()
            if mx ~= I.lookX or my ~= I.lookY or now > (I.lookAt or 0) or I.lookAt > now + 1 then
                I.lookX, I.lookY, I.lookAt = mx, my, now + 0.05
                I.hover, I.hoverKind, I.hx, I.hy, I.hoverFerry = I.Hover(mx, my)
            end
            I.hoverUse = I.hoverKind == "b" and I.UseOf(I.hover) or nil
        else
            I.hover, I.hoverKind = nil, nil
            I.hx, I.hy = nil, nil
        end
    else
        I.hover, I.hoverKind = nil, nil
    end
end)

---------------------------------------------------------------- keyboard

local held = {}
local function pressed(k)
    local d = input.IsKeyDown(k)
    local was = held[k]
    held[k] = d
    return d and not was
end

-- a key that already did its work somewhere else does not count again until it is let go
function I.Spent(k) held[k] = true end

local NUMS = {KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9}
local LETTER = {}
for c = string.byte("A"), string.byte("Z") do LETTER[string.char(c)] = _G["KEY_" .. string.char(c)] end
I.LETTER = LETTER

function I.KeyFor(letter) return LETTER[letter] end

-- the HUD puts the current command card here every frame: {key = fn}
I.cardKeys = I.cardKeys or {}

local function centreOnSelection()
    local units = I.SelList()
    if #units == 0 then return end
    local sx, sy = 0, 0
    for _, u in ipairs(units) do sx, sy = sx + u.x, sy + u.y end
    Cam.LookAtCell(sx / #units, sy / #units)
end

local idleIdx = 0
local function nextIdle()
    local list = {}
    for _, u in pairs(C.units or {}) do
        if u.f == C.myF and u.t == "peasant" and u.idle then list[#list + 1] = u end
    end
    if #list == 0 then SK.Snd.Play("deny", 0.5) return end
    table.sort(list, function(a, b) return a.id < b.id end)
    idleIdx = idleIdx % #list + 1
    local u = list[idleIdx]
    C.sel = {[u.id] = true}
    I.page = nil
    Cam.LookAtCell(u.x, u.y)
end
I.NextIdle = nextIdle

local function goKeep()
    for _, b in pairs(C.blds or {}) do
        if b.f == C.myF and b.t == "keep" then
            Cam.LookAtCell(b.x + b.w / 2, b.y + b.h / 2)
            C.sel = {[b.id] = true}
            return
        end
    end
end
I.GoKeep = goKeep

hook.Add("Think", "Stockade_Keys", function()
    if not Cam.Active() or not C.G then
        for k in pairs(held) do held[k] = input.IsKeyDown(k) end
        return
    end
    local typing = vgui.GetKeyboardFocus() ~= nil or gui.IsGameUIVisible() or I.chatOpen
    if typing then
        for k in pairs(held) do held[k] = input.IsKeyDown(k) end
        return
    end
    local ctrl = input.IsKeyDown(KEY_LCONTROL) or input.IsKeyDown(KEY_RCONTROL)
    -- control groups
    for n, k in ipairs(NUMS) do
        if pressed(k) then
            if ctrl then
                local ids = I.OwnSelectedUnits()
                C.groups[n] = ids
                SK.Toast(SK.T("h_group_set", n, #ids), "info")
            else
                local g = C.groups[n]
                if g then
                    local was = I.lastGroup == n and CurTime() - (I.lastGroupT or 0) < 0.4
                    C.sel = {}
                    for _, id in ipairs(g) do if C.units[id] then C.sel[id] = true end end
                    I.page = nil
                    if was then centreOnSelection() end
                    I.lastGroup, I.lastGroupT = n, CurTime()
                end
            end
        end
    end
    if pressed(KEY_PERIOD) or pressed(KEY_COMMA) then nextIdle() end
    if pressed(KEY_HOME) then goKeep() end
    if pressed(KEY_END) then Cam.Straighten() end
    if pressed(KEY_SPACE) then
        local a = C.alerts[1]
        if a then Cam.LookAtCell(a.x, a.y) end
    end
    if pressed(KEY_DELETE) then I.Delete() end
    if pressed(KEY_F7) and SK.HUD then SK.HUD.hidden = not SK.HUD.hidden end
    if pressed(KEY_BACKSPACE) then
        if C.placing then C.placing = nil elseif I.page then I.page = nil else I.Stop() end
    end
    if C.placing and pressed(KEY_R) then C.placing.rot = ((C.placing.rot or 0) + 1) % 4 SK.Snd.Play("click", 0.5) return end
    -- the command card's own letters
    for letter, fn in pairs(I.cardKeys) do
        local k = LETTER[letter]
        if k and pressed(k) then fn(input.IsKeyDown(KEY_LSHIFT)) end
    end
    for _, k in pairs(LETTER) do if held[k] == nil then held[k] = input.IsKeyDown(k) end end
end)

-- block binds that would do something silly while commanding (but keep chat, console and the menu)
-- Everything the player or an admin addon has put on a key keeps working (menus, chat commands, the Tab list).
local BLOCK = {noclip = true, lastinv = true, invnext = true, invprev = true, undo = true, gmod_undo = true, phys_swap = true, kill = true,
    ["impulse"] = true, gm_showspawnmenu = true}
local HOLD = {["+showscores"] = true, ["+voicerecord"] = true}
hook.Add("PlayerBindPress", "Stockade_Input", function(ply, bind, down)
    if not Cam.Active() then return end
    local b = string.lower(string.Trim(string.Explode(" ", bind)[1] or ""))
    if HOLD[b] or string.StartWith(b, "-") then return end
    if string.StartWith(b, "+") or string.StartWith(b, "slot") or BLOCK[b] then return true end
end)

-- Esc first drops what we are doing; only with nothing to drop does the game menu open
hook.Add("OnPauseMenuShow", "Stockade_Input", function()
    if not Cam.Active() then return end
    if C.placing or I.cmd or I.page then
        C.placing, I.cmd, I.page = nil, nil, nil
        return false
    end
    if SK.Editor and SK.Editor.open and SK.Editor.Escape and SK.Editor.Escape() then return false end
    if next(C.sel) then
        C.sel = {}
        I.nodeInfo = nil
        return false
    end
end)

---------------------------------------------------------------- drawing in the world

SK.KING_COL = {war = Color(240, 120, 62), guard = Color(112, 176, 240)}
function I.DrawWorld()
    local g = C.G
    if not g then return end
    local now = CurTime()
    local myCol = C.myF and C.factions[C.myF] and SK.COLORS[C.factions[C.myF].col] or {255, 255, 255}
    -- selection
    for id in pairs(C.sel) do
        local u = C.units[id]
        if u then
            local own = u.f == C.myF
            local col = own and Color(240, 230, 190, 220) or (SK.Allied(u.f) and Color(120, 200, 255, 200) or Color(230, 70, 50, 220))
            W.Ring(W.UnitPos(u), BIG[u.t] or 14, col, 1.6)
        else
            local b = C.blds[id]
            if b then
                W.Outline(b, b.f == C.myF and Color(240, 230, 190, 200) or Color(230, 70, 50, 200))
                if b.rally and b.f == C.myF then
                    local p = W.UnitPos({x = b.rally.x, y = b.rally.y})
                    W.Ring(p, 10, Color(myCol[1], myCol[2], myCol[3], 220), 2)
                    render.SetMaterial(SK.A.flat)
                    local c = W.UnitPos({x = b.x + b.w / 2, y = b.y + b.h / 2})
                    render.DrawBeam(c + Vector(0, 0, 8), p + Vector(0, 0, 8), 2, 0, 1, Color(myCol[1], myCol[2], myCol[3], 140))
                end
            end
        end
    end
    -- hover
    if I.hover and not C.placing then
        local e = I.hover
        if I.hoverKind == "u" and not C.sel[e.id] then
            W.Ring(W.UnitPos(e), BIG[e.t] or 14, Color(255, 255, 255, 80), 1.2)
        elseif I.hoverKind == "b" and not C.sel[e.id] then
            W.Outline(e, Color(255, 255, 255, 70))
        elseif I.hoverKind == "n" then
            W.Ring(W.UnitPos({x = e.x + 0.5, y = e.y + 0.5}), 18, Color(255, 240, 180, 90), 1.2)
        elseif I.hoverKind == "c" then
            W.Ring(W.UnitPos({x = e.x + 0.5, y = e.y + 0.5}), 20, Color(255, 214, 120, 130), 1.6)
        end
    end
    -- how far the king's voice carries: shown for one that is picked or pointed at, and when the command changes
    for _, u in pairs(C.units or {}) do
        if u.t == "king" then
            local age = now - (u.cmdT or -9)
            local c = SK.KING_COL[u.cmd or "guard"]
            if C.sel[u.id] or (I.hover == u and not C.placing) then
                W.Ring(W.UnitPos(u), SK.KING_R * SK.CELL, Color(c.r, c.g, c.b, 130), 2.4)
            end
            if age < 0.9 then
                local k = 1 - (1 - age / 0.9) ^ 2
                W.Ring(W.UnitPos(u), 14 + (SK.KING_R * SK.CELL - 14) * k, Color(c.r, c.g, c.b, 230 * (1 - age / 0.9)), 4)
            end
        end
    end
    -- a village changing hands: the ground that has to be held, and how much of it is won
    for _, v in ipairs(C.villages or {}) do
        local b = C.blds[v.id]
        local near = b and (C.sel[v.id] or I.hover == b)
        if near or v.prog > 0 then
            local at = W.UnitPos({x = v.x, y = v.y})
            local F = C.factions[v.prog > 0 and v.by or v.f]
            local c = F and SK.COLORS[F.col] or {220, 210, 190}
            W.Ring(at, SK.VILLAGE_R * SK.CELL, Color(c[1], c[2], c[3], v.prog > 0 and 150 + math.sin(now * 6) * 60 or 110), 3)
        end
    end
    -- order markers
    local keep = {}
    for _, m in ipairs(I.marks) do
        local age = now - m.t
        if age < 0.7 then
            keep[#keep + 1] = m
            local col = m.kind == "attack" and Color(230, 70, 50) or (m.kind == "rally" and Color(240, 200, 90) or Color(130, 220, 110))
            col.a = 255 * (1 - age / 0.7)
            W.Ring(W.UnitPos({x = m.x, y = m.y}), 6 + age * 26, col, 1.8)
        end
    end
    I.marks = keep
    -- placing
    local P = C.placing
    if P and I.hx then
        local ci = C.myF and C.factions[C.myF].col or 1
        local def = SK.Buildings[P.t]
        if def.line then
            local x1, y1 = floor(I.hx), floor(I.hy)
            local from = P.wallFrom or {x1, y1}
            -- planned again only when the mouse has moved to another cell
            local key = from[1] .. ":" .. from[2] .. ":" .. x1 .. ":" .. y1
            if P.lineKey ~= key or CurTime() - (P.lineAt or 0) > 0.5 then
                P.lineKey, P.lineAt = key, CurTime()
                P.cells = P.wallFrom and I.LineCells(P.t, from[1], from[2], x1, y1) or {}
            end
            -- where the planks or the stones will lie, a bridge already at its height
            local CS = SK.CELL
            cam.IgnoreZ(true)
            render.SetMaterial(SK.A.flat)
            local col = Color(70, 235, 95, 96 + 26 * math.sin(CurTime() * 6))
            for _, c in ipairs(P.cells) do
                local ax, ay, z = g.ox + c[1] * CS + 1.5, g.oy + c[2] * CS + 1.5, (c[4] or g.hz[c[3]]) + 3
                render.DrawQuad(Vector(ax, ay, z), Vector(ax + CS - 3, ay, z), Vector(ax + CS - 3, ay + CS - 3, z), Vector(ax, ay + CS - 3, z), col)
            end
            cam.IgnoreZ(false)
            P.wallCount = #P.cells
            P.why = P.wallFrom and #P.cells == 0 and P.t or nil
            if #P.cells == 0 then W.Plot(x1, y1, 1, 1, P.wallFrom == nil) end
            if P.wallFrom then W.Plot(from[1], from[2], 1, 1, #P.cells > 0) end
        elseif def.wall then
            local x1, y1 = floor(I.hx), floor(I.hy)
            if P.wallFrom then
                local cells = SK.WallLine(P.wallFrom[1], P.wallFrom[2], x1, y1)
                local n = 0
                P.why = nil
                local towers = {}
                for _, c in ipairs(cells) do
                    n = n + 1
                    local ok, why, bad = I.CanPlaceHere(P.t, c[1], c[2], 0)
                    W.Plot(c[1], c[2], 1, 1, ok, bad)
                    if not ok then P.why = why end
                    -- our towers this line will run into: they will man it
                    for dy = -1, 1 do
                        for dx = -1, 1 do
                            local i = g:Idx(c[1] + dx, c[2] + dy)
                            local b = i and C.occ[i] and C.blds[C.occ[i]]
                            if b and b.t == "tower" and b.f == C.myF then towers[b.id] = b end
                        end
                    end
                end
                local pulse = 150 + math.sin(CurTime() * 5) * 60
                for _, b in pairs(towers) do
                    W.Ring(W.UnitPos({x = b.x + b.w / 2, y = b.y + b.h / 2}), 62, Color(255, 214, 110, pulse), 2.2)
                end
                P.wallCount = n
                P.wallLinks = next(towers) ~= nil
            else
                local ok, why, bad = I.CanPlaceHere(P.t, x1, y1, 0)
                P.why = why
                W.Ghost(P.t, x1, y1, 0, ok, ci, bad)
            end
        else
            local x, y = placeOrigin(P.t, I.hx, I.hy, P.rot)
            local ok, why, bad = I.CanPlaceHere(P.t, x, y, P.rot)
            P.why = why
            if def.coop then
                -- the field these hens will live beside
                local fb = I.CoopField(x, y)
                if fb then W.Outline(fb, Color(255, 214, 110, 190)) end
            end
            if def.farm and not def.fish then
                -- the mills of ours, each with the ring a farm has to stand in to yield more
                local w, h = SK.Footprint(P.t, P.rot)
                P.mill = SK.MillNear(x + w / 2, y + h / 2) ~= nil
                for _, m in pairs(C.blds) do
                    if m.t == "mill" and m.f == C.myF and m.done then
                        W.Ring(W.UnitPos({x = m.x + m.w / 2, y = m.y + m.h / 2}), SK.MILL_NEAR * SK.CELL,
                            Color(255, 214, 110, P.mill and 150 or 90), 2.2)
                    end
                end
            end
            -- it fits, but there is nothing to pay for it with
            if ok and not SK.CanAfford(def.cost) then ok, P.why = false, "cost" end
            W.Ghost(P.t, x, y, P.rot, ok, ci, bad)
        end
    end
end

-- nodes by cell, so placement knows trees and rocks are in the way
hook.Add("StockadeInit", "Stockade_NodeIndex", function()
    C.nodeAt = {}
    for id, n in pairs(C.nodes) do
        local i = C.G:Idx(n.x, n.y)
        if i then C.nodeAt[i] = id end
    end
end)
local oldGone = W.NodeGone
function W.NodeGone(n)
    if C.nodeAt and C.G then
        local i = C.G:Idx(n.x, n.y)
        if i and C.nodeAt[i] == n.id then C.nodeAt[i] = nil end
    end
    if oldGone then oldGone(n) end
end
