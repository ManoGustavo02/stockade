-- Stockade: everything on the field that belongs to no realm, and what the realms get out of it. Day and
-- night, animals, free villages, doctors, small missions, and the ways to win that are not plain conquest.
-- Pure Lua, like the rest of core/: the simulator runs it too.
SK = SK or {}
local Match = SK.MatchMeta
local H = SK.OrderHandlers
local A = SK.ANIM

local floor, abs, sqrt, min, max = math.floor, math.abs, math.sqrt, math.min, math.max
local atan2 = math.atan2 or math.atan
local RectDist = SK.RectDist

local function d2(ax, ay, bx, by) return (ax - bx) ^ 2 + (ay - by) ^ 2 end
local SOLDIER = SK.IsSoldier

---------------------------------------------------------------- day and night

function Match:Night()
    if self.set.night == false then return 0 end
    return (SK.NightAt(self.t))
end

---------------------------------------------------------------- free villages

-- The heart is a hall nobody can break. Soldiers standing in the village with no defender left take it,
-- and with it every roof, the people under them and a little of everything the village makes.
SK.VILLAGE_TIME = 14
SK.VILLAGE_INCOME = {wood = 0.22, stone = 0.12, iron = 0.1, food = 0.26, gold = 0.06}      -- a second, while it is held

local PLAN = {
    -- what stands around the hall: type, corner from the corner of the hall
    {"house", -5, -1}, {"house", 6, 0}, {"house", -4, 5}, {"farm", 5, 5}, {"house", 1, -5},
}

local function roomy(M, x, y, r)
    local G = M.G
    local lo, hi, bad = math.huge, -math.huge, 0
    for yy = y - r, y + r do
        for xx = x - r, x + r do
            local i = G:Idx(xx, yy)
            if not i then return false end
            if G.ter[i] ~= 0 or (M.mainLand and not M.mainLand[i]) or (G.sky and not G.sky[i]) then bad = bad + 1 end
            lo, hi = min(lo, G.hz[i]), max(hi, G.hz[i])
        end
    end
    return bad <= r and hi - lo < 90
end

