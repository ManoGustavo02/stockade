-- Stockade: what the server remembers (data/stockade/).
SK = SK or {}

local DIR = "stockade"
file.CreateDir(DIR)
file.CreateDir(DIR .. "/scenarios")
file.CreateDir(DIR .. "/fields")

SK.ConfigDefaults = {
    ranks = {host = "admin", edit = "admin", settings = "superadmin"},
    openHost = false,       -- true: when nobody with the host permission is on, anyone may host
    realms = 8,             -- banners at the table; whoever hosts may change it there
    maxRealms = 16,         -- the most a host may ask for
    aiTakeover = true,      -- a player who leaves is replaced by a computer lord
    walkMode = true,        -- commanders may walk the field in first person
    tags = "auto",          -- names over heads: "auto" steps aside for another addon's tags, "on", "off"
    maxField = 360,         -- largest field side, in cells
    fieldMode = "whole",    -- "whole": the field covers the whole map; "open": the biggest open square only
    matchDefaults = SK.DefaultSettings(),
    autoReturn = 90,        -- seconds on the results screen before the lobby comes back
}

local function merge(dst, src)
    for k, v in pairs(src) do
        if type(v) == "table" and type(dst[k]) == "table" then merge(dst[k], v)
        elseif dst[k] == nil then dst[k] = v end
    end
    return dst
end

function SK.LoadConfig()
    local raw = file.Read(DIR .. "/settings.json", "DATA")
    local t = raw and util.JSONToTable(raw) or {}
    -- settings written before the field learned to cover the largest maps
    if raw and not t.v then t.maxField = nil end
    -- and before plain players stopped hosting on their own
    if raw and (t.v or 1) < 3 then t.openHost = nil end
    -- 1.4.0: more towers, more people and a little more land. Only what was never touched moves to the new measure
    if raw and (t.v or 1) < 4 then
        if t.maxField == 320 then t.maxField = nil end
        local m = t.matchDefaults
        if type(m) == "table" then
            if m.towers == 8 then m.towers = nil end
            if m.popCap == 150 then m.popCap = nil end
        end
    end
    t.v = 4
    SK.Config = merge(t, table.Copy(SK.ConfigDefaults))
    -- sanity
    for k, v in pairs(SK.Config.ranks) do
        if not SK.RankLevels[v] then SK.Config.ranks[k] = SK.ConfigDefaults.ranks[k] end
    end
    SK.Config.maxField = math.Clamp(math.floor(tonumber(SK.Config.maxField) or 360), 48, SK.MAX_FIELD)
    SK.Config.maxRealms = math.Clamp(math.floor(tonumber(SK.Config.maxRealms) or SK.MAX_REALMS), 2, SK.MAX_REALMS)
    SK.Config.realms = math.Clamp(math.floor(tonumber(SK.Config.realms) or SK.STD_REALMS), 2, SK.Config.maxRealms)
    if SK.Config.tags ~= "on" and SK.Config.tags ~= "off" then SK.Config.tags = "auto" end
    if SK.Config.fieldMode ~= "open" then SK.Config.fieldMode = "whole" end
end

function SK.SaveConfig()
    file.Write(DIR .. "/settings.json", util.TableToJSON(SK.Config, true))
end

SK.LoadConfig()

---------------------------------------------------------------- scenarios

local function mapDir()
    local d = DIR .. "/scenarios/" .. game.GetMap()
    file.CreateDir(d)
    return d
end

local function safeId(s)
    s = string.lower(tostring(s or ""))
    s = s:gsub("[^%w_%-]", "_"):sub(1, 40)
    if s == "" then s = "scenario" end
    return s
end
SK.SafeId = safeId

