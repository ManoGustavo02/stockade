-- Stockade: the map maker. The real map is the canvas: raise mountains over it, plant woods and quarries,
-- decide where every realm begins, hide chests, set the rules, and play a match on it right away.
SK = SK or {}
SK.Editor = SK.Editor or {}
local E = SK.Editor
local UI = SK.UI
local S = UI.S
local A = SK.A
local Cam = SK.Cam
local T = function(...) return SK.T(...) end
local floor, min, max, abs, sqrt = math.floor, math.min, math.max, math.abs, math.sqrt

E.open = false
E.tool = E.tool or "mountain"
E.brush = E.brush or 5
E.peak = E.peak or 30
E.mirror = E.mirror or 0
E.players = E.players or 4
E.density = E.density or 1
E.amount = E.amount or 1

-- tool, icon, works while held
local GROUPS = {
    {"e_g_land", {{"mountain", "i_mountain"}, {"lower", "i_lower"}, {"smooth", "i_smooth"}, {"boulder", "i_boulder"}, {"block", "i_lock"}}},
    {"e_g_riches", {{"tree", "i_wood"}, {"stone", "i_stone"}, {"iron", "i_iron"}, {"berries", "i_food"}, {"gold", "i_gold"}, {"chest", "i_chest"}}},
    {"e_g_realms", {{"start", "i_home"}, {"erase", "i_delete"}}},
}
local SIZES = {{1, "1"}, {2, "3"}, {3, "5"}, {5, "9"}, {7, "13"}, {10, "19"}, {14, "27"}}
local CHUNK = 16
local NODE = {tree = true, stone = true, iron = true, gold = true, berries = true}

---------------------------------------------------------------- talking to the server

