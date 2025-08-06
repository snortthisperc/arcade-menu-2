-- Flappy Bird Game Implementation

local FlappyBirdGame = {}
setmetatable(FlappyBirdGame, {__index = ArcadeGames.GameBase})

function FlappyBirdGame:New()
    local game = ArcadeGames.GameBase:New("flappybird", "Flappy Bird")
    setmetatable(game, {__index = self})
    
    -- Load materials with error handling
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
    }
    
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
    
    -- Play flap sound if available
    surface.PlaySound("physics/flesh/flesh_impact_hard1.wav")
end

-- Register the game
local flappyBirdGame = FlappyBirdGame:New()
ArcadeGames.Games["flappybird"] = flappyBirdGame
