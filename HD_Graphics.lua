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

local State = { SunRaysEnabled = true, DofEnabled = false, ClockTime = 16.2, CustomClockTime = nil, TerrainHD = false, TerrainGrass = true, TerrainColor = false, UIScale = 1, UIWidth = 600, UIHeight = 380, UITransparency = 0 }
local isSSRActive = false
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
    end
    local num = tonumber(trimmed)
    if num and num >= 0 and num <= 24 then return num end
    return nil
end

local function formatClock(t)
    return string.format("%02d:%02d", math.floor(t) % 24, math.floor((t - math.floor(t)) * 60))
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
    for part, clone in pairs(wrappedParts) do pcall(function() if clone then clone:Destroy() end end) end
    table.clear(wrappedParts)
    for _, item in ipairs(Workspace:GetChildren()) do
        if item.Name == "RoShade_Base" or item.Name == "RoShade_Glass" or item.Name == "Physical_Mirror_Folder" or item.Name == "Global_SSR_Mirror_Plane" then pcall(function() item:Destroy() end) end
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
        if part:IsA("BasePart") and part.Name ~= "Terrain" then part.Reflectance = 0 end
    end
end

local Presets = {
    Realistic = {Brightness=2.45, Exposure=0.06, Shadows=true, ShadowSoftness=0.35, EnvDiffuse=1.0, EnvSpecular=1.0, GeographicLatitude=28, ClockTime=16.2, Ambient=Color3.fromRGB(58,64,76), OutdoorAmbient=Color3.fromRGB(92,104,122), ColorShift_Top=Color3.fromRGB(255,244,224), ColorShift_Bottom=Color3.fromRGB(62,68,78), AtmoDensity=0.31, AtmoOffset=0.22, AtmoGlare=0.32, AtmoHaze=1.15, AtmoColor=Color3.fromRGB(204,218,236), AtmoDecay=Color3.fromRGB(118,138,166), BloomIntensity=0.32, BloomSize=22, BloomThreshold=1.15, Contrast=0.15, Saturation=0.1, TintColor=Color3.fromRGB(255,250,242), SunRaysIntensity=0.06, SunRaysSpread=0.72, DofEnabled=false},
    UltraHD = {Brightness=3.1, Exposure=0.14, Shadows=true, ShadowSoftness=0.25, EnvDiffuse=1.0, EnvSpecular=1.0, GeographicLatitude=23, ClockTime=16.5, Ambient=Color3.fromRGB(65,70,82), OutdoorAmbient=Color3.fromRGB(100,112,128), ColorShift_Top=Color3.fromRGB(255,248,238), ColorShift_Bottom=Color3.fromRGB(70,74,84), AtmoDensity=0.35, AtmoOffset=0.25, AtmoGlare=0.4, AtmoHaze=1.2, AtmoColor=Color3.fromRGB(199,215,235), AtmoDecay=Color3.fromRGB(106,132,168), BloomIntensity=0.52, BloomSize=24, BloomThreshold=1.05, Contrast=0.2, Saturation=0.2, TintColor=Color3.fromRGB(255,248,238), SunRaysIntensity=0.08, SunRaysSpread=0.65, DofEnabled=false},
    Cinematic = {Brightness=2.55, Exposure=0.05, Shadows=true, ShadowSoftness=0.42, EnvDiffuse=0.92, EnvSpecular=0.95, GeographicLatitude=18, ClockTime=17.8, Ambient=Color3.fromRGB(54,48,58), OutdoorAmbient=Color3.fromRGB(88,78,92), ColorShift_Top=Color3.fromRGB(255,218,184), ColorShift_Bottom=Color3.fromRGB(58,52,64), AtmoDensity=0.44, AtmoOffset=0.35, AtmoGlare=0.58, AtmoHaze=1.75, AtmoColor=Color3.fromRGB(235,202,178), AtmoDecay=Color3.fromRGB(122,106,138), BloomIntensity=0.72, BloomSize=32, BloomThreshold=0.95, Contrast=0.25, Saturation=0.15, TintColor=Color3.fromRGB(255,226,198), SunRaysIntensity=0.13, SunRaysSpread=0.85, DofEnabled=true}
}

