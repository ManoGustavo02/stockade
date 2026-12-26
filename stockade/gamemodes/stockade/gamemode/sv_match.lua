-- Stockade: running a match on the server and telling every client what it can see.
SK = SK or {}
local L = SK.Lobby

local floor, min, max, abs, Clamp = math.floor, math.min, math.max, math.abs, math.Clamp
local PS = SK.POS_SCALE

SK.SentB = SK.SentB or {}   -- per player: building id -> signature last sent
SK.FacBySid = SK.FacBySid or {}

function SK.FactionOf(ply)
    if not IsValid(ply) or not SK.M then return nil end
    return SK.FacBySid[ply:SteamID64()]
end

---------------------------------------------------------------- start / end

function SK.StartMatch(byPly)
    L.phase = "loading"
    L.status = "st_finding"
    SK.LobbyChanged()
    local sc = L.scenario ~= "random" and SK.LoadScenario(L.scenario) or nil
    local players = 0
    for _, s in ipairs(L.slots) do if s.kind == "human" or s.kind == "ai" then players = players + 1 end end
    local function withRect(rect)
        if not rect then
            L.status = ""
            SK.ResetLobby(true)
            SK.Notice(nil, "n_no_field")
            SK.LobbyChanged()
            return
        end
        L.status = "st_survey"
        SK.LobbyChanged()
        SK.SampleField(rect, function(hz, ter, tall, info)
            SK.BuildMatch(rect, hz, ter, sc, tall, info)
        end)
    end
    if sc and sc.field then
        withRect(sc.field)
    else
        local cached = SK.CachedField()
        local want = SK.WantField(players)
        if SK.Config.fieldMode == "whole" then want = SK.Config.maxField end
        if cached and cached.W and cached.v == 3 and cached.mode == SK.Config.fieldMode and cached.W >= math.min(want, cached.maxW or want) then
            withRect(cached)
        else
            SK.DetectField(players, function(rect)
                if rect then
                    rect.maxW = math.max(rect.W, rect.H)
                    rect.mode = SK.Config.fieldMode
                    rect.v = 3
                    SK.CacheField(rect)
                end
                withRect(rect)
            end)
        end
    end
end

