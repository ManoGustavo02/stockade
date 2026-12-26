-- Stockade: scenarios. A scenario is a field rectangle on the map, start positions and resources.
-- Random scenarios are grown from a seed on whatever ground the field has.
SK = SK or {}

local floor, abs, sqrt, min, max = math.floor, math.abs, math.sqrt, math.min, math.max

-- flood fill over walkable cells (terrain + resources block); returns set of reachable indices
local function flood(G, sx, sy, blockedFn)
    local seen = {}
    local i0 = G:Idx(sx, sy)
    if not i0 then return seen end
    local q, qh = {i0}, 1
    seen[i0] = true
    while qh <= #q do
        local i = q[qh]
        qh = qh + 1
        local x, y = G:XY(i)
        for _, d in ipairs({{1, 0}, {-1, 0}, {0, 1}, {0, -1}}) do
            local j = G:Idx(x + d[1], y + d[2])
            if j and not seen[j] and not blockedFn(j) then
                seen[j] = true
                q[#q + 1] = j
            end
        end
    end
    return seen
end

-- grow resources. returns list of {t, x, y}
function SK.GrowResources(G, starts, rng, opts)
    opts = opts or {}
    local density = opts.density or 1
    local nodes = {}
    local used = {}
    local W, H = G.W, G.H
    local reserve, open = {}, {}
    local function reserveAround(x, y, r, into)
        for yy = y - r, y + r do
            for xx = x - r, x + r do
                if (xx - x) ^ 2 + (yy - y) ^ 2 <= r * r then
                    local i = G:Idx(xx, yy)
                    if i then (into or reserve)[i] = true end
                end
            end
        end
    end
    for _, s in ipairs(starts) do
        reserveAround(s[1], s[2], 7)
        reserveAround(s[1], s[2], 13, open)   -- room to build: no wild forest here
    end
    -- Only ground people can walk to: no balconies, ledges, tunnels or rooms. Trees and bushes look for
    -- grass, earth or sand whenever the map has a fair share of it.
    local main, mainN = SK.MainLand(G)
    local skyN, softN = 0, 0
    if G.sky then
        for i in pairs(main) do
            if G.sky[i] then
                skyN = skyN + 1
                if G.soft[i] then softN = softN + 1 end
            end
        end
    end
    local wantSky, wantSoft = skyN > mainN * 0.2, softN > mainN * 0.12
    local loose = false     -- true while topping up a start that got too little
    local function put(t, x, y)
        local i = G:Idx(x, y)
        if not i or used[i] or reserve[i] or G.ter[i] ~= 0 or G.occ[i] ~= 0 then return false end
        if not main[i] or (wantSky and not G.sky[i]) then return false end
        if wantSoft and not loose and (t == "tree" or t == "berries") and not G.soft[i] then return false end
        -- never squeezed against a wall or a drop: there must be room to stand and work
        for k = 1, 4 do
            local j = G:Idx(x + (k == 1 and 1 or k == 2 and -1 or 0), y + (k == 3 and 1 or k == 4 and -1 or 0))
            if not j or G.ter[j] == 1 or abs(G.hz[j] - G.hz[i]) > 44 then return false end
        end
        used[i] = t
        nodes[#nodes + 1] = {t, x, y}
        return true
    end
    local function blob(t, cx, cy, count, spread)
        local placed = 0
        for _ = 1, count * 6 do
            if placed >= count then break end
            local a = rng() * math.pi * 2
            local r = sqrt(rng()) * spread
            if put(t, floor(cx + math.cos(a) * r), floor(cy + math.sin(a) * r)) then placed = placed + 1 end
        end
        return placed
    end
    -- the patch every realm is owed: if the planned spot is a wall or a street, look around it in rings
    local function owed(t, cx, cy, count, spread, sx, sy)
        local got = blob(t, cx, cy, count, spread)
        for try = 1, 40 do
            if got >= count * 0.8 then break end
            local a = rng() * math.pi * 2
            local d = 8.5 + rng() * (6 + try * 0.25)
            loose = try > 24
            got = got + blob(t, sx + math.cos(a) * d, sy + math.sin(a) * d, count - got, spread)
        end
        loose = false
    end
    local cx, cy = W / 2, H / 2
    -- every start gets the same: a wood line behind, stone and iron to the sides
    for _, s in ipairs(starts) do
        local away = math.atan2 and math.atan2(s[2] - cy, s[1] - cx) or math.atan(s[2] - cy, s[1] - cx)
        local function at(da, d) return s[1] + math.cos(away + da) * d, s[2] + math.sin(away + da) * d end
        local fx, fy = at(0.2 * (rng() - 0.5), 12)
        owed("tree", fx, fy, floor(46 * density), 5, s[1], s[2])
        local gx, gy = at(1.6 + rng() * 0.4, 12)
        owed("tree", gx, gy, floor(22 * density), 3.5, s[1], s[2])
        local sx, sy = at(-1.3 - rng() * 0.3, 10)
        owed("stone", sx, sy, 7, 1.6, s[1], s[2])
        local bx, by = at(-2.4 + rng() * 0.3, 8.5)
        owed("berries", bx, by, 7, 1.5, s[1], s[2])
        local ix, iy = at(1.1 + rng() * 0.3, 11)
        if ix then
            local ok = false
            -- iron should not sit inside the second wood patch
            if (ix - gx) ^ 2 + (iy - gy) ^ 2 < 25 then ix, iy = at(0.75, 11) end
            owed("iron", ix, iy, 6, 1.4, s[1], s[2])
        end
        -- a little gold within reach, but not at the door
        local ox, oy = at(2.6 + rng() * 0.6, 17)
        owed("gold", ox, oy, 4, 1.3, s[1], s[2])
    end
    -- forests over the field
    local nz = SK.NoiseFn(floor(rng() * 100000))
    local thr = 0.71 - 0.05 * (density - 1)
    for y = 0, H - 1 do
        for x = 0, W - 1 do
            local v = nz(x / 9, y / 9) * 0.7 + nz(x / 3.5 + 50, y / 3.5) * 0.3
            -- keep the middle more open and the rim wooded
            local ex = max(abs(x - cx) / cx, abs(y - cy) / cy)
            v = v + max(0, ex - 0.78) * 0.9 - (ex < 0.25 and 0.1 or 0)
            if v > thr and not open[y * W + x + 1] then put("tree", x, y) end
        end
    end
    -- No stretch of country is left bare: the woods above follow a pattern of their own and may miss half the
    -- field, so every square of it is counted, and one short of trees gets groves of its own.
    local sector = 20
    local wood = {}
    for _, n in ipairs(nodes) do
        if n[1] == "tree" then
            local k = floor(n[2] / sector) + floor(n[3] / sector) * 1000
            wood[k] = (wood[k] or 0) + 1
        end
    end
    local owe = floor(26 * density)
    for sy = 0, floor((H - 1) / sector) do
        for sx = 0, floor((W - 1) / sector) do
            local have = wood[sx + sy * 1000] or 0
            for _ = 1, 5 do
                if have >= owe then break end
                local x, y = (sx + 0.15 + rng() * 0.7) * sector, (sy + 0.15 + rng() * 0.7) * sector
                local i = G:Idx(floor(x), floor(y))
                if i and not open[i] then
                    have = have + blob("tree", x, y, 12 + floor(rng() * 14), 2.6 + rng() * 1.6)
                end
            end
        end
    end
    -- stone, iron and berries in turn, a patch or two to every square: something to march out for in any direction
    local kinds = {"stone", "iron", "berries"}
    local turn = floor(rng() * 3)
    for sy = 0, floor((H - 1) / sector) do
        for sx = 0, floor((W - 1) / sector) do
            local n = (rng() < 0.9 * density) and 1 or 0
            if rng() < 0.45 * density then n = n + 1 end
            for _ = 1, n do
                turn = turn + 1
                for _ = 1, 8 do
                    local x, y = floor((sx + rng()) * sector), floor((sy + rng()) * sector)
                    local far = true
                    for _, s in ipairs(starts) do
                        if (s[1] - x) ^ 2 + (s[2] - y) ^ 2 < 17 * 17 then far = false break end
                    end
                    if far and blob(kinds[turn % 3 + 1], x, y, 6 + floor(rng() * 4), 1.8) > 3 then break end
                end
            end
            -- gold is rare: a seam in every fourth square or so
            if rng() < 0.26 * density then
                for _ = 1, 6 do
                    local x, y = floor((sx + rng()) * sector), floor((sy + rng()) * sector)
                    local far = true
                    for _, s in ipairs(starts) do
                        if (s[1] - x) ^ 2 + (s[2] - y) ^ 2 < 21 * 21 then far = false break end
                    end
                    if far and blob("gold", x, y, 4 + floor(rng() * 3), 1.5) > 2 then break end
                end
            end
        end
    end
    -- everyone must reach everyone: cut lanes through forests if needed
    if #starts > 1 then
        local function blocked(i) return SK.Solid(G.ter[i]) or used[i] ~= nil end
        for k = 2, #starts do
            local reach = flood(G, starts[1][1], starts[1][2], blocked)
            local tx, ty = starts[k][1], starts[k][2]
            local ti = G:Idx(tx, ty)
            if ti and not reach[ti] then
                local a, b = starts[1], starts[k]
                local steps = floor(sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2) * 2)
                for s = 0, steps do
                    local x = floor(a[1] + (b[1] - a[1]) * s / steps)
                    local y = floor(a[2] + (b[2] - a[2]) * s / steps)
                    for dy = -1, 1 do
                        for dx = -1, 1 do
                            local i = G:Idx(x + dx, y + dy)
                            if i and used[i] then used[i] = nil end
                        end
                    end
                end
            end
        end
        local out = {}
        for _, n in ipairs(nodes) do
            local i = G:Idx(n[2], n[3])
            if used[i] then out[#out + 1] = n end
        end
        nodes = out
    end
    return nodes
end

-- Build a match from a field grid and a scenario description.
-- sc = {starts = {{x, y}...} or nil, nodes = {{t, x, y, amt}...} or nil, seed}
-- slots = {{name, col, team, kind, ai, sid}}
function SK.SetupMatch(G, sc, slots, settings, seed)
    local rng = SK.Rng(seed or os.time())
    local starts = SK.PickStarts(G, #slots, rng, sc and sc.starts)
    -- mountains come before anything grows: a drawn map brings its own, the others are raised from the seed
    if sc and sc.mt then
        SK.ApplyMountains(G, sc.mt)
    elseif not (sc and sc.starts) then
        starts = SK.SeatTeams(starts, slots)
        SK.CarveWater(G, starts, rng, settings and settings.water or 0)
        SK.ApplyMountains(G, SK.RaiseMountains(G, starts, rng, settings and settings.mountains or 0))
    end
    local nodes = sc and sc.nodes
    if not nodes or #nodes == 0 then
        nodes = SK.GrowResources(G, starts, rng, {density = (sc and sc.density) or ({[0] = 0.6, 1, 1.5})[settings and settings.resources or 1] or 1})
    end
    local factions = {}
    for k, s in ipairs(slots) do
        factions[k] = {name = s.name, col = s.col, team = s.team, kind = s.kind, ai = s.ai, sid = s.sid, start = starts[k],
            realm = s.realm or s.name, king = s.king or s.name, em = s.em, rgb = s.rgb}
    end
    local M = SK.NewMatch({grid = G, settings = settings, rng = rng, factions = factions})
    local main, mainCount = SK.MainLand(G)
    M.mainLand, M.mainCount = main, mainCount
    local function onMain(x, y) local i = G:Idx(x, y) return i and main[i] end
    -- keeps first so resources never land on them
    for k, F in ipairs(M.factions) do
        local s = F.start
        local kx, ky = s[1] - 3, s[2] - 3
        if not M:CanPlace(k, "keep", kx, ky, 0) then
            -- the field changed under the start: look around, on ground the realm can leave
            for r = 1, 10 do
                local found = false
                for dy = -r, r do
                    for dx = -r, r do
                        if not found and M:CanPlace(k, "keep", kx + dx, ky + dy, 0) and onMain(kx + dx + 3, ky + dy + 7) then kx, ky = kx + dx, ky + dy found = true end
                    end
                end
                if found then break end
            end
        end
        M:AddBuilding(k, "keep", kx, ky, 0, true)
        F.start = {kx + 3, ky + 3}
    end
    -- the free villages take their ground before anything grows on it
    if not (sc and sc.villages == false) then M:SpawnVillages() end
    for _, n in ipairs(nodes) do
        local ok = true
        for _, v in ipairs(M.villages or {}) do if abs(v.x - n[2]) <= 7 and abs(v.y - n[3]) <= 7 then ok = false break end end
        if ok then M:AddNode(n[1], n[2], n[3], n[4]) end
    end
    for k, F in ipairs(M.factions) do
        local s = F.start
        local cost = M:Cost(k, false)
        local taken = {}
        for p = 1, 4 do
            local i = G:NearestOpen(s[1], s[2] + 4, cost, 8, taken)
            if i then
                taken[i] = true
                local x, y = G:XY(i)
                local u = M:AddUnit(k, "peasant", x + 0.5, y + 0.5)
                u.yaw = math.pi / 2
            end
        end
        if M.set.victory == "king" then
            local i = G:NearestOpen(s[1] + 1, s[2] + 4, cost, 8, taken)
            if i then
                local x, y = G:XY(i)
                local u = M:AddUnit(k, "king", x + 0.5, y + 0.5)
                u.yaw = math.pi / 2
                F.kingId = u.id
            end
        end
        if F.kind == "ai" then M:AISetup(F) end
    end
    -- a few chests from the start, the rest turn up during the match
    local drawn = sc and sc.chests
    if M.set.chests ~= false and drawn and #drawn > 0 then
        for _, c in ipairs(drawn) do M:AddChest(c[1], c[2]) end
    elseif M.set.chests ~= false then M:SpawnChests(math.ceil(M:ChestCap() * 0.6)) end
    M:UpdateVision()
    return M
end
