local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

local GUI_NAME = "SYGraphicsGUI"
if PlayerGui:FindFirstChild(GUI_NAME) then
	PlayerGui[GUI_NAME]:Destroy()
end

local TEXTURE_TAG = "SY_DETAIL_TEXTURE"
local GRASS_TAG = "SY_GRASS_BLADE"
local MAX_TEXTURE_PARTS = 350
local MAX_GRASS_CLUSTERS = 45
local FAR_CULL_DISTANCE = 220

local Terrain = Workspace:FindFirstChildOfClass("Terrain")

local OriginalLighting = {
	Technology = Lighting.Technology,
	Brightness = Lighting.Brightness,
	ExposureCompensation = Lighting.ExposureCompensation,
	GlobalShadows = Lighting.GlobalShadows,
	ShadowSoftness = Lighting.ShadowSoftness,
	EnvironmentDiffuseScale = Lighting.EnvironmentDiffuseScale,
	EnvironmentSpecularScale = Lighting.EnvironmentSpecularScale,
	GeographicLatitude = Lighting.GeographicLatitude,
	Ambient = Lighting.Ambient,
	OutdoorAmbient = Lighting.OutdoorAmbient,
	ColorShift_Top = Lighting.ColorShift_Top,
	ColorShift_Bottom = Lighting.ColorShift_Bottom,
	ClockTime = Lighting.ClockTime
}

local OriginalTerrainDecoration = nil
if Terrain then
	pcall(function()
		OriginalTerrainDecoration = Terrain.Decoration
	end)
end

local HiddenFarParts = {}
local GrassFolder = nil

local function getOrCreate(parent, className, name)
	local obj = parent:FindFirstChild(name)
	if not obj or not obj:IsA(className) then
		if obj then obj:Destroy() end
		local created = Instance.new(className)
		created.Name = name
		created.Parent = parent
		obj = created
	end
	return obj
end

local Atmosphere = getOrCreate(Lighting, "Atmosphere", "SY_Atmosphere")
local Bloom = getOrCreate(Lighting, "BloomEffect", "SY_Bloom")
local ColorCorrection = getOrCreate(Lighting, "ColorCorrectionEffect", "SY_ColorCorrection")
local SunRays = getOrCreate(Lighting, "SunRaysEffect", "SY_SunRays")
local DepthOfField = getOrCreate(Lighting, "DepthOfFieldEffect", "SY_DepthOfField")

local FairHDByPeriod = {
	Dawn = {
		Brightness = 2.40,
		Exposure = 0.02,
		Shadows = true,
		ShadowSoftness = 0.20,
		EnvDiffuse = 1.0,
		EnvSpecular = 1.0,
		GeographicLatitude = 24,
		Ambient = Color3.fromRGB(46, 48, 56),
		OutdoorAmbient = Color3.fromRGB(80, 84, 98),
		ColorShift_Top = Color3.fromRGB(255, 230, 206),
		ColorShift_Bottom = Color3.fromRGB(44, 46, 54),

		AtmoDensity = 0.09,
		AtmoOffset = 0.08,
		AtmoGlare = 0.10,
		AtmoHaze = 0.30,
		AtmoColor = Color3.fromRGB(210, 214, 224),
		AtmoDecay = Color3.fromRGB(102, 112, 138),

		BloomIntensity = 0.22,
		BloomSize = 18,
		BloomThreshold = 1.20,
		Contrast = 0.20,
		Saturation = 0.10,
		TintColor = Color3.fromRGB(255, 246, 238),
		SunRaysIntensity = 0.05,
		SunRaysSpread = 0.65,
		DofEnabled = false
	},
	Day = {
		Brightness = 2.55,
		Exposure = 0.0,
		Shadows = true,
		ShadowSoftness = 0.16,
		EnvDiffuse = 1.0,
		EnvSpecular = 1.0,
		GeographicLatitude = 25,
		Ambient = Color3.fromRGB(46, 50, 60),
		OutdoorAmbient = Color3.fromRGB(78, 88, 104),
		ColorShift_Top = Color3.fromRGB(255, 248, 236),
		ColorShift_Bottom = Color3.fromRGB(46, 50, 58),

		AtmoDensity = 0.07,
		AtmoOffset = 0.06,
		AtmoGlare = 0.06,
		AtmoHaze = 0.20,
		AtmoColor = Color3.fromRGB(178, 208, 242),
		AtmoDecay = Color3.fromRGB(86, 118, 162),

		BloomIntensity = 0.18,
		BloomSize = 16,
		BloomThreshold = 1.28,
		Contrast = 0.22,
		Saturation = 0.11,
		TintColor = Color3.fromRGB(255, 250, 244),
		SunRaysIntensity = 0.04,
		SunRaysSpread = 0.60,
		DofEnabled = false
	},
	Sunset = {
		Brightness = 2.50,
		Exposure = 0.02,
		Shadows = true,
		ShadowSoftness = 0.20,
		EnvDiffuse = 1.0,
		EnvSpecular = 1.0,
		GeographicLatitude = 20,
		Ambient = Color3.fromRGB(52, 46, 44),
		OutdoorAmbient = Color3.fromRGB(88, 76, 68),
		ColorShift_Top = Color3.fromRGB(255, 222, 184),
		ColorShift_Bottom = Color3.fromRGB(50, 44, 42),

		AtmoDensity = 0.11,
		AtmoOffset = 0.10,
		AtmoGlare = 0.14,
		AtmoHaze = 0.42,
		AtmoColor = Color3.fromRGB(224, 196, 170),
		AtmoDecay = Color3.fromRGB(108, 98, 114),

		BloomIntensity = 0.24,
		BloomSize = 20,
		BloomThreshold = 1.18,
		Contrast = 0.21,
		Saturation = 0.11,
		TintColor = Color3.fromRGB(255, 238, 218),
		SunRaysIntensity = 0.06,
		SunRaysSpread = 0.70,
		DofEnabled = false
	},
	Night = {
		Brightness = 2.05,
		Exposure = 0.05,
		Shadows = true,
		ShadowSoftness = 0.22,
		EnvDiffuse = 1.0,
		EnvSpecular = 1.0,
		GeographicLatitude = 22,
		Ambient = Color3.fromRGB(30, 35, 50),
		OutdoorAmbient = Color3.fromRGB(46, 54, 76),
		ColorShift_Top = Color3.fromRGB(165, 190, 232),
		ColorShift_Bottom = Color3.fromRGB(26, 30, 42),

		AtmoDensity = 0.09,
		AtmoOffset = 0.06,
		AtmoGlare = 0.09,
		AtmoHaze = 0.30,
		AtmoColor = Color3.fromRGB(88, 112, 152),
		AtmoDecay = Color3.fromRGB(38, 50, 76),

		BloomIntensity = 0.32,
		BloomSize = 20,
		BloomThreshold = 1.04,
		Contrast = 0.21,
		Saturation = 0.10,
		TintColor = Color3.fromRGB(234, 242, 255),
		SunRaysIntensity = 0.03,
		SunRaysSpread = 0.55,
		DofEnabled = false
	}
}

