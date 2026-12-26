-- Stockade: turns the atlas and the primitive models (sh_props / sh_rigs) into meshes.
-- The same rules as _fontes/malha.py, which renders the previews outside the game.
--
-- Geometry is worked out once per model (positions, normals, texture) and kept as plain numbers;
-- a mesh for a colour, a light level or a pose is then just a pass over those numbers.
SK = SK or {}
SK.A = SK.A or {}
local A = SK.A

local floor, ceil, min, max, abs, sqrt, sin, cos, rad, pi = math.floor, math.ceil, math.min, math.max, math.abs, math.sqrt,
    math.sin, math.cos, math.rad, math.pi
local TILE = 64
local AW, AH = SK.AtlasSize[1], SK.AtlasSize[2]
local SX, SY, SZ = -0.45, 0.55, 0.72
do local l = sqrt(SX * SX + SY * SY + SZ * SZ) SX, SY, SZ = SX / l, SY / l, SZ / l end

---------------------------------------------------------------- materials

function A.Materials()
    if A.mat then return end
    local png = Material("stockade/atlas.png", "noclamp mips smooth")
    A.mat = CreateMaterial("sk_atlas_2", "UnlitGeneric", {
        ["$basetexture"] = "color/white", ["$vertexcolor"] = 1, ["$alphatest"] = 1, ["$alphatestreference"] = 0.42,
        ["$nocull"] = 1,
    })
    if png and not png:IsError() then A.mat:SetTexture("$basetexture", png:GetTexture("$basetexture")) end
    A.flat = CreateMaterial("sk_flat_1", "UnlitGeneric", {
        ["$basetexture"] = "color/white", ["$vertexcolor"] = 1, ["$vertexalpha"] = 1, ["$translucent"] = 1, ["$nocull"] = 1,
    })
    -- soft contact shadows and worn ground under buildings: plain alpha over the real map
    A.shadow = A.Image("sk_shadow_1", "stockade/shadow.png")
    A.earth = A.Image("sk_earth_1", "stockade/earth.png")
    A.field = A.Image("sk_field_1", "stockade/field.png")
    A.cobbled = A.Image("sk_cobbled_1", "stockade/cobbled.png")
    A.ui = Material("stockade/ui.png", "noclamp smooth")
end

-- a translucent, vertex-coloured material from one of our pictures
function A.Image(name, path, extra)
    local png = Material(path, "noclamp smooth mips")
    local t = {["$basetexture"] = "color/white", ["$vertexcolor"] = 1, ["$vertexalpha"] = 1, ["$translucent"] = 1, ["$nocull"] = 1}
    for k, v in pairs(extra or {}) do t[k] = v end
    local m = CreateMaterial(name, "UnlitGeneric", t)
    if png and not png:IsError() then m:SetTexture("$basetexture", png:GetTexture("$basetexture")) end
    return m
end

---------------------------------------------------------------- memory

-- Every mesh of the gamemode is made and thrown away here, so that it can be counted. The 32-bit game has a few
-- hundred megabytes to spare and simply dies when they are gone; what has not been on screen for the longest time
-- is given back before that (and made again should it be needed).
A.bytes = A.bytes or 0
local sizes = setmetatable({}, {__mode = "k"})
A.small = jit and jit.arch == "x86" or false
A.LIMIT = {frames = A.small and 90e6 or 420e6, props = A.small and 40e6 or 160e6, land = A.small and 70e6 or 260e6}
function A.Bake(tris)
    local m = Mesh()
    m:BuildFromTriangles(tris)
    local b = #tris * 64
    sizes[m] = b
    A.bytes = A.bytes + b
    return m, b
end
function A.Free(l)
    for k, m in ipairs(l or {}) do
        if m.Destroy then
            A.bytes = A.bytes - (sizes[m] or 0)
            sizes[m] = nil
            m:Destroy()
        end
        l[k] = nil
    end
end
function A.SizeOf(l)
    local n = 0
    for _, m in ipairs(l or {}) do n = n + (sizes[m] or 0) end
    return n
end

-- a shelf of mesh lists with a size limit: the ones longest unused leave first
local Shelf = {}
Shelf.__index = Shelf
function A.NewShelf(limit) return setmetatable({n = 0, limit = limit, items = {}}, Shelf) end
function Shelf:Get(key)
    local it = self.items[key]
    if it then it.at = RealTime() return it.l end
end
function Shelf:Put(key, l)
    local size = A.SizeOf(l)
    self.items[key] = {l = l, at = RealTime(), size = size}
    self.n = self.n + size
    if self.n > self.limit then self:Trim(self.limit * 0.8) end
    return l
