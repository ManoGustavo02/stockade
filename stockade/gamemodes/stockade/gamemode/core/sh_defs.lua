-- Stockade: every number of the game lives here.
-- Positions are in cells (floats). One cell is SK.CELL world units (see sh_grid).
SK = SK or {}

SK.RES = {"wood", "stone", "iron", "food", "gold"}
SK.RESIDX = {wood = 1, stone = 2, iron = 3, food = 4, gold = 5}
-- a purse with nothing in it
function SK.NoRes()
    local t = {}
    for _, r in ipairs(SK.RES) do t[r] = 0 end
    return t
end

-- 16 banner colours (r, g, b). Faction colour = index into this list.
SK.COLORS = {
    {178, 46, 40},   -- crimson
    {44, 88, 160},   -- azure
    {214, 168, 46},  -- gold
    {52, 120, 64},   -- green
    {120, 64, 140},  -- purple
    {206, 110, 36},  -- orange
    {214, 210, 196}, -- bone
    {40, 40, 44},    -- sable
    {38, 134, 136},  -- teal
    {206, 104, 132}, -- rose
    {104, 162, 206}, -- sky
    {150, 170, 52},  -- lime
    {118, 76, 46},   -- brown
    {104, 26, 50},   -- wine
    {120, 190, 150}, -- mint
    {168, 148, 204}, -- lilac
}
SK.COLOR_KEYS = {"crimson", "azure", "gold", "green", "purple", "orange", "bone", "sable",
    "teal", "rose", "sky", "lime", "brown", "wine", "mint", "lilac"}

-- how many realms a war may have, and how many the table is laid for unless someone asks for more
SK.MAX_REALMS = 16
SK.STD_REALMS = 8

-- one letter for a realm on the little maps: 1 to 9, then A to G
function SK.RealmMark(k) return k < 10 and tostring(k) or string.char(55 + k) end
function SK.RealmOfMark(c)
    local b = string.byte(c)
    if b >= 49 and b <= 57 then return b - 48 end
    if b >= 65 and b <= 71 then return b - 55 end
    return nil
end