local skyPresets = {
    {Name="Golden Sunset", Time=17.7, Exposure=0.55, Ambient=Color3.fromRGB(30,20,15), OutdoorAmbient=Color3.fromRGB(40,25,20), Skybox={Bk="rbxassetid://171560994",Dn="rbxassetid://171561019",Ft="rbxassetid://171560968",Lf="rbxassetid://171561065",Rt="rbxassetid://171561026",Up="rbxassetid://171561009"}},
    {Name="Bright Daylight", Time=13.0, Exposure=0.35, Ambient=Color3.fromRGB(140,140,140), OutdoorAmbient=Color3.fromRGB(220,220,220), Skybox=nil},
    {Name="Purple Nebula", Time=0, Exposure=0.7, Ambient=Color3.fromRGB(20,10,25), OutdoorAmbient=Color3.fromRGB(25,15,35), Skybox={Bk="rbxassetid://171410628",Dn="rbxassetid://171410649",Ft="rbxassetid://171410620",Lf="rbxassetid://171410666",Rt="rbxassetid://171410657",Up="rbxassetid://171410636"}},
    {Name="Cyberpunk Red", Time=18.0, Exposure=0.6, Ambient=Color3.fromRGB(35,10,15), OutdoorAmbient=Color3.fromRGB(45,15,20), Skybox={Bk="rbxassetid://12064107",Dn="rbxassetid://12064107",Ft="rbxassetid://12064107",Lf="rbxassetid://12064107",Rt="rbxassetid://12064107",Up="rbxassetid://12064107"}}
}

local function applySynhPreset(cfg)
    resetAll()
    local Atmo = getOrCreate("Atmosphere", "SY_Atmosphere")
    local Bl = getOrCreate("BloomEffect", "SY_Bloom")
    local CC = getOrCreate("ColorCorrectionEffect", "SY_CC")
    local SR = getOrCreate("SunRaysEffect", "SY_SR")
    local DOF = getOrCreate("DepthOfFieldEffect", "SY_DOF")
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
    Atmo.Density = cfg.AtmoDensity
    Atmo.Offset = cfg.AtmoOffset
    Atmo.Glare = cfg.AtmoGlare
    Atmo.Haze = cfg.AtmoHaze
    Atmo.Color = cfg.AtmoColor
    Atmo.Decay = cfg.AtmoDecay
    Bl.Intensity = cfg.BloomIntensity
    Bl.Size = cfg.BloomSize
    Bl.Threshold = cfg.BloomThreshold
    CC.Contrast = cfg.Contrast
    CC.Saturation = cfg.Saturation
    CC.TintColor = cfg.TintColor
    SR.Intensity = cfg.SunRaysIntensity
    SR.Spread = cfg.SunRaysSpread
    SR.Enabled = State.SunRaysEnabled
    DOF.Enabled = State.DofEnabled
    DOF.FocusDistance = 40
    DOF.InFocusRadius = 28
    DOF.NearIntensity = 0.18
    DOF.FarIntensity = 0.35
end

