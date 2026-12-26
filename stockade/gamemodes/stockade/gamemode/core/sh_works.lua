-- Stockade: what is laid on the ground in lines: bridges over water and roads. Pure Lua; both sides plan a line
-- with the same function, so what the player sees before clicking is what the server builds.
SK = SK or {}

local floor, abs, min, max = math.floor, math.abs, math.min, math.max

-- the cells of a line, row by row: "wide" cells across. Diagonals stay joined side by side.
function SK.LineRows(x0, y0, x1, y1, wide, maxLen)
    local rows, seen = {}, {}
    local ox, oy = 0, 1
    if abs(y1 - y0) > abs(x1 - x0) then ox, oy = 1, 0 end
    local from = -floor((wide - 1) / 2)
    for _, c in ipairs(SK.WallLine(x0, y0, x1, y1, maxLen)) do
        local row = {}
        for k = from, from + wide - 1 do
            local x, y = c[1] + ox * k, c[2] + oy * k
            local key = x * 4096 + y
            if not seen[key] then seen[key] = true row[#row + 1] = {x, y} end
        end
        rows[#rows + 1] = row
    end
    return rows
end

SK.BRIDGE_WIDE, SK.ROAD_WIDE = 3, 2

local function bank(G, x, y)
    local i = G:Idx(x, y)
    local t = i and G.ter[i]
    if t and t ~= 1 and t ~= 3 then return G.hz[i] end
end

-- the ground beside a row: the height people step onto the bridge from
local function ashore(G, row, mine)
    local s, n = 0, 0
    for _, c in ipairs(row) do
        for _, d in ipairs({{1, 0}, {-1, 0}, {0, 1}, {0, -1}}) do
            local x, y = c[1] + d[1], c[2] + d[2]
            if not mine[x * 4096 + y] then
                local z = bank(G, x, y)
                if z then s, n = s + z, n + 1 end
            end
        end
    end
    return n > 0 and s / n or nil
end

-- A bridge from one point to another: only over water (and the steep banks beside it), and always joined to the
-- shore or to another bridge. free(i): nothing in the way on that cell. Returns {{x, y, i, z}, ...} in building order.
function SK.BridgePlan(G, x0, y0, x1, y1, free)
    local rows = SK.LineRows(x0, y0, x1, y1, SK.BRIDGE_WIDE, SK.BRIDGE_MAX)
    local mine, need = {}, {}
    for k, row in ipairs(rows) do
        need[k] = {}
        for _, c in ipairs(row) do
            local i = G:Idx(c[1], c[2])
            local t = i and G.ter[i]
            if t == 3 or t == 4 then
                mine[c[1] * 4096 + c[2]] = true
                if not free or free(i) then need[k][#need[k] + 1] = {c[1], c[2], i, wet = t == 3} end
            end
        end
    end
    local out, k = {}, 1
    while k <= #rows do
        if #need[k] == 0 then k = k + 1
        else
            local a, wet = k, false
            while k <= #rows and #need[k] > 0 do
                for _, c in ipairs(need[k]) do wet = wet or c.wet end
                k = k + 1
            end
            local b = k - 1
            local za = ashore(G, need[a], mine)
            local zb = ashore(G, need[b], mine)
            if wet and (za or zb) then
                local z0, z1 = za or zb, zb or za
                local n = b - a + 2
                local step, from, to = 1, a, b
                if not za then step, from, to = -1, b, a end
                for r = from, to, step do
                    local t = (r - a + 1) / n
                    -- a gentle hump, and never awash
                    local z = z0 + (z1 - z0) * t + math.sin(t * math.pi) * min(22, 6 + n)
                    for _, c in ipairs(need[r]) do
                        out[#out + 1] = {c[1], c[2], c[3], floor(max(z, G.hz[c[3]] + (c.wet and 15 or 3)) + 0.5)}
                    end
                end
            end
        end
    end
    return out
end

-- a road: every open cell of the line that has none yet
function SK.RoadPlan(G, x0, y0, x1, y1, free)
    local out = {}
    for _, row in ipairs(SK.LineRows(x0, y0, x1, y1, SK.ROAD_WIDE, 60)) do
        for _, c in ipairs(row) do
            local i = G:Idx(c[1], c[2])
            local t = i and G.ter[i]
            if t and t ~= 1 and t ~= 3 and not G.road[i] and not G.under[i] and (not free or free(i)) then
                out[#out + 1] = {c[1], c[2], i}
            end
        end
    end
    return out
end

function SK.LinePlan(t, G, x0, y0, x1, y1, free)
    if t == "bridge" then return SK.BridgePlan(G, x0, y0, x1, y1, free) end
    return SK.RoadPlan(G, x0, y0, x1, y1, free)
end

-- the deck is down: from now on this cell is ground, at the height of the planks
function SK.DeckOn(G, i, z)
    if G.under[i] then return end
    G.under[i] = {G.ter[i], G.hz[i]}
    G.ter[i], G.hz[i] = 2, z
    G.sea, G.seenCache = nil, nil
end

function SK.DeckOff(G, i)
    local u = G.under[i]
    if not u then return end
    G.under[i] = nil
    G.ter[i], G.hz[i] = u[1], u[2]
    G.sea, G.seenCache = nil, nil
end
