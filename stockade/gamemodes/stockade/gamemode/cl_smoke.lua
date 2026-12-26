-- Stockade: smoke, dust, splinters, sparks, spray and fire. Everything here comes out of one fixed allowance: the more
-- there is in the air already, and the farther away it happens, the less is added. No tables are made per frame.
SK = SK or {}
SK.FX = SK.FX or {}
local FX = SK.FX
local C = SK.C
local A = SK.A
local floor, min, max, sin, cos, sqrt, rad = math.floor, math.min, math.max, math.sin, math.cos, math.sqrt, math.rad
local rnd = math.random

---------------------------------------------------------------- the allowance

-- how many are still alive, kept by the quarter of a second they end in
local SLOT, SLOTS = 0.25, 48
local FULL = A.small and 420 or 1100
FX.MOST = FULL
local due, alive, slotAt = {}, 0, 0
for k = 0, SLOTS - 1 do due[k] = 0 end
local ex, ey, ez, windX, windY = 0, 0, 0, 8, 4

-- once a frame, before anything asks for smoke
function FX.Air(now, eye)
    ex, ey, ez = eye.x, eye.y, eye.z
    local w = rad(A.WindYaw())
    windX, windY = cos(w), sin(w)
    -- thinner smoke where the machine is falling behind; never none
    FX.MOST = FULL * math.Clamp(1.3 - (SK.World.pace or 17) / 60, 0.25, 1)
    local s = floor(now / SLOT)
    if s < slotAt or s - slotAt >= SLOTS then
        for k = 0, SLOTS - 1 do due[k] = 0 end
        alive, slotAt = 0, s
    end
    while slotAt < s do
        slotAt = slotAt + 1
        alive = alive - due[slotAt % SLOTS]
        due[slotAt % SLOTS] = 0
    end
end
function FX.Alive() return alive end

local em
-- how many of the n that are wanted here may really be made
local at = Vector()
local function share(x, y, z, n)
    local d2 = (x - ex) ^ 2 + (y - ey) ^ 2 + (z - ez) ^ 2
    if d2 > 6200 * 6200 or alive >= FX.MOST then return 0 end
    local k = 1 - 0.7 * min(1, max(0, (sqrt(d2) - 1400) / 4000))
    k = k * min(1, (FX.MOST - alive) / (FX.MOST * 0.55))
    if SK.World.InView and not SK.World.InView(x, y, z, 260) then k = k * 0.35 end
    local m = floor(n * k + rnd())
    if m < 1 then return 0 end
    at:SetUnpacked(x, y, z)
    if not em or not em:IsValid() then em = ParticleEmitter(at, false) end
    if not em then return 0 end
    em:SetPos(at)
    return m
end
FX.Share = share

local vel, pull = Vector(), Vector()
-- one particle; hands it back for whoever wants to change more about it
local function add(mat, x, y, z, vx, vy, vz, life, a0, s0, s1, r, g, b, drag, gx, gy, gz, spin)
    at:SetUnpacked(x, y, z)
    local p = em:Add(mat, at)
    if not p then return nil end
    vel:SetUnpacked(vx, vy, vz)
    pull:SetUnpacked(gx or 0, gy or 0, gz or 0)
    p:SetVelocity(vel)
    p:SetDieTime(life)
    p:SetStartAlpha(a0) p:SetEndAlpha(0)
    p:SetStartSize(s0) p:SetEndSize(s1)
    p:SetRoll(rnd() * 360) p:SetRollDelta((rnd() - 0.5) * (spin or 0.8))
    p:SetColor(r, g, b)
    p:SetAirResistance(drag or 0)
    p:SetGravity(pull)
    p:SetLighting(false)
    alive = alive + 1
    local s = (slotAt + 1 + floor(min(life, 11) / SLOT)) % SLOTS
    due[s] = due[s] + 1
    return p
end

local SMOKE = {}
for k = 1, 16 do SMOKE[k] = string.format("particle/smokesprites_%04d", k) end
local function smoke() return SMOKE[rnd(16)] end
local function r1(s) return (rnd() * 2 - 1) * s end