-- Unit classes used for bonuses and armour upgrades.
-- dmg types: "m" melee, "p" pierce, "s" siege
SK.Units = {
    peasant = {
        order = 1, class = "worker", hp = 40, arm = {0, 0}, atk = 3, dmg = "m", cd = 1.5, wind = 0.48, range = 0.25,
        speed = 1.7, sight = 6, radius = 0.28, pop = 1, time = 12, cost = {food = 50},
        bld = 0.5, from = "keep", key = "Z",
    },
    spearman = {
        order = 2, class = "infantry", hp = 60, arm = {1, 1}, atk = 5, dmg = "m", cd = 1.6, wind = 0.46, range = 0.45,
        speed = 1.55, sight = 6, radius = 0.3, pop = 1, time = 14, cost = {food = 35, wood = 25},
        bonus = {cavalry = 12}, bld = 0.3, from = "barracks", key = "Z",
    },
    swordsman = {
        order = 3, class = "infantry", hp = 80, arm = {2, 1}, atk = 9, dmg = "m", cd = 1.5, wind = 0.48, range = 0.3,
        speed = 1.4, sight = 6, radius = 0.3, pop = 1, time = 18, cost = {food = 60, iron = 20},
        bonus = {infantry = 2}, bld = 0.5, from = "barracks", key = "X",
    },
    archer = {
        order = 4, class = "archer", hp = 35, arm = {0, 0}, atk = 4, dmg = "p", cd = 1.8, wind = 1.0, range = 7.5,
        speed = 1.55, sight = 9.5, radius = 0.28, pop = 1, time = 15, cost = {wood = 35, food = 25},
        bonus = {infantry = 2}, bld = 0.1, from = "range", key = "Z", proj = "arrow",
    },
    knight = {
        order = 5, class = "cavalry", hp = 130, arm = {2, 2}, atk = 10, dmg = "m", cd = 1.8, wind = 0.53, range = 0.4,
        speed = 2.5, sight = 7, radius = 0.42, pop = 2, time = 24, cost = {food = 70, iron = 60},
        bonus = {archer = 4, siege = 8}, bld = 0.3, from = "stable", key = "Z",
    },
    ram = {
        order = 6, class = "siege", hp = 320, arm = {2, 9}, atk = 72, dmg = "s", cd = 3.0, wind = 1.24, range = 0.35,
        speed = 1.15, sight = 5, radius = 0.64, pop = 3, time = 30, cost = {wood = 160, iron = 40},
        bld = 1, onlyBuildings = true, from = "workshop", key = "Z",
    },
    catapult = {
        order = 7, class = "siege", hp = 100, arm = {0, 4}, atk = 32, dmg = "s", cd = 5.0, wind = 0.58, range = 11, minRange = 2.8,
        speed = 0.85, sight = 12, radius = 0.62, pop = 3, time = 34, cost = {wood = 180, iron = 60},
        bld = 1, splash = 0.9, vsTower = 1.35, from = "workshop", key = "X", proj = "stone",
    },
    -- ships sail on water cells only; built at a port
    transport = {
        order = 8, class = "ship", naval = true, passive = true, hp = 260, arm = {0, 3}, atk = 0, dmg = "m", cd = 2,
        range = 0, speed = 2.3, sight = 7, radius = 0.8, pop = 2, time = 28, cost = {wood = 120}, cargo = 14,
        from = "port", key = "Z",
    },
    warship = {
        order = 9, class = "ship", naval = true, hp = 340, arm = {1, 4}, atk = 10, dmg = "p", cd = 1.8, range = 8,
        speed = 2.0, sight = 10, radius = 0.85, pop = 3, time = 36, cost = {wood = 180, iron = 40},
        bonus = {ship = 6}, from = "port", key = "X", proj = "arrow",
    },
    -- walks to the wounded on his own and binds them up; carries no weapon
    doctor = {
        order = 10, class = "healer", passive = true, hp = 45, arm = {0, 0}, atk = 0, dmg = "m", cd = 1, range = 0.45,
        speed = 1.6, sight = 8, radius = 0.28, pop = 1, time = 22, cost = {food = 70, iron = 15}, heal = 5,
        from = "infirmary", key = "Z",
    },
    -- the end of the tree: dear and slow to load, but armour hardly helps against them
    musketeer = {
        order = 11, class = "archer", hp = 48, arm = {0, 0}, atk = 19, dmg = "p", cd = 4.2, wind = 1.1, range = 8.5,
        speed = 1.4, sight = 9.5, radius = 0.28, pop = 1, time = 26, cost = {food = 60, iron = 75},
        bonus = {cavalry = 8}, bld = 0.15, from = "foundry", key = "Z", proj = "shot",
    },
    cannon = {
        order = 12, class = "siege", hp = 170, arm = {0, 5}, atk = 95, dmg = "s", cd = 7.5, wind = 0.7, range = 13, minRange = 3,
        speed = 0.72, sight = 12, radius = 0.62, pop = 5, time = 55, cost = {wood = 200, iron = 300},
        bld = 1, splash = 0.8, vsTower = 1.5, from = "foundry", key = "X", proj = "ball",
    },
    -- on the field only when the match is about him
    king = {
        order = 13, class = "royal", hp = 340, arm = {3, 3}, atk = 22, dmg = "m", cd = 1.35, wind = 0.48, range = 0.4,
        speed = 1.6, sight = 8, radius = 0.32, pop = 0, time = 1, cost = {}, bonus = {infantry = 3}, bld = 0.3,
    },
    -- the wild: nobody's people (faction 0)
    wolf = {
        order = 14, class = "beast", beast = true, hp = 42, arm = {0, 0}, atk = 5, dmg = "m", cd = 1.2, wind = 0.35, range = 0.35,
        speed = 2.3, sight = 6, radius = 0.32, pop = 0, time = 1, cost = {}, bld = 0, meat = 20,
    },
    bear = {
        order = 15, class = "beast", beast = true, hp = 210, arm = {1, 1}, atk = 15, dmg = "m", cd = 2.0, wind = 0.6, range = 0.4,
        speed = 1.75, sight = 6, radius = 0.45, pop = 0, time = 1, cost = {}, bld = 0, meat = 80,
    },
    deer = {
        order = 16, class = "beast", beast = true, tame = true, passive = true, hp = 24, arm = {0, 0}, atk = 0, dmg = "m", cd = 2, range = 0,
        speed = 2.5, sight = 6, radius = 0.32, pop = 0, time = 1, cost = {}, meat = 45,
    },
    -- a gift on wheels: soldiers hide inside, guards open the gate to it, and nobody shoots at it on his own
    trojan = {
        order = 17, class = "siege", passive = true, horse = true, hp = 340, arm = {1, 7}, atk = 0, dmg = "m", cd = 2, range = 0,
        speed = 1.05, sight = 5, radius = 0.66, pop = 3, time = 45, cost = {wood = 260, gold = 40}, cargo = 10,
        from = "workshop", key = "C",
    },
    -- goes from market to market on its own and comes home with gold
    cart = {
        order = 18, class = "trade", passive = true, trade = true, hp = 110, arm = {0, 2}, atk = 0, dmg = "m", cd = 2, range = 0,
        speed = 1.3, sight = 6, radius = 0.46, pop = 1, time = 26, cost = {wood = 90, food = 40},
        from = "market", key = "Z",
    },
}
-- a warship once the realm's gunsmiths have been at it
SK.ShipGuns = {atk = 44, dmg = "s", cd = 4.2, range = 9.5, bld = 0.9, splash = 0.7, proj = "ball", bonus = {ship = 26}}

