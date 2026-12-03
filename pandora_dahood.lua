--[[
    Pandora - Da Hood Script
    Repositorio: https://raw.githubusercontent.com/endisneverd-alt/pandora/main/pandora.lua
    
    Funcionalidades:
        Aimbot (Camera Lock com Smoothing e FOV)
        Triggerbot (Disparo rapido ao passar a mira em inimigo)
        Melee Reach (Extensao de alcance de soco)
        Auto Buy Full Armor (Compra silenciosa ao passar na armor)
]]

---------------------------------------------------------------------
-- SERVICES
---------------------------------------------------------------------
local Players          = game:GetService("Players")
local RunService       = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local GuiService       = game:GetService("GuiService")
local StarterGui       = game:GetService("StarterGui")

local LocalPlayer = Players.LocalPlayer
local Camera      = workspace.CurrentCamera
local Mouse       = LocalPlayer:GetMouse()

---------------------------------------------------------------------
-- CARREGAR PANDORA UI
---------------------------------------------------------------------
local Pandora = loadstring(game:HttpGet("https://raw.githubusercontent.com/endisneverd-alt/pandora/main/pandora.lua"))()
Pandora.configuration.hideKeybind = Enum.KeyCode.Insert

---------------------------------------------------------------------
-- TABELA DE CONFIGURACOES (lida pela UI e pelo backend)
---------------------------------------------------------------------
local Config = {
    -- Aimbot
    Aimbot_Enabled    = false,
    Aimbot_StickyAim  = false,
    Aimbot_Smoothness = 0.20,
    Aimbot_FOV        = 120,
    Aimbot_TargetPart = "Head",
    Aimbot_HitBones   = {},

    -- Triggerbot
    Trigger_Enabled   = false,
    Trigger_Delay     = 0,
    Trigger_HoldKey   = nil,

    -- Melee
    Melee_Reach       = 5,

    -- Misc
    Misc_AutoBuyArmor = false,
}

---------------------------------------------------------------------
-- VARIAVEIS INTERNAS DO AIMBOT
---------------------------------------------------------------------
local currentTarget      = nil   -- Player alvo atual (sticky aim)
local aimbotActive       = false -- se a mira esta sendo aplicada agora
local fovCircle          = nil   -- Drawing circle do FOV

-- Criar circulo de FOV na tela (se Drawing API disponivel)
pcall(function()
    fovCircle = Drawing.new("Circle")
    fovCircle.Color = Color3.fromRGB(255, 50, 50)
    fovCircle.Thickness = 1.5
    fovCircle.Filled = false
    fovCircle.Transparency = 0.6
    fovCircle.Visible = false
    fovCircle.NumSides = 64
end)

---------------------------------------------------------------------
-- FUNCOES UTILITARIAS
---------------------------------------------------------------------

-- Checa se um personagem esta vivo
local function isAlive(character)
    if not character then return false end
    local hum = character:FindFirstChildOfClass("Humanoid")
    if not hum then return false end
    if hum.Health <= 0 then return false end
    local hrp = character:FindFirstChild("HumanoidRootPart")
    if not hrp then return false end
    return true
end

-- Checa se o jogador local esta vivo
local function localAlive()
    return LocalPlayer.Character and isAlive(LocalPlayer.Character)
end

-- Pega a parte alvo do personagem de um jogador
local function getTargetPart(character, partName)
    if not character then return nil end
    -- Prioridade: parte pedida > HumanoidRootPart > Head
    local part = character:FindFirstChild(partName)
                 or character:FindFirstChild("HumanoidRootPart")
                 or character:FindFirstChild("Head")
    return part
end

