-- Stockade: computer lords. Plays with the same rules and the same orders a player has.
SK = SK or {}
local Match = SK.MatchMeta

local floor, abs, sqrt, min, max = math.floor, math.abs, math.sqrt, math.min, math.max
local atan2 = math.atan2 or math.atan
local RectDist = SK.RectDist

SK.AIParams = {
    -- walls: what the ring is made of, "wallAt" when it starts, "arc" how much of it (1 = all the way round)
    -- wit: reads the enemy army and answers it, pulls archers back, raids, saves its peasants
    -- rest: seconds a realm is left alone after somebody marched on it; long: how long one attack may last;
    -- most: the biggest wave; share: how many realms may be at the same victim at once
    easy = {rest = 420, long = 130, most = 12, share = 1, think = 2.5, gmul = 0.85, peasants = 16, wave = 6, first = 1020, farms = 4, towers = 1, walls = "palisade", wallAt = 540, arc = 0.5,
        builds = 1, wit = 0, techs = 4, medics = 0, mix = {spearman = 4, swordsman = 2, archer = 3, knight = 0, ram = 0, catapult = 0}, reserve = 150},
    normal = {rest = 260, long = 240, most = 26, share = 1, think = 1.4, gmul = 1.0, peasants = 26, wave = 11, first = 600, farms = 7, towers = 3, walls = "palisade", wallAt = 270, arc = 1,
        builds = 1, wit = 1, techs = 15, medics = 1, mix = {spearman = 3, swordsman = 3, archer = 3, knight = 1, ram = 1, catapult = 1}, reserve = 90},
    hard = {rest = 130, long = 420, most = 60, share = 2, think = 1.0, gmul = 1.0, peasants = 32, wave = 15, first = 480, farms = 9, towers = 4, walls = "palisade", wallAt = 220, arc = 1, stone = 900,
        builds = 2, wit = 2, techs = 31, medics = 2, mix = {spearman = 3, swordsman = 3, archer = 3, knight = 2, ram = 1, catapult = 1, musketeer = 2, cannon = 1}, reserve = 80},
    brutal = {rest = 45, long = 900, most = 200, share = 4, think = 0.8, gmul = 1.25, peasants = 38, wave = 18, first = 420, farms = 11, towers = 6, walls = "wall", wallAt = 200, arc = 1,
        builds = 3, wit = 3, techs = 31, medics = 3, mix = {spearman = 3, swordsman = 4, archer = 3, knight = 3, ram = 1, catapult = 1, musketeer = 3, cannon = 1}, reserve = 60},
}

local TECH_ORDER = {"wheelbarrow", "axe", "plough", "picks", "forging", "fletching", "mail", "saw", "shaft", "barding",
    "rotation", "forging2", "shields", "nursery", "plate", "prospect", "masonry", "openfield", "medicine", "gunpowder", "arrowslits",
    "nets", "coinage", "levy", "longbow", "horseshoes", "ironram", "guild", "steel"}

local function dist(ax, ay, bx, by) return sqrt((ax - bx) ^ 2 + (ay - by) ^ 2) end

function Match:AISetup(F)
    local P = SK.AIParams[F.ai] or SK.AIParams.normal
    F.gmul = P.gmul
    -- the table decides how eager the computers are
    local pace = ({[0] = 1.7, 1, 0.6})[self.set.pace or 1] or 1
    F.brain = {t = self.rng() * P.think, P = P, attacking = false, waveSize = P.wave, nextWave = P.first * pace, rest = P.rest * pace,
        ring = nil, ringK = 1, ringCells = {}, gates = 0}
end

function Match:AIThinkAll(dt)
    for _, F in ipairs(self.factions) do
        if F.kind == "ai" and F.alive then
            if not F.brain then self:AISetup(F) end
            local B = F.brain
            B.t = B.t - dt
            if B.t <= 0 then
                B.t = B.P.think
                self:AIThink(F, B)
            end
        end
    end
end

---------------------------------------------------------------- census