local Modes = {
	ClearDay = {
		Label = "ClearDay",
		ClockTime = 14.5,
		DofEnabled = false
	},
	EqualHD = {
		Label = "Equal HD",
		ClockTime = 21.5,
		DofEnabled = false
	},
	CrispHD = {
		Label = "Crisp HD",
		ClockTime = 16.0,
		DofEnabled = false
	}
}

local TargetMaterials = {
	[Enum.Material.Asphalt] = true,
	[Enum.Material.Brick] = true,
	[Enum.Material.Concrete] = true,
	[Enum.Material.Wood] = true,
	[Enum.Material.WoodPlanks] = true,
	[Enum.Material.Slate] = true,
	[Enum.Material.Cobblestone] = true,
	[Enum.Material.Ground] = true,
	[Enum.Material.Grass] = true,
	[Enum.Material.Mud] = true,
	[Enum.Material.Sand] = true,
	[Enum.Material.Rock] = true,
	[Enum.Material.LeafyGrass] = true
}

local State = {
	HDEnabled = false,
	ActiveMode = "ClearDay",
	GrassEnabled = false,
	SunRaysEnabled = true,
	DofEnabled = false,
	TextureEnabled = false,
	FarCullEnabled = false,
	FPSEnabled = false,
	FPSCap = 120,
	ClockTime = 14.5,
	CustomClockTime = nil,

	UIScale = 1.0,
	UIWidth = 320,
	UIHeight = 560,
	UITransparency = 0.0,
	UIPosX = 24,
	UIPosY = 24
}

local function setFPS(cap)
	local fn = rawget(_G, "setfpscap") or (type(setfpscap) == "function" and setfpscap)
	if type(fn) == "function" then
		pcall(fn, cap)
	end
end

local function parseClockInput(text)
	if type(text) ~= "string" then return nil end
	local trimmed = text:match("^%s*(.-)%s*$")
	if trimmed == "" then return nil end

	local hhStr, mmStr = trimmed:match("^(%d%d?):(%d%d?)$")
	if hhStr and mmStr then
		local hh = tonumber(hhStr)
		local mm = tonumber(mmStr)
		if hh and mm and hh >= 0 and hh <= 24 and mm >= 0 and mm < 60 then
			if hh == 24 and mm > 0 then
				return nil
			end
			return hh + (mm / 60)
		end
		return nil
	end

	local num = tonumber(trimmed)
	if num and num >= 0 and num <= 24 then
		return num
	end

	return nil
end

local function formatClock(t)
	local hh = math.floor(t) % 24
	local mm = math.floor((t - math.floor(t)) * 60)
	return string.format("%02d:%02d", hh, mm)
end

local function getTimePeriodName(t)
	local h = t % 24
	if h >= 19.0 or h < 5.0 then
		return "Night"
	elseif h < 10.0 then
		return "Dawn"
	elseif h < 16.0 then
		return "Day"
	else
		return "Sunset"
	end
end

local function buildFairConfig(modeName, clockValue)
	local period = getTimePeriodName(clockValue)
	local base = FairHDByPeriod[period] or FairHDByPeriod.Day
	local cfg = {}
	for k, v in pairs(base) do
		cfg[k] = v
	end

	if modeName == "ClearDay" then
		cfg.AtmoDensity = math.max(0.05, cfg.AtmoDensity - 0.02)
		cfg.AtmoHaze = math.max(0.15, cfg.AtmoHaze - 0.08)
		cfg.Contrast = cfg.Contrast + 0.02
	elseif modeName == "CrispHD" then
		cfg.Brightness = math.max(1.85, cfg.Brightness - 0.12)
		cfg.Exposure = cfg.Exposure - 0.02
		cfg.Contrast = cfg.Contrast + 0.05
		cfg.AtmoDensity = math.max(0.05, cfg.AtmoDensity - 0.03)
		cfg.AtmoGlare = math.max(0.05, cfg.AtmoGlare - 0.03)
		cfg.AtmoHaze = math.max(0.15, cfg.AtmoHaze - 0.10)
		cfg.BloomIntensity = math.max(0.15, cfg.BloomIntensity - 0.05)
		cfg.BloomThreshold = math.max(1.10, cfg.BloomThreshold + 0.06)
	end

	return cfg
end

local function clearGrassBlades()
	if GrassFolder then
		pcall(function() GrassFolder:Destroy() end)
		GrassFolder = nil
	end
	if Terrain and OriginalTerrainDecoration ~= nil then
		pcall(function() Terrain.Decoration = OriginalTerrainDecoration end)
	end
end

local function updateGrassBlades()
	if not State.HDEnabled or not State.GrassEnabled then
		clearGrassBlades()
		return
	end

	if Terrain then
		pcall(function() Terrain.Decoration = true end)
	end

	local char = LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then return end

	if not GrassFolder or not GrassFolder.Parent then
		GrassFolder = Instance.new("Folder")
		GrassFolder.Name = GRASS_TAG
		GrassFolder.Parent = Workspace
	end

	pcall(function() GrassFolder:ClearAllChildren() end)

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	local ignoreList = { GrassFolder }
	if char then table.insert(ignoreList, char) end
	rayParams.FilterDescendantsInstances = ignoreList

	for i = 1, MAX_GRASS_CLUSTERS do
		local angle = (i / MAX_GRASS_CLUSTERS) * math.pi * 2 + (i * 0.45)
		local radius = 5 + ((i * 7) % 24)
		local ox = root.Position.X + math.cos(angle) * radius
		local oz = root.Position.Z + math.sin(angle) * radius
		local oy = root.Position.Y + 12

		local result = Workspace:Raycast(Vector3.new(ox, oy, oz), Vector3.new(0, -30, 0), rayParams)
		if result and result.Material ~= Enum.Material.Asphalt and result.Material ~= Enum.Material.Pavement then
			local blade = Instance.new("Part")
			blade.Name = GRASS_TAG
			blade.Size = Vector3.new(0.14, 0.75 + ((i % 4) * 0.18), 0.14)
			blade.Anchored = true
			blade.CanCollide = false
			blade.CanTouch = false
			blade.CanQuery = false
			blade.CastShadow = false
			blade.Material = Enum.Material.Grass
			blade.Color = Color3.fromRGB(98, 122, 54)
			blade.CFrame = CFrame.new(result.Position + Vector3.new(0, blade.Size.Y * 0.42, 0))
				* CFrame.Angles(math.rad((i % 3 - 1) * 8), angle, math.rad(((i + 1) % 3 - 1) * 8))
			blade.Parent = GrassFolder
		end
	end
end

local function restoreFarParts()
	for part, origTransparency in pairs(HiddenFarParts) do
		if part and part.Parent then
			pcall(function()
				part.LocalTransparencyModifier = 0
				part.Transparency = origTransparency
			end)
		end
	end
	table.clear(HiddenFarParts)
end

local function isCrossFoliageCandidate(part)
	if not part:IsA("BasePart") or part:IsA("Terrain") then return false end
	if not part.Anchored then return false end
	local s = part.Size
	local maxDim = math.max(s.X, s.Y, s.Z)
	local minDim = math.min(s.X, s.Y, s.Z)
	if maxDim > 35 or maxDim < 2 then return false end
	if minDim > 1.2 then return false end

	local n = string.lower(part.Name)
	if string.find(n, "corn") or string.find(n, "jagung") or string.find(n, "plant") or string.find(n, "foliage") or string.find(n, "grass") or string.find(n, "bush") or string.find(n, "tree") then
		return true
	end

	for _, child in ipairs(part:GetChildren()) do
		if child:IsA("Texture") or child:IsA("Decal") then
			return true
		end
	end
	return false
