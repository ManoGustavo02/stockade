-- Stockade: the small life of the field. Who wears what, lines in the water, rings on it, hens in their yard.
SK = SK or {}
SK.World = SK.World or {}
local W = SK.World
local C = SK.C
local A = SK.A
local floor, min, max, sin, cos, rad, sqrt = math.floor, math.min, math.max, math.sin, math.cos, math.rad, math.sqrt

---------------------------------------------------------------- which figure stands for a unit

local LOOKS = {"peasant2", "peasant3", "peasant4", "peasant5", "peasant6"}
W.LOOKS = LOOKS

-- no two neighbours alike: the same peasant always keeps the same clothes and hair. A warship shows its guns once
-- it has them, a cart its bales while there is something on it.
function W.RigName(u)
    local t, n = u.t, nil
    if t == "peasant" then
        n = LOOKS[u.id % (A.small and 3 or 6)]
    elseif t == "warship" then
        local F = C.factions and C.factions[u.f]
        if F and (F.gunned or (u.f == C.myF and C.techs and C.techs.shipguns)) then n = "warship2" end
    elseif t == "cart" then
        if (u.carry or 0) > 0 then n = "cart2" end
    end
    return n and A.RigOf(n) and n or t
end

---------------------------------------------------------------- rings on the water

-- a fixed handful, used in turn: nothing is made or thrown away while they spread
local RINGS = 72
local rings, ringAt = {}, 0
for k = 1, RINGS do rings[k] = {at = Vector(), t0 = -9, life = 1, s = 1, a = 0} end
function W.Ripple(x, y, z, size, life, alpha)
    ringAt = ringAt % RINGS + 1
    local r = rings[ringAt]
    r.at:SetUnpacked(x, y, z + 0.5)
    r.t0, r.life, r.s, r.a = CurTime(), life or 1.6, size or 20, alpha or 130
end

local UP = Vector(0, 0, 1)
local ringMat
local ringCol = Color(236, 244, 248, 255)
local function drawRings(now)
    local set = false
    for k = 1, RINGS do
        local r = rings[k]
        local q = (now - r.t0) / r.life
        if q >= 0 and q < 1 then
            if not set then
                ringMat = ringMat or A.Image("sk_ring_1", "stockade/ring.png")
                render.SetMaterial(ringMat)
                render.OverrideDepthEnable(true, false)
                set = true
            end
            local s = r.s * (0.2 + 1.8 * q * (2 - q))
            ringCol.a = r.a * (1 - q) * min(1, q * 8)
            render.DrawQuadEasy(r.at, UP, s, s, ringCol, k * 47)
        end
    end
    if set then
        render.OverrideDepthEnable(false)
        render.SetMaterial(A.mat)
    end
end

---------------------------------------------------------------- rod, line and float

-- where the tip of the rod is through the whole movement, read once from the figure itself
local TIPS = 48
local tips
local function readTips()
    local r = A.RigOf("peasant")
    local an = r and r.anims.fish
    local rod
    for i, p in ipairs(r and r.parts or {}) do if p.n == "rod" then rod = i end end
    if not an or not rod then return false end
    local buf, l = {}, {}
    for k = 0, TIPS do
        A.Pose(r, an, min(0.9999, k / TIPS), buf)
        local x, y, z, i = 34, 0, -0.9, rod
        while i and i > 0 do
            local p, o = r.parts[i], (i - 1) * 6
            local cx, sx, cy, sy, cz, sz = cos(rad(buf[o + 1])), sin(rad(buf[o + 1])), cos(rad(buf[o + 2])), sin(rad(buf[o + 2])), cos(rad(buf[o + 3])), sin(rad(buf[o + 3]))
            local nx = cz * cy * x + (cz * sy * sx - sz * cx) * y + (cz * sy * cx + sz * sx) * z
            local ny = sz * cy * x + (sz * sy * sx + cz * cx) * y + (sz * sy * cx - cz * sx) * z
            local nz = -sy * x + cy * sx * y + cy * cx * z
            x, y, z = nx + p.piv[1] + buf[o + 4], ny + p.piv[2] + buf[o + 5], nz + p.piv[3] + buf[o + 6]
            i = p.par
        end
        l[k] = {x, y, z}
    end
    return l
