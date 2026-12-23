AddCSLuaFile("cl_init.lua")
AddCSLuaFile("shared.lua")
include("shared.lua")

-- fonts ship with the addon; clients get them from the Workshop download
resource.AddFile("resource/fonts/stockade_title.ttf")
resource.AddFile("resource/fonts/stockade_body.ttf")
resource.AddFile("resource/fonts/stockade_body_bold.ttf")
for _, ext in ipairs({"png", "jpg"}) do
    for _, f in ipairs(file.Find("materials/stockade/*." .. ext, "GAME") or {}) do
        resource.AddFile("materials/stockade/" .. f)
    end
end
for _, f in ipairs(file.Find("sound/stockade/*.ogg", "GAME") or {}) do
    resource.AddFile("sound/stockade/" .. f)
end
MsgC(Color(214, 170, 92), "[Stockade] v" .. SK.Version .. " loaded\n")
