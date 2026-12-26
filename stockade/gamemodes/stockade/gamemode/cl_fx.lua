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
FX.ships = FX.ships or {}
FX.loot = FX.loot or {}
FX.stuck = FX.stuck or {}
FX.falls = FX.falls or {}
FX.stumps = FX.stumps or {}
FX.pins = FX.pins or {}
FX.marks = FX.marks or {}

function FX.Reset()
    FX.flying, FX.corpses, FX.debris, FX.ships, FX.loot = {}, {}, {}, {}, {}
    FX.stuck, FX.falls, FX.stumps = {}, {}, {}
    FX.pins, FX.marks = {}, {}
    FX.NoFoam()
end

-- lists are gone through in place: what is still wanted moves up, and the rest is dropped from the end
local function trim(l, n) for k = #l, n + 1, -1 do l[k] = nil end end

local function cellToWorld(x, y, lift)
    local g = C.G
    local cx, cy = math.Clamp(x, 0, g.W - 1), math.Clamp(y, 0, g.H - 1)
    return Vector(g.ox + x * SK.CELL, g.oy + y * SK.CELL, g:Height(cx, cy) + (lift or 0))
end
FX.CellToWorld = cellToWorld

-- smoke, chips, sparks, water and fire are made in cl_smoke.lua
local dust, flecks = FX.Dust, FX.Flecks

---------------------------------------------------------------- missiles

local function entPos(id)
    local u = C.units and C.units[id]
    if u then return Vector(SK.World.UnitPos(u)), u end
    local b = C.blds and C.blds[id]
    if b then return cellToWorld(b.x + b.w / 2, b.y + b.h / 2, 40), nil, b end
    return nil
end
-- the wounds, the blows and the water ask for the plain numbers of a place, not for another vector
local function heightAt(x, y)
    local g = C.G
    return g:Height(math.Clamp((x - g.ox) / SK.CELL, 0, g.W - 1), math.Clamp((y - g.oy) / SK.CELL, 0, g.H - 1))
end

-- where the shots of a building leave from
local LOOSE = {keep = 206, tower = 188}
-- how many arrows are seen for one shot: battlements and decks hold more than one bow
local VOLLEY = {keep = 3, tower = 2, warship = 3}
-- the middle of a body and how thick it is: that is where an arrow stops
local BODY = {knight = {44, 8}, ram = {52, 20}, catapult = {30, 16}, cannon = {30, 18}, warship = {26, 18}, transport = {26, 20}, trojan = {50, 20}, cart = {26, 14}, king = {40, 6},
    wolf = {20, 8}, bear = {32, 14}, deer = {34, 7}}
local STONY = {wall = true, sgate = true, tower = true, keep = true, smithy = true, infirmary = true, foundry = true}
local METAL = {spearman = true, swordsman = true, knight = true, king = true}
local SIEGE = {ram = true, catapult = true, cannon = true, warship = true, transport = true, trojan = true, cart = true}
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

-- the gun ports of a warship: how far along the hull, how far out, how high
local PORTS, PORT_Y, PORT_Z = {-6, 20, -32}, 31, 10