-- Checa se um jogador eh inimigo (Da Hood nao tem times, todos sao inimigos)
local function isEnemy(player)
    if not player then return false end
    if player == LocalPlayer then return false end
    if not player.Character then return false end
    if not isAlive(player.Character) then return false end

    -- Da Hood: Checa se o personagem esta "knocked" (caido) ou morto
    local knocked = player.Character:FindFirstChild("BodyEffects")
    if knocked then
        local ko = knocked:FindFirstChild("KO") or knocked:FindFirstChild("K.O")
        if ko and ko:IsA("BoolValue") and ko.Value == true then
            return false -- esta caido, ignorar
        end
        local dead = knocked:FindFirstChild("Dead")
        if dead and dead:IsA("BoolValue") and dead.Value == true then
            return false
        end
    end

    return true
end

-- Distancia na tela (pixels) entre o centro da tela e a posicao 3D de uma parte
local function screenDistance(part)
    local screenPos, onScreen = Camera:WorldToViewportPoint(part.Position)
    if not onScreen then return math.huge end
    local center = Vector2.new(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y / 2)
    local partScreen = Vector2.new(screenPos.X, screenPos.Y)
    return (partScreen - center).Magnitude
end

-- Encontra o jogador mais proximo da mira dentro do FOV
local function getClosestPlayer()
    local closest      = nil
    local closestDist  = math.huge
    local fovRadius    = Config.Aimbot_FOV

    for _, player in ipairs(Players:GetPlayers()) do
        if isEnemy(player) then
            local part = getTargetPart(player.Character, Config.Aimbot_TargetPart)
            if part then
                local dist = screenDistance(part)
                if dist < fovRadius and dist < closestDist then
                    closestDist = dist
                    closest = player
                end
            end
        end
    end

    return closest
end

---------------------------------------------------------------------
-- LOOP PRINCIPAL DO AIMBOT (RenderStepped = a cada frame)
---------------------------------------------------------------------
local aimbotConnection = RunService.RenderStepped:Connect(function()
    -- Atualizar circulo de FOV
    if fovCircle then
        fovCircle.Visible = Config.Aimbot_Enabled
        fovCircle.Radius = Config.Aimbot_FOV
        fovCircle.Position = Vector2.new(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y / 2)
    end

    -- Se aimbot desligado, limpar alvo
    if not Config.Aimbot_Enabled then
        currentTarget = nil
        return
    end

    -- Nao fazer nada se o jogador local esta morto
    if not localAlive() then
        currentTarget = nil
        return
    end

    -- Selecionar alvo
    local target = nil

    if Config.Aimbot_StickyAim and currentTarget and isEnemy(currentTarget) then
        -- Manter no alvo atual se sticky aim ativado
        target = currentTarget
    else
        target = getClosestPlayer()
    end

    currentTarget = target

    if not target or not target.Character then return end

    local part = getTargetPart(target.Character, Config.Aimbot_TargetPart)
    if not part then return end

    -- Calcular direcao e aplicar smooth
    local smoothFactor = math.clamp(1 - Config.Aimbot_Smoothness, 0.05, 1)

    local currentCF  = Camera.CFrame
    local targetCF   = CFrame.lookAt(currentCF.Position, part.Position)

    -- Interpolar entre a rotacao atual e a rotacao alvo
    Camera.CFrame = currentCF:Lerp(targetCF, smoothFactor)
end)

---------------------------------------------------------------------
-- LOOP DO TRIGGERBOT (RenderStepped + GetMouseLocation + 0ms overhead)
---------------------------------------------------------------------
local lastTriggerShot = 0
local isTriggerClicking = false
local triggerRayParams = RaycastParams.new()
triggerRayParams.FilterType = Enum.RaycastFilterType.Exclude
triggerRayParams.IgnoreWater = true

local function isMouseOverMenu()
    local main = Pandora.MainFrame
    if not main or not main.Visible then return false end
    local m = UserInputService:GetMouseLocation()
    local inset = GuiService:GetGuiInset()
    local mx, my = m.X - inset.X, m.Y - inset.Y
    local pos, size = main.AbsolutePosition, main.AbsoluteSize
    return mx >= pos.X and mx <= (pos.X + size.X) and my >= pos.Y and my <= (pos.Y + size.Y)