-- Buildings. w/h footprint in cells. "walk" = units walk over it (farms).
-- drop = resources accepted at this building.
SK.Buildings = {
    keep = {
        order = 1, w = 6, h = 6, hp = 2400, cost = {wood = 400, stone = 300}, time = 120, pop = 10,
        drop = {wood = true, stone = true, iron = true, food = true, gold = true}, trains = {"peasant"},
        techs = {"wheelbarrow", "masonry", "levy"}, shoot = {range = 8.5, atk = 6, cd = 2.2}, sight = 10, key = "K",
    },
    house = {order = 2, w = 3, h = 3, hp = 400, cost = {wood = 50}, time = 20, pop = 5, sight = 4, key = "H"},
    lumbercamp = {
        order = 3, w = 3, h = 3, hp = 500, cost = {wood = 80}, time = 22, drop = {wood = true},
        techs = {"axe", "saw", "nursery"}, sight = 5, key = "L",
    },
    minecamp = {
        order = 4, w = 3, h = 3, hp = 500, cost = {wood = 80}, time = 22, drop = {stone = true, iron = true, gold = true},
        techs = {"picks", "shaft", "prospect"}, sight = 5, key = "M",
    },
    mill = {
        order = 5, w = 3, h = 3, hp = 500, cost = {wood = 90}, time = 22, drop = {food = true},
        techs = {"plough", "rotation", "openfield"}, sight = 5, key = "N",
    },
    farm = {order = 6, w = 4, h = 4, hp = 150, cost = {wood = 60}, time = 12, walk = true, farm = true, sight = 2, key = "F"},
    barracks = {
        order = 7, w = 4, h = 4, hp = 1200, cost = {wood = 150}, time = 40, trains = {"spearman", "swordsman"},
        techs = {"shields"}, sight = 5, key = "B",
    },
    range = {order = 8, w = 4, h = 4, hp = 1000, cost = {wood = 160}, time = 40, trains = {"archer"},
        techs = {"longbow"}, sight = 5, key = "R"},
    stable = {
        order = 9, w = 4, h = 4, hp = 1100, cost = {wood = 170, stone = 30}, time = 45, trains = {"knight"},
        techs = {"horseshoes"}, sight = 5, key = "T",
    },
    workshop = {
        order = 10, w = 4, h = 4, hp = 1100, cost = {wood = 200, iron = 40}, time = 50, trains = {"ram", "catapult", "trojan"},
        techs = {"ironram"}, sight = 5, key = "G",
    },
    smithy = {
        order = 11, w = 3, h = 3, hp = 900, cost = {wood = 120, stone = 40}, time = 40,
        techs = {"forging", "forging2", "fletching", "mail", "plate", "barding", "arrowslits", "gunpowder", "steel"}, sight = 5, key = "J",
    },
    tower = {
        order = 12, w = 2, h = 2, hp = 800, cost = {wood = 40, stone = 125}, time = 40,
        shoot = {range = 9, atk = 7, cd = 1.8}, sight = 11, overWall = true, key = "V",
    },
    palisade = {order = 13, w = 1, h = 1, hp = 260, cost = {wood = 6}, time = 3, wall = true, sight = 2, key = "C"},
    wall = {order = 14, w = 1, h = 1, hp = 900, cost = {stone = 10}, time = 6, wall = true, sight = 2, key = "X"},
    pgate = {order = 15, w = 3, h = 1, hp = 600, cost = {wood = 40}, time = 14, gate = true, sight = 3, overWall = true, key = "P"},
    sgate = {order = 16, w = 3, h = 1, hp = 1800, cost = {stone = 50}, time = 25, gate = true, sight = 3, overWall = true, key = "I"},
    -- on dry land, touching the water
    port = {
        order = 17, w = 4, h = 4, hp = 1200, cost = {wood = 180}, time = 45, trains = {"transport", "warship"},
        techs = {"holds", "shipguns"}, sight = 7, port = true, key = "O",
    },
    -- the wounded who rest beside it mend on their own; the doctors go out to the others
    infirmary = {
        order = 18, w = 3, h = 3, hp = 700, cost = {wood = 130, stone = 40}, time = 35, trains = {"doctor"},
        techs = {"medicine"}, sight = 5, key = "D", ward = 6,
    },
    foundry = {
        order = 19, w = 4, h = 4, hp = 1300, cost = {wood = 220, stone = 180, iron = 120}, time = 60, trains = {"musketeer", "cannon"},
        sight = 5, key = "Y", need = "gunpowder",
    },
    -- the heart of a free village: never built and never broken, only taken
    hall = {order = 20, w = 4, h = 4, hp = 2000, cost = {}, time = 1, pop = 5, sight = 8, hall = true,
        drop = {wood = true, stone = true, iron = true, food = true, gold = true}},
    -- goods change hands for gold, and the carts set out from here
    market = {
        order = 21, w = 4, h = 4, hp = 900, cost = {wood = 175}, time = 40, trains = {"cart"}, techs = {"coinage", "guild"},
        drop = {gold = true}, sight = 5, market = true, key = "U",
    },
    -- beside the water: like a field that never runs dry, with room for three
    fishery = {
        order = 22, w = 3, h = 3, hp = 500, cost = {wood = 110}, time = 24, farm = true, fish = true, hands = 3,
        drop = {food = true}, techs = {"nets"}, sight = 5, key = "X",
    },
    -- one to a field, on its edge: eggs without anybody lifting a finger
    coop = {order = 23, w = 2, h = 2, hp = 180, cost = {wood = 75, food = 25}, time = 14, coop = true, sight = 2, key = "G"},
    -- drawn as a line. A bridge turns water into ground (and carries walls); a road is walked faster by everyone
    bridge = {order = 24, w = 1, h = 1, hp = 420, cost = {wood = 8}, time = 3.5, line = true, deck = true, sight = 2, key = "B"},
    road = {order = 25, w = 1, h = 1, hp = 60, cost = {stone = 1}, time = 0.8, line = true, road = true, walk = true, sight = 0, key = "Z"},
}
SK.FISH_RATE = 0.66
SK.COOP_FOOD, SK.COOP_EVERY, SK.COOP_NEAR = 7, 30, 3     -- eggs, seconds between two baskets, cells from the field
SK.ROAD_SPEED, SK.ROAD_COST = 1.4, 0.7
SK.BRIDGE_MAX = 40
SK.TALL_WALL = 1.8        -- how much farther an archer reaches from the top of a wall
-- the king's command: what his soldiers around him gain, how far his voice carries, and the wait between two commands
SK.KING_CMDS = {"war", "guard"}
SK.KING_R, SK.KING_WAR, SK.KING_GUARD, SK.KING_WAIT = 8, 0.25, 0.25, 8
function SK.HearsKing(d) return SK.IsSoldier(d) and d.class ~= "royal" end
SK.WALL_COVER = 0.55      -- and how much of a blow gets through to him there

