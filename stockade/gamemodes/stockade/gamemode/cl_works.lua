-- Stockade: bridges and roads. Finished ones are part of the land: laid together in squares of the map, so a causeway of
-- a hundred planks costs a few draws. The piece being built right now is drawn on its own, rising out of the water.
SK = SK or {}
SK.World = SK.World or {}
local W = SK.World
local C = SK.C
local A = SK.A
local floor, min, max, abs, sin, cos, rad = math.floor, math.min, math.max, math.abs, math.sin, math.cos, math.rad
local CHUNK = 16
local Lay = W.Lay

W.works = W.works or {}
local axis = {}         -- which way the path runs over a deck cell: 0 along x, 90 along y
local dark = {}         -- cells nobody of ours has seen yet, and the square they belong to
local todo = {}

local function keyAt(x, y) return floor(x / CHUNK) + floor(y / CHUNK) * 1000 end

local roadMat
function W.RoadMat()
    if not roadMat then roadMat = A.Image("sk_road_1", "stockade/road.jpg") end
    return roadMat
end

function W.WorksReset()
    for _, w in pairs(W.works) do A.Free(w.road) A.Free(w.deck) end
    W.works, axis, dark, todo = {}, {}, {}, {}
    for _, l in pairs(W.lineGhosts or {}) do A.Free(l.mesh) end
    W.lineGhosts = {}
end

---------------------------------------------------------------- how the pieces fit

local SIDE = {{0, 1, 0}, {-1, 0, 90}, {0, -1, 180}, {1, 0, 270}}

-- a bridge knows which way it goes by its whole length, not by one cell of it
local function findAxes()
    local g = C.G
    axis = {}
    local q = {}
    for i in pairs(g.under) do
        if not axis[i] then
            local n, k = 1, 1
            q[1] = i
            axis[i] = 0
            local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
            while k <= n do
                local x, y = g:XY(q[k])
                k = k + 1
                x0, y0, x1, y1 = min(x0, x), min(y0, y), max(x1, x), max(y1, y)
                for s = 1, 4 do
                    local j = g:Idx(x + SIDE[s][1], y + SIDE[s][2])
                    if j and g.under[j] and not axis[j] then
                        axis[j] = 0
                        n = n + 1
                        q[n] = j
                    end
                end
            end
            if y1 - y0 > x1 - x0 then for m = 1, n do axis[q[m]] = 90 end
            elseif y1 - y0 == x1 - x0 then
                -- a square piece leads to whichever shore there is
                local along = 0
                for m = 1, n do
                    local x, y = g:XY(q[m])
                    for s = 1, 4 do
                        local j = g:Idx(x + SIDE[s][1], y + SIDE[s][2])
                        if j and not g.under[j] and g.ter[j] ~= 3 and g.ter[j] ~= 1 then along = along + (s % 2 == 1 and 1 or -1) end
                    end
                end
                if along > 0 then for m = 1, n do axis[q[m]] = 90 end end
            end
        end
    end
end

local function bridgeAt(j)
    local b = C.G.lay[j] and C.blds[C.G.lay[j]]
    return b and b.def.deck
end

-- does this side of the deck end over water (or in the air)?
local function open(i, x, y, s)
    local g = C.G
    local j = g:Idx(x + SIDE[s][1], y + SIDE[s][2])
    if not j then return true end
    if g.under[j] or bridgeAt(j) then return false end
    if g.ter[j] == 3 or g.ter[j] == 1 or (g.gw and g.gw[j]) then return true end
    return g.hz[i] - g.hz[j] > 34
end

-- the planks meet at their corners: every corner takes the mean of the decks that share it
local function corner(x, y)
    local g, s, n = C.G, 0, 0
    for dy = -1, 0 do
        for dx = -1, 0 do
            local j = g:Idx(x + dx, y + dy)
            if j and g.under[j] then s, n = s + g.hz[j], n + 1 end
        end
    end
    return n > 0 and s / n or nil
