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
