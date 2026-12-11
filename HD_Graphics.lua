local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")
local GUI_NAME = "SYGraphics"

if PlayerGui:FindFirstChild(GUI_NAME) then
    PlayerGui[GUI_NAME]:Destroy()
end

local orig = {
    Tech = Lighting.Technology, Bright = Lighting.Brightness, Expo = Lighting.ExposureCompensation,
    Shadow = Lighting.GlobalShadows, Soft = Lighting.ShadowSoftness, Diff = Lighting.EnvironmentDiffuseScale,
    Spec = Lighting.EnvironmentSpecularScale, Lat = Lighting.GeographicLatitude, Amb = Lighting.Ambient,
    OutAmb = Lighting.OutdoorAmbient, Top = Lighting.ColorShift_Top, Bot = Lighting.ColorShift_Bottom, Clock = Lighting.ClockTime
}

local State = { 
    Sun = true, 
    Dof = false, 
    TerrainGrass = true, 
    TerrainColor = false, 
    Scale = 1, 
    W = 360, 
    H = 420, 
    Trans = 0, 
    CustomClock = nil 
}

local isSSR = false
local wrap = {}
local basePart = nil
local mirrorY = 0
local wsConn = nil
local texConn = nil
local terrain = Workspace:FindFirstChildOfClass("Terrain")
local partOriginals = setmetatable({}, { __mode = "k" })

local function rememberPart(part)
    if part and part:IsA("BasePart") and not partOriginals[part] then
        partOriginals[part] = {
            Material = part.Material,
            Reflectance = part.Reflectance,
            Color = part.Color,
        }
    end
end

local function restorePartAppearance()
    for part, original in pairs(partOriginals) do
        if part and part.Parent then
            pcall(function()
                part.Material = original.Material
                part.Reflectance = original.Reflectance
                part.Color = original.Color
            end)
        end
        partOriginals[part] = nil
    end
end

local function setFPS(cap)
    local f = rawget(_G, "setfpscap") or (type(setfpscap) == "function" and setfpscap)
    if type(f) == "function" then pcall(f, cap) end
end

local function parseClock(t)
    if type(t) ~= "string" then return nil end
    local s = t:match("^%s*(.-)%s*$")
    if s == "" then return nil end
    local h, m = s:match("^(%d%d?):(%d%d?)$")
    if h and m then
        local hn, mn = tonumber(h), tonumber(m)
        if hn and mn and hn >= 0 and hn <= 24 and mn >= 0 and mn < 60 then
            if hn == 24 and mn > 0 then return nil end
            return hn + (mn / 60)
        end
        return nil
    end
    local n = tonumber(s)
    if n and n >= 0 and n <= 24 then return n end
    return nil
end

local function fmtClock(t)
    return string.format("%02d:%02d", math.floor(t) % 24, math.floor((t - math.floor(t)) * 60))
end

local function getOrCreate(c, n)
    local o = Lighting:FindFirstChild(n)
    if not o or not o:IsA(c) then
        if o then o:Destroy() end
        o = Instance.new(c)
        o.Name = n
        o.Parent = Lighting
    end
    return o
end

local function cleanSSR()
    isSSR = false
    for p, c in pairs(wrap) do 
        pcall(function() 
            if c then c:Destroy() end 
        end) 
    end
    table.clear(wrap)
    for _, i in ipairs(Workspace:GetChildren()) do
        if i.Name == "RoShade_Base" or i.Name == "RoShade_Glass" or i.Name == "Physical_Mirror_Folder" or i.Name == "Global_SSR_Mirror_Plane" then
            pcall(function() i:Destroy() end)
        end
    end
    for _, p in ipairs(Workspace:GetDescendants()) do
        if p.Name == "SSR_Reflective_Layer" then pcall(function() p:Destroy() end) end
    end
    if basePart then basePart:Destroy() basePart = nil end
    if wsConn then wsConn:Disconnect() wsConn = nil end
end

local function changeTerrainColor(enable)
    if not terrain then return end
    if enable then
        terrain:SetMaterialColor(Enum.Material.Grass, Color3.fromRGB(85, 125, 70))
        terrain:SetMaterialColor(Enum.Material.LeafyGrass, Color3.fromRGB(85, 125, 70))
        terrain:SetMaterialColor(Enum.Material.Ground, Color3.fromRGB(85, 125, 70))
    else
        terrain:SetMaterialColor(Enum.Material.Grass, Color3.fromRGB(115, 132, 74))
        terrain:SetMaterialColor(Enum.Material.LeafyGrass, Color3.fromRGB(115, 132, 74))
        terrain:SetMaterialColor(Enum.Material.Ground, Color3.fromRGB(102, 92, 59))
    end
    for _, p in ipairs(Workspace:GetDescendants()) do
        if p:IsA("BasePart") and (p.Material == Enum.Material.Grass or p.Material == Enum.Material.LeafyGrass) then
            rememberPart(p)
            if enable then
                p.Color = Color3.fromRGB(85, 125, 70)
            else
                p.Color = Color3.fromRGB(115, 132, 74)
            end
        end
    end
