-- Stockade: a match. Entities, factions, orders. Pure Lua (server + simulator).
SK = SK or {}

local floor, abs, sqrt, min, max, atan2 = math.floor, math.abs, math.sqrt, math.min, math.max, math.atan2 or math.atan

local Match = {}
Match.__index = Match
SK.MatchMeta = Match

-- opts: grid, settings, rng (function -> [0,1)), factions = {{name, col, team, kind, ai, start = {x, y}}}
function SK.NewMatch(opts)
    local M = setmetatable({}, Match)
    M.G = opts.grid
    M.set = opts.settings or SK.DefaultSettings()
    M.rng = opts.rng or math.random
    M.t = 0
    M.tick = 0
    M.ents = {}
    M.units, M.blds, M.nodes, M.chests = {}, {}, {}, {}
    M.nextId = 1
    M.ev = {}
    M.pend = {}
    M.factions = {}
    M.costCache = {}
    M.pathQueue = {}
    M.over = false
    M.vis, M.seen, M.vgroups = {}, {}, {}
    for i, fo in ipairs(opts.factions or {}) do M:AddFaction(fo) end
    -- number 0 is the wild and the free villages: it owns things, but it is no realm (ipairs passes it by)
    M.factions[0] = {i = 0, name = "", col = 7, team = 0, kind = "wild", res = SK.NoRes(),
        pop = 0, cap = 0, mods = {}, techs = {}, researching = {}, alive = true, realm = "", king = "",
        stats = {gathered = SK.NoRes(), trained = 0, lost = 0, kills = 0, built = 0,
            razed = 0, bldLost = 0, techs = 0, timeline = {}}, lastAlert = 1e9}
    return M
end

