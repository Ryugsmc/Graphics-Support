local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

local GUI_NAME = "SynhHDGraphicsGUI"
if PlayerGui:FindFirstChild(GUI_NAME) then
	PlayerGui[GUI_NAME]:Destroy()
end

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

local Atmosphere = getOrCreate(Lighting, "Atmosphere", "HD_Atmosphere")
local Bloom = getOrCreate(Lighting, "BloomEffect", "HD_Bloom")
local ColorCorrection = getOrCreate(Lighting, "ColorCorrectionEffect", "HD_ColorCorrection")
local SunRays = getOrCreate(Lighting, "SunRaysEffect", "HD_SunRays")
local DepthOfField = getOrCreate(Lighting, "DepthOfFieldEffect", "HD_DepthOfField")

local Presets = {
	RealisticDetail = {
		Brightness = 2.45,
		Exposure = 0.06,
		Shadows = true,
		ShadowSoftness = 0.35,
		EnvDiffuse = 1.0,
		EnvSpecular = 1.0,
		GeographicLatitude = 28,
		ClockTime = 16.2,
		Ambient = Color3.fromRGB(58, 64, 76),
		OutdoorAmbient = Color3.fromRGB(92, 104, 122),
		ColorShift_Top = Color3.fromRGB(255, 244, 224),
		ColorShift_Bottom = Color3.fromRGB(62, 68, 78),

		AtmoDensity = 0.31,
		AtmoOffset = 0.22,
		AtmoGlare = 0.32,
		AtmoHaze = 1.15,
		AtmoColor = Color3.fromRGB(204, 218, 236),
		AtmoDecay = Color3.fromRGB(118, 138, 166),

		BloomIntensity = 0.32,
		BloomSize = 22,
		BloomThreshold = 1.15,
		Contrast = 0.12,
		Saturation = 0.06,
		TintColor = Color3.fromRGB(255, 250, 242),
		SunRaysIntensity = 0.06,
		SunRaysSpread = 0.72,
		DofEnabled = false
	},
	UltraHD = {
		Brightness = 3.1,
		Exposure = 0.14,
		Shadows = true,
		ShadowSoftness = 0.25,
		EnvDiffuse = 1.0,
		EnvSpecular = 1.0,
		GeographicLatitude = 23,
		ClockTime = 16.5,
		Ambient = Color3.fromRGB(65, 70, 82),
		OutdoorAmbient = Color3.fromRGB(100, 112, 128),
		ColorShift_Top = Color3.fromRGB(255, 248, 238),
		ColorShift_Bottom = Color3.fromRGB(70, 74, 84),

		AtmoDensity = 0.35,
		AtmoOffset = 0.25,
		AtmoGlare = 0.4,
		AtmoHaze = 1.2,
		AtmoColor = Color3.fromRGB(199, 215, 235),
		AtmoDecay = Color3.fromRGB(106, 132, 168),

		BloomIntensity = 0.52,
		BloomSize = 24,
		BloomThreshold = 1.05,
		Contrast = 0.14,
		Saturation = 0.16,
		TintColor = Color3.fromRGB(255, 248, 238),
		SunRaysIntensity = 0.08,
		SunRaysSpread = 0.65,
		DofEnabled = false
	},
	Cinematic = {
		Brightness = 2.55,
		Exposure = 0.05,
		Shadows = true,
		ShadowSoftness = 0.42,
		EnvDiffuse = 0.92,
		EnvSpecular = 0.95,
		GeographicLatitude = 18,
		ClockTime = 17.8,
		Ambient = Color3.fromRGB(54, 48, 58),
		OutdoorAmbient = Color3.fromRGB(88, 78, 92),
		ColorShift_Top = Color3.fromRGB(255, 218, 184),
		ColorShift_Bottom = Color3.fromRGB(58, 52, 64),

		AtmoDensity = 0.44,
		AtmoOffset = 0.35,
		AtmoGlare = 0.58,
		AtmoHaze = 1.75,
		AtmoColor = Color3.fromRGB(235, 202, 178),
		AtmoDecay = Color3.fromRGB(122, 106, 138),

		BloomIntensity = 0.72,
		BloomSize = 32,
		BloomThreshold = 0.95,
		Contrast = 0.2,
		Saturation = 0.12,
		TintColor = Color3.fromRGB(255, 226, 198),
		SunRaysIntensity = 0.13,
		SunRaysSpread = 0.85,
		DofEnabled = true
	}
}

