local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

local GUI_NAME = "SYGraphics"
if PlayerGui:FindFirstChild(GUI_NAME) then
    PlayerGui[GUI_NAME]:Destroy()
end

local originalLighting = {
    Technology = Lighting.Technology, Brightness = Lighting.Brightness, ExposureCompensation = Lighting.ExposureCompensation,
    GlobalShadows = Lighting.GlobalShadows, ShadowSoftness = Lighting.ShadowSoftness, EnvironmentDiffuseScale = Lighting.EnvironmentDiffuseScale,
    EnvironmentSpecularScale = Lighting.EnvironmentSpecularScale, GeographicLatitude = Lighting.GeographicLatitude, Ambient = Lighting.Ambient,
    OutdoorAmbient = Lighting.OutdoorAmbient, ColorShift_Top = Lighting.ColorShift_Top, ColorShift_Bottom = Lighting.ColorShift_Bottom, ClockTime = Lighting.ClockTime
}

local State = {
    SunRaysEnabled = true, DofEnabled = false, ClockTime = 16.2, CustomClockTime = nil, TerrainHD = false, TerrainGrass = true, TerrainColor = false,
    UIScale = 1, UIWidth = 600, UIHeight = 380, UITransparency = 0
}

local isSSRActive = false
local currentPresetIndex = 1
local wrappedParts = {}
local basePart = nil
local mirrorY = 0
local workspaceConnection = nil
local textureConnection = nil
local terrain = Workspace:FindFirstChildOfClass("Terrain")

local function setFPS(cap)
    local fn = rawget(_G, "setfpscap") or (type(setfpscap) == "function" and setfpscap)
    if type(fn) == "function" then pcall(fn, cap) end
end

local function parseClockInput(text)
    if type(text) ~= "string" then return nil end
    local trimmed = text:match("^%s*(.-)%s*$")
    if trimmed == "" then return nil end
    local hhStr, mmStr = trimmed:match("^(%d%d?):(%d%d?)$")
    if hhStr and mmStr then
        local hh, mm = tonumber(hhStr), tonumber(mmStr)
        if hh and mm and hh >= 0 and hh <= 24 and mm >= 0 and mm < 60 then
            if hh == 24 and mm > 0 then return nil end
            return hh + (mm / 60)
        end
        return nil
    end
    local num = tonumber(trimmed)
    if num and num >= 0 and num <= 24 then return num end
    return nil
end

local function formatClock(t)
    local hh = math.floor(t) % 24
    local mm = math.floor((t - math.floor(t)) * 60)
    return string.format("%02d:%02d", hh, mm)
end

local function getOrCreate(className, name)
    local obj = Lighting:FindFirstChild(name)
    if not obj or not obj:IsA(className) then
        if obj then obj:Destroy() end
        obj = Instance.new(className)
        obj.Name = name
        obj.Parent = Lighting
    end
    return obj
end

local function cleanSSR()
    isSSRActive = false
    for part, clone in pairs(wrappedParts) do
        pcall(function() if clone then clone:Destroy() end end)
    end
    table.clear(wrappedParts)
    for _, item in ipairs(Workspace:GetChildren()) do
        if item.Name == "RoShade_Base" or item.Name == "RoShade_Glass" or item.Name == "Physical_Mirror_Folder" or item.Name == "Global_SSR_Mirror_Plane" then
            pcall(function() item:Destroy() end)
        end
    end
    for _, part in ipairs(Workspace:GetDescendants()) do
        if part.Name == "SSR_Reflective_Layer" then pcall(function() part:Destroy() end) end
    end
    if basePart then basePart:Destroy() basePart = nil end
    if workspaceConnection then workspaceConnection:Disconnect() workspaceConnection = nil end
end

local function resetAll()
    cleanSSR()
    if textureConnection then textureConnection:Disconnect() textureConnection = nil end
    for _, effect in ipairs(Lighting:GetChildren()) do
        if effect:IsA("PostEffect") or effect:IsA("Atmosphere") or effect:IsA("Sky") then effect:Destroy() end
    end
    Lighting.ClockTime = 14
    Lighting.Brightness = 2
    Lighting.ExposureCompensation = 0
    Lighting.FogEnd = 100000
    Lighting.Ambient = Color3.fromRGB(127, 127, 127)
    Lighting.OutdoorAmbient = Color3.fromRGB(127, 127, 127)
    Lighting.EnvironmentDiffuseScale = 0
    Lighting.EnvironmentSpecularScale = 0
    Lighting.GlobalShadows = originalLighting.GlobalShadows
    Lighting.ShadowSoftness = originalLighting.ShadowSoftness
    Lighting.GeographicLatitude = originalLighting.GeographicLatitude
    Lighting.ColorShift_Top = originalLighting.ColorShift_Top
    Lighting.ColorShift_Bottom = originalLighting.ColorShift_Bottom
    Lighting.Technology = Enum.Technology.ShadowMap
    for _, part in ipairs(Workspace:GetDescendants()) do
        if part:IsA("BasePart") and part.Name ~= "Terrain" then
            part.Reflectance = 0
        end
    end
end