local function applyRtxPreset(type)
    resetAll()
    if type == "CyberRain" then
        Lighting.ClockTime = 14
        Lighting.Brightness = 1.5
        local Atmo = getOrCreate("Atmosphere", "SY_Atmo")
        Atmo.Density = 0.4
        Atmo.Haze = 2
        getOrCreate("ColorCorrectionEffect", "SY_CC").Saturation = -0.2
        getOrCreate("ColorCorrectionEffect", "SY_CC").Contrast = 0.2
        for _, v in pairs(Workspace:GetDescendants()) do if v:IsA("BasePart") and v.Name ~= "Terrain" then v.Reflectance = 0.4 end end
    elseif type == "SoftSunset" then
        Lighting.ClockTime = 17.6
        Lighting.Brightness = 2.5
        Lighting.ExposureCompensation = -0.1
        for _, v in pairs(Workspace:GetDescendants()) do if v:IsA("BasePart") and v.Name ~= "Terrain" then v.Reflectance = 0.15 end end
        Lighting.EnvironmentDiffuseScale = 0.5
        Lighting.EnvironmentSpecularScale = 1
        local Atmo = getOrCreate("Atmosphere", "SY_Atmo")
        Atmo.Density = 0.35
        Atmo.Color = Color3.fromRGB(255, 110, 40)
        local CC = getOrCreate("ColorCorrectionEffect", "SY_CC")
        CC.Saturation = 0.6
        CC.Contrast = 0.2
        CC.TintColor = Color3.fromRGB(255, 210, 170)
        getOrCreate("SunRaysEffect", "SY_SR").Intensity = 0.3
    elseif type == "Basic" then
        Lighting.ClockTime = 17.3
        Lighting.Brightness = 2.4
        for _, v in pairs(Workspace:GetDescendants()) do if v:IsA("BasePart") and v.Name ~= "Terrain" then v.Reflectance = 0.12 end end
        Lighting.EnvironmentDiffuseScale = 0.5
        Lighting.EnvironmentSpecularScale = 1
        Lighting.OutdoorAmbient = Color3.fromRGB(125, 135, 145)
        local Atmo = getOrCreate("Atmosphere", "SY_Atmo")
        Atmo.Density = 0.25
        Atmo.Color = Color3.fromRGB(255, 170, 90)
        Atmo.Decay = Color3.fromRGB(160, 190, 220)
        local CC = getOrCreate("ColorCorrectionEffect", "SY_CC")
        CC.TintColor = Color3.fromRGB(235, 242, 255)
        CC.Saturation = 0.1
        CC.Contrast = 0.2
        local SR = getOrCreate("SunRaysEffect", "SY_SR")
        SR.Intensity = 0.45
        SR.Spread = 0.6
        local Bl = getOrCreate("BloomEffect", "SY_Bloom")
        Bl.Intensity = 0.4
        Bl.Size = 15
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
    end
end

local function updateFloorHeight()
    local char = LocalPlayer.Character
    if not char then return end
    local root = char:FindFirstChild("HumanoidRootPart")
    if not root then return end
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = {char, Workspace:FindFirstChild("RoShade_Glass")}
    local res = Workspace:Raycast(root.Position, Vector3.new(0, -150, 0), params)
    if res then
        mirrorY = res.Position.Y
        if basePart then
            if math.abs(root.Position.Y - mirrorY) > 35 then basePart.Transparency = 1 else basePart.Transparency = 0.95 end
        end
    elseif basePart then
        basePart.Transparency = 1
    end
end

local function isCharPart(part)
    local p = part.Parent
    while p and p ~= Workspace do
        if p:IsA("Model") then
            if p:FindFirstChildOfClass("Humanoid") or Players:GetPlayerFromCharacter(p) or Players:FindFirstChild(p.Name) then return true end
        end
        p = p.Parent
    end
    return false
end

