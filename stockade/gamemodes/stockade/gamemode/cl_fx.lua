-- Stockade: what happens between snapshots. Arrows in flight, stones, the fallen, dust and rubble.
SK = SK or {}
SK.FX = SK.FX or {}
local FX = SK.FX
local C = SK.C
local A = SK.A
local floor, min, max, sin, cos = math.floor, math.min, math.max, math.sin, math.cos

local UP = Vector(0, 0, 1)
FX.flying = FX.flying or {}
FX.corpses = FX.corpses or {}
FX.debris = FX.debris or {}
FX.foam = FX.foam or {}
FX.ships = FX.ships or {}
FX.loot = FX.loot or {}
FX.stuck = FX.stuck or {}
FX.falls = FX.falls or {}
FX.stumps = FX.stumps or {}
FX.pins = FX.pins or {}
FX.chunks = FX.chunks or {}
FX.marks = FX.marks or {}

function FX.Reset()
    FX.flying, FX.corpses, FX.debris, FX.foam, FX.ships, FX.loot = {}, {}, {}, {}, {}, {}
    FX.stuck, FX.falls, FX.stumps = {}, {}, {}
    FX.pins, FX.chunks, FX.marks = {}, {}, {}
end

local function cellToWorld(x, y, lift)
    local g = C.G
    local cx, cy = math.Clamp(x, 0, g.W - 1), math.Clamp(y, 0, g.H - 1)
    return Vector(g.ox + x * SK.CELL, g.oy + y * SK.CELL, g:Height(cx, cy) + (lift or 0))
end
FX.CellToWorld = cellToWorld

local function emitter(pos)
    if not FX.em or not FX.em:IsValid() then FX.em = ParticleEmitter(pos, false) end
    FX.em:SetPos(pos)
    return FX.em
end

local function dust(pos, n, size, col, life)
    local em = emitter(pos)
    col = col or {150, 132, 108}
    for k = 1, n do
        local p = em:Add("particle/particle_smokegrenade", pos + VectorRand() * size * 0.4)
        if p then
            p:SetVelocity(VectorRand() * size * 0.8 + Vector(0, 0, size * 0.5))
            p:SetDieTime((life or 1.6) * (0.7 + math.random() * 0.6))
            p:SetStartAlpha(110)
            p:SetEndAlpha(0)
            p:SetStartSize(size * 0.35)
            p:SetEndSize(size * (0.9 + math.random() * 0.5))
            p:SetRoll(math.random() * 360)
            p:SetRollDelta((math.random() - 0.5) * 0.8)
            p:SetColor(col[1], col[2], col[3])
            p:SetAirResistance(80)
            p:SetGravity(Vector(0, 0, 12))
            p:SetLighting(false)
        end
    end
end
FX.Dust = dust

local FLECK = {wood = "effects/fleck_wood1", stone = "effects/fleck_cement1", leaf = "effects/fleck_wood1", straw = "effects/fleck_wood1"}
local FLECK_COL = {wood = {176, 134, 88}, stone = {172, 168, 158}, leaf = {96, 128, 56}, straw = {214, 178, 100}, iron = {188, 112, 66}}
local function flecks(pos, n, kind, force)
    local em = emitter(pos)
    for k = 1, n do
        local p = em:Add(FLECK[kind] or FLECK.stone, pos + VectorRand() * 6)
        if p then
            p:SetVelocity(VectorRand() * force + Vector(0, 0, force * 1.2))
            p:SetDieTime(1.2 + math.random())
            p:SetStartAlpha(255)
            p:SetEndAlpha(255)
            local s = 2 + math.random() * 3
            p:SetStartSize(s)
            p:SetEndSize(s)
            p:SetRoll(math.random() * 360)
            p:SetRollDelta((math.random() - 0.5) * 12)
            p:SetGravity(Vector(0, 0, -600))
            p:SetCollide(true)
            p:SetBounce(0.3)
            local c = FLECK_COL[kind] or FLECK_COL.stone
            p:SetColor(c[1], c[2], c[3])
        end
    end
end
FX.Flecks = flecks

---------------------------------------------------------------- missiles

local function entPos(id)
    local u = C.units and C.units[id]
    if u then return Vector(SK.World.UnitPos(u)), u end
    local b = C.blds and C.blds[id]
    if b then return cellToWorld(b.x + b.w / 2, b.y + b.h / 2, 40), nil, b end
    return nil
end

-- where the shots of a building leave from
local LOOSE = {keep = 206, tower = 188}
-- how many arrows are seen for one shot: battlements and decks hold more than one bow
local VOLLEY = {keep = 3, tower = 2, warship = 3}
-- the middle of a body and how thick it is: that is where an arrow stops
local BODY = {knight = {44, 8}, ram = {52, 20}, catapult = {30, 16}, cannon = {30, 18}, warship = {26, 18}, transport = {26, 20}, king = {40, 6},
    wolf = {20, 8}, bear = {32, 14}, deer = {34, 7}}
local STONY = {wall = true, sgate = true, tower = true, keep = true, smithy = true, infirmary = true, foundry = true}
local METAL = {spearman = true, swordsman = true, knight = true, king = true}
local SIEGE = {ram = true, catapult = true, cannon = true, warship = true, transport = true}
local BEAST = {wolf = true, bear = true, deer = true}
FX.Beast = BEAST

-- the curve of a shot: as flat as a real one, and higher only when the land in between asks for it
local function lob(from, to, stone, flat)
    local d = to - from
    local len = max(1, d:Length2D())
    local h = len * (flat or (stone and 0.3 or 0.075)) * (0.94 + math.random() * 0.12)
    local g = C.G
    for q = 1, 7 do
        local k = q / 8
        local x, y = from.x + d.x * k, from.y + d.y * k
        local gz = g:Height(math.Clamp((x - g.ox) / SK.CELL, 0, g.W - 1), math.Clamp((y - g.oy) / SK.CELL, 0, g.H - 1))
        h = max(h, (gz + (stone and 40 or 18) - from.z - d.z * k) / (4 * k * (1 - k)))
    end
    return min(h, len * 0.8 + 60)
end

-- somebody takes a blow: the body gives way for a moment in the direction it came from
function FX.Flinch(u, dx, dy, power)
    if not u or SIEGE[u.t] then return end
    local l = math.sqrt(dx * dx + dy * dy)
    if l < 0.001 then return end
    u.struck = {t = CurTime(), x = dx / l, y = dy / l, p = power or 1}
end

-- powder: a tongue of fire, a hard white cloud pushed out of the mouth and a haze that hangs where they stand
function FX.Muzzle(p, dir, big)
    local em = emitter(p)
    local fl = em:Add("effects/fire_cloud1", p + dir * (big and 10 or 4))
    if fl then
        fl:SetVelocity(dir * (big and 260 or 120))
        fl:SetDieTime(0.09)
        fl:SetStartAlpha(255) fl:SetEndAlpha(0)
        fl:SetStartSize(big and 16 or 6) fl:SetEndSize(big and 30 or 11)
        fl:SetRoll(math.random() * 360)
    end
    for k = 1, big and 16 or 6 do
        local q = em:Add("particle/particle_smokegrenade", p + dir * (k * (big and 3 or 1.5)))
        if q then
            local sp = (big and 210 or 90) * (0.25 + math.random() * 0.9)
            q:SetVelocity(dir * sp + VectorRand() * (big and 26 or 11))
            q:SetAirResistance(big and 150 or 130)
            q:SetDieTime((big and 2.2 or 1.3) * (0.6 + math.random() * 0.8))
            q:SetStartAlpha(big and 170 or 130) q:SetEndAlpha(0)
            q:SetStartSize(big and 9 or 3.5) q:SetEndSize((big and 42 or 17) * (0.7 + math.random() * 0.6))
            q:SetRoll(math.random() * 360) q:SetRollDelta((math.random() - 0.5) * 1.2)
            local c = 206 + math.random(0, 30)
            q:SetColor(c, c, c)
            q:SetGravity(Vector(6, 3, big and 14 or 10))
        end
    end
    if p:DistToSqr(EyePos()) < 1800 * 1800 then
        local dl = DynamicLight(28100 + math.random(1, 4))
        if dl then
            dl.pos = p + dir * 8
            dl.r, dl.g, dl.b = 255, 190, 110
            dl.brightness = big and 4 or 2
            dl.Decay, dl.Size, dl.DieTime = 2400, big and 340 or 150, CurTime() + 0.12
        end
    end
    if big then util.ScreenShake(p, 2.4, 10, 0.35, 700) end