end

local function updateFarCull()
	local cam = Workspace.CurrentCamera
	if not cam or not State.HDEnabled or not State.FarCullEnabled then
		restoreFarParts()
		return
	end

	local camPos = cam.CFrame.Position
	for part, origTransparency in pairs(HiddenFarParts) do
		if not part or not part.Parent then
			HiddenFarParts[part] = nil
		else
			local dist = (part.Position - camPos).Magnitude
			if dist < FAR_CULL_DISTANCE then
				pcall(function()
					part.Transparency = origTransparency
					part.LocalTransparencyModifier = 0
				end)
				HiddenFarParts[part] = nil
			end
		end
	end

	for _, obj in ipairs(Workspace:GetDescendants()) do
		if isCrossFoliageCandidate(obj) and HiddenFarParts[obj] == nil then
			local dist = (obj.Position - camPos).Magnitude
			if dist >= FAR_CULL_DISTANCE then
				HiddenFarParts[obj] = obj.Transparency
				pcall(function()
					obj.Transparency = 1
				end)
			end
		end
	end
end

local function clearDetailTextures()
	for _, desc in ipairs(Workspace:GetDescendants()) do
		if desc:IsA("Texture") and desc.Name == TEXTURE_TAG then
			pcall(function()
				desc:Destroy()
			end)
		end
	end
end

local function hasExistingSurfaceDetail(part)
	for _, child in ipairs(part:GetChildren()) do
		if child:IsA("Texture") or child:IsA("Decal") or child:IsA("SurfaceAppearance") then
			return true
		end
	end
	return false
end

local function applyDetailTextures()
	clearDetailTextures()
	local count = 0
	local faces = {
		Enum.NormalId.Top,
		Enum.NormalId.Bottom,
		Enum.NormalId.Left,
		Enum.NormalId.Right,
		Enum.NormalId.Front,
		Enum.NormalId.Back
	}

	for _, obj in ipairs(Workspace:GetDescendants()) do
		if count >= MAX_TEXTURE_PARTS then
			break
		end
		if obj:IsA("BasePart") and not obj:IsA("Terrain") then
			local largestAxis = math.max(obj.Size.X, obj.Size.Y, obj.Size.Z)
			if largestAxis >= 3 and TargetMaterials[obj.Material] and not hasExistingSurfaceDetail(obj) then
				local ok = pcall(function()
					for _, face in ipairs(faces) do
						local tex = Instance.new("Texture")
						tex.Name = TEXTURE_TAG
						tex.Face = face
						tex.StudsPerTileU = 6
						tex.StudsPerTileV = 6
						tex.Transparency = 0.88
						tex.Color3 = Color3.fromRGB(235, 235, 240)
						tex.Parent = obj
					end
				end)
				if ok then
					count += 1
				end
			end
		end
	end
end

local function syncTextureState()
	if State.HDEnabled and State.TextureEnabled then
		applyDetailTextures()
	else
		clearDetailTextures()
	end
end

local function applyGraphicsConfig(cfg)
	pcall(function()
		Lighting.GlobalShadows = cfg.Shadows
		Lighting.Brightness = cfg.Brightness
		Lighting.ExposureCompensation = cfg.Exposure
		Lighting.EnvironmentDiffuseScale = cfg.EnvDiffuse
		Lighting.EnvironmentSpecularScale = cfg.EnvSpecular
		Lighting.ClockTime = State.ClockTime

		if cfg.GeographicLatitude then
			Lighting.GeographicLatitude = cfg.GeographicLatitude
		end
		if cfg.Ambient then
			Lighting.Ambient = cfg.Ambient
		end
		if cfg.OutdoorAmbient then
			Lighting.OutdoorAmbient = cfg.OutdoorAmbient
		end
		if cfg.ColorShift_Top then
			Lighting.ColorShift_Top = cfg.ColorShift_Top
		end
		if cfg.ColorShift_Bottom then
			Lighting.ColorShift_Bottom = cfg.ColorShift_Bottom
		end
		if typeof(Lighting.ShadowSoftness) == "number" and cfg.ShadowSoftness then
			Lighting.ShadowSoftness = cfg.ShadowSoftness
		end
	end)

	pcall(function()
		Atmosphere.Density = cfg.AtmoDensity
		Atmosphere.Offset = cfg.AtmoOffset
		Atmosphere.Glare = cfg.AtmoGlare
		Atmosphere.Haze = cfg.AtmoHaze
		Atmosphere.Color = cfg.AtmoColor
		Atmosphere.Decay = cfg.AtmoDecay
	end)

	pcall(function()
		Bloom.Enabled = true
		Bloom.Intensity = cfg.BloomIntensity
		Bloom.Size = cfg.BloomSize
		Bloom.Threshold = cfg.BloomThreshold
	end)

	pcall(function()
		ColorCorrection.Enabled = true
		ColorCorrection.Contrast = cfg.Contrast
		ColorCorrection.Saturation = cfg.Saturation
		ColorCorrection.TintColor = cfg.TintColor
	end)

	pcall(function()
		SunRays.Enabled = State.SunRaysEnabled
		SunRays.Intensity = cfg.SunRaysIntensity
		SunRays.Spread = cfg.SunRaysSpread
	end)

	pcall(function()
		DepthOfField.Enabled = State.DofEnabled
		DepthOfField.FocusDistance = 40
		DepthOfField.InFocusRadius = 28
		DepthOfField.NearIntensity = 0.18
		DepthOfField.FarIntensity = 0.35
	end)

	syncTextureState()
	updateFarCull()
	updateGrassBlades()
end

local function disableHD()
	State.HDEnabled = false
	pcall(function()
		Lighting.Brightness = OriginalLighting.Brightness
		Lighting.ExposureCompensation = OriginalLighting.ExposureCompensation
		Lighting.GlobalShadows = OriginalLighting.GlobalShadows
		Lighting.EnvironmentDiffuseScale = OriginalLighting.EnvironmentDiffuseScale
		Lighting.EnvironmentSpecularScale = OriginalLighting.EnvironmentSpecularScale
		Lighting.GeographicLatitude = OriginalLighting.GeographicLatitude
		Lighting.Ambient = OriginalLighting.Ambient
		Lighting.OutdoorAmbient = OriginalLighting.OutdoorAmbient
		Lighting.ColorShift_Top = OriginalLighting.ColorShift_Top
		Lighting.ColorShift_Bottom = OriginalLighting.ColorShift_Bottom
		Lighting.ClockTime = OriginalLighting.ClockTime
		if typeof(OriginalLighting.ShadowSoftness) == "number" then
			Lighting.ShadowSoftness = OriginalLighting.ShadowSoftness
		end
	end)
	Atmosphere.Density = 0
	Bloom.Enabled = false
	ColorCorrection.Enabled = false
	SunRays.Enabled = false
	DepthOfField.Enabled = false
	clearDetailTextures()
	restoreFarParts()
	clearGrassBlades()
