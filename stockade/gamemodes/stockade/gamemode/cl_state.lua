-- Stockade: what this client knows. Lobby, the field, units, buildings, resources, events.
SK = SK or {}
SK.C = SK.C or {}
local C = SK.C
local PS = SK.POS_SCALE
local floor, min, max, abs = math.floor, math.min, math.max, math.abs

C.lobby = C.lobby or nil
C.mode = C.mode or "command"
C.sel = C.sel or {}
C.groups = C.groups or {}
C.alerts = C.alerts or {}
C.notices = C.notices or {}

local function readPos()
    return net.ReadUInt(16) / PS, net.ReadUInt(16) / PS
end

---------------------------------------------------------------- lobby

net.Receive("sk_lobby", function()
    local len = net.ReadUInt(16)
    local data = net.ReadData(len)
    local json = data and util.Decompress(data)
    local t = json and util.JSONToTable(json)
    if not t then return end
    local old = C.lobby
    if SK.Dress then SK.Dress(t.slots, 200) end
    C.lobby = t
    if t.phase == "lobby" and C.G and (not old or old.phase ~= "lobby") then
        SK.ClearMatch()
    end
    hook.Run("StockadeLobby", t, old)
end)

function SK.LobbyAct(act, data)
    local json = data and util.TableToJSON(data) or ""
    net.Start("sk_lobbyact")
    net.WriteString(act)
    net.WriteUInt(#json, 16)
    if #json > 0 then net.WriteData(json, #json) end
    net.SendToServer()
end

function SK.You()
    return C.lobby and C.lobby.you or {}
end

---------------------------------------------------------------- the field

function SK.ClearMatch()
    C.G, C.units, C.blds, C.nodes, C.factions, C.chests = nil, nil, nil, nil, nil, nil
    C.sel, C.groups, C.alerts = {}, {}, {}
    C.res, C.myF = nil, nil
    C.placing = nil
    C.form = "line"
    if SK.World and SK.World.Reset then SK.World.Reset() end
    if SK.FX and SK.FX.Reset then SK.FX.Reset() end
end

SK.BigHandlers = SK.BigHandlers or {}
SK.BigHandlers.init = function(d)
    SK.ClearMatch()
    local W, H = d.W, d.H
    local hz, ter, gw = {}, {}, nil
    local k = 1
    for v in string.gmatch(d.hz or "", "-?%d+") do hz[k] = d.oz + tonumber(v) k = k + 1 end
    for i = 1, W * H do
        hz[i] = hz[i] or d.oz
        ter[i] = tonumber(string.sub(d.ter or "", i, i)) or 0
        if ter[i] >= 6 then
            gw = gw or {}
            gw[i] = ter[i] - 5
            ter[i] = ter[i] == 6 and 3 or 2
        end
    end
    local G = SK.NewGrid(W, H, d.ox, d.oy, d.oz, hz, ter)
    G.tall, G.gw = {}, gw
    local dl = d.decks or {}
    for j = 1, #dl, 2 do SK.DeckOn(G, dl[j], d.oz + dl[j + 1]) end
    for _, i in ipairs(d.roads or {}) do G:SetRoad(i, 0) end
    for _, i in ipairs(d.tall or {}) do G.tall[i] = true end
    if d.head and #d.head > 0 then
        G.head = {}
        for j = 1, #d.head, 2 do G.head[d.head[j]] = d.head[j + 1] end
    end
    G.mt = SK.UnpackMountains(d.mt, G.N)
    C.G = G
    C.set = d.set or SK.DefaultSettings()
    C.t = d.t or 0
    C.tAt = CurTime()
    C.factions = d.factions or {}
    if SK.Dress and SK.Dress(C.factions, 100) and SK.A then SK.A.ClearCaches() end
    C.myF = nil
    local sid = LocalPlayer():SteamID64()
    for i, F in ipairs(C.factions) do
        F.i = i
        if F.sid == sid then C.myF = i end
    end
    -- number 0: the wild and the free villages
    C.factions[0] = {i = 0, name = SK.T("f_free"), realm = SK.T("f_free"), king = "", col = 7, team = 0, kind = "wild", sid = "", alive = true}
    C.villages, C.missions, C.points = {}, {}, {}
    C.units, C.blds, C.nodes, C.chests = {}, {}, {}, {}
    C.occ = {}
    local cl = d.chests or {}
    for j = 1, #cl, 4 do
        C.chests[cl[j]] = {id = cl[j], x = cl[j + 1], y = cl[j + 2], var = cl[j + 3] or 0, out = true}
    end
    local nl = d.nodes or {}
    for j = 1, #nl, 5 do
        local t = SK.NodeList[nl[j + 1]] or "tree"
        local n = {id = nl[j], t = t, x = nl[j + 2], y = nl[j + 3], var = nl[j + 4] or 0, amt = SK.Nodes[t].amt}
        C.nodes[n.id] = n
    end
    C.explored = {}
    C.shots = {}         -- when each archer, engine or tower last let fly, in match time
    -- ground our side already knew (we came back to a match under way)
    if d.seen then
        local i, on = 0, false
        for n in string.gmatch(d.seen, "%d+") do
            n = tonumber(n)
            if on then for k = i + 1, i + n do C.explored[k] = true end end
            i, on = i + n, not on
        end
    end
    C.sprouts = {}
    C.visible = {}
    C.visStamp = 0
    C.visList = {}
    C.gains = {}
    C.res = SK.NoRes()
    C.prices = nil
    C.pop, C.cap, C.techs, C.researching, C.alive = 0, 0, {}, {}, true
    -- the camera starts over our keep
    local F = C.myF and C.factions[C.myF]
    if SK.Cam then
        if F then SK.Cam.LookAtCell(F.sx + 3, F.sy + 3, true) else SK.Cam.LookAtCell(W / 2, H / 2, true) end
    end
    if SK.World and SK.World.OnInit then SK.World.OnInit() end
    hook.Run("StockadeInit")
end

function SK.MyF() return C.myF end
function SK.MyFaction() return C.myF and C.factions and C.factions[C.myF] end

-- allied with my side? (teams, or myself)
function SK.Allied(f)
    if not C.myF or not C.factions then return false end
    if f == C.myF then return true end
    local a, b = C.factions[C.myF], C.factions[f]
    return a and b and a.team ~= 0 and a.team == b.team
end

-- a finished mill of ours close to this spot (cells): the farm there yields more
function SK.MillNear(cx, cy, f)
    local R = SK.MILL_NEAR
    for _, m in pairs(C.blds or {}) do
        if m.t == "mill" and m.f == (f or C.myF) and m.done and (m.x + m.w / 2 - cx) ^ 2 + (m.y + m.h / 2 - cy) ^ 2 <= R * R then return m end
    end
end

-- how many work a farm (anim 6 = farming, as the server numbers it), and how many it takes
function SK.FarmHands(b)
    local n, m = 0, b.def.fish and 2.6 or 0.3      -- fishermen stand along the bank, not in the hut
    for _, u in pairs(C.units or {}) do
        if u.f == b.f and u.t == "peasant" and u.anim == 6 and u.x >= b.x - m and u.x <= b.x + b.w + m
            and u.y >= b.y - m and u.y <= b.y + b.h + m then n = n + 1 end
    end
    if b.def.hands then return n, b.def.hands end
    local room = 1
    for _, t in ipairs({"rotation", "openfield"}) do if C.techs and C.techs[t] then room = room + 1 end end
    return n, room
end

function SK.Now()
    if not C.t then return 0 end
    if C.paused then return C.t end
    return C.t + (CurTime() - (C.tAt or CurTime())) * ((C.set and C.set.speed) or 1)
end

---------------------------------------------------------------- snapshots

local function occupy(b, on)
    local G = C.G
    if not G then return end
    if b.def and b.def.line then
        -- planks and paving lie under whatever stands on them
        local i = G:Idx(b.x, b.y)
        if i then
            if on then G.lay[i] = b.id elseif G.lay[i] == b.id then G.lay[i] = nil end
        end
        return
    end
    local fw, fh = b.w, b.h
    for y = b.y, b.y + fh - 1 do
        for x = b.x, b.x + fw - 1 do
            local i = G:Idx(x, y)
            if i then
                if on then C.occ[i] = b.id elseif C.occ[i] == b.id then C.occ[i] = nil end
            end
        end
    end
end
SK.Occupy = occupy

function SK.RemoveBuilding(id)
    local b = C.blds and C.blds[id]
    if not b then return nil end
    occupy(b, false)
    C.blds[id] = nil
    C.sel[id] = nil
    if SK.World and SK.World.BuildingGone then SK.World.BuildingGone(b) end
    return b
end

-- the kings on the field, by realm, and the command one of their soldiers hears (nil: too far, or no king)
local kings, kingsAt = {}, 0
function SK.KingOf(f)
    local now = CurTime()
    if now - kingsAt > 0.25 or now < kingsAt then
        kings, kingsAt = {}, now
        for _, u in pairs(C.units or {}) do if u.t == "king" then kings[u.f] = u end end
    end
    return kings[f]
end
function SK.LedBy(u)
    local k = SK.KingOf(u.f)
    if not k or not SK.HearsKing(SK.Units[u.t]) then return nil end
    return (k.x - u.x) ^ 2 + (k.y - u.y) ^ 2 <= SK.KING_R * SK.KING_R and (k.cmd or "guard") or nil
end

net.Receive("sk_snap", function()
    if not C.G then return end
    local now = CurTime()
    C.t = net.ReadFloat()
    C.tAt = now
    C.paused = net.ReadBit() == 1
    if net.ReadBit() == 1 then
        for _, r in ipairs(SK.RES) do C.res[r] = net.ReadUInt(20) end
        C.pop = net.ReadUInt(10)
        C.cap = net.ReadUInt(10)
        local tb, rb = net.ReadUInt(32), net.ReadUInt(32)
        for i, t in ipairs(SK.TechList) do
            C.techs[t] = bit.band(tb, 2 ^ (i - 1)) ~= 0
            C.researching[t] = bit.band(rb, 2 ^ (i - 1)) ~= 0
        end
        local wasAlive = C.alive
        C.alive = net.ReadBit() == 1
        if wasAlive and not C.alive then hook.Run("StockadeDefeated") end
    end
    -- units: the snapshot lists every unit we can see; anyone missing walked into the fog
    local seen = {}
    local n = net.ReadUInt(12)
    for k = 1, n do
        local id = net.ReadUInt(SK.ID_BITS)
        local t = SK.UnitList[net.ReadUInt(5)]
        local f = net.ReadUInt(5)
        local x, y = readPos()
        local yaw = net.ReadUInt(8) / 256 * 360
        local anim = net.ReadUInt(3)
        local hp = net.ReadUInt(7)
        local carry = net.ReadUInt(3)
        local load = 0
        if carry > 0 then load = net.ReadUInt(5) end
        if SK.Units[t].cargo then carry = load end      -- how many are on board
        local up = net.ReadBit() == 1
        local idle = net.ReadBit() == 1
        local cmd
        if t == "king" then cmd = net.ReadBit() == 1 and "war" or "guard" end
        seen[id] = true
        local u = C.units[id]
        if not u then
            u = {id = id, t = t, f = f, x = x, y = y, ox = x, oy = y, rx = x, ry = y, yaw = yaw, ryaw = yaw,
                phase = math.random() * 4, born = now}
            C.units[id] = u
        else
            -- start the next leg from where we are drawing it now
            u.ox, u.oy = u.rx or u.x, u.ry or u.y
            if (u.ox - x) ^ 2 + (u.oy - y) ^ 2 > 16 then u.ox, u.oy = x, y end
        end
        u.t, u.f, u.x, u.y, u.yaw, u.anim, u.hp, u.carry, u.idle, u.load, u.up = t, f, x, y, yaw, anim, hp, carry, idle, load, up
        if u.cmd and cmd ~= u.cmd then u.cmdT, u.cmdAt = now, C.t end
        u.cmd = cmd
        u.at = now
    end
    for id, u in pairs(C.units) do
        if not seen[id] then
            C.units[id] = nil
            C.sel[id] = nil
        end
    end
end)

-- buildings that changed
net.Receive("sk_blds", function()
    if not C.G then return end
    local now = CurTime()
    local nb = net.ReadUInt(9)
    for k = 1, nb do
        local id = net.ReadUInt(SK.ID_BITS)
        local t = SK.BuildingList[net.ReadUInt(5)]
        local f = net.ReadUInt(5)
        local x, y = net.ReadUInt(9), net.ReadUInt(9)
        local rot = net.ReadUInt(2)
        local hp, maxhp = net.ReadUInt(16), net.ReadUInt(16)
        local prog = net.ReadUInt(7) / 100
        local done = net.ReadBit() == 1
        local open = net.ReadBit() == 1
        local mode = net.ReadUInt(2)
        local housed = net.ReadBit() == 1
        local linked = net.ReadBit() == 1
        local lvl = net.ReadUInt(2)
        local village = net.ReadBit() == 1
        local deck = SK.Buildings[t].deck and net.ReadInt(16) or nil
        local own = net.ReadBit() == 1
        local q, qprog, rally
        if own then
            q = {}
            local qn = net.ReadUInt(4)
            for j = 1, qn do
                local kind = net.ReadUInt(2)
                local idx = net.ReadUInt(5)
                q[j] = kind == 1 and {k = "t", id = SK.TechList[idx]} or (kind == 2 and {k = "h", id = "house", lvl = idx}) or {k = "u", id = SK.UnitList[idx]}
            end
            if qn > 0 then qprog = net.ReadUInt(7) / 127 end
            if net.ReadBit() == 1 then
                local rx, ry = readPos()
                rally = {x = rx, y = ry}
            end
        end
        local def = SK.Buildings[t]
        local b = C.blds[id]
        if not b then
            b = {id = id, born = now}
            C.blds[id] = b
        elseif b.x ~= x or b.y ~= y then
            occupy(b, false)
        end
        local w, h = def.w, def.h
        if rot % 2 == 1 then w, h = h, w end
        local wasDone = b.done
        b.t, b.def, b.f, b.x, b.y, b.rot, b.w, b.h = t, def, f, x, y, rot, w, h
        b.hp, b.maxhp, b.prog, b.done, b.open, b.housed = hp, max(1, maxhp), prog, done, open, housed
        b.mode = mode == 1 and "open" or (mode == 2 and "locked" or "auto")
        b.linked = linked
        b.lvl, b.village, b.z = lvl, village, deck
        b.own = own
        if own then b.q, b.qprog, b.rally = q, qprog, rally else b.q, b.rally = nil, nil end
        occupy(b, true)
        if SK.World and SK.World.BuildingChanged then SK.World.BuildingChanged(b, wasDone) end
    end
end)

-- chests: a new one on the field, someone prying at one, or one opened (and by whom, with what inside)
net.Receive("sk_chest", function()
    if not C.G then return end
    C.chests = C.chests or {}
    for _ = 1, net.ReadUInt(8) do
        local kind = net.ReadUInt(2)
        local id = net.ReadUInt(SK.ID_BITS)
        if kind == 0 then
            local c = {id = id, x = net.ReadUInt(10), y = net.ReadUInt(10), var = net.ReadUInt(2), born = CurTime(), out = true}
            C.chests[id] = c
        elseif kind == 1 then
            local uid = net.ReadUInt(SK.ID_BITS)
            local c = C.chests[id]
            if c then c.prying, c.pryUnit = CurTime(), uid end
        else
            local f = net.ReadUInt(4) + 1
            local got = {wood = net.ReadUInt(10), stone = net.ReadUInt(10), iron = net.ReadUInt(10), food = net.ReadUInt(10), gold = net.ReadUInt(10)}
            local uid = net.ReadUInt(SK.ID_BITS)
            local c = C.chests[id]
            if c and f ~= C.myF and SK.Hidden(c) then
                -- somebody emptied it where we cannot see: nothing to show
                C.chests[id] = nil
            elseif c then
                c.opened, c.by, c.got, c.unit = CurTime(), f, got, uid
                if SK.FX and SK.FX.ChestOpen then SK.FX.ChestOpen(c) end
                if f == C.myF then
                    local parts = {}
                    for _, r in ipairs(SK.RES) do
                        if got[r] > 0 then
                            parts[#parts + 1] = "+" .. got[r] .. " " .. SK.T("r_" .. r)
                            SK.Gain(r, got[r])
                        end
                    end
                    SK.Toast(SK.T("a_chest", table.concat(parts, ", ")), "done", {x = c.x + 0.5, y = c.y + 0.5})
                end
            end
        end
    end
end)

-- villages, missions, points
net.Receive("sk_state", function()
    local t = util.JSONToTable(net.ReadString()) or {}
    C.villages, C.missions = {}, {}
    for _, v in ipairs(t.v or {}) do C.villages[#C.villages + 1] = {id = v[1], f = v[2], prog = v[3], by = v[4], x = v[5], y = v[6]} end
    for _, m in ipairs(t.m or {}) do
        C.missions[#C.missions + 1] = {w = m[1], kind = SK.MISSION_KINDS[m[2]], n = m[3], have = m[4], pay = {wood = m[5], stone = m[6], iron = m[7], food = m[8], gold = m[9] or 0}}
    end
    C.points = t.p or {}
    -- hundredths of the usual price, or nil without a market
    C.prices = nil
    if t.pr then
        C.prices = {}
        for r, p in pairs(t.pr) do C.prices[r] = p / 100 end
    end
end)

-- planks and paving
net.Receive("sk_land", function()
    local G = C.G
    local n = net.ReadUInt(9)
    local cells = {}
    for _ = 1, n do
        local i = net.ReadUInt(17)
        cells[#cells + 1] = i
        local deck, on = net.ReadBool(), net.ReadBool()
        local z = deck and on and net.ReadInt(16) or nil
        if G and i >= 1 and i <= G.N then
            if deck then
                if on then SK.DeckOn(G, i, z) else SK.DeckOff(G, i) end
            else G:SetRoad(i, on and 0 or nil) end
        end
    end
    if G and SK.World and SK.World.LandChanged then SK.World.LandChanged(cells) end
end)

function SK.MissionText(kind, n) return SK.T("ms_" .. kind, n) end

-- 0 by day, 1 at night, from the clock of the match
function SK.NightNow()
    if not C.G or not C.set or C.set.night == false then return 0 end
    return (SK.NightAt(SK.Now()))
end

-- somebody swings an axe at what this side has never heard of: ask what stands there
local wantAt = 0
function SK.WantNodes(x, y)
    if CurTime() < wantAt then return end
    wantAt = CurTime() + 1.2
    net.Start("sk_want")
    net.WriteUInt(math.Clamp(floor(x), 0, 1023), 10)
    net.WriteUInt(math.Clamp(floor(y), 0, 1023), 10)
    net.SendToServer()
end

-- a sapling set out by a lumber camp, a seam opened by a mining camp
net.Receive("sk_sprout", function()
    if not C.G then return end
    local sp = (C.set and C.set.speed) or 1
    for _ = 1, net.ReadUInt(6) do
        local n = {id = net.ReadUInt(SK.ID_BITS), t = SK.NodeList[net.ReadUInt(4)] or "tree", x = net.ReadUInt(10), y = net.ReadUInt(10),
            var = net.ReadUInt(2), amt = net.ReadUInt(10)}
        local grow, age = net.ReadUInt(8), net.ReadUInt(8)
        local known = C.nodes[n.id]
        if known then known.amt = n.amt end
        n.most = n.amt
        n.growT, n.bornT = grow / sp, CurTime() - age / sp
        if not known then
            C.nodes[n.id] = n
            local i = C.G:Idx(n.x, n.y)
            if i and C.nodeAt then C.nodeAt[i] = n.id end
            if SK.World and SK.World.NodeNew then SK.World.NodeNew(n) end
        end
    end
end)

-- how far along a sapling is, 0 to 1 (nil: grown)
function SK.Growth(n)
    if not n.bornT then return nil end
    local k = (CurTime() - n.bornT) / math.max(0.1, n.growT)
    if k >= 1 then return nil end
    return k
end

net.Receive("sk_nodes", function()
    if not C.nodes then return end
    for k = 1, net.ReadUInt(12) do
        local id = net.ReadUInt(SK.ID_BITS)
        local a = net.ReadUInt(10)
        local nd = C.nodes[id]
        if nd then nd.amt = a end
    end
end)

---------------------------------------------------------------- events

local EVN = {}
local PROJ = {[0] = "arrow", "stone", "shot", "ball"}
for k, v in pairs({proj = 1, die = 2, collapse = 3, gone = 4, hit = 5, alert = 6, done = 7, defeat = 8, land = 9, over = 10, gain = 11,
    village = 12, mission = 13, shut = 14, tribute = 15, truce = 16}) do
    EVN[v] = k
end

net.Receive("sk_ev", function()
    if not C.G then return end
    local n = net.ReadUInt(10)
    for k = 1, n do
        local kind = EVN[net.ReadUInt(5)]
        local ev = {kind}
        if kind == "proj" then
            ev.what = PROJ[net.ReadUInt(2)]
            ev.src = net.ReadUInt(SK.ID_BITS)
            ev.x, ev.y = readPos()
            ev.tid = net.ReadUInt(SK.ID_BITS)
            ev.tx, ev.ty = readPos()
            ev.dur = net.ReadUInt(8) / 20
        elseif kind == "die" then
            ev.id = net.ReadUInt(SK.ID_BITS)
            ev.x, ev.y = readPos()
            ev.yaw = net.ReadUInt(8) / 256 * 360
            ev.t = SK.UnitList[net.ReadUInt(5)]
            ev.f = net.ReadUInt(5)
        elseif kind == "collapse" or kind == "gone" then
            ev.id = net.ReadUInt(SK.ID_BITS)
        elseif kind == "hit" then
            ev.src = net.ReadUInt(SK.ID_BITS)
            ev.tid = net.ReadUInt(SK.ID_BITS)
            ev.dmg = net.ReadUInt(2)
        elseif kind == "alert" then
            ev.x, ev.y = readPos()
            ev.what = net.ReadUInt(3)
        elseif kind == "done" then
            local w = net.ReadUInt(2)
            ev.what = w == 0 and "u" or (w == 1 and "b" or "t")
            ev.id = net.ReadUInt(SK.ID_BITS)
            local idx = net.ReadUInt(5)
            ev.type = ev.what == "u" and SK.UnitList[idx] or (ev.what == "b" and SK.BuildingList[idx] or SK.TechList[idx])
        elseif kind == "defeat" then
            ev.f = net.ReadUInt(4) + 1
        elseif kind == "land" then
            ev.x, ev.y = readPos()
        elseif kind == "gain" then
            ev.res = SK.RES[net.ReadUInt(3)]
            ev.n = net.ReadUInt(10)
            ev.x, ev.y = readPos()
        elseif kind == "village" then
            ev.id = net.ReadUInt(SK.ID_BITS)
            ev.f = net.ReadUInt(5)
        elseif kind == "mission" then
            ev.w = net.ReadUInt(2)
            ev.kind = SK.MISSION_KINDS[net.ReadUInt(5)]
            ev.n = net.ReadUInt(12)
            ev.pay = {}
            for _, r in ipairs(SK.RES) do ev.pay[r] = net.ReadUInt(10) end
        elseif kind == "shut" then
            ev.x, ev.y = readPos()
        elseif kind == "tribute" then
            ev.f, ev.to = net.ReadUInt(5), net.ReadUInt(5)
            ev.res, ev.n = SK.RES[net.ReadUInt(3)], net.ReadUInt(20)
        elseif kind == "truce" then
            ev.f, ev.n = net.ReadUInt(5), net.ReadUInt(10)
        end
        SK.HandleEvent(ev)
    end
end)

function SK.HandleEvent(ev)
    local k = ev[1]
    if k == "die" then
        local u = C.units[ev.id]
        if u then C.units[ev.id] = nil end
        C.sel[ev.id] = nil
        if SK.FX then SK.FX.Corpse(ev, u) end
    elseif k == "collapse" or k == "gone" then
        local b = SK.RemoveBuilding(ev.id)
        if b and k == "collapse" and SK.FX and not SK.Hidden(b) then SK.FX.Collapse(b) end
        local nd = C.nodes[ev.id]
        if nd then
            C.nodes[ev.id] = nil
            if SK.World and SK.World.NodeGone then SK.World.NodeGone(nd) end
        end
    elseif k == "proj" then
        C.shots[ev.src] = SK.Now()
        if SK.FX then SK.FX.Projectile(ev) end
    elseif k == "hit" then
        if SK.FX then SK.FX.Hit(ev) end
    elseif k == "land" then
        if SK.FX then SK.FX.Land(ev) end
    elseif k == "gain" then
        SK.Gain(ev.res, ev.n, ev.x, ev.y)
    elseif k == "alert" then
        table.insert(C.alerts, 1, {x = ev.x, y = ev.y, t = CurTime(), bld = ev.what == 1})
        if #C.alerts > 6 then C.alerts[7] = nil end
        SK.Snd.Play(ev.what == 2 and "howl" or "alert")
        SK.Toast(SK.T(({[0] = "a_units", "a_base", "a_wolves", "a_village", "a_cart"})[ev.what] or "a_units"), "alert", {x = ev.x, y = ev.y})
    elseif k == "done" then
        if ev.what == "u" then
            SK.Snd.Play("ready")
        elseif ev.what == "b" then
            SK.Snd.Play("built")
            SK.Toast(SK.T("a_built", SK.T("b_" .. ev.type)), "done")
        else
            SK.Snd.Play("tech")
            SK.Toast(SK.T("a_tech", SK.T("t_" .. ev.type)), "done")
        end
    elseif k == "village" then
        local b = C.blds[ev.id]
        local F = C.factions[ev.f]
        if b and F and ev.f ~= 0 then
            local ours = SK.Allied(ev.f)
            SK.Toast(SK.T(ours and "a_vtaken" or "a_vlost", F.realm or F.name), ours and "done" or "info", {x = b.x + b.w / 2, y = b.y + b.h / 2})
            SK.Snd.Play(ours and "built" or "notice")
        end
    elseif k == "mission" then
        local parts = {}
        for _, r in ipairs(SK.RES) do
            if ev.pay[r] > 0 then parts[#parts + 1] = "+" .. ev.pay[r] .. " " .. SK.T("r_" .. r) SK.Gain(r, ev.pay[r]) end
        end
        C.missionDone = {w = ev.w, kind = ev.kind, n = ev.n, t = CurTime()}
        SK.Toast(SK.T("a_mission", SK.MissionText(ev.kind, ev.n), table.concat(parts, ", ")), "done")
        SK.Snd.Play("tech")
    elseif k == "tribute" then
        local mine = ev.f == C.myF
        local F = C.factions[mine and ev.to or ev.f]
        if F and ev.res then
            SK.Toast(SK.T(mine and "a_sent" or "a_gift", F.realm or F.name, ev.n .. " " .. SK.Lower(SK.T("r_" .. ev.res))), "done")
            SK.Snd.Play(mine and "notice" or "built")
            if not mine then SK.Gain(ev.res, ev.n) end
        end
    elseif k == "truce" then
        local F = C.factions[ev.f]
        if F then
            F.truce = CurTime() + ev.n / ((C.set and C.set.speed) or 1)
            SK.Toast(SK.T("a_truce", F.realm or F.name, math.max(1, math.floor(ev.n / 60 + 0.5))), "done")
        end
    elseif k == "shut" then
        SK.Toast(SK.T("a_shut"), "bad", {x = ev.x, y = ev.y})
        SK.Snd.Play("deny")
    elseif k == "defeat" then
        local F = C.factions[ev.f]
        if F then
            F.alive = false
            SK.Toast(SK.T("a_defeat", F.name), ev.f == C.myF and "alert" or "info")
            SK.Snd.Play("defeat")
        end
    end
end

---------------------------------------------------------------- what comes into the stores

-- a load handed over at (x, y): the HUD lets "+10" rise from there and the counter above answers.
-- Loads of one kind that reach the same door together are told as one number.
function SK.Gain(res, n, x, y)
    if not res or (n or 0) <= 0 then return end
    local now = CurTime()
    C.gains, C.gained = C.gains or {}, C.gained or {}
    local g = C.gained[res]
    C.gained[res] = {n = (g and now - g.t < 0.9 and g.n or 0) + n, t = now}
    if not x then return end
    for _, o in ipairs(C.gains) do
        if o.res == res and now - o.t < 0.45 and abs(o.x - x) < 2.5 and abs(o.y - y) < 2.5 then
            o.n = o.n + n
            return
        end
    end
    -- two kinds at the same door stand side by side, not on top of each other
    local lane = 0
    for _, o in ipairs(C.gains) do
        if now - o.t < 0.9 and abs(o.x - x) < 2.5 and abs(o.y - y) < 2.5 then lane = max(lane, o.lane + 1) end
    end
    C.gains[#C.gains + 1] = {res = res, n = n, x = x, y = y, t = now, lane = lane % 3}
    if #C.gains > 40 then table.remove(C.gains, 1) end
    if SK.FX and SK.FX.Deliver then SK.FX.Deliver(res, x, y) end
end

---------------------------------------------------------------- notices

C.toasts = C.toasts or {}
function SK.Toast(text, kind, at)
    table.insert(C.toasts, 1, {text = text, kind = kind or "info", t = CurTime(), at = at})
    if #C.toasts > 5 then C.toasts[6] = nil end
end

net.Receive("sk_notice", function()
    local key = net.ReadString()
    local args = {}
    for k = 1, net.ReadUInt(4) do args[k] = net.ReadString() end
    if string.StartWith(key, "@open:") then
        local which = string.sub(key, 7)
        hook.Run("StockadeOpen", which)
        return
    end
    local isBad = string.StartWith(key, "n_cant") or key == "n_queue_full" or key == "n_no_perm" or key == "n_need_two"
        or key == "n_no_field" or key == "n_bad_scenario" or key == "n_need_name" or key == "n_need_starts" or key == "n_busy"
    SK.Toast(SK.T(key, unpack(args)), isBad and "bad" or "info")
    SK.Snd.Play(isBad and "deny" or "notice")
end)

net.Receive("sk_mode", function()
    C.mode = net.ReadString()
    hook.Run("StockadeMode", C.mode)
end)

function SK.SetMode(want, fx, fy)
    net.Start("sk_mode")
    net.WriteString(want)
    net.WriteFloat(fx or 0)
    net.WriteFloat(fy or 0)
    net.SendToServer()
end

---------------------------------------------------------------- watching

-- look over a commander's shoulder (nil = let go)
function SK.Watch(ply)
    local Cam = SK.Cam
    if Cam.follow == ply then return end
    if ply then Cam.director = false end
    Cam.follow = ply
    net.Start("sk_watch")
    net.WriteEntity(ply or NULL)
    net.SendToServer()
end

net.Receive("sk_watch", function()
    local p = net.ReadEntity()
    local v = net.ReadVector()
    local yaw, dist = net.ReadFloat(), net.ReadFloat()
    if SK.Cam.follow == p then SK.Cam.followAt = {v = v, yaw = yaw, dist = dist, t = CurTime()} end
end)

net.Receive("sk_realms", function()
    local l = {}
    for i = 1, net.ReadUInt(5) do
        local R = {}
        for _, r in ipairs(SK.RES) do R[r] = net.ReadUInt(20) end
        R.pop, R.cap, R.army = net.ReadUInt(10), net.ReadUInt(10), net.ReadUInt(10)
        l[i] = R
    end
    C.realms = l
end)

---------------------------------------------------------------- results

SK.BigHandlers["end"] = function(d)
    if SK.Dress then SK.Dress(d.factions, 100) end
    C.results = d
    hook.Run("StockadeResults", d)
end

---------------------------------------------------------------- vision on our side
-- The land, the woods and the mountains are always there to be seen. What the fog hides is other
-- people: their troops (the server does not even send them), what they built, and the chests.

function SK.UpdateClientVision()
    local G = C.G
    if not G then return end
    C.visStamp = (C.visStamp or 0) + 1
    local st = C.visStamp
    local vis, exp = C.visible, C.explored
    local all = not (C.set and C.set.fog) or (C.set and C.set.reveal) or not C.myF or not C.alive
    C.fogOff = all
    if all then return end
    local cells, nc = {}, 0
    C.visList = cells
    local function mark(x, y, r, eye)
        local list = G:SeenFrom(floor(x), floor(y), r, eye)
        for k = 1, #list do
            local i = list[k]
            if vis[i] ~= st then
                vis[i] = st
                exp[i] = true
                nc = nc + 1
                cells[nc] = i
            end
        end
    end
    for _, u in pairs(C.units) do
        if SK.Allied(u.f) then mark(u.x, u.y, SK.Units[u.t].sight, u.up and 130 or (u.t == "knight" and 80 or 56)) end
    end
    for _, b in pairs(C.blds) do
        if SK.Allied(b.f) and b.done and not b.def.line then
            local eye = b.def.shoot and 160 or (b.def.wall and 90 or 70)
            mark(b.x + b.w / 2, b.y + b.h / 2, (b.def.sight or 4) + max(b.w, b.h) / 2, eye)
        end
    end
    -- what others built is there while we have eyes on any corner of it
    for _, b in pairs(C.blds) do
        b.out = nil
        if not SK.Allied(b.f) then
            b.out = true
            for y = b.y, b.y + b.h - 1 do
                for x = b.x, b.x + b.w - 1 do
                    local i = G:Idx(x, y)
                    if i and SK.CellVisible(i) then b.out = nil break end
                end
                if not b.out then break end
            end
            if b.out and C.sel[b.id] then C.sel[b.id] = nil end
        end
    end
    for _, c in pairs(C.chests or {}) do
        local i = G:Idx(c.x, c.y)
        c.out = not (i and SK.CellVisible(i))
        if not c.out then c.found = true end
    end
end

-- does the fog hide this building or chest right now?
function SK.Hidden(e)
    return not C.fogOff and e.out == true
end

function SK.CellVisible(i)
    if C.fogOff or C.visible[i] == C.visStamp then return true end
    -- ground once seen stays open, unless the rules say the fog closes again
    return C.explored[i] == true and not C.set.refog
end

function SK.CellExplored(i)
    if C.fogOff then return true end
    return C.explored[i] == true
end

-- ask the server for everything once we are in
hook.Add("InitPostEntity", "Stockade_Hello", function()
    timer.Simple(1, function() SK.LobbyAct("hello") end)
end)