end

local fishers, fishN = {}, 0
-- told by cl_world.lua as it draws the man: he fishes, and this is the moment he is in
function W.Fishing(u, x, y, z, t)
    fishN = fishN + 1
    local f = fishers[fishN]
    if not f then f = {} fishers[fishN] = f end
    f.u, f.x, f.y, f.z, f.t = u, x, y, z, t
end

local tip, hook, mid = Vector(), Vector(), Vector()
local frame, turn = Matrix(), Angle()
local lineCol = Color(214, 210, 196, 200)
local function put(name, at, p, y, r)
    frame:Identity()
    frame:SetTranslation(at)
    turn.p, turn.y, turn.r = p, y, r
    frame:SetAngles(turn)
    cam.PushModelMatrix(frame)
    A.DrawMeshes(A.Prop(name, 1))
    cam.PopModelMatrix()
end

local BITE, HAUL, CATCH, CAST, DOWN = 0.5, 0.58, 0.84, 0.88, 0.975
local function drawFisher(f, now)
    local u, t = f.u, f.t
    local yaw = u.ryaw or u.yaw
    local c, s = cos(rad(yaw)), sin(rad(yaw))
    local q = t * TIPS
    local k = min(TIPS - 1, floor(q))
    q = q - k
    local a, b = tips[k], tips[k + 1]
    local lx, ly, lz = a[1] + (b[1] - a[1]) * q, a[2] + (b[2] - a[2]) * q, a[3] + (b[3] - a[3]) * q
    tip:SetUnpacked(f.x + c * lx - s * ly, f.y + s * lx + c * ly, f.z + lz)
    -- where the float rides: a throw away from the bank, each man at his own spot
    local wz = (u.fishZ or f.z) + 0.6
    local far, off = 76 + u.id % 5 * 5, (u.id % 7 - 3) * 4
    local wx, wy = f.x + c * far - s * off, f.y + s * far + c * off
    local fish, sag = nil, 9
    local was = u.fishT or t
    u.fishT = t
    local function passed(m) return was < m and t >= m and t - was < 0.4 end
    if t < HAUL then
        local dip = t > BITE and sin((t - BITE) / (HAUL - BITE) * math.pi * 3) * 2.6 or 0
        hook:SetUnpacked(wx + sin(now * 0.7 + u.id) * 1.6, wy + cos(now * 0.6 + u.id) * 1.6, wz + sin(now * 2.1 + u.id) * 0.35 - max(0, dip))
        if (u.ringT or 0) < now then
            u.ringT = now + 1.4 + (u.id * 13 % 7) * 0.12
            W.Ripple(wx, wy, wz - 0.6, 11, 1.5, 90)
        end
        if passed(BITE) then W.Ripple(wx, wy, wz - 0.6, 20, 1.1, 170) end
    elseif t < CAST then
        -- up it comes, swings in under the tip and is taken off the hook
        local g = min(1, (t - HAUL) / 0.13)
        g = g * g * (3 - 2 * g)
        local sw = sin((t - HAUL) * 46) * 5 * (1 - (t - HAUL) / (CAST - HAUL))
        hook:SetUnpacked(wx + (tip.x + c * sw - wx) * g, wy + (tip.y + s * sw - wy) * g, wz + (tip.z - 27 - wz) * g)
        fish = t < CATCH
        sag = 9 * (1 - g)
        if passed(HAUL) then
            W.Ripple(wx, wy, wz - 0.6, 34, 1.7, 220)
            W.Ripple(wx + 5, wy - 4, wz - 0.6, 20, 1.2, 170)
            if SK.FX and SK.FX.Drops then SK.FX.Drops(hook, 5) end
            SK.Snd.Play3D("plop", hook, 0.35)
        end
    else
        local g = min(1, (t - CAST) / (DOWN - CAST))
        hook:SetUnpacked(tip.x + (wx - tip.x) * g, tip.y + (wy - tip.y) * g, tip.z - 27 + (wz - tip.z + 27) * g + sin(g * math.pi) * 30)
        sag = 9 * g
        if passed(DOWN) then
            W.Ripple(wx, wy, wz - 0.6, 24, 1.4, 180)
            SK.Snd.Play3D("plop", hook, 0.2)
        end
    end
    render.SetMaterial(A.flat)
    render.StartBeam(6)
    for i = 0, 5 do
        local g = i / 5
        mid:SetUnpacked(tip.x + (hook.x - tip.x) * g, tip.y + (hook.y - tip.y) * g, tip.z + (hook.z - tip.z) * g - sag * 4 * g * (1 - g))
        render.AddBeam(mid, 0.45, g, lineCol)
    end
    render.EndBeam()
    render.SetMaterial(A.mat)
    put("float", hook, 0, yaw, t < HAUL and sin(now * 1.9 + u.id) * 9 or 0)
    if fish then
        hook.z = hook.z - 6
        put("fish", hook, -82 + sin(now * 31) * 9, yaw, sin(now * 37) * 26)
    end
