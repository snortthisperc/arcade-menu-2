-- Arcade Games Addon Initialization
if SERVER then return end

-- Create global namespace
ArcadeGames = ArcadeGames or {}
ArcadeGames.Games = {}
ArcadeGames.ActiveGame = nil
ArcadeGames.Version = "1.0.0"
ArcadeGames.Debug = true

-- Debug function
function ArcadeGames.DebugPrint(msg)
    if ArcadeGames.Debug then
        print("[Arcade Games] " .. msg)
    end
end

ArcadeGames.DebugPrint("Initializing Arcade Games v" .. ArcadeGames.Version)

-- Try to load core files directly
local function LoadFile(filePath)
    local success, errorMsg = pcall(function()
        include(filePath)
    end)
    
    if success then
        ArcadeGames.DebugPrint("Successfully loaded: " .. filePath)
        return true
    else
        ArcadeGames.DebugPrint("Failed to load: " .. filePath .. " - " .. tostring(errorMsg))
        
        -- Try alternative loading method
        local content = file.Read("addons/arcade_games/lua/" .. filePath, "GAME")
        if content then
            ArcadeGames.DebugPrint("Loading via file.Read: " .. filePath)
            RunString(content, filePath)
            return true
        else
            ArcadeGames.DebugPrint("Could not find file: " .. filePath)
            return false
        end
    end
end

-- Check if standalone mode is needed
local coreFilesLoaded = true

-- Try loading core files
coreFilesLoaded = LoadFile("arcade/core/game_base.lua") and coreFilesLoaded
coreFilesLoaded = LoadFile("arcade/core/ui_manager.lua") and coreFilesLoaded
coreFilesLoaded = LoadFile("arcade/core/arcade_manager.lua") and coreFilesLoaded

-- If core files failed to load, try standalone mode
if not coreFilesLoaded then
    ArcadeGames.DebugPrint("Core files failed to load, trying standalone mode...")
    LoadFile("autorun/arcade_standalone.lua")
end

-- Create a fallback manager if needed
if not ArcadeGames.Manager then
    ArcadeGames.DebugPrint("Creating fallback manager...")
    
    -- Create a minimal manager
    ArcadeGames.Manager = {
        Games = {}
    }
    
    function ArcadeGames.Manager:OpenMenu()
        -- Create a simple menu
        local frame = vgui.Create("DFrame")
        frame:SetSize(600, 400)
        frame:Center()
        frame:SetTitle("Arcade Games (Fallback Mode)")
        frame:MakePopup()
        
        local label = vgui.Create("DLabel", frame)
        label:SetPos(20, 50)
        label:SetSize(560, 30)
        label:SetText("Failed to load arcade games properly. Check console for errors.")
        
        local closeBtn = vgui.Create("DButton", frame)
        closeBtn:SetPos(250, 300)
        closeBtn:SetSize(100, 30)
        closeBtn:SetText("Close")
        closeBtn.DoClick = function()
            frame:Close()
        end
    end
    
    function ArcadeGames.Manager:RegisterGame(game)
        self.Games[game.name] = game
        ArcadeGames.DebugPrint("Registered game: " .. game.displayName)
    end
end

-- Console command to open arcade
concommand.Add("arcade_open", function()
    if ArcadeGames and ArcadeGames.Manager then
        ArcadeGames.Manager:OpenMenu()
    else
        ArcadeGames.DebugPrint("Error: Manager not initialized")
    end
end)

ArcadeGames.DebugPrint("Initialization complete. Use 'arcade_open' to play.")

--[[


Features Implemented
Modular Game System: Easy to add new games by extending the GameBase class
Performance Optimized: Games only run when active, proper cleanup
Persistent High Scores: Saves high scores to data files
Responsive Controls: Supports both keyboard and mouse input
Scalable UI: Games scale to fit the display panel
Pause/Resume Functionality: All games support pausing
Professional UI: Clean, organized interface with game selection

garrysmod/addons/arcade_games/
├── lua/
│   ├── autorun/
│   │   └── arcade_init.lua
│   ├── arcade/
│   │   ├── core/
│   │   │   ├── arcade_manager.lua
│   │   │   ├── game_base.lua
│   │   │   └── ui_manager.lua
│   │   └── games/
│   │       ├── pacman/
│   │       │   └── pacman.lua
│   │       ├── flappybird/
│   │       │   └── flappybird.lua
│   │       └── templerun/
│   │           └── templerun.lua
├── materials/
│   └── arcade/
│       ├── pacman/
│       │   ├── pacman.png
│       │   ├── ghost.png
│       │   ├── pellet.png
│       │   └── wall.png
│       ├── flappybird/
│       │   ├── bird.png
│       │   ├── pipe.png
│       │   └── background.png
│       └── templerun/
│           ├── runner.png
│           ├── obstacle.png
│           └── ground.png
└── addon.json


]]