end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = GUI_NAME
ScreenGui.ResetOnSpawn = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = PlayerGui

local MainFrame = Instance.new("Frame")
MainFrame.Name = "MainFrame"
MainFrame.Size = UDim2.fromOffset(State.UIWidth, State.UIHeight)
MainFrame.Position = UDim2.fromOffset(State.UIPosX, State.UIPosY)
MainFrame.BackgroundColor3 = Color3.fromRGB(18, 18, 22)
MainFrame.BorderSizePixel = 0
MainFrame.Active = true
MainFrame.Draggable = true
MainFrame.Parent = ScreenGui

local MainUIScale = Instance.new("UIScale")
MainUIScale.Scale = State.UIScale
MainUIScale.Parent = MainFrame

local MainCorner = Instance.new("UICorner")
MainCorner.CornerRadius = UDim.new(0, 10)
MainCorner.Parent = MainFrame

local MainStroke = Instance.new("UIStroke")
MainStroke.Color = Color3.fromRGB(65, 65, 82)
MainStroke.Thickness = 1.5
MainStroke.Parent = MainFrame

local TopBar = Instance.new("Frame")
TopBar.Size = UDim2.new(1, 0, 0, 38)
TopBar.BackgroundColor3 = Color3.fromRGB(26, 26, 33)
TopBar.BorderSizePixel = 0
TopBar.Parent = MainFrame

local TopCorner = Instance.new("UICorner")
TopCorner.CornerRadius = UDim.new(0, 10)
TopCorner.Parent = TopBar

local TitleLabel = Instance.new("TextLabel")
TitleLabel.Size = UDim2.new(1, -80, 1, 0)
TitleLabel.Position = UDim2.fromOffset(12, 0)
TitleLabel.BackgroundTransparency = 1
TitleLabel.Text = "SYGRAPHICS ALL-TIME HD"
TitleLabel.TextColor3 = Color3.fromRGB(240, 242, 255)
TitleLabel.TextSize = 14
TitleLabel.Font = Enum.Font.GothamBold
TitleLabel.TextXAlignment = Enum.TextXAlignment.Left
TitleLabel.Parent = TopBar

local MinimizeBtn = Instance.new("TextButton")
MinimizeBtn.Size = UDim2.fromOffset(28, 24)
MinimizeBtn.Position = UDim2.new(1, -64, 0.5, -12)
MinimizeBtn.BackgroundColor3 = Color3.fromRGB(45, 45, 58)
MinimizeBtn.Text = "-"
MinimizeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
MinimizeBtn.TextSize = 16
MinimizeBtn.Font = Enum.Font.GothamBold
MinimizeBtn.Parent = TopBar

local MinCorner = Instance.new("UICorner")
MinCorner.CornerRadius = UDim.new(0, 6)
MinCorner.Parent = MinimizeBtn

local CloseBtn = Instance.new("TextButton")
CloseBtn.Size = UDim2.fromOffset(28, 24)
CloseBtn.Position = UDim2.new(1, -32, 0.5, -12)
CloseBtn.BackgroundColor3 = Color3.fromRGB(165, 45, 55)
CloseBtn.Text = "X"
CloseBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
CloseBtn.TextSize = 13
CloseBtn.Font = Enum.Font.GothamBold
CloseBtn.Parent = TopBar

local CloseCorner = Instance.new("UICorner")
CloseCorner.CornerRadius = UDim.new(0, 6)
CloseCorner.Parent = CloseBtn

local MiniToggle = Instance.new("TextButton")
MiniToggle.Size = UDim2.fromOffset(115, 32)
MiniToggle.Position = UDim2.new(0, 16, 0.5, -16)
MiniToggle.BackgroundColor3 = Color3.fromRGB(24, 24, 30)
MiniToggle.Text = "Open HD UI"
MiniToggle.TextColor3 = Color3.fromRGB(120, 220, 255)
MiniToggle.TextSize = 13
MiniToggle.Font = Enum.Font.GothamBold
MiniToggle.Visible = false
MiniToggle.Active = true
MiniToggle.Draggable = true
MiniToggle.Parent = ScreenGui

local MiniUIScale = Instance.new("UIScale")
MiniUIScale.Scale = State.UIScale
MiniUIScale.Parent = MiniToggle

local MiniCorner = Instance.new("UICorner")
MiniCorner.CornerRadius = UDim.new(0, 8)
MiniCorner.Parent = MiniToggle

local MiniStroke = Instance.new("UIStroke")
MiniStroke.Color = Color3.fromRGB(120, 220, 255)
MiniStroke.Thickness = 1.2
MiniStroke.Parent = MiniToggle

local Body = Instance.new("ScrollingFrame")
Body.Size = UDim2.new(1, -24, 1, -50)
Body.Position = UDim2.fromOffset(12, 44)
Body.BackgroundTransparency = 1
Body.BorderSizePixel = 0
Body.ScrollBarThickness = 4
Body.CanvasSize = UDim2.new(0, 0, 0, 0)
Body.AutomaticCanvasSize = Enum.AutomaticSize.Y
Body.Parent = MainFrame

local Layout = Instance.new("UIListLayout")
Layout.Padding = UDim.new(0, 7)
Layout.SortOrder = Enum.SortOrder.LayoutOrder
Layout.Parent = Body

local styledButtons = {}
local styledInputs = {}

local function makeButton(text, order, bgColor)
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1, 0, 0, 32)
	btn.LayoutOrder = order
	btn.BackgroundColor3 = bgColor or Color3.fromRGB(34, 34, 44)
	btn.Text = text
	btn.TextColor3 = Color3.fromRGB(245, 245, 250)
	btn.TextSize = 13
	btn.Font = Enum.Font.GothamSemibold
	btn.Parent = Body

	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 7)
	c.Parent = btn

	table.insert(styledButtons, { btn = btn, baseColor = bgColor or Color3.fromRGB(34, 34, 44) })
	return btn
end

local ToggleHDBtn = makeButton("HD Graphics: OFF", 1, Color3.fromRGB(45, 110, 220))

local PresetRow = Instance.new("Frame")
PresetRow.Size = UDim2.new(1, 0, 0, 30)
PresetRow.LayoutOrder = 2
PresetRow.BackgroundTransparency = 1
PresetRow.Parent = Body

local PresetLayout = Instance.new("UIListLayout")
PresetLayout.FillDirection = Enum.FillDirection.Horizontal
PresetLayout.Padding = UDim.new(0, 5)
PresetLayout.Parent = PresetRow

local modeList = {
	{ key = "ClearDay", label = "ClearDay" },
	{ key = "EqualHD", label = "Equal HD" },
	{ key = "CrispHD", label = "Crisp HD" }
}
local modeButtons = {}

local GrassBtn = makeButton("Grass Blades: OFF", 3)
local FarCullBtn = makeButton("Far Cull: OFF", 4)
local TextureBtn = makeButton("Texture Detail: OFF", 5)
local SunRaysBtn = makeButton("SunRays: ON", 6)
local DofBtn = makeButton("Depth Of Field: OFF", 7)
local TimeBtn = makeButton("Time of Day: " .. formatClock(State.ClockTime), 8)

local TimeInputRow = Instance.new("Frame")
TimeInputRow.Size = UDim2.new(1, 0, 0, 30)
TimeInputRow.LayoutOrder = 9
TimeInputRow.BackgroundTransparency = 1
TimeInputRow.Parent = Body

