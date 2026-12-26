-- Stockade: sounds. Our own recordings (CC0) for the medieval things, the game's own for wood and stone.
SK = SK or {}
SK.Snd = SK.Snd or {}
local Snd = SK.Snd

local cvVol = CreateClientConVar("stockade_volume", "0.8", true, false, "Stockade sound volume", 0, 1)
Snd.cvVol = cvVol

Snd.list = {
    -- interface
    click = {"stockade/ui_click.ogg"},
    hover = {"stockade/ui_tick.ogg"},
    deny = {"stockade/ui_deny.ogg"},
    notice = {"stockade/ui_page.ogg"},
    place = {"stockade/place.ogg"},
    -- news from the field
    alert = {"stockade/horn_alert.ogg"},
    ready = {"stockade/ready.ogg"},
    built = {"stockade/built.ogg"},
    tech = {"stockade/tech.ogg"},
    defeat = {"stockade/defeat.ogg"},
    victory = {"stockade/victory.ogg"},
    start = {"stockade/start.ogg"},
    -- orders
    ack_move = {"stockade/ack_move.ogg"},
    ack_attack = {"stockade/ack_attack.ogg"},
    -- the field
    bow = {"stockade/bow1.ogg", "stockade/bow2.ogg"},
    catapult = {"stockade/catapult.ogg"},
    sword = {"stockade/sword1.ogg", "stockade/sword2.ogg", "stockade/sword3.ogg"},
    chop = {"stockade/chop1.ogg", "stockade/chop2.ogg"},
    pick = {"stockade/pick1.ogg", "stockade/pick2.ogg"},
    hammer = {"stockade/hammer1.ogg", "stockade/hammer2.ogg"},
    arrowhit = {"weapons/crossbow/hitbod1.wav", "weapons/crossbow/hitbod2.wav"},
    shield = {"physics/metal/metal_solid_impact_hard1.wav", "physics/metal/metal_solid_impact_hard4.wav", "physics/metal/metal_solid_impact_hard5.wav"},
    blow = {"physics/body/body_medium_impact_soft1.wav", "physics/body/body_medium_impact_soft3.wav", "physics/body/body_medium_impact_soft5.wav", "physics/body/body_medium_impact_soft6.wav"},
    death = {"stockade/fall1.ogg", "stockade/fall2.ogg"},
    horse = {"stockade/horse.ogg"},
    musket = {"stockade/musket1.ogg", "stockade/musket2.ogg"},
    cannon = {"stockade/cannon1.ogg", "stockade/cannon2.ogg"},
    howl = {"stockade/howl.ogg"},
    wolf = {"stockade/wolf1.ogg", "stockade/wolf2.ogg"},
    yelp = {"stockade/yelp.ogg"},
    -- only one-shots here: growl_high.wav loops for ever and nobody can stop it once it plays
    bear = {"npc/antlion_guard/frustrated_growl1.wav", "npc/antlion_guard/frustrated_growl3.wav", "npc/antlion_guard/angry1.wav"},
    hitwood = {"physics/wood/wood_box_impact_hard1.wav", "physics/wood/wood_box_impact_hard2.wav", "physics/wood/wood_box_impact_hard3.wav"},
    ram = {"physics/wood/wood_crate_impact_hard2.wav", "physics/wood/wood_crate_impact_hard3.wav"},
    impact = {"physics/concrete/boulder_impact_hard1.wav", "physics/concrete/boulder_impact_hard2.wav", "physics/concrete/boulder_impact_hard3.wav"},
    breakwood = {"physics/wood/wood_crate_break1.wav", "physics/wood/wood_crate_break3.wav"},
    collapse_wood = {"physics/wood/wood_furniture_break1.wav", "physics/wood/wood_furniture_break2.wav"},
    collapse_stone = {"physics/concrete/concrete_break2.wav", "physics/concrete/concrete_break3.wav"},
    chest = {"stockade/chest_open.ogg"},
    lootwood = {"physics/wood/wood_box_impact_soft1.wav", "physics/wood/wood_box_impact_soft2.wav", "physics/wood/wood_box_impact_soft3.wav"},
    lootstone = {"physics/concrete/rock_impact_soft1.wav", "physics/concrete/rock_impact_soft2.wav", "physics/concrete/rock_impact_soft3.wav"},
    lootiron = {"physics/metal/metal_solid_impact_soft1.wav", "physics/metal/metal_solid_impact_soft2.wav", "physics/metal/metal_solid_impact_soft3.wav"},
    plop = {"ambient/water/drip1.wav", "ambient/water/drip2.wav", "ambient/water/drip3.wav", "ambient/water/drip4.wav"},
    splash = {"ambient/water/water_splash1.wav", "ambient/water/water_splash2.wav", "ambient/water/water_splash3.wav"},
    treefall = {"physics/wood/wood_plank_break1.wav", "physics/wood/wood_plank_break3.wav"},
}

local function pick(name)
    local l = Snd.list[name]
    if not l then return nil end
    return l[math.random(#l)]
end

local last = {}
-- flat interface sound
function Snd.Play(name, vol)
    local now = SysTime()
    if last[name] and now - last[name] < 0.06 then return end
    last[name] = now
    local p = pick(name)
    if not p then return end
    local v = (vol or 1) * cvVol:GetFloat()
    if v <= 0 then return end
    sound.PlayFile("sound/" .. p, "noplay", function(ch)
        if IsValid(ch) then ch:SetVolume(v) ch:Play() end
    end)
end

-- a sound out on the field; the engine fades it with distance from the camera
local budget, budgetT = 0, 0
function Snd.Play3D(name, pos, vol)
    local now = SysTime()
    if now - budgetT > 0.1 then budget, budgetT = 0, now end
    budget = budget + 1
    -- (a slow machine gets fewer blows at once: each one costs it a moment)
    if budget > ((SK.World and SK.World.pace or 17) > 40 and 3 or 6) then return end
    local p = pick(name)
    if not p then return end
    local v = (vol or 1) * cvVol:GetFloat()
    if v <= 0 then return end
    sound.Play(p, pos, 85, math.random(92, 108), v)
end
