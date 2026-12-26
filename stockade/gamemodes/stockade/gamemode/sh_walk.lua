-- Stockade: the body of a commander on foot. The same rules run on both sides, so walls, houses, trees
-- and mountains of the field stop you in first person exactly where they stand, without stutter.
SK = SK or {}

SK.WALK = {
    mins = Vector(-9, -9, 0), maxs = Vector(9, 9, 46), duck = Vector(9, 9, 30),
    eye = 42, eyeDuck = 26, walk = 125, slow = 70, run = 215, jump = 165, step = 18,
}

local R = 10
local floor = math.floor
local NODE_R = {tree = 9, stone = 19, iron = 19, gold = 19, berries = 0}

local function walking(ply)
    if ply:GetMoveType() ~= MOVETYPE_WALK then return false end
    return ply:GetNWString("SKMode", "") == "walk"
end

-- what stands on a cell, as each side knows it
local function cellInfo(i)
    if SERVER then
        local M = SK.M
        if not M then return nil end
        local id = M.G.occ[i]
        if not id or id == 0 then return nil end
        return M.blds[id], M.nodes[id], M.G
    end
    local C = SK.C
    if not C or not C.G then return nil end
    local b = C.occ and C.occ[i] and C.blds and C.blds[C.occ[i]]
    local n = not b and C.nodeAt and C.nodeAt[i] and C.nodes[C.nodeAt[i]]
    return b or nil, n or nil
end

local function myFaction(ply)
    if SERVER then return SK.FactionOf(ply) end
    return SK.C and SK.C.myF
end

local function friendly(ply, f)
    local mine = myFaction(ply)
    if not mine then return true end
    if SERVER then return mine == f or not SK.M:Enemy(mine, f) end
    return SK.Allied(f)
end

local function solidBuilding(ply, b)
    local d = b.def
    if not b.done or (d.farm and not d.fish) or d.line or d.port then return false end
    if d.gate then return not (b.open or friendly(ply, b.f)) end
    return true
end

function SK.WalkBlocked(ply, G, x, y)
    for k = 0, 3 do
        local px, py = x + (k % 2 == 0 and -R or R), y + (k < 2 and -R or R)
        local i = G:Idx(floor((px - G.ox) / SK.CELL), floor((py - G.oy) / SK.CELL))
        if i then
            if G.mt and (G.mt[i] or 0) > 0 then return true end
            local b = cellInfo(i)
            if b and solidBuilding(ply, b) then return true end
        end
    end
    -- trunks and boulders are round
    local cx, cy = floor((x - G.ox) / SK.CELL), floor((y - G.oy) / SK.CELL)
    for dy = -1, 1 do
        for dx = -1, 1 do
            local i = G:Idx(cx + dx, cy + dy)
            local _, n
            if i then _, n = cellInfo(i) end
            local r = n and NODE_R[n.t] or 0
            if r > 0 then
                local ox, oy = G.ox + (n.x + 0.5) * SK.CELL - x, G.oy + (n.y + 0.5) * SK.CELL - y
                if ox * ox + oy * oy < (r + R) ^ 2 then return true end
            end
        end
    end
    return false
end

hook.Add("SetupMove", "Stockade_Walk", function(ply, mv)
    if walking(ply) then ply.SKFrom = mv:GetOrigin() end
end)

hook.Add("FinishMove", "Stockade_Walk", function(ply, mv)
    local from = ply.SKFrom
    if not from or not walking(ply) then return end
    ply.SKFrom = nil
    local G = SERVER and SK.M and SK.M.G or (CLIENT and SK.C and SK.C.G)
    if not G then return end
    local to = mv:GetOrigin()
    local dx, dy = to.x - from.x, to.y - from.y
    -- a teleport is not a step; and whoever is already inside something may walk out
    if dx * dx + dy * dy < 0.0001 or dx * dx + dy * dy > 80 * 80 then return end
    if not SK.WalkBlocked(ply, G, to.x, to.y) or SK.WalkBlocked(ply, G, from.x, from.y) then return end
    local vel = mv:GetVelocity()
    if not SK.WalkBlocked(ply, G, to.x, from.y) then
        to.y, vel.y = from.y, 0
    elseif not SK.WalkBlocked(ply, G, from.x, to.y) then
        to.x, vel.x = from.x, 0
    else
        to.x, to.y, vel.x, vel.y = from.x, from.y, 0, 0
    end
    mv:SetOrigin(to)
    mv:SetVelocity(vel)
end)

-- the client has to agree with the server about the size of its own body
if CLIENT then
    hook.Add("StockadeMode", "Stockade_WalkBody", function(mode)
        local ply = LocalPlayer()
        if not IsValid(ply) then return end
        local L = SK.C and SK.C.lobby
        if mode == "walk" and L and L.phase == "match" then
            ply:SetHull(SK.WALK.mins, SK.WALK.maxs)
            ply:SetHullDuck(SK.WALK.mins, SK.WALK.duck)
        else
            ply:ResetHull()
        end
    end)
end
