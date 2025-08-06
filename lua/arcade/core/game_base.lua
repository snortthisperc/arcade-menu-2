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