-- Technologies. eff = list of {modifier, value}
SK.Techs = {
    wheelbarrow = {at = "keep", cost = {food = 150, wood = 50}, time = 40, eff = {{"carry", 5}, {"wspeed", 0.1}}},
    masonry = {at = "keep", cost = {stone = 150, wood = 100}, time = 50, eff = {{"bldhp", 0.2}}},
    axe = {at = "lumbercamp", cost = {food = 100, wood = 50}, time = 30, eff = {{"g_wood", 0.2}}},
    saw = {at = "lumbercamp", cost = {food = 200, wood = 100}, time = 45, eff = {{"g_wood", 0.2}}, req = "axe"},
    picks = {at = "minecamp", cost = {food = 100, wood = 75}, time = 30, eff = {{"g_stone", 0.2}, {"g_iron", 0.2}, {"g_gold", 0.2}}},
    shaft = {at = "minecamp", cost = {food = 200, wood = 150}, time = 45, eff = {{"g_stone", 0.2}, {"g_iron", 0.2}, {"g_gold", 0.2}}, req = "picks"},
    plough = {at = "mill", cost = {food = 100, wood = 75}, time = 35, eff = {{"g_food", 0.25}}},
    -- one more pair of hands on every farm, then one more again
    rotation = {at = "mill", cost = {food = 150, wood = 125}, time = 40, eff = {{"farmhands", 1}}},
    openfield = {at = "mill", cost = {food = 250, wood = 200}, time = 55, eff = {{"farmhands", 1}}, req = "rotation"},
    -- the camps plant and open faster, and keep more standing around them
    nursery = {at = "lumbercamp", cost = {food = 150, wood = 100}, time = 40, eff = {{"grove", 1}}},
    prospect = {at = "minecamp", cost = {food = 150, wood = 125}, time = 45, eff = {{"seam", 1}}},
    forging = {at = "smithy", cost = {food = 150, iron = 50}, time = 40, eff = {{"matk", 1}}},
    forging2 = {at = "smithy", cost = {food = 250, iron = 120}, time = 55, eff = {{"matk", 2}}, req = "forging"},
    fletching = {at = "smithy", cost = {food = 100, wood = 50}, time = 40, eff = {{"ratk", 1}, {"rrange", 1}}},
    mail = {at = "smithy", cost = {food = 150, iron = 75}, time = 45, eff = {{"inf_m", 1}, {"inf_p", 1}}},
    plate = {at = "smithy", cost = {food = 250, iron = 150}, time = 60, eff = {{"inf_m", 1}, {"inf_p", 2}}, req = "mail"},
    barding = {at = "smithy", cost = {food = 200, iron = 100}, time = 50, eff = {{"cav_m", 1}, {"cav_p", 2}}},
    arrowslits = {at = "smithy", cost = {wood = 150, stone = 100}, time = 45, eff = {{"tower", 3}}},
    shields = {at = "barracks", cost = {food = 150, wood = 100}, time = 40, eff = {{"guard", 1}}},
    gunpowder = {at = "smithy", cost = {food = 450, wood = 250, iron = 350}, time = 100, eff = {{"powder", 1}}, req = "forging2"},
    medicine = {at = "infirmary", cost = {food = 180, iron = 60}, time = 40, eff = {{"heal", 0.6}}},
    -- paid in gold
    levy = {at = "keep", cost = {food = 300, gold = 150}, time = 50, eff = {{"train", 0.25}}},
    longbow = {at = "range", cost = {wood = 200, gold = 100}, time = 45, eff = {{"ratk", 1}, {"rrange", 1}}, req = "fletching"},
    horseshoes = {at = "stable", cost = {food = 150, iron = 80}, time = 35, eff = {{"cavspeed", 0.15}}},
    ironram = {at = "workshop", cost = {iron = 120, gold = 60}, time = 40, eff = {{"siege", 0.25}}},
    steel = {at = "smithy", cost = {iron = 250, gold = 200}, time = 70, eff = {{"matk", 3}}, req = "forging2"},
    holds = {at = "port", cost = {wood = 200, gold = 50}, time = 40, eff = {{"hold", 8}}},
    shipguns = {at = "port", cost = {iron = 250, gold = 120}, time = 60, eff = {{"shipguns", 1}}, req = "gunpowder"},
    coinage = {at = "market", cost = {food = 150, wood = 100}, time = 35, eff = {{"fee", 0.15}}},
    guild = {at = "market", cost = {wood = 150, gold = 100}, time = 45, eff = {{"caravan", 0.4}}},
    nets = {at = "fishery", cost = {food = 100, wood = 100}, time = 35, eff = {{"g_fish", 0.3}}},
}
-- What the market gives and takes: gold for a hundred of each, before its own cut. Every deal moves the price, and
-- the price finds its way back in time.
SK.PRICES = {wood = 50, stone = 70, iron = 90, food = 45}
SK.TRADE_LOT, SK.TRADE_FEE, SK.TRADE_STEP = 100, 0.3, 0.05
-- gold for one lot at price p (1 = as usual), after the market's cut; off: how much of the cut the coins of the realm save
function SK.DealGold(res, p, buy, off)
    local fee = math.max(0, SK.TRADE_FEE - (off or 0))
    local g = SK.PRICES[res] * p
    if buy then return math.ceil(g * (1 + fee)) end
    return math.max(1, math.floor(g * (1 - fee)))
