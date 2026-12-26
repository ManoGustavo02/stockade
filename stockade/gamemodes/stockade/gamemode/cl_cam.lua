-- Stockade: the commander's camera. Looks down at the field, pans, turns and zooms.
SK = SK or {}
SK.Cam = SK.Cam or {}
local Cam = SK.Cam
local C = SK.C
local rad, deg, tan, atan, cos, sin = math.rad, math.deg, math.tan, math.atan, math.cos, math.sin

Cam.x, Cam.y, Cam.z = Cam.x or 0, Cam.y or 0, Cam.z or 0
Cam.yaw = Cam.yaw or -90          -- looking toward -Y: the fronts of the buildings face us
Cam.wantYaw = Cam.wantYaw or -90
Cam.dist = Cam.dist or 1400
Cam.wantDist = Cam.wantDist or 1400
Cam.pitch = 56
Cam.fov = 60
Cam.MIN, Cam.MAX = 300, 3000
Cam.tilt, Cam.wantTilt = Cam.tilt or 0, Cam.wantTilt or 0      -- how far the player tipped the view, over what the zoom gives
Cam.LOW, Cam.HIGH = 9, 86

local cvEdge = CreateClientConVar("stockade_edgescroll", "1", true, false, "Move the camera at the screen edges")
local cvSpeed = CreateClientConVar("stockade_camspeed", "1", true, false, "Camera speed")
local cvInvert = CreateClientConVar("stockade_invertdrag", "0", true, false, "Invert middle mouse dragging")
Cam.cvEdge, Cam.cvSpeed, Cam.cvInvert = cvEdge, cvSpeed, cvInvert

-- an admin addon is showing us something else (spectate and the like): our camera steps aside
function Cam.Yield()
    local ply = LocalPlayer()
    if not IsValid(ply) then return false end
    return ply:GetObserverMode() ~= OBS_MODE_NONE or ply:GetViewEntity() ~= ply or ply:GetNW2Bool("pr_specon")
end

function Cam.Active()
    if Cam.Yield() then return false end
    local L = C.lobby
    if not C.G then return SK.Editor and SK.Editor.open end
    return C.mode ~= "walk" and L and (L.phase == "match" or L.phase == "loading")
end

function Cam.Grid()
    if SK.Editor and SK.Editor.open and SK.Editor.G then return SK.Editor.G end
    return C.G
end

function Cam.LookAtCell(cx, cy, snap)
    local G = Cam.Grid()
    if not G then return end
    Cam.x = G.ox + cx * SK.CELL
    Cam.y = G.oy + cy * SK.CELL
    if snap then Cam.z = G:Height(cx, cy) end
end

function Cam.LookAtWorld(x, y)
    Cam.x, Cam.y = x, y
end

-- the point the camera looks at, in cells
function Cam.Cell()
    local G = Cam.Grid()
    if not G then return 0, 0 end
    return (Cam.x - G.ox) / SK.CELL, (Cam.y - G.oy) / SK.CELL
end

function Cam.View()
    local p = rad(Cam.pitch)
    local y = rad(Cam.yaw)
    local fwd = Vector(cos(p) * cos(y), cos(p) * sin(y), -sin(p))
    local origin = Vector(Cam.x, Cam.y, Cam.z) - fwd * Cam.dist
    -- looking along the ground the eye never goes under it
    local G = Cam.pitch < 40 and Cam.Grid()
    if G then
        local gx, gy = (origin.x - G.ox) / SK.CELL, (origin.y - G.oy) / SK.CELL
        origin.z = math.max(origin.z, G:Height(math.Clamp(gx, 0, G.W - 1), math.Clamp(gy, 0, G.H - 1)) + 62)
    end
    return origin, fwd:Angle()
end

-- projection that matches the engine: fov is horizontal at 4:3
local function vfov()
    return 2 * atan(tan(rad(Cam.fov) / 2) * 0.75)
end

local function curView()
    if Cam.view then return Cam.view[1], Cam.view[2] end
    return Cam.View()
end

