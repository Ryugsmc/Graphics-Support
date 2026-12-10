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
    FPSEnabled = false, FPSCap = 120, ClockTime = 16.2, CustomClockTime = nil, TerrainHD = false, TerrainGrass = true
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

local RainFrame = Instance.new("Frame")
RainFrame.Size = UDim2.new(1, 0, 1, 0)
RainFrame.BackgroundTransparency = 1
RainFrame.Parent = ScreenGui

local OverlayFrame = Instance.new("Frame")
OverlayFrame.Size = UDim2.new(1, 0, 1, 0)
OverlayFrame.BackgroundTransparency = 1
OverlayFrame.ZIndex = 10
OverlayFrame.Parent = ScreenGui

local SplashLabel = Instance.new("TextLabel")
SplashLabel.Size = UDim2.new(1, 0, 0, 100)
SplashLabel.Position = UDim2.new(0, 0, 0.45, 0)
SplashLabel.BackgroundTransparency = 1
SplashLabel.Text = ""
SplashLabel.TextColor3 = Color3.fromRGB(255, 0, 0)
SplashLabel.Font = Enum.Font.GothamBold
SplashLabel.TextSize = 45
SplashLabel.TextTransparency = 1
SplashLabel.RichText = true
SplashLabel.Parent = OverlayFrame

local MainFrame = Instance.new("Frame")
MainFrame.Name = "MainFrame"
MainFrame.Size = UDim2.new(0, 0, 0, 0)
MainFrame.Position = UDim2.new(0.5, 0, 0.5, 0)
MainFrame.BackgroundColor3 = Color3.fromRGB(10, 10, 10)
MainFrame.BorderSizePixel = 0
MainFrame.ClipsDescendants = true
MainFrame.Visible = false
MainFrame.Active = true
MainFrame.Parent = ScreenGui

local MainStroke = Instance.new("UIStroke")
MainStroke.Thickness = 1.5
MainStroke.Color = Color3.fromRGB(255, 0, 0)
MainStroke.Transparency = 0.2
MainStroke.Parent = MainFrame
Instance.new("UICorner", MainFrame).CornerRadius = UDim.new(0, 8)

local TopBar = Instance.new("Frame")
TopBar.Size = UDim2.new(1, 0, 0, 35)
TopBar.BackgroundColor3 = Color3.fromRGB(15, 15, 15)
TopBar.BorderSizePixel = 0
TopBar.Parent = MainFrame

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
    local stroke = Instance.new("UIStroke")
    stroke.Color = color
    stroke.Thickness = 1
    stroke.Parent = btn
    return btn
end

local CloseBtn = createTopButton("×", UDim2.new(1, -28, 0, 6.5), Color3.fromRGB(255, 0, 0))
local MinimizeBtn = createTopButton("-", UDim2.new(1, -56, 0, 6.5), Color3.fromRGB(100, 100, 100))

local ScrollingFrame = Instance.new("ScrollingFrame")
ScrollingFrame.Size = UDim2.new(1, -20, 1, -50)
ScrollingFrame.Position = UDim2.new(0, 10, 0, 45)
ScrollingFrame.BackgroundTransparency = 1
ScrollingFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
ScrollingFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
ScrollingFrame.ScrollBarThickness = 2
ScrollingFrame.ScrollBarImageColor3 = Color3.fromRGB(255, 0, 0)
ScrollingFrame.Parent = MainFrame
Instance.new("UIListLayout", ScrollingFrame).Padding = UDim.new(0, 8)

local function createButton(text, order, bgColor)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, 0, 0, 34)
    btn.LayoutOrder = order
    btn.BackgroundColor3 = bgColor or Color3.fromRGB(18, 18, 18)
    btn.Text = text:upper()
    btn.TextColor3 = Color3.fromRGB(240, 240, 240)
    btn.Font = Enum.Font.GothamBold
    btn.TextSize = 10
    btn.Parent = ScrollingFrame
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)
    local stroke = Instance.new("UIStroke")
    stroke.Thickness = 1
    stroke.Color = Color3.fromRGB(40, 40, 40)
    stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    stroke.Parent = btn
    btn.MouseEnter:Connect(function()
        TweenService:Create(stroke, TweenInfo.new(0.3), {Color = Color3.fromRGB(255, 0, 0)}):Play()
        TweenService:Create(btn, TweenInfo.new(0.3), {BackgroundColor3 = Color3.fromRGB(25, 10, 10)}):Play()
    end)
    btn.MouseLeave:Connect(function()
        TweenService:Create(stroke, TweenInfo.new(0.3), {Color = Color3.fromRGB(40, 40, 40)}):Play()
        TweenService:Create(btn, TweenInfo.new(0.3), {BackgroundColor3 = bgColor or Color3.fromRGB(18, 18, 18)}):Play()
    end)
    return btn