end

-- Resource nodes. amt = amount per node; rate = base gather per second.
SK.Nodes = {
    tree = {res = "wood", amt = 120, rate = 0.62},
    stone = {res = "stone", amt = 260, rate = 0.48},
    iron = {res = "iron", amt = 220, rate = 0.42},
    berries = {res = "food", amt = 140, rate = 0.55},
    gold = {res = "gold", amt = 200, rate = 0.36},
}
-- A farm close to a finished mill of its own realm yields more: the grain does not travel far.
SK.MILL_NEAR, SK.MILL_BONUS = 7, 0.3
-- What a camp brings back. A lumber camp sets saplings out around it and a mining camp opens new seams:
-- one every "every" seconds, ready after "grow" seconds, never more than "cap" of its own standing at once.
SK.Groves = {
    lumbercamp = {kinds = {"tree"}, every = 24, grow = 70, cap = 8, amt = 100, near = 2, far = 6},
    minecamp = {kinds = {"stone", "iron"}, deep = "gold", every = 38, grow = 45, cap = 5, amt = 130, near = 2, far = 5},
}
-- A house grows two times, floor by floor: what each step costs and what it adds.
SK.HouseUp = {
    {cost = {wood = 70}, time = 18, pop = 3, hp = 150},
    {cost = {wood = 110, stone = 40}, time = 26, pop = 4, hp = 250},
}
-- Trained shields: how often a blow from the front is caught, and how long before the arm is ready again
SK.GUARD = {m = 0.45, p = 0.3, rest = 1.7, dur = 0.62}
SK.FARM_RATE = 0.5
SK.CARRY = 10
SK.BUILD_RATE = 1        -- one builder finishes "time" seconds of work per second
SK.REPAIR_RATE = 3       -- hp per second per builder (costs nothing)