local Presets = {
    RealisticDetail = {
        Brightness = 2.45, Exposure = 0.06, Shadows = true, ShadowSoftness = 0.35, EnvDiffuse = 1.0, EnvSpecular = 1.0,
        GeographicLatitude = 28, ClockTime = 16.2, Ambient = Color3.fromRGB(58, 64, 76), OutdoorAmbient = Color3.fromRGB(92, 104, 122),
        ColorShift_Top = Color3.fromRGB(255, 244, 224), ColorShift_Bottom = Color3.fromRGB(62, 68, 78), AtmoDensity = 0.31, AtmoOffset = 0.22,
        AtmoGlare = 0.32, AtmoHaze = 1.15, AtmoColor = Color3.fromRGB(204, 218, 236), AtmoDecay = Color3.fromRGB(118, 138, 166),
        BloomIntensity = 0.32, BloomSize = 22, BloomThreshold = 1.15, Contrast = 0.15, Saturation = 0.1, TintColor = Color3.fromRGB(255, 250, 242),
        SunRaysIntensity = 0.06, SunRaysSpread = 0.72, DofEnabled = false
    },
    UltraHD = {
        Brightness = 3.1, Exposure = 0.14, Shadows = true, ShadowSoftness = 0.25, EnvDiffuse = 1.0, EnvSpecular = 1.0,
        GeographicLatitude = 23, ClockTime = 16.5, Ambient = Color3.fromRGB(65, 70, 82), OutdoorAmbient = Color3.fromRGB(100, 112, 128),
        ColorShift_Top = Color3.fromRGB(255, 248, 238), ColorShift_Bottom = Color3.fromRGB(70, 74, 84), AtmoDensity = 0.35, AtmoOffset = 0.25,
        AtmoGlare = 0.4, AtmoHaze = 1.2, AtmoColor = Color3.fromRGB(199, 215, 235), AtmoDecay = Color3.fromRGB(106, 132, 168),
        BloomIntensity = 0.52, BloomSize = 24, BloomThreshold = 1.05, Contrast = 0.2, Saturation = 0.2, TintColor = Color3.fromRGB(255, 248, 238),
        SunRaysIntensity = 0.08, SunRaysSpread = 0.65, DofEnabled = false
    },
    Cinematic = {
        Brightness = 2.55, Exposure = 0.05, Shadows = true, ShadowSoftness = 0.42, EnvDiffuse = 0.92, EnvSpecular = 0.95,
        GeographicLatitude = 18, ClockTime = 17.8, Ambient = Color3.fromRGB(54, 48, 58), OutdoorAmbient = Color3.fromRGB(88, 78, 92),
        ColorShift_Top = Color3.fromRGB(255, 218, 184), ColorShift_Bottom = Color3.fromRGB(58, 52, 64), AtmoDensity = 0.44, AtmoOffset = 0.35,
        AtmoGlare = 0.58, AtmoHaze = 1.75, AtmoColor = Color3.fromRGB(235, 202, 178), AtmoDecay = Color3.fromRGB(122, 106, 138),
        BloomIntensity = 0.72, BloomSize = 32, BloomThreshold = 0.95, Contrast = 0.25, Saturation = 0.15, TintColor = Color3.fromRGB(255, 226, 198),
        SunRaysIntensity = 0.13, SunRaysSpread = 0.85, DofEnabled = true
    }
}

local skyPresets = {
    { Name = "Golden Sunset SSR", Time = 17.7, Exposure = 0.55, Ambient = Color3.fromRGB(30, 20, 15), OutdoorAmbient = Color3.fromRGB(40, 25, 20),
      Skybox = { Bk = "rbxassetid://171560994", Dn = "rbxassetid://171561019", Ft = "rbxassetid://171560968", Lf = "rbxassetid://171561065", Rt = "rbxassetid://171561026", Up = "rbxassetid://171561009" } },
    { Name = "Bright Daylight SSR", Time = 13.0, Exposure = 0.35, Ambient = Color3.fromRGB(140, 140, 140), OutdoorAmbient = Color3.fromRGB(220, 220, 220), Skybox = nil },
    { Name = "Purple Nebula SSR", Time = 0, Exposure = 0.7, Ambient = Color3.fromRGB(20, 10, 25), OutdoorAmbient = Color3.fromRGB(25, 15, 35),
      Skybox = { Bk = "rbxassetid://171410628", Dn = "rbxassetid://171410649", Ft = "rbxassetid://171410620", Lf = "rbxassetid://171410666", Rt = "rbxassetid://171410657", Up = "rbxassetid://171410636" } },
    { Name = "Cyberpunk Red SSR", Time = 18.0, Exposure = 0.6, Ambient = Color3.fromRGB(35, 10, 15), OutdoorAmbient = Color3.fromRGB(45, 15, 20),
      Skybox = { Bk = "rbxassetid://12064107", Dn = "rbxassetid://12064107", Ft = "rbxassetid://12064107", Lf = "rbxassetid://12064107", Rt = "rbxassetid://12064107", Up = "rbxassetid://12064107" } }
}