end

local function resetAll()
    cleanSSR()
    if texConn then texConn:Disconnect() texConn = nil end
    restorePartAppearance()

    -- Remove only effects created by this script; leave the game's own Lighting effects intact.
    local ownedNames = {
        SY_Atmosphere = true, SY_Atmo = true, SY_Bloom = true, SY_CC = true,
        SY_SR = true, SY_Blur = true, SY_DOF = true, SY_Sky = true,
    }
    for _, effect in ipairs(Lighting:GetChildren()) do
        if ownedNames[effect.Name] then
            effect:Destroy()
        end
    end

    pcall(function()
        Lighting.Technology = orig.Tech
        Lighting.Brightness = orig.Bright
        Lighting.ExposureCompensation = orig.Expo
        Lighting.GlobalShadows = orig.Shadow
        Lighting.ShadowSoftness = orig.Soft
        Lighting.EnvironmentDiffuseScale = orig.Diff
        Lighting.EnvironmentSpecularScale = orig.Spec
        Lighting.GeographicLatitude = orig.Lat
        Lighting.Ambient = orig.Amb
        Lighting.OutdoorAmbient = orig.OutAmb
        Lighting.ColorShift_Top = orig.Top
        Lighting.ColorShift_Bottom = orig.Bot
        Lighting.ClockTime = orig.Clock
    end)

    -- Per-part colors are restored from the snapshot above.
    State.TerrainColor = false
end

local Presets = {
    Realistic = {Brightness=2.45, Exposure=0.06, Shadows=true, ShadowSoftness=0.35, EnvDiffuse=1.0, EnvSpecular=1.0, GeographicLatitude=28, ClockTime=16.2, Ambient=Color3.fromRGB(58,64,76), OutdoorAmbient=Color3.fromRGB(92,104,122), ColorShift_Top=Color3.fromRGB(255,244,224), ColorShift_Bottom=Color3.fromRGB(62,68,78), AtmoDensity=0.31, AtmoOffset=0.22, AtmoGlare=0.32, AtmoHaze=1.15, AtmoColor=Color3.fromRGB(204,218,236), AtmoDecay=Color3.fromRGB(118,138,166), BloomIntensity=0.32, BloomSize=22, BloomThreshold=1.15, Contrast=0.12, Saturation=0.06, TintColor=Color3.fromRGB(255,250,242), SunRaysIntensity=0.06, SunRaysSpread=0.72, DofEnabled=false},
    UltraHD = {Brightness=3.1, Exposure=0.14, Shadows=true, ShadowSoftness=0.25, EnvDiffuse=1.0, EnvSpecular=1.0, GeographicLatitude=23, ClockTime=16.5, Ambient=Color3.fromRGB(65,70,82), OutdoorAmbient=Color3.fromRGB(100,112,128), ColorShift_Top=Color3.fromRGB(255,248,238), ColorShift_Bottom=Color3.fromRGB(70,74,84), AtmoDensity=0.35, AtmoOffset=0.25, AtmoGlare=0.4, AtmoHaze=1.2, AtmoColor=Color3.fromRGB(199,215,235), AtmoDecay=Color3.fromRGB(106,132,168), BloomIntensity=0.52, BloomSize=24, BloomThreshold=1.05, Contrast=0.14, Saturation=0.16, TintColor=Color3.fromRGB(255,248,238), SunRaysIntensity=0.08, SunRaysSpread=0.65, DofEnabled=false},
    Cinematic = {Brightness=2.55, Exposure=0.05, Shadows=true, ShadowSoftness=0.42, EnvDiffuse=0.92, EnvSpecular=0.95, GeographicLatitude=18, ClockTime=17.8, Ambient=Color3.fromRGB(54,48,58), OutdoorAmbient=Color3.fromRGB(88,78,92), ColorShift_Top=Color3.fromRGB(255,218,184), ColorShift_Bottom=Color3.fromRGB(58,52,64), AtmoDensity=0.44, AtmoOffset=0.35, AtmoGlare=0.58, AtmoHaze=1.75, AtmoColor=Color3.fromRGB(235,202,178), AtmoDecay=Color3.fromRGB(122,106,138), BloomIntensity=0.72, BloomSize=32, BloomThreshold=0.95, Contrast=0.2, Saturation=0.12, TintColor=Color3.fromRGB(255,226,198), SunRaysIntensity=0.13, SunRaysSpread=0.85, DofEnabled=true}
}