end

local btnRealistic = createButton("1. Realistic Detail", 1)
local btnUltraHD = createButton("2. Ultra HD", 2)
local btnCinematic = createButton("3. Cinematic", 3)
local btnCyberRain = createButton("4. Cyber Rain", 4)
local btnSoftSunset = createButton("5. Soft Sunset RTX", 5)
local btnBasicRTX = createButton("6. Basic RTX", 6)
local btnSSR1 = createButton("7. Golden Sunset SSR", 7)
local btnSSR2 = createButton("8. Bright Daylight SSR", 8)
local btnSSR3 = createButton("9. Purple Nebula SSR", 9)
local btnSSR4 = createButton("10. Cyberpunk Red SSR", 10)
local btnHDTex = createButton("11. HD Textures", 11)
local btnResetTex = createButton("12. Reset Textures", 12)
local btnResetAll = createButton("13. Reset All Shaders", 13, Color3.fromRGB(150, 30, 30))

local extraFrame = Instance.new("Frame")
extraFrame.Size = UDim2.new(1, 0, 0, 220)
extraFrame.LayoutOrder = 14
extraFrame.BackgroundTransparency = 1
extraFrame.Parent = ScrollingFrame

local TerrainGrassBtn = Instance.new("TextButton")
TerrainGrassBtn.Size = UDim2.new(1, 0, 0, 30)
TerrainGrassBtn.Position = UDim2.fromOffset(0, 0)
TerrainGrassBtn.BackgroundColor3 = Color3.fromRGB(35, 35, 45)
TerrainGrassBtn.Text = "Terrain 3D Grass: ON"
TerrainGrassBtn.TextColor3 = Color3.fromRGB(240, 240, 245)
TerrainGrassBtn.TextSize = 11
TerrainGrassBtn.Font = Enum.Font.GothamSemibold
TerrainGrassBtn.Parent = extraFrame
Instance.new("UICorner", TerrainGrassBtn).CornerRadius = UDim.new(0, 5)

local TerrainHDBtn = Instance.new("TextButton")
TerrainHDBtn.Size = UDim2.new(1, 0, 0, 30)
TerrainHDBtn.Position = UDim2.fromOffset(0, 36)
TerrainHDBtn.BackgroundColor3 = Color3.fromRGB(35, 35, 45)
TerrainHDBtn.Text = "Terrain HD (LeafyGrass): OFF"
TerrainHDBtn.TextColor3 = Color3.fromRGB(240, 240, 245)
TerrainHDBtn.TextSize = 11
TerrainHDBtn.Font = Enum.Font.GothamSemibold
TerrainHDBtn.Parent = extraFrame
Instance.new("UICorner", TerrainHDBtn).CornerRadius = UDim.new(0, 5)

local SunRaysBtn = Instance.new("TextButton")
SunRaysBtn.Size = UDim2.new(1, 0, 0, 30)
SunRaysBtn.Position = UDim2.fromOffset(0, 72)
SunRaysBtn.BackgroundColor3 = Color3.fromRGB(35, 35, 45)
SunRaysBtn.Text = "SunRays: ON"
SunRaysBtn.TextColor3 = Color3.fromRGB(240, 240, 245)
SunRaysBtn.TextSize = 11
SunRaysBtn.Font = Enum.Font.GothamSemibold
SunRaysBtn.Parent = extraFrame
Instance.new("UICorner", SunRaysBtn).CornerRadius = UDim.new(0, 5)