end
function Shelf:Trim(to)
    local list = {}
    local now = RealTime()
    for key, it in pairs(self.items) do if now - it.at > 1 then list[#list + 1] = {key, it} end end
    table.sort(list, function(a, b) return a[2].at < b[2].at end)
    for _, e in ipairs(list) do
        if self.n <= to then break end
        self.n = self.n - e[2].size
        A.Free(e[2].l)
        self.items[e[1]] = nil
    end
end
function Shelf:Clear()
    for _, it in pairs(self.items) do A.Free(it.l) end
    self.items, self.n = {}, 0
end

---------------------------------------------------------------- small maths

local function hsh(a, b, c)
    local v = sin(a * 12.9898 + b * 78.233 + c * 37.719) * 43758.5453
    return v - floor(v)
end
A.Hash = hsh

local function norm3(x, y, z)
    local l = sqrt(x * x + y * y + z * z)
    if l < 1e-9 then return 0, 0, 1 end
    return x / l, y / l, z / l
end

local function cross3(ax, ay, az, bx, by, bz)
    return ay * bz - az * by, az * bx - ax * bz, ax * by - ay * bx
end

local function light(nx, ny, nz)
    local d = nx * SX + ny * SY + nz * SZ
    return 0.53 + 0.09 * nz + (d > 0 and 0.46 * d or 0)
end
A.Light = light

---------------------------------------------------------------- geometry

-- a corner is {x, y, z, u, v, nx, ny, nz, k}; the output is flat lists, one entry per vertex
local Geo = {}
Geo.__index = Geo

function A.NewGeo(q)
    return setmetatable({n = 0, q = q or 1, X = {}, Y = {}, Z = {}, NX = {}, NY = {}, NZ = {}, U = {}, V = {}, K = {}, T = {}, E = {}}, Geo)
end

function Geo:put(c, tint)
    local n = self.n + 1
    self.n = n
    self.X[n], self.Y[n], self.Z[n], self.U[n], self.V[n] = c[1], c[2], c[3], c[4], c[5]
    self.NX[n], self.NY[n], self.NZ[n], self.K[n], self.T[n] = c[6], c[7], c[8], c[9], tint
    if tint then self.tinted = true end
    -- part of a realm's emblem: which one is only known when the colour is (see instance)
    if self.em then self.E[n] = true end
end

function Geo:fan(poly, tint)
    for k = 2, #poly - 1 do
        self:put(poly[1], tint) self:put(poly[k], tint) self:put(poly[k + 1], tint)
    end
end

local function clip(poly, axis, val, ge)
    local out = {}
    local n = #poly
    for k = 1, n do
        local a, b = poly[k], poly[k % n + 1]
        local da, db = a[axis] - val, b[axis] - val
        local ina, inb
        if ge then ina, inb = da >= -1e-9, db >= -1e-9 else ina, inb = da <= 1e-9, db <= 1e-9 end
        if ina then out[#out + 1] = a end
        if ina ~= inb then
            local t = da / (da - db)
            local c = {}
            for m = 1, 9 do c[m] = a[m] + (b[m] - a[m]) * t end
            out[#out + 1] = c
        end
    end
    return out
end

-- a flat polygon whose u, v count in tiles: cut tile by tile, because an atlas cannot repeat by itself
function Geo:tiled(poly, name, tint)
    local reg = SK.Tiles[name]
    if not reg then return end
    local u0, u1, v0, v1 = math.huge, -math.huge, math.huge, -math.huge
    for k = 1, #poly do
        local c = poly[k]
        u0, u1, v0, v1 = min(u0, c[4]), max(u1, c[4]), min(v0, c[5]), max(v1, c[5])
    end
    local i0, i1 = floor(u0 + 1e-6), ceil(u1 - 1e-6)
    local j0, j1 = floor(v0 + 1e-6), ceil(v1 - 1e-6)
    local rx, ry, rw, rh = reg[1], reg[2], reg[3], reg[4]
    for i = i0, max(i1, i0 + 1) - 1 do
        for j = j0, max(j1, j0 + 1) - 1 do
            local p = poly
            if u0 < i then p = clip(p, 4, i, true) end
            if #p >= 3 and u1 > i + 1 then p = clip(p, 4, i + 1, false) end
            if #p >= 3 and v0 < j then p = clip(p, 5, j, true) end
            if #p >= 3 and v1 > j + 1 then p = clip(p, 5, j + 1, false) end
            if #p >= 3 then
                local o = {}
                for k = 1, #p do
                    local c = p[k]
                    o[k] = {c[1], c[2], c[3], (rx + min(1, max(0, c[4] - i)) * rw) / AW, (ry + min(1, max(0, c[5] - j)) * rh) / AH,
                        c[6], c[7], c[8], c[9]}
                end
                self:fan(o, tint)
            end
        end
    end
end

-- u, v from 0 to 1 over one whole picture
function Geo:stretch(poly, name, tint)
    local reg = SK.Decals[name] or SK.Tiles[name]
    if not reg then return end
    local o = {}
    for k = 1, #poly do
        local c = poly[k]
        o[k] = {c[1], c[2], c[3], (reg[1] + c[4] * reg[3]) / AW, (reg[2] + c[5] * reg[4]) / AH, c[6], c[7], c[8], c[9]}
    end
    self.em = name == "em1"
    self:fan(o, tint)
    self.em = nil
end

-- TL, TR, BR, BL = {x, y, z}; nx.. = normal used only for the light (leaves, cloth); kk = brightness per corner
function Geo:face(TL, TR, BR, BL, name, tint, nx, ny, nz, ou, ov, kk, uv)
    local gx, gy, gz = cross3(BL[1] - TL[1], BL[2] - TL[2], BL[3] - TL[3], TR[1] - TL[1], TR[2] - TL[2], TR[3] - TL[3])
    if gx * gx + gy * gy + gz * gz < 1e-6 then
        gx, gy, gz = cross3(BL[1] - TR[1], BL[2] - TR[2], BL[3] - TR[3], BR[1] - TR[1], BR[2] - TR[2], BR[3] - TR[3])
    end
    gx, gy, gz = norm3(gx, gy, gz)
    if not nx then nx, ny, nz = gx, gy, gz end
    local P = {TL, TR, BR, BL}
    if SK.Decals[name] then
        local o = {}
        for k = 1, 4 do
            local p = P[k]
            local u, v = (k == 2 or k == 3) and 1 or 0, k > 2 and 1 or 0
            if uv then u, v = uv[u * 2 + 1], uv[v * 2 + 2] end
            o[k] = {p[1], p[2], p[3], u, v, nx, ny, nz, kk and kk[k] or 1}
        end
        self:stretch(o, name, tint)
        return
    end
    local ux, uy, uz = TR[1] - TL[1], TR[2] - TL[2], TR[3] - TL[3]
    if ux * ux + uy * uy + uz * uz < 1e-6 then ux, uy, uz = BR[1] - BL[1], BR[2] - BL[2], BR[3] - BL[3] end
    ux, uy, uz = norm3(ux, uy, uz)
    local vx, vy, vz = norm3(cross3(ux, uy, uz, gx, gy, gz))
    local o = {}
    for k = 1, 4 do
        local p = P[k]
        local dx, dy, dz = p[1] - TL[1], p[2] - TL[2], p[3] - TL[3]
        o[k] = {p[1], p[2], p[3], (dx * ux + dy * uy + dz * uz) / TILE + (ou or 0), (dx * vx + dy * vy + dz * vz) / TILE + (ov or 0),
            nx, ny, nz, kk and kk[k] or 1}
    end
    self:tiled(o, name, tint)
end

local function p3(h, k) return {h[k * 3 + 1], h[k * 3 + 2], h[k * 3 + 3]} end

local PRIM = {}

function PRIM.box(g, d, tint)
    local x0, y0, z0, x1, y1, z1 = unpack(d.p)
    local side, top = d.side, d.top or d.side
    local a, b, c, e = {x1, y0, z1}, {x1, y1, z1}, {x1, y1, z0}, {x1, y0, z0}
    local f, h, i, j = {x0, y1, z1}, {x0, y0, z1}, {x0, y0, z0}, {x0, y1, z0}
    local ou, ov = hsh(x0, y0, z0), hsh(y1, z1, x1)
    g:face(a, b, c, e, d.px or side, tint, nil, nil, nil, ou, ov)
    g:face(f, h, i, j, d.nx or side, tint, nil, nil, nil, ou, ov)
    g:face(b, f, j, c, d.py or side, tint, nil, nil, nil, ou, ov)
    g:face(h, a, e, i, d.ny or side, tint, nil, nil, nil, ou, ov)
    g:face(b, a, h, f, d.pz or top, tint, nil, nil, nil, ou, ov)
    if z0 > 3 or g.part then g:face(e, c, j, i, d.bot or side, tint, nil, nil, nil, ou, ov) end
end

function PRIM.hexa(g, d, tint)
    local h = d.h
    local t0, t1, t2, t3, b0, b1, b2, b3 = p3(h, 0), p3(h, 1), p3(h, 2), p3(h, 3), p3(h, 4), p3(h, 5), p3(h, 6), p3(h, 7)
    local top, side = d.top, d.side or d.top
    g:face(t0, t1, t2, t3, top, tint)
    local function edge(p, q, r, s)
        if (p[1] - q[1]) ^ 2 + (p[2] - q[2]) ^ 2 + (p[3] - q[3]) ^ 2 > 1e-4 then g:face(p, q, r, s, side, tint) end
    end
    -- the two ends, then the long sides with the grain running along them
    edge(t1, t0, b0, b1)
    edge(t3, t2, b2, b3)
    edge(b0, t0, t3, b3)
    edge(t1, b1, b2, t2)
    if g.q >= 1 then g:face(b1, b0, b3, b2, d.bot or side, tint) end
end

-- where a flag's cloth hangs: drawn every frame as cloth in the wind (A.DrawFlags), not baked into the model
function PRIM.cloth(g, d, tint)
    g.flags = g.flags or {}
    g.flags[#g.flags + 1] = {d.p[1], d.p[2], d.p[3], d.p[4], d.p[5]}
end

function PRIM.quad(g, d, tint)
    local q = d.q
    local nx, ny, nz
    if d.n then nx, ny, nz = norm3(d.n[1], d.n[2], d.n[3]) end
    g:face(p3(q, 0), p3(q, 1), p3(q, 2), p3(q, 3), d.tile, tint, nx, ny, nz, 0, 0, d.k, d.uv)
end

function PRIM.cyl(g, d, tint)
    local c, a, r0, r1 = d.c, d.a, d.r[1], d.r[2]
    local n = d.n or 8
    if g.q < 1 then n = max(4, floor(n * g.q + 0.5)) end
    local L = sqrt(a[1] ^ 2 + a[2] ^ 2 + a[3] ^ 2)
    if L < 1e-6 then return end
    local ax, ay, az = a[1] / L, a[2] / L, a[3] / L
    local ux, uy, uz
    if abs(az) < 0.9 then ux, uy, uz = norm3(cross3(0, 0, 1, ax, ay, az)) else ux, uy, uz = norm3(cross3(1, 0, 0, ax, ay, az)) end
    local vx, vy, vz = cross3(ax, ay, az, ux, uy, uz)
    local ew, ed = 1, 1
    if d.e then ew, ed = d.e[1], d.e[2] end
    local per, slope = 2 * pi * max(r0, r1), (r0 - r1) / L
    local ring = {}
    for k = 0, n do
        local t = k / n * 2 * pi
        local ct, st = cos(t), sin(t)
        local dx, dy, dz = ux * ct * ew + vx * st * ed, uy * ct * ew + vy * st * ed, uz * ct * ew + vz * st * ed
        local nx, ny, nz = norm3(ux * ct / ew + vx * st / ed + ax * slope, uy * ct / ew + vy * st / ed + ay * slope, uz * ct / ew + vz * st / ed + az * slope)
        ring[k] = {c[1] + a[1] + dx * r1, c[2] + a[2] + dy * r1, c[3] + a[3] + dz * r1, c[1] + dx * r0, c[2] + dy * r0, c[3] + dz * r0,
            nx, ny, nz, k / n * per / TILE}
    end
    local o, v1 = hsh(c[1], c[2], c[3]), L / TILE
    for k = 0, n - 1 do
        local p, q = ring[k], ring[k + 1]
        g:tiled({{p[1], p[2], p[3], p[10], o, p[7], p[8], p[9], 1}, {q[1], q[2], q[3], q[10], o, q[7], q[8], q[9], 1},
            {q[4], q[5], q[6], q[10], o + v1, q[7], q[8], q[9], 1}, {p[4], p[5], p[6], p[10], o + v1, p[7], p[8], p[9], 1}}, d.side, tint)
    end
    local cap = d.cap or d.side
    for e = 1, 2 do
        local r, s = e == 1 and r1 or r0, e == 1 and 1 or -1
        if r >= 0.05 and not (e == 2 and (d.open or g.q < 1)) then
            local poly = {}
            for j = 0, n - 1 do
                local k = e == 1 and j or n - 1 - j
                local t = k / n * 2 * pi
                local p, w = ring[k], e == 1 and 0 or 3
                local cu, cv = cos(t), sin(t)
                if SK.Decals[cap] then cu, cv = 0.5 + cu * 0.5, 0.5 + cv * 0.5 else cu, cv = 0.5 + cu * r / TILE, 0.5 + cv * r / TILE end
                poly[#poly + 1] = {p[1 + w], p[2 + w], p[3 + w], cu, cv, ax * s, ay * s, az * s, 1}
            end
            if SK.Decals[cap] then g:stretch(poly, cap, tint) else g:tiled(poly, cap, tint) end
        end
    end
end

function PRIM.ball(g, d, tint)
    local c, r = d.c, d.r
    local nu, nv = d.n[1], d.n[2]
    if g.q < 1 and not d.flat then nu, nv = max(5, floor(nu * g.q + 0.5)), max(3, floor(nv * g.q + 0.5)) end
    local seed, j, lo, hi = d.seed or 0, d.j or 0, d.lo or 0, d.hi or 1
    local rm = max(r[1], r[2])
    local R = {}
    for b = 0, nv do
        local ph = (lo + (hi - lo) * b / nv) * pi
        local row = {}
        for a = 0, nu do
            local aa = a % nu
            local th = aa / nu * 2 * pi
            local k = 1
            if j > 0 then
                local pole = (b == 0 and lo == 0) or (b == nv and hi == 1)
                k = 1 + (hsh(pole and 0 or aa, b, seed) - 0.5) * 2 * j
            end
            local dx, dy, dz = sin(ph) * cos(th), sin(ph) * sin(th), cos(ph)
            local nx, ny, nz = norm3(dx / r[1], dy / r[2], dz / r[3])
            row[a] = {c[1] + dx * r[1] * k, c[2] + dy * r[2] * k, c[3] + dz * r[3] * k, a / nu * 2 * pi * rm / TILE,
                (lo + (hi - lo) * b / nv) * pi * r[3] / TILE, nx, ny, nz, 1}
        end
        R[b] = row
    end
    local function flat(f)
        local p, q, s = f[1], f[2], f[3]
        local nx, ny, nz = norm3(cross3(s[1] - p[1], s[2] - p[2], s[3] - p[3], q[1] - p[1], q[2] - p[2], q[3] - p[3]))
        local ux, uy, uz = 1, 0, 0
        if abs(nz) < 0.85 then ux, uy, uz = norm3(cross3(0, 0, 1, nx, ny, nz)) end
        local vx, vy, vz = norm3(cross3(ux, uy, uz, nx, ny, nz))
        local o = {}
        for k = 1, 3 do
            local w = f[k]
            o[k] = {w[1], w[2], w[3], (w[1] * ux + w[2] * uy + w[3] * uz) / TILE, (w[1] * vx + w[2] * vy + w[3] * vz) / TILE, nx, ny, nz, 1}
        end
        g:tiled(o, (d.top and nz > 0.62) and d.top or d.tile, tint)
    end
    for b = 0, nv - 1 do
        for a = 0, nu - 1 do
            local q1, q2, q3, q4 = R[b][a], R[b][a + 1], R[b + 1][a + 1], R[b + 1][a]
            if b == 0 and lo == 0 then
                if d.flat then flat({q1, q3, q4}) else g:tiled({q1, q3, q4}, d.tile, tint) end
            elseif b == nv - 1 and hi == 1 then
                if d.flat then flat({q1, q2, q3}) else g:tiled({q1, q2, q3}, d.tile, tint) end
            elseif d.flat then
                flat({q1, q2, q3})
                flat({q1, q3, q4})
            else
                g:tiled({q1, q2, q3, q4}, d.tile, tint)
            end
        end
    end
end

-- clumps of leaves spread over an invisible egg, each lit as if it were part of a round crown
-- a picture seen from the front (+x) and laid on the curve of an ellipsoid: faces, beards
function PRIM.mask(g, d, tint)
    local c, r = d.c, d.r
    local nu, nv = d.n[1], d.n[2]
    if g.q < 1 then nu, nv = max(4, floor(nu * g.q + 0.5)), max(3, floor(nv * g.q + 0.5)) end
    local side = rad(d.a)
    local pt, pb = math.acos(max(-1, min(1, d.zt / r[3]))), math.acos(max(-1, min(1, d.zb / r[3])))
    local R = {}
    for b = 0, nv do
        local ph = pt + (pb - pt) * b / nv
        local row = {}
        for a = 0, nu do
            local th = -side + 2 * side * a / nu
            local dx, dy, dz = sin(ph) * cos(th), sin(ph) * sin(th), cos(ph)
            local qx, qy, qz = dx * r[1], dy * r[2], dz * r[3]
            local nx, ny, nz = norm3(dx / r[1], dy / r[2], dz / r[3])
            row[a] = {c[1] + qx, c[2] + qy, c[3] + qz, max(0, min(1, 0.5 + qy / (2 * d.w))), max(0, min(1, (d.zt - qz) / (d.zt - d.zb))), nx, ny, nz, 1}
        end
        R[b] = row
    end
    for b = 0, nv - 1 do
        for a = 0, nu - 1 do g:stretch({R[b][a], R[b][a + 1], R[b + 1][a + 1], R[b + 1][a]}, d.tile, tint) end
    end
end

-- cloth or a limb made of rings {z, x, y, rx, ry, fold}; the folds deepen from ring to ring and stay darker inside
function PRIM.loft(g, d, tint)
    local c, R, n = d.c, d.r, d.n
    if g.q < 1 then n = max(6, floor(n * g.q + 0.5)) end
    local nf, sd, p = d.f or 0, d.sd or 0, 2 / (d.p or 2)
    if g.q < 0.35 then nf = 0 end
    local m, per = #R, 0
    local G = {}
    for i = 1, m do
        local r = R[i]
        local row, amp = {}, r[6] or 0
        for k = 0, n - 1 do
            local t = (k / n + 0.5) * 2 * pi
            local ct, st = cos(t), sin(t)
            local w = nf > 0 and sin(t * nf + sin(t * 2 + sd) * 1.3) * 0.7 + sin(t * (nf + 3) + sd) * 0.3 or 0
            local x = abs(ct) ^ p * (ct < 0 and -1 or 1) * (r[4] + amp * w)
            local y = abs(st) ^ p * (st < 0 and -1 or 1) * (r[5] + amp * w)
            row[k] = {c[1] + r[2] + x, c[2] + r[3] + y, c[3] + r[1], 1 + 0.3 * w * min(1, amp * 2)}
        end
        G[i] = row
        per = max(per, r[4], r[5])
    end
    local TL = TILE / (d.k or 1)
    per = 2 * pi * per / TL
    local s = R[m][1] < R[1][1] and -1 or 1
    local tot = 0
    for i = 2, m do
        local a, b = G[i][0], G[i - 1][0]
        tot = tot + sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2 + (a[3] - b[3]) ^ 2) / TL
    end
    -- where on the texture it starts: never across the seam, which would cut every triangle in two
    local o, V = hsh(c[1], c[2], c[3] + R[1][1]) * max(0, 1 - tot), {}
    for i = 1, m do
        if i > 1 then
            local a, b = G[i][0], G[i - 1][0]
            o = o + sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2 + (a[3] - b[3]) ^ 2) / TL
        end
        local row, dn, up = {}, G[max(i - 1, 1)], G[min(i + 1, m)]
        for k = 0, n do
            local q = k % n
            local a, b, e, f, v = G[i][(k + 1) % n], G[i][(k - 1) % n], up[q], dn[q], G[i][q]
            local nx, ny, nz = norm3(cross3(a[1] - b[1], a[2] - b[2], a[3] - b[3], e[1] - f[1], e[2] - f[2], e[3] - f[3]))
            row[k] = {v[1], v[2], v[3], k / n * per, o, nx * s, ny * s, nz * s, v[4]}
        end
        V[i] = row
    end
    for i = 1, m - 1 do
        local a, b = V[i], V[i + 1]
        if s > 0 then a, b = b, a end
        for k = 0, n - 1 do
            -- h: only the front (1) or the back (-1) half, both a little past the sides
            local u = d.h and (0.25 - abs((k + 0.5) / n - 0.5)) * d.h or 1
            if u > -0.045 then g:tiled({a[k], a[k + 1], b[k + 1], b[k]}, d.tile, tint) end
        end
    end
end

-- pieces sculpted in Blender (data_static/stockade/meshes.txt, written by _fontes/malhas.py): three levels of
-- detail each, the numbers packed as letters of six bits. A piece is unpacked the first time something wears it.
local packed
local function sculpted(name, lv)
    if not packed then
        packed = {}
        local raw = file.Read("data_static/stockade/meshes.txt", "GAME") or ""
        for head, body in string.gmatch(raw, "([^\n]+)\n([^\n]+)\n") do
            local h = string.Explode(" ", head)
            local m = packed[h[1]]
            if not m then m = {} packed[h[1]] = m end
            local k, l = tonumber(h[2]) + 1, tonumber(h[3])
            m[k] = m[k] or {}
            m[k][l] = {tint = h[4] == "1", nv = tonumber(h[5]), nt = tonumber(h[6]), lo = string.Explode(",", h[7]), sz = string.Explode(",", h[8]), body = body}
        end
        if not next(packed) then ErrorNoHalt("Stockade: data_static/stockade/meshes.txt is missing\n") end
    end
    local m = packed[name]
    if not m then return nil end
    for k, piece in ipairs(m) do
        local p = piece[lv]
        if p.body then
            local byte, s = string.byte, p.body
            local x0, y0, z0 = tonumber(p.lo[1]), tonumber(p.lo[2]), tonumber(p.lo[3])
            local sx, sy, sz = tonumber(p.sz[1]) / 4095, tonumber(p.sz[2]) / 4095, tonumber(p.sz[3]) / 4095
            local V, T = {}, {}
            for i = 0, p.nv - 1 do
                local a, b, c, d, e, f, g, h, q, r, t, w = byte(s, i * 12 + 1, i * 12 + 12)
                local nx, ny = (g - 40) / 31.5 - 1, (h - 40) / 31.5 - 1
                local nz = 1 - abs(nx) - abs(ny)
                if nz < 0 then
                    local ox = nx
                    nx = (1 - abs(ny)) * (nx >= 0 and 1 or -1)
                    ny = (1 - abs(ox)) * (ny >= 0 and 1 or -1)
                end
                nx, ny, nz = norm3(nx, ny, nz)
                V[i] = {x0 + ((a - 40) * 64 + b - 40) * sx, y0 + ((c - 40) * 64 + d - 40) * sy, z0 + ((e - 40) * 64 + f - 40) * sz,
                    ((q - 40) * 64 + r - 40) / 4095, ((t - 40) * 64 + w - 40) / 4095, nx, ny, nz}
            end
            local at = p.nv * 12
            for i = 0, p.nt * 3 - 1 do
                local a, b = byte(s, at + i * 2 + 1, at + i * 2 + 2)
                T[i + 1] = (a - 40) * 64 + b - 40
            end
            p.V, p.T, p.body = V, T, nil
        end
    end
    return m
end

function PRIM.mesh(g, d)
    local lv = max(d.l or 0, g.q >= 0.9 and 0 or g.q >= 0.35 and 1 or 2)
    local m = sculpted(d.m, lv)
    if not m then return end
    local sc, a, c = d.s or 1, rad(d.yaw or 0), d.c
    local ca, sa = cos(a) * sc, sin(a) * sc
    local cn, sn = cos(a), sin(a)
    for k, piece in ipairs(m) do
        local p = piece[lv]
        local reg = SK.Decals["m_" .. d.m .. "_" .. (k - 1)]
        if reg then
            local V, T, tint = p.V, p.T, p.tint
            for i = 1, #T do
                local v = V[T[i]]
                g:put({v[1] * ca - v[2] * sa + c[1], v[1] * sa + v[2] * ca + c[2], v[3] * sc + c[3], (reg[1] + v[4] * reg[3]) / AW, (reg[2] + v[5] * reg[4]) / AH,
                    v[6] * cn - v[7] * sn, v[6] * sn + v[7] * cn, v[8], 1}, tint)
            end
        end
    end
end

function PRIM.tuft(g, d, tint)
    local c, r, n, s, seed, lo = d.c, d.r, d.n, d.s, d.seed or 0, d.lo or -0.55
    for i = 0, n - 1 do
        local z = 1 - (i + 0.5) / n * (1 - lo)
        local t = i * 2.399963 + hsh(i, 1, seed) * 0.9
        local q = sqrt(max(0, 1 - z * z))
        local dx, dy = q * cos(t), q * sin(t)
        local m = 0.62 + hsh(i, 2, seed) * 0.26
        local px, py, pz = c[1] + dx * r[1] * m, c[2] + dy * r[2] * m, c[3] + z * r[3] * m
        local nx, ny, nz = norm3(dx + (hsh(i, 3, seed) - 0.5) * 0.9, dy + (hsh(i, 4, seed) - 0.5) * 0.9, z * 0.7 + 0.35 + (hsh(i, 5, seed) - 0.5) * 0.7)
        local ux, uy, uz
        if abs(nz) < 0.9 then ux, uy, uz = norm3(cross3(0, 0, 1, nx, ny, nz)) else ux, uy, uz = norm3(cross3(1, 0, 0, nx, ny, nz)) end
        local vx, vy, vz = cross3(nx, ny, nz, ux, uy, uz)
        local a = hsh(i, 6, seed) * 2 * pi
        local h = s * (0.8 + hsh(i, 7, seed) * 0.45) / 2
        local ca, sa = cos(a) * h, sin(a) * h
        local ex, ey, ez = ux * ca + vx * sa, uy * ca + vy * sa, uz * ca + vz * sa
        local fx, fy, fz = -ux * sa + vx * ca, -uy * sa + vy * ca, -uz * sa + vz * ca
        local lx, ly, lz = norm3(dx, dy, z + 0.25)
        local k = 0.74 + 0.34 * (z - lo) / (1 - lo)
        g:stretch({{px - ex + fx, py - ey + fy, pz - ez + fz, 0, 0, lx, ly, lz, k}, {px + ex + fx, py + ey + fy, pz + ez + fz, 1, 0, lx, ly, lz, k},
            {px + ex - fx, py + ey - fy, pz + ez - fz, 1, 1, lx, ly, lz, k}, {px - ex - fx, py - ey - fy, pz - ez - fz, 0, 1, lx, ly, lz, k}}, d.tile, tint)
    end
end

function Geo:prim(d)
    local f = PRIM[d.t]
    if f then f(self, d, d.tint or false) end
end

-- {minz, maxz} of a model, for clipping it while it is being built
local function heights(g)
    local lo, hi = math.huge, -math.huge
    for k = 1, g.n do lo, hi = min(lo, g.Z[k]), max(hi, g.Z[k]) end
    g.lo, g.hi = lo, hi
end

---------------------------------------------------------------- from numbers to meshes

-- the vertex tables are kept and refilled: building a mesh makes no garbage
local pool = {}
local function vertex(k)
    local v = pool[k]
    if not v then
        v = {pos = Vector(), color = Color(255, 255, 255, 255), u = 0, v = 0}
        pool[k] = v
    end
    return v
end

local MAXV = 30000
local function flush(list, n)
    if n < 3 then return end
    local c = {}
    for k = 1, n do c[k] = pool[k] end
    list[#list + 1] = A.Bake(c)
end

local function paint(v, r, g, b, k)
    local c = v.color
    c.r, c.g, c.b = min(255, r * k), min(255, g * k), min(255, b * k)
end

-- ao: how much darker the foot of the model is (grounds it); which: nil = all, true = only tinted, false = only plain
local function instance(g, col, o)
    o = o or {}
    local ca, sa, ox, oy, oz = 1, 0, o.x or 0, o.y or 0, o.z or 0
    if o.yaw and o.yaw ~= 0 then ca, sa = cos(rad(o.yaw)), sin(rad(o.yaw)) end
    local ao, mul, sc = o.ao or 0, o.mul or 1, o.scale or 1
    local cr, cg, cb = col[1], col[2], col[3]
    local X, Y, Z, NX, NY, NZ, U, V, K, T, E = g.X, g.Y, g.Z, g.NX, g.NY, g.NZ, g.U, g.V, g.K, g.T, g.E
    -- the emblem that goes with this colour sits somewhere else on the sheet
    local e0, e1 = SK.Decals.em1, SK.Decals["em" .. (col.ci or 1)]
    local eu, ev = 0, 0
    if e0 and e1 then eu, ev = (e1[1] - e0[1]) / AW, (e1[2] - e0[2]) / AH end
    local list, n = o.list or {}, o.n or 0
    for k = 1, g.n, 3 do
        if o.which == nil or o.which == T[k] then
            if n + 3 > MAXV then flush(list, n) n = 0 end
            for j = k, k + 2 do
                n = n + 1
                local v = vertex(n)
                local x, y, z = X[j] * sc, Y[j] * sc, Z[j] * sc
                local nx, ny = NX[j], NY[j]
                v.pos:SetUnpacked(x * ca - y * sa + ox, x * sa + y * ca + oy, z + oz)
                v.u, v.v = U[j], V[j]
                local l = light(nx * ca - ny * sa, nx * sa + ny * ca, NZ[j]) * K[j] * mul
                if ao > 0 and z < 30 then l = l * (1 - ao * (1 - max(0, z) / 30)) end
                if E[j] then
                    v.u, v.v = U[j] + eu, V[j] + ev
                    paint(v, 255, 255, 255, l)
                elseif T[j] then paint(v, cr, cg, cb, l) else paint(v, 255, 255, 255, l) end
            end
        end
    end
    if o.keep then return list, n end
    flush(list, n)
    return list
end

function A.DrawMeshes(list)
    for k = 1, #list do list[k]:Draw() end
end

---------------------------------------------------------------- props (buildings, nature, walls)

A.geoCache = {}
A.propShelf = A.propShelf or A.NewShelf(A.LIMIT.props)

local function colOf(ci)
    local c = SK.COLORS[ci or 1] or SK.COLORS[1]
    return {c[1], c[2], c[3], ci = c.em or (SK.COLORS[ci or 1] and (ci or 1) or 1)}
end
A.ColOf = colOf

function A.GeoOf(name)
    local g = A.geoCache[name]
    if g then return g end
    local P = SK.Props[name]
    if not P then return nil end
    g = A.NewGeo(1)
    for _, d in ipairs(P) do g:prim(d) end
    heights(g)
    A.geoCache[name] = g
    return g
end

function A.Height(name)
    local g = A.GeoOf(name)
    return g and g.hi or 40
end

-- name: SK.Props key; ci: colour index; xfKey/xf: optional {yaw, x, y, z}; lum: light level on the spot (0.6 to 1.1)
function A.Prop(name, ci, xfKey, xf, lum)
    local g = A.GeoOf(name)
    if not g then return {} end
    local L = floor((lum or 1) * 10 + 0.5)
    local key = name .. "|" .. (g.tinted and ci or 0) .. "|" .. (xfKey or "") .. "|" .. L
    local m = A.propShelf:Get(key)
    if m then return m end
    xf = xf or {}
    return A.propShelf:Put(key, instance(g, colOf(ci), {yaw = xf[1], x = xf[2], y = xf[3], z = xf[4], ao = 0.3, mul = L / 10}))
end

---------------------------------------------------------------- flags in the wind

-- One wind for the whole field: every flag on the map flies the same way, and the way turns slowly.
function A.WindYaw()
    local t = CurTime()
    return 35 + math.sin(t * 0.045) * 26 + math.sin(t * 0.11) * 8
end

local function region(name)
    local r = SK.Decals[name]
    if not r then return nil end
    return r[1] / AW, r[2] / AH, r[3] / AW, r[4] / AH
end

-- the cloth bends in a travelling wave: still at the pole, freer towards the end, a little heavy at the tip
local function clothPoint(x, y, zt, w, h, u, v, dx, dy, t, seed)
    local ph = u * 7.2 - t * 5.4 + seed
    local amp = w * 0.1 * (0.18 + u * 0.82)
    local off = math.sin(ph) * amp
    local along = u * w * (0.95 + 0.04 * math.cos(ph))
    local droop = u * u * h * 0.07 + math.sin(ph * 0.6 + 1.3) * h * 0.035 * u
    return x + dx * along - dy * off, y + dy * along + dx * off, zt - v * h - droop, 0.8 + 0.2 * math.cos(ph)
end

local NX, NY = 9, 3
local pv = Vector()
local function clothQuads(x, y, zt, w, h, dx, dy, t, seed, u0, u1, v0, v1, ru, rv, rw, rh, r, g, b, side, flipU)
    -- side: how far in front of the cloth (the emblem sits a hair off it), sign picks the face
    local nx, ny = -dy * side, dx * side
    for i = 0, NX - 1 do
        local ua, ub = u0 + (u1 - u0) * i / NX, u0 + (u1 - u0) * (i + 1) / NX
        for j = 0, NY - 1 do
            local va, vb = v0 + (v1 - v0) * j / NY, v0 + (v1 - v0) * (j + 1) / NY
            local P = {{ua, va}, {ub, va}, {ub, vb}, {ua, vb}}
            if side < 0 then P = {{ub, va}, {ua, va}, {ua, vb}, {ub, vb}} end
            for k = 1, 4 do
                local uu, vv = P[k][1], P[k][2]
                local px, py, pz, sh = clothPoint(x, y, zt, w, h, uu, vv, dx, dy, t, seed)
                local tu = (uu - u0) / (u1 - u0)
                if flipU then tu = 1 - tu end
                local tv = (vv - v0) / (v1 - v0)
                pv:SetUnpacked(px + nx, py + ny, pz)
                mesh.Position(pv)
                mesh.TexCoord(0, ru + tu * rw, rv + tv * rh)
                mesh.Color(math.min(255, r * sh), math.min(255, g * sh), math.min(255, b * sh), 255)
                mesh.AdvanceVertex()
            end
        end
    end
end

-- draws one flag's cloth in the frame now pushed; frameYaw: how that frame is turned (the wind is the world's)
function A.DrawCloth(x, y, zt, w, h, ci, lum, frameYaw, seed)
    local fu, fv, fw, fh = region("flag")
    if not fu then return end
    local col = colOf(ci)
    local L = (lum or 1)
    local wy = math.rad(A.WindYaw() - (frameYaw or 0))
    local dx, dy = math.cos(wy), math.sin(wy)
    local t = CurTime()
    seed = seed or 0
    local eu, ev, ew, eh = region("em" .. (col.ci or 1))
    local s = h * 0.82
    local ec, eu0, eu1 = 0.4, 0.4 - s / 2 / w, 0.4 + s / 2 / w
    local ev0, ev1 = 0.5 - 0.41, 0.5 + 0.41
    local quads = NX * NY * 2 * (eu and 2 or 1)
    mesh.Begin(MATERIAL_QUADS, quads)
    for _, side in ipairs({1, -1}) do
        clothQuads(x, y, zt, w, h, dx, dy, t, seed, 0, 1, 0, 1, fu, fv, fw, fh, col[1] * L, col[2] * L, col[3] * L, side * 0.01, side < 0)
        if eu then
            clothQuads(x, y, zt, w, h, dx, dy, t, seed, eu0, eu1, ev0, ev1, eu, ev, ew, eh, 255 * L, 255 * L, 255 * L, side * 0.4, side < 0)
        end
    end
    mesh.End()
end

-- every flag a prop carries, placed for a building turned rot quarters
function A.FlagsOf(name, rot, w, h)
    local g = A.GeoOf(name)
    if not g or not g.flags then return nil end
    if (rot or 0) == 0 then return g.flags end
    g.flagRot = g.flagRot or {}
    local key = rot .. ":" .. (w or 0) .. ":" .. (h or 0)
    local out = g.flagRot[key]
    if out then return out end
    out = {}
    local ox, oy = A.Turn(0, 0, w, h, rot)
    local c, s = cos(rad(rot * 90)), sin(rad(rot * 90))
    for k, f in ipairs(g.flags) do
        out[k] = {f[1] * c - f[2] * s + ox, f[1] * s + f[2] * c + oy, f[3], f[4], f[5]}
    end
    g.flagRot[key] = out
    return out
end

function A.DrawFlags(name, ci, lum, rot, w, h, frameYaw, seed)
    local fl = A.FlagsOf(name, rot, w, h)
    if not fl then return end
    for k, f in ipairs(fl) do A.DrawCloth(f[1], f[2], f[3], f[4], f[5], ci, lum, frameYaw, (seed or 0) + k * 1.7) end
end

-- a spot of a plan (x, y in units, the plan w by h cells as drawn) after the building is turned rot quarters
function A.Turn(x, y, w, h, rot)
    w, h = w * SK.CELL, h * SK.CELL
    if rot == 1 then return h - y, x end
    if rot == 2 then return w - x, h - y end
    if rot == 3 then return y, w - x end
    return x, y
end

-- the prop for a building, turned within its footprint (rot = quarter turns, 0 to 3)
function A.BuildingProp(t, ci, rot, lum)
    local def = SK.Buildings[t] or SK.Buildings[string.match(t, "^%a+")]
    if (rot or 0) > 0 and def then
        local x, y = A.Turn(0, 0, def.w, def.h, rot)
        return A.Prop(t, ci, "r" .. rot, {rot * 90, x, y, 0}, lum)
    end
    return A.Prop(t, ci, nil, nil, lum)
end

-- many small models baked into a few big meshes (a chunk of forest, a field of wheat)
local Batch = {}
Batch.__index = Batch
function A.NewBatch() return setmetatable({list = {}, n = 0}, Batch) end
function Batch:Add(name, ci, x, y, z, yaw, mul, scale)
    local g = A.GeoOf(name)
    if not g then return end
    self.list, self.n = instance(g, colOf(ci), {x = x, y = y, z = z, yaw = yaw, mul = mul, scale = scale, ao = 0.34,
        list = self.list, n = self.n, keep = true})
end
-- loose primitives straight into the batch (a fence that follows the slope)
function Batch:Prims(list, ci, x, y, z, mul)
    local g = A.NewGeo(1)
    for _, d in ipairs(list) do g:prim(d) end
    self.list, self.n = instance(g, colOf(ci), {x = x, y = y, z = z, mul = mul, list = self.list, n = self.n, keep = true})
end
function Batch:Finish()
    flush(self.list, self.n)
    self.n = 0
    return self.list
end

---------------------------------------------------------------- rigs (units)

-- animation keys arrive as {[part] = {rx, ry, rz, dx, dy, dz}}; unpacked once into flat lists
A.rigs = {}
local rigOf
function rigOf(ut)
    local r = A.rigs[ut]
    if r then return r end
    local src = SK.Rigs[ut]
    if not src then return nil end
    if src.base then
        -- a look: the body and the movements of another unit, some parts swapped, shown or put away
        local b = rigOf(src.base)
        local parts = {}
        for i, p in ipairs(b.parts) do parts[i] = src.g and src.g[i] and {n = p.n, par = p.par, piv = p.piv, g = src.g[i]} or p end
        r = {parts = parts, np = b.np, anims = b.anims, torso = b.torso, geo = {}, col = {}, last = {}, mask = {}}
        for _, i in ipairs(src.show or {}) do r.mask[i] = 1 end
        for _, i in ipairs(src.hide or {}) do r.mask[i] = 2 end
        if not next(r.mask) then r.mask = nil end
        A.rigs[ut] = r
        return r
    end
    local np = #src.parts
    r = {parts = src.parts, np = np, anims = {}, geo = {}, col = {}, last = {}}
    for i, p in ipairs(src.parts) do if p.n == "torso" then r.torso = i end end
    for name, a in pairs(src.anims) do
        local an = {n = a.n, dur = a.dur, loop = a.loop, hit = a.hit, stride = a.stride, keys = {}}
        for i, k in ipairs(a.k) do
            local f = {}
            for j = 1, np * 6 do f[j] = 0 end
            for p, v in pairs(k.p) do for m = 1, 6 do f[(p - 1) * 6 + m] = v[m] end end
            local h = {}
            for _, p in ipairs(k.h or {}) do h[p] = true end
            an.keys[i] = {t = k.t, e = k.e or 0, f = f, h = h}
        end
        r.anims[name] = an
    end
    A.rigs[ut] = r
    return r
end
A.RigOf = rigOf

function A.Anim(ut, name)
    local r = rigOf(ut)
    return r and (r.anims[name] or r.anims.idle)
end

-- pose at t (0..1) written into buf; returns the parts hidden right now
function A.Pose(r, an, t, buf)
    local K = an.keys
    local n = #K
    if an.loop then t = t % 1 else t = min(1, max(0, t)) end
    local i = 1
    while i < n - 1 and t >= K[i + 1].t do i = i + 1 end
    local a, b = K[i], K[min(n, i + 1)]
    local f = b.t > a.t and min(1, max(0, (t - a.t) / (b.t - a.t))) or 0
    if b.e == 1 then f = f * f * (3 - 2 * f) elseif b.e == 2 then f = f * f elseif b.e == 3 then f = 1 - (1 - f) * (1 - f) end
    local fa, fb = a.f, b.f
    for j = 1, r.np * 6 do buf[j] = fa[j] + (fb[j] - fa[j]) * f end
    return a.h
end

-- world matrix of every part, 12 numbers each (3x3 then the position), from a pose
local MT = {}
local function solve(r, buf, hid)
    local parts, mask = r.parts, r.mask
    for i = 1, r.np do
        local p = parts[i]
        local o = (i - 1) * 6
        local m = MT[i]
        if not m then m = {} MT[i] = m end
        local rx, ry, rz = buf[o + 1], buf[o + 2], buf[o + 3]
        local a, b, c, d, e, f, g, h, k = 1, 0, 0, 0, 1, 0, 0, 0, 1
        if rx ~= 0 or ry ~= 0 or rz ~= 0 then
            local cx, sx, cy, sy, cz, sz = cos(rad(rx)), sin(rad(rx)), cos(rad(ry)), sin(rad(ry)), cos(rad(rz)), sin(rad(rz))
            a, b, c = cz * cy, cz * sy * sx - sz * cx, cz * sy * cx + sz * sx
            d, e, f = sz * cy, sz * sy * sx + cz * cx, sz * sy * cx - cz * sx
            g, h, k = -sy, cy * sx, cy * cx
        end
        local x, y, z = p.piv[1] + buf[o + 4], p.piv[2] + buf[o + 5], p.piv[3] + buf[o + 6]
        local q = p.par > 0 and MT[p.par]
        local off = hid[i]
        if mask and mask[i] then off = mask[i] == 2 end
        if q then
            m[1], m[2], m[3] = q[1] * a + q[2] * d + q[3] * g, q[1] * b + q[2] * e + q[3] * h, q[1] * c + q[2] * f + q[3] * k
            m[4], m[5], m[6] = q[4] * a + q[5] * d + q[6] * g, q[4] * b + q[5] * e + q[6] * h, q[4] * c + q[5] * f + q[6] * k
            m[7], m[8], m[9] = q[7] * a + q[8] * d + q[9] * g, q[7] * b + q[8] * e + q[9] * h, q[7] * c + q[8] * f + q[9] * k
            m[10], m[11], m[12] = q[10] + q[1] * x + q[2] * y + q[3] * z, q[11] + q[4] * x + q[5] * y + q[6] * z, q[12] + q[7] * x + q[8] * y + q[9] * z
            m.hid = q.hid or off
        else
            m[1], m[2], m[3], m[4], m[5], m[6], m[7], m[8], m[9], m[10], m[11], m[12] = a, b, c, d, e, f, g, h, k, x, y, z
            m.hid = off
        end
    end
    return MT
end

local function partGeo(r, q)
    local l = r.geo[q]
    if l then return l end
    l = {}
    for i, p in ipairs(r.parts) do
        if p.g and #p.g > 0 then
            local g = A.NewGeo(q)
            g.part = true
            for _, d in ipairs(p.g) do g:prim(d) end
            l[i] = g
        end
    end
    r.geo[q] = l
    return l
end

-- close to the camera: every part drawn with its own matrix, so movement is continuous and
-- one animation can melt into the next
local M = Matrix()
local setM
if M.SetUnpacked then
    setM = function(...) M:SetUnpacked(...) end
else
    setM = function(...)
        local v = {...}
        for k = 0, 15 do M:SetField(floor(k / 4) + 1, k % 4 + 1, v[k + 1]) end
    end
end

function A.DrawRig(ut, buf, hid, ci, px, py, pz, yaw, scale)
    local r = rigOf(ut)
    if not r then return end
    local meshes = r.col[ci]
    if not meshes then
        meshes = {}
        for i, g in pairs(partGeo(r, 1)) do meshes[i] = instance(g, colOf(ci), {mul = 1.02}) end
        r.col[ci] = meshes
    end
    local mt = solve(r, buf, hid)
    local e = scale or 1
    local c, s = cos(rad(yaw)) * e, sin(rad(yaw)) * e
    for i = 1, r.np do
        local l, m = meshes[i], mt[i]
        if l and not m.hid then
            setM(c * m[1] - s * m[4], c * m[2] - s * m[5], c * m[3] - s * m[6], c * m[10] - s * m[11] + px,
                s * m[1] + c * m[4], s * m[2] + c * m[5], s * m[3] + c * m[6], s * m[10] + c * m[11] + py,
                m[7] * e, m[8] * e, m[9] * e, m[12] * e + pz, 0, 0, 0, 1)
            cam.PushModelMatrix(M)
            for k = 1, #l do l[k]:Draw() end
            cam.PopModelMatrix()
        end
    end
end

-- far away: the whole body baked into one light mesh per animation frame, shared by every unit of
-- the kind; the part in the realm's colour is a second, small mesh
-- (the limit is what keeps this from filling the memory: ten kinds of people, eight movements, thirty frames
-- and sixteen colours would come to gigabytes)
A.frameShelf = A.frameShelf or A.NewShelf(A.LIMIT.frames)
A.frameBudget = 0
local buf0 = {}
function A.RigFrame(ut, anim, frame, ci, lv)
    local r = rigOf(ut)
    if not r then return {} end
    local an = r.anims[anim] and anim or "idle"
    local a = r.anims[an]
    -- from afar every second frame will do, and on the small game every third
    lv = A.small and 3 or lv or 2
    local skip = a.n >= 10 and (A.small and 3 or lv) or 1
    frame = floor(frame / skip) * skip
    local shelf = A.frameShelf
    local key = ut .. an .. frame .. (lv == 3 and "f" or "")
    local plain, tint = shelf:Get(key), shelf:Get(key .. "|" .. ci)
    if not plain or not tint then
        local old = r.last[ci]
        if A.frameBudget <= 0 and old then
            local p, t = shelf:Get(old), shelf:Get(old .. "|" .. ci)
            if p and t then return p, t end
        end
        A.frameBudget = A.frameBudget - 1
        local t0 = SysTime()
        local hid = A.Pose(r, a, a.loop and frame / a.n or (a.n > 1 and frame / (a.n - 1) or 0), buf0)
        local mt = solve(r, buf0, hid)
        -- gather the posed body into one geometry, then split it in two meshes
        local out = A.NewGeo(1)
        for i, g in pairs(partGeo(r, lv == 3 and 0.3 or 0.45)) do
            local m = mt[i]
            if not m.hid then
                for k = 1, g.n do
                    local n = out.n + 1
                    out.n = n
                    local x, y, z, nx, ny, nz = g.X[k], g.Y[k], g.Z[k], g.NX[k], g.NY[k], g.NZ[k]
                    out.X[n], out.Y[n], out.Z[n] = m[1] * x + m[2] * y + m[3] * z + m[10], m[4] * x + m[5] * y + m[6] * z + m[11], m[7] * x + m[8] * y + m[9] * z + m[12]
                    out.NX[n], out.NY[n], out.NZ[n] = m[1] * nx + m[2] * ny + m[3] * nz, m[4] * nx + m[5] * ny + m[6] * nz, m[7] * nx + m[8] * ny + m[9] * nz
                    out.U[n], out.V[n], out.K[n], out.T[n], out.E[n] = g.U[k], g.V[k], g.K[k], g.T[k], g.E[k]
                end
            end
        end
        plain = plain or shelf:Put(key, instance(out, colOf(ci), {which = false, ao = 0.2}))
        tint = tint or shelf:Put(key .. "|" .. ci, instance(out, colOf(ci), {which = true, ao = 0.2}))
        -- a slow machine takes one new pose at a time
        if SysTime() - t0 > 0.004 then A.frameBudget = 0 end
    end
    r.last[ci] = key
    return plain, tint
end

function A.ClearCaches()
    A.propShelf:Clear()
    A.frameShelf:Clear()
    for _, r in pairs(A.rigs) do for _, meshes in pairs(r.col) do for _, l in pairs(meshes) do A.Free(l) end end end
    A.geoCache, A.rigs = {}, {}
end