local skyPresets = {
    {Name="Golden Sunset", Time=17.7, Exposure=0.55, Ambient=Color3.fromRGB(30,20,15), OutdoorAmbient=Color3.fromRGB(40,25,20), Skybox={Bk="rbxassetid://171560994",Dn="rbxassetid://171561019",Ft="rbxassetid://171560968",Lf="rbxassetid://171561065",Rt="rbxassetid://171561026",Up="rbxassetid://171561009"}},
    {Name="Bright Daylight", Time=13.0, Exposure=0.35, Ambient=Color3.fromRGB(140,140,140), OutdoorAmbient=Color3.fromRGB(220,220,220), Skybox=nil},
    {Name="Purple Nebula", Time=0, Exposure=0.7, Ambient=Color3.fromRGB(20,10,25), OutdoorAmbient=Color3.fromRGB(25,15,35), Skybox={Bk="rbxassetid://171410628",Dn="rbxassetid://171410649",Ft="rbxassetid://171410620",Lf="rbxassetid://171410666",Rt="rbxassetid://171410657",Up="rbxassetid://171410636"}},
    {Name="Cyberpunk Red", Time=18.0, Exposure=0.6, Ambient=Color3.fromRGB(35,10,15), OutdoorAmbient=Color3.fromRGB(45,15,20), Skybox={Bk="rbxassetid://12064107",Dn="rbxassetid://12064107",Ft="rbxassetid://12064107",Lf="rbxassetid://12064107",Rt="rbxassetid://12064107",Up="rbxassetid://12064107"}}
}

local function applyP(c)
    resetAll()
    local At = getOrCreate("Atmosphere", "SY_Atmosphere")
    local Bl = getOrCreate("BloomEffect", "SY_Bloom")
    local CC = getOrCreate("ColorCorrectionEffect", "SY_CC")
    local SR = getOrCreate("SunRaysEffect", "SY_SR")
    local DOF = getOrCreate("DepthOfFieldEffect", "SY_DOF")
    Lighting.GlobalShadows = c.Shadows
    Lighting.Brightness = c.Brightness
    Lighting.ExposureCompensation = c.Exposure
    Lighting.EnvironmentDiffuseScale = c.EnvDiffuse
    Lighting.EnvironmentSpecularScale = c.EnvSpecular
    Lighting.ClockTime = State.CustomClock or c.ClockTime
    Lighting.GeographicLatitude = c.GeographicLatitude
    Lighting.Ambient = c.Ambient
    Lighting.OutdoorAmbient = c.OutdoorAmbient
    Lighting.ColorShift_Top = c.ColorShift_Top
    Lighting.ColorShift_Bottom = c.ColorShift_Bottom
    Lighting.ShadowSoftness = c.ShadowSoftness
    At.Density = c.AtmoDensity
    At.Offset = c.AtmoOffset
    At.Glare = c.AtmoGlare
    At.Haze = c.AtmoHaze
    At.Color = c.AtmoColor
    At.Decay = c.AtmoDecay
    Bl.Intensity = c.BloomIntensity
    Bl.Size = c.BloomSize
    Bl.Threshold = c.BloomThreshold
    CC.Contrast = c.Contrast
    CC.Saturation = c.Saturation
    CC.TintColor = c.TintColor
    SR.Intensity = c.SunRaysIntensity
    SR.Spread = c.SunRaysSpread
    SR.Enabled = State.Sun
    DOF.Enabled = State.Dof
    DOF.FocusDistance = 40
    DOF.InFocusRadius = 28
    DOF.NearIntensity = 0.18
    DOF.FarIntensity = 0.35
end

local function applyRtx(t)
    resetAll()
    if t == "Rain" then
        Lighting.ClockTime = 14
        Lighting.Brightness = 0.8
        local At = getOrCreate("Atmosphere", "SY_Atmo")
        At.Density = 0.65
        At.Haze = 4
        getOrCreate("BlurEffect", "SY_Blur").Size = 6
        getOrCreate("ColorCorrectionEffect", "SY_CC").Saturation = -0.5
        for _, v in pairs(Workspace:GetDescendants()) do 
            if v:IsA("BasePart") and v.Name ~= "Terrain" then rememberPart(v); v.Reflectance = 0.4 end 
        end
    elseif t == "Sunset" then
        Lighting.ClockTime = 17.6
        Lighting.Brightness = 2.5
        Lighting.ExposureCompensation = -0.25
        for _, v in pairs(Workspace:GetDescendants()) do 
            if v:IsA("BasePart") and v.Name ~= "Terrain" then rememberPart(v); v.Reflectance = 0.15 end 
        end
        Lighting.EnvironmentDiffuseScale = 0.5
        Lighting.EnvironmentSpecularScale = 1
        local At = getOrCreate("Atmosphere", "SY_Atmo")
        At.Density = 0.35
        At.Color = Color3.fromRGB(255, 110, 40)
        getOrCreate("BlurEffect", "SY_Blur").Size = 4
        local CC = getOrCreate("ColorCorrectionEffect", "SY_CC")
        CC.Saturation = 0.6
        CC.TintColor = Color3.fromRGB(255, 210, 170)
        getOrCreate("SunRaysEffect", "SY_SR").Intensity = 0.3
    elseif t == "Basic" then
        Lighting.ClockTime = 17.3
        Lighting.Brightness = 2.4
        for _, v in pairs(Workspace:GetDescendants()) do 
            if v:IsA("BasePart") and v.Name ~= "Terrain" then rememberPart(v); v.Reflectance = 0.12 end 
        end
        Lighting.EnvironmentDiffuseScale = 0.5
        Lighting.EnvironmentSpecularScale = 1
        Lighting.OutdoorAmbient = Color3.fromRGB(125, 135, 145)
        local At = getOrCreate("Atmosphere", "SY_Atmo")
        At.Density = 0.25
        At.Color = Color3.fromRGB(255, 170, 90)
        At.Decay = Color3.fromRGB(160, 190, 220)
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
    elseif t == "HD" then
        for _, v in pairs(Workspace:GetDescendants()) do
            if v:IsA("BasePart") then
                rememberPart(v)
                if v.Material == Enum.Material.Plastic or v.Material == Enum.Material.SmoothPlastic then v.Material = Enum.Material.Concrete
                elseif v.Material == Enum.Material.Grass then v.Material = Enum.Material.LeafyGrass end
                v.Reflectance = 0.05
            end
        end
        if texConn then texConn:Disconnect() end
        texConn = Workspace.DescendantAdded:Connect(function(p)
            if p:IsA("BasePart") then
                rememberPart(p)
                p.Material = Enum.Material.Concrete
                p.Reflectance = 0.05
            end
        end)
    end