end

local function fireTriggerClick()
    if mouse1press and mouse1release then
        isTriggerClicking = true
        mouse1press()
        task.spawn(function()
            RunService.RenderStepped:Wait()
            mouse1release()
            isTriggerClicking = false
        end)
    elseif mouse1click then
        mouse1click()
    elseif Input and Input.MouseButton1Click then
        Input.MouseButton1Click()
    end
end

local triggerConnection = RunService.RenderStepped:Connect(function()
    if not Config.Trigger_Enabled then return end
    if isTriggerClicking then return end
    if not localAlive() then return end
    if isMouseOverMenu() then return end

    local now = os.clock()
    if Config.Trigger_Delay > 0 and (now - lastTriggerShot) < (Config.Trigger_Delay / 1000) then
        return
    end

    -- Checar hold key (se definida, so atirar enquanto segura a tecla)
    local holdKey = Pandora.Flags["Trigger_HoldKey"]
    if holdKey and typeof(holdKey) == "EnumItem" then
        if not UserInputService:IsKeyDown(holdKey) then
            return
        end
    end

    -- Atualizar filtro (ignora proprio personagem e pasta Ignored do Da Hood)
    local ignoredFolder = workspace:FindFirstChild("Ignored")
    if ignoredFolder then
        triggerRayParams.FilterDescendantsInstances = {LocalPlayer.Character, ignoredFolder}
    else
        triggerRayParams.FilterDescendantsInstances = {LocalPlayer.Character}
    end

    -- Raycast na posicao exata do cursor / mira (funciona em 1a e 3a pessoa)
    local mouseLoc = UserInputService:GetMouseLocation()
    local ray = Camera:ViewportPointToRay(mouseLoc.X, mouseLoc.Y)
    local result = workspace:Raycast(ray.Origin, ray.Direction * 1000, triggerRayParams)

    if result and result.Instance then
        local hitChar = result.Instance:FindFirstAncestorOfClass("Model")
        if hitChar then
            local hitPlayer = Players:GetPlayerFromCharacter(hitChar)
            if not hitPlayer and hitChar.Parent then
                local parentModel = hitChar.Parent:FindFirstAncestorOfClass("Model")
                if parentModel then
                    hitPlayer = Players:GetPlayerFromCharacter(parentModel)
                end
            end
            if hitPlayer and isEnemy(hitPlayer) then
                lastTriggerShot = now
                fireTriggerClick()
            end
        end
    end
end)

---------------------------------------------------------------------
-- MELEE REACH (Extensao de Alcance de Soco)
-- Da Hood e copias: amplia a hitbox da mao/ferramenta durante ataque
---------------------------------------------------------------------
local reachConnection = nil
local reachActive = false

local function startReach()
    if reachConnection then return end
    reachActive = true

    reachConnection = RunService.Stepped:Connect(function()
        if not localAlive() then return end
        local reach = Config.Melee_Reach

        -- Se reach padrao (5), nao fazer nada
        if reach <= 5 then return end

        local localChar = LocalPlayer.Character
        local localHRP  = localChar and localChar:FindFirstChild("HumanoidRootPart")
        if not localHRP then return end

        -- Encontrar o jogador mais proximo para o reach
        local closestChar = nil
        local closestDist = math.huge

        for _, player in ipairs(Players:GetPlayers()) do
            if isEnemy(player) then
                local hrp = player.Character:FindFirstChild("HumanoidRootPart")
                if hrp then
                    local dist = (localHRP.Position - hrp.Position).Magnitude
                    if dist < reach and dist < closestDist then
                        closestDist = dist
                        closestChar = player.Character
                    end
                end
            end
        end

        -- Mover hitbox: redimensionar as partes de colisao do braco
        -- para cobrir a distancia extra
        if closestChar then
            local lArm = localChar:FindFirstChild("Left Arm") or localChar:FindFirstChild("LeftHand")
            local rArm = localChar:FindFirstChild("Right Arm") or localChar:FindFirstChild("RightHand")

            if lArm then
                lArm.Size = Vector3.new(reach, lArm.Size.Y, lArm.Size.Z)
                lArm.Massless = true
                lArm.CanCollide = false
            end
            if rArm then
                rArm.Size = Vector3.new(reach, rArm.Size.Y, rArm.Size.Z)
                rArm.Massless = true
                rArm.CanCollide = false
            end
        else
            -- Restaurar tamanho normal dos bracos quando ninguem perto
            local lArm = localChar:FindFirstChild("Left Arm") or localChar:FindFirstChild("LeftHand")
            local rArm = localChar:FindFirstChild("Right Arm") or localChar:FindFirstChild("RightHand")
            if lArm then lArm.Size = Vector3.new(1, 2, 1) end
            if rArm then rArm.Size = Vector3.new(1, 2, 1) end
        end
    end)
