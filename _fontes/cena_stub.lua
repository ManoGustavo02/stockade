-- Um GMod de mentira, só o bastante para rodar o desenho do mundo do cliente fora do jogo.
-- Guarda cada malha desenhada com a matriz e o material do momento, para o Python pintar.
CLIENT, SERVER = true, false
local floor, sin, cos, rad, sqrt = math.floor, math.sin, math.cos, math.rad, math.sqrt
math.atan2 = math.atan2 or math.atan
function math.Clamp(v, a, b) return v < a and a or (v > b and b or v) end
function math.Round(v) return floor(v + 0.5) end
function math.ApproachAngle(a, b, d) local k = (b - a + 180) % 360 - 180 return a + math.Clamp(k, -d, d) end
function math.Approach(a, b, d) if a < b then return math.min(b, a + d) end return math.max(b, a - d) end
function math.NormalizeAngle(a) return (a + 180) % 360 - 180 end
function math.AngleDifference(a, b) return (a - b + 180) % 360 - 180 end
function Lerp(f, a, b) return a + (b - a) * f end

local V = {}
V.__index = V
function Vector(x, y, z) if type(x) == "table" then return Vector(x.x, x.y, x.z) end return setmetatable({x = x or 0, y = y or 0, z = z or 0}, V) end
V.__add = function(a, b) return Vector(a.x + b.x, a.y + b.y, a.z + b.z) end
V.__sub = function(a, b) return Vector(a.x - b.x, a.y - b.y, a.z - b.z) end
V.__unm = function(a) return Vector(-a.x, -a.y, -a.z) end
V.__mul = function(a, b) if type(a) == "number" then a, b = b, a end return Vector(a.x * b, a.y * b, a.z * b) end
V.__div = function(a, b) return Vector(a.x / b, a.y / b, a.z / b) end
function V:SetUnpacked(x, y, z) self.x, self.y, self.z = x, y, z end
function V:LengthSqr() return self.x ^ 2 + self.y ^ 2 + self.z ^ 2 end
function V:Length() return sqrt(self:LengthSqr()) end
function V:DistToSqr(o) return (self - o):LengthSqr() end
function V:Length2D() return sqrt(self.x ^ 2 + self.y ^ 2) end
function V:Cross(b) return Vector(self.y * b.z - self.z * b.y, self.z * b.x - self.x * b.z, self.x * b.y - self.y * b.x) end
function V:Dot(b) return self.x * b.x + self.y * b.y + self.z * b.z end
function V:LengthSqr() return self.x ^ 2 + self.y ^ 2 + self.z ^ 2 end
function V:GetNormalized() local l = self:Length() return l > 0 and self / l or Vector() end
function V:Angle() return Angle(-math.deg(math.atan2(self.z, sqrt(self.x ^ 2 + self.y ^ 2))), math.deg(math.atan2(self.y, self.x)), 0) end
function LerpVector(f, a, b) return a + (b - a) * f end
function VectorRand() return Vector(math.random() * 2 - 1, math.random() * 2 - 1, math.random() * 2 - 1) end

local function angMat(a)
    local sp, cp, sy, cy, sr, cr = sin(rad(a.p)), cos(rad(a.p)), sin(rad(a.y)), cos(rad(a.y)), sin(rad(a.r)), cos(rad(a.r))
    return {cp * cy, sr * sp * cy - cr * sy, cr * sp * cy + sr * sy, cp * sy, sr * sp * sy + cr * cy, cr * sp * sy - sr * cy, -sp, sr * cp, cr * cp}
end
local An = {}
An.__index = An
function Angle(p, y, r) return setmetatable({p = p or 0, y = y or 0, r = r or 0}, An) end
An.__add = function(a, b) return Angle(a.p + b.p, a.y + b.y, a.r + b.r) end
An.__mul = function(a, b) return Angle(a.p * b, a.y * b, a.r * b) end
function An:Forward() local m = angMat(self) return Vector(m[1], m[4], m[7]) end
function An:Right() local m = angMat(self) return Vector(-m[2], -m[5], -m[8]) end
function An:Up() local m = angMat(self) return Vector(m[3], m[6], m[9]) end
function An:RotateAroundAxis(ax, deg)
    local m = angMat(self)
    local c, s, x, y, z = cos(rad(deg)), sin(rad(deg)), ax.x, ax.y, ax.z
    local t = 1 - c
    local R = {t * x * x + c, t * x * y - s * z, t * x * z + s * y, t * x * y + s * z, t * y * y + c, t * y * z - s * x, t * x * z - s * y, t * y * z + s * x, t * z * z + c}
    local o = {}
    for i = 0, 2 do for j = 1, 3 do o[i * 3 + j] = R[i * 3 + 1] * m[j] + R[i * 3 + 2] * m[3 + j] + R[i * 3 + 3] * m[6 + j] end end
    self.p = math.deg(math.asin(math.Clamp(-o[7], -1, 1)))
    self.y = math.deg(math.atan2(o[4], o[1]))
    self.r = math.deg(math.atan2(o[8], o[9]))