local TimeInputBox = Instance.new("TextBox")
TimeInputBox.Size = UDim2.new(0.7, -4, 1, 0)
TimeInputBox.Position = UDim2.new(0, 0, 0, 0)
TimeInputBox.BackgroundColor3 = Color3.fromRGB(28, 28, 36)
TimeInputBox.PlaceholderText = "Jam (cth: 22:00 / 14:30)"
TimeInputBox.PlaceholderColor3 = Color3.fromRGB(130, 136, 154)
TimeInputBox.Text = ""
TimeInputBox.TextColor3 = Color3.fromRGB(255, 255, 255)
TimeInputBox.TextSize = 12
TimeInputBox.Font = Enum.Font.Gotham
TimeInputBox.ClearTextOnFocus = false
TimeInputBox.Parent = TimeInputRow

local TimeInputCorner = Instance.new("UICorner")
TimeInputCorner.CornerRadius = UDim.new(0, 6)
TimeInputCorner.Parent = TimeInputBox

local TimeInputStroke = Instance.new("UIStroke")
TimeInputStroke.Color = Color3.fromRGB(58, 58, 74)
TimeInputStroke.Thickness = 1
TimeInputStroke.Parent = TimeInputBox

table.insert(styledInputs, TimeInputBox)

local SetTimeBtn = Instance.new("TextButton")
SetTimeBtn.Size = UDim2.new(0.3, -2, 1, 0)
SetTimeBtn.Position = UDim2.new(0.7, 2, 0, 0)
SetTimeBtn.BackgroundColor3 = Color3.fromRGB(55, 95, 175)
SetTimeBtn.Text = "Set Jam"
SetTimeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
SetTimeBtn.TextSize = 12
SetTimeBtn.Font = Enum.Font.GothamBold
SetTimeBtn.Parent = TimeInputRow

local SetTimeCorner = Instance.new("UICorner")
SetTimeCorner.CornerRadius = UDim.new(0, 6)
SetTimeCorner.Parent = SetTimeBtn

table.insert(styledButtons, { btn = SetTimeBtn, baseColor = Color3.fromRGB(55, 95, 175) })

local FPSBtn = makeButton("FPS Cap: Default", 10)

local ScaleRow = Instance.new("Frame")
ScaleRow.Size = UDim2.new(1, 0, 0, 30)
ScaleRow.LayoutOrder = 11
ScaleRow.BackgroundTransparency = 1
ScaleRow.Parent = Body

local ScaleMinusBtn = Instance.new("TextButton")
ScaleMinusBtn.Size = UDim2.new(0.22, -2, 1, 0)
ScaleMinusBtn.Position = UDim2.new(0, 0, 0, 0)
ScaleMinusBtn.BackgroundColor3 = Color3.fromRGB(40, 40, 52)
ScaleMinusBtn.Text = "Scale -"
ScaleMinusBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
ScaleMinusBtn.TextSize = 12
ScaleMinusBtn.Font = Enum.Font.GothamBold
ScaleMinusBtn.Parent = ScaleRow

local ScaleMinusCorner = Instance.new("UICorner")
ScaleMinusCorner.CornerRadius = UDim.new(0, 6)
ScaleMinusCorner.Parent = ScaleMinusBtn
table.insert(styledButtons, { btn = ScaleMinusBtn, baseColor = Color3.fromRGB(40, 40, 52) })

local ScaleLabel = Instance.new("TextLabel")
ScaleLabel.Size = UDim2.new(0.56, -4, 1, 0)
ScaleLabel.Position = UDim2.new(0.22, 2, 0, 0)
ScaleLabel.BackgroundColor3 = Color3.fromRGB(26, 26, 34)
ScaleLabel.Text = "Scale: 100%"
ScaleLabel.TextColor3 = Color3.fromRGB(215, 222, 240)
ScaleLabel.TextSize = 12
ScaleLabel.Font = Enum.Font.GothamSemibold
ScaleLabel.Parent = ScaleRow

local ScaleLabelCorner = Instance.new("UICorner")
ScaleLabelCorner.CornerRadius = UDim.new(0, 6)
ScaleLabelCorner.Parent = ScaleLabel

local ScalePlusBtn = Instance.new("TextButton")
ScalePlusBtn.Size = UDim2.new(0.22, -2, 1, 0)
ScalePlusBtn.Position = UDim2.new(0.78, 2, 0, 0)
ScalePlusBtn.BackgroundColor3 = Color3.fromRGB(40, 40, 52)
ScalePlusBtn.Text = "Scale +"
ScalePlusBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
ScalePlusBtn.TextSize = 12
ScalePlusBtn.Font = Enum.Font.GothamBold
ScalePlusBtn.Parent = ScaleRow

local ScalePlusCorner = Instance.new("UICorner")
ScalePlusCorner.CornerRadius = UDim.new(0, 6)
ScalePlusCorner.Parent = ScalePlusBtn
table.insert(styledButtons, { btn = ScalePlusBtn, baseColor = Color3.fromRGB(40, 40, 52) })

local SizeRow = Instance.new("Frame")
SizeRow.Size = UDim2.new(1, 0, 0, 30)
SizeRow.LayoutOrder = 12
SizeRow.BackgroundTransparency = 1
SizeRow.Parent = Body

local WidthBox = Instance.new("TextBox")
WidthBox.Size = UDim2.new(0.36, -3, 1, 0)
WidthBox.Position = UDim2.new(0, 0, 0, 0)
WidthBox.BackgroundColor3 = Color3.fromRGB(28, 28, 36)
WidthBox.PlaceholderText = "Lebar"
WidthBox.PlaceholderColor3 = Color3.fromRGB(130, 136, 154)
WidthBox.Text = tostring(State.UIWidth)
WidthBox.TextColor3 = Color3.fromRGB(255, 255, 255)
WidthBox.TextSize = 12
WidthBox.Font = Enum.Font.Gotham
WidthBox.ClearTextOnFocus = false
WidthBox.Parent = SizeRow

local WidthCorner = Instance.new("UICorner")
WidthCorner.CornerRadius = UDim.new(0, 6)
WidthCorner.Parent = WidthBox
table.insert(styledInputs, WidthBox)

local HeightBox = Instance.new("TextBox")
HeightBox.Size = UDim2.new(0.36, -3, 1, 0)
HeightBox.Position = UDim2.new(0.36, 1, 0, 0)
HeightBox.BackgroundColor3 = Color3.fromRGB(28, 28, 36)
HeightBox.PlaceholderText = "Tinggi"
HeightBox.PlaceholderColor3 = Color3.fromRGB(130, 136, 154)
HeightBox.Text = tostring(State.UIHeight)
HeightBox.TextColor3 = Color3.fromRGB(255, 255, 255)
HeightBox.TextSize = 12
HeightBox.Font = Enum.Font.Gotham
HeightBox.ClearTextOnFocus = false
HeightBox.Parent = SizeRow

local HeightCorner = Instance.new("UICorner")
HeightCorner.CornerRadius = UDim.new(0, 6)
HeightCorner.Parent = HeightBox
table.insert(styledInputs, HeightBox)

