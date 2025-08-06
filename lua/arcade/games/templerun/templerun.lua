-- Temple Run Game Implementation

local TempleRunGame = {}
setmetatable(TempleRunGame, {__index = ArcadeGames.GameBase})

function TempleRunGame:New()
    local game = ArcadeGames.GameBase:New("templerun", "Temple Run")
    setmetatable(game, {__index = self})
    
    -- Try to load materials
    game:LoadMaterial("runner", "arcade/templerun/runner")
    game:LoadMaterial("runner_jump", "arcade/templerun/runner_jump")
    game:LoadMaterial("runner_slide", "arcade/templerun/runner_slide")
    game:LoadMaterial("obstacle_low", "arcade/templerun/obstacle_low")
    game:LoadMaterial("obstacle_high", "arcade/templerun/obstacle_high")
    game:LoadMaterial("obstacle_wide", "arcade/templerun/obstacle_wide")
    game:LoadMaterial("coin", "arcade/templerun/coin")
    game:LoadMaterial("ground", "arcade/templerun/ground")
    
    -- Check if materials loaded properly
    game.useTextures = game:CheckMaterials()
    
    -- Game specific properties
    game.player = {
        x = 400, -- Center lane
        y = 500, -- Ground level
        lane = 1, -- 0=left, 1=center, 2=right
        jumping = false,
        sliding = false,
        jumpVelocity = 0,
        size = 30,
        animFrame = 0,
        animTimer = 0
    }
    
    game.obstacles = {}
    game.coins = {}
    game.lanes = {300, 400, 500} -- X positions for lanes
    game.speed = 300
    game.distance = 0
    game.jumpForce = -600
    game.gravity = 1500
    game.groundY = 500
    game.nextObstacle = 600
    game.nextCoin = 400
    game.difficultyTimer = 0
    game.difficultyLevel = 1
    
    return game
end

function TempleRunGame:Initialize()
    self:SetState(self.STATE_TUTORIAL)
end

function TempleRunGame:OnStart()
    self.player.x = self.lanes[2]
    self.player.y = self.groundY
    self.player.lane = 1
    self.player.jumping = false
    self.player.sliding = false
    self.player.jumpVelocity = 0
    self.player.animFrame = 0
    self.player.animTimer = 0
    
    self.obstacles = {}
    self.coins = {}
    self.distance = 0
    self.speed = 300
    self.nextObstacle = 600
    self.nextCoin = 400
    self.difficultyTimer = 0
    self.difficultyLevel = 1
end