local function applySynhPreset(cfg)
    resetAll()
    local Atmosphere = getOrCreate("Atmosphere", "SY_Atmosphere")
    local Bloom = getOrCreate("BloomEffect", "SY_Bloom")
    local ColorCorrection = getOrCreate("ColorCorrectionEffect", "SY_ColorCorrection")
    local SunRays = getOrCreate("SunRaysEffect", "SY_SunRays")
    local DepthOfField = getOrCreate("DepthOfFieldEffect", "SY_DepthOfField")

    Lighting.GlobalShadows = cfg.Shadows
    Lighting.Brightness = cfg.Brightness
    Lighting.ExposureCompensation = cfg.Exposure
    Lighting.EnvironmentDiffuseScale = cfg.EnvDiffuse
    Lighting.EnvironmentSpecularScale = cfg.EnvSpecular
    Lighting.ClockTime = State.CustomClockTime or cfg.ClockTime
    Lighting.GeographicLatitude = cfg.GeographicLatitude
    Lighting.Ambient = cfg.Ambient
    Lighting.OutdoorAmbient = cfg.OutdoorAmbient
    Lighting.ColorShift_Top = cfg.ColorShift_Top
    Lighting.ColorShift_Bottom = cfg.ColorShift_Bottom
    Lighting.ShadowSoftness = cfg.ShadowSoftness

    Atmosphere.Density = cfg.AtmoDensity
    Atmosphere.Offset = cfg.AtmoOffset
    Atmosphere.Glare = cfg.AtmoGlare
    Atmosphere.Haze = cfg.AtmoHaze
    Atmosphere.Color = cfg.AtmoColor
    Atmosphere.Decay = cfg.AtmoDecay
    Bloom.Intensity = cfg.BloomIntensity
    Bloom.Size = cfg.BloomSize
    Bloom.Threshold = cfg.BloomThreshold
    ColorCorrection.Contrast = cfg.Contrast
    ColorCorrection.Saturation = cfg.Saturation
    ColorCorrection.TintColor = cfg.TintColor
    SunRays.Intensity = cfg.SunRaysIntensity
    SunRays.Spread = cfg.SunRaysSpread
    SunRays.Enabled = State.SunRaysEnabled
    DepthOfField.Enabled = State.DofEnabled
    DepthOfField.FocusDistance = 40
    DepthOfField.InFocusRadius = 28
    DepthOfField.NearIntensity = 0.18
    DepthOfField.FarIntensity = 0.35
end

local function applyRtxPreset(type)
    resetAll()
    if type == "CyberRain" then
        Lighting.ClockTime = 14
        Lighting.Brightness = 1.5
        local atmo = getOrCreate("Atmosphere", "SY_Atmo")
        atmo.Density = 0.4
        atmo.Haze = 2
        getOrCreate("ColorCorrectionEffect", "SY_CC").Saturation = -0.2
        getOrCreate("ColorCorrectionEffect", "SY_CC").Contrast = 0.2
        for _, v in pairs(Workspace:GetDescendants()) do
            if v:IsA("BasePart") and v.Name ~= "Terrain" then v.Reflectance = 0.4 end
        end
    elseif type == "SoftSunset" then
        Lighting.ClockTime = 17.6
        Lighting.Brightness = 2.5
        Lighting.ExposureCompensation = -0.1
        for _, v in pairs(Workspace:GetDescendants()) do
            if v:IsA("BasePart") and v.Name ~= "Terrain" then v.Reflectance = 0.15 end
        end
        Lighting.EnvironmentDiffuseScale = 0.5
        Lighting.EnvironmentSpecularScale = 1
        local atmo = getOrCreate("Atmosphere", "SY_Atmo")
        atmo.Density = 0.35
        atmo.Color = Color3.fromRGB(255, 110, 40)
        local cc = getOrCreate("ColorCorrectionEffect", "SY_CC")
        cc.Saturation = 0.6
        cc.Contrast = 0.2
        cc.TintColor = Color3.fromRGB(255, 210, 170)
        getOrCreate("SunRaysEffect", "SY_SR").Intensity = 0.3
    elseif type == "Basic" then
        Lighting.ClockTime = 17.3
        Lighting.Brightness = 2.4
        for _, v in pairs(Workspace:GetDescendants()) do
            if v:IsA("BasePart") and v.Name ~= "Terrain" then v.Reflectance = 0.12 end
        end
        Lighting.EnvironmentDiffuseScale = 0.5
        Lighting.EnvironmentSpecularScale = 1
        Lighting.OutdoorAmbient = Color3.fromRGB(125, 135, 145)
        local atmo = getOrCreate("Atmosphere", "SY_Atmo")
        atmo.Density = 0.25
        atmo.Color = Color3.fromRGB(255, 170, 90)
        atmo.Decay = Color3.fromRGB(160, 190, 220)
        local cc = getOrCreate("ColorCorrectionEffect", "SY_CC")
        cc.TintColor = Color3.fromRGB(235, 242, 255)
        cc.Saturation = 0.1
        cc.Contrast = 0.2
        local sr = getOrCreate("SunRaysEffect", "SY_SR")
        sr.Intensity = 0.45
        sr.Spread = 0.6
        local bl = getOrCreate("BloomEffect", "SY_Bloom")
        bl.Intensity = 0.4
        bl.Size = 15
    elseif type == "HDTextures" then
        for _, v in pairs(Workspace:GetDescendants()) do
            if v:IsA("BasePart") then
                if v.Material == Enum.Material.Plastic or v.Material == Enum.Material.SmoothPlastic then v.Material = Enum.Material.Concrete
                elseif v.Material == Enum.Material.Grass then v.Material = Enum.Material.LeafyGrass end
                v.Reflectance = 0.05
            end
        end
        if textureConnection then textureConnection:Disconnect() end
        textureConnection = Workspace.DescendantAdded:Connect(function(part)
            if part:IsA("BasePart") then
                part.Material = Enum.Material.Concrete
                part.Reflectance = 0.05
            end
        end)
    elseif type == "ResetTextures" then
        for _, v in pairs(Workspace:GetDescendants()) do
            if v:IsA("BasePart") then
                v.Material = Enum.Material.SmoothPlastic
                v.Reflectance = 0
            end
        end
    end