-- Every unit/building class bonus for buildings: atk * bld
SK.TICK = 0.1

SK.START_RES = {
    low = {wood = 150, stone = 50, iron = 0, food = 100, gold = 0},
    standard = {wood = 250, stone = 150, iron = 60, food = 200, gold = 30},
    high = {wood = 1000, stone = 600, iron = 400, food = 1000, gold = 300},
}

SK.AI_LEVELS = {"easy", "normal", "hard", "brutal"}

-- Default match settings (the lobby edits a copy).
function SK.DefaultSettings()
    return {
        startRes = "standard",
        popCap = 200,
        towers = 12,            -- how many towers a realm may have at once; 0 = as many as it can pay for
        fog = true,
        victory = "conquest",   -- conquest | keep | king | dom | time | colony
        minutes = 30,           -- how long a match against the clock lasts
        speed = 1,              -- 1, 1.5, 2
        peace = 0,              -- minutes nobody can attack
        refog = false,          -- true: the fog closes again behind the troops
        voice = "all",          -- all: everyone hears everyone | allies: only your own side
        reveal = false,
        mountains = 1,          -- 0 none, 1 some, 2 many (raised maps only; drawn maps bring their own)
        water = 1,              -- 0 none, 1 a river or a lake, 2 plenty (raised maps only, and only where the map is dry)
        caravans = true,        -- merchants on the road between villages and markets
        chests = true,          -- old chests with materials scattered over the field
        resources = 1,          -- 0 scarce, 1 normal, 2 plenty
        villages = true,        -- free villages to take
        wild = 1,               -- animals: 0 none, 1 some, 2 many
        night = true,           -- day turns to night and back
        missions = true,        -- small tasks that pay in materials
        autodef = true,         -- idle soldiers answer when something of ours is hit
        pace = 1,               -- how often the computer marches: 0 calm, 1 normal, 2 relentless
        seed = 0,
    }
