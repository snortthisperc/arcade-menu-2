if SERVER then return end

print("[Arcade Games] Loading standalone version...")

-- Create global namespace
ArcadeGames = ArcadeGames or {}
ArcadeGames.Games = {}
ArcadeGames.ActiveGame = nil
ArcadeGames.UI = nil
ArcadeGames.Version = "1.0.0"

-- Theme constants
ArcadeGames.Theme = {
    -- Color palette
    Colors = {
        background = Color(15, 20, 35),      -- Dark blue-black
        panel = Color(25, 30, 50),           -- Slightly lighter blue
        panelLight = Color(35, 40, 65),      -- Lighter panel for hover states
        accent = Color(80, 120, 255),        -- Bright blue accent
        accentAlt = Color(255, 80, 120),     -- Pink accent for contrast
        text = Color(230, 230, 240),         -- Off-white text
        textDark = Color(40, 40, 50),        -- Dark text for light backgrounds
        success = Color(80, 200, 120),       -- Green for success actions
        warning = Color(255, 180, 60),       -- Orange for warnings
        danger = Color(255, 80, 80),         -- Red for danger/stop
        highlight = Color(120, 210, 255)     -- Light blue highlight
    },
    
    -- Fonts
    Fonts = {
        title = "ArcadeTitle",
        subtitle = "ArcadeSubtitle",
        text = "ArcadeText",
        score = "ArcadeScore",
        button = "ArcadeButton"
    },
    
    -- Sounds
    Sounds = {
        click = "arcade/ui/click.wav",
        hover = "arcade/ui/hover.wav",
        start = "arcade/ui/start.wav",
        back = "arcade/ui/back.wav"
    },
    
    -- Animation speeds
    Animation = {
        fast = 0.15,
        normal = 0.25,
        slow = 0.4
    }
}

-- Create custom fonts
surface.CreateFont("ArcadeTitle", {
    font = "Roboto",
    size = 48,
    weight = 700,
    antialias = true,
    shadow = true
})

surface.CreateFont("ArcadeSubtitle", {
    font = "Roboto",
    size = 32,
    weight = 600,
    antialias = true
})

surface.CreateFont("ArcadeText", {
    font = "Roboto",
    size = 20,
    weight = 500,
    antialias = true
})

surface.CreateFont("ArcadeScore", {
    font = "Consolas",
    size = 24,
    weight = 700,
    antialias = true
})

surface.CreateFont("ArcadeButton", {
    font = "Roboto",
    size = 22,
    weight = 600,
    antialias = true
})

-- =============================================
-- GAME BASE CLASS
-- =============================================

-- Base class for all arcade games

ArcadeGames.GameBase = {}
ArcadeGames.GameBase.__index = ArcadeGames.GameBase

-- Game states
ArcadeGames.GameBase.STATE_TUTORIAL = 0
ArcadeGames.GameBase.STATE_PLAYING = 1
ArcadeGames.GameBase.STATE_PAUSED = 2
ArcadeGames.GameBase.STATE_GAME_OVER = 3

function ArcadeGames.GameBase:New(name, displayName)
    local game = {}
    setmetatable(game, self)
    
    -- Basic properties
    game.name = name
    game.displayName = displayName
    game.description = "An arcade game"
    game.author = "Unknown"
    game.version = "1.0"
    
    -- Game state
    game.state = self.STATE_TUTORIAL
    game.isRunning = false
    game.isPaused = false
    game.score = 0
    game.highScore = 0
    game.gameTime = 0
    game.lastThink = 0
    
    -- Performance tracking
    game.frameTimeHistory = {}
    game.fps = 0
    game.deltaTimeSmoothed = 0
    
    -- Game area dimensions (will be scaled to fit panel)
    game.gameWidth = 800
    game.gameHeight = 600
    
    -- Asset management
    game.materials = {}
    game.sounds = {}
    game.useTextures = true
    
    -- Load high score
    game:LoadHighScore()
    
    return game
end

function ArcadeGames.GameBase:Initialize()
    -- Override in child classes
    -- This is called when the game is first loaded
end

function ArcadeGames.GameBase:Start()
    self.isRunning = true
    self.isPaused = false
    self.score = 0
    self.gameTime = 0
    self.lastThink = CurTime()
    self:SetState(self.STATE_PLAYING)
    self:OnStart()
end

function ArcadeGames.GameBase:Stop()
    self.isRunning = false
    self:SaveHighScore()
    self:OnStop()
end

function ArcadeGames.GameBase:Pause()
    self.isPaused = not self.isPaused
    
    if self.isPaused then
        self:SetState(self.STATE_PAUSED)
    else
        self:SetState(self.STATE_PLAYING)
    end
    
    self:OnPause(self.isPaused)
end

function ArcadeGames.GameBase:GameOver()
    self:SetState(self.STATE_GAME_OVER)
    self:SaveHighScore()
    self:OnGameOver()
end

function ArcadeGames.GameBase:SetState(newState)
    local oldState = self.state
    self.state = newState
    self:OnStateChanged(oldState, newState)
end

function ArcadeGames.GameBase:Think()
    if not self.isRunning or self.isPaused then return end
    
    -- Calculate delta time with smoothing for consistent physics
    local currentTime = CurTime()
    local deltaTime = currentTime - self.lastThink
    self.lastThink = currentTime
    
    -- Track frame times for smoothing
    table.insert(self.frameTimeHistory, deltaTime)
    if #self.frameTimeHistory > 10 then
        table.remove(self.frameTimeHistory, 1)
    end
    
    -- Calculate smoothed delta time
    local smoothDeltaTime = 0
    for _, dt in ipairs(self.frameTimeHistory) do
        smoothDeltaTime = smoothDeltaTime + dt
    end
    smoothDeltaTime = smoothDeltaTime / #self.frameTimeHistory
    
    -- Cap delta time to prevent physics glitches
    smoothDeltaTime = math.min(smoothDeltaTime, 0.05)
    self.deltaTimeSmoothed = smoothDeltaTime
    
    -- Update game time and FPS
    self.gameTime = self.gameTime + smoothDeltaTime
    self.fps = math.floor(1 / (smoothDeltaTime > 0 and smoothDeltaTime or 0.001))
    
    -- Call game-specific update
    self:OnThink(smoothDeltaTime)
end

function ArcadeGames.GameBase:Paint(w, h)
    -- Calculate scale to fit game area
    local scaleX = w / self.gameWidth
    local scaleY = h / self.gameHeight
    local scale = math.min(scaleX, scaleY)
    
    local gameW = self.gameWidth * scale
    local gameH = self.gameHeight * scale
    local offsetX = (w - gameW) / 2
    local offsetY = (h - gameH) / 2
    
    -- Draw game background
    surface.SetDrawColor(0, 0, 0, 255)
    surface.DrawRect(offsetX, offsetY, gameW, gameH)
    
    -- Set up scaled drawing
    local oldMatrix = Matrix()
    oldMatrix:Scale(Vector(scale, scale, 1))
    oldMatrix:Translate(Vector(offsetX / scale, offsetY / scale, 0))
    
    cam.PushModelMatrix(oldMatrix)
    self:OnPaint(self.gameWidth, self.gameHeight)
    cam.PopModelMatrix()
    
    -- Draw UI overlay
    self:DrawUI(w, h)
    
    -- Draw debug info if enabled
    if ArcadeGames.Debug then
        self:DrawDebugInfo(w, h)
    end
end