local function wrapPart(part)
    if not part:IsA("BasePart") or part.Transparency >= 1 or part.Name == "RoShade_Glass" or part.Name == "SSR_Reflective_Layer" or part:FindFirstChild("SSR_Reflective_Layer") or part.Name == "Terrain" or isCharPart(part) then return end
    pcall(function()
        local oldA = part.Archivable
        part.Archivable = true
        local clone = part:Clone()
        part.Archivable = oldA
        for _, c in ipairs(clone:GetChildren()) do c:Destroy() end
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
    local preset = skyPresets[index]
    local sky = Lighting:FindFirstChildOfClass("Sky")
    if preset.Skybox then
        if not sky then sky = Instance.new("Sky") sky.Parent = Lighting end
        sky.SkyboxBk = preset.Skybox.Bk sky.SkyboxDn = preset.Skybox.Dn sky.SkyboxFt = preset.Skybox.Ft
        sky.SkyboxLf = preset.Skybox.Lf sky.SkyboxRt = preset.Skybox.Rt sky.SkyboxUp = preset.Skybox.Up
    elseif sky then
        sky:Destroy()
    end
    Lighting.ClockTime = preset.Time
    Lighting.ExposureCompensation = preset.Exposure
    Lighting.Ambient = preset.Ambient
    Lighting.OutdoorAmbient = preset.OutdoorAmbient
    Lighting.GlobalShadows = true
    local isDay = preset.Name:find("Daylight")
    local Bl = getOrCreate("BloomEffect", "SY_Bloom")
    Bl.Intensity = isDay and 0.5 or 1.3
    Bl.Size = isDay and 15 or 26
    Bl.Threshold = 0.8
    local CC = getOrCreate("ColorCorrectionEffect", "SY_CC")
    CC.Contrast = isDay and 0.15 or 0.25
    CC.Saturation = isDay and 0.15 or 0.25
    CC.TintColor = Color3.fromRGB(255, 255, 255)
    local SR = getOrCreate("SunRaysEffect", "SY_SR")
    SR.Intensity = isDay and 0.1 or 0.25
    SR.Spread = 0.75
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
                for _, desc in ipairs(Workspace:GetDescendants()) do
                    if not isSSRActive then break end
                    if desc:IsA("BasePart") and (desc.Position - root.Position).Magnitude <= 55 then wrapPart(desc) end
                    count = count + 1
                    if count % 150 == 0 then task.wait() end
                end
            end
        end
    end)
    workspaceConnection = Workspace.DescendantAdded:Connect(function(part)
        if isSSRActive then task.wait(0.5) pcall(function() wrapPart(part) end) end
    end)
end

local function changeTerrainColor(enable)
    if not terrain then return end
    if enable then
        terrain:SetMaterialColor(Enum.Material.Grass, Color3.fromRGB(90, 170, 60))
        terrain:SetMaterialColor(Enum.Material.LeafyGrass, Color3.fromRGB(90, 170, 60))
        terrain:SetMaterialColor(Enum.Material.Ground, Color3.fromRGB(90, 170, 60))
    else
        terrain:SetMaterialColor(Enum.Material.Grass, Color3.fromRGB(115, 132, 74))
        terrain:SetMaterialColor(Enum.Material.LeafyGrass, Color3.fromRGB(115, 132, 74))
        terrain:SetMaterialColor(Enum.Material.Ground, Color3.fromRGB(102, 92, 59))
    end
    for _, p in ipairs(Workspace:GetDescendants()) do
        if p:IsA("BasePart") then
            if p.Material == Enum.Material.Grass or p.Material == Enum.Material.LeafyGrass then
                if enable then p.Color = Color3.fromRGB(90, 170, 60) else p.Color = Color3.fromRGB(115, 132, 74) end
            end
        end
    end
end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = GUI_NAME
ScreenGui.ResetOnSpawn = false
ScreenGui.Parent = PlayerGui

local Main = Instance.new("Frame")
Main.Size = UDim2.new(0, 600, 0, 380)
Main.Position = UDim2.new(0.5, -300, 0.5, -190)
Main.BackgroundColor3 = Color3.fromRGB(18, 18, 22)
Main.BorderSizePixel = 0
Main.Active = true
Main.ClipsDescendants = true
Main.Parent = ScreenGui
Instance.new("UICorner", Main).CornerRadius = UDim.new(0, 8)

local UIScale = Instance.new("UIScale")
UIScale.Parent = Main

local Top = Instance.new("Frame")
Top.Size = UDim2.new(1, 0, 0, 35)
Top.BackgroundColor3 = Color3.fromRGB(25, 25, 30)
Top.Parent = Main
Instance.new("UICorner", Top).CornerRadius = UDim.new(0, 8)

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, -80, 1, 0)
Title.Position = UDim2.new(0, 12, 0, 0)
Title.BackgroundTransparency = 1
Title.Text = "SYGraphics <font color='rgb(255,60,60)'>BY SynhDev</font>"
Title.RichText = true
Title.TextColor3 = Color3.fromRGB(255, 255, 255)
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Font = Enum.Font.GothamBold
Title.TextSize = 13
Title.Parent = Top