end

-- Iniciar reach automaticamente
startReach()

---------------------------------------------------------------------
-- AUTO BUY FULL ARMOR (Silent Click ao passar na armor)
-- Da Hood e copias: "[Full Armor] - $3639"
---------------------------------------------------------------------
local armorPads = {}
local lastArmorBuy = 0

local function isFullArmorModel(model)
    if not model or not model:IsA("Model") then return false end
    local n = model.Name:lower()
    if n == "[full armor] - $3639" or n:find("%[full armor%]") then
        return true
    end
    return n:find("full armor") ~= nil and not n:find("medium") and not n:find("high")
end

local function tryRegisterArmor(model)
    if not isFullArmorModel(model) then return end
    local cd = model:FindFirstChildWhichIsA("ClickDetector", true)
    local part = model.PrimaryPart or model:FindFirstChild("Head") or model:FindFirstChildWhichIsA("BasePart", true)
    if cd and part then
        armorPads[model] = { part = part, cd = cd }
    end
end

-- Escanear lojas existentes uma vez
do
    local shopFolder = workspace:FindFirstChild("Ignored") and workspace.Ignored:FindFirstChild("Shop")
    local searchRoot = shopFolder or workspace:FindFirstChild("Shop") or workspace
    for _, inst in ipairs(searchRoot:GetDescendants()) do
        if inst:IsA("Model") then
            tryRegisterArmor(inst)
        end
    end
    -- Fallback se nao estiver na pasta Shop padrao
    if next(armorPads) == nil and searchRoot ~= workspace then
        for _, inst in ipairs(workspace:GetDescendants()) do
            if inst:IsA("Model") then
                tryRegisterArmor(inst)
            end
        end
    end
end

local armorAddedConn = workspace.DescendantAdded:Connect(function(desc)
    if desc:IsA("Model") then
        tryRegisterArmor(desc)
    elseif desc:IsA("ClickDetector") or desc:IsA("BasePart") then
        local model = desc:FindFirstAncestorOfClass("Model")
        if model then
            tryRegisterArmor(model)
        end
    end
end)

local armorRemovingConn = workspace.DescendantRemoving:Connect(function(desc)
    if armorPads[desc] then
        armorPads[desc] = nil
    end
end)

local armorConnection = RunService.Heartbeat:Connect(function()
    if not Config.Misc_AutoBuyArmor then return end
    if not fireclickdetector then return end
    if not localAlive() then return end

    local now = os.clock()
    if (now - lastArmorBuy) < 0.45 then return end

    local localChar = LocalPlayer.Character
    local hrp = localChar and localChar:FindFirstChild("HumanoidRootPart")
    if not hrp then return end

    for model, data in pairs(armorPads) do
        if model.Parent and data.part.Parent and data.cd.Parent then
            local cdMax = (data.cd.MaxActivationDistance and data.cd.MaxActivationDistance > 0) and data.cd.MaxActivationDistance or 10
            local maxDist = math.min(10, cdMax)
            if (hrp.Position - data.part.Position).Magnitude <= maxDist then
                lastArmorBuy = now
                pcall(fireclickdetector, data.cd)
                break
            end
        else
            armorPads[model] = nil
        end
    end
end)