end

local function updateFloor()
    local c = LocalPlayer.Character
    if not c then return end
    local r = c:FindFirstChild("HumanoidRootPart")
    if not r then return end
    local pr = RaycastParams.new()
    pr.FilterType = Enum.RaycastFilterType.Exclude
    pr.FilterDescendantsInstances = {c, Workspace:FindFirstChild("RoShade_Glass")}
    local res = Workspace:Raycast(r.Position, Vector3.new(0, -150, 0), pr)
    if res then
        mirrorY = res.Position.Y
        if basePart then
            if math.abs(r.Position.Y - mirrorY) > 35 then basePart.Transparency = 1 else basePart.Transparency = 0.95 end
        end
    elseif basePart then
        basePart.Transparency = 1
    end
end

local function isChar(p)
    local par = p.Parent
    while par and par ~= Workspace do
        if par:IsA("Model") and (par:FindFirstChildOfClass("Humanoid") or Players:GetPlayerFromCharacter(par) or Players:FindFirstChild(par.Name)) then return true end
        par = par.Parent
    end
    return false
end

local function wrapPart(p)
    if not p:IsA("BasePart") or p.Transparency >= 1 or p.Name == "RoShade_Glass" or p.Name == "SSR_Reflective_Layer" or p:FindFirstChild("SSR_Reflective_Layer") or p.Name == "Terrain" or isChar(p) then return end
    pcall(function()
        local oldA = p.Archivable
        p.Archivable = true
        local cl = p:Clone()
        p.Archivable = oldA
        for _, c in ipairs(cl:GetChildren()) do c:Destroy() end
        cl.Name = "SSR_Reflective_Layer"
        cl.Material = Enum.Material.Glass
        cl.Reflectance = 1
        cl.Transparency = 0.95
        cl.CanCollide = false
        cl.CanTouch = false
        cl.CanQuery = false
        cl.CastShadow = false
        if cl:IsA("MeshPart") then cl.TextureID = "" end
        cl.Size = p.Size + Vector3.new(0.015, 0.015, 0.015)
        cl.CFrame = p.CFrame
        cl.Parent = p
        wrap[p] = cl
    end)
end

local function applySSR(i)
    resetAll()
    isSSR = true
    local pr = skyPresets[i]
    local s = Lighting:FindFirstChild("SY_Sky")
    if pr.Skybox then
        if not s or not s:IsA("Sky") then
            if s then s:Destroy() end
            s = Instance.new("Sky")
            s.Name = "SY_Sky"
            s.Parent = Lighting
        end
        s.SkyboxBk = pr.Skybox.Bk 
        s.SkyboxDn = pr.Skybox.Dn 
        s.SkyboxFt = pr.Skybox.Ft 
        s.SkyboxLf = pr.Skybox.Lf 
        s.SkyboxRt = pr.Skybox.Rt 
        s.SkyboxUp = pr.Skybox.Up
    elseif s then
        s:Destroy()
    end
    Lighting.ClockTime = pr.Time
    Lighting.ExposureCompensation = pr.Exposure
    Lighting.Ambient = pr.Ambient
    Lighting.OutdoorAmbient = pr.OutdoorAmbient
    Lighting.GlobalShadows = true
    local d = pr.Name:find("Daylight")
    local Bl = getOrCreate("BloomEffect", "SY_Bloom")
    Bl.Intensity = d and 0.5 or 1.3
    Bl.Size = d and 15 or 26
    Bl.Threshold = 0.8
    local CC = getOrCreate("ColorCorrectionEffect", "SY_CC")
    CC.Contrast = d and 0.12 or 0.22
    CC.Saturation = d and 0.15 or 0.25
    CC.TintColor = Color3.fromRGB(255, 255, 255)
    local SR = getOrCreate("SunRaysEffect", "SY_SR")
    SR.Intensity = d and 0.1 or 0.25
    SR.Spread = 0.75
    local DOF = getOrCreate("DepthOfFieldEffect", "SY_DOF")
    DOF.FarIntensity = 0.15
    DOF.FocusDistance = 35
    DOF.InFocusRadius = 25
    DOF.NearIntensity = 0
    if not basePart or not basePart.Parent then
        basePart = Instance.new("Part")
        basePart.Name = "RoShade_Glass"
        basePart.Size = Vector3.new(1000, 0.1, 1000)
        basePart.Material = Enum.Material.Glass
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
        while isSSR do
            task.wait(1.5)
            local r = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
            if r then
                for p, c in pairs(wrap) do
                    if p and p.Parent then
                        if (p.Position - r.Position).Magnitude > 60 then 
                            pcall(function() c:Destroy() end) 
                            wrap[p] = nil 
                        end
                    else 
                        wrap[p] = nil 
                    end
                end
                local cnt = 0
                for _, ds in ipairs(Workspace:GetDescendants()) do
                    if not isSSR then break end
                    if ds:IsA("BasePart") and (ds.Position - r.Position).Magnitude <= 55 then wrapPart(ds) end
                    cnt = cnt + 1
                    if cnt % 150 == 0 then task.wait() end
                end
            end
        end
    end)
    wsConn = Workspace.DescendantAdded:Connect(function(p)
        if isSSR then 
            task.wait(0.5) 
            pcall(function() wrapPart(p) end) 
        end
    end)
