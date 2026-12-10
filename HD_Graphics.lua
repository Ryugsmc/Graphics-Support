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
    HDEnabled = false, ActivePreset = "RealisticDetail", SunRaysEnabled = true, DofEnabled = false,
    FPSEnabled = false, FPSCap = 120, ClockTime = 16.2, CustomClockTime = nil, TerrainHD = false, TerrainGrass = true,
    UIScale = 1, UIWidth = 600, UIHeight = 350, UITransparency = 0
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
    State.HDEnabled = false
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
        BloomIntensity = 0.32, BloomSize = 22, BloomThreshold = 1.15, Contrast = 0.12, Saturation = 0.06, TintColor = Color3.fromRGB(255, 250, 242),
        SunRaysIntensity = 0.06, SunRaysSpread = 0.72, DofEnabled = false
    },
    UltraHD = {
        Brightness = 3.1, Exposure = 0.14, Shadows = true, ShadowSoftness = 0.25, EnvDiffuse = 1.0, EnvSpecular = 1.0,
        GeographicLatitude = 23, ClockTime = 16.5, Ambient = Color3.fromRGB(65, 70, 82), OutdoorAmbient = Color3.fromRGB(100, 112, 128),
        ColorShift_Top = Color3.fromRGB(255, 248, 238), ColorShift_Bottom = Color3.fromRGB(70, 74, 84), AtmoDensity = 0.35, AtmoOffset = 0.25,
        AtmoGlare = 0.4, AtmoHaze = 1.2, AtmoColor = Color3.fromRGB(199, 215, 235), AtmoDecay = Color3.fromRGB(106, 132, 168),
        BloomIntensity = 0.52, BloomSize = 24, BloomThreshold = 1.05, Contrast = 0.14, Saturation = 0.16, TintColor = Color3.fromRGB(255, 248, 238),
        SunRaysIntensity = 0.08, SunRaysSpread = 0.65, DofEnabled = false
    },
    Cinematic = {
        Brightness = 2.55, Exposure = 0.05, Shadows = true, ShadowSoftness = 0.42, EnvDiffuse = 0.92, EnvSpecular = 0.95,
        GeographicLatitude = 18, ClockTime = 17.8, Ambient = Color3.fromRGB(54, 48, 58), OutdoorAmbient = Color3.fromRGB(88, 78, 92),
        ColorShift_Top = Color3.fromRGB(255, 218, 184), ColorShift_Bottom = Color3.fromRGB(58, 52, 64), AtmoDensity = 0.44, AtmoOffset = 0.35,
        AtmoGlare = 0.58, AtmoHaze = 1.75, AtmoColor = Color3.fromRGB(235, 202, 178), AtmoDecay = Color3.fromRGB(122, 106, 138),
        BloomIntensity = 0.72, BloomSize = 32, BloomThreshold = 0.95, Contrast = 0.2, Saturation = 0.12, TintColor = Color3.fromRGB(255, 226, 198),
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
    State.HDEnabled = true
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
    State.HDEnabled = true
    if type == "CyberRain" then
        Lighting.ClockTime = 14
        Lighting.Brightness = 0.8
        local atmo = getOrCreate("Atmosphere", "SY_Atmo")
        atmo.Density = 0.65 atmo.Haze = 4
        getOrCreate("BlurEffect", "SY_Blur").Size = 6
        getOrCreate("ColorCorrectionEffect", "SY_CC").Saturation = -0.5
        for _, v in pairs(Workspace:GetDescendants()) do
            if v:IsA("BasePart") and v.Name ~= "Terrain" then v.Reflectance = 0.4 end
        end
    elseif type == "SoftSunset" then
        Lighting.ClockTime = 17.6
        Lighting.Brightness = 2.5
        Lighting.ExposureCompensation = -0.25
        for _, v in pairs(Workspace:GetDescendants()) do
            if v:IsA("BasePart") and v.Name ~= "Terrain" then v.Reflectance = 0.15 end
        end
        Lighting.EnvironmentDiffuseScale = 0.5
        Lighting.EnvironmentSpecularScale = 1
        local atmo = getOrCreate("Atmosphere", "SY_Atmo")
        atmo.Density = 0.35 atmo.Color = Color3.fromRGB(255, 110, 40)
        getOrCreate("BlurEffect", "SY_Blur").Size = 4
        local cc = getOrCreate("ColorCorrectionEffect", "SY_CC")
        cc.Saturation = 0.6 cc.TintColor = Color3.fromRGB(255, 210, 170)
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
        atmo.Density = 0.25 atmo.Color = Color3.fromRGB(255, 170, 90) atmo.Decay = Color3.fromRGB(160, 190, 220)
        local cc = getOrCreate("ColorCorrectionEffect", "SY_CC")
        cc.TintColor = Color3.fromRGB(235, 242, 255) cc.Saturation = 0.1 cc.Contrast = 0.2
        local sr = getOrCreate("SunRaysEffect", "SY_SR")
        sr.Intensity = 0.45 sr.Spread = 0.6
        local bl = getOrCreate("BloomEffect", "SY_Bloom")
        bl.Intensity = 0.4 bl.Size = 15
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
            if math.abs(root.Position.Y - mirrorY) > 35 then basePart.Transparency = 1 else basePart.Transparency = 5 end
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
        clone.Material = Enum.Material.Glass
        clone.Transparency = 4
        clone.CanCollide = false
        clone.CanTouch = false
        clone.CanQuery = false
        clone.CastShadow = false
        if clone:IsA("MeshPart") then clone.TextureID = "" end
        clone.Size = part.Size + Vector3.new(0.015, 0.015, 0.015)
        clone.CFrame = part.CFrame
        local hl = Instance.new("Highlight")
        hl.FillTransparency = 1 hl.OutlineTransparency = 1 hl.Parent = clone
        clone.Parent = part
        wrappedParts[part] = clone
    end)