local Close = Instance.new("TextButton")
Close.Size = UDim2.new(0, 24, 0, 24)
Close.Position = UDim2.new(1, -32, 0, 5.5)
Close.BackgroundColor3 = Color3.fromRGB(255, 60, 60)
Close.Text = "X"
Close.TextColor3 = Color3.fromRGB(255, 255, 255)
Close.Font = Enum.Font.GothamBold
Close.TextSize = 12
Close.Parent = Top
Instance.new("UICorner", Close).CornerRadius = UDim.new(0, 4)

local TabBar = Instance.new("Frame")
TabBar.Size = UDim2.new(1, -20, 0, 35)
TabBar.Position = UDim2.new(0, 10, 0, 40)
TabBar.BackgroundTransparency = 1
TabBar.Parent = Main
local TBLayout = Instance.new("UIListLayout", TabBar)
TBLayout.FillDirection = Enum.FillDirection.Horizontal
TBLayout.Padding = UDim.new(0, 5)
TBLayout.SortOrder = Enum.SortOrder.LayoutOrder

local Content = Instance.new("Frame")
Content.Size = UDim2.new(1, -20, 1, -85)
Content.Position = UDim2.new(0, 10, 0, 80)
Content.BackgroundTransparency = 1
Content.Parent = Main

local function createTab(text, order)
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

local tabP = createTab("Presets", 1)
local tabG = createTab("Graphics", 2)
local tabU = createTab("UI Settings", 3)
local tabUt = createTab("Utility", 4)

local function createPage()
    local f = Instance.new("ScrollingFrame")
    f.Size = UDim2.new(1, 0, 1, 0)
    f.BackgroundTransparency = 1
    f.CanvasSize = UDim2.new(0, 0, 0, 0)
    f.AutomaticCanvasSize = Enum.AutomaticSize.Y
    f.ScrollBarThickness = 2
    f.ScrollBarImageColor3 = Color3.fromRGB(255, 60, 60)
    f.Visible = false
    f.Parent = Content
    Instance.new("UIListLayout", f).Padding = UDim.new(0, 6)
    return f
end

local p1, p2, p3, p4 = createPage(), createPage(), createPage(), createPage()

local function createBtn(parent, text, order, color)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(1, 0, 0, 32)
    b.LayoutOrder = order
    b.BackgroundColor3 = color or Color3.fromRGB(25, 25, 30)
    b.Text = text
    b.TextColor3 = Color3.fromRGB(240, 240, 240)
    b.Font = Enum.Font.GothamSemibold
    b.TextSize = 11
    b.Parent = parent
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
    local s = Instance.new("UIStroke", b)
    s.Color = Color3.fromRGB(45, 45, 55)
    s.Thickness = 1
    b.MouseEnter:Connect(function() TweenService:Create(b, TweenInfo.new(0.2), {BackgroundColor3 = Color3.fromRGB(45, 45, 55)}):Play() end)
    b.MouseLeave:Connect(function() TweenService:Create(b, TweenInfo.new(0.2), {BackgroundColor3 = color or Color3.fromRGB(25, 25, 30)}):Play() end)
    return b
end

local bR = createBtn(p1, "1. Realistic Detail", 1)
local bU = createBtn(p1, "2. Ultra HD", 2)
local bC = createBtn(p1, "3. Cinematic", 3)
local bCy = createBtn(p1, "4. Cyber Rain", 4)
local bSo = createBtn(p1, "5. Soft Sunset RTX", 5)
local bBa = createBtn(p1, "6. Basic RTX", 6)
local bS1 = createBtn(p1, "7. Golden Sunset SSR", 7)
local bS2 = createBtn(p1, "8. Bright Daylight SSR", 8)
local bS3 = createBtn(p1, "9. Purple Nebula SSR", 9)
local bS4 = createBtn(p1, "10. Cyberpunk Red SSR", 10)

