-- Stockade: turning a piece of the map into a field grid.
-- The ground is sampled with traces: height per cell, and cells that cannot be walked
-- (walls, props, water, cliffs, holes) are blocked.
SK = SK or {}

local CS = SK.CELL
local TRACE_DOWN = 1400

-- surfaces where a tree would really take root
local SOFT = {[MAT_GRASS or 85] = true, [MAT_DIRT] = true, [MAT_SAND] = true, [MAT_SNOW or 74] = true, [MAT_FOLIAGE] = true}
-- doors open for whoever walks up to them, and people move on: neither is a wall
local PASS = {prop_door_rotating = true, func_door = true, func_door_rotating = true, player = true}
local function notPassable(e) return not (PASS[e:GetClass()] or e:IsPlayer() or e:IsNPC()) end

local function bodyTrace(a, b, half, filter)
    local tr = util.TraceHull({start = a, endpos = b, mins = Vector(-half, -half, 0), maxs = Vector(half, half, 1), mask = MASK_SOLID, filter = filter})
    if not filter and (tr.Hit or tr.StartSolid) and IsValid(tr.Entity) and not notPassable(tr.Entity) then
        return bodyTrace(a, b, half, notPassable)
    end
    return tr
end

-- one floor of the map at (x, y), looking down from z: nil when there is nothing below
-- returns {z, t = terrain, tall, sky, soft, head = room under the ceiling}
local function floorBelow(x, y, from, z0)
    local tr = util.TraceLine({start = Vector(x, y, from), endpos = Vector(x, y, z0 - TRACE_DOWN), mask = MASK_SOLID_BRUSHONLY})
    if not tr.Hit or tr.StartSolid then return nil end
    local z = tr.HitPos.z
    if tr.HitSky or tr.HitNormal.z < 0.45 then return {z = z, t = 1} end
    -- open sky above? (tunnels, halls and covered balconies are not under it)
    local up = util.TraceLine({start = Vector(x, y, z + 8), endpos = Vector(x, y, z + 16000), mask = MASK_SOLID_BRUSHONLY})
    local sky = not up.Hit or up.HitSky
    local head = not sky and up.HitPos.z - z or nil
    -- water: the trace goes through it, so look a little above the bottom; boats sail here, nobody walks
    local wtr = util.TraceLine({start = tr.StartPos, endpos = tr.HitPos, mask = MASK_WATER})
    if wtr.Hit and not wtr.StartSolid and wtr.HitPos.z > z + 10 then
        return {z = wtr.HitPos.z, t = sky and 3 or 1, sky = sky, water = true}
    end
    if bit.band(util.PointContents(tr.HitPos + Vector(0, 0, 6)), CONTENTS_WATER) ~= 0 then return {z = z, t = sky and 3 or 1, sky = sky, water = true} end
    -- something standing on the ground here? (walls, props, rocks)
    local half = CS * 0.32
    local hull = bodyTrace(Vector(x, y, z + 14), Vector(x, y, z + 62), half)
    if hull.Hit or hull.StartSolid then
        -- tall enough to hide a soldier (walls, houses, big rocks): it also blocks sight and arrows
        local high = bodyTrace(Vector(x, y, z + 84), Vector(x, y, z + 150), half * 0.6)
        return {z = z, t = 1, tall = (high.Hit or high.StartSolid) and true or nil, sky = sky}
    end
    -- a steep slope people on foot can still scramble up (horses and engines cannot)
    if tr.HitNormal.z < 0.72 then return {z = z, t = 4, sky = sky, head = head} end
    -- a low ceiling (under bridges, sheds) lets troops through but is no place to build
    if head and head < 200 then return {z = z, t = 2, sky = false, head = head} end
    return {z = z, t = 0, sky = sky, soft = SOFT[tr.MatType] or false, head = head}
end

-- the highest floor of a column, looking down from as high as the map goes there
local TOPS = {4200, 3000, 2000, 1300, 700, 160}
local function topFloor(x, y, z0)
    for _, h in ipairs(TOPS) do
        if util.IsInWorld(Vector(x, y, z0 + h)) then
            local f = floorBelow(x, y, z0 + h, z0)
            if f then return f end
        end
    end
    return nil
