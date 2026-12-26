-- Stockade: one simulation step. Movement, work, combat, production, vision, victory.
SK = SK or {}
local Match = SK.MatchMeta

local floor, abs, sqrt, min, max = math.floor, math.abs, math.sqrt, math.min, math.max
local atan2 = math.atan2 or math.atan
local RectDist = SK.RectDist

SK.ANIM = {idle = 0, walk = 1, attack = 2, chop = 3, mine = 4, build = 5, farm = 6, carry = 7}
local A = SK.ANIM

local PATH_BUDGET = 14
local PATH_WORK = 9000        -- cells looked at in one step before the rest waits for the next one
local BUCKET = 3

---------------------------------------------------------------- helpers

local function dist(ax, ay, bx, by)
    local dx, dy = ax - bx, ay - by
    return sqrt(dx * dx + dy * dy)
end

-- distance between the edges of a unit and an entity
function Match:Gap(u, e)
    if e.kind == "u" then
        return dist(u.x, u.y, e.x, e.y) - u.def.radius - e.def.radius
    end
    return RectDist(u.x, u.y, e.x, e.y, e.w, e.h) - u.def.radius
end

-- can unit u see entity e (map walls and ground in between)? cached for half a second
function Match:LOS(u, e, eye)
    local c = u.los
    if c and c.id == e.id and c.t > self.t then return c.ok end
    local tx, ty = e.x, e.y
    if e.kind == "b" then
        tx = max(e.x, min(e.x + e.w - 0.01, u.x))
        ty = max(e.y, min(e.y + e.h - 0.01, u.y))
    end
    local arc = u.def.proj and SK.ShotArc(u.def.proj, dist(u.x, u.y, tx, ty)) or 0
    local ok = self.G:Sight(u.x, u.y, tx, ty, eye or (u.wall and 130) or 56, e.kind == "b" and 60 or (e.wall and 100) or 40, arc)
    u.los = {id = e.id, t = self.t + 0.5, ok = ok}
    return ok
end

function Match:Peace()
    return (self.set.peace or 0) * 60 > self.t
end

function Match:Carry(F)
    return SK.CARRY + self:Mod(F, "carry")
end

local function bkey(x, y) return floor(x / BUCKET) + floor(y / BUCKET) * 4096 end

