-- Stockade: orders from players. Everything is checked against the match before it happens.
SK = SK or {}
local L = SK.Lobby
local PS = SK.POS_SCALE

SK.OP = {smart = 1, move = 2, amove = 3, stop = 4, place = 5, wall = 6, train = 7, research = 8, cancel = 9,
    rally = 10, gate = 11, delete = 12, unload = 13, form = 14, house = 15, deal = 16, tribute = 17, king = 18}

local function readPos()
    return net.ReadUInt(16) / PS, net.ReadUInt(16) / PS
end

local budget = {}

net.Receive("sk_order", function(_, ply)
    if not IsValid(ply) or L.phase ~= "match" or not SK.M or L.paused then return end
    local M = SK.M
    local f = SK.FactionOf(ply)
    local F = f and M.factions[f]
    if not F or not F.alive or F.kind ~= "human" then return end
    if SK.Held(ply) then return end
    -- at most 30 orders a second
    local now = SysTime()
    local b = budget[ply]
    if not b or now - b.t > 1 then b = {t = now, n = 0} budget[ply] = b end
    b.n = b.n + 1
    if b.n > 30 then return end

    local op = net.ReadUInt(5)
    if op == SK.OP.smart then
        local ids = SK.ReadIds()
        local x, y = readPos()
        local tid = net.ReadUInt(SK.ID_BITS)
        local q = net.ReadBool()
        local ship = M.units[tid]
        if ship and ship.f == f and ship.def.cargo then
            local n, want = M:SendAboard(f, ids, ship, q)
            if want == 0 then M:Smart(f, ids, x, y, nil, q)         -- only ships were picked: they sail there
            elseif not n then SK.Notice(ply, "n_board_" .. want, M:CargoRoom(ship))
            elseif n < want then SK.Notice(ply, "n_board_some", n, want) end
        else M:Smart(f, ids, x, y, tid > 0 and tid or nil, q) end
    elseif op == SK.OP.move or op == SK.OP.amove then
        local ids = SK.ReadIds()
        local x, y = readPos()
        local q = net.ReadBool()
        M:Order(f, ids, {t = op == SK.OP.amove and "amove" or "move", x = x, y = y}, q)
    elseif op == SK.OP.stop then
        M:Order(f, SK.ReadIds(), {t = "stop"})
    elseif op == SK.OP.place then
        local t = SK.BuildingList[net.ReadUInt(5)]
        local x, y = net.ReadUInt(9), net.ReadUInt(9)
        local rot = net.ReadUInt(2)
        local ids = SK.ReadIds()
        local q = net.ReadBool()
        if t and not SK.Buildings[t].wall and not SK.Buildings[t].line then
            local bld, why = M:PlaceBuilding(f, t, x, y, rot, ids, q)
            if not bld then SK.Notice(ply, "n_cant_" .. (why or "place"), M.set.towers or 12) end
        end
    elseif op == SK.OP.wall then
        local t = SK.BuildingList[net.ReadUInt(5)]
        local x0, y0, x1, y1 = net.ReadUInt(9), net.ReadUInt(9), net.ReadUInt(9), net.ReadUInt(9)
        local ids = SK.ReadIds()
        if t and SK.Buildings[t].line then
            local n, _, short, want = M:PlaceWall(f, t, x0, y0, x1, y1, ids)
            if short then SK.Notice(ply, "n_cant_wallcost", n, want)
            elseif n == 0 then SK.Notice(ply, t == "bridge" and "n_cant_bridge" or "n_cant_road") end
        elseif t and SK.Buildings[t].wall then
            local want = #SK.WallLine(x0, y0, x1, y1)
            local n, _, short = M:PlaceWall(f, t, x0, y0, x1, y1, ids)
            if short then SK.Notice(ply, "n_cant_wallcost", n, want)
            elseif n == 0 then SK.Notice(ply, "n_cant_place") end
        end
    elseif op == SK.OP.train then
        local bid = net.ReadUInt(SK.ID_BITS)
        local ut = SK.UnitList[net.ReadUInt(5)]
        local n = net.ReadUInt(4)
        if ut then
            local bb = M.blds[bid]
            local before = bb and #bb.q or 0
            M:Train(f, bid, ut, math.Clamp(n, 1, 5))
            if bb and #bb.q == before then SK.Notice(ply, #bb.q >= 8 and "n_queue_full" or "n_cant_cost") end
        end
    elseif op == SK.OP.research then
        local bid = net.ReadUInt(SK.ID_BITS)
        local tech = SK.TechList[net.ReadUInt(5)]
        if tech and not M:Research(f, bid, tech) then SK.Notice(ply, "n_cant_cost") end
    elseif op == SK.OP.cancel then
        local bid = net.ReadUInt(SK.ID_BITS)
        local idx = net.ReadUInt(4)
        M:Cancel(f, bid, idx > 0 and idx or nil)
    elseif op == SK.OP.rally then
        local ids = SK.ReadIds()
        local x, y = readPos()
        local tid = net.ReadUInt(SK.ID_BITS)
        M:SetRally(f, ids, x, y, tid > 0 and tid or nil)
    elseif op == SK.OP.gate then
        local bid = net.ReadUInt(SK.ID_BITS)
        local m = net.ReadUInt(2)
        M:SetGate(f, bid, m == 1 and "open" or (m == 2 and "locked" or "auto"))
    elseif op == SK.OP.delete then
        M:Demolish(f, SK.ReadIds())
    elseif op == SK.OP.house then
        if M:UpgradeHouse(f, SK.ReadIds()) == 0 then SK.Notice(ply, "n_cant_cost") end
    elseif op == SK.OP.deal then
        local res, buy, lots = SK.RES[net.ReadUInt(3)], net.ReadBool(), net.ReadUInt(4)
        if res then
            local gold, why = M:Deal(f, res, buy, math.Clamp(lots, 1, 10))
            if not gold then SK.Notice(ply, why == "market" and "n_cant_market" or (buy and "n_cant_gold" or "n_cant_lot"), SK.TRADE_LOT) end
        end
    elseif op == SK.OP.tribute then
        local to, res, n = net.ReadUInt(5), SK.RES[net.ReadUInt(3)], net.ReadUInt(20)
        if res and not M:Tribute(f, to, res, n) then SK.Notice(ply, "n_cant_cost") end
    elseif op == SK.OP.form then
        M:SetForm(f, SK.FORMS[net.ReadUInt(2) + 1])
    elseif op == SK.OP.king then
        M:KingOrder(f, SK.KING_CMDS[net.ReadUInt(2)])
    elseif op == SK.OP.unload then
        -- land everyone right here, on the nearest shore
        for _, id in ipairs(SK.ReadIds()) do
            local u = M.units[id]
            if u and u.f == f and u.def.cargo and (u.cargoPop or 0) > 0 then
                M:Give(u, {t = "unload", x = u.x, y = u.y, here = true})
            end
        end
    end
end)