---------------------------------------------------------------- dust and chips

local EARTH = {150, 132, 108}
function FX.Dust(pos, n, size, col, life)
    n = share(pos.x, pos.y, pos.z, n)
    col = col or EARTH
    life = life or 1.6
    local w = size * 0.35
    for _ = 1, n do
        local k = 0.88 + rnd() * 0.2
        add(smoke(), pos.x + r1(size * 0.4), pos.y + r1(size * 0.4), pos.z + r1(size * 0.25), r1(size * 0.8) + windX * 5, r1(size * 0.8) + windY * 5, size * (0.2 + rnd() * 0.6),
            life * (0.7 + rnd() * 0.6), 96, w, size * (0.9 + rnd() * 0.5), col[1] * k, col[2] * k, col[3] * k, 80, windX * 9, windY * 9, 10)
    end
end

local FLECK = {wood = {"effects/fleck_wood1", "effects/fleck_wood2"}, stone = {"effects/fleck_cement1", "effects/fleck_cement2"},
    gold = {"effects/fleck_tile1", "effects/fleck_tile2"}}
FLECK.leaf, FLECK.straw, FLECK.iron, FLECK.soil = FLECK.wood, FLECK.wood, FLECK.stone, FLECK.stone
local FLECK_COL = {wood = {206, 200, 186}, stone = {172, 168, 158}, leaf = {96, 128, 56}, straw = {214, 178, 100}, iron = {188, 112, 66},
    gold = {244, 198, 84}, soil = {96, 76, 54}}
local function chip(kind, x, y, z, vx, vy, vz, size)
    local c = FLECK_COL[kind] or FLECK_COL.stone
    local k = 0.8 + rnd() * 0.35
    local p = add((FLECK[kind] or FLECK.stone)[rnd(2)], x, y, z, vx, vy, vz, 1.1 + rnd() * 1.1, 255, size, size * 0.8, min(255, c[1] * k), min(255, c[2] * k), min(255, c[3] * k), 12, 0, 0, -620, 14)
    if p then p:SetEndAlpha(200) p:SetCollide(true) p:SetBounce(0.28) end
end
function FX.Flecks(pos, n, kind, force)
    n = share(pos.x, pos.y, pos.z, n)
    for _ = 1, n do
        chip(kind, pos.x + r1(6), pos.y + r1(6), pos.z + r1(6), r1(force), r1(force), force * (0.4 + rnd() * 1.6), 1.4 + rnd() * 2.6)
    end
end

-- chips thrown back out of the place that was struck: dx, dy points the way the blow went
function FX.Spray(x, y, z, dx, dy, n, kind, force, size)
    n = share(x, y, z, n)
    size = size or 1
    for _ = 1, n do
        local f = force * (0.35 + rnd() * 0.9)
        chip(kind, x + r1(4), y + r1(4), z + r1(5), -dx * f + r1(force * 0.45), -dy * f + r1(force * 0.45), force * (0.25 + rnd()), (1.2 + rnd() ^ 2 * 4) * size)
    end
end

local GLINT = "effects/yellowflare"
-- steel on steel: a white wink where the edges meet, and streaks that fall and bounce
function FX.Sparks(p, n, dx, dy)
    local x, y, z = p.x, p.y, p.z
    n = share(x, y, z, n)
    if n < 1 then return end
    add(GLINT, x, y, z, 0, 0, 0, 0.07, 220, 5 + rnd() * 4, 1, 255, 236, 200)
    dx, dy = dx or 0, dy or 0
    for _ = 1, n do
        local s = 70 + rnd() * 130
        local q = add("effects/spark", x, y, z, dx * s * 0.6 + r1(s), dy * s * 0.6 + r1(s), 40 + rnd() * s, 0.16 + rnd() * 0.24, 240, 1.3, 0, 255, 206 + rnd(0, 40), 140 + rnd(0, 60), 30, 0, 0, -520)
        if q then
            q:SetStartLength(5 + rnd() * 7) q:SetEndLength(1)
            q:SetCollide(true) q:SetBounce(0.4)
        end
    end