function FX.Projectile(ev)
    local now = CurTime()
    local from, u, b = entPos(ev.src)
    local ball, lead = ev.what == "ball", ev.what == "shot"
    local stone = ev.what == "stone" or ball
    local shots, spread, broad = 1, 0, nil
    if u then
        -- this is the moment the string (or the arm) lets go: the swing is timed around it
        u.hitAt = now
        local a = math.rad(u.ryaw or u.yaw)
        local fx, fy = cos(a), sin(a)
        -- out of the bucket; off the deck; off the string, right where the arrow was lying
        if ball and u.def and u.def.naval then
            -- a broadside, from the side that looks at the target: the ports speak one after the other
            local F = C.factions[u.f]
            if F then F.gunned = true end
            local to = cellToWorld(ev.tx, ev.ty)
            local side = (to.x - from.x) * -fy + (to.y - from.y) * fx > 0 and 1 or -1
            broad = {x = from.x, y = from.y, z = from.z + PORT_Z, fx = fx, fy = fy, rx = -fy * side, ry = fx * side}
            shots = 3
            u.recoil = {t = now, side = side}
        elseif ball then
            from = from + Vector(fx * 42, fy * 42, 33)
            FX.Muzzle(from, Vector(fx, fy, 0.06), true, from.z - 33)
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
        local low = tb.def.line or SK.World.IsField(tb.def)
        if stone then to.z = to.z + (low and 0 or tb.def.wall and 52 or 44) end
        local d = to - from
        local k = 0
        if from.x < x0 then k = max(k, (x0 - from.x) / d.x) elseif from.x > x1 then k = max(k, (x1 - from.x) / d.x) end
        if from.y < y0 then k = max(k, (y0 - from.y) / d.y) elseif from.y > y1 then k = max(k, (y1 - from.y) / d.y) end
        if low then tb = nil
            if not stone then to.z = to.z - 30 end
        else to = from + d * math.Clamp(k, 0.1, 1) + Vector(0, 0, math.random(-14, stone and 8 or 22)) end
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
        local gun
        if broad then
            local px = PORTS[k] or 0
            f = Vector(broad.x + broad.fx * px + broad.rx * PORT_Y, broad.y + broad.fy * px + broad.ry * PORT_Y, broad.z)
            late = (k - 1) * (0.13 + math.random() * 0.05)
            gun = Vector(broad.rx, broad.ry, 0.05)
        end
        FX.flying[#FX.flying + 1] = {what = ev.what, from = f, to = t, tid = k == 1 and ev.tid or nil, bld = tb, t0 = now + late,
            ball = ball, lead = lead, off = Vector((math.random() - 0.5) * 7, (math.random() - 0.5) * 7, math.random(-7, 8)),
            loose = k > 1, gun = gun, dur = dur, h = lob(f, t, stone, (ball and 0.05) or (lead and 0.012) or nil), roll = math.random() * 360, spin = (stone and 260 or 1080) * (math.random() < 0.5 and 1 or -1)}
    end
    if broad then return end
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
    local fx, fy = dir.x / l, dir.y / l
    SK.Snd.Play3D(SIEGE[u.t] and "hitwood" or "arrowhit", at, SIEGE[u.t] and 0.3 or 0.45)
    if SIEGE[u.t] or (u.block and CurTime() - u.block < 0.45) then FX.Spray(at.x, at.y, at.z, fx, fy, 3, "wood", 60, 0.6)
    elseif METAL[u.t] then FX.Sparks(at, 3, -fx, -fy)
    else FX.Blood(at.x, at.y, at.z, fx, fy, 2) end
    FX.Flinch(u, dir.x, dir.y, 0.7)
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
    FX.Sparks(p, v.t == "swordsman" and 7 or 3, cos(a), sin(a))
    if v.t == "spearman" then FX.Spray(p.x, p.y, p.z, -cos(a), -sin(a), 3, "wood", 70, 0.6) end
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
        local dx, dy = a and cos(a) or 0, a and sin(a) or 0
        if not heavy then
            FX.Spray(p.x, p.y, p.z, dx, dy, 4, kind, 105, 0.8)
            if kind == "stone" and s and METAL[s.t] then FX.Sparks(p, 2, -dx, -dy) end
        else
            FX.Breach(p.x, p.y, p.z, dx, dy, kind == "stone", false)
            util.ScreenShake(p, 2, 9, 0.3, 600)
        end
        SK.Snd.Play3D(heavy and "ram" or "hitwood", p, heavy and 1 or 0.7)
        return
    end
    -- between the two, at the height of the chest
    local lift = v and v.t == "knight" and 46 or 35
    local hx, hy = 0, 0
    if s then
        local q = SK.World.UnitPos(s)
        local dx, dy = p.x - q.x, p.y - q.y
        local l = max(1, math.sqrt(dx * dx + dy * dy))
        hx, hy = dx / l, dy / l
        p = p - Vector(hx * 7, hy * 7, 0)
        FX.Flinch(v, dx, dy, s.t == "knight" and 1.5 or 1)
    end
    p = p + Vector(0, 0, lift)
    if v and SIEGE[v.t] then
        FX.Spray(p.x, p.y, p.z, hx, hy, 5, "wood", 100, 0.8)
        SK.Snd.Play3D("hitwood", p, 0.6)
    elseif s and BEAST[s.t] then
        -- teeth and claws
        FX.Blood(p.x, p.y, p.z, hx, hy, 3)
        SK.Snd.Play3D(s.t == "bear" and "bear" or "wolf", p, 0.6)
    elseif s and s.t ~= "peasant" and v and METAL[v.t] then
        -- steel on steel: a few quick sparks
        FX.Sparks(p, 6, -hx, -hy)
        SK.Snd.Play3D("sword", p, 0.7)
    else
        FX.Blood(p.x, p.y, p.z, hx, hy, 3)
        SK.Snd.Play3D("blow", p, 0.6)
    end
end

-- what a wall is made of when it breaks: blocks, and lengths of beam
SK.Props._beam = SK.Props._beam or {{t = "cyl", c = {-15, 0, 0}, a = {30, 0, 0}, r = {2.8, 2.4}, n = 5, side = "timber"}}

-- the pieces that fly are a fixed handful too, used in turn
local CHUNKS = A.small and 36 or 72
local chunks, chunkAt, chunkN = {}, 0, 0
for k = 1, CHUNKS do chunks[k] = {p = Vector(), v = Vector(), a = Angle(), t0 = -99, s = 1, w = 0} end
function FX.Chunk(prop, x, y, z, vx, vy, vz, s)
    if FX.Share(x, y, z, 1) < 1 then return end
    chunkAt = chunkAt % CHUNKS + 1
    local q = chunks[chunkAt]
    q.prop, q.s, q.t0, q.rest = prop, s, CurTime(), nil
    q.p:SetUnpacked(x, y, z)
    q.v:SetUnpacked(vx, vy, vz)
    q.a.p, q.a.y, q.w = math.random(0, 360), math.random(0, 360), math.random(-500, 500)
    chunkN = CHUNKS
end
function FX.Chunks()
    local n, now = 0, CurTime()
    for k = 1, CHUNKS do if now - chunks[k].t0 < 5 then n = n + 1 end end
    return n