end

-- a model laid over one cell, bent to the four heights of its corners
local function put(name, wx, wy, yaw, lum, a, b, c, d)
    local g = A.GeoOf(name)
    if not g then return end
    local ca, sa = cos(rad(yaw)), sin(rad(yaw))
    local X, Y, Z, NX, NY, NZ, U, V, K = g.X, g.Y, g.Z, g.NX, g.NY, g.NZ, g.U, g.V, g.K
    local H = SK.CELL / 2
    for k = 1, g.n do
        local x, y = X[k] * ca - Y[k] * sa, X[k] * sa + Y[k] * ca
        local tx, ty = (x + H) / (H * 2), (y + H) / (H * 2)
        local z = (a + (b - a) * tx) * (1 - ty) + (c + (d - c) * tx) * ty
        local l = 255 * lum * K[k] * A.Light(NX[k] * ca - NY[k] * sa, NX[k] * sa + NY[k] * ca, NZ[k])
        Lay.V(wx + x, wy + y, z + Z[k], U[k], V[k], l, l, l, 255)
        if k % 3 == 0 then Lay.Room() end
    end
end

local function shown(i) return C.fogOff or C.explored[i] == true end

---------------------------------------------------------------- squares of the map

local ROAD = {0.27, 0.42, 0.66}
local function paintRoad(f, _, l)
    -- trodden earth at the rim, stones in the middle
    local a = math.Clamp((f - 0.27) / 0.15, 0, 1)
    local k = (150 + 92 * math.Clamp((f - 0.3) / 0.36, 0, 1)) * l
    return k, k * (0.93 + 0.07 * a), k * (0.86 + 0.14 * a), 250 * a
end

