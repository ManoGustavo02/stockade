-- Stockade: drawing the match on top of the real map. Nature, buildings, units, fog of war.
SK = SK or {}
SK.World = SK.World or {}
local W = SK.World
local C = SK.C
local A = SK.A
local floor, min, max, abs, sin, cos, rad, sqrt = math.floor, math.min, math.max, math.abs, math.sin, math.cos, math.rad, math.sqrt
local CHUNK = 16
local ANIMNAME = {[0] = "idle", "walk", "attack", "chop", "mine", "build", "farm", "carry"}
local WORK = {chop = true, mine = true, build = true, farm = true}

W.natChunks = W.natChunks or {}
W.fogChunks = W.fogChunks or {}

local function G() return C.G end

local function freeList(l) A.Free(l) end

local function freeSite(b)
    if b.site then
        freeList(b.site.earth) freeList(b.site.shade) freeList(b.site.crops)
        b.site = nil
    end
end

-- What the eye can take in this moment: a cone just wide enough for the corners of the screen. Everything that
-- lies outside of it is not sent to the graphics card at all.
local vx, vy, vz, vfx, vfy, vfz, vtan, vsec = 0, 0, 0, 1, 0, 0, 9, 9
function W.Look3D()
    local eye, f = EyePos(), EyeAngles():Forward()
    vx, vy, vz, vfx, vfy, vfz = eye.x, eye.y, eye.z, f.x, f.y, f.z
    local vs = render.GetViewSetup and render.GetViewSetup()
    local fov = math.Clamp(vs and vs.fov or 100, 20, 150)
    local asp = ScrW() / max(1, ScrH())
    vtan = math.tan(rad(fov / 2)) * sqrt(1 + 1 / (asp * asp)) * 1.04
    vsec = sqrt(1 + vtan * vtan)
end
function W.InView(x, y, z, r)
    local dx, dy, dz = x - vx, y - vy, z - vz
    local along = dx * vfx + dy * vfy + dz * vfz
    if along < -r then return false end
    local reach = max(0, along) * vtan + r * vsec
    return dx * dx + dy * dy + dz * dz - along * along <= reach * reach
end
-- the height of the land in the middle of a square of the map
function W.MidZ(x0, y0)
    local g = C.G
    return g:Height(math.Clamp(floor(x0 + CHUNK / 2), 0, g.W - 1), math.Clamp(floor(y0 + CHUNK / 2), 0, g.H - 1))
end
local function seesB(b)
    local g = C.G
    local w, h = b.w * SK.CELL / 2, b.h * SK.CELL / 2
    if not b.eyeZ then b.eyeZ = g:Height(math.Clamp(b.x + b.w / 2, 0, g.W - 1), math.Clamp(b.y + b.h / 2, 0, g.H - 1)) end
    return W.InView(g.ox + b.x * SK.CELL + w, g.oy + b.y * SK.CELL + h, (b.bz or b.eyeZ) + 90, max(w, h) * 1.42 + (b.def.port and 420 or 210))
end

function W.Reset()
    for _, ch in pairs(W.natChunks) do freeList(ch.meshes) freeList(ch.shade) end
    for _, fc in pairs(W.fogChunks) do
        if fc.mesh then A.Free({fc.mesh}) end
        if fc.new then A.Free({fc.new}) end
    end
    for _, b in pairs(W.fogBlocks or {}) do if b.mesh then A.Free({b.mesh}) end end
    W.fogRound, W.fogBlocks = {}, {}
    W.natChunks, W.fogChunks = {}, {}
    W.natQueue, W.natDirty, W.natIdx = nil, nil, nil
    W.fogH = nil
    W.lumRef = nil
    if W.border then A.Free({W.border}) W.border = nil end
    W.landBytes = 0
    if W.hills then W.hills:Free() W.hills = nil end
    W.WaterReset()
    W.WorksReset()
end

---------------------------------------------------------------- the real ground and the real light

-- the map's own surface under a point (the grid only knows one height per cell)
local trOut = {}
local trIn = {mask = MASK_SOLID_BRUSHONLY, output = trOut}
function W.GroundZ(x, y, z)
    trIn.start, trIn.endpos = Vector(x, y, z + 70), Vector(x, y, z - 110)
    util.TraceLine(trIn)
    if trOut.Hit and not trOut.StartSolid then return trOut.HitPos.z end
    return z
end

local function lumAt(p)
    local c = render.GetLightColor(p)
    return max(c.x, c.y, c.z)
end

-- how lit a spot is next to the rest of the field: trees in the shade of a building are darker
function W.LightAt(x, y, z)
    local ref = W.lumRef
    if not ref or ref < 0.004 then return 1 end
    return math.Clamp(0.5 + 0.5 * sqrt(lumAt(Vector(x, y, z)) / ref), 0.62, 1.06)
end

---------------------------------------------------------------- nature, batched into chunks

local VARIANTS = {
    tree = {"tree_oak0", "tree_oak1", "tree_oak2", "tree_pine0", "tree_pine1", "tree_pine2", "tree_birch0"},
    stone = {"stone0", "stone1", "stone2"},
    iron = {"iron0", "iron1", "iron2"},
    berries = {"berries0", "berries1", "berries2"},
    gold = {"gold0", "gold1", "gold2"},
}
local SHADE = {tree = {40, 150}, stone = {32, 150}, iron = {32, 150}, gold = {32, 150}, berries = {28, 130}}

local function chunkKey(x, y) return floor(x / CHUNK) + floor(y / CHUNK) * 1000 end