local function send(op, data)
    local json = data and util.TableToJSON(data) or ""
    net.Start("sk_edit")
    net.WriteString(op)
    net.WriteUInt(#json, 16)
    if #json > 0 then net.WriteData(json, #json) end
    net.SendToServer()
end

---------------------------------------------------------------- the drawing and its history

-- E.nodes: cell -> kind of resource    E.high: cell -> height of the rock, in fractions of a step
-- E.rocks: cell -> boulder size        E.block: cells nobody may enter
-- E.starts, E.chests: lists of {x, y}
local LAYERS = {"nodes", "high", "rocks", "block"}
local stroke            -- what this stroke has changed so far: layer -> cell -> value before it
local undo, redo = {}, {}

local function chunkKey(x, y) return floor(x / CHUNK) + floor(y / CHUNK) * 1000 end

-- a cell changed: the models and the rock around it are made again
local function touched(layer, i)
    local x, y = E.G:XY(i)
    if layer == "nodes" then E.natDirty[chunkKey(x, y)] = true
    elseif layer == "block" then E.overlayDirty = true
    else
        local h = E.high[i]
        local v = h and h >= SK.ROCK_MAX + 1 and min(SK.MT_MAX, floor(h)) or E.rocks[i]
        if E.G.mt[i] ~= v then
            E.G.mt[i] = v
            E.hills:Touch(x, y)
        end
    end
end

local function put(layer, i, v)
    local t = E[layer]
    if t[i] == v then return end
    if stroke then
        local s = stroke[layer]
        if s[i] == nil then
            local was = t[i]
            if was == nil then was = false end      -- false remembers that there was nothing here
            s[i] = was
        end
    end
    t[i] = v
    touched(layer, i)
end

local function copyList(l)
    local o = {}
    for k, s in ipairs(l) do o[k] = {s[1], s[2]} end
    return o
end

local function begin()
    stroke = {starts = copyList(E.starts), chests = copyList(E.chests)}
    for _, l in ipairs(LAYERS) do stroke[l] = {} end
end

local function commit()
    if not stroke then return end
    local any = #stroke.starts ~= #E.starts or #stroke.chests ~= #E.chests
    for _, l in ipairs(LAYERS) do if next(stroke[l]) ~= nil then any = true end end
    for k, s in ipairs(stroke.starts) do local n = E.starts[k] if n and (n[1] ~= s[1] or n[2] ~= s[2]) then any = true end end
    if any then
        undo[#undo + 1] = stroke
        if #undo > 60 then table.remove(undo, 1) end
        redo = {}
        E.checkAt = RealTime() + 0.4
    end
    stroke = nil
end

-- swap a remembered stroke with what is there now, and keep what was there for the way back
local function swap(from, to)
    local s = table.remove(from)
    if not s then SK.Snd.Play("deny", 0.5) return end
    local back = {starts = E.starts, chests = E.chests}
    for _, l in ipairs(LAYERS) do
        back[l] = {}
        for i, v in pairs(s[l]) do
            local now = E[l][i]
            if now == nil then now = false end
            back[l][i] = now
            E[l][i] = v ~= false and v or nil
        end
        for i in pairs(s[l]) do touched(l, i) end
    end
    E.starts, E.chests = s.starts, s.chests
    to[#to + 1] = back
    E.checkAt = RealTime() + 0.4
    SK.Snd.Play("click", 0.6)
end
function E.Undo() swap(undo, redo) end
function E.Redo() swap(redo, undo) end

local function loadField(d)
    if E.G then E.Close() end
    local r = d.rect
    local Wd, Ht = r.W, r.H
    local hz, ter = {}, {}
    local k = 1
    for v in string.gmatch(d.hz or "", "-?%d+") do hz[k] = r.oz + tonumber(v) k = k + 1 end
    for i = 1, Wd * Ht do
        hz[i] = hz[i] or r.oz
        ter[i] = tonumber(string.sub(d.ter or "", i, i)) or 0
    end
    local G = SK.NewGrid(Wd, Ht, r.ox, r.oy, r.oz, hz, ter)
    G.tall, G.mt, G.head = {}, {}, {}
    for _, i in ipairs(d.tall or {}) do G.tall[i] = true end
    for j = 1, #(d.head or {}), 2 do G.head[d.head[j]] = d.head[j + 1] end
    E.G = G
    E.rect = {ox = r.ox, oy = r.oy, oz = r.oz, W = Wd, H = Ht}
    E.nodes, E.high, E.rocks, E.block, E.starts, E.chests = {}, {}, {}, {}, {}, {}
    E.natChunks, E.natDirty = {}, {}
    E.name, E.desc, E.id = "", "", nil
    E.set = {}
    undo, redo, stroke = {}, {}, nil
    local sc = d.sc
    if sc then
        E.name, E.desc, E.id = sc.name or "", sc.desc or "", sc.id
        for _, s in ipairs(sc.starts or {}) do E.starts[#E.starts + 1] = {s[1], s[2]} end
        for _, c in ipairs(sc.chests or {}) do E.chests[#E.chests + 1] = {c[1], c[2]} end
        local nl = sc.nodes or {}
        for j = 1, #nl, 3 do
            local i = G:Idx(nl[j + 1], nl[j + 2])
            if i and SK.NodeList[nl[j]] then E.nodes[i] = SK.NodeList[nl[j]] end
        end
        for _, i in ipairs(sc.block or {}) do E.block[i] = true end
        E.TakeMountains(sc.mt)
        if type(sc.set) == "table" then E.set = sc.set end
    end
    E.hills = SK.Mountains.New(G)
    for cy = 0, math.ceil(Ht / CHUNK) - 1 do
        for cx = 0, math.ceil(Wd / CHUNK) - 1 do E.natDirty[cx + cy * 1000] = true end
    end
    E.overlayDirty = true
    E.terMesh = nil
    E.open = true
    E.checkAt = RealTime() + 0.6
    Cam.LookAtCell(Wd / 2, Ht / 2, true)
    Cam.wantDist = min(Cam.MAX, max(1600, Wd * SK.CELL * 0.4))
    E.BuildUI()
    for f in pairs(UI.open) do if IsValid(f) then f:Close() end end
end

-- packed mountains into the layers of the drawing
function E.TakeMountains(packed)
    E.high, E.rocks, E.G.mt = {}, {}, {}
    for i, v in pairs(SK.UnpackMountains(packed or "", E.G.N)) do
        if v > SK.ROCK_MAX then E.high[i] = v else E.rocks[i] = v end
        E.G.mt[i] = v
    end
end

---------------------------------------------------------------- painting

local function cellsInBrush(cx, cy, r)
    local out = {}
    if r <= 1 then
        local i = E.G:Idx(cx, cy)
        if i then out[1] = {i, 1} end
        return out
    end
    for y = cy - r + 1, cy + r - 1 do
        for x = cx - r + 1, cx + r - 1 do
            local d = sqrt((x - cx) ^ 2 + (y - cy) ^ 2) / (r - 0.3)
            if d <= 1 then
                local i = E.G:Idx(x, y)
                if i then out[#out + 1] = {i, d} end
            end
        end
    end
    return out
end

-- the same spot seen in the mirrors that are switched on
local function mirrored(x, y)
    local G, m = E.G, E.mirror
    local l = {{x, y}}
    if m == 1 or m == 3 then l[#l + 1] = {G.W - 1 - x, y} end
    if m == 2 or m == 3 then l[#l + 1] = {x, G.H - 1 - y} end
    if m == 3 or m == 4 then l[#l + 1] = {G.W - 1 - x, G.H - 1 - y} end
    return l
end

local function nearIn(list, x, y, d)
    for k, s in ipairs(list) do if (s[1] - x) ^ 2 + (s[2] - y) ^ 2 <= d * d then return k end end
end

local function keepClear(x, y)
    for _, s in ipairs(E.starts) do if (x - s[1]) ^ 2 + (y - s[2]) ^ 2 < 49 then return true end end
    return false
end

local function placeStart(x, y)
    local G = E.G
    if x < 6 or y < 6 or x >= G.W - 6 or y >= G.H - 6 then SK.Snd.Play("deny") return end
    if #E.starts >= SK.MAX_REALMS then SK.Toast(T("e_max_starts"), "bad") SK.Snd.Play("deny") return end
    if nearIn(E.starts, x, y, 18) then SK.Toast(T("e_starts_close"), "bad") SK.Snd.Play("deny") return end
    if not G:AreaFree(x - 3, y - 3, 6, 6, nil, 34) then SK.Toast(T("e_start_bad"), "bad") SK.Snd.Play("deny") return end
    E.starts[#E.starts + 1] = {x, y}
    -- the ground around a keep stays clear
    for _, c in ipairs(cellsInBrush(x, y, 8)) do
        for _, l in ipairs(LAYERS) do put(l, c[1], nil) end
    end
    SK.Snd.Play("place")
end

local function paint(gx, gy, erase, dt)
    local G = E.G
    local tool = erase and "erase" or E.tool
    for _, m in ipairs(mirrored(floor(gx), floor(gy))) do
        local x, y = m[1], m[2]
        if E.tool == "start" or E.tool == "chest" then
            -- single things: one click, one of them
            if not E.single then
                local list = E.tool == "start" and E.starts or E.chests
                if erase then
                    local k = nearIn(list, x, y, E.tool == "start" and 5 or 2)
                    if k then table.remove(list, k) SK.Snd.Play("click") end
                elseif E.tool == "start" then placeStart(x, y)
                else
                    local i = G:Idx(x, y)
                    if i and G.ter[i] == 0 and not G.mt[i] and not E.block[i] and not nearIn(list, x, y, 2) and #list < 60 then
                        put("nodes", i, nil)
                        list[#list + 1] = {x, y}
                        SK.Snd.Play("place", 0.7)
                    else SK.Snd.Play("deny", 0.5) end
                end
            end
        else
            for _, c in ipairs(cellsInBrush(x, y, E.brush)) do
                local i, d = c[1], c[2]
                local cx, cy = G:XY(i)
                if tool == "erase" then
                    for _, l in ipairs(LAYERS) do put(l, i, nil) end
                    local k = nearIn(E.chests, cx, cy, 0.5)
                    if k then table.remove(E.chests, k) end
                elseif tool == "mountain" then
                    -- the longer it is held the higher it climbs, full in the middle and gentle at the rim
                    if G.ter[i] ~= 3 and not keepClear(cx, cy) then
                        local fall = E.brush <= 1 and 1 or (1 - d * d) ^ 1.3
                        local top = SK.ROCK_MAX + 1 + (E.peak - SK.ROCK_MAX) * max(0.06, fall) * (0.86 + A.Hash(cx, cy, 12) * 0.2)
                        local h = E.high[i] or SK.ROCK_MAX
                        if h < top then
                            put("high", i, min(top, h + dt * (14 + E.peak * 0.9) * (0.35 + fall * 0.65)))
                            put("nodes", i, nil)
                            put("rocks", i, nil)
                        end
                    end
                elseif tool == "lower" then
                    local h = E.high[i]
                    if h then
                        h = h - dt * 46 * (1.1 - d * 0.7)
                        put("high", i, h > SK.ROCK_MAX + 1 and h or nil)
                    end
                elseif tool == "smooth" then
                    local h = E.high[i]
                    if h then
                        local s, n = 0, 0
                        for dy = -1, 1 do
                            for dx = -1, 1 do
                                local j = G:Idx(cx + dx, cy + dy)
                                if j then s = s + (E.high[j] or 2) n = n + 1 end
                            end
                        end
                        h = h + (s / n - h) * min(1, dt * 7)
                        put("high", i, h > SK.ROCK_MAX + 0.6 and max(h, SK.ROCK_MAX + 1) or nil)
                    end
                elseif tool == "boulder" then
                    if G.ter[i] ~= 3 and G.ter[i] ~= 1 and not E.high[i] and not keepClear(cx, cy) and (E.brush == 1 or A.Hash(cx, cy, 13) < 0.14) then
                        put("rocks", i, 1 + floor(A.Hash(cx, cy, 14) * 3))
                        put("nodes", i, nil)
                    end
                elseif tool == "block" then
                    put("block", i, true)
                    put("nodes", i, nil)
                elseif NODE[tool] and G.ter[i] == 0 and not E.block[i] and not G.mt[i] and not keepClear(cx, cy) then
                    -- a brush of trees leaves gaps, like a real wood; stone comes in loose veins
                    local fill = tool == "tree" and 0.82 or 0.5
                    if E.brush == 1 or A.Hash(cx, cy, 15) < fill * (1.15 - d * 0.4) then put("nodes", i, tool) end
                end
            end
        end
    end
    if E.tool == "start" or E.tool == "chest" then E.single = true end
end

function E.Press(mx, my, mc)
    if not E.G then return end
    if mc == MOUSE_MIDDLE then
        SK.Input.dragCam = {mx, my}
        return
    end
    local gx, gy = Cam.Pick(mx, my)
    if not gx then return end
    begin()
    E.painting, E.single = mc, false
    paint(gx, gy, mc == MOUSE_RIGHT, 0.1)
end

function E.Release(mc)
    if mc == MOUSE_MIDDLE then SK.Input.dragCam = nil return end
    if E.painting then commit() end
    E.painting = nil
end

function E.Escape()
    local f = UI.AnyOpen()
    if f then f:Close() return true end
    return false
end

-- shift and the wheel change the brush instead of the zoom
function E.Wheel(delta)
    if not input.IsKeyDown(KEY_LSHIFT) then return false end
    local at = 1
    for k, s in ipairs(SIZES) do if s[1] == E.brush then at = k end end
    E.brush = SIZES[math.Clamp(at + (delta > 0 and 1 or -1), 1, #SIZES)][1]
    if IsValid(E.brushChoice) then E.brushChoice:SetOptions(SIZES, E.brush) end
    return true
end

local function overUI()
    local p = vgui.GetHoveredPanel()
    return IsValid(p) and p ~= SK.Input.catcher and p ~= vgui.GetWorldPanel()
end

local keyZ, keyY = false, false
hook.Add("Think", "Stockade_Editor", function()
    if not E.open or not E.G then return end
    if E.hills then E.hills:Step(0.008) end
    local ctrl = input.IsKeyDown(KEY_LCONTROL) or input.IsKeyDown(KEY_RCONTROL)
    local typing = vgui.GetKeyboardFocus() ~= nil
    local z, y = ctrl and not typing and input.IsKeyDown(KEY_Z), ctrl and not typing and input.IsKeyDown(KEY_Y)
    if z and not keyZ and not E.painting then E.Undo() end
    if y and not keyY and not E.painting then E.Redo() end
    keyZ, keyY = z, y
    if E.checkAt and RealTime() > E.checkAt and not E.painting then
        E.checkAt = nil
        E.Check()
    end
    if not E.painting then return end
    if not input.IsMouseDown(E.painting) then E.Release(E.painting) return end
    if overUI() or E.single then return end
    local gx, gy = Cam.Pick(input.GetCursorPos())
    if gx then paint(gx, gy, E.painting == MOUSE_RIGHT, min(0.1, FrameTime())) end
end)

---------------------------------------------------------------- is it playable?

-- The same questions a match asks: is every keep on good ground, can everyone march to everyone?
function E.Check()
    local G = E.G
    if not G then return end
    local P = SK.NewGrid(G.W, G.H, G.ox, G.oy, G.oz, G.hz, G.ter)
    for i in pairs(E.block) do P.ter[i] = 1 end
    for i in pairs(G.mt) do P.ter[i] = 1 end
    local main = SK.MainLand(P)
    local bad, cut = {}, {}
    for k, s in ipairs(E.starts) do
        if not P:AreaFree(s[1] - 3, s[2] - 3, 6, 6, nil, 34) then bad[k] = true
        else
            local i = P:Idx(s[1], s[2] + 4)
            if not (i and main[i]) then cut[k] = true end
        end
    end
    local near = math.huge
    for a = 1, #E.starts do
        for b = a + 1, #E.starts do
            near = min(near, sqrt((E.starts[a][1] - E.starts[b][1]) ^ 2 + (E.starts[a][2] - E.starts[b][2]) ^ 2))
        end
    end
    local n = {tree = 0, stone = 0, iron = 0, berries = 0, gold = 0}
    for _, t in pairs(E.nodes) do n[t] = n[t] + 1 end
    local out = {}
    if #E.starts < 2 then out[#out + 1] = {"bad", T("e_c_starts")} end
    for k in pairs(bad) do out[#out + 1] = {"bad", T("e_c_ground", k)} end
    for k in pairs(cut) do out[#out + 1] = {"bad", T("e_c_cut", k)} end
    if #E.starts > 1 and near < 45 then out[#out + 1] = {"warn", T("e_c_close", floor(near))} end
    if next(E.nodes) == nil then out[#out + 1] = {"warn", T("e_c_nores")}
    else
        for _, t in ipairs({"tree", "stone", "iron", "berries"}) do
            if n[t] < #E.starts * 5 then out[#out + 1] = {"warn", T("e_c_few", T("nd_" .. t))} end
        end
    end
    if #out == 0 then out[1] = {"ok", T("e_c_ok")} end
    E.report, E.badStart, E.count = out, {}, n
    for k in pairs(bad) do E.badStart[k] = true end
    for k in pairs(cut) do E.badStart[k] = true end
    E.playable = #E.starts >= 2 and next(bad) == nil and next(cut) == nil
end

---------------------------------------------------------------- drawing the canvas

local function cornerZ(x, y)
    local G = E.G
    return G:Height(math.Clamp(x, 0, G.W - 1), math.Clamp(y, 0, G.H - 1))
end

-- quads for a list of cells, in meshes of at most 8000
local function quadMeshes(cells)
    local out = {}
    local G = E.G
    local CS = SK.CELL
    local k = 1
    while k <= #cells do
        local n = min(8000, #cells - k + 1)
        local m = Mesh()
        mesh.Begin(m, MATERIAL_QUADS, n)
        for j = k, k + n - 1 do
            local c = cells[j]
            local x, y, col = c[1], c[2], c[3]
            local function V(px, py)
                mesh.Position(Vector(G.ox + px * CS, G.oy + py * CS, cornerZ(px, py) + 3))
                mesh.Color(col[1], col[2], col[3], col[4])
                mesh.AdvanceVertex()
            end
            V(x, y) V(x + 1, y) V(x + 1, y + 1) V(x, y + 1)
        end
        mesh.End()
        out[#out + 1] = m
        k = k + n
    end
    return out
end

local function freeMeshes(list)
    for _, m in ipairs(list or {}) do if IsValid(m) or m.Destroy then m:Destroy() end end
end

local TINT = {[1] = {70, 64, 60, 110}, [2] = {200, 170, 80, 70}, [3] = {60, 120, 190, 70}, [4] = {190, 120, 60, 70}}
local function rebuildOverlay()
    local G = E.G
    if not E.terMesh then
        local cells, edge = {}, {}
        for i = 1, G.N do
            local t = TINT[G.ter[i]]
            if t then
                local x, y = G:XY(i)
                cells[#cells + 1] = {x, y, G.tall[i] and {40, 36, 34, 150} or t}
            end
        end
        E.terMesh = quadMeshes(cells)
        local gold = {232, 190, 90, 160}
        for x = 0, G.W - 1 do edge[#edge + 1] = {x, 0, gold} edge[#edge + 1] = {x, G.H - 1, gold} end
        for y = 1, G.H - 2 do edge[#edge + 1] = {0, y, gold} edge[#edge + 1] = {G.W - 1, y, gold} end
        freeMeshes(E.edgeMesh)
        E.edgeMesh = quadMeshes(edge)
    end
    freeMeshes(E.blockMesh)
    local cells = {}
    for i in pairs(E.block) do
        local x, y = G:XY(i)
        cells[#cells + 1] = {x, y, {200, 50, 40, 120}}
    end
    E.blockMesh = quadMeshes(cells)
end

local VARIANTS = {
    tree = {"tree_oak0", "tree_oak1", "tree_oak2", "tree_pine0", "tree_pine1", "tree_pine2", "tree_birch0"},
    stone = {"stone0", "stone1", "stone2"}, iron = {"iron0", "iron1", "iron2"}, berries = {"berries0", "berries1", "berries2"},
    gold = {"gold0", "gold1", "gold2"},
}

local function buildChunk(key)
    local G = E.G
    local kx, ky = key % 1000, floor(key / 1000)
    local b
    for y = ky * CHUNK, min(G.H, (ky + 1) * CHUNK) - 1 do
        for x = kx * CHUNK, min(G.W, (kx + 1) * CHUNK) - 1 do
            local i = y * G.W + x + 1
            local t = E.nodes[i]
            if t then
                local h = i * 2654435761 % 4294967296
                local list = VARIANTS[t]
                b = b or A.NewBatch()
                b:Add(list[h % #list + 1], 1, G.ox + (x + 0.5) * SK.CELL, G.oy + (y + 0.5) * SK.CELL, G:Height(x + 0.5, y + 0.5) - 2, (h / 977) % 360)
            end
        end
    end
    freeMeshes(E.natChunks[key])
    E.natChunks[key] = b and b:Finish() or {}
end

local placeM = Matrix()
local function at(x, y, z)
    placeM:Identity()
    placeM:SetTranslation(Vector(x, y, z))
    cam.PushModelMatrix(placeM)
end

local function tile(x, y, lift, col)
    local G, CS = E.G, SK.CELL
    local z = cornerZ(x + 0.5, y + 0.5) + lift
    local i = G:Idx(x, y)
    if i and G.mt[i] then z = z + SK.RockHeight(G.mt[i]) * 0.9 end
    render.DrawQuad(Vector(G.ox + x * CS + 1, G.oy + y * CS + 1, z), Vector(G.ox + (x + 1) * CS - 1, G.oy + y * CS + 1, z),
        Vector(G.ox + (x + 1) * CS - 1, G.oy + (y + 1) * CS - 1, z), Vector(G.ox + x * CS + 1, G.oy + (y + 1) * CS - 1, z), col)
end

local BRUSH = {mountain = Color(240, 220, 180, 80), lower = Color(120, 190, 240, 80), smooth = Color(200, 220, 240, 80), erase = Color(240, 80, 60, 100),
    block = Color(230, 70, 50, 100)}

function E.Draw()
    if not E.G then return end
    A.Materials()
    local t0 = SysTime()
    for key in pairs(E.natDirty) do
        buildChunk(key)
        E.natDirty[key] = nil
        if SysTime() - t0 > 0.008 then break end
    end
    if E.overlayDirty and (not E.lastOverlay or CurTime() - E.lastOverlay > 0.15) then
        E.overlayDirty = false
        E.lastOverlay = CurTime()
        rebuildOverlay()
    end
    local G, CS = E.G, SK.CELL
    render.SetColorModulation(1, 1, 1)
    render.SetMaterial(A.mat)
    for _, list in pairs(E.natChunks) do A.DrawMeshes(list) end
    E.hills:Draw(EyePos(), EyeAngles():Forward())
    render.SetMaterial(A.mat)
    -- the keeps stand where the realms will begin, the chests where they will wait
    for k, s in ipairs(E.starts) do
        at(G.ox + (s[1] - 3) * CS, G.oy + (s[2] - 3) * CS, cornerZ(s[1], s[2]))
        A.DrawMeshes(A.BuildingProp("keep", k, 0))
        cam.PopModelMatrix()
    end
    for _, c in ipairs(E.chests) do
        at(G.ox + (c[1] + 0.5) * CS, G.oy + (c[2] + 0.5) * CS, cornerZ(c[1] + 0.5, c[2] + 0.5))
        A.DrawMeshes(A.Prop("chest", 1))
        A.DrawMeshes(A.Prop("chest_lid", 1))
        cam.PopModelMatrix()
    end
    render.SetMaterial(A.flat)
    render.OverrideDepthEnable(true, false)
    for _, m in ipairs(E.terMesh or {}) do m:Draw() end
    for _, m in ipairs(E.blockMesh or {}) do m:Draw() end
    for _, m in ipairs(E.edgeMesh or {}) do m:Draw() end
    for k, s in ipairs(E.starts) do
        local c = SK.COLORS[k] or {255, 255, 255}
        local bad = E.badStart and E.badStart[k]
        SK.World.Ring(Vector(G.ox + s[1] * CS, G.oy + s[2] * CS, cornerZ(s[1], s[2])), 7 * CS, bad and Color(255, 60, 40, 230) or Color(c[1], c[2], c[3], 200), bad and 7 or 4)
    end
    -- the mirrors
    if E.mirror > 0 then
        local line = Color(146, 192, 240, 150)
        if E.mirror == 1 or E.mirror >= 3 then for y = 0, G.H - 1, 2 do tile(floor(G.W / 2), y, 6, line) end end
        if E.mirror >= 2 then for x = 0, G.W - 1, 2 do tile(x, floor(G.H / 2), 6, line) end end
    end
    -- the brush, in every mirror
    if not overUI() then
        local gx, gy = Cam.Pick(input.GetCursorPos())
        if gx then
            for n, m in ipairs(mirrored(floor(gx), floor(gy))) do
                local col = BRUSH[E.tool] or Color(250, 240, 200, 90)
                if n > 1 then col = Color(146, 192, 240, 60) end
                if E.tool == "start" then
                    local ok = G:AreaFree(m[1] - 3, m[2] - 3, 6, 6, nil, 34) and not nearIn(E.starts, m[1], m[2], 18)
                    col = ok and Color(120, 220, 120, 110) or Color(230, 70, 60, 110)
                    for y = m[2] - 3, m[2] + 2 do for x = m[1] - 3, m[1] + 2 do tile(x, y, 5, col) end end
                elseif E.tool == "chest" then tile(m[1], m[2], 5, col)
                else
                    for _, c in ipairs(cellsInBrush(m[1], m[2], E.brush)) do
                        local x, y = G:XY(c[1])
                        tile(x, y, 5, Color(col.r, col.g, col.b, col.a * (1.1 - c[2] * 0.7)))
                    end
                end
            end
        end
    end
    render.OverrideDepthEnable(false)
end

-- numbers over the starts and what the map still lacks
hook.Add("HUDPaint", "Stockade_EditorHUD", function()
    if not E.open or not E.G then return end
    local G, CS = E.G, SK.CELL
    for k, s in ipairs(E.starts) do
        local sx, sy, ok = Cam.ToScreen(Vector(G.ox + s[1] * CS, G.oy + s[2] * CS, cornerZ(s[1], s[2]) + 380))
        if ok then
            local c = SK.COLORS[k] or {200, 200, 200}
            UI.Icon("seal", sx - S(23), sy - S(23), S(46), Color(c[1], c[2], c[3]), k)
            UI.Text(tostring(k), SK.F(22, "B"), sx, sy, color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, true)
        end
    end
    -- the map's name on a ribbon at the top
    local name = E.name ~= "" and E.name or T("e_unnamed")
    local f = SK.F(26, "t")
    surface.SetFont(f)
    local w = surface.GetTextSize(name) + S(130)
    UI.Ribbon(ScrW() / 2 - w / 2, S(12), w, S(50), Color(150, 52, 38))
    UI.Text(name, f, ScrW() / 2, S(36), UI.PAPER, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, true)
    -- the report
    local y = S(72)
    for _, r in ipairs(E.report or {}) do
        local rf = SK.F(17, "B")
        surface.SetFont(rf)
        local rw = surface.GetTextSize(r[2]) + S(66)
        UI.Plate(ScrW() / 2 - rw / 2, y, rw, S(40))
        UI.Icon(r[1] == "ok" and "i_check" or (r[1] == "warn" and "i_hourglass" or "i_delete"), ScrW() / 2 - rw / 2 + S(14), y + S(9), S(22))
        UI.Text(r[2], rf, ScrW() / 2 - rw / 2 + S(44), y + S(20), r[1] == "ok" and UI.MINT or (r[1] == "bad" and UI.ROSE or UI.PAPER), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        y = y + S(44)
    end
    local hint = T("e_keys")
    local hf = SK.F(16)
    surface.SetFont(hf)
    local hw = surface.GetTextSize(hint) + S(40)
    UI.Plate(ScrW() / 2 - hw / 2, ScrH() - S(52), hw, S(38))
    UI.Text(hint, hf, ScrW() / 2, ScrH() - S(33), UI.SAND, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    -- notices still show (the match HUD is quiet here)
    if SK.HUD and SK.HUD.DrawToasts then
        SK.HUD.toastY = S(80)
        surface.SetAlphaMultiplier(1)
        SK.HUD.DrawToasts()
    end
    UI.DrawTip()
end)

---------------------------------------------------------------- the two panels

local function flatNodes()
    local out = {}
    for i, t in pairs(E.nodes) do
        local x, y = E.G:XY(i)
        out[#out + 1] = SK.NODE_IDX[t]
        out[#out + 1] = x
        out[#out + 1] = y
    end
    return out
end

local function blockList()
    local l = {}
    for i in pairs(E.block) do l[#l + 1] = i end
    return l
end

-- let the land fill itself in, keeping whatever was not asked for
function E.Grow(what)
    SK.SendBigToServer("edit_grow", {what = what, starts = E.starts, mt = SK.PackMountains(E.G.mt, E.G.N), block = blockList(),
        players = E.players, density = E.density, amount = E.amount})
    SK.Toast(T("e_growing"), "info")
end

local function leatherPanel(w, h, x, y)
    local p = vgui.Create("DPanel")
    p:SetSize(w, h)
    p:SetPos(x, y)
    p:SetMouseInputEnabled(true)
    p:DockPadding(S(22), S(20), S(22), S(20))
    p.Paint = function(_, pw, ph) UI.Leather(0, 0, pw, ph) end
    return p
end

local function heading(parent, key)
    local h = UI.Heading(parent, T(key), true)
    h:Dock(TOP)
    h:SetTall(S(32))
    h:DockMargin(0, 0, 0, S(3))
end

local function line(parent, label, opts, value, fn)
    local r = vgui.Create("DPanel", parent)
    r:Dock(TOP)
    r:SetTall(S(32))
    r:DockMargin(0, 0, 0, S(5))
    r.Paint = function(_, w, h) UI.Text(label, SK.F(17), 0, h / 2, UI.SAND, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER) end
    local ch = vgui.Create("SKChoice", r)
    ch:Dock(RIGHT)
    ch:SetWide(S(138))
    ch.font = SK.F(16)
    ch:SetOptions(opts, value)
    ch.OnChange = function(_, v) fn(v) end
    return ch
end

local function button(parent, label, icon, fn, dock, tall)
    local b = vgui.Create("SKButton", parent)
    b:Dock(dock or TOP)
    b:SetTall(tall or S(38))
    b:DockMargin(0, dock == BOTTOM and S(5) or 0, 0, dock == BOTTOM and 0 or S(5))
    b:SetLabel(label, SK.F(17, "B"))
    if icon then b:SetIcon(icon) end
    b.DoClick = fn
    return b
end

function E.BuildUI()
    for _, k in ipairs({"bar", "side"}) do if IsValid(E[k]) then E[k]:Remove() end end
    -- left: the tools
    local bs, gap = S(50), S(6)
    local w = bs * 6 + gap * 5 + S(44)
    local bar = leatherPanel(w, S(664), S(14), S(14))
    E.bar = bar
    for _, g in ipairs(GROUPS) do
        heading(bar, g[1])
        local grid = vgui.Create("DPanel", bar)
        grid:Dock(TOP)
        grid:SetTall(bs)
        grid:DockMargin(0, 0, 0, S(8))
        grid.Paint = nil
        for k, t in ipairs(g[2]) do
            local b = vgui.Create("SKButton", grid)
            b:SetSize(bs, bs)
            b:SetPos((k - 1) * (bs + gap), 0)
            b:SetLabel("")
            b:SetIcon(t[2])
            b:SetHelp(T("e_tool_" .. t[1]), T("e_toold_" .. t[1]))
            b.Think = function(s) s.active = E.tool == t[1] end
            b.DoClick = function() E.tool = t[1] end
        end
    end
    heading(bar, "e_g_brush")
    E.brushChoice = line(bar, T("e_brush"), SIZES, E.brush, function(v) E.brush = v end)
    line(bar, T("e_peak"), {{9, T("e_peak_1")}, {18, T("e_peak_2")}, {30, T("e_peak_3")}, {44, T("e_peak_4")}, {58, T("e_peak_5")}}, E.peak, function(v) E.peak = v end)
    line(bar, T("e_mirror"), {{0, T("e_mirror_0")}, {1, T("e_mirror_1")}, {2, T("e_mirror_2")}, {3, T("e_mirror_3")}, {4, T("e_mirror_4")}}, E.mirror, function(v) E.mirror = v end)
    local hist = vgui.Create("DPanel", bar)
    hist:Dock(TOP)
    hist:SetTall(S(40))
    hist:DockMargin(0, S(4), 0, S(6))
    hist.Paint = nil
    local hb = {}
    for k, t in ipairs({{"i_undo", "e_undo", E.Undo}, {"i_redo", "e_redo", E.Redo}}) do
        local b = vgui.Create("SKButton", hist)
        b:SetLabel(T(t[2]), SK.F(16, "B"))
        b:SetIcon(t[1])
        b.DoClick = t[3]
        b.Think = function(s) s:SetDisabled(#(k == 1 and undo or redo) == 0) end
        hb[k] = b
    end
    hist.PerformLayout = function(_, hw, hh)
        local x = floor((hw - gap) / 2)
        hb[1]:SetPos(0, 0) hb[1]:SetSize(x, hh)
        hb[2]:SetPos(x + gap, 0) hb[2]:SetSize(x, hh)
    end
    -- the tool in hand, in words
    local note = vgui.Create("DPanel", bar)
    note:Dock(FILL)
    note.Paint = function(_, nw, nh)
        UI.Text(T("e_tool_" .. E.tool), SK.F(18, "B"), 0, 0, UI.GOLD)
        for k, l in ipairs(UI.Wrap(T("e_toold_" .. E.tool), SK.F(16), nw)) do
            if k * S(20) + S(22) > nh then break end
            UI.Text(l, SK.F(16), 0, S(24) + (k - 1) * S(20), UI.SAND)
        end
    end
    bar:SetTall(min(S(700), ScrH() - S(28)))
    -- right: what grows by itself, the count, and the way out
    local side = leatherPanel(S(316), min(S(760), ScrH() - S(28)), ScrW() - S(330), S(14))
    E.side = side
    heading(side, "e_grow")
    local po = {}
    for k = 2, SK.MAX_REALMS do po[#po + 1] = {k, tostring(k)} end
    line(side, T("e_players"), po, E.players, function(v) E.players = v end)
    line(side, T("set_mountains"), {{1, T("set_mt_1")}, {2, T("set_mt_2")}}, E.amount, function(v) E.amount = v end)
    line(side, T("e_density"), {{0.5, T("e_dens_low")}, {1, T("e_dens_normal")}, {1.5, T("e_dens_high")}, {2, T("e_dens_max")}}, E.density, function(v) E.density = v end)
    button(side, T("e_all"), "i_dice", function()
        if next(E.nodes) or next(E.G.mt) or #E.starts > 0 then
            UI.Ask(T("e_all"), T("e_all_ask"), T("e_all"), function() E.Grow("all") end)
        else E.Grow("all") end
    end, TOP, S(44)).active = true
    local three = vgui.Create("DPanel", side)
    three:Dock(TOP)
    three:SetTall(S(46))
    three:DockMargin(0, 0, 0, S(8))
    three.Paint = nil
    local tb = {}
    for k, t in ipairs({{"i_home", "starts"}, {"i_mountain", "mountains"}, {"i_wood", "resources"}}) do
        local b = vgui.Create("SKButton", three)
        b:SetLabel("")
        b:SetIcon(t[1])
        b:SetHelp(T("e_only_" .. t[2]), T("e_only_" .. t[2] .. "_d"))
        b.DoClick = function() E.Grow(t[2]) end
        tb[k] = b
    end
    three.PerformLayout = function(_, tw, th)
        local x = floor((tw - gap * 2) / 3)
        for k, b in ipairs(tb) do b:SetPos((k - 1) * (x + gap), 0) b:SetSize(x, th) end
    end
    heading(side, "e_count")
    local st = vgui.Create("DPanel", side)
    st:Dock(TOP)
    st:SetTall(S(96))
    st.Paint = function(_, sw)
        local n = E.count or {tree = 0, stone = 0, iron = 0, berries = 0, gold = 0}
        local rock = 0
        for _ in pairs(E.high) do rock = rock + 1 end
        local list = {{"i_wood", n.tree}, {"i_stone", n.stone}, {"i_iron", n.iron}, {"i_food", n.berries}, {"i_gold", n.gold}, {"i_home", #E.starts .. "/" .. SK.MAX_REALMS},
            {"i_chest", #E.chests}, {"i_mountain", floor(rock / E.G.N * 100 + 0.5) .. "%"}, {"i_map", E.G.W .. "x" .. E.G.H}}
        for k, e in ipairs(list) do
            -- the riches above, the lie of the land below, each row over the whole width
            local up = k <= 5
            local cw = sw / (up and 5 or 4)
            local x, y = (up and k - 1 or k - 6) * cw, up and 0 or S(46)
            UI.Icon(e[1], x + cw / 2 - S(13), y, S(26))
            UI.Text(tostring(e[2]), SK.F(15, "B"), x + cw / 2, y + S(34), UI.SAND, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end
    end
    button(side, T("e_rules"), "i_crown", function() E.RulesDialog() end)
    button(side, T("e_move"), "i_pin", function()
        UI.Ask(T("e_move"), T("e_move_ask"), T("e_move"), function()
            send("here", {W = min(E.G.W, 128), x = Cam.x, y = Cam.y, z = Cam.z})
            SK.Toast(T("e_sampling"), "info")
        end)
    end)
    button(side, T("e_clear"), "i_delete", function()
        UI.Ask(T("e_clear"), T("e_clear_ask"), T("e_clear"), function()
            begin()
            for _, l in ipairs(LAYERS) do for i in pairs(table.Copy(E[l])) do put(l, i, nil) end end
            E.starts, E.chests = {}, {}
            commit()
        end)
    end)
    button(side, T("e_close"), "i_back", function() E.AskClose() end, BOTTOM)
    button(side, T("e_list"), "i_folder", function() send("list") end, BOTTOM)
    button(side, T("e_save"), "i_feather", function() E.SaveDialog(false) end, BOTTOM)
    local play = button(side, T("e_play"), "i_play", function() E.SaveDialog(true) end, BOTTOM, S(50))
    play.active = true
end

function E.AskClose()
    if #undo == 0 then E.Close() return end
    UI.Ask(T("e_close"), T("e_close_ask"), T("e_close"), function() E.Close() end)
end

---------------------------------------------------------------- rules and saving

function E.RulesDialog()
    local fr = vgui.Create("SKFrame")
    fr:SetSize(S(620), min(S(540), ScrH() - S(20)))
    fr:Center()
    fr:MakePopup()
    fr:SetKeyboardInputEnabled(false)
    fr.dim = true
    fr:SetHeading(T("e_rules"))
    local note = UI.Note(fr, T("e_rules_d"), 16)
    note:Dock(TOP)
    note:DockMargin(0, 0, 0, S(8))
    local body = UI.Scroll(fr)
    body:Dock(FILL)
    local def = SK.DefaultSettings()
    local function value(k) if E.set[k] ~= nil then return E.set[k] end return def[k] end
    local function three(k) return {{0, T(k .. "_0")}, {1, T(k .. "_1")}, {2, T(k .. "_2")}} end
    local function choice(key, opts, label)
        local r = vgui.Create("DPanel", body)
        r:Dock(TOP)
        r:SetTall(S(38))
        r:DockMargin(0, 0, S(6), S(5))
        r.Paint = function(_, w, h) UI.Text(T(label or "set_" .. key), SK.F(18), 0, h / 2, UI.INK, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER) end
        local ch = vgui.Create("SKChoice", r)
        ch:Dock(RIGHT)
        ch:SetWide(S(230))
        ch:SetOptions(opts, value(key))
        ch.OnChange = function(_, v) E.set[key] = v end
    end
    local modes = {}
    for _, m in ipairs(SK.MODES) do modes[#modes + 1] = {m, T("set_vic_" .. m)} end
    choice("victory", modes)
    local len = {}
    for _, v in ipairs({15, 20, 30, 45, 60, 90}) do len[#len + 1] = {v, T("set_minutes", v)} end
    choice("minutes", len, "set_minutes_key")
    choice("startRes", {{"low", T("set_res_low")}, {"standard", T("set_res_standard")}, {"high", T("set_res_high")}})
    local pops, peace = {}, {}
    for _, v in ipairs({50, 75, 100, 150, 200, 250, 300}) do pops[#pops + 1] = {v, tostring(v)} end
    choice("popCap", pops)
    local caps = {}
    for _, v in ipairs(SK.TOWER_CAPS) do caps[#caps + 1] = {v, v == 0 and T("set_towers_0") or tostring(v)} end
    choice("towers", caps)
    choice("speed", {{1, T("set_speed_1")}, {1.5, T("set_speed_15")}, {2, T("set_speed_2")}})
    for _, v in ipairs({0, 3, 5, 10, 15, 20, 30}) do peace[#peace + 1] = {v, v == 0 and T("set_peace_none") or T("set_minutes", v)} end
    choice("peace", peace)
    choice("pace", three("set_pace"))
    choice("wild", three("set_wild"))
    for _, key in ipairs({"fog", "refog", "reveal", "chests", "villages", "caravans", "missions", "night", "autodef"}) do
        local c = vgui.Create("SKCheck", body)
        c:Dock(TOP)
        c:SetTall(S(34))
        c.font = SK.F(18)
        c:SetLabel(T("set_" .. key))
        c:SetOn(value(key))
        c.OnChange = function(_, v) E.set[key] = v end
    end
end

-- the same little drawing the war table shows
function E.Thumb()
    local n, G = 40, E.G
    local big = max(G.W, G.H)
    local g = {}
    for y = 0, n - 1 do
        for x = 0, n - 1 do
            local cx, cy = (x + 0.5) / n * big - (big - G.W) / 2, (y + 0.5) / n * big - (big - G.H) / 2
            local ch = "_"
            if cx >= 0 and cy >= 0 and cx < G.W and cy < G.H then
                local i = G:Idx(floor(cx), floor(cy))
                local t = E.nodes[i]
                ch = E.high[i] and "m" or (t and ({tree = "t", stone = "s", iron = "i", berries = "b", gold = "g"})[t]) or "."
            end
            g[y * n + x + 1] = ch
        end
    end
    for k, s in ipairs(E.starts) do
        g[floor((s[2] + (big - G.H) / 2) / big * n) * n + floor((s[1] + (big - G.W) / 2) / big * n) + 1] = SK.RealmMark(k)
    end
    return table.concat(g)
end

function E.SaveDialog(play)
    E.Check()
    if play and not E.playable then
        SK.Toast(T("e_not_ready"), "bad")
        SK.Snd.Play("deny")
        return
    end
    if #E.starts < 2 then SK.Toast(T("e_need_starts"), "bad") SK.Snd.Play("deny") return end
    if IsValid(E.saveFrame) then E.saveFrame:Remove() end
    local fr = vgui.Create("SKFrame")
    fr:SetSize(min(S(820), ScrW() - S(20)), S(470))
    fr:Center()
    fr:MakePopup()
    fr.dim = true
    fr:SetHeading(T(play and "e_play" or "e_save"))
    E.saveFrame = fr
    local thumb = E.Thumb()
    local pic = vgui.Create("DPanel", fr)
    pic:Dock(LEFT)
    pic:SetWide(S(300))
    pic:DockMargin(0, 0, S(22), 0)
    pic.Paint = function(_, w, h) UI.MapThumb(S(4), S(6), min(w, h) - S(10), thumb) end
    local name = vgui.Create("SKEntry", fr)
    name:Dock(TOP)
    name:SetTall(S(40))
    name:DockMargin(0, S(4), 0, S(8))
    name:SetText(E.name or "")
    name.hint = T("e_name_hint")
    local desc = vgui.Create("SKEntry", fr)
    desc:Dock(TOP)
    desc:SetTall(S(110))
    desc:SetMultiline(true)
    desc:SetText(E.desc or "")
    desc.hint = T("e_desc_hint")
    local builtin = E.id and string.StartWith(E.id, "builtin:")
    local note = UI.Note(fr, builtin and T("e_builtin_copy") or T("e_save_where", game.GetMap()), 16)
    note:Dock(TOP)
    note:DockMargin(0, S(8), 0, 0)
    local foot = vgui.Create("DPanel", fr)
    foot:Dock(BOTTOM)
    foot:SetTall(S(44))
    foot.Paint = nil
    local function save()
        E.name = string.Trim(name:GetValue())
        E.desc = string.Trim(desc:GetValue())
        if E.name == "" then SK.Snd.Play("deny") name:RequestFocus() return end
        SK.SendBigToServer("edit_save", {id = E.id, name = E.name, desc = E.desc, field = E.rect, starts = E.starts, chests = E.chests,
            nodes = flatNodes(), block = blockList(), mt = SK.PackMountains(E.G.mt, E.G.N), set = E.set, play = play or nil})
        fr:Close()
    end
    local ok = vgui.Create("SKButton", foot)
    ok:Dock(RIGHT)
    ok:SetWide(S(220))
    ok:SetLabel(T(play and "e_play" or "e_save"), SK.F(17, "B"))
    ok:SetIcon(play and "i_play" or "i_check")
    ok.active = true
    ok.DoClick = save
    local cancel = vgui.Create("SKButton", foot)
    cancel:Dock(RIGHT)
    cancel:DockMargin(0, 0, S(8), 0)
    cancel:SetWide(S(140))
    cancel:SetLabel(T("cfg_cancel"), SK.F(17, "B"))
    cancel.DoClick = function() fr:Close() end
end

function E.Close()
    E.open = false
    for _, k in ipairs({"bar", "side", "saveFrame", "startFrame"}) do if IsValid(E[k]) then E[k]:Remove() end end
    for _, list in pairs(E.natChunks or {}) do freeMeshes(list) end
    for _, k in ipairs({"terMesh", "blockMesh", "edgeMesh"}) do freeMeshes(E[k]) E[k] = nil end
    if E.hills then E.hills:Free() E.hills = nil end
    E.natChunks = {}
    E.G, E.painting, E.report, E.badStart = nil, nil, nil, nil
    undo, redo, stroke = {}, {}, nil
end

---------------------------------------------------------------- the first window: which map

function E.StartWindow(list)
    if IsValid(E.startFrame) then E.startFrame:Remove() end
    local fr = vgui.Create("SKFrame")
    fr:SetSize(min(S(980), ScrW() - S(20)), min(S(720), ScrH() - S(20)))
    fr:Center()
    fr:MakePopup()
    fr:SetKeyboardInputEnabled(false)
    fr.dim = E.open
    fr:SetHeading(T("e_title"), game.GetMap())
    E.startFrame = fr
    local foot = vgui.Create("DPanel", fr)
    foot:Dock(BOTTOM)
    foot:SetTall(S(46))
    foot:DockMargin(0, S(12), 0, 0)
    foot.Paint = nil
    local h = UI.Heading(fr, T("e_saved_list"))
    h:Dock(TOP)
    h:DockMargin(0, 0, 0, S(6))
    local sp = UI.Scroll(fr)
    sp:Dock(FILL)
    if #list == 0 then
        local n = UI.Note(sp, T("e_none_saved"), 18)
        n:Dock(TOP)
        n:DockMargin(0, S(8), 0, 0)
    end
    for _, sc in ipairs(list) do
        local row = vgui.Create("DPanel", sp)
        row:Dock(TOP)
        row:SetTall(S(126))
        row:DockMargin(0, 0, S(6), S(4))
        local lines
        row.Paint = function(s, w, hh)
            UI.MapThumb(S(6), S(8), hh - S(20), sc.thumb)
            local x = hh + S(6)
            UI.Text(UI.Fit(sc.name, SK.F(22, "t"), w - x - S(250)), SK.F(22, "t"), x, S(6), UI.INK)
            UI.Text(T("e_row_info", sc.players, sc.size, sc.size2 or sc.size, sc.author ~= "" and sc.author or "?") ..
                (sc.builtin and ("  ·  " .. T("e_builtin")) or ""), SK.F(16), x, S(36), UI.INK2)
            lines = lines or UI.Wrap(sc.desc or "", SK.F(16), w - x - S(250))
            for k = 1, min(2, #lines) do UI.Text(lines[k], SK.F(16), x, S(60) + (k - 1) * S(21), UI.INK3) end
            UI.Rule(0, hh - 1, w, Color(120, 86, 48, 80))
        end
        local del = vgui.Create("SKButton", row)
        del:Dock(RIGHT)
        del:DockMargin(S(6), S(38), S(4), S(44))
        del:SetWide(S(46))
        del:SetLabel("")
        del:SetIcon("i_delete")
        del:SetDisabled(sc.builtin)
        del.DoClick = function()
            UI.Ask(T("e_delete"), T("e_delete_ask", sc.name), T("e_delete"), function() send("delete", {id = sc.id}) end)
        end
        local op = vgui.Create("SKButton", row)
        op:Dock(RIGHT)
        op:DockMargin(0, S(38), 0, S(44))
        op:SetWide(S(150))
        op:SetLabel(T("e_open"), SK.F(17, "B"))
        op:SetIcon("i_folder")
        op.DoClick = function() E.Start(sc.id) end
    end
    -- a new one: over the whole map, or a piece around where you stand
    local auto = vgui.Create("SKButton", foot)
    auto:Dock(LEFT)
    auto:SetWide(S(270))
    auto:SetLabel(T("e_new_auto"), SK.F(17, "B"))
    auto:SetIcon("i_map")
    auto.active = true
    auto.DoClick = function() E.Start() end
    local here = vgui.Create("SKButton", foot)
    here:Dock(LEFT)
    here:DockMargin(S(18), 0, 0, 0)
    here:SetWide(S(240))
    here:SetLabel(T("e_new_here"), SK.F(17, "B"))
    here:SetIcon("i_pin")
    local size = vgui.Create("SKChoice", foot)
    size:Dock(LEFT)
    size:DockMargin(S(6), S(4), 0, S(4))
    size:SetWide(S(170))
    local so = {}
    for _, v in ipairs({64, 96, 128, 160, 192, 224, 256}) do so[#so + 1] = {v, T("cfg_cells", v)} end
    size:SetOptions(so, 128)
    here.DoClick = function()
        local p = LocalPlayer():GetPos()
        send("here", {W = size:Value(), x = p.x, y = p.y, z = p.z})
        SK.Toast(T("e_sampling"), "info")
    end
    local close = vgui.Create("SKButton", foot)
    close:Dock(RIGHT)
    close:SetWide(S(140))
    close:SetLabel(T("r_close"), SK.F(17, "B"))
    close.DoClick = function() fr:Close() end
end

local function mayEdit()
    local L = SK.C.lobby
    if L and L.phase ~= "lobby" then SK.Toast(T("n_edit_lobby"), "bad") SK.Snd.Play("deny") return false end
    if not SK.You().edit then SK.Toast(T("n_no_perm"), "bad") SK.Snd.Play("deny") return false end
    return true
end

-- straight to a drawn map, or to a clean sheet over the whole land
function E.Start(id)
    if not mayEdit() then return end
    send("open", {id = id})
    SK.Toast(T("e_loading"), "info")
end

function E.Toggle()
    if E.open then E.AskClose() return end
    if mayEdit() then send("list") end
end

SK.BigHandlers = SK.BigHandlers or {}
SK.BigHandlers.edit = function(d)
    if d.op == "list" then
        E.StartWindow(d.list or {})
    elseif d.op == "field" then
        loadField(d)
    elseif d.op == "grown" then
        local G = E.G
        if not G then return end
        begin()
        if d.starts then E.starts = copyList(d.starts) end
        if d.mt then
            local mt = SK.UnpackMountains(d.mt, G.N)
            for i = 1, G.N do
                local v = mt[i]
                put("high", i, v and v > SK.ROCK_MAX and v or nil)
                put("rocks", i, v and v <= SK.ROCK_MAX and v or nil)
                if v then put("nodes", i, nil) end
            end
        end
        if d.nodes then
            local new = {}
            for j = 1, #d.nodes, 3 do
                local i = G:Idx(d.nodes[j + 1], d.nodes[j + 2])
                if i then new[i] = SK.NodeList[d.nodes[j]] end
            end
            for i = 1, G.N do put("nodes", i, new[i]) end
        end
        commit()
        E.checkAt = RealTime() + 0.2
        SK.Snd.Play("place", 0.7)
    elseif d.op == "saved" then
        E.id = d.id
        undo = {}
        if d.play then E.Close() SK.LobbyUI.Open() end
    end
end

-- a match starting closes the map maker
hook.Add("StockadeLobby", "Stockade_Editor", function(L)
    if E.open and L.phase ~= "lobby" then E.Close() end
end)
