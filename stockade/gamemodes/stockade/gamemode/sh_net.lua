-- Stockade: network message names and small helpers shared by both sides.
SK = SK or {}

SK.NET = {
    "sk_lobby",     -- s>c lobby state (json)
    "sk_lobbyact",  -- c>s lobby action
    "sk_init",      -- s>c field + factions at match start
    "sk_snap",      -- s>c units + changed buildings
    "sk_ev",        -- s>c events
    "sk_nodes",     -- s>c node amounts
    "sk_end",       -- s>c results
    "sk_order",     -- c>s orders
    "sk_cam",       -- c>s where the camera looks
    "sk_edit",      -- both: scenario editor
    "sk_cfg",       -- both: server settings
    "sk_notice",    -- s>c short message
    "sk_mode",      -- both: command / walk view
    "sk_chunk",     -- s>c big payload in pieces
    "sk_watch",     -- both: spectators following a commander's view
    "sk_realms",    -- s>c the state of every realm, for spectators
    "sk_admin",     -- c>s goto / bring / kick when no admin addon is running
    "sk_blds",      -- s>c buildings that changed (reliable)
    "sk_state",     -- s>c villages, missions and points (reliable, when they change)
    "sk_want",      -- c>s "somebody works here and I see nothing": asks for the trees and rocks around a spot
    "sk_sprout",    -- s>c saplings and new seams, told when they come into sight
    "sk_land",      -- s>c roads and planks laid or gone (reliable, to everyone)
    "sk_chest",     -- s>c chests: new, being opened, opened (reliable: the lid must never stay shut by mistake)
}
if SERVER then
    for _, n in ipairs(SK.NET) do util.AddNetworkString(n) end
end

-- Nicknames written with fancy symbols (𝓝𝔂𝓻𝓿𝓮𝓷, Ｎｙｒ, ⓃⓎⓇ) have no letters in any font of the game and come out
-- as a row of empty boxes. This reads them back as plain letters and drops what nobody can draw.
local ODD = {}
for a, list in pairs({
    A = {0x1D00}, B = {0x0299, 0x212C}, C = {0x1D04, 0x2102, 0x212D}, D = {0x1D05, 0x2145}, E = {0x1D07, 0x2130}, F = {0xA730, 0x2131},
    G = {0x0262}, H = {0x029C, 0x210B, 0x210C, 0x210D}, I = {0x026A, 0x2110, 0x2111}, J = {0x1D0A}, K = {0x1D0B, 0x212A}, L = {0x029F, 0x2112},
    M = {0x1D0D, 0x2133}, N = {0x0274, 0x2115}, O = {0x1D0F}, P = {0x1D18, 0x2119}, Q = {0x211A}, R = {0x0280, 0x211B, 0x211C, 0x211D},
    S = {0xA731}, T = {0x1D1B}, U = {0x1D1C}, V = {0x1D20}, W = {0x1D21}, Y = {0x028F}, Z = {0x1D22, 0x2124, 0x2128},
    e = {0x212F, 0x2147}, g = {0x210A}, h = {0x210E}, i = {0x2148}, j = {0x2149}, l = {0x2113}, o = {0x2134}, d = {0x2146},
}) do for _, c in ipairs(list) do ODD[c] = a end end

local function plain(c)
    if c < 0x250 and c >= 32 then return nil end
    if ODD[c] then return ODD[c] end
    if c >= 0x1D400 and c <= 0x1D6A3 then
        local k = (c - 0x1D400) % 52
        return string.char(k < 26 and 65 + k or 97 + k - 26)
    end
    if c >= 0x1D7CE and c <= 0x1D7FF then return string.char(48 + (c - 0x1D7CE) % 10) end
    if c >= 0xFF01 and c <= 0xFF5E then return string.char(c - 0xFEE0) end
    if c >= 0x24B6 and c <= 0x24CF then return string.char(65 + c - 0x24B6) end
    if c >= 0x24D0 and c <= 0x24E9 then return string.char(97 + c - 0x24D0) end
    for _, b in ipairs({0x1F130, 0x1F150, 0x1F170}) do
        if c >= b and c <= b + 25 then return string.char(65 + c - b) end
    end
    if c < 32 or (c >= 0x300 and c <= 0x36F) or (c >= 0x200B and c <= 0x200F) or c == 0x2060 or c == 0xFEFF
        or (c >= 0xFE00 and c <= 0xFE0F) or c > 0xFFFF then return "" end
    return nil
end