local S = {F = {}, Z = {}, Q = nil, L = {}}
local function build(key)
    local g, CS = C.G, SK.CELL
    local old = W.works[key]
    local cx, cy = key % 1000, floor(key / 1000)
    local x0, y0 = cx * CHUNK, cy * CHUNK
    local w = {key = key, has = {}, road = {}, deck = {}}
    local lo, hi = math.huge, -math.huge
    -- roads: their edge wanders, so this square listens to the cells just outside it as well
    local paved, planks = false, false
    for y = max(0, y0 - 2), min(g.H - 1, y0 + CHUNK + 1) do
        for x = max(0, x0 - 2), min(g.W - 1, x0 + CHUNK + 1) do
            local i = g:Idx(x, y)
            local inside = x >= x0 and y >= y0 and x < x0 + CHUNK and y < y0 + CHUNK
            if g.road[i] or g.under[i] then
                if not shown(i) then
                    dark[i] = true
                elseif g.road[i] then
                    paved = true
                    if inside then w.has[i] = true end
                elseif inside then planks = true end
            end
        end
    end
    if paved then
        W.roadNoise = W.roadNoise or SK.NoiseFn(77)
        local nz = W.roadNoise
        local n = CHUNK * 2
        S.n, S.x0, S.y0, S.d = n, g.ox + x0 * CS, g.oy + y0 * CS, CS / 2
        local function on(x, y) local i = g:Idx(x, y) return i and (g.road[i] or g.under[i]) and shown(i) and 1 end
        for j = 0, n do
            for i = 0, n do
                local k = j * 64 + i
                local x, y = x0 + i / 2, y0 + j / 2
                local f = W.Around(x, y, 1.12, on)
                if f > 0 then f = f + ((nz(x / 1.3, y / 1.3) - 0.5) * 0.34) * 4 * f * (1 - f) end
                S.F[k], S.Z[k], S.L[k] = f, 0, 1
                if f > 0.02 then
                    local lz = W.LandZ(floor(x), floor(y))
                    local gz = W.GroundZ(S.x0 + i * S.d, S.y0 + j * S.d, lz)
                    if abs(gz - lz) > 40 then gz = lz end
                    S.Z[k] = gz + 1.35
                    S.L[k] = i % 4 == 0 and W.LightAt(S.x0 + i * S.d, S.y0 + j * S.d, gz + 40) or (S.L[k - i % 4] or 1)
                    lo, hi = min(lo, gz), max(hi, gz)
                end
            end
        end
        W.RimZ(S, 1.35)
        Lay.Start()
        W.LaySheet(S, ROAD, paintRoad, 168)
        w.road = Lay.Done()
    end
    if planks then
        Lay.Start()
        for y = y0, min(g.H, y0 + CHUNK) - 1 do
            for x = x0, min(g.W, x0 + CHUNK) - 1 do
                local i = g:Idx(x, y)
                if g.under[i] and shown(i) then
                    w.has[i] = true
                    local z = g.hz[i]
                    local a, b, c, d = corner(x, y), corner(x + 1, y), corner(x, y + 1), corner(x + 1, y + 1)
                    local wx, wy = g.ox + (x + 0.5) * CS, g.oy + (y + 0.5) * CS
                    local lum = W.LightAt(wx, wy, z + 30)
                    local yaw = axis[i] or 0
                    put(A.Hash(x, y, 9) > 0.5 and "bridge_deck0" or "bridge_deck1", wx, wy, yaw + (A.Hash(x, y, 8) > 0.5 and 180 or 0), lum, a, b, c, d)
                    local rail = false
                    local o = C.occ[i] and C.blds[C.occ[i]]
                    for s = 1, 4 do
                        if not (o and (o.def.wall or o.def.gate or o.t == "tower")) and open(i, x, y, s) then
                            put("bridge_rail", wx, wy, SIDE[s][3], lum, a, b, c, d)
                            rail = rail or (SIDE[s][3] % 180 == yaw)
                        end
                    end
                    -- a pair of piles every third step, under the outer rows
                    if (yaw == 0 and x or y) % 3 == 0 and (rail or o) then put("bridge_pile", wx, wy, yaw, lum, a, b, c, d) end
                    lo, hi = min(lo, z - 40), max(hi, z + 30)
                end
            end
        end
        w.deck = Lay.Done()
    end
    if old then A.Free(old.road) A.Free(old.deck) end
    if not next(w.has) and #w.road == 0 then W.works[key] = nil return end
    if lo > hi then lo, hi = g.oz, g.oz end
    w.x, w.y, w.z = g.ox + (x0 + CHUNK / 2) * CS, g.oy + (y0 + CHUNK / 2) * CS, (lo + hi) / 2
    w.r = CHUNK * CS * 0.72 + (hi - lo) / 2 + 20
    W.works[key] = w
end

-- the squares that see a cell: its own, and the next one when it lies on the edge
local function touch(x, y)
    for dy = -2, 2, 2 do
        for dx = -2, 2, 2 do
            if x + dx >= 0 and y + dy >= 0 then todo[keyAt(x + dx, y + dy)] = true end
        end
    end
end
W.WorksTouched = touch

function W.WorksInit()
    local g = C.G
    findAxes()
    for i in pairs(g.under) do touch(g:XY(i)) end
    for i in pairs(g.road) do touch(g:XY(i)) end
end

-- cells: those that changed (nil: look at everything again)
function W.LandChanged(cells)
    local g = C.G
    if not g then return end
    if not cells then W.WorksInit() return end
    local planks = false
    for _, i in ipairs(cells) do
        local x, y = g:XY(i)
        touch(x, y)
        planks = planks or g.under[i] ~= nil or axis[i] ~= nil
        if g.gw then W.WaterTouched(x, y, 2) end
    end
    if planks then
        local was = axis
        findAxes()
        for i, a in pairs(axis) do if was[i] ~= a then touch(g:XY(i)) end end
    end
end

-- after our side has looked around: what it found of roads and bridges is laid out now
function W.WorksSeen()
    for i in pairs(dark) do
        if shown(i) then
            dark[i] = nil
            touch(C.G:XY(i))
        end
    end