end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = GUI_NAME
ScreenGui.ResetOnSpawn = false
ScreenGui.Parent = PlayerGui

local MainFrame = Instance.new("Frame")
MainFrame.Size = UDim2.new(0, 360, 0, 420)
MainFrame.Position = UDim2.new(0.5, -180, 0.5, -210)
MainFrame.BackgroundColor3 = Color3.fromRGB(18, 18, 22)
MainFrame.BorderSizePixel = 0
MainFrame.Active = true
MainFrame.ClipsDescendants = true
MainFrame.Parent = ScreenGui
Instance.new("UICorner", MainFrame).CornerRadius = UDim.new(0, 8)

local UIScale = Instance.new("UIScale")
UIScale.Parent = MainFrame

local TopBar = Instance.new("Frame")
TopBar.Size = UDim2.new(1, 0, 0, 35)
TopBar.BackgroundColor3 = Color3.fromRGB(25, 25, 30)
TopBar.Parent = MainFrame
Instance.new("UICorner", TopBar).CornerRadius = UDim.new(0, 8)

local TitleLabel = Instance.new("TextLabel")
TitleLabel.Size = UDim2.new(1, -112, 1, 0)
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

local MinimizeBtn = Instance.new("TextButton")
MinimizeBtn.Name = "MinimizeButton"
MinimizeBtn.Size = UDim2.new(0, 24, 0, 24)
MinimizeBtn.Position = UDim2.new(1, -60, 0, 5.5)
MinimizeBtn.BackgroundColor3 = Color3.fromRGB(48, 52, 64)
MinimizeBtn.Text = "−"
MinimizeBtn.TextColor3 = Color3.fromRGB(245, 245, 250)
MinimizeBtn.Font = Enum.Font.GothamBold
MinimizeBtn.TextSize = 17
MinimizeBtn.Parent = TopBar
Instance.new("UICorner", MinimizeBtn).CornerRadius = UDim.new(0, 6)

-- Floating bubble: hides the panel without stopping graphics effects.
local MiniBubble = Instance.new("TextButton")
MiniBubble.Name = "SYGraphicsBubble"
MiniBubble.Size = UDim2.fromOffset(50, 50)
MiniBubble.Position = UDim2.new(0, 18, 0.5, -25)
MiniBubble.BackgroundColor3 = Color3.fromRGB(20, 23, 31)
MiniBubble.Text = "SY"
MiniBubble.TextColor3 = Color3.fromRGB(120, 220, 255)
MiniBubble.Font = Enum.Font.GothamBlack
MiniBubble.TextSize = 15
MiniBubble.Visible = false
MiniBubble.Active = true
MiniBubble.AutoButtonColor = true
MiniBubble.Parent = ScreenGui
Instance.new("UICorner", MiniBubble).CornerRadius = UDim.new(1, 0)
local BubbleStroke = Instance.new("UIStroke")
BubbleStroke.Color = Color3.fromRGB(90, 190, 245)
BubbleStroke.Thickness = 2
BubbleStroke.Parent = MiniBubble
local BubbleAspect = Instance.new("UIAspectRatioConstraint")
BubbleAspect.AspectRatio = 1
BubbleAspect.Parent = MiniBubble

local TabBar = Instance.new("Frame")
TabBar.Size = UDim2.new(1, -20, 0, 35)
TabBar.Position = UDim2.new(0, 10, 0, 40)
TabBar.BackgroundTransparency = 1
TabBar.Parent = MainFrame
local TabLayout = Instance.new("UIListLayout", TabBar)
TabLayout.FillDirection = Enum.FillDirection.Horizontal
TabLayout.Padding = UDim.new(0, 5)

local Content = Instance.new("Frame")
Content.Size = UDim2.new(1, -20, 1, -85)
Content.Position = UDim2.new(0, 10, 0, 80)
Content.BackgroundTransparency = 1
Content.Parent = MainFrame