function SK.BuildMatch(rect, hz, ter, sc, tall, info)
    local G = SK.NewGrid(rect.W, rect.H, rect.ox, rect.oy, rect.oz, hz, ter)
    G.tall = tall or {}
    if info then G.sky, G.soft, G.head = info.sky, info.soft, info.head end
    -- painted no-build / blocked areas from the scenario
    if sc and sc.block then
        for _, i in ipairs(sc.block) do if G.ter[i] then G.ter[i] = 1 end end
    end
    local slots, map = {}, {}
    for k, s in ipairs(L.slots) do
        if s.kind == "human" or s.kind == "ai" then
            local name = s.name
            if s.kind == "human" then
                local p = SK.PlayerBySid(s.sid)
                name = IsValid(p) and SK.Nick(p) or s.name
            end
            slots[#slots + 1] = {name = name, col = s.col, team = s.team, kind = s.kind, ai = s.ai, sid = s.sid, own = s.realm, em = s.em, rgb = s.rgb}
            map[#slots] = k
        end
    end
    -- every banner is a realm with a ruler: computer lords rule a house, players get a realm of their own
    local usedRealm = {}
    for _, sl in ipairs(slots) do if sl.kind == "ai" then usedRealm[sl.name] = true end end
    local ri, li = 0, math.random(0, #SK.AI_LORDS - 1)
    for _, sl in ipairs(slots) do
        if sl.kind == "ai" then
            sl.realm = sl.own or sl.name
            li = li + 1
            sl.king = SK.AI_LORDS[li % #SK.AI_LORDS + 1]
        elseif sl.own then
            sl.realm, sl.king = sl.own, sl.name
        else
            repeat ri = ri + 1 until not usedRealm[SK.REALMS[(ri - 1) % #SK.REALMS + 1]] or ri > #SK.REALMS * 2
            sl.realm = SK.REALMS[(ri - 1) % #SK.REALMS + 1]
            usedRealm[sl.realm] = true
            sl.king = sl.name
        end
    end
    local scData
    if sc then
        scData = {starts = sc.starts, density = sc.density}
        if sc.mt and sc.mt ~= "" then scData.mt = SK.UnpackMountains(sc.mt, G.N) end
        scData.chests = sc.chests
        if sc.nodes and #sc.nodes > 0 then
            scData.nodes = {}
            for k = 1, #sc.nodes, 3 do
                scData.nodes[#scData.nodes + 1] = {SK.NodeList[sc.nodes[k]] or "tree", sc.nodes[k + 1], sc.nodes[k + 2]}
            end
        end
    end
    local set = table.Copy(L.set)
    local seed = (set.seed and set.seed > 0) and set.seed or math.random(1, 999999)
    local M = SK.SetupMatch(G, scData, slots, set, seed)
    M.seed = seed
    -- more realms than this land has room for: say so, the war goes on
    local near = math.huge
    for a = 1, #M.factions do
        for b = a + 1, #M.factions do
            local p, q = M.factions[a].start, M.factions[b].start
            near = min(near, math.sqrt((p[1] - q[1]) ^ 2 + (p[2] - q[2]) ^ 2))
        end
    end
    if near < 34 then SK.Notice(nil, "n_crowded") end
    SK.M = M
    SK.FacBySid = {}
    SK.SentB = {}
    SK.NodeSent = {}
    for fi, k in pairs(map) do
        L.slots[k].fac = fi
        if slots[fi].sid then SK.FacBySid[slots[fi].sid] = fi end
    end
    L.phase = "match"
    L.status = ""
    L.paused = false
    SK.acc = 0
    SK.lastSnap = 0
    SK.lastNodes = 0
    SK.lastReal = SysTime()
    SK.SendInit()
    SK.LobbyChanged()
    hook.Run("StockadeMatchStarted", M)
    for _, p in ipairs(player.GetHumans()) do
        p.SKMode, p.SKWalkAt, p.SKWatch = "command", nil, nil
        SK.PlaceCommander(p)
    end
end

function SK.EndMatch(reason)
    local M = SK.M
    if M and L.phase == "match" then
        local res = {reason = reason or "over", t = floor(M.t), winners = M.winners or {}, factions = {}, seed = M.seed,
            map = game.GetMap()}
        for _, F in ipairs(M.factions) do
            res.factions[#res.factions + 1] = {name = F.name, realm = F.realm, em = F.em, rgb = F.rgb, col = F.col, team = F.team, kind = F.kind, ai = F.ai,
                alive = F.alive, sid = F.sid or "", stats = F.stats, score = M:Score(F), diedAt = F.diedAt and floor(F.diedAt) or -1}
        end
        SK.Results = res
        L.phase = "results"
        SK.SendBig("end", res)
        SK.ReturnAt = CurTime() + (SK.Config.autoReturn or 90)
    else
        SK.ResetLobby(true)
    end
    SK.LobbyChanged()
    hook.Run("StockadeMatchEnded", M)
    -- everyone gets an ordinary body again: those who commanded stand at the map's spawn, those on foot stay put
    for _, p in ipairs(player.GetHumans()) do
        local walked = p.SKMode == "walk"
        p.SKMode, p.SKWalkAt, p.SKHome, p.SKWatch = "command", nil, nil, nil
        if p:Alive() and p:GetObserverMode() == OBS_MODE_NONE then
            if walked or SK.Held(p) then SK.PlaceCommander(p) else p:Spawn() end
        end
    end
end

---------------------------------------------------------------- init payload

-- somebody coming back finds the ground their side already knows: runs of unseen, seen, unseen...
local viewerGroup
local function seenBy(ply)
    local vg = viewerGroup(ply)
    local M = SK.M
    local seen = vg and M.seen[vg]
    if not seen or M.set.refog then return nil end
    local out, on, n = {}, false, 0
    for i = 1, M.G.N do
        local v = seen[i] == true
        if v == on then n = n + 1 else out[#out + 1] = n on, n = v, 1 end
    end
    out[#out + 1] = n
    return table.concat(out, ",")
end

function SK.SendInit(ply)
    local M = SK.M
    if not M then return end
    local G = M.G
    local hz = {}
    for i = 1, G.N do hz[i] = floor(G.hz[i] - G.oz + 0.5) end
    -- the land as it lies: what was built over the water comes in a list of its own. 6 and 7: water and fords we made
    local ter = {}
    for i = 1, G.N do
        local u = G.under[i]
        local v = u and u[1] or G.ter[i]
        if u then hz[i] = floor(u[2] - G.oz + 0.5) end
        local w = G.gw and G.gw[i]
        ter[i] = w == 1 and v == 3 and 6 or (w == 2 and v == 2 and 7 or v)
    end
    local decks, roads = {}, {}
    for i in pairs(G.under) do decks[#decks + 1] = i decks[#decks + 1] = floor(G.hz[i] - G.oz + 0.5) end
    for i in pairs(G.road) do roads[#roads + 1] = i end
    local nodes = {}
    for id, n in pairs(M.nodes) do
        -- what came up during the match is told apart, as it is seen
        if not (M.born and M.born[id]) then
            local k = #nodes
            nodes[k + 1], nodes[k + 2], nodes[k + 3], nodes[k + 4], nodes[k + 5] = id, SK.NODE_IDX[n.t], n.x, n.y, n.var or 0
        end
    end
    local chests = {}
    for id, c in pairs(M.chests or {}) do
        chests[#chests + 1] = id
        chests[#chests + 1] = c.x
        chests[#chests + 1] = c.y
        chests[#chests + 1] = c.var or 0
    end
    local tall = {}
    for i in pairs(G.tall or {}) do tall[#tall + 1] = i end
    local head = {}
    for i, v in pairs(G.head or {}) do head[#head + 1] = i head[#head + 1] = v end
    local facs = {}
    for _, F in ipairs(M.factions) do
        facs[#facs + 1] = {name = F.name, col = F.col, team = F.team, kind = F.kind, ai = F.ai, sid = F.sid or "",
            realm = F.realm or F.name, king = F.king or F.name, em = F.em, rgb = F.rgb,
            sx = F.start[1], sy = F.start[2], alive = F.alive}
    end
    SK.SendBig("init", {W = G.W, H = G.H, CS = SK.CELL, ox = G.ox, oy = G.oy, oz = G.oz, hz = table.concat(hz, ","),
        ter = table.concat(ter), decks = decks, roads = roads, tall = tall, head = head, mt = SK.PackMountains(G.mt, G.N), nodes = nodes, chests = chests, factions = facs, set = M.set, t = M.t, seen = ply and seenBy(ply) or nil}, ply)
    SK.SentN = SK.SentN or {}
    if ply then SK.SentB[ply:SteamID64()], SK.SentN[ply:SteamID64()] = {}, {} else SK.SentB, SK.SentN = {}, {} end
    if SK.ForgetState then SK.ForgetState(ply and ply:SteamID64()) end
end

---------------------------------------------------------------- vision per player

function viewerGroup(ply)
    local M = SK.M
    if not M then return nil end
    if not M.set.fog or M.set.reveal then return nil end
    local f = SK.FactionOf(ply)
    local F = f and M.factions[f]
    if not F or not F.alive then return nil end -- spectators and the fallen see everything
    return M:VGroup(F), f
end

local function canSee(M, vg, f, x, y, owner)
    if not vg then return true end
    if owner and M:Allied(f, owner) then return true end
    local i = M.G:Idx(floor(x), floor(y))
    return i and M:Sees(vg, i)
end

local function bldVisible(M, vg, f, b)
    if not vg then return true end
    if M:Allied(f, b.f) then return true end
    if not M.vis[vg] then return false end
    local G = M.G
    for _, p in ipairs({{b.x + b.w / 2, b.y + b.h / 2}, {b.x, b.y}, {b.x + b.w - 0.5, b.y + b.h - 0.5},
        {b.x, b.y + b.h - 0.5}, {b.x + b.w - 0.5, b.y}}) do
        local i = G:Idx(floor(p[1]), floor(p[2]))
        if i and M:Sees(vg, i) then return true end
    end
    return false
end

---------------------------------------------------------------- snapshots

local function writePos(x, y)
    net.WriteUInt(Clamp(floor(x * PS + 0.5), 0, 65535), 16)
    net.WriteUInt(Clamp(floor(y * PS + 0.5), 0, 65535), 16)
end

local function yaw8(a) return floor(((a % (2 * math.pi)) / (2 * math.pi)) * 256 + 0.5) % 256 end

local function bldSig(b, own)
    local s = b.hp .. "|" .. floor(b.prog * 100) .. "|" .. (b.done and 1 or 0) .. (b.open and 1 or 0) .. b.mode ..
        (b.housed and 1 or 0) .. b.maxhp .. (b.linked and "L" or "") .. "f" .. b.f .. "v" .. (b.lvl or 0) .. ((b.links or 0) >= SK.LINK_MIN and "M" or "")
    if own then
        s = s .. "|" .. #b.q
        local it = b.q[1]
        if it then s = s .. it.id .. floor(it.left) end
        for k = 2, #b.q do s = s .. b.q[k].id end
        if b.rally then s = s .. floor(b.rally.x * 4) .. ":" .. floor(b.rally.y * 4) end
    end
    return s
end

local function writeBuilding(b, own)
    net.WriteUInt(b.id, SK.ID_BITS)
    net.WriteUInt(SK.BLD_IDX[b.t], 5)
    net.WriteUInt(b.f, 5)      -- 0: the wild and the free villages
    net.WriteUInt(b.x, 9)
    net.WriteUInt(b.y, 9)
    net.WriteUInt((b.rot or 0) % 4, 2)
    net.WriteUInt(Clamp(floor(b.hp), 0, 65535), 16)
    net.WriteUInt(Clamp(floor(b.maxhp), 0, 65535), 16)
    net.WriteUInt(Clamp(floor(b.prog * 100), 0, 100), 7)
    net.WriteBit(b.done)
    net.WriteBit(b.open)
    net.WriteUInt(b.mode == "open" and 1 or (b.mode == "locked" and 2 or 0), 2)
    net.WriteBit(b.housed and true or false)
    net.WriteBit(b.linked or (b.links or 0) >= SK.LINK_MIN)
    net.WriteUInt(b.lvl or 0, 2)
    net.WriteBit(b.village ~= nil)
    if b.def.deck then net.WriteInt(Clamp(floor(b.z or 0), -32768, 32767), 16) end      -- where its planks lie
    net.WriteBit(own)
    if own then
        local n = min(#b.q, 8)
        net.WriteUInt(n, 4)
        for k = 1, n do
            local it = b.q[k]
            net.WriteUInt(it.k == "t" and 1 or (it.k == "h" and 2 or 0), 2)
            net.WriteUInt(it.k == "t" and SK.TECH_IDX[it.id] or (it.k == "h" and (b.lvl or 0) + 1) or SK.UNIT_IDX[it.id], 5)
        end
        if n > 0 then
            local it = b.q[1]
            local total = it.k == "t" and SK.Techs[it.id].time or (it.k == "h" and SK.HouseUp[(b.lvl or 0) + 1].time) or SK.Units[it.id].time
            net.WriteUInt(Clamp(floor((1 - it.left / total) * 127), 0, 127), 7)
        end
        net.WriteBit(b.rally ~= nil)
        if b.rally then writePos(b.rally.x, b.rally.y) end
    end
end

function SK.SendSnapshot(ply)
    local M = SK.M
    local sid = ply:SteamID64()
    local vg, vf = viewerGroup(ply)
    local myF = SK.FactionOf(ply)
    local F = myF and M.factions[myF]
    local sent = SK.SentB[sid]
    if not sent then sent = {} SK.SentB[sid] = sent end
    -- collect
    local units = {}
    for _, u in pairs(M.units) do
        if canSee(M, vg, vf, u.x, u.y, u.f) then units[#units + 1] = u end
    end
    local blds = {}
    for _, b in pairs(M.blds) do
        local own = myF ~= nil and b.f == myF
        local sig = bldSig(b, own)
        if sent[b.id] ~= sig and bldVisible(M, vg, vf, b) then
            blds[#blds + 1] = b
            sent[b.id] = sig
        end
    end
    net.Start("sk_snap", true)
    net.WriteFloat(M.t)
    net.WriteBit(L.paused or false)
    -- my faction
    net.WriteBit(F ~= nil)
    if F then
        for _, r in ipairs(SK.RES) do net.WriteUInt(Clamp(floor(F.res[r]), 0, 1048575), 20) end
        net.WriteUInt(Clamp(F.pop, 0, 1023), 10)
        net.WriteUInt(Clamp(min(F.cap, M.set.popCap or 200), 0, 1023), 10)
        local tb, rb = 0, 0
        for i, t in ipairs(SK.TechList) do
            if F.techs[t] then tb = tb + 2 ^ (i - 1) end
            if F.researching[t] then rb = rb + 2 ^ (i - 1) end
        end
        net.WriteUInt(tb, 32)
        net.WriteUInt(rb, 32)
        net.WriteBit(F.alive)
    end
    -- units
    local n = min(#units, 4000)
    net.WriteUInt(n, 12)
    for k = 1, n do
        local u = units[k]
        net.WriteUInt(u.id, SK.ID_BITS)
        net.WriteUInt(SK.UNIT_IDX[u.t], 5)
        net.WriteUInt(u.f, 5)
        writePos(u.x, u.y)
        net.WriteUInt(yaw8(u.yaw), 8)
        net.WriteUInt(u.anim or 0, 3)
        net.WriteUInt(Clamp(floor(u.hp / u.maxhp * 100 + 0.99), 0, 100), 7)
        local c = 0
        if u.carry and u.carry.n > 0.5 then c = SK.RESIDX[u.carry.r] or 0 end
        -- a ship: is anybody on board, and how many. Of a wooden horse only its own side is told.
        local much = c > 0 and u.carry.n or 0
        if u.def.cargo then
            much = u.cargoPop or 0
            if u.def.horse and not (myF and M:Allied(myF, u.f)) then much = 0 end
            c = much > 0 and 1 or 0
        end
        net.WriteUInt(c, 3)
        if c > 0 then net.WriteUInt(Clamp(floor(much + 0.5), 0, 31), 5) end
        net.WriteBit(u.wall ~= nil)
        net.WriteBit(#u.ord == 0)
        if u.t == "king" then net.WriteBit(u.cmd == "war") end
    end
    -- changed buildings (at most 160 per snapshot, the rest next time)
    net.Send(ply)
    -- by the road that never loses anything: a wall told finished and never heard of stays a plan for ever
    local nb = min(#blds, 160)
    for k = nb + 1, #blds do sent[blds[k].id] = nil end
    if nb == 0 then return end
    net.Start("sk_blds")
    net.WriteUInt(nb, 9)
    for k = 1, nb do
        local b = blds[k]
        writeBuilding(b, myF ~= nil and b.f == myF)
    end
    net.Send(ply)
end

function SK.WriteNode(n, M)
    net.WriteUInt(n.id, SK.ID_BITS)
    net.WriteUInt(SK.NODE_IDX[n.t], 4)
    net.WriteUInt(n.x, 10)
    net.WriteUInt(n.y, 10)
    net.WriteUInt(n.var or 0, 2)
    net.WriteUInt(Clamp(floor(n.amt), 0, 1023), 10)
    net.WriteUInt(Clamp(floor(n.grow or 0), 0, 255), 8)
    net.WriteUInt(n.t0 and Clamp(floor(M.t - n.t0), 0, 255) or 255, 8)
end

-- saplings and seams that came up since the match began, to everyone who can see the spot
local function sendSprouts(M)
    if not M.born or not next(M.born) then return end
    SK.SentN = SK.SentN or {}
    for _, ply in ipairs(player.GetHumans()) do
        local sid = ply:SteamID64()
        local sent = SK.SentN[sid]
        if not sent then sent = {} SK.SentN[sid] = sent end
        local vg, vf = viewerGroup(ply)
        local l = {}
        for id, n in pairs(M.born) do
            if not sent[id] and #l < 60 and canSee(M, vg, vf, n.x, n.y) then
                sent[id] = true
                l[#l + 1] = n
            end
        end
        if #l > 0 then
            net.Start("sk_sprout")
            net.WriteUInt(#l, 6)
            for _, n in ipairs(l) do SK.WriteNode(n, M) end
            net.Send(ply)
        end
    end
end

function SK.SendNodes()
    local M = SK.M
    sendSprouts(M)
    local changed = {}
    SK.NodeSent = SK.NodeSent or {}
    for id, n in pairs(M.nodes) do
        local a = floor(n.amt)
        if SK.NodeSent[id] ~= a then
            SK.NodeSent[id] = a
            changed[#changed + 1] = n
        end
    end
    if #changed == 0 then return end
    net.Start("sk_nodes")
    local c = min(#changed, 2000)
    net.WriteUInt(c, 12)
    for k = 1, c do
        net.WriteUInt(changed[k].id, SK.ID_BITS)
        net.WriteUInt(Clamp(changed[k].amt, 0, 1023), 10)
    end
    net.Broadcast()
end

-- the villages this player knows of, the missions of his realm and the points of every side: told when they change
local lastState = {}
function SK.SendState(ply)
    local M = SK.M
    local vg, vf = viewerGroup(ply)
    local st = {v = {}, m = {}, p = {}}
    for _, v in ipairs(M.villages or {}) do
        if M.set.victory == "dom" or canSee(M, vg, vf, v.x, v.y, v.f ~= 0 and v.f or nil) then
            st.v[#st.v + 1] = {v.id, v.f, floor(v.prog * 100), v.by, floor(v.x), floor(v.y)}
        end
    end
    local f = SK.FactionOf(ply)
    local F = f and M.factions[f]
    if F and F.alive and F.missions then
        for w = 1, 3 do
            local m = F.missions[w]
            if m then st.m[#st.m + 1] = {w, SK.MISSION_IDX[m.kind], m.n, m.have, m.pay.wood or 0, m.pay.stone or 0, m.pay.iron or 0, m.pay.food or 0, m.pay.gold or 0} end
        end
    end
    -- what the merchants ask today: only a realm with a market hears of it
    if F and F.alive and M:HasMarket(f) then
        st.pr = {}
        for _, r in ipairs(SK.RES) do if SK.PRICES[r] then st.pr[r] = floor((M.prices and M.prices[r] or 1) * 100 + 0.5) end end
    end
    if M.set.victory == "dom" or M.set.victory == "time" then
        for i, X in ipairs(M.factions) do st.p[i] = floor(X.points or 0) end
    end
    local js = util.TableToJSON(st)
    local sid = ply:SteamID64()
    if lastState[sid] == js then return end
    lastState[sid] = js
    net.Start("sk_state")
    net.WriteString(js)
    net.Send(ply)
end
hook.Add("StockadeMatchStarted", "Stockade_State", function() lastState = {} end)
SK.ForgetState = function(sid) if sid then lastState[sid] = nil else lastState = {} end end

-- A player sees somebody at work and knows of nothing there to work on: tell him again what stands around that spot.
local asked = {}
net.Receive("sk_want", function(_, ply)
    local M = SK.M
    if not M or L.phase ~= "match" or (asked[ply] or 0) > CurTime() then return end
    asked[ply] = CurTime() + 1
    local x, y = net.ReadUInt(10), net.ReadUInt(10)
    local vg, vf = viewerGroup(ply)
    if not canSee(M, vg, vf, x, y) then return end
    local l = {}
    M:NodesNear(x, y, 4, function(n) if #l < 40 and abs(n.x - x) <= 4 and abs(n.y - y) <= 4 then l[#l + 1] = n end end)
    if #l == 0 then return end
    net.Start("sk_sprout")
    net.WriteUInt(#l, 6)
    for _, n in ipairs(l) do SK.WriteNode(n, M) end
    net.Send(ply)
end)

-- spectators and the fallen see how every realm is doing
function SK.SendRealms()
    local M = SK.M
    local to = {}
    for _, p in ipairs(player.GetHumans()) do
        local f = SK.FactionOf(p)
        if not f or not M.factions[f].alive then to[#to + 1] = p end
    end
    if #to == 0 then return end
    local army = {}
    for _, u in pairs(M.units) do
        if u.def.class ~= "worker" then army[u.f] = (army[u.f] or 0) + 1 end
    end
    net.Start("sk_realms", true)
    net.WriteUInt(#M.factions, 5)
    for i, F in ipairs(M.factions) do
        for _, r in ipairs(SK.RES) do net.WriteUInt(Clamp(floor(F.res[r]), 0, 1048575), 20) end
        net.WriteUInt(Clamp(F.pop, 0, 1023), 10)
        net.WriteUInt(Clamp(min(F.cap, M.set.popCap or 200), 0, 1023), 10)
        net.WriteUInt(Clamp(army[i] or 0, 0, 1023), 10)
    end
    net.Send(to)
end

---------------------------------------------------------------- events

local EV = {proj = 1, die = 2, collapse = 3, gone = 4, hit = 5, alert = 6, done = 7, defeat = 8, land = 9, over = 10, gain = 11,
    village = 12, mission = 13, shut = 14, tribute = 15, truce = 16}
SK.EVCODE = EV

local function evVisible(M, vg, vf, ev)
    local k = ev[1]
    if k == "proj" then
        local tgt = M.ents[ev[6]]
        return canSee(M, vg, vf, ev[4], ev[5]) or canSee(M, vg, vf, ev[7], ev[8])
    elseif k == "die" then return canSee(M, vg, vf, ev[3], ev[4], ev[7])
    elseif k == "hit" then
        local s = M.ents[ev[2]]
        return s == nil or canSee(M, vg, vf, s.x, s.y, s.f)
    elseif k == "land" then return canSee(M, vg, vf, ev[2], ev[3])
    end
    return true
end

local PROJ = {arrow = 0, stone = 1, shot = 2, ball = 3}
local ALERT = {u = 0, b = 1, w = 2, v = 3, c = 4}
local function writeEvent(ev)
    local k = ev[1]
    net.WriteUInt(EV[k], 5)
    if k == "proj" then
        net.WriteUInt(PROJ[ev[2]] or 0, 2)
        net.WriteUInt(ev[3], SK.ID_BITS)
        writePos(ev[4], ev[5])
        net.WriteUInt(ev[6], SK.ID_BITS)
        writePos(ev[7], ev[8])
        net.WriteUInt(Clamp(floor(ev[9] * 20), 0, 255), 8)
    elseif k == "die" then
        net.WriteUInt(ev[2], SK.ID_BITS)
        writePos(ev[3], ev[4])
        net.WriteUInt(yaw8(ev[5]), 8)
        net.WriteUInt(SK.UNIT_IDX[ev[6]], 5)
        net.WriteUInt(ev[7], 5)
    elseif k == "collapse" or k == "gone" then
        net.WriteUInt(ev[2], SK.ID_BITS)
    elseif k == "hit" then
        net.WriteUInt(ev[2], SK.ID_BITS)
        net.WriteUInt(ev[3], SK.ID_BITS)
        net.WriteUInt(ev[4] == "b" and 3 or (ev[4] == "s" and 2 or (ev[4] == "p" and 1 or 0)), 2)
    elseif k == "alert" then
        writePos(ev[3], ev[4])
        net.WriteUInt(ALERT[ev[5]] or 0, 3)
    elseif k == "done" then
        net.WriteUInt(ev[3] == "u" and 0 or (ev[3] == "b" and 1 or 2), 2)
        net.WriteUInt(ev[4], SK.ID_BITS)
        local idx = (ev[3] == "u" and SK.UNIT_IDX[ev[5]]) or (ev[3] == "b" and SK.BLD_IDX[ev[5]]) or SK.TECH_IDX[ev[5]] or 0
        net.WriteUInt(idx, 5)
    elseif k == "defeat" then
        net.WriteUInt(ev[2] - 1, 4)
    elseif k == "land" then
        writePos(ev[2], ev[3])
    elseif k == "gain" then
        net.WriteUInt(SK.RESIDX[ev[3]], 3)
        net.WriteUInt(Clamp(ev[4], 0, 1023), 10)
        writePos(ev[5], ev[6])
    elseif k == "village" then
        net.WriteUInt(ev[2], SK.ID_BITS)
        net.WriteUInt(ev[3], 5)
    elseif k == "mission" then
        net.WriteUInt(ev[3], 2)
        net.WriteUInt(SK.MISSION_IDX[ev[4]] or 1, 5)
        net.WriteUInt(Clamp(ev[5], 0, 4095), 12)
        for _, r in ipairs(SK.RES) do net.WriteUInt(Clamp(ev[6][r] or 0, 0, 1023), 10) end
    elseif k == "shut" then
        writePos(ev[3], ev[4])
    elseif k == "tribute" then
        net.WriteUInt(ev[2], 5)
        net.WriteUInt(ev[3], 5)
        net.WriteUInt(SK.RESIDX[ev[4]], 3)
        net.WriteUInt(Clamp(floor(ev[5]), 0, 1048575), 20)
    elseif k == "truce" then
        net.WriteUInt(ev[3], 5)
        net.WriteUInt(Clamp(floor(ev[4]), 0, 1023), 10)
    end
end

-- chests go to everyone, reliably; whoever has no eyes on one does not get to see it (SK.Hidden)
local CHESTEV = {chest = 0, opening = 1, loot = 2}
local function sendChests(list)
    for s = 1, #list, 200 do
        local e = min(#list, s + 199)
        net.Start("sk_chest")
        net.WriteUInt(e - s + 1, 8)
        for k = s, e do
            local ev = list[k]
            local kind = ev[1]
            net.WriteUInt(CHESTEV[kind], 2)
            net.WriteUInt(ev[2], SK.ID_BITS)
            if kind == "chest" then
                net.WriteUInt(ev[3], 10)
                net.WriteUInt(ev[4], 10)
                net.WriteUInt(ev[5] or 0, 2)
            elseif kind == "opening" then
                net.WriteUInt(ev[3], SK.ID_BITS)
            else
                net.WriteUInt(ev[3] - 1, 4)
                for r = 4, 8 do net.WriteUInt(Clamp(ev[r] or 0, 0, 1023), 10) end
                net.WriteUInt(ev[9] or 0, SK.ID_BITS)
            end
        end
        net.Broadcast()
    end
end

-- roads and planks: part of the land, so everybody is told, at once and for sure
local LANDEV = {road = true, deck = true}
local function sendLand(list)
    for s = 1, #list, 500 do
        local e = min(#list, s + 499)
        net.Start("sk_land")
        net.WriteUInt(e - s + 1, 9)
        for k = s, e do
            local ev = list[k]
            net.WriteUInt(ev[2], 17)
            local deck = ev[1] == "deck"
            net.WriteBool(deck)
            net.WriteBool(deck and ev[3] ~= nil or ev[3] == 1)
            if deck and ev[3] then net.WriteInt(Clamp(floor(ev[3]), -32768, 32767), 16) end
        end
        net.Broadcast()
    end
end

function SK.FlushEvents()
    local M = SK.M
    local evs = M.ev
    M.ev = {}
    if #evs == 0 then return end
    local ch, land
    for _, ev in ipairs(evs) do
        if LANDEV[ev[1]] then
            land = land or {}
            land[#land + 1] = ev
        end
        if CHESTEV[ev[1]] then
            ch = ch or {}
            ch[#ch + 1] = ev
        end
    end
    if ch then sendChests(ch) end
    if land then sendLand(land) end
    for _, ply in ipairs(player.GetHumans()) do
        local vg, vf = viewerGroup(ply)
        local myF = SK.FactionOf(ply)
        -- what changes the field goes by the safe road; arrows and blows may take the fast one
        local safe, fast = {}, {}
        for _, ev in ipairs(evs) do
            local k = ev[1]
            if EV[k] then
                if k == "gain" then
                    if myF and ev[2] == myF then fast[#fast + 1] = ev end
                elseif k == "tribute" then
                    if myF and (ev[2] == myF or ev[3] == myF) then safe[#safe + 1] = ev end
                elseif k == "alert" or k == "truce" or k == "done" or k == "mission" or k == "shut" then
                    if myF and ev[2] == myF then safe[#safe + 1] = ev end
                elseif evVisible(M, vg, vf, ev) then
                    local l = (k == "proj" or k == "hit" or k == "land") and fast or safe
                    l[#l + 1] = ev
                end
            end
        end
        for pass = 1, 2 do
            local list = pass == 1 and safe or fast
            for s = 1, #list, 400 do
                local e = min(#list, s + 399)
                net.Start("sk_ev", pass == 2)
                net.WriteUInt(e - s + 1, 10)
                for k = s, e do writeEvent(list[k]) end
                net.Send(ply)
            end
        end
    end
end

---------------------------------------------------------------- the clock

hook.Add("Think", "Stockade_Match", function()
    local now = SysTime()
    if L.phase == "results" and SK.ReturnAt and CurTime() > SK.ReturnAt then
        SK.ReturnAt = nil
        SK.ResetLobby(true)
        SK.LobbyChanged()
        return
    end
    if L.phase ~= "match" or not SK.M then SK.lastReal = now return end
    local M = SK.M
    local dt = now - (SK.lastReal or now)
    SK.lastReal = now
    if L.paused then return end
    SK.acc = (SK.acc or 0) + math.min(dt, 0.25) * (M.set.speed or 1)
    local steps = 0
    -- A machine that cannot keep up lets the match run a little slower; it must never pile up steps until the game
    -- freezes trying to catch up.
    while SK.acc >= SK.TICK and steps < 4 and (steps == 0 or SysTime() - now < 0.05) do
        SK.acc = SK.acc - SK.TICK
        steps = steps + 1
        M.onFault = M.onFault or function(e) ErrorNoHalt("[Stockade] " .. e .. "\n") end
        local ok, err = pcall(M.Step, M, SK.TICK)
        if not ok then M:Fault(err) end
        -- players that left: computer lords take over
        for _, F in ipairs(M.factions) do
            if F.kind == "human" and F.alive and F.sid and not SK.PlayerBySid(F.sid) then
                F.goneAt = F.goneAt or M.t
                if SK.Config.aiTakeover and M.t - F.goneAt > 45 then
                    F.kind = "ai"
                    F.ai = "normal"
                    F.wasHuman = true
                    M:AISetup(F)
                    SK.Notice(nil, "n_ai_took", F.name)
                end
            elseif F.goneAt then
                F.goneAt = nil
            end
        end
        SK.FlushEvents()
        if M.over then
            SK.EndMatch("over")
            return
        end
    end
    SK.acc = math.min(SK.acc, SK.TICK * 3)
    if now - (SK.lastSnap or 0) >= 0.2 then
        SK.lastSnap = now
        for _, p in ipairs(player.GetHumans()) do SK.SendSnapshot(p) end
    end
    if now - (SK.lastNodes or 0) >= 1 then
        SK.lastNodes = now
        SK.SendNodes()
        SK.SendRealms()
        for _, p in ipairs(player.GetHumans()) do SK.SendState(p) end
    end
end)

-- a returning player gets their banner back
hook.Add("PlayerInitialSpawn", "Stockade_Rejoin", function(ply)
    local M = SK.M
    if not M or L.phase ~= "match" then return end
    local f = SK.FacBySid[ply:SteamID64()]
    local F = f and M.factions[f]
    if F and F.alive and F.kind == "ai" and F.wasHuman then
        F.kind = "human"
        F.brain = nil
    end
end)