end

local function updateFloorHeight()
    local character = LocalPlayer.Character
    if not character then return end
    local root = character:FindFirstChild("HumanoidRootPart")
    if not root then return end
    local raycastParams = RaycastParams.new()
    raycastParams.FilterType = Enum.RaycastFilterType.Exclude
    raycastParams.FilterDescendantsInstances = {character, Workspace:FindFirstChild("RoShade_Glass")}
    local result = Workspace:Raycast(root.Position, Vector3.new(0, -150, 0), raycastParams)
    if result then
        mirrorY = result.Position.Y
        if basePart then
            if math.abs(root.Position.Y - mirrorY) > 35 then basePart.Transparency = 1 else basePart.Transparency = 0.95 end
        end
    else
        if basePart then basePart.Transparency = 1 end
    end
end

local function isCharacterPart(part)
    local parent = part.Parent
    while parent and parent ~= Workspace do
        if parent:IsA("Model") then
            if parent:FindFirstChildOfClass("Humanoid") or Players:GetPlayerFromCharacter(parent) or Players:FindFirstChild(parent.Name) then return true end
        end
        parent = parent.Parent
    end
    return false
end

local function wrapPart(part)
    if not part:IsA("BasePart") or part.Transparency >= 1 or part.Name == "RoShade_Glass" or part.Name == "SSR_Reflective_Layer" or part:FindFirstChild("SSR_Reflective_Layer") or part.Name == "Terrain" or isCharacterPart(part) then return end
    pcall(function()
        local oldArchivable = part.Archivable
        part.Archivable = true
        local clone = part:Clone()
        part.Archivable = oldArchivable
        for _, child in ipairs(clone:GetChildren()) do child:Destroy() end
        clone.Name = "SSR_Reflective_Layer"
        clone.Material = Enum.Material.SmoothPlastic
        clone.Reflectance = 1
        clone.Transparency = 0.9
        clone.CanCollide = false
        clone.CanTouch = false
        clone.CanQuery = false
        clone.CastShadow = false
        if clone:IsA("MeshPart") then clone.TextureID = "" end
        clone.Size = part.Size + Vector3.new(0.015, 0.015, 0.015)
        clone.CFrame = part.CFrame
        clone.Parent = part
        wrappedParts[part] = clone
    end)
end

local function applySSRPreset(index)
    resetAll()
    isSSRActive = true
    currentPresetIndex = index
    local preset = skyPresets[index]
    local sky = Lighting:FindFirstChildOfClass("Sky")
    if preset.Skybox then
        if not sky then sky = Instance.new("Sky") sky.Parent = Lighting end
        sky.SkyboxBk = preset.Skybox.Bk sky.SkyboxDn = preset.Skybox.Dn sky.SkyboxFt = preset.Skybox.Ft
        sky.SkyboxLf = preset.Skybox.Lf sky.SkyboxRt = preset.Skybox.Rt sky.SkyboxUp = preset.Skybox.Up
    else
        if sky then sky:Destroy() end
    end
    Lighting.ClockTime = preset.Time
    Lighting.ExposureCompensation = preset.Exposure
    Lighting.Ambient = preset.Ambient
    Lighting.OutdoorAmbient = preset.OutdoorAmbient
    Lighting.GlobalShadows = true
    local isDay = preset.Name:find("Daylight")
    local bloom = getOrCreate("BloomEffect", "SY_Bloom")
    bloom.Intensity = isDay and 0.5 or 1.3
    bloom.Size = isDay and 15 or 26
    bloom.Threshold = 0.8
    local cc = getOrCreate("ColorCorrectionEffect", "SY_CC")
    cc.Contrast = isDay and 0.15 or 0.25
    cc.Saturation = isDay and 0.15 or 0.25
    cc.TintColor = Color3.fromRGB(255, 255, 255)
    local sunRays = getOrCreate("SunRaysEffect", "SY_SR")
    sunRays.Intensity = isDay and 0.1 or 0.25
    sunRays.Spread = 0.75
    if not basePart or not basePart.Parent then
        basePart = Instance.new("Part")
        basePart.Name = "RoShade_Glass"
        basePart.Size = Vector3.new(1000, 0.1, 1000)
        basePart.Material = Enum.Material.SmoothPlastic
        basePart.Reflectance = 1
        basePart.Transparency = 0.95
        basePart.Anchored = true
        basePart.CanCollide = false
        basePart.CanTouch = false
        basePart.CanQuery = false
        basePart.CastShadow = false
        basePart.Parent = Workspace
    end
    task.spawn(function()
        while isSSRActive do
            task.wait(1.5)
            local root = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
            if root then
                for part, clone in pairs(wrappedParts) do
                    if part and part.Parent then
                        if (part.Position - root.Position).Magnitude > 60 then pcall(function() clone:Destroy() end) wrappedParts[part] = nil end
                    else wrappedParts[part] = nil end
                end
                local count = 0
                for _, descendant in ipairs(Workspace:GetDescendants()) do
                    if not isSSRActive then break end
                    if descendant:IsA("BasePart") then
                        if (descendant.Position - root.Position).Magnitude <= 55 then wrapPart(descendant) end
                    end
                    count = count + 1
                    if count % 150 == 0 then task.wait() end
                end
            end
        end
    end)
    workspaceConnection = Workspace.DescendantAdded:Connect(function(part)
        if not isSSRActive then return end
        task.wait(0.5) pcall(function() wrapPart(part) end)
    end)