local named = {}
function SK.CleanName(s)
    s = tostring(s or "")
    if not string.find(s, "[\128-\255]") then return s end
    if named[s] then return named[s] end
    local out, ok = {}, true
    if utf8 and utf8.codes then
        ok = pcall(function()
            for _, c in utf8.codes(utf8.force and utf8.force(s) or s) do out[#out + 1] = plain(c) or utf8.char(c) end
        end)
    else ok = false end
    local r = ok and string.Trim(table.concat(out)) or s
    if not string.find(r, "[%w\128-\255]") then r = "Commander" end
    named[s] = r
    return r
end
function SK.Nick(ply) return IsValid(ply) and SK.CleanName(ply:Nick()) or "?" end

-- unit / building / node type ids <-> small numbers
SK.UNIT_IDX, SK.BLD_IDX, SK.NODE_IDX, SK.TECH_IDX = {}, {}, {}, {}
SK.NodeList = {"tree", "stone", "iron", "berries", "gold"}
for i, id in ipairs(SK.UnitList) do SK.UNIT_IDX[id] = i end
for i, id in ipairs(SK.BuildingList) do SK.BLD_IDX[id] = i end
for i, id in ipairs(SK.NodeList) do SK.NODE_IDX[id] = i end
for i, id in ipairs(SK.TechList) do SK.TECH_IDX[id] = i end

SK.ID_BITS = 24
SK.POS_SCALE = 64  -- 1/64 of a cell

function SK.WriteIds(ids)
    local n = math.min(#ids, 1023)
    net.WriteUInt(n, 10)
    for k = 1, n do net.WriteUInt(ids[k], SK.ID_BITS) end
end

function SK.ReadIds()
    local out = {}
    for k = 1, net.ReadUInt(10) do out[k] = net.ReadUInt(SK.ID_BITS) end
    return out
end

-- send a table that may be bigger than one net message, in compressed pieces
SK.ChunkIn = SK.ChunkIn or {}
if SERVER then
    function SK.SendBig(kind, tbl, who)
        local data = util.Compress(util.TableToJSON(tbl))
        if not data then return end
        local size = 48000
        local parts = math.max(1, math.ceil(#data / size))
        local tag = math.random(1, 2 ^ 30)
        for p = 1, parts do
            local piece = string.sub(data, (p - 1) * size + 1, p * size)
            net.Start("sk_chunk")
            net.WriteString(kind)
            net.WriteUInt(tag, 31)
            net.WriteUInt(p, 12)
            net.WriteUInt(parts, 12)
            net.WriteUInt(#piece, 16)
            net.WriteData(piece, #piece)
            if who then net.Send(who) else net.Broadcast() end
        end
    end
else
    SK.BigHandlers = SK.BigHandlers or {}
    net.Receive("sk_chunk", function()
        local kind = net.ReadString()
        local tag = net.ReadUInt(31)
        local p = net.ReadUInt(12)
        local parts = net.ReadUInt(12)
        local len = net.ReadUInt(16)
        local piece = net.ReadData(len)
        local slot = SK.ChunkIn[tag]
        if not slot then slot = {n = 0, parts = parts, kind = kind} SK.ChunkIn[tag] = slot end
        if not slot[p] then slot[p] = piece slot.n = slot.n + 1 end
        if slot.n >= slot.parts then
            SK.ChunkIn[tag] = nil
            local buf = {}
            for k = 1, slot.parts do buf[k] = slot[k] end
            local json = util.Decompress(table.concat(buf))
            local t = json and util.JSONToTable(json)
            local h = SK.BigHandlers[slot.kind]
            if t and h then h(t) end
        end
    end)
end

-- the same, from a client to the server (scenario saves). The server keeps one transfer per player.
if CLIENT then
    function SK.SendBigToServer(kind, tbl)
        local data = util.Compress(util.TableToJSON(tbl))
        if not data then return end
        local size = 48000
        local parts = math.max(1, math.ceil(#data / size))
        local tag = math.random(1, 2 ^ 30)
        for p = 1, parts do
            local piece = string.sub(data, (p - 1) * size + 1, p * size)
            net.Start("sk_chunk")
            net.WriteString(kind)
            net.WriteUInt(tag, 31)
            net.WriteUInt(p, 12)
            net.WriteUInt(parts, 12)
            net.WriteUInt(#piece, 16)
            net.WriteData(piece, #piece)
            net.SendToServer()
        end
    end
else
    SK.BigHandlers = SK.BigHandlers or {}
    local inbox = {}
    net.Receive("sk_chunk", function(_, ply)
        local kind = net.ReadString()
        local h = SK.BigHandlers[kind]
        if not h then return end
        local tag = net.ReadUInt(31)
        local p = net.ReadUInt(12)
        local parts = net.ReadUInt(12)
        local len = net.ReadUInt(16)
        if parts > 12 or p < 1 or p > parts then return end
        local piece = net.ReadData(len)
        local box = inbox[ply]
        if not box or box.tag ~= tag then box = {tag = tag, parts = parts, n = 0, kind = kind} inbox[ply] = box end
        if not box[p] then box[p] = piece box.n = box.n + 1 end
        if box.n >= box.parts then
            inbox[ply] = nil
            local buf = {}
            for k = 1, box.parts do buf[k] = box[k] end
            local json = util.Decompress(table.concat(buf), 4000000)
            local t = json and util.JSONToTable(json)
            if t then h(ply, t) end
        end
    end)
    hook.Add("PlayerDisconnected", "Stockade_Chunks", function(ply) inbox[ply] = nil end)
end