---------------------------------------------------------------------
-- NOTIFICACAO DE INICIO
---------------------------------------------------------------------
pcall(function()
    StarterGui:SetCore("SendNotification", {
        Title = "Pandora",
        Text = "Script carregado com sucesso!",
        Duration = 3
    })
end)

---------------------------------------------------------------------
-- INTERFACE GRAFICA (PANDORA UI)
---------------------------------------------------------------------
local Window = Pandora:CreateWindow({
    Name = "pandora"
})

local TabCombat  = Window:AddTab("Combat")
local TabVisuals = Window:AddTab("Visuals")
local TabPlayer  = Window:AddTab("Player")
local TabMisc    = Window:AddTab("Misc")

---------------------------------------------------------------------
-- ABA COMBAT > AIMBOT (Esquerda)
---------------------------------------------------------------------
local AimbotSection = TabCombat:AddSection({
    Name = "Aimbot",
    Side = "left"
})

AimbotSection:AddToggle({
    Name = "Enabled",
    Flag = "Aimbot_Enabled",
    Keybind = true,
    Callback = function(val)
        Config.Aimbot_Enabled = val
    end
})

AimbotSection:AddToggle({
    Name = "Sticky Aim",
    Flag = "Aimbot_StickyAim",
    Callback = function(val)
        Config.Aimbot_StickyAim = val
    end
})

AimbotSection:AddLabel("Tuning")

AimbotSection:AddSlider({
    Name = "Smoothness",
    Min = 0,
    Max = 1,
    Value = 0.20,
    Decimals = 2,
    Flag = "Aimbot_Smoothness",
    Callback = function(val)
        Config.Aimbot_Smoothness = val
    end
})

AimbotSection:AddSlider({
    Name = "FOV",
    Min = 10,
    Max = 500,
    Value = 120,
    Flag = "Aimbot_FOV",
    Callback = function(val)
        Config.Aimbot_FOV = val
    end
})

AimbotSection:AddLabel("Targeting")

AimbotSection:AddDropdown({
    Name = "Target Part",
    List = {"Head", "UpperTorso", "HumanoidRootPart"},
    Value = "Head",
    Flag = "Aimbot_TargetPart",
    Callback = function(val)
        Config.Aimbot_TargetPart = val
    end
})

AimbotSection:AddDropdown({
    Name = "Hit Bones",
    List = {"Head", "UpperTorso", "LowerTorso", "HumanoidRootPart"},
    MultiSelect = true,
    Flag = "Aimbot_HitBones",
    Callback = function(val)
        Config.Aimbot_HitBones = val
    end
})

---------------------------------------------------------------------
-- ABA COMBAT > MELEE (Esquerda)
---------------------------------------------------------------------
local MeleeSection = TabCombat:AddSection({
    Name = "Melee",
    Side = "left"
})

MeleeSection:AddSlider({
    Name = "Reach",
    Min = 1,
    Max = 20,
    Value = 5,
    Flag = "Melee_Reach",
    Callback = function(val)
        Config.Melee_Reach = val
    end
})

---------------------------------------------------------------------
-- ABA COMBAT > TRIGGERBOT (Direita)
---------------------------------------------------------------------
local TriggerSection = TabCombat:AddSection({
    Name = "Triggerbot",
    Side = "right"
})

TriggerSection:AddToggle({
    Name = "Enabled",
    Flag = "Trigger_Enabled",
    Callback = function(val)
        Config.Trigger_Enabled = val
    end
})

TriggerSection:AddKeybind({
    Name = "Hold Key",
    Flag = "Trigger_HoldKey"
})

TriggerSection:AddSlider({
    Name = "Delay (ms)",
    Min = 0,
    Max = 500,
    Value = 0,
    Flag = "Trigger_Delay",
    Callback = function(val)
        Config.Trigger_Delay = val
    end
})

