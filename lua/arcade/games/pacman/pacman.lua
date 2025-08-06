-- Pac-Man Game Implementation

local PacManGame = {}
setmetatable(PacManGame, {__index = ArcadeGames.GameBase})

function PacManGame:New()
    local game = ArcadeGames.GameBase:New("pacman", "Pac-Man")
    setmetatable(game, {__index = self})
    
    -- Try to load materials
    game:LoadMaterial("pacman", "arcade/pacman/pacman")
    game:LoadMaterial("ghost_red", "arcade/pacman/ghost_red")
    game:LoadMaterial("ghost_pink", "arcade/pacman/ghost_pink")
    game:LoadMaterial("ghost_blue", "arcade/pacman/ghost_blue")
    game:LoadMaterial("ghost_orange", "arcade/pacman/ghost_orange")
    game:LoadMaterial("pellet", "arcade/pacman/pellet")
    game:LoadMaterial("wall", "arcade/pacman/wall")
    
    -- Check if materials loaded properly
    game.useTextures = game:CheckMaterials()
    
    -- Game specific properties
    game.player = {
        x = 400, 
        y = 300, 
        dir = 0,      -- 0=right, 1=down, 2=left, 3=up
        nextDir = 0,
        speed = 100,
        mouthAngle = 0,
        mouthOpen = true,
        mouthSpeed = 10,
        animTimer = 0
    }
    
    game.ghosts = {}
    game.pellets = {}
    game.walls = {}
    game.cellSize = 20
    game.powerPelletActive = false
    game.powerPelletTime = 0
    game.powerPelletDuration = 10
    game.level = 1
    
    return game
end

function PacManGame:Initialize()
    self:SetState(self.STATE_TUTORIAL)
    self:CreateMaze()
    self:SpawnPellets()
    self:SpawnGhosts()
end

function PacManGame:CreateMaze()
    -- Simple maze layout (1 = wall, 0 = empty, 2 = power pellet)
    self.maze = {
        {1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1},
        {1,2,0,0,0,0,0,0,0,1,1,0,0,0,0,0,0,0,2,1},
        {1,0,1,1,0,1,1,1,0,1,1,0,1,1,1,0,1,1,0,1},
        {1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1},
        {1,0,1,1,0,1,0,1,1,1,1,1,1,0,1,0,1,1,0,1},
        {1,0,0,0,0,1,0,0,0,1,1,0,0,0,1,0,0,0,0,1},
        {1,1,1,1,0,1,1,1,0,1,1,0,1,1,1,0,1,1,1,1},
        {0,0,0,1,0,1,0,0,0,0,0,0,0,0,1,0,1,0,0,0},
        {1,1,1,1,0,1,0,1,1,0,0,1,1,0,1,0,1,1,1,1},
        {0,0,0,0,0,0,0,1,0,0,0,0,1,0,0,0,0,0,0,0},
        {1,1,1,1,0,1,0,1,1,1,1,1,1,0,1,0,1,1,1,1},
        {0,0,0,1,0,1,0,0,0,0,0,0,0,0,1,0,1,0,0,0},
        {1,1,1,1,0,1,1,1,0,1,1,0,1,1,1,0,1,1,1,1},
        {1,0,0,0,0,0,0,0,0,1,1,0,0,0,0,0,0,0,0,1},
        {1,0,1,1,0,1,1,1,0,1,1,0,1,1,1,0,1,1,0,1},
        {1,2,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,2,1},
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
                    collected = false,
                    isPowerPellet = false
                })
            elseif self.maze[y][x] == 2 then
                table.insert(self.pellets, {
                    x = (x-1) * self.cellSize + self.cellSize/2,
                    y = (y-1) * self.cellSize + self.cellSize/2,
                    collected = false,
                    isPowerPellet = true
                })
            end
        end
    end
end