local function createTab(text, order)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(0.25, -4, 1, 0)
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

local tabPresets = createTab("Presets", 1)
local tabGraphics = createTab("Graphics", 2)
local tabUI = createTab("UI Settings", 3)
local tabUtility = createTab("Utility", 4)

local function createPage()
    local frame = Instance.new("ScrollingFrame")
    frame.Size = UDim2.new(1, 0, 1, 0)
    frame.BackgroundTransparency = 1
    frame.CanvasSize = UDim2.new(0, 0, 0, 0)
    frame.AutomaticCanvasSize = Enum.AutomaticSize.Y
    frame.ScrollBarThickness = 2
    frame.ScrollBarImageColor3 = Color3.fromRGB(255, 60, 60)
    frame.Visible = false
    frame.Parent = Content
    Instance.new("UIListLayout", frame).Padding = UDim.new(0, 6)
    return frame
end

local pagePresets = createPage()
local pageGraphics = createPage()
local pageUI = createPage()
local pageUtility = createPage()

local function createButton(parent, text, order, color)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, 0, 0, 32)
    btn.LayoutOrder = order
    btn.BackgroundColor3 = color or Color3.fromRGB(25, 25, 30)
    btn.Text = text
    btn.TextColor3 = Color3.fromRGB(240, 240, 240)
    btn.Font = Enum.Font.GothamSemibold
    btn.TextSize = 11
    btn.Parent = parent
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)
    local stroke = Instance.new("UIStroke", btn)
    stroke.Color = Color3.fromRGB(45, 45, 55)
    stroke.Thickness = 1
    btn.MouseEnter:Connect(function() TweenService:Create(btn, TweenInfo.new(0.2), {BackgroundColor3 = Color3.fromRGB(45, 45, 55)}):Play() end)
    btn.MouseLeave:Connect(function() TweenService:Create(btn, TweenInfo.new(0.2), {BackgroundColor3 = color or Color3.fromRGB(25, 25, 30)}):Play() end)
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
local btnGrass = createButton(pageGraphics, "Terrain 3D Grass: ON", 2)
local btnTerrainColor = createButton(pageGraphics, "Terrain Color: Brown", 3)
local btnSunRays = createButton(pageGraphics, "SunRays: ON", 4)
local btnDof = createButton(pageGraphics, "Depth of Field: OFF", 5)

local function createUIRow(parent, text, order, minValue, maxValue, step, initialValue, suffix)
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, 0, 0, 62)
    row.LayoutOrder = order
    row.BackgroundColor3 = Color3.fromRGB(25, 28, 36)
    row.Parent = parent
    Instance.new("UICorner", row).CornerRadius = UDim.new(0, 8)

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -76, 0, 22)
    lbl.Position = UDim2.fromOffset(10, 5)
    lbl.BackgroundTransparency = 1
    lbl.Text = text
    lbl.TextColor3 = Color3.fromRGB(220, 225, 235)
    lbl.Font = Enum.Font.GothamMedium
    lbl.TextSize = 11
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = row

    local value = Instance.new("TextLabel")
    value.Size = UDim2.fromOffset(62, 22)
    value.Position = UDim2.new(1, -72, 0, 5)
    value.BackgroundColor3 = Color3.fromRGB(39, 46, 60)
    value.TextColor3 = Color3.fromRGB(115, 205, 255)
    value.Font = Enum.Font.GothamSemibold
    value.TextSize = 10
    value.Parent = row
    Instance.new("UICorner", value).CornerRadius = UDim.new(0, 5)

    local track = Instance.new("TextButton")
    track.Name = "SliderTrack"
    track.Text = ""
    track.AutoButtonColor = false
    track.Size = UDim2.new(1, -20, 0, 8)
    track.Position = UDim2.fromOffset(10, 42)
    track.BackgroundColor3 = Color3.fromRGB(54, 61, 75)
    track.Parent = row
    Instance.new("UICorner", track).CornerRadius = UDim.new(1, 0)

    local fill = Instance.new("Frame")
    fill.Name = "Fill"
    fill.BorderSizePixel = 0
    fill.BackgroundColor3 = Color3.fromRGB(65, 165, 225)
    fill.Size = UDim2.new((initialValue-minValue)/(maxValue-minValue), 0, 1, 0)
    fill.Parent = track
    Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)

    local knob = Instance.new("Frame")
    knob.Name = "Knob"
    knob.AnchorPoint = Vector2.new(0.5, 0.5)
    knob.Size = UDim2.fromOffset(14, 14)
    knob.Position = UDim2.new((initialValue-minValue)/(maxValue-minValue), 0, 0.5, 0)
    knob.BackgroundColor3 = Color3.fromRGB(240, 245, 255)
    knob.Parent = track
    Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)

    local current = initialValue
    local function setValue(v)
        v = math.clamp(v, minValue, maxValue)
        v = minValue + math.floor(((v-minValue)/step) + 0.5) * step
        v = math.clamp(v, minValue, maxValue)
        current = v
        local alpha = (v-minValue)/(maxValue-minValue)
        fill.Size = UDim2.new(alpha, 0, 1, 0)
        knob.Position = UDim2.new(alpha, 0, 0.5, 0)
        value.Text = (step < 1 and string.format("%.1f", v) or tostring(math.floor(v + 0.5))) .. (suffix or "")
    end
    setValue(initialValue)

    local sliding = false
    local function updateFromX(x)
        local alpha = math.clamp((x-track.AbsolutePosition.X)/math.max(track.AbsoluteSize.X, 1), 0, 1)
        setValue(minValue + alpha*(maxValue-minValue))
    end
    track.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            sliding = true
            updateFromX(input.Position.X)
        end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if sliding and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            updateFromX(input.Position.X)
        end
    end)
    UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then sliding = false end
    end)
    return lbl, setValue, function() return current end
