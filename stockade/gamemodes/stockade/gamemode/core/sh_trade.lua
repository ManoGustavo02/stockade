-- Stockade: gold on the move. The market's prices, gifts between realms, the realms' own carts, and the merchants who
-- belong to nobody. Everything that rolls along a road can be robbed there. Pure Lua, like the rest of core/.
SK = SK or {}
local Match = SK.MatchMeta
local H = SK.OrderHandlers
local A = SK.ANIM

local floor, sqrt, min, max = math.floor, math.sqrt, math.min, math.max
local RectDist = SK.RectDist

local function dist(ax, ay, bx, by) return sqrt((ax - bx) ^ 2 + (ay - by) ^ 2) end

SK.CART_PAY = 0.5           -- gold for every cell between the two markets
SK.CART_SHARE = 0.4         -- what the other realm makes of the visit, of the same sum
SK.CART_MIN = 14            -- closer than this it is not worth the wheels

---------------------------------------------------------------- the market

function Match:HasMarket(f)
    for _, b in pairs(self.blds) do if b.f == f and b.done and b.def.market then return b end end
end

-- f sells (or buys) a lot of one material. Returns the gold that changed hands, or nil and why not.
function Match:Deal(f, res, buy, lots)
    local F = self.factions[f]
    if not F or not F.alive or not SK.PRICES[res] then return nil, "bad" end
    if not self:HasMarket(f) then return nil, "market" end
    self.prices = self.prices or {}
    local sum = 0
    for _ = 1, max(1, min(10, lots or 1)) do
        local p = self.prices[res] or 1
        local gold = SK.DealGold(res, p, buy, self:Mod(F, "fee"))
        if buy then
            if F.res.gold < gold then break end
            F.res.gold, F.res[res] = F.res.gold - gold, F.res[res] + SK.TRADE_LOT
        else
            if F.res[res] < SK.TRADE_LOT then break end
            F.res.gold, F.res[res] = F.res.gold + gold, F.res[res] - SK.TRADE_LOT
        end
        self.prices[res] = max(0.35, min(3, p * (buy and 1 + SK.TRADE_STEP or 1 - SK.TRADE_STEP)))
        sum = sum + gold
    end
    if sum == 0 then return nil, "cost" end
    F.stats.deals = (F.stats.deals or 0) + 1
    return sum
end

---------------------------------------------------------------- from one realm to another