-- the client tells us where its camera looks, so map props there get sent to it
SK.CamPos = SK.CamPos or {}
net.Receive("sk_cam", function(_, ply)
    if not IsValid(ply) then return end
    local v = net.ReadVector()
    local yaw, dist = net.ReadFloat(), net.ReadFloat()
    if v.x ~= v.x or v.y ~= v.y or v.z ~= v.z or yaw ~= yaw or dist ~= dist then return end
    SK.CamPos[ply] = v
    local M = SK.M
    if not M or L.phase ~= "match" or ply.SKMode == "walk" then return end
    -- the hidden body follows the camera: voices, admin teleports and what the map sends all match the view
    if ply.SKHome and ply:GetObserverMode() == OBS_MODE_NONE and not SK.Held(ply) and ply:GetPos():DistToSqr(ply.SKHome) < 170 * 170 then
        local G = M.G
        local fx = math.Clamp((v.x - G.ox) / SK.CELL, 0, G.W - 1)
        local fy = math.Clamp((v.y - G.oy) / SK.CELL, 0, G.H - 1)
        ply.SKHome = Vector(G.ox + fx * SK.CELL, G.oy + fy * SK.CELL, G:Height(fx, fy) + 140)
        ply:SetPos(ply.SKHome)
    end
    -- whoever is watching over this commander's shoulder sees what they see
    for _, p in ipairs(player.GetHumans()) do
        if p.SKWatch == ply then
            net.Start("sk_watch", true)
            net.WriteEntity(ply)
            net.WriteVector(v)
            net.WriteFloat(yaw)
            net.WriteFloat(dist)
            net.Send(p)
        end
    end
end)

-- spectators (and the fallen) may follow a commander
net.Receive("sk_watch", function(_, ply)
    local t = net.ReadEntity()
    local M = SK.M
    local f = M and SK.FactionOf(ply)
    if f and M.factions[f].alive then ply.SKWatch = nil return end
    ply.SKWatch = IsValid(t) and t:IsPlayer() and t ~= ply and t or nil
end)

hook.Add("SetupPlayerVisibility", "Stockade_Cam", function(ply)
    local v = SK.CamPos[ply]
    if v and ply.SKMode ~= "walk" then AddOriginToPVS(v) end
    local w = ply.SKWatch
    if IsValid(w) and w.SKMode == "walk" then AddOriginToPVS(w:EyePos()) end
end)

hook.Add("PlayerDisconnected", "Stockade_Orders", function(ply)
    budget[ply] = nil
    SK.CamPos[ply] = nil
end)