function TempleRunGame:OnThink(deltaTime)
    -- Tutorial mode
    if self.state == self.STATE_TUTORIAL then
        -- Simple animation in tutorial mode
        self.player.animTimer = self.player.animTimer + deltaTime
        self.player.animFrame = math.floor(self.player.animTimer * 8) % 4
        return
    end
    
    -- Game over state
    if self.state == self.STATE_GAME_OVER then
        return
    end
    
    -- Increase speed over time
    self.speed = 300 + (self.difficultyLevel - 1) * 50
    self.distance = self.distance + self.speed * deltaTime
    self.score = math.floor(self.distance / 10)
    
    -- Update difficulty
    self.difficultyTimer = self.difficultyTimer + deltaTime
    if self.difficultyTimer > 10 and self.difficultyLevel < 5 then
        self.difficultyLevel = self.difficultyLevel + 1
        self.difficultyTimer = 0
    end
    
    -- Update player animation
    self.player.animTimer = self.player.animTimer + deltaTime
    self.player.animFrame = math.floor(self.player.animTimer * 8) % 4
    
    -- Update player physics
    self:UpdatePlayer(deltaTime)
    
    -- Spawn obstacles
    if self.nextObstacle <= self.gameHeight then
        self:SpawnObstacle()
        self.nextObstacle = self.nextObstacle + math.random(200, 400) - (self.difficultyLevel * 20)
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
        coin.rotation = (coin.rotation or 0) + deltaTime * 180 -- Rotate coins
        
        -- Remove off-screen coins
        if coin.y > self.gameHeight + 50 then
            table.remove(self.coins, i)
        elseif self:CheckCoinCollection(coin) then
            table.remove(self.coins, i)
            self.score = self.score + 10
            surface.PlaySound("ambient/levels/canals/drip" .. math.random(1, 4) .. ".wav")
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
            surface.PlaySound("physics/concrete/concrete_impact_soft" .. math.random(1, 3) .. ".wav")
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
    
    -- Avoid placing obstacles in the same lane too often
    if #self.obstacles > 0 then
        local lastObstacle = self.obstacles[#self.obstacles]
        if lastObstacle.y > -100 and lastObstacle.lane == lane then
            lane = (lane + 1) % 3
        end
    end
    
    local obstacleType = math.random(1, 3) -- 1=low, 2=high, 3=wide
    
    -- Higher chance of harder obstacles at higher difficulty
    if self.difficultyLevel > 2 and math.random() < 0.3 then
        obstacleType = 3 -- Wide obstacles are harder
    end
    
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
    
    -- Sometimes spawn coin patterns
    if math.random() < 0.3 then
        local coinY = -30
        for i = 1, math.random(3, 5) do
            table.insert(self.coins, {
                x = self.lanes[lane + 1],
                y = coinY - (i * 40),
                lane = lane,
                size = 15,
                rotation = 0
            })
        end
    else
        table.insert(self.coins, {
            x = self.lanes[lane + 1],
            y = -30,
            lane = lane,
            size = 15,
            rotation = 0
        })
    end
end

function TempleRunGame:CheckObstacleCollision(obstacle)
    local playerLeft = self.player.x - self.player.size/2
    local playerRight = self.player.x + self.player.size/2
    local playerTop = self.player.y - self.player.size/2
    local playerBottom = self.player.y + self.player.size/2
    
    -- Adjust hitbox when sliding
    if self.player.sliding then
        playerTop = self.player.y - self.player.size/4
        playerBottom = self.player.y + self.player.size/4
    end
    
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
    if self.useTextures and not self.materials.ground:IsError() then
        surface.SetMaterial(self.materials.ground)
        surface.SetDrawColor(255, 255, 255, 255)
        
        -- Tile the ground texture
        local groundOffset = (self.distance * 0.5) % 256
        for y = 0, h, 256 do
            for x = -256, w, 256 do
                surface.DrawTexturedRect(x + groundOffset, y, 256, 256)
            end
        end
    else
        -- Fallback ground
        surface.SetDrawColor(139, 69, 19, 255) -- Brown ground
        surface.DrawRect(0, 0, w, h)
        
        -- Draw moving ground lines
        surface.SetDrawColor(101, 67, 33, 255) -- Darker brown
        local lineSpacing = 50
        local lineOffset = (self.distance * 0.5) % lineSpacing
        for y = 0, h, lineSpacing {
            surface.DrawRect(0, y + lineOffset, w, 2)
        }
    end
    
    -- Draw lane lines
    surface.SetDrawColor(101, 67, 33, 255) -- Darker brown
    for i = 1, 2 do
        local lineX = (self.lanes[i] + self.lanes[i+1]) / 2
        surface.DrawRect(lineX - 2, 0, 4, h)
    end
    
    -- Draw obstacles
    for _, obstacle in ipairs(self.obstacles) do
        if self.useTextures then
            local obstacleMat = nil
            if obstacle.type == 1 then
                obstacleMat = self.materials.obstacle_low
            elseif obstacle.type == 2 then
                obstacleMat = self.materials.obstacle_high
            else
                obstacleMat = self.materials.obstacle_wide
            end
            
            if not obstacleMat:IsError() then
                surface.SetMaterial(obstacleMat)
                surface.SetDrawColor(255, 255, 255, 255)
                surface.DrawTexturedRect(
                    obstacle.x - obstacle.width/2,
                    obstacle.y - obstacle.height/2,
                    obstacle.width,
                    obstacle.height
                )
            else
                self:DrawObstacleFallback(obstacle)
            end
        else
            self:DrawObstacleFallback(obstacle)
        end
    end
    
    -- Draw coins
    for _, coin in ipairs(self.coins) do
        if self.useTextures and not self.materials.coin:IsError() then
            surface.SetMaterial(self.materials.coin)
            surface.SetDrawColor(255, 255, 255, 255)
            
            -- Draw rotating coin
            local mat = Matrix()
            mat:Translate(Vector(coin.x, coin.y, 0))
            mat:Rotate(Angle(0, coin.rotation, 0))
            mat:Translate(Vector(-coin.size, -coin.size, 0))
            
            cam.PushModelMatrix(mat)
            surface.DrawTexturedRect(0, 0, coin.size * 2, coin.size * 2)
            cam.PopModelMatrix()
        else
            -- Draw a spinning coin
            local coinTime = coin.rotation or (CurTime() * 180)
            local coinWidth = coin.size * (0.5 + 0.5 * math.abs(math.sin(math.rad(coinTime))))
            
            surface.SetDrawColor(255, 215, 0, 255) -- Gold
            surface.DrawRect(
                coin.x - coinWidth/2,
                coin.y - coin.size/2,
                coinWidth,
                coin.size
            )
        end
    end
    
    -- Draw player
    if self.useTextures then
        local playerMat = self.materials.runner
        if self.player.jumping then
            playerMat = self.materials.runner_jump
        elseif self.player.sliding then
            playerMat = self.materials.runner_slide
        end
        
        if not playerMat:IsError() then
            surface.SetMaterial(playerMat)
            surface.SetDrawColor(255, 255, 255, 255)
            
            local playerHeight = self.player.sliding and self.player.size/2 or self.player.size
            surface.DrawTexturedRect(
                self.player.x - self.player.size/2,
                self.player.y - playerHeight/2,
                self.player.size,
                playerHeight
            )
        else
            self:DrawPlayerFallback()
        end
    else
        self:DrawPlayerFallback()
    end
    
    -- Draw UI elements
    draw.SimpleText("Speed: " .. math.floor(self.speed), ArcadeGames.Theme.Fonts.text, 10, 70, ArcadeGames.Theme.Colors.text, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
    draw.SimpleText("Distance: " .. math.floor(self.distance), ArcadeGames.Theme.Fonts.text, 10, 90, ArcadeGames.Theme.Colors.text, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
    draw.SimpleText("Level: " .. self.difficultyLevel, ArcadeGames.Theme.Fonts.text, 10, 110, ArcadeGames.Theme.Colors.accent, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
    
    -- Draw tutorial if in tutorial mode
    if self.state == self.STATE_TUTORIAL then
        -- Semi-transparent overlay
        surface.SetDrawColor(0, 0, 0, 150)
        surface.DrawRect(0, 0, w, h)
        
        -- Instructions
        draw.SimpleText("TEMPLE RUN", ArcadeGames.Theme.Fonts.title, w/2, h/4, ArcadeGames.Theme.Colors.accent, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        draw.SimpleText("LEFT/RIGHT to change lanes", ArcadeGames.Theme.Fonts.text, w/2, h/2 - 30, ArcadeGames.Theme.Colors.text, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        draw.SimpleText("UP/SPACE to jump over obstacles", ArcadeGames.Theme.Fonts.text, w/2, h/2, ArcadeGames.Theme.Colors.text, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        draw.SimpleText("DOWN to slide under obstacles", ArcadeGames.Theme.Fonts.text, w/2, h/2 + 30, ArcadeGames.Theme.Colors.text, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        draw.SimpleText("Press SPACE to start", ArcadeGames.Theme.Fonts.subtitle, w/2, h*3/4, ArcadeGames.Theme.Colors.highlight, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end
end

function TempleRunGame:DrawPlayerFallback()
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
    
    -- Draw simple face
    surface.SetDrawColor(255, 255, 255, 255)
    surface.DrawRect(self.player.x - 7, self.player.y - 5, 4, 4) -- Left eye
    surface.DrawRect(self.player.x + 3, self.player.y - 5, 4, 4) -- Right eye
    
    if not self.player.sliding then
        surface.DrawRect(self.player.x - 5, self.player.y + 5, 10, 2) -- Mouth
    end
end

function TempleRunGame:DrawObstacleFallback(obstacle)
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
    
    -- Add some detail
    surface.SetDrawColor(0, 0, 0, 50)
    surface.DrawOutlinedRect(
        obstacle.x - obstacle.width/2,
        obstacle.y - obstacle.height/2,
        obstacle.width,
        obstacle.height,
        2
    )
end

function TempleRunGame:OnKeyPress(key)
    -- Handle common keys via parent class
    ArcadeGames.GameBase.OnKeyPress(self, key)
    
    -- Game-specific keys
    if key == KEY_SPACE and self.state == self.STATE_TUTORIAL then
        self:Start()
    elseif key == KEY_A or key == KEY_LEFT then
        -- Move left
        if self.player.lane > 0 then
            self.player.lane = self.player.lane - 1
            surface.PlaySound("player/footsteps/concrete" .. math.random(1, 4) .. ".wav")
        end
    elseif key == KEY_D or key == KEY_RIGHT then
        -- Move right
        if self.player.lane < 2 then
            self.player.lane = self.player.lane + 1
            surface.PlaySound("player/footsteps/concrete" .. math.random(1, 4) .. ".wav")
        end
    elseif key == KEY_W or key == KEY_UP or key == KEY_SPACE then
        -- Jump
        if not self.player.jumping and not self.player.sliding then
            self.player.jumping = true
            self.player.jumpVelocity = self.jumpForce
            surface.PlaySound("physics/body/body_medium_impact_soft" .. math.random(1, 7) .. ".wav")
        end
    elseif key == KEY_S or key == KEY_DOWN then
        -- Slide
        if not self.player.jumping and not self.player.sliding then
            self.player.sliding = true
            self.player.slideTimer = 0
            surface.PlaySound("physics/surfaces/sand_slide1.wav")
        end
    end
end

-- Register the game
local templeRunGame = TempleRunGame:New()
ArcadeGames.Games["templerun"] = templeRunGame