local ApplySizeBtn = Instance.new("TextButton")
ApplySizeBtn.Size = UDim2.new(0.28, -2, 1, 0)
ApplySizeBtn.Position = UDim2.new(0.72, 2, 0, 0)
ApplySizeBtn.BackgroundColor3 = Color3.fromRGB(55, 95, 175)
ApplySizeBtn.Text = "Set Size"
ApplySizeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
ApplySizeBtn.TextSize = 12
ApplySizeBtn.Font = Enum.Font.GothamBold
ApplySizeBtn.Parent = SizeRow

local ApplySizeCorner = Instance.new("UICorner")
ApplySizeCorner.CornerRadius = UDim.new(0, 6)
ApplySizeCorner.Parent = ApplySizeBtn
table.insert(styledButtons, { btn = ApplySizeBtn, baseColor = Color3.fromRGB(55, 95, 175) })

local PosRow = Instance.new("Frame")
PosRow.Size = UDim2.new(1, 0, 0, 30)
PosRow.LayoutOrder = 13
PosRow.BackgroundTransparency = 1
PosRow.Parent = Body

local PosXBox = Instance.new("TextBox")
PosXBox.Size = UDim2.new(0.36, -3, 1, 0)
PosXBox.Position = UDim2.new(0, 0, 0, 0)
PosXBox.BackgroundColor3 = Color3.fromRGB(28, 28, 36)
PosXBox.PlaceholderText = "Pos X"
PosXBox.PlaceholderColor3 = Color3.fromRGB(130, 136, 154)
PosXBox.Text = tostring(State.UIPosX)
PosXBox.TextColor3 = Color3.fromRGB(255, 255, 255)
PosXBox.TextSize = 12
PosXBox.Font = Enum.Font.Gotham
PosXBox.ClearTextOnFocus = false
PosXBox.Parent = PosRow

local PosXCorner = Instance.new("UICorner")
PosXCorner.CornerRadius = UDim.new(0, 6)
PosXCorner.Parent = PosXBox
table.insert(styledInputs, PosXBox)

local PosYBox = Instance.new("TextBox")
PosYBox.Size = UDim2.new(0.36, -3, 1, 0)
PosYBox.Position = UDim2.new(0.36, 1, 0, 0)
PosYBox.BackgroundColor3 = Color3.fromRGB(28, 28, 36)
PosYBox.PlaceholderText = "Pos Y"
PosYBox.PlaceholderColor3 = Color3.fromRGB(130, 136, 154)
PosYBox.Text = tostring(State.UIPosY)
PosYBox.TextColor3 = Color3.fromRGB(255, 255, 255)
PosYBox.TextSize = 12
PosYBox.Font = Enum.Font.Gotham
PosYBox.ClearTextOnFocus = false
PosYBox.Parent = PosRow

local PosYCorner = Instance.new("UICorner")
PosYCorner.CornerRadius = UDim.new(0, 6)
PosYCorner.Parent = PosYBox
table.insert(styledInputs, PosYBox)

local ApplyPosBtn = Instance.new("TextButton")
ApplyPosBtn.Size = UDim2.new(0.28, -2, 1, 0)
ApplyPosBtn.Position = UDim2.new(0.72, 2, 0, 0)
ApplyPosBtn.BackgroundColor3 = Color3.fromRGB(55, 95, 175)
ApplyPosBtn.Text = "Set Pos"
ApplyPosBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
ApplyPosBtn.TextSize = 12
ApplyPosBtn.Font = Enum.Font.GothamBold
ApplyPosBtn.Parent = PosRow

local ApplyPosCorner = Instance.new("UICorner")
ApplyPosCorner.CornerRadius = UDim.new(0, 6)
ApplyPosCorner.Parent = ApplyPosBtn
table.insert(styledButtons, { btn = ApplyPosBtn, baseColor = Color3.fromRGB(55, 95, 175) })

local CornerRow = Instance.new("Frame")
CornerRow.Size = UDim2.new(1, 0, 0, 28)
CornerRow.LayoutOrder = 14
CornerRow.BackgroundTransparency = 1
CornerRow.Parent = Body

local CornerLayout = Instance.new("UIListLayout")
CornerLayout.FillDirection = Enum.FillDirection.Horizontal
CornerLayout.Padding = UDim.new(0, 4)
CornerLayout.Parent = CornerRow

local function makeCornerBtn(label)
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(1 / 5, -4, 1, 0)
	b.BackgroundColor3 = Color3.fromRGB(38, 38, 50)
	b.Text = label
	b.TextColor3 = Color3.fromRGB(220, 224, 238)
	b.TextSize = 10
	b.Font = Enum.Font.GothamBold
	b.Parent = CornerRow

	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 6)
	c.Parent = b
	table.insert(styledButtons, { btn = b, baseColor = Color3.fromRGB(38, 38, 50) })
	return b
end

local TopLeftBtn = makeCornerBtn("Top-L")
local TopRightBtn = makeCornerBtn("Top-R")
local CenterPosBtn = makeCornerBtn("Center")
local BotLeftBtn = makeCornerBtn("Bot-L")
local BotRightBtn = makeCornerBtn("Bot-R")

local TransRow = Instance.new("Frame")
TransRow.Size = UDim2.new(1, 0, 0, 30)
TransRow.LayoutOrder = 15
TransRow.BackgroundTransparency = 1
TransRow.Parent = Body

local TransMinusBtn = Instance.new("TextButton")
TransMinusBtn.Size = UDim2.new(0.24, -2, 1, 0)
TransMinusBtn.Position = UDim2.new(0, 0, 0, 0)
TransMinusBtn.BackgroundColor3 = Color3.fromRGB(40, 40, 52)
TransMinusBtn.Text = "Opak +"
TransMinusBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
TransMinusBtn.TextSize = 12
TransMinusBtn.Font = Enum.Font.GothamBold
TransMinusBtn.Parent = TransRow

local TransMinusCorner = Instance.new("UICorner")
TransMinusCorner.CornerRadius = UDim.new(0, 6)
TransMinusCorner.Parent = TransMinusBtn
table.insert(styledButtons, { btn = TransMinusBtn, baseColor = Color3.fromRGB(40, 40, 52) })

local TransLabel = Instance.new("TextLabel")
TransLabel.Size = UDim2.new(0.52, -4, 1, 0)
TransLabel.Position = UDim2.new(0.24, 2, 0, 0)
TransLabel.BackgroundColor3 = Color3.fromRGB(26, 26, 34)
TransLabel.Text = "Transparan: 0%"
TransLabel.TextColor3 = Color3.fromRGB(215, 222, 240)
TransLabel.TextSize = 12
TransLabel.Font = Enum.Font.GothamSemibold
TransLabel.Parent = TransRow

local TransLabelCorner = Instance.new("UICorner")
TransLabelCorner.CornerRadius = UDim.new(0, 6)
TransLabelCorner.Parent = TransLabel

local TransPlusBtn = Instance.new("TextButton")
TransPlusBtn.Size = UDim2.new(0.24, -2, 1, 0)
TransPlusBtn.Position = UDim2.new(0.76, 2, 0, 0)
TransPlusBtn.BackgroundColor3 = Color3.fromRGB(40, 40, 52)
TransPlusBtn.Text = "Transp +"
TransPlusBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
TransPlusBtn.TextSize = 12
TransPlusBtn.Font = Enum.Font.GothamBold
TransPlusBtn.Parent = TransRow