TriggerSection:AddButton({
    Name = "Reset Config",
    Callback = function()
        -- Resetar todas as flags para os valores padrao
        Config.Aimbot_Enabled    = false
        Config.Aimbot_StickyAim  = false
        Config.Aimbot_Smoothness = 0.20
        Config.Aimbot_FOV        = 120
        Config.Aimbot_TargetPart = "Head"
        Config.Trigger_Enabled   = false
        Config.Trigger_Delay     = 0
        Config.Melee_Reach       = 5

        -- Atualizar os elementos da UI para refletir o reset
        pcall(function()
            local elems = Pandora.elements
            if elems["Aimbot_Enabled"]   then elems["Aimbot_Enabled"]:Set(false) end
            if elems["Aimbot_StickyAim"] then elems["Aimbot_StickyAim"]:Set(false) end
            if elems["Aimbot_Smoothness"]then elems["Aimbot_Smoothness"]:Set(0.20) end
            if elems["Aimbot_FOV"]       then elems["Aimbot_FOV"]:Set(120) end
            if elems["Trigger_Enabled"]  then elems["Trigger_Enabled"]:Set(false) end
            if elems["Trigger_Delay"]    then elems["Trigger_Delay"]:Set(0) end
            if elems["Melee_Reach"]      then elems["Melee_Reach"]:Set(5) end
        end)

        pcall(function()
            StarterGui:SetCore("SendNotification", {
                Title = "Pandora",
                Text = "Configuracoes resetadas!",
                Duration = 2
            })
        end)
    end
})

---------------------------------------------------------------------
-- ABA VISUALS (placeholder para expandir depois)
---------------------------------------------------------------------
local ESPSection = TabVisuals:AddSection({
    Name = "ESP",
    Side = "left"
})

ESPSection:AddLabel("Em breve...")

---------------------------------------------------------------------
-- ABA PLAYER (placeholder para expandir depois)
---------------------------------------------------------------------
local MovementSection = TabPlayer:AddSection({
    Name = "Movement",
    Side = "left"
})

MovementSection:AddLabel("Em breve...")

---------------------------------------------------------------------
-- ABA MISC
---------------------------------------------------------------------
local MiscSection = TabMisc:AddSection({
    Name = "Script",
    Side = "left"
})

MiscSection:AddKeybind({
    Name = "Menu Key",
    Flag = "Menu_HideKey",
    Location = Pandora.configuration,
    LocationFlag = "hideKeybind",
    Value = Pandora.configuration.hideKeybind or Enum.KeyCode.Insert,
    CoreBinding = true
})

MiscSection:AddButton({
    Name = "Destruir Menu",
    Callback = function()
        -- Parar todos os loops
        Config.Aimbot_Enabled    = false
        Config.Trigger_Enabled   = false
        Config.Melee_Reach       = 5
        Config.Misc_AutoBuyArmor = false

        if aimbotConnection then
            aimbotConnection:Disconnect()
            aimbotConnection = nil
        end

        if triggerConnection then
            triggerConnection:Disconnect()
            triggerConnection = nil
        end

        if reachConnection then
            reachConnection:Disconnect()
            reachConnection = nil
        end

        if armorConnection then
            armorConnection:Disconnect()
            armorConnection = nil
        end

        if armorAddedConn then
            armorAddedConn:Disconnect()
            armorAddedConn = nil
        end

        if armorRemovingConn then
            armorRemovingConn:Disconnect()
            armorRemovingConn = nil
        end

        if fovCircle then
            fovCircle:Remove()
            fovCircle = nil
        end

        Pandora:Unload()
    end
})

local AutoBuySection = TabMisc:AddSection({
    Name = "Auto Buy",
    Side = "right"
})

AutoBuySection:AddToggle({
    Name = "Auto Buy Full Armor",
    Flag = "Misc_AutoBuyArmor",
    Callback = function(val)
        Config.Misc_AutoBuyArmor = val
    end
})