function Cam.Ray(mx, my)
    local origin, ang = curView()
    local w, h = ScrW(), ScrH()
    local th = tan(vfov() / 2)
    local nx = (2 * mx / w - 1) * th * (w / h)
    local ny = (1 - 2 * my / h) * th
    local dir = ang:Forward() + ang:Right() * nx + ang:Up() * ny
    dir:Normalize()
    return origin, dir
end

-- world point -> screen (x, y, visible)
function Cam.ToScreen(v)
    local origin, ang = curView()
    local d = v - origin
    local f = d:Dot(ang:Forward())
    if f < 1 then return 0, 0, false end
    local th = tan(vfov() / 2)
    local w, h = ScrW(), ScrH()
    local x = d:Dot(ang:Right()) / f / (th * w / h)
    local y = d:Dot(ang:Up()) / f / th
    return (x + 1) * w / 2, (1 - y) * h / 2, true
end

-- where a screen ray meets the field (in cells); nil when it misses
function Cam.Pick(mx, my)
    local G = Cam.Grid()
    if not G then return nil end
    local o, d = Cam.Ray(mx, my)
    local CS = SK.CELL
    local step = 16
    local prevAbove
    local p = o
    for k = 0, 900 do
        p = o + d * (k * step)
        local cx, cy = (p.x - G.ox) / CS, (p.y - G.oy) / CS
        local gz
        if cx >= 0 and cy >= 0 and cx < G.W and cy < G.H then gz = G:Top(cx, cy) else gz = G.oz end
        if p.z <= gz then
            -- refine between the last two steps
            local lo, hi = (k - 1) * step, k * step
            for _ = 1, 8 do
                local mid = (lo + hi) / 2
                local q = o + d * mid
                local qx, qy = (q.x - G.ox) / CS, (q.y - G.oy) / CS
                local qz = (qx >= 0 and qy >= 0 and qx < G.W and qy < G.H) and G:Top(qx, qy) or G.oz
                if q.z <= qz then hi = mid else lo = mid end
            end
            local q = o + d * hi
            return (q.x - G.ox) / CS, (q.y - G.oy) / CS, q
        end
        if d.z >= 0 and p.z > G.oz + 4000 then return nil end
    end
    return nil
end

---------------------------------------------------------------- for those watching

-- Blows leave warmth on the field; the war camera goes where it is hottest and stays a while.
Cam.heat = Cam.heat or {}
function Cam.Warm(x, y, w)
    local k = math.floor(x / 8) + math.floor(y / 8) * 1000
    local h = Cam.heat[k]
    if not h then h = {x = x, y = y, w = 0} Cam.heat[k] = h end
    h.x, h.y, h.w = Lerp(0.2, h.x, x), Lerp(0.2, h.y, y), math.min(60, h.w + w)
end