end

-- true while there is work to do
function W.StepWorks()
    local key = next(todo)
    if not key then return false end
    todo[key] = nil
    build(key)
    return true
end

---------------------------------------------------------------- the frame

local seen, seenN = {}, 0
function W.DrawRoads()
    seenN = 0
    for _, w in pairs(W.works) do
        if W.InView(w.x, w.y, w.z, w.r) then
            seenN = seenN + 1
            seen[seenN] = w
        end
    end
    if seenN == 0 then return end
    render.SetMaterial(W.RoadMat())
    for k = 1, seenN do A.DrawMeshes(seen[k].road) end
end

local frame, at, turn = Matrix(), Vector(), Angle()
local function push(x, y, z, yaw)
    frame:Identity()
    at:SetUnpacked(x, y, z)
    turn.p, turn.y, turn.r = 0, yaw, 0
    frame:SetTranslation(at)
    frame:SetAngles(turn)
    cam.PushModelMatrix(frame)
end

local DOWN = Vector(0, 0, -1)
-- one piece of a bridge on its way up: the piles first, the planks at the end
local function rising(b)
    local g, CS = C.G, SK.CELL
    local i = g:Idx(b.x, b.y)
    if not i then return end
    local w = W.works[keyAt(b.x, b.y)]
    if w and w.has[i] or SK.Hidden(b) then return end
    local z = b.z or g.hz[i]
    local wx, wy = g.ox + (b.x + 0.5) * CS, g.oy + (b.y + 0.5) * CS
    if not W.InView(wx, wy, z, 60) then return end
    local part = not b.done
    if part then
        render.EnableClipping(true)
        render.PushCustomClipPlane(DOWN, -(z - 26 + 48 * (b.prog or 0)))
    end
    -- the same way as the plank beside it, if there is one
    local yaw = b.axis
    if not yaw then
        local lx, ly = 1, 1
        while lx < 8 and bridgeAt(g:Idx(b.x + lx, b.y) or 0) do lx = lx + 1 end
        while ly < 8 and bridgeAt(g:Idx(b.x, b.y + ly) or 0) do ly = ly + 1 end
        local mx, my = 1, 1
        while mx < 8 and bridgeAt(g:Idx(b.x - mx, b.y) or 0) do mx = mx + 1 end
        while my < 8 and bridgeAt(g:Idx(b.x, b.y - my) or 0) do my = my + 1 end
        yaw = ly + my > lx + mx and 90 or 0
        b.axis = yaw
    end
    push(wx, wy, z, yaw)
    A.DrawMeshes(A.Prop("bridge_deck0", 1))
    -- while it is being built it stands on stakes of its own, driven in before any plank is laid
    if part or (yaw == 0 and b.x or b.y) % 3 == 0 then A.DrawMeshes(A.Prop("bridge_pile", 1)) end
    cam.PopModelMatrix()
    if part then
        render.PopCustomClipPlane()
        render.EnableClipping(false)
    end
end

-- with the atlas already set
function W.DrawWorks()
    for k = 1, seenN do A.DrawMeshes(seen[k].deck) end
    for _, b in pairs(C.blds) do
        if b.def.deck and not (b.done and C.G.under[C.G:Idx(b.x, b.y)]) and (b.done or (b.prog or 0) >= 0.012) then rising(b) end
    end
end

---------------------------------------------------------------- lines that are only planned

W.lineGhosts = W.lineGhosts or {}