end

local function applySSRPreset(index)
    resetAll()
    isSSRActive = true
    State.HDEnabled = true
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
    bloom.Intensity = isDay and 0.5 or 1.3 bloom.Size = isDay and 15 or 26 bloom.Threshold = 0.8
    local cc = getOrCreate("ColorCorrectionEffect", "SY_CC")
    cc.Contrast = isDay and 0.12 or 0.22 cc.Saturation = isDay and 0.15 or 0.25 cc.TintColor = Color3.fromRGB(255, 255, 255)
    local sunRays = getOrCreate("SunRaysEffect", "SY_SR")
    sunRays.Intensity = isDay and 0.1 or 0.25 sunRays.Spread = 0.75
    local dof = getOrCreate("DepthOfFieldEffect", "SY_DOF")
    dof.FarIntensity = 0.15 dof.FocusDistance = 35 dof.InFocusRadius = 25 dof.NearIntensity = 0
    if not basePart or not basePart.Parent then
        basePart = Instance.new("Part")
        basePart.Name = "RoShade_Glass"
        basePart.Size = Vector3.new(1000, 0.1, 1000)
        basePart.Material = Enum.Material.Glass
        basePart.Transparency = 5
        basePart.Anchored = true
        basePart.CanCollide = false
        basePart.CanTouch = false
        basePart.CanQuery = false
        basePart.CastShadow = false
        local hl = Instance.new("Highlight") hl.FillTransparency = 1 hl.OutlineTransparency = 1 hl.Parent = basePart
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
MainFrame.Size = UDim2.new(0, 600, 0, 350)
MainFrame.Position = UDim2.new(0.5, -300, 0.5, -175)
MainFrame.BackgroundColor3 = Color3.fromRGB(10, 10, 10)
MainFrame.BorderSizePixel = 0
MainFrame.Active = true
MainFrame.Parent = ScreenGui
Instance.new("UICorner", MainFrame).CornerRadius = UDim.new(0, 8)

local MainStroke = Instance.new("UIStroke", MainFrame)
MainStroke.Thickness = 1.5
MainStroke.Color = Color3.fromRGB(255, 0, 0)
MainStroke.Transparency = 0.2

local UIScale = Instance.new("UIScale")
UIScale.Parent = MainFrame

