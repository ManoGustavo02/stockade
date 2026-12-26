-- Stockade: the lobby. The banners (eight unless the host lays the table for more), who holds each one,
-- and the match settings.
SK = SK or {}

SK.AI_NAMES = {"Aldmoor", "Brennick", "Calloway", "Dunmere", "Eastwold", "Farrowdale", "Greythorn", "Holloway",
    "Ironvale", "Kestrel Ford", "Larkspur", "Marrowick", "Nettlecombe", "Osterley",
    "Pellbrook", "Rookhurst", "Saltmarsh", "Thistledown", "Umberfell", "Wyndham"}
-- realms for players and rulers for the computer lords (shown on the banner over each keep)
SK.REALMS = {"Ravenmarch", "Stonereach", "Highcairn", "Westerholt", "Ashbourne", "Thornwall", "Valewood", "Oakhaven",
    "Blackmere", "Coldbrook", "Dawnfield", "Elderglen", "Frostholm", "Goldcrest", "Ironhill", "Summerlea"}
SK.AI_LORDS = {"Aldric", "Bertrand", "Cedric", "Edmund", "Godfrey", "Harold", "Leofric", "Osric", "Roland", "Tristan",
    "Wulfric", "Baldwin", "Alaric", "Conrad", "Everard", "Gilbert", "Hugh", "Lambert"}

local L = SK.Lobby or {}
SK.Lobby = L

-- how many banners the table is laid with when nobody changes it
function SK.TableSize()
    return math.Clamp(math.floor(tonumber(SK.Config.realms) or SK.STD_REALMS), 2, SK.Config.maxRealms or SK.MAX_REALMS)
end

local function freshSlots()
    local s = {}
    for k = 1, SK.TableSize() do
        s[k] = {kind = k == 1 and "open" or (k == 2 and "ai" or "closed"), ai = "normal", col = k, team = 0, sid = nil, name = ""}
    end
    return s
end

-- a place whose arms went away with whoever held it
local function bare(s) s.realm, s.em, s.rgb = nil, nil, nil end

-- a colour mixed by hand: not so dark or so pale that nothing shows on it, and not one another realm already flies
local function goodColour(rgb, slot)
    if type(rgb) ~= "table" then return nil end
    local c = {}
    for k = 1, 3 do
        local v = tonumber(rgb[k])
        if not v or v ~= v then return nil end
        c[k] = math.Clamp(math.floor(v), 0, 255)
    end
    local lum = c[1] * 0.3 + c[2] * 0.59 + c[3] * 0.11
    if lum < 26 then for k = 1, 3 do c[k] = math.floor(c[k] + 26 - lum) end end
    if lum > 222 then for k = 1, 3 do c[k] = math.floor(c[k] * 222 / lum) end end
    for _, o in ipairs(L.slots) do
        if o ~= slot and (o.kind == "human" or o.kind == "ai") then
            local d = o.rgb or SK.COLORS[o.col]
            if d and math.abs(d[1] - c[1]) + math.abs(d[2] - c[2]) + math.abs(d[3] - c[3]) < 48 then return nil, "taken" end
        end
    end
    return c
end

function SK.ResetLobby(keepSlots)
    L.phase = "lobby"
    if not keepSlots or not L.slots then L.slots = freshSlots() end
    L.set = L.set or table.Copy(SK.Config.matchDefaults)
    L.scenario = L.scenario or "random"
    L.status = ""
    L.paused = false
    -- humans who left while away lose their seat
    for _, s in ipairs(L.slots) do
        if s.kind == "human" and not SK.PlayerBySid(s.sid) then s.kind, s.sid, s.name = "open", nil, "" bare(s) end
        s.fac = nil
    end
    for k, s in ipairs(L.slots) do
        if s.kind == "ai" and (s.name or "") == "" then s.name = SK.AINameFor(k) end
    end
end