end

-- the floor under a roof. Only through a real slab: beneath hills there is nothing to live in.
local function floorUnder(x, y, f, z0)
    if bit.band(util.PointContents(Vector(x, y, f.z - 4)), CONTENTS_SOLID) == 0 then return nil end
    for d = 20, 260, 24 do
        local p = Vector(x, y, f.z - d)
        if p.z < z0 - TRACE_DOWN then return nil end
        if bit.band(util.PointContents(p), CONTENTS_SOLID) == 0 and util.IsInWorld(p) then
            return floorBelow(x, y, p.z, z0)
        end
    end
    return nil
end

local function groundAt(x, y, z0)
    local start = Vector(x, y, z0 + 700)
    if not util.IsInWorld(start) then
        -- the start is inside a ceiling or out of the map: try lower
        start = Vector(x, y, z0 + 160)
        if not util.IsInWorld(start) then return nil end
    end
    local tr = util.TraceLine({start = start, endpos = Vector(x, y, z0 - TRACE_DOWN), mask = MASK_SOLID_BRUSHONLY})
    if not tr.Hit or tr.StartSolid then return nil end
    return tr
end

local function sampleCell(x, y, z0)
    local f = topFloor(x, y, z0)
    if not f then return z0, 1 end
    return f.z, f.t
end

-- run fn over many steps without freezing the server
local jobs = {}
local function runJob(name, fn)
    jobs[name] = coroutine.create(fn)
end
hook.Add("Think", "Stockade_FieldJobs", function()
    local t0 = SysTime()
    for name, co in pairs(jobs) do
        local ok, err = coroutine.resume(co)
        if not ok then
            ErrorNoHalt("[Stockade] field job failed: " .. tostring(err) .. "\n")
            jobs[name] = nil
        elseif coroutine.status(co) == "dead" then
            jobs[name] = nil
        end
        if SysTime() - t0 > 0.014 then break end
    end
end)

local function budget(state)
    if SysTime() - state.t > 0.012 then
        coroutine.yield()
        state.t = SysTime()
    end
end

