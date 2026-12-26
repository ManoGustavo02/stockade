-- Stockade: men where you would not expect them. Archers on top of a wall, soldiers inside a wooden horse, and the
-- guns of a warship. Pure Lua, like the rest of core/.
SK = SK or {}
local Match = SK.MatchMeta
local H = SK.OrderHandlers
local A = SK.ANIM

local floor, sqrt, min, max = math.floor, math.sqrt, math.min, math.max
local atan2 = math.atan2 or math.atan
local RectDist = SK.RectDist

local function d2(ax, ay, bx, by) return (ax - bx) ^ 2 + (ay - by) ^ 2 end

---------------------------------------------------------------- what a unit fights with

-- the arms a unit has right now: a warship changes its bows for guns once the port has learned how
function Match:Arms(u)
    if u.t == "warship" and self:Mod(self.factions[u.f], "shipguns") > 0 then return SK.ShipGuns end
    return u.def
end

---------------------------------------------------------------- archers on the wall

function SK.MansWalls(d) return d.class == "archer" and d.pop <= 1 end

-- one man to a piece, on the clicked one and along the wall from there. Whoever finds no place stays in the list
-- that comes back, together with everybody who does not belong up there.
function Match:ManWall(f, ids, wall, queue)
    local men, rest = {}, {}
    for _, id in ipairs(ids) do
        local u = self.units[id]
        if u and u.f == f and SK.MansWalls(u.def) then men[#men + 1] = u else rest[#rest + 1] = id end
    end
    if #men == 0 then return ids end
    -- places already given to somebody who is not among these
    local mine, taken = {}, {}
    for _, u in ipairs(men) do mine[u.id] = true end
    for _, u in pairs(self.units) do
        if u.f == f and not mine[u.id] then
            if u.wall then taken[u.wall] = true end
            for _, o in ipairs(u.ord) do if o.t == "mount" then taken[o.id] = true end end
        end
    end
    -- along the wall, nearest first: only pieces that touch one another
    local G, spots, seen, q, k = self.G, {}, {[wall.id] = true}, {wall}, 1
    while k <= #q and #spots < #men and k < 400 do
        local b = q[k]
        k = k + 1
        if not taken[b.id] then spots[#spots + 1] = b end
        for dy = -1, 1 do
            for dx = -1, 1 do
                local i = G:Idx(b.x + dx, b.y + dy)
                local n = i and self.blds[G.occ[i]]
                if n and not seen[n.id] and n.f == f and n.t == "wall" and n.done then seen[n.id] = true q[#q + 1] = n end
            end
        end
    end
    -- each place goes to the man closest to it
    for _, b in ipairs(spots) do
        local best, bd
        for j, u in ipairs(men) do
            local d = d2(u.x, u.y, b.x + 0.5, b.y + 0.5)
            if not bd or d < bd then best, bd = j, d end
        end
        local u = best and table.remove(men, best)
        if not u then break end
        u.halt = nil
        if u.wall ~= b.id or queue then self:Give(u, {t = "mount", id = b.id}, queue) else u.ord, u.path = {}, nil end
    end
    for _, u in ipairs(men) do rest[#rest + 1] = u.id end
    return rest
end

-- walk to the foot of it and up the ladder
function H.mount(M, u, o, dt)
    local b = M.blds[o.id]
    if not b or b.f ~= u.f or b.t ~= "wall" or not b.done then return true end
    local other = b.man and M.units[b.man]
    if other and other.wall == b.id and other.id ~= u.id then return true end
    if RectDist(u.x, u.y, b.x, b.y, 1, 1) - u.def.radius > 0.6 then
        local r = M:MoveTo(u, {rect = {b.x, b.y, 1, 1}, r = 0.35, key = "mw" .. b.id}, dt, false)
        if r == "fail" then return true end
        if r ~= "arrived" then return false end
    end
    u.path = nil
    u.yaw = atan2(b.y + 0.5 - u.y, b.x + 0.5 - u.x)
    u.anim = A.build
    o.climb = (o.climb or 0) + dt
    if o.climb < 0.9 then return false end
    u.wall, u.foot = b.id, {u.x, u.y}
    b.man = u.id
    -- facing out: away from the side he came up
    u.yaw = atan2(b.y + 0.5 - u.y, b.x + 0.5 - u.x)
    u.x, u.y, u.anim, u.moved = b.x + 0.5, b.y + 0.5, A.idle, false
    u.los = nil
    return true
end

-- down again, on the side he came up. quiet: he is not going to stand anywhere (dead, or on board)
function Match:OffWall(u, quiet)
    if not u.wall then return end
    local b = self.blds[u.wall]
    if b and b.man == u.id then b.man = nil end
    u.wall, u.path, u.los = nil, nil, nil
    if quiet then return end
    local fx, fy = u.x, u.y
    if u.foot then fx, fy = u.foot[1], u.foot[2] end
    u.foot = nil
    local i = self.G:NearestOpen(fx, fy, self:UCost(u, false), 6)
    if i then
        local x, y = self.G:XY(i)
        if floor(fx) == x and floor(fy) == y then u.x, u.y = fx, fy else u.x, u.y = x + 0.5, y + 0.5 end
    end
end

---------------------------------------------------------------- the wooden horse

local shipBoard, shipUnload = H.board, H.unload

function H.board(M, u, o, dt)
    local v = M.units[o.id]
    if not v or not v.def.horse then return shipBoard(M, u, o, dt) end
    if v.f ~= u.f or not SK.FitsHorse(u.def) or (v.cargoPop or 0) + u.def.pop > M:CargoRoom(v) then return true end
    if d2(u.x, u.y, v.x, v.y) <= (v.def.radius + 0.9) ^ 2 then
        M:Board(u, v)
        return true
    end
    local r = M:MoveTo(u, {x = v.x, y = v.y, r = v.def.radius + 0.7, key = "hb" .. v.id .. ":" .. floor(v.x * 2) .. ":" .. floor(v.y * 2)}, dt, false)
    if r == "fail" then
        o.tries = (o.tries or 0) + 1
        return o.tries > 5
    end
    return false
end

-- out they come, all round it, looking for a fight
function H.unload(M, u, o, dt)
    if not u.def.horse then return shipUnload(M, u, o, dt) end
    local men = {}
    for _, c in ipairs(u.cargo or {}) do men[#men + 1] = c end
    if #men == 0 then return true end
    M:Unload(u, u.x, u.y)
    u.quiet = nil
    return true
end