end

---------------------------------------------------------------- hens

-- spots of the yard (seen from the front of the coop) and which of them a hen can walk between in a straight line
local YARD = {{23, 63}, {20, 84}, {36, 83}, {50, 84}, {50, 61}, {57, 71}, {72, 68}, {60, 86}}
local NEXT = {{2}, {1, 3}, {2, 4}, {3, 6, 8}, {4, 6}, {4, 5, 7}, {6, 5}, {4, 3}}
local henAt = Vector()

local function hens(b, ox, oy, z, now)
    local l = b.hens
    if not l then
        l = {}
        for k = 1, 3 do
            local s = (b.id + k * 3) % #YARD + 1
            l[k] = {from = s, to = s, t0 = now, dur = 0.01, rest = now + A.Hash(b.id, k, 1) * 4, yaw = k * 110}
        end
        b.hens = l
    end
    local rot = b.rot or 0
    for k = 1, 3 do
        local h = l[k]
        local p, q = YARD[h.from], YARD[h.to]
        local g = (now - h.t0) / h.dur
        local peck, bob = 0, 0
        if g >= 1 then
            g = 1
            if now > h.rest then
                local way = NEXT[h.to]
                h.from, h.to = h.to, way[math.random(#way)]
                p, q = YARD[h.from], YARD[h.to]
                h.t0, g = now, 0
                h.dur = sqrt((q[1] - p[1]) ^ 2 + (q[2] - p[2]) ^ 2) / (13 + k * 2)
                h.rest = now + h.dur + 1.6 + math.random() * 5
                h.want = math.deg(math.atan2(q[2] - p[2], q[1] - p[1]))
            else
                -- head down to the grain, twice or three times, then a look around
                local c = (now * 0.55 + k * 0.37 + b.id * 0.13) % 1
                if c < 0.62 then peck = max(0, sin(c / 0.62 * math.pi * 6)) end
                if c > 0.8 and c < 0.84 then h.want = (h.want or 0) + (k - 2) * 1.3 end
            end
        else bob = sin(now * 17 + k) end
        h.yaw = math.ApproachAngle(h.yaw, h.want or h.yaw, FrameTime() * 260)
        local side = (k - 2) * 3.4
        local lx, ly = A.Turn(p[1] + (q[1] - p[1]) * g + side, p[2] + (q[2] - p[2]) * g + side * 0.6, b.def.w, b.def.h, rot)
        henAt:SetUnpacked(ox + lx, oy + ly, z + 0.6 + math.abs(bob) * 0.7)
        put("hen" .. (k - 1), henAt, peck * 34 + bob * 3, h.yaw + rot * 90, bob * 4)
    end
end

-- called for every finished coop in sight, with the atlas already set
function W.DrawHens(b, ox, oy, z, eye)
    if not A.GeoOf("hen0") then return end
    if (ox + 48 - eye.x) ^ 2 + (oy + 48 - eye.y) ^ 2 + (z - eye.z) ^ 2 > 2300 * 2300 then return end
    hens(b, ox, oy, z, CurTime())
end

---------------------------------------------------------------- the frame

function W.LifeStart() fishN = 0 end

function W.DrawLife(now)
    if fishN > 0 then
        if tips == nil then tips = readTips() end
        if tips then for k = 1, fishN do drawFisher(fishers[k], now) end end
    end
    drawRings(now)
end
