-- Stockade: mountains, rock and where the realms begin. Pure Lua, no GMod calls (the simulator runs it too).
-- Mountains live in G.mt: per cell, how high the rock stands over the ground, in steps of SK.MT_STEP units.
-- Nobody walks, builds or grows anything on them. What can be seen or shot over them depends on how high
-- they stand right there: arrows fly over a low ridge, never over a peak (Grid:Sight).
SK = SK or {}

local floor, abs, sqrt, min, max, exp = math.floor, math.abs, math.sqrt, math.min, math.max, math.exp

SK.MT_STEP = 8
SK.MT_MAX = 63
SK.ROCK_MAX = 3         -- 1 to 3: a lone boulder, small to big; above it the steps are a mountain

---------------------------------------------------------------- shared tools
-- The lobby draws its sample map with the noise and the map maker checks the land, so these live here:
-- sh_scenario.lua only exists on the server.

function SK.Rng(seed)
    local s = (floor(seed or 1) % 2147483646) + 1
    return function()
        s = (s * 48271) % 2147483647
        return s / 2147483647
    end
end

-- smooth value noise in [0, 1]
function SK.NoiseFn(seed)
    local function h(x, y)
        local n = (x * 374761393 + y * 668265263 + seed * 2147483) % 2147483647
        n = (n * n * 15731 + n * 789221 + 1376312589) % 2147483647
        return (n % 10000) / 10000
    end
    return function(x, y)
        local x0, y0 = floor(x), floor(y)
        local tx, ty = x - x0, y - y0
        tx, ty = tx * tx * (3 - 2 * tx), ty * ty * (3 - 2 * ty)
        local a, b = h(x0, y0), h(x0 + 1, y0)
        local c, d = h(x0, y0 + 1), h(x0 + 1, y0 + 1)
        return (a + (b - a) * tx) + ((c + (d - c) * tx) - (a + (b - a) * tx)) * ty
    end
end