end

function FX.Projectile(ev)
    local now = CurTime()
    local from, u, b = entPos(ev.src)
    local ball, lead = ev.what == "ball", ev.what == "shot"
    local stone = ev.what == "stone" or ball
    local shots, spread = 1, 0
    if u then
        -- this is the moment the string (or the arm) lets go: the swing is timed around it
        u.hitAt = now
        local a = math.rad(u.ryaw or u.yaw)
        local fx, fy = cos(a), sin(a)
        -- out of the bucket; off the deck; off the string, right where the arrow was lying
        if ball then
            from = from + Vector(fx * 42, fy * 42, 33)
            FX.Muzzle(from, Vector(fx, fy, 0.06), true)
        elseif lead then
            from = from + Vector(fx * 37 + fy * 4, fy * 37 - fx * 4, 47)
            FX.Muzzle(from, Vector(fx, fy, 0.04), false)
        elseif stone then from = from + Vector(fx * -21, fy * -21, 68)
        elseif u.def and u.def.naval then from = from + Vector(0, 0, 48) shots, spread = VOLLEY[u.t] or 1, 30
        else from = from + Vector(fx * 13 + fy * 3, fy * 13 - fx * 3, 46) end
    elseif b then
        from.z = (b.bz or from.z - 40) + (LOOSE[b.t] or 70)
        -- from the side of the battlements that faces the target
        local tx, ty = ev.tx - (b.x + b.w / 2), ev.ty - (b.y + b.h / 2)
        local l = max(0.01, math.sqrt(tx * tx + ty * ty))
        from = from + Vector(tx / l, ty / l, 0) * b.w * SK.CELL * 0.36
        shots, spread = VOLLEY[b.t] or 1, b.w * SK.CELL * 0.2
    else
        from = cellToWorld(ev.x, ev.y, 46)
    end
    local to = cellToWorld(ev.tx, ev.ty, stone and 4 or 34)
    local tb = C.blds and C.blds[ev.tid]
    if tb then
        -- shots stop at the wall, not in the middle of the house
        local g = C.G
        local x0, y0 = g.ox + tb.x * SK.CELL + 8, g.oy + tb.y * SK.CELL + 8
        local x1, y1 = x0 + tb.w * SK.CELL - 16, y0 + tb.h * SK.CELL - 16
        if stone then to.z = to.z + (tb.def.farm and 0 or tb.def.wall and 52 or 44) end
        local d = to - from
        local k = 0
        if from.x < x0 then k = max(k, (x0 - from.x) / d.x) elseif from.x > x1 then k = max(k, (x1 - from.x) / d.x) end
        if from.y < y0 then k = max(k, (y0 - from.y) / d.y) elseif from.y > y1 then k = max(k, (y1 - from.y) / d.y) end
        if not tb.def.farm then to = from + d * math.Clamp(k, 0.1, 1) + Vector(0, 0, math.random(-14, stone and 8 or 22)) end
    end
    local dur = max(0.15, ev.dur / ((C.set and C.set.speed) or 1))
    local side = (to - from):Cross(Vector(0, 0, 1)):GetNormalized()
    for k = 1, shots do
        local f, t, late = from, to, 0
        if k > 1 then
            -- the others of the same volley: a breath later, a step aside, and they end up around the target
            f = from + side * spread * (k == 2 and 1 or -1)
            t = cellToWorld(ev.tx + (math.random() - 0.5) * 1.1, ev.ty + (math.random() - 0.5) * 1.1, 1)
            if tb then t = to + side * spread * (k == 2 and 1 or -1) * 0.8 + Vector(0, 0, math.random(-10, 14)) end
            late = 0.05 + math.random() * 0.11
        end
        FX.flying[#FX.flying + 1] = {what = ev.what, from = f, to = t, tid = k == 1 and ev.tid or nil, bld = tb, t0 = now + late,
            ball = ball, lead = lead, off = Vector((math.random() - 0.5) * 7, (math.random() - 0.5) * 7, math.random(-7, 8)),
            loose = k > 1, dur = dur, h = lob(f, t, stone, (ball and 0.05) or (lead and 0.012) or nil), roll = math.random() * 360, spin = (stone and 260 or 1080) * (math.random() < 0.5 and 1 or -1)}
    end
    SK.Snd.Play3D(ball and "cannon" or (lead and "musket" or (stone and "catapult" or "bow")), from, ball and 1 or 0.8)
    if stone and not ball then dust(from - Vector(0, 0, 30), 3, 26, {160, 146, 120}, 0.9) end
end

-- an arrow finds its mark: it stays in the body for a while and goes where the body goes
local function pin(u, f, dir)
    local yaw = u.ryaw or u.yaw or 0
    local body = BODY[u.t] or {35, 5}
    -- caught on a raised shield: it stays in the boards
    if u.block and CurTime() - u.block < 0.45 then body = {39, 15} end
    local a = math.rad(-yaw)
    local l = max(0.001, math.sqrt(dir.x * dir.x + dir.y * dir.y))
    -- the side of the body that faces the shot
    local wx, wy = -dir.x / l * body[2] + f.off.x * 0.4, -dir.y / l * body[2] + f.off.y * 0.4
    local ang = dir:Angle()
    ang:RotateAroundAxis(ang:Forward(), f.roll)
    local mine, first = 0, nil
    for i, p in ipairs(FX.pins) do if p.id == u.id then mine = mine + 1 first = first or i end end
    if mine >= 4 then table.remove(FX.pins, first) end
    FX.pins[#FX.pins + 1] = {id = u.id, x = wx * cos(a) - wy * sin(a), y = wx * sin(a) + wy * cos(a), z = body[1] + f.off.z * 0.8,
        p = ang.p, dy = ang.y - yaw, r = ang.r, t0 = CurTime()}
    if #FX.pins > 140 then table.remove(FX.pins, 1) end
    local at = SK.World.UnitPos(u) + Vector(wx, wy, body[1])
    SK.Snd.Play3D(SIEGE[u.t] and "hitwood" or "arrowhit", at, SIEGE[u.t] and 0.3 or 0.45)
    if SIEGE[u.t] then flecks(at, 2, "wood", 50)
    elseif METAL[u.t] then FX.Sparks(at, 2)
    else dust(at, 1, 7, {150, 128, 104}, 0.4) end
    FX.Flinch(u, dir.x, dir.y, 0.7)
end

