-- Stockade: the field grid and path finding. Pure Lua, no GMod calls (the simulator runs it too).
SK = SK or {}

SK.CELL = 48            -- world units per cell
SK.TER_FREE, SK.TER_BLOCK, SK.TER_NOBUILD = 0, 1, 2

local floor, abs, sqrt, min, max = math.floor, math.abs, math.sqrt, math.min, math.max

local Grid = {}
Grid.__index = Grid
SK.GridMeta = Grid

-- hz: heights (world z) per cell, ter: terrain flags per cell. Both may be nil (flat, free).
-- terrain: 0 open ground, 1 blocked (walls, cliffs, props), 2 walkable but no base (low ceiling), 3 water
SK.TER_WATER = 3
SK.TER_STEEP = 4 -- steep slope or ledge: climbed slowly on foot, never by horses or engines, never built on
SK.MAX_FIELD = 360 -- largest field side the server will build, in cells
function SK.Solid(t) return t == 1 or t == 3 end

function SK.NewGrid(W, H, ox, oy, oz, hz, ter)
    local G = setmetatable({W = W, H = H, N = W * H, ox = ox or 0, oy = oy or 0, oz = oz or 0}, Grid)
    G.hz, G.ter, G.occ, G.blk = {}, {}, {}, {}
    -- lay: bridge or road pieces by cell (under whatever stands there); under: what a finished bridge covers
    G.lay, G.under, G.road = {}, {}, {}
    for i = 1, G.N do
        G.hz[i] = hz and hz[i] or G.oz
        G.ter[i] = ter and ter[i] or 0
        G.occ[i] = 0
        G.blk[i] = 0
    end
    -- path finding scratch
    G.gs, G.par, G.stamp, G.closed = {}, {}, {}, {}
    G.gen = 0
    return G
end

function Grid:Idx(x, y)
    if x < 0 or y < 0 or x >= self.W or y >= self.H then return nil end
    return y * self.W + x + 1
end

function Grid:XY(i)
    i = i - 1
    return i % self.W, floor(i / self.W)
end

function Grid:Inside(x, y) return x >= 0 and y >= 0 and x < self.W and y < self.H end

-- ground height at a float cell position (bilinear on cell centres)
function Grid:Height(x, y)
    local W, H, hz = self.W, self.H, self.hz
    local fx, fy = x - 0.5, y - 0.5
    local x0, y0 = floor(fx), floor(fy)
    local tx, ty = fx - x0, fy - y0
    local function h(cx, cy)
        if cx < 0 then cx = 0 elseif cx >= W then cx = W - 1 end
        if cy < 0 then cy = 0 elseif cy >= H then cy = H - 1 end
        return hz[cy * W + cx + 1]
    end
    -- a wall, a roof or a pit next door must not lift or sink whoever stands here
    local own = h(floor(x), floor(y))
    local raw, under = h, self.under
    local mine = self:Idx(floor(x), floor(y))
    local deck, wet = mine and under[mine] ~= nil, mine and self.ter[mine] == 3
    h = function(cx, cy)
        local v = raw(cx, cy)
        if v - own > 70 or own - v > 70 then return own end
        -- planks end where they end: they neither sag towards the water nor pull it up
        if deck or wet then
            local j = self:Idx(cx, cy)
            if j and ((deck and self.ter[j] == 3) or (wet and under[j])) then return own end
        end
        return v
    end
    local a, b = h(x0, y0), h(x0 + 1, y0)
    local c, d = h(x0, y0 + 1), h(x0 + 1, y0 + 1)
    return (a + (b - a) * tx) + ((c + (d - c) * tx) - (a + (b - a) * tx)) * ty
end

-- the same, counting the rock of the field's mountains
function Grid:Top(x, y)
    local z = self:Height(x, y)
    local i = self.mt and self:Idx(floor(x), floor(y))
    local v = i and self.mt[i]
    return v and z + v * 8 * 0.9 or z
end