end

local cvBlood = CreateClientConVar("stockade_blood", "1", true, false, "A little blood when somebody is wounded", 0, 1)
-- very little of it: two or three dark drops and a breath of red, gone in half a second
function FX.Blood(x, y, z, dx, dy, n)
    if not cvBlood:GetBool() or (x - ex) ^ 2 + (y - ey) ^ 2 > 1900 * 1900 then return end
    n = share(x, y, z, n or 3)
    if n < 1 then return end
    add(smoke(), x, y, z, dx * 26, dy * 26, 8, 0.34, 84, 2.4, 8, 92, 20, 16, 60)
    for _ = 1, n do
        local p = add("effects/blood_core", x + r1(2), y + r1(2), z + r1(3), dx * (30 + rnd() * 50) + r1(26), dy * (30 + rnd() * 50) + r1(26), 20 + rnd() * 60, 0.45 + rnd() * 0.25, 220, 1.1 + rnd(), 0.5, 104, 14, 10, 0, 0, 0, -520)
        if p then p:SetCollide(true) end
    end
end

---------------------------------------------------------------- water

local DROP = {"effects/splash1", "effects/splash2", "effects/splash4"}
function FX.Drops(pos, n, force)
    n = share(pos.x, pos.y, pos.z, n)
    force = force or 46
    for _ = 1, n do
        add(DROP[rnd(3)], pos.x + r1(4), pos.y + r1(4), pos.z + 1, r1(force * 0.55), r1(force * 0.55), force * (1 + rnd()), 0.35 + rnd() * 0.35, 190, 1.4 + rnd() * 1.6, 4 + rnd() * 3, 222, 232, 240, 10, 0, 0, -480)
    end
end

-- something heavy goes in: a column stands up, falls apart, and the rings run out
function FX.Splash(pos, n, big)
    local x, y, z = pos.x, pos.y, pos.z
    local W = SK.World
    for k = 1, big and 3 or 1 do W.Ripple(x + r1(5), y + r1(5), z, (big and 74 or 34) * (0.7 + k * 0.3), 1.5 + k * 0.5, 150 - k * 25) end
    for _ = 1, min(n, 10) do
        local a, s = rnd() * 6.283, (big and 62 or 32) * (0.4 + rnd() * 0.8)
        FX.Foam(x + cos(a) * 9, y + sin(a) * 9, z + 1, cos(a) * s, sin(a) * s, 1.4 + rnd() * 1.2, big and 16 or 9, big and 62 or 32, 190)
    end
    local up = big and 230 or 120
    local m = share(x, y, z, big and 20 or 9)
    for k = 1, m do
        local t = k / m
        add(DROP[rnd(3)], x + r1(7), y + r1(7), z + 2, r1(up * 0.22), r1(up * 0.22), up * (0.35 + t * 0.8), 0.55 + t * 0.55, 215, big and 5 or 3, (big and 21 or 11) * (0.7 + rnd() * 0.6), 226, 235, 242, 14, 0, 0, -470)
    end
    m = share(x, y, z, big and 5 or 1)
    for _ = 1, m do add(smoke(), x + r1(10), y + r1(10), z + 10, r1(20) + windX * 14, r1(20) + windY * 14, 30 + rnd() * 40, 0.9 + rnd() * 0.6, 70, 10, big and 52 or 24, 226, 234, 240, 60) end
end

---------------------------------------------------------------- what the ground is made of here

function FX.Under(x, y)
    local g = C.G
    local i = g:Idx(math.Clamp(floor((x - g.ox) / SK.CELL), 0, g.W - 1), math.Clamp(floor((y - g.oy) / SK.CELL), 0, g.H - 1))
    if g.under[i] then return "wood" end
    if g.ter[i] == 3 or (g.gw and g.gw[i]) then return "water" end
    if g.road[i] then return "stone" end
    return "soil"