end

local lblScale, setScale, getScale = createUIRow(pageUI, "Skala Antarmuka", 1, 0.5, 2.0, 0.1, 1.0, "x")
local lblWidth, setWidth, getWidth = createUIRow(pageUI, "Lebar Panel", 2, 300, 900, 10, 360, " px")
local lblHeight, setHeight, getHeight = createUIRow(pageUI, "Tinggi Panel", 3, 200, 600, 10, 420, " px")
local lblTrans, setTrans, getTrans = createUIRow(pageUI, "Transparansi Panel", 4, 0, 1, 0.05, 0, "%")

local timeRow = Instance.new("Frame")
timeRow.Size = UDim2.new(1, 0, 0, 35)
timeRow.LayoutOrder = 1
timeRow.BackgroundTransparency = 1
timeRow.Parent = pageUtility
local timeInputBox = Instance.new("TextBox")
timeInputBox.Size = UDim2.new(0.6, -4, 1, 0)
timeInputBox.BackgroundColor3 = Color3.fromRGB(25, 25, 30)
timeInputBox.PlaceholderText = "Jam (cth: 22:00)"
timeInputBox.TextColor3 = Color3.fromRGB(255, 255, 255)
timeInputBox.Font = Enum.Font.Gotham
timeInputBox.TextSize = 11
timeInputBox.ClearTextOnFocus = false
timeInputBox.Parent = timeRow
Instance.new("UICorner", timeInputBox).CornerRadius = UDim.new(0, 6)
local setTimeBtn = Instance.new("TextButton")
setTimeBtn.Size = UDim2.new(0.4, -4, 1, 0)
setTimeBtn.Position = UDim2.new(0.6, 4, 0, 0)
setTimeBtn.BackgroundColor3 = Color3.fromRGB(50, 100, 200)
setTimeBtn.Text = "Set Jam"
setTimeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
setTimeBtn.Font = Enum.Font.GothamBold
setTimeBtn.TextSize = 11
setTimeBtn.Parent = timeRow
Instance.new("UICorner", setTimeBtn).CornerRadius = UDim.new(0, 6)
local btnFPS = createButton(pageUtility, "FPS Cap: Default", 2)
local lblFPS = Instance.new("TextLabel")
lblFPS.Size = UDim2.new(1, 0, 0, 25)
lblFPS.LayoutOrder = 3
lblFPS.BackgroundTransparency = 1
lblFPS.Text = "FPS: --"
lblFPS.TextColor3 = Color3.fromRGB(150, 255, 150)
lblFPS.Font = Enum.Font.GothamBold
lblFPS.TextSize = 12
lblFPS.Parent = pageUtility
local btnResetAll = createButton(pageUtility, "RESET ALL SHADERS", 4, Color3.fromRGB(180, 40, 40))

local function switchTab(page)
    pagePresets.Visible = false
    pageGraphics.Visible = false
    pageUI.Visible = false
    pageUtility.Visible = false
    page.Visible = true
end

tabPresets.MouseButton1Click:Connect(function() switchTab(pagePresets) end)
tabGraphics.MouseButton1Click:Connect(function() switchTab(pageGraphics) end)
tabUI.MouseButton1Click:Connect(function() switchTab(pageUI) end)
tabUtility.MouseButton1Click:Connect(function() switchTab(pageUtility) end)
switchTab(pagePresets)

btnRealistic.MouseButton1Click:Connect(function() applyP(Presets.Realistic) end)
btnUltraHD.MouseButton1Click:Connect(function() applyP(Presets.UltraHD) end)
btnCinematic.MouseButton1Click:Connect(function() applyP(Presets.Cinematic) end)
btnCyberRain.MouseButton1Click:Connect(function() applyRtx("Rain") end)
btnSoftSunset.MouseButton1Click:Connect(function() applyRtx("Sunset") end)
btnBasicRTX.MouseButton1Click:Connect(function() applyRtx("Basic") end)
btnSSR1.MouseButton1Click:Connect(function() applySSR(1) end)
btnSSR2.MouseButton1Click:Connect(function() applySSR(2) end)
btnSSR3.MouseButton1Click:Connect(function() applySSR(3) end)
btnSSR4.MouseButton1Click:Connect(function() applySSR(4) end)