end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = GUI_NAME
ScreenGui.ResetOnSpawn = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = PlayerGui

local MainFrame = Instance.new("Frame")
MainFrame.Name = "MainFrame"
MainFrame.Size = UDim2.new(0, 600, 0, 380)
MainFrame.Position = UDim2.new(0.5, -300, 0.5, -190)
MainFrame.BackgroundColor3 = Color3.fromRGB(18, 18, 22)
MainFrame.BorderSizePixel = 0
MainFrame.Active = true
MainFrame.ClipsDescendants = true
MainFrame.Parent = ScreenGui
Instance.new("UICorner", MainFrame).CornerRadius = UDim.new(0, 8)

local MainStroke = Instance.new("UIStroke", MainFrame)
MainStroke.Thickness = 1.5
MainStroke.Color = Color3.fromRGB(60, 60, 70)
MainStroke.Transparency = 0.2

local UIScale = Instance.new("UIScale")
UIScale.Parent = MainFrame

local TopBar = Instance.new("Frame")
TopBar.Size = UDim2.new(1, 0, 0, 35)
TopBar.BackgroundColor3 = Color3.fromRGB(25, 25, 30)
TopBar.BorderSizePixel = 0
TopBar.Parent = MainFrame

local TitleLabel = Instance.new("TextLabel")
TitleLabel.Size = UDim2.new(1, -80, 1, 0)
TitleLabel.Position = UDim2.new(0, 12, 0, 0)
TitleLabel.BackgroundTransparency = 1
TitleLabel.Text = "SYGraphics <font color='rgb(255,60,60)'>BY SynhDev</font>"
TitleLabel.RichText = true
TitleLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
TitleLabel.TextXAlignment = Enum.TextXAlignment.Left
TitleLabel.Font = Enum.Font.GothamBold
TitleLabel.TextSize = 13
TitleLabel.Parent = TopBar

local CloseBtn = Instance.new("TextButton")
CloseBtn.Size = UDim2.new(0, 24, 0, 24)
CloseBtn.Position = UDim2.new(1, -32, 0, 5.5)
CloseBtn.BackgroundColor3 = Color3.fromRGB(255, 60, 60)
CloseBtn.Text = "X"
CloseBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
CloseBtn.Font = Enum.Font.GothamBold
CloseBtn.TextSize = 12
CloseBtn.Parent = TopBar
Instance.new("UICorner", CloseBtn).CornerRadius = UDim.new(0, 4)

local TabBar = Instance.new("Frame")
TabBar.Size = UDim2.new(1, -20, 0, 35)
TabBar.Position = UDim2.new(0, 10, 0, 40)
TabBar.BackgroundTransparency = 1
TabBar.Parent = MainFrame

local TabLayout = Instance.new("UIListLayout", TabBar)
TabLayout.FillDirection = Enum.FillDirection.Horizontal
TabLayout.Padding = UDim.new(0, 5)
TabLayout.SortOrder = Enum.SortOrder.LayoutOrder

local ContentArea = Instance.new("Frame")
ContentArea.Size = UDim2.new(1, -20, 1, -85)
ContentArea.Position = UDim2.new(0, 10, 0, 80)
ContentArea.BackgroundTransparency = 1
ContentArea.Parent = MainFrame

local function createTabButton(text, order)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(0, 135, 1, 0)
    btn.LayoutOrder = order
    btn.BackgroundColor3 = Color3.fromRGB(30, 30, 38)
    btn.Text = text
    btn.TextColor3 = Color3.fromRGB(200, 200, 200)
    btn.Font = Enum.Font.GothamBold
    btn.TextSize = 11
    btn.Parent = TabBar
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)
    return btn
end

local tabPresetsBtn = createTabButton("Presets", 1)
local tabGraphicsBtn = createTabButton("Graphics", 2)
local tabUIBtn = createTabButton("UI Settings", 3)
local tabUtilityBtn = createTabButton("Utility", 4)

local function createContentFrame()
    local frame = Instance.new("ScrollingFrame")
    frame.Size = UDim2.new(1, 0, 1, 0)
    frame.BackgroundTransparency = 1
    frame.CanvasSize = UDim2.new(0, 0, 0, 0)
    frame.AutomaticCanvasSize = Enum.AutomaticSize.Y
    frame.ScrollBarThickness = 2
    frame.ScrollBarImageColor3 = Color3.fromRGB(255, 60, 60)
    frame.Visible = false
    frame.Parent = ContentArea
    Instance.new("UIListLayout", frame).Padding = UDim.new(0, 6)
    return frame
end

local pagePresets = createContentFrame()
local pageGraphics = createContentFrame()
local pageUI = createContentFrame()
local pageUtility = createContentFrame()

local function createButton(parent, text, order, bgColor)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, 0, 0, 32)
    btn.LayoutOrder = order
    btn.BackgroundColor3 = bgColor or Color3.fromRGB(25, 25, 30)
    btn.Text = text
    btn.TextColor3 = Color3.fromRGB(240, 240, 240)
    btn.Font = Enum.Font.GothamSemibold
    btn.TextSize = 11
    btn.Parent = parent
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)
    local stroke = Instance.new("UIStroke", btn)
    stroke.Color = Color3.fromRGB(45, 45, 55)
    stroke.Thickness = 1
    btn.MouseEnter:Connect(function()
        TweenService:Create(btn, TweenInfo.new(0.2), {BackgroundColor3 = Color3.fromRGB(45, 45, 55)}):Play()
    end)
    btn.MouseLeave:Connect(function()
        TweenService:Create(btn, TweenInfo.new(0.2), {BackgroundColor3 = bgColor or Color3.fromRGB(25, 25, 30)}):Play()
    end)
    return btn