end

-- rules a drawn map may carry with it
SK.MAP_RULES = {"startRes", "popCap", "victory", "speed", "peace", "fog", "refog", "reveal", "chests",
    "minutes", "resources", "villages", "wild", "night", "missions", "autodef", "pace", "towers", "caravans"}
SK.TOWER_CAPS = {3, 6, 9, 12, 16, 24, 0}
SK.POP_CAPS = {50, 75, 100, 150, 200, 250, 300, 400}
SK.MODES = {"conquest", "keep", "king", "dom", "time", "colony"}
SK.VILLAGE_R = 7.5          -- how close soldiers have to stand to take a village, in cells
SK.DOM_GOAL = 900           -- points that end a match over the villages

SK.DAY, SK.DUSK, SK.NIGHTFALL = 330, 30, 150     -- seconds of light, of dusk or dawn, and of dark
SK.CYCLE = SK.DAY + SK.NIGHTFALL + SK.DUSK * 2

-- 0 in full day, 1 in the dead of night, in between at dusk and dawn; and which day of the war it is
function SK.NightAt(t)
    local c = t % SK.CYCLE
    local n = 0
    if c < SK.DAY then n = 0
    elseif c < SK.DAY + SK.DUSK then n = (c - SK.DAY) / SK.DUSK
    elseif c < SK.DAY + SK.DUSK + SK.NIGHTFALL then n = 1
    else n = 1 - (c - SK.DAY - SK.DUSK - SK.NIGHTFALL) / SK.DUSK end
    return n * n * (3 - 2 * n), math.floor(t / SK.CYCLE) + 1
end

-- who fights on foot, on horse or behind an engine (not workers, healers, animals or ships)
function SK.IsSoldier(d) return d.class ~= "worker" and d.class ~= "healer" and d.class ~= "beast" and d.class ~= "ship" and d.class ~= "trade" end
SK.MISSION_IDX = {}
SK.MISSION_KINDS = {"train", "build", "house", "farm", "tower", "wood", "stone", "iron", "food", "hunt", "beast", "chest", "tech", "village", "kill", "raze", "gold", "raid"}

for i, k in ipairs(SK.MISSION_KINDS) do SK.MISSION_IDX[k] = i end

-- how tall each building stands, in world units: indoors it must fit under the ceiling
for t, z in pairs({keep = 340, house = 126, lumbercamp = 88, minecamp = 86, mill = 176, farm = 60, barracks = 149, range = 118, stable = 124, workshop = 155, smithy = 133, tower = 297, port = 141, pgate = 170, sgate = 157, palisade = 105, wall = 130,
    infirmary = 130, foundry = 150, hall = 190, market = 150, fishery = 120, coop = 60, bridge = 0, road = 0}) do
    SK.Buildings[t].tall = z
end

-- sorted id lists, handy for menus
local function sortedKeys(t)
    local out = {}
    for k in pairs(t) do out[#out + 1] = k end
    table.sort(out, function(a, b) return (t[a].order or 99) < (t[b].order or 99) end)
    return out
end
SK.UnitList = sortedKeys(SK.Units)
SK.BuildingList = sortedKeys(SK.Buildings)
SK.TechList = {"wheelbarrow", "masonry", "axe", "saw", "picks", "shaft", "plough", "forging", "forging2",
    "fletching", "mail", "plate", "barding", "arrowslits", "shields", "rotation", "openfield", "nursery", "prospect", "gunpowder", "medicine",
    "levy", "longbow", "horseshoes", "ironram", "steel", "holds", "shipguns", "coinage", "guild", "nets"}

for id, d in pairs(SK.Units) do d.id = id end
-- the same warship, read with its guns on
SK.ShipGuns.id = "warship"
setmetatable(SK.ShipGuns, {__index = SK.Units.warship})
for id, d in pairs(SK.Buildings) do d.id = id end
for id, d in pairs(SK.Techs) do d.id = id end