-- a gift, a debt, or the price of being left alone: it reaches friend and foe alike
function Match:Tribute(f, to, res, n)
    local F, T = self.factions[f], self.factions[to]
    if not F or not T or f == to or to == 0 or not F.alive or not T.alive or not SK.RESIDX[res] then return nil, "bad" end
    n = min(floor(n or 0), floor(F.res[res]))
    if n < 1 then return nil, "cost" end
    F.res[res], T.res[res] = F.res[res] - n, T.res[res] + n
    F.stats.given, T.stats.got = (F.stats.given or 0) + n, (T.stats.got or 0) + n
    self:Emit({"tribute", f, to, res, n})
    -- a computer lord who has been paid keeps his word for a while: the more he got, the longer
    if T.kind == "ai" and self:Enemy(f, to) then
        local B = T.brain
        if B then
            B.paid = B.paid or {}
            local worth = n * (res == "gold" and 2.2 or (SK.PRICES[res] or 50) / 50)
            local from = max(self.t, B.paid[f] or 0)
            B.paid[f] = min(self.t + 900, from + worth * 0.9)
            if B.paid[f] - self.t >= 60 then
                if B.victim == f or (B.attacking and not B.victim) then
                    B.attacking, B.victim, B.target = false, nil, nil
                    B.nextWave = max(B.nextWave or 0, self.t + 60)
                    local ids = {}
                    for _, u in pairs(self.units) do if u.f == to and SK.IsSoldier(u.def) then ids[#ids + 1] = u.id end end
                    table.sort(ids)
                    self:Order(to, ids, {t = "move", x = B.bx or T.start[1], y = (B.by or T.start[2]) + 5})
                end
                self:Emit({"truce", f, to, floor(B.paid[f] - self.t)})
            end
        end
    end
    return n
end

-- has this computer lord been paid to look the other way?
function Match:PaidOff(F, by)
    local p = F.brain and F.brain.paid
    return p and p[by] and p[by] > self.t or false
end

---------------------------------------------------------------- carts

-- a place where a cart of realm f can do business
function Match:TradeStop(f, b)
    if not b or b.kind ~= "b" or not b.done then return false end
    return (b.def.market or b.def.hall) and true or false
end

local function mid(b) return b.x + b.w / 2, b.y + b.h / 2 end

-- the market of ours a cart comes home to: the nearest one that is not the place it trades with
function Match:CartHome(u, partner)
    local best, bd
    for _, b in pairs(self.blds) do
        if b.f == u.f and b.done and b.def.market and b.id ~= partner then
            local d = RectDist(u.x, u.y, b.x, b.y, b.w, b.h)
            if not bd or d < bd then best, bd = b, d end
        end
    end
    return best
end

-- somewhere to go without being told: friends first, then the free villages, then our own far market
function Match:CartPartner(u)
    local home = self:CartHome(u)
    if not home then return end
    local hx, hy = mid(home)
    local best, bs
    for _, b in pairs(self.blds) do
        if b.id ~= home.id and self:TradeStop(u.f, b) and (b.f == 0 or self:Allied(u.f, b.f)) then
            local x, y = mid(b)
            local d = dist(hx, hy, x, y)
            if d >= SK.CART_MIN and not (u.badStop and u.badStop[b.id] and self.t - u.badStop[b.id] < 90) then
                local s = min(d, 90) * (b.f == u.f and 0.55 or 1) - max(0, d - 90) * 0.5
                if not bs or s > bs then best, bs = b, s end
            end
        end
    end
    return best
end

function Match:CartIdle(u, dt)
    u.anim = A.idle
    if u.halt or u.f == 0 then return end
    u.scan = (u.scan or 0) - dt
    if u.scan > 0 then return end
    u.scan = 2 + self.rng()
    local b = u.partner and self.blds[u.partner]
    if not (b and self:TradeStop(u.f, b)) then b = self:CartPartner(u) end
    if b then u.partner = b.id self:Give(u, {t = "trade", id = b.id}) end
end

-- there and back again, until told otherwise
function H.trade(M, u, o, dt)
    if not u.def.trade then return true end
    local b = M.blds[o.id]
    local loaded = u.carry and u.carry.n > 0
    if not loaded and not M:TradeStop(u.f, b) then u.partner = nil return true end
    local home = M:CartHome(u, o.id)
    if not home then u.anim = A.idle return true end
    local to = loaded and home or b
    if (o.rest or 0) > 0 then
        -- crates off, crates on
        o.rest = o.rest - dt
        u.anim, u.path = A.idle, nil
        return false
    end
    local r = M:MoveTo(u, {rect = {to.x, to.y, to.w, to.h}, r = 0.45, key = "tr" .. to.id}, dt, false)
    if r == "fail" then
        o.fails = (o.fails or 0) + 1
        u.path = nil
        if o.fails < 4 then return false end
        u.badStop = u.badStop or {}
        u.badStop[o.id] = M.t
        u.partner = nil
        return true
    end
    if r ~= "arrived" then return false end
    o.fails, o.rest = 0, 2.5
    local F = M.factions[u.f]
    if loaded then
        local n = floor(u.carry.n + 0.5)
        F.res.gold = F.res.gold + n
        F.stats.gathered.gold = F.stats.gathered.gold + n
        F.stats.trips = (F.stats.trips or 0) + 1
        M:Emit({"gain", u.f, "gold", n, u.x, u.y})
        u.carry = nil
        return false
    end
    local ax, ay = mid(b)
    local hx, hy = mid(home)
    local d = dist(ax, ay, hx, hy)
    local own = b.f == u.f and 0.55 or 1
    local pay = max(1, floor(d * SK.CART_PAY * own * (1 + M:Mod(F, "caravan")) * (F.gmul or 1)))
    if d < SK.CART_MIN then pay = 1 end
    u.carry = {r = "gold", n = pay}
    local P = b.f ~= 0 and b.f ~= u.f and M.factions[b.f]
    if P and P.alive then
        local s = floor(d * SK.CART_PAY * SK.CART_SHARE)
        if s > 0 then
            P.res.gold = P.res.gold + s
            P.stats.gathered.gold = P.stats.gathered.gold + s
            M:Emit({"gain", b.f, "gold", s, u.x, u.y})
        end
    end
    return false
end

-- what was on it goes to whoever broke it
function Match:CartLost(u, killer)
    if not killer or killer == 0 then return end
    local K = self.factions[killer]
    if not K or not K.alive then return end
    local gold = 20 + floor((u.carry and u.carry.r == "gold" and u.carry.n or 0) + (u.goods or 0))
    K.res.gold = K.res.gold + gold
    K.stats.gathered.gold = K.stats.gathered.gold + gold
    K.stats.raided = (K.stats.raided or 0) + 1
    self:Emit({"gain", killer, "gold", gold, u.x, u.y})
    local r = ({"wood", "food", "iron", "stone"})[floor(self.rng() * 4) + 1]
    local n = 25 + floor(self.rng() * 30)
    K.res[r] = K.res[r] + n
    K.stats.gathered[r] = K.stats.gathered[r] + n
    self:Emit({"gain", killer, r, n, u.x, u.y})
end

---------------------------------------------------------------- merchants of no realm

local function roadEnd(M)
    -- somewhere along the rim of the field, on the main land
    local G = M.G
    local cost = M:Cost(0, false, true)
    for _ = 1, 30 do
        local a = floor(M.rng() * 4)
        local k = 0.1 + M.rng() * 0.8
        local x = a == 0 and 3 or (a == 1 and G.W - 4) or floor(G.W * k)
        local y = a == 2 and 3 or (a == 3 and G.H - 4) or floor(G.H * k)
        local i = G:NearestOpen(x, y, cost, 6)
        if i and (not M.mainLand or M.mainLand[i]) then
            local gx, gy = G:XY(i)
            local ok = true
            for _, F in ipairs(M.factions) do if dist(F.start[1], F.start[2], gx, gy) < 18 then ok = false end end
            if ok then return {x = gx + 0.5, y = gy + 0.5} end
        end
    end
end

-- once a second
function Match:CaravanTick()
    if self.set.caravans == false or self.t < 200 then return end
    self.caravans = self.caravans or {}
    for k = #self.caravans, 1, -1 do if not self.units[self.caravans[k]] then table.remove(self.caravans, k) end end
    if not self.caravanAt then self.caravanAt = self.t + 10 + self.rng() * 40 end
    if self.t < self.caravanAt then return end
    self.caravanAt = self.t + 100 + self.rng() * 70
    if #self.caravans >= max(1, min(4, floor(#self.factions / 2))) then return end
    -- from one place to the next: villages, anybody's market, or a road that leads out of the country
    local stops = {}
    for _, b in pairs(self.blds) do
        if self:TradeStop(0, b) then stops[#stops + 1] = {id = b.id, x = b.x + b.w / 2, y = b.y + b.h + 0.6} end
    end
    table.sort(stops, function(a, b) return a.id < b.id end)
    for _ = 1, 2 do stops[#stops + 1] = roadEnd(self) end
    local best, bs
    for _ = 1, 8 do
        local a, b = stops[floor(self.rng() * #stops) + 1], stops[floor(self.rng() * #stops) + 1]
        if a and b and a ~= b then
            local d = dist(a.x, a.y, b.x, b.y)
            local s = min(d, 110) + (b.id and 25 or 0) + self.rng() * 20
            if d > 24 and (not bs or s > bs) then best, bs = {a, b}, s end
        end
    end
    if not best then return end
    local a, b = best[1], best[2]
    local cost, taken = self:Cost(0, false, true), {}
    local function put(t)
        local i = self.G:NearestOpen(a.x, a.y, cost, 6, taken)
        if not i then return end
        taken[i] = true
        local x, y = self.G:XY(i)
        local u = self:AddUnit(0, t, x + 0.5, y + 0.5)
        u.quiet = true
        return u
    end
    local cart = put("cart")
    if not cart then return end
    cart.goods = 35 + floor(self.rng() * 45) + floor(min(60, self.t / 30))
    cart.carry = {r = "gold", n = 1}
    cart.laden = 0.75           -- heavy going: men on foot can catch up with it
    cart.ord = {{t = "journey", x = b.x, y = b.y, id = b.id}}
    self.caravans[#self.caravans + 1] = cart.id
    for k = 1, self.t > 1200 and 3 or 2 do
        local g = put(k == 2 and "archer" or "spearman")
        if g then g.ord = {{t = "escort", id = cart.id, k = k}} end
    end
end

-- off the field without a trace: through the market's gate, or over the hill
local function leave(M, u)
    M:KillUnit(u, nil, true)
end

function H.journey(M, u, o, dt)
    local r = M:MoveTo(u, {x = o.x, y = o.y, r = 1, key = "jo" .. floor(o.x) .. ":" .. floor(o.y)}, dt, false)
    if r == "moving" then return false end
    if r == "fail" then
        o.fails = (o.fails or 0) + 1
        if o.fails < 6 then u.path = nil return false end
    end
    local b = o.id and M.blds[o.id]
    local F = b and b.f ~= 0 and M.factions[b.f]
    if r == "arrived" and F and F.alive then
        local n = 15 + floor(u.goods * 0.4)
        F.res.gold = F.res.gold + n
        F.stats.gathered.gold = F.stats.gathered.gold + n
        M:Emit({"gain", F.i, "gold", n, u.x, u.y})
    end
    leave(M, u)
    return true
end

-- the guards walk beside the cart, and turn on whoever lays a hand on it
function H.escort(M, u, o, dt)
    local c = M.units[o.id]
    if u.hitAt and M.t - u.hitAt < 8 or (c and c.hitAt and M.t - c.hitAt < 8) then
        u.quiet = nil
        local e = M:NearestEnemy(0, u.x, u.y, 9, "u", function(x) return not x.def.naval and SK.IsSoldier(x.def) and x.f ~= 0 end)
        if e then
            table.insert(u.ord, 1, {t = "attack", id = e.id, auto = true, leash = 14, ox = u.x, oy = u.y})
            u.path = nil
            return false
        end
    end
    if not c then
        -- the cart is lost or has arrived: nothing left to guard
        o.lone = (o.lone or 0) + dt
        u.anim = A.idle
        if o.lone > 6 then leave(M, u) return true end
        return false
    end
    local a = (c.yaw or 0) + ({2.2, -2.2, 3.1})[o.k or 1]
    local x, y = c.x + math.cos(a) * 1.5, c.y + math.sin(a) * 1.5
    if dist(u.x, u.y, x, y) > 0.9 then
        local r = M:MoveTo(u, {x = x, y = y, r = 0.5, key = "es" .. floor(x) .. ":" .. floor(y)}, dt, false)
        if r == "fail" then u.path = nil end
        return false
    end
    u.path, u.anim = nil, A.idle
    return false
end

---------------------------------------------------------------- eggs

-- once a second: every coop with a field beside it brings a basket now and then
function Match:CoopTick()
    for _, b in pairs(self.blds) do
        if b.def.coop and b.done and b.f ~= 0 then
            local fd = b.field and self.blds[b.field]
            if not (fd and fd.f == b.f and fd.done) and (b.seekAt or 0) <= self.t then
                b.seekAt = self.t + 5
                fd = self:CoopField(b.f, b.x, b.y, b.id)
                b.field = fd and fd.id or nil
            end
            if b.field then
                b.eggs = (b.eggs or 0) + 1
                if b.eggs >= SK.COOP_EVERY then
                    b.eggs = 0
                    local F = self.factions[b.f]
                    if F.alive then
                        local n = floor(SK.COOP_FOOD * (F.gmul or 1) + 0.5)
                        F.res.food = F.res.food + n
                        F.stats.gathered.food = F.stats.gathered.food + n
                        self:Emit({"gain", b.f, "food", n, b.x + 1, b.y + 1})
                    end
                end
            end
        end
    end
end

-- prices find their way back
function Match:PriceTick()
    for r, p in pairs(self.prices or {}) do
        p = p + (1 - p) * 0.005
        self.prices[r] = math.abs(p - 1) < 0.004 and 1 or p
    end
end

-- on the ticks of the second the wild leaves free
local wild = Match.WildStep
function Match:WildStep()
    wild(self)
    local k = self.tick % 10
    if k == 7 then self:Safe(self.CoopTick)
    elseif k == 8 then self:Safe(self.CaravanTick)
    elseif k == 9 then self:Safe(self.PriceTick) end
end