end

local btnRealistic = createButton(pagePresets, "1. Realistic Detail", 1)
local btnUltraHD = createButton(pagePresets, "2. Ultra HD", 2)
local btnCinematic = createButton(pagePresets, "3. Cinematic", 3)
local btnCyberRain = createButton(pagePresets, "4. Cyber Rain", 4)
local btnSoftSunset = createButton(pagePresets, "5. Soft Sunset RTX", 5)
local btnBasicRTX = createButton(pagePresets, "6. Basic RTX", 6)
local btnSSR1 = createButton(pagePresets, "7. Golden Sunset SSR", 7)
local btnSSR2 = createButton(pagePresets, "8. Bright Daylight SSR", 8)
local btnSSR3 = createButton(pagePresets, "9. Purple Nebula SSR", 9)
local btnSSR4 = createButton(pagePresets, "10. Cyberpunk Red SSR", 10)

local btnHDTex = createButton(pageGraphics, "Toggle HD Textures", 1)
local btnResetTex = createButton(pageGraphics, "Reset Textures", 2)
local btnGrass = createButton(pageGraphics, "Terrain 3D Grass: ON", 3)
local btnTerrainHD = createButton(pageGraphics, "Terrain HD (LeafyGrass): OFF", 4)
local btnTerrainColor = createButton(pageGraphics, "Terrain Color: Brown", 5)
local btnSunRays = createButton(pageGraphics, "SunRays: ON", 6)
local btnDof = createButton(pageGraphics, "Depth of Field: OFF", 7)

local function createUIRow(parent, labelText, order)
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, 0, 0, 50)
    row.LayoutOrder = order
    row.BackgroundColor3 = Color3.fromRGB(25, 25, 30)
    row.Parent = parent
    Instance.new("UICorner", row).CornerRadius = UDim.new(0, 6)
    
    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(1, -10, 0, 20)
    label.Position = UDim2.new(0, 5, 0, 5)
    label.BackgroundTransparency = 1
    label.Text = labelText
    label.TextColor3 = Color3.fromRGB(200, 200, 200)
    label.Font = Enum.Font.GothamSemibold
    label.TextSize = 11
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.Parent = row
    
    local minus = Instance.new("TextButton")
    minus.Size = UDim2.new(0.5, -5, 0, 20)
    minus.Position = UDim2.new(0, 5, 0, 25)
    minus.BackgroundColor3 = Color3.fromRGB(45, 45, 55)
    minus.Text = "-"
    minus.TextColor3 = Color3.fromRGB(255, 255, 255)
    minus.Font = Enum.Font.GothamBold
    minus.Parent = row
    Instance.new("UICorner", minus).CornerRadius = UDim.new(0, 4)
    
    local plus = Instance.new("TextButton")
    plus.Size = UDim2.new(0.5, -5, 0, 20)
    plus.Position = UDim2.new(0.5, 0, 0, 25)
    plus.BackgroundColor3 = Color3.fromRGB(45, 45, 55)
    plus.Text = "+"
    plus.TextColor3 = Color3.fromRGB(255, 255, 255)
    plus.Font = Enum.Font.GothamBold
    plus.Parent = row
    Instance.new("UICorner", plus).CornerRadius = UDim.new(0, 4)
    
    return label, minus, plus
end

local lblScale, btnScaleMinus, btnScalePlus = createUIRow(pageUI, "Scale: 1.0x", 1)
local lblWidth, btnWidthMinus, btnWidthPlus = createUIRow(pageUI, "Lebar: 600px", 2)
local lblHeight, btnHeightMinus, btnHeightPlus = createUIRow(pageUI, "Tinggi: 380px", 3)
local lblTrans, btnTransMinus, btnTransPlus = createUIRow(pageUI, "Transparansi: 0%", 4)

local TimeRow = Instance.new("Frame")
TimeRow.Size = UDim2.new(1, 0, 0, 35)
TimeRow.LayoutOrder = 1
TimeRow.BackgroundTransparency = 1
TimeRow.Parent = pageUtility

local TimeInputBox = Instance.new("TextBox")
TimeInputBox.Size = UDim2.new(0.6, -4, 1, 0)
TimeInputBox.BackgroundColor3 = Color3.fromRGB(25, 25, 30)
TimeInputBox.PlaceholderText = "Jam (cth: 22:00 / 16.5)"
TimeInputBox.TextColor3 = Color3.fromRGB(255, 255, 255)
TimeInputBox.Font = Enum.Font.Gotham
TimeInputBox.TextSize = 11
TimeInputBox.ClearTextOnFocus = false
TimeInputBox.Parent = TimeRow
Instance.new("UICorner", TimeInputBox).CornerRadius = UDim.new(0, 6)
Instance.new("UIStroke", TimeInputBox).Color = Color3.fromRGB(45, 45, 55)