local DofBtn = Instance.new("TextButton")
DofBtn.Size = UDim2.new(1, 0, 0, 30)
DofBtn.Position = UDim2.fromOffset(0, 108)
DofBtn.BackgroundColor3 = Color3.fromRGB(35, 35, 45)
DofBtn.Text = "Depth of Field: OFF"
DofBtn.TextColor3 = Color3.fromRGB(240, 240, 245)
DofBtn.TextSize = 11
DofBtn.Font = Enum.Font.GothamSemibold
DofBtn.Parent = extraFrame
Instance.new("UICorner", DofBtn).CornerRadius = UDim.new(0, 5)

local TimeInputBox = Instance.new("TextBox")
TimeInputBox.Size = UDim2.new(0.65, -4, 0, 30)
TimeInputBox.Position = UDim2.fromOffset(0, 144)
TimeInputBox.BackgroundColor3 = Color3.fromRGB(25, 25, 30)
TimeInputBox.PlaceholderText = "Jam (cth: 22:00 / 16.5)"
TimeInputBox.PlaceholderColor3 = Color3.fromRGB(130, 136, 154)
TimeInputBox.Text = ""
TimeInputBox.TextColor3 = Color3.fromRGB(255, 255, 255)
TimeInputBox.TextSize = 11
TimeInputBox.Font = Enum.Font.Gotham
TimeInputBox.ClearTextOnFocus = false
TimeInputBox.Parent = extraFrame
Instance.new("UICorner", TimeInputBox).CornerRadius = UDim.new(0, 5)

local SetTimeBtn = Instance.new("TextButton")
SetTimeBtn.Size = UDim2.new(0.35, -2, 0, 30)
SetTimeBtn.Position = UDim2.new(0.65, 4, 0, 144)
SetTimeBtn.BackgroundColor3 = Color3.fromRGB(55, 95, 175)
SetTimeBtn.Text = "Set Jam"
SetTimeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
SetTimeBtn.TextSize = 11
SetTimeBtn.Font = Enum.Font.GothamBold
SetTimeBtn.Parent = extraFrame
Instance.new("UICorner", SetTimeBtn).CornerRadius = UDim.new(0, 5)

local FPSBtn = Instance.new("TextButton")
FPSBtn.Size = UDim2.new(1, 0, 0, 30)
FPSBtn.Position = UDim2.fromOffset(0, 180)
FPSBtn.BackgroundColor3 = Color3.fromRGB(35, 35, 45)
FPSBtn.Text = "FPS Cap: Default"
FPSBtn.TextColor3 = Color3.fromRGB(240, 240, 245)
FPSBtn.TextSize = 11
FPSBtn.Font = Enum.Font.GothamSemibold
FPSBtn.Parent = extraFrame
Instance.new("UICorner", FPSBtn).CornerRadius = UDim.new(0, 5)

local FPSLabel = Instance.new("TextLabel")
FPSLabel.Size = UDim2.new(1, 0, 0, 20)
FPSLabel.Position = UDim2.fromOffset(0, 216)
FPSLabel.BackgroundTransparency = 1
FPSLabel.Text = "FPS: --"
FPSLabel.TextColor3 = Color3.fromRGB(165, 170, 190)
FPSLabel.TextSize = 11
FPSLabel.Font = Enum.Font.Gotham
FPSLabel.TextXAlignment = Enum.TextXAlignment.Left
FPSLabel.Parent = extraFrame

local MiniToggle = Instance.new("TextButton")
MiniToggle.Size = UDim2.fromOffset(115, 32)
MiniToggle.Position = UDim2.new(0, 16, 0.5, -16)
MiniToggle.BackgroundColor3 = Color3.fromRGB(24, 24, 30)
MiniToggle.Text = "Open SYGraphics"
MiniToggle.TextColor3 = Color3.fromRGB(120, 220, 255)
MiniToggle.TextSize = 13
MiniToggle.Font = Enum.Font.GothamBold
MiniToggle.Visible = false
MiniToggle.Active = true
MiniToggle.Parent = ScreenGui
Instance.new("UICorner", MiniToggle).CornerRadius = UDim.new(0, 8)
local MiniStroke = Instance.new("UIStroke", MiniToggle)
MiniStroke.Color = Color3.fromRGB(120, 220, 255) MiniStroke.Thickness = 1.2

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
btnResetAll.MouseButton1Click:Connect(function() resetAll() end)