btnHDTex.MouseButton1Click:Connect(function() applyRtx("HD") end)
btnGrass.MouseButton1Click:Connect(function()
    State.TerrainGrass = not State.TerrainGrass
    btnGrass.Text = "Terrain 3D Grass: " .. (State.TerrainGrass and "ON" or "OFF")
    if terrain then terrain.Decoration = State.TerrainGrass end
end)
btnTerrainColor.MouseButton1Click:Connect(function()
    State.TerrainColor = not State.TerrainColor
    btnTerrainColor.Text = "Terrain Color: " .. (State.TerrainColor and "Green" or "Brown")
    changeTerrainColor(State.TerrainColor)
end)
btnSunRays.MouseButton1Click:Connect(function()
    State.Sun = not State.Sun
    btnSunRays.Text = "SunRays: " .. (State.Sun and "ON" or "OFF")
    local s = Lighting:FindFirstChild("SY_SunRays") or Lighting:FindFirstChild("SY_SR")
    if s then s.Enabled = State.Sun end
end)
btnDof.MouseButton1Click:Connect(function()
    State.Dof = not State.Dof
    btnDof.Text = "Depth of Field: " .. (State.Dof and "ON" or "OFF")
    local d = Lighting:FindFirstChild("SY_DepthOfField") or Lighting:FindFirstChild("SY_DOF")
    if d then d.Enabled = State.Dof end
end)

setTimeBtn.MouseButton1Click:Connect(function()
    local p = parseClock(timeInputBox.Text)
    if p then
        State.CustomClock = p
        pcall(function() Lighting.ClockTime = p end)
        timeInputBox.Text = fmtClock(p)
    end
end)

local fCaps = { 60, 120, 240, 0 }
local fIdx = 2
btnFPS.MouseButton1Click:Connect(function()
    fIdx = (fIdx % #fCaps) + 1
    local c = fCaps[fIdx]
    setFPS(c)
    btnFPS.Text = "FPS Cap: " .. (c == 0 and "Uncapped" or tostring(c))
end)

btnResetAll.MouseButton1Click:Connect(function() resetAll() end)

local function refreshPanelSize()
    MainFrame.Size = UDim2.fromOffset(State.W, State.H)
    MainFrame.Position = UDim2.new(0.5, -State.W/2, 0.5, -State.H/2)
end

local function syncUISettings()
    State.Scale = getScale()
    State.W = getWidth()
    State.H = getHeight()
    State.Trans = getTrans()
    UIScale.Scale = State.Scale
    MainFrame.BackgroundTransparency = State.Trans
    refreshPanelSize()
end

-- Slider values are read live; update the panel when the user releases the slider.
for _, slider in ipairs({
    pageUI:FindFirstChildWhichIsA("Frame") and pageUI:FindFirstChild("SliderTrack", true),
}) do
    if slider then
        slider.InputEnded:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                syncUISettings()
            end
        end)
    end
end
for _, track in ipairs(pageUI:GetDescendants()) do
    if track.Name == "SliderTrack" then
        track.InputEnded:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then syncUISettings() end
        end)
    end
end

local bubbleDragging, bubbleDragStart, bubbleStartPos, bubbleMoved = false, nil, nil, false

local function minimizePanel()
    MainFrame.Visible = false
    MiniBubble.Visible = true
end

MinimizeBtn.MouseButton1Click:Connect(minimizePanel)
MiniBubble.MouseButton1Click:Connect(function()
    if bubbleMoved then bubbleMoved = false; return end
    MainFrame.Visible = true
    MiniBubble.Visible = false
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

-- Allow the minimized bubble to be repositioned on touch or mouse.
MiniBubble.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        bubbleDragging = true
        bubbleMoved = false
        bubbleDragStart = input.Position
        bubbleStartPos = MiniBubble.Position
    end
end)
UserInputService.InputChanged:Connect(function(input)
    if bubbleDragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local delta = input.Position - bubbleDragStart
        if delta.Magnitude > 8 then bubbleMoved = true end
        if bubbleMoved then
            MiniBubble.Position = UDim2.new(bubbleStartPos.X.Scale, bubbleStartPos.X.Offset + delta.X, bubbleStartPos.Y.Scale, bubbleStartPos.Y.Offset + delta.Y)
        end
    end
end)
UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        bubbleDragging = false
    end
end)

local frames = 0
local elapsed = 0
RunService.RenderStepped:Connect(function(dt)
    if ScreenGui.Parent then
        frames = frames + 1
        elapsed = elapsed + dt
        if elapsed >= 0.5 then
            lblFPS.Text = "FPS: " .. tostring(math.floor(frames / elapsed))
            frames = 0
            elapsed = 0
        end
    end
    if isSSR then
        updateFloor()
        local c = LocalPlayer.Character
        local r = c and c:FindFirstChild("HumanoidRootPart")
        if r and basePart then 
            basePart.Position = Vector3.new(r.Position.X, mirrorY + 0.1, r.Position.Z) 
        end
    end
end)