end

local PUFF = {wood = {158, 132, 98}, stone = {172, 167, 157}, soil = {134, 114, 84}}
-- something small arrives: an arrow, a ball of lead. dx, dy: the way it flew; force 1 for an arrow
function FX.Struck(kind, x, y, z, dx, dy, force)
    if kind == "water" then
        at:SetUnpacked(x, y, z)
        FX.Drops(at, 3 + force * 3, 50 + force * 26)
        SK.World.Ripple(x, y, z, 16 + force * 6, 1.3, 170)
        return
    end
    local c = PUFF[kind] or PUFF.soil
    FX.Spray(x, y, z, dx, dy, 2 + force * 2, kind, 50 + force * 32, 0.62)
    for _ = 1, share(x, y, z, 1 + floor(force / 2)) do
        add(smoke(), x, y, z, -dx * 22 + r1(10), -dy * 22 + r1(10), 16 + rnd() * 16 * force, 0.5 + rnd() * 0.35, 92, 2.4 * force, 9 + force * 4, c[1], c[2], c[3], 70)
    end
    if kind == "stone" and force > 1 then
        at:SetUnpacked(x, y, z)
        FX.Sparks(at, 2, -dx, -dy)
    end
end

---------------------------------------------------------------- powder

local FLASH = {"effects/muzzleflash1", "effects/muzzleflash2", "effects/muzzleflash3", "effects/muzzleflash4"}
-- a white wink and a tongue of fire, a hard cloud shot out of the mouth that brakes in the air, and a haze that hangs
-- there and drifts off with the wind. ground: height of the land under it (nil: not worth a look)
function FX.Muzzle(p, dir, big, ground)
    local x, y, z, dx, dy, dz = p.x, p.y, p.z, dir.x, dir.y, dir.z
    if share(x, y, z, 4) > 0 then
        add(FLASH[rnd(4)], x + dx * 5, y + dy * 5, z, dx * 40, dy * 40, 0, 0.06, 255, big and 26 or 9, big and 40 or 14, 255, 240, 210)
        for k = 1, big and 4 or 2 do
            add("effects/fire_cloud1", x + dx * k * 5, y + dy * k * 5, z + dz * k * 5, dx * (big and 320 or 170) * k * 0.5, dy * (big and 320 or 170) * k * 0.5, dz * 90,
                0.07 + k * 0.018, 240, (big and 13 or 5) - k, (big and 22 or 8) - k * 2, 255, 214, 150)
        end
    end
    for _ = 1, share(x, y, z, big and 9 or 4) do
        local s = (big and 420 or 250) * (0.4 + rnd() * 0.7)
        local q = add("effects/spark", x, y, z, dx * s + r1(40), dy * s + r1(40), dz * s + r1(40) + 20, 0.16 + rnd() * 0.2, 230, 1.2, 0, 255, 190, 100, 120, 0, 0, -300)
        if q then q:SetStartLength(9) q:SetEndLength(2) end
    end
    local n = share(x, y, z, big and 17 or 7)
    for k = 1, n do
        local t = k / n
        local s = (big and 330 or 150) * (0.12 + t * 0.95)
        local c = 212 + rnd(0, 34)
        add(smoke(), x + dx * t * 14, y + dy * t * 14, z + dz * t * 14, dx * s + r1(big and 26 or 11), dy * s + r1(big and 26 or 11), dz * s + r1(big and 18 or 8),
            (big and 2.1 or 1.25) * (0.6 + rnd() * 0.8), big and 150 or 118, (big and 9 or 2.6) + t * 3, (big and 50 or 16) * (0.7 + rnd() * 0.6), c, c, c, big and 190 or 170, windX * 12, windY * 12, big and 11 or 8)
    end
    for _ = 1, share(x, y, z, big and 4 or 1) do
        add(smoke(), x + dx * 30 + r1(14), y + dy * 30 + r1(14), z + r1(6), dx * 16 + windX * 12, dy * 16 + windY * 12, 6, (big and 4.6 or 2.4) * (0.8 + rnd() * 0.4), 44, big and 24 or 9, big and 92 or 34, 224, 224, 226, 20, windX * 5, windY * 5, 3, 0.3)
    end
    if not big then
        -- the pan beside the lock burns too
        if share(x, y, z, 1) > 0 then add(smoke(), x - dx * 31, y - dy * 31, z + 3, r1(8), r1(8), 34, 0.7, 120, 1.6, 9, 226, 226, 228, 60) end
    elseif ground then
        local kind = FX.Under(x, y)
        if kind == "water" then SK.World.Ripple(x + dx * 20, y + dy * 20, ground, 60, 1.6, 120)
        else
            -- the ground jumps under the mouth
            local c = PUFF[kind]
            for k = 1, share(x, y, ground, 9) do
                local a = k * 0.7 + rnd()
                add(smoke(), x + cos(a) * 10, y + sin(a) * 10, ground + 4, cos(a) * 95 + dx * 50, sin(a) * 95 + dy * 50, 10, 0.8 + rnd() * 0.5, 84, 5, 27, c[1], c[2], c[3], 170)
            end
        end
    end
    local d2 = (x - ex) ^ 2 + (y - ey) ^ 2 + (z - ez) ^ 2
    if d2 < 1800 * 1800 then
        local dl = DynamicLight(28100 + rnd(1, 4))
        if dl then
            dl.pos = p + dir * 8
            dl.r, dl.g, dl.b = 255, 190, 110
            dl.brightness = big and 4 or 2
            dl.Decay, dl.Size, dl.DieTime = 2400, big and 340 or 150, CurTime() + 0.12
        end
    end
    if big then util.ScreenShake(p, 2.4, 10, 0.35, 700) end