function PacManGame:SpawnGhosts()
    self.ghosts = {
        {x = 200, y = 200, dir = 0, color = Color(255, 0, 0), speed = 80, frightened = false},
        {x = 300, y = 200, dir = 1, color = Color(255, 192, 203), speed = 80, frightened = false},
        {x = 400, y = 200, dir = 2, color = Color(0, 255, 255), speed = 80, frightened = false},
        {x = 500, y = 200, dir = 3, color = Color(255, 165, 0), speed = 80, frightened = false}
    }
end

function PacManGame:OnStart()
    self.player.x = 400
    self.player.y = 300
    self.player.dir = 0
    self.player.nextDir = 0
    self.powerPelletActive = false
    self.powerPelletTime = 0
    self:SpawnPellets()
    self:SpawnGhosts()
end

function PacManGame:OnThink(deltaTime)
    -- Tutorial mode
    if self.state == self.STATE_TUTORIAL then
        -- Animate Pac-Man's mouth in tutorial mode
        self.player.animTimer = self.player.animTimer + deltaTime
        self.player.mouthAngle = 45 * math.abs(math.sin(self.player.animTimer * 5))
        return
    }
    
    -- Game over state
    if self.state == self.STATE_GAME_OVER then
        return
    }
    
    -- Update Pac-Man's mouth animation
    self.player.animTimer = self.player.animTimer + deltaTime
    self.player.mouthAngle = 45 * math.abs(math.sin(self.player.animTimer * 10))
    
    -- Update power pellet timer
    if self.powerPelletActive then
        self.powerPelletTime = self.powerPelletTime - deltaTime
        if self.powerPelletTime <= 0 then
            self.powerPelletActive = false
            for _, ghost in ipairs(self.ghosts) do
                ghost.frightened = false
            end
        end
    end
    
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
    if self.player.y < 0 then self.player.y = self.gameHeight end
    if self.player.y > self.gameHeight then self.player.y = 0 end
end

function PacManGame:UpdateGhosts(deltaTime)
    local dirs = {{1,0}, {0,1}, {-1,0}, {0,-1}}
    
    for _, ghost in ipairs(self.ghosts) do
        -- Adjust speed based on frightened state
        local ghostSpeed = ghost.frightened and ghost.speed * 0.6 or ghost.speed
        
        -- Simple AI: random direction changes with bias toward Pac-Man when not frightened
        if math.random() < 0.02 then
            if ghost.frightened then
                -- Frightened ghosts move randomly
                ghost.dir = math.random(0, 3)
            else
                -- Normal ghosts have a chance to move toward Pac-Man
                if math.random() < 0.7 then
                    -- Try to move toward Pac-Man
                    local dx = self.player.x - ghost.x
                    local dy = self.player.y - ghost.y
                    
                    if math.abs(dx) > math.abs(dy) then
                        ghost.dir = dx > 0 and 0 or 2
                    else
                        ghost.dir = dy > 0 and 1 or 3
                    end
                else
                    -- Random direction
                    ghost.dir = math.random(0, 3)
                end
            end
        end
        
        local newX = ghost.x + dirs[ghost.dir + 1][1] * ghostSpeed * deltaTime
        local newY = ghost.y + dirs[ghost.dir + 1][2] * ghostSpeed * deltaTime
        
        if not self:CheckWallCollision(newX, newY, 10) then
            ghost.x = newX
            ghost.y = newY
        else
            ghost.dir = math.random(0, 3)
        end
        
        -- Wrap around screen
        if ghost.x < 0 then ghost.x = self.gameWidth end
        if ghost.x > self.gameWidth then ghost.x = 0 end
        if ghost.y < 0 then ghost.y = self.gameHeight end
        if ghost.y > self.gameHeight then ghost.y = 0 end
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
                
                if pellet.isPowerPellet then
                    -- Power pellet collected
                    self.powerPelletActive = true
                    self.powerPelletTime = self.powerPelletDuration
                    self.score = self.score + 50
                    
                    -- Make ghosts frightened
                    for _, ghost in ipairs(self.ghosts) do
                        ghost.frightened = true
                    end
                    
                    -- Play power pellet sound
                    surface.PlaySound("ambient/energy/zap5.wav")
                else
                    -- Regular pellet
                    self.score = self.score + 10
                    
                    -- Play pellet sound
                    surface.PlaySound("buttons/button17.wav")
                end
            end
        end
    end
    
    -- Check ghost collision
    for i, ghost in ipairs(self.ghosts) do
        local dist = math.sqrt((self.player.x - ghost.x)^2 + (self.player.y - ghost.y)^2)
        if dist < 20 then
            if ghost.frightened then
                -- Eat the ghost
                ghost.x = 400
                ghost.y = 200
                ghost.frightened = false
                self.score = self.score + 200
                
                -- Play ghost eaten sound
                surface.PlaySound("npc/headcrab/headbite.wav")
            else
                -- Game over
                self:GameOver()
                
                -- Play death sound
                surface.PlaySound("ambient/machines/machine_stop1.wav")
                return
            end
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
        self.level = self.level + 1
        
        -- Increase difficulty
        for _, ghost in ipairs(self.ghosts) do
            ghost.speed = ghost.speed + 10
        end
        
        -- Respawn pellets for next level
        self:SpawnPellets()
        
        -- Play level complete sound
        surface.PlaySound("ambient/alarms/klaxon1.wav")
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