TerrainGrassBtn.MouseButton1Click:Connect(function()
    State.TerrainGrass = not State.TerrainGrass
    TerrainGrassBtn.Text = "Terrain 3D Grass: " .. (State.TerrainGrass and "ON" or "OFF")
    if terrain then
        terrain.Decoration = State.TerrainGrass
    end
end)

TerrainHDBtn.MouseButton1Click:Connect(function()
    State.TerrainHD = not State.TerrainHD
    TerrainHDBtn.Text = "Terrain HD (LeafyGrass): " .. (State.TerrainHD and "ON" or "OFF")
    if terrain then
        local region = Region3.new(Vector3.new(-2000, -500, -2000), Vector3.new(2000, 500, 2000))
        if State.TerrainHD then
            terrain:ReplaceMaterial(region, 4, Enum.Material.Grass, Enum.Material.LeafyGrass)
        else
            terrain:ReplaceMaterial(region, 4, Enum.Material.LeafyGrass, Enum.Material.Grass)
        end
    end
end)

SunRaysBtn.MouseButton1Click:Connect(function()
    State.SunRaysEnabled = not State.SunRaysEnabled
    SunRaysBtn.Text = "SunRays: " .. (State.SunRaysEnabled and "ON" or "OFF")
    local sr = Lighting:FindFirstChild("SY_SunRays") or Lighting:FindFirstChild("SY_SR")
    if sr then sr.Enabled = State.SunRaysEnabled end
end)

DofBtn.MouseButton1Click:Connect(function()
    State.DofEnabled = not State.DofEnabled
    DofBtn.Text = "Depth of Field: " .. (State.DofEnabled and "ON" or "OFF")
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
FPSBtn.MouseButton1Click:Connect(function()
    fpsIdx = (fpsIdx % #fpsCaps) + 1
    local cap = fpsCaps[fpsIdx]
    State.FPSEnabled = true
    State.FPSCap = cap
    setFPS(cap)
    FPSBtn.Text = "FPS Cap: " .. (cap == 0 and "Uncapped" or tostring(cap))
end)

local isMinimized = false
MinimizeBtn.MouseButton1Click:Connect(function()
    isMinimized = not isMinimized
    if isMinimized then
        MainFrame:TweenSize(UDim2.new(0, 280, 0, 35), "Out", "Quart", 0.4, true)
    else
        MainFrame:TweenSize(UDim2.new(0, 280, 0, 460), "Out", "Quart", 0.4, true)
    end
end)

CloseBtn.MouseButton1Click:Connect(function()
    resetAll()
    ScreenGui:Destroy()
end)

MiniToggle.MouseButton1Click:Connect(function()
    MainFrame.Visible = true
    MiniToggle.Visible = false
end)

local dragging, dragInput, dragStart, startPos
MainFrame.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 then
        dragging = true
        dragStart = input.Position
        startPos = MainFrame.Position
    end
end)

UserInputService.InputChanged:Connect(function(input)
    if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
        local delta = input.Position - dragStart
        MainFrame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
    end
end)

UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 then
        dragging = false
    end
end)

task.spawn(function()
    SplashLabel.Text = "SYGraphics <font color='rgb(255,255,255)'>BY SynhDev</font>"
    TweenService:Create(SplashLabel, TweenInfo.new(1), { TextTransparency = 0 }):Play()
    task.wait(1.5)
    TweenService:Create(SplashLabel, TweenInfo.new(1), { TextTransparency = 1 }):Play()
    task.wait(0.5)
    MainFrame.Visible = true
    MainFrame:TweenSizeAndPosition(UDim2.new(0, 280, 0, 460), UDim2.new(0.5, -140, 0.5, -230), "Out", "Quart", 0.6, true)
end)

local frames = 0
local elapsed = 0
RunService.RenderStepped:Connect(function(dt)
    if ScreenGui.Parent then
        frames += 1
        elapsed += dt
        if elapsed >= 0.5 then
            FPSLabel.Text = "FPS: " .. tostring(math.floor(frames / elapsed))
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