local State = {
	HDEnabled = false,
	ActivePreset = "RealisticDetail",
	SunRaysEnabled = true,
	DofEnabled = false,
	FPSEnabled = false,
	FPSCap = 120,
	ClockTime = 16.2
}

local function setFPS(cap)
	local fn = rawget(_G, "setfpscap") or (type(setfpscap) == "function" and setfpscap)
	if type(fn) == "function" then
		pcall(fn, cap)
	end
end

local function applyRealisticLighting(cfg)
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
		Atmosphere.Color = cfg.AtmoColor or Color3.fromRGB(204, 218, 236)
		Atmosphere.Decay = cfg.AtmoDecay or Color3.fromRGB(118, 138, 166)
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
end

local function formatClock(t)
	local hh = math.floor(t) % 24
	local mm = math.floor((t - math.floor(t)) * 60)
	return string.format("%02d:%02d", hh, mm)
end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = GUI_NAME
ScreenGui.ResetOnSpawn = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = PlayerGui

local MainFrame = Instance.new("Frame")
MainFrame.Name = "MainFrame"
MainFrame.Size = UDim2.fromOffset(320, 345)
MainFrame.Position = UDim2.new(0.5, -160, 0.5, -172)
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
TitleLabel.Text = "HD GRAPHICS SYSTEM"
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
PresetLayout.Padding = UDim.new(0, 6)
PresetLayout.Parent = PresetRow

local presetList = {
	{ key = "RealisticDetail", label = "Realistic" },
	{ key = "UltraHD", label = "UltraHD" },
	{ key = "Cinematic", label = "Cinematic" }
}
local presetButtons = {}

local TimeBtn = makeButton("Time of Day: " .. formatClock(State.ClockTime), 5)
local SunRaysBtn = makeButton("SunRays: ON", 3)
local DofBtn = makeButton("Depth Of Field: OFF", 4)
local FPSBtn = makeButton("FPS Cap: Default", 6)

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

	SunRaysBtn.Text = "SunRays: " .. (State.SunRaysEnabled and "ON" or "OFF")
	DofBtn.Text = "Depth Of Field: " .. (State.DofEnabled and "ON" or "OFF")
	TimeBtn.Text = "Time of Day: " .. formatClock(State.ClockTime)
end

local function applyPreset(presetName)
	local cfg = Presets[presetName]
	if not cfg then return end
	State.ActivePreset = presetName
	State.HDEnabled = true
	State.ClockTime = cfg.ClockTime
	State.DofEnabled = cfg.DofEnabled
	applyRealisticLighting(cfg)
	syncUI()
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
		applyPreset(item.key)
	end)
end

local FPSLabel = Instance.new("TextLabel")
FPSLabel.Size = UDim2.new(1, 0, 0, 20)
FPSLabel.LayoutOrder = 7
FPSLabel.BackgroundTransparency = 1
FPSLabel.Text = "FPS: --"
FPSLabel.TextColor3 = Color3.fromRGB(165, 170, 190)
FPSLabel.TextSize = 12
FPSLabel.Font = Enum.Font.Gotham
FPSLabel.TextXAlignment = Enum.TextXAlignment.Left
FPSLabel.Parent = Body

ToggleHDBtn.MouseButton1Click:Connect(function()
	if not State.HDEnabled then
		applyPreset(State.ActivePreset)
	else
		disableHD()
		syncUI()
	end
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

local timeCycle = { 7.5, 12.0, 16.2, 18.0, 22.5 }
local timeIdx = 3
TimeBtn.MouseButton1Click:Connect(function()
	timeIdx = (timeIdx % #timeCycle) + 1
	local t = timeCycle[timeIdx]
	State.ClockTime = t
	pcall(function() Lighting.ClockTime = t end)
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

syncUI()

local frames = 0
local elapsed = 0
RunService.RenderStepped:Connect(function(dt)
	if not ScreenGui.Parent then return end
	frames += 1
	elapsed += dt
	if elapsed >= 0.5 then
		local fps = math.floor(frames / elapsed)
		FPSLabel.Text = "FPS: " .. tostring(fps)
		frames = 0
		elapsed = 0
	end
end)
