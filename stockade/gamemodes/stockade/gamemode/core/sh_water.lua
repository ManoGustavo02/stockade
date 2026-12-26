-- Stockade: rivers and lakes on maps that have none. The ground of the map cannot be dug, so the water lies on it like
-- after a flood: a shallow sheet with muddy banks, level enough not to look spilled. Pure Lua, like the rest of core/.
-- G.gw[cell] = 1 water (boats sail, nobody walks), 2 a ford (people and carts wade across, nothing is built there)
SK = SK or {}

local floor, abs, sqrt, min, max = math.floor, math.abs, math.sqrt, math.min, math.max

local KEEP_OFF = 14         -- cells left dry around every keep

-- amount: 0 none, 1 a river or a couple of lakes, 2 both. Returns how many cells went under.
function SK.CarveWater(G, starts, rng, amount)
    if not amount or amount <= 0 then return 0 end
    local W, H, N, ter, hz = G.W, G.H, G.N, G.ter, G.hz
    local wet = 0
    for i = 1, N do if ter[i] == 3 then wet = wet + 1 end end
    -- a map with a sea of its own needs no help
    if wet > N * 0.02 then return 0 end
    local main, mainN = SK.MainLand(G)
    if mainN < 2200 then return 0 end

    -- open, level country only, a step away from every wall
    local fit = {}
    for y = 1, H - 2 do
        for x = 1, W - 2 do
            local i = y * W + x + 1
            local ok = main[i] and ter[i] == 0 and not (G.sky and not G.sky[i])
            if ok then
                for dy = -1, 1 do
                    for dx = -1, 1 do
                        local j = i + dy * W + dx
                        if ter[j] ~= 0 or abs(hz[j] - hz[i]) > 15 then ok = false break end
                    end
                    if not ok then break end
                end
            end
            if ok then
                for _, s in ipairs(starts) do
                    if (s[1] - x) ^ 2 + (s[2] - y) ^ 2 < KEEP_OFF * KEEP_OFF then ok = false break end
                end
            end
            fit[i] = ok or nil
        end
    end

    local function reached(set)
        local G2 = {W = W, H = H, N = N, ter = {}, Idx = G.Idx, XY = G.XY}
        for i = 1, N do G2.ter[i] = set[i] == 1 and 3 or (set[i] == 2 and 2 or ter[i]) end
        local m, n = SK.MainLand(G2)
        for _, s in ipairs(starts) do
            local i, j = G:Idx(s[1], s[2] + 4), G:Idx(s[1], s[2])
            if not ((i and m[i]) or (j and m[j])) then return false end
        end
        local under = 0
        for _, v in pairs(set) do if v == 1 then under = under + 1 end end
        return n >= (mainN - under) * 0.93
    end

    local set = {}
    local nz, nw = SK.NoiseFn(floor(rng() * 100000)), SK.NoiseFn(floor(rng() * 100000))

    local function river()
        local flow = function(i)
            if not fit[i] then return nil end
            local x, y = G:XY(i)
            local c = 1 + nz(x / 10, y / 10) * 7
            for _, s in ipairs(starts) do
                local d = sqrt((s[1] - x) ^ 2 + (s[2] - y) ^ 2)
                if d < 24 then c = c + (24 - d) * 0.7 end
            end
            return c
        end
        local function bank(side)
            -- a cell close to one side of the field where water can lie
            for _ = 1, 40 do
                local k, d = 0.08 + rng() * 0.84, 1 + floor(rng() * 5)
                local x = side == 1 and d or (side == 2 and W - 1 - d) or floor(W * k)
                local y = side == 3 and d or (side == 4 and H - 1 - d) or floor(H * k)
                local i = G:Idx(x, y)
                if i and fit[i] then return x, y end
            end
        end
        local best
        for try = 1, 7 do
            local upright = (try % 2 == 0) == (W > H)
            local x0, y0 = bank(upright and 3 or 1)
            local x1, y1 = bank(upright and 4 or 2)
            if x0 and x1 then
                local cells, partial = G:FindPath(x0, y0, flow, function(x, y) return x == x1 and y == y1 end, x1, y1, N)
                if cells and not partial and #cells >= min(W, H) * 0.7 then best = cells break end
            end
        end
        if not best then return false end
        -- water takes no square corners: every few steps a bend, and round ones between them
        for _, amp in ipairs({7, 4, 1.5, 0}) do
        local pts = {}
        for k = 1, #best, 8 do local x, y = G:XY(best[k]) pts[#pts + 1] = {x, y} end
        do local x, y = G:XY(best[#best]) pts[#pts + 1] = {x, y} end
        for k = 2, #pts - 1 do
            local a, b = pts[k - 1], pts[k + 1]
            local dx, dy = b[1] - a[1], b[2] - a[2]
            local l = sqrt(dx * dx + dy * dy) + 0.01
            local off = (nw(k * 0.9, 7.7) - 0.5) * amp
            pts[k][3], pts[k][4] = pts[k][1] - dy / l * off, pts[k][2] + dx / l * off
        end
        for _, p in ipairs(pts) do p[1], p[2] = p[3] or p[1], p[4] or p[2] end
        local bent, last = {}, nil
        for k = 1, #pts - 1 do
            local a, b, c, d = pts[max(1, k - 1)], pts[k], pts[k + 1], pts[min(#pts, k + 2)]
            for s = 0, 15 do
                local t = s / 16
                local function q(n)
                    return 0.5 * (2 * b[n] + (c[n] - a[n]) * t + (2 * a[n] - 5 * b[n] + 4 * c[n] - d[n]) * t * t + (3 * b[n] - a[n] - 3 * c[n] + d[n]) * t * t * t)
                end
                local i = G:Idx(floor(q(1) + 0.5), floor(q(2) + 0.5))
                if i and i ~= last then bent[#bent + 1] = i last = i end
            end
        end
        -- where a bend would run into a wall the river keeps to the way it had
        local ok = 0
        for _, i in ipairs(bent) do if fit[i] then ok = ok + 1 end end
        if ok > #bent * 0.97 then best = bent break end
        end
        for more = 1, 3 do
            local fords = max(2, floor(#best / 46 + 0.5)) + (more - 1) * 2
            local add = {}
            for k = 1, #best do
                local x, y = G:XY(best[k])
                local t = (k / #best * fords) % 1
                local wade = abs(t - 0.5) < 2.4 / (#best / fords)
                local r = wade and 1.7 or 1.55 + nw(k / 9, 3.3) * 1.5
                local R = math.ceil(r)
                for dy = -R, R do
                    for dx = -R, R do
                        if dx * dx + dy * dy <= r * r then
                            local j = G:Idx(x + dx, y + dy)
                            if j and fit[j] and not (add[j] == 2) then add[j] = wade and 2 or 1 end
                        end
                    end
                end
            end
            -- a ford is a ford all the way across: no deep cell in the middle of it
            local test = {}
            for i, v in pairs(set) do test[i] = v end
            for i, v in pairs(add) do test[i] = test[i] or v end
            if reached(test) then set = test return true end
        end
        return false
    end

    local function lake(size)
        for _ = 1, 60 do
            local r = size * (0.8 + rng() * 0.5)
            local cx, cy = 6 + rng() * (W - 12), 6 + rng() * (H - 12)
            local far = true
            for _, s in ipairs(starts) do
                if (s[1] - cx) ^ 2 + (s[2] - cy) ^ 2 < (KEEP_OFF + r + 1) ^ 2 then far = false break end
            end
            if far then
                local add, all, good, lo, hi = {}, 0, 0, math.huge, -math.huge
                local R = math.ceil(r * 1.4)
                for y = floor(cy) - R, floor(cy) + R do
                    for x = floor(cx) - R, floor(cx) + R do
                        local dx, dy = x + 0.5 - cx, y + 0.5 - cy
                        local d = sqrt(dx * dx + dy * dy)
                        local a = math.atan2(dy, dx)
                        local rim = r * (0.72 + nw(math.cos(a) * 1.7 + cx, math.sin(a) * 1.7 + cy) * 0.6)
                        if d < rim then
                            all = all + 1
                            local j = G:Idx(x, y)
                            if j and fit[j] and not set[j] then
                                good = good + 1
                                add[j] = 1
                                lo, hi = min(lo, hz[j]), max(hi, hz[j])
                            end
                        end
                    end
                end
                if good >= 18 and good >= all * 0.85 and hi - lo < 70 then
                    local test = {}
                    for i, v in pairs(set) do test[i] = v end
                    for i in pairs(add) do test[i] = 1 end
                    if reached(test) then set = test return true end
                end
            end
        end
        return false
    end

    local big = max(1, floor(N / 15000 + 0.5))
    local ran = (amount >= 2 or rng() < 0.65) and river()
    local lakes = amount >= 2 and big + 1 or (ran and floor(big / 2) or big)
    for k = 1, lakes do lake(k == 1 and 6.5 or 4.5) end

    -- lone specks and holes a boat could not turn in
    for _ = 1, 2 do
        local cut, add = {}, {}
        for i, v in pairs(set) do
            local n = 0
            for _, d in ipairs({1, -1, W, -W}) do if set[i + d] then n = n + 1 end end
            if n <= 1 then cut[#cut + 1] = i end
            if v == 1 then
                for _, d in ipairs({1, -1, W, -W}) do
                    local j = i + d
                    if not set[j] and fit[j] then
                        local m = 0
                        for _, e in ipairs({1, -1, W, -W}) do if set[j + e] == 1 then m = m + 1 end end
                        if m >= 3 then add[#add + 1] = j end
                    end
                end
            end
        end
        for _, i in ipairs(cut) do set[i] = nil end
        for _, i in ipairs(add) do set[i] = 1 end
    end
    if not next(set) or not reached(set) then return 0 end

    -- the sheet follows the lie of the land, but smoothly, and never under it
    local n, top = 0, {}
    for i in pairs(set) do
        local x, y = G:XY(i)
        local s, c, hi = 0, 0, hz[i]
        for dy = -3, 3 do
            for dx = -3, 3 do
                local j = G:Idx(x + dx, y + dy)
                if j and set[j] then
                    s, c = s + hz[j], c + 1
                    if abs(dx) <= 1 and abs(dy) <= 1 then hi = max(hi, hz[j]) end
                end
            end
        end
        top[i] = max(s / c, hi)
    end
    G.gw = {}
    for i, v in pairs(set) do
        G.gw[i] = v
        ter[i] = v == 1 and 3 or 2
        hz[i] = floor((v == 1 and top[i] + 5 or hz[i]) + 0.5)
        if v == 1 then n = n + 1 end
    end
    G.sea, G.seenCache = nil, nil
    return n
end
