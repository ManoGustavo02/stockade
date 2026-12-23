# Confere a leitura do mapa (sv_field.lua) num mundinho de caixas: casa com porta, ponte, porão com rampa,
# caverna, lago e telhado. Mostra um desenho: . livre  # bloqueado  ~ água  i interior  n sem construção
import os
from lupa.luajit21 import LuaRuntime
import sim
L = LuaRuntime(unpack_returned_tuples=True)
run = L.eval("function(c, n) assert(loadstring(c, '@' .. n))() end")
L.execute(r'''
SERVER, CLIENT = true, false
MASK_SOLID, MASK_SOLID_BRUSHONLY, MASK_WATER, CONTENTS_WATER, CONTENTS_SOLID = 1, 2, 3, 32, 1
MAT_GRASS, MAT_DIRT, MAT_SAND, MAT_SNOW, MAT_FOLIAGE = 85, 68, 78, 74, 79
bit = require("bit")
local V = {} V.__index = V
V.__add = function(a, b) return Vector(a.x + b.x, a.y + b.y, a.z + b.z) end
V.__sub = function(a, b) return Vector(a.x - b.x, a.y - b.y, a.z - b.z) end
function Vector(x, y, z) return setmetatable({x = x, y = y, z = z}, V) end
function math.Clamp(v, a, b) return math.max(a, math.min(b, v)) end
function IsValid(e) return e ~= nil end
function ErrorNoHalt(s) error(s) end
hook = {Add = function(_, n, f) if n == "Stockade_FieldJobs" then TICK = f end end}
local T = 0
function SysTime() T = T + 0.0001 return T end
BOX, WATER = {}, {}
local function box(l, x0, y0, z0, x1, y1, z1) l[#l + 1] = {x0 * 48, y0 * 48, z0, x1 * 48, y1 * 48, z1} end
-- chão grosso, com o buraco do porão e da caverna
for y = 0, 39 do for x = 0, 59 do
    local por = x >= 40 and x < 48 and y >= 4 and y < 12          -- porão: teto no nível do chão
    local ram = x >= 36 and x < 40 and y >= 6 and y < 10          -- rampa que desce até ele
    local lago = x >= 4 and x < 14 and y >= 26 and y < 36
    if por then box(BOX, x, y, -600, x + 1, y + 1, -220) box(BOX, x, y, -16, x + 1, y + 1, 0)
    elseif ram then box(BOX, x, y, -600, x + 1, y + 1, -(x - 35) * 44)
    elseif lago then box(BOX, x, y, -600, x + 1, y + 1, -120) box(WATER, x, y, -120, x + 1, y + 1, -10)
    else box(BOX, x, y, -600, x + 1, y + 1, 0) end
end end
-- casa 14x10 com paredes, porta de 3 casas e telhado a 300
local function house(x0, y0, w, h, top, door)
    for x = x0, x0 + w - 1 do for y = y0, y0 + h - 1 do
        local rim = x == x0 or y == y0 or x == x0 + w - 1 or y == y0 + h - 1
        if rim and not (door and y == y0 and x >= x0 + 5 and x < x0 + 8) then box(BOX, x, y, 0, x + 1, y + 1, top) end
        box(BOX, x, y, top, x + 1, y + 1, top + 16)
    end end
end
house(18, 12, 14, 10, 300, true)      -- aberta: entra
house(44, 18, 10, 8, 260, false)      -- fechada: só telhado
box(BOX, 18, 30, 120, 34, 34, 136)    -- ponte alta sem rampa: passa por baixo, sem construir
local function inside(l, x, y, z) for _, b in ipairs(l) do if x >= b[1] and y >= b[2] and z >= b[3] and x < b[4] and y < b[5] and z < b[6] then return b end end end
util = {}
function util.IsInWorld(p) return p.z < 3500 and p.x >= 0 and p.y >= 0 and p.x < 60 * 48 and p.y < 40 * 48 and not inside(BOX, p.x, p.y, p.z) end
function util.PointContents(p) return inside(BOX, p.x, p.y, p.z) and 1 or (inside(WATER, p.x, p.y, p.z) and 32 or 0) end
local function ray(t)
    local a, b = t.start, t.endpos
    local l = t.mask == MASK_WATER and WATER or BOX
    local r = {StartPos = a, HitNormal = {z = 1}, MatType = 85, HitPos = b, Hit = false}
    if inside(l, a.x, a.y, a.z) then r.StartSolid, r.Hit, r.HitPos = true, true, a return r end
    local best
    for _, q in ipairs(l) do
        if a.x >= q[1] and a.y >= q[2] and a.x < q[4] and a.y < q[5] then
            if b.z < a.z then if q[6] <= a.z and q[6] >= b.z and (not best or q[6] > best) then best = q[6] end
            elseif q[3] >= a.z and q[3] <= b.z and (not best or q[3] < best) then best = q[3] end
        end
    end
    if b.z > a.z and not best and b.z > 3500 then r.Hit, r.HitSky, r.HitPos = true, true, Vector(a.x, a.y, 3500) end
    if best then r.Hit, r.HitPos = true, Vector(a.x, a.y, best) end
    return r
end
util.TraceLine = ray
util.TraceHull = function(t)
    for _, o in ipairs({{-1, -1}, {1, -1}, {-1, 1}, {1, 1}, {0, 0}}) do
        local dx, dy = o[1] * t.maxs.x, o[2] * t.maxs.x
        for z = t.start.z, t.endpos.z, 12 do if inside(BOX, t.start.x + dx, t.start.y + dy, z) then return {Hit = true} end end
    end
    return {}
end
SK = {CELL = 48, MAX_FIELD = 320, Config = {maxField = 320, fieldMode = "whole"}}
''')
run(open(os.path.join(sim.GM, "sv_field.lua"), encoding="utf-8").read(), "sv_field.lua")
out = L.eval('''function()
    local R
    SK.SampleField({ox = 0, oy = 0, oz = 0, W = 60, H = 40}, function(hz, ter, tall, info) R = {hz, ter, tall, info} end)
    local n = 0
    while not R and n < 1e6 do TICK() n = n + 1 end
    local s = {}
    for y = 0, 39 do for x = 0, 59 do
        local i = y * 60 + x + 1
        local t = R[2][i]
        s[#s + 1] = t == 1 and "#" or t == 3 and "~" or t == 2 and "n" or t == 4 and "/" or (R[4].head[i] and "i" or ".")
    end s[#s + 1] = "\\n" end
    return table.concat(s), R[1][8 * 60 + 44 + 1]
end''')()
print(out[0]); print("altura da casa sobre o porão:", out[1])