local SetTimeBtn = Instance.new("TextButton")
SetTimeBtn.Size = UDim2.new(0.4, -4, 1, 0)
SetTimeBtn.Position = UDim2.new(0.6, 4, 0, 0)
SetTimeBtn.BackgroundColor3 = Color3.fromRGB(50, 100, 200)
SetTimeBtn.Text = "Set Jam"
SetTimeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
SetTimeBtn.Font = Enum.Font.GothamBold
SetTimeBtn.TextSize = 11
SetTimeBtn.Parent = TimeRow
Instance.new("UICorner", SetTimeBtn).CornerRadius = UDim.new(0, 6)

local btnFPS = createButton(pageUtility, "FPS Cap: Default", 2)
local lblFPS = Instance.new("TextLabel")
lblFPS.Size = UDim2.new(1, 0, 0, 25)
lblFPS.LayoutOrder = 3
lblFPS.BackgroundTransparency = 1
lblFPS.Text = "FPS: --"
lblFPS.TextColor3 = Color3.fromRGB(150, 255, 150)
lblFPS.Font = Enum.Font.GothamBold
lblFPS.TextSize = 12
lblFPS.TextXAlignment = Enum.TextXAlignment.Center
lblFPS.Parent = pageUtility

local btnResetAll = createButton(pageUtility, "RESET ALL SHADERS", 4, Color3.fromRGB(180, 40, 40))

local function switchTab(page)
    pagePresets.Visible = false
    pageGraphics.Visible = false
    pageUI.Visible = false
    pageUtility.Visible = false
    page.Visible = true
end

tabPresetsBtn.MouseButton1Click:Connect(function() switchTab(pagePresets) end)
tabGraphicsBtn.MouseButton1Click:Connect(function() switchTab(pageGraphics) end)
tabUIBtn.MouseButton1Click:Connect(function() switchTab(pageUI) end)
tabUtilityBtn.MouseButton1Click:Connect(function() switchTab(pageUtility) end)
switchTab(pagePresets)

btnRealistic.MouseButton1Click:Connect(function() applySynhPreset(Presets.RealisticDetail) end)
btnUltraHD.MouseButton1Click:Connect(function() applySynhPreset(Presets.UltraHD) end)
btnCinematic.MouseButton1Click:Connect(function() applySynhPreset(Presets.Cinematic) end)
btnCyberRain.MouseButton1Click:Connect(function() applyRtxPreset("CyberRain") end)
btnSoftSunset.MouseButton1Click:Connect(function() applyRtxPreset("SoftSunset") end)
btnBasicRTX.MouseButton1Click:Connect(function() applyRtxPreset("Basic") end)
btnSSR1.MouseButton1Click:Connect(function() applySSRPreset(1) end)
btnSSR2.MouseButton1Click:Connect(function() applySSRPreset(2) end)
btnSSR3.MouseButton1Click:Connect(function() applySSRPreset(3) end)
btnSSR4.MouseButton1Click:Connect(function() applySSRPreset(4) end)

btnHDTex.MouseButton1Click:Connect(function() applyRtxPreset("HDTextures") end)
btnResetTex.MouseButton1Click:Connect(function() applyRtxPreset("ResetTextures") end)

btnGrass.MouseButton1Click:Connect(function()
    State.TerrainGrass = not State.TerrainGrass
    btnGrass.Text = "Terrain 3D Grass: " .. (State.TerrainGrass and "ON" or "OFF")
    if terrain then terrain.Decoration = State.TerrainGrass end
end)

btnTerrainHD.MouseButton1Click:Connect(function()
    State.TerrainHD = not State.TerrainHD
    btnTerrainHD.Text = "Terrain HD (LeafyGrass): " .. (State.TerrainHD and "ON" or "OFF")
    if terrain then
        local region = Region3.new(Vector3.new(-2000, -500, -2000), Vector3.new(2000, 500, 2000))
        if State.TerrainHD then
            terrain:ReplaceMaterial(region, 4, Enum.Material.Grass, Enum.Material.LeafyGrass)
        else
            terrain:ReplaceMaterial(region, 4, Enum.Material.LeafyGrass, Enum.Material.Grass)
        end
    end
end)

btnTerrainColor.MouseButton1Click:Connect(function()
    State.TerrainColor = not State.TerrainColor
    btnTerrainColor.Text = "Terrain Color: " .. (State.TerrainColor and "Green" or "Brown")
    if terrain then
        if State.TerrainColor then
            terrain:SetMaterialColor(Enum.Material.Grass, Color3.fromRGB(90, 170, 60))
            terrain:SetMaterialColor(Enum.Material.LeafyGrass, Color3.fromRGB(90, 170, 60))
            terrain:SetMaterialColor(Enum.Material.Ground, Color3.fromRGB(90, 170, 60))
        else
            terrain:SetMaterialColor(Enum.Material.Grass, Color3.fromRGB(115, 132, 74))
            terrain:SetMaterialColor(Enum.Material.LeafyGrass, Color3.fromRGB(115, 132, 74))
            terrain:SetMaterialColor(Enum.Material.Ground, Color3.fromRGB(102, 92, 59))
        end
    end
end)

btnSunRays.MouseButton1Click:Connect(function()
    State.SunRaysEnabled = not State.SunRaysEnabled
    btnSunRays.Text = "SunRays: " .. (State.SunRaysEnabled and "ON" or "OFF")
    local sr = Lighting:FindFirstChild("SY_SunRays") or Lighting:FindFirstChild("SY_SR")
    if sr then sr.Enabled = State.SunRaysEnabled end
end)