local TopBar = Instance.new("Frame")
TopBar.Size = UDim2.new(1, 0, 0, 35)
TopBar.BackgroundColor3 = Color3.fromRGB(15, 15, 15)
TopBar.BorderSizePixel = 0
TopBar.Parent = MainFrame
Instance.new("UICorner", TopBar).CornerRadius = UDim.new(0, 8)

local TitleLabel = Instance.new("TextLabel")
TitleLabel.Size = UDim2.new(1, -80, 1, 0)
TitleLabel.Position = UDim2.new(0, 12, 0, 0)
TitleLabel.BackgroundTransparency = 1
TitleLabel.Text = "SYGraphics <font color='rgb(255,0,0)'>BY SynhDev</font>"
TitleLabel.RichText = true
TitleLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
TitleLabel.TextXAlignment = Enum.TextXAlignment.Left
TitleLabel.Font = Enum.Font.GothamBold
TitleLabel.TextSize = 12
TitleLabel.Parent = TopBar

local function createTopButton(text, pos, color)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(0, 22, 0, 22)
    btn.Position = pos
    btn.Text = text
    btn.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
    btn.TextColor3 = Color3.fromRGB(200, 200, 200)
    btn.Font = Enum.Font.GothamBold
    btn.TextSize = 12
    btn.Parent = TopBar
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 4)
    local stroke = Instance.new("UIStroke", btn)
    stroke.Color = color
    stroke.Thickness = 1
    return btn
end

local CloseBtn = createTopButton("×", UDim2.new(1, -28, 0, 6.5), Color3.fromRGB(255, 0, 0))

local LeftPanel = Instance.new("ScrollingFrame")
LeftPanel.Size = UDim2.new(0.6, -15, 1, -45)
LeftPanel.Position = UDim2.new(0, 10, 0, 40)
LeftPanel.BackgroundTransparency = 1
LeftPanel.CanvasSize = UDim2.new(0, 0, 0, 0)
LeftPanel.AutomaticCanvasSize = Enum.AutomaticSize.Y
LeftPanel.ScrollBarThickness = 2
LeftPanel.ScrollBarImageColor3 = Color3.fromRGB(255, 0, 0)
LeftPanel.Parent = MainFrame
Instance.new("UIListLayout", LeftPanel).Padding = UDim.new(0, 6)

local RightPanel = Instance.new("Frame")
RightPanel.Size = UDim2.new(0.4, -15, 1, -45)
RightPanel.Position = UDim2.new(0.6, 5, 0, 40)
RightPanel.BackgroundColor3 = Color3.fromRGB(15, 15, 15)
RightPanel.BorderSizePixel = 0
RightPanel.Parent = MainFrame
Instance.new("UICorner", RightPanel).CornerRadius = UDim.new(0, 6)

local RightLayout = Instance.new("UIListLayout", RightPanel)
RightLayout.Padding = UDim.new(0, 8)
RightLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
RightLayout.SortOrder = Enum.SortOrder.LayoutOrder

local function createButton(parent, text, order, bgColor)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, 0, 0, 32)
    btn.LayoutOrder = order
    btn.BackgroundColor3 = bgColor or Color3.fromRGB(25, 25, 30)
    btn.Text = text:upper()
    btn.TextColor3 = Color3.fromRGB(240, 240, 240)
    btn.Font = Enum.Font.GothamBold
    btn.TextSize = 10
    btn.Parent = parent
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)
    local stroke = Instance.new("UIStroke", btn)
    stroke.Thickness = 1
    stroke.Color = Color3.fromRGB(40, 40, 40)
    return btn
end

local PresetsTitle = Instance.new("TextLabel")
PresetsTitle.Size = UDim2.new(1, 0, 0, 20)
PresetsTitle.LayoutOrder = 0
PresetsTitle.BackgroundTransparency = 1
PresetsTitle.Text = "GRAPHICS PRESETS"
PresetsTitle.TextColor3 = Color3.fromRGB(200, 200, 200)
PresetsTitle.Font = Enum.Font.GothamBold
PresetsTitle.TextSize = 11
PresetsTitle.Parent = LeftPanel