-- Sample a field rectangle. rect = {ox, oy, oz, W, H}
-- First the top of every column. Then the land is walked, starting from the widest stretch under the open
-- sky: a hall or a covered street that opens at ground level belongs to the field, a roof nobody can reach
-- does not, and neither does anything that goes down under the ground.
function SK.SampleField(rect, done)
    runJob("sample", function()
        local st = {t = SysTime()}
        local W, H = rect.W, rect.H
        local N = W * H
        local col = {}
        local function at(i)
            local x, y = (i - 1) % W, math.floor((i - 1) / W)
            return rect.ox + (x + 0.5) * CS, rect.oy + (y + 0.5) * CS
        end
        for i = 1, N do
            local x, y = at(i)
            col[i] = topFloor(x, y, rect.oz) or {z = rect.oz, t = 1, void = true}
            budget(st)
        end
        local NB = {{1, 0}, {-1, 0}, {0, 1}, {0, -1}}
        local function each(i, fn)
            local x, y = (i - 1) % W, math.floor((i - 1) / W)
            for k = 1, 4 do
                local xx, yy = x + NB[k][1], y + NB[k][2]
                if xx >= 0 and yy >= 0 and xx < W and yy < H then fn(yy * W + xx + 1) end
            end
        end
        local function land(f) return f and (f.t == 0 or f.t == 2 or f.t == 4) end
        -- stretches of country under the sky, joined by steps a man can climb
        local comp, size, shore = {}, {}, {}
        local function label(needSky)
            comp, size, shore = {}, {}, {}
            local n = 0
            for i0 = 1, N do
                local f0 = col[i0]
                if not comp[i0] and land(f0) and (f0.sky or not needSky) then
                    n = n + 1
                    comp[i0] = n
                    local q, qh, wet = {i0}, 1, 0
                    while qh <= #q do
                        local i = q[qh]
                        qh = qh + 1
                        local f = col[i]
                        each(i, function(j)
                            local g = col[j]
                            if g.t == 3 then wet = wet + 1 return end
                            if not comp[j] and land(g) and (g.sky or not needSky) and math.abs(g.z - f.z) <= 150 then
                                comp[j] = n
                                q[#q + 1] = j
                            end
                        end)
                        budget(st)
                    end
                    size[n], shore[n] = #q, wet
                end
            end
            local big = 0
            for k = 1, n do if size[k] > (size[big] or 0) then big = k end end
            return big
        end
        local big = label(true)
        -- a map that is all indoors has no sky to start from: take its floors as they are
        local indoor = (size[big] or 0) < 300
        if indoor then big = label(false) end
        -- walk in from the open country
        local seen, ref, q, qh = {}, {}, {}, 1
        for i = 1, N do
            if comp[i] and (comp[i] == big or size[comp[i]] >= 1500 or (size[comp[i]] >= 300 and shore[comp[i]] > 6)) then
                seen[i], ref[i] = true, col[i].z
                q[#q + 1] = i
            end
        end
        while qh <= #q do
            local i = q[qh]
            qh = qh + 1
            local f = col[i]
            each(i, function(j)
                if seen[j] or col[j].t == 3 then return end
                local g = col[j]
                for _ = 1, 4 do
                    if not g or g.void then break end
                    if land(g) and math.abs(g.z - f.z) <= 60 then
                        -- indoors only at the level of the street outside, or higher: never down into the ground
                        if g.sky or g.z >= ref[i] - 40 then
                            seen[j] = true
                            ref[j] = g.sky and g.z or ref[i]
                            col[j] = g
                            q[#q + 1] = j
                        end
                        break
                    end
                    if g.z < f.z - 60 then break end
                    local x, y = at(j)
                    local nx = floorUnder(x, y, g, rect.oz)
                    -- keep the roof as what stands there, unless the floor below turns out to be part of the land
                    g = nx
                end
            end)
            budget(st)
        end
        local hz, ter, tall = {}, {}, {}
        local info = {sky = {}, soft = {}, head = {}}
        for i = 1, N do
            local f = col[i]
            hz[i], ter[i] = f.z, f.t
            if f.tall then tall[i] = true end
            if f.t ~= 1 and f.t ~= 3 and not seen[i] then
                -- roofs, ledges and pits nobody can walk to
                ter[i] = 1
                each(i, function(j) if seen[j] and f.z - col[j].z > 80 then tall[i] = true end end)
            end
            if f.sky or indoor then info.sky[i] = true elseif f.head and ter[i] ~= 1 then info.head[i] = math.floor(math.min(f.head, 1000)) end
            if f.soft then info.soft[i] = true end
        end
        -- ledges: a step up to about a man and a half is climbed (slowly, on foot);
        -- anything higher is a cliff nobody walks over. Water edges are shores, not cliffs.
        for y = 0, H - 1 do
            for x = 0, W - 1 do
                local i = y * W + x + 1
                if ter[i] ~= 1 and ter[i] ~= 3 then
                    each(i, function(j)
                        local step = math.abs(hz[i] - hz[j])
                        if ter[j] ~= 1 and ter[j] ~= 3 and step > 44 then
                            local hi = hz[i] < hz[j] and j or i
                            if step > 150 then ter[hi] = 1
                            elseif ter[hi] ~= 1 then ter[hi] = 4 end
                        end
                    end)
                end
            end
            budget(st)
        end
        -- blocked cells keep a sane height for drawing
        for i = 1, N do
            if ter[i] == 1 and (hz[i] < rect.oz - 600 or hz[i] > rect.oz + 600) then hz[i] = rect.oz end
        end
        done(hz, ter, tall, info)
    end)
end

---------------------------------------------------------------- finding a field automatically

local function candidates()
    local out = {}
    local seen = {}
    local function add(v)
        local k = math.floor(v.x / 512) .. ":" .. math.floor(v.y / 512)
        if seen[k] then return end
        seen[k] = true
        out[#out + 1] = {x = v.x, y = v.y, z = v.z}
    end
    for _, cls in ipairs({"info_player_start", "info_player_deathmatch", "info_player_combine", "info_player_rebel",
        "info_player_terrorist", "info_player_counterterrorist", "gmod_player_start"}) do
        for _, e in ipairs(ents.FindByClass(cls)) do add(e:GetPos()) end
    end
    return out
end

-- score a square of N cells centred at (cx, cy, z): fraction of good ground, sampled coarsely
local function scoreSquare(cx, cy, z, N, st)
    local good, total = 0, 0
    local half = N * CS / 2
    local step = math.max(3, math.floor(N / 14))
    local zs = {}
    for y = 0, N - 1, step do
        for x = 0, N - 1, step do
            local wx, wy = cx - half + (x + 0.5) * CS, cy - half + (y + 0.5) * CS
            local zz, t = sampleCell(wx, wy, z)
            total = total + 1
            if t == 0 and math.abs(zz - z) < 420 then good = good + 1 zs[#zs + 1] = zz end
            budget(st)
        end
    end
    local mean = 0
    for _, v in ipairs(zs) do mean = mean + v end
    mean = #zs > 0 and mean / #zs or z
    return good / math.max(1, total), mean
end

-- the whole map: probe the ground around the level where players spawn, then frame all of it
-- (up to maxField cells a side, keeping the part with the most ground)
local function detectWhole(done)
    runJob("detect", function()
        local st = {t = SysTime()}
        local spawns = candidates()
        local zs = {}
        for _, c in ipairs(spawns) do zs[#zs + 1] = c.z end
        table.sort(zs)
        local baseZ = #zs > 0 and zs[math.floor(#zs / 2) + 1] or 0
        local STEP = 320
        local pts = {}
        for gx = -16000, 16000, STEP do
            for gy = -16000, 16000, STEP do
                for gz = baseZ + 2400, baseZ - 2400, -400 do
                    local p = Vector(gx, gy, gz)
                    if util.IsInWorld(p) then
                        local tr = util.TraceLine({start = p, endpos = p - Vector(0, 0, 3600), mask = MASK_SOLID_BRUSHONLY})
                        if tr.Hit and not tr.StartSolid and not tr.HitSky and tr.HitNormal.z > 0.7
                            and math.abs(tr.HitPos.z - baseZ) < 1600 then
                            local w = util.TraceLine({start = p, endpos = tr.HitPos, mask = MASK_WATER})
                            local up = util.TraceLine({start = tr.HitPos + Vector(0, 0, 8), endpos = tr.HitPos + Vector(0, 0, 16000), mask = MASK_SOLID_BRUSHONLY})
                            pts[#pts + 1] = {x = gx, y = gy, z = tr.HitPos.z, wet = w.Hit, sky = not up.Hit or up.HitSky}
                        end
                        break
                    end
                end
                budget(st)
            end
        end
        -- a map with a sky is played under it: rooms down below do not stretch the field
        local open = {}
        for _, p in ipairs(pts) do if p.sky then open[#open + 1] = p end end
        if #open >= 40 then pts = open end
        if #pts < 12 then done(nil) return end
        local N = SK.Config.maxField or 256
        local span = N * CS
        -- slide an N x N window over the probes and keep the one with the most ground (water counts half)
        local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
        for _, p in ipairs(pts) do
            x0, y0, x1, y1 = math.min(x0, p.x), math.min(y0, p.y), math.max(x1, p.x), math.max(y1, p.y)
        end
        local best, bestScore
        local sx = math.max(STEP, (x1 - x0 - span) / 8)
        local sy = math.max(STEP, (y1 - y0 - span) / 8)
        for wx = x0 - STEP, math.max(x0 - STEP, x1 - span + STEP), sx do
            for wy = y0 - STEP, math.max(y0 - STEP, y1 - span + STEP), sy do
                local score = 0
                for _, p in ipairs(pts) do
                    if p.x >= wx and p.y >= wy and p.x < wx + span and p.y < wy + span then
                        score = score + (p.wet and 0.5 or 1)
                    end
                end
                if not bestScore or score > bestScore then best, bestScore = {wx, wy}, score end
                budget(st)
            end
        end
        -- tighten the window to the ground it really holds
        local bx0, by0, bx1, by1 = math.huge, math.huge, -math.huge, -math.huge
        local land = {}
        for _, p in ipairs(pts) do
            if p.x >= best[1] and p.y >= best[2] and p.x < best[1] + span and p.y < best[2] + span then
                bx0, by0 = math.min(bx0, p.x), math.min(by0, p.y)
                bx1, by1 = math.max(bx1, p.x), math.max(by1, p.y)
                if not p.wet then land[#land + 1] = p.z end
            end
        end
        table.sort(land)
        local oz = #land > 0 and land[math.floor(#land / 2) + 1] or baseZ
        local W = math.Clamp(math.ceil((bx1 - bx0 + STEP) / CS) + 2, 48, N)
        local H = math.Clamp(math.ceil((by1 - by0 + STEP) / CS) + 2, 48, N)
        local cx, cy = (bx0 + bx1) / 2, (by0 + by1) / 2
        done({ox = math.floor(cx - W * CS / 2), oy = math.floor(cy - H * CS / 2), oz = math.floor(oz), W = W, H = H})
    end)
end

-- how wide a field so many realms want (cells a side)
function SK.WantField(players)
    return math.Clamp(80 + players * 14, 96, SK.Config.maxField or 360)
end

-- pick the biggest open square on the map. players = how many factions will play
function SK.DetectField(players, done)
    if SK.Config.fieldMode ~= "open" then return detectWhole(done) end
    runJob("detect", function()
        local st = {t = SysTime()}
        local want = SK.WantField(players or 2)
        local list = candidates()
        -- also probe a coarse lattice over the map for big open ground
        for gx = -14000, 14000, 2000 do
            for gy = -14000, 14000, 2000 do
                for gz = 6000, -14000, -2000 do
                    local p = Vector(gx, gy, gz)
                    if util.IsInWorld(p) then
                        local tr = util.TraceLine({start = p, endpos = p - Vector(0, 0, 4000), mask = MASK_SOLID_BRUSHONLY})
                        if tr.Hit and not tr.StartSolid and tr.HitNormal.z > 0.8 then
                            list[#list + 1] = {x = tr.HitPos.x, y = tr.HitPos.y, z = tr.HitPos.z}
                        end
                        break
                    end
                end
                budget(st)
            end
        end
        -- quick look first: keep the dozen spots with the most flat ground around them
        local span = want * CS * 0.42
        for _, c in ipairs(list) do
            local n = 0
            for dy = -1, 1 do
                for dx = -1, 1 do
                    local g = groundAt(c.x + dx * span, c.y + dy * span, c.z + 40)
                    if g and g.HitNormal.z > 0.8 and math.abs(g.HitPos.z - c.z) < 300 then n = n + 1 end
                end
            end
            c.pre = n
            budget(st)
        end
        table.sort(list, function(a, b) return (a.pre or 0) > (b.pre or 0) end)
        for k = #list, 13, -1 do list[k] = nil end
        local best
        for _, N in ipairs({want, math.floor(want * 0.85), 96, 80, 64, 52}) do
            N = math.min(N, want)
            for _, c in ipairs(list) do
                local g = groundAt(c.x, c.y, c.z + 40)
                if g then
                    local z = g.HitPos.z
                    for _, off in ipairs({{0, 0}, {0.25, 0}, {-0.25, 0}, {0, 0.25}, {0, -0.25}}) do
                        local cx, cy = c.x + off[1] * N * CS, c.y + off[2] * N * CS
                        local frac, mean = scoreSquare(cx, cy, z, N, st)
                        local score = frac + N / 1000
                        if frac >= 0.8 and (not best or score > best.score) then
                            best = {score = score, cx = cx, cy = cy, z = mean, N = N}
                        end
                    end
                end
            end
            if best then break end
        end
        if not best then
            done(nil)
            return
        end
        local N = best.N
        local rect = {ox = math.floor(best.cx - N * CS / 2), oy = math.floor(best.cy - N * CS / 2), oz = math.floor(best.z), W = N, H = N}
        done(rect)
    end)
end

function SK.FieldBusy()
    return jobs.detect ~= nil or jobs.sample ~= nil
end