-- a tiny drawing of a map for the war table: one letter per square of a 40 x 40 sheet
-- . ground, m mountain, t trees, s stone, i iron, b berries, 1-9 and A-G realms
function SK.MapThumb(sc)
    local f = sc.field
    if not f then return "" end
    local n = 40
    local big = math.max(f.W, f.H)
    local grid = {}
    for k = 1, n * n do grid[k] = "." end
    local function put(x, y, c)
        local px = math.floor((x + (big - f.W) / 2) / big * n)
        local py = math.floor((y + (big - f.H) / 2) / big * n)
        if px >= 0 and py >= 0 and px < n and py < n then grid[py * n + px + 1] = c end
    end
    for y = 0, n - 1 do
        for x = 0, n - 1 do
            local cx, cy = (x + 0.5) / n * big - (big - f.W) / 2, (y + 0.5) / n * big - (big - f.H) / 2
            if cx < 0 or cy < 0 or cx >= f.W or cy >= f.H then grid[y * n + x + 1] = "_" end
        end
    end
    local N = f.W * f.H
    for i, v in pairs(SK.UnpackMountains(sc.mt or "", N)) do
        if v > SK.ROCK_MAX then put((i - 1) % f.W, math.floor((i - 1) / f.W), "m") end
    end
    local L = {"t", "s", "i", "b", "g"}
    local nodes = sc.nodes or {}
    for k = 1, #nodes, 3 do put(nodes[k + 1], nodes[k + 2], L[nodes[k]] or "t") end
    for k, s in ipairs(sc.starts or {}) do put(s[1], s[2], SK.RealmMark(k)) end
    return table.concat(grid)
end

-- scenarios saved for this map, plus the ones that ship with the gamemode
local listed
function SK.ForgetList() listed = nil end
function SK.ListScenarios()
    if listed then return listed end
    local out = {}
    local files = file.Find(mapDir() .. "/*.json", "DATA")
    for _, f in ipairs(files or {}) do
        local sc = SK.LoadScenario(f:gsub("%.json$", ""))
        if sc then
            out[#out + 1] = {id = sc.id, name = sc.name, desc = sc.desc or "", players = #(sc.starts or {}),
                size = sc.field and sc.field.W or 0, size2 = sc.field and sc.field.H or 0, author = sc.author or "", thumb = SK.MapThumb(sc), builtin = false}
        end
    end
    -- built-in scenarios (data_static/stockade/<map>/*.txt)
    local sfiles = file.Find("data_static/stockade/" .. game.GetMap() .. "/*.txt", "GAME")
    for _, f in ipairs(sfiles or {}) do
        local raw = file.Read("data_static/stockade/" .. game.GetMap() .. "/" .. f, "GAME")
        local sc = raw and util.JSONToTable(raw)
        if sc and sc.id then
            out[#out + 1] = {id = "builtin:" .. sc.id, name = sc.name, desc = sc.desc or "", players = #(sc.starts or {}),
                size = sc.field and sc.field.W or 0, size2 = sc.field and sc.field.H or 0, author = sc.author or "", thumb = SK.MapThumb(sc), builtin = true}
        end
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    listed = out
    return out
end

function SK.LoadScenario(id)
    if not id then return nil end
    if string.StartWith(id, "builtin:") then
        local raw = file.Read("data_static/stockade/" .. game.GetMap() .. "/" .. id:sub(9) .. ".txt", "GAME")
        local sc = raw and util.JSONToTable(raw)
        if sc then sc.id = id end
        return sc
    end
    local raw = file.Read(mapDir() .. "/" .. safeId(id) .. ".json", "DATA")
    local sc = raw and util.JSONToTable(raw)
    if sc then sc.id = safeId(id) end
    return sc
end

function SK.SaveScenario(sc)
    sc.id = safeId(sc.id or sc.name)
    sc.map = game.GetMap()
    file.Write(mapDir() .. "/" .. sc.id .. ".json", util.TableToJSON(sc))
    SK.ForgetList()
    return sc.id
end

function SK.DeleteScenario(id)
    if not id or string.StartWith(id, "builtin:") then return false end
    local p = mapDir() .. "/" .. safeId(id) .. ".json"
    if file.Exists(p, "DATA") then file.Delete(p) SK.ForgetList() return true end
    return false
end

---------------------------------------------------------------- auto field cache

function SK.CachedField()
    local raw = file.Read(DIR .. "/fields/" .. game.GetMap() .. ".json", "DATA")
    return raw and util.JSONToTable(raw)
end

function SK.CacheField(rect)
    file.Write(DIR .. "/fields/" .. game.GetMap() .. ".json", util.TableToJSON(rect))
end

function SK.ForgetField()
    local p = DIR .. "/fields/" .. game.GetMap() .. ".json"
    if file.Exists(p, "DATA") then file.Delete(p) end
end