end

---------------------------------------------------------------- hooves and wheels

-- how much ground (in cells) between two puffs, how far behind the middle and how far aside they rise, how big they are
local TREAD = {knight = {0.62, 16, 7, 9, 26, true}, trojan = {0.42, 44, 24, 13, 34}, cart = {0.5, 30, 15, 9, 24}, ram = {0.46, 40, 17, 12, 30},
    catapult = {0.46, 34, 17, 11, 28}, cannon = {0.5, 26, 14, 9, 25}, bear = {0.7, 16, 8, 8, 20}, deer = {0.8, 12, 5, 6, 16}}
function FX.Tread(u)
    local T = TREAD[u.t]
    if not T or u.climb or not u.rz then return end
    local s = u.step or 0
    if s - (u.trod or 0) < T[1] then return end
    u.trod = s
    local g = C.G
    local a = rad(u.ryaw or u.yaw)
    local c, n = cos(a), sin(a)
    u.wheel = -(u.wheel or 1)
    local x = g.ox + u.rx * SK.CELL - c * T[2] - n * T[3] * u.wheel
    local y = g.oy + u.ry * SK.CELL - n * T[2] + c * T[3] * u.wheel
    if (x - ex) ^ 2 + (y - ey) ^ 2 > 2700 * 2700 then return end
    local kind = FX.Under(x, y)
    if kind == "wood" then return end
    if kind == "water" then
        at:SetUnpacked(x, y, u.rz + 3)
        FX.Drops(at, T[4] * 0.5, 60)
        SK.World.Ripple(x, y, u.rz + 6, T[5], 1.3, 150)
        return
    end
    local k = PUFF[kind]
    for _ = 1, share(x, y, u.rz, kind == "stone" and 1 or 2) do
        add(smoke(), x + r1(4), y + r1(4), u.rz + 3, -c * 16 + r1(12) + windX * 6, -n * 16 + r1(12) + windY * 6, 9 + rnd() * 12, 0.9 + rnd() * 0.7, kind == "stone" and 34 or 58, T[4] * 0.5, T[5] * (0.8 + rnd() * 0.5),
            k[1], k[2], k[3], 60, windX * 8, windY * 8, 5)
    end
    -- a horse at full stretch throws up clods
    if T[6] and kind == "soil" and share(x, y, u.rz, 1) > 0 then chip("soil", x, y, u.rz + 3, -c * 70 + r1(30), -n * 70 + r1(30), 80 + rnd() * 60, 1.2 + rnd() * 1.4) end