end
local chunkM, chunkS, chunkP = Matrix(), Vector(), Vector()
local function drawChunks(now, dt)
    if chunkN == 0 then return end
    local st, some = min(dt, 0.05), false
    for k = 1, CHUNKS do
        local q = chunks[k]
        local age = now - q.t0
        if age >= 0 and age < 5 then
            some = true
            local p, v = q.p, q.v
            if not q.rest then
                v.z = v.z - 640 * st
                p:SetUnpacked(p.x + v.x * st, p.y + v.y * st, p.z + v.z * st)
                q.a.p, q.a.y = q.a.p + q.w * st, q.a.y + q.w * 0.6 * st
                local gz = heightAt(p.x, p.y) + (q.prop == "shot" and 7 or 2.5) * q.s
                if p.z < gz and v.z < 0 then
                    p.z = gz
                    if FX.Under(p.x, p.y) == "water" then
                        FX.Drops(p, 4, 70)
                        SK.World.Ripple(p.x, p.y, gz, 22, 1.3, 170)
                        q.t0 = -99
                    elseif v.z > -70 then
                        q.rest = true
                        if q.prop ~= "shot" then q.a.p = 0 end
                    else
                        v:SetUnpacked(v.x * 0.5, v.y * 0.5, -v.z * 0.34)
                        q.w = q.w * 0.5
                    end
                end
            end
            chunkM:Identity()
            chunkP:SetUnpacked(p.x, p.y, p.z - max(0, age - 4) * 8)
            chunkM:SetTranslation(chunkP)
            chunkM:SetAngles(q.a)
            chunkS:SetUnpacked(q.s, q.s, q.s)
            chunkM:Scale(chunkS)
            cam.PushModelMatrix(chunkM)
            A.DrawMeshes(A.Prop(q.prop, 1))
            cam.PopModelMatrix()
        end
    end
    if not some then chunkN = 0 end
end

