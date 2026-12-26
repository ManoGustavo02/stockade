-- Stockade: a medieval real-time strategy gamemode.
GM.Name = "Stockade"
GM.Author = "Mano Gustavo"
GM.Email = ""
GM.Website = ""
GM.TeamBased = false

SK = SK or {}
SK.Version = "1.4.2"

SK.Files = {
    shared = {"core/sh_defs.lua", "core/sh_grid.lua", "core/sh_works.lua", "core/sh_match.lua", "core/sh_terrain.lua", "sh_lang.lua",
        "sh_lang_es.lua", "sh_lang_fr.lua", "sh_lang_de.lua", "sh_lang_pl.lua", "sh_lang_tr.lua", "sh_lang_uk.lua", "sh_lang_ru.lua", "sh_lang_zh.lua",
        "sh_perm.lua", "sh_net.lua",
        "sh_rigs.lua", "sh_rigs2.lua", "sh_rigs3.lua", "sh_props.lua", "sh_props2.lua", "sh_walk.lua"},
    server = {"core/sh_sim.lua", "core/sh_men.lua", "core/sh_wild.lua", "core/sh_trade.lua", "core/sh_ai.lua", "core/sh_water.lua", "core/sh_scenario.lua", "sv_store.lua", "sv_field.lua",
        "sv_lobby.lua", "sv_match.lua", "sv_orders.lua", "sv_editor.lua", "sv_player.lua"},
    client = {"cl_fonts.lua", "cl_uidata.lua", "cl_icons.lua", "cl_ui.lua", "cl_sound.lua", "cl_state.lua", "cl_assets.lua",
        "cl_mountain.lua", "cl_world.lua", "cl_water.lua", "cl_works.lua", "cl_life.lua", "cl_smoke.lua", "cl_fx.lua", "cl_cam.lua", "cl_input.lua", "cl_hud.lua", "cl_walk.lua", "cl_tags.lua", "cl_admin.lua", "cl_arms.lua", "cl_lobby.lua", "cl_results.lua",
        "cl_manual.lua", "cl_editor.lua", "cl_settings.lua", "cl_voice.lua"},
}

local base = GM.FolderName .. "/gamemode/"
for _, f in ipairs(SK.Files.shared) do
    if SERVER then AddCSLuaFile(f) end
    include(f)
end
if SERVER then
    for _, f in ipairs(SK.Files.client) do AddCSLuaFile(f) end
    for _, f in ipairs(SK.Files.server) do include(f) end
else
    for _, f in ipairs(SK.Files.client) do include(f) end
end

-- no damage between commanders, no noclip abuse, no flashlight spam: this is a strategy game
function GM:PlayerShouldTakeDamage() return false end
-- Flying: an admin mod answers first through its own hook. What reaches here is the game's own rule,
-- and landing is always allowed: whoever took off has to be able to come down with the same key.
function GM:PlayerNoClip(ply, on)
    if not ply:Alive() or ply:InVehicle() then return false end
    if ply:GetNWString("SKMode", "") == "command" then return false end -- at the table the body waits up there
    if not on then return true end
    return ply:IsAdmin()
end
function GM:CanPlayerSuicide() return false end

-- No props, no tools, no spawn or context menu while Stockade runs. Not hidden behind a warning:
-- the keys simply do nothing, as if the menus were never there (the game's own hotkeys still work).
local NOMENU = {["+menu"] = true, ["+menu_context"] = true, ["gm_showspawnmenu"] = true, ["gm_showcontextmenu"] = true,
    ["undo"] = true, ["gmod_undo"] = true}
if CLIENT then
    local function no() return false end
    hook.Add("SpawnMenuOpen", "Stockade_NoSpawnMenu", no)
    hook.Add("ContextMenuOpen", "Stockade_NoContextMenu", no)
    hook.Add("SpawnMenuEnabled", "Stockade_NoSpawnMenu", no)
    hook.Add("PlayerBindPress", "Stockade_NoMenus", function(ply, bind, pressed)
        local b = string.lower(string.Trim(bind or ""))
        if NOMENU[b] or NOMENU[string.match(b, "^[^%s;]+") or ""] then return true end
    end)
    -- some addon may have built one already: keep it shut
    timer.Create("Stockade_NoMenus", 1, 0, function()
        for _, m in ipairs({g_SpawnMenu, g_ContextMenu}) do
            if IsValid(m) and m:IsVisible() then m:Hide() end
        end
    end)
    function GM:SpawnMenuOpen() return false end
    function GM:ContextMenuOpen() return false end
else
    local function no() return false end
    for _, h in ipairs({"PlayerSpawnObject", "PlayerSpawnProp", "PlayerSpawnSENT", "PlayerSpawnSWEP", "PlayerGiveSWEP",
        "PlayerSpawnNPC", "PlayerSpawnVehicle", "PlayerSpawnEffect", "PlayerSpawnRagdoll", "CanTool", "CanProperty",
        "CanDrive", "PhysgunPickup", "CanPlayerUnfreeze"}) do
        hook.Add(h, "Stockade_NoSandbox", no)
    end
end