-- which model, where exactly, how big and turned which way: always the same answer for the same node
function W.NodeLook(n)
    local g = G()
    local list = VARIANTS[n.t] or VARIANTS.tree
    local h = n.id * 2654435761 % 4294967296
    local name = list[h % #list + 1]
    if n.t == "tree" then
        -- woods of one kind, a stranger here and there: pines on high ground and in their own groves
        local hz = g.hz[g:Idx(n.x, n.y)] or g.oz
        local grove = A.Hash(floor(n.x / 9), floor(n.y / 9), 3)
        if h % 9 ~= 0 then
            if hz > g.oz + 60 or grove > 0.56 then name = VARIANTS.tree[4 + h % 3]
            elseif grove < 0.12 then name = "tree_birch0"
            else name = VARIANTS.tree[1 + h % 3] end
        end
    end
    local jx, jy = ((h / 7) % 17 - 8), ((h / 131) % 17 - 8)
    local x, y = g.ox + (n.x + 0.5) * SK.CELL + jx, g.oy + (n.y + 0.5) * SK.CELL + jy
    if not n.z then n.z = W.GroundZ(x, y, g.hz[g:Idx(n.x, n.y)] or g.oz) end
    return name, x, y, n.z - 1.5, (h / 977) % 360, 0.86 + (h / 4099) % 1 * 0.3
end

local function shadeQuad(v, x, y, z, rx, ry, a)
    local c = Color(255, 255, 255, a)
    local function P(dx, dy, u, w)
        v[#v + 1] = {pos = Vector(x + dx, y + dy, W.GroundZ(x + dx, y + dy, z) + 1.6), u = u, v = w, color = c}
    end
    P(-rx, -ry, 0, 0) P(rx, -ry, 1, 0) P(rx, ry, 1, 1)
    P(-rx, -ry, 0, 0) P(rx, ry, 1, 1) P(-rx, ry, 0, 1)
end

local function toMeshes(v)
    local out = {}
    for s = 1, #v, 30000 do
        local c = {}
        for k = s, min(#v, s + 29999) do c[#c + 1] = v[k] end
        out[#out + 1] = A.Bake(c)
    end
    return out
end

local function buildNatChunk(key)
    if not G() then return end
    local b, sv = A.NewBatch(), {}
    for _, n in pairs(W.natIdx[key] or {}) do
        local name, x, y, z, yaw, sc = W.NodeLook(n)
        b:Add(name, 1, x, y, z, yaw, W.LightAt(x, y, z + 50), sc)
        local s = SHADE[n.t] or SHADE.tree
        -- the sun of the models comes from the left and the front: the shadow falls the other way
        shadeQuad(sv, x + 5, y - 6, z + 1.5, s[1] * sc, s[1] * sc, s[2])
    end
    W.DropChunk(key)
    local ch = {key = key, meshes = b:Finish(), shade = toMeshes(sv), at = RealTime(),
        x0 = key % 1000 * CHUNK, y0 = floor(key / 1000) * CHUNK}
    ch.size = A.SizeOf(ch.meshes) + A.SizeOf(ch.shade)
    W.landBytes = (W.landBytes or 0) + ch.size
    W.natChunks[key] = ch
end

function W.DropChunk(key)
    local old = W.natChunks[key]
    if not old then return end
    W.landBytes = (W.landBytes or 0) - (old.size or 0)
    freeList(old.meshes) freeList(old.shade)
    W.natChunks[key] = nil
end

-- the woods and rocks around the eye are laid out as it moves; those left behind are given up when space runs short
local lookAt = 0
local function chunksAround(eye)
    if RealTime() < lookAt or not W.natIdx then return end
    lookAt = RealTime() + 0.25
    local g = G()
    local reach = A.small and 6500 or 9000
    local q = {}
    for key, l in pairs(W.natIdx) do
        if next(l) then
            local cx = g.ox + (key % 1000 * CHUNK + CHUNK / 2) * SK.CELL
            local cy = g.oy + (floor(key / 1000) * CHUNK + CHUNK / 2) * SK.CELL
            local d = (cx - eye.x) ^ 2 + (cy - eye.y) ^ 2
            local ch = W.natChunks[key]
            if d < reach * reach then
                if ch then ch.at = RealTime() else q[#q + 1] = {d, key} end
            end
        end
    end
    table.sort(q, function(a, b) return a[1] < b[1] end)
    W.natQueue = {}
    for k, e in ipairs(q) do W.natQueue[k] = e[2] end
    if (W.landBytes or 0) > A.LIMIT.land then
        local old = {}
        for key, ch in pairs(W.natChunks) do if RealTime() - ch.at > 4 then old[#old + 1] = {ch.at, key} end end
        table.sort(old, function(a, b) return a[1] < b[1] end)
        for _, e in ipairs(old) do
            if W.landBytes < A.LIMIT.land * 0.85 then break end
            W.DropChunk(e[2])
        end
    end
end

-- something came up: while it grows it is drawn on its own (W.DrawSprouts), then it joins the woods
function W.NodeNew(n)
    if SK.Growth(n) then
        C.sprouts = C.sprouts or {}
        C.sprouts[n.id] = n
        return
    end
    n.bornT = nil
    local key = chunkKey(n.x, n.y)
    W.natIdx = W.natIdx or {}
    W.natIdx[key] = W.natIdx[key] or {}
    W.natIdx[key][n.id] = n
    W.natDirty = W.natDirty or {}
    W.natDirty[key] = true
end

function W.NodeGone(n)
    if C.sprouts then C.sprouts[n.id] = nil end
    local key = chunkKey(n.x, n.y)
    if W.natIdx and W.natIdx[key] then W.natIdx[key][n.id] = nil end
    W.natDirty = W.natDirty or {}
    W.natDirty[key] = true
    local i = G() and G():Idx(n.x, n.y)
    if SK.FX and i and SK.CellVisible(i) then SK.FX.NodeGone(n) end
end

function W.OnInit()
    W.Reset()
    A.Materials()
    local g = G()
    W.natIdx, W.natQueue = {}, {}
    for id, n in pairs(C.nodes) do
        local key = chunkKey(n.x, n.y)
        local l = W.natIdx[key]
        if not l then
            l = {}
            W.natIdx[key] = l
        end
        l[id] = n
    end
    -- how bright this map is, over open ground: everything else is measured against it
    local s, n = 0, 0
    for k = 1, 160 do
        local i = floor(A.Hash(k, 7, 1) * g.N) + 1
        if g.ter[i] == 0 then
            local x, y = g:XY(i)
            s = s + lumAt(Vector(g.ox + (x + 0.5) * SK.CELL, g.oy + (y + 0.5) * SK.CELL, g.hz[i] + 60))
            n = n + 1
        end
    end
    W.lumRef = n > 0 and s / n or nil
    W.amb = math.Clamp(0.6 + (W.lumRef or 1) * 0.9, 0.55, 1)
    W.hills = SK.Mountains.New(g, W.LightAt)
    W.FogHeights()
    W.WaterInit()
    W.WorksInit()
    -- the models people meet first are prepared before they are needed
    W.warm = {}
    for _, F in ipairs(C.factions) do
        for _, u in ipairs({"peasant", "spearman"}) do
            for _, a in ipairs({"idle", "walk"}) do
                local an = A.Anim(u, a)
                for f = 0, (an and an.n or 1) - 1 do W.warm[#W.warm + 1] = {u, a, f, F.col} end
            end
        end
    end
    local mine = C.factions[C.myF]
    -- soldiers come later: their movements wait at the back of the line and are ready before the first battle
    local later = {}
    for _, u in ipairs(mine and not A.small and {"swordsman", "archer", "spearman", "knight"} or {}) do
        for _, a in ipairs({"attack", "walk", "idle"}) do
            local an = A.Anim(u, a)
            for f = 0, (an and an.n or 1) - 1, 2 do later[#later + 1] = {u, a, f, mine.col} end
        end
    end
    for k = 1, #W.warm do later[#later + 1] = W.warm[k] end
    W.warm = later
    for k = 1, mine and (A.small and 2 or 5) or 0 do
        local an = A.RigOf(W.LOOKS[k]) and A.Anim(W.LOOKS[k], "walk")
        for f = 0, (an and an.n or 0) - 1 do W.warm[#W.warm + 1] = {W.LOOKS[k], "walk", f, mine.col} end
    end
end

-- saplings stretch and fill out, fresh seams push up through the turf
local spM = Matrix()
function W.DrawSprout(n, k, eye)
    local name, x, y, z, yaw, sc = W.NodeLook(n)
    local far = (x - eye.x) ^ 2 + (y - eye.y) ^ 2
    if far > 5200 * 5200 then return end
    local lum = W.LightAt(x, y, z + 50)
    local s
    spM:Identity()
    if n.t == "tree" then
        if k < 0.34 then
            name, s = "sapling", 0.35 + k / 0.34 * 0.95
        else
            local q = (k - 0.34) / 0.66
            s = (0.34 + 0.66 * q * (2 - q)) * sc
        end
        -- young wood gives in the wind
        local bend = (1 - k) * 4
        spM:Translate(Vector(x, y, z))
        spM:Rotate(Angle(sin(CurTime() * 1.7 + n.id) * bend, yaw, cos(CurTime() * 1.3 + n.id) * bend * 0.6))
    else
        local q = k * (2 - k)
        s = (0.45 + 0.55 * q) * sc
        spM:Translate(Vector(x, y, z - 24 * (1 - q)))
        spM:Rotate(Angle(0, yaw, 0))
        if k < 1 and (n.crumbs or 0) < CurTime() and SK.FX and far < 1800 * 1800 then
            n.crumbs = CurTime() + 2.5 + math.random() * 3
            SK.FX.Flecks(Vector(x, y, z + 8), 2, (n.t == "iron" or n.t == "gold") and n.t or "stone", 40)
            render.SetMaterial(A.mat)
        end
    end
    spM:Scale(Vector(s, s, s))
    cam.PushModelMatrix(spM)
    A.DrawMeshes(A.Prop(name, 1, nil, nil, lum))
    cam.PopModelMatrix()
end

function W.DrawSprouts(eye)
    for id, n in pairs(C.sprouts or {}) do
        local k = SK.Growth(n)
        if k then W.DrawSprout(n, k, eye)
        else
            -- the patch of woods it joins is laid again in a moment: until then it is drawn here, full size
            C.sprouts[id] = nil
            W.NodeNew(n)
            n.handed = CurTime()
            W.late = W.late or {}
            W.late[id] = n
        end
    end
    for id, n in pairs(W.late or {}) do
        if not (C.nodes and C.nodes[id]) or CurTime() - n.handed > 0.7 then W.late[id] = nil else W.DrawSprout(n, 1, eye) end
    end
end

local function stepNature()
    local t0 = SysTime()
    chunksAround(EyePos())
    if W.StepWorks() or W.StepWater() then return end
    if W.hills and W.hills:Step(0.006) then return end
    if W.natQueue and #W.natQueue > 0 then
        while #W.natQueue > 0 and SysTime() - t0 < 0.008 do
            buildNatChunk(table.remove(W.natQueue, 1))
        end
    elseif W.natDirty then
        local key = next(W.natDirty)
        if key then
            W.natDirty[key] = nil
            -- one that is not laid out now will be built fresh when the eye comes to it
            if W.natChunks[key] or CurTime() - (W.dirtAt or 0) > 0.2 then W.dirtAt = CurTime() buildNatChunk(key) end
        else
            W.natDirty = nil
        end
    elseif W.warm and #W.warm > 0 and ((W.pace or 0) < 24 or FrameNumber() % 3 == 0) then
        local w = table.remove(W.warm)
        A.frameBudget = 1
        A.RigFrame(w[1], w[2], w[3], w[4])
    end
end

---------------------------------------------------------------- fog of war
-- The land itself is never taken away: woods, rocks and mountains stay in plain sight. Where nobody of
-- ours looks, the light only falls, and thin mist drifts over it. People, their buildings and the chests
-- are what the fog keeps to itself (SK.Hidden in cl_state.lua; enemy troops are not even sent).

local OPEN, CLOSE = 2.4, 1.1        -- how much of the cover goes, or comes back, per second
local STEP = 0.07                   -- the sheet is redrawn this often where something is changing

-- a gentle height for every second cell corner, taken only from ground people can stand on
local FS = 2
function W.FogHeights()
    local g = G()
    local w, h = math.ceil(g.W / FS) + 1, math.ceil(g.H / FS) + 1
    -- ground reachable from the keeps; roofs, balconies and holes borrow the height around them
    local seen, q, qh = {}, {}, 1
    for _, F in ipairs(C.factions) do
        local i = g:Idx(F.sx, F.sy + 4) or g:Idx(F.sx, F.sy)
        if i and not seen[i] then seen[i] = true q[#q + 1] = i end
    end
    while qh <= #q do
        local x, y = g:XY(q[qh])
        local z = g.hz[q[qh]]
        qh = qh + 1
        for k = 1, 4 do
            local j = g:Idx(x + (k == 1 and 1 or k == 2 and -1 or 0), y + (k == 3 and 1 or k == 4 and -1 or 0))
            if j and not seen[j] and g.ter[j] ~= 1 and abs(g.hz[j] - z) < 70 then seen[j] = true q[#q + 1] = j end
        end
    end
    local H, N = {}, {}
    for y = 0, h - 1 do
        for x = 0, w - 1 do
            local m, c = 0, 0
            for dy = -1, 1 do
                for dx = -1, 1 do
                    local i = g:Idx(min(g.W - 1, x * FS) + dx, min(g.H - 1, y * FS) + dy)
                    if i and seen[i] then m = m + g.hz[i] c = c + 1 end
                end
            end
            local k = y * w + x
            H[k], N[k] = c > 0 and m / c or false, c > 0
        end
    end
    -- spread known heights into the gaps, then smooth the lot
    for pass = 1, 60 do
        local todo, set = false, {}
        for y = 0, h - 1 do
            for x = 0, w - 1 do
                local k = y * w + x
                if not H[k] then
                    local s, c = 0, 0
                    if x > 0 and H[k - 1] then s = s + H[k - 1] c = c + 1 end
                    if x < w - 1 and H[k + 1] then s = s + H[k + 1] c = c + 1 end
                    if y > 0 and H[k - w] then s = s + H[k - w] c = c + 1 end
                    if y < h - 1 and H[k + w] then s = s + H[k + w] c = c + 1 end
                    if c > 0 then set[k] = s / c else todo = true end
                end
            end
        end
        for k, v in pairs(set) do H[k] = v end
        if not todo then break end
    end
    for k = 0, w * h - 1 do H[k] = H[k] or g.oz end
    for pass = 1, 3 do
        local B = {}
        for y = 0, h - 1 do
            for x = 0, w - 1 do
                local s, c = 0, 0
                for dy = -1, 1 do
                    for dx = -1, 1 do
                        local xx, yy = x + dx, y + dy
                        if xx >= 0 and yy >= 0 and xx < w and yy < h then s = s + H[yy * w + xx] c = c + 1 end
                    end
                end
                local k = y * w + x
                B[k] = max(s / c, N[k] and H[k] - 10 or -1e9)
            end
        end
        H = B
    end
    W.fogH, W.fogW, W.fogHh = H, w, h
    -- everything starts covered; what is already in sight opens at once
    W.fogV, W.fogGo, W.seenList = {}, {}, {}
    W.fogDirty, W.fogQueue = {}, {}
    for cy = 0, math.ceil(g.H / CHUNK) - 1 do
        for cx = 0, math.ceil(g.W / CHUNK) - 1 do W.fogDirty[cx + cy * 1000] = true end
    end
    W.fogFresh, W.fogUp = true, nil
end

function W.FogZ(x, y)
    local H, w, h = W.fogH, W.fogW, W.fogHh
    local fx, fy = math.Clamp(x / FS, 0, w - 1.001), math.Clamp(y / FS, 0, h - 1.001)
    local x0, y0 = floor(fx), floor(fy)
    local tx, ty = fx - x0, fy - y0
    local k = y0 * w + x0
    local a, b = H[k] + (H[k + 1] - H[k]) * tx, H[k + w] + (H[k + w + 1] - H[k + w]) * tx
    return a + (b - a) * ty
end

-- one square of the sheet. Every corner listens to the sixteen cells around it, so the edge of sight is
-- a long soft slope, and the sheet thins out toward the border of the field instead of ending in a line.
-- Corners keep their place for the whole match: only how covered they are changes, so nothing is made anew.
local row, half, al, verts = {}, {}, {}, {}
-- The squares of one round show the same moment of the clearing, so they go up together: laid one by one they would
-- stand next to each other with a straight edge between them until the last had its turn.
-- Where nothing has moved for a while, nine squares are melted into one block: a big map has hundreds of squares in
-- view, each drawn three times, and most of them lie still for the whole match.
W.fogRound, W.fogBlocks = W.fogRound or {}, W.fogBlocks or {}
local BLOCK, REST = 3, 3
local melt                          -- the block at work: {block, list, corners so far, next square}
local function raiseFog()
    local R, now = W.fogRound, RealTime()
    for k = 1, #R do
        local fc = R[k]
        local b = fc.block
        b.at, b.rest = now, nil
        if b.mesh then A.Free({b.mesh}) b.mesh = nil end
        if fc.mesh then A.Free({fc.mesh}) end
        fc.mesh, fc.new, R[k] = fc.new, nil, nil
    end
end
local function buildFogChunk(cx, cy)
    local g, V = G(), W.fogV
    local GW, GH = g.W, g.H
    local x0, y0 = cx * CHUNK, cy * CHUNK
    local x1, y1 = min(GW, x0 + CHUNK), min(GH, y0 + CHUNK)
    local nx, ny = x1 - x0, y1 - y0
    local lo, hi = 255, 0
    -- most squares of a new map have not been seen by anybody: those need no arithmetic
    local plain = x0 >= 3 and y0 >= 3 and x1 <= GW - 3 and y1 <= GH - 3 and nx % 2 == 0 and ny % 2 == 0
    if plain then
        for y = y0 - 2, y1 + 1 do
            local base = y * GW + 1 + x0
            for x = -2, nx + 1 do
                local v = V[base + x]
                if v and v ~= 1 then plain = false break end
            end
            if not plain then break end
        end
    end
    if plain then
        hi = 255
        for y = 0, ny, 2 do for x = 0, nx, 2 do al[y * 32 + x] = 255 end end
    end
    for y = y0 - 2, plain and y0 - 3 or y1 + 1 do
        local base = min(GH - 1, max(0, y)) * GW + 1
        for x = -2, nx + 1 do row[x] = V[base + min(GW - 1, max(0, x0 + x))] or 1 end
        local h = half[y - y0] or {}
        half[y - y0] = h
        for x = 0, nx do h[x] = row[x - 2] + (row[x - 1] + row[x]) * 2 + row[x + 1] end
    end
    for y = 0, plain and -1 or ny do
        local a, b, c, d = half[y - 2], half[y - 1], half[y], half[y + 1]
        local ey = min(y0 + y, GH - y0 - y)
        for x = 0, nx do
            local v = (a[x] + (b[x] + c[x]) * 2 + d[x]) / 36
            v = v * v * (3 - 2 * v) * min(1, min(ey, x0 + x, GW - x0 - x) / 3)
            v = floor(v * 255 + 0.5)
            if v < lo then lo = v end
            if v > hi then hi = v end
            al[y * 32 + x] = v
        end
    end
    local key = cx + cy * 1000
    local fc = W.fogChunks[key]
    if not fc then
        fc = {x = g.ox + (x0 + nx / 2) * SK.CELL, y = g.oy + (y0 + ny / 2) * SK.CELL, P = {}, nx = nx, ny = ny}
        W.fogChunks[key] = fc
        local bx, by = floor(cx / BLOCK), floor(cy / BLOCK)
        local b = W.fogBlocks[bx + by * 1000]
        if not b then
            local half = (BLOCK / 2) * CHUNK
            b = {x = g.ox + (bx * BLOCK * CHUNK + half) * SK.CELL, y = g.oy + (by * BLOCK * CHUNK + half) * SK.CELL, at = 0}
            b.z = g:Height(min(GW - 1, bx * BLOCK * CHUNK + half), min(GH - 1, by * BLOCK * CHUNK + half)) + 100
            W.fogBlocks[bx + by * 1000] = b
        end
        b[#b + 1], fc.block = fc, b
    end
    if fc.new then A.Free({fc.new}) fc.new = nil end
    W.fogRound[#W.fogRound + 1] = fc
    if hi == 0 then return end
    -- fully covered ground needs no detail: a quarter of the triangles
    local st = (lo == 255 and nx % 2 == 0 and ny % 2 == 0) and 2 or 1
    fc.st = st
    local CS, P, n = SK.CELL, fc.P, 0
    for y = 0, ny, st do
        for x = 0, nx, st do
            local k = y * 32 + x
            local p = P[k]
            if p then p.color.a = al[k]
            else
                local wx, wy = g.ox + (x0 + x) * CS, g.oy + (y0 + y) * CS
                P[k] = {pos = Vector(wx, wy, W.FogZ(x0 + x, y0 + y) + 12), color = Color(255, 255, 255, al[k]), u = wx / 2900, v = wy / 2900}
            end
        end
    end
    for y = 0, ny - st, st do
        for x = 0, nx - st, st do
            local k = y * 32 + x
            if al[k] + al[k + st] + al[k + st * 32] + al[k + st * 33] > 0 then
                verts[n + 1], verts[n + 2], verts[n + 3] = P[k], P[k + st], P[k + st * 33]
                verts[n + 4], verts[n + 5], verts[n + 6] = P[k], P[k + st * 33], P[k + st * 32]
                n = n + 6
            end
        end
    end
    if n == 0 then return end
    for k = n + 1, #verts do verts[k] = nil end
    fc.new = A.Bake(verts)
end

-- one square a call, out of the corners it already has, and at the end the block itself
local function meltFog()
    local now = RealTime()
    if melt and (W.fogBlocks[melt.key] ~= melt.b or now - melt.b.at <= REST) then melt = nil end
    if not melt then
        for key, b in pairs(W.fogBlocks) do
            if not b.rest and now - b.at > REST then melt = {key = key, b = b, l = {}, n = 0, q = 1} break end
        end
        if not melt then return false end
    end
    local b, l, n = melt.b, melt.l, melt.n
    local fc = b[melt.q]
    if not fc then
        if n > 0 then b.mesh = A.Bake(l) end
        b.rest, melt = true, nil
        return true
    end
    if fc.mesh then
        local P, st = fc.P, fc.st
        for y = 0, fc.ny - st, st do
            for x = 0, fc.nx - st, st do
                local k = y * 32 + x
                local p1, p2, p3, p4 = P[k], P[k + st], P[k + st * 33], P[k + st * 32]
                if p1.color.a + p2.color.a + p3.color.a + p4.color.a > 0 then
                    l[n + 1], l[n + 2], l[n + 3], l[n + 4], l[n + 5], l[n + 6] = p1, p2, p3, p1, p3, p4
                    n = n + 6
                end
            end
        end
    end
    melt.n, melt.q = n, melt.q + 1
    return true
end

function W.FogMats()
    if W.fogDark then return end
    W.fogDark = CreateMaterial("sk_fog_shade_5", "UnlitGeneric", {
        ["$basetexture"] = "color/white", ["$vertexcolor"] = 1, ["$vertexalpha"] = 1, ["$translucent"] = 1, ["$nocull"] = 1,
        ["$color"] = "[0.035 0.05 0.085]", ["$alpha"] = 0.42,
    })
    -- two veils of mist. Each drifts its own way at its own size: where they cross, the banks seem to
    -- gather, part and gather again
    W.mistA = A.Image("sk_fog_veil_a5", "stockade/mist.png", {["$alpha"] = 0.32})
    W.mistB = A.Image("sk_fog_veil_b5", "stockade/mist.png", {["$alpha"] = 0.25})
end

local veilM, fogM = Matrix(), Matrix()
local shown = {}
function W.DrawFog(now)
    if not W.fogH then return end
    W.FogMats()
    local g, eye = G(), EyePos()
    -- From the table the sheet is drawn close to the eye, shrunk toward it by as much: on screen it stays
    -- exactly on the ground it belongs to, but woods, rocks and mountains are now under it and sit in the
    -- same shade as the land around them, with no line where the mist would cut through a slope.
    local s = 1
    if SK.Cam and SK.Cam.Active() then
        local up = eye.z - W.FogZ((eye.x - g.ox) / SK.CELL, (eye.y - g.oy) / SK.CELL)
        if up > 90 then s = 0.3 end
    end
    local n = 0
    local r = CHUNK * SK.CELL
    for _, b in pairs(W.fogBlocks) do
        if (b.mesh or not b.rest) and W.InView(b.x, b.y, b.z, r * BLOCK * 0.75 + 600) then
            if b.rest then
                n = n + 1
                shown[n] = b.mesh
            else
                for q = 1, #b do
                    local fc = b[q]
                    if fc.mesh and W.InView(fc.x, fc.y, b.z, r * 0.75 + 900) then
                        n = n + 1
                        shown[n] = fc.mesh
                    end
                end
            end
        end
    end
    if n == 0 then return end
    fogM:Identity()
    fogM:SetTranslation(eye * (1 - s))
    fogM:Scale(Vector(s, s, s))
    cam.PushModelMatrix(fogM)
    render.SetMaterial(W.fogDark)
    for k = 1, n do shown[k]:Draw() end
    -- the game's eye for brightness would blow pale mist up to pure white on sunny maps: take that back out
    local tone = render.GetToneMappingScaleLinear and render.GetToneMappingScaleLinear()
    local e = (W.amb or 1) / math.Clamp(tone and tone.x or 1, 0.4, 4) ^ 0.4545
    for k = 1, 2 do
        local m = k == 1 and W.mistA or W.mistB
        local z = k == 1 and 1 or 1.63
        veilM:Identity()
        -- a slow drift with a slower sway across it; the second veil also slides a little against the
        -- first as the camera moves, as something hanging in the air would
        if k == 1 then veilM:SetTranslation(Vector(now * 0.0042 % 1 + sin(now * 0.07) * 0.02, now * 0.0019 % 1 + cos(now * 0.053) * 0.02, 0))
        else veilM:SetTranslation(Vector(-now * 0.0034 % 1 + eye.x * 0.00004 % 1, now * 0.0047 % 1 + sin(now * 0.06 + 2) * 0.03 + eye.y * 0.00004 % 1, 0)) end
        veilM:Scale(Vector(z, z, 1))
        m:SetMatrix("$basetexturetransform", veilM)
        m:SetVector("$color", k == 1 and Vector(0.6 * e, 0.665 * e, 0.75 * e) or Vector(0.68 * e, 0.73 * e, 0.8 * e))
        render.SetMaterial(m)
        for j = 1, n do shown[j]:Draw() end
    end
    cam.PopModelMatrix()
    for k = 1, n do shown[k] = nil end
end

-- a cell changed: the squares whose corners listen to it must be laid again
local function touch(i)
    local g = G()
    local x, y = (i - 1) % g.W, floor((i - 1) / g.W)
    local x0, x1, y0, y1 = floor((x - 2) / CHUNK), floor((x + 2) / CHUNK), floor((y - 2) / CHUNK), floor((y + 2) / CHUNK)
    local D = W.fogDirty
    D[x0 + y0 * 1000] = true
    if x1 ~= x0 then D[x1 + y0 * 1000] = true end
    if y1 ~= y0 then
        D[x0 + y1 * 1000] = true
        if x1 ~= x0 then D[x1 + y1 * 1000] = true end
    end
end

local fogNext, stepAt = 0, 0
local function stepFog()
    local g = G()
    if not g or not W.fogH then return end
    local now = CurTime()
    if now >= fogNext or W.fogFresh then
        fogNext = now + 0.25
        SK.UpdateClientVision()
        if not C.fogOff then
            local st, V, go = C.visStamp, W.fogV, W.fogGo
            if W.fogFresh then for i in pairs(C.explored) do if SK.CellVisible(i) then V[i] = 0 end end end
            for _, i in ipairs(W.seenList) do if C.visible[i] ~= st and not SK.CellVisible(i) then go[i] = 1 end end
            for _, i in ipairs(C.visList) do
                if W.fogFresh then V[i] = 0 elseif (V[i] or 1) > 0 then go[i] = 0 end
            end
            W.seenList = C.visList
            W.fogFresh = nil
        end
        W.WorksSeen()
    end
    if C.fogOff then return end
    -- the ground a round is laid from holds still until that round is up
    if #W.fogQueue == 0 and (now - stepAt >= STEP or now < stepAt) then
        local dt = math.Clamp(now - stepAt, 0, 0.35)
        stepAt = now
        local V, go = W.fogV, W.fogGo
        for i, want in pairs(go) do
            local v = V[i] or 1
            if want > v then v = min(1, v + dt * CLOSE) else v = max(0, v - dt * OPEN) end
            V[i] = v
            if v == want then go[i] = nil end
            touch(i)
        end
        if next(W.fogDirty) then
            local Q, wide, high = {}, math.ceil(g.W / CHUNK), math.ceil(g.H / CHUNK)
            local eye = EyePos()
            for key in pairs(W.fogDirty) do
                local cx, cy = key % 1000, floor(key / 1000)
                if cx >= 0 and cy >= 0 and cx < wide and cy < high then
                    local dx, dy = g.ox + (cx + 0.5) * CHUNK * SK.CELL - eye.x, g.oy + (cy + 0.5) * CHUNK * SK.CELL - eye.y
                    Q[#Q + 1] = {cx, cy, dx * dx + dy * dy}
                end
            end
            W.fogDirty = {}
            -- what the player is looking at comes first (taken from the end)
            table.sort(Q, function(a, b) return a[3] > b[3] end)
            W.fogQueue = Q
        end
    end
    local Q, t0 = W.fogQueue, SysTime()
    if #Q == 0 and W.fogUp and t0 > (W.fogMelt or 0) then
        if not meltFog() then W.fogMelt = t0 + 0.5 end
    end
    while #Q > 0 do
        local q = table.remove(Q)
        buildFogChunk(q[1], q[2])
        if #Q == 0 then raiseFog() W.fogUp = true end
        if SysTime() - t0 > (W.fogUp and 0.003 or 0.012) then break end
    end
    -- the very first sheet over the whole land goes up as it comes
    if not W.fogUp then raiseFog() end
end

hook.Add("Think", "Stockade_World", function()
    if not C.G then return end
    stepNature()
    stepFog()
end)

---------------------------------------------------------------- buildings

local function baseZ(b)
    if b.bz then return b.bz, b.drop or 0 end
    local g = G()
    local lo, hi = math.huge, -math.huge
    for y = b.y, b.y + b.h - 1 do
        for x = b.x, b.x + b.w - 1 do
            local i = g:Idx(x, y)
            if i then lo, hi = min(lo, g.hz[i]), max(hi, g.hz[i]) end
        end
    end
    if hi == -math.huge then lo, hi = g.oz, g.oz end
    b.bz, b.drop = hi, hi - lo
    return hi, b.drop
end

-- walls join hands with whatever stands beside them: who does is worked out again when one comes or goes
local wallStamp = 0
local function isWallish(b)
    return b and (b.def.wall or b.def.gate or b.t == "tower")
end
-- a field one can walk through; the hut of the fishers counts as a farm in the rules, but it has walls and a roof
local function isField(d) return d.farm and not d.fish end
W.IsField = isField

-- the ground around it has changed: planks lose a rail, reeds make room
local function around(b)
    if isWallish(b) then wallStamp = wallStamp + 1 end
    local g = G()
    if not g then return end
    if g.gw then W.WaterTouched(b.x + b.w / 2, b.y + b.h / 2, max(b.w, b.h) / 2 + 2) end
    if not b.def.line and next(g.under) and g.under[g:Idx(b.x, b.y)] then W.WorksTouched(b.x, b.y) end
end

function W.BuildingChanged(b, wasDone)
    b.bz, b.lamps = nil, nil
    if b.laid ~= b.t then
        b.laid = b.t
        around(b)
    end
    if b.done and not wasDone then
        freeSite(b)
        if wasDone == false and SK.FX then SK.FX.Finished(b) end
    end
end

function W.BuildingGone(b)
    freeSite(b)
    around(b)
end

-- the plot a building stands on: worn earth (or tilled soil) and a soft shadow, laid over the real ground
local function site(b)
    if b.site then return b.site end
    local g, CS = G(), SK.CELL
    local z = baseZ(b)
    local x0, y0, X, Y = g.ox + b.x * CS, g.oy + b.y * CS, b.w * CS, b.h * CS
    local lum = W.LightAt(x0 + X / 2, y0 + Y / 2, z + 90)
    b.lum = lum
    local S = {}
    local function sheet(px, py, sx, sy, n, col, lift)
        local H, v = {}, {}
        for j = 0, n do
            H[j] = {}
            for i = 0, n do
                local wx, wy = px + sx * i / n, py + sy * j / n
                H[j][i] = Vector(wx, wy, W.GroundZ(wx, wy, z) + lift)
            end
        end
        local function P(i, j) v[#v + 1] = {pos = H[j][i], u = i / n, v = j / n, color = col} end
        for j = 0, n - 1 do
            for i = 0, n - 1 do
                P(i, j) P(i + 1, j) P(i + 1, j + 1)
                P(i, j) P(i + 1, j + 1) P(i, j + 1)
            end
        end
        return toMeshes(v)
    end
    local k = 255 * min(1, lum)
    local n = max(b.w, b.h) * 2
    S.earth = sheet(x0 - 9, y0 - 9, X + 18, Y + 18, n, Color(k, k, k, 255), 1.1)
    if not isField(b.def) then
        S.shade = sheet(x0 - X * 0.12 + 10, y0 - Y * 0.2 - 8, X * 1.28, Y * 1.28, n, Color(255, 255, 255, 190), 1.5)
    elseif b.done then
        -- rows of wheat, the fence and the scarecrow follow the slope one by one
        local bt = A.NewBatch()
        local ci = (C.factions[b.f] or {}).col or 1
        local function at(lx, ly) return x0 + lx, y0 + ly, W.GroundZ(x0 + lx, y0 + ly, z) end
        local nx, ny = floor((X - 24) / 30), floor((Y - 24) / 30)
        for j = 0, ny - 1 do
            for i = 0, nx - 1 do
                local h = A.Hash(i + b.id, j, 5)
                local lx, ly = 12 + (i + 0.5) * (X - 24) / nx, 12 + (j + 0.5) * (Y - 24) / ny
                if (lx - X / 2) ^ 2 + (ly - Y / 2) ^ 2 > 18 * 18 then
                    local wx, wy, wz = at(lx, ly)
                    bt:Add("farm_crop" .. floor(h * 2.99), 1, wx, wy, wz, (h * 10) % 1 > 0.5 and 180 or 0, lum * (0.9 + h * 0.2), 0.94 + h * 0.2)
                end
            end
        end
        local wx, wy, wz = at(X / 2, Y / 2)
        bt:Add("farm_scare", ci, wx, wy, wz, 20 + b.id % 5 * 18, lum)
        local ring, m = {}, 4
        for s = 0, 3 do
            for i = 0, m - 1 do
                local t = i / m
                local lx = s == 0 and t * X or s == 1 and X or s == 2 and X - t * X or 0
                local ly = s == 0 and 0 or s == 1 and t * Y or s == 2 and Y or Y - t * Y
                ring[#ring + 1] = {at(math.Clamp(lx, 3, X - 3), math.Clamp(ly, 3, Y - 3))}
            end
        end
        local rails = {}
        for i, p in ipairs(ring) do
            bt:Add("farm_post", 1, p[1], p[2], p[3], i * 40, lum)
            local q = ring[i % #ring + 1]
            -- one side stays open: that is where the peasants come in
            if i ~= 10 and i ~= 11 then
                for _, h in ipairs({10, 20}) do
                    rails[#rails + 1] = {t = "cyl", c = {p[1] - x0, p[2] - y0, p[3] - z + h}, a = {q[1] - p[1], q[2] - p[2], q[3] - p[3]},
                        r = {1.4, 1.2}, n = 5, side = "pole"}
                end
            end
        end
        bt:Prims(rails, 1, x0, y0, z, lum)
        S.crops = bt:Finish()
    end
    b.site = S
    return S
end

local DIRS = {{1, 0, 0}, {1, 1, 45}, {0, 1, 90}, {-1, 1, 135}, {-1, 0, 180}, {-1, -1, 225}, {0, -1, 270}, {1, -1, 315}}

local mat, matAt, matTurn = Matrix(), Vector(), Angle()
local function push(x, y, z, yaw, pitch)
    mat:Identity()
    matAt:SetUnpacked(x, y, z)
    mat:SetTranslation(matAt)
    if yaw or pitch then
        matTurn.p, matTurn.y, matTurn.r = pitch or 0, yaw or 0, 0
        mat:SetAngles(matTurn)
    end
    cam.PushModelMatrix(mat)
end

-- poles lashed together, plank walks, braces and a ladder: goes up with the walls
local function scaffold(w, h, height)
    local lv = max(1, math.ceil(height / 46))
    local key = "_scaf_" .. w .. "x" .. h .. "x" .. lv
    if not SK.Props[key] then
        local P = {}
        local X, Y = w * SK.CELL, h * SK.CELL
        local H = lv * 46
        local function pole(x, y)
            P[#P + 1] = {t = "cyl", c = {x, y, -14}, a = {0, 0, H + 26 + A.Hash(x, y, 2) * 10}, r = {2.1, 1.7}, n = 6, side = "pole"}
        end
        local function bar(x0, y0, z0, x1, y1, z1, r)
            P[#P + 1] = {t = "cyl", c = {x0, y0, z0}, a = {x1 - x0, y1 - y0, z1 - z0}, r = {r or 1.5, r or 1.5}, n = 5, side = "pole"}
        end
        for s = 0, 1 do
            local o = s * 2 - 1
            for e = 0, 1 do
                for i = 0, w do pole(i * SK.CELL, s * Y + o * (4 + e * 15)) end
                for i = 0, h do pole(s * X + o * (4 + e * 15), i * SK.CELL) end
            end
            for l = 1, lv do
                local z = l * 46 - 6
                for e = 0, 1 do
                    local yy, xx = s * Y + o * (4 + e * 15), s * X + o * (4 + e * 15)
                    bar(-22, yy, z, X + 22, yy, z)
                    bar(xx, -22, z, xx, Y + 22, z)
                end
                local ya, xa = s == 0 and -20 or Y + 3, s == 0 and -20 or X + 3
                P[#P + 1] = {t = "box", p = {-18, ya, z + 1.5, X + 18, ya + 17, z + 3.5}, side = "planks_h"}
                P[#P + 1] = {t = "box", p = {xa, -2, z + 1.5, xa + 17, Y + 2, z + 3.5}, side = "planks"}
            end
            bar(0, s * Y + o * 19, 0, X, s * Y + o * 19, H - 8, 1.3)
            bar(s * X + o * 19, Y, 0, s * X + o * 19, 0, H - 8, 1.3)
        end
        for e = -1, 1, 2 do bar(X * 0.5 + e * 5, Y + 34, -4, X * 0.5 + e * 5, Y + 21, H + 4, 1.2) end
        for z = 6, H, 9 do
            local t = (z + 4) / (H + 8)
            bar(X * 0.5 - 5, Y + 34 - 13 * t, z, X * 0.5 + 5, Y + 34 - 13 * t, z, 0.8)
        end
        SK.Props[key] = P
    end
    return A.Prop(key, 1)
end

-- on a slope the plot is a low bank of earth, exactly as deep as the ground falls away
local function bank(w, h, drop)
    local D = math.ceil((drop + 5) / 8) * 8
    local key = "_bank_" .. w .. "x" .. h .. "x" .. D
    if not SK.Props[key] then
        local X, Y, o = w * SK.CELL, h * SK.CELL, D * 0.5
        SK.Props[key] = {{t = "hexa", h = {X - 5, Y - 5, -0.4, X - 5, 5, -0.4, 5, 5, -0.4, 5, Y - 5, -0.4,
            X - 5 + o, Y - 5 + o, -D, X - 5 + o, 5 - o, -D, 5 - o, 5 - o, -D, 5 - o, Y - 5 + o, -D}, top = "dirt", side = "rough"}}
    end
    return A.Prop(key, 1)
end

-- where its arms go, and whether it is just one more yard of a straight run
local function wallShape(b)
    if b.arms and b.armsAt == wallStamp then return b.arms, b.straight end
    local g = G()
    local has = {}
    for k, d in ipairs(DIRS) do
        local i = g:Idx(b.x + d[1], b.y + d[2])
        local o = i and C.occ[i] and C.blds[C.occ[i]]
        has[k] = isWallish(o) and o.id ~= b.id
    end
    local arms = {}
    for k, d in ipairs(DIRS) do
        local diag = d[1] ~= 0 and d[2] ~= 0
        -- a diagonal only when the corner is not already closed by straight pieces
        if has[k] and not (diag and (has[(k - 2) % 8 + 1] or has[k % 8 + 1])) then arms[#arms + 1] = k end
    end
    -- a straight run has no pillar; corners, ends and junctions do
    b.arms, b.straight, b.armsAt = arms, #arms == 2 and arms[2] - arms[1] == 4, wallStamp
    return arms, b.straight
end

local function drawWall(b, ox, oy, z, lum)
    local kind = b.t == "wall" and "wall" or "palisade"
    local ci = (C.factions[b.f] or {}).col or 1
    local cx, cy = ox + SK.CELL / 2, oy + SK.CELL / 2
    local arms, straight = wallShape(b)
    local ly = straight and DIRS[arms[1]][3] or 0
    push(cx, cy, z)
    A.DrawMeshes(A.Prop(kind .. (straight and "_mid" or "_post"), ci, "y" .. ly, {ly}, lum))
    for _, k in ipairs(arms) do
        local d = DIRS[k]
        A.DrawMeshes(A.Prop(kind .. ((d[1] ~= 0 and d[2] ~= 0) and "_armd" or "_arm"), ci, "y" .. d[3], {d[3]}, lum))
    end
    cam.PopModelMatrix()
    -- manned from a tower: a pennant in the realm's colour every few posts, stirring in the wind
    if b.linked and b.done and (b.x + b.y) % 3 == 0 then
        push(cx, cy, z + (kind == "wall" and 108 or 92))
        A.DrawMeshes(A.Prop("link_flag", ci))
        A.DrawFlags("link_flag", ci, lum, 0, 0, 0, 0, b.id)
        cam.PopModelMatrix()
    end
end

local function drawGate(b, ox, oy, z, ci, lum)
    local stone = b.t == "sgate"
    local CS = SK.CELL
    local yaw = (b.rot or 0) * 90
    local px, py = A.Turn(0, 0, b.def.w, b.def.h, b.rot)
    push(ox + px, oy + py, z, yaw)
    A.DrawMeshes(A.Prop(b.t, ci, nil, nil, lum))
    cam.PopModelMatrix()
    if not b.done then return end
    b.openA = Lerp(min(1, FrameTime() * 3), b.openA or 0, b.open and 1 or 0)
    local ang = b.openA * 86
    local leaf = A.Prop(b.t .. "_leaf", ci, nil, nil, lum)
    for side = 1, 2 do
        local lx, ly = A.Turn(side == 1 and (stone and 42 or 24) or (stone and 102 or 120), CS / 2, b.def.w, b.def.h, b.rot)
        push(ox + lx, oy + ly, z, side == 1 and (yaw - ang) or (yaw + 180 + ang))
        A.DrawMeshes(leaf)
        cam.PopModelMatrix()
    end
end

-- the model a building uses (houses come in two kinds)
function W.Look(b)
    if b.t == "house" then
        local lvl = b.lvl or 0
        return (b.id % 3 == 1 and "house2" or "house") .. (lvl > 0 and "_l" .. min(3, lvl + 1) or "")
    end
    return b.t
end

function W.Seaward(b)
    if not b.sea then b.sea, b.pier = G():Seaward(b.x, b.y, b.w, b.h) end
    return b.sea, b.pier
end

-- what looks out over the water turns there by itself; everything else stands as it was put
function W.RotOf(b)
    if b.def.port or b.def.fish then return floor(W.Seaward(b) / 90 + 0.5) % 4 end
    return b.rot or 0
end

-- a plot nobody has touched yet
function W.Waiting(b) return not b.done and (b.prog or 0) < 0.012 end

local DOWN = Vector(0, 0, -1)
local function drawBuilding(b, eye)
    if W.Waiting(b) then return end
    local g = G()
    local CS = SK.CELL
    local ox, oy = g.ox + b.x * CS, g.oy + b.y * CS
    local z, drop = baseZ(b)
    local F = C.factions[b.f]
    local ci = F and F.col or 1
    if not b.lum then b.lum = W.LightAt(ox + b.w * CS / 2, oy + b.h * CS / 2, z + 90) end
    local lum = b.lum
    local clipped = not b.done and not isField(b.def)
    local tall = A.Height(b.def.wall and ((b.t == "wall" and "wall" or "palisade") .. "_post") or W.Look(b))
    if clipped then
        render.EnableClipping(true)
        render.PushCustomClipPlane(DOWN, -(z + 3 + tall * max(0.03, b.prog)))
    end
    if b.def.wall then
        drawWall(b, ox, oy, z, lum)
    elseif b.def.gate then
        drawGate(b, ox, oy, z, ci, lum)
    elseif isField(b.def) then
        local S = site(b)
        if S.crops then A.DrawMeshes(S.crops) end
    else
        if b.def.port then
            -- a harbour turns its quay to the water and walks a pier out into it
            local yaw, pier = W.Seaward(b)
            local c, s = cos(rad(yaw)), sin(rad(yaw))
            local hx, hy = b.w * CS / 2, b.h * CS / 2
            push(ox + hx - c * 96 + s * 96, oy + hy - s * 96 - c * 96, z, yaw)
            A.DrawMeshes(A.Prop("port", ci, nil, nil, lum))
            if b.done then A.DrawFlags("port", ci, lum, 0, 0, 0, yaw, b.id) end
            cam.PopModelMatrix()
            if pier then
                push(ox + hx - s * 94, oy + hy + c * 94, z, yaw)
                A.DrawMeshes(A.Prop("pier", ci, nil, nil, lum))
                cam.PopModelMatrix()
            end
        else
            push(ox, oy, z)
            if drop > 4 then A.DrawMeshes(bank(b.w, b.h, drop)) end
            local rot = W.RotOf(b)
            A.DrawMeshes(A.BuildingProp(W.Look(b), ci, rot, lum))
            if b.done then
                local def = SK.Buildings[b.t]
                A.DrawFlags(W.Look(b), ci, lum, rot, def and def.w or b.w, def and def.h or b.h, 0, b.id)
            end
            cam.PopModelMatrix()
            if b.done and b.def.coop then W.DrawHens(b, ox, oy, z, eye) end
        end
    end
    if clipped then
        render.PopCustomClipPlane()
        render.EnableClipping(false)
    end
    if b.done and b.t == "mill" then
        local hx, hy = A.Turn(72, 112, b.def.w, b.def.h, b.rot)
        push(ox + hx, oy + hy, z + 136, (b.rot or 0) * 90, (CurTime() * 24 + b.id * 31) % 360)
        A.DrawMeshes(A.Prop("mill_sails", ci, nil, nil, lum))
        cam.PopModelMatrix()
    end
    if clipped and not b.def.wall then
        push(ox, oy, z)
        A.DrawMeshes(scaffold(b.w, b.h, min(tall, tall * b.prog + 34)))
        cam.PopModelMatrix()
    end
end

---------------------------------------------------------------- units

local cvDetail = CreateClientConVar("stockade_unitdetail", "1", true, false, "Smooth, fully detailed units near the camera")

local function unitAnim(u)
    local name = ANIMNAME[u.anim or 0] or "idle"
    if (u.t ~= "peasant" or u.air) and WORK[name] then name = "idle" end
    -- wheat is cut with the sickle; off the field, food is berries picked by hand, or fish on the line
    if name == "farm" and u.fish then name = "fish" elseif name == "farm" and u.node then name = "forage" end
    local r = SK.RES[u.carry or 0]
    if r == "food" and u.crop then r = "wheat" end
    if name == "carry" or name == "walk" then name = (u.t == "peasant" and r) and "carry_" .. r or "walk" end
    return name
end

-- how far from the middle of a tree, a rock or a bush the work looks right: the edge of the tool lands on it
local ARM = {tree = 35, stone = 46, iron = 46, gold = 46, berries = 35}
local WORKS = {[3] = {tree = true}, [4] = {stone = true, iron = true, gold = true}, [6] = {berries = true}}

-- the node somebody is working on: of those around, the one straight ahead
local function workNode(u, kinds)
    local g = G()
    local cx, cy, a = floor(u.x), floor(u.y), rad(u.yaw)
    local fx, fy = cos(a), sin(a)
    local best, bd
    for dy = -2, 2 do
        for dx = -2, 2 do
            local i = g:Idx(cx + dx, cy + dy)
            local n = i and C.nodeAt and C.nodeAt[i] and C.nodes[C.nodeAt[i]]
            if n and kinds[n.t] then
                local vx, vy = n.x + 0.5 - u.x, n.y + 0.5 - u.y
                local along, off = vx * fx + vy * fy, abs(vx * fy - vy * fx)
                local d = off * 2 + abs(along - 0.8)
                if along > 0 and along < 2 and off < 0.45 and (not bd or d < bd) then best, bd = n, d end
            end
        end
    end
    return best
end

-- water one step ahead and a hut of ours close by: he is not bent over any crop, he has a line out
local function fishing(u)
    local g = G()
    local a = rad(u.yaw)
    local i = g:Idx(floor(u.x + cos(a)), floor(u.y + sin(a)))
    if not i or g.ter[i] ~= 3 then return false end
    for dy = -3, 3 do
        for dx = -3, 3 do
            local j = g:Idx(floor(u.x) + dx, floor(u.y) + dy)
            local b = j and C.occ[j] and C.blds[C.occ[j]]
            if b and b.def.fish and b.done and b.f == u.f then
                u.fishZ = g.hz[i]
                return true
            end
        end
    end
    return false
end

-- a worker stands where the tool reaches, and looks at the trunk itself instead of the middle of its cell.
-- Only the figure moves, by less than half a step; where the unit is stays the server's business.
local function settle(u, now, dt)
    local kinds = u.t == "peasant" and WORKS[u.anim or 0]
    if not kinds then
        u.node, u.reap, u.nodeT, u.fish = nil, nil, nil, nil
    elseif (u.nodeT or 0) < now then
        u.nodeT = now + 0.4
        -- standing in (or at the edge of) a field he cuts wheat; a bush in front of him means berries
        local field
        if u.anim == 6 then
            for d = 0, 8 do
                local i = G():Idx(floor(u.x) + d % 3 - 1, floor(u.y) + floor(d / 3) - 1)
                local b = i and C.occ[i] and C.blds[C.occ[i]]
                if b and isField(b.def) and (d == 4 or not field) then field = d == 4 and "in" or "by" end
            end
        end
        u.fish = u.anim == 6 and field ~= "in" and fishing(u) or nil
        u.node = field ~= "in" and not u.fish and workNode(u, kinds) or nil
        u.reap = u.anim == 6 and not u.node and not u.fish or nil
        u.crop = u.reap
        -- An axe swung at nothing: this side does not know (yet) what stands there. He rests on the handle for a
        -- moment while the server is asked, instead of chopping the air.
        if (u.anim == 3 or u.anim == 4) and not u.node then
            local cx, cy, any = floor(u.x), floor(u.y), false
            for d = 0, 24 do
                local i = G():Idx(cx + d % 5 - 2, cy + floor(d / 5) - 2)
                local nd = i and C.nodeAt and C.nodeAt[i] and C.nodes[C.nodeAt[i]]
                if nd and kinds[nd.t] then any = true break end
            end
            u.air = not any and (u.airT or 0) >= 1 or nil
            u.airT = any and 0 or (u.airT or 0) + 1
            if not any then SK.WantNodes(u.x, u.y) end
        else u.air, u.airT = nil, 0 end
    end
    if not kinds then u.air = nil end
    local wx, wy, turn = 0, 0, 0
    local n = u.node
    if n and C.nodes[n.id] then
        local g = G()
        local _, nx, ny = W.NodeLook(n)
        local ux, uy = g.ox + u.x * SK.CELL, g.oy + u.y * SK.CELL
        local dx, dy = nx - ux, ny - uy
        local d = sqrt(dx * dx + dy * dy)
        if d > 1 then
            local k = math.Clamp(d - ARM[n.t], -20, 26) / d
            wx, wy = dx * k, dy * k
            turn = math.Clamp(math.AngleDifference(math.deg(math.atan2(dy, dx)), u.yaw), -35, 35)
        end
    end
    local f = min(1, dt * 7)
    u.wx, u.wy, u.turn = Lerp(f, u.wx or 0, wx), Lerp(f, u.wy or 0, wy), Lerp(f, u.turn or 0, turn)
end

-- out: a vector to write it into, for whoever asks many times in a frame
function W.UnitPos(u, out)
    local g = G()
    local rx, ry = u.rx or u.x, u.ry or u.y
    if u.wx then rx, ry = rx + u.wx / SK.CELL, ry + u.wy / SK.CELL end
    local v = out or Vector()
    v:SetUnpacked(g.ox + rx * SK.CELL, g.oy + ry * SK.CELL, u.rz or g:Height(math.Clamp(rx, 0, g.W - 1), math.Clamp(ry, 0, g.H - 1)))
    return v
end

local function updateUnit(u, now, dt, eye)
    local g = G()
    if not u.def then u.def = SK.Units[u.t] end
    u.rig = W.RigName(u)
    local f = math.Clamp((now - (u.at or now)) / 0.2, 0, 1)
    local px, py = u.rx or u.x, u.ry or u.y
    u.rx = Lerp(f, u.ox or u.x, u.x)
    u.ry = Lerp(f, u.oy or u.y, u.y)
    if u.t == "peasant" then settle(u, now, dt) end
    u.ryaw = math.ApproachAngle(u.ryaw or u.yaw, u.yaw + (u.turn or 0), dt * (u.def.naval and 90 or 420))
    -- ground covered since the last frame drives the legs: feet never slide
    u.step = (u.step or 0) + sqrt((u.rx - px) ^ 2 + (u.ry - py) ^ 2)
    -- feet on the real surface (checked now and then, followed smoothly in between)
    local gz = g:Height(math.Clamp(u.rx, 0, g.W - 1), math.Clamp(u.ry, 0, g.H - 1))
    if u.def.naval then u.rz = gz return end
    local wx, wy = g.ox + u.rx * SK.CELL, g.oy + u.ry * SK.CELL
    local i = g:Idx(math.Clamp(floor(u.rx), 0, g.W - 1), math.Clamp(floor(u.ry), 0, g.H - 1))
    if u.up or u.climb then
        -- up on the wall: a step onto the walk between the battlements, and down again
        local b = u.up and C.occ[i] and C.blds[C.occ[i]]
        local tz = gz
        if b and b.def.wall then
            local _, straight = wallShape(b)
            tz = baseZ(b) + (straight and 100 or 115)
        end
        u.rz = u.rz and abs(u.rz - tz) < 220 and math.Approach(u.rz, tz, dt * 260) or tz
        u.climb, u.tz = u.up or abs(u.rz - tz) > 2 or nil, tz
        return
    end
    if g.under[i] or (g.gw and g.gw[i]) then
        -- planks, and fords: nothing of that is in the map itself. In a ford the water stands above the ankles.
        local ford = g.gw and g.gw[i] == 2 and not g.under[i]
        u.tz = gz - (ford and 3 or 0)
        if ford and (u.wade or 0) < now and (u.rx ~= px or u.ry ~= py) and abs(wx - eye.x) < 1700 and abs(wy - eye.y) < 1700 then
            u.wade = now + 0.34
            W.Ripple(wx, wy, gz + 3.2, 20, 1.2, 120)
        end
    elseif (u.zAt or 0) < now and (u.rx ~= px or u.ry ~= py or not u.tz or now - (u.zAt or 0) > 1) and abs(wx - eye.x) < 2200 and abs(wy - eye.y) < 2200 then
        u.zAt = now + 0.07 + (u.id % 5) * 0.01
        u.tz = W.GroundZ(wx, wy, u.rz or gz)
        if abs(u.tz - gz) > 60 then u.tz = gz end
    elseif not u.tz or abs(u.tz - gz) > 60 then
        u.tz = gz
    end
    u.rz = u.rz and abs(u.rz - u.tz) < 80 and Lerp(min(1, dt * 14), u.rz, u.tz) or u.tz
end

-- someone standing about does not stand like a statue: now and then a unit looks around, stretches,
-- checks its blade or lets its horse graze. Each unit keeps its own clock so a crowd never moves in step.
local function gesture(u, now)
    if u.fid then
        local an = A.Anim(u.rig or u.t, u.fid)
        local t = (now - u.fidT) / an.dur
        if t < 1 then return u.fid, t end
        u.lastFid, u.fid = u.fid, nil
        u.fidNext = now + 5 + math.random() * 11
    elseif not u.fidNext then
        u.fidNext = now + 1.5 + math.random() * 9
    elseif now >= u.fidNext then
        local r = A.RigOf(u.rig or u.t)
        local l = {}
        for k = 1, 3 do if r.anims["fid" .. k] and "fid" .. k ~= u.lastFid then l[#l + 1] = "fid" .. k end end
        if #l == 0 then u.fidNext = math.huge return end
        u.fid, u.fidT = l[math.random(#l)], now
        return u.fid, 0
    end
end

-- where a blow is right now. The server tells when it lands (u.hitAt); the swing is laid around that
-- moment, so the blade arrives exactly when the damage does and there is one swing per hit.
local function swing(u, an, now)
    local sp = (C.set and C.set.speed) or 1
    local D = (u.def.cd or 1.5) / sp
    local dur = min(an.dur / sp, D * 0.97)
    local hit = an.hit or 0.5
    local ref = u.hitAt
    -- taking aim again while the arm is still on its way back does not begin the swing anew
    if not ref or (ref < (u.atkT or now) - 0.5 and now - ref > D * 1.05) then ref = (u.atkT or now) + hit * dur end
    local s = now - ref
    if s < 0 then return max(0, hit + s / dur) end
    local c = s % D
    if c < (1 - hit) * dur then return hit + c / dur end
    local left = D - c
    if left < hit * dur and s < D * 3 then return hit - left / dur end
    return 0
end

-- name of the animation and the moment in it (0..1)
function W.UnitMoment(u, now)
    local name = unitAnim(u)
    if name == "idle" and (u.t == "catapult" or u.t == "cannon") and u.hitAt then
        -- nothing left to shoot at: the crew still winds the arm down and loads the next stone
        local an = A.Anim(u.t, "attack")
        local k = an.hit + (now - u.hitAt) * ((C.set and C.set.speed) or 1) / an.dur
        if k < 1 then u.was = "attack" return "attack", k end
        u.hitAt = nil
    end
    if u.block and (u.t == "spearman" or u.t == "swordsman") then
        local k = (now - u.block) / SK.GUARD.dur
        if k < 1 then return "guard", max(0, k) end
        u.block = nil
    end
    if name ~= u.was then
        if name == "attack" then u.atkT = now end
        u.was = name
    end
    if name == "idle" then
        local g, t = gesture(u, now)
        if g then return g, t end
    else
        u.fid, u.fidNext = nil, nil
    end
    local an = A.Anim(u.rig or u.t, name)
    if not an then return "idle", 0 end
    if name == "attack" and not u.def.naval and not u.def.heal then return name, swing(u, an, now) end
    if an.stride then return name, (u.step / an.stride + u.phase) % 1 end
    return name, ((now + u.phase * 3) / an.dur) % 1
end

-- a blow taken: pushed back a little and upright again, all within a third of a second
local FLINCH = 0.34
local function flinch(u, now)
    local s = u.struck
    if not s then return 0 end
    local k = (now - s.t) / FLINCH
    if k >= 1 or k < 0 then u.struck = nil return 0 end
    return sin(min(1, k * 2.4 + 0.05) * math.pi / 2) * (1 - k) * s.p
end

local nearD, nearN = 1300, 0
-- beyond this a much lighter figure does; closer in when the field is crowded
local farD, shownN = 2600, 0
local unitAt = Vector()
local function drawUnit(u, now, camPos)
    local F = C.factions[u.f]
    local ci = F and F.col or 1
    local pos = W.UnitPos(u, unitAt)
    local d2 = pos:DistToSqr(camPos)
    if d2 > 9000 * 9000 or not W.InView(pos.x, pos.y, pos.z + 40, u.def.naval and 260 or 110) then return end
    local rig = u.rig or u.t
    local r = A.RigOf(rig)
    if not r then return end
    shownN = shownN + 1
    local name, t = W.UnitMoment(u, now)
    if u.def.naval then
        pos.z = pos.z + sin(now * 0.9 + u.id) * 1.5
        local rc = u.recoil
        if rc and now - rc.t < 1.8 then
            -- the guns throw the hull aside, and the water brings it back
            local q, a = now - rc.t, rad(u.ryaw or u.yaw)
            local k = sin(q * 5.5) * 7 * (1 - q / 1.8) ^ 2 * -rc.side
            pos.x, pos.y = pos.x - sin(a) * k, pos.y + cos(a) * k
        end
    end
    local hurt = flinch(u, now)
    if hurt > 0 then
        local k = u.t == "knight" and 1.5 or 4
        pos.x, pos.y = pos.x + u.struck.x * hurt * k, pos.y + u.struck.y * hurt * k
    end
    local an = r.anims[name] or r.anims.idle
    if d2 < nearD * nearD and cvDetail:GetInt() ~= 0 then
        nearN = nearN + 1
        u.buf = u.buf or {}
        if u.drawn ~= name then
            -- a new movement starts from the pose we were in
            if u.drawn and u.seenAt and now - u.seenAt < 0.2 then u.from, u.buf, u.mixT = u.buf, u.from or {}, now end
            u.drawn = name
        end
        u.seenAt = now
        local hid = A.Pose(r, an, t, u.buf)
        local k = u.mixT and (now - u.mixT) / 0.2 or 1
        if k < 1 and u.from then
            k = k * k * (3 - 2 * k)
            for j = 1, r.np * 6 do
                local a = u.from[j] or 0
                u.buf[j] = a + (u.buf[j] - a) * k
            end
        end
        if hurt > 0 and r.torso then
            -- the trunk bends away from the blow, whichever side it came from
            local a = rad(u.ryaw)
            local ahead, side = u.struck.x * cos(a) + u.struck.y * sin(a), -u.struck.x * sin(a) + u.struck.y * cos(a)
            local o = (r.torso - 1) * 6
            u.buf[o + 1] = u.buf[o + 1] - side * hurt * 13
            u.buf[o + 2] = u.buf[o + 2] + ahead * hurt * 13
        end
        A.DrawRig(rig, u.buf, hid, ci, pos.x, pos.y, pos.z, u.ryaw)
    else
        local f = an.loop and floor(t * an.n) % an.n or min(an.n - 1, floor(t * (an.n - 1) + 0.5))
        -- a margin either way, so nobody flickers between the two on the line
        local d = farD * (u.lv == 3 and 0.9 or 1.1)
        u.lv = d2 > d * d and 3 or 2
        local plain, tint = A.RigFrame(rig, name, f, ci, u.lv)
        if plain then
            push(pos.x, pos.y, pos.z, u.ryaw)
            A.DrawMeshes(plain)
            A.DrawMeshes(tint)
            cam.PopModelMatrix()
        end
    end
    if name == "fish" and d2 < 1700 * 1700 then W.Fishing(u, pos.x, pos.y, pos.z, t) end
end

-- one soft shadow under every unit, all in one go
local FEET = {knight = 34, ram = 62, catapult = 62, cannon = 58, bear = 36, wolf = 21, deer = 21, king = 19, trojan = 66, cart = 46, transport = 0, warship = 0}
local feet, corner = {}, Vector()
local function foot(x, y, z, u, v)
    corner:SetUnpacked(x, y, z)
    mesh.Position(corner) mesh.TexCoord(0, u, v) mesh.Color(255, 255, 255, 190) mesh.AdvanceVertex()
end
local function drawFeet()
    local l, n = feet, 0
    for _, u in pairs(C.units) do
        if not u.climb and (FEET[u.t] or 17) > 0 and n < 900 and u.rz and W.InView(C.G.ox + u.rx * SK.CELL, C.G.oy + u.ry * SK.CELL, u.rz, 70) then
            n = n + 1
            l[n] = u
        end
    end
    if n == 0 then return end
    local g, CS = G(), SK.CELL
    render.SetMaterial(A.shadow)
    mesh.Begin(MATERIAL_QUADS, n)
    for k = 1, n do
        local u = l[k]
        local r = FEET[u.t] or 17
        local x, y, z = g.ox + u.rx * CS + 2, g.oy + u.ry * CS - 2, u.rz + 1.4
        foot(x - r, y - r, z, 0, 0) foot(x + r, y - r, z, 1, 0) foot(x + r, y + r, z, 1, 1) foot(x - r, y + r, z, 0, 1)
    end
    mesh.End()
end

---------------------------------------------------------------- field border, placement grid

local function buildBorder()
    local g = G()
    local verts = {}
    local CS = SK.CELL
    local function seg(x0, y0, x1, y1)
        local n = floor(max(abs(x1 - x0), abs(y1 - y0)))
        for k = 0, n - 1 do
            local ax, ay = x0 + (x1 - x0) * k / n, y0 + (y1 - y0) * k / n
            local bx, by = x0 + (x1 - x0) * (k + 1) / n, y0 + (y1 - y0) * (k + 1) / n
            local za = g:Height(math.Clamp(ax, 0, g.W - 1), math.Clamp(ay, 0, g.H - 1)) + 3
            local zb = g:Height(math.Clamp(bx, 0, g.W - 1), math.Clamp(by, 0, g.H - 1)) + 3
            local nx, ny = (y1 - y0) ~= 0 and 0.12 or 0, (x1 - x0) ~= 0 and 0.12 or 0
            local col = Color(236, 220, 170, (k % 2 == 0) and 120 or 60)
            local p1 = Vector(g.ox + (ax - nx) * CS, g.oy + (ay - ny) * CS, za)
            local p2 = Vector(g.ox + (bx - nx) * CS, g.oy + (by - ny) * CS, zb)
            local p3 = Vector(g.ox + (bx + nx) * CS, g.oy + (by + ny) * CS, zb)
            local p4 = Vector(g.ox + (ax + nx) * CS, g.oy + (ay + ny) * CS, za)
            verts[#verts + 1] = {pos = p1, color = col} verts[#verts + 1] = {pos = p2, color = col} verts[#verts + 1] = {pos = p3, color = col}
            verts[#verts + 1] = {pos = p1, color = col} verts[#verts + 1] = {pos = p3, color = col} verts[#verts + 1] = {pos = p4, color = col}
        end
    end
    seg(0, 0, g.W, 0) seg(g.W, 0, g.W, g.H) seg(g.W, g.H, 0, g.H) seg(0, g.H, 0, 0)
    local m = A.Bake(verts)
    W.border = m
end

-- a flat quad over cells, following the ground (for placement and selection)
function W.CellQuad(x0, y0, x1, y1, col, lift)
    local g = G()
    local CS = SK.CELL
    lift = lift or 4
    render.SetMaterial(A.flat)
    for y = y0, y1 - 1 do
        for x = x0, x1 - 1 do
            local i = g:Idx(x, y)
            if i then
                local z = g.hz[i] + lift
                render.DrawQuad(Vector(g.ox + x * CS + 1, g.oy + y * CS + 1, z), Vector(g.ox + (x + 1) * CS - 1, g.oy + y * CS + 1, z),
                    Vector(g.ox + (x + 1) * CS - 1, g.oy + (y + 1) * CS - 1, z), Vector(g.ox + x * CS + 1, g.oy + (y + 1) * CS - 1, z), col)
            end
        end
    end
end

-- ring on the ground around a point
local ringCache = {}
function W.Ring(pos, r, col, thick)
    thick = thick or 2.5
    local seg = r > 120 and 48 or 20
    render.SetMaterial(A.flat)
    local g = G()
    for k = 0, seg - 1 do
        local a0, a1 = k / seg * math.pi * 2, (k + 1) / seg * math.pi * 2
        local c0, s0, c1, s1 = cos(a0), sin(a0), cos(a1), sin(a1)
        local function P(c, s, rr)
            local x, y = pos.x + c * rr, pos.y + s * rr
            local z = pos.z + 3
            if g then
                local cx, cy = (x - g.ox) / SK.CELL, (y - g.oy) / SK.CELL
                if cx >= 0 and cy >= 0 and cx < g.W and cy < g.H then z = g:Height(cx, cy) + 3 end
            end
            return Vector(x, y, z)
        end
        render.DrawQuad(P(c0, s0, r - thick), P(c1, s1, r - thick), P(c1, s1, r + thick), P(c0, s0, r + thick), col)
    end
end

-- footprint outline of a building
function W.Outline(b, col, pad)
    local g = G()
    pad = pad or 0.08
    local x0, y0, x1, y1 = b.x - pad, b.y - pad, b.x + b.w + pad, b.y + b.h + pad
    local CS = SK.CELL
    render.SetMaterial(A.flat)
    local t = 0.07
    local function bar(ax, ay, bx, by)
        local n = max(1, floor(max(abs(bx - ax), abs(by - ay)) * 2))
        for k = 0, n - 1 do
            local px0, py0 = ax + (bx - ax) * k / n, ay + (by - ay) * k / n
            local px1, py1 = ax + (bx - ax) * (k + 1) / n, ay + (by - ay) * (k + 1) / n
            local nx, ny = (by - ay) ~= 0 and t or 0, (bx - ax) ~= 0 and t or 0
            local function V(x, y)
                local z = g:Height(math.Clamp(x, 0, g.W - 1), math.Clamp(y, 0, g.H - 1)) + 4
                return Vector(g.ox + x * CS, g.oy + y * CS, z)
            end
            render.DrawQuad(V(px0 - nx, py0 - ny), V(px1 - nx, py1 - ny), V(px1 + nx, py1 + ny), V(px0 + nx, py0 + ny), col)
        end
    end
    bar(x0, y0, x1, y0) bar(x1, y0, x1, y1) bar(x1, y1, x0, y1) bar(x0, y1, x0, y0)
end

-- three kinds of ghost: it can stand here, it cannot, and one that waits for its builders
local GHOST = {ok = {"[0.8 1 0.82]", 0.7}, bad = {"[1 0.46 0.4]", 0.72}, queue = {"[0.86 0.95 1]", 0.5}}
local ghostMat = {}
local function ghostOf(kind)
    local m = ghostMat[kind]
    if m then return m end
    local png = Material("stockade/atlas.png", "noclamp mips smooth")
    m = CreateMaterial("sk_ghost_" .. kind .. "_1", "UnlitGeneric", {
        ["$basetexture"] = "color/white", ["$vertexcolor"] = 1, ["$translucent"] = 1, ["$nocull"] = 1,
        ["$color"] = GHOST[kind][1], ["$alpha"] = GHOST[kind][2],
    })
    if png and not png:IsError() then m:SetTexture("$basetexture", png:GetTexture("$basetexture")) end
    ghostMat[kind] = m
    return m
end

W.GhostMat = ghostOf

-- the model of a building that is not there (yet): only its outer skin, so nothing shows through itself
function W.Phantom(t, x, y, rot, kind, ci)
    local g = G()
    local plan = SK.Buildings[t] and t or (string.gsub(t, "%d$", ""))
    local def = SK.Buildings[plan]
    if def.line then return W.LineGhost(plan, {{x, y}}, kind, "one") end
    local w, h = SK.Footprint(plan, rot)
    local CS = SK.CELL
    local z = -math.huge
    for yy = y, y + h - 1 do for xx = x, x + w - 1 do local i = g:Idx(xx, yy) if i then z = max(z, g.hz[i]) end end end
    if z == -math.huge then return end
    z = z + 0.6
    local ox, oy = g.ox + x * CS, g.oy + y * CS
    local model
    if def.wall then
        push(ox + CS / 2, oy + CS / 2, z)
        model = A.Prop((t == "wall" and "wall" or "palisade") .. "_post", ci)
    elseif def.port then
        local yaw = W.Seaward({x = x, y = y, w = w, h = h})
        local c, s = cos(rad(yaw)), sin(rad(yaw))
        push(ox + w * CS / 2 - c * 96 + s * 96, oy + h * CS / 2 - s * 96 - c * 96, z, yaw)
        model = A.Prop("port", ci)
    elseif isField(def) then
        push(ox + w * CS / 2, oy + h * CS / 2, z, 20)
        model = A.Prop("farm_scare", ci)
    else
        push(ox, oy, z)
        if def.fish then rot = floor(G():Seaward(x, y, w, h) / 90 + 0.5) % 4 end
        model = A.BuildingProp(t, ci, rot)
    end
    -- depth first, colour after: one clean layer
    render.OverrideDepthEnable(true, true)
    render.OverrideColorWriteEnable(true, false)
    render.SetMaterial(A.mat)
    A.DrawMeshes(model)
    render.OverrideColorWriteEnable(false, false)
    render.OverrideDepthEnable(true, false)
    render.SetMaterial(ghostOf(kind))
    A.DrawMeshes(model)
    cam.PopModelMatrix()
end

-- the plot under it: every cell says for itself whether it is free, and a bright frame runs around the lot.
-- Drawn over grass, trees and slopes alike: it can always be read.
function W.Plot(x, y, w, h, ok, bad, rot)
    local g = G()
    local CS = SK.CELL
    local beat = 0.5 + 0.5 * sin(CurTime() * 6)
    cam.IgnoreZ(true)
    render.SetMaterial(A.flat)
    for yy = y, y + h - 1 do
        for xx = x, x + w - 1 do
            local i = g:Idx(xx, yy)
            local hit = bad and bad[(yy - y) * w + (xx - x)]
            local col = ok and Color(70, 235, 95, 92) or (hit and Color(255, 36, 24, 165 + 50 * beat) or Color(255, 96, 70, 64))
            local z = (i and g.hz[i] or g:Height(math.Clamp(xx, 0, g.W - 1), math.Clamp(yy, 0, g.H - 1))) + 3
            local ax, ay = g.ox + xx * CS + 1.5, g.oy + yy * CS + 1.5
            render.DrawQuad(Vector(ax, ay, z), Vector(ax + CS - 3, ay, z), Vector(ax + CS - 3, ay + CS - 3, z), Vector(ax, ay + CS - 3, z), col)
            if hit then
                -- and a cross on what is in the way
                local m, p = CS * 0.26, 3
                local cx, cy = ax + CS / 2 - 1.5, ay + CS / 2 - 1.5
                for s = -1, 1, 2 do
                    render.DrawQuad(Vector(cx - m - p, cy - m * s + p * s, z + 1), Vector(cx - m + p, cy - m * s - p * s, z + 1),
                        Vector(cx + m + p, cy + m * s - p * s, z + 1), Vector(cx + m - p, cy + m * s + p * s, z + 1), Color(255, 240, 230, 235))
                end
            end
        end
    end
    W.Outline({x = x, y = y, w = w, h = h}, ok and Color(120, 255, 140, 255) or Color(255, 70, 50, 255), 0.04 + 0.05 * beat)
    if rot and w > 1 and h > 0 then
        -- an arrow on the ground shows which side is the front
        local a = rad(90 + rot * 90)
        local fx, fy = math.Round(cos(a)), math.Round(sin(a))
        local cx, cy = g.ox + (x + w / 2) * CS, g.oy + (y + h / 2) * CS
        local reach = (fx ~= 0 and w or h) * CS / 2 + 12 + beat * 7
        local z = g:Height(math.Clamp(x + w / 2 + fx * (w / 2 + 0.5), 0, g.W - 1), math.Clamp(y + h / 2 + fy * (h / 2 + 0.5), 0, g.H - 1)) + 5
        local col = ok and Color(150, 255, 160, 255) or Color(255, 120, 96, 255)
        local tx, ty = cx + fx * (reach + 30), cy + fy * (reach + 30)
        local bx, by = cx + fx * reach, cy + fy * reach
        local sx, sy = -fy * 26, fx * 26
        render.DrawQuad(Vector(bx - sx, by - sy, z), Vector(tx, ty, z), Vector(tx, ty, z), Vector(bx + sx, by + sy, z), col)
    end
    cam.IgnoreZ(false)
end

function W.Ghost(t, x, y, rot, ok, ci, bad)
    local w, h = SK.Footprint(t, rot)
    W.Plot(x, y, w, h, ok, bad, not SK.Buildings[t].port and not SK.Buildings[t].farm and rot or nil)
    W.Phantom(t, x, y, rot, ok and "ok" or "bad", ci)
end

-- plots paid for and waiting their turn
function W.DrawWaiting()
    for _, b in pairs(C.blds) do
        if not b.def.line and W.Waiting(b) and SK.Allied(b.f) then
            W.Outline(b, Color(170, 205, 255, 120 + 40 * sin(CurTime() * 2.2 + b.id)), 0.02)
            W.Phantom(W.Look(b), b.x, b.y, b.rot, "queue", (C.factions[b.f] or {}).col or 1)
        end
    end
    W.DrawLinesWaiting()
end

---------------------------------------------------------------- night

-- Where light comes out of each building, on its own plot seen from the front: x, y, height, how strong.
-- The windows and doors of the models face +y, so the lamps stand there.
local LAMPS = {
    keep = {{96, 196, 40, 1.3}}, house = {{72, 112, 30, 0.8}}, house_l2 = {{70, 112, 34, 0.9}, {72, 116, 76, 0.5}}, house_l3 = {{72, 114, 36, 1}, {72, 122, 112, 0.6}},
    lumbercamp = {{48, 100, 26, 0.6}}, minecamp = {{48, 100, 26, 0.6}}, mill = {{72, 146, 30, 0.8}}, barracks = {{96, 150, 36, 1}}, range = {{96, 150, 30, 0.8}},
    stable = {{96, 150, 32, 0.8}}, workshop = {{96, 150, 34, 0.9}}, smithy = {{72, 120, 28, 1.3}}, tower = {{48, 100, 60, 0.7}, {48, 48, 200, 0.7}},
    infirmary = {{52, 90, 32, 1}}, foundry = {{54, 112, 22, 1.6}, {54, 62, 156, 1.1}}, hall = {{96, 150, 40, 1.2}, {96, 76, 146, 0.5}}, port = {{96, 60, 40, 0.8}},
    market = {{54, 72, 32, 0.8}, {138, 72, 32, 0.8}, {96, 120, 40, 1}}, fishery = {{36, 84, 30, 0.9}}, coop = {{35, 56, 24, 0.5}},
}
W.LAMPS = LAMPS
local LGLOW = Material("sprites/light_glow02_add")

-- worked out once for each building, and again when it changes
local function lampsOf(b)
    local look = W.Look(b)
    local L = LAMPS[look] or LAMPS[(string.gsub(look, "^house2", "house"))]
    local l = {}
    local g, CS = G(), SK.CELL
    local z = b.bz or baseZ(b)
    for k, p in ipairs(L or l) do
        local lx, ly = A.Turn(p[1], p[2], b.def.w, b.def.h, W.RotOf(b))
        l[k] = {Vector(g.ox + b.x * CS + lx, g.oy + b.y * CS + ly, z + p[3]), p[4], 0, z, b.id * 8 + k, p[3] < 70}
    end
    b.lamps = l
    return l
end

local lit = {}
function W.DrawLamps(now, eye)
    local n = SK.NightNow and SK.NightNow() or 0
    if n < 0.05 then return end
    local list = lit
    for k = #list, 1, -1 do list[k] = nil end
    for _, b in pairs(C.blds) do
        if b.done and not b.def.line and not b.def.wall and not SK.Hidden(b) then
            for _, l in ipairs(b.lamps or lampsOf(b)) do
                l[3] = l[1]:DistToSqr(eye)
                if l[3] < 6000 * 6000 then list[#list + 1] = l end
            end
        end
    end
    if #list == 0 then return end
    render.SetMaterial(LGLOW)
    render.OverrideDepthEnable(true, false)
    for _, l in ipairs(list) do
        -- a flame is never still
        local f = (0.9 + 0.06 * sin(now * 7.3 + l[5]) + 0.04 * sin(now * 17.1 + l[5] * 2)) * l[2] * n
        if l[6] then render.DrawQuadEasy(Vector(l[1].x, l[1].y, l[4] + 2.5), Vector(0, 0, 1), 210 * l[2], 210 * l[2], Color(255 * f, 150 * f, 58 * f), l[5] * 40) end
        render.DrawSprite(l[1], 58 * l[2], 50 * l[2], Color(255 * min(1, f), 176 * min(1, f), 84 * min(1, f)))
    end
    render.OverrideDepthEnable(false)
    render.SetMaterial(A.mat)
    -- the few nearest really light the ground of the map around them
    table.sort(list, function(a, b) return a[3] < b[3] end)
    local c = 0
    for _, l in ipairs(list) do
        if c >= 6 then break end
        if l[6] then
            c = c + 1
            local dl = DynamicLight(28000 + c)
            if dl then
                dl.pos = l[1] + Vector(0, 0, 14)
                dl.r, dl.g, dl.b = 255, 158, 74
                dl.brightness = 1.6 * l[2] * n
                dl.Decay = 600
                dl.Size = 230
                dl.DieTime = now + 0.25
            end
        end
    end
end

-- The dark itself: the whole picture turns dim and blue, slowly. The HUD is painted later and stays clear.
local cvNight = CreateClientConVar("stockade_night", "1", true, false, "How dark the nights of Stockade are, 0 to 1", 0, 1)
hook.Add("RenderScreenspaceEffects", "Stockade_Night", function()
    if not C.G or not C.set or not SK.NightNow then return end
    if not (SK.Cam.Active() or C.mode == "walk") then return end
    local n = SK.NightNow() * cvNight:GetFloat()
    if n < 0.01 then return end
    DrawColorModify({
        ["$pp_colour_addr"] = 0, ["$pp_colour_addg"] = 0.004 * n, ["$pp_colour_addb"] = 0.026 * n,
        ["$pp_colour_brightness"] = -0.035 * n, ["$pp_colour_contrast"] = 1 - 0.3 * n, ["$pp_colour_colour"] = 1 - 0.3 * n,
        ["$pp_colour_mulr"] = 0, ["$pp_colour_mulg"] = 0, ["$pp_colour_mulb"] = 0.12 * n,
    })
end)

---------------------------------------------------------------- the frame

local lastNow, lastAmb = 0, nil
-- Which pass is this? On maps without a 3D skybox the second argument is always true, so it says nothing:
-- only the third one tells the little sky room from the real world.
function SK.SkipPass(depth, sky, sky3d)
    if depth then return true end
    if sky3d ~= nil then if sky3d then return true end elseif sky then return true end
    -- On maps with water the game asks for the whole scene three more times, for what the water mirrors and what
    -- shows through it. From up here nobody sees that, and it made every frame cost four.
    local rt = render.GetRenderTarget()
    return rt ~= nil and string.find(string.lower(rt:GetName()), "_rt_water", 1, true) ~= nil
end

local drawnAt = -1
-- the lists of a frame are the same tables every time
local near, seen, late = {}, {}, {}
local function empty(l) for k = #l, 1, -1 do l[k] = nil end end
local function drawScene()
    drawnAt = FrameNumber()
    W.Look3D()
    local g = C.G
    if not g or not C.blds then
        if SK.Editor and SK.Editor.open and SK.Editor.Draw then SK.Editor.Draw() end
        return
    end
    A.Materials()
    local now = CurTime()
    local dt = math.Clamp(now - lastNow, 0, 0.2)
    lastNow = now
    local amb = W.amb or 1
    if amb ~= lastAmb then
        lastAmb = amb
        SK.Mountains.Materials()
        local wet = W.WaterMats()
        for _, m in ipairs({A.mat, A.earth, A.field, A.cobbled, SK.Mountains.rock, SK.Mountains.turf, wet.mud, wet.water, wet.glint, W.RoadMat()}) do m:SetVector("$color2", Vector(amb, amb, amb)) end
    end
    local eye = EyePos()
    -- how long a frame takes on this machine, in milliseconds, evened out
    local t = SysTime()
    W.pace = Lerp(0.06, W.pace or 17, math.Clamp((t - (W.paceAt or t)) * 1000, 2, 100))
    W.paceAt = t
    A.frameBudget = W.pace < 22 and 2 or ((W.pace < 34 or drawnAt % 2 == 0) and 1 or 0)
    for _, u in pairs(C.units) do updateUnit(u, now, dt, eye) end
    empty(near) empty(seen) empty(late)
    W.LifeStart()
    for _, ch in pairs(W.natChunks) do
        local cx = g.ox + (ch.x0 + CHUNK / 2) * SK.CELL
        local cy = g.oy + (ch.y0 + CHUNK / 2) * SK.CELL
        if (cx - eye.x) ^ 2 + (cy - eye.y) ^ 2 < 9000 * 9000 and W.InView(cx, cy, W.MidZ(ch.x0, ch.y0) + 100, CHUNK * SK.CELL * 0.71 + 600) then near[#near + 1] = ch end
    end
    -- what lies flat on the map first: worn ground, tilled soil, shadows
    render.SetColorModulation(1, 1, 1)
    render.OverrideDepthEnable(true, false)
    W.DrawWater(now)
    W.DrawRoads()
    for _, b in pairs(C.blds) do if not b.def.line and not SK.Hidden(b) and seesB(b) then seen[#seen + 1] = b end end
    for pass = 1, 3 do
        render.SetMaterial(pass == 1 and A.earth or (pass == 2 and A.field or A.cobbled))
        for _, b in ipairs(seen) do
            if not b.def.wall and not b.def.gate and not b.def.port and not W.Waiting(b) then
                local want = isField(b.def) and 2 or ((b.t == "keep" or b.t == "market") and 3 or 1)
                if want == pass then A.DrawMeshes(site(b).earth) end
            end
        end
    end
    -- planks lie flat too, but they are solid: shadows fall on them
    render.OverrideDepthEnable(false)
    render.SetMaterial(A.mat)
    W.DrawWorks()
    render.OverrideDepthEnable(true, false)
    render.SetMaterial(A.shadow)
    for _, b in ipairs(seen) do if b.site and b.site.shade and b.done then A.DrawMeshes(b.site.shade) end end
    for _, ch in ipairs(near) do A.DrawMeshes(ch.shade) end
    drawFeet()
    render.OverrideDepthEnable(false)
    -- then everything that stands up
    render.SetMaterial(A.mat)
    for _, ch in ipairs(near) do A.DrawMeshes(ch.meshes) end
    W.DrawWaterGreen()
    W.DrawSprouts(eye)
    if W.hills then
        W.hills:Draw(eye, EyeAngles():Forward())
        render.SetMaterial(A.mat)
    end
    -- What is in plain sight leaves a mark, and the fog keeps off it: the sheet is drawn close to the eye, so
    -- without the mark the dark behind a tower would lie over the tower itself.
    local mark = not C.fogOff
    if mark then
        render.ClearStencil()
        render.SetStencilWriteMask(255)
        render.SetStencilTestMask(255)
        render.SetStencilReferenceValue(1)
        render.SetStencilCompareFunction(STENCIL_ALWAYS)
        render.SetStencilPassOperation(STENCIL_REPLACE)
        render.SetStencilFailOperation(STENCIL_KEEP)
        render.SetStencilZFailOperation(STENCIL_KEEP)
        render.SetStencilEnable(true)
    end
    for _, b in ipairs(seen) do
        do
            if mark and not SK.CellVisible(g:Idx(floor(b.x + b.w / 2), floor(b.y + b.h / 2))) then late[#late + 1] = b
            else drawBuilding(b, eye) end
        end
    end
    nearN, shownN = 0, 0
    for _, u in pairs(C.units) do drawUnit(u, now, eye) end
    if mark then render.SetStencilEnable(false) end
    for _, b in ipairs(late) do drawBuilding(b, eye) end
    -- full detail reaches as far as it can with some forty bodies on screen
    -- (fewer when the machine is falling behind: a smooth battle is worth more than every buckle in it)
    local slow = max(0, W.pace - 17)
    local most, crowd = max(8, 46 - slow * 1.7), max(50, 260 - slow * 9)
    if nearN > most then nearD = max(350, nearD * 0.94) elseif nearN < most * 0.7 then nearD = min(1700, nearD * 1.03) end
    if shownN > crowd then farD = max(700, farD * 0.97) elseif shownN < crowd * 0.7 then farD = min(2600, farD * 1.02) end
    W.DrawLife(now)
    if SK.FX and SK.FX.Draw then SK.FX.Draw(now, dt) end
    W.DrawLamps(now, eye)
    -- overlays: fog, border, selection, placement
    render.SetMaterial(A.flat)
    render.OverrideDepthEnable(true, false)
    if not C.fogOff then
        render.SetStencilCompareFunction(STENCIL_NOTEQUAL)
        render.SetStencilPassOperation(STENCIL_KEEP)
        render.SetStencilEnable(true)
        W.DrawFog(now)
        render.SetStencilEnable(false)
        render.SetStencilCompareFunction(STENCIL_ALWAYS)
    end
    if SK.Cam.Active() then
        if not W.border then buildBorder() end
        render.SetMaterial(A.flat)
        W.border:Draw()
    end
    W.DrawWaiting()
    if SK.Input and SK.Input.DrawWorld then SK.Input.DrawWorld() end
    render.OverrideDepthEnable(false)
end

hook.Add("PostDrawOpaqueRenderables", "Stockade_World", function(depth, sky, sky3d)
    if SK.SkipPass(depth, sky, sky3d) then return end
    drawScene()
    SK.DrawKings()
end)
-- a net under it: should another addon swallow the hook above, the world is still drawn, one pass later
hook.Add("PostDrawTranslucentRenderables", "Stockade_World", function(depth, sky, sky3d)
    if drawnAt == FrameNumber() or SK.SkipPass(depth, sky, sky3d) then return end
    drawScene()
    SK.DrawKings()
end)

-- the commanders hide their own models while commanding (a body floating above the keep looks wrong)
-- and on foot they are drawn as kings of this world, not as people from a modern town (cl_walk.lua)
-- the game's own figure only steps aside while the king is really being drawn in its place
hook.Add("PrePlayerDraw", "Stockade_World", function()
    if SK.KingsAt and RealTime() - SK.KingsAt < 0.5 then return true end
end)