function Match:SpawnVillages()
    self.villages = {}
    if self.set.villages == false and self.set.victory ~= "dom" then return end
    local G = self.G
    local land = self.mainCount or G.W * G.H
    local want = max(self.set.victory == "dom" and 3 or 1, min(10, floor(land / 5200), floor(#self.factions * 0.8) + 1))
    for try = 1, 900 do
        if #self.villages >= want then break end
        local x, y = floor(10 + self.rng() * (G.W - 20)), floor(10 + self.rng() * (G.H - 20))
        local far = try > 700 and 22 or 30
        local ok = true
        for _, F in ipairs(self.factions) do
            if d2(F.start[1], F.start[2], x, y) < far * far then ok = false break end
        end
        for _, v in ipairs(self.villages) do if d2(v.x, v.y, x, y) < 26 * 26 then ok = false break end end
        if ok and roomy(self, x, y, 6) then self:AddVillage(x, y) end
    end
end

function Match:AddVillage(x, y)
    if not self:CanPlace(0, "hall", x - 2, y - 2, 0) then return end
    local h = self:AddBuilding(0, "hall", x - 2, y - 2, 0, true)
    local v = {id = h.id, x = x, y = y, f = 0, prog = 0, by = 0, blds = {h.id}, guards = {}}
    h.village = v.id
    for _, p in ipairs(PLAN) do
        for _, d in ipairs({{0, 0}, {1, 0}, {-1, 0}, {0, 1}, {0, -1}, {1, 1}, {-1, -1}}) do
            local bx, by = h.x + p[2] + d[1], h.y + p[3] + d[2]
            if self:CanPlace(0, p[1], bx, by, 0) then
                local b = self:AddBuilding(0, p[1], bx, by, 0, true)
                b.village = v.id
                v.blds[#v.blds + 1] = b.id
                break
            end
        end
    end
    self.villages[#self.villages + 1] = v
    self:Garrison(v, 5)
    return v
end

function Match:Garrison(v, n)
    local cost = self:Cost(0, false)
    local taken = {}
    for k = 1, n do
        local a = k / n * math.pi * 2 + 0.7
        local i = self.G:NearestOpen(v.x + math.cos(a) * 3.6, v.y + 0.5 + math.sin(a) * 3.6, cost, 6, taken)
        if i then
            taken[i] = true
            local gx, gy = self.G:XY(i)
            local u = self:AddUnit(0, k % 5 < 2 and "archer" or "spearman", gx + 0.5, gy + 0.5)
            u.post = {gx + 0.5, gy + 0.5}
            u.yaw = a
            v.guards[#v.guards + 1] = u.id
        end
    end
end

function Match:VillageOf(b)
    for _, v in ipairs(self.villages or {}) do if v.id == b.village then return v end end
end

-- the whole village changes hands
function Match:TakeVillage(v, f)
    local F = self.factions[f]
    local first = v.f == 0
    local alive = {}
    for _, id in ipairs(v.blds) do
        local b = self.blds[id]
        if b then
            alive[#alive + 1] = id
            local O = self.factions[b.f]
            for hid in pairs(b.hands or {}) do local u = self.units[hid] if u then u.farm = nil u.ord = {} end end
            b.hands, b.q, b.rally = nil, {}, nil
            if O and b.done then O.cap = O.cap - self:RoomOf(b) end
            b.f = f
            if b.done then F.cap = F.cap + self:RoomOf(b) end
        end
    end
    v.blds = alive
    v.f, v.prog, v.by = f, 0, 0
    v.since = self.t
    self.linkDirty = true
    F.stats.villages = (F.stats.villages or 0) + 1
    if first and f ~= 0 then
        -- the villagers throw in their lot with whoever freed them
        local cost, taken = self:Cost(f, false), {}
        for _ = 1, 2 do
            local i = self.G:NearestOpen(v.x, v.y + 3, cost, 8, taken)
            if i then
                taken[i] = true
                local x, y = self.G:XY(i)
                self:AddUnit(f, "peasant", x + 0.5, y + 0.5)
            end
        end
    end
    self:Emit({"village", v.id, f})
end

function Match:VillageTick()
    if not self.villages then return end
    for _, v in ipairs(self.villages) do
        local side, n, guard, mixed = nil, 0, 0, false
        self:UnitsNear(v.x, v.y, SK.VILLAGE_R, function(u)
            if not SOLDIER(u.def) or u.def.beast then return end
            if u.f == v.f or (v.f ~= 0 and self:Allied(u.f, v.f)) then guard = guard + 1
            elseif u.f ~= 0 then
                if side and not self:Allied(side, u.f) then mixed = true end
                side = side or u.f
                n = n + 1
            end
        end)
        if side and not mixed and guard == 0 and not self:Peace() and self:Enemy(side, v.f) then
            if v.by ~= side and not self:Allied(v.by, side) then v.prog = 0 end
            v.by = side
            if v.prog == 0 and v.f ~= 0 then self:Emit({"alert", v.f, v.x, v.y, "v"}) end
            v.prog = v.prog + min(2.2, 0.8 + n * 0.2) / SK.VILLAGE_TIME
            if v.prog >= 1 then self:TakeVillage(v, side) end
        elseif v.prog > 0 and not (side and mixed) and (guard > 0 or not side) then
            v.prog = max(0, v.prog - (guard > 0 and 0.12 or 0.05))
            if v.prog == 0 then v.by = 0 end
        end
        local F = v.f ~= 0 and self.factions[v.f]
        if F and F.alive then
            for r, k in pairs(SK.VILLAGE_INCOME) do F.res[r] = F.res[r] + k end
        elseif v.f == 0 then
            -- left alone long enough, a free village finds new guards
            local left = 0
            for _, id in ipairs(v.guards) do if self.units[id] then left = left + 1 end end
            v.calm = (left < 3 and not side) and (v.calm or 0) + 1 or 0
            if v.calm > 150 then v.calm, v.guards = 0, {} self:Garrison(v, 5) end
        end
    end
end

---------------------------------------------------------------- animals

local WANT = {deer = 1 / 2600, wolf = 1 / 5200, bear = 1 / 15000}
local TOP = {deer = 16, wolf = 12, bear = 4}

-- a place in the woods, away from people
function Match:LairSpot(far)
    if not self.woods or (self.woodsAt or 0) < self.t then
        self.woodsAt = self.t + 60
        self.woods = {}
        for _, n in pairs(self.nodes) do if n.t == "tree" then self.woods[#self.woods + 1] = n end end
        table.sort(self.woods, function(a, b) return a.id < b.id end)
    end
    local W = self.woods
    if #W < 20 then return end
    for _ = 1, 24 do
        local n = W[floor(self.rng() * #W) + 1]
        local ok = true
        for _, F in ipairs(self.factions) do
            if F.alive and d2(F.start[1], F.start[2], n.x, n.y) < far * far then ok = false break end
        end
        if ok then self:UnitsNear(n.x, n.y, 11, function(u) if u.f ~= 0 then ok = false return true end end) end
        if ok then self:BldsNear(n.x, n.y, 9, function(b) if RectDist(n.x, n.y, b.x, b.y, b.w, b.h) < 9 then ok = false end end) end
        if ok then
            local i = self.G:NearestOpen(n.x, n.y, self:Cost(0, false), 4)
            if i then return self.G:XY(i) end
        end
    end
end

function Match:WildSpawn(t, n)
    local x, y = self:LairSpot(t == "deer" and 16 or 24)
    if not x then return end
    local cost, taken = self:Cost(0, false), {}
    local pack = {}
    for _ = 1, n do
        local i = self.G:NearestOpen(x, y, cost, 5, taken)
        if i then
            taken[i] = true
            local ux, uy = self.G:XY(i)
            local u = self:AddUnit(0, t, ux + 0.5, uy + 0.5)
            u.home, u.yaw, u.pack = {x + 0.5, y + 0.5}, self.rng() * 6.28, pack
            pack[#pack + 1] = u.id
        end
    end
end

function Match:WildTick()
    local lv = self.set.wild
    if lv == nil then lv = 1 elseif lv == true then lv = 1 elseif lv == false then lv = 0 end
    if lv <= 0 then return end
    local night = self:Night()
    local n = {deer = 0, wolf = 0, bear = 0}
    for _, u in pairs(self.units) do if u.f == 0 and n[u.t] then n[u.t] = n[u.t] + 1 end end
    local land = self.mainCount or self.G.N
    local more = lv >= 2 and 1.8 or 1
    for _, t in ipairs({"deer", "wolf", "bear"}) do
        local want = min(TOP[t] * more, max(t == "bear" and 0 or 2, land * WANT[t] * more))
        if t ~= "deer" then want = want * (0.7 + night * 0.8) end
        -- the first minutes are for settling in
        if t ~= "deer" and self.t < 120 then want = 0 end
        if n[t] < floor(want) then
            self:WildSpawn(t, t == "wolf" and 2 + floor(self.rng() * 2) or (t == "deer" and 1 + floor(self.rng() * 3) or 1))
        end
    end
    -- after dark the smell of a full larder carries far
    if night > 0.9 then
        local _, day = SK.NightAt(self.t)
        if self.raidDay ~= day and self.t % SK.CYCLE > SK.DAY + SK.DUSK + 12 then
            self.raidDay = day
            self:NightRaid(day, lv)
        end
    end
end

-- packs that set out for somebody's food: at most one to a realm, and never against the smallest ones
function Match:NightRaid(day, lv)
    local packs = {}
    for _, u in pairs(self.units) do
        if u.f == 0 and u.t ~= "deer" and u.pack and not u.raid and #u.ord == 0 then packs[u.pack] = true end
    end
    local list = {}
    for p in pairs(packs) do list[#list + 1] = p end
    table.sort(list, function(a, b) return a[1] < b[1] end)
    local hit = {}
    for _, p in ipairs(list) do
        local lead
        for _, id in ipairs(p) do lead = lead or self.units[id] end
        if lead and self.rng() < 0.55 + lv * 0.15 then
            local best, bd
            for _, b in pairs(self.blds) do
                local F = self.factions[b.f]
                if b.f ~= 0 and F and F.alive and not hit[b.f] and b.done and b.def.drop and b.def.drop.food and F.res.food >= 120 then
                    local d = d2(b.x, b.y, lead.x, lead.y) / (0.5 + min(2, F.res.food / 600))
                    if d < 80 * 80 and (not bd or d < bd) then best, bd = b, d end
                end
            end
            if best then
                hit[best.f] = true
                for _, id in ipairs(p) do
                    local u = self.units[id]
                    if u then
                        u.raid = true
                        u.ord, u.path = {{t = "steal", id = best.id}}, nil
                    end
                end
                self:Emit({"alert", best.f, best.x + best.w / 2, best.y + best.h / 2, "w"})
            end
        end
    end
end

-- to the larder, a bellyful, and back to the woods
function H.steal(M, u, o, dt)
    local b = M.blds[o.id]
    local F = b and M.factions[b.f]
    local done = not b or not F or (o.got or 0) >= 30 or F.res.food < 5 or M:Night() < 0.3
    -- people on the way are food too
    u.scan = (u.scan or 0) - dt
    if u.scan <= 0 then
        u.scan = 0.6
        local e = M:NearestEnemy(0, u.x, u.y, 3.2, "u", function(x) return not x.def.naval end)
        if e then table.insert(u.ord, 1, {t = "attack", id = e.id, auto = true, leash = 7, ox = u.x, oy = u.y}) u.path = nil return false end
    end
    if not done and RectDist(u.x, u.y, b.x, b.y, b.w, b.h) - u.def.radius > 0.5 then
        local r = M:MoveTo(u, {rect = {b.x, b.y, b.w, b.h}, r = 0.25, key = "st" .. b.id}, dt, false)
        if r ~= "fail" then return false end
        done = true          -- walls all the way round: nothing to eat here tonight
    end
    if done then
        u.raid = nil
        if u.home then u.ord[2] = {t = "move", x = u.home[1], y = u.home[2]} end
        return true
    end
    u.path = nil
    u.yaw = atan2(b.y + b.h / 2 - u.y, b.x + b.w / 2 - u.x)
    u.anim = A.attack
    local bite = min(F.res.food, dt * 2.2)
    F.res.food = F.res.food - bite
    o.got = (o.got or 0) + bite
    F.hurtAt, F.hurtX, F.hurtY, F.hurtBy = M.t, u.x, u.y, 0
    if (o.call or 0) < M.t then o.call = M.t + 2 M:CallGuard(b.f, u, u.x, u.y) end
    return false
end

-- what an animal does when nothing has been asked of it
function Match:BeastIdle(u, dt)
    u.anim = A.idle
    u.scan = (u.scan or 0) - dt
    if u.scan <= 0 then
        u.scan = 0.5 + self.rng() * 0.3
        if u.def.tame then
            -- deer: off at a run when someone comes close
            local e = self:NearestEnemy(0, u.x, u.y, 4.2, "u") or self:Scare(u)
            if e then
                local a = atan2(u.y - e.y, u.x - e.x) + (self.rng() - 0.5) * 1.1
                u.ord[1] = {t = "move", x = max(1, min(self.G.W - 2, u.x + math.cos(a) * 8)), y = max(1, min(self.G.H - 2, u.y + math.sin(a) * 8))}
                u.path = nil
                return
            end
        elseif not self:Peace() then
            local night = self:Night()
            local e = self:NearestEnemy(0, u.x, u.y, (u.t == "bear" and 3.6 or 4.6) + night * 2.6, "u", function(x)
                return not x.def.naval and self:LOS(u, x)
            end)
            if e then
                -- the pack goes together
                for _, id in ipairs(u.pack or {u.id}) do
                    local w = self.units[id]
                    if w and (#w.ord == 0 or w.ord[1].t == "move") then
                        w.ord = {{t = "attack", id = e.id, auto = true, leash = 11, ox = w.x, oy = w.y, home = true}}
                        w.path = nil
                    end
                end
                return
            end
        end
    end
    u.roam = (u.roam or self.rng() * 6) - dt
    if u.roam <= 0 and u.home then
        u.roam = 4 + self.rng() * 9
        local a, r = self.rng() * 6.28, 1.5 + self.rng() * 4
        local x, y = u.home[1] + math.cos(a) * r, u.home[2] + math.sin(a) * r
        local i = self.G:Idx(floor(x), floor(y))
        if i and (self:Cost(0, false)(i) or 9) <= 1 then u.ord[1] = {t = "move", x = x, y = y, stroll = true} end
    end
end

function Match:Scare(u)
    if u.hitAt and self.t - u.hitAt < 3 then return {x = u.x + self.rng() - 0.5, y = u.y + self.rng() - 0.5} end
end

-- the hunter's realm eats what falls
function Match:Carcass(u, killer)
    local F = killer and killer ~= 0 and self.factions[killer]
    if not F or not u.def.meat then return end
    F.res.food = F.res.food + u.def.meat
    F.stats.gathered.food = F.stats.gathered.food + u.def.meat
    F.stats.hunted = (F.stats.hunted or 0) + 1
    if u.t ~= "deer" then F.stats.beasts = (F.stats.beasts or 0) + 1 end
    self:Emit({"gain", F.i, "food", u.def.meat, u.x, u.y})
end

---------------------------------------------------------------- the guard turns out on its own

-- something of ours is being hit: idle soldiers nearby go and see to it, enough of them and no more, and walk
-- back to where they stood when it is over
function Match:CallGuard(f, src, x, y)
    if self.set.autodef == false or not src or self:Peace() then return end
    local F = self.factions[f]
    if not F or F.i == 0 or F.kind == "ai" and (F.brain and F.brain.attacking) then return end
    if (F.guardCall or 0) > self.t then return end
    F.guardCall = self.t + 1.5
    local foes = 0
    self:UnitsNear(src.x, src.y, 7, function(u) if self:Enemy(f, u.f) and not u.def.tame then foes = foes + max(1, u.def.pop) * (u.t == "bear" and 3 or 1) end end)
    local need = max(2, foes * 1.6 + 1)
    local list = {}
    self:UnitsNear(x, y, 17, function(u)
        if u.f == f and not u.wall and SOLDIER(u.def) and not u.def.onlyBuildings and not u.def.naval and u.def.class ~= "royal" then
            local o = u.ord[1]
            if not o then list[#list + 1] = u
            elseif o.guard then need = need - max(1, u.def.pop) end
        end
    end)
    table.sort(list, function(a, b) return d2(a.x, a.y, x, y) < d2(b.x, b.y, x, y) end)
    for _, u in ipairs(list) do
        if need <= 0 then break end
        need = need - max(1, u.def.pop)
        local o = src.kind == "u" and {t = "attack", id = src.id} or {t = "amove", x = x, y = y}
        o.auto, o.guard, o.home, o.ox, o.oy, o.leash = true, true, true, u.x, u.y, 26
        u.ord, u.path = {o}, nil
    end
end

---------------------------------------------------------------- doctors

function Match:HealRate(F) return 1 + self:Mod(F, "heal") end

function H.heal(M, u, o, dt)
    local e = M.units[o.id]
    if not e or e.hp >= e.maxhp or not M:Allied(u.f, e.f) or e.id == u.id then return true end
    if o.leash and o.ox and d2(u.x, u.y, o.ox, o.oy) > o.leash * o.leash then return true end
    local gap = sqrt(d2(u.x, u.y, e.x, e.y)) - u.def.radius - e.def.radius
    if gap > u.def.range then
        local r = M:MoveTo(u, {x = e.x, y = e.y, r = u.def.range + u.def.radius + e.def.radius - 0.1,
            key = "hl" .. e.id .. ":" .. floor(e.x) .. ":" .. floor(e.y)}, dt, false)
        return r == "fail"
    end
    u.path = nil
    u.yaw = atan2(e.y - u.y, e.x - u.x)
    u.anim = A.attack
    local F = M.factions[u.f]
    local add = min(e.maxhp - e.hp, u.def.heal * M:HealRate(F) * dt)
    e.hp = e.hp + add
    F.stats.healed = (F.stats.healed or 0) + add
    return false
end

function Match:DoctorIdle(u, dt)
    u.anim = A.idle
    u.scan = (u.scan or 0) - dt
    if u.scan > 0 then return end
    u.scan = 0.6
    local best, bs
    self:UnitsNear(u.x, u.y, 9, function(e)
        if e.id ~= u.id and e.hp < e.maxhp - 1 and self:Allied(u.f, e.f) and not e.def.naval and e.def.class ~= "siege" then
            -- the worst off first, and not all doctors at the same bed
            local s = e.hp / e.maxhp * 10 + sqrt(d2(u.x, u.y, e.x, e.y)) * 0.6 + ((e.medAt or -9) > self.t - 1 and e.med ~= u.id and 4 or 0)
            if not bs or s < bs then best, bs = e, s end
        end
    end)
    if best then
        best.med, best.medAt = u.id, self.t
        u.ord[1] = {t = "heal", id = best.id, auto = true, leash = 12, ox = u.x, oy = u.y, home = true}
        u.path = nil
    end
end

-- whoever rests beside an infirmary mends little by little
function Match:WardTick()
    for _, b in pairs(self.blds) do
        if b.done and b.def.ward and b.f ~= 0 then
            local k = 1.4 * self:HealRate(self.factions[b.f])
            self:UnitsNear(b.x + b.w / 2, b.y + b.h / 2, b.def.ward, function(u)
                if u.hp < u.maxhp and self:Allied(u.f, b.f) and u.def.class ~= "siege" and not u.def.naval and self.t - (u.hitAt or -9) > 4 then
                    u.hp = min(u.maxhp, u.hp + k)
                end
            end)
        end
    end
    -- the king mends beside his own keep
    if self.set.victory == "king" then
        for _, F in ipairs(self.factions) do
            local u = F.kingId and self.units[F.kingId]
            if u and u.hp < u.maxhp and self.t - (u.hitAt or -9) > 6 then u.hp = min(u.maxhp, u.hp + 1) end
        end
    end
end

---------------------------------------------------------------- the king's command

-- One of two always holds: "war" (they hit harder) or "guard" (they take less). It reaches his own soldiers around him.
function Match:KingTick()
    if self.set.victory ~= "king" then return end
    for _, F in ipairs(self.factions) do
        local k = F.kingId and self.units[F.kingId]
        if k then
            local cmd, t = k.cmd or "guard", self.t + 1.5
            self:UnitsNear(k.x, k.y, SK.KING_R, function(u)
                if u.f == F.i and SK.HearsKing(u.def) then u.led, u.ledT = cmd, t end
            end)
        end
    end
end

function Match:KingOrder(f, cmd)
    local F = self.factions[f]
    local k = F and F.kingId and self.units[F.kingId]
    if not k or (cmd ~= "war" and cmd ~= "guard") then return false end
    if (k.cmd or "guard") == cmd then return true end
    if self.t - (k.cmdAt or -99) < SK.KING_WAIT then return false end
    k.cmd, k.cmdAt = cmd, self.t
    self:KingTick()
    return true
end

---------------------------------------------------------------- missions

-- Three stand open at a time, one of each weight. What is done is counted from the realm's own tallies, from
-- the moment the mission was handed out.
local function bldCount(M, F, t)
    local n = 0
    for _, b in pairs(M.blds) do if b.f == F.i and b.done and (not t or b.t == t) and not b.def.wall and not b.def.line then n = n + 1 end end
    return n
end
local TALLY = {
    train = function(M, F) return F.stats.soldiers or 0 end,
    build = function(M, F) return F.stats.built end,
    house = function(M, F) return bldCount(M, F, "house") end,
    farm = function(M, F) return bldCount(M, F, "farm") end,
    tower = function(M, F) return bldCount(M, F, "tower") end,
    wood = function(M, F) return F.stats.gathered.wood end,
    stone = function(M, F) return F.stats.gathered.stone end,
    iron = function(M, F) return F.stats.gathered.iron end,
    food = function(M, F) return F.stats.gathered.food end,
    hunt = function(M, F) return F.stats.hunted or 0 end,
    beast = function(M, F) return F.stats.beasts or 0 end,
    chest = function(M, F) return F.stats.chests or 0 end,
    tech = function(M, F) return F.stats.techs end,
    village = function(M, F) return F.stats.villages or 0 end,
    kill = function(M, F) return F.stats.kills end,
    raze = function(M, F) return F.stats.razed end,
    gold = function(M, F) return F.stats.gathered.gold end,
    raid = function(M, F) return F.stats.raided or 0 end,
}
-- kind, how many (from, to), and when it may come up at all
SK.Missions = {
    {   {"train", 3, 5}, {"build", 2, 3}, {"house", 1, 2, more = true}, {"wood", 150, 250}, {"food", 120, 200}, {"farm", 1, 2, more = true},
        {"hunt", 1, 2, wild = true}, {"stone", 60, 100}},
    {   {"train", 10, 15}, {"build", 5, 7}, {"tower", 1, 2, more = true}, {"iron", 120, 200}, {"wood", 500, 800}, {"tech", 2, 3}, {"beast", 3, 5, wild = true},
        {"chest", 1, 2, chests = true}, {"kill", 5, 8, war = true}, {"gold", 60, 100}},
    {   {"train", 30, 40}, {"village", 1, 2, villages = true}, {"kill", 25, 40, war = true}, {"raze", 4, 8, war = true}, {"food", 1800, 2600},
        {"iron", 700, 1000}, {"beast", 8, 12, wild = true}, {"tech", 6, 8}, {"gold", 300, 500}, {"raid", 1, 2, carts = true}},
}
SK.MISSION_PAY = {80, 220, 600}
SK.MISSION_REST = {25, 45, 70}      -- seconds before the next one of the same weight

function Match:NewMission(F, w)
    local list = {}
    local set = self.set
    for _, k in ipairs(SK.Missions[w]) do
        local ok = not (k.wild and (set.wild == 0 or set.wild == false)) and not (k.chests and set.chests == false)
            and not (k.villages and #(self.villages or {}) == 0) and not (k.war and set.victory == "colony")
            and not (k.carts and set.caravans == false)
        for _, o in pairs(F.missions) do if o.kind == k[1] then ok = false end end
        -- no asking for towers the rules would not let the realm raise
        if k[1] == "tower" then
            local n, cap = self:Towers(F.i)
            if cap and n + k[3] > cap then ok = false end
        end
        if F.lastMission and F.lastMission[w] == k[1] then ok = false end
        if ok then list[#list + 1] = k end
    end
    if #list == 0 then return end
    local k = list[floor(self.rng() * #list) + 1]
    local n = k[2] + floor(self.rng() * (k[3] - k[2] + 1))
    if n >= 50 then n = floor(n / 10) * 10 end
    -- paid in two materials, what the realm has least of among them
    local rs = {"wood", "stone", "iron", "food"}
    table.sort(rs, function(a, b) if F.res[a] ~= F.res[b] then return F.res[a] < F.res[b] end return a < b end)
    local total = floor(SK.MISSION_PAY[w] * (0.85 + self.rng() * 0.3) / 10) * 10
    local r2 = rs[2 + floor(self.rng() * 2)]
    local pay = {[rs[1]] = floor(total * 0.6 / 5) * 5, [r2] = floor(total * 0.4 / 5) * 5}
    if w > 1 then pay.gold = w == 2 and 20 or 60 end
    F.missions[w] = {w = w, kind = k[1], n = n, base = TALLY[k[1]](self, F), have = 0, pay = pay, at = self.t}
    F.lastMission = F.lastMission or {}
    F.lastMission[w] = k[1]
end

function Match:MissionTick()
    if self.set.missions == false then return end
    for _, F in ipairs(self.factions) do
        if F.alive and F.kind == "human" then
            if not F.missions then F.missions, F.missionAt = {}, {15, 90, 240} end
            for w = 1, 3 do
                local m = F.missions[w]
                if m then
                    m.have = max(m.have, min(m.n, floor(TALLY[m.kind](self, F) - m.base)))
                    if m.have >= m.n then
                        for r, v in pairs(m.pay) do F.res[r] = F.res[r] + v end
                        F.stats.missions = (F.stats.missions or 0) + 1
                        self:Emit({"mission", F.i, w, m.kind, m.n, m.pay})
                        F.missions[w] = nil
                        F.missionAt[w] = self.t + SK.MISSION_REST[w]
                    end
                elseif self.t >= F.missionAt[w] then
                    self:NewMission(F, w)
                    F.missionAt[w] = self.t + 20
                end
            end
        end
    end
end

---------------------------------------------------------------- the other ways to win

-- points of a side: its realms' together
function Match:SidePoints(F, key)
    local n = 0
    for _, X in ipairs(self.factions) do if X.i == F.i or self:Allied(F.i, X.i) then n = n + (X[key] or 0) end end
    return n
end

function Match:Declare(F)
    self.over = true
    self.winners = {}
    for _, X in ipairs(self.factions) do if X.alive and (X.i == F.i or self:Allied(F.i, X.i)) then self.winners[#self.winners + 1] = X.i end end
    self:Emit({"over"})
end

-- once a second
function Match:ModeTick()
    if self.over then return end
    local mode = self.set.victory
    if mode == "dom" then
        for _, v in ipairs(self.villages or {}) do
            local F = v.f ~= 0 and self.factions[v.f]
            if F and F.alive then F.points = (F.points or 0) + 1 end
        end
        for _, F in ipairs(self.factions) do
            if F.alive and self:SidePoints(F, "points") >= SK.DOM_GOAL then return self:Declare(F) end
        end
    elseif mode == "time" then
        if self.tick % 50 == 0 or self.t >= (self.set.minutes or 30) * 60 then
            for _, F in ipairs(self.factions) do F.points = F.alive and self:Score(F) or 0 end
        end
        if self.t >= (self.set.minutes or 30) * 60 then
            local best, bp
            for _, F in ipairs(self.factions) do
                local p = F.alive and self:SidePoints(F, "points") or -1
                if not bp or p > bp then best, bp = F, p end
            end
            if best then self:Declare(best) end
        end
    end
end

---------------------------------------------------------------- woods come back

-- Where trees still stand, new ones come up beside them; the more was cut, the sooner.
function Match:WoodsTick()
    if self.t < (self.woodAt or 60) then return end
    local W = self.woods
    if not self.woodN then
        self.woodN = 0
        for _, n in pairs(self.nodes) do if n.t == "tree" then self.woodN = self.woodN + 1 end end
    end
    self.woodAt = self.t + 7
    if not W or #W == 0 then self:LairSpot(0) W = self.woods end
    if not W or #W == 0 or #W > self.woodN * 0.93 then return end
    local G = self.G
    for _ = 1, 12 do
        local n = W[floor(self.rng() * #W) + 1]
        if self.nodes[n.id] then
            local x, y = n.x + floor(self.rng() * 5) - 2, n.y + floor(self.rng() * 5) - 2
            local i = G:Idx(x, y)
            if i and G.ter[i] == 0 and G.occ[i] == 0 and (not G.soft or G.soft[i] or not next(G.soft)) then
                local ok, near = true, 0
                self:BldsNear(x, y, 4, function(b) if RectDist(x + 0.5, y + 0.5, b.x, b.y, b.w, b.h) < 3 then ok = false end end)
                self:UnitsNear(x + 0.5, y + 0.5, 1.2, function() ok = false return true end)
                for dy = -1, 1 do for dx = -1, 1 do local j = G:Idx(x + dx, y + dy) if not j or G.occ[j] ~= 0 then near = near + 1 end end end
                if ok and near <= 3 then
                    self:AddSprout("tree", x, y, {id = 0}, {amt = 100, grow = 80})
                    return
                end
            end
        end
    end
end

---------------------------------------------------------------- all of it, spread over the ticks of a second

function Match:WildStep()
    local k = self.tick % 10
    if k == 1 then self:Safe(self.VillageTick)
    elseif k == 2 then self:Safe(self.WildTick)
    elseif k == 3 then self:Safe(self.WardTick)
    elseif k == 4 then self:Safe(self.MissionTick)
    elseif k == 5 then self:Safe(self.ModeTick)
    elseif k == 6 then self:Safe(self.WoodsTick)
    elseif k == 7 then self:Safe(self.KingTick) end
end
