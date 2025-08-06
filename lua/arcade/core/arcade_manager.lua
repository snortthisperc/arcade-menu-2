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