local bTex = createBtn(p2, "Toggle HD Textures", 1)
local bGra = createBtn(p2, "Terrain 3D Grass: ON", 2)
local bTHD = createBtn(p2, "Terrain HD (LeafyGrass): OFF", 3)
local bTCo = createBtn(p2, "Terrain Color: Brown", 4)
local bSun = createBtn(p2, "SunRays: ON", 5)
local bDof = createBtn(p2, "Depth of Field: OFF", 6)

local function createUIRow(parent, text, order)
    local r = Instance.new("Frame")
    r.Size = UDim2.new(1, 0, 0, 50)
    r.LayoutOrder = order
    r.BackgroundColor3 = Color3.fromRGB(25, 25, 30)
    r.Parent = parent
    Instance.new("UICorner", r).CornerRadius = UDim.new(0, 6)
    local l = Instance.new("TextLabel")
    l.Size = UDim2.new(1, -10, 0, 20)
    l.Position = UDim2.new(0, 5, 0, 5)
    l.BackgroundTransparency = 1
    l.Text = text
    l.TextColor3 = Color3.fromRGB(200, 200, 200)
    l.Font = Enum.Font.GothamSemibold
    l.TextSize = 11
    l.TextXAlignment = Enum.TextXAlignment.Left
    l.Parent = r
    local m = Instance.new("TextButton")
    m.Size = UDim2.new(0.5, -5, 0, 20)
    m.Position = UDim2.new(0, 5, 0, 25)
    m.BackgroundColor3 = Color3.fromRGB(45, 45, 55)
    m.Text = "-"
    m.TextColor3 = Color3.fromRGB(255, 255, 255)
    m.Font = Enum.Font.GothamBold
    m.Parent = r
    Instance.new("UICorner", m).CornerRadius = UDim.new(0, 4)
    local p = Instance.new("TextButton")
    p.Size = UDim2.new(0.5, -5, 0, 20)
    p.Position = UDim2.new(0.5, 0, 0, 25)
    p.BackgroundColor3 = Color3.fromRGB(45, 45, 55)
    p.Text = "+"
    p.TextColor3 = Color3.fromRGB(255, 255, 255)
    p.Font = Enum.Font.GothamBold
    p.Parent = r
    Instance.new("UICorner", p).CornerRadius = UDim.new(0, 4)
    return l, m, p
end

local lSc, mSc, pSc = createUIRow(p3, "Scale: 1.0x", 1)
local lW, mW, pW = createUIRow(p3, "Lebar: 600px", 2)
local lH, mH, pH = createUIRow(p3, "Tinggi: 380px", 3)
local lTr, mTr, pTr = createUIRow(p3, "Transparansi: 0%", 4)

local tRow = Instance.new("Frame")
tRow.Size = UDim2.new(1, 0, 0, 35)
tRow.LayoutOrder = 1
tRow.BackgroundTransparency = 1
tRow.Parent = p4
local tBox = Instance.new("TextBox")
tBox.Size = UDim2.new(0.6, -4, 1, 0)
tBox.BackgroundColor3 = Color3.fromRGB(25, 25, 30)
tBox.PlaceholderText = "Jam (cth: 22:00)"
tBox.TextColor3 = Color3.fromRGB(255, 255, 255)
tBox.Font = Enum.Font.Gotham
tBox.TextSize = 11
tBox.ClearTextOnFocus = false
tBox.Parent = tRow
Instance.new("UICorner", tBox).CornerRadius = UDim.new(0, 6)
local tBtn = Instance.new("TextButton")
tBtn.Size = UDim2.new(0.4, -4, 1, 0)
tBtn.Position = UDim2.new(0.6, 4, 0, 0)
tBtn.BackgroundColor3 = Color3.fromRGB(50, 100, 200)
tBtn.Text = "Set Jam"
tBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
tBtn.Font = Enum.Font.GothamBold
tBtn.TextSize = 11
tBtn.Parent = tRow
Instance.new("UICorner", tBtn).CornerRadius = UDim.new(0, 6)
local bFps = createBtn(p4, "FPS Cap: Default", 2)
local lFps = Instance.new("TextLabel")
lFps.Size = UDim2.new(1, 0, 0, 25)
lFps.LayoutOrder = 3
lFps.BackgroundTransparency = 1
lFps.Text = "FPS: --"
lFps.TextColor3 = Color3.fromRGB(150, 255, 150)
lFps.Font = Enum.Font.GothamBold
lFps.TextSize = 12
lFps.Parent = p4
local bRes = createBtn(p4, "RESET ALL SHADERS", 4, Color3.fromRGB(180, 40, 40))