function SK.AINameFor(k)
    local used = {}
    for _, s in ipairs(L.slots or {}) do if s.kind == "ai" then used[s.name or ""] = true end end
    for j = 0, #SK.AI_NAMES - 1 do
        local n = SK.AI_NAMES[(k + j * 5 - 1) % #SK.AI_NAMES + 1]
        if not used[n] then return n end
    end
    return "Lord " .. k
end

function SK.PlayerBySid(sid)
    if not sid then return nil end
    for _, p in ipairs(player.GetHumans()) do
        if p:SteamID64() == sid then return p end
    end
    return nil
end

function SK.SlotOf(ply)
    local sid = ply:SteamID64()
    for k, s in ipairs(L.slots or {}) do
        if s.kind == "human" and s.sid == sid then return k, s end
    end
    return nil
end

-- the player may run the lobby: permission, or nobody with permission is around
function SK.CanHost(ply)
    if SK.Can(ply, "host") then return true end
    if not SK.Config.openHost then return false end
    for _, p in ipairs(player.GetHumans()) do
        if p ~= ply and SK.Can(p, "host") then return false end
    end
    return true
end

local function aiName(k) return SK.AINameFor(k) end

-- Lay the table for n realms. New places come open, each in a colour nobody flies; when places go, the
-- closed ones go first, then the computers, then the empty ones. A player is never sent away.
function SK.SetTable(n)
    n = math.Clamp(math.floor(n), 2, SK.Config.maxRealms or SK.MAX_REALMS)
    local S = L.slots
    while #S < n do
        local used = {}
        for _, s in ipairs(S) do used[s.col] = true end
        local col = 1
        for c = 1, #SK.COLORS do if not used[c] then col = c break end end
        S[#S + 1] = {kind = "open", ai = "normal", col = col, team = 0, sid = nil, name = ""}
    end
    for _, kind in ipairs({"closed", "ai", "open"}) do
        for k = #S, 1, -1 do
            if #S > n and S[k].kind == kind then table.remove(S, k) end
        end
    end
    return #S
end

---------------------------------------------------------------- broadcasting

function SK.LobbyState(ply)
    local slots = {}
    for k, s in ipairs(L.slots) do
        local name = s.name
        if s.kind == "human" then
            local p = SK.PlayerBySid(s.sid)
            name = IsValid(p) and SK.Nick(p) or s.name
        end
        slots[k] = {realm = s.realm, em = s.em, rgb = s.rgb, kind = s.kind, ai = s.ai, col = s.col, team = s.team, sid = s.sid or "", name = name or "", fac = s.fac or 0}
    end
    local t = {
        phase = L.phase, slots = slots, set = L.set, scenario = L.scenario, status = L.status or "",
        scenarios = L.scenarioList or {}, map = game.GetMap(), paused = L.paused or false,
        cfg = {walkMode = SK.Config.walkMode, tags = SK.Config.tags, openHost = SK.Config.openHost, maxRealms = SK.Config.maxRealms or SK.MAX_REALMS},
    }
    if IsValid(ply) then
        t.you = {host = SK.CanHost(ply), trueHost = SK.Can(ply, "host"), edit = SK.Can(ply, "edit"), settings = SK.Can(ply, "settings"),
            sid = ply:SteamID64()}
    end
    return t
end

function SK.BroadcastLobby()
    L.scenarioList = SK.ListScenarios()
    for _, p in ipairs(player.GetHumans()) do
        local json = util.Compress(util.TableToJSON(SK.LobbyState(p)))
        net.Start("sk_lobby")
        net.WriteUInt(#json, 16)
        net.WriteData(json, #json)
        net.Send(p)
    end
end

local pending = false
function SK.LobbyChanged()
    if pending then return end
    pending = true
    timer.Simple(0.05, function()
        pending = false
        SK.BroadcastLobby()
    end)
end

function SK.Notice(who, key, ...)
    net.Start("sk_notice")
    net.WriteString(key)
    local args = {...}
    net.WriteUInt(#args, 4)
    for _, a in ipairs(args) do net.WriteString(tostring(a)) end
    if who then net.Send(who) else net.Broadcast() end
end

---------------------------------------------------------------- actions

local SET_RULES = {
    startRes = {low = true, standard = true, high = true},
    victory = {conquest = true, keep = true, king = true, dom = true, time = true, colony = true},
}

local function applySetting(key, v)
    local set = L.set
    if SET_RULES[key] then
        if SET_RULES[key][v] then set[key] = v end
    elseif key == "popCap" then
        set.popCap = math.Clamp(math.floor(tonumber(v) or 200), 50, 400)
    elseif key == "towers" then
        set.towers = math.Clamp(math.floor(tonumber(v) or 12), 0, 40)
    elseif key == "speed" then
        local n = tonumber(v) or 1
        if n == 1 or n == 1.5 or n == 2 then set.speed = n end
    elseif key == "peace" then
        set.peace = math.Clamp(math.floor(tonumber(v) or 0), 0, 30)
    elseif key == "voice" then
        if v == "all" or v == "allies" then set.voice = v end
    elseif key == "water" then
        set.water = math.Clamp(math.floor(tonumber(v) or 1), 0, 2)
    elseif key == "mountains" then
        set.mountains = math.Clamp(math.floor(tonumber(v) or 1), 0, 2)
    elseif key == "resources" or key == "wild" or key == "pace" then
        set[key] = math.Clamp(math.floor(tonumber(v) or 1), 0, 2)
    elseif key == "minutes" then
        set.minutes = math.Clamp(math.floor(tonumber(v) or 30), 10, 90)
    elseif key == "fog" or key == "refog" or key == "reveal" or key == "chests" or key == "villages" or key == "night"
        or key == "missions" or key == "autodef" or key == "caravans" then
        set[key] = v and true or false
    elseif key == "seed" then
        set.seed = math.Clamp(math.floor(tonumber(v) or 0), 0, 999999)
    end
end

-- play on a drawn map; it brings its own rules along
function SK.UseScenario(id)
    if L.phase ~= "lobby" then return false end
    if not id or id == "random" then L.scenario = "random" return true end
    local sc = SK.LoadScenario(id)
    if not sc then return false end
    L.scenario = id
    -- a map drawn for more realms lays the table for all of them
    if #(sc.starts or {}) > #L.slots then SK.SetTable(#sc.starts) end
    if type(sc.set) == "table" then
        for _, key in ipairs(SK.MAP_RULES) do if sc.set[key] ~= nil then applySetting(key, sc.set[key]) end end
    end
    return true
end

local A = {}

function A.join(ply, d)
    if L.phase ~= "lobby" then return end
    local k = tonumber(d.slot)
    local s = k and L.slots[k]
    if not s or s.kind ~= "open" then return end
    local old = SK.SlotOf(ply)
    if old then local o = L.slots[old] o.kind, o.sid, o.name = "open", nil, "" bare(o) end
    bare(s)
    s.kind, s.sid, s.name = "human", ply:SteamID64(), SK.Nick(ply)
end

function A.leave(ply)
    if L.phase ~= "lobby" then return end
    local k = SK.SlotOf(ply)
    if k then local s = L.slots[k] s.kind, s.sid, s.name = "open", nil, "" bare(s) end
end

function A.slot(ply, d)
    if L.phase ~= "lobby" then return end
    local k = tonumber(d.slot)
    local s = k and L.slots[k]
    if not s then return end
    local host = SK.CanHost(ply)
    local mine = s.kind == "human" and s.sid == ply:SteamID64()
    if not host and not mine then return end
    if type(d.realm) == "string" then
        local n = string.Trim((string.gsub(SK.CleanName(string.sub(d.realm, 1, 120)), "[%c\"<>]", "")))
        if utf8.len(n) and utf8.len(n) > 24 then n = utf8.sub(n, 1, 24) end
        s.realm = n ~= "" and n or nil
    end
    if tonumber(d.em) then
        local e = math.floor(tonumber(d.em))
        s.em = e >= 1 and e <= #SK.COLORS and e or nil
    end
    if d.rgb == false then s.rgb = nil
    elseif d.rgb then
        local c, why = goodColour(d.rgb, s)
        if c then s.rgb = c elseif why then SK.Notice(ply, "n_cant_colour") end
    end
    if d.col and tonumber(d.col) then
        local c = math.Clamp(math.floor(tonumber(d.col)), 1, #SK.COLORS)
        -- swap with whoever has that colour
        for _, o in ipairs(L.slots) do if o ~= s and o.col == c then o.col = s.col end end
        s.col = c
    end
    if d.team and tonumber(d.team) then s.team = math.Clamp(math.floor(tonumber(d.team)), 0, SK.MAX_REALMS / 2) end
    if host and d.kind then
        if d.kind == "ai" or d.kind == "open" or d.kind == "closed" then
            if s.kind == "human" and s.sid ~= ply:SteamID64() then
                local p = SK.PlayerBySid(s.sid)
                if IsValid(p) then SK.Notice(p, "n_kicked_slot") end
            end
            if s.kind ~= d.kind then bare(s) end
            s.kind = d.kind
            s.sid = nil
            s.name = d.kind == "ai" and aiName(k) or ""
        end
    end
    if host and d.ai and SK.AIParams[d.ai] then s.ai = d.ai end
end

function A.set(ply, d)
    if L.phase ~= "lobby" or not SK.CanHost(ply) then return end
    if type(d.key) == "string" then applySetting(d.key, d.value) end
end

function A.realms(ply, d)
    if L.phase ~= "lobby" or not SK.CanHost(ply) then return end
    local n = tonumber(d.n)
    if not n or n ~= n then return end
    -- more than the usual eight is for those who really hold the permission
    if n > SK.STD_REALMS and not SK.Can(ply, "host") then SK.Notice(ply, "n_no_perm") return end
    local got = SK.SetTable(n)
    if SK.Can(ply, "host") and SK.Config.realms ~= got then
        SK.Config.realms = got
        SK.SaveConfig()
    end
end

function A.scenario(ply, d)
    if L.phase ~= "lobby" or not SK.CanHost(ply) then return end
    SK.UseScenario(d.id)
end

function A.start(ply)
    if L.phase ~= "lobby" or not SK.CanHost(ply) then return end
    local n = 0
    for _, s in ipairs(L.slots) do if s.kind == "human" or s.kind == "ai" then n = n + 1 end end
    if n < 2 then SK.Notice(ply, "n_need_two") return end
    SK.StartMatch(ply)
end

function A.stop(ply)
    if L.phase == "lobby" or not SK.CanHost(ply) then return end
    SK.EndMatch("host")
end

function A.pause(ply)
    if L.phase ~= "match" or not SK.CanHost(ply) then return end
    L.paused = not L.paused
    SK.Notice(nil, L.paused and "n_paused" or "n_resumed", SK.Nick(ply))
end

function A.resign(ply)
    if L.phase ~= "match" or not SK.M then return end
    local f = SK.FactionOf(ply)
    local F = f and SK.M.factions[f]
    if F and F.alive then
        F.resigned = true
        SK.Notice(nil, "n_resigned", SK.Nick(ply))
    end
end

function A.hello(ply)
    SK.BroadcastLobby()
    if (L.phase == "match" or L.phase == "results") and SK.M then SK.SendInit(ply) end
    if L.phase == "results" and SK.Results then SK.SendBig("end", SK.Results, ply) end
end

function A.back(ply)
    if L.phase == "results" and SK.CanHost(ply) then SK.ResetLobby(true) SK.LobbyChanged() end
end

function A.fillai(ply)
    if L.phase ~= "lobby" or not SK.CanHost(ply) then return end
    for k, s in ipairs(L.slots) do
        if s.kind == "closed" or s.kind == "open" then s.kind, s.name, s.sid = "ai", aiName(k), nil bare(s) end
    end
end

local rate = {}
net.Receive("sk_lobbyact", function(_, ply)
    if not IsValid(ply) then return end
    local now = SysTime()
    rate[ply] = rate[ply] or {t = now, n = 0}
    local r = rate[ply]
    if now - r.t > 1 then r.t, r.n = now, 0 end
    r.n = r.n + 1
    if r.n > 20 then return end
    local act = net.ReadString()
    local len = net.ReadUInt(16)
    local d = len > 0 and util.JSONToTable(net.ReadData(len)) or {}
    local fn = A[act]
    if fn then
        fn(ply, d or {})
        SK.LobbyChanged()
    end
end)

hook.Add("PlayerDisconnected", "Stockade_Lobby", function(ply)
    if not L.slots then return end
    local k, s = SK.SlotOf(ply)
    if s and L.phase == "lobby" then s.kind, s.sid, s.name = "open", nil, "" bare(s) end
    SK.LobbyChanged()
end)

hook.Add("Initialize", "Stockade_Lobby", function() SK.ResetLobby() end)
if not L.phase then SK.ResetLobby() end