end

---------------------------------------------------------------- heavy blows

-- the head of the ram, the ball of a gun: the wall gives, and part of it comes back at you
function FX.Breach(x, y, z, dx, dy, stone, big)
    local c = stone and PUFF.stone or PUFF.wood
    local kind = stone and "stone" or "wood"
    FX.Spray(x, y, z, dx, dy, big and 20 or 13, kind, big and 230 or 180, big and 1.3 or 1.1)
    for _ = 1, share(x, y, z, big and 9 or 6) do
        add(smoke(), x + r1(8), y + r1(8), z + r1(10), -dx * (40 + rnd() * 90) + r1(40), -dy * (40 + rnd() * 90) + r1(40), 12 + r1(18), 1.1 + rnd() * 0.8, 112, 7, big and 48 or 34, c[1], c[2], c[3], 110, windX * 9, windY * 9, 5)
    end
    -- what the shock shakes loose higher up runs down the wall
    for _ = 1, share(x, y, z, 4) do
        add(smoke(), x - dx * 5 - dy * r1(38), y - dy * 5 + dx * r1(38), z + 24 + rnd() * 34, r1(5), r1(5), -14, 1 + rnd() * 0.5, 66, 4, 17, c[1], c[2], c[3], 20, 0, 0, -46)
    end
    for _ = 1, big and 4 or 2 do
        FX.Chunk(stone and "shot" or "_beam", x, y, z, -dx * (60 + rnd() * 90) + r1(60), -dy * (60 + rnd() * 90) + r1(60), 90 + rnd() * 120, stone and 0.18 + rnd() * 0.22 or 0.3 + rnd() * 0.3)
    end
end

-- a stone or a ball ends its flight in the open
function FX.Crater(x, y, z)
    local kind = FX.Under(x, y)
    if kind == "water" then
        at:SetUnpacked(x, y, z)
        FX.Splash(at, 10, true)
        return false
    end
    local c = PUFF[kind]
    -- earth goes up like a fountain, heavy and dark, and rains back
    for _ = 1, share(x, y, z, 14) do
        local a, s = rnd() * 6.283, 30 + rnd() * 80
        chip(kind == "soil" and "soil" or kind, x, y, z + 4, cos(a) * s, sin(a) * s, 150 + rnd() * 190, 1.6 + rnd() ^ 2 * 4.4)
    end
    for _ = 1, share(x, y, z, 9) do
        add(smoke(), x + r1(9), y + r1(9), z + 8, r1(34), r1(34), 60 + rnd() * 110, 1 + rnd() * 0.8, 190, 11, 46, c[1] * 0.72, c[2] * 0.7, c[3] * 0.66, 90, 0, 0, -60)
    end
    -- a low ring of dust rolls outward
    local n = share(x, y, z, 13)
    for k = 1, n do
        local a = k / n * 6.283 + rnd() * 0.3
        add(smoke(), x, y, z + 7, cos(a) * 175, sin(a) * 175, 12, 1 + rnd() * 0.7, 150, 10, 40 + rnd() * 16, c[1], c[2], c[3], 170, windX * 6, windY * 6, 3)
    end
    for _ = 1, share(x, y, z, 3) do
        add(smoke(), x + r1(20), y + r1(20), z + 16, windX * 9, windY * 9, 10, 2.6 + rnd(), 52, 24, 74, c[1], c[2], c[3], 20, windX * 4, windY * 4, 3, 0.3)
    end
    return true
end