local TransPlusCorner = Instance.new("UICorner")
TransPlusCorner.CornerRadius = UDim.new(0, 6)
TransPlusCorner.Parent = TransPlusBtn
table.insert(styledButtons, { btn = TransPlusBtn, baseColor = Color3.fromRGB(40, 40, 52) })

local ResetUIBtn = makeButton("Reset UI Default", 16, Color3.fromRGB(68, 52, 92))

local function clampPositionToScreen()
	local cam = Workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
	local scaledW = math.floor(State.UIWidth * State.UIScale)
	local scaledH = math.floor(State.UIHeight * State.UIScale)
	local maxX = math.max(0, math.floor(vp.X - scaledW))
	local maxY = math.max(0, math.floor(vp.Y - scaledH))
	State.UIPosX = math.clamp(State.UIPosX, 0, maxX)
	State.UIPosY = math.clamp(State.UIPosY, 0, maxY)
end

local function applyUIStyle()
	State.UIScale = math.clamp(State.UIScale, 0.70, 1.30)
	State.UIWidth = math.clamp(State.UIWidth, 260, 420)
	State.UIHeight = math.clamp(State.UIHeight, 340, 620)
	State.UITransparency = math.clamp(State.UITransparency, 0, 0.70)

	MainUIScale.Scale = State.UIScale
	MiniUIScale.Scale = State.UIScale

	clampPositionToScreen()

	MainFrame.Size = UDim2.fromOffset(State.UIWidth, State.UIHeight)
	MainFrame.Position = UDim2.fromOffset(State.UIPosX, State.UIPosY)

	local t = State.UITransparency
	MainFrame.BackgroundTransparency = t
	TopBar.BackgroundTransparency = math.clamp(t * 0.85, 0, 0.65)
	ScaleLabel.BackgroundTransparency = math.clamp(t * 0.85, 0, 0.65)
	TransLabel.BackgroundTransparency = math.clamp(t * 0.85, 0, 0.65)

	for _, inp in ipairs(styledInputs) do
		inp.BackgroundTransparency = math.clamp(t * 0.8, 0, 0.65)
	end

	ScaleLabel.Text = "Scale: " .. tostring(math.floor(State.UIScale * 100 + 0.5)) .. "%"
	TransLabel.Text = "Transparan: " .. tostring(math.floor(State.UITransparency * 100 + 0.5)) .. "%"
	WidthBox.Text = tostring(State.UIWidth)
	HeightBox.Text = tostring(State.UIHeight)
	PosXBox.Text = tostring(State.UIPosX)
	PosYBox.Text = tostring(State.UIPosY)
end

local function syncUI()
	local periodLabel = getTimePeriodName(State.ClockTime)
	if State.HDEnabled then
		ToggleHDBtn.Text = "HD Graphics: ON (" .. periodLabel .. ")"
		ToggleHDBtn.BackgroundColor3 = Color3.fromRGB(35, 155, 95)
	else
		ToggleHDBtn.Text = "HD Graphics: OFF"
		ToggleHDBtn.BackgroundColor3 = Color3.fromRGB(45, 110, 220)
	end

	for key, btn in pairs(modeButtons) do
		if key == State.ActiveMode then
			btn.BackgroundColor3 = Color3.fromRGB(65, 85, 130)
			btn.TextColor3 = Color3.fromRGB(255, 255, 255)
		else
			btn.BackgroundColor3 = Color3.fromRGB(36, 36, 48)
			btn.TextColor3 = Color3.fromRGB(210, 214, 228)
		end
	end

	GrassBtn.Text = "Grass Blades: " .. (State.GrassEnabled and "ON" or "OFF")
	FarCullBtn.Text = "Far Cull: " .. (State.FarCullEnabled and "ON" or "OFF")
	TextureBtn.Text = "Texture Detail: " .. (State.TextureEnabled and "ON" or "OFF")
	SunRaysBtn.Text = "SunRays: " .. (State.SunRaysEnabled and "ON" or "OFF")
	DofBtn.Text = "Depth Of Field: " .. (State.DofEnabled and "ON" or "OFF")
	TimeBtn.Text = "Time of Day: " .. formatClock(State.ClockTime) .. " (" .. periodLabel .. ")"

	local btnT = math.clamp(State.UITransparency * 0.75, 0, 0.60)
	for _, entry in ipairs(styledButtons) do
		entry.btn.BackgroundTransparency = btnT
	end
end

local function refreshActiveGraphics()
	if not State.HDEnabled then return end
	local eff = buildFairConfig(State.ActiveMode, State.ClockTime)
	applyGraphicsConfig(eff)
end

local function applyMode(modeName, keepCustomTime)
	local m = Modes[modeName]
	if not m then return end
	State.ActiveMode = modeName
	State.HDEnabled = true
	if keepCustomTime and State.CustomClockTime ~= nil then
		State.ClockTime = State.CustomClockTime
	else
		State.CustomClockTime = nil
		State.ClockTime = m.ClockTime
	end
	State.DofEnabled = m.DofEnabled
	refreshActiveGraphics()
	syncUI()
end

local function applyManualClock()
	local parsed = parseClockInput(TimeInputBox.Text)
	if parsed then
		State.ClockTime = parsed
		State.CustomClockTime = parsed
		pcall(function() Lighting.ClockTime = parsed end)
		TimeInputBox.Text = formatClock(parsed)
		refreshActiveGraphics()
		syncUI()
	else
		TimeInputBox.Text = ""
		TimeInputBox.PlaceholderText = "Format salah! Cth: 22:00"
	end
end

local function applyManualSize()
	local w = tonumber(WidthBox.Text)
	local h = tonumber(HeightBox.Text)
	if w then
		State.UIWidth = math.floor(w)
	end
	if h then
		State.UIHeight = math.floor(h)
	end
	applyUIStyle()
	syncUI()
end

local function applyManualPos()
	local x = tonumber(PosXBox.Text)
	local y = tonumber(PosYBox.Text)
	if x then
		State.UIPosX = math.floor(x)
	end
	if y then
		State.UIPosY = math.floor(y)
	end
	applyUIStyle()
	syncUI()
end