local btnRealistic = createButton(LeftPanel, "1. Realistic Detail", 1)
local btnUltraHD = createButton(LeftPanel, "2. Ultra HD", 2)
local btnCinematic = createButton(LeftPanel, "3. Cinematic", 3)
local btnCyberRain = createButton(LeftPanel, "4. Cyber Rain", 4)
local btnSoftSunset = createButton(LeftPanel, "5. Soft Sunset RTX", 5)
local btnBasicRTX = createButton(LeftPanel, "6. Basic RTX", 6)
local btnSSR1 = createButton(LeftPanel, "7. Golden Sunset SSR", 7)
local btnSSR2 = createButton(LeftPanel, "8. Bright Daylight SSR", 8)
local btnSSR3 = createButton(LeftPanel, "9. Purple Nebula SSR", 9)
local btnSSR4 = createButton(LeftPanel, "10. Cyberpunk Red SSR", 10)
local btnHDTex = createButton(LeftPanel, "11. HD Textures", 11)
local btnResetAll = createButton(LeftPanel, "12. Reset All", 12, Color3.fromRGB(150, 30, 30))

local UISettingsTitle = Instance.new("TextLabel")
UISettingsTitle.Size = UDim2.new(1, 0, 0, 20)
UISettingsTitle.LayoutOrder = 0
UISettingsTitle.BackgroundTransparency = 1
UISettingsTitle.Text = "UI SETTINGS"
UISettingsTitle.TextColor3 = Color3.fromRGB(200, 200, 200)
UISettingsTitle.Font = Enum.Font.GothamBold
UISettingsTitle.TextSize = 11
UISettingsTitle.Parent = RightPanel

local ScaleLabel = Instance.new("TextLabel")
ScaleLabel.Size = UDim2.new(0.9, 0, 0, 20)
ScaleLabel.LayoutOrder = 1
ScaleLabel.BackgroundTransparency = 1
ScaleLabel.Text = "Scale: 1.0x"
ScaleLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
ScaleLabel.Font = Enum.Font.Gotham
ScaleLabel.TextSize = 11
ScaleLabel.Parent = RightPanel

local ScaleRow = Instance.new("Frame")
ScaleRow.Size = UDim2.new(0.9, 0, 0, 25)
ScaleRow.LayoutOrder = 2
ScaleRow.BackgroundTransparency = 1
ScaleRow.Parent = RightPanel

local ScaleMinus = Instance.new("TextButton")
ScaleMinus.Size = UDim2.new(0.5, -2, 1, 0)
ScaleMinus.BackgroundColor3 = Color3.fromRGB(50, 50, 60)
ScaleMinus.Text = "-"
ScaleMinus.TextColor3 = Color3.fromRGB(255, 255, 255)
ScaleMinus.Font = Enum.Font.GothamBold
ScaleMinus.Parent = ScaleRow
Instance.new("UICorner", ScaleMinus).CornerRadius = UDim.new(0, 4)

local ScalePlus = Instance.new("TextButton")
ScalePlus.Size = UDim2.new(0.5, -2, 1, 0)
ScalePlus.Position = UDim2.new(0.5, 2, 0, 0)
ScalePlus.BackgroundColor3 = Color3.fromRGB(50, 50, 60)
ScalePlus.Text = "+"
ScalePlus.TextColor3 = Color3.fromRGB(255, 255, 255)
ScalePlus.Font = Enum.Font.GothamBold
ScalePlus.Parent = ScaleRow
Instance.new("UICorner", ScalePlus).CornerRadius = UDim.new(0, 4)

local WidthLabel = Instance.new("TextLabel")
WidthLabel.Size = UDim2.new(0.9, 0, 0, 20)
WidthLabel.LayoutOrder = 3
WidthLabel.BackgroundTransparency = 1
WidthLabel.Text = "Lebar: 600px"
WidthLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
WidthLabel.Font = Enum.Font.Gotham
WidthLabel.TextSize = 11
WidthLabel.Parent = RightPanel

local WidthRow = Instance.new("Frame")
WidthRow.Size = UDim2.new(0.9, 0, 0, 25)
WidthRow.LayoutOrder = 4
WidthRow.BackgroundTransparency = 1
WidthRow.Parent = RightPanel