-- can a footprint go here? (terrain only + occupancy; ignore = function(id) -> true to ignore an occupant)
function Grid:AreaFree(x, y, w, h, ignore, flatTol, tall, steep, deck)
    local lo, hi = math.huge, -math.huge
    for yy = y, y + h - 1 do
        for xx = x, x + w - 1 do
            local i = self:Idx(xx, yy)
            if not i then return false, "edge" end
            if self.ter[i] ~= 0 and not (steep and self.ter[i] == 4) and not (deck and self.under[i]) then return false, "terrain" end
            -- indoors: under a ceiling the building has to fit
            if tall and self.head and self.head[i] and self.head[i] < tall then return false, "ceiling" end
            local o = self.occ[i]
            if o ~= 0 and not (ignore and ignore(o, i)) then return false, "occupied" end
            local z = self.hz[i]
            if z < lo then lo = z end
            if z > hi then hi = z end
        end
    end
    if hi - lo > (flatTol or 30) then return false, "slope" end
    return true
end

-- how many water cells touch the outside of a footprint (ports need a shore)
function Grid:ShoreCount(x, y, w, h)
    local n = 0
    for yy = y - 1, y + h do
        for xx = x - 1, x + w do
            if xx < x or yy < y or xx >= x + w or yy >= y + h then
                local i = self:Idx(xx, yy)
                if i and self.ter[i] == 3 then n = n + 1 end
            end
        end
    end
    return n
end