function Match:BuildBuckets()
    local bk = {}
    for _, u in pairs(self.units) do
        local k = bkey(u.x, u.y)
        local l = bk[k]
        -- "one": everybody in this square is of the same realm, so its own people need not look there for foes
        if not l then l = {one = u.f} bk[k] = l elseif l.one ~= u.f then l.one = nil end
        l[#l + 1] = u
    end
    self.bk = bk
end

-- buildings by stretches of eight cells, told anew only when one goes up or comes down
local BB = 8
function Match:BldsNear(x, y, r, fn)
    if r > 40 then
        for _, b in pairs(self.blds) do fn(b) end
        return
    end
    local bk = self.bbk
    if not bk then
        bk = {}
        for _, b in pairs(self.blds) do
            local k = floor(b.x / BB) + floor(b.y / BB) * 4096
            local l = bk[k]
            if not l then l = {} bk[k] = l end
            l[#l + 1] = b
        end
        self.bbk = bk
    end
    -- filed under their corner: the widest is six cells
    for ky = floor((y - r - 6) / BB), floor((y + r) / BB) do
        for kx = floor((x - r - 6) / BB), floor((x + r) / BB) do
            local l = bk[kx + ky * 4096]
            if l then for k = 1, #l do fn(l[k]) end end
        end
    end
end

-- iterate units within r of (x, y)
function Match:UnitsNear(x, y, r, fn)
    local bk = self.bk
    if not bk then return end
    local x0, x1 = floor((x - r) / BUCKET), floor((x + r) / BUCKET)
    local y0, y1 = floor((y - r) / BUCKET), floor((y + r) / BUCKET)
    local r2 = r * r
    for by = y0, y1 do
        for bx = x0, x1 do
            local l = bk[bx + by * 4096]
            if l then
                for k = 1, #l do
                    local u = l[k]
                    local dx, dy = u.x - x, u.y - y
                    if dx * dx + dy * dy <= r2 and self.units[u.id] then
                        if fn(u) then return end
                    end
                end
            end
        end
    end
end

-- nearest enemy for f around (x, y). kinds: "u" units, "b" buildings, "any"
function Match:NearestEnemy(f, x, y, r, kinds, filter)
    local best, bd
    if kinds ~= "b" then
        local bk, units, r2 = self.bk, self.units, r * r
        if bk then
            local foes = {}
            for by = floor((y - r) / BUCKET), floor((y + r) / BUCKET) do
                for bx = floor((x - r) / BUCKET), floor((x + r) / BUCKET) do
                    local l = bk[bx + by * 4096]
                    local one = l and l.one
                    if one then
                        if foes[one] == nil then foes[one] = self:Enemy(f, one) and true or false end
                        if not foes[one] then l = nil end
                    end
                    if l then
                        for k = 1, #l do
                            local u = l[k]
                            local d = (u.x - x) ^ 2 + (u.y - y) ^ 2
                            -- deer are game, not foes: they are hunted when somebody says so
                            if d <= r2 and (not bd or d < bd) and not u.def.tame and not u.quiet and units[u.id] and self:Enemy(f, u.f) and (not filter or filter(u)) then
                                best, bd = u, d
                            end
                        end
                    end
                end
            end
        end
        if best or kinds == "u" then return best end
    end
    local foe = {}
    self:BldsNear(x, y, r, function(b)
        local e = foe[b.f]
        -- nobody sets about the roofs of a free village by himself
        if e == nil then e = b.f ~= 0 and self:Enemy(f, b.f) foe[b.f] = e end
        if e and not b.def.hall and not b.def.line then
            local d = RectDist(x, y, b.x, b.y, b.w, b.h)
            -- the filter may look for a clear line to it, so it is asked last
            if d <= r and (not bd or d * d < bd) and (not filter or filter(b)) then best, bd = b, d * d end
        end
    end)
    return best
end

function Match:NearestNode(t, x, y, r, crowd)
    local best, bd
    if r and r <= 40 then
        self:NodesNear(x, y, r, function(n)
            if n.t == t then
                local d = (n.x + 0.5 - x) ^ 2 + (n.y + 0.5 - y) ^ 2
                if d <= r * r then
                    if crowd then d = d + (n.users or 0) * 6 end
                    if not bd or d < bd then best, bd = n, d end
                end
            end
        end)
        return best
    end
    for _, n in pairs(self.nodes) do
        if n.t == t then
            local d = (n.x + 0.5 - x) ^ 2 + (n.y + 0.5 - y) ^ 2
            if (not r or d <= r * r) then
                if crowd then d = d + n.users * 6 end
                if not bd or d < bd then best, bd = n, d end
            end
        end
    end
    return best
end

function Match:NearestDrop(f, res, x, y)
    local best, bd
    for _, b in pairs(self.blds) do
        if b.f == f and b.done and b.def.drop and b.def.drop[res] then
            local d = RectDist(x, y, b.x, b.y, b.w, b.h)
            if not bd or d < bd then best, bd = b, d end
        end
    end
    return best, bd
end

---------------------------------------------------------------- movement

-- goal: {x, y, r} point (r = stop radius) or {rect = {x, y, w, h}, r}
-- returns "arrived", "moving", "fail" or "breach", entity
function Match:MoveTo(u, goal, dt, breach)
    local G = self.G
    local cost = self:UCost(u, breach)
    -- already there?
    if goal.rect then
        local rc = goal.rect
        if RectDist(u.x, u.y, rc[1], rc[2], rc[3], rc[4]) - u.def.radius <= goal.r + 0.02 then return "arrived" end
    elseif dist(u.x, u.y, goal.x, goal.y) <= (goal.r or 0.12) then
        return "arrived"
    end
    local key = goal.key
    if not u.path or u.pathKey ~= key then
        if (u.repathAt or 0) > self.t then
            -- thinking about the way: whatever he was doing, he is not doing it now
            if not u.moved then u.anim = A.idle end
            return "moving"
        end
        -- the same trip as last time (worker going back and forth): reuse the route
        local memo = u.memo and key and u.memo[key]
        if memo and math.abs(memo.sx - u.x) < 1.2 and math.abs(memo.sy - u.y) < 1.2
            and (goal.rect or (math.abs(memo.gx - goal.x) < 0.3 and math.abs(memo.gy - goal.y) < 0.3)) then
            local pts = {}
            for k = 1, #memo.pts do pts[k] = memo.pts[k] end
            u.path, u.pi, u.pathKey, u.fails = pts, 1, key, 0
        else
        if self.budget <= 0 then
            -- waiting for a turn to plan: stand still instead of walking on the spot
            if not u.moved then u.anim = A.idle end
            return "moving"
        end
        self.budget = self.budget - 1
        local ok = self:ComputePath(u, goal, cost)
        if not ok then
            u.fails = (u.fails or 0) + 1
            u.repathAt = self.t + 0.6
            if not u.moved then u.anim = A.idle end
            if u.fails >= 3 then u.fails = 0 return "fail" end
            return "moving"
        end
        u.pathKey = key
        u.fails = 0
        if key and u.def.class == "worker" and u.path and #u.path > 0 then
            u.memo = u.memo or {}
            local n = 0
            for k in pairs(u.memo) do n = n + 1 end
            if n >= 4 then u.memo = {} end
            u.memo[key] = {sx = u.x, sy = u.y, pts = u.path, gx = goal.x, gy = goal.y}
        end
        end
    end
    -- Walking but not getting anywhere (two people after the same spot push each other for ever): after a while
    -- that counts as not being able to get there, and whoever gave the order looks for something else.
    if u.wdKey ~= key or not u.wdX then
        u.wdKey, u.wdX, u.wdY, u.wdT = key, u.x, u.y, 0
    else
        u.wdT = u.wdT + dt
        if u.wdT >= 2.4 then
            local gone = dist(u.x, u.y, u.wdX, u.wdY)
            u.wdX, u.wdY, u.wdT = u.x, u.y, 0
            if gone < 0.4 then
                u.path, u.wdKey = nil, nil
                if u.memo and key then u.memo[key] = nil end
                return "fail"
            end
        end
    end
    local wp = u.path[u.pi]
    if not wp then
        u.path = nil
        if goal.rect then
            -- the path ended next to the target but we are still a hair away: nudge in
            local rc = goal.rect
            local cx = max(rc[1], min(u.x, rc[1] + rc[3]))
            local cy = max(rc[2], min(u.y, rc[2] + rc[4]))
            if dist(u.x, u.y, cx, cy) < 1.6 then return "arrived" end
        end
        u.fails = (u.fails or 0) + 1
        if u.fails >= 3 then u.fails = 0 return "fail" end
        return "moving"
    end
    local F = self.factions[u.f]
    local speed = u.def.speed
    if u.def.class == "worker" then speed = speed * (1 + self:Mod(F, "wspeed")) end
    if u.carry and u.carry.n > 0 then speed = speed * 0.92 end
    -- scrambling up a slope or a ledge
    local here = G:Idx(floor(u.x), floor(u.y))
    if here and G.ter[here] == 4 then speed = speed * 0.45 end
    -- marching in formation: keep the pace of the slowest, but a straggler far from its slot may hurry
    if goal.spd and goal.spd < speed then
        -- where the column should be by now; whoever is well behind that catches up at full pace
        local far = goal.x and dist(u.x, u.y, goal.x, goal.y) or 0
        local due = max(0, (goal.ref or 0) - goal.spd * (self.t - (goal.t0 or self.t)))
        if far <= due + 2.5 then speed = goal.spd end
    end
    if u.def.class == "cavalry" then speed = speed * (1 + self:Mod(F, "cavspeed")) end
    -- good stones underfoot
    if here and G.road[here] then speed = speed * SK.ROAD_SPEED end
    if u.laden then speed = speed * u.laden end
    local step = speed * dt
    local dx, dy = wp[1] - u.x, wp[2] - u.y
    local d = sqrt(dx * dx + dy * dy)
    local nx, ny
    if d <= step then
        nx, ny = wp[1], wp[2]
        u.pi = u.pi + 1
    else
        nx, ny = u.x + dx / d * step, u.y + dy / d * step
    end
    if d > 0.01 then u.yaw = atan2(dy, dx) end
    -- entering a new cell: is it still open?
    local ci = G:Idx(floor(u.x), floor(u.y))
    local ni = G:Idx(floor(nx), floor(ny))
    if not ni then u.path = nil return "fail" end
    if ni ~= ci then
        local c = self:UCost(u, false)(ni)
        if c == nil then
            local e = self.ents[G.blk[ni]]
            if breach and e and e.kind == "b" and (e.def.wall or e.def.gate) and self:Enemy(u.f, e.f) then
                return "breach", e
            end
            u.path = nil
            if u.memo and key then u.memo[key] = nil end
            u.repathAt = self.t + 0.3
            return "moving"
        end
    end
    u.x, u.y = nx, ny
    self:Unclip(u)
    u.anim = (u.carry and u.carry.n > 0) and A.carry or A.walk
    u.moved = true
    -- final waypoint for a point goal is the exact point
    if u.pi > #u.path and not goal.rect then
        u.path = nil
        if dist(u.x, u.y, goal.x, goal.y) <= max(goal.r or 0.12, 0.45) then return "arrived" end
    end
    return "moving"
end

function Match:ComputePath(u, goal, cost)
    local G = self.G
    local sx, sy = floor(u.x), floor(u.y)
    local goalFn, hx, hy, fx, fy
    if goal.rect then
        local rc = goal.rect
        local rr = goal.r + 0.75
        goalFn = function(x, y) return RectDist(x + 0.5, y + 0.5, rc[1], rc[2], rc[3], rc[4]) <= rr end
        hx, hy = floor(rc[1] + rc[3] / 2), floor(rc[2] + rc[4] / 2)
    else
        local gx, gy = floor(goal.x), floor(goal.y)
        local gi = G:Idx(gx, gy)
        if not gi then return false end
        if (cost(gi) or 9) > 1 then
            local j = G:NearestOpen(goal.x, goal.y, cost, 12)
            if not j then return false end
            gx, gy = G:XY(j)
            fx, fy = gx + 0.5, gy + 0.5
        else
            fx, fy = goal.x, goal.y
        end
        local rr = goal.r or 0
        if rr >= 1 then
            goalFn = function(x, y) return (x + 0.5 - goal.x) ^ 2 + (y + 0.5 - goal.y) ^ 2 <= rr * rr end
        else
            goalFn = function(x, y) return x == gx and y == gy end
        end
        hx, hy = gx, gy
    end
    -- A neighbour has just worked out the way there: walk it too, if both ends of it are in plain sight. An army of
    -- a hundred going one way costs a handful of searches instead of a hundred.
    local lane = nil
    if u.def.radius <= 0.5 and (goal.rect or (goal.r or 0) < 1) then
        local tx, ty = fx or hx, fy or hy
        if goal.rect then lane = "r" .. (goal.key or "") else lane = "p" .. floor(tx / 5) .. ":" .. floor(ty / 5) end
        lane = lane .. "|" .. floor(sx / 5) .. ":" .. floor(sy / 5) .. ":" .. u.f .. (u.def.class == "cavalry" and "h" or "") .. (cost == self:UCost(u, true) and "b" or "")
        local L = self.lanes and self.lanes[lane]
        if L and self.t - L.t < 1.5 and #L.pts > 1 then
            local rad = min(0.45, u.def.radius + 0.06)
            local a, z = L.pts[1], L.pts[#L.pts - 1]
            if G:LineClear(u.x, u.y, a[1], a[2], cost, rad) and (goal.rect or G:LineClear(z[1], z[2], tx, ty, cost, rad)) then
                local pts = {}
                for k = 1, #L.pts do pts[k] = L.pts[k] end
                if not goal.rect then pts[#pts] = {tx, ty, G:Idx(floor(tx), floor(ty))} end
                u.partial, u.path, u.pi = nil, pts, 1
                self.budget = self.budget + 0.75        -- hardly any work: most of the turn goes back into the pot
                return true
            end
        end
    end
    -- share paths between units starting near each other toward the same goal this tick
    local ck = (goal.key or "") .. ":" .. floor(sx / 3) .. ":" .. floor(sy / 3) .. ":" .. u.f
    local cached = self.pathCache[ck]
    local cells, partial
    if cached then
        cells, partial = cached[1], cached[2]
    else
        -- a place there was no way to a moment ago: that takes the whole field to find out, so it is remembered a while
        local nk = ck .. (u.def.class == "cavalry" and "h" or "") .. ":" .. hx .. ":" .. hy
        local no = self.noway and self.noway[nk]
        if no and self.t - no.t < 4 then cells, partial = no.cells, true
        else
            cells, partial = G:FindPath(sx, sy, cost, goalFn, hx, hy, G.N)
            if not cells then return false end
            if partial then
                self.noway = self.noway or {}
                self.noway[nk] = {t = self.t, cells = cells}
            end
        end
        self.pathCache[ck] = {cells, partial}
    end
    u.partial = partial or nil      -- this is only as close as one can get
    if #cells == 0 then
        if goalFn(sx, sy) then
            u.path = {fx and {fx, fy} or {u.x, u.y}}
            u.pi = 1
            return true
        end
        return false
    end
    local pts = G:Smooth(u.x, u.y, cells, cost, min(0.45, u.def.radius + 0.06))
    if not goal.rect and not partial and fx then
        pts[#pts] = {fx, fy, pts[#pts][3]}
    end
    u.path = pts
    u.pi = 1
    if lane and not partial then
        self.lanes = self.lanes or {}
        self.lanes[lane] = {t = self.t, pts = pts}
    end
    -- far searches weigh more than a stroll next door
    if (G.looked or 0) > PATH_WORK then self.budget = 0 end
    return true
end

---------------------------------------------------------------- combat

function Match:AttackPower(u, e)
    local F = self.factions[u.f]
    local d = self:Arms(u)
    local p = d.atk
    if d.dmg == "m" then p = p + self:Mod(F, "matk") elseif d.dmg == "p" then p = p + self:Mod(F, "ratk") end
    if e.kind == "u" then
        if d.onlyBuildings then return 0 end
        p = p + ((d.bonus and d.bonus[e.def.class]) or 0)
    else
        p = p * (d.bld or 0.3)
        if d.class == "siege" then p = p * (1 + self:Mod(F, "siege")) end
        if d.vsTower and e.t == "tower" then p = p * d.vsTower end
        if (e.def.wall or e.def.gate) and d.dmg ~= "s" then p = p * 0.6 end
    end
    if u.led == "war" and u.ledT > self.t then p = p * (1 + SK.KING_WAR) end
    return p
end

function Match:Armor(e, dtype)
    if e.kind ~= "u" or dtype == "s" then return 0 end
    local F = self.factions[e.f]
    local a = e.def.arm[dtype == "m" and 1 or 2]
    local cls = e.def.class
    if cls == "infantry" then a = a + self:Mod(F, dtype == "m" and "inf_m" or "inf_p")
    elseif cls == "cavalry" then a = a + self:Mod(F, dtype == "m" and "cav_m" or "cav_p") end
    return a
end

-- apply damage. src may be nil (projectile from a dead unit)
-- A trained soldier catches the blow on his shield: only from the front, only with a shield on the arm, and
-- the arm needs a moment before it can do it again. Stones, rams and lances in full career go through.
local SHIELD = {spearman = true, swordsman = true}
function Match:Guards(e, dtype, src)
    if e.kind ~= "u" or not SHIELD[e.t] or not SK.GUARD[dtype] or not src then return false end
    local F = self.factions[e.f]
    if not F or self:Mod(F, "guard") <= 0 or (e.guardAt or -9) + SK.GUARD.rest > self.t then return false end
    local sx, sy = src.x + (src.w or 0) / 2, src.y + (src.h or 0) / 2
    local a = atan2(sy - e.y, sx - e.x) - (e.yaw or 0)
    a = (a + math.pi) % (2 * math.pi) - math.pi
    if math.abs(a) > 1.25 then return false end
    local k = SK.GUARD[dtype]
    if src.t == "knight" then k = k * 0.6 end
    if self.rng() > k then return false end
    e.guardAt = self.t
    F.stats.blocked = (F.stats.blocked or 0) + 1
    return true
end

function Match:Hurt(e, amount, dtype, f, src)
    if not self.ents[e.id] then return end
    if e.def.hall then return end
    if self:Guards(e, dtype, src) then
        -- told as a blow of its own kind: the shield comes up and nothing gets through
        self:Emit({"hit", src.id, e.id, "b"})
        e.hitAt = self.t
        if #e.ord == 0 and src.kind == "u" and not self:Peace() then
            self:Give(e, {t = "attack", id = src.id, auto = true, leash = e.def.sight * 1.5, ox = e.x, oy = e.y})
        end
        return true
    end
    local dmg = amount
    if e.kind == "u" then dmg = max(1, amount - self:Armor(e, dtype)) end
    if e.linked then dmg = dmg * SK.LINK_GUARD end
    if e.led == "guard" and e.ledT > self.t then dmg = dmg * (1 - SK.KING_GUARD) end
    if e.wall then dmg = dmg * SK.WALL_COVER end        -- the merlons take their share
    if e.def.horse then e.quiet = nil end
    if dmg <= 0 then return end
    e.hp = e.hp - dmg
    e.hitAt = self.t
    local F = self.factions[e.f]
    if F then
        F.hurtAt, F.hurtX, F.hurtY, F.hurtBy = self.t, e.x + (e.w or 0) / 2, e.y + (e.h or 0) / 2, f
        if self.t - F.lastAlert > 14 then
            F.lastAlert = self.t
            self:Emit({"alert", e.f, F.hurtX, F.hurtY, e.def.trade and "c" or e.kind})
        end
        if e.f ~= 0 and src and self:Enemy(e.f, src.f) then self:CallGuard(e.f, src, F.hurtX, F.hurtY) end
    end
    if e.hp <= 0 then
        if e.kind == "u" then self:KillUnit(e, f) else self:DestroyBuilding(e, f) end
        return
    end
    -- idle soldiers strike back
    if e.kind == "u" and src and src.kind == "u" and #e.ord == 0 and e.def.class ~= "worker" and not self:Peace() then
        if not e.def.onlyBuildings and not e.def.passive then
            self:Give(e, {t = "attack", id = src.id, auto = true, leash = e.def.sight * 1.5, ox = e.x, oy = e.y})
        end
    end
end

function Match:Strike(u, e)
    local F = self.factions[u.f]
    local d = self:Arms(u)
    local power = self:AttackPower(u, e)
    if power <= 0 then return end
    if d.proj then
        local tx, ty
        if e.kind == "u" then tx, ty = e.x, e.y else tx, ty = e.x + e.w / 2, e.y + e.h / 2 end
        local dd = dist(u.x, u.y, tx, ty)
        local speed = d.proj == "arrow" and 16 or (d.proj == "shot" and 70) or (d.proj == "ball" and 24) or 8
        local dur = (d.proj == "shot" and 0.03 or 0.15) + dd / speed
        self.pend[#self.pend + 1] = {at = self.t + dur, tid = e.id, p = power, dt = d.dmg, f = u.f, src = u.id,
            splash = d.splash, x = tx, y = ty}
        self:Emit({"proj", d.proj, u.id, u.x, u.y, e.id, tx, ty, dur})
    else
        if not self:Hurt(e, power, d.dmg, u.f, u) then self:Emit({"hit", u.id, e.id, d.dmg}) end
    end
end

function Match:ResolveHits()
    local keep = {}
    for _, h in ipairs(self.pend) do
        if h.at <= self.t then
            local e = self.ents[h.tid]
            local src = self.ents[h.src]
            if h.splash then
                -- stones land where they were aimed
                self:UnitsNear(h.x, h.y, h.splash, function(u)
                    if self:Enemy(h.f, u.f) then self:Hurt(u, h.p * 0.6, h.dt, h.f, src) end
                end)
                for _, b in pairs(self.blds) do
                    if self:Enemy(h.f, b.f) and RectDist(h.x, h.y, b.x, b.y, b.w, b.h) <= 0.4 then
                        self:Hurt(b, h.p, h.dt, h.f, src)
                    end
                end
                self:Emit({"land", h.x, h.y})
            elseif e then
                self:Hurt(e, h.p, h.dt, h.f, src)
            end
        else
            keep[#keep + 1] = h
        end
    end
    self.pend = keep
end

---------------------------------------------------------------- unit orders

local H = {}
SK.OrderHandlers = H      -- sh_wild.lua adds its own (heal, steal)

local function face(u, x, y)
    local dx, dy = x - u.x, y - u.y
    if dx * dx + dy * dy > 0.0001 then u.yaw = atan2(dy, dx) end
end

local function goalFor(e, r)
    if e.kind == "u" then
        return {x = e.x, y = e.y, r = r, key = "u" .. e.id .. ":" .. floor(e.x / 1.5) .. ":" .. floor(e.y / 1.5)}
    end
    return {rect = {e.x, e.y, e.w, e.h}, r = r, key = "e" .. e.id .. ":" .. floor(r * 10)}
end

function H.move(M, u, o, dt)
    if o.t == "amove" and not M:Peace() then
        u.scan = (u.scan or 0) - dt
        if u.scan <= 0 then
            u.scan = 0.5
            local short = u.def.range < 1.5
            local e = M:NearestEnemy(u.f, u.x, u.y, u.def.sight, u.def.onlyBuildings and "b" or nil, function(x)
                if x.wall and short then return false end       -- out of a sword's reach up there
                return not (x.kind == "b" and (x.def.wall) and not u.def.onlyBuildings)
            end)
            if e then
                table.insert(u.ord, 1, {t = "attack", id = e.id, auto = true, leash = u.def.sight * 1.6, ox = u.x, oy = u.y})
                u.path = nil
                return false
            end
        end
    end
    o.key = o.key or ("p" .. floor(o.x * 8) .. ":" .. floor(o.y * 8))
    local r, e = M:MoveTo(u, o, dt, o.t == "amove" and u.def.class ~= "worker")
    if r == "breach" then
        table.insert(u.ord, 1, {t = "attack", id = e.id, auto = true})
        u.path = nil
        return false
    end
    if r == "arrived" and o.face and #u.ord <= 1 then u.yaw = o.face end
    return r == "arrived" or r == "fail"
end
H.amove = H.move

function H.attack(M, u, o, dt)
    local e = M.ents[o.id]
    if not e or e.kind == "n" or not M:Enemy(u.f, e.f) or M:Peace() then return true end
    if u.def.onlyBuildings and e.kind ~= "b" then return true end
    if u.def.atk <= 0 then return true end
    local F = M.factions[u.f]
    local arms = M:Arms(u)
    local range = arms.range
    if arms.dmg == "p" then range = range + M:Mod(F, "rrange") end
    if u.wall then range = range + SK.TALL_WALL end
    if e.wall and range < 1.5 then
        -- a man up on the wall: whoever has only a blade goes for the stones under him, if he was sent to
        if o.auto then return true end
        o.id, u.path = e.wall, nil
        return false
    end
    local gap = M:Gap(u, e)
    if o.leash and o.ox and dist(u.x, u.y, o.ox, o.oy) > o.leash then return true end
    -- arrows need a clear line; catapults lob over anything their side has spotted
    local blind = false
    if range >= 1.5 then
        if arms.dmg == "p" then
            blind = not M:LOS(u, e)
        else
            blind = not M:Visible(u.f, e.x + (e.w or 0) / 2, e.y + (e.h or 0) / 2)
        end
    end
    if u.wall and (blind or gap > range + 0.05) then
        -- he holds his place; only a plain order brings him down
        if o.auto then return true end
        M:OffWall(u)
        return false
    end
    if blind and gap <= range + 0.05 then
        local r, w = M:MoveTo(u, goalFor(e, 0.6), dt, u.def.class ~= "worker")
        if r == "fail" or r == "arrived" then return true end
        return false
    end
    if gap <= range + 0.05 then
        if u.def.minRange and gap < u.def.minRange then
            -- too close for a catapult: step back
            local ex, ey = e.x + (e.w or 0) / 2, e.y + (e.h or 0) / 2
            local dx, dy = u.x - ex, u.y - ey
            local l = sqrt(dx * dx + dy * dy) + 0.001
            local back = {x = u.x + dx / l * 2, y = u.y + dy / l * 2, r = 0.3}
            back.key = "b" .. u.id .. ":" .. floor(back.x) .. ":" .. floor(back.y)
            M:MoveTo(u, back, dt, false)
            return false
        end
        u.path = nil
        local tx, ty = e.x + (e.w or 0) / 2, e.y + (e.h or 0) / 2
        face(u, tx, ty)
        u.anim = A.attack
        -- the first blow takes as long as the arm needs to swing, so the damage lands with the blade.
        -- Catching up with someone on the run does not start the swing over.
        if u.aim ~= e.id or M.t - (u.aimT or -9) > 0.8 then
            u.aim = e.id
            local w = u.def.wind or 0
            if u.cd < w then u.cd = w end
        end
        u.aimT = M.t
        if u.cd <= 0 then
            u.cd = arms.cd
            M:Strike(u, e)
        end
        return false
    end
    local r, w = M:MoveTo(u, goalFor(e, range), dt, u.def.class ~= "worker" and u.f ~= 0)
    if r == "breach" then
        if w.id ~= e.id then
            table.insert(u.ord, 1, {t = "attack", id = w.id, auto = true})
            u.path = nil
        end
        return false
    end
    if r == "fail" then return true end
    return false
end

-- pry a chest open. The first unit to finish wins it for its realm; everyone else finds it empty.
function H.open(M, u, o, dt)
    local c = M.chests[o.id]
    if not c or u.def.naval or u.def.class == "siege" then return true end
    if M:Gap(u, c) > 0.8 then
        o.prog = nil
        local r = M:MoveTo(u, goalFor(c, 0.5), dt, false)
        if r == "fail" then return true end
        return false
    end
    u.path = nil
    face(u, c.x + 0.5, c.y + 0.5)
    -- peasants work the lid with the hammer, soldiers hack at the lock
    if u.def.class == "worker" then u.anim = A.build
    elseif u.def.range and u.def.range >= 1.5 then u.anim = A.idle
    else u.anim = A.attack end
    if not o.prog then
        o.prog = 0
        M:Emit({"opening", c.id, u.id})
    end
    o.prog = o.prog + dt
    if o.prog >= SK.CHEST_OPEN then
        M:OpenChest(c, u)
        return true
    end
    return false
end

local function needDrop(M, u, res)
    if not u.carry or u.carry.n <= 0 then return false end
    if u.carry.r ~= res then return true end
    return u.carry.n >= M:Carry(M.factions[u.f]) - 0.001
end

-- each gatherer gets its own cell next to the node, so a crowd does not shove itself out of reach
local function holdsSpot(v, nid)
    local o, o2 = v.ord[1], v.ord[2]
    if o and o.t == "gather" and o.id == nid then return true end
    return o and o.t == "drop" and o2 and o2.t == "gather" and o2.id == nid
end

local nextNode
local function gatherSpot(M, u, n)
    local G = M.G
    local cost = M:Cost(u.f, false)
    n.spots = n.spots or {}
    local mine = n.spots[u.id]
    if mine then
        local i = G:Idx(mine[1], mine[2])
        if i and (cost(i) or 9) <= 1 then return mine end
        n.spots[u.id] = nil
    end
    local taken = {}
    for id, sp in pairs(n.spots) do
        local v = M.units[id]
        if v and holdsSpot(v, n.id) then taken[sp[1] * 8192 + sp[2]] = true else n.spots[id] = nil end
    end
    local best, bd
    for dy = -1, 1 do
        for dx = -1, 1 do
            if dx ~= 0 or dy ~= 0 then
                local x, y = n.x + dx, n.y + dy
                local i = G:Idx(x, y)
                if i and (cost(i) or 9) <= 1 and not taken[x * 8192 + y] then
                    local d = (x + 0.5 - u.x) ^ 2 + (y + 0.5 - u.y) ^ 2 + ((dx ~= 0 and dy ~= 0) and 0.8 or 0)
                    if not bd or d < bd then best, bd = {x, y}, d end
                end
            end
        end
    end
    if best then n.spots[u.id] = best end
    return best
end

-- the next one to work on: near where the job was, with open ground beside it, and not one of those
-- that could not be reached a moment ago
function nextNode(M, u, o)
    local cost = M:Cost(u.f, false)
    local G = M.G
    local x, y = o.lx or u.x, o.ly or u.y
    for _, r in ipairs({9, 16, 24}) do
        local best, bd
        M:NodesNear(x, y, r, function(n)
            if n.t == o.nt and not (o.bad and o.bad[n.id] and M.t - o.bad[n.id] < 40) then
                local d = (n.x + 0.5 - x) ^ 2 + (n.y + 0.5 - y) ^ 2
                if d <= r * r then
                    d = d + (n.users or 0) * 6
                    if not bd or d < bd then
                        for dy = -1, 1 do
                            for dx = -1, 1 do
                                local i = G:Idx(n.x + dx, n.y + dy)
                                if i and (cost(i) or 9) <= 1 then best, bd = n, d return end
                            end
                        end
                    end
                end
            end
        end)
        if best then return best end
    end
end

function H.gather(M, u, o, dt)
    local n = M.nodes[o.id]
    if not n then
        if not o.nt then
            -- sent to a sapling: whatever is ready around it will do until it has grown
            local y = M.ents[o.id]
            if y and y.kind == "n" then o.nt, o.lx, o.ly = y.t, y.x + 0.5, y.y + 0.5 end
        end
        -- the node ran out: take the nearest one of the same kind that can be reached
        if o.nt and (o.seekAt or 0) <= M.t then
            n = nextNode(M, u, o)
            if not n then o.seekAt = M.t + 1.5 end
        end
        if not n then
            u.path = nil
            if u.carry and u.carry.n > 0 then
                table.insert(u.ord, 1, {t = "drop"})
                return false
            end
            if o.nt and (o.waits or 0) < 2400 and M:SproutNear(o.nt, o.lx, o.ly, 14) then
                -- the camp will bring something up: stay near it, at ease
                o.waits = (o.waits or 0) + 1
                u.anim = A.idle
                return false
            end
            u.anim = A.idle
            return true
        end
        o.id, o.waits = n.id, nil
        u.path = nil
    end
    o.nt, o.lx, o.ly = n.t, n.x + 0.5, n.y + 0.5
    local res = n.def.res
    if needDrop(M, u, res) then
        table.insert(u.ord, 1, {t = "drop"})
        u.path = nil
        return false
    end
    -- already working and still within reach: keep at it (a nudge from a neighbour does not stop the work)
    local reach = RectDist(u.x, u.y, n.x, n.y, 1, 1) - u.def.radius
    if not (o.work == n.id and reach <= 0.55) then
        o.work = nil
        local sp = gatherSpot(M, u, n)
        local goal
        if sp then
            -- stand in our own spot, leaning toward the node
            goal = {x = sp[1] + 0.5 + (n.x - sp[1]) * 0.24, y = sp[2] + 0.5 + (n.y - sp[2]) * 0.24, r = 0.18,
                key = "g" .. n.id .. ":" .. sp[1] .. ":" .. sp[2]}
        else
            -- every spot is taken: a free node of the same kind nearby, or squeeze in
            local alt = M:NearestNode(n.t, u.x, u.y, 7, true)
            if alt and alt.id ~= n.id and (alt.users or 0) < 3 and not o.swapped then
                o.id, o.swapped = alt.id, true
                u.path = nil
                return false
            end
            goal = goalFor(n, 0.2)
        end
        local r = M:MoveTo(u, goal, dt, false)
        if r == "fail" then
            if n.spots then n.spots[u.id] = nil end
            -- blocked in: remember it, and go for another one (or wait for what the camp grows)
            o.bad = o.bad or {}
            o.bad[n.id] = M.t
            o.id, u.path = 0, nil
            u.anim = A.idle
            return false
        end
        if r ~= "arrived" then
            if reach > 0.35 then return false end
        end
        o.work = n.id
    end
    u.path = nil
    face(u, n.x + 0.5, n.y + 0.5)
    u.anim = res == "wood" and A.chop or (res == "food" and A.farm or A.mine)
    local F = M.factions[u.f]
    local rate = n.def.rate * (1 + M:Mod(F, "g_" .. res)) * (F.gmul or 1)
    local take = min(rate * dt, n.amt)
    n.amt = n.amt - take
    if not u.carry or u.carry.r ~= res then u.carry = {r = res, n = 0} end
    u.carry.n = u.carry.n + take
    if n.amt <= 0.001 then
        M:RemoveNode(n)
    end
    return false
end

function H.drop(M, u, o, dt)
    if not u.carry or u.carry.n <= 0 then return true end
    local b = o.id and M.blds[o.id]
    if not (b and b.f == u.f and b.done and b.def.drop and b.def.drop[u.carry.r]) then
        b = M:NearestDrop(u.f, u.carry.r, u.x, u.y)
        if not b then return true end
        o.id = b.id
    end
    -- close enough to hand it over (the door is wherever we touch the wall)
    if RectDist(u.x, u.y, b.x, b.y, b.w, b.h) - u.def.radius > 0.55 then
        local r = M:MoveTo(u, goalFor(b, 0.2), dt, false)
        if r == "fail" then
            o.fails = (o.fails or 0) + 1
            u.path = nil
            if o.fails > 4 then return true end
            return false
        end
        if r ~= "arrived" then return false end
    end
    local F = M.factions[u.f]
    F.res[u.carry.r] = F.res[u.carry.r] + u.carry.n
    F.stats.gathered[u.carry.r] = F.stats.gathered[u.carry.r] + u.carry.n
    local n = floor(u.carry.n + 0.5)
    if n > 0 then M:Emit({"gain", u.f, u.carry.r, n, u.x, u.y}) end
    u.carry = nil
    u.path = nil
    return true
end

-- walk down to the beach where our transport comes in, wait for it there and climb aboard
function H.board(M, u, o, dt)
    local ship = M.units[o.id]
    if not ship or ship.f ~= u.f or not ship.def.cargo or u.def.naval then return true end
    if (ship.cargoPop or 0) + u.def.pop > M:CargoRoom(ship) then return true end
    local d = dist(u.x, u.y, ship.x, ship.y)
    if d <= 2.2 or (#ship.ord == 0 and d <= SK.SHORE_GAP + (o.here and 1.8 or 1)) then
        M:Board(u, ship)
        return true
    end
    -- the ship stopped somewhere else (or there was no meeting place yet): agree on another beach
    if not o.x or (o.here and #ship.ord == 0 and M.t >= (o.askAt or 0)) then
        o.askAt = M.t + 2
        o.again = (o.again or 0) + 1
        if o.again > 4 then return true end
        local lx, ly, wx, wy = M:Landing(ship, u.x, u.y, M:LandOf(u.x, u.y))
        if not lx then return true end
        o.x, o.y, o.here = lx, ly, nil
        u.path = nil
        if #ship.ord == 0 and dist(ship.x, ship.y, wx, wy) > 0.8 then M:Give(ship, {t = "move", x = wx, y = wy}) end
    end
    if not o.here then
        local r = M:MoveTo(u, {x = o.x, y = o.y, r = 1.2, key = "bd" .. floor(o.x) .. ":" .. floor(o.y)}, dt, false)
        -- shoulder to shoulder with those who got there first is close enough
        if r == "arrived" or (r == "fail" and dist(u.x, u.y, o.x, o.y) < 4) then
            o.here = true
            u.path = nil
        elseif r == "fail" then
            o.tries = (o.tries or 0) + 1
            u.path = nil
            return o.tries > 4
        end
        return false
    end
    u.anim = A.idle
    face(u, ship.x, ship.y)
    o.wait = (o.wait or 0) + dt
    return o.wait > 60
end

-- a transport sails to the beach nearest the target and lands everyone. here = simply the closest beach there is
function H.unload(M, u, o, dt)
    if not u.cargo or #u.cargo == 0 then return true end
    if not o.wx then
        if o.here then o.lx, o.ly, o.wx, o.wy = M:Landing(u, u.x, u.y, nil, 1)
        else
            o.lx, o.ly, o.wx, o.wy = M:Landing(u, o.x, o.y, M:LandOf(o.x, o.y), 0.15)
            if not o.lx then o.lx, o.ly, o.wx, o.wy = M:Landing(u, o.x, o.y, nil, 0.15) end
        end
        if not o.wx then return true end
    end
    if dist(u.x, u.y, o.wx, o.wy) <= 1 then
        u.anim = A.idle
        if M:Unload(u, o.lx, o.ly, not o.here and o.x or nil, o.y) == 0 then
            o.fails = (o.fails or 0) + 1
            return o.fails > 20
        end
        return #u.cargo == 0
    end
    local r = M:MoveTo(u, {x = o.wx, y = o.wy, r = 0.6, key = "ul" .. floor(o.wx) .. ":" .. floor(o.wy)}, dt, false)
    if r == "fail" then
        -- the way is shut (a pier, another ship): land as near as we got
        o.tries = (o.tries or 0) + 1
        u.path = nil
        if o.tries > 3 then
            if o.here then return true end
            o.here, o.wx = true, nil
        end
    end
    return false
end

local function autoAfterBuild(M, u, b)
    if #u.ord > 1 then return end
    if b.def.farm then
        if not M:FarmFull(b) then u.ord[2] = {t = "farm", id = b.id} end
        return
    end
    if b.def.drop and not b.def.drop.food then
        local best, bd
        for res in pairs(b.def.drop) do
            local nt = res == "wood" and "tree" or res
            local n = M:NearestNode(nt, b.x + b.w / 2, b.y + b.h / 2, 9, true)
            if n then
                local d = (n.x - u.x) ^ 2 + (n.y - u.y) ^ 2
                if not bd or d < bd then best, bd = n, d end
            end
        end
        if best then u.ord[2] = {t = "gather", id = best.id} end
    end
end

-- Where a builder stands: his own place along the foot of the walls (inside the fence of a field), an arm's
-- length off, never shared. "from" = move on to another one a few steps further round.
local function buildSpot(M, u, b, from, wx, wy)
    local G = M.G
    local cost = M:Cost(u.f, false)
    b.spots = b.spots or {}
    local ring = b.ring
    if not ring then
        ring = {}
        if b.def.walk then
            for x = b.x, b.x + b.w - 1 do ring[#ring + 1] = {x, b.y} end
            for y = b.y + 1, b.y + b.h - 1 do ring[#ring + 1] = {b.x + b.w - 1, y} end
            for x = b.x + b.w - 2, b.x, -1 do ring[#ring + 1] = {x, b.y + b.h - 1} end
            for y = b.y + b.h - 2, b.y + 1, -1 do ring[#ring + 1] = {b.x, y} end
        else
            for x = b.x, b.x + b.w - 1 do ring[#ring + 1] = {x, b.y - 1} end
            for y = b.y, b.y + b.h - 1 do ring[#ring + 1] = {b.x + b.w, y} end
            for x = b.x + b.w - 1, b.x, -1 do ring[#ring + 1] = {x, b.y + b.h} end
            for y = b.y + b.h - 1, b.y, -1 do ring[#ring + 1] = {b.x - 1, y} end
            if #ring < 12 then
                -- a piece of wall between two others: it can be worked from the corners as well
                ring[#ring + 1] = {b.x - 1, b.y - 1}
                ring[#ring + 1] = {b.x + b.w, b.y - 1}
                ring[#ring + 1] = {b.x + b.w, b.y + b.h}
                ring[#ring + 1] = {b.x - 1, b.y + b.h}
            end
        end
        b.ring = ring
    end
    local n = #ring
    local taken = {}
    for id, k in pairs(b.spots) do
        local v = M.units[id]
        local o = v and v.ord[1]
        if o and o.t == "build" and o.id == b.id then
            if id ~= u.id then
                taken[k] = true
                -- elbow room, as long as the building is big enough for it
                if n >= 12 then taken[k % n + 1], taken[(k - 2) % n + 1] = true, true end
            end
        else b.spots[id] = nil end
    end
    local mine = b.spots[u.id]
    local best, bd
    for k = 1, n do
        local c = ring[k]
        local i = G:Idx(c[1], c[2])
        if i and not taken[k] and (cost(i) or 9) <= 1 and not (u.noSpot and u.noSpot[b.id * 64 + k]) then
            local d
            if from and mine then
                local away = min((k - mine) % n, (mine - k) % n)
                d = (away == 0 or away > 3) and 1e6 or math.abs(away - 2) + M.rng() * 1.5
            else d = (c[1] + 0.5 - (wx or u.x)) ^ 2 + (c[2] + 0.5 - (wy or u.y)) ^ 2 end
            if not bd or d < bd then best, bd = k, d end
        end
    end
    if best and bd < 1e6 then b.spots[u.id] = best return ring[best], best end
    if from then return end
    -- every place is taken: squeeze in beside someone rather than stand and watch
    for k = 1, n do
        local c = ring[k]
        local i = G:Idx(c[1], c[2])
        if i and cost(i) and not (u.noSpot and u.noSpot[b.id * 64 + k]) then
            local d = (c[1] + 0.5 - (wx or u.x)) ^ 2 + (c[2] + 0.5 - (wy or u.y)) ^ 2
            if not bd or d < bd then best, bd = k, d end
        end
    end
    if best then b.spots[u.id] = best return ring[best], best end
end

-- one plot done and nothing else to do: lend a hand at the next unfinished one close by
local function nextSite(M, u, b)
    if #u.ord > 1 then return end
    local best, bd
    for _, x in pairs(M.blds) do
        if x.f == u.f and not x.done and x.id ~= b.id and (x.shutAt or -99) < M.t - 20 then
            -- the nearest one, and rather one nobody is at than one already crowded
            local d = RectDist(u.x, u.y, x.x, x.y, x.w, x.h) + (x.nb or 0) * 2.5
            if d < 18 and (not bd or d < bd) then best, bd = x, d end
        end
    end
    if best then u.ord[2] = {t = "build", id = best.id} return true end
end

-- the tree that stands in the way to a plot nobody can reach (nil: no way there even with an axe)
function Match:InTheWay(u, b)
    local G, nodes = self.G, self.nodes
    local base = self:Cost(u.f, false)
    local cost = function(i)
        local c = base(i)
        if c then return c end
        local n = nodes[G.blk[i]]
        return n and n.t == "tree" and 7 or nil
    end
    local rr = b.def.walk and 0.5 or 1.2
    local cells, partial = G:FindPath(floor(u.x), floor(u.y), cost, function(x, y)
        return RectDist(x + 0.5, y + 0.5, b.x, b.y, b.w, b.h) <= rr
    end, floor(b.x + b.w / 2), floor(b.y + b.h / 2), G.N)
    if not cells or partial then return nil end
    for _, i in ipairs(cells) do
        local n = nodes[G.blk[i]]
        if n then return n end
    end
end

-- fell a tree to get through: nobody carries this wood home, so it goes much quicker than cutting for the store
function H.clear(M, u, o, dt)
    local n = M.nodes[o.id]
    if not n or not M.blds[o.site] then return true end
    if RectDist(u.x, u.y, n.x, n.y, 1, 1) - u.def.radius > 0.5 then
        local r = M:MoveTo(u, goalFor(n, 0.2), dt, false)
        if r == "fail" then return true end
        if r ~= "arrived" then return false end
    end
    u.path = nil
    face(u, n.x + 0.5, n.y + 0.5)
    u.anim = A.chop
    n.amt = n.amt - n.def.rate * 6 * dt
    if n.amt <= 0.001 then M:RemoveNode(n) end
    return false
end

-- nobody can get to it at all: an axe opens the way, otherwise the plot is given up or left for later
local function shutIn(M, u, o, b)
    b.shutAt = M.t
    u.path = nil
    u.anim = A.idle
    local n = (o.cleared or 0) < 12 and M:InTheWay(u, b)
    if n then
        o.cleared = (o.cleared or 0) + 1
        o.chk = nil
        table.insert(u.ord, 1, {t = "clear", id = n.id, site = b.id})
        return false
    end
    local F = M.factions[u.f]
    if F.kind == "ai" and not b.done and b.prog < 0.5 then
        M:Refund(F, b.def.cost)
        M:RemoveBuilding(b)
        return true
    end
    if not b.told then b.told = true M:Emit({"shut", b.f, b.x + b.w / 2, b.y + b.h / 2}) end
    return true
end

function H.build(M, u, o, dt)
    local b = M.blds[o.id]
    if not b or b.f ~= u.f then return true end
    if b.done and b.hp >= b.maxhp then
        if not nextSite(M, u, b) then autoAfterBuild(M, u, b) end
        if b.spots then b.spots[u.id] = nil end
        return true
    end
    local off = RectDist(u.x, u.y, b.x, b.y, b.w, b.h)
    -- within arm's length he keeps hammering, whatever jostles him; now and then he moves a few steps along
    local near = b.def.walk and off <= 0.05 or (not b.def.walk and off <= 1.15)
    if o.work and near and M.t >= o.moveAt and (b.done or b.prog < 0.88) then
        local c = buildSpot(M, u, b, true)
        o.moveAt = M.t + 4
        if c and not (o.at and c[1] == o.at[1] and c[2] == o.at[2]) then o.at, o.work, o.stroll = c, nil, M.t + 4 end
    end
    if not (o.work and near) then
        o.work = nil
        if not o.at then
            if not o.chk then
                -- is there a way at all, and to which side of it?
                if M.budget <= 0 then if not u.moved then u.anim = A.idle end return false end
                M.budget = M.budget - 1
                local ok = near or M:ComputePath(u, goalFor(b, b.def.walk and 0 or 0.45), M:UCost(u, false))
                local e = not near and ok and u.path and u.path[#u.path]
                local shut = not near and (not ok or u.partial)
                u.path, u.pathKey = nil, nil
                if shut then return shutIn(M, u, o, b) end
                o.chk = e and {e[1], e[2]} or {u.x, u.y}
            end
            o.at = buildSpot(M, u, b, nil, o.chk[1], o.chk[2])
        end
        local goal
        if o.at then goal = {x = o.at[1] + 0.5, y = o.at[2] + 0.5, r = 0.16, key = "b" .. b.id .. ":" .. o.at[1] .. ":" .. o.at[2]}
        else goal = goalFor(b, b.def.walk and 0 or 0.2) end
        local r = M:MoveTo(u, goal, dt, false)
        if r ~= "arrived" and o.at and not b.def.walk and off <= 0.95 and dist(u.x, u.y, o.at[1] + 0.5, o.at[2] + 0.5) < 0.8 then
            -- an elbow away from the exact place and the wall within reach: that is close enough to work
            r = "arrived"
        end
        if r == "fail" and near then r = "arrived" end
        if r == "fail" then
            u.anim = A.idle
            u.path = nil
            if o.at then
                -- that corner cannot be reached: another one
                u.noSpot = u.noSpot or {}
                u.noSpot[b.id * 64 + (b.spots[u.id] or 0)] = true
                b.spots[u.id] = nil
                o.at = nil
                o.tries = (o.tries or 0) + 1
                if o.tries <= 6 then return false end
            end
            -- no way to it just now (shut in by trees, walls or people): the other jobs first, then again
            u.noSpot, o.tries, o.at, o.chk = nil, 0, nil, nil
            o.turns = (o.turns or 0) + 1
            b.shutAt = M.t
            if #u.ord > 1 and o.turns < 4 then
                table.remove(u.ord, 1)
                u.ord[#u.ord + 1] = o
                return false
            end
            if o.turns >= 4 then return true end
            u.repathAt = M.t + 2
            return false
        end
        if r ~= "arrived" then
            -- a few steps along the wall do not hold the work up
            if o.stroll and near and M.t < o.stroll and not b.done then b.builders = b.builders + 1 b.stroll = (b.stroll or 0) + dt end
            return false
        end
        o.work, o.stroll, o.moveAt = true, nil, M.t + 8 + M.rng() * 6
    end
    u.path = nil
    face(u, max(b.x + 0.3, min(u.x, b.x + b.w - 0.3)), max(b.y + 0.3, min(u.y, b.y + b.h - 0.3)))
    if b.def.walk then face(u, b.x + b.w / 2, b.y + b.h / 2) end
    u.anim = A.build
    b.builders = b.builders + 1
    if not b.done then
        local nb = max(1, b.nb)
        local add = (dt + (b.stroll or 0)) / b.def.time * SK.BUILD_RATE / (1 + 0.12 * (nb - 1))
        b.stroll = nil
        add = min(add, 1 - b.prog)
        b.prog = b.prog + add
        b.hp = min(b.maxhp, b.hp + b.maxhp * 0.95 * add)
        if b.prog >= 0.9999 then
            b.prog = 1
            b.done = true
            M.linkDirty = true
            if b.def.line then
                -- a stretch of road is ground from now on; a stretch of bridge stands and can be broken again
                if b.def.deck then M:DeckLaid(b)
                else
                    local i, f = b.cell, b.f
                    M:RemoveBuilding(b, true)
                    M.G:SetRoad(i, f)
                    M:Emit({"road", i, 1})
                end
                nextSite(M, u, b)
                return true
            end
            if b.def.wall or b.def.gate then
                -- the work was open to walk through; now it is a wall: whoever stands in it steps out
                for _, v in pairs(M.units) do
                    if v.x > b.x - 0.05 and v.x < b.x + b.w + 0.05 and v.y > b.y - 0.05 and v.y < b.y + b.h + 0.05 then
                        local c = M:UCost(v, false)
                        local i = M.G:Idx(floor(v.x), floor(v.y))
                        if not (i and c(i)) then M:Eject(v, b) end
                    end
                end
            end
            local F = M.factions[b.f]
            F.cap = F.cap + M:RoomOf(b)
            F.stats.built = F.stats.built + 1
            M:Emit({"done", b.f, "b", b.id, b.t})
            if not nextSite(M, u, b) then autoAfterBuild(M, u, b) end
            b.spots[u.id] = nil
            return true
        end
    else
        b.hp = min(b.maxhp, b.hp + SK.REPAIR_RATE * dt)
    end
    return false
end

function H.farm(M, u, o, dt)
    local b = M.blds[o.id]
    if not b or b.f ~= u.f or not b.def.farm then u.farm = nil return true end
    if not b.done then
        table.insert(u.ord, 1, {t = "build", id = b.id})
        return false
    end
    if not M:FarmJoin(b, u) then
        u.farm = nil
        return true
    end
    if needDrop(M, u, "food") then
        table.insert(u.ord, 1, {t = "drop"})
        u.path = nil
        return false
    end
    if b.def.fish then return M:FishAt(u, o, b, dt) end
    -- walk to a spot that wanders over the field while working; each pair of hands keeps to its own row
    local ph = (M.t * 0.05 + u.id * 0.37) % 1
    local sx = b.x + 0.8 + (b.w - 1.6) * ph
    local rows, row = 1 + M:Mod(M.factions[u.f], "farmhands"), u.farmRow or 0
    local sy = b.y + 0.7 + (b.h - 1.4) * ((row + 0.5) / max(1, rows)) + 0.25 * ((floor(M.t / 9 + u.id) % 2) * 2 - 1)
    if not o.spot or dist(u.x, u.y, o.spot[1], o.spot[2]) > 2.5 then
        o.spot = {sx, sy}
    end
    local goal = {x = o.spot[1], y = o.spot[2], r = 0.5, key = "farm" .. b.id}
    local r = M:MoveTo(u, goal, dt, false)
    if r == "fail" then return true end
    if r ~= "arrived" then return false end
    u.path = nil
    u.anim = A.farm
    local F = M.factions[u.f]
    local rate = SK.FARM_RATE * (1 + M:Mod(F, "g_food") + (M:MillNear(b) and SK.MILL_BONUS or 0)) * (F.gmul or 1)
    if not u.carry or u.carry.r ~= "food" then u.carry = {r = "food", n = 0} end
    u.carry.n = u.carry.n + rate * dt
    -- drift slowly across the field
    o.spot[1] = o.spot[1] + dt * 0.15 * (((floor(u.id / 2)) % 2) * 2 - 1)
    if o.spot[1] < b.x + 0.6 or o.spot[1] > b.x + b.w - 0.6 then o.spot = nil end
    return false
end

-- the banks beside a fishing hut where one can stand with a line in the water
function Match:FishSpots(b)
    if b.banks and (b.banksAt or 0) > self.t then return b.banks end
    b.banksAt = self.t + 20
    local G, cost, l = self.G, self:Cost(b.f, false), {}
    local cx, cy = b.x + b.w / 2, b.y + b.h / 2
    for y = b.y - 2, b.y + b.h + 1 do
        for x = b.x - 2, b.x + b.w + 1 do
            local i = G:Idx(x, y)
            if i and (cost(i) or 9) <= 1 and not G.under[i] then
                local wx, wy
                for _, d in ipairs({{1, 0}, {-1, 0}, {0, 1}, {0, -1}}) do
                    local j = G:Idx(x + d[1], y + d[2])
                    if j and G.ter[j] == 3 then wx, wy = d[1], d[2] break end
                end
                if wx then l[#l + 1] = {x + 0.5 + wx * 0.2, y + 0.5 + wy * 0.2, atan2(wy, wx), (x + 0.5 - cx) ^ 2 + (y + 0.5 - cy) ^ 2} end
            end
        end
    end
    table.sort(l, function(p, q) if p[4] ~= q[4] then return p[4] < q[4] end if p[1] ~= q[1] then return p[1] < q[1] end return p[2] < q[2] end)
    b.banks = l
    return l
end

function Match:FishAt(u, o, b, dt)
    local l = self:FishSpots(b)
    if #l == 0 then u.anim = A.idle return true end
    -- a little apart from one another, when the bank is long enough
    local k = (u.farmRow or 0) * (#l >= self:FarmRoom(b) * 2 and 2 or 1) % #l + 1
    local sp = l[k]
    local r = self:MoveTo(u, {x = sp[1], y = sp[2], r = 0.3, key = "fish" .. b.id .. ":" .. k}, dt, false)
    if r == "fail" then b.banksAt = 0 return true end
    if r ~= "arrived" then return false end
    u.path = nil
    u.yaw, u.anim = sp[3], A.farm
    local F = self.factions[u.f]
    if not u.carry or u.carry.r ~= "food" then u.carry = {r = "food", n = 0} end
    u.carry.n = u.carry.n + SK.FISH_RATE * (1 + self:Mod(F, "g_fish")) * (F.gmul or 1) * dt
    return false
end

function Match:ReleaseFarm(u)
    if u.farm then
        local b = self.blds[u.farm]
        if b and b.hands then b.hands[u.id] = nil end
        u.farm = nil
    end
end

-- who is working a farm now (the dead and those gone elsewhere drop off the list)
function Match:FarmHands(b)
    local n, rows = 0, {}
    for id in pairs(b.hands or {}) do
        local w = self.units[id]
        if w and w.farm == b.id then n = n + 1 rows[w.farmRow or 0] = true else b.hands[id] = nil end
    end
    return n, rows
end

-- how many a farm takes: one, and one more for each tech of the mill
function Match:FarmRoom(b)
    if b.def.hands then return b.def.hands end
    local F = self.factions[b.f]
    return 1 + (F and self:Mod(F, "farmhands") or 0)
end

function Match:FarmFull(b)
    return self:FarmHands(b) >= self:FarmRoom(b)
end

-- take a place on the farm (true), or find it full (false)
function Match:FarmJoin(b, u)
    b.hands = b.hands or {}
    if b.hands[u.id] and u.farm == b.id then return true end
    local n, rows = self:FarmHands(b)
    if n >= self:FarmRoom(b) then return false end
    local row = 0
    while rows[row] do row = row + 1 end
    b.hands[u.id] = true
    u.farm, u.farmRow = b.id, row
    return true
end

-- a finished mill of the same realm close by (checked now and then, it rarely changes)
function Match:MillNear(b)
    if (b.millAt or -1) > self.t then return b.mill end
    b.millAt = self.t + 4
    b.mill = false
    local cx, cy = b.x + b.w / 2, b.y + b.h / 2
    local R = SK.MILL_NEAR
    for _, m in pairs(self.blds) do
        if m.t == "mill" and m.f == b.f and m.done and (m.x + m.w / 2 - cx) ^ 2 + (m.y + m.h / 2 - cy) ^ 2 <= R * R then
            b.mill = true
            break
        end
    end
    return b.mill
end

-- override Give so a farmer taking a new job frees the field
local baseGive = Match.Give
function Match:Give(u, o, queue)
    if not queue and o.t ~= "drop" then self:ReleaseFarm(u) end
    return baseGive(self, u, o, queue)
end

function Match:UnitIdle(u, dt)
    u.anim = A.idle
    u.path = nil
    if u.def.beast then return self:BeastIdle(u, dt) end
    if u.def.heal then return self:DoctorIdle(u, dt) end
    if u.def.trade then return self:CartIdle(u, dt) end
    if u.def.class == "worker" then
        -- a plot of ours lies started and nobody is at it: no need to be told
        u.scan = (u.scan or 0) - dt
        if u.scan <= 0 and not u.halt and self.factions[u.f] and self.factions[u.f].kind == "human" then
            u.scan = 1.5 + self.rng()
            local best, bd
            self:BldsNear(u.x, u.y, 12, function(b)
                if b.f == u.f and not b.done and (b.nb or 0) == 0 and (b.shutAt or -99) < self.t - 20 then
                    local d = RectDist(u.x, u.y, b.x, b.y, b.w, b.h)
                    if d < 12 and (not bd or d < bd) then best, bd = b, d end
                end
            end)
            if best then self:Give(u, {t = "build", id = best.id}) end
        end
        return
    end
    if u.def.passive or self:Peace() then return end
    u.scan = (u.scan or 0) - dt
    if u.scan > 0 then return end
    u.scan = 0.5 + self.rng() * 0.2
    local look, short = u.def.sight, u.def.range < 1.5
    if u.wall then
        look = self:Arms(u).range + SK.TALL_WALL + (u.def.dmg == "p" and self:Mod(self.factions[u.f], "rrange") or 0)
    end
    local e = self:NearestEnemy(u.f, u.x, u.y, look, u.def.onlyBuildings and "b" or nil, function(x)
        if x.wall and short then return false end
        if x.kind == "b" and x.def.wall and not u.def.onlyBuildings then return false end
        return self:Visible(u.f, x.x + (x.w or 0) / 2, x.y + (x.h or 0) / 2) and self:LOS(u, x)
    end)
    if e then
        self:Give(u, {t = "attack", id = e.id, auto = true, leash = u.def.sight * 1.6, ox = u.x, oy = u.y, home = not u.wall or nil})
    end
end

-- The body is round: whoever stands next to a wall, a gate, a tree or the rock of a mountain is pushed back
-- until no part of him is inside it (the cell check alone let half a soldier sink into a wall).
function Match:Unclip(u)
    local G = self.G
    local cost = self:UCost(u, false)
    local r = min(u.def.radius, 0.45)
    local x, y = u.x, u.y
    local cx, cy = floor(x), floor(y)
    for _ = 1, 2 do
        for dy = -1, 1 do
            for dx = -1, 1 do
                -- a neighbouring square matters only when he stands within reach of its edge
                if (dx ~= 0 or dy ~= 0) and (dx == 0 or (dx < 0 and x - cx < r) or (dx > 0 and cx + 1 - x < r))
                    and (dy == 0 or (dy < 0 and y - cy < r) or (dy > 0 and cy + 1 - y < r)) then
                    local i = G:Idx(cx + dx, cy + dy)
                    if not i or cost(i) == nil then
                        local qx = max(cx + dx, min(x, cx + dx + 1))
                        local qy = max(cy + dy, min(y, cy + dy + 1))
                        local ex, ey = x - qx, y - qy
                        local d = sqrt(ex * ex + ey * ey)
                        if d < r and d > 1e-5 then
                            x, y = qx + ex / d * r, qy + ey / d * r
                        end
                    end
                end
            end
        end
    end
    -- never out of his own cell into a closed one
    local j = G:Idx(floor(x), floor(y))
    if j and cost(j) ~= nil then u.x, u.y = x, y end
end

-- a unit that keeps "walking" without getting anywhere: drop the path, then step out to open ground
function Match:StuckCheck(u, px, py, dt)
    local walking = u.anim == A.walk or u.anim == A.carry
    if not walking or (u.x - px) ^ 2 + (u.y - py) ^ 2 > 1e-6 then
        u.still, u.unstuck1 = 0, nil
        return
    end
    u.still = (u.still or 0) + dt
    if u.still > 2.5 and not u.unstuck1 then
        u.unstuck1 = true
        u.path, u.pathKey, u.repathAt = nil, nil, 0
    end
    if u.still > 5 then
        u.still, u.unstuck1 = 0, nil
        local G = self.G
        local cost = self:UCost(u, false)
        local j = G:NearestOpen(u.x, u.y, cost, 4)
        if j then
            local x, y = G:XY(j)
            local i = G:Idx(floor(u.x), floor(u.y))
            if j ~= i then u.x, u.y = x + 0.5, y + 0.5 end
        end
        u.path, u.pathKey, u.repathAt = nil, nil, 0
        local o = u.ord[1]
        if o then o.work = nil end
        u.anim = A.idle
    end
end

function Match:UnitThink(u, dt)
    u.moved = false
    if u.cd > 0 then u.cd = u.cd - dt end
    local guard = 0
    while true do
        local o = u.ord[1]
        if not o then
            self:UnitIdle(u, dt)
            return
        end
        if u.wall and o.t ~= "attack" then self:OffWall(u) end
        local h = H[o.t]
        local px, py = u.x, u.y
        local done = (not h) or h(self, u, o, dt)
        if not self.units[u.id] then return end
        if not done then
            self:StuckCheck(u, px, py, dt)
            return
        end
        -- order finished
        if u.ord[1] == o then table.remove(u.ord, 1) end
        u.path = nil
        if o.t == "farm" then self:ReleaseFarm(u) end
        if o.home and o.ox and #u.ord == 0 and dist(u.x, u.y, o.ox, o.oy) > 1.5 then
            u.ord[1] = {t = "amove", x = o.ox, y = o.oy}
        end
        guard = guard + 1
        if guard > 3 then return end
    end
end

---------------------------------------------------------------- separation

-- whoever has just walked or was just pushed has to look about; a company standing at ease costs nothing
function Match:Separate()
    local G, tick, bk = self.G, self.tick, self.bk
    for _, l in pairs(self.bk) do
        for a = 1, #l do
            local u = l[a]
            if u.moved or not u.stir then u.stir = tick end
        end
    end
    for _, l in pairs(self.bk) do
        for a = 1, #l do
            local u = l[a]
            if tick - u.stir <= 2 and not u.wall then
            local ra, ux0, uy0, um, uid = u.def.radius, u.x, u.y, u.moved, u.id
            local reach = ra + 0.5
            for by = floor((uy0 - reach) / BUCKET), floor((uy0 + reach) / BUCKET) do
            for bx = floor((ux0 - reach) / BUCKET), floor((ux0 + reach) / BUCKET) do
            local near = bk[bx + by * 4096]
            for m = 1, near and #near or 0 do
                local v = near[m]
                -- two that are both walking pass through each other's elbows, as people do
                if not (um and v.moved) and v ~= u and not v.wall and (v.id > uid or tick - v.stir > 2) then
                    local dx, dy = v.x - u.x, v.y - u.y
                    local rr = ra + v.def.radius
                    local d2 = dx * dx + dy * dy
                    if d2 < rr * rr and self.units[v.id] then
                        if rr - sqrt(d2) > 0.02 then u.stir, v.stir = tick, tick end
                        local d = sqrt(d2)
                        if d < 0.001 then dx, dy, d = (self.rng() - 0.5), (self.rng() - 0.5), 0.5 end
                        local push = (rr - d) * 0.35
                        local ux, uy = dx / d * push, dy / d * push
                        -- the one walking keeps going; the one standing steps aside
                        -- the one walking keeps going, someone at work barely moves, an idle one steps aside
                        local wu = u.moved and 0.15 or ((u.anim >= 3 and u.anim <= 6) and 0.04 or 1)
                        local wv = v.moved and 0.15 or ((v.anim >= 3 and v.anim <= 6) and 0.04 or 1)
                        local tot = wu + wv
                        local function try(w, sx, sy, k)
                            local nx, ny = w.x + sx * k, w.y + sy * k
                            local i = G:Idx(floor(nx), floor(ny))
                            if i and (self:UCost(w, false)(i) or 9) <= 1 then w.x, w.y = nx, ny self:Unclip(w) end
                        end
                        try(u, -ux, -uy, wu / tot * 2)
                        try(v, ux, uy, wv / tot * 2)
                    end
                end
            end end end end
        end
    end
end

---------------------------------------------------------------- buildings

function Match:SpawnFrom(b, ut)
    local G = self.G
    local naval = SK.Units[ut].naval
    local cost = naval and self:NavalCost(b.f) or self:Cost(b.f, false)
    local px, py = b.x + b.w / 2, b.y + b.h + 0.5
    if naval then
        -- ships are launched on the water side of the port
        local best, bd
        for yy = b.y - 1, b.y + b.h do
            for xx = b.x - 1, b.x + b.w do
                local i = G:Idx(xx, yy)
                if i and G.ter[i] == 3 then
                    local d = (xx + 0.5 - px) ^ 2 + (yy + 0.5 - py) ^ 2
                    if not bd or d < bd then best, bd = {xx + 0.5, yy + 0.5}, d end
                end
            end
        end
        if best then px, py = best[1], best[2] end
    end
    if b.rally then
        px = max(b.x - 0.5, min(b.x + b.w + 0.5, b.rally.x))
        py = max(b.y - 0.5, min(b.y + b.h + 0.5, b.rally.y))
    end
    local i = G:NearestOpen(px, py, cost, naval and 4 or 8)
    if not i then return nil end
    local cx, cy = G:XY(i)
    local u = self:AddUnit(b.f, ut, cx + 0.5, cy + 0.5)
    local F = self.factions[b.f]
    F.stats.trained = F.stats.trained + 1
    if SK.IsSoldier(u.def) then F.stats.soldiers = (F.stats.soldiers or 0) + 1 end
    if b.rally then
        local tgt = b.rally.id and self.ents[b.rally.id]
        if tgt and tgt.kind == "n" and u.def.class == "worker" then
            self:Give(u, {t = "gather", id = tgt.id})
        elseif tgt and tgt.kind == "b" and tgt.def.farm and tgt.f == b.f and u.def.class == "worker" and not self:FarmFull(tgt) then
            self:Give(u, {t = "farm", id = tgt.id})
        else
            self:Give(u, {t = u.def.class == "worker" and "move" or "amove", x = b.rally.x, y = b.rally.y})
        end
    end
    self:Emit({"done", b.f, "u", u.id, ut})
    return u
end

function Match:BuildingThink(b, dt)
    b.nb = b.builders
    b.builders = 0
    if not b.done then return end
    local F = self.factions[b.f]
    -- production
    local it = b.q[1]
    if it then
        if it.k == "u" then
            local def = SK.Units[it.id]
            if self:PopRoom(F) < def.pop then
                b.housed = true
            else
                b.housed = false
                -- a levy fills the ranks sooner
                it.left = it.left - dt * (1 + self:Mod(F, "train"))
                if it.left <= 0 then
                    if self:SpawnFrom(b, it.id) then table.remove(b.q, 1) end
                end
            end
        elseif it.k == "h" then
            -- another floor on the house
            it.left = it.left - dt
            if it.left <= 0 then
                table.remove(b.q, 1)
                b.lvl = (b.lvl or 0) + 1
                local up = SK.HouseUp[b.lvl]
                F.cap = F.cap + up.pop
                local add = floor(up.hp * (1 + self:Mod(F, "bldhp")))
                b.maxhp, b.hp = b.maxhp + add, b.hp + add
                self:Emit({"done", b.f, "b", b.id, b.t})
            end
        else
            it.left = it.left - dt
            if it.left <= 0 then
                table.remove(b.q, 1)
                self:ApplyTech(F, it.id)
                self:Emit({"done", b.f, "t", b.id, it.id})
            end
        end
    end
    -- arrows
    local sh = b.def.shoot
    if sh and not self:Peace() then
        b.cd = b.cd - dt
        if b.cd <= 0 then
            local cx, cy = b.x + b.w / 2, b.y + b.h / 2
            local reach = sh.range + b.w / 2 + ((b.links or 0) >= SK.LINK_MIN and SK.LINK_RANGE or 0)
            local e = self:NearestEnemy(b.f, cx, cy, reach, "u", function(x)
                return self.G:Sight(cx, cy, x.x, x.y, 160, 40, SK.ShotArc("arrow", dist(cx, cy, x.x, x.y)))
            end)
            if e then
                b.cd = sh.cd
                local power = sh.atk + self:Mod(F, "tower")
                local dd = dist(cx, cy, e.x, e.y)
                local dur = 0.2 + dd / 16
                self.pend[#self.pend + 1] = {at = self.t + dur, tid = e.id, p = power, dt = "p", f = b.f, src = b.id}
                self:Emit({"proj", "arrow", b.id, cx, cy, e.id, e.x, e.y, dur})
            else
                b.cd = 0.4
            end
        end
    end
    -- gates swing open for friends
    if b.def.gate then
        b.gateT = (b.gateT or 0) - dt
        if b.gateT <= 0 then
            b.gateT = 0.3
            local open = b.mode == "open"
            if b.mode == "auto" then
                self:UnitsNear(b.x + b.w / 2, b.y + b.h / 2, 2.4, function(u)
                    if self:Allied(u.f, b.f) or (u.def.horse and #u.ord > 0) then open = true return true end
                end)
            end
            b.open = open
        end
    end
end

---------------------------------------------------------------- vision

function Match:VGroup(F)
    return F.team ~= 0 and ("t" .. F.team) or ("f" .. F.i)
end

-- with a thousand people on the field every side looks around once a second instead of twice
function Match:VisionRounds() return (self.nUnits or 0) > 600 and 10 or 5 end

-- slot: only the sides whose turn it is (a fifth or a tenth of the work each tick); nil = everyone at once
function Match:UpdateVision(slot)
    local G = self.G
    self.visAt = self.visAt or {}
    local turn, vgOf, n = {}, {}, 0
    local rounds = self:VisionRounds()
    for _, F in ipairs(self.factions) do
        local vg = self:VGroup(F)
        vgOf[F.i] = vg
        if turn[vg] == nil then
            turn[vg] = not slot or n % rounds == slot
            n = n + 1
            if turn[vg] then
                self.visAt[vg] = (self.visAt[vg] or 0) + 1
                if not self.vis[vg] then self.vis[vg], self.seen[vg] = {}, {} end
            end
        end
    end
    local function mark(vg, x, y, r, eye)
        local vis, seen, stamp = self.vis[vg], self.seen[vg], self.visAt[vg]
        local list = G:SeenFrom(floor(x), floor(y), r, eye)
        for k = 1, #list do
            local i = list[k]
            vis[i] = stamp
            seen[i] = true
        end
    end
    -- people see less far after dark
    local dim = self.Night and 1 - self:Night() * 0.22 or 1
    -- in a great host the men standing side by side see the same land: one pair of eyes does for each two squares
    local host, by = (self.nUnits or 0) > 300, {}
    for _, u in pairs(self.units) do
        local vg = vgOf[u.f]
        if vg and turn[vg] and host then
            local l = by[vg]
            if not l then l = {} by[vg] = l end
            local k = floor(u.x / 2) + floor(u.y / 2) * 4096 + floor(u.def.sight) * 16777216
            local o = l[k]
            if not o or u.id < o.id then l[k] = u end
        elseif vg and turn[vg] then mark(vg, u.x, u.y, u.def.sight * dim, u.wall and 130 or (u.def.class == "cavalry" and 80 or 56)) end
    end
    for vg, l in pairs(by) do
        for _, u in pairs(l) do mark(vg, u.x, u.y, u.def.sight * dim, u.def.class == "cavalry" and 80 or 56) end
    end
    for _, b in pairs(self.blds) do
        local vg = vgOf[b.f]
        -- a plan on the ground has no eyes: until it stands, only the builders beside it see anything
        if vg and turn[vg] and b.done then
            local eye = b.def.shoot and 160 or (b.def.wall and 90 or 70)
            mark(vg, b.x + b.w / 2, b.y + b.h / 2, (b.def.sight or 4) + max(b.w, b.h) / 2, eye)
        end
    end
end

-- is cell (x, y) visible to faction f right now?
function Match:Visible(f, x, y)
    local F = self.factions[f]
    if not F then return true end
    local vg = self:VGroup(F)
    local i = self.G:Idx(floor(x), floor(y))
    return i and self:Sees(vg, i)
end

-- a side sees what its people see now and, unless the fog is set to close again, all the ground they ever saw
function Match:Sees(vg, i)
    local vis = self.vis[vg]
    if not vis then return false end
    if vis[i] == self.visAt[vg] then return true end
    return not self.set.refog and self.seen[vg][i] == true
end

---------------------------------------------------------------- victory

function Match:CheckVictory()
    if self.over then return end
    local mode = self.set.victory
    for _, F in ipairs(self.factions) do
        if F.alive then
            local alive = false
            if mode == "keep" then
                for _, b in pairs(self.blds) do
                    if b.f == F.i and b.t == "keep" then alive = true break end
                end
            elseif mode == "king" then
                alive = F.kingId ~= nil and (self.units[F.kingId] ~= nil or (self.aboard and self.aboard[F.kingId] ~= nil))
            else
                for _, u in pairs(self.units) do if u.f == F.i then alive = true break end end
                if not alive then
                    -- nobody left: the realm stands only while it can still raise someone
                    for _, b in pairs(self.blds) do
                        if b.f == F.i and b.def.trains and b.done then
                            if #b.q > 0 then alive = true end
                            for _, ut in ipairs(b.def.trains) do
                                if self:CanAfford(F, SK.Units[ut].cost) then alive = true end
                            end
                        end
                        if alive then break end
                    end
                end
            end
            if not alive or F.resigned then
                F.alive = false
                F.diedAt = self.t
                self:Emit({"defeat", F.i})
                -- what is left of them falls apart
                for _, u in pairs(self.units) do if u.f == F.i then self:KillUnit(u) end end
                for _, b in pairs(self.blds) do
                    if b.f == F.i then
                        -- a village they held is free again; the rest goes with them
                        if b.def.hall then
                            local v = self:VillageOf(b)
                            if v then self:TakeVillage(v, 0) end
                        elseif not b.village then self:RemoveBuilding(b) end
                    end
                end
            end
        end
    end
    -- winners: everyone still standing is on one side
    local alive = {}
    for _, F in ipairs(self.factions) do if F.alive then alive[#alive + 1] = F end end
    if #self.factions < 2 or mode == "colony" then
        if #alive == 0 then self.over = true self.winners = {} self:Emit({"over"}) end
        return
    end
    local oneSide = #alive > 0
    for k = 2, #alive do
        if not self:Allied(alive[1].i, alive[k].i) then oneSide = false break end
    end
    if oneSide or #alive == 0 then
        self.over = true
        self.winners = {}
        for _, F in ipairs(alive) do self.winners[#self.winners + 1] = F.i end
        self:Emit({"over"})
    end
end

function Match:Score(F)
    local g = F.stats.gathered
    local mil = 0
    for _, u in pairs(self.units) do
        if u.f == F.i and u.def.class ~= "worker" then
            for _, v in pairs(u.def.cost) do mil = mil + v end
        end
    end
    return floor((g.wood + g.stone + g.iron + g.food + (g.gold or 0) * 2) * 0.5 + mil * 0.5 + F.stats.kills * 10 + F.stats.razed * 40 +
        F.stats.techs * 60)
end

---------------------------------------------------------------- the step

-- a fault is told once per message, and the match goes on
function Match:Fault(err)
    self.faults = self.faults or {}
    err = tostring(err)
    if self.faults[err] then self.faults[err] = self.faults[err] + 1 return end
    self.faults[err] = 1
    if self.onFault then self.onFault(err) end
end

function Match:Safe(fn, ...)
    if self.strict then return fn(self, ...) end
    local ok, err = pcall(fn, self, ...)
    if not ok then self:Fault(err) end
end

function Match:Step(dt)
    if self.over then return end
    self.t = self.t + dt
    self.tick = self.tick + 1
    -- more units, more searches per tick (a crowd of workers must not queue behind each other)
    self.budget = PATH_BUDGET + floor((self.nUnits or 0) / 8)
    self.G.looked = 0
    self.pathCache = {}
    if self.tick % 20 == 0 then self.lanes = {} end
    if self.tick % 100 == 0 then self.noway = {} end
    self:BuildBuckets()
    -- units (fair order: rotate start so nobody always paths first)
    local list = {}
    for _, u in pairs(self.units) do list[#list + 1] = u end
    table.sort(list, function(a, b) return a.id < b.id end)
    local n = #list
    local off = n > 0 and (self.tick * 37 % n) or 0
    for k = 1, n do
        local u = list[(k + off - 1) % n + 1]
        if self.units[u.id] then
            -- each one on his own: a fault in one man's orders must not freeze everyone after him
            if self.strict then self:UnitThink(u, dt)
            else
                local ok, err = pcall(self.UnitThink, self, u, dt)
                if not ok then
                    self:Fault(err)
                    u.ord, u.path, u.anim, u.noSpot = {}, nil, A.idle, nil
                end
            end
        end
    end
    self:Safe(self.ResolveHits)
    -- a list first: whatever a building does may add or remove others
    local bl = {}
    for _, b in pairs(self.blds) do bl[#bl + 1] = b end
    for _, b in ipairs(bl) do
        if self.blds[b.id] then self:Safe(self.BuildingThink, b, dt) end
    end
    self:BuildBuckets()
    self:Separate()
    -- node crowding counts
    if self.tick % 10 == 0 then
        for _, nd in pairs(self.nodes) do nd.users = 0 end
        for _, u in pairs(self.units) do
            local o = u.ord[1]
            if o and o.t == "gather" then
                local nd = self.nodes[o.id]
                if nd then nd.users = nd.users + 1 end
            end
        end
    end
    self:Safe(self.UpdateVision, self.tick % self:VisionRounds())
    self:Safe(self.ChestTick, dt)
    if self.tick % 5 == 0 then self:Safe(self.GroveTick) end
    self:Safe(self.WallLinks)
    self:WildStep()
    if self.AIThinkAll then self:Safe(self.AIThinkAll, dt) end
    if self.tick % 10 == 0 then self:Safe(self.CheckVictory) end
    if self.tick % 300 == 0 then
        for _, F in ipairs(self.factions) do
            local tl = F.stats.timeline
            local army = 0
            for _, u in pairs(self.units) do if u.f == F.i and u.def.class ~= "worker" then army = army + u.def.pop end end
            tl[#tl + 1] = {floor(self.t), self:Score(F), army, F.pop}
        end
    end
end