local WidthMinus = Instance.new("TextButton")
WidthMinus.Size = UDim2.new(0.5, -2, 1, 0)
WidthMinus.BackgroundColor3 = Color3.fromRGB(50, 50, 60)
WidthMinus.Text = "-"
WidthMinus.TextColor3 = Color3.fromRGB(255, 255, 255)
WidthMinus.Font = Enum.Font.GothamBold
WidthMinus.Parent = WidthRow
Instance.new("UICorner", WidthMinus).CornerRadius = UDim.new(0, 4)

local WidthPlus = Instance.new("TextButton")
WidthPlus.Size = UDim2.new(0.5, -2, 1, 0)
WidthPlus.Position = UDim2.new(0.5, 2, 0, 0)
WidthPlus.BackgroundColor3 = Color3.fromRGB(50, 50, 60)
WidthPlus.Text = "+"
WidthPlus.TextColor3 = Color3.fromRGB(255, 255, 255)
WidthPlus.Font = Enum.Font.GothamBold
WidthPlus.Parent = WidthRow
Instance.new("UICorner", WidthPlus).CornerRadius = UDim.new(0, 4)

local HeightLabel = Instance.new("TextLabel")
HeightLabel.Size = UDim2.new(0.9, 0, 0, 20)
HeightLabel.LayoutOrder = 5
HeightLabel.BackgroundTransparency = 1
HeightLabel.Text = "Tinggi: 350px"
HeightLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
HeightLabel.Font = Enum.Font.Gotham
HeightLabel.TextSize = 11
HeightLabel.Parent = RightPanel

local HeightRow = Instance.new("Frame")
HeightRow.Size = UDim2.new(0.9, 0, 0, 25)
HeightRow.LayoutOrder = 6
HeightRow.BackgroundTransparency = 1
HeightRow.Parent = RightPanel

local HeightMinus = Instance.new("TextButton")
HeightMinus.Size = UDim2.new(0.5, -2, 1, 0)
HeightMinus.BackgroundColor3 = Color3.fromRGB(50, 50, 60)
HeightMinus.Text = "-"
HeightMinus.TextColor3 = Color3.fromRGB(255, 255, 255)
HeightMinus.Font = Enum.Font.GothamBold
HeightMinus.Parent = HeightRow
Instance.new("UICorner", HeightMinus).CornerRadius = UDim.new(0, 4)

local HeightPlus = Instance.new("TextButton")
HeightPlus.Size = UDim2.new(0.5, -2, 1, 0)
HeightPlus.Position = UDim2.new(0.5, 2, 0, 0)
HeightPlus.BackgroundColor3 = Color3.fromRGB(50, 50, 60)
HeightPlus.Text = "+"
HeightPlus.TextColor3 = Color3.fromRGB(255, 255, 255)
HeightPlus.Font = Enum.Font.GothamBold
HeightPlus.Parent = HeightRow
Instance.new("UICorner", HeightPlus).CornerRadius = UDim.new(0, 4)

local TransLabel = Instance.new("TextLabel")
TransLabel.Size = UDim2.new(0.9, 0, 0, 20)
TransLabel.LayoutOrder = 7
TransLabel.BackgroundTransparency = 1
TransLabel.Text = "Transparansi: 0%"
TransLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
TransLabel.Font = Enum.Font.Gotham
TransLabel.TextSize = 11
TransLabel.Parent = RightPanel

local TransRow = Instance.new("Frame")
TransRow.Size = UDim2.new(0.9, 0, 0, 25)
TransRow.LayoutOrder = 8
TransRow.BackgroundTransparency = 1
TransRow.Parent = RightPanel

local TransMinus = Instance.new("TextButton")
TransMinus.Size = UDim2.new(0.5, -2, 1, 0)
TransMinus.BackgroundColor3 = Color3.fromRGB(50, 50, 60)
TransMinus.Text = "-"
TransMinus.TextColor3 = Color3.fromRGB(255, 255, 255)
TransMinus.Font = Enum.Font.GothamBold
TransMinus.Parent = TransRow
Instance.new("UICorner", TransMinus).CornerRadius = UDim.new(0, 4)