local aim, aimT = nil, 0
function Cam.Steer(dt)
    for k, h in pairs(Cam.heat) do
        h.w = h.w - dt * (2 + h.w * 0.16)
        if h.w <= 0 then Cam.heat[k] = nil end
    end
    local G = C.G
    if not G then return end
    local f = Cam.follow
    if f then
        if not IsValid(f) then SK.Watch(nil) return end
        local k = math.min(1, dt * 3.5)
        if f:GetNWString("SKMode", "") == "walk" then
            local p = f:GetPos()
            Cam.x, Cam.y = Lerp(k, Cam.x, p.x), Lerp(k, Cam.y, p.y)
            Cam.wantDist = Lerp(k, Cam.wantDist, Cam.MIN * 1.2)
        elseif Cam.followAt then
            local a = Cam.followAt
            Cam.x, Cam.y = Lerp(k, Cam.x, a.v.x), Lerp(k, Cam.y, a.v.y)
            Cam.wantYaw = Cam.yaw + math.AngleDifference(a.yaw, Cam.yaw) * 0.6
            Cam.wantDist = Lerp(k, Cam.wantDist, math.Clamp(a.dist, Cam.MIN, Cam.MAX))
        end
        return
    end
    if not Cam.director then aim = nil return end
    local now = CurTime()
    if not aim or now > aimT then
        local best
        for _, h in pairs(Cam.heat) do
            if h.w > 5 and (not best or h.w > best.w) then best = h end
        end
        if best then aim, aimT = {best.x, best.y, 900}, now + 7
        elseif not aim or now > aimT + 6 then
            -- a quiet moment: drop in on a realm that is still standing
            local alive = {}
            for _, b in pairs(C.blds or {}) do if b.t == "keep" then alive[#alive + 1] = b end end
            local b = alive[math.random(1, math.max(1, #alive))]
            if b then aim, aimT = {b.x + 3, b.y + 3, 1300}, now + 9 end
        end
    end
    if aim then
        local tx, ty = G.ox + aim[1] * SK.CELL, G.oy + aim[2] * SK.CELL
        local far = math.sqrt((tx - Cam.x) ^ 2 + (ty - Cam.y) ^ 2)
        local k = math.min(1, dt * 1.5)
        Cam.x, Cam.y = Lerp(k, Cam.x, tx), Lerp(k, Cam.y, ty)
        -- rises over the land on long flights and settles low over the fight
        Cam.wantDist = math.Clamp(aim[3] + far * 0.5, Cam.MIN, Cam.MAX)
        Cam.wantYaw = Cam.wantYaw + dt * 3
    end
end

---------------------------------------------------------------- movement

local function basePitch() return Lerp(math.Clamp((Cam.dist - 420) / (Cam.MAX - 420), 0, 1), 46, 62) end

local lastCam = 0
hook.Add("Think", "Stockade_Cam", function()
    if not Cam.Active() then return end
    local G = Cam.Grid()
    if not G then return end
    local dt = math.min(FrameTime(), 0.1)
    local typing = vgui.GetKeyboardFocus() ~= nil or gui.IsGameUIVisible() or (SK.Input and SK.Input.chatOpen)
    local sp = Cam.dist * 1.15 * dt * cvSpeed:GetFloat()
    local mx, my = 0, 0
    if not typing then
        if input.IsKeyDown(KEY_W) or input.IsKeyDown(KEY_UP) then my = my + 1 end
        if input.IsKeyDown(KEY_S) or input.IsKeyDown(KEY_DOWN) then my = my - 1 end
        if input.IsKeyDown(KEY_D) or input.IsKeyDown(KEY_RIGHT) then mx = mx + 1 end
        if input.IsKeyDown(KEY_A) or input.IsKeyDown(KEY_LEFT) then mx = mx - 1 end
        if input.IsKeyDown(KEY_Q) then Cam.wantYaw = Cam.wantYaw - 90 * dt end
        if input.IsKeyDown(KEY_E) then Cam.wantYaw = Cam.wantYaw + 90 * dt end
    end
    if cvEdge:GetBool() and system.HasFocus() and not typing and not (SK.Input and SK.Input.dragging) then
        local x, y = input.GetCursorPos()
        local w, h = ScrW(), ScrH()
        if x <= 2 then mx = mx - 1 elseif x >= w - 3 then mx = mx + 1 end
        if y <= 2 then my = my + 1 elseif y >= h - 3 then my = my - 1 end
    end
    if mx ~= 0 or my ~= 0 then
        -- taking the camera by hand ends whatever was steering it
        Cam.director = false
        if Cam.follow then SK.Watch(nil) end
        local y = rad(Cam.yaw)
        local fx, fy = cos(y), sin(y)
        local rx, ry = sin(y), -cos(y)
        Cam.x = Cam.x + (fx * my + rx * mx) * sp
        Cam.y = Cam.y + (fy * my + ry * mx) * sp
    end
    Cam.Steer(dt)
    -- keep over the field
    local CS = SK.CELL
    Cam.x = math.Clamp(Cam.x, G.ox - 4 * CS, G.ox + (G.W + 4) * CS)
    Cam.y = math.Clamp(Cam.y, G.oy - 4 * CS, G.oy + (G.H + 4) * CS)
    local cx, cy = (Cam.x - G.ox) / CS, (Cam.y - G.oy) / CS
    local gz = G:Height(math.Clamp(cx, 0, G.W - 1), math.Clamp(cy, 0, G.H - 1))
    Cam.z = Lerp(math.min(1, dt * 4), Cam.z, gz)
    Cam.dist = Lerp(math.min(1, dt * 10), Cam.dist, Cam.wantDist)
    Cam.yaw = Lerp(math.min(1, dt * 10), Cam.yaw, Cam.wantYaw)
    Cam.tilt = Lerp(math.min(1, dt * 12), Cam.tilt, Cam.wantTilt)
    Cam.pitch = math.Clamp(basePitch() + Cam.tilt, Cam.LOW, Cam.HIGH)
    -- tell the server where we look so map props there stay drawn
    if CurTime() - lastCam > 0.5 then
        lastCam = CurTime()
        net.Start("sk_cam")
        net.WriteVector(Vector(Cam.x, Cam.y, Cam.z + 200))
        net.WriteFloat(Cam.yaw)
        net.WriteFloat(Cam.wantDist)
        net.SendToServer()
    end
end)

-- right button held and pulled: around what we look at, and from straight above down to eye level
function Cam.Turn(dx, dy)
    Cam.director = false
    if Cam.follow then SK.Watch(nil) end
    Cam.wantYaw = Cam.wantYaw - dx * 0.22
    local b = basePitch()
    Cam.wantTilt = math.Clamp(Cam.wantTilt + dy * 0.16, Cam.LOW - b, Cam.HIGH - b)
end

-- back to the usual view of the table
function Cam.Straighten()
    Cam.wantTilt = 0
    Cam.wantYaw = math.Round((Cam.wantYaw + 90) / 360) * 360 - 90
end

function Cam.Zoom(delta)
    Cam.wantDist = math.Clamp(Cam.wantDist * (delta > 0 and 0.88 or 1.14), Cam.MIN, Cam.MAX)
end

function Cam.Drag(dx, dy)
    local k = Cam.dist / ScrH() * 1.6 * (cvInvert:GetBool() and -1 or 1)
    local y = rad(Cam.yaw)
    local fx, fy = cos(y), sin(y)
    local rx, ry = sin(y), -cos(y)
    Cam.x = Cam.x - (rx * dx - fx * dy) * k
    Cam.y = Cam.y - (ry * dx - fy * dy) * k
end

-- Another addon with a camera of its own (third person, a body in first person, a swaying head) may be asked
-- before us, and then the field would never be seen from above: while our camera works, theirs keep quiet.
local quiet = {}
local function hush()
    for id, fn in pairs(hook.GetTable().CalcView or {}) do
        if id ~= "Stockade_Cam" and id ~= "Stockade_Walk" and quiet[id] ~= fn then
            local own = fn
            local function polite(...)
                if Cam.Active() then return end
                return own(...)
            end
            quiet[id] = polite
            hook.Add("CalcView", id, polite)
        end
    end
end
hook.Add("StockadeMode", "Stockade_Cam", hush)
timer.Create("Stockade_Cam", 2, 0, function() if Cam.Active() then hush() end end)

hook.Add("CalcView", "Stockade_Cam", function(ply, pos, ang, fov)
    if not Cam.Active() then Cam.view = nil return end
    local origin, a = Cam.View()
    Cam.view = {origin, a}
    return {origin = origin, angles = a, fov = Cam.fov, drawviewer = false, znear = 8, zfar = 60000}
end)

-- the commander's own body stays put while commanding
hook.Add("CreateMove", "Stockade_Cam", function(cmd)
    if Cam.Active() then
        cmd:ClearMovement()
        cmd:RemoveKey(IN_ATTACK)
        cmd:RemoveKey(IN_ATTACK2)
        cmd:RemoveKey(IN_JUMP)
        cmd:RemoveKey(IN_USE)
        cmd:SetMouseX(0)
        cmd:SetMouseY(0)
    end
end)

hook.Add("ShouldDrawLocalPlayer", "Stockade_Cam", function()
    if Cam.Active() then return false end
end)

-- a commander has no arms in the picture: whatever another addon put in the player's hands stays out of sight
local function noHands()
    if Cam.Active() then return true end
end
hook.Add("PreDrawViewModel", "Stockade_Cam", noHands)
hook.Add("PreDrawPlayerHands", "Stockade_Cam", noHands)