function Match:Emit(ev)
    self.ev[#self.ev + 1] = ev
    if self.listen then self.listen(ev) end
end

---------------------------------------------------------------- factions

function Match:AddFaction(fo)
    local i = #self.factions + 1
    local res = {}
    local sr = SK.START_RES[self.set.startRes] or SK.START_RES.standard
    for _, r in ipairs(SK.RES) do res[r] = sr[r] or 0 end
    local F = {
        i = i, name = fo.name or ("Faction " .. i), col = fo.col or i, team = fo.team or 0,
        kind = fo.kind or "ai", ai = fo.ai or "normal", start = fo.start, res = res,
        pop = 0, cap = 0, mods = {}, techs = {}, researching = {}, alive = true, sid = fo.sid,
        realm = fo.realm or fo.name, king = fo.king or fo.name, em = fo.em, rgb = fo.rgb,
        stats = {gathered = SK.NoRes(), trained = 0, lost = 0, kills = 0,
            built = 0, razed = 0, bldLost = 0, techs = 0, timeline = {}},
        lastAlert = -100,
    }
    self.factions[i] = F
    return F
end

function Match:Allied(a, b)
    if a == b then return true end
    local A, B = self.factions[a], self.factions[b]
    if not A or not B then return false end
    return A.team ~= 0 and A.team == B.team
end

function Match:Enemy(a, b)
    if not a or not b or a == b then return false end
    -- the wild and the free villages are at odds with everyone
    if a == 0 or b == 0 then return true end
    if self.set.victory == "colony" then return false end
    return not self:Allied(a, b)
end

function Match:Mod(F, k) return F.mods[k] or 0 end

function Match:CanAfford(F, cost, n)
    n = n or 1
    for r, v in pairs(cost) do if (F.res[r] or 0) < v * n then return false end end
    return true
end

function Match:Pay(F, cost, n)
    n = n or 1
    for r, v in pairs(cost) do F.res[r] = F.res[r] - v * n end
end

function Match:Refund(F, cost, frac)
    for r, v in pairs(cost) do F.res[r] = F.res[r] + floor(v * (frac or 1)) end
end

function Match:PopRoom(F)
    return min(F.cap, self.set.popCap or 200) - F.pop
end

---------------------------------------------------------------- entities

function Match:NewId()
    local id = self.nextId
    self.nextId = id + 1
    return id
end

function Match:AddNode(t, x, y, amt)
    local G = self.G
    local i = G:Idx(x, y)
    if not i or G.occ[i] ~= 0 or SK.Solid(G.ter[i]) then return nil end
    local def = SK.Nodes[t]
    local n = {id = self:NewId(), kind = "n", t = t, def = def, x = x, y = y, w = 1, h = 1, amt = amt or def.amt, f = 0,
        users = 0, var = floor(self.rng() * 4)}
    self.ents[n.id] = n
    G:Fill(x, y, 1, 1, n.id, true)
    return self:NodeReady(n)
end

-- from now on it can be worked
function Match:NodeReady(n)
    local x, y = n.x, n.y
    self.nodes[n.id] = n
    -- spatial index: big maps hold thousands of trees and rocks
    local k = SK.NodeKey(x, y)
    self.nodeBk = self.nodeBk or {}
    local l = self.nodeBk[k]
    if not l then l = {} self.nodeBk[k] = l end
    l[n.id] = n
    return n
end

---------------------------------------------------------------- camps give back

-- a sapling or a fresh seam: it takes its cell at once, but there is nothing to gather until it is grown
function Match:AddSprout(t, x, y, b, R)
    local G = self.G
    local n = {id = self:NewId(), kind = "n", t = t, def = SK.Nodes[t], x = x, y = y, w = 1, h = 1, amt = R.amt, f = 0,
        users = 0, var = floor(self.rng() * 4), young = true, t0 = self.t, grow = R.grow, camp = b.id}
    self.ents[n.id] = n
    self.sprouts = self.sprouts or {}
    self.sprouts[n.id] = n
    -- everything that came up during the match: players hear of it when they can see it
    self.born = self.born or {}
    self.born[n.id] = n
    G:Fill(x, y, 1, 1, n.id, true)
    return n
end

-- a place for it: open, level, off the doorsteps, and never where it would close a way through
function Match:SproutSpot(b, R)
    local G = self.G
    for _ = 1, 14 do
        local x = b.x - R.far + floor(self.rng() * (b.w + R.far * 2))
        local y = b.y - R.far + floor(self.rng() * (b.h + R.far * 2))
        local i = G:Idx(x, y)
        local away = max(b.x - x, x - (b.x + b.w - 1), b.y - y, y - (b.y + b.h - 1))
        if i and away >= R.near and G.ter[i] == 0 and G.occ[i] == 0 then
            local ok, close = true, 0
            for dy = -1, 1 do
                for dx = -1, 1 do
                    local j = G:Idx(x + dx, y + dy)
                    if not j or (G.ter[j] ~= 0 and G.ter[j] ~= 4) then ok = false
                    elseif G.occ[j] ~= 0 then
                        local e = self.ents[G.occ[j]]
                        if e and e.kind == "n" then close = close + 1 else ok = false end
                    end
                end
            end
            if ok and close <= 1 then
                self:UnitsNear(x + 0.5, y + 0.5, 1, function() ok = false return true end)
                if ok then return x, y end
            end
        end
    end
end

function Match:GroveTick()
    for id, n in pairs(self.sprouts or {}) do
        if self.t - n.t0 >= n.grow then
            self.sprouts[id] = nil
            n.young = nil
            self:NodeReady(n)
        end
    end
    for _, b in pairs(self.blds) do
        local R = b.done and SK.Groves[b.t]
        if R then
            -- the camp's own tech (nursery, prospecting): sooner, and more of them standing
            local F = self.factions[b.f]
            local boost = F and self:Mod(F, b.t == "lumbercamp" and "grove" or "seam") or 0
            local every, cap = R.every * (boost > 0 and 0.6 or 1), R.cap + boost * 4
            b.growAt = b.growAt or self.t + every * 0.5
            if self.t >= b.growAt then
                b.growAt = self.t + every
                -- how many of its own still stand, and of which kind there is less
                local have, per = 0, {}
                for _, n in pairs(self.born or {}) do
                    if n.camp == b.id then have = have + 1 per[n.t] = (per[n.t] or 0) + 1 end
                end
                if have < cap then
                    local t = R.kinds[1]
                    for _, k in ipairs(R.kinds) do if (per[k] or 0) < (per[t] or 0) then t = k end end
                    -- prospectors dig deeper: now and then what they strike is gold
                    if R.deep and boost > 0 and (per[R.deep] or 0) < 1 then t = R.deep end
                    local x, y = self:SproutSpot(b, R)
                    if x then self:AddSprout(t, x, y, b, R) else b.growAt = self.t + 4 end
                end
            end
        end
    end
end

-- something of this kind is on its way near (x, y): worth waiting for
function Match:SproutNear(t, x, y, r)
    for _, n in pairs(self.sprouts or {}) do
        if n.t == t and (n.x - x) ^ 2 + (n.y - y) ^ 2 <= r * r then return n end
    end
    for _, b in pairs(self.blds) do
        local R = b.done and SK.Groves[b.t]
        if R and (b.x + b.w / 2 - x) ^ 2 + (b.y + b.h / 2 - y) ^ 2 <= r * r then
            for _, k in ipairs(R.kinds) do if k == t then return b end end
            local F = self.factions[b.f]
            if R.deep == t and F and self:Mod(F, "seam") > 0 then return b end
        end
    end
end

---------------------------------------------------------------- chests

-- Old chests left about the field. Any unit on foot can pry one open; the first realm to get it
-- open takes what is inside. New ones turn up now and then while the match goes on.
SK.CHEST_OPEN = 2.2       -- seconds of prying
SK.CHEST_EVERY = 170      -- seconds between new chests (while under the cap)
SK.CHEST_LOOT = {wood = {80, 160}, stone = {40, 100}, iron = {30, 80}, food = {60, 140}, gold = {20, 50}}

function Match:AddChest(x, y)
    local G = self.G
    local i = G:Idx(x, y)
    if not i or G.occ[i] ~= 0 or G.ter[i] ~= 0 then return nil end
    local c = {id = self:NewId(), kind = "c", t = "chest", def = {chest = true}, x = x, y = y, w = 1, h = 1, f = 0,
        var = floor(self.rng() * 4)}
    self.ents[c.id] = c
    self.chests[c.id] = c
    G:Fill(x, y, 1, 1, c.id, true)
    self:Emit({"chest", c.id, x, y, c.var})
    return c
end

function Match:ChestCap()
    local n = self.mainCount or (self.G.W * self.G.H)
    return max(4, min(18, floor(n / 1500)))
end

-- a free cell far from every keep and from other chests, with room around it to stand
function Match:ChestSpot()
    local G = self.G
    local main = self.mainLand
    for _ = 1, 300 do
        local x = floor(2 + self.rng() * (G.W - 4))
        local y = floor(2 + self.rng() * (G.H - 4))
        local i = G:Idx(x, y)
        local ok = i and G.ter[i] == 0 and G.occ[i] == 0 and (not main or main[i]) and (not G.sky or G.sky[i])
        if ok then
            for _, F in ipairs(self.factions) do
                local s = F.start
                if s and (s[1] - x) ^ 2 + (s[2] - y) ^ 2 < 18 * 18 then ok = false break end
            end
        end
        if ok then
            for _, c in pairs(self.chests) do
                if (c.x - x) ^ 2 + (c.y - y) ^ 2 < 10 * 10 then ok = false break end
            end
        end
        if ok then
            local room = 0
            for _, d in ipairs({{1, 0}, {-1, 0}, {0, 1}, {0, -1}}) do
                local j = G:Idx(x + d[1], y + d[2])
                if j and G.ter[j] ~= 1 and G.ter[j] ~= 3 and G.occ[j] == 0 then room = room + 1 end
            end
            if room >= 2 then return x, y end
        end
    end
end

function Match:SpawnChests(n)
    for _ = 1, n do
        local x, y = self:ChestSpot()
        if x then self:AddChest(x, y) end
    end
end

function Match:ChestTick(dt)
    if self.set.chests == false then return end
    self.chestT = (self.chestT or 0) + dt
    if self.chestT < SK.CHEST_EVERY then return end
    self.chestT = 0
    local have = 0
    for _ in pairs(self.chests) do have = have + 1 end
    if have < self:ChestCap() then self:SpawnChests(1) end
end

-- u got it open: roll the loot, hand it to u's realm and take the chest off the field
function Match:OpenChest(c, u)
    if not self.chests[c.id] then return end
    local F = self.factions[u.f]
    local kinds = {"wood", "stone", "iron", "food", "gold"}
    for k = #kinds, 2, -1 do
        local j = floor(self.rng() * k) + 1
        kinds[k], kinds[j] = kinds[j], kinds[k]
    end
    -- later in the match the chests hold more
    local mul = 1 + min(1, self.t / 1200) * 0.6
    local got = SK.NoRes()
    for k = 1, (self.rng() < 0.4) and 3 or 2 do
        local r = kinds[k]
        local lo, hi = SK.CHEST_LOOT[r][1], SK.CHEST_LOOT[r][2]
        got[r] = floor((lo + self.rng() * (hi - lo)) * mul / 5) * 5
    end
    if F then
        for r, v in pairs(got) do
            F.res[r] = (F.res[r] or 0) + v
            F.stats.gathered[r] = (F.stats.gathered[r] or 0) + v
        end
        F.stats.chests = (F.stats.chests or 0) + 1
    end
    self.G:Clear(c.x, c.y, 1, 1, c.id)
    self.ents[c.id] = nil
    self.chests[c.id] = nil
    self:Emit({"loot", c.id, u.f, got.wood, got.stone, got.iron, got.food, got.gold, u.id})
end

SK.NODE_BK = 8
function SK.NodeKey(x, y) return math.floor(x / SK.NODE_BK) + math.floor(y / SK.NODE_BK) * 4096 end

-- call fn(n) for every node within r cells of (x, y)
function Match:NodesNear(x, y, r, fn)
    local B = SK.NODE_BK
    local bk = self.nodeBk
    if not bk then return end
    for by = math.floor((y - r) / B), math.floor((y + r) / B) do
        for bx = math.floor((x - r) / B), math.floor((x + r) / B) do
            local l = bk[bx + by * 4096]
            if l then for _, n in pairs(l) do fn(n) end end
        end
    end
end

function Match:RemoveNode(n)
    if not self.ents[n.id] then return end
    self.G:Clear(n.x, n.y, 1, 1, n.id)
    self.ents[n.id] = nil
    self.nodes[n.id] = nil
    if self.born then self.born[n.id] = nil end
    local l = self.nodeBk and self.nodeBk[SK.NodeKey(n.x, n.y)]
    if l then l[n.id] = nil end
    self:Emit({"gone", n.id})
end

function Match:MaxHP(F, def, isBld)
    if isBld then return floor(def.hp * (1 + self:Mod(F, "bldhp"))) end
    return def.hp
end

-- footprint for a building of type t turned rot quarters (0 to 3)
function SK.Footprint(t, rot)
    local d = SK.Buildings[t]
    if (rot or 0) % 2 == 1 then return d.h, d.w end
    return d.w, d.h
end

-- how many towers of ours are up or going up, and how many the rules allow (nil = no limit)
function Match:Towers(f)
    local n, cap = 0, self.set.towers or 12
    for _, b in pairs(self.blds) do if b.t == "tower" and b.f == f then n = n + 1 end end
    return n, cap > 0 and cap or nil
end

-- the field a coop at x, y would belong to: one of ours, finished, close by and without a coop of its own yet
function Match:CoopField(f, x, y, me)
    local taken = {}
    for _, b in pairs(self.blds) do if b.def.coop and b.field and b.id ~= me then taken[b.field] = true end end
    local best, bd
    for _, b in pairs(self.blds) do
        if b.f == f and b.def.farm and not b.def.fish and b.done and not taken[b.id] then
            local d = max(b.x - (x + 2), x - (b.x + b.w), b.y - (y + 2), y - (b.y + b.h), 0)
            if d <= SK.COOP_NEAR and (not bd or d < bd or (d == bd and b.id < best.id)) then best, bd = b, d end
        end
    end
    return best
end

-- can faction f place building t at x, y?
function Match:CanPlace(f, t, x, y, rot)
    local def = SK.Buildings[t]
    if not def or def.line then return false, "bad" end
    if t == "tower" and f ~= 0 then
        local n, cap = self:Towers(f)
        if cap and n >= cap then return false, "towers" end
    end
    local w, h = SK.Footprint(t, rot)
    local G = self.G
    local ents = self.ents
    local ignore
    if def.overWall then
        -- gates and towers may replace our own finished wall pieces
        ignore = function(id)
            local e = ents[id]
            return e and e.kind == "b" and e.f == f and e.def.wall and e.done
        end
    end
    if def.hall and f ~= 0 then return false, "bad" end
    -- Nobody plans on ground their side has never seen: the answer alone would tell what stands there.
    local F = self.factions[f]
    if F and F.kind == "human" and self.set.fog and not self.set.reveal then
        local seen = self.seen[self:VGroup(F)]
        for yy = y, y + h - 1 do
            for xx = x, x + w - 1 do
                local i = seen and G:Idx(xx, yy)
                if i and not seen[i] then return false, "unseen" end
            end
        end
    end
    -- a wall may climb a kerb or a slope: that is where a gap would hurt most
    local ok, why = G:AreaFree(x, y, w, h, ignore, def.wall and 60 or (def.farm and 40 or 34), def.tall, def.wall, def.wall or def.gate)
    if not ok then return false, why end
    if (def.port or def.fish) and G:ShoreCount(x, y, w, h) < 3 then return false, "shore" end
    if def.coop and not self:CoopField(f, x, y) then return false, "field" end
    -- units standing there do not block (they get pushed), except enemies
    return true
end

function Match:AddBuilding(f, t, x, y, rot, done)
    local def = SK.Buildings[t]
    local F = self.factions[f]
    local w, h = SK.Footprint(t, rot)
    local G = self.G
    -- remove own wall pieces under gates/towers
    if def.overWall then
        for yy = y, y + h - 1 do
            for xx = x, x + w - 1 do
                local i = G:Idx(xx, yy)
                local e = i and self.ents[G.occ[i]]
                if e and e.kind == "b" and e.def.wall then self:RemoveBuilding(e, true) end
            end
        end
    end
    local maxhp = self:MaxHP(F, def, true)
    local b = {id = self:NewId(), kind = "b", t = t, def = def, f = f, x = x, y = y, w = w, h = h, rot = rot or 0,
        hp = done and maxhp or max(1, floor(maxhp * 0.05)), maxhp = maxhp, done = done or false, prog = done and 1 or 0,
        q = {}, cd = 0, nb = 0, builders = 0, mode = "auto", open = false, born = self.t}
    self.ents[b.id] = b
    self.blds[b.id] = b
    self.bbk = nil
    if def.line then
        -- laid under whatever will stand there; nothing to push aside
        b.cell = G:Idx(x, y)
        G.lay[b.cell] = b.id
        self:Emit({"bld", b.id})
        return b
    end
    G:Fill(x, y, w, h, b.id, not def.walk)
    self.linkDirty = true
    -- the road ends where the house begins (it runs on through a gate)
    if not def.gate then
        for yy = y, y + h - 1 do
            for xx = x, x + w - 1 do
                local i = G:Idx(xx, yy)
                if i and G.road[i] then G:SetRoad(i, nil) self:Emit({"road", i, 0}) end
                local under = i and self.blds[G.lay[i]]
                if under and under.def.road then self:RemoveBuilding(under, true) end
            end
        end
    end
    if def.coop then
        local field = self:CoopField(f, x, y, b.id)
        b.field = field and field.id
    end
    if def.port then
        -- ships sail around the pier, not through it
        local _, pier = G:Seaward(x, y, w, h)
        b.pier = pier
        for _, i in ipairs(pier or {}) do if G.blk[i] == 0 then G.blk[i] = b.id end end
    end
    if done then
        F.cap = F.cap + self:RoomOf(b)
    end
    self:Emit({"bld", b.id})
    -- push our own units out of the footprint
    for _, u in pairs(self.units) do
        if u.x >= x - u.def.radius and u.x <= x + w + u.def.radius and u.y >= y - u.def.radius and u.y <= y + h + u.def.radius and not def.walk then
            self:Eject(u, b)
        end
    end
    return b
end

-- how many people a building houses: a house more with every floor
function Match:RoomOf(b)
    local n = b.def.pop or 0
    for k = 1, b.lvl or 0 do n = n + SK.HouseUp[k].pop end
    return n
end

-- one more floor on a house of ours
function Match:UpgradeHouse(f, ids)
    local F = self.factions[f]
    local n = 0
    for _, id in ipairs(ids) do
        local b = self.blds[id]
        if b and F and b.f == f and b.t == "house" and b.done and #b.q == 0 then
            local up = SK.HouseUp[(b.lvl or 0) + 1]
            if up and self:CanAfford(F, up.cost) then
                self:Pay(F, up.cost)
                b.q[1] = {k = "h", id = "house", left = up.time}
                n = n + 1
            end
        end
    end
    return n
end

-- move a unit standing inside a footprint to the nearest open cell
function Match:Eject(u, b)
    local cost = self:UCost(u, false)
    local i = self.G:NearestOpen(b.x + b.w / 2, b.y + b.h / 2, cost, 10)
    if i then
        local cx, cy = self.G:XY(i)
        -- pick the open cell nearest to the unit, searching outwards from its own position first
        local j = self.G:NearestOpen(u.x, u.y, cost, 8)
        if j then cx, cy = self.G:XY(j) end
        u.x, u.y = cx + 0.5, cy + 0.5
        u.path = nil
    end
end

function Match:RemoveBuilding(b, silent)
    self.linkDirty = true
    if not self.ents[b.id] then return end
    local F = self.factions[b.f]
    local G = self.G
    G:Clear(b.x, b.y, b.w, b.h, b.id)
    if b.cell and G.lay[b.cell] == b.id then G.lay[b.cell] = nil end
    for _, i in ipairs(b.pier or {}) do if self.G.blk[i] == b.id then self.G.blk[i] = 0 end end
    self.ents[b.id] = nil
    self.blds[b.id] = nil
    self.bbk = nil
    if b.done and F then F.cap = F.cap - self:RoomOf(b) end
    -- refund the queue
    if F then
        for _, it in ipairs(b.q) do
            local cost = it.k == "u" and SK.Units[it.id].cost or (it.k == "h" and SK.HouseUp[(b.lvl or 0) + 1].cost) or SK.Techs[it.id].cost
            self:Refund(F, cost)
            if it.k == "t" then F.researching[it.id] = nil end
        end
    end
    for id in pairs(b.hands or {}) do
        local u = self.units[id]
        if u and u.farm == b.id then u.farm = nil end
    end
    self:Emit({silent and "gone" or "collapse", b.id})
    -- whoever stood on the wall comes down with it
    local man = b.man and self.units[b.man]
    b.man = nil
    if man then
        self:OffWall(man)
        if not silent then self:Hurt(man, 12, "s", 0) end
    end
    if b.def.deck and b.done then self:DeckFalls(b) end
end

-- a stretch of bridge is gone: what stood on it goes too, and whoever walked there is in the water
function Match:DeckFalls(b)
    local G = self.G
    local top = self.blds[G.occ[b.cell]]
    if top then self:DestroyBuilding(top) end
    SK.DeckOff(G, b.cell)
    self:Emit({"deck", b.cell})
    self.noway, self.lanes = {}, {}
    local list = {}
    for _, u in pairs(self.units) do
        if not u.def.naval and floor(u.x) == b.x and floor(u.y) == b.y then list[#list + 1] = u end
    end
    for _, u in ipairs(list) do
        local j = G:NearestOpen(u.x, u.y, self:UCost(u, false), 5)
        if j then
            local x, y = G:XY(j)
            u.x, u.y, u.path = x + 0.5, y + 0.5, nil
            self:Hurt(u, 15, "s", 0)
        else self:KillUnit(u) end
    end
end

-- the last plank of a cell is down
function Match:DeckLaid(b)
    SK.DeckOn(self.G, b.cell, b.z)
    self:Emit({"deck", b.cell, b.z})
    self.noway, self.lanes = {}, {}
    for _, u in pairs(self.units) do
        if u.def.naval and u.x > b.x - 0.4 and u.x < b.x + 1.4 and u.y > b.y - 0.4 and u.y < b.y + 1.4 then
            local j = self.G:NearestOpen(u.x, u.y, self:NavalCost(u.f), 6)
            if j then
                local x, y = self.G:XY(j)
                u.x, u.y, u.path = x + 0.5, y + 0.5, nil
            end
        end
    end
end

---------------------------------------------------------------- walls joined to towers

-- A finished tower mans the walls and gates that run into it: its archers walk the wall-walk.
-- Every piece within LINK_REACH steps along the chain is "linked" (takes less damage), and a tower
-- with a real stretch of wall on it sees and shoots a little farther.
SK.LINK_REACH = 12
SK.LINK_GUARD = 0.75      -- damage taken by a linked wall or gate
SK.LINK_RANGE = 1.5       -- extra tower range with at least LINK_MIN pieces joined
SK.LINK_MIN = 3

function Match:WallLinks()
    if not self.linkDirty then return end
    self.linkDirty = false
    local G = self.G
    local towers = {}
    for _, b in pairs(self.blds) do
        if b.def.wall or b.def.gate then b.linked = nil end
        if b.t == "tower" then
            b.links = 0
            if b.done then towers[#towers + 1] = b end
        end
    end
    for _, t in ipairs(towers) do
        local seen = {[t.id] = true}
        local q, qh = {{t, 0}}, 1
        while qh <= #q do
            local cur, d = q[qh][1], q[qh][2]
            qh = qh + 1
            if d < SK.LINK_REACH then
                for yy = cur.y - 1, cur.y + cur.h do
                    for xx = cur.x - 1, cur.x + cur.w do
                        local i = G:Idx(xx, yy)
                        local e = i and self.blds[G.occ[i]]
                        if e and not seen[e.id] and e.f == t.f and (e.def.wall or e.def.gate) then
                            seen[e.id] = true
                            e.linked = true
                            t.links = t.links + 1
                            q[#q + 1] = {e, d + 1}
                        end
                    end
                end
            end
        end
    end
end

function Match:AddUnit(f, t, x, y)
    local def = SK.Units[t]
    local F = self.factions[f]
    local u = {id = self:NewId(), kind = "u", t = t, def = def, f = f, x = x, y = y, yaw = 0, hp = def.hp, maxhp = def.hp,
        ord = {}, cd = 0, anim = 0, scan = self.rng() * 0.5, born = self.t}
    self.ents[u.id] = u
    self.units[u.id] = u
    self.nUnits = (self.nUnits or 0) + 1
    if def.horse then u.quiet = true end
    F.pop = F.pop + def.pop
    self:Emit({"unit", u.id})
    return u
end

function Match:KillUnit(u, killer, silent)
    if not self.ents[u.id] then return end
    local F = self.factions[u.f]
    self.ents[u.id] = nil
    self.units[u.id] = nil
    self.nUnits = math.max(0, (self.nUnits or 1) - 1)
    if F then
        F.pop = F.pop - u.def.pop
        F.stats.lost = F.stats.lost + 1
    end
    if killer and self.factions[killer] and not u.def.tame then
        local K = self.factions[killer]
        K.stats.kills = K.stats.kills + 1
    end
    if u.def.beast then self:Carcass(u, killer) end
    if u.def.trade then self:CartLost(u, killer) end
    self:OffWall(u, true)
    if u.farm then
        local fb = self.blds[u.farm]
        if fb and fb.hands then fb.hands[u.id] = nil end
    end
    -- from a broken horse every other man still climbs out, sword in hand
    if u.def.horse and u.cargo and #u.cargo > 0 and killer then
        local keep = {}
        for k, c in ipairs(u.cargo) do if k % 2 == 1 then keep[#keep + 1] = c end end
        local lost = {}
        for k, c in ipairs(u.cargo) do if k % 2 == 0 then lost[#lost + 1] = c end end
        u.cargo = keep
        self:Unload(u, u.x, u.y)
        for _, c in ipairs(lost) do u.cargo[#u.cargo + 1] = c end
    end
    -- a ship that sinks takes its passengers with it
    if u.cargo and F then
        for _, c in ipairs(u.cargo) do
            F.pop = F.pop - c.def.pop
            if self.aboard then self.aboard[c.id] = nil end
            F.stats.lost = F.stats.lost + 1
        end
        u.cargo, u.cargoPop = nil, 0
    end
    if not silent then self:Emit({"die", u.id, u.x, u.y, u.yaw, u.t, u.f}) end
end

---------------------------------------------------------------- ships

-- water is open only to ships (and only where nothing stands)
function Match:NavalCost(f)
    local key = "n" .. f
    local fn = self.costCache[key]
    if fn then return fn end
    local ter, blk = self.G.ter, self.G.blk
    fn = function(i)
        if ter[i] ~= 3 then return nil end
        if blk[i] ~= 0 then return nil end
        return 1
    end
    self.costCache[key] = fn
    return fn
end

-- guards take the wooden horse for a gift: every gate that is not barred opens to it
function Match:HorseCost(f)
    local key = "h" .. f
    local fn = self.costCache[key]
    if fn then return fn end
    local base, blk, ents = self:Cost(f, false, true), self.G.blk, self.ents
    fn = function(i)
        local c = base(i)
        if c then return c end
        local e = ents[blk[i]]
        if e and e.kind == "b" and e.def.gate and e.done and e.mode ~= "locked" then return 1 end
        return nil
    end
    self.costCache[key] = fn
    return fn
end

-- how many a ship or a horse has room for
function Match:CargoRoom(u)
    local n = u.def.cargo or 0
    if u.def.naval then n = n + self:Mod(self.factions[u.f], "hold") end
    return n
end

-- who fits inside a wooden horse
function SK.FitsHorse(d) return (d.class == "infantry" or d.class == "archer") and d.pop <= 1 end

-- the cost function a given unit walks (or sails) with
function Match:UCost(u, breach)
    if u.def.naval then return self:NavalCost(u.f) end
    if u.def.horse then return self:HorseCost(u.f) end
    local c = u.def.class
    return self:Cost(u.f, breach, c == "cavalry" or c == "siege")
end

-- Where a ship and people on land can meet: the beach nearest to (x, y) that this ship can sail to. land: the stretch of
-- land it has to be on (nil = any); far: how much the ship's own way counts. Returns land x, y and water x, y.
function Match:Landing(ship, x, y, land, far)
    local G = self.G
    local sea, _, shores = G:Waters()
    local si = G:Idx(math.floor(ship.x), math.floor(ship.y))
    local mine = si and sea[si]
    if not mine then return nil end
    far = far or 0.35
    local blk, best, bs = G.blk, nil, nil
    for k = 1, #shores do
        local s = shores[k]
        if s[5] == mine and (not land or s[6] == land) then
            local dx, dy = s[1] + 0.5 - x, s[2] + 0.5 - y
            local ex, ey = s[3] + 0.5 - ship.x, s[4] + 0.5 - ship.y
            local c = math.sqrt(dx * dx + dy * dy) + far * math.sqrt(ex * ex + ey * ey) + s[7] * 2
            if (not bs or c < bs) and blk[G:Idx(s[1], s[2])] == 0 and blk[G:Idx(s[3], s[4])] == 0 then best, bs = s, c end
        end
    end
    if best then return best[1] + 0.5, best[2] + 0.5, best[3] + 0.5, best[4] + 0.5 end
end

-- the stretch of land someone stands on
function Match:LandOf(x, y)
    local G = self.G
    local _, country = G:Waters()
    local i = G:Idx(math.floor(x), math.floor(y))
    if i and country[i] then return country[i] end
    local j = G:NearestOpen(x, y, self:Cost(0, false), 4)
    return j and country[j]
end

-- send people to one of our transports, and the transport to the beach nearest to them.
-- Returns how many go and how many asked; or nil and why not ("full", "shore")
function Match:SendAboard(f, ids, ship, queue)
    local list = {}
    for _, id in ipairs(ids) do
        local u = self.units[id]
        if u and u.f == f and not u.def.naval and not u.def.cargo and (not ship.def.horse or SK.FitsHorse(u.def)) then list[#list + 1] = u end
    end
    if #list == 0 then return 0, 0 end
    -- whoever is nearest goes first, as many as still fit
    table.sort(list, function(a, b)
        local da, db = (a.x - ship.x) ^ 2 + (a.y - ship.y) ^ 2, (b.x - ship.x) ^ 2 + (b.y - ship.y) ^ 2
        if da ~= db then return da < db end
        return a.id < b.id
    end)
    local room, go, sx, sy = self:CargoRoom(ship) - (ship.cargoPop or 0), {}, 0, 0
    for _, u in ipairs(list) do
        if u.def.pop <= room then
            room = room - u.def.pop
            go[#go + 1] = u
            sx, sy = sx + u.x, sy + u.y
        end
    end
    if #go == 0 then return nil, "full" end
    if ship.def.horse then
        -- it waits where it stands and they climb in
        ship.ord, ship.path = {}, nil
        for _, u in ipairs(go) do
            u.halt = nil
            self:Give(u, {t = "board", id = ship.id}, queue)
        end
        return #go, #list
    end
    sx, sy = sx / #go, sy / #go
    local lx, ly, wx, wy = self:Landing(ship, sx, sy, self:LandOf(go[1].x, go[1].y))
    if not lx then return nil, "shore" end
    for _, u in ipairs(go) do
        u.halt = nil
        self:Give(u, {t = "board", id = ship.id, x = lx, y = ly}, queue)
    end
    if (ship.x - wx) ^ 2 + (ship.y - wy) ^ 2 > 0.6 then self:Give(ship, {t = "move", x = wx, y = wy}) else ship.ord, ship.path = {}, nil end
    return #go, #list
end

-- take a unit aboard: it leaves the field until the ship lands it
function Match:Board(u, ship)
    if u.def.naval or u.def.cargo or not ship.def.cargo then return false end
    ship.cargo = ship.cargo or {}
    if (ship.cargoPop or 0) + u.def.pop > self:CargoRoom(ship) then return false end
    self:OffWall(u, true)
    if u.farm then
        local fb = self.blds[u.farm]
        if fb and fb.hands then fb.hands[u.id] = nil end
        u.farm = nil
    end
    self.ents[u.id] = nil
    self.units[u.id] = nil
    self.nUnits = math.max(0, (self.nUnits or 1) - 1)
    u.ord, u.path, u.tgt, u.aboard = {}, nil, nil, ship.id
    ship.cargo[#ship.cargo + 1] = u
    self.aboard = self.aboard or {}
    self.aboard[u.id] = ship.id
    ship.cargoPop = (ship.cargoPop or 0) + u.def.pop
    self:Emit({"board", u.id, ship.id, ship.f})
    return true
end

-- put everyone ashore on open land around (lx, ly), and send them on to (tx, ty) if there is somewhere to go; returns how
-- many landed
function Match:Unload(ship, lx, ly, tx, ty)
    if not ship.cargo or #ship.cargo == 0 then return 0 end
    local G = self.G
    local walk, _, country = self:Cost(ship.f, false), G:Waters()
    local home = self:LandOf(lx, ly)
    -- on this side of the cliffs only
    local function land(i) return country[i] == home and walk(i) or nil end
    local taken, left, out = {}, {}, {}
    for _, u in ipairs(ship.cargo) do
        local i = G:NearestOpen(lx, ly, land, 5, taken)
        if i then
            taken[i] = true
            local x, y = G:XY(i)
            u.x, u.y, u.aboard = x + 0.5, y + 0.5, nil
            u.ord, u.path = {}, nil
            if self.aboard then self.aboard[u.id] = nil end
            self.ents[u.id] = u
            self.units[u.id] = u
            self.nUnits = (self.nUnits or 0) + 1
            ship.cargoPop = ship.cargoPop - u.def.pop
            out[#out + 1] = u
            self:Emit({"unit", u.id})
        else
            left[#left + 1] = u
        end
    end
    ship.cargo = left
    if ship.def.horse and #out > 0 then ship.sprung, ship.quiet = self.t, nil end        -- the secret is out
    if tx and #out > 0 then self:GroupMove(out, {t = "move", x = tx, y = ty}, false) end
    return #out
end

function Match:DestroyBuilding(b, killer)
    local F = self.factions[b.f]
    if F then F.stats.bldLost = F.stats.bldLost + 1 end
    if killer and self.factions[killer] then
        local K = self.factions[killer]
        K.stats.razed = K.stats.razed + 1
    end
    self:RemoveBuilding(b)
end

---------------------------------------------------------------- passability

-- cost function for faction f. breach = enemy walls/gates count as expensive cells instead of blocked.
function Match:Cost(f, breach, noClimb)
    local key = f * 4 + (breach and 1 or 0) + (noClimb and 2 or 0)
    local fn = self.costCache[key]
    if fn then return fn end
    local G, ents = self.G, self.ents
    local ter, blk, road = G.ter, G.blk, G.road
    local M = self
    fn = function(i)
        local tt = ter[i]
        if tt == 1 or tt == 3 then return nil end
        -- climbing is slow: the path finder goes around a slope when the way round is short
        local base = 1
        if tt == 4 then
            if noClimb then return nil end
            base = 3
        end
        if road[i] then base = SK.ROAD_COST end
        local b = blk[i]
        if b == 0 then return base end
        local e = ents[b]
        if not e then return base end
        if e.kind == "b" then
            local d = e.def
            -- a wall or gate still in the works is only stakes and a plan on the ground: people walk across
            if (d.wall or d.gate) and not e.done then return base end
            if d.gate and e.done and (e.mode == "open" or (e.mode == "auto" and M:Allied(f, e.f))) then return min(1, base) end
            if breach and (d.wall or d.gate) and not M:Allied(f, e.f) then return 6 + e.hp / 120 end
        end
        return nil
    end
    self.costCache[key] = fn
    return fn
end

---------------------------------------------------------------- orders

local function unitIsOwned(M, f, id)
    local u = M.units[id]
    return u and u.f == f and u or nil
end

-- give an order to units. ord = {t = "move"|"amove"|"attack"|"gather"|"build"|"farm"|"stop", ...}
function Match:Order(f, ids, ord, queue)
    local list = {}
    for _, id in ipairs(ids) do
        local u = unitIsOwned(self, f, id)
        if u then list[#list + 1] = u end
    end
    if #list == 0 then return end
    if ord.t == "stop" then
        for _, u in ipairs(list) do
            u.ord = {}
            u.path = nil
            u.tgt = nil
            u.halt = true
        end
        return
    end
    for _, u in ipairs(list) do u.halt = nil end
    if ord.t == "move" or ord.t == "amove" then
        -- ships and walkers find their slots on different ground
        local sea, land = {}, {}
        for _, u in ipairs(list) do if u.def.naval then sea[#sea + 1] = u else land[#land + 1] = u end end
        if #land > 0 then self:GroupMove(land, ord, queue) end
        if #sea > 0 then self:GroupMove(sea, ord, queue) end
        return
    end
    for _, u in ipairs(list) do
        local o = {}
        for k, v in pairs(ord) do o[k] = v end
        self:Give(u, o, queue)
    end
end

function Match:Give(u, o, queue)
    if not queue then
        u.ord = {}
        u.path = nil
        u.tgt = nil
    end
    u.ord[#u.ord + 1] = o
end

-- move a group into formation around the target point.
-- the formation faces the way the group travels: spears and swords up front, horsemen on
-- the wings, archers behind them, engines and workers at the back. The column marches at
-- the pace of its slowest member, so it arrives together instead of strung out.
SK.FORMS = {"line", "box", "loose"}
local ROLE = {infantry = 1, cavalry = 2, worker = 4, archer = 3, siege = 5, ship = 1}

function Match:FormationSlots(n, form, sp)
    -- returns offsets {fwd, side} for n slots; row 0 is the front
    local cols
    if form == "box" then
        cols = math.max(2, math.ceil(math.sqrt(n)))
    else
        cols = math.max(3, math.ceil(math.sqrt(n * 3.2)))
    end
    if form == "loose" then sp = sp * 1.9 end
    local out = {}
    local rows = math.ceil(n / cols)
    for r = 0, rows - 1 do
        local left = n - r * cols
        local c = math.min(cols, left)
        for k = 0, c - 1 do
            -- the last, short rank is centred too; loose ranks are staggered
            local side = (k - (c - 1) / 2) * sp
            if form == "loose" and r % 2 == 1 then side = side + sp * 0.5 end
            out[#out + 1] = {-r * sp, side, r}
        end
    end
    return out
end

function Match:GroupMove(list, ord, queue)
    local G = self.G
    local tx, ty = ord.x, ord.y
    local n = #list
    local cost = self:UCost(list[1], false)
    if n == 1 then
        self:Give(list[1], {t = ord.t, x = tx, y = ty}, queue)
        return
    end
    local F = self.factions[list[1].f]
    local form = (F and F.form) or "line"
    -- where the group is now, and which way it will face
    local cx, cy, slow, rad, spread = 0, 0, math.huge, 0, 0
    for _, u in ipairs(list) do
        cx, cy = cx + u.x, cy + u.y
        slow = math.min(slow, u.def.speed)
        rad = math.max(rad, u.def.radius)
    end
    cx, cy = cx / n, cy / n
    for _, u in ipairs(list) do spread = math.max(spread, math.abs(u.x - cx) + math.abs(u.y - cy)) end
    local dx, dy = tx - cx, ty - cy
    local d = math.sqrt(dx * dx + dy * dy)
    if d < 0.5 then
        -- re-forming on the spot: keep the way the first one looks
        dx, dy = math.cos(list[1].yaw or 0), math.sin(list[1].yaw or 0)
    else
        dx, dy = dx / d, dy / d
    end
    local px, py = -dy, dx
    local yaw = (math.atan2 or math.atan)(dy, dx)
    -- who stands where
    table.sort(list, function(a, b)
        local ra, rb = ROLE[a.def.class] or 3, ROLE[b.def.class] or 3
        if ra ~= rb then return ra < rb end
        return a.id < b.id
    end)
    local sp = math.max(1, rad * 2 + 0.35)
    local slots = self:FormationSlots(n, form, sp)
    -- cavalry rides on the wings of the front rank instead of in it
    local horse = {}
    for _, u in ipairs(list) do if u.def.class == "cavalry" then horse[#horse + 1] = u end end
    local order = {}
    local nh = #horse
    if nh > 0 and nh < n and form ~= "box" then
        local foot = {}
        for _, u in ipairs(list) do if u.def.class ~= "cavalry" then foot[#foot + 1] = u end end
        slots = self:FormationSlots(#foot, form, sp)
        local front = 0
        for _, s in ipairs(slots) do if s[3] == 0 then front = math.max(front, math.abs(s[2])) end end
        for k, u in ipairs(horse) do
            local side = (k % 2 == 1) and 1 or -1
            local rank = math.floor((k - 1) / 2)
            slots[#slots + 1] = {-rank * sp, side * (front + sp * 1.4), 0, true}
        end
        for _, u in ipairs(foot) do order[#order + 1] = u end
        for _, u in ipairs(horse) do order[#order + 1] = u end
    else
        order = list
    end
    -- within each rank, the one standing furthest left takes the leftmost slot, so nobody crosses
    local byRank = {}
    for k, s in ipairs(slots) do
        local key = (s[4] and "w" or "r") .. s[3]
        byRank[key] = byRank[key] or {slots = {}, units = {}}
        byRank[key].slots[#byRank[key].slots + 1] = s
        byRank[key].units[#byRank[key].units + 1] = order[k]
    end
    local taken = {}
    local spd = (spread < 14) and slow or nil
    for _, grp in pairs(byRank) do
        table.sort(grp.slots, function(a, b) return a[2] < b[2] end)
        table.sort(grp.units, function(a, b)
            return (a.x - cx) * px + (a.y - cy) * py < (b.x - cx) * px + (b.y - cy) * py
        end)
        for k, u in ipairs(grp.units) do
            local s = grp.slots[k]
            local x = tx + dx * s[1] + px * s[2]
            local y = ty + dy * s[1] + py * s[2]
            local i = G:Idx(math.floor(x), math.floor(y))
            if not (i and (cost(i) or 9) <= 1 and not taken[i]) then
                i = G:NearestOpen(x, y, cost, 8, taken)
                if i then
                    local ix, iy = G:XY(i)
                    x, y = ix + 0.5, iy + 0.5
                else
                    x, y = tx, ty
                end
            end
            if i then taken[i] = true end
            self:Give(u, {t = ord.t, x = x, y = y, face = yaw, spd = spd, ref = d, t0 = self.t}, queue)
        end
    end
end

-- the formation a lord marches in from now on
function Match:SetForm(f, form)
    local F = self.factions[f]
    if not F then return end
    for _, v in ipairs(SK.FORMS) do if v == form then F.form = form return end end
end

-- right click: decide what to do from what is under the cursor
function Match:Smart(f, ids, x, y, tid, queue)
    local e = tid and self.ents[tid]
    if not e then
        -- a loaded transport told to go ashore: it sails to the nearest shore and lands its people there
        local i = self.G:Idx(math.floor(x), math.floor(y))
        local onLand = i and self.G.ter[i] ~= 3
        local rest = {}
        for _, id in ipairs(ids) do
            local u = unitIsOwned(self, f, id)
            if u and onLand and u.def.naval and u.def.cargo and (u.cargoPop or 0) > 0 then
                self:Give(u, {t = "unload", x = x, y = y}, queue)
            else
                rest[#rest + 1] = id
            end
        end
        self:Order(f, rest, {t = "move", x = x, y = y}, queue)
        return
    end
    -- our own transport clicked: everyone on foot goes aboard, and the ship sails to meet them
    if e.kind == "u" and e.f == f and e.def.cargo then
        local _, asked = self:SendAboard(f, ids, e, queue)
        if asked == 0 then self:Order(f, ids, {t = "move", x = x, y = y}, queue) end
        return
    end
    if e.kind == "c" then
        -- a chest: everyone on foot goes to pry it open (the first one there does it); ships and engines wait
        local hands, rest = {}, {}
        for _, id in ipairs(ids) do
            local u = unitIsOwned(self, f, id)
            if u then
                if u.def.naval or u.def.class == "siege" then rest[#rest + 1] = id else hands[#hands + 1] = id end
            end
        end
        self:Order(f, hands, {t = "open", id = e.id}, queue)
        self:Order(f, rest, {t = "move", x = x, y = y}, queue)
        return
    end
    -- a merchant sent to somebody's market (or to a village) trades there from now on
    if e.kind == "b" and self:TradeStop(f, e) then
        local rest = {}
        for _, id in ipairs(ids) do
            local u = unitIsOwned(self, f, id)
            if u and u.def.trade then
                u.partner = e.id
                self:Give(u, {t = "trade", id = e.id}, queue)
            else rest[#rest + 1] = id end
        end
        if #rest == 0 then return end
        ids = rest
    end
    -- archers sent to a wall of ours go up and hold it
    if e.kind == "b" and e.t == "wall" and e.f == f and e.done then
        ids = self:ManWall(f, ids, e, queue)
        if #ids == 0 then return end
    end
    local workers, others = {}, {}
    for _, id in ipairs(ids) do
        local u = unitIsOwned(self, f, id)
        if u then
            if u.def.class == "worker" then workers[#workers + 1] = id else others[#others + 1] = id end
        end
    end
    if e.kind == "n" then
        self:Order(f, workers, {t = "gather", id = e.id}, queue)
        self:Order(f, others, {t = "move", x = x, y = y}, queue)
    elseif e.kind == "b" and e.def.hall and e.f ~= f then
        -- a village is not torn down: it is taken, by standing in it
        self:Order(f, ids, {t = "amove", x = e.x + e.w / 2, y = e.y + e.h + 1}, queue)
    elseif e.kind == "b" then
        if self:Enemy(f, e.f) then
            self:Order(f, ids, {t = "attack", id = e.id}, queue)
        elseif e.f == f then
            if e.def.farm and e.done then
                -- as many farmers as the field has room for (the mill's techs make room for more)
                local room = self.FarmRoom and (self:FarmRoom(e) - self:FarmHands(e)) or 1
                for k, w in ipairs(workers) do
                    local u = self.units[w]
                    if k <= room or (u and u.farm == e.id) then self:Order(f, {w}, {t = "farm", id = e.id}, queue)
                    else others[#others + 1] = w end
                end
            elseif (not e.done) or e.hp < e.maxhp then
                self:Order(f, workers, {t = "build", id = e.id}, queue)
            elseif e.def.drop and #workers > 0 then
                -- drop off what they carry, then stay
                self:Order(f, workers, {t = "drop", id = e.id}, queue)
            else
                for _, w in ipairs(workers) do others[#others + 1] = w end
            end
            self:Order(f, others, {t = "move", x = x, y = y}, queue)
        else
            self:Order(f, ids, {t = "move", x = x, y = y}, queue)
        end
    elseif e.kind == "u" and not self:Enemy(f, e.f) and e.hp < e.maxhp and not e.def.naval then
        -- one of ours is hurt: the doctors go to him, the rest just walk over
        local med, rest = {}, {}
        for _, id in ipairs(ids) do
            local u = unitIsOwned(self, f, id)
            if u then if u.def.heal and u.id ~= e.id then med[#med + 1] = id else rest[#rest + 1] = id end end
        end
        self:Order(f, med, {t = "heal", id = e.id}, queue)
        self:Order(f, rest, {t = "move", x = e.x, y = e.y}, queue)
    elseif e.kind == "u" then
        if self:Enemy(f, e.f) then
            self:Order(f, ids, {t = "attack", id = e.id}, queue)
        else
            self:Order(f, ids, {t = "move", x = e.x, y = e.y}, queue)
        end
    end
end

function Match:PlaceBuilding(f, t, x, y, rot, builders, queue)
    local F = self.factions[f]
    local def = SK.Buildings[t]
    if not F or not def or not F.alive then return nil, "bad" end
    if not self:CanAfford(F, def.cost) then return nil, "cost" end
    local ok, why = self:CanPlace(f, t, x, y, rot)
    if not ok then return nil, why end
    if def.need and not F.techs[def.need] then return nil, "tech" end
    self:Pay(F, def.cost)
    local b = self:AddBuilding(f, t, x, y, rot, false)
    if builders and #builders > 0 then
        local w = {}
        for _, id in ipairs(builders) do
            local u = unitIsOwned(self, f, id)
            if u and u.def.class == "worker" then
                -- whoever is already building finishes that first: the new plot waits its turn
                local busy = false
                for _, o in ipairs(u.ord) do if o.t == "build" then busy = true end end
                if busy and not queue then
                    for k = #u.ord, 1, -1 do
                        if u.ord[k].t ~= "build" then table.remove(u.ord, k) end
                    end
                end
                if #u.ord < 24 then self:Give(u, {t = "build", id = b.id}, queue or busy) end
            end
        end
    end
    return b
end

-- cells of a straight wall line (8-connected)
function SK.WallLine(x0, y0, x1, y1, maxLen)
    local out = {}
    local dx, dy = abs(x1 - x0), abs(y1 - y0)
    local sx, sy = x0 < x1 and 1 or -1, y0 < y1 and 1 or -1
    local err = dx - dy
    local x, y = x0, y0
    for _ = 1, (maxLen or 60) do
        out[#out + 1] = {x, y}
        if x == x1 and y == y1 then break end
        local e2 = 2 * err
        if e2 > -dy then err = err - dy x = x + sx end
        if e2 < dx then err = err + dx y = y + sy end
    end
    return out
end

function Match:PlaceWall(f, t, x0, y0, x1, y1, builders)
    local F = self.factions[f]
    local def = SK.Buildings[t]
    if not F or not def then return 0 end
    if def.line then return self:PlaceLine(f, t, x0, y0, x1, y1, builders) end
    if not def.wall then return 0 end
    local placed, short = {}, false
    for _, c in ipairs(SK.WallLine(x0, y0, x1, y1)) do
        if self:CanPlace(f, t, c[1], c[2], 0) then
            if self:CanAfford(F, def.cost) then
                self:Pay(F, def.cost)
                placed[#placed + 1] = self:AddBuilding(f, t, c[1], c[2], 0, false)
            else short = true end
        end
    end
    if #placed > 0 and builders then
        local w = {}
        for _, id in ipairs(builders) do
            local u = unitIsOwned(self, f, id)
            if u and u.def.class == "worker" then w[#w + 1] = u end
        end
        -- builders take the pieces in order, nearest first
        for k, u in ipairs(w) do
            u.ord, u.path = {}, nil
            for j = 0, #placed - 1 do
                local b = placed[((k - 1) + j) % #placed + 1]
                u.ord[#u.ord + 1] = {t = "build", id = b.id}
            end
        end
    end
    return #placed, placed, short
end

-- a bridge or a road, piece by piece, from the end where the builders stand
function Match:PlaceLine(f, t, x0, y0, x1, y1, builders)
    local F, G, def = self.factions[f], self.G, SK.Buildings[t]
    local seen = F.kind == "human" and self.set.fog and not self.set.reveal and self.seen[self:VGroup(F)] or nil
    local plan = SK.LinePlan(t, G, x0, y0, x1, y1, function(i)
        local top = self.ents[G.blk[i]]
        if top and not (def.road and top.kind == "b" and top.def.gate) then return false end
        if def.road and G.occ[i] ~= 0 and not top then return false end      -- not across a field
        -- the course of a river is on everybody's map: a bridge is not left with a hole where nobody has been yet
        return not G.lay[i] and (not seen or seen[i] == true or (not def.road and G.ter[i] == 3))
    end)
    local w = {}
    for _, id in ipairs(builders or {}) do
        local u = unitIsOwned(self, f, id)
        if u and u.def.class == "worker" then w[#w + 1] = u end
    end
    -- a bridge joined to both shores may as well start on the builders' side
    if #plan > 1 and w[1] then
        local a, z = plan[1], plan[#plan]
        if (z[1] - w[1].x) ^ 2 + (z[2] - w[1].y) ^ 2 < (a[1] - w[1].x) ^ 2 + (a[2] - w[1].y) ^ 2 and (t ~= "bridge" or plan[1][5] ~= false) then
            local function onShore(c)
                for _, d in ipairs({{1, 0}, {-1, 0}, {0, 1}, {0, -1}}) do
                    local i = G:Idx(c[1] + d[1], c[2] + d[2])
                    if i and G.ter[i] ~= 3 and G.ter[i] ~= 1 then return true end
                end
            end
            if t ~= "bridge" or onShore(z) then
                local back = {}
                for k = #plan, 1, -1 do back[#back + 1] = plan[k] end
                plan = back
            end
        end
    end
    local placed, short = {}, false
    for _, c in ipairs(plan) do
        if not self:CanAfford(F, def.cost) then short = true break end
        self:Pay(F, def.cost)
        local b = self:AddBuilding(f, t, c[1], c[2], 0, false)
        b.z = c[4]
        placed[#placed + 1] = b
    end
    for k, u in ipairs(w) do
        if #placed > 0 then
            self:ReleaseFarm(u)
            u.ord, u.path = {}, nil
            -- everybody works at the near end of a bridge; along a road they spread out
            for j = 0, #placed - 1 do
                local b = placed[t == "bridge" and j + 1 or ((k - 1) * 2 + j) % #placed + 1]
                u.ord[#u.ord + 1] = {t = "build", id = b.id}
            end
        end
    end
    return #placed, placed, short, #plan
end

function Match:Train(f, bid, ut, n)
    local F = self.factions[f]
    local b = self.blds[bid]
    local def = SK.Units[ut]
    if not F or not b or b.f ~= f or not b.done or not def then return false end
    local ok = false
    for _, tr in ipairs(b.def.trains or {}) do if tr == ut then ok = true end end
    if not ok then return false end
    for _ = 1, n or 1 do
        if #b.q >= 8 or not self:CanAfford(F, def.cost) then break end
        self:Pay(F, def.cost)
        b.q[#b.q + 1] = {k = "u", id = ut, left = def.time}
    end
    return true
end

function Match:TechAvailable(F, tech, b)
    local d = SK.Techs[tech]
    if not d or F.techs[tech] or F.researching[tech] then return false end
    if d.req and not F.techs[d.req] then return false end
    if b and b.t ~= d.at then return false end
    return true
end

function Match:Research(f, bid, tech)
    local F = self.factions[f]
    local b = self.blds[bid]
    local d = SK.Techs[tech]
    if not F or not b or b.f ~= f or not b.done or not d then return false end
    if not self:TechAvailable(F, tech, b) then return false end
    if not self:CanAfford(F, d.cost) then return false end
    self:Pay(F, d.cost)
    F.researching[tech] = true
    b.q[#b.q + 1] = {k = "t", id = tech, left = d.time}
    return true
end

function Match:Cancel(f, bid, idx)
    local F = self.factions[f]
    local b = self.blds[bid]
    if not F or not b or b.f ~= f then return end
    if not b.done then
        -- cancelling a foundation refunds what was not built yet
        self:Refund(F, b.def.cost, 1 - b.prog * 0.5)
        self:RemoveBuilding(b, true)
        return
    end
    local it = b.q[idx or #b.q]
    if not it then return end
    table.remove(b.q, idx or #b.q)
    local cost = it.k == "u" and SK.Units[it.id].cost or (it.k == "h" and SK.HouseUp[(b.lvl or 0) + 1].cost) or SK.Techs[it.id].cost
    self:Refund(F, cost)
    if it.k == "t" then F.researching[it.id] = nil end
end

function Match:SetRally(f, bids, x, y, tid)
    for _, bid in ipairs(bids) do
        local b = self.blds[bid]
        if b and b.f == f then b.rally = {x = x, y = y, id = tid} end
    end
end

function Match:SetGate(f, bid, mode)
    local b = self.blds[bid]
    if b and b.f == f and b.def.gate and (mode == "auto" or mode == "open" or mode == "locked") then
        b.mode = mode
        self.costCache = {} -- passability changed; cached closures read live data, but keep it simple
        -- units of ours that path through it will re-path on their own
    end
end

function Match:Demolish(f, ids)
    for _, id in ipairs(ids) do
        local e = self.ents[id]
        if e and e.f == f then
            if e.kind == "u" then self:KillUnit(e) elseif e.kind == "b" then self:DestroyBuilding(e) end
        end
    end
end

-- research effects
function Match:ApplyTech(F, tech)
    local d = SK.Techs[tech]
    F.techs[tech] = true
    F.researching[tech] = nil
    F.stats.techs = F.stats.techs + 1
    for _, e in ipairs(d.eff) do
        F.mods[e[1]] = (F.mods[e[1]] or 0) + e[2]
    end
    if tech == "masonry" then
        for _, b in pairs(self.blds) do
            if b.f == F.i then
                local nm = self:MaxHP(F, b.def, true)
                b.hp = b.hp + (nm - b.maxhp)
                b.maxhp = nm
            end
        end
    end
end
