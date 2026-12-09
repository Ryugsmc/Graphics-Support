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
local MAX_TEXTURE_PARTS = 350
local FAR_CULL_DISTANCE = 220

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

local HiddenFarParts = {}

local function getOrCreate(parent, className, name)
	local obj = parent:FindFirstChild(name)
	if not obj or not obj:IsA(className) then
		if obj then obj:Destroy() end
		obj = Instance.new(className)
		obj.Name = name
		obj.Parent = parent
	end
	return obj
end

local Atmosphere = getOrCreate(Lighting, "Atmosphere", "SY_Atmosphere")
local Bloom = getOrCreate(Lighting, "BloomEffect", "SY_Bloom")
local ColorCorrection = getOrCreate(Lighting, "ColorCorrectionEffect", "SY_ColorCorrection")
local SunRays = getOrCreate(Lighting, "SunRaysEffect", "SY_SunRays")
local DepthOfField = getOrCreate(Lighting, "DepthOfFieldEffect", "SY_DepthOfField")

local Presets = {
	GoldenSunset = {
		Brightness = 2.75,
		Exposure = 0.08,
		Shadows = true,
		ShadowSoftness = 0.25,
		EnvDiffuse = 1.0,
		EnvSpecular = 1.0,
		GeographicLatitude = 16,
		ClockTime = 17.5,
		Ambient = Color3.fromRGB(68, 54, 48),
		OutdoorAmbient = Color3.fromRGB(118, 92, 74),
		ColorShift_Top = Color3.fromRGB(255, 204, 152),
		ColorShift_Bottom = Color3.fromRGB(66, 52, 46),

		AtmoDensity = 0.26,
		AtmoOffset = 0.22,
		AtmoGlare = 0.45,
		AtmoHaze = 1.35,
		AtmoColor = Color3.fromRGB(246, 198, 154),
		AtmoDecay = Color3.fromRGB(128, 102, 114),

		BloomIntensity = 0.42,
		BloomSize = 26,
		BloomThreshold = 1.05,
		Contrast = 0.16,
		Saturation = 0.14,
		TintColor = Color3.fromRGB(255, 224, 192),
		SunRaysIntensity = 0.11,
		SunRaysSpread = 0.82,
		DofEnabled = false
	},
	CrispContrast = {
		Brightness = 2.15,
		Exposure = -0.02,
		Shadows = true,
		ShadowSoftness = 0.16,
		EnvDiffuse = 0.95,
		EnvSpecular = 1.0,
		GeographicLatitude = 24,
		ClockTime = 16.0,
		Ambient = Color3.fromRGB(36, 38, 44),
		OutdoorAmbient = Color3.fromRGB(64, 68, 78),
		ColorShift_Top = Color3.fromRGB(255, 240, 218),
		ColorShift_Bottom = Color3.fromRGB(38, 40, 46),

		AtmoDensity = 0.08,
		AtmoOffset = 0.06,
		AtmoGlare = 0.06,
		AtmoHaze = 0.25,
		AtmoColor = Color3.fromRGB(186, 204, 226),
		AtmoDecay = Color3.fromRGB(92, 112, 140),

		BloomIntensity = 0.16,
		BloomSize = 18,
		BloomThreshold = 1.35,
		Contrast = 0.24,
		Saturation = 0.12,
		TintColor = Color3.fromRGB(255, 246, 234),
		SunRaysIntensity = 0.04,
		SunRaysSpread = 0.58,
		DofEnabled = false
	},
	RealisticDetail = {
		Brightness = 2.40,
		Exposure = 0.03,
		Shadows = true,
		ShadowSoftness = 0.28,
		EnvDiffuse = 1.0,
		EnvSpecular = 1.0,
		GeographicLatitude = 28,
		ClockTime = 16.0,
		Ambient = Color3.fromRGB(56, 60, 70),
		OutdoorAmbient = Color3.fromRGB(88, 96, 110),
		ColorShift_Top = Color3.fromRGB(255, 246, 232),
		ColorShift_Bottom = Color3.fromRGB(58, 62, 70),

		AtmoDensity = 0.18,
		AtmoOffset = 0.15,
		AtmoGlare = 0.18,
		AtmoHaze = 0.70,
		AtmoColor = Color3.fromRGB(204, 218, 236),
		AtmoDecay = Color3.fromRGB(118, 138, 166),

		BloomIntensity = 0.28,
		BloomSize = 22,
		BloomThreshold = 1.20,
		Contrast = 0.14,
		Saturation = 0.07,
		TintColor = Color3.fromRGB(255, 250, 244),
		SunRaysIntensity = 0.06,
		SunRaysSpread = 0.70,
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
	ActivePreset = "GoldenSunset",
	SunRaysEnabled = true,
	DofEnabled = false,
	TextureEnabled = false,
	FarCullEnabled = false,
	FPSEnabled = false,
	FPSCap = 120,
	ClockTime = 17.5,
	CustomClockTime = nil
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
		Atmosphere.Color = cfg.AtmoColor or Color3.fromRGB(246, 198, 154)
		Atmosphere.Decay = cfg.AtmoDecay or Color3.fromRGB(128, 102, 114)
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
end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = GUI_NAME
ScreenGui.ResetOnSpawn = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = PlayerGui

local MainFrame = Instance.new("Frame")
MainFrame.Name = "MainFrame"
MainFrame.Size = UDim2.fromOffset(330, 465)
MainFrame.Position = UDim2.new(0.5, -165, 0.5, -232)
MainFrame.BackgroundColor3 = Color3.fromRGB(18, 18, 22)
MainFrame.BorderSizePixel = 0
MainFrame.Active = true
MainFrame.Draggable = true
MainFrame.Parent = ScreenGui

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
TitleLabel.Text = "SYGRAPHICS SYSTEM"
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
CloseBtn.Parent = CloseBtn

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

local MiniCorner = Instance.new("UICorner")
MiniCorner.CornerRadius = UDim.new(0, 8)
MiniCorner.Parent = MiniToggle

local MiniStroke = Instance.new("UIStroke")
MiniStroke.Color = Color3.fromRGB(120, 220, 255)
MiniStroke.Thickness = 1.2
MiniStroke.Parent = MiniToggle

local Body = Instance.new("Frame")
Body.Size = UDim2.new(1, -24, 1, -50)
Body.Position = UDim2.fromOffset(12, 44)
Body.BackgroundTransparency = 1
Body.Parent = MainFrame

local Layout = Instance.new("UIListLayout")
Layout.Padding = UDim.new(0, 8)
Layout.SortOrder = Enum.SortOrder.LayoutOrder
Layout.Parent = Body

local function makeButton(text, order, bgColor)
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1, 0, 0, 34)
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
	return btn
end

local ToggleHDBtn = makeButton("HD Graphics: OFF", 1, Color3.fromRGB(45, 110, 220))

local PresetRow = Instance.new("Frame")
PresetRow.Size = UDim2.new(1, 0, 0, 32)
PresetRow.LayoutOrder = 2
PresetRow.BackgroundTransparency = 1
PresetRow.Parent = Body

local PresetLayout = Instance.new("UIListLayout")
PresetLayout.FillDirection = Enum.FillDirection.Horizontal
PresetLayout.Padding = UDim.new(0, 5)
PresetLayout.Parent = PresetRow

local presetList = {
	{ key = "GoldenSunset", label = "Sunset" },
	{ key = "CrispContrast", label = "Crisp" },
	{ key = "RealisticDetail", label = "Realistic" }
}
local presetButtons = {}

local FarCullBtn = makeButton("Far Cull: OFF", 3)
local TextureBtn = makeButton("Texture Detail: OFF", 4)
local SunRaysBtn = makeButton("SunRays: ON", 5)
local DofBtn = makeButton("Depth Of Field: OFF", 6)
local TimeBtn = makeButton("Time of Day: " .. formatClock(State.ClockTime), 7)

local TimeInputRow = Instance.new("Frame")
TimeInputRow.Size = UDim2.new(1, 0, 0, 32)
TimeInputRow.LayoutOrder = 8
TimeInputRow.BackgroundTransparency = 1
TimeInputRow.Parent = Body

local TimeInputBox = Instance.new("TextBox")
TimeInputBox.Size = UDim2.new(0.7, -4, 1, 0)
TimeInputBox.Position = UDim2.new(0, 0, 0, 0)
TimeInputBox.BackgroundColor3 = Color3.fromRGB(28, 28, 36)
TimeInputBox.PlaceholderText = "Jam (cth: 22:00 / 17.5)"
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

local FPSBtn = makeButton("FPS Cap: Default", 9)

local function syncUI()
	if State.HDEnabled then
		ToggleHDBtn.Text = "HD Graphics: ON (" .. State.ActivePreset .. ")"
		ToggleHDBtn.BackgroundColor3 = Color3.fromRGB(35, 155, 95)
	else
		ToggleHDBtn.Text = "HD Graphics: OFF"
		ToggleHDBtn.BackgroundColor3 = Color3.fromRGB(45, 110, 220)
	end

	for key, btn in pairs(presetButtons) do
		if key == State.ActivePreset then
			btn.BackgroundColor3 = Color3.fromRGB(65, 85, 130)
			btn.TextColor3 = Color3.fromRGB(255, 255, 255)
		else
			btn.BackgroundColor3 = Color3.fromRGB(36, 36, 48)
			btn.TextColor3 = Color3.fromRGB(210, 214, 228)
		end
	end

	FarCullBtn.Text = "Far Cull: " .. (State.FarCullEnabled and "ON" or "OFF")
	TextureBtn.Text = "Texture Detail: " .. (State.TextureEnabled and "ON" or "OFF")
	SunRaysBtn.Text = "SunRays: " .. (State.SunRaysEnabled and "ON" or "OFF")
	DofBtn.Text = "Depth Of Field: " .. (State.DofEnabled and "ON" or "OFF")
	TimeBtn.Text = "Time of Day: " .. formatClock(State.ClockTime)
end

local function applyPreset(presetName, keepCustomTime)
	local cfg = Presets[presetName]
	if not cfg then return end
	State.ActivePreset = presetName
	State.HDEnabled = true
	if keepCustomTime and State.CustomClockTime ~= nil then
		State.ClockTime = State.CustomClockTime
	else
		State.CustomClockTime = nil
		State.ClockTime = cfg.ClockTime
	end
	State.DofEnabled = cfg.DofEnabled
	applyGraphicsConfig(cfg)
	syncUI()
end

local function applyManualClock()
	local parsed = parseClockInput(TimeInputBox.Text)
	if parsed then
		State.ClockTime = parsed
		State.CustomClockTime = parsed
		pcall(function() Lighting.ClockTime = parsed end)
		TimeInputBox.Text = formatClock(parsed)
		syncUI()
	else
		TimeInputBox.Text = ""
		TimeInputBox.PlaceholderText = "Format salah! Cth: 22:00"
	end
end

for _, item in ipairs(presetList) do
	local pb = Instance.new("TextButton")
	pb.Size = UDim2.new(1 / #presetList, -4, 1, 0)
	pb.BackgroundColor3 = Color3.fromRGB(36, 36, 48)
	pb.Text = item.label
	pb.TextColor3 = Color3.fromRGB(220, 222, 235)
	pb.TextSize = 12
	pb.Font = Enum.Font.GothamSemibold
	pb.Parent = PresetRow

	local pc = Instance.new("UICorner")
	pc.CornerRadius = UDim.new(0, 6)
	pc.Parent = pb
	presetButtons[item.key] = pb

	pb.MouseButton1Click:Connect(function()
		applyPreset(item.key, false)
	end)
end

local FPSLabel = Instance.new("TextLabel")
FPSLabel.Size = UDim2.new(1, 0, 0, 20)
FPSLabel.LayoutOrder = 10
FPSLabel.BackgroundTransparency = 1
FPSLabel.Text = "FPS: --"
FPSLabel.TextColor3 = Color3.fromRGB(165, 170, 190)
FPSLabel.TextSize = 12
FPSLabel.Font = Enum.Font.Gotham
FPSLabel.TextXAlignment = Enum.TextXAlignment.Left
FPSLabel.Parent = Body

ToggleHDBtn.MouseButton1Click:Connect(function()
	if not State.HDEnabled then
		applyPreset(State.ActivePreset, true)
	else
		disableHD()
		syncUI()
	end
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

local timeCycle = { 7.5, 12.0, 16.0, 17.5, 22.0 }
local timeIdx = 4
TimeBtn.MouseButton1Click:Connect(function()
	timeIdx = (timeIdx % #timeCycle) + 1
	local t = timeCycle[timeIdx]
	State.ClockTime = t
	State.CustomClockTime = t
	TimeInputBox.Text = formatClock(t)
	pcall(function() Lighting.ClockTime = t end)
	syncUI()
end)

SetTimeBtn.MouseButton1Click:Connect(applyManualClock)
TimeInputBox.FocusLost:Connect(function(enterPressed)
	if enterPressed then
		applyManualClock()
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

syncUI()

local frames = 0
local elapsed = 0
local cullElapsed = 0
RunService.RenderStepped:Connect(function(dt)
	if not ScreenGui.Parent then return end
	frames += 1
	elapsed += dt
	cullElapsed += dt

	if cullElapsed >= 1.0 then
		cullElapsed = 0
		if State.HDEnabled and State.FarCullEnabled then
			updateFarCull()
		end
	end

	if elapsed >= 0.5 then
		local fps = math.floor(frames / elapsed)
		FPSLabel.Text = "FPS: " .. tostring(fps)
		frames = 0
		elapsed = 0
	end
end)