function FX.Sparks(p, n)
    local em = emitter(p)
    for _ = 1, n do
        local q = em:Add("effects/spark", p)
        if q then
            q:SetVelocity(VectorRand() * 90 + Vector(0, 0, 60))
            q:SetDieTime(0.18 + math.random() * 0.14)
            q:SetStartAlpha(230) q:SetEndAlpha(0)
            q:SetStartSize(1.4) q:SetEndSize(0)
            q:SetStartLength(7) q:SetEndLength(1)
            q:SetColor(255, 214, 150)
            q:SetGravity(Vector(0, 0, -400))
        end
    end
end

-- the shield took it: steel rings (or the boards do), a few sparks, and nobody is hurt
function FX.Block(v, s)
    v.block = CurTime()
    v.struck = nil
    local a = math.rad(v.ryaw or v.yaw)
    if s then
        local q, w = SK.World.UnitPos(s), SK.World.UnitPos(v)
        a = math.atan2(q.y - w.y, q.x - w.x)
        FX.Flinch(v, w.x - q.x, w.y - q.y, 0.45)
    end
    local p = SK.World.UnitPos(v) + Vector(cos(a) * 17, sin(a) * 17, 39)
    FX.Sparks(p, v.t == "swordsman" and 7 or 3)
    if v.t == "spearman" then flecks(p, 3, "wood", 70) end
    SK.Snd.Play3D(v.t == "spearman" and "hitwood" or "shield", p, 0.75)
end

-- a blow with a weapon in the hand
function FX.Hit(ev)
    local s = C.units and C.units[ev.src]
    if s and SK.Cam.Warm then SK.Cam.Warm(s.x, s.y, 1) end
    local p, v, b = entPos(ev.tid)
    if ev.dmg == 3 then
        if s and not (s.def or SK.Units[s.t]).proj then s.hitAt = CurTime() end
        if v then FX.Block(v, s) end
        return
    end
    if s then s.hitAt = CurTime() end
    if not p then return end
    local a = s and math.rad(s.ryaw or s.yaw)
    if b then
        -- splinters where the blow really lands: at the wall in front of whoever strikes
        if s then
            local reach = s.t == "ram" and 62 or s.t == "bear" and 40 or (s.t == "spearman" and 44 or 30)
            p = SK.World.UnitPos(s) + Vector(cos(a) * reach, sin(a) * reach, s.t == "ram" and 32 or 36)
        else
            p = p + VectorRand() * 20
        end
        local heavy = ev.dmg == 2
        local kind = STONY[b.t] and "stone" or "wood"
        flecks(p, heavy and 16 or 4, kind, heavy and 190 or 110)
        if heavy then
            dust(p, 6, 36, kind == "stone" and {160, 156, 148} or {150, 128, 100}, 1.3)
            util.ScreenShake(p, 2, 9, 0.3, 600)
        end
        SK.Snd.Play3D(heavy and "ram" or "hitwood", p, heavy and 1 or 0.7)
        return
    end
    -- between the two, at the height of the chest
    local lift = v and v.t == "knight" and 46 or 35
    if s then
        local q = SK.World.UnitPos(s)
        local dx, dy = p.x - q.x, p.y - q.y
        local l = max(1, math.sqrt(dx * dx + dy * dy))
        p = p - Vector(dx / l * 7, dy / l * 7, 0)
        FX.Flinch(v, dx, dy, s.t == "knight" and 1.5 or 1)
    end
    p = p + Vector(0, 0, lift)
    if v and SIEGE[v.t] then
        flecks(p, 4, "wood", 100)
        SK.Snd.Play3D("hitwood", p, 0.6)
    elseif s and BEAST[s.t] then
        -- teeth and claws
        dust(p, 1, 9, {150, 130, 106}, 0.4)
        SK.Snd.Play3D(s.t == "bear" and "bear" or "wolf", p, 0.6)
    elseif s and s.t ~= "peasant" and v and METAL[v.t] then
        -- steel on steel: a few quick sparks
        FX.Sparks(p, 5)
        SK.Snd.Play3D("sword", p, 0.7)
    else
        dust(p, 2, 9, {150, 130, 106}, 0.45)
        SK.Snd.Play3D("blow", p, 0.6)
    end
end