btnDof.MouseButton1Click:Connect(function()
    State.DofEnabled = not State.DofEnabled
    btnDof.Text = "Depth of Field: " .. (State.DofEnabled and "ON" or "OFF")
    local dof = Lighting:FindFirstChild("SY_DepthOfField") or Lighting:FindFirstChild("SY_DOF")
    if dof then dof.Enabled = State.DofEnabled end
end)

SetTimeBtn.MouseButton1Click:Connect(function()
    local parsed = parseClockInput(TimeInputBox.Text)
    if parsed then
        State.ClockTime = parsed
        State.CustomClockTime = parsed
        pcall(function() Lighting.ClockTime = parsed end)
        TimeInputBox.Text = formatClock(parsed)
    else
        TimeInputBox.Text = ""
        TimeInputBox.PlaceholderText = "Format salah! Cth: 22:00"
    end
end)

local fpsCaps = { 60, 120, 240, 0 }
local fpsIdx = 2
btnFPS.MouseButton1Click:Connect(function()
    fpsIdx = (fpsIdx % #fpsCaps) + 1
    local cap = fpsCaps[fpsIdx]
    setFPS(cap)
    btnFPS.Text = "FPS Cap: " .. (cap == 0 and "Uncapped" or tostring(cap))
end)

btnResetAll.MouseButton1Click:Connect(function() resetAll() end)

btnScaleMinus.MouseButton1Click:Connect(function()
    State.UIScale = math.max(0.5, State.UIScale - 0.1)
    UIScale.Scale = State.UIScale
    lblScale.Text = "Scale: " .. string.format("%.1f", State.UIScale) .. "x"
end)
btnScalePlus.MouseButton1Click:Connect(function()
    State.UIScale = math.min(2.0, State.UIScale + 0.1)
    UIScale.Scale = State.UIScale
    lblScale.Text = "Scale: " .. string.format("%.1f", State.UIScale) .. "x"
end)

btnWidthMinus.MouseButton1Click:Connect(function()
    State.UIWidth = math.max(300, State.UIWidth - 20)
    MainFrame.Size = UDim2.new(0, State.UIWidth, 0, State.UIHeight)
    MainFrame.Position = UDim2.new(0.5, -State.UIWidth/2, 0.5, -State.UIHeight/2)
    lblWidth.Text = "Lebar: " .. State.UIWidth .. "px"
end)
btnWidthPlus.MouseButton1Click:Connect(function()
    State.UIWidth = math.min(900, State.UIWidth + 20)
    MainFrame.Size = UDim2.new(0, State.UIWidth, 0, State.UIHeight)
    MainFrame.Position = UDim2.new(0.5, -State.UIWidth/2, 0.5, -State.UIHeight/2)
    lblWidth.Text = "Lebar: " .. State.UIWidth .. "px"
end)

btnHeightMinus.MouseButton1Click:Connect(function()
    State.UIHeight = math.max(200, State.UIHeight - 20)
    MainFrame.Size = UDim2.new(0, State.UIWidth, 0, State.UIHeight)
    MainFrame.Position = UDim2.new(0.5, -State.UIWidth/2, 0.5, -State.UIHeight/2)
    lblHeight.Text = "Tinggi: " .. State.UIHeight .. "px"
end)
btnHeightPlus.MouseButton1Click:Connect(function()
    State.UIHeight = math.min(600, State.UIHeight + 20)
    MainFrame.Size = UDim2.new(0, State.UIWidth, 0, State.UIHeight)
    MainFrame.Position = UDim2.new(0.5, -State.UIWidth/2, 0.5, -State.UIHeight/2)
    lblHeight.Text = "Tinggi: " .. State.UIHeight .. "px"
end)

btnTransMinus.MouseButton1Click:Connect(function()
    State.UITransparency = math.max(0, State.UITransparency - 0.1)
    MainFrame.BackgroundTransparency = State.UITransparency
    lblTrans.Text = "Transparansi: " .. math.floor(State.UITransparency * 100) .. "%"
end)
btnTransPlus.MouseButton1Click:Connect(function()
    State.UITransparency = math.min(1, State.UITransparency + 0.1)
    MainFrame.BackgroundTransparency = State.UITransparency
    lblTrans.Text = "Transparansi: " .. math.floor(State.UITransparency * 100) .. "%"
end)

CloseBtn.MouseButton1Click:Connect(function()
    resetAll()
    ScreenGui:Destroy()
end)

local dragging, dragStart, startPos
MainFrame.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragStart = input.Position
        startPos = MainFrame.Position
    end
end)

UserInputService.InputChanged:Connect(function(input)
    if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local delta = input.Position - dragStart
        MainFrame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
    end
end)

UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging = false
    end
end)

local frames = 0
local elapsed = 0
RunService.RenderStepped:Connect(function(dt)
    if ScreenGui.Parent then
        frames += 1
        elapsed += dt
        if elapsed >= 0.5 then
            lblFPS.Text = "FPS: " .. tostring(math.floor(frames / elapsed))
            frames = 0
            elapsed = 0
        end
    end
    if isSSRActive then
        updateFloorHeight()
        local character = LocalPlayer.Character
        local root = character and character:FindFirstChild("HumanoidRootPart")
        if root and basePart then
            basePart.Position = Vector3.new(root.Position.X, mirrorY + 0.1, root.Position.Z)
        end
    end
end)
