-- Stockade: the rivers and lakes the field was given (core/sh_water.lua). A sheet of water per square of the map, over a
-- muddy bed that runs out into the grass, with stones in the fords, reeds on the banks and lilies where nothing flows.
SK = SK or {}
SK.World = SK.World or {}
local W = SK.World
local C = SK.C
local A = SK.A
local floor, ceil, min, max, sin, cos, sqrt = math.floor, math.ceil, math.min, math.max, math.sin, math.cos, math.sqrt
local CHUNK = 16

W.waters = W.waters or {}

---------------------------------------------------------------- triangles in, meshes out

-- one set of vertex tables, filled again and again (as in cl_assets.lua): laying ground makes little garbage
local pool, pn, out = {}, 0, nil
local Lay = {}
W.Lay = Lay
function Lay.Start() pn, out = 0, {} end
local function flush()
    if pn >= 3 then
        local c = {}
        for k = 1, pn do c[k] = pool[k] end
        out[#out + 1] = A.Bake(c)
    end
    pn = 0
end
function Lay.V(x, y, z, u, v, r, g, b, a)
    pn = pn + 1
    local q = pool[pn]
    if not q then
        q = {pos = Vector(), color = Color(255, 255, 255, 255), u = 0, v = 0}
        pool[pn] = q
    end
    q.pos:SetUnpacked(x, y, z)
    q.u, q.v = u, v
    local c = q.color
    c.r, c.g, c.b, c.a = min(255, r), min(255, g), min(255, b), a or 255
end
-- called between triangles
function Lay.Room() if pn > 29900 then flush() end end
function Lay.Done()
    flush()
    local l = out
    out = nil
    return l
end

---------------------------------------------------------------- a sheet over the ground whose edge follows a field of numbers

-- a corner carries: x, y, z, the field, and two more numbers for the paint
local P1, P2, P3 = {}, {}, {}
for _, P in ipairs({P1, P2, P3}) do for k = 1, 12 do P[k] = {0, 0, 0, 0, 0, 0} end end
local function clip(src, n, dst, level, above)
    local m = 0
    for k = 1, n do
        local a, b = src[k], src[k % n + 1]
        local da, db = a[4] - level, b[4] - level
        if not above then da, db = -da, -db end
        if da >= 0 then
            m = m + 1
            local d = dst[m]
            for q = 1, 6 do d[q] = a[q] end
        end
        if (da > 0 and db < 0) or (da < 0 and db > 0) then
            m = m + 1
            local d, t = dst[m], da / (da - db)
            for q = 1, 6 do d[q] = a[q] + (b[q] - a[q]) * t end
        end
    end
    return m
end
local function fan(P, n, paint, us)
    for k = 2, n - 1 do
        for s = 1, 3 do
            local c = P[s == 1 and 1 or (s == 2 and k or k + 1)]
            local r, g, b, a = paint(c[4], c[5], c[6])
            Lay.V(c[1], c[2], c[3], c[1] / us, c[2] / us, r, g, b, a)
        end
        Lay.Room()
    end
end

-- S: {n = steps a side, x0, y0, d = size of a step, F, Z, Q, L = numbers by j * 64 + i}; levels: where the paint bends,
-- the first one is the rim. Cutting along the levels keeps the shore a clean curve on a coarse grid.
local COR = {{0, 0}, {1, 0}, {1, 1}, {0, 1}}
local TRI = {{{1, 2, 3}, {1, 3, 4}}, {{1, 2, 4}, {2, 3, 4}}}
function W.LaySheet(S, levels, paint, us, skip)
    local F, Z, Q, LL, top = S.F, S.Z, S.Q, S.L, levels[#levels]
    for j = 0, S.n - 1 do
        for i = 0, S.n - 1 do
            local k = j * 64 + i
            local a, b, c, d = F[k], F[k + 1], F[k + 65], F[k + 64]
            if max(a, b, c, d) > levels[1] and not (skip and skip(k)) then
                local whole = min(a, b, c, d) >= top
                for _, t in ipairs(TRI[(i + j) % 2 + 1]) do
                    for s = 1, 3 do
                        local q = COR[t[s]]
                        local kk = k + q[1] + q[2] * 64
                        local v = P1[s]
                        v[1], v[2], v[3] = S.x0 + (i + q[1]) * S.d, S.y0 + (j + q[2]) * S.d, Z[kk]
                        v[4], v[5], v[6] = F[kk], Q and Q[kk] or 0, LL and LL[kk] or 1
                    end
                    if whole then fan(P1, 3, paint, us)
                    else
                        for l = 1, #levels do
                            local m = clip(P1, 3, P2, levels[l], true)
                            if m < 3 then break end
                            if levels[l + 1] then
                                m = clip(P2, m, P3, levels[l + 1], false)
                                if m >= 3 then fan(P3, m, paint, us) end
                            else fan(P2, m, paint, us) end
                        end
                    end
                end
            end
        end
    end
end

-- how much of the ground around a point answers yes, 0 to 1: half on the edge of a cell, softly either way
function W.Around(x, y, r, ask)
    local s, n = 0, 0
    for cy = floor(y - r - 0.5) + 1, floor(y + r - 0.5) do
        for cx = floor(x - r - 0.5) + 1, floor(x + r - 0.5) do
            local dx, dy = cx + 0.5 - x, cy + 0.5 - y
            local w = 1 - sqrt(dx * dx + dy * dy) / r
            if w > 0 then
                n = n + w
                local v = ask(cx, cy)
                if v then s = s + w * v end
            end
        end
    end
    return n > 0 and s / n or 0
end

-- the land under everything that was built over it
function W.LandZ(cx, cy)
    local g = C.G
    local i = g:Idx(math.Clamp(cx, 0, g.W - 1), math.Clamp(cy, 0, g.H - 1))
    local u = g.under[i]
    return u and u[2] or g.hz[i]
end

-- The dry corners next to the sheet hold its rim: they need the height of their own ground too, or the edge
-- is drawn up to height zero, which on many maps is far over everybody's head.
function W.RimZ(S, over, Z2)
    local F, Z, n, CS = S.F, S.Z, S.n, SK.CELL
    local g = C.G
    for j = 0, n do
        for i = 0, n do
            local k = j * 64 + i
            if F[k] <= 0.02 then
                local by
                for dj = max(0, j - 1), min(n, j + 1) do
                    for di = max(0, i - 1), min(n, i + 1) do
                        if F[dj * 64 + di] > 0.02 then by = dj * 64 + di end
                    end
                end
                if by then
                    local wx, wy = S.x0 + i * S.d, S.y0 + j * S.d
                    local lz = W.LandZ(floor((wx - g.ox) / CS), floor((wy - g.oy) / CS))
                    local gz = W.GroundZ(wx, wy, lz)
                    if math.abs(gz - lz) > 40 then gz = Z[by] - over end
                    Z[k] = gz + over
                    if Z2 then Z2[k] = max(Z2[by], gz + 2.4) end
                end
            end
        end
    end
end

---------------------------------------------------------------- materials

local mats
function W.WaterMats()
    if mats then return mats end
    mats = {
        mud = A.Image("sk_mud_1", "stockade/mud.jpg"),
        water = A.Image("sk_water_1", "stockade/water.jpg"),
        glint = A.Image("sk_glint_1", "stockade/glint.png", {["$alpha"] = 0.62}),
    }
    return mats
end

-- 0 to 1 along a list of {level, value, value, ...}
local function ramp(T, f)
    local a = T[1]
    if f <= a[1] then return a, a, 0 end
    for k = 2, #T do
        local b = T[k]
        if f <= b[1] then return a, b, (f - a[1]) / (b[1] - a[1]) end
        a = b
    end
    return a, a, 0
end

-- the bank: earth fading in over the grass, dark where the water licks it, pale again under a hand of water
local MUD = {{0.15, 0, 236}, {0.33, 255, 214}, {0.44, 255, 138}, {0.56, 255, 170}}
local function paintMud(f, _, l)
    local a, b, t = ramp(MUD, f)
    local k = (a[3] + (b[3] - a[3]) * t) * l
    return k, k, k, a[2] + (b[2] - a[2]) * t
end

-- by depth: how strong the water covers what lies under it, and its colour
local DEEP = {{0, 104, 118, 128, 98}, {0.5, 176, 92, 112, 98}, {0.8, 226, 56, 86, 88}, {1, 246, 38, 66, 74}, {2, 250, 26, 48, 58}}
local function paintWater(f, q, l)
    local a, b, t = ramp(DEEP, q)
    local rim = math.Clamp((f - 0.43) / 0.12, 0, 1)
    return (a[3] + (b[3] - a[3]) * t) * l * 1.2, (a[4] + (b[4] - a[4]) * t) * l * 1.2, (a[5] + (b[5] - a[5]) * t) * l * 1.2,
        (a[2] + (b[2] - a[2]) * t) * rim
end

---------------------------------------------------------------- squares of the map

local far, still = {}, {}       -- steps to dry land by cell; cells of a pool wide enough to stand still

function W.WaterReset()
    for _, w in pairs(W.waters) do
        A.Free(w.mud) A.Free(w.sheet) A.Free(w.green)
    end
    W.waters, W.waterTodo, W.waterGreen = {}, nil, nil
    far, still = {}, {}
end

function W.WaterInit()
    local g = C.G
    if not g.gw then return end
    -- in from the banks, a ring at a time
    local q, k = {}, 1
    for i, v in pairs(g.gw) do
        if v == 1 then
            local x, y = g:XY(i)
            for dy = -1, 1 do
                for dx = -1, 1 do
                    local j = g:Idx(x + dx, y + dy)
                    if not j or g.gw[j] ~= 1 then far[i] = 1 end
                end
            end
            if far[i] then q[#q + 1] = i end
        end
    end
    while q[k] do
        local i = q[k]
        k = k + 1
        local x, y = g:XY(i)
        for dy = -1, 1 do
            for dx = -1, 1 do
                local j = g:Idx(x + dx, y + dy)
                if j and g.gw[j] == 1 and not far[j] then far[j] = far[i] + 1 q[#q + 1] = j end
            end
        end
    end
    for i, d in pairs(far) do
        if d >= 4 then
            local x, y = g:XY(i)
            for dy = -4, 4 do for dx = -4, 4 do local j = g:Idx(x + dx, y + dy) if j then still[j] = true end end end
        end
    end
    W.waterTodo = {}
    for i in pairs(g.gw) do
        local x, y = g:XY(i)
        for _, d in ipairs({{-2, -2}, {2, -2}, {-2, 2}, {2, 2}}) do
            local cx, cy = floor((x + d[1]) / CHUNK), floor((y + d[2]) / CHUNK)
            if cx >= 0 and cy >= 0 and cx * CHUNK < g.W and cy * CHUNK < g.H then W.waterTodo[cx + cy * 1000] = true end
        end
    end
    W.waterNoise = SK.NoiseFn(g.W * 7 + g.H)
end

-- what grows and lies in it: laid on its own, since a bridge or a harbour clears its place
local function green(w)
    A.Free(w.green)
    local g, CS = C.G, SK.CELL
    local nz = W.waterNoise
    local b, any = A.NewBatch(), false
    local function near(x, y, r, bad)
        for dy = -r, r do
            for dx = -r, r do
                local j = g:Idx(x + dx, y + dy)
                if j and bad(j) then return true end
            end
        end
    end
    local function built(j)
        local o = C.occ and C.occ[j] and C.blds[C.occ[j]]
        return g.under[j] or g.lay[j] or g.road[j] or (o and not o.def.wall)
    end
    for y = w.cy * CHUNK, min(g.H, (w.cy + 1) * CHUNK) - 1 do
        for x = w.cx * CHUNK, min(g.W, (w.cx + 1) * CHUNK) - 1 do
            local i = g:Idx(x, y)
            local v = g.gw[i]
            if v then
                local h = A.Hash(x, y, 3)
                local z = W.LandZ(x, y)
                local wx, wy = g.ox + (x + 0.5) * CS, g.oy + (y + 0.5) * CS
                local function put(name, dx, dy, dz, yaw, s)
                    any = true
                    b:Add(name, 1, wx + dx, wy + dy, z + dz, yaw, W.LightAt(wx + dx, wy + dy, z + 40), s)
                end
                if v == 2 then
                    if h > 0.3 and not g.under[i] then
                        put(h > 0.65 and "ford0" or "ford1", (A.Hash(x, y, 4) - 0.5) * 22, (A.Hash(x, y, 5) - 0.5) * 22, 1.4, h * 1000 % 360, 0.62 + A.Hash(x, y, 6) * 0.45)
                    end
                else
                    local d = far[i] or 1
                    if d == 1 and nz(x / 5.5 + 9, y / 5.5) > 0.47 and not near(x, y, 2, function(j) return g.gw[j] == 2 or built(j) end) then
                        for _, e in ipairs({{1, 0}, {-1, 0}, {0, 1}, {0, -1}}) do
                            local j = g:Idx(x + e[1], y + e[2])
                            if j and not g.gw[j] then
                                for s = 1, h > 0.4 and 3 or 2 do
                                    local a, c = A.Hash(x + e[1] * 3, y + e[2] * 5, s + 10), A.Hash(x + e[1] * 7, y + e[2] * 2, s + 20)
                                    local o, t = 7 + a * 14, (c - 0.5) * 42
                                    put(c > 0.5 and "reed0" or "reed1", e[1] * o + e[2] * t, e[2] * o + e[1] * t, -2, a * 360, 0.72 + c * 0.42)
                                end
                                break
                            end
                        end
                    end
                    if still[i] and d <= 3 and nz(x / 4.2, y / 4.2 + 31) > 0.6 and not near(x, y, 2, built) then
                        for s = 1, 1 + floor(h * 3.4) do
                            local a, c = A.Hash(x, y, s + 30), A.Hash(x, y, s + 40)
                            put("lily", (a - 0.5) * 44, (c - 0.5) * 44, 1 + s * 0.12, a * 360, 0.3 + c * 0.36)
                        end
                    end
                end
            end
        end
    end
    w.green = any and b:Finish() or {}
end

local S = {F = {}, Z = {}, Q = {}, L = {}}
local G2 = {}
local function build(key)
    local g, CS = C.G, SK.CELL
    local gw, nz = g.gw, W.waterNoise
    local cx, cy = key % 1000, floor(key / 1000)
    local x0, y0 = cx * CHUNK, cy * CHUNK
    local w = {key = key, cx = cx, cy = cy}
    local n = A.small and CHUNK or CHUNK * 2
    local st = CHUNK / n
    S.n, S.x0, S.y0, S.d = n, g.ox + x0 * CS, g.oy + y0 * CS, st * CS
    local function wet(x, y) local i = g:Idx(x, y) return i and gw[i] and 1 end
    local function deep(x, y) local i = g:Idx(x, y) return i and gw[i] == 1 and 1 + min(1, max(0, (far[i] or 1) - 2) / 3) end
    -- the light changes slowly over open water: a few readings will do
    local LG = {}
    for j = 0, 4 do
        for i = 0, 4 do
            local x, y = x0 + i * 4, y0 + j * 4
            LG[j * 5 + i] = W.LightAt(g.ox + x * CS, g.oy + y * CS, W.LandZ(floor(x), floor(y)) + 50)
        end
    end
    local lo, hi = math.huge, -math.huge
    for j = 0, n do
        for i = 0, n do
            local k = j * 64 + i
            local x, y = x0 + i * st, y0 + j * st
            local f = W.Around(x, y, 1.5, wet)
            if f > 0 then
                local e = 4 * f * (1 - f)
                f = f + ((nz(x / 1.9, y / 1.9) - 0.5) * 0.3 + (nz(x / 0.8, y / 0.8 + 50) - 0.5) * 0.14) * e
            end
            S.F[k] = f
            if f > 0.02 then
                S.Q[k] = W.Around(x, y, 1.7, deep)
                -- the level of the sheet: the cells around it, all of them wet ones
                local s, c, top = 0, 0, -math.huge
                for yy = floor(y - 2), floor(y + 1.99) do
                    for xx = floor(x - 2), floor(x + 1.99) do
                        local q = g:Idx(xx, yy)
                        local v = q and gw[q]
                        if v then
                            local d = 1 / (0.4 + (xx + 0.5 - x) ^ 2 + (yy + 0.5 - y) ^ 2)
                            s, c = s + (W.LandZ(xx, yy) + (v == 2 and 3.2 or 0)) * d, c + d
                        end
                    end
                end
                local lz = W.LandZ(floor(x), floor(y))
                local level = c > 0 and s / c or lz
                local wx, wy = g.ox + x * CS, g.oy + y * CS
                local gz = W.GroundZ(wx, wy, lz)
                if math.abs(gz - lz) > 40 then gz = lz - 4 end
                G2[k] = gz + 1.3
                S.Z[k] = max(level, gz + 2.4)
                lo, hi = min(lo, gz), max(hi, S.Z[k])
            else G2[k], S.Z[k], S.Q[k] = 0, 0, 0 end
            local u, v = min(3.999, i * st / 4), min(3.999, j * st / 4)
            local a, b = floor(u), floor(v)
            local p = b * 5 + a
            u, v = u - a, v - b
            S.L[k] = (LG[p] * (1 - u) + LG[p + 1] * u) * (1 - v) + (LG[p + 5] * (1 - u) + LG[p + 6] * u) * v
        end
    end
    -- far out the bed is never seen: it is left away
    local F, Q = S.F, S.Q
    local function hidden(k)
        return min(Q[k], Q[k + 1], Q[k + 64], Q[k + 65]) > 0.985 and min(F[k], F[k + 1], F[k + 64], F[k + 65]) > 0.97
    end
    local Z = S.Z
    S.Z = G2
    W.RimZ(S, 1.3, Z)
    Lay.Start()
    W.LaySheet(S, {0.15, 0.33, 0.44, 0.56}, paintMud, 260, hidden)
    w.mud = Lay.Done()
    S.Z = Z
    Lay.Start()
    W.LaySheet(S, {0.43, 0.55}, paintWater, 320)
    w.sheet = Lay.Done()
    green(w)
    w.x, w.y = g.ox + (x0 + CHUNK / 2) * CS, g.oy + (y0 + CHUNK / 2) * CS
    w.z, w.r = lo < hi and (lo + hi) / 2 or g.oz, CHUNK * CS * 0.72 + (lo < hi and (hi - lo) / 2 or 0) + 30
    W.waters[key] = w
end
W.BuildWater = build

-- one square a frame, the nearest first. True while there is work to do.
function W.StepWater()
    if W.waterGreen then
        local key = next(W.waterGreen)
        if key then
            W.waterGreen[key] = nil
            if W.waters[key] then green(W.waters[key]) end
            return true
        end
        W.waterGreen = nil
    end
    local todo = W.waterTodo
    if not todo then return false end
    local g, eye = C.G, EyePos()
    local ex, ey = (eye.x - g.ox) / SK.CELL / CHUNK - 0.5, (eye.y - g.oy) / SK.CELL / CHUNK - 0.5
    local best, bd
    for key in pairs(todo) do
        local d = (key % 1000 - ex) ^ 2 + (floor(key / 1000) - ey) ^ 2
        if not bd or d < bd then best, bd = key, d end
    end
    if not best then W.waterTodo = nil return false end
    todo[best] = nil
    build(best)
    return true
end

-- something was laid over the water or built beside it: reeds and lilies make room
function W.WaterTouched(x, y, r)
    if not C.G or not C.G.gw then return end
    r = r or 3
    for cy = floor((y - r) / CHUNK), floor((y + r) / CHUNK) do
        for cx = floor((x - r) / CHUNK), floor((x + r) / CHUNK) do
            local key = cx + cy * 1000
            if W.waters[key] then
                W.waterGreen = W.waterGreen or {}
                W.waterGreen[key] = true
            end
        end
    end
end

---------------------------------------------------------------- the frame

local seen, seenN = {}, 0
local flow = Matrix()
local shift, size = Vector(), Vector(1, 1, 1)
local function drift(m, x, y, s)
    flow:Identity()
    shift:SetUnpacked(x % 1, y % 1, 0)
    size:SetUnpacked(s, s, 1)
    flow:SetTranslation(shift)
    flow:Scale(size)
    m:SetMatrix("$basetexturetransform", flow)
end

-- flat things come first. The sheet leaves its mark in depth: hulls, piles and feet go under where it covers them.
function W.DrawWater(now)
    seenN = 0
    for _, w in pairs(W.waters) do
        if W.InView(w.x, w.y, w.z, w.r) then
            seenN = seenN + 1
            seen[seenN] = w
        end
    end
    if seenN == 0 then return end
    local m = W.WaterMats()
    render.SetMaterial(m.mud)
    for k = 1, seenN do A.DrawMeshes(seen[k].mud) end
    drift(m.water, now * 0.011 + sin(now * 0.31) * 0.012, now * 0.007 + cos(now * 0.23) * 0.012, 1)
    render.OverrideDepthEnable(true, true)
    render.SetMaterial(m.water)
    for k = 1, seenN do A.DrawMeshes(seen[k].sheet) end
    render.OverrideDepthEnable(true, false)
    drift(m.glint, -now * 0.009 + sin(now * 0.4) * 0.016, now * 0.013, 1.37)
    render.SetMaterial(m.glint)
    for k = 1, seenN do A.DrawMeshes(seen[k].sheet) end
end

-- with the atlas already set: what stands up out of it
function W.DrawWaterGreen()
    for k = 1, seenN do A.DrawMeshes(seen[k].green) end
end