-- a building coming down: k runs from 0 to 1 while it sinks into its own dust
function FX.Crumble(x0, y0, w, h, z, stone, k)
    local c = stone and PUFF.stone or PUFF.wood
    local n = share(x0 + w / 2, y0 + h / 2, z + 20, 1.4 + (w + h) / 90)
    for _ = 1, n do
        -- out at the foot of the walls, all the way round
        local s, t = rnd(4), rnd()
        local x = s == 1 and x0 or (s == 2 and x0 + w or x0 + w * t)
        local y = s == 3 and y0 or (s == 4 and y0 + h or y0 + h * t)
        local dx, dy = (x - x0 - w / 2) / w * 2, (y - y0 - h / 2) / h * 2
        add(smoke(), x, y, z + 5 + rnd() * 26, dx * (60 + rnd() * 90), dy * (60 + rnd() * 90), 12 + rnd() * 26, 1.9 + rnd() * 1.7, 120, 16, 52 + rnd() * 44, c[1], c[2], c[3], 90, windX * 10, windY * 10, 7, 0.5)
    end
    if k < 0.8 and rnd() < 0.6 then
        for _ = 1, share(x0 + w / 2, y0 + h / 2, z, 2) do
            chip(stone and "stone" or "wood", x0 + rnd() * w, y0 + rnd() * h, z + 30 + rnd() * 40, r1(120), r1(120), 60 + rnd() * 140, 2 + rnd() * 4)
        end
    end
end

---------------------------------------------------------------- fire

local FLAME = {"particles/flamelet1", "particles/flamelet2", "particles/flamelet3", "particles/flamelet4", "particles/flamelet5"}
local burning, burnN, lookAt, burnAt = {}, 0, 0, 0
-- the same few places of a roof burn until it is mended or gone; they are chosen once
local function hearthsOf(b, z)
    local l = {}
    local g, CS = C.G, SK.CELL
    local tall = A.Height(SK.World.Look(b))
    for k = 1, min(5, 2 + floor(b.w * b.h / 5)) do
        local u, v = 0.24 + 0.52 * A.Hash(b.id, k, 1), 0.24 + 0.52 * A.Hash(b.id, k, 2)
        l[k] = {g.ox + (b.x + b.w * u) * CS, g.oy + (b.y + b.h * v) * CS, z + tall * (0.42 + 0.2 * A.Hash(b.id, k, 3))}
    end
    return l
end
function FX.Fires(now)
    if now >= lookAt or now < lookAt - 1 then
        lookAt = now + 0.5
        burnN = 0
        for _, b in pairs(C.blds) do
            if b.done and b.hp < b.maxhp * 0.5 and not b.def.wall and not b.def.line and not SK.Hidden(b) then
                burnN = burnN + 1
                burning[burnN] = b
            end
        end
        for k = #burning, burnN + 1, -1 do burning[k] = nil end
    end
    if now < burnAt and now > burnAt - 1 then return end
    burnAt = now + 0.09
    local lights = 0
    for j = 1, burnN do
        local b = burning[j]
        local l = b.fires
        if not l then
            l = hearthsOf(b, b.bz or C.G.oz)
            b.fires = l
        end
        local bad = b.hp < b.maxhp * 0.25
        -- half gone: it smoulders. Almost gone: it is alight, one place after the other
        local n = bad and #l or min(2, #l)
        for k = 1, n do
            local f = l[k]
            local x, y, z = f[1], f[2], f[3]
            if bad then
                for _ = 1, share(x, y, z, 1.3) do
                    local s = 9 + rnd() * 9
                    add(FLAME[rnd(5)], x + r1(9), y + r1(9), z + rnd() * 5, r1(7) + windX * 9, r1(7) + windY * 9, 34 + rnd() * 34, 0.42 + rnd() * 0.34, 225, s, s * 0.25, 255, 226 + rnd(0, 29), 200, 0, windX * 14, windY * 14, 34, 2)
                end
                if rnd() < 0.16 and share(x, y, z, 1) > 0 then
                    add(GLINT, x + r1(12), y + r1(12), z + 14, r1(20) + windX * 24, r1(20) + windY * 24, 60 + rnd() * 50, 1.3 + rnd() * 0.9, 255, 1.2, 0.3, 255, 170, 70, 10, windX * 20 + r1(30), windY * 20 + r1(30), 6)
                end
            end
            if rnd() < (bad and 0.36 or 0.2) and share(x, y, z, 1) > 0 then
                local c = bad and 38 + rnd(0, 16) or 104 + rnd(0, 26)
                add(smoke(), x + r1(8), y + r1(8), z + (bad and 18 or 4), windX * 10 + r1(6), windY * 10 + r1(6), 44 + rnd() * 16, 3 + rnd() * 1.6, bad and 150 or 78, 9, bad and 74 or 46, c, c * 0.97, c * 0.94, 14, windX * 13, windY * 13, 6, 0.5)
            end
        end
        if bad and lights < 2 and (l[1][1] - ex) ^ 2 + (l[1][2] - ey) ^ 2 < 2600 * 2600 then
            lights = lights + 1
            local dl = DynamicLight(28110 + lights)
            if dl then
                at:SetUnpacked(l[1][1], l[1][2], l[1][3] + 22)
                dl.pos = at
                dl.r, dl.g, dl.b = 255, 132, 48
                dl.brightness = 2.2 + rnd() * 0.7
                dl.Decay, dl.Size, dl.DieTime = 900, 380, now + 0.25
            end
        end
    end