end

local M = {}
M.__index = M
function Matrix() local m = setmetatable({}, M) m:Identity() return m end
function M:Identity() for k = 1, 16 do self[k] = (k - 1) % 5 == 0 and 1 or 0 end end
function M:SetTranslation(v) self[4], self[8], self[12] = v.x, v.y, v.z end
function M:SetAngles(a) local r = angMat(a) for i = 0, 2 do for j = 1, 3 do self[i * 4 + j] = r[i * 3 + j] end end end
function M:SetUnpacked(...) local t = {...} assert(#t == 16, "matriz") for k = 1, 16 do self[k] = t[k] end end
local function mul(a, b)
    local o = {}
    for i = 0, 3 do for j = 1, 4 do o[i * 4 + j] = a[i * 4 + 1] * b[j] + a[i * 4 + 2] * b[4 + j] + a[i * 4 + 3] * b[8 + j] + a[i * 4 + 4] * b[12 + j] end end
    for k = 1, 16 do a[k] = o[k] end
end
function M:Translate(v) local t = Matrix() t:SetTranslation(v) mul(self, t) end
function M:Rotate(a) local t = Matrix() t:SetAngles(a) mul(self, t) end
function M:SetScale(v) self[1], self[6], self[11] = v.x, v.y, v.z end
function M:Scale(v) local t = Matrix() t[1], t[6], t[11] = v.x, v.y, v.z mul(self, t) end

function Color(r, g, b, a) return {r = r, g = g, b = b, a = a or 255} end

DRAWS, CURMAT = {}, "?"
local stack = {}
cam = {PushModelMatrix = function(m) local c = {} for k = 1, 16 do c[k] = m[k] end stack[#stack + 1] = c end,
    PopModelMatrix = function() assert(#stack > 0, "pop sem push") stack[#stack] = nil end,
    Start3D2D = function() end, IgnoreZ = function() end, End3D2D = function() end}
function STACKDEPTH() return #stack end
MESHES, TRISBUILT = 0, 0
local Me = {}
Me.__index = Me
function Mesh() MESHES = MESHES + 1 return setmetatable({}, Me) end
function Me:BuildFromTriangles(v)
    assert(#v % 3 == 0 and #v > 0 and #v <= 65535, "malha com " .. #v)
    TRISBUILT = TRISBUILT + #v / 3
    local d = {}
    for k = 1, #v do
        local q = v[k]
        local p, c = q.pos, q.color
        assert(p.x == p.x and q.u == q.u, "NaN")
        d[#d + 1] = p.x d[#d + 1] = p.y d[#d + 1] = p.z d[#d + 1] = q.u or 0 d[#d + 1] = q.v or 0
        d[#d + 1] = c.r d[#d + 1] = c.g d[#d + 1] = c.b d[#d + 1] = c.a or 255
    end
    self.d = d
end
function Me:Draw()
    assert(not self.dead, "malha destruída")
    if SEMCOR then return end
    local top = stack[#stack]
    local k = CURM and CURM.kv
    MESHID = MESHID or 0
    if not self.id then MESHID = MESHID + 1 self.id = MESHID end
    DRAWS[#DRAWS + 1] = {m = top, d = self.d, id = self.id, mat = CURMAT, clip = CLIP, uv = CURM and CURM.uv, col = CURM and CURM.col, al = k and tonumber(k['$alpha']), tr = k and k['$translucent'] and true or nil, dep = DEPTHW}
end
function Me:Destroy() assert(not self.dead) self.dead = true MESHES = MESHES - 1 end

mesh = {}
local q, cv
MATERIAL_QUADS, MATERIAL_TRIANGLES = 7, 2
function mesh.Begin(t, n) q, cv = {}, {u = 0, v = 0} assert(n > 0) end
function mesh.Position(p) cv.p = p end
function mesh.TexCoord(_, u, v) cv.u, cv.v = u, v end
function mesh.Color(r, g, b, a) cv.r, cv.g, cv.b, cv.a = r, g, b, a end
function mesh.AdvanceVertex() q[#q + 1] = {cv.p.x, cv.p.y, cv.p.z, cv.u, cv.v, cv.r, cv.g, cv.b, cv.a} end
function mesh.End()
    local d = {}
    for k = 1, #q, 4 do for _, j in ipairs({0, 1, 2, 0, 2, 3}) do for m = 1, 9 do d[#d + 1] = q[k + j][m] end end end
    DRAWS[#DRAWS + 1] = {d = d, mat = CURMAT}
end

local Mt = {}
Mt.__index = Mt
function Mt:IsError() return false end
function Mt:GetTexture() return self.path end
function Mt:SetTexture(_, t) self.tex = t end
function Mt:SetVector(n, v) if n == "$color" then self.col = {v.x, v.y, v.z} else self.col2 = v.x end end
function Mt:SetMatrix(_, m) self.uv = {m[1], m[6], m[4], m[8]} end
function Mt:SetFloat() end
function Mt:Width() return 64 end
function Mt:Height() return 64 end
function Material(p) return setmetatable({path = p, tex = p}, Mt) end
function CreateMaterial(n, _, t)
    local m = setmetatable({path = t and t["$basetexture"] or n, kv = t}, Mt)
    local c = t and t["$color"]
    if c then local r, g, b = c:match("([%d.]+) +([%d.]+) +([%d.]+)") m.col = {tonumber(r), tonumber(g), tonumber(b)} end
    return m
end

EYE, EYEA = Vector(), Angle()
function EyePos() return EYE end
function EyeAngles() return EYEA end
NOW = 10
function CurTime() return NOW end
function SysTime() return os.clock() end
function FrameTime() return 0.016 end
FRAMEN = 0
function FrameNumber() return FRAMEN end
function ScrW() return 1760 end
function ScrH() return 990 end
function IsValid(x) return x ~= nil and x ~= false and not (type(x) == "table" and x.dead) end

local noop = setmetatable({}, {__index = function() return function() end end})
render = setmetatable({
    SetMaterial = function(m) CURM = m CURMAT = m.tex or m.path end,
    GetLightColor = function(p) return LIGHT and LIGHT(p) or Vector(0.6, 0.6, 0.6) end,
    PushCustomClipPlane = function(n, d) CLIP = -d end, PopCustomClipPlane = function() CLIP = nil end,
    OverrideColorWriteEnable = function(on, w) SEMCOR = on and not w end,
    DrawQuad = function(a, b, c, d, col)
        local o = {}
        for _, p in ipairs({a, b, c, a, c, d}) do for _, v in ipairs({p.x, p.y, p.z, 0.5, 0.5, col.r, col.g, col.b, col.a or 255}) do o[#o + 1] = v end end
        DRAWS[#DRAWS + 1] = {d = o, mat = "color/white", tr = true}
    end,
    OverrideDepthEnable = function(on, w) DEPTHW = on and w or nil end,
    DrawQuadEasy = function(p, n, w, h, col)
        -- só os deitados: é o que a prévia precisa ver
        if n.z < 0.9 or not col then return end
        local o = {}
        w, h = w / 2, h / 2
        for _, c in ipairs({{-w, -h, 0, 0}, {w, -h, 1, 0}, {w, h, 1, 1}, {-w, -h, 0, 0}, {w, h, 1, 1}, {-w, h, 0, 1}}) do
            for _, v in ipairs({p.x + c[1], p.y + c[2], p.z, c[3], c[4], col.r, col.g, col.b, col.a or 255}) do o[#o + 1] = v end
        end
        DRAWS[#DRAWS + 1] = {d = o, mat = CURMAT, tr = true}
    end,
    StartBeam = function() BEAM = {} end, AddBeam = function(p, w, u, c) BEAM[#BEAM + 1] = {p.x, p.y, p.z, w, u, c} end,
    EndBeam = function()
        local o = {}
        for i = 1, #BEAM - 1 do
            local a, b = BEAM[i], BEAM[i + 1]
            local d, e = Vector(b[1] - a[1], b[2] - a[2], b[3] - a[3]), Vector(a[1] - EYE.x, a[2] - EYE.y, a[3] - EYE.z)
            local s = d:Cross(e):GetNormalized()
            for _, c in ipairs({{a, -1, 0}, {b, -1, 0}, {b, 1, 1}, {a, -1, 0}, {b, 1, 1}, {a, 1, 1}}) do
                local q, k = c[1], c[2] * c[1][4] / 2
                for _, v in ipairs({q[1] + s.x * k, q[2] + s.y * k, q[3] + s.z * k, q[5], c[3], q[6].r, q[6].g, q[6].b, q[6].a or 255}) do o[#o + 1] = v end
            end
        end
        DRAWS[#DRAWS + 1] = {d = o, mat = CURMAT, tr = true}
    end,
}, {__index = function() return function() end end})
surface, draw, vgui, gui, input, sound, net, timer, game, file, language, chat, resource, concommand, system =
    noop, noop, noop, noop, noop, noop, noop, noop, noop, noop, noop, noop, noop, noop, noop
util = setmetatable({TraceLine = function(t)
    local z = GROUND(t.start.x, t.start.y)
    local o = t.output or {}
    o.Hit, o.StartSolid = z <= t.start.z and z >= t.endpos.z, false
    o.HitPos = Vector(t.start.x, t.start.y, z)
    return o
end}, {__index = function() return function() end end})
file = setmetatable({Read = function(p) return string.find(p, "meshes", 1, true) and PECAS or nil end}, {__index = function() return function() end end})
function ErrorNoHalt(s) print(s) end
function string.Explode(sep, s) local o = {} for q in string.gmatch(s .. sep, "(.-)" .. sep) do o[#o + 1] = q end return o end
hook = {t = {}, Add = function(e, n, f) hook.t[e] = hook.t[e] or {} hook.t[e][n] = f end,
    Run = function(e, ...) for _, f in pairs(hook.t[e] or {}) do f(...) end end}
local cv = {GetInt = function(s) return tonumber(s.v) or 0 end, GetFloat = function(s) return tonumber(s.v) or 0 end, GetBool = function(s) return s.v ~= "0" end, GetString = function(s) return s.v end}
cv.__index = cv
RealTime = RealTime or function() return CurTime() end
function CreateClientConVar(_, v) return setmetatable({v = v}, cv) end
CreateConVar = CreateClientConVar
function GetConVar() return setmetatable({v = "1"}, cv) end
-- partículas de verdade (posição, arrasto, peso, quique), para previa_fx.py poder pintar o ar do jogo
PLIVE = {}
local Pt = {}
Pt.__index = function(_, k) return Pt[k] or function() end end
function Pt:SetVelocity(v) self.v = Vector(v) end
function Pt:SetGravity(v) self.g = Vector(v) end
function Pt:SetAirResistance(n) self.drag = n end
function Pt:SetDieTime(n) self.life = n end
function Pt:SetStartAlpha(n) self.a0 = n end
function Pt:SetEndAlpha(n) self.a1 = n end
function Pt:SetStartSize(n) self.s0 = n end
function Pt:SetEndSize(n) self.s1 = n end
function Pt:SetRoll(n) self.roll = n end
function Pt:SetRollDelta(n) self.dr = n end
function Pt:SetColor(r, g, b) assert(r >= 0 and r <= 255 and g >= 0 and g <= 255 and b >= 0 and b <= 255, "cor fora da faixa") self.r, self.gr, self.b = r, g, b end
function Pt:SetCollide(on) self.hit = on end
function Pt:SetBounce(n) self.bounce = n end
function Pt:SetStartLength(n) self.l0 = n end
function Pt:SetEndLength(n) self.l1 = n end
function ParticleEmitter() return {IsValid = function() return true end, SetPos = function() end, Add = function(_, m, p)
    assert(m and p)
    PARTS = (PARTS or 0) + 1
    local q = setmetatable({m = m, p = Vector(p), v = Vector(), g = Vector(), drag = 0, life = 1, a0 = 255, a1 = 0, s0 = 1, s1 = 1, roll = 0, dr = 0, r = 255, gr = 255, b = 255, hit = false, bounce = 0, l0 = 0, l1 = 0, age = 0}, Pt)
    PLIVE[#PLIVE + 1] = q
    return q
end} end
function PSTEP(dt)
    local n = 0
    for i = 1, #PLIVE do
        local q = PLIVE[i]
        q.age = q.age + dt
        if q.age < q.life then
            n = n + 1
            PLIVE[n] = q
            local v, k = q.v, math.max(0, 1 - q.drag * dt / 100)
            v.x, v.y, v.z = (v.x + q.g.x * dt) * k, (v.y + q.g.y * dt) * k, (v.z + q.g.z * dt) * k
            q.p.x, q.p.y, q.p.z = q.p.x + v.x * dt, q.p.y + v.y * dt, q.p.z + v.z * dt
            q.roll = q.roll + q.dr * dt
            if q.hit then
                local z = GROUND(q.p.x, q.p.y)
                if q.p.z < z then q.p.z = z v.x, v.y, v.z = v.x * 0.6, v.y * 0.6, math.abs(v.z) * q.bounce end
            end
        end
    end
    for i = #PLIVE, n + 1, -1 do PLIVE[i] = nil end
end
function DynamicLight() return {} end
function LocalPlayer() return {SteamID64 = function() return "1" end, IsValid = function() return true end} end
MASK_SOLID_BRUSHONLY, MASK_SOLID, KEY_LCONTROL, MOUSE_LEFT, MOUSE_RIGHT, MOUSE_MIDDLE = 1, 2, 3, 107, 108, 109
TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER, TEXT_ALIGN_RIGHT = 0, 1, 2
vector_origin, angle_zero = Vector(), Angle()
if not RealFrameTime then function RealFrameTime() return 1 / 60 end end