local function switch(p)
    p1.Visible = false p2.Visible = false p3.Visible = false p4.Visible = false p.Visible = true
end

tabP.MouseButton1Click:Connect(function() switch(p1) end)
tabG.MouseButton1Click:Connect(function() switch(p2) end)
tabU.MouseButton1Click:Connect(function() switch(p3) end)
tabUt.MouseButton1Click:Connect(function() switch(p4) end)
switch(p1)

bR.MouseButton1Click:Connect(function() applySynhPreset(Presets.Realistic) end)
bU.MouseButton1Click:Connect(function() applySynhPreset(Presets.UltraHD) end)
bC.MouseButton1Click:Connect(function() applySynhPreset(Presets.Cinematic) end)
bCy.MouseButton1Click:Connect(function() applyRtxPreset("CyberRain") end)
bSo.MouseButton1Click:Connect(function() applyRtxPreset("SoftSunset") end)
bBa.MouseButton1Click:Connect(function() applyRtxPreset("Basic") end)
bS1.MouseButton1Click:Connect(function() applySSRPreset(1) end)
bS2.MouseButton1Click:Connect(function() applySSRPreset(2) end)
bS3.MouseButton1Click:Connect(function() applySSRPreset(3) end)
bS4.MouseButton1Click:Connect(function() applySSRPreset(4) end)

bTex.MouseButton1Click:Connect(function() applyRtxPreset("HDTextures") end)
bGra.MouseButton1Click:Connect(function()
    State.TerrainGrass = not State.TerrainGrass
    bGra.Text = "Terrain 3D Grass: " .. (State.TerrainGrass and "ON" or "OFF")
    if terrain then terrain.Decoration = State.TerrainGrass end
end)
bTHD.MouseButton1Click:Connect(function()
    State.TerrainHD = not State.TerrainHD
    bTHD.Text = "Terrain HD (LeafyGrass): " .. (State.TerrainHD and "ON" or "OFF")
    if terrain then
        local r = Region3.new(Vector3.new(-2000, -500, -2000), Vector3.new(2000, 500, 2000))
        if State.TerrainHD then terrain:ReplaceMaterial(r, 4, Enum.Material.Grass, Enum.Material.LeafyGrass) else terrain:ReplaceMaterial(r, 4, Enum.Material.LeafyGrass, Enum.Material.Grass) end
    end
end)
bTCo.MouseButton1Click:Connect(function()
    State.TerrainColor = not State.TerrainColor
    bTCo.Text = "Terrain Color: " .. (State.TerrainColor and "Green" or "Brown")
    changeTerrainColor(State.TerrainColor)
end)
bSun.MouseButton1Click:Connect(function()
    State.SunRaysEnabled = not State.SunRaysEnabled
    bSun.Text = "SunRays: " .. (State.SunRaysEnabled and "ON" or "OFF")
    local s = Lighting:FindFirstChild("SY_SunRays") or Lighting:FindFirstChild("SY_SR")
    if s then s.Enabled = State.SunRaysEnabled end
end)
bDof.MouseButton1Click:Connect(function()
    State.DofEnabled = not State.DofEnabled
    bDof.Text = "Depth of Field: " .. (State.DofEnabled and "ON" or "OFF")
    local d = Lighting:FindFirstChild("SY_DepthOfField") or Lighting:FindFirstChild("SY_DOF")
    if d then d.Enabled = State.DofEnabled end
end)

tBtn.MouseButton1Click:Connect(function()
    local p = parseClockInput(tBox.Text)
    if p then
        State.CustomClockTime = p
        pcall(function() Lighting.ClockTime = p end)
        tBox.Text = formatClock(p)
    end
end)