function PacManGame:OnPaint(w, h)
    -- Draw maze background
    surface.SetDrawColor(0, 0, 0, 255)
    surface.DrawRect(0, 0, w, h)
    
    -- Draw walls
    surface.SetDrawColor(0, 0, 255, 255)
    for _, wall in ipairs(self.walls) do
        if self.useTextures and not self.materials.wall:IsError() then
            surface.SetMaterial(self.materials.wall)
            surface.SetDrawColor(255, 255, 255, 255)
            surface.DrawTexturedRect(wall.x, wall.y, wall.w, wall.h)
        else
            surface.SetDrawColor(0, 0, 255, 255)
            surface.DrawRect(wall.x, wall.y, wall.w, wall.h)
        end
    end
    
    -- Draw pellets
    for _, pellet in ipairs(self.pellets) do
        if not pellet.collected then
            if pellet.isPowerPellet then
                -- Power pellet - larger and pulsing
                local size = 6 + math.sin(CurTime() * 5) * 2
                
                if self.useTextures and not self.materials.pellet:IsError() then
                    surface.SetMaterial(self.materials.pellet)
                    surface.SetDrawColor(255, 255, 255, 255)
                    surface.DrawTexturedRect(pellet.x - size, pellet.y - size, size * 2, size * 2)
                else
                    surface.SetDrawColor(255, 255, 0, 255)
                    surface.DrawRect(pellet.x - size, pellet.y - size, size * 2, size * 2)
                }
            else
                -- Regular pellet
                if self.useTextures and not self.materials.pellet:IsError() then
                    surface.SetMaterial(self.materials.pellet)
                    surface.SetDrawColor(255, 255, 255, 255)
                    surface.DrawTexturedRect(pellet.x - 2, pellet.y - 2, 4, 4)
                else
                    surface.SetDrawColor(255, 255, 0, 255)
                    surface.DrawRect(pellet.x - 2, pellet.y - 2, 4, 4)
                }
            end
        end
    end
    
    -- Draw player (Pac-Man)
    if self.useTextures and not self.materials.pacman:IsError() then
        surface.SetMaterial(self.materials.pacman)
        surface.SetDrawColor(255, 255, 255, 255)
        
        -- Rotate based on direction
        local mat = Matrix()
        mat:Translate(Vector(self.player.x, self.player.y, 0))
        mat:Rotate(Angle(0, 0, self.player.dir * 90))
        mat:Translate(Vector(-10, -10, 0))
        
        cam.PushModelMatrix(mat)
        surface.DrawTexturedRect(0, 0, 20, 20)
        cam.PopModelMatrix()
    else
        -- Draw as a circle with a mouth
        surface.SetDrawColor(255, 255, 0, 255)
        
        local startAngle = self.player.dir * 90 + self.player.mouthAngle
        local endAngle = self.player.dir * 90 - self.player.mouthAngle + 360
        
        draw.NoTexture()
        surface.DrawPoly(self:CreateCircle(self.player.x, self.player.y, 10, 20, startAngle, endAngle))
    end
    
    -- Draw ghosts
    for i, ghost in ipairs(self.ghosts) do
        local ghostColor = ghost.frightened and 
            (self.powerPelletTime < 3 and math.sin(CurTime() * 10) > 0 and Color(255, 255, 255) or Color(0, 0, 255)) 
            or ghost.color
        
        if self.useTextures then
            local ghostMat = nil
            if ghost.frightened then
                -- Use blue ghost texture
                ghostMat = self.materials.ghost_blue
            else
                -- Use appropriate ghost texture
                local ghostMats = {
                    self.materials.ghost_red,
                    self.materials.ghost_pink,
                    self.materials.ghost_blue,
                    self.materials.ghost_orange
                }
                ghostMat = ghostMats[i]
            end
            
            if ghostMat and not ghostMat:IsError() then
                surface.SetMaterial(ghostMat)
                surface.SetDrawColor(255, 255, 255, 255)
                surface.DrawTexturedRect(ghost.x - 10, ghost.y - 10, 20, 20)
            else
                self:DrawGhostFallback(ghost, ghostColor)
            }
        else
            self:DrawGhostFallback(ghost, ghostColor)
        end
    end
    
    -- Draw level indicator
    draw.SimpleText("Level: " .. self.level, ArcadeGames.Theme.Fonts.text, 10, 70, ArcadeGames.Theme.Colors.text, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
    
    -- Draw power pellet timer if active
    if self.powerPelletActive then
        draw.SimpleText("Power: " .. math.ceil(self.powerPelletTime), ArcadeGames.Theme.Fonts.text, 10, 90, ArcadeGames.Theme.Colors.accent, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
    end
    
    -- Draw tutorial if in tutorial mode
    if self.state == self.STATE_TUTORIAL then
        -- Semi-transparent overlay
        surface.SetDrawColor(0, 0, 0, 150)
        surface.DrawRect(0, 0, w, h)
        
        -- Instructions
        draw.SimpleText("PAC-MAN", ArcadeGames.Theme.Fonts.title, w/2, h/4, ArcadeGames.Theme.Colors.accent, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        draw.SimpleText("Use ARROW KEYS or WASD to move", ArcadeGames.Theme.Fonts.text, w/2, h/2, ArcadeGames.Theme.Colors.text, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        draw.SimpleText("Collect all pellets and avoid ghosts", ArcadeGames.Theme.Fonts.text, w/2, h/2 + 30, ArcadeGames.Theme.Colors.text, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        draw.SimpleText("Power pellets let you eat ghosts", ArcadeGames.Theme.Fonts.text, w/2, h/2 + 60, ArcadeGames.Theme.Colors.text, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        draw.SimpleText("Press SPACE to start", ArcadeGames.Theme.Fonts.subtitle, w/2, h*3/4, ArcadeGames.Theme.Colors.highlight, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end
end

function PacManGame:DrawGhostFallback(ghost, color)
    -- Draw ghost body
    surface.SetDrawColor(color.r, color.g, color.b, 255)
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

function PacManGame:OnKeyPress(key)
    -- Handle common keys via parent class
    ArcadeGames.GameBase.OnKeyPress(self, key)
    
    -- Game-specific keys
    if key == KEY_SPACE and self.state == self.STATE_TUTORIAL then
        self:Start()
    elseif key == KEY_W or key == KEY_UP then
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