end

-- smoke from the chimneys, thin and slow, leaning with the wind; the smithy works hard
function FX.Chimney(x, y, z, busy)
    if share(x, y, z, 1) < 1 then return end
    local c = busy and 78 or 172
    add(smoke(), x + r1(1.5), y + r1(1.5), z, windX * 5, windY * 5, 27 + rnd() * 8, 4.4 + rnd() * 2, busy and 92 or 50, 3.6, busy and 38 or 30, c, c, c + 4, 8, windX * 7, windY * 7, 1, 0.3)
end

---------------------------------------------------------------- gold

local STAR = "sprites/light_glow02_add"
-- the vein catches the light where the pick has just bitten
function FX.Glint(x, y, z, n, size)
    for _ = 1, share(x, y, z, n) do
        add(STAR, x + r1(9), y + r1(9), z + r1(7), 0, 0, 3, 0.2 + rnd() * 0.3, 235, size or 5, 0.5, 255, 214, 110)
    end
end

local seams, seamN, seamAt, winkAt = {}, 0, 0, 0
-- and now and then a vein that nobody touches winks at whoever looks that way
function FX.Seams(now)
    if now >= seamAt or now < seamAt - 6 then
        seamAt = now + 5
        seamN = 0
        for _, n in pairs(C.nodes) do
            if n.t == "gold" then
                seamN = seamN + 1
                seams[seamN] = n
            end
        end
        for k = #seams, seamN + 1, -1 do seams[k] = nil end
    end
    if seamN == 0 or (now < winkAt and now > winkAt - 1) then return end
    winkAt = now + 0.12
    local n = seams[rnd(seamN)]
    if C.nodes[n.id] ~= n then return end
    local g = C.G
    local x, y = g.ox + (n.x + 0.5) * SK.CELL, g.oy + (n.y + 0.5) * SK.CELL
    if (x - ex) ^ 2 + (y - ey) ^ 2 > 2400 * 2400 then return end
    FX.Glint(x + r1(12), y + r1(12), (n.z or g.hz[g:Idx(n.x, n.y)]) + 12 + rnd() * 14, 1, 4)
end

---------------------------------------------------------------- herbs

function FX.Herbs(x, y, z)
    for _ = 1, share(x, y, z, 4) do
        add(STAR, x + r1(9), y + r1(9), z + r1(9), r1(8), r1(8), 22 + rnd() * 16, 0.9 + rnd() * 0.5, 170, 4.5, 1, 150, 220, 110)
    end
    at:SetUnpacked(x, y, z)
    FX.Flecks(at, 1, "leaf", 24)
end