local fCaps = { 60, 120, 240, 0 }
local fIdx = 2
bFps.MouseButton1Click:Connect(function()
    fIdx = (fIdx % #fCaps) + 1
    local c = fCaps[fIdx]
    setFPS(c)
    bFps.Text = "FPS Cap: " .. (c == 0 and "Uncapped" or tostring(c))
end)

bRes.MouseButton1Click:Connect(function() resetAll() end)

mSc.MouseButton1Click:Connect(function() State.UIScale = math.max(0.5, State.UIScale - 0.1) UIScale.Scale = State.UIScale lSc.Text = "Scale: " .. string.format("%.1f", State.UIScale) .. "x" end)
pSc.MouseButton1Click:Connect(function() State.UIScale = math.min(2.0, State.UIScale + 0.1) UIScale.Scale = State.UIScale lSc.Text = "Scale: " .. string.format("%.1f", State.UIScale) .. "x" end)
mW.MouseButton1Click:Connect(function() State.UIWidth = math.max(300, State.UIWidth - 20) Main.Size = UDim2.new(0, State.UIWidth, 0, State.UIHeight) Main.Position = UDim2.new(0.5, -State.UIWidth/2, 0.5, -State.UIHeight/2) lW.Text = "Lebar: " .. State.UIWidth .. "px" end)
pW.MouseButton1Click:Connect(function() State.UIWidth = math.min(900, State.UIWidth + 20) Main.Size = UDim2.new(0, State.UIWidth, 0, State.UIHeight) Main.Position = UDim2.new(0.5, -State.UIWidth/2, 0.5, -State.UIHeight/2) lW.Text = "Lebar: " .. State.UIWidth .. "px" end)
mH.MouseButton1Click:Connect(function() State.UIHeight = math.max(200, State.UIHeight - 20) Main.Size = UDim2.new(0, State.UIWidth, 0, State.UIHeight) Main.Position = UDim2.new(0.5, -State.UIWidth/2, 0.5, -State.UIHeight/2) lH.Text = "Tinggi: " .. State.UIHeight .. "px" end)
pH.MouseButton1Click:Connect(function() State.UIHeight = math.min(600, State.UIHeight + 20) Main.Size = UDim2.new(0, State.UIWidth, 0, State.UIHeight) Main.Position = UDim2.new(0.5, -State.UIWidth/2, 0.5, -State.UIHeight/2) lH.Text = "Tinggi: " .. State.UIHeight .. "px" end)
mTr.MouseButton1Click:Connect(function() State.UITransparency = math.max(0, State.UITransparency - 0.1) Main.BackgroundTransparency = State.UITransparency lTr.Text = "Transparansi: " .. math.floor(State.UITransparency * 100) .. "%" end)
pTr.MouseButton1Click:Connect(function() State.UITransparency = math.min(1, State.UITransparency + 0.1) Main.BackgroundTransparency = State.UITransparency lTr.Text = "Transparansi: " .. math.floor(State.UITransparency * 100) .. "%" end)

Close.MouseButton1Click:Connect(function() resetAll() ScreenGui:Destroy() end)

local d, ds, sp
Main.InputBegan:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then d = true ds = i.Position sp = Main.Position end end)
UserInputService.InputChanged:Connect(function(i) if d and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then local dl = i.Position - ds Main.Position = UDim2.new(sp.X.Scale, sp.X.Offset + dl.X, sp.Y.Scale, sp.Y.Offset + dl.Y) end end)
UserInputService.InputEnded:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then d = false end end)

local fr = 0
local el = 0
RunService.RenderStepped:Connect(function(dt)
    if ScreenGui.Parent then
        fr += 1
        el += dt
        if el >= 0.5 then
            lFps.Text = "FPS: " .. tostring(math.floor(fr / el))
            fr = 0
            el = 0
        end
    end
    if isSSRActive then
        updateFloorHeight()
        local c = LocalPlayer.Character
        local r = c and c:FindFirstChild("HumanoidRootPart")
        if r and basePart then basePart.Position = Vector3.new(r.Position.X, mirrorY + 0.1, r.Position.Z) end
    end
end)