-- the stone comes down: the ground jumps, pieces fly, and whoever stood close is thrown back.
-- b: the building it hit, u: the ship it hit, few: one of the other balls of the same broadside
local function crash(p, b, dx, dy, u, few)
    local stone = b and STONY[b.t]
    local l = max(0.001, math.sqrt(dx * dx + dy * dy))
    dx, dy = dx / l, dy / l
    local low = heightAt(p.x, p.y)
    if b or u then
        FX.Breach(p.x, p.y, u and low + 20 or p.z, dx, dy, stone, not few)
        if u then
            p = Vector(p.x + dy * 34, p.y - dx * 34, low)
            FX.Splash(p, 5, false)
        end
        SK.Snd.Play3D("impact", p, few and 0.5 or 1)
        SK.Snd.Play3D(stone and "lootstone" or "breakwood", p, 0.7)
    elseif not FX.Crater(p.x, p.y, low) then
        SK.Snd.Play3D("splash", p, few and 0.5 or 0.9)
        util.ScreenShake(p, 1.2, 8, 0.25, 500)
        return
    else
        if FX.Under(p.x, p.y) ~= "wood" then
            for _ = 1, few and 2 or 6 do
                local a, sp = math.random() * 6.283, 50 + math.random() * 110
                FX.Chunk("shot", p.x, p.y, low + 6, dx * 40 + cos(a) * sp, dy * 40 + sin(a) * sp, 120 + math.random() * 170, 0.14 + math.random() ^ 2 * 0.34)
            end
            FX.marks[#FX.marks + 1] = {p = Vector(p.x, p.y, low + 1.8), t0 = CurTime(), r = 34 + math.random() * 10}
            if #FX.marks > 30 then table.remove(FX.marks, 1) end
        end
        SK.Snd.Play3D("impact", p, few and 0.5 or 1)
    end
    for _, v in pairs(C.units) do
        local q = SK.World.UnitPos(v)
        local ex, ey = q.x - p.x, q.y - p.y
        if ex * ex + ey * ey < 62 * 62 then FX.Flinch(v, ex, ey, 2) end
    end
    util.ScreenShake(p, few and 1.4 or 3, 8, 0.4, 900)
end

-- the server says a stone has landed: usually the one we are watching, and then it tells its own story
function FX.Land(ev)
    local p = cellToWorld(ev.x, ev.y, 4)
    for _, f in ipairs(FX.flying) do
        if (f.what == "stone" or f.ball) and not f.told and not f.loose then
            local d = f.to - p
            if d.x * d.x + d.y * d.y < (f.bld and 260 or 60) ^ 2 then
                f.told = true
                return
            end
        end
    end
    crash(p, nil, 0, 0)
end

---------------------------------------------------------------- water

-- patches of foam lie flat on the water: a fixed number of them, all sent in one go
local FOAMS = A.small and 180 or 420
local foam, foamAt, foamTill = {}, 0, 0
for k = 1, FOAMS do foam[k] = {x = 0, y = 0, z = 0, vx = 0, vy = 0, t0 = -99, life = 1, s0 = 1, s1 = 1, a0 = 0, rot = 0, spin = 0} end
function FX.Foam(x, y, z, vx, vy, life, s0, s1, a0)
    foamAt = foamAt % FOAMS + 1
    local f, now = foam[foamAt], CurTime()
    f.x, f.y, f.z, f.vx, f.vy, f.t0, f.life, f.s0, f.s1, f.a0 = x, y, z, vx, vy, now, life, s0, s1, a0
    f.rot, f.spin = math.random() * 6.283, (math.random() - 0.5) * 0.5
    foamTill = max(foamTill, now + life)
end
function FX.NoFoam()
    for k = 1, FOAMS do foam[k].t0 = -99 end
    foamTill = 0
end
local FOAM
local corner = Vector()
local live = {}
local function drawFoam(now)
    if foamTill <= now then return end
    local n = 0
    for k = 1, FOAMS do
        local f = foam[k]
        local age = now - f.t0
        if age >= 0 and age < f.life and SK.World.InView(f.x, f.y, f.z, 120) then
            n = n + 1
            live[n] = f
        end
    end
    if n == 0 then return end
    FOAM = FOAM or A.Image("sk_foam_2", "stockade/foam.png")
    render.SetMaterial(FOAM)
    render.OverrideDepthEnable(true, false)
    mesh.Begin(MATERIAL_QUADS, n)
    for k = 1, n do
        local f = live[k]
        local age = now - f.t0
        local q = age / f.life
        local go = age * (1 - min(0.85, age * 0.45))
        local x, y = f.x + f.vx * go, f.y + f.vy * go
        local s = (f.s0 + (f.s1 - f.s0) * (1 - (1 - q) * (1 - q))) * 0.7071
        local a = f.a0 * (1 - q) * (1 - q * 0.3)
        local r = f.rot + f.spin * age
        local c, d = cos(r) * s, sin(r) * s
        for j = 1, 4 do
            corner:SetUnpacked(x + (j == 1 and c or j == 2 and -d or j == 3 and -c or d), y + (j == 1 and d or j == 2 and c or j == 3 and -d or -c), f.z + k * 0.002)
            mesh.Position(corner)
            mesh.TexCoord(0, (j == 1 or j == 4) and 1 or 0, j < 3 and 1 or 0)
            mesh.Color(236, 244, 250, a)
            mesh.AdvanceVertex()
        end
    end
    mesh.End()
    render.OverrideDepthEnable(false)
    render.SetMaterial(A.mat)
end

local spray = Vector()
function FX.Ships(now, dt)
    if dt <= 0 then return end
    local eye = EyePos()
    for id, u in pairs(C.units) do
        if u.def and u.def.naval and u.rz then
            local p = SK.World.UnitPos(u)
            local st = FX.ships[id]
            if not st then st = {x = p.x, y = p.y, spd = 0, next = 0, ring = now + math.random() * 2, spray = 0} FX.ships[id] = st end
            local sp = math.sqrt((p.x - st.x) ^ 2 + (p.y - st.y) ^ 2) / dt
            st.spd = Lerp(min(1, dt * 4), st.spd, min(sp, 400))
            st.x, st.y, st.at = p.x, p.y, now
            local far = (p.x - eye.x) ^ 2 + (p.y - eye.y) ^ 2
            local yaw = math.rad(u.ryaw or u.yaw or 0)
            local fx, fy = cos(yaw), sin(yaw)
            local rx, ry = -fy, fx
            local len = u.def.cargo and 46 or 54
            local z = p.z + 1.5
            if st.spd > 8 and now >= st.next and far < 7000 * 7000 then
                st.next = now + (far < 2500 * 2500 and 0.06 or 0.13)
                local k = math.Clamp(st.spd / 110, 0.3, 1)
                -- stern: two arms of a V spreading outward, and the churned line between them
                FX.Foam(p.x - fx * len * 0.55 + rx * 12, p.y - fy * len * 0.55 + ry * 12, z, rx * 26 * k - fx * 8, ry * 26 * k - fy * 8, 3.2, 12, 40 + 20 * k, 150 * k + 40)
                FX.Foam(p.x - fx * len * 0.55 - rx * 12, p.y - fy * len * 0.55 - ry * 12, z, -rx * 26 * k - fx * 8, -ry * 26 * k - fy * 8, 3.2, 12, 40 + 20 * k, 150 * k + 40)
                FX.Foam(p.x - fx * len * 0.6, p.y - fy * len * 0.6, z, -fx * 10, -fy * 10, 2.4, 16, 34, 120 * k)
                -- bow wave
                FX.Foam(p.x + fx * len * 0.5 + rx * 8, p.y + fy * len * 0.5 + ry * 8, z, rx * 40 * k, ry * 40 * k, 1.1, 6, 22, 170 * k)
                FX.Foam(p.x + fx * len * 0.5 - rx * 8, p.y + fy * len * 0.5 - ry * 8, z, -rx * 40 * k, -ry * 40 * k, 1.1, 6, 22, 170 * k)
                -- each time the bow dips a little water is thrown up
                if now >= st.spray and k > 0.5 and far < 2600 * 2600 then
                    st.spray = now + 0.55 + math.random() * 0.5
                    spray:SetUnpacked(p.x + fx * len * 0.62, p.y + fy * len * 0.62, z + 2)
                    FX.Drops(spray, 5, 62)
                end
            elseif st.spd <= 8 and now >= st.ring then
                -- at anchor: a slow ring now and then as the hull rocks
                st.ring = now + 1.8 + math.random() * 1.2
                if far < 5000 * 5000 then SK.World.Ripple(p.x, p.y, z, len * 1.5, 3, 60) end
            end
        end
    end
    for id, st in pairs(FX.ships) do
        if st.at ~= now then FX.ships[id] = nil end
    end
    drawFoam(now)
end

---------------------------------------------------------------- the fallen

function FX.Corpse(ev, u)
    local F = C.factions[ev.f]
    local rig = u and u.rig or SK.World.RigName({id = ev.id or 0, t = ev.t, f = ev.f, carry = u and u.carry})
    FX.corpses[#FX.corpses + 1] = {t = ev.t, rig = rig, x = ev.x, y = ev.y, yaw = ev.yaw, ci = F and F.col or 1, t0 = CurTime(), z = u and u.rz,
        soft = not SIEGE[ev.t]}
    if #FX.corpses > 120 then table.remove(FX.corpses, 1) end
    local p = cellToWorld(ev.x, ev.y, 10)
    if SK.Units[ev.t] and SK.Units[ev.t].naval then
        -- she breaks up: planks in the air, and the water closes over her with a ring that runs far out
        FX.Splash(p, 10, true)
        for k = 1, 4 do
            local a = math.rad(ev.yaw)
            local o = (k - 2.5) * 22
            FX.Breach(p.x + cos(a) * o, p.y + sin(a) * o, p.z + 14, cos(k * 2.4), sin(k * 2.4), false, k == 2)
        end
        SK.World.Ripple(p.x, p.y, p.z - 9, 190, 3.6, 170)
        SK.Snd.Play3D("breakwood", p, 1)
    elseif BEAST[ev.t] then
        dust(p, 2, 20, {150, 134, 108}, 0.9)
        SK.Snd.Play3D(ev.t == "bear" and "bear" or (ev.t == "wolf" and "yelp" or "blow"), p, 0.7)
    elseif SIEGE[ev.t] then
        flecks(p, 12, "wood", 180)
        dust(p, 5, 50)
        for _ = 1, 4 do FX.Chunk("_beam", p.x, p.y, p.z + 14, math.random(-110, 110), math.random(-110, 110), math.random(110, 210), 0.35 + math.random() * 0.4) end
        SK.Snd.Play3D("breakwood", p, 1)
    else
        SK.Snd.Play3D("death", p, 0.7)
    end
end

-- it does not vanish: it cracks, leans a little and goes down into its own dust, and the heap is there when that clears
local FALL = 1.25
function FX.Collapse(b)
    local g, CS = C.G, SK.CELL
    local c = cellToWorld(b.x + b.w / 2, b.y + b.h / 2, 20)
    if b.def.line then
        -- a plank or a few paving stones
        local wet = b.t == "bridge" and FX.Under(c.x, c.y) == "water"
        flecks(c, 5, b.t == "bridge" and "wood" or "stone", 90)
        if wet then
            c.z = c.z - 20
            FX.Splash(c, 3, false)
            SK.Snd.Play3D("splash", c, 0.5)
        else dust(c, 2, 24, nil, 1) end
        if b.t == "bridge" then SK.Snd.Play3D("breakwood", c, 0.5) end
        return
    end
    local stone = STONY[b.t]
    local size = max(b.w, b.h) * CS
    dust(c, 3 + b.w * b.h * 0.5, size * 0.6, stone and {150, 146, 138} or {140, 120, 96}, 2.6)
    flecks(c, 10 + b.w * 4, stone and "stone" or "wood", 160 + size * 0.5)
    for _ = 1, 3 + b.w do
        FX.Chunk(stone and "shot" or "_beam", c.x + math.random(-size, size) * 0.3, c.y + math.random(-size, size) * 0.3, c.z + 30, math.random(-120, 120), math.random(-120, 120),
            math.random(60, 220), stone and 0.25 + math.random() * 0.4 or 0.5 + math.random() * 0.5)
    end
    SK.Snd.Play3D(stone and "collapse_stone" or "collapse_wood", c, 1)
    util.ScreenShake(c, 1.6, 7, 0.9, 700)
    -- rubble stays a while
    local d = {x = b.x, y = b.y, w = b.w, h = b.h, stone = stone, t0 = CurTime(), bz = b.bz or c.z - 20, next = 0}
    if b.done and not b.def.wall and not b.def.gate and not b.def.port and not SK.World.IsField(b.def) then
        local F = C.factions[b.f]
        d.look, d.ci, d.rot, d.lum = SK.World.Look(b), F and F.col or 1, SK.World.RotOf(b), b.lum
        d.tall = A.Height(d.look)
        d.lx, d.ly = (b.id % 5 - 2) * 2.2, (b.id % 7 - 3) * 1.7
    end
    FX.debris[#FX.debris + 1] = d
    if #FX.debris > 40 then table.remove(FX.debris, 1) end
end

local fallM, fallP, fallA = Matrix(), Vector(), Angle()
local function drawFalling(d, age, now)
    local g, CS = C.G, SK.CELL
    local k = age / FALL
    local X, Y = d.w * CS, d.h * CS
    if now >= d.next then
        d.next = now + 0.07
        FX.Crumble(g.ox + d.x * CS, g.oy + d.y * CS, X, Y, d.bz, d.stone, k)
    end
    if not d.look then return end
    -- a crack first, then faster and faster; it turns about the middle of its floor
    local q = max(0, k - 0.12) / 0.88
    local shake = (1 - q) * 0.9
    fallM:Identity()
    fallP:SetUnpacked(g.ox + d.x * CS + X / 2 + sin(now * 61) * shake, g.oy + d.y * CS + Y / 2 + sin(now * 53) * shake, d.bz - d.tall * 1.05 * q * q)
    fallM:SetTranslation(fallP)
    fallA.p, fallA.y, fallA.r = d.lx * q, 0, d.ly * q
    fallM:SetAngles(fallA)
    fallP:SetUnpacked(-X / 2, -Y / 2, 0)
    fallM:Translate(fallP)
    cam.PushModelMatrix(fallM)
    A.DrawMeshes(A.BuildingProp(d.look, d.ci, d.rot, d.lum))
    cam.PopModelMatrix()
end

function FX.Finished(b)
    local c = cellToWorld(b.x + b.w / 2, b.y + b.h / 2, 6)
    if b.def.line then
        if b.t == "bridge" then flecks(c, 2, "wood", 40) else dust(c, 1, 16, nil, 0.8) end
        return
    end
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
        flecks(c, 10, (n.t == "iron" or n.t == "gold") and n.t or "stone", 110)
        if n.t == "gold" then FX.Glint(x, y, z + 14, 6, 6) end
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
    iron = {"loot_iron", "loot_iron2"}, food = {"loot_food", "loot_food2"}, gold = {"loot_gold", "loot_gold2"}}
local RES_COL = {wood = Color(232, 190, 128), stone = Color(222, 220, 210), iron = Color(236, 164, 120), food = Color(236, 140, 150), gold = Color(250, 206, 92)}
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
                pieces[#pieces + 1] = {r = r, prop = (CHEST_PIECES[r] or CHEST_PIECES.wood)[(j % 2) + 1],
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
        if c.got and c.got[r] > 0 then lines[#lines + 1] = {"+" .. c.got[r] .. " " .. SK.T("r_" .. r), RES_COL[r] or color_white} end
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
    if #FX.loot == 0 then return end
    local kept = 0
    for i = 1, #FX.loot do
        local L = FX.loot[i]
        local age = now - L.t0
        if age < 4.2 then
            kept = kept + 1
            FX.loot[kept] = L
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
                                SK.Snd.Play3D((p.r == "iron" or p.r == "gold") and "lootiron" or "lootwood", p.pos, 0.35)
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
    trim(FX.loot, kept)
end

---------------------------------------------------------------- drawing

local mat = Matrix()
-- used again and again while drawing; nobody keeps them
local spot, turn = Vector(), Angle()
-- close enough to be made out, and in the picture
local function near(x, y, z, far)
    local e = SK.FX.eye
    return (x - e.x) ^ 2 + (y - e.y) ^ 2 + (z - e.z) ^ 2 < far * far and SK.World.InView(x, y, z, 30)
end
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
    FX.Herbs(p.x + cos(a) * 24, p.y + sin(a) * 24, p.z + 20)
end
local lastWork = {}

local function work(now)
    local eye = EyePos()
    for id, u in pairs(C.units) do
        if u.t == "doctor" and u.anim == 2 then mend(u, now) end
        local name = u.t == "peasant" and u.was
        local w = name and TOOL[name]
        FX.Tread(u)
        local an = w and A.Anim(u.rig or u.t, name)
        if an then
            local t = ((now + u.phase * 3) / an.dur) % 1
            local was = lastWork[id] or t
            if was < an.hit and t >= an.hit then
                local p = SK.World.UnitPos(u)
                if p:DistToSqr(eye) < 1900 * 1900 then
                    local a = math.rad(u.ryaw or u.yaw)
                    if w[1] then SK.Snd.Play3D(w[1], p, 0.55) end
                    local kind = w[2]
                    if name == "mine" then
                        local got = u.node and u.node.t or SK.RES[u.carry or 0]
                        if got == "iron" or got == "gold" then kind = got end
                    end
                    local at = p + Vector(cos(a) * w[3], sin(a) * w[3], w[4])
                    FX.Spray(at.x, at.y, at.z, cos(a), sin(a), w[1] and 4 or 2, kind, w[1] and 62 or 34, 0.8)
                    if name == "mine" then
                        dust(at, 1, 13, {166, 160, 148}, 0.7)
                        -- iron rings under the pick, gold shines where it was opened
                        if kind == "gold" then FX.Glint(at.x, at.y, at.z + 4, 3, 5) else FX.Sparks(at, 2, -cos(a), -sin(a)) end
                    end
                end
            end
            lastWork[id] = t
        else
            lastWork[id] = nil
        end
    end
end

-- a load set down at the door of a store: a soft knock and a little of what was carried
local THUD = {wood = "lootwood", food = "lootwood", stone = "lootstone", iron = "lootiron", gold = "lootiron"}
local CRUMBS = {wood = "wood", stone = "stone", iron = "iron", food = "leaf", gold = "gold"}
function FX.Deliver(res, x, y)
    local p = cellToWorld(x, y, 22)
    if p:DistToSqr(EyePos()) > 2400 * 2400 then return end
    SK.Snd.Play3D(THUD[res] or "lootwood", p, 0.3)
    flecks(p, 3, CRUMBS[res], 40)
end

-- smoke from the hearths, thin and slow; the smithy works hard
local HEARTH = {house = {96, 48, 128}, house_l2 = {94, 50, 165}, house_l3 = {90, 50, 203}, smithy = {97, 45, 134}, infirmary = {92, 36, 125}, foundry = {54, 62, 154}, market = {118, 24, 150}}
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
            if p:DistToSqr(eye) < 3400 * 3400 then FX.Chimney(p.x, p.y, p.z, BUSY[b.t]) end
        end
    end
end

local TRAIL
local trailCol = Color(236, 240, 246, 115)
-- the thin wake an arrow draws in the air, along the curve it has just flown
local function wake(f, k, alpha)
    if not TRAIL then TRAIL = A.Image("sk_trail_1", "stockade/trail.png") end
    render.SetMaterial(TRAIL)
    local span = math.min(k, 0.2)
    local d, h = f.to - f.from, f.h
    local n = 7
    trailCol.a = 115 * alpha
    render.StartBeam(n)
    for i = 0, n - 1 do
        local q = k - span * (1 - i / (n - 1))
        local p = f.from + d * q + Vector(0, 0, h * 4 * q * (1 - q))
        render.AddBeam(p, 2.2, i / (n - 1), trailCol)
    end
    render.EndBeam()
end

local scar = Color(255, 255, 255, 96)
function FX.Draw(now, dt)
    local g = C.G
    if not g then return end
    FX.eye = EyePos()
    FX.Air(now, FX.eye)
    render.SetMaterial(A.mat)
    render.SetColorModulation(1, 1, 1)
    -- missiles
    local flying, kept = FX.flying, 0
    for i = 1, #flying do
        local f = flying[i]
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
        if k >= 0 and f.gun then
            -- its port speaks now
            FX.Muzzle(f.from, f.gun, true, f.from.z - PORT_Z)
            SK.Snd.Play3D("cannon", f.from, f.loose and 0.6 or 1)
            f.gun = nil
        end
        if k < 0 then
            kept = kept + 1
            flying[kept] = f
        elseif k < 1 then
            kept = kept + 1
            flying[kept] = f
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
            if not f.boom then
                f.boom = true
                crash(f.to, f.bld, d.x, d.y, u and u.def and u.def.naval and u or nil, f.loose)
            end
            if k < 1 + 0.6 / f.dur and not f.told then
                kept = kept + 1
                flying[kept] = f
            end
        else
            local dir = (d + Vector(0, 0, -f.h * 4)):GetNormalized()
            if f.lead then
                -- lead does not stay sticking out of anybody
                if u and not f.bld then
                    FX.Flinch(u, dir.x, dir.y, 1.3)
                    if SIEGE[u.t] then FX.Struck("wood", f.to.x, f.to.y, f.to.z, dir.x, dir.y, 1.6)
                    else
                        if METAL[u.t] then FX.Sparks(f.to, 4, -dir.x, -dir.y) end
                        FX.Blood(f.to.x, f.to.y, f.to.z, dir.x, dir.y, 3)
                    end
                    SK.Snd.Play3D(SIEGE[u.t] and "hitwood" or "blow", f.to, 0.6)
                else
                    FX.Struck(f.bld and (STONY[f.bld.t] and "stone" or "wood") or FX.Under(f.to.x, f.to.y), f.to.x, f.to.y, f.to.z, dir.x, dir.y, 2)
                end
            elseif u and not f.bld then pin(u, f, dir)
            elseif not f.bld and FX.Under(f.to.x, f.to.y) == "water" then
                -- straight in, and it is gone
                FX.Struck("water", f.to.x, f.to.y, f.to.z, dir.x, dir.y, 0.6)
                if not f.loose then SK.Snd.Play3D("plop", f.to, 0.4) end
            else
                -- it stays where it struck for a while: in the wall, or aslant in the turf
                local ang = dir:Angle()
                if not f.bld and ang.p < 28 then ang.p = 28 + math.random() * 14 end
                ang:RotateAroundAxis(ang:Forward(), f.roll)
                FX.stuck[#FX.stuck + 1] = {pos = f.to, ang = ang, t0 = now}
                if #FX.stuck > 120 then table.remove(FX.stuck, 1) end
                FX.Struck(f.bld and (STONY[f.bld.t] and "stone" or "wood") or FX.Under(f.to.x, f.to.y), f.to.x, f.to.y, f.to.z, dir.x, dir.y, 0.6)
                if f.bld then
                    if not f.loose then SK.Snd.Play3D(STONY[f.bld.t] and "lootstone" or "hitwood", f.to, 0.3) end
                end
            end
        end
    end
    trim(flying, kept)
    kept = 0
    for i = 1, #FX.pins do
        local q = FX.pins[i]
        local age = now - q.t0
        local u = C.units[q.id]
        if u and age < 7 then
            kept = kept + 1
            FX.pins[kept] = q
            local yaw = u.ryaw or u.yaw or 0
            local a = math.rad(yaw)
            local x, y = g.ox + (u.rx or u.x) * SK.CELL + (u.wx or 0) + q.x * cos(a) - q.y * sin(a), g.oy + (u.ry or u.y) * SK.CELL + (u.wy or 0) + q.x * sin(a) + q.y * cos(a)
            local z = (u.rz or g.oz) + q.z
            if near(x, y, z, 2600) then
                -- at the end it slides out and is gone
                turn.p, turn.y, turn.r = q.p + (age < 0.4 and sin(age * 80) * 5 * (1 - age / 0.4) or 0), q.dy + yaw, q.r
                local back = 11 + max(0, age - 6.6) * 14
                local pr, yr = math.rad(turn.p), math.rad(turn.y)
                spot:SetUnpacked(x - cos(pr) * cos(yr) * back, y - cos(pr) * sin(yr) * back, z + sin(pr) * back)
                push(spot, turn)
                A.DrawMeshes(A.Prop("arrow", 1))
                cam.PopModelMatrix()
            end
        end
    end
    trim(FX.pins, kept)
    kept = 0
    for i = 1, #FX.stuck do
        local f = FX.stuck[i]
        local age = now - f.t0
        if age < 11 then
            kept = kept + 1
            FX.stuck[kept] = f
            -- the shaft still shivers right after the hit; in the end it sinks away instead of vanishing
            if near(f.pos.x, f.pos.y, f.pos.z, 2800) then
                turn.p, turn.y, turn.r = f.ang.p + (age < 0.5 and sin(age * 70) * 5 * (1 - age * 2) or 0), f.ang.y, f.ang.r
                local pr, yr = math.rad(turn.p), math.rad(turn.y)
                spot:SetUnpacked(f.pos.x - cos(pr) * cos(yr) * 10, f.pos.y - cos(pr) * sin(yr) * 10, f.pos.z + sin(pr) * 10 - max(0, age - 9.5) * 12)
                push(spot, turn)
                A.DrawMeshes(A.Prop("arrow", 1))
                cam.PopModelMatrix()
            end
        end
    end
    trim(FX.stuck, kept)
    -- pieces of whatever burst: they bounce, roll out and sink
    drawChunks(now, dt)
    -- and the bruise it leaves in the ground
    if #FX.marks > 0 then
        kept = 0
        render.SetMaterial(A.shadow)
        render.OverrideDepthEnable(true, false)
        for i = 1, #FX.marks do
            local q = FX.marks[i]
            local age = now - q.t0
            if age < 25 then
                kept = kept + 1
                FX.marks[kept] = q
                scar.a = 96 * math.Clamp((25 - age) / 6, 0, 1)
                render.DrawQuadEasy(q.p, UP, q.r * 2, q.r * 2, scar, 0)
            end
        end
        render.OverrideDepthEnable(false)
        render.SetMaterial(A.mat)
        trim(FX.marks, kept)
    end
    -- trees on their way down, and the stumps they leave
    kept = 0
    for i = 1, #FX.falls do
        local f = FX.falls[i]
        local age = now - f.t0
        if age < 5.5 then
            kept = kept + 1
            FX.falls[kept] = f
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
    trim(FX.falls, kept)
    kept = 0
    for i = 1, #FX.stumps do
        local f = FX.stumps[i]
        local age = now - f.t0
        if age < 90 then
            kept = kept + 1
            FX.stumps[kept] = f
            if near(f.pos.x, f.pos.y, f.pos.z, 5000) then
                spot:SetUnpacked(f.pos.x, f.pos.y, f.pos.z - (age > 84 and (age - 84) * 3 or 0))
                turn.p, turn.y, turn.r = 0, f.yaw, 0
                push(spot, turn)
                A.DrawMeshes(A.Prop("stump", 1))
                cam.PopModelMatrix()
            end
        end
    end
    trim(FX.stumps, kept)
    -- the fallen: they drop, lie a while, then the ground takes them
    kept = 0
    for i = 1, #FX.corpses do
        local c = FX.corpses[i]
        local age = now - c.t0
        if age < 14 then
            kept = kept + 1
            FX.corpses[kept] = c
            if not c.pos then
                c.pos = cellToWorld(c.x, c.y, 0)
                c.z = c.z or c.pos.z
            end
            local p = c.pos
            p.z = c.z - max(0, age - 11) * 9
            local r = near(p.x, p.y, p.z, 6000) and A.RigOf(c.rig)
            local an = r and r.anims.dead
            if an then
                local f = min(an.n - 1, floor(age / an.dur * (an.n - 1)))
                if c.soft and not c.down and age > an.dur * 0.62 then
                    -- the weight of a body: a breath of dust all along it, or rings if it was wading
                    c.down = true
                    local a = math.rad(c.yaw)
                    if FX.Under(p.x, p.y) == "water" then
                        FX.Drops(p, 7, 60)
                        SK.World.Ripple(p.x, p.y, p.z + 3, 46, 1.8, 170)
                    else
                        for q = -1, 1 do dust(Vector(p.x - cos(a) * q * 18, p.y - sin(a) * q * 18, p.z + 3), 1, 17, nil, 0.9) end
                    end
                end
                turn.p, turn.y, turn.r = 0, c.yaw, 0
                push(p, turn)
                local plain, tint = A.RigFrame(c.rig, "dead", f, c.ci)
                if plain then A.DrawMeshes(plain) A.DrawMeshes(tint) end
                cam.PopModelMatrix()
            end
        end
    end
    trim(FX.corpses, kept)
    -- rubble
    kept = 0
    for i = 1, #FX.debris do
        local d = FX.debris[i]
        local age = now - d.t0
        if age < 60 then
            kept = kept + 1
            FX.debris[kept] = d
            if age < FALL then drawFalling(d, age, now) end
            -- comes up out of the dust, sinks away at the end
            local z = d.bz - max(0, FALL - age) * 26 - max(0, age - 50) * 3
            spot:SetUnpacked(g.ox + d.x * SK.CELL, g.oy + d.y * SK.CELL, z)
            turn.p, turn.y, turn.r = 0, 0, 0
            push(spot, turn)
            A.DrawMeshes(rubble(d.w, d.h, d.stone))
            cam.PopModelMatrix()
        end
    end
    trim(FX.debris, kept)
    -- chests on the field and what jumps out of them
    FX.Chests(now, dt)
    render.SetMaterial(A.mat)
    -- ships: a foam wake opening behind the stern, a curl of spray at the bow, slow rings at rest
    FX.Ships(now, dt)
    -- burning buildings, and gold that catches the light
    FX.Fires(now)
    FX.Seams(now)
    work(now)
    hearths(now)
end
