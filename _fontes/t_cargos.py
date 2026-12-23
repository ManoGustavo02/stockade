# Confere quem pode o quê (sem addon, com CAMI, SAM, ULX e Praetor) e a mesa de 2 a 16 reinos.
import os
from lupa.luajit21 import LuaRuntime
import sim
L = LuaRuntime(unpack_returned_tuples=True)
load = L.eval("function(c, n) assert(loadstring(c, '@' .. n))() end")
L.execute(r'''
SERVER, CLIENT = true, false
local function nop() end
hook = {Add = nop, Run = nop} net = setmetatable({}, {__index = function() return nop end}) net.Receive = nop
timer = {Simple = nop} game = {GetMap = function() return "m" end, SinglePlayer = function() return false end}
util = {TableToJSON = function() return "" end, Compress = function() return "" end}
function math.Clamp(v, a, b) return math.max(a, math.min(b, v)) end
function table.Copy(t) local o = {} for k, v in pairs(t) do o[k] = type(v) == "table" and table.Copy(v) or v end return o end
function IsValid(v) return v ~= nil end function SysTime() return 0 end
PL = {}
player = {GetHumans = function() return PL end}
local function P(n, a, s) return {n = n, SteamID64 = function() return n end, Nick = function() return n end, IsAdmin = function() return a or s end, IsSuperAdmin = function() return s or false end, IsListenServerHost = function() return false end} end
SU, AD, US = P("super", true, true), P("admin", true, false), P("user", false, false)
PL = {SU, AD, US}
SK = {}
''')
for f in ("core/sh_defs.lua", "sh_perm.lua"): load(open(os.path.join(sim.GM, f), encoding="utf-8").read(), f)
L.execute("SK.Nick = function(p) return p:Nick() end SK.CleanName = function(s) return s end")
L.execute('SK.Config = {ranks = {host = "admin", edit = "admin", settings = "superadmin"}, openHost = false, realms = 8, maxRealms = 16, matchDefaults = SK.DefaultSettings()} function SK.SaveConfig() SAVED = SK.Config.realms end function SK.ListScenarios() return {} end SK.AIParams = {easy = 1, normal = 1, hard = 1, brutal = 1}')
src = open(os.path.join(sim.GM, "sv_lobby.lua"), encoding="utf-8").read().replace("local A = {}", "A = {}").replace("local A={}", "A={}")
load(src, "sv_lobby.lua")
print(L.eval(r'''function()
    local o = {}
    local function say(s) o[#o + 1] = s end
    local function who(t) say(t .. " [" .. SK.PermSystem() .. "]") for _, p in ipairs(PL) do local s = "   " .. p.n for _, k in ipairs(SK.PermOrder) do s = s .. "  " .. k .. "=" .. tostring(SK.Can(p, k)) end say(s .. "  comanda=" .. tostring(SK.CanHost(p))) end end
    who("sem addon")
    sam = {permissions = {}} for _, p in ipairs(PL) do p.HasPermission = function(_, n) return p.n == "user" and n:find("Host") ~= nil end end
    who("SAM que libera o user para comandar") sam = nil
    Praetor = {Has = function() end} CAMI = {GetUsergroups = function() return {} end, GetPrivilege = function() end, PlayerHasAccess = function(p, n, cb) cb(p.n ~= "admin") end}
    who("Praetor que tira tudo do admin") Praetor, CAMI = nil, nil
    local Lb = SK.Lobby
    say("mesa inicial " .. #Lb.slots)
    A.realms(US, {n = 12}) say("user pede 12 -> " .. #Lb.slots)
    A.realms(AD, {n = 12}) say("admin pede 12 -> " .. #Lb.slots .. ", guardado " .. tostring(SAVED))
    A.join(US, {slot = 12}) say("user sentou no 12: " .. Lb.slots[12].kind)
    A.fillai(AD) A.realms(AD, {n = 2})
    local h = 0 for _, s in ipairs(Lb.slots) do if s.kind == "human" then h = h + 1 end end
    say("admin volta para 2 -> " .. #Lb.slots .. ", jogador continua na mesa: " .. tostring(h == 1))
    A.realms(AD, {n = 99}) local c, rep = {}, false for _, s in ipairs(Lb.slots) do if c[s.col] then rep = true end c[s.col] = true end
    say("admin pede 99 -> " .. #Lb.slots .. ", cor repetida: " .. tostring(rep))
    return table.concat(o, "\n")
end''')())