function Match:AICensus(F)
    local c = {peasants = {}, army = {}, byType = {}, bld = {}, bldAll = {}, building = 0, jobs = {}, idle = {},
        wood = {}, stone = {}, iron = {}, food = {}, gold = {}, wallmen = {}, carts = {}, builders = {}, medics = {}, keep = nil}
    for _, u in pairs(self.units) do
        if u.f == F.i then
            c.byType[u.t] = (c.byType[u.t] or 0) + 1
            if u.def.class == "worker" then
                c.peasants[#c.peasants + 1] = u
                local o = u.ord[1]
                if o and o.t == "drop" then o = u.ord[2] or o end
                local job = "idle"
                if o then
                    if o.t == "gather" then
                        local n = self.nodes[o.id]
                        local nt = n and n.t or o.nt
                        job = (nt == "tree" and "wood") or (nt == "berries" and "food") or nt or "wood"
                    elseif o.t == "farm" then job = "food"
                    elseif o.t == "build" or o.t == "clear" then job = "builders"
                    elseif o.t == "drop" then job = "idle"
                    else job = "other" end
                end
                u.job = job
                if c[job] then local l = c[job] l[#l + 1] = u end

            elseif u.def.heal then c.medics[#c.medics + 1] = u
            elseif u.def.trade then c.carts[#c.carts + 1] = u
            elseif u.wall or (u.ord[1] and u.ord[1].t == "mount") then c.wallmen[#c.wallmen + 1] = u
            elseif u.def.class ~= "royal" then c.army[#c.army + 1] = u end
        end
    end
    for _, b in pairs(self.blds) do
        if b.f == F.i then
            c.bldAll[b.t] = (c.bldAll[b.t] or 0) + 1
            if b.done then c.bld[b.t] = (c.bld[b.t] or 0) + 1 else c.building = c.building + 1 end
            if b.t == "keep" and (not c.keep or b.done) then c.keep = b end
        end
    end
    return c
end

---------------------------------------------------------------- placement

function Match:AIBase(F, c)
    local k = c.keep
    if k then return k.x + k.w / 2, k.y + k.h / 2 end
    if F.start then return F.start[1], F.start[2] end
    return self.G.W / 2, self.G.H / 2
end

-- find a spot for building t near (ax, ay)
function Match:AISpot(F, t, ax, ay, r0, r1, margin)
    local G = self.G
    local B = F.brain
    local w, h = SK.Footprint(t, 0)
    local cands = {}
    for r = r0, r1 do
        for dy = -r, r do
            for dx = -r, r do
                if max(abs(dx), abs(dy)) == r then
                    local x, y = floor(ax + dx - w / 2), floor(ay + dy - h / 2)
                    if self:CanPlace(F.i, t, x, y, 0) then
                        local ok = true
                        -- keep lanes free around the footprint
                        if margin > 0 then
                            for yy = y - margin, y + h - 1 + margin do
                                for xx = x - margin, x + w - 1 + margin do
                                    local i = G:Idx(xx, yy)
                                    if not i then ok = false break end
                                    local o = G.occ[i]
                                    if o ~= 0 then
                                        local e = self.ents[o]
                                        if not (e and e.kind == "b" and e.def.farm and SK.Buildings[t].farm) then ok = false break end
                                    end
                                    if SK.Solid(G.ter[i]) then ok = false break end
                                end
                                if not ok then break end
                            end
                        end
                        -- never on the planned wall ring
                        if ok and B.ringCells then
                            for yy = y - 1, y + h do
                                for xx = x - 1, x + w do
                                    local i = G:Idx(xx, yy)
                                    if i and B.ringCells[i] then ok = false break end
                                end
                                if not ok then break end
                            end
                        end
                        if ok then cands[#cands + 1] = {x, y} end
                    end
                end
            end
        end
        if #cands >= 4 then break end
    end
    if #cands == 0 then return nil end
    local pick = cands[floor(self.rng() * min(#cands, 4)) + 1]
    return pick[1], pick[2]
end

function Match:AIBuilders(F, c, n, x, y)
    local pool = {}
    for _, u in ipairs(c.idle) do pool[#pool + 1] = u end
    for _, u in ipairs(c.wood) do pool[#pool + 1] = u end
    for _, u in ipairs(c.stone) do pool[#pool + 1] = u end
    for _, u in ipairs(c.iron) do pool[#pool + 1] = u end
    table.sort(pool, function(a, b) return dist(a.x, a.y, x, y) < dist(b.x, b.y, x, y) end)
    local out = {}
    for k = 1, min(n, #pool) do
        out[#out + 1] = pool[k].id
        pool[k].job = "builders"
    end
    return out
end

function Match:AIPlace(F, c, t, ax, ay, r0, r1, margin, nb)
    local def = SK.Buildings[t]
    if not self:CanAfford(F, def.cost) then return false end
    local x, y = self:AISpot(F, t, ax, ay, r0, r1, margin)
    if not x then return false end
    local w, h = SK.Footprint(t, 0)
    local ids = self:AIBuilders(F, c, nb or 2, x + w / 2, y + h / 2)
    if #ids == 0 then return false end
    -- builders go back to what they were doing afterwards
    local b = self:PlaceBuilding(F.i, t, x, y, 0, nil)
    if not b then return false end
    for _, id in ipairs(ids) do
        local u = self.units[id]
        local old = u.ord[1]
        if old and old.t == "drop" then old = u.ord[2] end
        self:ReleaseFarm(u)
        u.ord = {{t = "build", id = b.id}}
        if old and old.t == "gather" then u.ord[2] = {t = "gather", id = old.id, nt = old.nt, lx = old.lx, ly = old.ly} end
        u.path = nil
    end
    return true
end

---------------------------------------------------------------- economy

local function nodeType(res)
    if res == "wood" then return "tree" end
    if res == "food" then return "berries" end
    return res
end

-- best node of a kind around our drop sites (scans the grid near each drop, not every node)
function Match:AINodeFor(F, res, x, y)
    local nt = nodeType(res)
    local G = self.G
    local best, bd
    for _, b in pairs(self.blds) do
        if b.f == F.i and b.done and b.def.drop and b.def.drop[res] then
            local cx, cy = floor(b.x + b.w / 2), floor(b.y + b.h / 2)
            local R = 12
            for yy = cy - R, cy + R do
                for xx = cx - R, cx + R do
                    local i = G:Idx(xx, yy)
                    if i then
                        local n = self.nodes[G.occ[i]]
                        if n and n.t == nt then
                            local dd = RectDist(n.x + 0.5, n.y + 0.5, b.x, b.y, b.w, b.h)
                            local d = dd * 2 + dist(n.x, n.y, x, y) * 0.3 + n.users * 3
                            if not bd or d < bd then best, bd = n, d end
                        end
                    end
                end
            end
        end
    end
    return best, bd
end

function Match:AIWants(F, c, B)
    local n = #c.peasants
    local rest = n - #c.builders
    local t = self.t
    local w = {}
    if t < 300 then
        w.food = floor(rest * 0.4 + 0.5) w.stone = floor(rest * 0.08) w.iron = 0
    else
        w.food = max(floor(rest * 0.36 + 0.5), min(c.bld.farm or 0, rest)) w.stone = floor(rest * 0.1 + 0.5) w.iron = floor(rest * 0.16 + 0.5)
    end
    -- stop piling up what we do not spend
    if F.res.stone > 350 then w.stone = min(w.stone, 1) end
    if F.res.iron > 400 then w.iron = min(w.iron, 1) end
    if F.res.food > 700 and t > 300 then w.food = min(w.food, (c.bld.farm or 0)) end
    -- gold for the better crafts, once there are hands to spare
    w.gold = (n >= 16 and t > 480 and F.ai ~= "easy" and F.res.gold < 350) and max(1, floor(rest * 0.08 + 0.5)) or 0
    w.wood = max(0, rest - w.food - w.stone - w.iron - w.gold)
    return w
end

local JOBS = {"wood", "food", "stone", "iron", "gold"}

function Match:AIEconomy(F, c, B)
    local wants = self:AIWants(F, c, B)
    local free = {}
    for _, u in ipairs(c.idle) do free[#free + 1] = u end
    -- take one or two from jobs with too many people
    for _, res in ipairs(JOBS) do
        local over = #c[res] - (wants[res] or 0)
        if over > 1 then
            local l = c[res]
            for k = #l, 1, -1 do
                if over <= 1 then break end
                local u = l[k]
                -- farmers stay on their fields
                if not (res == "food" and u.farm) then
                    table.remove(l, k)
                    free[#free + 1] = u
                    over = over - 1
                end
            end
        end
    end
    -- empty farms first
    for _, b in pairs(self.blds) do
        if #free == 0 then break end
        if b.f == F.i and b.def.farm and b.done and not self:FarmFull(b) then
            if #c.food < (wants.food or 0) + 1 then
                local u = table.remove(free, 1)
                self:Give(u, {t = "farm", id = b.id})
                c.food[#c.food + 1] = u
            end
        end
    end
    for _, u in ipairs(free) do
        local order = {}
        for _, res in ipairs(JOBS) do order[#order + 1] = {res, (wants[res] or 0) - #c[res]} end
        table.sort(order, function(a, b) return a[2] > b[2] end)
        for _, o in ipairs(order) do
            local res = o[1]
            local n = self:AINodeFor(F, res, u.x, u.y)
            if n then
                self:Give(u, {t = "gather", id = n.id})
                c[res][#c[res] + 1] = u
                break
            end
        end
    end
end

-- the node of a kind near (x, y) with the most of its kind around it
function Match:AICluster(nt, x, y, r)
    self.clusterCache = self.clusterCache or {}
    local ck = nt .. floor(x) .. ":" .. floor(y)
    local cc = self.clusterCache[ck]
    if cc and self.t - cc.t < 20 and (not cc.n or self.nodes[cc.n.id]) then return cc.n end
    local n = self:AIClusterScan(nt, x, y, r)
    self.clusterCache[ck] = {t = self.t, n = n}
    return n
end

function Match:AIClusterScan(nt, x, y, r)
    local list = {}
    local scan = function(n)
        if n.t == nt and (n.x - x) ^ 2 + (n.y - y) ^ 2 <= r * r then list[#list + 1] = n end
    end
    if r <= 40 then self:NodesNear(x, y, r, scan) else for _, n in pairs(self.nodes) do scan(n) end end
    if #list == 0 then return self:NearestNode(nt, x, y, r * 1.6) end
    local best, bs
    local step = max(1, floor(#list / 60))
    for k = 1, #list, step do
        local n = list[k]
        local cnt = 0
        for _, m in ipairs(list) do
            if abs(m.x - n.x) <= 3 and abs(m.y - n.y) <= 3 then cnt = cnt + 1 end
        end
        local score = cnt * 2 - dist(n.x, n.y, x, y) * 0.5
        if not bs or score > bs then best, bs = n, score end
    end
    return best
end

---------------------------------------------------------------- building plan

function Match:AIBuildPlan(F, c, B)
    local P = B.P
    local bx, by = self:AIBase(F, c)
    local n = #c.peasants
    local t = self.t
    local started = 0
    local maxStart = P.builds
    local function try(tp, r0, r1, margin, nb, ax, ay)
        if started >= maxStart then return false end
        if self:AIPlace(F, c, tp, ax or bx, ay or by, r0, r1, margin, nb)
            or (not ax and self:AIPlace(F, c, tp, bx, by, r1 + 1, r1 + 12, margin, nb)) then
            started = started + 1
            c.bldAll[tp] = (c.bldAll[tp] or 0) + 1
            return true
        end
        return false
    end
    -- lost the keep: build a new one if we can
    if not c.keep and n > 0 then
        try("keep", 0, 14, 1, math.min(n, 6))
        return
    end
    -- houses before we are capped
    local room = self:PopRoom(F)
    local cap = min(F.cap, self.set.popCap or 200)
    local houseBuilding = (c.bldAll.house or 0) - (c.bld.house or 0)
    if room < 4 + floor(n / 10) and cap < (self.set.popCap or 200) and houseBuilding < 1 + floor(n / 20) then
        -- with houses standing and wood to spare, a floor on top is quicker than a new roof
        local up
        if F.ai ~= "easy" and F.res.wood > 170 then
            for _, b in pairs(self.blds) do
                if b.f == F.i and b.t == "house" and b.done and #b.q == 0 and (b.lvl or 0) < ((F.res.stone > 200) and 2 or 1) then up = b break end
            end
        end
        if not up or self:UpgradeHouse(F.i, {up.id}) == 0 then try("house", 5, 13, 1, 1) end
    end
    -- drop sites next to the best patch of each resource, if none is close
    local camps = {lumbercamp = 0, minecamp = 0, mill = 0}
    for _, b in pairs(self.blds) do
        if b.f == F.i and camps[b.t] then
            -- a camp with nothing left around it is no camp: another one goes up farther out
            local left = b.t == "mill" and 9 or 0
            if left == 0 then
                self:NodesNear(b.x + 1.5, b.y + 1.5, 11, function(x) if b.def.drop[x.def.res] then left = left + 1 end end)
            end
            if left >= 4 or not b.done then camps[b.t] = camps[b.t] + 1 end
        end
    end
    local farOut = min(75, 28 + t / 22)
    local berriesHome = self:NearestNode("berries", bx, by, 20)
    for _, res in ipairs({"wood", "food", "stone", "iron", "gold"}) do
        local want = (res == "gold" and n >= 16 and t > 480 and F.ai ~= "easy") or (res == "wood") or (res == "food" and berriesHome and n >= 5) or (res == "stone" and n >= 9) or (res == "iron" and n >= 12)
        local campT = (res == "wood" and "lumbercamp") or (res == "food" and "mill") or "minecamp"
        local limit = (campT == "lumbercamp" and 1 + floor(t / 420)) or (campT == "minecamp" and 4) or 1
        if want and camps[campT] < limit then
            local nd = self:AICluster(nodeType(res), bx, by, farOut)
            if nd then
                -- any of our drop sites (built or not) near that patch already?
                local near = false
                for _, b in pairs(self.blds) do
                    if b.f == F.i and b.def.drop and b.def.drop[res] and RectDist(nd.x + 0.5, nd.y + 0.5, b.x, b.y, b.w, b.h) <= 9 then
                        near = true break
                    end
                end
                if not near then
                    -- stand the camp on the side of the patch that faces home
                    local ax, ay = nd.x + 0.5, nd.y + 0.5
                    local dl = dist(ax, ay, bx, by) + 0.001
                    ax, ay = ax + (bx - ax) / dl * 3, ay + (by - ay) / dl * 3
                    if try(campT, 0, 6, 1, 2, ax, ay) then camps[campT] = camps[campT] + 1 end
                end
            end
        end
    end
    -- food
    if (n >= 10 or (not berriesHome and n >= 4)) and (c.bldAll.mill or 0) == 0 then try("mill", 6, 12, 1, 1) end
    local farmsWanted = min(P.farms, max(berriesHome and 0 or 3, floor((n - 8) * 0.38)))
    if (c.bldAll.mill or 0) > 0 and (c.bldAll.farm or 0) < farmsWanted then
        local mill
        for _, b in pairs(self.blds) do if b.f == F.i and b.t == "mill" then mill = b break end end
        if mill then try("farm", 2, 8, 0, 1, mill.x + 1.5, mill.y + 1.5) end
    end
    -- hens beside the fields, and a hut on the bank if there is water near home
    if F.ai ~= "easy" and t > 260 and (c.bld.farm or 0) > (c.bldAll.coop or 0) and (c.bldAll.coop or 0) < 5 and F.res.wood > 160 and t > (B.coopAt or 0) then
        B.coopAt = t + 25
        for _, b in pairs(self.blds) do
            if b.f == F.i and b.t == "farm" and b.done and not b.village then
                if try("coop", 1, 5, 0, 1, b.x + b.w / 2, b.y + b.h / 2) then break end
            end
        end
    end
    if t > 200 and n >= 10 and (c.bldAll.fishery or 0) < 2 and t > (B.fishAt or 0) and F.res.wood > 150 then
        B.fishAt = t + 70
        local _, _, shores = self.G:Waters()
        local best, bd
        for k = 1, #shores, 3 do
            local s = shores[k]
            local d = dist(s[1], s[2], bx, by)
            if s[7] <= 1.5 and d < 30 and d > 6 and (not bd or d < bd) then best, bd = s, d end
        end
        if best then try("fishery", 0, 4, 0, 1, best[1] + 0.5, best[2] + 0.5) end
    end
    -- military buildings
    local order = {
        {"barracks", 10, 0}, {"range", 14, 200}, {"smithy", 16, 300}, {"stable", 18, 420},
        {"infirmary", 18, 500}, {"workshop", 20, 540}, {"market", 18, 620}, {"foundry", 22, 900},
    }
    for _, o in ipairs(order) do
        if (c.bldAll[o[1]] or 0) == 0 and n >= o[2] and t >= o[3] then
            local need = SK.Buildings[o[1]].need
            if (F.ai ~= "easy" or o[1] == "barracks" or o[1] == "range" or o[1] == "smithy") and (not need or F.techs[need]) then
                try(o[1], 7, 15, 1, 2)
            end
        end
    end
    -- a second barracks when rich
    if F.ai ~= "easy" and t > 640 and F.res.wood > 420 then
        if (c.bldAll.barracks or 0) < 2 then try("barracks", 8, 18, 1, 2)
        elseif (c.bldAll.range or 0) < 2 then try("range", 8, 18, 1, 2)
        elseif t > 900 and F.res.wood > 600 and (c.bldAll.stable or 0) < 2 then try("stable", 8, 18, 1, 2) end
    end
    -- towers
    -- the first one early, the rest as the stone allows
    if P.towers > 0 and t > 330 and (c.bldAll.tower or 0) < min(P.towers, 1 + floor((t - 330) / 200)) and F.res.stone > 170 then
        -- with a wall ring standing, towers go on the ring itself, between the gates, so they man it
        local onRing = false
        if B.ring and (B.ringK or 1) > 8 and self:CanAfford(F, SK.Buildings.tower.cost) then
            for _, k in ipairs({7, 19, 4, 10, 16, 22}) do
                local p = B.ring[k]
                if p and not onRing then
                    for _, d in ipairs({{-1, -1}, {0, -1}, {-1, 0}, {0, 0}}) do
                        local x, y = p[1] + d[1], p[2] + d[2]
                        if self:CanPlace(F.i, "tower", x, y, 0) then
                            local ids = self:AIBuilders(F, c, 2, x, y)
                            if self:PlaceBuilding(F.i, "tower", x, y, 0, ids) then onRing = true break end
                        end
                    end
                end
            end
        end
        if not onRing then
            local a = self.rng() * math.pi * 2
            try("tower", 8, 12, 1, 2, bx + math.cos(a) * 9, by + math.sin(a) * 9)
        end
    end
end

-- a ring of wall with two gates around the base. Every lord builds one: the easy one only the side that
-- faces the field, the others all the way round, and they mend what the enemy breaks.
function Match:AIWalls(F, c, B)
    local P = B.P
    if not P.walls or self.t < (P.wallAt or 300) or not c.keep or #c.peasants < 8 then return end
    local G = self.G
    local bx, by = self:AIBase(F, c)
    if not B.ring then
        local R = 13
        local pts = {}
        local steps = 24
        local cx, cy = G.W / 2, G.H / 2
        local toC = atan2(cy - by, cx - bx)
        for k = 0, steps - 1 do
            local a = toC + k / steps * math.pi * 2
            pts[#pts + 1] = {floor(bx + math.cos(a) * R), floor(by + math.sin(a) * R)}
        end
        B.ring = pts
        B.ringK = 1
        B.gateAt = {[1] = true, [13] = true}  -- facing the centre and the back
        -- half a ring: leave the stretches at the back open
        if (P.arc or 1) < 1 then
            B.skip = {}
            local half = floor(steps * P.arc / 2)
            for k = 1, steps do
                local off = min(k - 1, steps - k + 1)
                if off > half then B.skip[k] = true end
            end
            B.gates = 1
            B.gateDone = {[13] = true}
        end
        for k = 1, #pts do
            local a, b = pts[k], pts[k % #pts + 1]
            for _, cc in ipairs(SK.WallLine(a[1], a[2], b[1], b[2])) do
                local i = G:Idx(cc[1], cc[2])
                if i then B.ringCells[i] = true end
            end
        end
    end
    -- gates go up first, so the wall stretches stop at their sides
    if B.gates < 2 then
        B.gateDone = B.gateDone or {}
        for _, k in ipairs({1, 13}) do
            if not B.gateDone[k] then
                local p = B.ring[k]
                local q = B.ring[k % #B.ring + 1]
                local horiz = abs(q[1] - p[1]) >= abs(q[2] - p[2])
                local gt = (P.walls == "wall") and "sgate" or "pgate"
                local rot = horiz and 0 or 1
                local w, h = SK.Footprint(gt, rot)
                if not self:CanAfford(F, SK.Buildings[gt].cost) then return end
                local placed = false
                for _, d in ipairs({{0, 0}, {1, 0}, {-1, 0}, {0, 1}, {0, -1}}) do
                    local x, y = p[1] - floor(w / 2) + d[1], p[2] - floor(h / 2) + d[2]
                    if self:CanPlace(F.i, gt, x, y, rot) then
                        local ids = self:AIBuilders(F, c, 2, x, y)
                        if self:PlaceBuilding(F.i, gt, x, y, rot, ids) then placed = true break end
                    end
                end
                B.gateDone[k] = true
                B.gates = B.gates + 1
                -- no room for a gate: leave that stretch open
                if not placed then B.skip = B.skip or {} B.skip[k] = true B.skip[(k - 2) % #B.ring + 1] = true end
                return
            end
        end
    end
    if B.ringK > #B.ring then
        -- finished: walk the round again now and then and close whatever was knocked down
        if not B.mendAt then B.mendAt = self.t + 60 end
        if self.t < B.mendAt or B.attacked then return end
        B.mendAt = self.t + 60
        B.ringK = 1
        return
    end
    while B.ringK <= #B.ring and B.skip and B.skip[B.ringK] do B.ringK = B.ringK + 1 end
    if B.ringK > #B.ring then return end
    local wt = P.walls
    if P.stone and self.t > P.stone and F.res.stone > 320 then wt = "wall" end
    if wt == "wall" and F.res.stone < 120 then wt = "palisade" end
    local def = SK.Buildings[wt]
    -- one stretch at a time, skipping the gate stretches (filled later)
    local k = B.ringK
    local a, b = B.ring[k], B.ring[k % #B.ring + 1]
    local cells = SK.WallLine(a[1], a[2], b[1], b[2])
    local need = 0
    for _, cc in ipairs(cells) do if self:CanPlace(F.i, wt, cc[1], cc[2], 0) then need = need + 1 end end
    if need == 0 then B.ringK = k + 1 return end
    local each = def.cost[wt == "wall" and "stone" or "wood"] or 6
    if not self:CanAfford(F, def.cost, need + 2) or F.res[wt == "wall" and "stone" or "wood"] < B.P.reserve * 0.5 + need * each then return end
    local ids = self:AIBuilders(F, c, 3, a[1], a[2])
    if #ids == 0 then return end
    self:PlaceWall(F.i, wt, a[1], a[2], b[1], b[2], ids)
    for _, id in ipairs(ids) do
        local u = self.units[id]
        if u then u.ord[#u.ord + 1] = {t = "gather", id = (self:AINodeFor(F, "wood", u.x, u.y) or {}).id} end
    end
    B.ringK = k + 1
end

---------------------------------------------------------------- army

-- what the enemies around are made of decides what we train: spears against horses, horses against
-- archers, archers against slow infantry
function Match:AIMix(F, B)
    local P = B.P
    if B.mix and self.t < (B.mixAt or 0) then return B.mix end
    B.mixAt = self.t + 20
    local mix = {}
    for k, v in pairs(P.mix) do mix[k] = v end
    if (P.wit or 0) > 0 then
        local n = {cavalry = 0, archer = 0, infantry = 0, siege = 0}
        local all = 0
        for _, u in pairs(self.units) do
            if self:Enemy(F.i, u.f) and n[u.def.class] and dist(u.x, u.y, B.bx or u.x, B.by or u.y) < 70 then
                n[u.def.class] = n[u.def.class] + 1
                all = all + 1
            end
        end
        if all >= 4 then
            mix.spearman = mix.spearman + 6 * n.cavalry / all
            mix.knight = mix.knight + 4 * (n.archer + n.siege) / all
            mix.archer = mix.archer + 3 * n.infantry / all
            mix.swordsman = mix.swordsman + 2 * n.infantry / all
        end
        -- somebody's walls in the way: bring more to break them with
        local walls = 0
        for _, b in pairs(self.blds) do
            if b.def.wall and self:Enemy(F.i, b.f) then walls = walls + 1 if walls > 30 then break end end
        end
        if walls > 30 then mix.ram, mix.catapult = mix.ram + 1, mix.catapult + 1 end
        -- a neighbour who sits behind a wood of towers is pounded from afar, not stormed
        local towers = 0
        for _, b in pairs(self.blds) do
            if b.t == "tower" and b.done and self:Enemy(F.i, b.f) and dist(b.x, b.y, B.bx or b.x, B.by or b.y) < 90 then towers = towers + 1 end
        end
        B.siege = towers >= 5 and min(9, 3 + floor(towers / 3)) or 3
        if towers >= 5 then
            mix.catapult = mix.catapult + min(6, towers * 0.5)
            mix.cannon = (mix.cannon or 0) + min(4, towers * 0.35)
            mix.archer = mix.archer * 0.7
        end
    end
    B.mix = mix
    return mix
end

function Match:AITrain(F, c, B)
    local P = B.P
    local mix = self:AIMix(F, B)
    -- peasants
    if c.keep and c.keep.done then
        local queued = 0
        for _, it in ipairs(c.keep.q) do if it.k == "u" then queued = queued + 1 end end
        if #c.peasants + queued < P.peasants and queued < 2 then
            self:Train(F.i, c.keep.id, "peasant", 1)
        end
    end
    -- soldiers: keep a reserve for the economy early on
    local reserve = self.t < 300 and P.reserve * 2 or P.reserve
    local mixTotal = 0
    for _, v in pairs(mix) do mixTotal = mixTotal + v end
    local armyN = #c.army
    for _, b in pairs(self.blds) do
        if b.f == F.i and b.done and b.t == "infirmary" then
            if #b.q == 0 and #c.medics < min(P.medics or 0, 1 + floor(#c.army / 14)) and #c.army >= 6 then self:Train(F.i, b.id, "doctor", 1) end
        elseif b.f == F.i and b.done and b.def.trains and b.t ~= "keep" and #b.q < 2 then
            -- which of the units this building makes is most behind its share?
            local best, bgap
            for _, ut in ipairs(b.def.trains) do
                local share = (mix[ut] or 0) / max(1, mixTotal)
                if share > 0 then
                    local have = c.byType[ut] or 0
                    local gap = share * (armyN + 4) - have
                    if ut == "ram" then gap = min(gap, 3 - have) end
                    if ut == "catapult" or ut == "cannon" then gap = min(gap, (B.siege or 3) - have) end
                    if not bgap or gap > bgap then best, bgap = ut, gap end
                end
            end
            if best and bgap and bgap > -1 then
                local def = SK.Units[best]
                local ok = true
                for r, v in pairs(def.cost) do if F.res[r] < v + reserve then ok = false end end
                if ok then self:Train(F.i, b.id, best, 1) end
            end
        end
    end
end

function Match:AIResearch(F, c, B)
    local P = B.P
    local done = 0
    for _ in pairs(F.techs) do done = done + 1 end
    for _ in pairs(F.researching) do done = done + 1 end
    if done >= P.techs or self.t < 200 then return end
    for _, tech in ipairs(TECH_ORDER) do
        local d = SK.Techs[tech]
        if self:TechAvailable(F, tech) then
            local ok = true
            -- every couple of minutes a technology goes ahead even if it eats the reserve
            local slack = (self.t - (B.lastTech or 0) > 150) and 0 or P.reserve
            for r, v in pairs(d.cost) do if F.res[r] < v + slack then ok = false end end
            if ok then
                for _, b in pairs(self.blds) do
                    if b.f == F.i and b.done and b.t == d.at and #b.q == 0 then
                        if self:Research(F.i, b.id, tech) then B.lastTech = self.t return end
                    end
                end
            end
        end
    end
end

function Match:AIPickTarget(F)
    local bx, by = F.brain.bx or 0, F.brain.by or 0
    local best, bd
    -- who is worth marching on: close by, and not much stronger than anybody else
    local might = {}
    if (F.brain.P.wit or 0) > 0 then
        for _, u in pairs(self.units) do
            if u.def.class ~= "worker" then might[u.f] = (might[u.f] or 0) + u.def.pop end
        end
    end
    -- a realm that has just been through a fight is let be for a while, and not everyone falls on the same one
    local at = {}
    for _, X in ipairs(self.factions) do
        local v = X.i ~= F.i and X.alive and X.brain and X.brain.attacking and X.brain.victim
        if v then at[v] = (at[v] or 0) + 1 end
    end
    local function spared(v)
        local V = self.factions[v]
        return not V or (V.spareUntil or 0) > self.t or self:PaidOff(F, v) or (at[v] or 0) >= (F.brain.P.share or 1)
    end
    for _, b in pairs(self.blds) do
        if b.f ~= 0 and self:Enemy(F.i, b.f) and not b.def.wall and not b.def.hall and not b.def.line and not spared(b.f) then
            local d = dist(bx, by, b.x + b.w / 2, b.y + b.h / 2)
            if b.t == "keep" then d = d - 6 end
            d = d + min(40, (might[b.f] or 0) * 0.8)
            if not bd or d < bd then best, bd = b, d end
        end
    end
    if not best then
        for _, u in pairs(self.units) do
            if u.f ~= 0 and self:Enemy(F.i, u.f) and not spared(u.f) then
                local d = dist(bx, by, u.x, u.y)
                if not bd or d < bd then best, bd = u, d end
            end
        end
    end
    return best
end

-- peasants caught in a fight run for the keep and come back to work when it is over
function Match:AIShelter(F, c, B)
    if (B.P.wit or 0) < 1 or not c.keep then return end
    for _, u in ipairs(c.peasants) do
        local o = u.ord[1]
        if o and o.hide then
            if self.t > o.hide then table.remove(u.ord, 1) u.path = nil end
        else
            local foe = self:NearestEnemy(F.i, u.x, u.y, 3.2, "u", function(e) return e.def.class ~= "worker" and not e.def.passive end)
            if foe and not u.def.naval then
                -- away from the attacker, toward the walls of the keep
                local k = c.keep
                local a = atan2(u.y - k.y - 3, u.x - k.x - 3) + 2.4
                self:ReleaseFarm(u)
                table.insert(u.ord, 1, {t = "move", x = k.x + 3 + math.cos(a) * 4.6, y = k.y + 3 + math.sin(a) * 4.6, hide = self.t + 9})
                u.path = nil
            end
        end
    end
end

-- archers with an enemy in their face step back before the next arrow; the badly hurt leave the line
function Match:AIMicro(F, c, B)
    local wit = B.P.wit or 0
    if wit < 2 then return end
    for _, u in ipairs(c.army) do
        local o = u.ord[1]
        if o and o.t == "attack" then
            if u.def.class == "archer" and u.cd > 0.5 then
                local foe = self:NearestEnemy(F.i, u.x, u.y, 1.7, "u", function(e) return e.def.range < 1.5 and e.def.class ~= "worker" end)
                if foe then
                    local dx, dy = u.x - foe.x, u.y - foe.y
                    local l = sqrt(dx * dx + dy * dy) + 0.01
                    table.insert(u.ord, 1, {t = "move", x = u.x + dx / l * 2.6, y = u.y + dy / l * 2.6})
                    u.path = nil
                end
            elseif wit >= 3 and u.hp < u.maxhp * 0.22 and u.def.class ~= "siege" and not u.fled then
                u.fled = true
                self:Order(F.i, {u.id}, {t = "move", x = (B.bx or u.x), y = (B.by or u.y) + 4.5})
            end
        end
    end
end

-- a handful of horsemen ride round the fight and fall on the enemy's peasants
function Match:AIRaid(F, c, B)
    if (B.P.wit or 0) < 2 or self.t < 560 or self:Peace() or self.t < (B.raidAt or 0) then return end
    local riders = {}
    for _, u in ipairs(c.army) do
        if u.def.class == "cavalry" and (#u.ord == 0 or u.ord[1].t == "move") then riders[#riders + 1] = u.id end
    end
    if #riders < 3 then return end
    local best, bd
    for _, u in pairs(self.units) do
        if u.def.class == "worker" and self:Enemy(F.i, u.f) then
            local d = dist(u.x, u.y, B.bx or 0, B.by or 0)
            if not bd or d < bd then best, bd = u, d end
        end
    end
    if not best then return end
    B.raidAt = self.t + 110
    while #riders > 6 do table.remove(riders) end
    self:Order(F.i, riders, {t = "amove", x = best.x, y = best.y})
end

-- the lord's own command: with the upper hand around him he calls to strike, otherwise to hold
function Match:AIKing(F)
    local k = F.kingId and self.units[F.kingId]
    if not k then return end
    local ours, foes = 0, 0
    self:UnitsNear(k.x, k.y, SK.KING_R + 2, function(u)
        if not SK.IsSoldier(u.def) then return end
        if u.f == F.i then ours = ours + max(1, u.def.pop) elseif self:Enemy(F.i, u.f) then foes = foes + max(1, u.def.pop) end
    end)
    self:KingOrder(F.i, foes > 0 and ours >= foes * 1.2 and "war" or "guard")
end

function Match:AIArmy(F, c, B)
    local P = B.P
    local bx, by = self:AIBase(F, c)
    B.bx, B.by = bx, by
    local G = self.G
    -- how the line stands: horses and spears in a block, plenty of archers spread out against stones
    if not B.formAt or self.t > B.formAt then
        B.formAt = self.t + 45
        local foe = B.mix and B.mix.catapult and self.t > 900
        F.form = (foe and (c.byType.archer or 0) > #c.army * 0.4) and "loose" or "line"
    end
    -- staging point between the keep and the middle of the field
    local a = atan2(G.H / 2 - by, G.W / 2 - bx)
    local sx, sy = bx + math.cos(a) * 9, by + math.sin(a) * 9
    local ids = {}
    local armyPop = 0
    for _, u in ipairs(c.army) do ids[#ids + 1] = u.id armyPop = armyPop + u.def.pop end
    if self:Peace() then return end
    if (P.wit or 0) > 0 then self:AIKing(F) end
    -- defend: something hit us at home
    if F.hurtAt and self.t - F.hurtAt < 6 and F.hurtX and dist(F.hurtX, F.hurtY, bx, by) < 20 then
        local defenders = {}
        for _, u in ipairs(c.army) do
            if dist(u.x, u.y, bx, by) < 26 and not (u.ord[1] and u.ord[1].t == "attack") then defenders[#defenders + 1] = u.id end
        end
        if #defenders > 0 then self:Order(F.i, defenders, {t = "amove", x = F.hurtX, y = F.hurtY}) end
        B.defending = self.t
        -- the army is out and home is burning: if too few are left to hold it, everyone turns back
        if B.attacking and (P.wit or 0) > 0 and #defenders < 4 and dist(F.hurtX, F.hurtY, bx, by) < 14 then
            B.attacking = false
            B.nextWave = self.t + 70
            self:Order(F.i, ids, {t = "amove", x = F.hurtX, y = F.hurtY})
        end
        if not B.attacking then return end
    end
    if B.attacking then
        local tgt = self.ents[B.target or -1]
        if not tgt or not self:Enemy(F.i, tgt.f) then
            tgt = self:AIPickTarget(F)
            B.target = tgt and tgt.id
        end
        if tgt and tgt.f ~= 0 then B.victim = tgt.f end
        -- at the population limit there is no reason to come home: what falls is replaced at once
        local full = F.pop >= min(F.cap, self.set.popCap or 200) - 3
        if armyPop < B.startPop * 0.3 or not tgt or (self.t - (B.since or 0) > P.long and not (full and (P.wit or 0) >= 2)) then
            -- fall back home, try again later with more; and whoever stood it gets time to breathe
            B.attacking = false
            local V = B.victim and self.factions[B.victim]
            if V then V.spareUntil = max(V.spareUntil or 0, self.t + (B.rest or 120)) end
            B.victim = nil
            B.waveSize = min(P.most or 99, B.waveSize + 3)
            B.nextWave = self.t + (full and 25 or max(60, (B.rest or 120) * 0.6))
            self:Order(F.i, ids, {t = "move", x = sx, y = sy})
            return
        end
        local tx, ty = tgt.x + (tgt.w or 0) / 2, tgt.y + (tgt.h or 0) / 2
        local idle = {}
        for _, u in ipairs(c.army) do
            if #u.ord == 0 then
                if u.def.onlyBuildings then
                    local e = self:NearestEnemy(F.i, u.x, u.y, 60, "b")
                    if e then self:Give(u, {t = "attack", id = e.id}) end
                else
                    idle[#idle + 1] = u.id
                end
            end
        end
        if #idle > 0 then self:Order(F.i, idle, {t = "amove", x = tx, y = ty}) end
        return
    end
    -- the ranks are full: standing about would be a waste of them, whatever the size of the wave
    local full = F.pop >= min(self.set.popCap or 200, F.cap) - 3 and F.cap >= (self.set.popCap or 200) - 6
    if self:AIVillages(F, c, B, armyPop) then return end
    if (armyPop >= B.waveSize or (full and armyPop >= 12)) and self.t >= B.nextWave then
        local tgt = self:AIPickTarget(F)
        if tgt then
            B.attacking = true
            B.since = self.t
            B.victim = tgt.f
            B.target = tgt.id
            B.startPop = armyPop
            local tx, ty = tgt.x + (tgt.w or 0) / 2, tgt.y + (tgt.h or 0) / 2
            local inf = {}
            for _, u in ipairs(c.army) do
                if u.def.onlyBuildings then
                    self:Give(u, {t = "attack", id = tgt.kind == "b" and tgt.id or -1})
                else
                    inf[#inf + 1] = u.id
                end
            end
            self:Order(F.i, inf, {t = "amove", x = tx, y = ty})
            self:Emit({"aiwave", F.i, tx, ty})
            return
        end
    end
    -- an ally in trouble not too far away
    if (P.wit or 0) > 0 and armyPop >= 5 and F.team ~= 0 then
        for _, A in ipairs(self.factions) do
            if A.i ~= F.i and A.alive and self:Allied(F.i, A.i) and A.hurtAt and self.t - A.hurtAt < 5 and A.hurtX
                and dist(A.hurtX, A.hurtY, bx, by) < 70 and self.t > (B.helpAt or 0) then
                B.helpAt = self.t + 25
                self:Order(F.i, ids, {t = "amove", x = A.hurtX, y = A.hurtY})
                return
            end
        end
    end
    -- idle soldiers wait at the staging point
    local idle = {}
    for _, u in ipairs(c.army) do
        if #u.ord == 0 and dist(u.x, u.y, sx, sy) > 5 then idle[#idle + 1] = u.id end
    end
    if #idle > 0 then self:Order(F.i, idle, {t = "move", x = sx, y = sy}) end
end

-- a village worth having: a troop big enough marches in and stays until it is ours
function Match:AIVillages(F, c, B, armyPop)
    if not self.villages or #self.villages == 0 or self.t < 240 then return false end
    local dom = self.set.victory == "dom"
    local v = B.village and self:VillageOf({village = B.village})
    if v and (self:Allied(F.i, v.f) or self.t > (B.villageBy or 0)) then
        if not self:Allied(F.i, v.f) then B.villageAt = self.t + 150 end
        v, B.village = nil, nil
    end
    if not v and armyPop >= (dom and 6 or 8) and self.t >= (B.villageAt or 0) then
        local bd
        for _, w in ipairs(self.villages) do
            if not self:Allied(F.i, w.f) and not (w.f ~= 0 and self:Peace()) then
                local d = dist(w.x, w.y, B.bx, B.by)
                local held = 0
                self:UnitsNear(w.x, w.y, 9, function(u) if self:Enemy(F.i, u.f) and SK.IsSoldier(u.def) then held = held + max(1, u.def.pop) end end)
                -- a neighbour's village only when the wave is allowed to march anyway
                if (w.f == 0 or dom or self.t >= B.nextWave) and held * 1.3 < armyPop and d < (dom and 200 or 60 + self.t / 30) and (not bd or d < bd) then v, bd = w, d end
            end
        end
        if v then B.village, B.villageBy = v.id, self.t + 150 else B.villageAt = self.t + 20 end
    end
    if not v then return false end
    local ids, need = {}, dom and armyPop or max(9, armyPop * 0.6)
    for _, u in ipairs(c.army) do
        if need > 0 and not u.def.onlyBuildings and u.def.class ~= "siege" then
            need = need - u.def.pop
            local o = u.ord[1]
            if (not o or o.t == "move") and dist(u.x, u.y, v.x, v.y) > 4 then ids[#ids + 1] = u.id end
        end
    end
    if #ids > 0 then self:Order(F.i, ids, {t = "amove", x = v.x, y = v.y + 3}) end
    return true
end

-- full to the brim with peasants and purses: some of them make room for soldiers
function Match:AITrim(F, c, B)
    if (B.P.wit or 0) < 2 then return end
    local cap = self.set.popCap or 200
    if F.pop < cap - 2 or #c.peasants <= max(18, cap * 0.24) then return end
    for _, r in ipairs({"wood", "food", "iron"}) do if F.res[r] < 450 then return end end
    local u = c.idle[1] or c.wood[#c.wood]
    if u then self:KillUnit(u) F.stats.lost = F.stats.lost - 1 end
end

-- doctors walk behind the army
function Match:AIMedics(F, c, B)
    if #c.medics == 0 or #c.army == 0 then return end
    local x, y, n = 0, 0, 0
    for _, u in ipairs(c.army) do if u.def.class ~= "siege" then x, y, n = x + u.x, y + u.y, n + 1 end end
    if n == 0 then return end
    x, y = x / n, y / n
    for _, u in ipairs(c.medics) do
        if #u.ord == 0 and dist(u.x, u.y, x, y) > 6 then self:Give(u, {t = "move", x = x, y = y}) end
    end
end

-- old chests: one spare soldier (or, early on, a peasant) walks over to pry open the nearest one
function Match:AIChests(F, c, B)
    if not next(self.chests) then return end
    if (B.chestAt or 0) > self.t then return end
    B.chestAt = self.t + 4
    local bx, by = B.bx or (F.start and F.start[1]) or 0, B.by or (F.start and F.start[2]) or 0
    local reach = F.ai == "easy" and 24 or (F.ai == "hard" and 46 or 34)
    -- chests someone of ours is already heading for
    local claimed = {}
    for _, u in pairs(self.units) do
        local o = u.f == F.i and u.ord[1]
        if o and o.t == "open" then claimed[o.id] = true end
    end
    local best, bd
    for id, ch in pairs(self.chests) do
        local d = dist(ch.x, ch.y, bx, by)
        if not claimed[id] and d < reach and (not bd or d < bd) then best, bd = ch, d end
    end
    if not best then return end
    local pick, pd
    local pool = (#c.army > 0 and not B.attacking) and c.army or (#c.peasants >= 8 and c.idle or {})
    for _, u in ipairs(pool) do
        if not u.def.naval and u.def.class ~= "siege" and (#u.ord == 0 or (u.ord[1].t == "move")) then
            local d = dist(u.x, u.y, best.x, best.y)
            if not pd or d < pd then pick, pd = u, d end
        end
    end
    if pick then self:Give(pick, {t = "open", id = best.id}) end
end

-- what there is too much of is sold, what is missing is bought; and carts go out while the roads are quiet
function Match:AIMarket(F, c, B)
    if (c.bld.market or 0) == 0 or self.t < (B.dealAt or 0) then return end
    B.dealAt = self.t + 9
    local rich, poor
    for _, r in ipairs({"wood", "food", "stone", "iron"}) do
        if F.res[r] > 750 and (not rich or F.res[r] > F.res[rich]) then rich = r end
        if F.res[r] < 90 and (not poor or F.res[r] < F.res[poor]) then poor = r end
    end
    if rich and F.res.gold < 500 then self:Deal(F.i, rich, false, 1) end
    if poor and F.res.gold > 220 then self:Deal(F.i, poor, true, 1) end
    if #c.carts < (F.ai == "normal" and 1 or 3) and not B.defending and F.res.wood > 200 then
        for _, b in pairs(self.blds) do
            if b.f == F.i and b.t == "market" and b.done and #b.q == 0 then
                if self:CartPartner({f = F.i, x = b.x, y = b.y}) then self:Train(F.i, b.id, "cart", 1) end
                break
            end
        end
    end
end

-- a few archers live on the wall, on the side the enemy comes from
function Match:AIManWalls(F, c, B)
    if (B.P.wit or 0) < 1 or B.attacking or (c.bld.wall or 0) < 6 or #c.wallmen >= min(6, floor(#c.army / 4)) or self.t < (B.manAt or 0) then return end
    B.manAt = self.t + 12
    local man
    for _, u in ipairs(c.army) do if SK.MansWalls(u.def) and #u.ord == 0 then man = u break end end
    if not man then return end
    local taken = {}
    for _, u in ipairs(c.wallmen) do
        if u.wall then taken[u.wall] = true end
        for _, o in ipairs(u.ord) do if o.t == "mount" then taken[o.id] = true end end
    end
    local cx, cy = self.G.W / 2, self.G.H / 2
    local best, bs
    for _, b in pairs(self.blds) do
        if b.f == F.i and b.t == "wall" and b.done and not taken[b.id] then
            local s = dist(b.x, b.y, cx, cy)
            -- not all of them on one spot
            for id in pairs(taken) do
                local o = self.blds[id]
                if o and max(abs(o.x - b.x), abs(o.y - b.y)) < 3 then s = s + 12 end
            end
            if not bs or s < bs then best, bs = b, s end
        end
    end
    if best then self:ManWall(F.i, {man.id}, best) end
end

function Match:AIRepair(F, c, B)
    if F.ai == "easy" then return end
    for _, b in pairs(self.blds) do
        if b.f == F.i and b.done and b.hp < b.maxhp * 0.7 and not b.def.farm and self.t - (b.hitAt or -100) > 8 then
            local busy = false
            for _, u in ipairs(c.builders) do
                local o = u.ord[1]
                if o and o.id == b.id then busy = true break end
            end
            if not busy then
                local ids = self:AIBuilders(F, c, 1, b.x, b.y)
                for _, id in ipairs(ids) do
                    local u = self.units[id]
                    local old = u.ord[1]
                    u.ord = {{t = "build", id = b.id}}
                    if old and old.t == "gather" then u.ord[2] = old end
                end
                return
            end
        end
    end
end

-- unfinished foundations nobody works on get builders
function Match:AIFinish(F, c, B)
    for _, b in pairs(self.blds) do
        if b.f == F.i and not b.done then
            local busy = false
            -- whoever has it on his list counts, even if just now he is hiding or carrying something home
            for _, u in ipairs(c.peasants) do
                for _, o in ipairs(u.ord) do if o.t == "build" and o.id == b.id then busy = true break end end
                if busy then break end
            end
            -- a plot nobody could get a hammer to in two minutes (somebody's spears stand there) is given up
            if b.prog <= 0 then b.since = b.since or self.t end
            if b.prog <= 0 and self.t - b.since > 120 and b.t ~= "keep" then
                self:Refund(F, b.def.cost)
                self:RemoveBuilding(b, true)
                return
            end
            if not busy then
                local ids = self:AIBuilders(F, c, b.def.wall and 1 or 2, b.x, b.y)
                -- the pieces of a wall next to it are part of the same job
                local more = {}
                if b.def.wall then
                    self:BldsNear(b.x, b.y, 12, function(x)
                        if x.f == F.i and x.def.wall and not x.done and x.id ~= b.id then more[#more + 1] = x end
                    end)
                    table.sort(more, function(p, q)
                        local dp, dq = dist(p.x, p.y, b.x, b.y), dist(q.x, q.y, b.x, b.y)
                        if dp ~= dq then return dp < dq end
                        return p.id < q.id
                    end)
                end
                for _, id in ipairs(ids) do
                    local u = self.units[id]
                    local old = u.ord[1]
                    u.ord = {{t = "build", id = b.id}}
                    for k = 1, min(14, #more) do u.ord[#u.ord + 1] = {t = "build", id = more[k].id} end
                    if old and old.t == "gather" then u.ord[#u.ord + 1] = old end
                    u.path = nil
                end
                return
            end
        end
    end
end

function Match:AIThink(F, B)
    local c = self:AICensus(F)
    self:AIFinish(F, c, B)
    self:AIEconomy(F, c, B)
    self:AIBuildPlan(F, c, B)
    self:AIWalls(F, c, B)
    self:AITrain(F, c, B)
    self:AIResearch(F, c, B)
    self:AIArmy(F, c, B)
    self:AIShelter(F, c, B)
    self:AIMicro(F, c, B)
    self:AIRaid(F, c, B)
    self:AIChests(F, c, B)
    self:AIMarket(F, c, B)
    self:AIManWalls(F, c, B)
    self:AIRepair(F, c, B)
    self:AIMedics(F, c, B)
    self:AITrim(F, c, B)
end
