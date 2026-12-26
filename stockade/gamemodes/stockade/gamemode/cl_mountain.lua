-- Stockade: mountains and boulders. The heights come from the field (G.mt); here they become crags:
-- broken faces in rock, turf creeping up from the foot, snow on the highest tops.
SK = SK or {}
SK.Mountains = SK.Mountains or {}
local MT = SK.Mountains
local A = SK.A
local floor, min, max, abs, sqrt = math.floor, math.min, math.max, math.abs, math.sqrt
local CHUNK = 24

function MT.Materials()
    if MT.rock then return end
    local function img(name, path, alpha)
        local pic = Material(path, "noclamp smooth mips")
        local t = {["$basetexture"] = "color/white", ["$vertexcolor"] = 1, ["$nocull"] = 1}
        if alpha then t["$vertexalpha"], t["$translucent"] = 1, 1 end
        local m = CreateMaterial(name, "UnlitGeneric", t)
        if pic and not pic:IsError() then m:SetTexture("$basetexture", pic:GetTexture("$basetexture")) end
        return m
    end
    MT.rock = img("sk_rock_1", "stockade/rock.jpg")
    MT.turf = img("sk_turf_1", "stockade/turf.jpg", true)
end

local Field = {}
Field.__index = Field

-- G: the grid the mountains stand on (G.mt); lum(x, y, z) -> how lit a spot is
function MT.New(G, lum)
    local f = setmetatable({G = G, chunks = {}, queue = {}, lum = lum}, Field)
    local want = {}
    for i in pairs(G.mt or {}) do
        local x, y = G:XY(i)
        want[floor(x / CHUNK) + floor(y / CHUNK) * 1000] = true
    end
    for k in pairs(want) do f.queue[#f.queue + 1] = k end
    return f
end

function Field:Free()
    for _, ch in pairs(self.chunks) do
        for _, l in ipairs({ch.rock, ch.turf, ch.snow, ch.props}) do A.Free(l) end
    end
    self.chunks, self.queue = {}, {}
end

-- a cell changed (the map maker's brush): it and whatever shares a corner with it
function Field:Touch(x, y)
    self.dirty = self.dirty or {}
    for dy = -1, 1 do
        for dx = -1, 1 do
            self.dirty[floor((x + dx) / CHUNK) + floor((y + dy) / CHUNK) * 1000] = true
        end
    end
end

local function cellRock(G, x, y)
    local i = G:Idx(x, y)
    local v = i and G.mt[i] or 0
    return v > SK.ROCK_MAX and v or 0
end

-- the point of a cell corner: on the ground along the edge of a mountain, up on the rock inside it
function Field:Corner(x, y)
    local G = self.G
    local a, b, c, d = cellRock(G, x - 1, y - 1), cellRock(G, x, y - 1), cellRock(G, x - 1, y), cellRock(G, x, y)
    -- the rim of the field is no foot of the mountain: the rock runs on past it
    if x == 0 then a, c = b, d elseif x == G.W then b, d = a, c end
    if y == 0 then a, b = c, d elseif y == G.H then c, d = a, b end
    local low = min(a, b, c, d)
    local gz = G:Height(math.Clamp(x, 0, G.W - 0.01), math.Clamp(y, 0, G.H - 0.01))
    local h1, h2, h3 = A.Hash(x, y, 5), A.Hash(x, y, 6), A.Hash(x, y, 7)
    local inner = low > 0
    local j = inner and 26 or 15
    local px, py = G.ox + x * SK.CELL + (h1 - 0.5) * j, G.oy + y * SK.CELL + (h2 - 0.5) * j
    if not inner then
        -- the foot does not follow the squares of the grid: its corners are worn round, the straights wander
        local sx = (a > 0 and -1 or 0) + (b > 0 and 1 or 0) + (c > 0 and -1 or 0) + (d > 0 and 1 or 0)
        local sy = (a > 0 and -1 or 0) + (b > 0 and -1 or 0) + (c > 0 and 1 or 0) + (d > 0 and 1 or 0)
        local n = (a > 0 and 1 or 0) + (b > 0 and 1 or 0) + (c > 0 and 1 or 0) + (d > 0 and 1 or 0)
        local pull = n == 1 and 0.3 or n == 2 and (h3 - 0.35) * 0.26 or n == 3 and -0.16 or 0
        px, py = px + sx * pull * SK.CELL, py + sy * pull * SK.CELL
        return px, py, gz - 9, 0
    end
    local h = (a + b + c + d) / 4 * SK.MT_STEP * (0.9 + h3 * 0.2)
    return px, py, gz + h, h
end

function Field:Centre(x, y, v)
    local G = self.G
    local gz = G:Height(x + 0.5, y + 0.5)
    local h = v * SK.MT_STEP * (0.9 + A.Hash(x, y, 8) * 0.26)
    return G.ox + (x + 0.5) * SK.CELL + (A.Hash(x, y, 9) - 0.5) * 24, G.oy + (y + 0.5) * SK.CELL + (A.Hash(x, y, 10) - 0.5) * 24, gz + h, h
end

local TILE = 210

function Field:Build(key)
    local G = self.G
    local kx, ky = key % 1000, floor(key / 1000)
    local old = self.chunks[key]
    if old then
        for _, l in ipairs({old.rock, old.turf, old.snow, old.props}) do A.Free(l) end
        self.chunks[key] = nil
    end
    local corner, normal = {}, {}
    local function C(x, y)
        local k = y * 2000 + x
        local c = corner[k]
        if not c then c = {self:Corner(x, y)} corner[k] = c end
        return c
    end
    -- soft normal of the whole slope, mixed with each face's own: crags that still read as one mountain
    local function N(x, y)
        local k = y * 2000 + x
        local n = normal[k]
        if not n then
            local dx, dy = C(x + 1, y)[3] - C(x - 1, y)[3], C(x, y + 1)[3] - C(x, y - 1)[3]
            local l = sqrt(dx * dx + dy * dy + (SK.CELL * 2) ^ 2)
            n = {-dx / l, -dy / l, SK.CELL * 2 / l}
            normal[k] = n
        end
        return n
    end
    local rock, turf, snow = {}, {}, {}
    local props
    local lo, hi = math.huge, -math.huge
    local lums = {}
    local function lumAt(x, y, z)
        if not self.lum then return 1 end
        local k = floor(x / 4) + floor(y / 4) * 1000
        if not lums[k] then lums[k] = self.lum(G.ox + (x + 0.5) * SK.CELL, G.oy + (y + 0.5) * SK.CELL, z + 40) end
        return lums[k]
    end
    for y = ky * CHUNK, min(G.H, (ky + 1) * CHUNK) - 1 do
        for x = kx * CHUNK, min(G.W, (kx + 1) * CHUNK) - 1 do
            local i = y * G.W + x + 1
            local v = G.mt[i] or 0
            if v > SK.ROCK_MAX then
                local mx, my, mz, mh = self:Centre(x, y, v)
                local M = {mx, my, mz, mh}
                local lum = lumAt(x, y, mz)
                local cs = {C(x, y), C(x + 1, y), C(x + 1, y + 1), C(x, y + 1)}
                local ns = {N(x, y), N(x + 1, y), N(x + 1, y + 1), N(x, y + 1)}
                lo, hi = min(lo, mz, cs[1][3]), max(hi, mz)
                for k = 1, 4 do
                    local q = k % 4 + 1
                    local a, b = cs[k], cs[q]
                    local ux, uy, uz = b[1] - a[1], b[2] - a[2], b[3] - a[3]
                    local wx, wy, wz = M[1] - a[1], M[2] - a[2], M[3] - a[3]
                    local nx, ny, nz = uy * wz - uz * wy, uz * wx - ux * wz, ux * wy - uy * wx
                    local l = sqrt(nx * nx + ny * ny + nz * nz)
                    if l > 0.01 then
                        nx, ny, nz = nx / l, ny / l, nz / l
                        if nz < 0 then nx, ny, nz = -nx, -ny, -nz end
                        -- the picture is laid from the side each face looks to, so it never stretches down a cliff
                        local ax, ay, az = abs(nx), abs(ny), nz * 1.15
                        local tri = {a, b, M}
                        local sn = {ns[k], ns[q], nil}
                        for t = 1, 3 do
                            local p = tri[t]
                            local u, w
                            if az >= ax and az >= ay then u, w = p[1], p[2] elseif ax >= ay then u, w = p[2], -p[3] else u, w = p[1], -p[3] end
                            local s = sn[t]
                            local lx, ly, lz = nx, ny, nz
                            if s then lx, ly, lz = nx * 0.45 + s[1] * 0.55, ny * 0.45 + s[2] * 0.55, nz * 0.45 + s[3] * 0.55 end
                            -- darker in the folds at the foot, a little paler toward the tops
                            local shade = A.Light(lx, ly, lz) * (0.74 + 0.26 * min(1, p[4] / 70)) * (1 + min(0.14, p[4] / 2600)) * lum
                            local tint = 0.95 + A.Hash(floor(p[1] / 130), floor(p[2] / 130), 4) * 0.1
                            local r, g, bl = min(255, 255 * shade * tint), min(255, 252 * shade * tint), min(255, 247 * shade)
                            local pos = Vector(p[1], p[2], p[3])
                            rock[#rock + 1] = {pos = pos, u = u / TILE, v = w / TILE, color = Color(r, g, bl)}
                            local flat = math.Clamp((lz - 0.42) / 0.3, 0, 1)
                            local ga = flat * math.Clamp(1.45 - p[4] / 85, 0, 1)
                            if p[4] <= 0 then ga = max(ga, 0.8) end
                            turf[#turf + 1] = {pos = Vector(p[1], p[2], p[3] + 0.8), u = p[1] / 170, v = p[2] / 170,
                                color = Color(r, g, bl, 245 * ga), a = ga}
                            local sa = math.Clamp((p[4] - 235) / 60, 0, 1) * math.Clamp((lz - 0.28) / 0.25, 0, 1)
                            local sw = min(1, shade * 1.1)
                            snow[#snow + 1] = {pos = Vector(p[1], p[2], p[3] + 1.2), color = Color(238 * sw, 243 * sw, 250 * sw, 245 * sa), a = sa}
                        end
                        -- drop what would be invisible
                        for _, set in ipairs({turf, snow}) do
                            local z = #set
                            if set[z].a + set[z - 1].a + set[z - 2].a < 0.03 then set[z], set[z - 1], set[z - 2] = nil, nil, nil end
                        end
                    end
                end
            elseif v > 0 then
                props = props or A.NewBatch()
                local h = i * 2654435761 % 4294967296
                local wx, wy = G.ox + (x + 0.5) * SK.CELL, G.oy + (y + 0.5) * SK.CELL
                local z = SK.World.GroundZ(wx, wy, G.hz[i])
                props:Add("boulder" .. h % 3, 1, wx, wy, z - 3, (h / 977) % 360, lumAt(x, y, z), 0.62 + v * 0.15)
                lo, hi = min(lo, z), max(hi, z + 70)
            end
        end
    end
    if #rock == 0 and not props then return end
    local function bake(v)
        if #v == 0 then return {} end
        return {(A.Bake(v))}
    end
    self.chunks[key] = {rock = bake(rock), turf = bake(turf), snow = bake(snow), props = props and props:Finish() or {},
        at = Vector(G.ox + (kx + 0.5) * CHUNK * SK.CELL, G.oy + (ky + 0.5) * CHUNK * SK.CELL, (lo + hi) / 2)}
end

function Field:Step(budget)
    local t0 = SysTime()
    if self.dirty then
        for k in pairs(self.dirty) do
            self.dirty[k] = nil
            self:Build(k)
            if SysTime() - t0 > budget then return true end
        end
        self.dirty = nil
    end
    while #self.queue > 0 do
        self:Build(table.remove(self.queue))
        if SysTime() - t0 > budget then return true end
    end
    return false
end

-- call inside the opaque pass
function Field:Draw(eye, fwd)
    MT.Materials()
    A.Materials()
    local near = {}
    for _, ch in pairs(self.chunks) do
        local d = ch.at - eye
        local along = d:Dot(fwd)
        if along > -1400 and d:LengthSqr() < 15000 * 15000 and SK.World.InView(ch.at.x, ch.at.y, ch.at.z, 1500) then near[#near + 1] = ch end
    end
    if #near == 0 then return end
    render.SetMaterial(MT.rock)
    for _, ch in ipairs(near) do for k = 1, #ch.rock do ch.rock[k]:Draw() end end
    render.SetMaterial(A.mat)
    for _, ch in ipairs(near) do A.DrawMeshes(ch.props) end
    render.OverrideDepthEnable(true, false)
    render.SetMaterial(MT.turf)
    for _, ch in ipairs(near) do for k = 1, #ch.turf do ch.turf[k]:Draw() end end
    render.SetMaterial(A.flat)
    for _, ch in ipairs(near) do for k = 1, #ch.snow do ch.snow[k]:Draw() end end
    render.OverrideDepthEnable(false)
end