local function box(x0, y0, z0, x1, y1, z1, t, k)
    local r = SK.Tiles[t]
    local u0, v0, u1, v1 = r[1] / SK.AtlasSize[1], r[2] / SK.AtlasSize[2], (r[1] + r[3] * 0.75) / SK.AtlasSize[1], (r[2] + r[4] * 0.75) / SK.AtlasSize[2]
    local function quad(ax, ay, az, bx, by, bz, cx, cy, cz, dx, dy, dz, l)
        l = l * k
        Lay.V(ax, ay, az, u0, v0, l, l, l) Lay.V(bx, by, bz, u1, v0, l, l, l) Lay.V(cx, cy, cz, u1, v1, l, l, l)
        Lay.V(ax, ay, az, u0, v0, l, l, l) Lay.V(cx, cy, cz, u1, v1, l, l, l) Lay.V(dx, dy, dz, u0, v1, l, l, l)
    end
    quad(x0, y0, z1, x1, y0, z1, x1, y1, z1, x0, y1, z1, 240)
    if z1 - z0 > 1 then
        quad(x0, y0, z0, x1, y0, z0, x1, y0, z1, x0, y0, z1, 150) quad(x0, y1, z0, x1, y1, z0, x1, y1, z1, x0, y1, z1, 190)
        quad(x0, y0, z0, x0, y1, z0, x0, y1, z1, x0, y0, z1, 170) quad(x1, y0, z0, x1, y1, z0, x1, y1, z1, x1, y0, z1, 170)
    end
    Lay.Room()
end

-- a bridge or a road that is not there (yet). cells: {{x, y, i, z}, ...} as SK.LinePlan gives them; kind: "ok", "bad" or
-- "queue"; slot: a name for this ghost, so its mesh is only made anew when the line changes.
function W.LineGhost(t, cells, kind, slot)
    local n = #cells
    if n == 0 then return end
    local g, CS = C.G, SK.CELL
    slot = slot or "plan"
    local sum = 0
    for k = 1, n do sum = (sum * 31 + cells[k][1] * 4096 + cells[k][2] + (cells[k][4] or 0) * 7) % 2147483647 end
    local G1 = W.lineGhosts[slot .. t]
    if not G1 or G1.sum ~= sum or G1.n ~= n then
        if G1 then A.Free(G1.mesh) end
        G1 = {sum = sum, n = n}
        W.lineGhosts[slot .. t] = G1
        Lay.Start()
        for k = 1, n do
            local c = cells[k]
            local x, y = g.ox + c[1] * CS, g.oy + c[2] * CS
            local i = c[3] or g:Idx(c[1], c[2])
            if t == "bridge" then
                local z = c[4] or g.hz[i]
                box(x + 0.5, y + 0.5, z - 9, x + CS - 0.5, y + CS - 0.5, z + 0.4, "planks", 1)
            else box(x + 0.5, y + 0.5, g.hz[i] + 2.6, x + CS - 0.5, y + CS - 0.5, g.hz[i] + 2.6, "cobble", 1) end
        end
        G1.mesh = Lay.Done()
    end
    render.OverrideDepthEnable(true, true)
    render.OverrideColorWriteEnable(true, false)
    render.SetMaterial(A.mat)
    A.DrawMeshes(G1.mesh)
    render.OverrideColorWriteEnable(false, false)
    render.OverrideDepthEnable(true, false)
    render.SetMaterial(W.GhostMat(kind))
    A.DrawMeshes(G1.mesh)
end

-- those paid for and waiting: one ghost for all the planks, one for all the paving
local wait, waitAt = {bridge = {}, road = {}}, 0
function W.DrawLinesWaiting()
    local now = RealTime()
    if now >= waitAt or now < waitAt - 1 then
        waitAt = now + 0.25
        for _, l in pairs(wait) do for k = #l, 1, -1 do l[k] = nil end end
        for _, b in pairs(C.blds) do
            if b.def.line and not b.done and SK.Allied(b.f) and (b.def.road or W.Waiting(b)) then
                local l = wait[b.t]
                l[#l + 1] = {b.x, b.y, C.G:Idx(b.x, b.y), b.z}
            end
        end
        for _, l in pairs(wait) do table.sort(l, function(p, q) return p[3] < q[3] end) end
    end
    for t, l in pairs(wait) do W.LineGhost(t, l, "queue", "wait") end
end