-- Which way the water lies from a harbour: the turn of its model (the front looks along +y), and, when
-- the water there is open enough, the cells its pier stands in (two wide, three out).
local SIDES = {{0, 1, 0}, {-1, 0, 90}, {0, -1, 180}, {1, 0, 270}}
function Grid:Seaward(bx, by, w, h)
    local yaw, most, pier = 0, -1, nil
    for _, d in ipairs(SIDES) do
        local n, mid = 0, {}
        local across = d[1] ~= 0 and h or w
        local c = floor((across - 1) / 2)
        for far = 1, 3 do
            for k = 0, across - 1 do
                local x = d[1] ~= 0 and (d[1] > 0 and bx + w - 1 + far or bx - far) or bx + k
                local y = d[2] ~= 0 and (d[2] > 0 and by + h - 1 + far or by - far) or by + k
                local i = self:Idx(x, y)
                if i and self.ter[i] == 3 then
                    n = n + (4 - far)
                    if k == c or k == c + 1 then mid[#mid + 1] = i end
                end
            end
        end
        if n > most then yaw, most, pier = d[3], n, #mid >= 5 and mid or nil end
    end
    return yaw, pier
end

function Grid:Fill(x, y, w, h, id, blocks)
    for yy = y, y + h - 1 do
        for xx = x, x + w - 1 do
            local i = self:Idx(xx, yy)
            if i then
                self.occ[i] = id
                if blocks then self.blk[i] = id end
            end
        end
    end
end

function Grid:Clear(x, y, w, h, id)
    for yy = y, y + h - 1 do
        for xx = x, x + w - 1 do
            local i = self:Idx(xx, yy)
            if i then
                if self.occ[i] == id then self.occ[i] = 0 end
                if self.blk[i] == id then self.blk[i] = 0 end
            end
        end
    end
end

---------------------------------------------------------------- binary heap on cell indices

local heapI, heapF, heapN = {}, {}, 0

local function hpush(i, f)
    heapN = heapN + 1
    local n = heapN
    heapI[n], heapF[n] = i, f
    while n > 1 do
        local p = floor(n / 2)
        if heapF[p] <= f then break end
        heapI[n], heapF[n] = heapI[p], heapF[p]
        heapI[p], heapF[p] = i, f
        n = p
    end
end

local function hpop()
    local top = heapI[1]
    local li, lf = heapI[heapN], heapF[heapN]
    heapN = heapN - 1
    local n = 1
    while true do
        local c = n * 2
        if c > heapN then break end
        if c + 1 <= heapN and heapF[c + 1] < heapF[c] then c = c + 1 end
        if heapF[c] >= lf then break end
        heapI[n], heapF[n] = heapI[c], heapF[c]
        n = c
    end
    if heapN >= 1 then heapI[n], heapF[n] = li, lf end
    return top
end

local DIRS = {{1, 0, 1}, {-1, 0, 1}, {0, 1, 1}, {0, -1, 1}, {1, 1, 1.4142}, {1, -1, 1.4142}, {-1, 1, 1.4142}, {-1, -1, 1.4142}}

-- cost(i) -> nil (blocked) or a step cost multiplier (1 = normal).
-- goalFn(x, y) -> true when reached. hx, hy: heuristic target.
-- Returns a list of cell indices from start (exclusive) to goal, plus "partial" flag.
-- a cell of road laid (whose it is) or taken up (nil). Kept in blocks of eight as well, to know at a glance where roads are
function Grid:SetRoad(i, f)
    if (self.road[i] ~= nil) ~= (f ~= nil) then
        local x, y = self:XY(i)
        local k = floor(y / 8) * 1000 + floor(x / 8)
        self.roadB = self.roadB or {}
        local n = (self.roadB[k] or 0) + (f and 1 or -1)
        self.roadB[k] = n > 0 and n or nil
    end
    self.road[i] = f
end

-- is there a road worth looking for anywhere along the way?
function Grid:RoadNear(x0, y0, x1, y1)
    local B = self.roadB
    if not B or not next(B) then return false end
    local n = max(1, floor(max(abs(x1 - x0), abs(y1 - y0)) / 8))
    for s = 0, n do
        local bx, by = floor((x0 + (x1 - x0) * s / n) / 8), floor((y0 + (y1 - y0) * s / n) / 8)
        for dy = -1, 1 do
            for dx = -1, 1 do if B[(by + dy) * 1000 + bx + dx] then return true end end
        end
    end
    return false
end

function Grid:FindPath(sx, sy, cost, goalFn, hx, hy, limit)
    local W, H = self.W, self.H
    local start = self:Idx(sx, sy)
    if not start then return nil end
    self.gen = self.gen + 1
    local gen = self.gen
    local gs, par, stamp, closed = self.gs, self.par, self.stamp, self.closed
    heapN = 0
    gs[start], par[start], stamp[start], closed[start] = 0, 0, gen, 0
    -- On a long march it leans toward the goal: a hair off the very shortest way, for a fraction of the search.
    local lean = 1 + 0.35 * min(1, max(0, max(abs(sx - hx), abs(sy - hy)) - 12) / 30)
    -- with a road about, a step may cost less than a step: look wider, or the road beside the way is never found
    if max(abs(sx - hx), abs(sy - hy)) > 10 and self:RoadNear(sx, sy, hx, hy) then lean = SK.ROAD_COST + 0.05 end
    local function hcost(x, y)
        local dx, dy = abs(x - hx), abs(y - hy)
        return ((dx + dy) + (1.4142 - 2) * min(dx, dy)) * lean
    end
    hpush(start, hcost(sx, sy))
    local best, bestH = start, hcost(sx, sy)
    local found = nil
    local expanded = 0
    limit = limit or 9000
    while heapN > 0 do
        local cur = hpop()
        if closed[cur] ~= gen then
            closed[cur] = gen
            local cx, cy = (cur - 1) % W, floor((cur - 1) / W)
            if goalFn(cx, cy) then found = cur break end
            local h = hcost(cx, cy)
            if h < bestH then best, bestH = cur, h end
            expanded = expanded + 1
            if expanded > limit then break end
            local g0 = gs[cur]
            for d = 1, 8 do
                local dir = DIRS[d]
                local nx, ny = cx + dir[1], cy + dir[2]
                if nx >= 0 and ny >= 0 and nx < W and ny < H then
                    local ni = ny * W + nx + 1
                    if closed[ni] ~= gen then
                        local c = cost(ni)
                        local ok = c ~= nil
                        if ok and d > 4 then
                            -- no corner cutting: both side cells must be open
                            local a = cost(cy * W + nx + 1)
                            local b = cost(ny * W + cx + 1)
                            if a == nil or b == nil or a > 1 or b > 1 then ok = false end
                        end
                        if ok then
                            local ng = g0 + dir[3] * c
                            if stamp[ni] ~= gen or ng < gs[ni] then
                                stamp[ni], gs[ni], par[ni] = gen, ng, cur
                                hpush(ni, ng + hcost(nx, ny))
                            end
                        end
                    end
                end
            end
        end
    end
    self.looked = (self.looked or 0) + expanded      -- how much ground was searched, for whoever keeps the budget
    local tail = found or best
    local partial = found == nil
    local out = {}
    local i = tail
    while i ~= start and i ~= 0 and i do
        out[#out + 1] = i
        i = par[i]
        if stamp[i] ~= gen then break end
    end
    -- reverse
    local n = #out
    for k = 1, floor(n / 2) do out[k], out[n - k + 1] = out[n - k + 1], out[k] end
    return out, partial
end

-- true if every cell crossed by the segment is open, even ground (cost 1, or less on a road). rad: half the width
-- of whoever walks it, so the whole body stays clear of walls, not only its middle. paved: how many cells of road
-- the straight line must still tread, so nobody is led off a road for the sake of a shorter line.
function Grid:LineClear(x0, y0, x1, y1, cost, rad, paved)
    local dx, dy = x1 - x0, y1 - y0
    local len = sqrt(dx * dx + dy * dy)
    if len < 0.001 then return true end
    local steps = math.ceil(len * 3)
    local W = self.W
    local last, on, was = -1, 0, -1
    for s = 0, steps do
        local t = s / steps
        local px, py = x0 + dx * t, y0 + dy * t
        -- check the cell and the cells under a small radius (unit width)
        for k = 1, 3 do
            local ox = (k == 2) and (rad or 0.22) or ((k == 3) and -(rad or 0.22) or 0)
            local qx, qy = floor(px + ox * (dy / len)), floor(py - ox * (dx / len))
            if qx < 0 or qy < 0 or qx >= W or qy >= self.H then return false end
            local i = qy * W + qx + 1
            if i ~= last then
                local c = cost(i)
                if c == nil or c > 1 then return false end
                if k == 1 and paved and c < 1 and i ~= was then on, was = on + 1, i end
            end
        end
    end
    return not paved or on >= paved
end

-- Turn a cell path into waypoints (cell centres), skipping corners we can see past.
function Grid:Smooth(sx, sy, cells, cost, rad)
    local pts = {}
    for k = 1, #cells do
        local x, y = self:XY(cells[k])
        pts[k] = {x + 0.5, y + 0.5, cells[k]}
    end
    -- how many cells of road there are up to each step (nil: no roads on this way)
    local sum
    if next(self.road) then
        local n = 0
        sum = {[0] = 0}
        for j = 1, #cells do if self.road[cells[j]] then n = n + 1 end sum[j] = n end
        if n < 3 then sum = nil end
    end
    local out = {}
    local cx, cy = sx, sy
    local k = 1
    while k <= #pts do
        local far = k
        local lim = min(#pts, k + 14)
        for j = lim, k + 1, -1 do
            local paved = sum and sum[j] - sum[k - 1] - 1
            if (cost(pts[j][3]) or 9) <= 1 and self:LineClear(cx, cy, pts[j][1], pts[j][2], cost, rad, paved and paved > 1 and paved * 0.8 or nil) then far = j break end
        end
        out[#out + 1] = pts[far]
        cx, cy = pts[far][1], pts[far][2]
        k = far + 1
    end
    return out
end

-- nearest free cell (for spawning / formation slots) by spiral search
function Grid:NearestOpen(x, y, cost, maxR, taken)
    x, y = floor(x), floor(y)
    for r = 0, maxR or 12 do
        local bestI, bestD
        for dy = -r, r do
            for dx = -r, r do
                if max(abs(dx), abs(dy)) == r then
                    local i = self:Idx(x + dx, y + dy)
                    if i and (cost(i) or 9) <= 1 and not (taken and taken[i]) then
                        local d = dx * dx + dy * dy
                        if not bestD or d < bestD then bestI, bestD = i, d end
                    end
                end
            end
        end
        if bestI then return bestI end
    end
    return nil
end

-- Which sea and which stretch of land every cell belongs to, and the beaches: pairs of a land cell and a water cell
-- close enough for people to go from one to the other. The ground does not change during a match, so once is enough.
SK.SHORE_GAP = 3
function Grid:Waters()
    if self.sea then return self.sea, self.country, self.shores end
    local W, H, N, ter = self.W, self.H, self.N, self.ter
    local sea, country = {}, {}
    local function flood(out, wet)
        local n = 0
        for i0 = 1, N do
            local t = ter[i0]
            if not out[i0] and ((wet and t == 3) or (not wet and t ~= 3 and t ~= 1)) then
                n = n + 1
                out[i0] = n
                local q, qh = {i0}, 1
                while qh <= #q do
                    local i = q[qh]
                    qh = qh + 1
                    local x = (i - 1) % W
                    for k = 1, 4 do
                        local j = (k == 1 and x > 0 and i - 1) or (k == 2 and x < W - 1 and i + 1) or (k == 3 and i - W) or (k == 4 and i + W) or 0
                        if j >= 1 and j <= N and not out[j] then
                            local tj = ter[j]
                            if (wet and tj == 3) or (not wet and tj ~= 3 and tj ~= 1) then
                                out[j] = n
                                q[#q + 1] = j
                            end
                        end
                    end
                end
            end
        end
    end
    flood(sea, true)
    flood(country, false)
    -- from the edge of the water outwards: every land cell within reach keeps the nearest water of each sea
    local shores, at, R = {}, {}, SK.SHORE_GAP
    for i = 1, N do
        local s = sea[i]
        if s and (sea[i - 1] ~= s or sea[i + 1] ~= s or sea[i - W] ~= s or sea[i + W] ~= s) then
            local x, y = (i - 1) % W, floor((i - 1) / W)
            for dy = max(-R, -y), min(R, H - 1 - y) do
                for dx = max(-R, -x), min(R, W - 1 - x) do
                    local d = dx * dx + dy * dy
                    local j = i + dy * W + dx
                    if d <= R * R and ter[j] == 0 then
                        local l = at[j]
                        if not l then l = {} at[j] = l end
                        local p = l[s]
                        if not p then
                            p = {x + dx, y + dy, x, y, s, country[j], sqrt(d)}
                            l[s] = p
                            shores[#shores + 1] = p
                        elseif sqrt(d) < p[7] then p[3], p[4], p[7] = x, y, sqrt(d) end
                    end
                end
            end
        end
    end
    self.sea, self.country, self.shores = sea, country, shores
    return sea, country, shores
end

-- distance from a point to a rectangle of cells (0 when inside)
function SK.RectDist(px, py, x, y, w, h)
    local dx = max(x - px, 0, px - (x + w))
    local dy = max(y - py, 0, py - (y + h))
    return sqrt(dx * dx + dy * dy)
end

-- circle offsets for sight stamps, cached per radius
local circles = {}
function SK.Circle(r)
    r = floor(r + 0.5)
    local c = circles[r]
    if c then return c end
    c = {}
    for dy = -r, r do
        for dx = -r, r do
            if dx * dx + dy * dy <= r * r + r then c[#c + 1] = {dx, dy} end
        end
    end
    circles[r] = c
    return c
end

---------------------------------------------------------------- line of sight
-- The map decides what can be seen: tall map geometry (G.tall) and the ground itself (hills, roofs,
-- cliffs) block sight and arrows. Heights are world units; eyes are how high the looker stands.

-- point to point (cells, floats). arc: how far a shot rises above the straight line at its middle, in units;
-- arrows clear a low ridge that way, and whoever stands higher (a tower) clears a higher one
function Grid:Sight(x0, y0, x1, y1, eye0, eye1, arc)
    local dx, dy = x1 - x0, y1 - y0
    local len = sqrt(dx * dx + dy * dy)
    if len < 1.2 then return true end
    local W, hz, tall = self.W, self.hz, self.tall
    local i0 = self:Idx(floor(x0), floor(y0))
    local i1 = self:Idx(floor(x1), floor(y1))
    if not i0 or not i1 then return false end
    local h0 = hz[i0] + (eye0 or 56)
    local h1 = hz[i1] + (eye1 or 40)
    local mt = self.mt
    arc = arc or 0
    local steps = math.ceil(len * 2)
    for s = 1, steps - 1 do
        local t = s / steps
        local cx, cy = floor(x0 + dx * t), floor(y0 + dy * t)
        local i = cy * W + cx + 1
        if i ~= i0 and i ~= i1 then
            if tall and tall[i] then return false end
            local g = hz[i]
            local line = h0 + (h1 - h0) * t
            if g and g + 6 > line then return false end
            local rock = mt and mt[i]
            if rock and g + SK.RockHeight(rock) > line + arc * 4 * t * (1 - t) then return false end
        end
    end
    return true
end

-- how high a shot climbs above the straight line at its middle: the same arc that is drawn on screen
function SK.ShotArc(kind, cells)
    if kind == "stone" then return 60 + cells * 22 end
    if kind == "ball" then return 20 + cells * 7 end
    if kind == "shot" then return 4 end
    return 12 + cells * 6
end

-- how high the rock of a cell stands, in world units (1 to 3 are boulders of growing size)
function SK.RockHeight(v)
    if v <= 3 then return 26 + v * 9 end
    return v * 8
end

-- every cell seen from cell (x, y) within radius r: rays to the rim, each stops at a wall or
-- once the ground rises above its horizon. Cached per cell, radius and eye (the map never changes).
function Grid:SeenFrom(x, y, r, eye)
    r = floor(r + 0.5)
    eye = eye or 56
    local i0 = self:Idx(x, y)
    if not i0 then return {} end
    local key = i0 * 4096 + r * 64 + floor(eye / 16)
    local cache = self.seenCache
    if not cache then cache = {} self.seenCache = cache self.seenN = 0 end
    local got = cache[key]
    if got then return got end
    local W, H, hz, tall = self.W, self.H, self.hz, self.tall
    local mt = self.mt
    local h0 = hz[i0] + eye
    local out, mark = {i0}, {[i0] = true}
    local rim = {}
    for dx = -r, r do rim[#rim + 1] = {dx, -r} rim[#rim + 1] = {dx, r} end
    for dy = -r + 1, r - 1 do rim[#rim + 1] = {-r, dy} rim[#rim + 1] = {r, dy} end
    local r2 = r * r + r
    for _, e in ipairs(rim) do
        local len = sqrt(e[1] * e[1] + e[2] * e[2])
        local steps = math.ceil(len * 2)
        local horizon = -math.huge
        for s = 1, steps do
            local t = s / steps
            local ox, oy = e[1] * t, e[2] * t
            if ox * ox + oy * oy > r2 then break end
            local cx, cy = floor(x + 0.5 + ox), floor(y + 0.5 + oy)
            if cx < 0 or cy < 0 or cx >= W or cy >= H then break end
            local i = cy * W + cx + 1
            local d = len * t * 48
            local g = hz[i]
            if mt and mt[i] then g = g + SK.RockHeight(mt[i]) - 34 end
            if (g + 40 - h0) / d >= horizon and not mark[i] then
                mark[i] = true
                out[#out + 1] = i
            end
            local sl = (g + 6 - h0) / d
            if sl > horizon then horizon = sl end
            if tall and tall[i] then break end
        end
    end
    self.seenN = self.seenN + 1
    if self.seenN > 8000 then self.seenCache = {} self.seenN = 0 cache = self.seenCache end
    cache[key] = out
    return out
end