local TransPlus = Instance.new("TextButton")
TransPlus.Size = UDim2.new(0.5, -2, 1, 0)
TransPlus.Position = UDim2.new(0.5, 2, 0, 0)
TransPlus.BackgroundColor3 = Color3.fromRGB(50, 50, 60)
TransPlus.Text = "+"
TransPlus.TextColor3 = Color3.fromRGB(255, 255, 255)
TransPlus.Font = Enum.Font.GothamBold
TransPlus.Parent = TransRow
Instance.new("UICorner", TransPlus).CornerRadius = UDim.new(0, 4)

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
btnResetAll.MouseButton1Click:Connect(function() resetAll() end)

ScaleMinus.MouseButton1Click:Connect(function()
    State.UIScale = math.max(0.5, State.UIScale - 0.1)
    UIScale.Scale = State.UIScale
    ScaleLabel.Text = "Scale: " .. string.format("%.1f", State.UIScale) .. "x"
end)

ScalePlus.MouseButton1Click:Connect(function()
    State.UIScale = math.min(2.0, State.UIScale + 0.1)
    UIScale.Scale = State.UIScale
    ScaleLabel.Text = "Scale: " .. string.format("%.1f", State.UIScale) .. "x"
end)

WidthMinus.MouseButton1Click:Connect(function()
    State.UIWidth = math.max(300, State.UIWidth - 20)
    MainFrame.Size = UDim2.new(0, State.UIWidth, 0, State.UIHeight)
    MainFrame.Position = UDim2.new(0.5, -State.UIWidth/2, 0.5, -State.UIHeight/2)
    WidthLabel.Text = "Lebar: " .. State.UIWidth .. "px"
end)

WidthPlus.MouseButton1Click:Connect(function()
    State.UIWidth = math.min(900, State.UIWidth + 20)
    MainFrame.Size = UDim2.new(0, State.UIWidth, 0, State.UIHeight)
    MainFrame.Position = UDim2.new(0.5, -State.UIWidth/2, 0.5, -State.UIHeight/2)
    WidthLabel.Text = "Lebar: " .. State.UIWidth .. "px"
end)

HeightMinus.MouseButton1Click:Connect(function()
    State.UIHeight = math.max(200, State.UIHeight - 20)
    MainFrame.Size = UDim2.new(0, State.UIWidth, 0, State.UIHeight)
    MainFrame.Position = UDim2.new(0.5, -State.UIWidth/2, 0.5, -State.UIHeight/2)
    HeightLabel.Text = "Tinggi: " .. State.UIHeight .. "px"
end)

HeightPlus.MouseButton1Click:Connect(function()
    State.UIHeight = math.min(600, State.UIHeight + 20)
    MainFrame.Size = UDim2.new(0, State.UIWidth, 0, State.UIHeight)
    MainFrame.Position = UDim2.new(0.5, -State.UIWidth/2, 0.5, -State.UIHeight/2)
    HeightLabel.Text = "Tinggi: " .. State.UIHeight .. "px"
end)

TransMinus.MouseButton1Click:Connect(function()
    State.UITransparency = math.max(0, State.UITransparency - 0.1)
    MainFrame.BackgroundTransparency = State.UITransparency
    RightPanel.BackgroundTransparency = State.UITransparency
    TopBar.BackgroundTransparency = State.UITransparency
    TransLabel.Text = "Transparansi: " .. math.floor(State.UITransparency * 100) .. "%"
end)

TransPlus.MouseButton1Click:Connect(function()
    State.UITransparency = math.min(1, State.UITransparency + 0.1)
    MainFrame.BackgroundTransparency = State.UITransparency
    RightPanel.BackgroundTransparency = State.UITransparency
    TopBar.BackgroundTransparency = State.UITransparency
    TransLabel.Text = "Transparansi: " .. math.floor(State.UITransparency * 100) .. "%"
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

RunService.RenderStepped:Connect(function()
    if isSSRActive then
        updateFloorHeight()
        local character = LocalPlayer.Character
        local root = character and character:FindFirstChild("HumanoidRootPart")
        if root and basePart then
            basePart.Position = Vector3.new(root.Position.X, mirrorY + 0.1, root.Position.Z)
        end
    end
end)