-- the stone comes down: the ground jumps, pieces fly, and whoever stood close is thrown back
local function crash(p, b)
    local stone = b and STONY[b.t]
    local low = C.G:Height(math.Clamp((p.x - C.G.ox) / SK.CELL, 0, C.G.W - 1), math.Clamp((p.y - C.G.oy) / SK.CELL, 0, C.G.H - 1))
    dust(p, 9, 60, {140, 126, 104}, 2)
    -- a low ring of dust rolling outward
    local em = emitter(p)
    for k = 1, 14 do
        local a = k / 14 * math.pi * 2 + math.random() * 0.3
        local q = em:Add("particle/particle_smokegrenade", Vector(p.x, p.y, low + 8))
        if q then
            q:SetVelocity(Vector(cos(a) * 170, sin(a) * 170, 14))
            q:SetAirResistance(170)
            q:SetDieTime(0.9 + math.random() * 0.5)
            q:SetStartAlpha(120) q:SetEndAlpha(0)
            q:SetStartSize(8) q:SetEndSize(34 + math.random() * 14)
            q:SetRoll(math.random() * 360)
            q:SetColor(150, 136, 112)
        end
    end
    flecks(p, 16, (not b or stone) and "stone" or "wood", 240)
    for k = 1, 7 do
        local a, sp = math.random() * math.pi * 2, 60 + math.random() * 130
        FX.chunks[#FX.chunks + 1] = {p = p + VectorRand() * 5, v = Vector(cos(a) * sp, sin(a) * sp, 130 + math.random() * 190), t0 = CurTime(),
            s = 0.22 + math.random() * 0.3, a = Angle(math.random(0, 360), math.random(0, 360), 0), w = math.random(-500, 500)}
    end
    while #FX.chunks > 80 do table.remove(FX.chunks, 1) end
    if not b then
        FX.marks[#FX.marks + 1] = {p = Vector(p.x, p.y, low + 1.8), t0 = CurTime(), r = 34 + math.random() * 10}
        if #FX.marks > 30 then table.remove(FX.marks, 1) end
    end
    for _, u in pairs(C.units) do
        local q = SK.World.UnitPos(u)
        local dx, dy = q.x - p.x, q.y - p.y
        if dx * dx + dy * dy < 62 * 62 then FX.Flinch(u, dx, dy, 2) end
    end
    SK.Snd.Play3D("impact", p, 1)
    if b then SK.Snd.Play3D(stone and "lootstone" or "breakwood", p, 0.7) end
    util.ScreenShake(p, 3, 8, 0.4, 900)
end

-- the server says a stone has landed: usually the one we are watching, and then it tells its own story
function FX.Land(ev)
    local p = cellToWorld(ev.x, ev.y, 4)
    for _, f in ipairs(FX.flying) do
        if (f.what == "stone" or f.ball) and not f.told then
            local d = f.to - p
            if d.x * d.x + d.y * d.y < (f.bld and 260 or 60) ^ 2 then
                f.told = true
                return
            end
        end
    end
    crash(p)
end

---------------------------------------------------------------- water

local FOAM
local function addFoam(pos, vel, life, s0, s1, a0)
    if #FX.foam > 500 then table.remove(FX.foam, 1) end
    FX.foam[#FX.foam + 1] = {p = pos, v = vel, t0 = CurTime(), life = life, s0 = s0, s1 = s1, a0 = a0,
        rot = math.random() * 360, spin = (math.random() - 0.5) * 30}
end

function FX.Splash(pos, n, big)
    for k = 1, n do
        local a = math.random() * math.pi * 2
        local sp = (big and 70 or 35) * (0.4 + math.random() * 0.8)
        addFoam(pos + Vector(cos(a), sin(a), 0) * math.random() * 10, Vector(cos(a) * sp, sin(a) * sp, 0),
            1.4 + math.random() * 1.2, big and 18 or 10, big and 70 or 36, 200)
    end
    local em = emitter(pos)
    for k = 1, big and 14 or 6 do
        local p = em:Add("effects/splash2", pos + VectorRand() * 6)
        if p then
            p:SetVelocity(VectorRand() * 40 + Vector(0, 0, 90 + math.random() * 90))
            p:SetDieTime(0.6 + math.random() * 0.4)
            p:SetStartAlpha(200)
            p:SetEndAlpha(0)
            p:SetStartSize(4)
            p:SetEndSize(14)
            p:SetGravity(Vector(0, 0, -500))
            p:SetColor(220, 230, 240)
        end
    end
end

function FX.Ships(now, dt)
    if dt <= 0 then return end
    local seen = {}
    for id, u in pairs(C.units) do
        local d = SK.Units[u.t]
        if d and d.naval then
            seen[id] = true
            local p = SK.World.UnitPos(u)
            local st = FX.ships[id]
            if not st then st = {p = p, spd = 0, next = 0, ring = now + math.random() * 2} FX.ships[id] = st end
            local sp = (p - st.p):Length2D() / dt
            st.spd = Lerp(math.min(1, dt * 4), st.spd, sp)
            st.p = p
            local yaw = math.rad(u.ryaw or u.yaw or 0)
            local fx, fy = cos(yaw), sin(yaw)
            local rx, ry = -fy, fx
            local len = d.cargo and 46 or 54
            local z = p.z + 1.5
            if st.spd > 8 and now >= st.next then
                st.next = now + 0.05
                local k = math.Clamp(st.spd / 110, 0.3, 1)
                -- stern: two arms of a V spreading outward, and the churned line between them
                for side = -1, 1, 2 do
                    local sp0 = Vector(p.x - fx * len * 0.55 + rx * side * 12, p.y - fy * len * 0.55 + ry * side * 12, z)
                    addFoam(sp0, Vector(rx * side * 26 * k - fx * 8, ry * side * 26 * k - fy * 8, 0), 3.2, 12, 40 + 20 * k, 150 * k + 40)
                end
                addFoam(Vector(p.x - fx * len * 0.6, p.y - fy * len * 0.6, z), Vector(-fx * 10, -fy * 10, 0), 2.4, 16, 34, 120 * k)
                -- bow wave
                for side = -1, 1, 2 do
                    local bp = Vector(p.x + fx * len * 0.5 + rx * side * 8, p.y + fy * len * 0.5 + ry * side * 8, z)
                    addFoam(bp, Vector(rx * side * 40 * k, ry * side * 40 * k, 0), 1.1, 6, 22, 170 * k)
                end
            elseif st.spd <= 8 and now >= st.ring then
                -- at anchor: a slow ring now and then as the hull rocks
                st.ring = now + 1.8 + math.random() * 1.2
                addFoam(Vector(p.x, p.y, z), Vector(0, 0, 0), 3, len * 0.9, len * 1.9, 46)
            end
        end
    end
    for id in pairs(FX.ships) do
        if not seen[id] then
            -- gone from the snapshot: sunk (or hidden by fog); only splash if we watched it go down
            local st = FX.ships[id]
            FX.ships[id] = nil
            if st.dead then FX.Splash(st.p, 12, true) end
        end
    end
    -- draw the foam flat on the water
    if #FX.foam == 0 then return end
    FOAM = FOAM or Material("stockade/foam.png", "smooth")
    render.SetMaterial(FOAM)
    local keep = {}
    for _, f in ipairs(FX.foam) do
        local age = now - f.t0
        local k = age / f.life
        if k < 1 then
            keep[#keep + 1] = f
            local drag = 1 - math.min(0.85, age * 0.45)
            local pos = f.p + f.v * age * drag
            local size = f.s0 + (f.s1 - f.s0) * (1 - (1 - k) * (1 - k))
            local a = f.a0 * (1 - k) * (1 - k * 0.3)
            render.DrawQuadEasy(pos, UP, size, size, Color(236, 244, 250, a), f.rot + f.spin * age)
        end
    end
    FX.foam = keep
end

---------------------------------------------------------------- the fallen

function FX.Corpse(ev, u)
    local F = C.factions[ev.f]
    FX.corpses[#FX.corpses + 1] = {t = ev.t, x = ev.x, y = ev.y, yaw = ev.yaw, ci = F and F.col or 1, t0 = CurTime(), z = u and u.rz}
    if #FX.corpses > 120 then table.remove(FX.corpses, 1) end
    local p = cellToWorld(ev.x, ev.y, 10)
    if SK.Units[ev.t] and SK.Units[ev.t].naval then
        FX.Splash(p, 16, true)
        flecks(p, 12, "wood", 160)
        SK.Snd.Play3D("breakwood", p, 1)
    elseif BEAST[ev.t] then
        dust(p, 2, 20, {150, 134, 108}, 0.9)
        SK.Snd.Play3D(ev.t == "bear" and "bear" or (ev.t == "wolf" and "yelp" or "blow"), p, 0.7)
    elseif ev.t == "ram" or ev.t == "catapult" or ev.t == "cannon" then
        flecks(p, 14, "wood", 180)
        dust(p, 5, 50)
        SK.Snd.Play3D("breakwood", p, 1)
    else
        SK.Snd.Play3D("death", p, 0.7)
    end
end

function FX.Collapse(b)
    local g = C.G
    local stone = STONY[b.t]
    local c = cellToWorld(b.x + b.w / 2, b.y + b.h / 2, 20)
    local size = max(b.w, b.h) * SK.CELL
    dust(c, 6 + b.w * b.h, size * 0.7, stone and {150, 146, 138} or {140, 120, 96}, 3)
    flecks(c, 10 + b.w * 4, stone and "stone" or "wood", 160 + size * 0.5)
    SK.Snd.Play3D(stone and "collapse_stone" or "collapse_wood", c, 1)
    -- rubble stays a while
    FX.debris[#FX.debris + 1] = {x = b.x, y = b.y, w = b.w, h = b.h, stone = stone, t0 = CurTime(), bz = b.bz or c.z - 20}
end

function FX.Finished(b)
    local c = cellToWorld(b.x + b.w / 2, b.y + b.h / 2, 6)
    dust(c, 4 + b.w * 2, b.w * SK.CELL * 0.6, {160, 146, 120}, 1.4)
end

-- a felled tree tips over, hits the ground and leaves its stump; rocks and bushes just crumble
function FX.NodeGone(n)
    local name, x, y, z, yaw, sc = SK.World.NodeLook(n)
    local c = Vector(x, y, z + 24)
    if n.t == "tree" then
        -- it falls away from the axe
        local best, bd
        for _, u in pairs(C.units) do
            if u.t == "peasant" then
                local d = (u.x - n.x - 0.5) ^ 2 + (u.y - n.y - 0.5) ^ 2
                if d < 4 and (not bd or d < bd) then best, bd = u, d end
            end
        end
        local dir = best and math.deg(math.atan2(n.y + 0.5 - best.y, n.x + 0.5 - best.x)) or math.random() * 360
        FX.falls[#FX.falls + 1] = {name = name, pos = Vector(x, y, z), yaw = yaw, dir = dir, sc = sc, t0 = CurTime()}
        FX.stumps[#FX.stumps + 1] = {pos = Vector(x, y, z), yaw = yaw, sc = sc * 0.9, t0 = CurTime()}
        if #FX.stumps > 70 then table.remove(FX.stumps, 1) end
        flecks(c, 10, "wood", 90)
        SK.Snd.Play3D("treefall", c, 0.8)
    elseif n.t == "berries" then
        flecks(c, 12, "leaf", 70)
    else
        dust(c, 4, 40)
        flecks(c, 10, n.t == "iron" and "iron" or "stone", 110)
    end
end

-- what is left of a building: a low heap in the middle, beams and blocks thrown around it
local function rubble(w, h, stone)
    local key = "_rubble_" .. w .. "x" .. h .. (stone and "s" or "w")
    if not SK.Props[key] then
        local rng = w * 7 + h * 13 + (stone and 5 or 0)
        local function r() rng = (rng * 1103515245 + 12345) % 2147483648 return rng / 2147483648 end
        local X, Y = w * SK.CELL, h * SK.CELL
        local P = {}
        local function spot()
            local a, d = r() * 6.283, math.sqrt(r()) * 0.44
            return X * (0.5 + cos(a) * d), Y * (0.5 + sin(a) * d), 1 - d / 0.46
        end
        for k = 1, w * h * 2 do
            local x, y, m = spot()
            local s = (stone and 8 or 5) + r() * 8
            P[#P + 1] = {t = "ball", c = {x, y, m * 10}, r = {s, s * 0.85, s * 0.6}, n = {6, 3}, tile = stone and "stone" or (r() < 0.5 and "rough" or "dirt"), seed = k, j = 0.2, flat = true}
        end
        for k = 1, w * h * (stone and 1 or 2.5) do
            local x, y, m = spot()
            local a, L = r() * 6.283, 14 + r() * 24
            local dx, dy, up = cos(a) * L, sin(a) * L, r() * 14
            P[#P + 1] = {t = "cyl", c = {x - dx / 2, y - dy / 2, m * 10}, a = {dx, dy, up}, r = {2.6, 2.2}, n = 5, side = r() < 0.5 and "coal" or "timber"}
        end
        for k = 1, w * h do
            local x, y, m = spot()
            local s = 5 + r() * 7
            P[#P + 1] = {t = "box", p = {x, y, m * 8 - 2, x + s * 1.6, y + s, m * 8 + s * 0.6}, side = stone and "stone_d" or "planks_d", top = stone and "stone_top" or "planks_h"}
        end
        SK.Props[key] = P
    end
    return A.Prop(key, 1)
end

---------------------------------------------------------------- chests

local CHEST_PIECES = {wood = {"loot_wood", "loot_wood2"}, stone = {"loot_stone", "loot_stone2"},
    iron = {"loot_iron", "loot_iron2"}, food = {"loot_food", "loot_food2"}}
local RES_COL = {wood = Color(232, 190, 128), stone = Color(222, 220, 210), iron = Color(236, 164, 120), food = Color(236, 140, 150)}
local GLOW = Material("sprites/light_glow02_add")

local function chestBase(c)
    local g = C.G
    return Vector(g.ox + (c.x + 0.5) * SK.CELL, g.oy + (c.y + 0.5) * SK.CELL, g:Height(c.x + 0.5, c.y + 0.5)), c.var * 90 + 20
end

-- the lid flies open, light spills out and the materials jump into the air
function FX.ChestOpen(c)
    local pos, yaw = chestBase(c)
    SK.Snd.Play3D("chest", pos, 0.9)
    local pieces = {}
    local now = CurTime()
    local k = 0
    for _, r in ipairs(SK.RES) do
        local n = c.got and c.got[r] or 0
        if n > 0 then
            local count = math.Clamp(math.floor(n / 35), 2, 4)
            for j = 1, count do
                k = k + 1
                local a = math.rad(yaw) + (math.random() - 0.5) * 2.6
                local sp = 50 + math.random() * 70
                pieces[#pieces + 1] = {r = r, prop = CHEST_PIECES[r][(j % 2) + 1],
                    t0 = now + 0.18 + k * 0.05, pos = pos + Vector(0, 0, 12),
                    vel = Vector(math.cos(a) * sp, math.sin(a) * sp, 190 + math.random() * 90),
                    spin = Angle(math.random(-400, 400), math.random(-400, 400), math.random(-300, 300)),
                    ang = Angle(math.random(0, 360), math.random(0, 360), 0), bounces = 0}
            end
        end
    end
    -- floating counts, one line per material
    local lines = {}
    for _, r in ipairs(SK.RES) do
        if c.got and c.got[r] > 0 then lines[#lines + 1] = {"+" .. c.got[r] .. " " .. SK.T("r_" .. r), RES_COL[r]} end
    end
    FX.loot[#FX.loot + 1] = {c = c, pieces = pieces, t0 = now, pos = pos, lines = lines, by = c.by}
    FX.Dust(pos + Vector(0, 0, 10), 4, 26, {170, 150, 110}, 1.2)
end

-- the opener's position, so the materials can fly to it after they land
local function openerPos(L)
    local u = L.c.unit and C.units and C.units[L.c.unit]
    if u then return SK.World.UnitPos(u) + Vector(0, 0, 30) end
    return L.pos + Vector(0, 0, 60)
end

local function drawChest(c, now)
    local pos, yaw = chestBase(c)
    local lid, shake, sink = 0, 0, 0
    if c.opened then
        local age = now - c.opened
        -- open with a little bounce on the hinge, stay open, then settle into the ground and go
        local k = math.Clamp(age / 0.32, 0, 1)
        lid = 112 * (1 - (1 - k) ^ 3) + (age > 0.32 and math.sin(math.min(1, (age - 0.32) / 0.5) * math.pi) * 9 * math.max(0, 1 - (age - 0.32) * 2) or 0)
        if age > 24 then sink = (age - 24) * 10 end
    elseif c.prying and now - c.prying < 4 then
        -- someone is at the lock: the lid rattles
        shake = math.sin(now * 38) * 1.6
        lid = 3 + math.abs(math.sin(now * 23)) * 5
    elseif c.born and now - c.born < 0.6 then
        sink = (1 - (now - c.born) / 0.6) * 18
    end
    local m = Matrix()
    m:Translate(pos - Vector(0, 0, sink))
    m:Rotate(Angle(0, yaw + shake, 0))
    cam.PushModelMatrix(m)
    A.DrawMeshes(A.Prop("chest", 1))
    cam.PopModelMatrix()
    m:Translate(Vector(-9.5, 0, 13))
    m:Rotate(Angle(-lid, 0, 0))
    cam.PushModelMatrix(m)
    A.DrawMeshes(A.Prop("chest_lid", 1))
    cam.PopModelMatrix()
end

function FX.Chests(now, dt)
    local g = C.G
    if not C.chests then return end
    for id, c in pairs(C.chests) do
        if c.opened and (now - c.opened > 27 or SK.Hidden(c)) then C.chests[id] = nil
        elseif not SK.Hidden(c) then drawChest(c, now) end
    end
    -- loot in the air, on the ground, then off to whoever opened the chest
    local keep = {}
    for _, L in ipairs(FX.loot) do
        local age = now - L.t0
        if age < 4.2 then
            keep[#keep + 1] = L
            if age < 0.9 then
                render.SetMaterial(GLOW)
                local a = (1 - age / 0.9)
                render.DrawSprite(L.pos + Vector(0, 0, 18), 90 * a + 20, 60 * a + 14, Color(255, 210, 120, 200 * a))
                render.SetMaterial(A.mat)
            end
            local dest = age > 2.2 and openerPos(L)
            for _, p in ipairs(L.pieces) do
                if now >= p.t0 and not p.gone then
                    local pdt = math.min(dt, 0.05)
                    if not p.rest then
                        p.vel.z = p.vel.z - 620 * pdt
                        p.pos = p.pos + p.vel * pdt
                        p.ang = p.ang + p.spin * pdt
                        local gz = g:Height(math.Clamp((p.pos.x - g.ox) / SK.CELL, 0, g.W - 1), math.Clamp((p.pos.y - g.oy) / SK.CELL, 0, g.H - 1)) + 3
                        if p.pos.z < gz and p.vel.z < 0 then
                            p.pos.z = gz
                            p.bounces = p.bounces + 1
                            if p.bounces == 1 then
                                SK.Snd.Play3D(p.r == "iron" and "lootiron" or "lootwood", p.pos, 0.35)
                                FX.Dust(p.pos, 1, 10, {150, 132, 108}, 0.8)
                            end
                            if p.bounces >= 2 then
                                p.rest = true
                                p.ang = Angle(0, p.ang.y, 0)
                            else
                                p.vel = Vector(p.vel.x * 0.45, p.vel.y * 0.45, -p.vel.z * 0.32)
                                p.spin = p.spin * 0.4
                            end
                        end
                    end
                    local s = 1
                    local at = p.pos
                    if dest then
                        -- gathered up: each piece arcs over to the opener and shrinks away
                        local k = math.Clamp((age - 2.2 - (p.t0 - L.t0) * 0.6) / 0.7, 0, 1)
                        k = k * k
                        at = LerpVector(k, p.pos, dest) + Vector(0, 0, math.sin(k * math.pi) * 40)
                        s = 1 - k * 0.85
                        if k >= 1 then p.gone = true end
                    end
                    local m = Matrix()
                    m:Translate(at)
                    m:Rotate(p.ang)
                    if s < 1 then m:Scale(Vector(s, s, s)) end
                    cam.PushModelMatrix(m)
                    A.DrawMeshes(A.Prop(p.prop, 1))
                    cam.PopModelMatrix()
                end
            end
            -- the counts rise above the chest, facing the camera
            if age < 3.6 and #L.lines > 0 then
                local a = math.Clamp(math.min(age * 4, (3.6 - age) * 2), 0, 1)
                local ang = EyeAngles()
                ang:RotateAroundAxis(ang:Right(), 90)
                ang:RotateAroundAxis(ang:Up(), -90)
                local font = SK.F(30, "B")
                cam.Start3D2D(L.pos + Vector(0, 0, 70 + age * 18), ang, 0.4)
                for i, ln in ipairs(L.lines) do
                    local col = Color(ln[2].r, ln[2].g, ln[2].b, 255 * a)
                    draw.SimpleTextOutlined(ln[1], font, 0, (i - 1) * 34, col, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 2, Color(24, 16, 8, 230 * a))
                end
                cam.End3D2D()
                render.SetMaterial(A.mat)
            end
        end
    end
    FX.loot = keep
end

---------------------------------------------------------------- drawing

local mat = Matrix()
local function push(pos, ang)
    mat:Identity()
    mat:SetTranslation(pos)
    mat:SetAngles(ang)
    cam.PushModelMatrix(mat)
end

-- work: the sound and the chips come out at the very moment the tool lands
-- sound, what flies off, and where it lands in front of the worker (ahead, height)
local TOOL = {
    chop = {"chop", "wood", 30, 22},
    mine = {"pick", "stone", 28, 11},
    build = {"hammer", "wood", 25, 12},
    farm = {nil, "straw", 30, 9},
    forage = {nil, "leaf", 25, 20},
}
-- the doctor at work: now and then a pinch of herbs and a bit of light over the patient
local function mend(u, now)
    if (u.mendAt or 0) > now then return end
    u.mendAt = now + 0.9
    local p = SK.World.UnitPos(u)
    if p:DistToSqr(EyePos()) > 2200 * 2200 then return end
    local a = math.rad(u.ryaw or u.yaw)
    local at = p + Vector(cos(a) * 24, sin(a) * 24, 20)
    local em = emitter(at)
    for _ = 1, 4 do
        local q = em:Add("sprites/light_glow02_add", at + VectorRand() * 9)
        if q then
            q:SetVelocity(Vector(math.random(-8, 8), math.random(-8, 8), 22 + math.random() * 16))
            q:SetDieTime(0.9 + math.random() * 0.5)
            q:SetStartAlpha(170) q:SetEndAlpha(0)
            q:SetStartSize(4.5) q:SetEndSize(1)
            q:SetColor(150, 220, 110)
        end
    end
    flecks(at, 1, "leaf", 24)
end
local lastWork = {}

local function work(now)
    local eye = EyePos()
    for id, u in pairs(C.units) do
        if u.t == "doctor" and u.anim == 2 then mend(u, now) end
        local name = u.t == "peasant" and u.was
        local w = name and TOOL[name]
        local an = w and A.Anim(u.t, name)
        if an then
            local t = ((now + u.phase * 3) / an.dur) % 1
            local was = lastWork[id] or t
            if was < an.hit and t >= an.hit then
                local p = SK.World.UnitPos(u)
                if p:DistToSqr(eye) < 1900 * 1900 then
                    local a = math.rad(u.ryaw or u.yaw)
                    if w[1] then SK.Snd.Play3D(w[1], p, 0.55) end
                    local kind = w[2]
                    if name == "mine" and (u.carry or 0) == 3 then kind = "iron" end
                    local at = p + Vector(cos(a) * w[3], sin(a) * w[3], w[4])
                    flecks(at, w[1] and 4 or 2, kind, w[1] and 60 or 34)
                    if name == "mine" then dust(at, 1, 14, {166, 160, 148}, 0.7) end
                end
            end
            lastWork[id] = t
        else
            lastWork[id] = nil
        end
    end
end

-- a load set down at the door of a store: a soft knock and a little of what was carried
local THUD = {wood = "lootwood", food = "lootwood", stone = "lootstone", iron = "lootiron"}
local CRUMBS = {wood = "wood", stone = "stone", iron = "iron", food = "leaf"}
function FX.Deliver(res, x, y)
    local p = cellToWorld(x, y, 22)
    if p:DistToSqr(EyePos()) > 2400 * 2400 then return end
    SK.Snd.Play3D(THUD[res] or "lootwood", p, 0.3)
    flecks(p, 3, CRUMBS[res], 40)
end

-- smoke from the hearths, thin and slow; the smithy works hard
local HEARTH = {house = {96, 48, 128}, house_l2 = {94, 50, 165}, house_l3 = {90, 50, 203}, smithy = {97, 45, 134}, infirmary = {92, 36, 125}, foundry = {54, 62, 154}}
local BUSY = {smithy = true, foundry = true}
local function hearths(now)
    if (FX.nextHearth or 0) > now then return end
    FX.nextHearth = now + 0.45
    local g = C.G
    local eye = EyePos()
    for _, b in pairs(C.blds) do
        local h = b.done and not SK.Hidden(b) and (HEARTH[(string.gsub(SK.World.Look(b), "^house2", "house"))])
        if h and (BUSY[b.t] or (b.id + floor(now / 25)) % 3 ~= 0) then
            local lx, ly = h[1], h[2]
            lx, ly = A.Turn(lx, ly, b.def.w, b.def.h, b.rot)
            local p = Vector(g.ox + b.x * SK.CELL + lx, g.oy + b.y * SK.CELL + ly, (b.bz or g.oz) + h[3])
            if p:DistToSqr(eye) < 3000 * 3000 then
                local q = emitter(p):Add("particle/particle_smokegrenade", p)
                if q then
                    q:SetVelocity(Vector(8 + math.random() * 8, 4, 26 + math.random() * 8))
                    q:SetDieTime(4.5 + math.random() * 2)
                    q:SetStartAlpha(BUSY[b.t] and 90 or 54) q:SetEndAlpha(0)
                    q:SetStartSize(5) q:SetEndSize(34)
                    q:SetRoll(math.random() * 360) q:SetRollDelta(0.2)
                    local c = BUSY[b.t] and 78 or 168
                    q:SetColor(c, c, c + 4)
                    q:SetAirResistance(12)
                end
            end
        end
    end
end

local TRAIL
-- the thin wake an arrow draws in the air, along the curve it has just flown
local function wake(f, k, alpha)
    if not TRAIL then TRAIL = A.Image("sk_trail_1", "stockade/trail.png") end
    render.SetMaterial(TRAIL)
    local span = math.min(k, 0.2)
    local d, h = f.to - f.from, f.h
    local n = 7
    render.StartBeam(n)
    for i = 0, n - 1 do
        local q = k - span * (1 - i / (n - 1))
        local p = f.from + d * q + Vector(0, 0, h * 4 * q * (1 - q))
        render.AddBeam(p, 2.2, i / (n - 1), Color(236, 240, 246, 115 * alpha))
    end
    render.EndBeam()
end

function FX.Draw(now, dt)
    local g = C.G
    if not g then return end
    render.SetMaterial(A.mat)
    render.SetColorModulation(1, 1, 1)
    -- missiles
    local keep = {}
    for _, f in ipairs(FX.flying) do
        local k = (now - f.t0) / f.dur
        local arrow = f.what ~= "stone" and not f.ball
        local u = f.tid and C.units[f.tid]
        if arrow and k > 0 and k < 1 and not f.bld then
            if u then
                -- it was loosed at somebody, and bends a little after him if he runs
                local body = BODY[u.t] or {35, 5}
                f.to = LerpVector(1 - math.exp(-dt * 12), f.to, SK.World.UnitPos(u) + Vector(f.off.x * 0.4, f.off.y * 0.4, body[1] + f.off.z * 0.8))
            elseif f.tid and not f.lost then
                -- he fell before it came: it flies on and ends in the ground behind
                local d = f.to - f.from
                local l = max(1, d:Length2D())
                f.lost = cellToWorld((f.to.x + d.x / l * 26 - g.ox) / SK.CELL, (f.to.y + d.y / l * 26 - g.oy) / SK.CELL, 1)
            end
            if f.lost then f.to = LerpVector(1 - math.exp(-dt * 14), f.to, f.lost) end
        end
        local d = f.to - f.from
        if k < 0 then
            keep[#keep + 1] = f
        elseif k < 1 then
            keep[#keep + 1] = f
            local p = f.from + d * k + Vector(0, 0, f.h * 4 * k * (1 - k))
            local ang = (d + Vector(0, 0, f.h * 4 * (1 - 2 * k))):Angle()
            -- an arrow turns on its own shaft all the way; a stone tumbles
            ang:RotateAroundAxis(ang:Forward(), f.roll + (now - f.t0) * f.spin)
            if not arrow then ang:RotateAroundAxis(ang:Right(), (now - f.t0) * 200)
            else
                -- the shaft still quivers from the string for the first few yards
                local q = now - f.t0
                if q < 0.22 then ang:RotateAroundAxis(ang:Up(), sin(q * 95) * 3.2 * (1 - q / 0.22)) end
            end
            if arrow then wake(f, k, math.Clamp(k * 6, 0, 1)) render.SetMaterial(A.mat)
            elseif not f.ball and (f.puff or 0) < now then
                f.puff = now + 0.05
                dust(p, 1, 12, {170, 164, 150}, 0.6)
            end
            push(p, ang)
            A.DrawMeshes(A.Prop(f.lead and "bullet" or (arrow and "arrow" or (f.ball and "ball" or "shot")), 1))
            cam.PopModelMatrix()
        elseif not arrow then
            -- kept a moment longer, so the word from the server finds it
            if not f.boom then f.boom = true crash(f.to, f.bld and not f.bld.def.farm and f.bld or nil) end
            if k < 1 + 0.6 / f.dur and not f.told then keep[#keep + 1] = f end
        else
            local dir = (d + Vector(0, 0, -f.h * 4)):GetNormalized()
            if f.lead then
                -- lead does not stay sticking out of anybody
                if u and not f.bld then
                    FX.Flinch(u, dir.x, dir.y, 1.3)
                    if METAL[u.t] then FX.Sparks(f.to, 4) else dust(f.to, 2, 10, {150, 124, 104}, 0.5) end
                    SK.Snd.Play3D(SIEGE[u.t] and "hitwood" or "blow", f.to, 0.6)
                else
                    flecks(f.to, 5, f.bld and not STONY[f.bld.t] and "wood" or "stone", 110)
                    dust(f.to, 2, 12, {168, 156, 136}, 0.7)
                end
            elseif u and not f.bld then pin(u, f, dir)
            else
                -- it stays where it struck for a while: in the wall, or aslant in the turf
                local ang = dir:Angle()
                if not f.bld and ang.p < 28 then ang.p = 28 + math.random() * 14 end
                ang:RotateAroundAxis(ang:Forward(), f.roll)
                FX.stuck[#FX.stuck + 1] = {pos = f.to, ang = ang, t0 = now}
                if #FX.stuck > 120 then table.remove(FX.stuck, 1) end
                if f.bld then
                    flecks(f.to, 2, STONY[f.bld.t] and "stone" or "wood", 60)
                    if not f.loose then SK.Snd.Play3D(STONY[f.bld.t] and "lootstone" or "hitwood", f.to, 0.3) end
                else dust(f.to, 1, 9, {146, 130, 104}, 0.5) end
            end
        end
    end
    FX.flying = keep
    local pk = {}
    for _, q in ipairs(FX.pins) do
        local age = now - q.t0
        local u = C.units[q.id]
        if u and age < 7 then
            pk[#pk + 1] = q
            local yaw = u.ryaw or u.yaw or 0
            local a = math.rad(yaw)
            local at = SK.World.UnitPos(u) + Vector(q.x * cos(a) - q.y * sin(a), q.x * sin(a) + q.y * cos(a), q.z)
            local ang = Angle(q.p + (age < 0.4 and sin(age * 80) * 5 * (1 - age / 0.4) or 0), q.dy + yaw, q.r)
            local fw = ang:Forward()
            if at:DistToSqr(EyePos()) < 2600 * 2600 then
                -- at the end it slides out and is gone
                push(at - fw * (11 + max(0, age - 6.6) * 14), ang)
                A.DrawMeshes(A.Prop("arrow", 1))
                cam.PopModelMatrix()
            end
        end
    end
    FX.pins = pk
    local sk = {}
    for _, f in ipairs(FX.stuck) do
        local age = now - f.t0
        if age < 11 then
            sk[#sk + 1] = f
            -- the shaft still shivers right after the hit; in the end it sinks away instead of vanishing
            local a = Angle(f.ang.p, f.ang.y, f.ang.r)
            if age < 0.5 then a.p = a.p + sin(age * 70) * 5 * (1 - age * 2) end
            push(f.pos - a:Forward() * 10 - Vector(0, 0, max(0, age - 9.5) * 12), a)
            A.DrawMeshes(A.Prop("arrow", 1))
            cam.PopModelMatrix()
        end
    end
    FX.stuck = sk
    -- pieces of a stone that burst: they bounce, roll out and sink
    local ch = {}
    for _, q in ipairs(FX.chunks) do
        local age = now - q.t0
        if age < 5 then
            ch[#ch + 1] = q
            local st = min(dt, 0.05)
            if not q.rest then
                q.v.z = q.v.z - 640 * st
                q.p = q.p + q.v * st
                q.a = Angle(q.a.p + q.w * st, q.a.y + q.w * 0.6 * st, 0)
                local gz = g:Height(math.Clamp((q.p.x - g.ox) / SK.CELL, 0, g.W - 1), math.Clamp((q.p.y - g.oy) / SK.CELL, 0, g.H - 1)) + 7 * q.s
                if q.p.z < gz and q.v.z < 0 then
                    q.p.z = gz
                    if q.v.z > -70 then q.rest = true else q.v = Vector(q.v.x * 0.5, q.v.y * 0.5, -q.v.z * 0.34) q.w = q.w * 0.5 end
                end
            end
            local m = Matrix()
            m:Translate(q.p - Vector(0, 0, max(0, age - 4) * 8))
            m:Rotate(q.a)
            m:Scale(Vector(q.s, q.s, q.s))
            cam.PushModelMatrix(m)
            A.DrawMeshes(A.Prop("shot", 1))
            cam.PopModelMatrix()
        end
    end
    FX.chunks = ch
    -- and the bruise it leaves in the ground
    if #FX.marks > 0 then
        local mk = {}
        render.SetMaterial(A.shadow)
        render.OverrideDepthEnable(true, false)
        for _, q in ipairs(FX.marks) do
            local age = now - q.t0
            if age < 25 then
                mk[#mk + 1] = q
                render.DrawQuadEasy(q.p, UP, q.r * 2, q.r * 2, Color(255, 255, 255, 96 * math.Clamp((25 - age) / 6, 0, 1)), 0)
            end
        end
        render.OverrideDepthEnable(false)
        render.SetMaterial(A.mat)
        FX.marks = mk
    end
    -- trees on their way down, and the stumps they leave
    local fk = {}
    for _, f in ipairs(FX.falls) do
        local age = now - f.t0
        if age < 5.5 then
            fk[#fk + 1] = f
            local t = min(1, age / 1.25)
            local tilt = 87 * t * t * t
            if age > 1.25 then
                tilt = 87 - math.abs(sin((age - 1.25) * 9)) * 5 * max(0, 1 - (age - 1.25) * 2)
                if not f.hit then
                    f.hit = true
                    local dir = Angle(0, f.dir, 0):Forward()
                    for q = 1, 3 do
                        dust(f.pos + dir * (q * 30) + Vector(0, 0, 8), 2, 34, {150, 136, 108}, 1.4)
                        flecks(f.pos + dir * (24 + q * 24) + Vector(0, 0, 14), 7, "leaf", 110)
                    end
                    SK.Snd.Play3D("hitwood", f.pos, 0.7)
                end
            end
            local m = Matrix()
            m:Translate(f.pos - Vector(0, 0, age > 3.8 and (age - 3.8) * 22 or 0))
            m:Rotate(Angle(0, f.dir, 0))
            m:Rotate(Angle(tilt, 0, 0))
            m:Rotate(Angle(0, f.yaw - f.dir, 0))
            m:Scale(Vector(f.sc, f.sc, f.sc))
            cam.PushModelMatrix(m)
            A.DrawMeshes(A.Prop(f.name, 1))
            cam.PopModelMatrix()
        end
    end
    FX.falls = fk
    local st = {}
    for _, f in ipairs(FX.stumps) do
        local age = now - f.t0
        if age < 90 then
            st[#st + 1] = f
            push(f.pos - Vector(0, 0, age > 84 and (age - 84) * 3 or 0), Angle(0, f.yaw, 0))
            A.DrawMeshes(A.Prop("stump", 1))
            cam.PopModelMatrix()
        end
    end
    FX.stumps = st
    -- the fallen: they drop, lie a while, then the ground takes them
    local ck = {}
    for _, c in ipairs(FX.corpses) do
        local age = now - c.t0
        if age < 14 then
            ck[#ck + 1] = c
            local p = cellToWorld(c.x, c.y, 0)
            if c.z then p.z = c.z end
            if age > 11 then p.z = p.z - (age - 11) * 9 end
            local r = A.RigOf(c.t)
            local an = r and r.anims.dead
            if an then
                local f = min(an.n - 1, floor(age / an.dur * (an.n - 1)))
                push(p, Angle(0, c.yaw, 0))
                local plain, tint = A.RigFrame(c.t, "dead", f, c.ci)
                if plain then A.DrawMeshes(plain) A.DrawMeshes(tint) end
                cam.PopModelMatrix()
            end
        end
    end
    FX.corpses = ck
    -- rubble
    local dk = {}
    for _, d in ipairs(FX.debris) do
        local age = now - d.t0
        if age < 60 then
            dk[#dk + 1] = d
            -- comes up out of the dust, sinks away at the end
            local z = d.bz - max(0, 0.6 - age) * 30 - max(0, age - 50) * 3
            push(Vector(g.ox + d.x * SK.CELL, g.oy + d.y * SK.CELL, z), Angle(0, 0, 0))
            A.DrawMeshes(rubble(d.w, d.h, d.stone))
            cam.PopModelMatrix()
        end
    end
    FX.debris = dk
    -- chests on the field and what jumps out of them
    FX.Chests(now, dt)
    render.SetMaterial(A.mat)
    -- ships: a foam wake opening behind the stern, a curl of spray at the bow, slow rings at rest
    FX.Ships(now, dt)
    -- burning buildings: smoke when badly hurt
    if (FX.nextSmoke or 0) < now then
        FX.nextSmoke = now + 0.35
        for _, b in pairs(C.blds) do
            if b.done and b.hp < b.maxhp * 0.5 and not b.def.wall and not SK.Hidden(b) then
                local c = cellToWorld(b.x + b.w / 2 + (math.random() - 0.5) * b.w * 0.6, b.y + b.h / 2 + (math.random() - 0.5) * b.h * 0.6, 40 + b.w * 10)
                local em = emitter(c)
                local p = em:Add("particle/particle_smokegrenade", c)
                if p then
                    p:SetVelocity(Vector(math.random(-10, 10), math.random(-10, 10), 50))
                    p:SetDieTime(3)
                    p:SetStartAlpha(b.hp < b.maxhp * 0.25 and 160 or 90)
                    p:SetEndAlpha(0)
                    p:SetStartSize(20)
                    p:SetEndSize(70)
                    p:SetColor(50, 46, 42)
                    p:SetRollDelta(0.3)
                end
                if b.hp < b.maxhp * 0.25 then
                    local fp = em:Add("effects/fire_cloud1", c - Vector(0, 0, 20))
                    if fp then
                        fp:SetVelocity(Vector(0, 0, 40))
                        fp:SetDieTime(0.6)
                        fp:SetStartAlpha(220)
                        fp:SetEndAlpha(0)
                        fp:SetStartSize(14)
                        fp:SetEndSize(4)
                    end
                end
            end
        end
    end
    work(now)
    hearths(now)
end