for _, item in ipairs(modeList) do
	local pb = Instance.new("TextButton")
	pb.Size = UDim2.new(1 / #modeList, -4, 1, 0)
	pb.BackgroundColor3 = Color3.fromRGB(36, 36, 48)
	pb.Text = item.label
	pb.TextColor3 = Color3.fromRGB(220, 222, 235)
	pb.TextSize = 12
	pb.Font = Enum.Font.GothamSemibold
	pb.Parent = PresetRow

	local pc = Instance.new("UICorner")
	pc.CornerRadius = UDim.new(0, 6)
	pc.Parent = pb
	modeButtons[item.key] = pb
	table.insert(styledButtons, { btn = pb, baseColor = Color3.fromRGB(36, 36, 48) })

	pb.MouseButton1Click:Connect(function()
		applyMode(item.key, true)
	end)
end

local FPSLabel = Instance.new("TextLabel")
FPSLabel.Size = UDim2.new(1, 0, 0, 18)
FPSLabel.LayoutOrder = 17
FPSLabel.BackgroundTransparency = 1
FPSLabel.Text = "FPS: --"
FPSLabel.TextColor3 = Color3.fromRGB(165, 170, 190)
FPSLabel.TextSize = 12
FPSLabel.Font = Enum.Font.Gotham
FPSLabel.TextXAlignment = Enum.TextXAlignment.Left
FPSLabel.Parent = Body

ToggleHDBtn.MouseButton1Click:Connect(function()
	if not State.HDEnabled then
		applyMode(State.ActiveMode, true)
	else
		disableHD()
		syncUI()
	end
end)

GrassBtn.MouseButton1Click:Connect(function()
	State.GrassEnabled = not State.GrassEnabled
	updateGrassBlades()
	syncUI()
end)

FarCullBtn.MouseButton1Click:Connect(function()
	State.FarCullEnabled = not State.FarCullEnabled
	updateFarCull()
	syncUI()
end)

TextureBtn.MouseButton1Click:Connect(function()
	State.TextureEnabled = not State.TextureEnabled
	syncTextureState()
	syncUI()
end)

SunRaysBtn.MouseButton1Click:Connect(function()
	State.SunRaysEnabled = not State.SunRaysEnabled
	SunRays.Enabled = State.HDEnabled and State.SunRaysEnabled
	syncUI()
end)

DofBtn.MouseButton1Click:Connect(function()
	State.DofEnabled = not State.DofEnabled
	DepthOfField.Enabled = State.HDEnabled and State.DofEnabled
	syncUI()
end)

local timeCycle = { 7.5, 14.5, 16.5, 21.5, 23.0 }
local timeIdx = 2
TimeBtn.MouseButton1Click:Connect(function()
	timeIdx = (timeIdx % #timeCycle) + 1
	local t = timeCycle[timeIdx]
	State.ClockTime = t
	State.CustomClockTime = t
	TimeInputBox.Text = formatClock(t)
	pcall(function() Lighting.ClockTime = t end)
	refreshActiveGraphics()
	syncUI()
end)

SetTimeBtn.MouseButton1Click:Connect(applyManualClock)
TimeInputBox.FocusLost:Connect(function(enterPressed)
	if enterPressed then
		applyManualClock()
	end
end)

ScaleMinusBtn.MouseButton1Click:Connect(function()
	State.UIScale = State.UIScale - 0.05
	applyUIStyle()
	syncUI()
end)

ScalePlusBtn.MouseButton1Click:Connect(function()
	State.UIScale = State.UIScale + 0.05
	applyUIStyle()
	syncUI()
end)

ApplySizeBtn.MouseButton1Click:Connect(applyManualSize)
WidthBox.FocusLost:Connect(function(enterPressed)
	if enterPressed then applyManualSize() end
end)
HeightBox.FocusLost:Connect(function(enterPressed)
	if enterPressed then applyManualSize() end
end)

ApplyPosBtn.MouseButton1Click:Connect(applyManualPos)
PosXBox.FocusLost:Connect(function(enterPressed)
	if enterPressed then applyManualPos() end
end)
PosYBox.FocusLost:Connect(function(enterPressed)
	if enterPressed then applyManualPos() end
end)

TopLeftBtn.MouseButton1Click:Connect(function()
	State.UIPosX = 16
	State.UIPosY = 16
	applyUIStyle()
	syncUI()
end)

TopRightBtn.MouseButton1Click:Connect(function()
	local cam = Workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
	local scaledW = math.floor(State.UIWidth * State.UIScale)
	State.UIPosX = math.max(0, math.floor(vp.X - scaledW - 16))
	State.UIPosY = 16
	applyUIStyle()
	syncUI()
end)

CenterPosBtn.MouseButton1Click:Connect(function()
	local cam = Workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
	local scaledW = math.floor(State.UIWidth * State.UIScale)
	local scaledH = math.floor(State.UIHeight * State.UIScale)
	State.UIPosX = math.max(0, math.floor((vp.X - scaledW) / 2))
	State.UIPosY = math.max(0, math.floor((vp.Y - scaledH) / 2))
	applyUIStyle()
	syncUI()
end)

BotLeftBtn.MouseButton1Click:Connect(function()
	local cam = Workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
	local scaledH = math.floor(State.UIHeight * State.UIScale)
	State.UIPosX = 16
	State.UIPosY = math.max(0, math.floor(vp.Y - scaledH - 16))
	applyUIStyle()
	syncUI()
end)

BotRightBtn.MouseButton1Click:Connect(function()
	local cam = Workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
	local scaledW = math.floor(State.UIWidth * State.UIScale)
	local scaledH = math.floor(State.UIHeight * State.UIScale)
	State.UIPosX = math.max(0, math.floor(vp.X - scaledW - 16))
	State.UIPosY = math.max(0, math.floor(vp.Y - scaledH - 16))
	applyUIStyle()
	syncUI()
end)

MainFrame:GetPropertyChangedSignal("Position"):Connect(function()
	local curX = math.floor(MainFrame.Position.X.Offset)
	local curY = math.floor(MainFrame.Position.Y.Offset)
	if curX ~= State.UIPosX or curY ~= State.UIPosY then
		State.UIPosX = curX
		State.UIPosY = curY
		PosXBox.Text = tostring(curX)
		PosYBox.Text = tostring(curY)
	end
end)

TransMinusBtn.MouseButton1Click:Connect(function()
	State.UITransparency = State.UITransparency - 0.10
	applyUIStyle()
	syncUI()
end)

TransPlusBtn.MouseButton1Click:Connect(function()
	State.UITransparency = State.UITransparency + 0.10
	applyUIStyle()
	syncUI()
end)

ResetUIBtn.MouseButton1Click:Connect(function()
	State.UIScale = 1.0
	State.UIWidth = 320
	State.UIHeight = 560
	State.UITransparency = 0.0
	State.UIPosX = 24
	State.UIPosY = 24
	applyUIStyle()
	syncUI()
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

MinimizeBtn.MouseButton1Click:Connect(function()
	MainFrame.Visible = false
	MiniToggle.Visible = true
end)

MiniToggle.MouseButton1Click:Connect(function()
	MainFrame.Visible = true
	MiniToggle.Visible = false
end)

CloseBtn.MouseButton1Click:Connect(function()
	disableHD()
	ScreenGui:Destroy()
end)

applyUIStyle()
syncUI()

local frames = 0
local elapsed = 0
local cullElapsed = 0
local grassElapsed = 0
RunService.RenderStepped:Connect(function(dt)
	if not ScreenGui.Parent then return end
	frames += 1
	elapsed += dt
	cullElapsed += dt
	grassElapsed += dt

	if cullElapsed >= 1.0 then
		cullElapsed = 0
		if State.HDEnabled and State.FarCullEnabled then
			updateFarCull()
		end
	end

	if grassElapsed >= 2.0 then
		grassElapsed = 0
		if State.HDEnabled and State.GrassEnabled then
			updateGrassBlades()
		end
	end

	if elapsed >= 0.5 then
		local fps = math.floor(frames / elapsed)
		FPSLabel.Text = "FPS: " .. tostring(fps)
		frames = 0
		elapsed = 0
	end
end)