-- the biggest stretch of ground that horses and engines can cross (no cliffs, no slopes, no water).
-- Every realm starts on it, so nobody is born on a roof, an island or a ledge nobody can leave.
function SK.MainLand(G)
    local label, best, bestN = {}, nil, 0
    local ter = G.ter
    local function open(i) local t = ter[i] return t == 0 or t == 2 end
    local id = 0
    for i0 = 1, G.N do
        if not label[i0] and open(i0) then
            id = id + 1
            local q, qh, n = {i0}, 1, 0
            label[i0] = id
            while qh <= #q do
                local i = q[qh]
                qh = qh + 1
                n = n + 1
                local x, y = G:XY(i)
                for _, d in ipairs({{1, 0}, {-1, 0}, {0, 1}, {0, -1}}) do
                    local j = G:Idx(x + d[1], y + d[2])
                    if j and not label[j] and open(j) then label[j] = id q[#q + 1] = j end
                end
            end
            if n > bestN then best, bestN = id, n end
        end
    end
    local main = {}
    for i, l in pairs(label) do if l == best then main[i] = true end end
    return main, bestN
end

local N4 = {{1, 0}, {-1, 0}, {0, 1}, {0, -1}}
local N8 = {{1, 0}, {-1, 0}, {0, 1}, {0, -1}, {1, 1}, {1, -1}, {-1, 1}, {-1, -1}}

-- put a set of mountains on a grid: list = {[cell] = steps}
function SK.ApplyMountains(G, list)
    G.mt = G.mt or {}
    G.tall = G.tall or {}
    for i, v in pairs(list or {}) do
        i, v = tonumber(i), tonumber(v)
        if i and v and v > 0 and G.ter[i] then
            v = min(SK.MT_MAX, floor(v))
            G.mt[i] = v
            G.ter[i] = 1
        end
    end
    return G.mt
end

-- for saving and sending: runs of "count:steps" over the cells in order
function SK.PackMountains(mt, N)
    local out = {}
    local run, val = 0, nil
    for i = 1, N do
        local v = mt and mt[i] or 0
        if v ~= val then
            if val then out[#out + 1] = run .. ":" .. val end
            run, val = 0, v
        end
        run = run + 1
    end
    if val and val ~= 0 then out[#out + 1] = run .. ":" .. val end
    return table.concat(out, ",")
end

function SK.UnpackMountains(s, N)
    local mt = {}
    local i = 1
    for n, v in string.gmatch(s or "", "(%d+):(%d+)") do
        n, v = tonumber(n), tonumber(v)
        if v > 0 then for k = i, min(N, i + n - 1) do mt[k] = min(SK.MT_MAX, v) end end
        i = i + n
        if i > N then break end
    end
    return mt
end

---------------------------------------------------------------- where the realms begin

-- is a 10x10 clearing around (x, y) good enough for a keep?
local function goodStart(G, x, y, main)
    if main then
        -- the keep's door and the ground around it must be on the main land
        local i = G:Idx(x, y + 4)
        local j = G:Idx(x, y)
        if not (i and main[i]) or not (j and main[j]) then return false end
    end
    if not G:AreaFree(x - 3, y - 3, 6, 6, nil, 34) then return false end
    -- a keep stands under the open sky, never inside a hall of the map
    if G.sky and main then
        for _, d in ipairs({{-3, -3}, {2, -3}, {-3, 2}, {2, 2}, {0, 0}, {0, 5}}) do
            local i = G:Idx(x + d[1], y + d[2])
            if not i or not G.sky[i] then return false end
        end
    end
    local bad = 0
    for yy = y - 6, y + 5 do
        for xx = x - 6, x + 5 do
            local i = G:Idx(xx, yy)
            if not i or SK.Solid(G.ter[i]) then bad = bad + 1 end
        end
    end
    return bad <= 20
end
SK.GoodStart = goodStart

-- how much of the country around a spot can be lived on (0..1)
local function room(G, x, y, main)
    local n, ok = 0, 0
    for dy = -15, 15, 3 do
        for dx = -15, 15, 3 do
            n = n + 1
            local i = G:Idx(x + dx, y + dy)
            if i and main[i] and G.ter[i] == 0 then ok = ok + 1 end
        end
    end
    return ok / n
end

SK.START_FAR = 150      -- past this many cells farther apart is not better any more

-- n starting places as far from each other as the land allows
function SK.PickStarts(G, n, rng, given)
    local starts = {}
    if given then
        for k = 1, min(n, #given) do starts[k] = {given[k][1], given[k][2]} end
        if #starts >= n then return starts end
    end
    local main = SK.MainLand(G)
    local cand = {}
    local step = max(2, floor(sqrt(G.N) / 60))
    local edge = max(8, min(16, floor(min(G.W, G.H) * 0.1)))
    for pass = 1, 2 do
        for y = edge, G.H - 1 - edge, step do
            for x = edge, G.W - 1 - edge, step do
                if goodStart(G, x, y, main) then
                    local r = room(G, x, y, main)
                    -- first only places with real country around them
                    if r > 0.62 or pass == 2 then cand[#cand + 1] = {x, y, r} end
                end
            end
        end
        if #cand >= n * 3 then break end
        if pass == 1 then cand = {} end
    end
    if #cand < n then
        for _ = 1, 4000 do
            local x, y = floor(6 + rng() * (G.W - 12)), floor(6 + rng() * (G.H - 12))
            if goodStart(G, x, y) then cand[#cand + 1] = {x, y, 0} end
            if #cand >= n * 4 then break end
        end
    end
    while #cand > 900 do
        local k = floor(rng() * #cand) + 1
        cand[k] = cand[#cand]
        cand[#cand] = nil
    end
    local fixed = #starts
    local function dist(a, b) return sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2) end
    local function near(c, set, skip)
        local d = SK.START_FAR
        for k, s in ipairs(set) do if k ~= skip then d = min(d, dist(c, s)) end end
        return d
    end
    local best, bestV
    if #cand > 0 then
        for _ = 1, 14 do
            local set = {}
            for k = 1, fixed do set[k] = starts[k] end
            if #set == 0 then set[1] = cand[floor(rng() * #cand) + 1] end
            while #set < n do
                local pick, pv
                for _, c in ipairs(cand) do
                    local v = near(c, set) + c[3] * 6 + rng() * 2
                    if not pv or v > pv then pick, pv = c, v end
                end
                set[#set + 1] = pick
            end
            -- give each one the chance to move somewhere better
            for _ = 1, 3 do
                for k = fixed + 1, n do
                    local cur, cv = set[k], near(set[k], set, k) + (set[k][3] or 0) * 6
                    for _, c in ipairs(cand) do
                        local v = near(c, set, k) + c[3] * 6
                        if v > cv + 0.5 then cur, cv = c, v end
                    end
                    set[k] = cur
                end
            end
            local v = math.huge
            local rooms = 0
            for k = 1, n do v = min(v, near(set[k], set, k)) rooms = rooms + (set[k][3] or 0) end
            v = v + rooms / n * 6
            if not bestV or v > bestV then best, bestV = set, v end
        end
    end
    for k = fixed + 1, n do
        local s = best and best[k]
        starts[k] = s and {s[1], s[2]} or {floor(G.W * (0.2 + 0.6 * rng())), floor(G.H * (0.2 + 0.6 * rng()))}
    end
    return starts
end

-- allies begin next to each other: walk around the field and hand the places out team by team
function SK.SeatTeams(starts, slots)
    local cx, cy = 0, 0
    for _, s in ipairs(starts) do cx, cy = cx + s[1] / #starts, cy + s[2] / #starts end
    local ring = {}
    for k, s in ipairs(starts) do ring[k] = {s, math.atan2(s[2] - cy, s[1] - cx)} end
    table.sort(ring, function(a, b) return a[2] < b[2] end)
    local who = {}
    for k, s in ipairs(slots) do who[k] = {k, (s.team or 0) == 0 and 100 + k or s.team} end
    table.sort(who, function(a, b) if a[2] ~= b[2] then return a[2] < b[2] end return a[1] < b[1] end)
    local out = {}
    for k, w in ipairs(who) do out[w[1]] = ring[k] and ring[k][1] or starts[k] end
    return out
end

---------------------------------------------------------------- raising mountains

-- cheapest way from one cell to another over land; rock costs a lot but can be cut through
local function pass(G, from, to, rock)
    local ter, natural = G.ter, rock
    local dist, par = {[from] = 0}, {}
    local buckets = {[0] = {from}}
    local d, top = 0, 0
    while d <= top do
        local b = buckets[d]
        local k = 1
        while b and k <= #b do
            local i = b[k]
            k = k + 1
            if dist[i] == d then
                if i == to then
                    local out = {}
                    while i do out[#out + 1] = i i = par[i] end
                    return out
                end
                local x, y = G:XY(i)
                for _, o in ipairs(N4) do
                    local j = G:Idx(x + o[1], y + o[2])
                    if j and (natural[j] or ter[j] == 0 or ter[j] == 2) then
                        local nd = d + (natural[j] and 5 or 1)
                        if not dist[j] or nd < dist[j] then
                            dist[j], par[j] = nd, i
                            buckets[nd] = buckets[nd] or {}
                            table.insert(buckets[nd], j)
                            if nd > top then top = nd end
                        end
                    end
                end
            end
        end
        buckets[d] = nil
        d = d + 1
    end
    return nil
end

-- amount: 0 none, 1 some, 2 many. Returns {[cell] = steps}; nothing is applied to the grid yet.
function SK.RaiseMountains(G, starts, rng, amount)
    local list = {}
    if not amount or amount <= 0 then return list end
    local W, H, ter = G.W, G.H, G.ter
    local main, mainN = SK.MainLand(G)
    if mainN < 1400 then return list end
    local n1, n2 = SK.NoiseFn(floor(rng() * 100000)), SK.NoiseFn(floor(rng() * 100000))
    -- only open country: streets, halls, shores and the neighbourhood of every keep stay as the map made them
    local solidSum = {}
    for y = 0, H - 1 do
        local row = 0
        for x = 0, W - 1 do
            local i = y * W + x + 1
            local bad = (ter[i] == 1 or ter[i] == 3 or (G.sky and not G.sky[i])) and 1 or 0
            row = row + bad
            solidSum[i] = row + (y > 0 and solidSum[i - W] or 0)
        end
    end
    local function crowd(x, y, r)
        local x0, y0, x1, y1 = max(0, x - r), max(0, y - r), min(W - 1, x + r), min(H - 1, y + r)
        local function s(a, b) if a < 0 or b < 0 then return 0 end return solidSum[b * W + a + 1] end
        return s(x1, y1) - s(x0 - 1, y1) - s(x1, y0 - 1) + s(x0 - 1, y0 - 1)
    end
    local cells = {}
    local cx, cy = W / 2, H / 2
    for y = 1, H - 2 do
        for x = 1, W - 2 do
            local i = y * W + x + 1
            if main[i] and crowd(x, y, 3) == 0 then
                local d1, d2 = math.huge, math.huge
                for _, s in ipairs(starts) do
                    local d = sqrt((s[1] - x) ^ 2 + (s[2] - y) ^ 2)
                    if d < d1 then d1, d2 = d, d1 elseif d < d2 then d2 = d end
                end
                if d1 > 17 then
                    local wx, wy = x + n2(x / 11, y / 11) * 9, y + n2(x / 11 + 40, y / 11) * 9
                    local ridge = 1 - abs(2 * n1(wx / 19, wy / 19) - 1)
                    -- ranges like to run along the border between two realms
                    local border = 0
                    if d2 < math.huge then border = exp(-((d2 - d1) / (0.2 * (d1 + d2))) ^ 2) end
                    local rim = max(0, max(abs(x - cx) / cx, abs(y - cy) / cy) - 0.88) * 3
                    local clear = min(1, (d1 - 17) / 8)
                    cells[#cells + 1] = {i, (ridge * 0.72 + border * 0.3 + rim + n2(x / 5, y / 5) * 0.16) * clear}
                end
            end
        end
    end
    table.sort(cells, function(a, b) if a[2] ~= b[2] then return a[2] > b[2] end return a[1] < b[1] end)
    local want = floor(mainN * (amount >= 2 and 0.19 or 0.1))
    local rock = {}
    for k = 1, min(want, floor(#cells * 0.45)) do rock[cells[k][1]] = true end
    -- fill pinholes and shave lone cells, twice
    for _ = 1, 2 do
        local add, cut = {}, {}
        for _, c in ipairs(cells) do
            local i = c[1]
            local x, y = G:XY(i)
            local n = 0
            for _, o in ipairs(N8) do
                local j = G:Idx(x + o[1], y + o[2])
                if j and rock[j] then n = n + 1 end
            end
            if rock[i] and n <= 2 then cut[#cut + 1] = i elseif not rock[i] and n >= 6 then add[#add + 1] = i end
        end
        for _, i in ipairs(add) do rock[i] = true end
        for _, i in ipairs(cut) do rock[i] = nil end
    end
    -- no sneaking between a mountain and the end of the field: a range that comes close to the border
    -- runs on into it, so the strip left between them cannot be used as a secret road round the walls
    local GAP = 5
    local road = {}
    local function closeGaps()
    local grow = {}
    for i in pairs(rock) do
        local x, y = G:XY(i)
        for _, o in ipairs(N4) do
            local line = {}
            for s = 1, GAP + 1 do
                local xx, yy = x + o[1] * s, y + o[2] * s
                local j = G:Idx(xx, yy)
                if not j or (ter[j] ~= 0 and ter[j] ~= 2) or (G.sky and not G.sky[j]) then
                    for _, c in ipairs(line) do grow[c] = true end
                    break
                end
                if rock[j] or road[j] then break end
                line[#line + 1] = j
            end
        end
    end
    for i in pairs(grow) do rock[i] = true end
    end
    closeGaps()
    -- roads: every realm keeps wide passes to its two nearest neighbours
    local function cell(s)
        local i = G:Idx(s[1], s[2] + 4)
        return i and main[i] and i or G:Idx(s[1], s[2])
    end
    for a = 1, #starts do
        local order = {}
        for b = 1, #starts do
            if b ~= a then order[#order + 1] = {b, (starts[a][1] - starts[b][1]) ^ 2 + (starts[a][2] - starts[b][2]) ^ 2} end
        end
        table.sort(order, function(p, q) return p[2] < q[2] end)
        for k = 1, min(2, #order) do
            local path = pass(G, cell(starts[a]), cell(starts[order[k][1]]), rock)
            for _, i in ipairs(path or {}) do
                local x, y = G:XY(i)
                for dy = -2, 2 do
                    for dx = -2, 2 do
                        if dx * dx + dy * dy <= 6 then
                            local j = G:Idx(x + dx, y + dy)
                            if j then rock[j] = nil road[j] = true end
                        end
                    end
                end
            end
        end
    end
    -- scraps too small for a mountain become nothing (boulders are scattered on their own)
    local seen = {}
    for i in pairs(rock) do
        if not seen[i] then
            local q, qh = {i}, 1
            seen[i] = true
            while qh <= #q do
                local x, y = G:XY(q[qh])
                qh = qh + 1
                for _, o in ipairs(N4) do
                    local j = G:Idx(x + o[1], y + o[2])
                    if j and rock[j] and not seen[j] then seen[j] = true q[#q + 1] = j end
                end
            end
            if #q < 16 then for _, j in ipairs(q) do rock[j] = nil end end
        end
    end
    -- once more, now that the passes are cut: only the passes themselves may run along the border
    closeGaps()
    -- little pockets of grass shut in by rock and the border are no use to anyone: rock too
    local lab = {}
    for i0 = 1, G.N do
        if not lab[i0] and not rock[i0] and (ter[i0] == 0 or ter[i0] == 2) then
            local q, qh, edge = {i0}, 1, false
            lab[i0] = true
            while qh <= #q and #q < 60 do
                local x, y = G:XY(q[qh])
                qh = qh + 1
                for _, o in ipairs(N4) do
                    local j = G:Idx(x + o[1], y + o[2])
                    if j and not lab[j] and not rock[j] and (ter[j] == 0 or ter[j] == 2) then lab[j] = true q[#q + 1] = j end
                end
            end
            if #q < 60 then
                local nearRock = false
                for _, j in ipairs(q) do
                    local x, y = G:XY(j)
                    for _, o in ipairs(N4) do local k = G:Idx(x + o[1], y + o[2]) if k and rock[k] then nearRock = true end end
                end
                if nearRock then for _, j in ipairs(q) do if not road[j] then rock[j] = true end end end
            end
        end
    end
    closeGaps()
    G.roadCells = road
    SK.ShapeMountains(G, rock, rng, list)
    -- boulders here and there
    local count = floor(mainN / 900 * amount)
    for _ = 1, count * 5 do
        if count <= 0 or #cells == 0 then break end
        local c = cells[floor(rng() * #cells) + 1]
        local i = c[1]
        local x, y = G:XY(i)
        local ok = not list[i]
        for dy = -3, 3 do for dx = -3, 3 do local j = G:Idx(x + dx, y + dy) if j and list[j] then ok = false end end end
        if ok then
            count = count - 1
            list[i] = 1 + floor(rng() * 3)
            if rng() < 0.5 then
                local o = N8[floor(rng() * 8) + 1]
                local j = G:Idx(x + o[1], y + o[2])
                if j and main[j] then list[j] = 1 + floor(rng() * 2) end
            end
        end
    end
    return list
end

-- Heights for a set of rock cells. Every mountain climbs little by little: a low skirt of hills at its rim,
-- then slopes that steepen, then the summit at its broadest part. A narrow ridge stays low, a wide massif
-- towers; spurs and saddles come from a slow noise that bends the whole slope, never single cells.
function SK.ShapeMountains(G, rock, rng, list, peak)
    list = list or {}
    local nz = SK.NoiseFn(floor(rng() * 100000))
    local depth, q, qh = {}, {}, 1
    for i in pairs(rock) do
        local x, y = G:XY(i)
        for _, o in ipairs(N8) do
            local j = G:Idx(x + o[1], y + o[2])
            if j and not rock[j] then depth[i] = 1 q[#q + 1] = i break end
        end
    end
    table.sort(q)
    while qh <= #q do
        local i = q[qh]
        qh = qh + 1
        local x, y = G:XY(i)
        for _, o in ipairs(N8) do
            local j = G:Idx(x + o[1], y + o[2])
            if j and rock[j] and not depth[j] then depth[j] = depth[i] + 1 q[#q + 1] = j end
        end
    end
    -- how broad the mountain is around each cell: the deepest point nearby decides how high it may climb
    local broad = {}
    for i, d in pairs(depth) do broad[i] = d end
    for _ = 1, 10 do
        local nxt = {}
        for i, b in pairs(broad) do
            local x, y = G:XY(i)
            local m = b
            for _, o in ipairs(N8) do
                local j = G:Idx(x + o[1], y + o[2])
                local v = j and broad[j]
                if v and v > m then m = v end
            end
            nxt[i] = m
        end
        broad = nxt
    end
    local h = {}
    for i in pairs(rock) do
        local x, y = G:XY(i)
        local d, b = (depth[i] or 1) - 0.4, max(2, broad[i] or 2)
        local top = min(peak or 50, 5 + b * 6.2)
        local t = min(1, d / b)
        -- slow at the foot, quicker up the flank, easing off at the summit
        local s = t * t * (3 - 2 * t) * 0.55 + t * 0.45
        h[i] = top * s * (0.72 + nz(x / 10, y / 10) * 0.56)
    end
    -- smooth it like weather does: neighbours pull on each other, the rim on the plain
    for _ = 1, 3 do
        local nxt = {}
        for i, v in pairs(h) do
            local x, y = G:XY(i)
            local s, n = v * 2, 2
            for _, o in ipairs(N8) do
                local j = G:Idx(x + o[1], y + o[2])
                if j then s = s + (h[j] or 0) n = n + 1 end
            end
            nxt[i] = s / n
        end
        h = nxt
    end
    for i, v in pairs(h) do
        local x, y = G:XY(i)
        -- a little crag here and there, stronger the higher it stands
        v = v * (0.93 + nz(x / 2.4 + 70, y / 2.4) * 0.17)
        list[i] = max(SK.ROCK_MAX + 1, min(SK.MT_MAX, floor(v + 1.5)))
    end
    return list
end
