-- Stockade: the map maker, server side. Measuring the ground, raising mountains, growing resources, saving.
SK = SK or {}
local L = SK.Lobby

local function allowed(ply)
    if not SK.Can(ply, "edit") then SK.Notice(ply, "n_no_perm") return false end
    if L.phase ~= "lobby" then SK.Notice(ply, "n_edit_lobby") return false end
    return true
end

-- the ground each map maker is working on, as the server measured it
local ground = {}
hook.Add("PlayerDisconnected", "Stockade_Editor", function(ply) ground[ply] = nil end)

local function sendField(ply, rect, sc)
    SK.SampleField(rect, function(hz, ter, tall, info)
        if not IsValid(ply) then return end
        ground[ply] = {rect = rect, hz = hz, ter = ter, tall = tall, info = info}
        local h = {}
        for i = 1, #hz do h[i] = math.floor(hz[i] - rect.oz + 0.5) end
        local tl, hd = {}, {}
        for i in pairs(tall or {}) do tl[#tl + 1] = i end
        for i, v in pairs(info.head or {}) do hd[#hd + 1] = i hd[#hd + 1] = v end
        SK.SendBig("edit", {op = "field", rect = rect, hz = table.concat(h, ","), ter = table.concat(ter), tall = tl, head = hd, sc = sc}, ply)
    end)
end

-- a fresh grid over that ground, with what the map maker has drawn so far
local function drawnGrid(ply, d)
    local g = ground[ply]
    if not g then return nil end
    local r = g.rect
    local G = SK.NewGrid(r.W, r.H, r.ox, r.oy, r.oz, table.Copy(g.hz), table.Copy(g.ter))
    G.tall = table.Copy(g.tall or {})
    G.sky, G.soft, G.head = g.info.sky, g.info.soft, g.info.head
    for _, i in ipairs(type(d.block) == "table" and d.block or {}) do if G.ter[i] then G.ter[i] = 1 end end
    return G
end

local function validRect(r)
    if type(r) ~= "table" then return nil end
    local W = math.floor(tonumber(r.W) or 0)
    local H = math.floor(tonumber(r.H) or 0)
    if W < 32 or H < 32 or W > SK.Config.maxField or H > SK.Config.maxField then return nil end
    return {ox = math.floor(tonumber(r.ox) or 0), oy = math.floor(tonumber(r.oy) or 0), oz = math.floor(tonumber(r.oz) or 0), W = W, H = H}
end

net.Receive("sk_edit", function(_, ply)
    local op = net.ReadString()
    local len = net.ReadUInt(16)
    local d = len > 0 and util.JSONToTable(net.ReadData(len) or "") or {}
    d = d or {}
    if op == "list" then
        SK.SendBig("edit", {op = "list", list = SK.ListScenarios()}, ply)
        return
    end
    if not allowed(ply) then return end
    if SK.FieldBusy() then SK.Notice(ply, "n_busy") return end
    if op == "open" then
        local sc = d.id and SK.LoadScenario(d.id)
        if sc and sc.field then
            sendField(ply, sc.field, sc)
            return
        end
        local cached = SK.CachedField()
        if cached and cached.v == 2 and not d.fresh then sendField(ply, cached, nil) return end
        SK.Notice(ply, "n_detecting")
        SK.DetectField(4, function(rect)
            if not rect then SK.Notice(ply, "n_no_field") return end
            rect.maxW = math.max(rect.W, rect.H)
            rect.mode = SK.Config.fieldMode
            rect.v = 2
            SK.CacheField(rect)
            sendField(ply, rect, nil)
        end)
    elseif op == "sample" then
        local r = validRect(d.rect)
        if r then sendField(ply, r, nil) end
    elseif op == "here" then
        -- a field centred on where the editor's camera looks
        local W = math.Clamp(math.floor(tonumber(d.W) or 96), 32, SK.Config.maxField)
        local c = Vector(tonumber(d.x) or 0, tonumber(d.y) or 0, tonumber(d.z) or 0)
        local r = {ox = math.floor(c.x - W * SK.CELL / 2), oy = math.floor(c.y - W * SK.CELL / 2), oz = math.floor(c.z), W = W, H = W}
        sendField(ply, r, nil)
    elseif op == "delete" then
        if SK.DeleteScenario(d.id) then
            SK.Notice(ply, "n_deleted")
            if L.scenario == d.id then L.scenario = "random" end
            SK.LobbyChanged()
        end
        SK.SendBig("edit", {op = "list", list = SK.ListScenarios()}, ply)
    end
end)

-- let the land fill itself in: realms, mountains, resources, or all of it at once
SK.BigHandlers = SK.BigHandlers or {}
SK.BigHandlers.edit_grow = function(ply, d)
    if not allowed(ply) then return end
    local G = drawnGrid(ply, d)
    if not G then return end
    local what = d.what
    local rng = SK.Rng(tonumber(d.seed) or os.time() + math.floor(SysTime() * 1000) % 100000)
    local n = math.Clamp(math.floor(tonumber(d.players) or 4), 2, SK.MAX_REALMS)
    local out = {op = "grown"}
    local mt = SK.UnpackMountains(type(d.mt) == "string" and d.mt or "", G.N)
    if what ~= "mountains" and what ~= "all" then SK.ApplyMountains(G, mt) end
    local starts = {}
    for _, s in ipairs(type(d.starts) == "table" and d.starts or {}) do
        local x, y = tonumber(s[1]), tonumber(s[2])
        if x and y then starts[#starts + 1] = {math.floor(x), math.floor(y)} end
    end
    if what == "starts" or what == "all" or #starts < 2 then
        starts = SK.PickStarts(G, n, rng)
        out.starts = starts
    end
    if what == "mountains" or what == "all" then
        mt = SK.RaiseMountains(G, starts, rng, math.Clamp(math.floor(tonumber(d.amount) or 1), 1, 2))
        SK.ApplyMountains(G, mt)
        out.mt = SK.PackMountains(mt, G.N)
    end
    if what == "resources" or what == "all" then
        local flat = {}
        for _, nd in ipairs(SK.GrowResources(G, starts, rng, {density = math.Clamp(tonumber(d.density) or 1, 0.3, 2)})) do
            flat[#flat + 1] = SK.NODE_IDX[nd[1]]
            flat[#flat + 1] = nd[2]
            flat[#flat + 1] = nd[3]
        end
        out.nodes = flat
    end
    SK.SendBig("edit", out, ply)
end

SK.BigHandlers.edit_save = function(ply, d)
    if not allowed(ply) then return end
    local r = validRect(d.field)
    if not r then SK.Notice(ply, "n_bad_scenario") return end
    local name = string.sub(tostring(d.name or ""), 1, 48)
    if name == "" then SK.Notice(ply, "n_need_name") return end
    local starts = {}
    for k, s in ipairs(type(d.starts) == "table" and d.starts or {}) do
        if k > SK.MAX_REALMS then break end
        local x, y = math.floor(tonumber(s[1]) or -1), math.floor(tonumber(s[2]) or -1)
        if x >= 3 and y >= 3 and x < r.W - 3 and y < r.H - 3 then starts[#starts + 1] = {x, y} end
    end
    if #starts < 2 then SK.Notice(ply, "n_need_starts") return end
    local nodes = {}
    local src = type(d.nodes) == "table" and d.nodes or {}
    for k = 1, math.min(#src, 3 * 24000), 3 do
        local t, x, y = math.floor(tonumber(src[k]) or 0), math.floor(tonumber(src[k + 1]) or -1), math.floor(tonumber(src[k + 2]) or -1)
        if SK.NodeList[t] and x >= 0 and y >= 0 and x < r.W and y < r.H then
            nodes[#nodes + 1] = t
            nodes[#nodes + 1] = x
            nodes[#nodes + 1] = y
        end
    end
    local block = {}
    for _, i in ipairs(type(d.block) == "table" and d.block or {}) do
        i = math.floor(tonumber(i) or 0)
        if i >= 1 and i <= r.W * r.H then block[#block + 1] = i end
    end
    local chests = {}
    for k, c in ipairs(type(d.chests) == "table" and d.chests or {}) do
        if k > 60 then break end
        local x, y = math.floor(tonumber(c[1]) or -1), math.floor(tonumber(c[2]) or -1)
        if x >= 0 and y >= 0 and x < r.W and y < r.H then chests[#chests + 1] = {x, y} end
    end
    local mt = SK.PackMountains(SK.UnpackMountains(type(d.mt) == "string" and d.mt or "", r.W * r.H), r.W * r.H)
    -- the rules this map likes to be played with
    local set = {}
    for _, key in ipairs(SK.MAP_RULES) do
        if type(d.set) == "table" and d.set[key] ~= nil then set[key] = d.set[key] end
    end
    local sc = {
        id = d.id and d.id ~= "" and not string.StartWith(d.id, "builtin:") and d.id or name,
        name = name, desc = string.sub(tostring(d.desc or ""), 1, 300), author = SK.Nick(ply),
        field = r, starts = starts, nodes = nodes, block = block, chests = chests, mt = mt, set = set, saved = os.time(),
    }
    local id = SK.SaveScenario(sc)
    SK.Notice(ply, "n_saved_scenario", name)
    SK.SendBig("edit", {op = "saved", id = id, play = d.play and true or nil, list = SK.ListScenarios()}, ply)
    if d.play and SK.CanHost(ply) then SK.UseScenario(id) end
    SK.LobbyChanged()
end