function ArcadeGames.GameBase:DrawUI(w, h)
    -- Draw score
    draw.SimpleText("Score: " .. self.score, ArcadeGames.Theme.Fonts.score, 10, 10, ArcadeGames.Theme.Colors.text, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
    draw.SimpleText("High Score: " .. self.highScore, ArcadeGames.Theme.Fonts.text, 10, 40, ArcadeGames.Theme.Colors.accent, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
    
    -- Draw state-specific UI
    if self.state == self.STATE_PAUSED then
        -- Semi-transparent overlay
        surface.SetDrawColor(0, 0, 0, 150)
        surface.DrawRect(0, 0, w, h)
        
        -- Pause text
        draw.SimpleText("PAUSED", ArcadeGames.Theme.Fonts.title, w/2, h/2 - 20, ArcadeGames.Theme.Colors.text, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        draw.SimpleText("Press P to resume", ArcadeGames.Theme.Fonts.text, w/2, h/2 + 20, ArcadeGames.Theme.Colors.text, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    elseif self.state == self.STATE_GAME_OVER then
        -- Semi-transparent overlay
        surface.SetDrawColor(0, 0, 0, 180)
        surface.DrawRect(0, 0, w, h)
        
        -- Game over text
        draw.SimpleText("GAME OVER", ArcadeGames.Theme.Fonts.title, w/2, h/2 - 50, ArcadeGames.Theme.Colors.danger, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        draw.SimpleText("Score: " .. self.score, ArcadeGames.Theme.Fonts.subtitle, w/2, h/2, ArcadeGames.Theme.Colors.text, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        
        if self.score >= self.highScore and self.score > 0 then
            draw.SimpleText("NEW HIGH SCORE!", ArcadeGames.Theme.Fonts.text, w/2, h/2 + 40, ArcadeGames.Theme.Colors.accent, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end
        
        draw.SimpleText("Press SPACE to play again", ArcadeGames.Theme.Fonts.text, w/2, h/2 + 80, ArcadeGames.Theme.Colors.text, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end
end

function ArcadeGames.GameBase:DrawDebugInfo(w, h)
    local debugY = h - 80
    local debugColor = Color(255, 255, 0, 200)
    
    draw.SimpleText("FPS: " .. self.fps, "DermaDefault", 10, debugY, debugColor, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
    draw.SimpleText("Game Time: " .. string.format("%.2f", self.gameTime), "DermaDefault", 10, debugY + 15, debugColor, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
    draw.SimpleText("State: " .. self.state, "DermaDefault", 10, debugY + 30, debugColor, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
    draw.SimpleText("Delta: " .. string.format("%.4f", self.deltaTimeSmoothed), "DermaDefault", 10, debugY + 45, debugColor, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
end

function ArcadeGames.GameBase:LoadMaterial(name, path)
    local mat = Material(path)
    self.materials[name] = mat
    
    if mat:IsError() then
        ArcadeGames.DebugPrint("Failed to load material: " .. path)
        return false
    end
    
    return true
end

function ArcadeGames.GameBase:CheckMaterials()
    self.useTextures = true
    
    for name, mat in pairs(self.materials) do
        if mat:IsError() then
            ArcadeGames.DebugPrint("Material error: " .. name)
            self.useTextures = false
            return false
        end
    end
    
    return true
end

function ArcadeGames.GameBase:OnKeyPress(key)
    -- Handle common key presses
    if key == KEY_P then
        self:Pause()
    elseif key == KEY_SPACE and self.state == self.STATE_GAME_OVER then
        self:Start()
    end
    
    -- Game-specific key handling (override in child classes)
end

function ArcadeGames.GameBase:OnKeyRelease(key)
    -- Override in child classes
end

function ArcadeGames.GameBase:OnMousePress(mouseCode, x, y)
    -- Override in child classes
end

function ArcadeGames.GameBase:OnMouseRelease(mouseCode, x, y)
    -- Override in child classes
end

function ArcadeGames.GameBase:LoadHighScore()
    self.highScore = tonumber(file.Read("arcade_" .. self.name .. "_highscore.txt", "DATA") or "0") or 0
end

function ArcadeGames.GameBase:SaveHighScore()
    if self.score > self.highScore then
        self.highScore = self.score
        file.Write("arcade_" .. self.name .. "_highscore.txt", tostring(self.highScore))
    end
end

-- Methods to override in child classes
function ArcadeGames.GameBase:OnStart() end
function ArcadeGames.GameBase:OnStop() end
function ArcadeGames.GameBase:OnPause(paused) end
function ArcadeGames.GameBase:OnGameOver() end
function ArcadeGames.GameBase:OnThink(deltaTime) end
function ArcadeGames.GameBase:OnPaint(w, h) end
function ArcadeGames.GameBase:OnStateChanged(oldState, newState) end


-- =============================================
-- Enhanced UI Manager
-- =============================================

-- UI Manager for the arcade system

ArcadeGames.UIManager = {}

-- Theme constants
ArcadeGames.Theme = {
    -- Color palette
    Colors = {
        background = Color(15, 20, 35),      -- Dark blue-black
        panel = Color(25, 30, 50),           -- Slightly lighter blue
        panelLight = Color(35, 40, 65),      -- Lighter panel for hover states
        accent = Color(80, 120, 255),        -- Bright blue accent
        accentAlt = Color(255, 80, 120),     -- Pink accent for contrast
        text = Color(230, 230, 240),         -- Off-white text
        textDark = Color(40, 40, 50),        -- Dark text for light backgrounds
        success = Color(80, 200, 120),       -- Green for success actions
        warning = Color(255, 180, 60),       -- Orange for warnings
        danger = Color(255, 80, 80),         -- Red for danger/stop
        highlight = Color(120, 210, 255)     -- Light blue highlight
    },
    
    -- Fonts
    Fonts = {
        title = "ArcadeTitle",
        subtitle = "ArcadeSubtitle",
        text = "ArcadeText",
        score = "ArcadeScore",
        button = "ArcadeButton"
    },
    
    -- Sounds
    Sounds = {
        click = "arcade/ui/click.wav",
        hover = "arcade/ui/hover.wav",
        start = "arcade/ui/start.wav",
        back = "arcade/ui/back.wav"
    },
    
    -- Animation speeds
    Animation = {
        fast = 0.15,
        normal = 0.25,
        slow = 0.4
    }
}

-- Create custom fonts
surface.CreateFont("ArcadeTitle", {
    font = "Roboto",
    size = 48,
    weight = 700,
    antialias = true,
    shadow = true
})

surface.CreateFont("ArcadeSubtitle", {
    font = "Roboto",
    size = 32,
    weight = 600,
    antialias = true
})

surface.CreateFont("ArcadeText", {
    font = "Roboto",
    size = 20,
    weight = 500,
    antialias = true
})

surface.CreateFont("ArcadeScore", {
    font = "Consolas",
    size = 24,
    weight = 700,
    antialias = true
})

surface.CreateFont("ArcadeButton", {
    font = "Roboto",
    size = 22,
    weight = 600,
    antialias = true
})

-- Load UI materials
function ArcadeGames.UIManager:LoadMaterials()
    self.Materials = {
        gamePanel = Material("arcade/ui/game_panel_bg", "smooth"),
        menuBackground = Material("arcade/ui/menu_background", "smooth"),
        buttonNormal = Material("arcade/ui/button_normal", "smooth"),
        buttonHover = Material("arcade/ui/button_hover", "smooth"),
        buttonActive = Material("arcade/ui/button_active", "smooth"),
        logo = Material("arcade/ui/logo", "smooth")
    }
    
    -- Fallback to colored rectangles if materials aren't found
    self.useMaterials = true
    for name, mat in pairs(self.Materials) do
        if mat:IsError() then
            self.useMaterials = false
            ArcadeGames.DebugPrint("Warning: Material " .. name .. " not found, using fallback colors")
            break
        end
    end
end

-- Create a styled button
function ArcadeGames.UIManager:CreateStyledButton(parent, text, x, y, w, h, color)
    local btn = vgui.Create("DButton", parent)
    btn:SetText(text)
    btn:SetPos(x, y)
    btn:SetSize(w, h)
    btn:SetFont(ArcadeGames.Theme.Fonts.button)
    btn:SetTextColor(ArcadeGames.Theme.Colors.text)
    btn:SetContentAlignment(5) -- Center
    
    color = color or ArcadeGames.Theme.Colors.accent
    
    -- Custom paint function for the button
    btn.Paint = function(self, w, h)
        local btnColor = color
        
        if self:IsDown() then
            btnColor = Color(color.r * 0.7, color.g * 0.7, color.b * 0.7)
        elseif self:IsHovered() then
            btnColor = Color(math.min(color.r * 1.2, 255), math.min(color.g * 1.2, 255), math.min(color.b * 1.2, 255))
        end
        
        draw.RoundedBox(6, 0, 0, w, h, btnColor)
        
        -- Add a subtle gradient
        local gradientColor = Color(255, 255, 255, 20)
        surface.SetDrawColor(gradientColor)
        surface.DrawRect(0, 0, w, h/2)
    end
    
    -- Add hover sound
    btn.OnCursorEntered = function()
        surface.PlaySound("ui/buttonrollover.wav")
    end
    
    -- Add click sound
    btn.DoClick = function()
        surface.PlaySound("ui/buttonclickrelease.wav")
    end
    
    return btn
end

-- Create the main menu with grid layout
function ArcadeGames.UIManager:CreateMainMenu()
    -- Load materials if not already loaded
    if not self.Materials then
        self:LoadMaterials()
    end
    
    -- Remove existing frame if it exists
    if IsValid(self.mainFrame) then
        self.mainFrame:Remove()
    end
    
    -- Create the main frame
    local frame = vgui.Create("DFrame")
    frame:SetSize(1200, 800)
    frame:Center()
    frame:SetTitle("Arcade Games Collection")
    frame:SetDeleteOnClose(true)
    frame:MakePopup()
    
    -- Custom paint function for the frame
    frame.Paint = function(self, w, h)
        -- Background gradient
        surface.SetDrawColor(ArcadeGames.Theme.Colors.background)
        surface.DrawRect(0, 0, w, h)
        
        -- Add subtle grid pattern
        local gridSize = 20
        surface.SetDrawColor(30, 35, 55, 255)
        
        for x = 0, w, gridSize do
            surface.DrawLine(x, 0, x, h)
        end
        
        for y = 0, h, gridSize do
            surface.DrawLine(0, y, w, y)
        end
        
        -- Title bar
        surface.SetDrawColor(ArcadeGames.Theme.Colors.panel)
        surface.DrawRect(0, 0, w, 24)
    end
    
    -- Title and header
    local headerPanel = vgui.Create("DPanel", frame)
    headerPanel:SetPos(10, 30)
    headerPanel:SetSize(frame:GetWide() - 20, 80)
    headerPanel.Paint = function(self, w, h)
        draw.RoundedBox(8, 0, 0, w, h, ArcadeGames.Theme.Colors.panel)
        
        -- Add a subtle gradient
        surface.SetDrawColor(255, 255, 255, 10)
        surface.DrawRect(0, 0, w, h/2)
        
        -- Logo/title
        draw.SimpleText("ARCADE GAMES COLLECTION", ArcadeGames.Theme.Fonts.title, w/2, h/2, ArcadeGames.Theme.Colors.accent, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end
    
    -- Game grid container
    local gameGridContainer = vgui.Create("DScrollPanel", frame)
    gameGridContainer:SetPos(10, 120)
    gameGridContainer:SetSize(frame:GetWide() - 20, frame:GetTall() - 190)
    
    -- Style the scrollbar
    local scrollBar = gameGridContainer:GetVBar()
    scrollBar:SetWide(10)
    scrollBar.Paint = function(self, w, h) 
        draw.RoundedBox(0, 0, 0, w, h, ArcadeGames.Theme.Colors.background) 
    end
    scrollBar.btnUp.Paint = function(self, w, h) 
        draw.RoundedBox(0, 0, 0, w, h, ArcadeGames.Theme.Colors.panel) 
    end
    scrollBar.btnDown.Paint = function(self, w, h) 
        draw.RoundedBox(0, 0, 0, w, h, ArcadeGames.Theme.Colors.panel) 
    end
    scrollBar.btnGrip.Paint = function(self, w, h) 
        draw.RoundedBox(4, 2, 0, w-4, h, ArcadeGames.Theme.Colors.accent) 
    end
    
    -- Create game grid
    local gameGrid = vgui.Create("DIconLayout", gameGridContainer)
    gameGrid:SetPos(0, 0)
    gameGrid:SetSize(gameGridContainer:GetWide(), gameGridContainer:GetTall())
    gameGrid:SetSpaceX(20)
    gameGrid:SetSpaceY(20)
    
    -- Calculate panel size for 3 per row
    local panelWidth = (gameGrid:GetWide() - 40) / 3
    local panelHeight = panelWidth * 0.75 -- 4:3 aspect ratio
    
    -- Populate game grid
    for name, game in pairs(ArcadeGames.Games) do
        local gamePanel = gameGrid:Add("DPanel")
        gamePanel:SetSize(panelWidth, panelHeight)
        
        -- Game panel paint function
        gamePanel.Paint = function(self, w, h)
            draw.RoundedBox(16, 0, 0, w, h, ArcadeGames.Theme.Colors.panel)
            
            -- Add a subtle gradient
            surface.SetDrawColor(255, 255, 255, 10)
            surface.DrawRect(0, 0, w, h/3)
            
            -- Game title
            draw.SimpleText(game.displayName, ArcadeGames.Theme.Fonts.subtitle, w/2, 30, ArcadeGames.Theme.Colors.accent, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            
            -- High score
            draw.SimpleText("High Score: " .. game.highScore, ArcadeGames.Theme.Fonts.text, w/2, h - 40, ArcadeGames.Theme.Colors.text, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end
        
        -- Play button
        local playBtn = self:CreateStyledButton(gamePanel, "PLAY", panelWidth/2 - 50, panelHeight/2 - 20, 100, 40, ArcadeGames.Theme.Colors.success)
        playBtn.DoClick = function()
            surface.PlaySound("ui/buttonclickrelease.wav")
            self:LoadGame(game, frame)
        end
    end
    
    -- Footer with controls info
    local footerPanel = vgui.Create("DPanel", frame)
    footerPanel:SetPos(10, frame:GetTall() - 60)
    footerPanel:SetSize(frame:GetWide() - 20, 50)
    footerPanel.Paint = function(self, w, h)
        draw.RoundedBox(8, 0, 0, w, h, ArcadeGames.Theme.Colors.panel)
        draw.SimpleText("Controls: WASD/Arrow Keys to move, SPACE for actions, P to pause, ESC to return to menu", 
                       ArcadeGames.Theme.Fonts.text, w/2, h/2, ArcadeGames.Theme.Colors.text, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end
    
    self.mainFrame = frame
    return frame
end

-- Load a game
function ArcadeGames.UIManager:LoadGame(game, parentFrame)
    -- Stop current game if running
    if ArcadeGames.ActiveGame then
        ArcadeGames.ActiveGame:Stop()
    end
    
    ArcadeGames.ActiveGame = game
    
    -- Hide the main menu frame
    if IsValid(parentFrame) then
        parentFrame:SetVisible(false)
    end
    
    -- Create game frame
    local gameFrame = vgui.Create("DFrame")
    gameFrame:SetSize(1000, 700)
    gameFrame:Center()
    gameFrame:SetTitle(game.displayName)
    gameFrame:SetDeleteOnClose(false)
    gameFrame:MakePopup()
    
    -- Custom paint function for the game frame
    gameFrame.Paint = function(self, w, h)
        -- Background
        surface.SetDrawColor(ArcadeGames.Theme.Colors.background)
        surface.DrawRect(0, 0, w, h)
        
        -- Title bar
        surface.SetDrawColor(ArcadeGames.Theme.Colors.panel)
        surface.DrawRect(0, 0, w, 24)
    end
    
    -- Game container with rounded corners
    local gameContainer = vgui.Create("DPanel", gameFrame)
    gameContainer:SetPos(10, 34)
    gameContainer:SetSize(gameFrame:GetWide() - 20, gameFrame:GetTall() - 84)
    
    -- Game container paint function
    gameContainer.Paint = function(self, w, h)
        draw.RoundedBox(16, 0, 0, w, h, ArcadeGames.Theme.Colors.panel)
        game:Paint(w, h)
    end
    
    -- Game think function
    gameContainer.Think = function(self)
        game:Think()
    end
    
    -- Input handling
    gameContainer:SetKeyboardInputEnabled(true)
    gameContainer:SetMouseInputEnabled(true)
    gameContainer:RequestFocus()
    
    gameContainer.OnKeyCodePressed = function(self, key)
        if key == KEY_ESCAPE then
            gameFrame:Close()
            if IsValid(parentFrame) then
                parentFrame:SetVisible(true)
            end
            game:Stop()
            ArcadeGames.ActiveGame = nil
            return
        end
        
        game:OnKeyPress(key)
    end
    
    gameContainer.OnKeyCodeReleased = function(self, key)
        game:OnKeyRelease(key)
    end
    
    gameContainer.OnMousePressed = function(self, mouseCode)
        local x, y = self:CursorPos()
        game:OnMousePress(mouseCode, x, y)
    end
    
    gameContainer.OnMouseReleased = function(self, mouseCode)
        local x, y = self:CursorPos()
        game:OnMouseRelease(mouseCode, x, y)
    end
    
    -- Control buttons
    local buttonPanel = vgui.Create("DPanel", gameFrame)
    buttonPanel:SetPos(10, gameFrame:GetTall() - 40)
    buttonPanel:SetSize(gameFrame:GetWide() - 20, 30)
    buttonPanel.Paint = function(self, w, h)
        draw.RoundedBox(8, 0, 0, w, h, ArcadeGames.Theme.Colors.panel)
    end
    
    -- Start button
    local startBtn = self:CreateStyledButton(buttonPanel, "Start Game", 10, 0, 100, 30, ArcadeGames.Theme.Colors.success)
    startBtn.DoClick = function()
        surface.PlaySound("ui/buttonclickrelease.wav")
        game:Start()
        gameContainer:RequestFocus()
    end
    
    -- Pause button
    local pauseBtn = self:CreateStyledButton(buttonPanel, "Pause", 120, 0, 80, 30, ArcadeGames.Theme.Colors.warning)
    pauseBtn.DoClick = function()
        surface.PlaySound("ui/buttonclickrelease.wav")
        game:Pause()
        gameContainer:RequestFocus()
    end
    
    -- Stop button
    local stopBtn = self:CreateStyledButton(buttonPanel, "Stop", 210, 0, 80, 30, ArcadeGames.Theme.Colors.danger)
    stopBtn.DoClick = function()
        surface.PlaySound("ui/buttonclickrelease.wav")
        game:Stop()
        gameContainer:RequestFocus()
    end
    
    -- Return to menu button
    local menuBtn = self:CreateStyledButton(buttonPanel, "Return to Menu", buttonPanel:GetWide() - 120, 0, 110, 30, ArcadeGames.Theme.Colors.accent)
    menuBtn.DoClick = function()
        surface.PlaySound("ui/buttonclickrelease.wav")
        gameFrame:Close()
        if IsValid(parentFrame) then
            parentFrame:SetVisible(true)
        end
        game:Stop()
        ArcadeGames.ActiveGame = nil
    end
    
    -- Handle frame close
    gameFrame.OnClose = function()
        if IsValid(parentFrame) then
            parentFrame:SetVisible(true)
        end
        game:Stop()
        ArcadeGames.ActiveGame = nil
    end
    
    -- Initialize game
    game:Initialize()
    
    return gameFrame
end


-- =============================================
-- ARCADE MANAGER
-- =============================================

-- Main manager for the arcade system

ArcadeGames.Manager = {}

function ArcadeGames.Manager:Initialize()
    -- Load all games
    self:LoadGames()
    
    ArcadeGames.DebugPrint("Manager initialized with " .. table.Count(ArcadeGames.Games) .. " games")
end

function ArcadeGames.Manager:LoadGames()
    -- Load individual games with correct paths
    ArcadeGames.DebugPrint("Loading games...")
    
    -- Try to load each game, with error handling
    local function TryLoadGame(path, name)
        ArcadeGames.DebugPrint("Loading game: " .. name)
        local success, errorMsg = pcall(function()
            include(path)
        end)
        
        if not success then
            ArcadeGames.DebugPrint("Failed to load " .. name .. ": " .. tostring(errorMsg))
            
            -- Try alternative loading method
            local content = file.Read("addons/arcade_games/lua/" .. path, "GAME")
            if content then
                ArcadeGames.DebugPrint("Loading " .. name .. " via file.Read")
                RunString(content, path)
                return true
            else
                ArcadeGames.DebugPrint("Could not find file: " .. path)
                return false
            end
        end
        
        return true
    end
    
    TryLoadGame("arcade/games/pacman/pacman.lua", "Pac-Man")
    TryLoadGame("arcade/games/flappybird/flappybird.lua", "Flappy Bird")
    TryLoadGame("arcade/games/templerun/templerun.lua", "Temple Run")
    
    -- If no games were loaded, create fallback games
    if table.Count(ArcadeGames.Games) == 0 then
        ArcadeGames.DebugPrint("No games loaded, creating fallback games")
        self:CreateFallbackGames()
    end
end

function ArcadeGames.Manager:CreateFallbackGames()
    -- Create simple fallback versions of the games if the files couldn't be loaded
    
    -- Flappy Bird fallback
    local FlappyBirdGame = {}
    setmetatable(FlappyBirdGame, {__index = ArcadeGames.GameBase})
    
    function FlappyBirdGame:New()
        local game = ArcadeGames.GameBase:New("flappybird", "Flappy Bird")
        setmetatable(game, {__index = self})
        
        -- Try to load materials
        game:LoadMaterial("bird", "arcade/flappybird/bird")
        game:LoadMaterial("pipe", "arcade/flappybird/pipe")
        game:LoadMaterial("background", "arcade/flappybird/background")
        
        -- Check if materials loaded properly
        game.useTextures = game:CheckMaterials()
        
        -- Game specific properties
        game.bird = {
            x = 100,                -- Bird's horizontal position
            y = 300,                -- Bird's vertical position
            velocity = 0,           -- Current vertical velocity
            size = 40,              -- Bird sprite size
            rotation = 0,           -- Current rotation angle
            flapStrength = 0,       -- Visual flap animation strength
            flapTime = 0,           -- Time tracking for flap animation
            flapDuration = 0.3,     -- How long a flap animation lasts
            hitbox = 14             -- Smaller hitbox than visual size for more forgiving gameplay
        }
        
        -- Game physics settings
        game.gravity = 1200         -- Gravity strength
        game.jumpForce = -400       -- Jump/flap force
        game.terminalVelocity = 600 -- Maximum falling speed
        
        -- Pipe settings
        game.pipes = {}             -- Array to store pipe objects
        game.pipeSpeed = 180        -- Horizontal pipe movement speed
        game.pipeGap = 170          -- Vertical gap between pipes
        game.pipeWidth = 80         -- Width of pipe sprites
        game.pipeSpacing = 300      -- Horizontal distance between pipe sets
        game.nextPipeX = 500        -- X position for next pipe spawn
        game.minPipeHeight = 80     -- Minimum height for pipe placement
        
        -- Background settings
        game.bgScroll = 0           -- Background scroll position
        game.bgScrollSpeed = 30     -- Background scroll speed
        game.groundHeight = 80      -- Height of ground area
        game.groundScroll = 0       -- Ground scroll position
        
        return game
    end
    
    function FlappyBirdGame:Initialize()
        -- Reset game state
        self:SetState(self.STATE_TUTORIAL)
        
        -- Precompute some values for performance
        self.bgWidth = self.gameWidth * 1.5
        self.groundY = self.gameHeight - self.groundHeight
    end
    
    function FlappyBirdGame:OnStart()
        -- Reset game state
        self.bird.y = 300
        self.bird.velocity = 0
        self.bird.rotation = 0
        self.pipes = {}
        self.nextPipeX = self.gameWidth + 100
        
        -- Reset scrolling positions
        self.bgScroll = 0
        self.groundScroll = 0
        
        -- Add initial pipes
        self:SpawnPipe()
    end
    
    function FlappyBirdGame:OnThink(deltaTime)
        -- Tutorial mode - bird just hovers
        if self.state == self.STATE_TUTORIAL then
            self.bird.y = 300 + math.sin(CurTime() * 2) * 20
            self.bgScroll = (self.bgScroll + self.bgScrollSpeed * deltaTime) % self.bgWidth
            self.groundScroll = (self.groundScroll + self.pipeSpeed * deltaTime) % self.gameWidth
            return
        end
        
        -- Game over state - don't update game logic
        if self.state == self.STATE_GAME_OVER then
            return
        end
        
        -- Update bird physics
        self.bird.velocity = self.bird.velocity + self.gravity * deltaTime
        self.bird.velocity = math.min(self.bird.velocity, self.terminalVelocity)
        self.bird.y = self.bird.y + self.bird.velocity * deltaTime
        
        -- Update bird rotation based on velocity
        local targetRotation = math.Clamp(self.bird.velocity * 0.1, -30, 90)
        self.bird.rotation = self.bird.rotation + (targetRotation - self.bird.rotation) * 5 * deltaTime
        
        -- Update flap animation
        if self.bird.flapTime > 0 then
            self.bird.flapTime = self.bird.flapTime - deltaTime
            self.bird.flapStrength = math.max(0, self.bird.flapTime / self.bird.flapDuration)
        end
        
        -- Check ground/ceiling collision
        if self.bird.y > self.groundY - self.bird.hitbox or self.bird.y < self.bird.hitbox then
            self:GameOver()
            return
        end
        
        -- Spawn pipes
        if self.nextPipeX <= self.gameWidth then
            self:SpawnPipe()
        end
        
        -- Update pipes
        for i = #self.pipes, 1, -1 do
            local pipe = self.pipes[i]
            pipe.x = pipe.x - self.pipeSpeed * deltaTime
            
            -- Check if bird passed pipe
            if not pipe.passed and pipe.x + self.pipeWidth < self.bird.x then
                pipe.passed = true
                self.score = self.score + 1
            end
            
            -- Remove off-screen pipes
            if pipe.x + self.pipeWidth < 0 then
                table.remove(self.pipes, i)
            end
            
            -- Check collision
            if self:CheckPipeCollision(pipe) then
                self:GameOver()
                return
            end
        end
        
        -- Update scrolling backgrounds
        self.bgScroll = (self.bgScroll + self.bgScrollSpeed * deltaTime) % self.bgWidth
        self.groundScroll = (self.groundScroll + self.pipeSpeed * deltaTime) % self.gameWidth
        
        -- Reset pipe spawning when needed
        self.nextPipeX = self.nextPipeX - self.pipeSpeed * deltaTime
    end
    
    function FlappyBirdGame:SpawnPipe()
        -- Calculate gap position
        local minGapY = 100
        local maxGapY = self.groundY - 100 - self.pipeGap
        local gapY = math.random(minGapY, maxGapY)
        
        table.insert(self.pipes, {
            x = self.gameWidth,
            gapY = gapY,
            passed = false
        })
        
        self.nextPipeX = self.gameWidth + self.pipeSpacing
    end
    
    function FlappyBirdGame:CheckPipeCollision(pipe)
        -- Use smaller hitbox than visual size for more forgiving gameplay
        local birdLeft = self.bird.x - self.bird.hitbox
        local birdRight = self.bird.x + self.bird.hitbox
        local birdTop = self.bird.y - self.bird.hitbox
        local birdBottom = self.bird.y + self.bird.hitbox
        
        local pipeLeft = pipe.x
        local pipeRight = pipe.x + self.pipeWidth
        
        -- Check if bird is horizontally aligned with pipe
        if birdRight > pipeLeft and birdLeft < pipeRight then
            -- Check if bird is in the gap
            if birdTop < pipe.gapY or birdBottom > pipe.gapY + self.pipeGap then
                return true
            end
        end
        
        return false
    end
    
    function FlappyBirdGame:OnPaint(w, h)
        -- Draw sky background
        if self.useTextures and not self.materials.background:IsError() then
            surface.SetMaterial(self.materials.background)
            surface.SetDrawColor(255, 255, 255, 255)
            
            -- Draw scrolling background
            local bgScale = h / 384 -- Assuming background is 384px tall
            local scaledWidth = 512 * bgScale -- Assuming background is 512px wide
            
            -- Draw multiple copies to fill the screen with parallax scrolling
            for i = 0, math.ceil(w / scaledWidth) + 1 do
                local xPos = i * scaledWidth - (self.bgScroll * bgScale) % scaledWidth
                surface.DrawTexturedRect(xPos, 0, scaledWidth, h - self.groundHeight)
            end
        else
            -- Fallback to color
            surface.SetDrawColor(135, 206, 235, 255) -- Sky blue
            surface.DrawRect(0, 0, w, h - self.groundHeight)
            
            -- Draw some clouds
            surface.SetDrawColor(255, 255, 255, 100)
            surface.DrawRect(w * 0.1 - self.bgScroll * 0.2 % w, h * 0.2, 80, 30)
            surface.DrawRect(w * 0.5 - self.bgScroll * 0.3 % w, h * 0.1, 100, 40)
            surface.DrawRect(w * 0.8 - self.bgScroll * 0.2 % w, h * 0.3, 60, 20)
        end
        
        -- Draw pipes
        for _, pipe in ipairs(self.pipes) do
            if self.useTextures and not self.materials.pipe:IsError() then
                surface.SetMaterial(self.materials.pipe)
                surface.SetDrawColor(255, 255, 255, 255)
                
                -- Top pipe (flipped)
                surface.DrawTexturedRectUV(
                    pipe.x, 0, 
                    self.pipeWidth, pipe.gapY,
                    0, 1, 1, 0 -- Flip UV coordinates
                )
                
                -- Bottom pipe
                surface.DrawTexturedRect(
                    pipe.x, 
                    pipe.gapY + self.pipeGap, 
                    self.pipeWidth, 
                    h - (pipe.gapY + self.pipeGap)
                )
            else
                -- Fallback to colored rectangles
                surface.SetDrawColor(0, 128, 0, 255) -- Green
                
                -- Top pipe
                surface.DrawRect(pipe.x, 0, self.pipeWidth, pipe.gapY)
                
                -- Bottom pipe
                surface.DrawRect(
                    pipe.x, 
                    pipe.gapY + self.pipeGap, 
                    self.pipeWidth, 
                    h - (pipe.gapY + self.pipeGap)
                )
                
                -- Pipe caps
                surface.SetDrawColor(0, 100, 0, 255) -- Darker green
                surface.DrawRect(pipe.x - 5, pipe.gapY - 10, self.pipeWidth + 10, 10)
                surface.DrawRect(pipe.x - 5, pipe.gapY + self.pipeGap, self.pipeWidth + 10, 10)
            end
        end
        
        -- Draw ground
        surface.SetDrawColor(222, 184, 135, 255) -- Sandy brown
        surface.DrawRect(0, h - self.groundHeight, w, self.groundHeight)
        
        -- Draw ground detail lines for scrolling effect
        surface.SetDrawColor(205, 170, 125, 255) -- Darker sand
        for i = 0, math.ceil(w / 20) + 1 do
            local xPos = (i * 20 - self.groundScroll % 20)
            surface.DrawRect(xPos, h - self.groundHeight + 5, 10, 2)
        end
        
        -- Draw bird
        if self.useTextures and not self.materials.bird:IsError() then
            surface.SetMaterial(self.materials.bird)
            surface.SetDrawColor(255, 255, 255, 255)
            
            -- Save the current render state
            local mat = Matrix()
            mat:Translate(Vector(self.bird.x, self.bird.y, 0))
            mat:Rotate(Angle(0, 0, self.bird.rotation))
            
            -- Apply "flap" effect by scaling vertically
            local flapScale = 1 + self.bird.flapStrength * 0.2
            mat:Scale(Vector(1, flapScale, 1))
            
            mat:Translate(Vector(-self.bird.size/2, -self.bird.size/2, 0))
            
            cam.PushModelMatrix(mat)
            surface.DrawTexturedRect(0, 0, self.bird.size, self.bird.size)
            cam.PopModelMatrix()
        else
            -- Fallback to colored rectangle with bird shape
            local mat = Matrix()
            mat:Translate(Vector(self.bird.x, self.bird.y, 0))
            mat:Rotate(Angle(0, 0, self.bird.rotation))
            mat:Translate(Vector(-self.bird.size/2, -self.bird.size/2, 0))
            
            cam.PushModelMatrix(mat)
            
            -- Bird body
            surface.SetDrawColor(255, 255, 0, 255) -- Yellow
            surface.DrawRect(0, 0, self.bird.size, self.bird.size)
            
            -- Bird eye
            surface.SetDrawColor(0, 0, 0, 255)
            surface.DrawRect(self.bird.size * 0.7, self.bird.size * 0.3, 5, 5)
            
            -- Bird beak
            surface.SetDrawColor(255, 165, 0, 255) -- Orange
            surface.DrawRect(self.bird.size * 0.8, self.bird.size * 0.5, 15, 8)
            
            cam.PopModelMatrix()
        end
        
        -- Draw tutorial if in tutorial mode
        if self.state == self.STATE_TUTORIAL then
            -- Semi-transparent overlay
            surface.SetDrawColor(0, 0, 0, 150)
            surface.DrawRect(0, 0, w, h)
            
            -- Instructions
            draw.SimpleText("FLAPPY BIRD", ArcadeGames.Theme.Fonts.title, w/2, h/4, ArcadeGames.Theme.Colors.accent, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            draw.SimpleText("Press SPACE or LEFT CLICK to flap", ArcadeGames.Theme.Fonts.text, w/2, h/2, ArcadeGames.Theme.Colors.text, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            draw.SimpleText("Avoid pipes and don't hit the ground", ArcadeGames.Theme.Fonts.text, w/2, h/2 + 30, ArcadeGames.Theme.Colors.text, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            draw.SimpleText("Press SPACE to start", ArcadeGames.Theme.Fonts.subtitle, w/2, h*3/4, ArcadeGames.Theme.Colors.highlight, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end
    end
    
    function FlappyBirdGame:OnKeyPress(key)
        -- Handle common keys via parent class
        ArcadeGames.GameBase.OnKeyPress(self, key)
        
        -- Game-specific keys
        if key == KEY_SPACE or key == KEY_W or key == KEY_UP then
            if self.state == self.STATE_TUTORIAL then
                self:Start()
            elseif self.state == self.STATE_PLAYING then
                self:Flap()
            end
        end
    end
    
    function FlappyBirdGame:OnMousePress(mouseCode, x, y)
        if mouseCode == MOUSE_LEFT then
            if self.state == self.STATE_TUTORIAL then
                self:Start()
            elseif self.state == self.STATE_PLAYING then
                self:Flap()
            end
        end
    end
    
    function FlappyBirdGame:Flap()
        self.bird.velocity = self.jumpForce
        self.bird.flapTime = self.bird.flapDuration
        self.bird.flapStrength = 1
    end
    
    -- Register the game
    local flappyBirdGame = FlappyBirdGame:New()
    ArcadeGames.Games["flappybird"] = flappyBirdGame
    
    -- Create fallback Pac-Man game
    local PacManGame = {}
    setmetatable(PacManGame, {__index = ArcadeGames.GameBase})
    
    function PacManGame:New()
        local game = ArcadeGames.GameBase:New("pacman", "Pac-Man")
        setmetatable(game, {__index = self})
        
        -- Game specific properties
        game.player = {x = 400, y = 300, dir = 0, nextDir = 0, speed = 100}
        game.ghosts = {}
        game.pellets = {}
        game.walls = {}
        game.cellSize = 20
        
        return game
    end
    
    function PacManGame:Initialize()
        self:CreateMaze()
        self:SpawnPellets()
        self:SpawnGhosts()
    end
    
    function PacManGame:CreateMaze()
        -- Simple maze layout (1 = wall, 0 = empty)
        self.maze = {
            {1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1},
            {1,0,0,0,0,0,0,0,0,1,1,0,0,0,0,0,0,0,0,1},
            {1,0,1,1,0,1,1,1,0,1,1,0,1,1,1,0,1,1,0,1},
            {1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1},
            {1,0,1,1,0,1,0,1,1,1,1,1,1,0,1,0,1,1,0,1},
            {1,0,0,0,0,1,0,0,0,1,1,0,0,0,1,0,0,0,0,1},
            {1,1,1,1,0,1,1,1,0,1,1,0,1,1,1,0,1,1,1,1},
            {0,0,0,1,0,1,0,0,0,0,0,0,0,0,1,0,1,0,0,0},
            {1,1,1,1,0,1,0,1,0,0,0,0,1,0,1,0,1,1,1,1},
            {0,0,0,0,0,0,0,1,0,0,0,0,1,0,0,0,0,0,0,0},
            {1,1,1,1,0,1,0,1,1,1,1,1,1,0,1,0,1,1,1,1},
            {0,0,0,1,0,1,0,0,0,0,0,0,0,0,1,0,1,0,0,0},
            {1,1,1,1,0,1,1,1,0,1,1,0,1,1,1,0,1,1,1,1},
            {1,0,0,0,0,0,0,0,0,1,1,0,0,0,0,0,0,0,0,1},
            {1,0,1,1,0,1,1,1,0,1,1,0,1,1,1,0,1,1,0,1},
            {1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1},
            {1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1}
        }
        
        -- Convert to world coordinates
        self.walls = {}
        for y = 1, #self.maze do
            for x = 1, #self.maze[y] do
                if self.maze[y][x] == 1 then
                    table.insert(self.walls, {
                        x = (x-1) * self.cellSize,
                        y = (y-1) * self.cellSize,
                        w = self.cellSize,
                        h = self.cellSize
                    })
                end
            end
        end
    end
    
    function PacManGame:SpawnPellets()
        self.pellets = {}
        for y = 1, #self.maze do
            for x = 1, #self.maze[y] do
                if self.maze[y][x] == 0 then
                    table.insert(self.pellets, {
                        x = (x-1) * self.cellSize + self.cellSize/2,
                        y = (y-1) * self.cellSize + self.cellSize/2,
                        collected = false
                    })
                end
            end
        end
    end
    
    function PacManGame:SpawnGhosts()
        self.ghosts = {
            {x = 200, y = 200, dir = 0, color = Color(255, 0, 0), speed = 80},
            {x = 300, y = 200, dir = 1, color = Color(255, 192, 203), speed = 80},
            {x = 400, y = 200, dir = 2, color = Color(0, 255, 255), speed = 80},
            {x = 500, y = 200, dir = 3, color = Color(255, 165, 0), speed = 80}
        }
    end
    
    function PacManGame:OnStart()
        self.player.x = 400
        self.player.y = 300
        self.player.dir = 0
        self.player.nextDir = 0
        self:SpawnPellets()
    end
    
    function PacManGame:OnThink(deltaTime)
        self:UpdatePlayer(deltaTime)
        self:UpdateGhosts(deltaTime)
        self:CheckCollisions()
        self:CheckWinCondition()
    end
    
    function PacManGame:UpdatePlayer(deltaTime)
        local dirs = {{1,0}, {0,1}, {-1,0}, {0,-1}} -- right, down, left, up
        
        -- Try to change direction
        if self.player.nextDir ~= self.player.dir then
            local nextX = self.player.x + dirs[self.player.nextDir + 1][1] * self.player.speed * deltaTime
            local nextY = self.player.y + dirs[self.player.nextDir + 1][2] * self.player.speed * deltaTime
            
            if not self:CheckWallCollision(nextX, nextY, 10) then
                self.player.dir = self.player.nextDir
            end
        end
        
        -- Move player
        local newX = self.player.x + dirs[self.player.dir + 1][1] * self.player.speed * deltaTime
        local newY = self.player.y + dirs[self.player.dir + 1][2] * self.player.speed * deltaTime
        
        if not self:CheckWallCollision(newX, newY, 10) then
            self.player.x = newX
            self.player.y = newY
        end
        
        -- Wrap around screen
        if self.player.x < 0 then self.player.x = self.gameWidth end
        if self.player.x > self.gameWidth then self.player.x = 0 end
    end
    
    function PacManGame:UpdateGhosts(deltaTime)
        local dirs = {{1,0}, {0,1}, {-1,0}, {0,-1}}
        
        for _, ghost in ipairs(self.ghosts) do
            -- Simple AI: random direction changes
            if math.random() < 0.02 then
                ghost.dir = math.random(0, 3)
            end
            
            local newX = ghost.x + dirs[ghost.dir + 1][1] * ghost.speed * deltaTime
            local newY = ghost.y + dirs[ghost.dir + 1][2] * ghost.speed * deltaTime
            
            if not self:CheckWallCollision(newX, newY, 10) then
                ghost.x = newX
                ghost.y = newY
            else
                ghost.dir = math.random(0, 3)
            end
            
            -- Wrap around screen
            if ghost.x < 0 then ghost.x = self.gameWidth end
            if ghost.x > self.gameWidth then ghost.x = 0 end
        end
    end
    
    function PacManGame:CheckWallCollision(x, y, radius)
        for _, wall in ipairs(self.walls) do
            if x + radius > wall.x and x - radius < wall.x + wall.w and
               y + radius > wall.y and y - radius < wall.y + wall.h then
                return true
            end
        end
        return false
    end
    
    function PacManGame:CheckCollisions()
        -- Check pellet collection
        for _, pellet in ipairs(self.pellets) do
            if not pellet.collected then
                local dist = math.sqrt((self.player.x - pellet.x)^2 + (self.player.y - pellet.y)^2)
                if dist < 15 then
                    pellet.collected = true
                    self.score = self.score + 10
                end
            end
        end
        
        -- Check ghost collision
        for _, ghost in ipairs(self.ghosts) do
            local dist = math.sqrt((self.player.x - ghost.x)^2 + (self.player.y - ghost.y)^2)
            if dist < 20 then
                self:GameOver()
                return
            end
        end
    end
    
    function PacManGame:CheckWinCondition()
        local allCollected = true
        for _, pellet in ipairs(self.pellets) do
            if not pellet.collected then
                allCollected = false
                break
            end
        end
        
        if allCollected then
            self.score = self.score + 1000
            self:SpawnPellets() -- Restart level
        end
    end
    
    function PacManGame:OnPaint(w, h)
        -- Draw maze background
        surface.SetDrawColor(0, 0, 0, 255)
        surface.DrawRect(0, 0, w, h)
        
        -- Draw walls
        surface.SetDrawColor(0, 0, 255, 255)
        for _, wall in ipairs(self.walls) do
            surface.DrawRect(wall.x, wall.y, wall.w, wall.h)
        end
        
        -- Draw pellets
        surface.SetDrawColor(255, 255, 0, 255)
        for _, pellet in ipairs(self.pellets) do
            if not pellet.collected then
                surface.DrawRect(pellet.x - 2, pellet.y - 2, 4, 4)
            end
        end
        
        -- Draw player (Pac-Man)
        surface.SetDrawColor(255, 255, 0, 255)
        
        -- Draw as a circle with a mouth
        local mouthAngle = 45 + 45 * math.sin(CurTime() * 10)
        local startAngle = self.player.dir * 90 + mouthAngle
        local endAngle = self.player.dir * 90 - mouthAngle
        
        draw.NoTexture()
        surface.DrawPoly(self:CreateCircle(self.player.x, self.player.y, 10, 20, startAngle, endAngle))
        
        -- Draw ghosts
        for _, ghost in ipairs(self.ghosts) do
            surface.SetDrawColor(ghost.color.r, ghost.color.g, ghost.color.b, 255)
            
            -- Draw ghost body
            surface.DrawRect(ghost.x - 10, ghost.y - 10, 20, 15)
            
            -- Draw ghost "skirt"
            local skirtY = ghost.y + 5
            for i = 0, 3 do
                local x = ghost.x - 10 + i * 5
                surface.DrawRect(x, skirtY, 5, 5 * math.sin(CurTime() * 5 + i))
            end
            
            -- Draw eyes
            surface.SetDrawColor(255, 255, 255, 255)
            surface.DrawRect(ghost.x - 6, ghost.y - 6, 4, 4)
            surface.DrawRect(ghost.x + 2, ghost.y - 6, 4, 4)
            
            -- Draw pupils
            surface.SetDrawColor(0, 0, 0, 255)
            local eyeDir = {
                {1, 0}, -- right
                {0, 1}, -- down
                {-1, 0}, -- left
                {0, -1} -- up
            }
            local dx = eyeDir[ghost.dir + 1][1]
            local dy = eyeDir[ghost.dir + 1][2]
            surface.DrawRect(ghost.x - 5 + dx, ghost.y - 5 + dy, 2, 2)
            surface.DrawRect(ghost.x + 3 + dx, ghost.y - 5 + dy, 2, 2)
        end
    end
    
    function PacManGame:CreateCircle(x, y, radius, segments, startAngle, endAngle)
        local circle = {}
        
        startAngle = math.rad(startAngle or 0)
        endAngle = math.rad(endAngle or 360)
        
        -- Add center point
        table.insert(circle, {x = x, y = y})
        
        -- Add points around the circle
        for i = 0, segments do
            local angle = startAngle + (endAngle - startAngle) * (i / segments)
            local px = x + math.cos(angle) * radius
            local py = y + math.sin(angle) * radius
            table.insert(circle, {x = px, y = py})
        end
        
        return circle
    end
    
    function PacManGame:OnKeyPress(key)
        -- Handle common keys via parent class
        ArcadeGames.GameBase.OnKeyPress(self, key)
        
        -- Game-specific keys
        if key == KEY_W or key == KEY_UP then
            self.player.nextDir = 3
        elseif key == KEY_S or key == KEY_DOWN then
            self.player.nextDir = 1
        elseif key == KEY_A or key == KEY_LEFT then
            self.player.nextDir = 2
        elseif key == KEY_D or key == KEY_RIGHT then
            self.player.nextDir = 0
        end
    end
    
    -- Register the game
    local pacmanGame = PacManGame:New()
    ArcadeGames.Games["pacman"] = pacmanGame
    
    -- Create fallback Temple Run game
    local TempleRunGame = {}
    setmetatable(TempleRunGame, {__index = ArcadeGames.GameBase})
    
    function TempleRunGame:New()
        local game = ArcadeGames.GameBase:New("templerun", "Temple Run")
        setmetatable(game, {__index = self})
        
        -- Game specific properties
        game.player = {
            x = 400, -- Center lane
            y = 500, -- Ground level
            lane = 1, -- 0=left, 1=center, 2=right
            jumping = false,
            sliding = false,
            jumpVelocity = 0,
            size = 30
        }
        
        game.obstacles = {}
        game.coins = {}
        game.lanes = {300, 400, 500} -- X positions for lanes
        game.speed = 300
        game.distance = 0
        game.jumpForce = -400
        game.gravity = 1200
        game.groundY = 500
        game.nextObstacle = 600
        game.nextCoin = 400
        
        return game
    end
    
    function TempleRunGame:OnStart()
        self.player.x = self.lanes[2]
        self.player.y = self.groundY
        self.player.lane = 1
        self.player.jumping = false
        self.player.sliding = false
        self.player.jumpVelocity = 0
        self.obstacles = {}
        self.coins = {}
        self.distance = 0
        self.speed = 300
        self.nextObstacle = 600
        self.nextCoin = 400
    end
    
    function TempleRunGame:OnThink(deltaTime)
        -- Increase speed over time
        self.speed = self.speed + deltaTime * 10
        self.distance = self.distance + self.speed * deltaTime
        self.score = math.floor(self.distance / 10)
        
        -- Update player physics
        self:UpdatePlayer(deltaTime)
        
        -- Spawn obstacles
        if self.nextObstacle <= self.gameHeight then
            self:SpawnObstacle()
            self.nextObstacle = self.nextObstacle + math.random(200, 400)
        end
        
        -- Spawn coins
        if self.nextCoin <= self.gameHeight then
            self:SpawnCoin()
            self.nextCoin = self.nextCoin + math.random(150, 300)
        end
        
        -- Update obstacles
        for i = #self.obstacles, 1, -1 do
            local obstacle = self.obstacles[i]
            obstacle.y = obstacle.y + self.speed * deltaTime
            
            -- Remove off-screen obstacles
            if obstacle.y > self.gameHeight + 50 then
                table.remove(self.obstacles, i)
            elseif self:CheckObstacleCollision(obstacle) then
                self:GameOver()
                return
            end
        end
        
        -- Update coins
        for i = #self.coins, 1, -1 do
            local coin = self.coins[i]
            coin.y = coin.y + self.speed * deltaTime
            
            -- Remove off-screen coins
            if coin.y > self.gameHeight + 50 then
                table.remove(self.coins, i)
            elseif self:CheckCoinCollection(coin) then
                table.remove(self.coins, i)
                self.score = self.score + 10
            end
        end
        
        -- Reset spawn positions
        self.nextObstacle = self.nextObstacle - self.speed * deltaTime
        self.nextCoin = self.nextCoin - self.speed * deltaTime
    end
    
    function TempleRunGame:UpdatePlayer(deltaTime)
        -- Handle jumping
        if self.player.jumping then
            self.player.jumpVelocity = self.player.jumpVelocity + self.gravity * deltaTime
            self.player.y = self.player.y + self.player.jumpVelocity * deltaTime
            
            -- Land on ground
            if self.player.y >= self.groundY then
                self.player.y = self.groundY
                self.player.jumping = false
                self.player.jumpVelocity = 0
            end
        end
        
        -- Handle sliding timer
        if self.player.sliding then
            self.player.slideTimer = (self.player.slideTimer or 0) + deltaTime
            if self.player.slideTimer > 0.8 then
                self.player.sliding = false
                self.player.slideTimer = 0
            end
        end
        
        -- Smooth lane transitions
        local targetX = self.lanes[self.player.lane + 1]
        if self.player.x ~= targetX then
            local diff = targetX - self.player.x
            local moveSpeed = 800 * deltaTime
            if math.abs(diff) < moveSpeed then
                self.player.x = targetX
            else
                self.player.x = self.player.x + (diff > 0 and moveSpeed or -moveSpeed)
            end
        end
    end
    
    function TempleRunGame:SpawnObstacle()
        local lane = math.random(0, 2)
        local obstacleType = math.random(1, 3) -- 1=low, 2=high, 3=wide
        
        table.insert(self.obstacles, {
            x = self.lanes[lane + 1],
            y = -50,
            lane = lane,
            type = obstacleType,
            width = obstacleType == 3 and 60 or 30,
            height = obstacleType == 2 and 60 or 30
        })
    end
    
    function TempleRunGame:SpawnCoin()
        local lane = math.random(0, 2)
        table.insert(self.coins, {
            x = self.lanes[lane + 1],
            y = -30,
            lane = lane,
            size = 15
        })
    end
    
    function TempleRunGame:CheckObstacleCollision(obstacle)
        local playerLeft = self.player.x - self.player.size/2
        local playerRight = self.player.x + self.player.size/2
        local playerTop = self.player.y - self.player.size/2
        local playerBottom = self.player.y + self.player.size/2
        
        local obsLeft = obstacle.x - obstacle.width/2
        local obsRight = obstacle.x + obstacle.width/2
        local obsTop = obstacle.y - obstacle.height/2
        local obsBottom = obstacle.y + obstacle.height/2
        
        -- Check if player can avoid obstacle
        if obstacle.type == 1 and self.player.sliding then
            return false -- Can slide under low obstacles
        elseif obstacle.type == 2 and self.player.jumping then
            return false -- Can jump over high obstacles
        end
        
        -- Check collision
        if playerRight > obsLeft and playerLeft < obsRight and
           playerBottom > obsTop and playerTop < obsBottom then
            return true
        end
        
        return false
    end
    
    function TempleRunGame:CheckCoinCollection(coin)
        local dist = math.sqrt((self.player.x - coin.x)^2 + (self.player.y - coin.y)^2)
        return dist < 25
    end
    
    function TempleRunGame:OnPaint(w, h)
        -- Draw background (moving ground effect)
        surface.SetDrawColor(139, 69, 19, 255) -- Brown ground
        surface.DrawRect(0, 0, w, h)
        
        -- Draw lane lines
        surface.SetDrawColor(101, 67, 33, 255) -- Darker brown
        for i = 1, 2 do
            local lineX = (self.lanes[i] + self.lanes[i+1]) / 2
            surface.DrawRect(lineX - 2, 0, 4, h)
        end
        
        -- Draw obstacles
        for _, obstacle in ipairs(self.obstacles) do
            if obstacle.type == 1 then
                surface.SetDrawColor(160, 82, 45, 255) -- Saddle brown (low obstacle)
            elseif obstacle.type == 2 then
                surface.SetDrawColor(105, 105, 105, 255) -- Dim gray (high obstacle)
            else
                surface.SetDrawColor(128, 0, 0, 255) -- Maroon (wide obstacle)
            end
            
            surface.DrawRect(
                obstacle.x - obstacle.width/2,
                obstacle.y - obstacle.height/2,
                obstacle.width,
                obstacle.height
            )
        end
        
        -- Draw coins
        surface.SetDrawColor(255, 215, 0, 255) -- Gold
        for _, coin in ipairs(self.coins) do
            -- Draw a spinning coin
            local coinTime = CurTime() * 5
            local coinWidth = coin.size * (0.5 + 0.5 * math.abs(math.sin(coinTime)))
            
            surface.DrawRect(
                coin.x - coinWidth/2,
                coin.y - coin.size/2,
                coinWidth,
                coin.size
            )
        end
        
        -- Draw player
        local playerColor = Color(0, 100, 200, 255) -- Blue runner
        if self.player.sliding then
            playerColor = Color(0, 150, 0, 255) -- Green when sliding
        elseif self.player.jumping then
            playerColor = Color(200, 100, 0, 255) -- Orange when jumping
        end
        
        surface.SetDrawColor(playerColor.r, playerColor.g, playerColor.b, 255)
        local playerHeight = self.player.sliding and self.player.size/2 or self.player.size
        surface.DrawRect(
            self.player.x - self.player.size/2,
            self.player.y - playerHeight/2,
            self.player.size,
            playerHeight
        )
        
        -- Draw speed indicator
        draw.SimpleText("Speed: " .. math.floor(self.speed), ArcadeGames.Theme.Fonts.text, 10, 70, Color(255, 255, 255), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
        draw.SimpleText("Distance: " .. math.floor(self.distance), ArcadeGames.Theme.Fonts.text, 10, 90, Color(255, 255, 255), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
    end
    
    function TempleRunGame:OnKeyPress(key)
        -- Handle common keys via parent class
        ArcadeGames.GameBase.OnKeyPress(self, key)
        
        -- Game-specific keys
        if key == KEY_A or key == KEY_LEFT then
            -- Move left
            if self.player.lane > 0 then
                self.player.lane = self.player.lane - 1
            end
        elseif key == KEY_D or key == KEY_RIGHT then
            -- Move right
            if self.player.lane < 2 then
                self.player.lane = self.player.lane + 1
            end
        elseif key == KEY_W or key == KEY_UP or key == KEY_SPACE then
            -- Jump
            if not self.player.jumping and not self.player.sliding then
                self.player.jumping = true
                self.player.jumpVelocity = self.jumpForce
            end
        elseif key == KEY_S or key == KEY_DOWN then
            -- Slide
            if not self.player.jumping and not self.player.sliding then
                self.player.sliding = true
                self.player.slideTimer = 0
            end
        end
    end
    
    -- Register the game
    local templeRunGame = TempleRunGame:New()
    ArcadeGames.Games["templerun"] = templeRunGame
end

function ArcadeGames.Manager:RegisterGame(game)
    ArcadeGames.Games[game.name] = game
    ArcadeGames.DebugPrint("Registered game: " .. game.displayName)
end

function ArcadeGames.Manager:OpenMenu()
    if not ArcadeGames.UIManager then
        ArcadeGames.DebugPrint("Error: UI Manager not loaded")
        return
    end
    
    ArcadeGames.UIManager:CreateMainMenu()
end

function ArcadeGames.Manager:CloseMenu()
    if ArcadeGames.ActiveGame then
        ArcadeGames.ActiveGame:Stop()
        ArcadeGames.ActiveGame = nil
    end
    
    if IsValid(ArcadeGames.UIManager.mainFrame) then
        ArcadeGames.UIManager.mainFrame:Close()
    end
end

-- Initialize the manager
ArcadeGames.Manager:Initialize()


-- =============================================
-- CONSOLE COMMAND
-- =============================================

concommand.Add("arcade_open", function()
    if ArcadeGames.Manager then
        ArcadeGames.Manager:OpenMenu()
    else
        print("[Arcade Games] Error: Manager not initialized")
    end
end)

print("[Arcade Games] Standalone version loaded successfully! Use 'arcade_open' to play.")
