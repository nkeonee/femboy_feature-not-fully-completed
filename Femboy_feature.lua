-- femboy feature UI + Full Pet System
-- Accessories fixed: hat on head when sitting, bow on ear angled, no yellow blend
-- Executor compatibility: native Drawing preferred, Roblox GUI fallback included
-- Config saves toggles | Fonts | Rage Bhop | Hard Aimbot Lock | Pet tab

local Players, UIS, TweenService, RunService, VIM = game:GetService("Players"), game:GetService("UserInputService"), game:GetService("TweenService"), game:GetService("RunService"), game:GetService("VirtualInputManager")
local Stats, HttpService, CoreGui, Debris = game:GetService("Stats"), game:GetService("HttpService"), game:GetService("CoreGui"), game:GetService("Debris")
local player, camera, mouse = Players.LocalPlayer, workspace.CurrentCamera, Players.LocalPlayer:GetMouse()
local API = {}

-- ===== EXECUTOR COMPATIBILITY =====
-- Standardize the shared environment on executors that do not expose getgenv.
if type(getgenv) ~= "function" then
	getgenv = function() return _G end
end

-- Drawing fallback: native Drawing is used when available; otherwise ESP and
-- trigger-line visuals are rendered with ordinary Roblox GUI instances.
local function installDrawingFallback()
	local okNative = false
	if type(Drawing) == "table" and type(Drawing.new) == "function" then
		local ok, probe = pcall(function() return Drawing.new("Line") end)
		if ok and probe then
			okNative = true
			pcall(function() if probe.Remove then probe:Remove() elseif probe.Destroy then probe:Destroy() end end)
		end
	end
	if okNative then return end

	local gui = Instance.new("ScreenGui")
	gui.Name = "GameSenseDrawingFallback"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 1000000
	local guiParent
	pcall(function() if gethui then guiParent = gethui() end end)
	guiParent = guiParent or player:WaitForChild("PlayerGui")
	gui.Parent = guiParent

	local library = {}
	local function setVisible(obj, value)
		obj.Visible = value == true
		if obj.Instance then obj.Instance.Visible = obj.Visible end
	end
	local function update(obj)
		local inst, kind = obj.Instance, obj.Kind
		if not inst or not inst.Parent then return end
		inst.Visible = obj.Visible == true
		if kind == "Square" then
			inst.Position = UDim2.fromOffset(obj.Position.X, obj.Position.Y)
			inst.Size = UDim2.fromOffset(obj.Size.X, obj.Size.Y)
			inst.BackgroundColor3 = obj.Color
			inst.BackgroundTransparency = obj.Filled and 0 or 1
			local stroke = inst:FindFirstChildOfClass("UIStroke")
			if stroke then stroke.Color = obj.Color; stroke.Thickness = obj.Thickness or 1; stroke.Enabled = not obj.Filled end
		elseif kind == "Text" then
			inst.Text = tostring(obj.Text or "")
			inst.TextSize = obj.Size or 14
			inst.TextColor3 = obj.Color
			inst.Position = UDim2.fromOffset(obj.Position.X - (obj.Center and inst.TextBounds.X/2 or 0), obj.Position.Y)
		elseif kind == "Line" then
			local dx, dy = obj.To.X - obj.From.X, obj.To.Y - obj.From.Y
			local length = math.sqrt(dx*dx + dy*dy)
			inst.Position = UDim2.fromOffset((obj.From.X + obj.To.X)/2, (obj.From.Y + obj.To.Y)/2)
			inst.Size = UDim2.fromOffset(math.max(length, 1), math.max(obj.Thickness or 1, 1))
			inst.Rotation = math.deg(math.atan2(dy, dx))
			inst.BackgroundColor3 = obj.Color
		end
	end
	function library.new(kind)
		local inst
		if kind == "Text" then
			inst = Instance.new("TextLabel")
			inst.BackgroundTransparency = 1
			inst.Font = Enum.Font.SourceSans
			inst.TextSize = 14
			inst.TextStrokeTransparency = 0
			inst.AutomaticSize = Enum.AutomaticSize.XY
		elseif kind == "Square" or kind == "Line" then
			inst = Instance.new("Frame")
			inst.BorderSizePixel = 0
			inst.AnchorPoint = Vector2.new(0.5, 0.5)
			if kind == "Square" then
				inst.AnchorPoint = Vector2.new(0, 0)
				local stroke = Instance.new("UIStroke")
				stroke.Parent = inst
			end
		else
			error("Unsupported Drawing type: " .. tostring(kind))
		end
		inst.Visible = false
		inst.Parent = gui
		local obj = {
			Kind = kind, Instance = inst, Visible = false,
			Color = Color3.new(1,1,1), Thickness = 1, Filled = false,
			Position = Vector2.new(0,0), Size = Vector2.new(0,0),
			From = Vector2.new(0,0), To = Vector2.new(0,0),
			Text = "", Center = false, Outline = false,
		}
		local proxy = setmetatable({}, {
			__index = function(_, key)
				if key == "Remove" or key == "Destroy" then
					return function() if obj.Instance then obj.Instance:Destroy(); obj.Instance = nil end end
				end
				return obj[key]
			end,
			__newindex = function(_, key, value)
				obj[key] = value
				if key == "Outline" and kind == "Text" then inst.TextStrokeTransparency = value and 0 or 1 end
				update(obj)
			end,
		})
		return proxy
	end
	Drawing = library
end
installDrawingFallback()

-- ===== UNLOAD OLD INSTANCE (чтобы скрипт на скрипт не ложился) =====
pcall(function()
	getgenv().GameSenseActive = false
end)
pcall(function()
	if getgenv().GameSenseUnload then
		getgenv().GameSenseUnload()
	end
end)
pcall(function()
	if getgenv().GameSenseConnections then
		for _, c in pairs(getgenv().GameSenseConnections) do
			pcall(function() c:Disconnect() end)
		end
	end
end)
pcall(function()
	if getgenv().GameSenseDrawings then
		for _, d in pairs(getgenv().GameSenseDrawings) do
			pcall(function()
				if d.Remove then d:Remove() elseif d.Destroy then d:Destroy() end
			end)
		end
	end
end)
pcall(function()
	local parents = {}
	pcall(function() if gethui then table.insert(parents, gethui()) end end)
	pcall(function() table.insert(parents, player:FindFirstChild("PlayerGui") or player:WaitForChild("PlayerGui", 2)) end)
	pcall(function() table.insert(parents, game:GetService("CoreGui")) end)
	pcall(function()
		local cg = game:GetService("CoreGui")
		if cg:FindFirstChild("RobloxGui") then table.insert(parents, cg.RobloxGui) end
	end)
	for _, par in ipairs(parents) do
		if par then
			for _, ch in ipairs(par:GetChildren()) do
				if ch.Name == "GameSenseUI" or ch.Name == "GameSense" or (ch:IsA("ScreenGui") and tostring(ch.Name):find("GameSense")) then
					pcall(function() ch:Destroy() end)
				end
			end
			-- на всякий: FindFirstChild recursive name
			local old = par:FindFirstChild("GameSenseUI", true)
			while old do
				pcall(function() old:Destroy() end)
				old = par:FindFirstChild("GameSenseUI", true)
			end
		end
	end
end)
pcall(function()
	RunService:UnbindFromRenderStep("GSAim")
end)
getgenv().GameSenseDrawings = {}
getgenv().GameSenseConnections = {}
getgenv().GameSenseActive = true
getgenv().GameSenseUser = player.Name

local parent
pcall(function() if gethui then parent = gethui() end end)
parent = parent or player:WaitForChild("PlayerGui")
-- финальный sweep parent
pcall(function()
	local o = parent:FindFirstChild("GameSenseUI")
	if o then o:Destroy() end
end)
task.wait() -- кадр, чтобы Destroy доехал

-- ================= SOUNDS (early) =================
local function playGSSound(id, vol)
	if id == nil then return end
	local sid = tostring(id):gsub("%s+", "")
	if sid == "" then return end
	-- чистое число → rbxassetid
	if not string.find(sid, "rbxasset", 1, true) then
		local num = sid:match("(%d+)")
		if num then sid = "rbxassetid://" .. num end
	end
	local volume = math.clamp(tonumber(vol) or tonumber(S.soundVolume) or 1, 0, 3)
	task.spawn(function()
		local function tryPlay(soundId)
			local s = Instance.new("Sound")
			s.Name = "GSSound"
			s.SoundId = soundId
			s.Volume = volume
			s.PlaybackSpeed = 1
			s.Looped = false
			s.RollOffMaxDistance = 10000
			s.RollOffMinDistance = 10
			-- parent: LocalPlayer character / PlayerGui / SoundService
			local parent = player:FindFirstChild("PlayerGui") or workspace
			pcall(function()
				if player.Character then parent = player.Character end
			end)
			s.Parent = parent
			s:Play()
			Debris:AddItem(s, 6)
			return s
		end
		local ok = pcall(tryPlay, sid)
		-- если кастомный id мёртвый — встроенный звук Roblox (всегда есть)
		if not ok then
			pcall(tryPlay, "rbxasset://sounds/action_jump_land.mp3")
		end
	end)
end


local themes = {
	Default = { bg = Color3.fromRGB(18,18,22), panel = Color3.fromRGB(24,24,30), section = Color3.fromRGB(30,30,38), green = Color3.fromRGB(255,255,255), text = Color3.fromRGB(255,255,255), muted = Color3.fromRGB(190,190,195), border = Color3.fromRGB(50,50,60), off = Color3.fromRGB(55,55,65) },
	Clean = { bg = Color3.fromRGB(22,22,26), panel = Color3.fromRGB(30,30,36), section = Color3.fromRGB(38,38,46), green = Color3.fromRGB(255,255,255), text = Color3.fromRGB(255,255,255), muted = Color3.fromRGB(190,190,195), border = Color3.fromRGB(55,55,65), off = Color3.fromRGB(60,60,70) },
	Midnight = { bg = Color3.fromRGB(8,10,16), panel = Color3.fromRGB(14,16,24), section = Color3.fromRGB(20,22,32), green = Color3.fromRGB(255,255,255), text = Color3.fromRGB(255,255,255), muted = Color3.fromRGB(190,190,195), border = Color3.fromRGB(35,40,55), off = Color3.fromRGB(40,45,60) },
	Dark = { bg = Color3.fromRGB(12,12,12), panel = Color3.fromRGB(18,18,18), section = Color3.fromRGB(24,24,24), green = Color3.fromRGB(255,255,255), text = Color3.fromRGB(255,255,255), muted = Color3.fromRGB(190,190,195), border = Color3.fromRGB(40,40,40), off = Color3.fromRGB(45,45,45) },
	Blue = { bg = Color3.fromRGB(15,18,25), panel = Color3.fromRGB(20,25,35), section = Color3.fromRGB(25,30,42), green = Color3.fromRGB(255,255,255), text = Color3.fromRGB(255,255,255), muted = Color3.fromRGB(190,190,195), border = Color3.fromRGB(40,50,70), off = Color3.fromRGB(40,50,65) },
	Purple = { bg = Color3.fromRGB(18,12,22), panel = Color3.fromRGB(25,18,32), section = Color3.fromRGB(32,24,42), green = Color3.fromRGB(255,255,255), text = Color3.fromRGB(255,255,255), muted = Color3.fromRGB(190,190,195), border = Color3.fromRGB(50,40,65), off = Color3.fromRGB(45,35,55) },
	Red = { bg = Color3.fromRGB(22,12,12), panel = Color3.fromRGB(30,16,16), section = Color3.fromRGB(38,20,20), green = Color3.fromRGB(255,255,255), text = Color3.fromRGB(255,255,255), muted = Color3.fromRGB(190,190,195), border = Color3.fromRGB(60,35,35), off = Color3.fromRGB(55,30,30) },
}
local C, currentTheme = themes.Default, "Default"

local fonts = {
	["Minecraft"] = Enum.Font.Code,
	["Code"] = Enum.Font.Code,
	["Gotham"] = Enum.Font.Gotham,
	["GothamBold"] = Enum.Font.GothamBold,
	["Arcade"] = Enum.Font.Arcade,
	["SciFi"] = Enum.Font.SciFi,
	["Highway"] = Enum.Font.Highway,
	["SourceSans"] = Enum.Font.SourceSans,
	["Legacy"] = Enum.Font.Legacy,
	["Bodoni"] = Enum.Font.Bodoni,
}
local currentFont, ActiveFont = "Minecraft", fonts["Minecraft"]

local Screen = Instance.new("ScreenGui")
Screen.Name = "GameSenseUI"
Screen.ResetOnSpawn = false
Screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
Screen.IgnoreGuiInset = true
Screen.DisplayOrder = 999
Screen.Parent = parent

local State = {}
local S = {
	visualsEnabled = false, showBoxes = false, showNames = false, showHealth = false,
	showSkeleton = false, showTargetInfo = false, showAimView = false,
	teamCheck = false, friendCheck = true, maxDistance = 1000,
	visualsColor = Color3.fromRGB(255, 255, 255),
	friendColor = Color3.fromRGB(80, 255, 80),
	boxThickness = 1,

	aimbotEnabled = true, aimFov = 150, aimSmooth = 1, showFov = false,
	targetPartName = "Head", multiPoint = false,
	aimbotKey = Enum.KeyCode.Q, scriptKey = Enum.KeyCode.Insert,
	aimModeToggle = false, isAiming = false, lockedTarget = nil, lockedUserId = nil,

	triggerBotEnabled = false, triggerTeamCheck = false, triggerMaxDistance = 1000,
	triggerClickDelay = 0, triggerHoldTime = 0.01, lastTriggerClick = 0, isTriggerShooting = false,
	triggerMode = "Always",           -- "Always" | "Hold" | "Toggle"
	triggerKey = Enum.KeyCode.E,
	triggerHitparts = { Head = true },
	triggerFov = 0,
	triggerFireRate = 0,
	triggerVisualize = false,

	aaEnabled = false, aaYaw = 0, aaPitch = 0, aaJitter = false, aaSpin = false,
	aaSpinSpeed = 8, aaJitterRange = 35, aaSpinOffset = 0,
	aaBackward = false, aaLeft = false, aaRight = false, aaRandom = false,
	randomOffset = 0, lastRandomUpdate = 0, randomInterval = 0.1,
	jitterInterval = 0.05, jitterValue = 0, lastJitterUpdate = 0,
	teleportAA = false,

	bhopEnabled = false, rageBhop = false, jumpDistance = 8,
	antiFlingEnabled = false,
	spaceHeld = false, lastJump = 0, jumpCooldown = 0.02,
	jumpLeaveBind = Enum.KeyCode.F, jumpLeaveActive = false,
	autoStrafeEnabled = false,
	targetStrafeEnabled = false, targetStrafeSpeed = 8, targetStrafeHeight = 4,
	targetStrafeRadius = 9, targetStrafeAngle = 0, resolverEnabled = false,

	watermarkEnabled = true, wmShowFps = true, wmShowTime = true, wmShowName = true, wmShowPing = true,
	keybindsListVisible = true,

	walkSpeedEnabled = false, walkSpeedValue = 16, walkSpeedBind = Enum.KeyCode.X,
	walkSpeedHeld = false, walkRamp = 120, liveSpeed = 16,

	petEnabled = true,
	petName = "Kitty",
	petHunger = 100,
	petThirst = 100,
	petFrozen = false,
	petAccessory = "None",
	petGender = "Female", -- Female / Male / Other
	lang = "ru", -- ru / en
	relationship = 0, -- 0..100 близость
	aiKey = "",

	fpsWarn = 30,
	pingWarn = 150,
	autoStompEnabled = false, autoStompRange = 25,
	autoArmorEnabled = false, autoArmorBelow = 50,
	hpSafeEnabled = false, hpSafeThreshold = 30,
	autoHealEnabled = false, autoHealBelow = 50,
	autoHealFood = "Pizza", autoStimEnabled = false,


	spectateEnabled = false,

	skipIntro = false,
	autoSaveInterval = 10,
	autoSaveEnabled = true,

	soundStompEnabled = true,
	soundRespawnEnabled = true,
	soundHitEnabled = true,
	soundKillEnabled = true,
	soundVolume = 1,
	soundStompId = "rbxassetid://9120662883",
	soundRespawnId = "rbxasset://sounds/action_get_up.mp3",
	soundHitId = "rbxassetid://9113889427",
	soundKillId = "rbxasset://sounds/impact_explosion_03.mp3",
}


local awaiting = {aim = false, menu = false, speed = false, jump = false}
local connections, espData = {}, {}
local bhopConn, strafeConn, jumpLeaveThread = nil, nil, nil
local Watermark, KeybindsList, TargetHudGui, UsersBanner, refreshConfigList
local refreshBind = {}
local toggleControllers = {}
local sliderControllers = {}
local langLabels = {} -- {obj, ru, en}
local LANG_MAP = {
	-- en -> ru
	["Show Pet"] = "Показать кота",
	["Freeze (no run)"] = "Freeze (не бегать)",
	["Pet name"] = "Имя питомца",
	["Gender (speech)"] = "Пол (стиль речи)",
	["♀ Female"] = "♀ Женский",
	["♂ Male"] = "♂ Мужской",
	["◎ Other"] = "◎ Другой",
	["🍖 Take food"] = "🍖 Взять еду",
	["🥛 Take milk"] = "🥛 Взять молоко",
	["🍆 Take eggplant"] = "🍆 Взять баклажан",
	["🍌 Take banana"] = "🍌 Взять банан",
	["Cancel item"] = "Отменить предмет",
	["Hunger / Thirst"] = "Голод / Жажда",
	["Fully feed"] = "Полностью накормить",
	["Bond"] = "Близость",
	["Sleep / Wake"] = "Сон / Разбудить",
	["Minigame: catch"] = "Мини-игра: поймай",
	["Pet stats"] = "Статы кота",
	["Growth"] = "Рост",
	["Achievements"] = "Достижения",
	["Pet settings"] = "Настройки кота",
	["Achieve settings"] = "Достижения",
}
local LANG_MAP_REV = {}
for en, ru in pairs(LANG_MAP) do LANG_MAP_REV[ru] = en end

local function applyLangLabels()
	for _, it in ipairs(langLabels) do
		if it.obj and it.obj.Parent then
			it.obj.Text = (S.lang == "en") and it.en or it.ru
		end
	end
	-- пройтись по всему меню и переключить известные подписи
	if Screen then
		for _, d in ipairs(Screen:GetDescendants()) do
			if d:IsA("TextLabel") or d:IsA("TextButton") then
				local tx = d.Text
				if S.lang == "ru" then
					if LANG_MAP[tx] then d.Text = LANG_MAP[tx] end
				else
					if LANG_MAP_REV[tx] then d.Text = LANG_MAP_REV[tx] end
				end
			end
		end
	end
	if refreshAchieveList then pcall(refreshAchieveList) end
end
local function LL(obj, ru, en)
	table.insert(langLabels, {obj = obj, ru = ru, en = en})
	obj.Text = (S.lang == "en") and en or ru
	return obj
end
local refreshPetNameBox = nil
State.lastYaw = 0
State.soundBoxes = {}
local lastYaw = 0
State.petArousal, State.petGrowth = 0, 0
State.stompCount, State.lastKillTime, State.killStreak, State.lastInsertTime = 0, 0, 0, 0
local INSERT_CD = 1.4
local petStats = { pats = 0, feeds = 0, inserts = 0, kills = 0, stomps = 0 }
local refreshAchieveList, applyPetScale, addGrowth, unlockAch = nil, nil, nil, nil
local petAchievements = {
	{id="first_pat", name="Первый пат", nameEn="First pat", desc="погладь кота", descEn="pat the cat", done=false},
	{id="pat_50", name="Лапочка", nameEn="Paw friend", desc="50 поглаживаний", descEn="50 pats", done=false},
	{id="first_feed", name="Кормилец", nameEn="Feeder", desc="покорми кота", descEn="feed the cat", done=false},
	{id="first_insert", name="Любопытный", nameEn="Curious", desc="первый 🍆/🍌", descEn="first 🍆/🍌", done=false},
	{id="insert_25", name="Без остановки", nameEn="No stop", desc="25 раз 🍆/🍌", descEn="25x 🍆/🍌", done=false},
	{id="growth_25", name="Подрос", nameEn="Grew up", desc="рост 25%", descEn="growth 25%", done=false},
	{id="growth_50", name="Крупный", nameEn="Big", desc="рост 50%", descEn="growth 50%", done=false},
	{id="growth_100", name="Титан", nameEn="Titan", desc="рост 100%", descEn="growth 100%", done=false},
	{id="first_stomp", name="Stomp!", nameEn="Stomp!", desc="первый stomp", descEn="first stomp", done=false},
	{id="stomp_10", name="Топтатель", nameEn="Stomper", desc="10 stomp", descEn="10 stomps", done=false},
	{id="kill_say", name="Комментатор", nameEn="Commentator", desc="кот на килл", descEn="cat on kill", done=false},
	{id="streak_5", name="Серия x5", nameEn="Streak x5", desc="kill streak 5", descEn="kill streak 5", done=false},
}
State.petSleeping, State.miniGameActive = false, false
State.lastHpWarn, State.lastFpsWarn, State.lastPingWarn = 0, 0, 0
State.aHeld, State.dHeld = false, false
State.holdingFood, State.holdingMilk, State.holdingEggplant, State.holdingBanana = false, false, false, false
local cursorItem, clearHolding = nil, nil

local function applyFontToAll()
	local function update(obj)
		if obj:IsA("TextLabel") or obj:IsA("TextButton") or obj:IsA("TextBox") then
			pcall(function() obj.Font = ActiveFont end)
		end
		for _, child in ipairs(obj:GetChildren()) do update(child) end
	end
	update(Screen)
end

-- ================= ACHIEVEMENT =================
local achievementQueue = {}
State.isShowingAchievement = false

local function processQueue()
	if State.isShowingAchievement or #achievementQueue == 0 then return end
	State.isShowingAchievement = true
	local data = table.remove(achievementQueue, 1)
	local title, description = data[1], data[2]

	local notif = Instance.new("Frame")
	notif.Name = "MCAchievement"
	notif.Parent = Screen
	notif.Size = UDim2.fromOffset(320, 64)
	notif.Position = UDim2.new(0.5, -160, 0, -80)
	notif.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
	notif.BorderSizePixel = 0
	notif.ZIndex = 500
	Instance.new("UICorner", notif).CornerRadius = UDim.new(0, 4)

	local stroke = Instance.new("UIStroke", notif)
	stroke.Color = Color3.fromRGB(255, 215, 0)
	stroke.Thickness = 2

	local icon = Instance.new("Frame", notif)
	icon.Size = UDim2.fromOffset(40, 40)
	icon.Position = UDim2.fromOffset(12, 12)
	icon.BackgroundColor3 = Color3.fromRGB(60, 60, 60)
	icon.BorderSizePixel = 0
	icon.ZIndex = 501
	Instance.new("UICorner", icon).CornerRadius = UDim.new(0, 4)

	local iconText = Instance.new("TextLabel", icon)
	iconText.Size = UDim2.fromScale(1, 1)
	iconText.BackgroundTransparency = 1
	iconText.Text = "!"
	iconText.Font = ActiveFont
	iconText.TextSize = 22
	iconText.TextColor3 = Color3.fromRGB(255, 215, 0)
	iconText.ZIndex = 502

	local titleLbl = Instance.new("TextLabel", notif)
	titleLbl.Size = UDim2.new(1, -70, 0, 22)
	titleLbl.Position = UDim2.fromOffset(60, 10)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Text = title
	titleLbl.Font = ActiveFont
	titleLbl.TextSize = 16
	titleLbl.TextColor3 = Color3.fromRGB(255, 255, 85)
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.ZIndex = 501

	local descLbl = Instance.new("TextLabel", notif)
	descLbl.Size = UDim2.new(1, -70, 0, 22)
	descLbl.Position = UDim2.fromOffset(60, 32)
	descLbl.BackgroundTransparency = 1
	descLbl.Text = description
	descLbl.Font = ActiveFont
	descLbl.TextSize = 13
	descLbl.TextColor3 = Color3.fromRGB(220, 220, 220)
	descLbl.TextXAlignment = Enum.TextXAlignment.Left
	descLbl.ZIndex = 501

	TweenService:Create(notif, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Position = UDim2.new(0.5, -160, 0, 28)
	}):Play()

	task.delay(3.8, function()
		local out = TweenService:Create(notif, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Position = UDim2.new(0.5, -160, 0, -90)
		})
		out:Play()
		out.Completed:Wait()
		notif:Destroy()
		State.isShowingAchievement = false
		processQueue()
	end)
end

local function showAchievement(title, description)
	table.insert(achievementQueue, {title, description})
	processQueue()
end

-- ================= PET ACCESSORIES =================
-- ox/oy = offset from center of face (40,40 in 80x80)
-- аксы на голове: parent=petFace, низ на yScale макушки
local accessories = {
	None    = { text = "",    ox = 0,  y = 0.18, rot = 0,   size = 20 },
	Bow     = { text = "🎀",  ox = 12, y = 0.20, rot = -20, size = 18 },
	Hat     = { text = "🎩",  ox = 0,  y = 0.22, rot = 0,   size = 22 },
	Crown   = { text = "👑",  ox = 0,  y = 0.20, rot = 0,   size = 22 },
	Glasses = { text = "🕶️", ox = 0,  y = 0.48, rot = 0,   size = 16 },
	Flower  = { text = "🌸",  ox = 10, y = 0.20, rot = 8,   size = 16 },
	Cap     = { text = "🧢",  ox = 0,  y = 0.22, rot = 0,   size = 22 },
	Star    = { text = "⭐",  ox = 10, y = 0.18, rot = 0,   size = 16 },
}

local Pet = Instance.new("TextButton")
Pet.Name = "PetCat"
Pet.Parent = Screen
Pet.Size = UDim2.fromOffset(90, 110)
Pet.Position = UDim2.new(0, 180, 0, 260)
Pet.BackgroundTransparency = 1
Pet.Text = ""
Pet.ZIndex = 400
Pet.AutoButtonColor = false
Pet.Visible = true
Pet.Active = true
Pet.ClipsDescendants = false

-- морда по центру
local petFace = Instance.new("TextLabel")
petFace.Parent = Pet
petFace.Size = UDim2.fromOffset(80, 80)
petFace.Position = UDim2.fromOffset(5, 18)
petFace.BackgroundTransparency = 1
petFace.Text = "🐱"
petFace.TextSize = 52
petFace.Font = ActiveFont
petFace.ZIndex = 401

local petAcc = Instance.new("TextLabel")
petAcc.Parent = petFace
petAcc.Size = UDim2.fromOffset(36, 36)
petAcc.AnchorPoint = Vector2.new(0.5, 1)
petAcc.Position = UDim2.new(0.5, 0, 0.22, 0)
petAcc.BackgroundTransparency = 1
petAcc.Text = ""
petAcc.TextSize = 26
petAcc.Font = Enum.Font.GothamBold
petAcc.TextColor3 = Color3.fromRGB(255, 255, 255)
petAcc.ZIndex = 402
petAcc.Visible = false
petAcc.TextScaled = false

local petNameLbl = Instance.new("TextLabel")
petNameLbl.Parent = Pet
petNameLbl.Size = UDim2.new(1, 0, 0, 16)
petNameLbl.Position = UDim2.fromOffset(0, 94)
petNameLbl.BackgroundTransparency = 1
petNameLbl.Text = S.petName
petNameLbl.TextColor3 = Color3.fromRGB(255, 230, 150)
petNameLbl.TextStrokeTransparency = 0.35
petNameLbl.Font = ActiveFont
petNameLbl.TextSize = 13
petNameLbl.ZIndex = 403

-- большой читаемый бабл над котом
local petBubbleFrame = Instance.new("Frame")
petBubbleFrame.Name = "PetBubble"
petBubbleFrame.Parent = Pet
petBubbleFrame.Size = UDim2.fromOffset(140, 36)
petBubbleFrame.Position = UDim2.fromOffset(-25, -42)
petBubbleFrame.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
petBubbleFrame.BackgroundTransparency = 0.15
petBubbleFrame.BorderSizePixel = 0
petBubbleFrame.Visible = false
petBubbleFrame.ZIndex = 410
Instance.new("UICorner", petBubbleFrame).CornerRadius = UDim.new(0, 8)
local petBubbleStroke = Instance.new("UIStroke", petBubbleFrame)
petBubbleStroke.Color = Color3.fromRGB(255, 200, 80)
petBubbleStroke.Thickness = 1.5

local petBubble = Instance.new("TextLabel")
petBubble.Parent = petBubbleFrame
petBubble.Size = UDim2.new(1, -10, 1, -4)
petBubble.Position = UDim2.fromOffset(5, 2)
petBubble.BackgroundTransparency = 1
petBubble.Text = ""
petBubble.TextColor3 = Color3.fromRGB(255, 240, 180)
petBubble.TextStrokeTransparency = 0.5
petBubble.Font = ActiveFont
petBubble.TextSize = 14
petBubble.TextWrapped = true
petBubble.ZIndex = 411

-- полоски прямо над головой
local hungerBarBg = Instance.new("Frame")
hungerBarBg.Parent = Pet
hungerBarBg.Size = UDim2.fromOffset(56, 5)
hungerBarBg.Position = UDim2.fromOffset(17, 80)
hungerBarBg.BackgroundColor3 = Color3.fromRGB(40, 20, 10)
hungerBarBg.BorderSizePixel = 0
hungerBarBg.ZIndex = 404
Instance.new("UICorner", hungerBarBg).CornerRadius = UDim.new(1, 0)

local hungerBar = Instance.new("Frame")
hungerBar.Parent = hungerBarBg
hungerBar.Size = UDim2.fromScale(1, 1)
hungerBar.BackgroundColor3 = Color3.fromRGB(255, 160, 50)
hungerBar.BorderSizePixel = 0
hungerBar.ZIndex = 405
Instance.new("UICorner", hungerBar).CornerRadius = UDim.new(1, 0)

local thirstBarBg = Instance.new("Frame")
thirstBarBg.Parent = Pet
thirstBarBg.Size = UDim2.fromOffset(56, 5)
thirstBarBg.Position = UDim2.fromOffset(17, 86)
thirstBarBg.BackgroundColor3 = Color3.fromRGB(10, 25, 40)
thirstBarBg.BorderSizePixel = 0
thirstBarBg.ZIndex = 404
Instance.new("UICorner", thirstBarBg).CornerRadius = UDim.new(1, 0)

local thirstBar = Instance.new("Frame")
thirstBar.Parent = thirstBarBg
thirstBar.Size = UDim2.fromScale(1, 1)
thirstBar.BackgroundColor3 = Color3.fromRGB(80, 180, 255)
thirstBar.BorderSizePixel = 0
thirstBar.ZIndex = 405
Instance.new("UICorner", thirstBar).CornerRadius = UDim.new(1, 0)

-- полоска сквирта (розовая)
local squirtBarBg = Instance.new("Frame")
squirtBarBg.Parent = Pet
squirtBarBg.Size = UDim2.fromOffset(56, 5)
squirtBarBg.Position = UDim2.fromOffset(17, 74)
squirtBarBg.BackgroundColor3 = Color3.fromRGB(40, 15, 30)
squirtBarBg.BorderSizePixel = 0
squirtBarBg.ZIndex = 404
Instance.new("UICorner", squirtBarBg).CornerRadius = UDim.new(1, 0)
local squirtBar = Instance.new("Frame")
squirtBar.Parent = squirtBarBg
squirtBar.Size = UDim2.fromScale(0, 1)
squirtBar.BackgroundColor3 = Color3.fromRGB(255, 120, 180)
squirtBar.BorderSizePixel = 0
squirtBar.ZIndex = 405
Instance.new("UICorner", squirtBar).CornerRadius = UDim.new(1, 0)

local petTarget = UDim2.fromOffset(180, 280)
State.lastPatTime = tick()
State.petSayToken = 0
State.petSitting = false
State.lastPetComment = 0
State.petDragging = false
State.petMoved = false
local petDragStart, petStartPos = nil, nil

local function petSay(text, holdSec)
	if not text or text == "" then return end
	holdSec = holdSec or 3.2
	State.petSayToken = State.petSayToken + 1
	local myTok = State.petSayToken
	petBubble.Text = text
	petBubbleFrame.Visible = true
	local len = math.clamp(#tostring(text) * 8 + 24, 90, 220)
	local h = (#tostring(text) > 28) and 48 or 36
	petBubbleFrame.Size = UDim2.fromOffset(len, h)
	local pw = Pet.AbsoluteSize.X > 0 and Pet.AbsoluteSize.X or 90
	petBubbleFrame.Position = UDim2.fromOffset(math.floor((pw - len) / 2), -h - 6)
	task.delay(holdSec, function()
		if myTok == State.petSayToken and petBubble.Text == text then
			petBubble.Text = ""
			petBubbleFrame.Visible = false
		end
	end)
end

-- стиль речи по полу
local function getSpeechStyle()
	local g = S.petGender or "Female"
	local n = S.petName or "Kitty"
	local en = (S.lang == "en")
	if g == "Male" then
		if en then
			return {
				idle = {"bored, bro", "when we drop?", "im watching", "come on", "whats up", "waiting", "hm"},
				kill = {"clean", "nice kill", "another one", "nice", "wow", "gg", "hard"},
				pat = {"mrr", "ok", "more", "feels good", "thanks", "ok"},
				hungry = {"im hungry", "feed me", "need food"},
				thirsty = {"thirsty", "need water", "dry"},
				food = {"yum", "tasty", "nice"},
				milk = {"glug", "ok", "thanks"},
				name = function(nm) return "im " .. nm end,
				acc = {"new look, clean", "style", "ok"},
				reply = {
					hello = {"yo", "sup", "hey", "what"},
					love = {"you too bro", "heh thanks", "likewise"},
					how = {"im fine", "holding base", "watching kills", "a bit hungry"},
					name = {"im " .. n, "name is " .. n},
					insult = {"you first", "chill", "bro calm down", "whatever", "get lost", "weak", "mad?"},
					sorry = {"its fine", "ok", "all good", "happens"},
					praise = {"thanks", "i know", "heh", "clean"},
					default = {"hm", "dont get it", "what", "ok", "and?", "so", "say it normal"},
				},
			}
		end
		return {
			idle = {"скучно, братан", "когда килл?", "я на чеку", "давай уже", "че как", "ждём", "хм"},
			kill = {"красава", "чистый килл", "ещё одного", "nice", "вау", "gg", "жёстко"},
			pat = {"муур", "норм", "ещё", "приятно", "спасибо", "ок"},
			hungry = {"жрать охота", "голодный я", "покорми"},
			thirsty = {"пить хочу", "воды бы", "засуха"},
			food = {"няма", "вкусно", "зачёт"},
			milk = {"бульк", "норм", "спасибо"},
			name = function(nm) return "я " .. nm end,
			acc = {"новый лук, зачёт", "о, стиль", "норм"},
			reply = {
				hello = {"йо", "здарова", "прив", "че надо"},
				love = {"взаимно, братан", "хех, спасибо", "ты тоже ничего"},
				how = {"норм", "базой занимаюсь", "слежу за киллами", "голодный чуть"},
				name = {"я " .. n, "меня " .. n .. " зовут"},
				insult = {"сам такой", "че ты начинаешь", "спокойнее, братан", "ой всё", "да пошёл ты", "ахаха слабак", "обиделся чтоли"},
				sorry = {"ладно, проехали", "ок", "норм", "бывает"},
				praise = {"спасибо", "знаю", "хех", "зачёт"},
				default = {"хм", "не понял", "че", "ок", "и?", "ну и", "говори нормально"},
			},
		}
	elseif g == "Other" then
		if en then
			return {
				idle = {"~bored~", "when kill?..", "im here", "hehe", "👀", "meow?"},
				kill = {"oh!", "kill!", "wow~", "gg", "more~", "clean"},
				pat = {"meow~", "hehe", "more...", "nice~", "purr"},
				hungry = {"hungry...", "feed me pls", "nom?"},
				thirsty = {"thirsty...", "need milk", "dry"},
				food = {"nom~", "tasty!", "more ok"},
				milk = {"glug~", "mmm", "thanks~"},
				name = function(nm) return "im — " .. nm .. " ~" end,
				acc = {"pretty~", "new style!", "love it"},
				reply = {
					hello = {"hiiii~", "meow!", "yo~", "hehe hi"},
					love = {"love you too~", "purr ❤️", "same~"},
					how = {"good~", "watching you", "a bit hungry", "great!"},
					name = {"im " .. n .. "~", "called " .. n},
					insult = {"ow...", "why~", "rude(", "hehe ok", "you too", "dont(", "hurt..."},
					sorry = {"forgiven~", "ok hehe", "ok~", "all good"},
					praise = {"hehe thanks", "i know~", "purr", "love compliments"},
					default = {"meow?", "hm~", "dont get it...", "huh?", "what", "again"},
				},
			}
		end
		return {
			idle = {"~скучно~", "когда килл?..", "я тут", "хихи", "👀", "мяу?"},
			kill = {"о!", "килл!", "вау~", "gg", "ещё~", "чистый"},
			pat = {"мяу~", "хихи", "ещё...", "приятно~", "мурр"},
			hungry = {"голод...", "покорми пж", "ням?"},
			thirsty = {"пить...", "молочка бы", "жажда"},
			food = {"ням~", "вкусно!", "ещё можно"},
			milk = {"бульк~", "ммм", "спасибо~"},
			name = function(nm) return "я — " .. nm .. " ~" end,
			acc = {"красиво~", "новый стиль!", "люблю"},
			reply = {
				hello = {"привееет~", "мяу!", "йоу~", "хихи привет"},
				love = {"и я тебя~", "мурр ❤️", "взаимно~"},
				how = {"хорошо~", "слежу за тобой", "голодный чуть-чуть", "отлично!"},
				name = {"я " .. n .. "~", "зовут " .. n},
				insult = {"ой...", "за что~", "грубо(", "хихи ладно", "сама/сам такой", "не надо так(", "обидно..."},
				sorry = {"прощаю~", "ладно хихи", "ок~", "всё хорошо"},
				praise = {"хихи спасибо", "знаю~", "мурр", "люблю комплименты"},
				default = {"мяу?", "хм~", "не понял...", "а?", "че это", "повтории"},
			},
		}
	else -- Female
		if en then
			return {
				idle = {"bored...", "when kill?", "im watching", "meow", "you there?", "hehe", "come on"},
				kill = {"got them!", "nice", "another one", "clean", "wow", "gg", "good job"},
				pat = {"meow~", "pat pat", "purrr", "more...", "feels nice", "thanks", "love"},
				hungry = {"hungry...", "feed me", "i want food"},
				thirsty = {"thirsty...", "need milk", "dry"},
				food = {"nom nom!", "tasty~", "thanks!"},
				milk = {"glug~", "mmm", "thanks~"},
				name = function(nm) return "my name is " .. nm end,
				acc = {"new look!", "pretty~", "does it suit me?"},
				reply = {
					hello = {"hii~", "meow!", "hello!", "yo hehe"},
					love = {"love you too~", "purr ❤️", "same!", "loveee"},
					how = {"good~", "watching kills", "a bit hungry", "great, you?"},
					name = {"im " .. n .. "~", "my name is " .. n},
					insult = {"rude", "hey", "whatever", "dont", "be nice", "weak", "shut it", "mean("},
					sorry = {"forgiven~", "ok fine", "hehe ok", "this time ok"},
					praise = {"hehe thanks", "i know~", "purr", "say more"},
					default = {"meow?", "hm...", "dont get it", "huh?", "what", "say clearer", "and?"},
				},
			}
		end
		return {
			idle = {"скучно...", "когда килл?", "я слежу", "мяу", "ты тут?", "хихи", "давай давай"},
			kill = {"убил!", "красава", "ещё одного", "чистый", "вау", "gg", "умничка"},
			pat = {"мяу~", "pat pat", "муррр", "ещё...", "приятно", "спасибо", "люблю"},
			hungry = {"голодная...", "покорми меня", "кушать хочу"},
			thirsty = {"пить хочу...", "молочка бы", "жажда"},
			food = {"ням ням!", "вкусно~", "спасибо!"},
			milk = {"бульк~", "ммм", "спасибо~"},
			name = function(nm) return "меня зовут " .. nm end,
			acc = {"новый лук!", "красиво~", "мне идёт?"},
			reply = {
				hello = {"приветик~", "мяу!", "привет!", "йоу хихи"},
				love = {"и я тебя~", "мурр ❤️", "взаимно!", "люблюю"},
				how = {"хорошо~", "слежу за киллами", "чуть голодная", "отлично, а ты?"},
				name = {"я " .. n .. "~", "меня зовут " .. n},
				insult = {"сама такая", "бык", "ой всё", "пошёл нахуй", "не груби мне", "ахаха слабый", "заткнись", "грубиян("},
				sorry = {"прощаю~", "ладно уж", "хихи ок", "в этот раз прощу"},
				praise = {"хихи спасибо", "знаю~", "мурр", "ещё говори"},
				default = {"мяу?", "хм...", "не поняла", "а?", "че", "говори яснее", "и?"},
			},
		}
	end
end

local function updatePetVisuals()
	petNameLbl.Text = S.petName
	-- аксессуары отключены (эмодзи в Roblox не садятся ровно)
	if petAcc then
		petAcc.Text = ""
		petAcc.Visible = false
	end
	S.petAccessory = "None"
	hungerBar.Size = UDim2.fromScale(math.clamp(S.petHunger / 100, 0, 1), 1)
	thirstBar.Size = UDim2.fromScale(math.clamp(S.petThirst / 100, 0, 1), 1)
	if squirtBar then
		squirtBar.Size = UDim2.fromScale(math.clamp(State.petArousal / 100, 0, 1), 1)
		squirtBar.BackgroundColor3 = State.petArousal >= 90 and Color3.fromRGB(255, 80, 140) or Color3.fromRGB(255, 120, 180)
	end
	hungerBar.BackgroundColor3 = S.petHunger < 25 and Color3.fromRGB(255, 60, 60) or Color3.fromRGB(255, 160, 50)
	thirstBar.BackgroundColor3 = S.petThirst < 25 and Color3.fromRGB(255, 60, 60) or Color3.fromRGB(80, 180, 255)
end

local function randomPetPos()
	local vp = camera.ViewportSize
	local x = math.random(50, math.max(100, vp.X - 140))
	local y = math.random(100, math.max(150, vp.Y - 170))
	return UDim2.fromOffset(x, y)
end

local patSounds = {
	"rbxassetid://9113826548",
	"rbxassetid://9114227567",
	"rbxassetid://9120384208",
	"rbxassetid://9113889427",
	"rbxassetid://12222216",
}

local function playPatSound()
	task.spawn(function()
		for _, id in ipairs(patSounds) do
			local ok = pcall(function()
				local s = Instance.new("Sound")
				s.SoundId = id
				s.Volume = 1.8
				s.PlaybackSpeed = 1.15
				s.Parent = workspace
				s:Play()
				Debris:AddItem(s, 3)
			end)
			if ok then break end
		end
	end)
end

unlockAch = function(id)
	for _, a in ipairs(petAchievements) do
		if a.id == id and not a.done then
			a.done = true
			showAchievement("🐱 " .. ((S.lang == "en" and a.nameEn) or a.name), (S.lang == "en" and a.descEn) or a.desc)
			if refreshAchieveList then task.defer(refreshAchieveList) end
			return true
		end
	end
	return false
end

applyPetScale = function()
	local t = math.clamp(State.petGrowth / 100, 0, 1)
	local w = math.floor(90 + t * 55)
	local h = math.floor(110 + t * 65)
	Pet.Size = UDim2.fromOffset(w, h)
	local face = math.floor(80 + t * 42)
	local faceX = math.floor((w - face) / 2)
	local faceY = math.floor(14 + t * 4)
	if petFace then
		petFace.Size = UDim2.fromOffset(face, face)
		petFace.Position = UDim2.fromOffset(faceX, faceY)
		petFace.TextSize = math.floor(52 + t * 20)
	end
	if petNameLbl then
		petNameLbl.Size = UDim2.new(1, 0, 0, 16)
		petNameLbl.Position = UDim2.fromOffset(0, h - 18)
		petNameLbl.TextSize = math.floor(12 + t * 3)
	end
	-- бары над именем, не над шляпой
	local barW = math.floor(56 + t * 16)
	if hungerBarBg then
		hungerBarBg.Size = UDim2.fromOffset(barW, 5)
		hungerBarBg.Position = UDim2.fromOffset(math.floor((w - barW) / 2), h - 30)
	end
	if thirstBarBg then
		thirstBarBg.Size = UDim2.fromOffset(barW, 5)
		thirstBarBg.Position = UDim2.fromOffset(math.floor((w - barW) / 2), h - 24)
	end
	if squirtBarBg then
		squirtBarBg.Size = UDim2.fromOffset(barW, 5)
		squirtBarBg.Position = UDim2.fromOffset(math.floor((w - barW) / 2), h - 36)
	end
	if petBubbleFrame then
		petBubbleFrame.Position = UDim2.fromOffset(math.floor((w - 140) / 2), -40)
	end
	updatePetVisuals()
end

addGrowth = function(amount)
	local old = State.petGrowth
	State.petGrowth = math.min(100, State.petGrowth + amount)
	applyPetScale()
	if old < 25 and State.petGrowth >= 25 then unlockAch("growth_25") end
	if old < 50 and State.petGrowth >= 50 then unlockAch("growth_50") end
	if old < 100 and State.petGrowth >= 100 then unlockAch("growth_100") end
end

-- ===== relationship helpers =====
local function addRelationship(n)
	S.relationship = math.clamp((S.relationship or 0) + n, 0, 100)
end

local function startMiniGame()
	if State.miniGameActive or not S.petEnabled then return end
	State.miniGameActive = true
	petSay(S.lang == "en" and "catch me!" or "поймай!")
	local ball = Instance.new("TextButton")
	ball.Parent = Screen
	ball.Size = UDim2.fromOffset(36, 36)
	ball.BackgroundTransparency = 1
	ball.Text = "🧶"
	ball.TextSize = 28
	ball.ZIndex = 550
	ball.AutoButtonColor = false
	local vp = camera.ViewportSize
	ball.Position = UDim2.fromOffset(math.random(40, math.max(80, vp.X - 80)), math.random(80, math.max(120, vp.Y - 120)))
	local hops = 0
	local conn
	conn = RunService.Heartbeat:Connect(function()
		if not ball.Parent then return end
		if hops % 20 == 0 then
			local x = math.random(40, math.max(80, vp.X - 80))
			local y = math.random(80, math.max(120, vp.Y - 120))
			TweenService:Create(ball, TweenInfo.new(0.35), {Position = UDim2.fromOffset(x, y)}):Play()
		end
		hops = hops + 1
	end)
	local done = false
	local function finish(win)
		if done then return end
		done = true
		State.miniGameActive = false
		if conn then conn:Disconnect() end
		ball:Destroy()
		if win then
			addRelationship(4)
			addGrowth(1)
			petSay(S.lang == "en" and "nice catch!" or "поймал!")
			showAchievement(S.lang == "en" and "Mini-game" or "Мини-игра", S.lang == "en" and "Caught the yarn" or "Поймал клубок")
		else
			petSay(S.lang == "en" and "too slow~" or "медленно~")
		end
	end
	ball.MouseButton1Click:Connect(function() finish(true) end)
	task.delay(8, function() if not done then finish(false) end end)
end

local function askPetAI(prompt)
	petSay(S.lang == "en" and "ai removed" or "AI убран")
end


local function spawnPatWords()
	for i = 1, math.random(3, 6) do
		local t = Instance.new("TextLabel")
		t.Parent = Screen
		t.Size = UDim2.fromOffset(55, 24)
		t.Position = UDim2.fromOffset(Pet.AbsolutePosition.X + 10, Pet.AbsolutePosition.Y + 5)
		t.BackgroundTransparency = 1
		t.Text = "pat"
		t.TextColor3 = Color3.fromRGB(255, 150, 200)
		t.TextStrokeTransparency = 0.25
		t.Font = ActiveFont
		t.TextSize = 17
		t.ZIndex = 450
		t.Rotation = math.random(-35, 35)
		local ox = math.random(-55, 55)
		local oy = math.random(-100, -35)
		TweenService:Create(t, TweenInfo.new(1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = UDim2.fromOffset(t.Position.X.Offset + ox, t.Position.Y.Offset + oy),
			TextTransparency = 1,
			TextStrokeTransparency = 1
		}):Play()
		task.delay(1.05, function() t:Destroy() end)
	end
end

local function spawnSplash()
	-- капли снизу кота, летят вниз/в стороны
	local px = Pet.AbsolutePosition.X + Pet.AbsoluteSize.X / 2
	local py = Pet.AbsolutePosition.Y + Pet.AbsoluteSize.Y - 8
	local count = math.random(5, 9) + math.floor(State.petArousal / 20)
	for i = 1, count do
		local t = Instance.new("TextLabel")
		t.Parent = Screen
		t.Size = UDim2.fromOffset(28, 28)
		t.Position = UDim2.fromOffset(px - 14, py - 10)
		t.BackgroundTransparency = 1
		t.Text = "💦"
		t.TextSize = math.random(14, 24)
		t.Font = ActiveFont
		t.ZIndex = 460
		t.Rotation = math.random(-30, 30)
		local ox = math.random(-55, 55)
		local oy = math.random(25, 95) -- вниз
		TweenService:Create(t, TweenInfo.new(0.75 + math.random() * 0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = UDim2.fromOffset(px - 14 + ox, py - 10 + oy),
			TextTransparency = 1,
			Rotation = t.Rotation + math.random(-25, 25)
		}):Play()
		task.delay(1.25, function() t:Destroy() end)
	end
end

-- сквирт: белые капли сверху (10%=1 ... 100%=ливень на весь экран)
State.lastSquirtTier = 0
State.squirtBusy = false
local SQUIRT_DROPS = {
	[10] = 1, [20] = 2, [30] = 4, [40] = 6, [50] = 8,
	[60] = 12, [70] = 16, [80] = 24, [90] = 40, [100] = 0,
}

local function makeWhiteDrop(parent, w, h, z)
	local d = Instance.new("Frame")
	d.Parent = parent
	d.Size = UDim2.fromOffset(w, h)
	d.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	d.BackgroundTransparency = 0.05
	d.BorderSizePixel = 0
	d.ZIndex = z or 800
	Instance.new("UICorner", d).CornerRadius = UDim.new(1, 0)
	return d
end

local function spawnTopDrops(count)
	local vp = camera.ViewportSize
	count = math.max(1, math.floor(count))
	for i = 1, count do
		local sz = math.random(10, 18)
		local d = makeWhiteDrop(Screen, sz, math.floor(sz * 1.35), 850)
		local x = math.random(8, math.max(16, math.floor(vp.X - 20)))
		d.Position = UDim2.fromOffset(x, -sz - 10)
		local fallY = math.random(math.floor(vp.Y * 0.4), math.floor(vp.Y * 0.98))
		local dx = math.random(-30, 30)
		TweenService:Create(d, TweenInfo.new(0.85 + math.random() * 0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Position = UDim2.fromOffset(x + dx, fallY),
			BackgroundTransparency = 0.85,
			Size = UDim2.fromOffset(math.max(4, sz - 4), math.floor(sz * 1.8)),
		}):Play()
		task.delay(1.6, function() if d and d.Parent then d:Destroy() end end)
	end
end

local function fullScreenSquirt()
	if State.squirtBusy then return end
	State.squirtBusy = true
	local vp = camera.ViewportSize
	local veil = Instance.new("Frame")
	veil.Name = "SquirtVeil"
	veil.Parent = Screen
	veil.Size = UDim2.fromScale(1, 1)
	veil.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	veil.BackgroundTransparency = 0.72
	veil.BorderSizePixel = 0
	veil.ZIndex = 840
	-- плотный белый дождь сверху вниз
	for i = 1, 120 do
		task.delay(i * 0.012, function()
			if not Screen or not Screen.Parent then return end
			local sz = math.random(12, 26)
			local d = makeWhiteDrop(Screen, sz, math.floor(sz * 1.5), 860)
			local x = math.random(-10, math.max(1, math.floor(vp.X + 10)))
			d.Position = UDim2.fromOffset(x, -sz - 20)
			TweenService:Create(d, TweenInfo.new(0.9 + math.random() * 0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				Position = UDim2.fromOffset(x + math.random(-40, 40), vp.Y + 30),
				BackgroundTransparency = 0.4,
				Size = UDim2.fromOffset(math.max(6, sz - 2), math.floor(sz * 2.2)),
			}):Play()
			task.delay(1.9, function() if d and d.Parent then d:Destroy() end end)
		end)
	end
	petSay(S.lang == "en" and "thank you :3 💋" or "спасибо тебе. :3 💋", 7.5)
	-- поцелуй на весь экран
	task.delay(0.55, function()
		if not Screen or not Screen.Parent then return end
		local kissLayer = Instance.new("Frame")
		kissLayer.Name = "FullKiss"
		kissLayer.Parent = Screen
		kissLayer.Size = UDim2.fromScale(1, 1)
		kissLayer.BackgroundColor3 = Color3.fromRGB(255, 120, 160)
		kissLayer.BackgroundTransparency = 0.55
		kissLayer.BorderSizePixel = 0
		kissLayer.ZIndex = 900
		local big = Instance.new("TextLabel")
		big.Parent = kissLayer
		big.Size = UDim2.fromScale(1, 1)
		big.BackgroundTransparency = 1
		big.Text = "💋"
		big.TextScaled = true
		big.Font = Enum.Font.GothamBold
		big.ZIndex = 901
		big.TextTransparency = 0.15
		-- лёгкий "пульс"
		big.Size = UDim2.fromScale(0.4, 0.4)
		big.Position = UDim2.fromScale(0.3, 0.3)
		TweenService:Create(big, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Size = UDim2.fromScale(1, 1),
			Position = UDim2.fromScale(0, 0),
		}):Play()
		-- мелкие сердечки
		for i = 1, 18 do
			task.delay(i * 0.04, function()
				if not kissLayer.Parent then return end
				local h = Instance.new("TextLabel")
				h.Parent = kissLayer
				h.Size = UDim2.fromOffset(40, 40)
				h.BackgroundTransparency = 1
				h.Text = (i % 2 == 0) and "💋" or "❤️"
				h.TextSize = math.random(22, 40)
				h.ZIndex = 902
				local x = math.random(0, math.max(1, math.floor(vp.X - 40)))
				local y = math.random(0, math.max(1, math.floor(vp.Y - 40)))
				h.Position = UDim2.fromOffset(x, y)
				h.TextTransparency = 0
				TweenService:Create(h, TweenInfo.new(1.1), {
					Position = UDim2.fromOffset(x + math.random(-60, 60), y - math.random(40, 120)),
					TextTransparency = 1,
					Rotation = math.random(-30, 30),
				}):Play()
				task.delay(1.2, function() if h then h:Destroy() end end)
			end)
		end
		if S.petEnabled then petSay(S.lang == "en" and "*kiss*" or "*чмок*") end
		task.delay(1.6, function()
			if kissLayer and kissLayer.Parent then
				TweenService:Create(kissLayer, TweenInfo.new(0.5), {BackgroundTransparency = 1}):Play()
				if big then TweenService:Create(big, TweenInfo.new(0.5), {TextTransparency = 1}):Play() end
				task.delay(0.55, function() if kissLayer and kissLayer.Parent then kissLayer:Destroy() end end)
			end
		end)
	end)
	task.delay(3.4, function()
		if veil and veil.Parent then
			TweenService:Create(veil, TweenInfo.new(0.7), {BackgroundTransparency = 1}):Play()
			task.delay(0.8, function() if veil and veil.Parent then veil:Destroy() end end)
		end
		State.petArousal = 15
		State.lastSquirtTier = 0
		State.squirtBusy = false
	end)
end

local function triggerSquirtEffects(oldA, newA)
	for thr = 10, 100, 10 do
		if oldA < thr and newA >= thr and thr > State.lastSquirtTier then
			State.lastSquirtTier = thr
			pcall(function() petSay(getMoan()) end)
			if thr >= 100 then
				fullScreenSquirt()
			else
				local n = SQUIRT_DROPS[thr] or math.floor(thr / 10)
				spawnTopDrops(n)
			end
		end
	end
end

local eggplantMoans = {
	Female = {
		low = {"нн...", "ах", "стой~", "ммф"},
		mid = {"а-ах~", "ннх...", "ммф~", "не туда... ах!", "стой~ ах"},
		high = {"а-а-ах~", "глубже!", "ещё~", "я-я не могу~", "ммф!!", "хаа~"},
	},
	Male = {
		low = {"хн", "мх", "стой"},
		mid = {"хн...", "бл...", "аах", "ннх"},
		high = {"аах", "чёрт...", "ещё", "блять..."},
	},
	Other = {
		low = {"нн~", "ах", "стой~"},
		mid = {"а-ах~", "ммн~", "ннх...", "хии~"},
		high = {"а-а~!", "ещё~", "ммф!!", "хаа~"},
	},
}

local function getMoan()
	local g = S.petGender or "Female"
	local pack = eggplantMoans[g] or eggplantMoans.Female
	local tier = State.petArousal >= 70 and "high" or (State.petArousal >= 35 and "mid" or "low")
	local list = pack[tier]
	return list[math.random(1, #list)]
end

-- arousal decay
task.spawn(function()
	while Screen.Parent do
		task.wait(2.5)
		if State.petArousal > 0 then
			State.petArousal = math.max(0, State.petArousal - 3)
		end
	end
end)

-- ревность: долго не гладил
task.spawn(function()
	while Screen.Parent do
		task.wait(12)
		if S.petEnabled and not State.petSleeping then
			local idle = tick() - (State.lastPatTime or tick())
			if idle > 75 and tick() - State.lastPetComment > 14 then
				State.lastPetComment = tick()
				local lines = S.lang == "en" and {"hey... ignore me?", "pat me already", "jealous...", "where are you?"}
					or {"эй... забыл меня?", "погладь уже", "я ревную...", "куда пропал?"}
				petSay(lines[math.random(1, #lines)], 4)
				S.relationship = math.max(0, (S.relationship or 0) - 1)
			end
		end
		if S.petEnabled then
			pcall(updatePetVisuals)
		end
	end
end)

local function resetPetFace()
	if petFace and petFace.Parent then
		petFace.Text = "🐱"
		petFace.Rotation = 0
	end
	State.petSitting = false
	pcall(updatePetVisuals)
end

local function doPat()
	if not S.petEnabled then return end
	if State.petSleeping then
		petSay(S.lang == "en" and "zzz..." or "хрр...")
		return
	end
	-- 🍆/🍌 обрабатываем даже если "сидит" (анти-зависание)
	local isInsert = State.holdingEggplant or State.holdingBanana
	if State.petSitting and not isInsert and not State.holdingFood and not State.holdingMilk then return end
	if State.holdingFood then
		S.petHunger = math.min(100, S.petHunger + 35)
		updatePetVisuals()
		local st = getSpeechStyle()
		petSay(st.food[math.random(1, #st.food)])
		playPatSound()
		clearHolding()
		petStats.feeds = petStats.feeds + 1
		addGrowth(1.2)
		addRelationship(2)
		unlockAch("first_feed")
		return
	end
	if State.holdingMilk then
		S.petThirst = math.min(100, S.petThirst + 40)
		updatePetVisuals()
		local st = getSpeechStyle()
		petSay(st.milk[math.random(1, #st.milk)])
		playPatSound()
		clearHolding()
		petStats.feeds = petStats.feeds + 1
		addGrowth(1.0)
		unlockAch("first_feed")
		return
	end
	if State.holdingEggplant or State.holdingBanana then
		if tick() - State.lastInsertTime < INSERT_CD then
			return
		end
		State.lastInsertTime = tick()
		-- сразу планируем сброс морды (даже если дальше ошибка)
		task.delay(0.9, resetPetFace)
		local oldA = State.petArousal
		State.petArousal = math.min(100, State.petArousal + 12 + math.random(0, 8))
		petStats.inserts = petStats.inserts + 1
		pcall(function() addGrowth(2.5) end)
		pcall(function() unlockAch("first_insert") end)
		if petStats.inserts >= 25 then pcall(function() unlockAch("insert_25") end) end
		State.petSitting = true
		if petFace then
			petFace.Text = "🐈"
			petFace.Rotation = 0
		end
		pcall(updatePetVisuals)
		pcall(playPatSound)
		pcall(spawnSplash)
		pcall(function() petSay(getMoan()) end)
		pcall(function() triggerSquirtEffects(oldA, State.petArousal) end)
		task.delay(0.35, function()
			pcall(spawnSplash)
		end)
		task.delay(1.0, function()
			resetPetFace()
			if State.petArousal >= 80 and State.petArousal < 100 and math.random() < 0.3 then
				task.delay(0.3, function()
					if S.petEnabled then petSay("хн... подожди...") end
				end)
			end
		end)
		return
	end
	State.petSitting = true
	if petFace then
		petFace.Text = "🐈"
		petFace.Rotation = 0
	end
	Pet.Rotation = 0
	pcall(updatePetVisuals)
	pcall(playPatSound)
	pcall(spawnPatWords)
	pcall(function()
		local st = getSpeechStyle()
		petSay(st.pat[math.random(1, #st.pat)])
	end)
	petStats.pats = petStats.pats + 1
	pcall(function() addGrowth(0.4) end)
	pcall(function() addRelationship(1.5) end)
	pcall(function() unlockAch("first_pat") end)
	if petStats.pats >= 50 then pcall(function() unlockAch("pat_50") end) end
	task.delay(1.0, resetPetFace)
end

Pet.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		State.petDragging = true
		State.petMoved = false
		petDragStart = input.Position
		petStartPos = Pet.Position
	end
end)

UIS.InputChanged:Connect(function(input)
	if State.petDragging and input.UserInputType == Enum.UserInputType.MouseMovement then
		local d = input.Position - petDragStart
		if d.Magnitude > 7 then
			State.petMoved = true
			Pet.Position = UDim2.fromOffset(petStartPos.X.Offset + d.X, petStartPos.Y.Offset + d.Y)
			petTarget = Pet.Position
		end
	end
end)

UIS.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 and State.petDragging then
		State.petDragging = false
		if not State.petMoved then doPat() end
	end
end)


-- предметы на курсоре
clearHolding = function()
	State.holdingFood = false
	State.holdingMilk = false
	State.holdingEggplant = false
	State.holdingBanana = false
	if cursorItem then cursorItem:Destroy() cursorItem = nil end
end

local function startHolding(kind)
	clearHolding()
	State.holdingFood = (kind == "food")
	State.holdingMilk = (kind == "milk")
	State.holdingEggplant = (kind == "eggplant")
	State.holdingBanana = (kind == "banana")
	local icons = { food = "🍖", milk = "🥛", eggplant = "🍆", banana = "🍌" }
	local reacts = { food = "еда?!", milk = "молочко?!", eggplant = "э-эй...!", banana = "б-банан?.." }
	cursorItem = Instance.new("TextLabel")
	cursorItem.Name = "CursorItem"
	cursorItem.Parent = Screen
	cursorItem.Size = UDim2.fromOffset(40, 40)
	cursorItem.BackgroundTransparency = 1
	cursorItem.Text = icons[kind] or "?"
	cursorItem.TextSize = 32
	cursorItem.Font = ActiveFont
	cursorItem.TextColor3 = Color3.fromRGB(255, 255, 255)
	cursorItem.ZIndex = 600
	cursorItem.Position = UDim2.fromOffset(mouse.X + 14, mouse.Y + 14)
	petSay(reacts[kind] or "?!")
end

RunService.RenderStepped:Connect(function()
	if cursorItem then
		cursorItem.Position = UDim2.fromOffset(mouse.X + 14, mouse.Y + 14)
	end
end)

-- Голод/жажда медленнее (~12 мин до пустого)
task.spawn(function()
	while Screen.Parent do
		task.wait(8)
		if S.petEnabled then
			S.petHunger = math.max(0, S.petHunger - 0.6)
			S.petThirst = math.max(0, S.petThirst - 0.7)
			updatePetVisuals()
			local st = getSpeechStyle()
			if S.petHunger < 15 and tick() - State.lastPetComment > 8 then
				petSay(st.hungry[math.random(1, #st.hungry)])
				State.lastPetComment = tick()
			elseif S.petThirst < 15 and tick() - State.lastPetComment > 8 then
				petSay(st.thirsty[math.random(1, #st.thirsty)])
				State.lastPetComment = tick()
			end
		end
	end
end)

task.spawn(function()
	local lastMove = 0
	while Screen.Parent do
		if S.petEnabled then
			Pet.Visible = true
			if not State.petSitting and not S.petFrozen and not State.petDragging and not State.petSleeping then
				if tick() - lastMove > math.random(2.2, 5.0) then
					petTarget = randomPetPos()
					lastMove = tick()
				end
				local cur = Pet.Position
				local nx = cur.X.Offset + (petTarget.X.Offset - cur.X.Offset) * 0.038
				local ny = cur.Y.Offset + (petTarget.Y.Offset - cur.Y.Offset) * 0.038
				Pet.Position = UDim2.fromOffset(nx, ny)
				-- крутим только морду, не весь Pet (иначе улетают бары/аксессуары)
				petFace.Rotation = math.sin(tick() * 2.8) * 4

			else
				petFace.Rotation = 0
			end
		else
			Pet.Visible = false
		end
		task.wait()
	end
end)

task.spawn(function()
	while Screen.Parent do
		task.wait(math.random(9, 16))
		if S.petEnabled and not State.petSitting and tick() - State.lastPetComment > 6 then
			local st = getSpeechStyle()
			petSay(st.idle[math.random(1, #st.idle)])
			State.lastPetComment = tick()
		end
	end
end)

local function getKillSays()
	if S.lang == "en" then
		return {
			Female = {"got them!", "nice~", "another one", "clean", "good job", "wow", "gg", "i saw that!"},
			Male = {"clean", "nice", "another", "nice", "hard", "gg", "wow"},
			Other = {"kill!", "wow~", "gg", "more~", "clean", "oh!"},
		}
	end
	return {
		Female = {"убил!", "красава~", "ещё одного", "чистый", "умничка", "вау", "gg", "я видела!"},
		Male = {"чистый", "красава", "ещё", "nice", "жёстко", "gg", "вау"},
		Other = {"килл!", "вау~", "gg", "ещё~", "чистый", "о!"},
	}
end
local function getStompSays()
	if S.lang == "en" then
		return {
			Female = {"stompp!", "crushed~", "pinned!", "hard stomp", "from above!"},
			Male = {"stomp", "crushed", "from above", "hard", "top"},
			Other = {"stompp~", "top!", "crushed~"},
		}
	end
	return {
		Female = {"стоммп!", "раздавил~", "прижал!", "жёсткий топ", "с ноги!"},
		Male = {"stomp", "раздавил", "с ноги", "жёстко", "топ"},
		Other = {"стоммп~", "топ!", "раздавил~"},
	}
end
local killSays = getKillSays()
local stompSays = getStompSays()

local stompCooldown = {} -- [userId] = tick
local function isAlreadyStomped(char)
	-- уже стомпнут кем угодно — auto stomp не трогает
	if not char then return false end
	local be = char:FindFirstChild("BodyEffects")
	if be then
		local sd = be:FindFirstChild("SDeath")
		if sd and (sd:IsA("BoolValue") or sd:IsA("BoolValue") or typeof(sd.Value) == "boolean") and sd.Value == true then
			return true
		end
		-- иногда после стомпа K.O. false, а труп / ForceField
		local dead = be:FindFirstChild("Dead") or be:FindFirstChild("Deaded")
		if dead and dead.Value == true then return true end
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	-- полный труп без K.O. флага
	if hum and hum.Health <= 0 then
		local be2 = char:FindFirstChild("BodyEffects")
		if be2 then
			local ko = be2:FindFirstChild("K.O") or be2:FindFirstChild("KO")
			if not ko or ko.Value ~= true then
				return true
			end
		end
	end
	return false
end

local function isKnocked(char)
	if not char then return false end
	if isAlreadyStomped(char) then return true end -- для ручного: тоже "лежит"
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health <= 0 then return true end
	local be = char:FindFirstChild("BodyEffects")
	if be then
		local ko = be:FindFirstChild("K.O") or be:FindFirstChild("KO")
		if ko and ko:IsA("BoolValue") and ko.Value == true then return true end
	end
	return false
end

-- кого уже пытались / стомпнули авто-стомпом
local autoStompDone = {} -- [userId] = tick

-- цель для auto stomp: только K.O., ещё НЕ стомпнутый
local function canAutoStompTarget(char, plr)
	if not char then return false end
	if isAlreadyStomped(char) then return false end
	if plr then
		local uid = plr.UserId
		if autoStompDone[uid] and tick() - autoStompDone[uid] < 8 then
			return false
		end
		if stompCooldown[uid] and tick() - stompCooldown[uid] < 5 then
			return false
		end
	end
	local be = char:FindFirstChild("BodyEffects")
	if be then
		local sd = be:FindFirstChild("SDeath")
		if sd and sd.Value == true then return false end
		local ko = be:FindFirstChild("K.O") or be:FindFirstChild("KO")
		if ko and ko:IsA("BoolValue") and ko.Value == true then
			return true
		end
	end
	return false
end

local function registerStomp(victim, reason)
	if not victim or victim == player then return false end
	if API.isFriend(victim) then return false end
	local uid = victim.UserId
	if stompCooldown[uid] and tick() - stompCooldown[uid] < 2.5 then
		return false
	end
	stompCooldown[uid] = tick()
	autoStompDone[uid] = tick()
	State.stompCount = (tonumber(State.stompCount) or 0) + 1
	petStats.stomps = State.stompCount
	-- звук ТОЛЬКО если стомп свой (auto / E / local)
	local localReasons = { auto = true, key_e = true, real_local = true, manual = true }
	if S.soundStompEnabled ~= false and localReasons[tostring(reason or "")] then
		local id = S.soundStompId
		if not id or id == "" then
			id = "rbxassetid://9120662883"
		end
		playGSSound(id, math.max(tonumber(S.soundVolume) or 1, 1))
	end
	local tag = (victim.DisplayName or victim.Name) .. " · #" .. tostring(State.stompCount)
	showAchievement("Stomp!", tag)
	pcall(function() unlockAch("first_stomp") end)
	if State.stompCount >= 10 then pcall(function() unlockAch("stomp_10") end) end
	if S.petEnabled then
		local g = S.petGender or "Female"
		local ss = getStompSays(); local list = ss[g] or ss.Female
		pcall(function() petSay(list[math.random(1, #list)]) end)
		State.lastPetComment = tick()
	end
	return true
end

local function isStompPose(myRoot, myHum, vRoot)
	if not myRoot or not vRoot then return false end
	local dist = (myRoot.Position - vRoot.Position).Magnitude
	if dist > 22 then return false end
	local above = myRoot.Position.Y >= (vRoot.Position.Y - 0.5)
	local inAir = myHum and myHum.FloorMaterial == Enum.Material.Air
	local recentJump = (tick() - (tonumber(S.lastJump) or 0)) < 1.5
	local space = S.spaceHeld
	pcall(function() if UIS:IsKeyDown(Enum.KeyCode.Space) then space = true end end)
	-- рядом и (выше / в воздухе / прыжок / очень близко)
	if dist <= 10 and above then return true end
	if dist <= 18 and above and (inAir or recentJump or space) then return true end
	return false
end

local function onSomeoneDied(victim)
	if victim == player then return end
	local vChar = victim.Character
	local vRoot = vChar and (vChar:FindFirstChild("HumanoidRootPart") or vChar:FindFirstChild("Head") or vChar:FindFirstChildWhichIsA("BasePart"))
	local myChar = player.Character
	local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
	local myHum = myChar and myChar:FindFirstChildOfClass("Humanoid")

	local isStomp = isStompPose(myRoot, myHum, vRoot)

	-- kill streak
	if tick() - (State.lastKillTime or 0) < 8 then
		State.killStreak = (State.killStreak or 0) + 1
	else
		State.killStreak = 1
	end
	State.lastKillTime = tick()

	if isStomp then
		registerStomp(victim, "died")
		return
	end

	-- kill sound только если ты недавно попал по этому игроку
	do
		local uid = victim.UserId
		local myHit = State.myDamageUids and State.myDamageUids[uid]
		local recent = myHit and (tick() - myHit) < 6
		local aimed = State.lastShotUid == uid and (tick() - (State.lastShotAt or 0)) < 2
		if S.soundKillEnabled and (recent or aimed) then
			pcall(function() playGSSound(S.soundKillId, S.soundVolume) end)
		end
		if State.myDamageUids then State.myDamageUids[uid] = nil end
	end
	if S.petEnabled and tick() - State.lastPetComment >= 2.2 then
		State.lastPetComment = tick()
		petStats.kills = petStats.kills + 1
		unlockAch("kill_say")
		if State.killStreak >= 5 then unlockAch("streak_5") end
		local g = S.petGender or "Female"
		local ks = getKillSays(); local list = ks[g] or ks.Female
		if State.killStreak >= 3 then
			petSay((S.lang == "en" and "streak x" or "серия x") .. tostring(State.killStreak) .. "!")
		else
			petSay(list[math.random(1, #list)])
		end
	end
end

updatePetVisuals()
if applyPetScale then applyPetScale() end

-- ================= KNOWN CHEATS =================
local knownCheats = {
	["Swagmode"] = {"swagmode", "swagmode v2", "swagmodev002"},
	["Cysense"] = {"cysense"},
	["RayX"] = {"rayx", "ray x"},
	["Da Hub"] = {"da hub", "dahub"},
	["Exodus"] = {"exodus"},
	["Starhook"] = {"starhook"},
	["Oxide Hub"] = {"oxide hub", "oxidehub", "oxide"},
	["Fiux Hub"] = {"fiux hub", "fiuxhub"},
	["Pluto Hub"] = {"pluto hub", "plutohub"},
	["Azure Modz"] = {"azure", "azure modz", "azuremodz"},
	["Fenix Hub"] = {"fenix hub", "fenixhub"},
	["Hydroxide"] = {"hydroxide"},
	["Eclipse Hub"] = {"eclipse hub", "eclipsehub"},
	["Untrusted Hub"] = {"untrusted hub", "untrustedhub"},
	["Vynixius"] = {"vynixius"},
	["VORTEX GUI"] = {"vortex", "vortex gui"},
	["Fake Macro"] = {"fake macro"},
	["Carl Hub"] = {"carl hub", "carlhub"},
	["TBO"] = {"tbo"},
	["Faded"] = {"faded"},
	["Evons Gui"] = {"evons"},
	["Arctic GUI"] = {"arctic"},
	["Atom Script"] = {"atom"},
	["Kold Boy"] = {"kold boy", "k00lboy"},
	["Nukermode"] = {"nukermode", "nuker"},
	["ELS GUI"] = {"els gui", "els"},
	["Script Buenaso"] = {"buenaso", "yesepic"},
	["Dropear"] = {"dropear"},
	["General Aimbot"] = {"general aimbot"},
	["Animation Pack"] = {"animation pack"},
	["Anti Bag"] = {"anti bag"},
	["Chat Logs"] = {"chat logs"},
	["Custom Weapon Color"] = {"weapon color"},
	["Legendary Gun Skin"] = {"legendary gun skin"},
	["Dupe Cash"] = {"dupe cash"},
	["Headless And Korblox"] = {"headless", "korblox"},
	["Inf Stamina"] = {"inf stamina"},
	["Legit Speed Glitch"] = {"speed glitch"},
	["Lunar Tracker"] = {"lunar tracker"},
	["VisualWorks"] = {"visualworks"},
	["Low GFX"] = {"low gfx"},
	["Da Hood Silent Aim"] = {"silent aim"},
	["Target Aim Script"] = {"target aim"},
	["Hitbox Expander"] = {"hitbox expander"},
	["Kill Notifier"] = {"kill notifier"},
	["Vehicle Mods"] = {"vehicle mods"},
	["Akali notification"] = {"akali"},
	["SilentAimAimLock"] = {"silentaimaimlock", "aimlock"},
	["GameSense"] = {"gamesenseui", "gamesense"},
}

local function scanForCheats()
	local results = {}
	local seen = {}
	local function addResult(plrName, cheatName)
		if plrName == player.Name or plrName == "CoreGui" then return end
		local key = plrName .. "|" .. cheatName
		if not seen[key] then
			seen[key] = true
			table.insert(results, {player = plrName, cheat = cheatName})
		end
	end
	local function checkName(str, owner)
		if not str then return end
		local lower = tostring(str):lower()
		for cheatName, aliases in pairs(knownCheats) do
			for _, alias in ipairs(aliases) do
				if lower:find(alias, 1, true) then
					addResult(owner or "Unknown", cheatName)
				end
			end
		end
	end
	local function scan(container, owner)
		if not container then return end
		pcall(function()
			for _, obj in ipairs(container:GetDescendants()) do
				checkName(obj.Name, owner)
			end
		end)
	end
	pcall(function() scan(player:FindFirstChild("PlayerGui"), player.Name) end)
	pcall(function() scan(CoreGui, "CoreGui") end)
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= player then
			pcall(function() scan(plr:FindFirstChild("PlayerGui"), plr.Name) end)
		end
	end
	pcall(function()
		for k, _ in pairs(getgenv()) do
			checkName(tostring(k), player.Name)
		end
	end)
	return results
end

-- ================= HELPERS =================
function API.ensureFolder()
	pcall(function()
		if isfolder and not isfolder("GameSenseConfigs") then
			if makefolder then makefolder("GameSenseConfigs") end
		end
	end)
end

-- ===== CFG: отдельная папка под каждый executor =====
local function gsDetectExecutor()
	local name = "unknown"
	pcall(function()
		if identifyexecutor then
			local a, b = identifyexecutor()
			name = tostring(a or b or "unknown")
		elseif getexecutorname then
			name = tostring(getexecutorname())
		elseif syn then
			name = "Synapse"
		elseif secure_load or fluxus then
			name = "Fluxus"
		elseif KRNL_LOADED then
			name = "KRNL"
		elseif is_sirhurt_closure then
			name = "Sirhurt"
		elseif pebc_execute then
			name = "ProtoSmasher"
		elseif WRD_LOADED then
			name = "WeAreDevs"
		end
	end)
	name = string.lower(tostring(name))
	-- нормализация популярных
	if name:find("synapse") then return "synapse" end
	if name:find("script%-ware") or name:find("scriptware") or name:find("sw ") then return "scriptware" end
	if name:find("fluxus") then return "fluxus" end
	if name:find("wave") then return "wave" end
	if name:find("solara") then return "solara" end
	if name:find("real") then return "real" end
	if name:find("electron") then return "electron" end
	if name:find("codex") then return "codex" end
	if name:find("delta") then return "delta" end
	if name:find("hydrogen") then return "hydrogen" end
	if name:find("arceus") then return "arceus" end
	if name:find("krnl") then return "krnl" end
	if name:find("oxygen") then return "oxygen" end
	if name:find("valyse") then return "valyse" end
	if name:find("macsploit") then return "macsploit" end
	if name:find("jjSploit") or name:find("jjsploit") then return "jjsploit" end
	if name:find("celery") then return "celery" end
	if name:find("bunni") then return "bunni" end
	if name:find("xeno") then return "xeno" end
	if name:find("seliware") then return "seliware" end
	-- safe folder name
	name = name:gsub("[^%w]", "_")
	if name == "" then name = "unknown" end
	return name
end

local GS_EXEC = gsDetectExecutor()
getgenv().GameSenseExecutor = GS_EXEC

local function gsCloudRoot()
	getgenv().GameSenseCloud = getgenv().GameSenseCloud or {}
	local key = GS_EXEC .. ":" .. tostring(player.UserId)
	getgenv().GameSenseCloud[key] = getgenv().GameSenseCloud[key] or {}
	return getgenv().GameSenseCloud[key]
end

local function gsCloudSave(name, content)
	local root = gsCloudRoot()
	root[tostring(name)] = content
	getgenv().GameSenseCFGStore = getgenv().GameSenseCFGStore or {}
	getgenv().GameSenseCFGStore[GS_EXEC .. ":" .. tostring(player.UserId) .. ":" .. tostring(name)] = content
	return true
end

local function gsCloudLoad(name)
	local root = gsCloudRoot()
	local c = root[tostring(name)]
	if c and #tostring(c) > 0 then return tostring(c) end
	local store = getgenv().GameSenseCFGStore
	if store then
		local k = GS_EXEC .. ":" .. tostring(player.UserId) .. ":" .. tostring(name)
		if store[k] then return tostring(store[k]) end
	end
	return nil
end

local function gsCloudList()
	local names = {}
	local root = gsCloudRoot()
	for n, _ in pairs(root) do
		table.insert(names, tostring(n))
	end
	return names
end

-- папки: GameSenseConfigs/<executor>/<userId>/
local function cfgExecDir()
	return "GameSenseConfigs/" .. GS_EXEC
end
local function cfgUserDir()
	return cfgExecDir() .. "/" .. tostring(player.UserId)
end
local function cfgPath(name)
	return cfgUserDir() .. "/" .. tostring(name) .. ".json"
end
local function cfgFlatPath(name)
	return "GameSenseConfigs/" .. GS_EXEC .. "_" .. tostring(player.UserId) .. "_" .. tostring(name) .. ".json"
end

local function ensureCfgUserDir()
	pcall(function()
		if makefolder then
			if isfolder and not isfolder("GameSenseConfigs") then makefolder("GameSenseConfigs") end
			if isfolder and not isfolder(cfgExecDir()) then makefolder(cfgExecDir()) end
			if isfolder and not isfolder(cfgUserDir()) then makefolder(cfgUserDir()) end
		end
	end)
end

local function gsWriteFile(path, content)
	local name = tostring(path):match("([^/\\]+)%.json$") or tostring(path)
	pcall(gsCloudSave, name, content)

	-- writefile
	local ok = pcall(function()
		if writefile then writefile(path, content) end
	end)
	if ok then return true end
	-- syn
	ok = pcall(function()
		if syn and syn.write_file then syn.write_file(path, content) return end
		if syn and syn.writefile then syn.writefile(path, content) return end
	end)
	if ok then return true end
	-- isfwritable style
	ok = pcall(function()
		if isfolder and makefolder and writefile then
			writefile(path, content)
		end
	end)
	pcall(function()
		getgenv().GameSenseCFGStore = getgenv().GameSenseCFGStore or {}
		getgenv().GameSenseCFGStore[path] = content
	end)
	return true
end

local function gsReadFile(path)
	local name = tostring(path):match("([^/\\]+)%.json$") or tostring(path)
	local cloud = gsCloudLoad(name)
	if cloud then return cloud end
	local ok, body = pcall(function()
		if isfile and not isfile(path) then return nil end
		return readfile and readfile(path) or nil
	end)
	if ok and body and #tostring(body) > 0 then return tostring(body) end
	ok, body = pcall(function()
		if syn and syn.read_file then return syn.read_file(path) end
		if syn and syn.readfile then return syn.readfile(path) end
	end)
	if ok and body then return tostring(body) end
	local store = getgenv().GameSenseCFGStore
	if store and store[path] then return store[path] end
	return nil
end



-- привязка конфигов к аккаунту (UserId)
local OWNER_FILE = "GameSenseConfigs/owner.txt"
function API.getSavedOwner()
	local ok, c = pcall(function()
		if isfile(OWNER_FILE) then return readfile(OWNER_FILE) end
	end)
	if ok and c and c ~= "" then return tostring(c):gsub("%s+", "") end
	return nil
end
function API.setSavedOwner(uid)
	API.ensureFolder()
	pcall(function() writefile(OWNER_FILE, tostring(uid)) end)
end
function API.isSameAccount()
	local saved = API.getSavedOwner()
	if not saved then return false end
	return saved == tostring(player.UserId)
end
function API.bindAccountOrReset()
	-- saved: "UserId|Name"
	local saved = API.getSavedOwner()
	local meId = tostring(player.UserId)
	local meName = tostring(player.Name)
	local meTag = meId .. "|" .. meName

	local function parseOwner(s)
		if not s then return nil, nil end
		local id, name = string.match(s, "^(%d+)|(.+)$")
		if id then return id, name end
		-- старый формат — только id
		if string.match(s, "^%d+$") then return s, nil end
		return nil, s -- только ник
	end

	local sid, sname = parseOwner(saved)
	local same = false
	if sid and sid == meId then
		same = true
	elseif sname and string.lower(sname) == string.lower(meName) and not sid then
		same = true
	end

	if saved and not same then
		-- ЧУЖОЙ НИК / АКК: снести auto-load и не тянуть настройки
		pcall(function()
			if isfile(cfgUserDir() .. "/autoload.txt") then delfile(cfgUserDir() .. "/autoload.txt") end
		end)
		-- сброс флагов в S на дефолт (кнопки выкл)
		local defaults = {
			visualsEnabled=false, showBoxes=false, showNames=false, showHealth=false,
			showSkeleton=false, showTargetInfo=false, showAimView=false,
			bhopEnabled=false, rageBhop=false, autoStrafeEnabled=false,
			walkSpeedEnabled=false, triggerBotEnabled=false, aaEnabled=false,
			targetStrafeEnabled=false, teleportAA=false, multiPoint=false,
			showFov=false, aimModeToggle=false, resolverEnabled=false,
		}
		for k, v in pairs(defaults) do
			S[k] = v
		end
		S.walkSpeedValue = 16
		S.liveSpeed = 16
		S.isAiming = false
		S.lockedTarget = nil
		S.lockedUserId = nil
		pcall(function()
			if syncSToUI then syncSToUI() end
		end)
		-- записать уже нового владельца (этот ник)
		API.setSavedOwner(meTag)
		return false
	end

	-- первый запуск или тот же акк
	API.setSavedOwner(meTag)
	return true
end

function API.keyToString(k)
	return typeof(k) == "EnumItem" and k.Name or "None"
end
function API.isFriend(plr)
	if not plr then return false end
	if not S.friendCheck then return false end
	local ok, res = pcall(function() return player:IsFriendsWith(plr.UserId) end)
	return ok and res == true
end

function API.isTeammate(plr)
	if not plr or plr == player then return false end
	if not S.teamCheck then return false end
	local ok, same = pcall(function()
		local mt, ot = player.Team, plr.Team
		if mt ~= nil and ot ~= nil then
			return mt == ot
		end
		if player.TeamColor and plr.TeamColor and player.TeamColor.Name ~= "White" then
			return player.TeamColor == plr.TeamColor
		end
		return false
	end)
	return ok and same == true
end

function API.isEnemy(plr)
	if not plr or plr == player then return false end
	if S.friendCheck and API.isFriend(plr) then return false end
	if S.teamCheck and API.isTeammate(plr) then return false end
	return true
end
function API.addConn(c)
	table.insert(connections, c)
	getgenv().GameSenseConnections = getgenv().GameSenseConnections or {}
	table.insert(getgenv().GameSenseConnections, c)
end
function API.getCamYaw()
	local look = camera.CFrame.LookVector
	return math.deg(math.atan2(-look.X, -look.Z))
end
local function getClosestPoint(char)
	if not S.multiPoint then
		return char:FindFirstChild(S.targetPartName) or char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart")
	end
	local best, bestD = nil, math.huge
	local center = camera.ViewportSize / 2
	for _, n in ipairs({"Head", "UpperTorso", "HumanoidRootPart", "LowerTorso"}) do
		local p = char:FindFirstChild(n)
		if p then
			local sp, vis = camera:WorldToViewportPoint(p.Position)
			if vis and sp.Z > 0 then
				local d = (Vector2.new(sp.X, sp.Y) - center).Magnitude
				if d < bestD then bestD, best = d, p end
			end
		end
	end
	return best or char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart")
end
local function getTarget()
	local best, bestD = nil, math.huge
	local center = camera.ViewportSize / 2
	for _, other in ipairs(Players:GetPlayers()) do
		if other ~= player and not API.isFriend(other) then
			local char = other.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if char and hum and hum.Health > 0 then
				if API.isEnemy(other) then
					local part = getClosestPoint(char)
					if part then
						local dist = (part.Position - camera.CFrame.Position).Magnitude
						local sp, vis = camera:WorldToViewportPoint(part.Position)
						if vis and sp.Z > 0 and dist <= S.maxDistance then
							local sd = (Vector2.new(sp.X, sp.Y) - center).Magnitude
							if (not S.showFov or sd <= S.aimFov) and sd < bestD then
								bestD, best = sd, part
							end
						end
					end
				end
			end
		end
	end
	return best
end

-- ================= AIMBOT =================
RunService:BindToRenderStep("GSAim", Enum.RenderPriority.Camera.Value + 1, function()
	if not getgenv().GameSenseActive or not S.aimbotEnabled or not S.isAiming then return end
	if S.lockedUserId then
		local found = false
		local targetPart = nil
		if S.lockedTarget and S.lockedTarget.Parent then
			local char = S.lockedTarget.Parent
			local hum = char:FindFirstChildOfClass("Humanoid")
			local plr = Players:GetPlayerFromCharacter(char)
			if hum and hum.Health > 0 and plr and plr.UserId == S.lockedUserId and API.isEnemy(plr) then
				targetPart = S.multiPoint and getClosestPoint(char) or S.lockedTarget
				found = true
			end
		end
		if not found then
			for _, plr in ipairs(Players:GetPlayers()) do
				if plr.UserId == S.lockedUserId and API.isEnemy(plr) then
					local char = plr.Character
					local hum = char and char:FindFirstChildOfClass("Humanoid")
					if char and hum and hum.Health > 0 then
						targetPart = getClosestPoint(char)
						S.lockedTarget = targetPart
						found = true
						break
					end
				end
			end
		end
		if not found then return end
		if targetPart then
			local goalPos = targetPart.Position
			if S.resolverEnabled then
				local hrp = targetPart.Parent:FindFirstChild("HumanoidRootPart")
				if hrp then goalPos = goalPos + hrp.AssemblyLinearVelocity * 0.05 end
			end
			local cam = workspace.CurrentCamera
			local goal = CFrame.lookAt(cam.CFrame.Position, goalPos)
			cam.CFrame = S.aimSmooth > 1 and cam.CFrame:Lerp(goal, 1 / math.max(S.aimSmooth, 1)) or goal
		end
		return
	end
	local part = getTarget()
	if part then
		S.lockedTarget = part
		local plr = Players:GetPlayerFromCharacter(part.Parent)
		S.lockedUserId = plr and plr.UserId or nil
	end
end)

-- ================= WALKSPEED =================
RunService.Heartbeat:Connect(function(dt)
	if not getgenv().GameSenseActive then return end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health > 0 then
		if S.walkSpeedEnabled then
			local bind = S.walkSpeedBind
			if type(bind) == "string" then
				local key = Enum.KeyCode[bind]
				if key then
					bind = key
					S.walkSpeedBind = key
				end
			end
			local held = S.walkSpeedHeld
			pcall(function()
				if bind then held = UIS:IsKeyDown(bind) or held end
			end)
			local cap = math.clamp(tonumber(S.walkSpeedValue) or 16, 16, 1000)
			local ramp = math.max(1, tonumber(S.walkRamp) or 120)
			local cur = tonumber(S.liveSpeed) or 16
			if held then
				S.liveSpeed = math.min(cap, cur + ramp * dt)
			else
				S.liveSpeed = math.max(16, cur - ramp * 1.8 * dt)
			end
			pcall(function() hum.WalkSpeed = S.liveSpeed end)
		else
			S.liveSpeed = 16
			S.walkSpeedHeld = false
			pcall(function()
				if hum.WalkSpeed ~= 16 then hum.WalkSpeed = 16 end
			end)
		end
	end
end)

-- ================= TRIGGERBOT (MOUSE POSITION BASED) =================
local trigRay = Drawing.new("Line")
trigRay.Thickness = 2
trigRay.Color = Color3.fromRGB(0, 255, 0)
trigRay.Visible = false
if getgenv().GameSenseDrawings then
	table.insert(getgenv().GameSenseDrawings, trigRay)
end

local trigShooting = false
local trigHeld = false
local trigToggled = false
local trigLastShot = 0

-- Функция поиска цели СТРОГО ПОД КУРСОРОМ МЫШИ
local function getTargetUnderMouse()
	-- Берем луч прямо из позиции мыши (игнорирует центр камеры и аимбот)
	local ray = mouse.UnitRay
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character }
	params.IgnoreWater = true
	
	local hit = workspace:Raycast(ray.Origin, ray.Direction * 2000, params)
	
	if hit and hit.Instance then
		-- Проверяем, что под мышкой именно игрок
		local model = hit.Instance:FindFirstAncestorOfClass("Model")
		if model then
			local plr = Players:GetPlayerFromCharacter(model)
			if plr and plr ~= player then
				local hum = model:FindFirstChildOfClass("Humanoid")
				if hum and hum.Health > 0 then
					-- Проверки на друзей и тиммейтов
					-- trigger: friend + team
					local teamBlock = (S.triggerTeamCheck or S.teamCheck) and API.isTeammate(plr)
					local friendBlock = S.friendCheck and API.isFriend(plr)
					if not friendBlock and not teamBlock then
						return hit.Position, hit.Instance
					end
				end
			end
		end
	end
	return nil
end

-- Функция выстрела
local function fireWeapon()
	local char = player.Character
	if not char then return end
	
	-- Активация оружия
	pcall(function()
		local tool = char:FindFirstChildOfClass("Tool")
		if tool then tool:Activate() end
	end)
	
	-- Виртуальный клик мышью
	pcall(function() mouse1press() end)
	pcall(function() mouse1click() end)
	pcall(function() mouse1release() end)
end

-- Обработка клавиш (Hold / Toggle)
UIS.InputBegan:Connect(function(input, gp)
	if gp then return end
	if S.triggerMode == "Toggle" and input.KeyCode == S.triggerKey then
		trigToggled = not trigToggled
	elseif S.triggerMode == "Hold" and input.KeyCode == S.triggerKey then
		trigHeld = true
	end
end)

UIS.InputEnded:Connect(function(input, gp)
	if gp then return end
	if S.triggerMode == "Hold" and input.KeyCode == S.triggerKey then
		trigHeld = false
	end
end)

API.addConn(RunService.RenderStepped:Connect(function()
	if not getgenv().GameSenseActive then return end
	if not S.triggerBotEnabled then
		trigRay.Visible = false
		return
	end
	if not player.Character then return end
	if UIS:GetFocusedTextBox() then return end
	if trigShooting then return end

	-- Проверяем режим (Always / Hold / Toggle)
	local active = true
	if S.triggerMode == "Hold" then active = trigHeld
	elseif S.triggerMode == "Toggle" then active = trigToggled end
	
	if not active then
		trigRay.Visible = false
		return
	end

	-- Задержка
	local now = tick()
	if now - trigLastShot < (tonumber(S.triggerClickDelay) or 0) then return end

	-- Ищем цель под курсором
	local targetPos, targetPart = getTargetUnderMouse()
	
	if targetPos then
		-- Рисуем зеленую линию от камеры до мыши, чтобы ты видел, что он видит цель
		if S.triggerVisualize then
			local p1, v1 = camera:WorldToViewportPoint(camera.CFrame.Position)
			local p2, v2 = camera:WorldToViewportPoint(targetPos)
			if v1 and v2 then
				trigRay.From = Vector2.new(p1.X, p1.Y)
				trigRay.To = Vector2.new(p2.X, p2.Y)
				trigRay.Visible = true
			end
		end

		-- Стреляем
		trigLastShot = now
		trigShooting = true
		task.spawn(function()
			pcall(fireWeapon)
			task.wait(math.max(0.05, tonumber(S.triggerHoldTime) or 0.08))
			trigShooting = false
		end)
	else
		-- Если под мышкой стена или земля — не стреляем
		if not S.triggerVisualize then
			trigRay.Visible = false
		end
	end
end))

local function setupBhop()
	if bhopConn then pcall(function() bhopConn:Disconnect() end) bhopConn = nil end
	if not S.bhopEnabled and not S.rageBhop and not S.autoStrafeEnabled then return end
	if type(lastYaw) ~= "number" then lastYaw = 0 end
	pcall(function() lastYaw = API.getCamYaw() end)
	State.aHeld, State.dHeld = false, false

	bhopConn = RunService.Heartbeat:Connect(function()
		if not getgenv().GameSenseActive then return end
		local char = player.Character
		if not char then return end
		local hum = char:FindFirstChildOfClass("Humanoid")
		local root = char:FindFirstChild("HumanoidRootPart")
		if not hum or not root or hum.Health <= 0 then return end

		local space = S.spaceHeld
		pcall(function()
			if UIS:IsKeyDown(Enum.KeyCode.Space) then space = true end
		end)

		if (S.bhopEnabled or S.rageBhop) and space then
			local grounded = hum.FloorMaterial ~= Enum.Material.Air
			local cd = S.rageBhop and 0.01 or (tonumber(S.jumpCooldown) or 0.02)
			if grounded and (tick() - (tonumber(S.lastJump) or 0)) >= cd then
				S.lastJump = tick()
				pcall(function()
					hum.Jump = true
					hum:ChangeState(Enum.HumanoidStateType.Jumping)
				end)
				if S.rageBhop then
					local dist = tonumber(S.jumpDistance) or 8
					local move = hum.MoveDirection
					local dir
					if move.Magnitude > 0.05 then
						dir = Vector3.new(move.X, 0, move.Z)
						if dir.Magnitude > 0 then dir = dir.Unit end
					else
						local look = camera.CFrame.LookVector
						dir = Vector3.new(look.X, 0, look.Z)
						if dir.Magnitude > 0.05 then dir = dir.Unit else dir = Vector3.new(0, 0, -1) end
					end
					local hx = dir.X * dist * 9.5
					local hz = dir.Z * dist * 9.5
					local hy = dist * 2.8
					pcall(function()
						local vy = root.AssemblyLinearVelocity.Y
						if vy > hy then hy = vy end
						root.AssemblyLinearVelocity = Vector3.new(hx, hy, hz)
					end)
				end
			end
		end

		if S.autoStrafeEnabled and hum.FloorMaterial == Enum.Material.Air then
			local currentYaw = lastYaw
			pcall(function() currentYaw = API.getCamYaw() end)
			local delta = currentYaw - lastYaw
			if delta > 180 then delta = delta - 360 end
			if delta < -180 then delta = delta + 360 end
			local pressA = delta > 1.5
			local pressD = delta < -1.5
			if pressA and not State.aHeld then
				State.aHeld = true
				pcall(function() VIM:SendKeyEvent(true, Enum.KeyCode.A, false, game) end)
			elseif not pressA and State.aHeld then
				State.aHeld = false
				pcall(function() VIM:SendKeyEvent(false, Enum.KeyCode.A, false, game) end)
			end
			if pressD and not State.dHeld then
				State.dHeld = true
				pcall(function() VIM:SendKeyEvent(true, Enum.KeyCode.D, false, game) end)
			elseif not pressD and State.dHeld then
				State.dHeld = false
				pcall(function() VIM:SendKeyEvent(false, Enum.KeyCode.D, false, game) end)
			end
			lastYaw = currentYaw
		else
			if State.aHeld then
				State.aHeld = false
				pcall(function() VIM:SendKeyEvent(false, Enum.KeyCode.A, false, game) end)
			end
			if State.dHeld then
				State.dHeld = false
				pcall(function() VIM:SendKeyEvent(false, Enum.KeyCode.D, false, game) end)
			end
			pcall(function() lastYaw = API.getCamYaw() end)
		end
	end)
end

UIS.InputBegan:Connect(function(i) if i.KeyCode == Enum.KeyCode.Space then S.spaceHeld = true end end)
UIS.InputEnded:Connect(function(i) if i.KeyCode == Enum.KeyCode.Space then S.spaceHeld = false end end)

local function setupStrafe()
	if strafeConn then pcall(function() strafeConn:Disconnect() end) strafeConn = nil end
	if not S.targetStrafeEnabled then return end
	S.targetStrafeAngle = 0
	strafeConn = RunService.RenderStepped:Connect(function(dt)
		if not S.targetStrafeEnabled or not getgenv().GameSenseActive or not S.lockedTarget then return end
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if not hum or not root or hum.Health <= 0 then return end
		local tpos = S.lockedTarget.Position
		S.targetStrafeAngle = S.targetStrafeAngle + S.targetStrafeSpeed * dt
		local des = Vector3.new(tpos.X + math.cos(S.targetStrafeAngle)*S.targetStrafeRadius, tpos.Y + S.targetStrafeHeight, tpos.Z + math.sin(S.targetStrafeAngle)*S.targetStrafeRadius)
		local old = root.AssemblyLinearVelocity
		root.CFrame = CFrame.new(des) * CFrame.Angles(0, math.atan2(-(tpos.X-des.X), -(tpos.Z-des.Z)), 0)
		root.AssemblyLinearVelocity = Vector3.new(0, old.Y * 0.3, 0)
	end)
end

API.addConn(player.CharacterAdded:Connect(function()
	if S.soundRespawnEnabled then
		pcall(function() playGSSound(S.soundRespawnId, S.soundVolume) end)
	end
	task.wait(0.3)
	S.liveSpeed = 16
	if S.bhopEnabled or S.rageBhop or S.autoStrafeEnabled then setupBhop() end
	if S.targetStrafeEnabled then setupStrafe() end
end))

local function hookDeath(plr)
	local function onChar(char)
		local hum = char:WaitForChild("Humanoid", 5)
		if hum then
			hum.Died:Connect(function()
				onSomeoneDied(plr)
			end)
		end
	end
	if plr.Character then onChar(plr.Character) end
	plr.CharacterAdded:Connect(onChar)
end
for _, plr in ipairs(Players:GetPlayers()) do
	if plr ~= player then hookDeath(plr) end
end
Players.PlayerAdded:Connect(function(plr)
	if plr ~= player then hookDeath(plr) end
end)

-- РЕАЛЬНЫЙ stomp: когда у жертвы SDeath = true и ты рядом (не анимация)
local function isJustStomped(char)
	if not char then return false end
	local be = char:FindFirstChild("BodyEffects")
	if not be then return false end
	local sd = be:FindFirstChild("SDeath")
	if sd and sd.Value == true then return true end
	return false
end

local function tryRegisterRealStomp(plr)
	if not plr or plr == player then return end
	if API.isFriend(plr) then return end
	-- чужой стомп рядом — игнор (звук/ачивка только свои)
	local recentLocal = tick() - (tonumber(State.lastLocalStompAt) or 0) < 1.2
	local marked = State.lastLocalStompUid == plr.UserId
	if not (recentLocal and marked) then
		-- без локального действия не регистрируем
		return
	end
	local myChar = player.Character
	local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
	local myHum = myChar and myChar:FindFirstChildOfClass("Humanoid")
	if not myRoot or not myHum or myHum.Health <= 0 then return end
	if isKnocked(myChar) then return end
	local char = plr.Character
	if not char then return end
	local root = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso") or char:FindFirstChild("HumanoidRootPart")
	if not root then return end
	local d = (myRoot.Position - root.Position).Magnitude
	if d > 14 then return end
	if myRoot.Position.Y < root.Position.Y - 2 then return end
	registerStomp(plr, "real_local")
end

local function hookVictimStomp(plr)
	if plr == player then return end
	local function bind(char)
		local be = char:WaitForChild("BodyEffects", 8)
		if not be then return end
		local sd = be:WaitForChild("SDeath", 5)
		if not sd then return end
		-- уже стомпнут при появлении — не триггерим
		local last = sd.Value
		API.addConn(sd:GetPropertyChangedSignal("Value"):Connect(function()
			if sd.Value == true and last ~= true then
				tryRegisterRealStomp(plr)
			end
			last = sd.Value
		end))
	end
	if plr.Character then task.spawn(bind, plr.Character) end
	API.addConn(plr.CharacterAdded:Connect(function(c) task.spawn(bind, c) end))
end
for _, plr in ipairs(Players:GetPlayers()) do
	hookVictimStomp(plr)
end
API.addConn(Players.PlayerAdded:Connect(hookVictimStomp))

-- лёгкий бэкап: E рядом с K.O. (не анимация) — если SDeath ещё не успел
API.addConn(UIS.InputBegan:Connect(function(input, gp)
	if gp then return end
	if input.KeyCode ~= Enum.KeyCode.E then return end
	task.defer(function()
		local myChar = player.Character
		local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
		if not myRoot or isKnocked(myChar) then return end
		for _, plr in ipairs(Players:GetPlayers()) do
			if plr ~= player and not API.isFriend(plr) then
				local char = plr.Character
				if char and isKnocked(char) and not isAlreadyStomped(char) then
					local root = char:FindFirstChild("UpperTorso") or char:FindFirstChild("HumanoidRootPart")
					if root and (myRoot.Position - root.Position).Magnitude <= 12 then
						State.lastLocalStompAt = tick()
						State.lastLocalStompUid = plr.UserId
						autoStompDone[plr.UserId] = tick()
						task.delay(0.25, function()
							if isJustStomped(char) or isAlreadyStomped(char) then
								registerStomp(plr, "key_e")
							end
						end)
						return
					end
				end
			end
		end
	end)
end))

-- ================= AUTO STOMP =================
local lastAutoStompAt = 0
local function tryAutoStomp()
	if not S.autoStompEnabled or not getgenv().GameSenseActive then return end
	if tick() - lastAutoStompAt < 1.0 then return end
	local myChar = player.Character
	local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
	local myHum = myChar and myChar:FindFirstChildOfClass("Humanoid")
	if not myRoot or not myHum or myHum.Health <= 0 then return end
	if isKnocked(myChar) then return end -- не стомпим если сам в K.O.
	local range = math.clamp(tonumber(S.autoStompRange) or 25, 5, 80)
	local bestRoot, bestPlr, bestDist = nil, nil, range
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= player and not API.isFriend(plr) then
			local char = plr.Character
			if char and canAutoStompTarget(char, plr) then
				local root = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso") or char:FindFirstChild("HumanoidRootPart")
				if root then
					local d = (myRoot.Position - root.Position).Magnitude
					if d <= bestDist then
						bestDist = d
						bestRoot = root
						bestPlr = plr
					end
				end
			end
		end
	end
	if not bestRoot or not bestPlr then return end
	lastAutoStompAt = tick()
	-- не спамить одну цель, но звук только после реального SDeath
	autoStompDone[bestPlr.UserId] = tick()
	State.lastLocalStompAt = tick()
	State.lastLocalStompUid = bestPlr.UserId

	local victim = bestPlr
	local vChar = victim.Character
	task.spawn(function()
		local myChar = player.Character
		local root = myChar and myChar:FindFirstChild("HumanoidRootPart")
		local hum = myChar and myChar:FindFirstChildOfClass("Humanoid")
		if not root or not hum then return end
		local vRoot = vChar and (vChar:FindFirstChild("UpperTorso") or vChar:FindFirstChild("HumanoidRootPart"))
		if not vRoot then return end

		-- несколько попыток: встать сверху и стомпнуть по-настоящему
		for attempt = 1, 5 do
			if not victim.Parent then return end
			vChar = victim.Character
			if not vChar or isAlreadyStomped(vChar) then
				-- уже стомпнут — зарегистрируем если это наш
				registerStomp(victim, "auto")
				return
			end
			vRoot = vChar:FindFirstChild("UpperTorso") or vChar:FindFirstChild("HumanoidRootPart")
			if not vRoot then return end
			root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if not root then return end

			pcall(function()
				root.CFrame = CFrame.new(vRoot.Position + Vector3.new(0, 2.8, 0))
				root.AssemblyLinearVelocity = Vector3.new(0, -55, 0)
			end)

			-- MainEvent Stomp
			pcall(function()
				local re = game:GetService("ReplicatedStorage"):FindFirstChild("MainEvent")
				if re then
					re:FireServer("Stomp")
					pcall(function() re:FireServer("Stomp", victim.Character) end)
				end
			end)

			-- клавиша E (как руками)
			pcall(function()
				if VIM then
					VIM:SendKeyEvent(true, Enum.KeyCode.E, false, game)
					task.wait(0.08)
					VIM:SendKeyEvent(false, Enum.KeyCode.E, false, game)
				end
			end)

			task.wait(0.28)
			if isJustStomped(vChar) or isAlreadyStomped(vChar) then
				registerStomp(victim, "auto")
				return
			end
		end
		-- не вышло — снимем блок чуть раньше, чтобы можно было ещё раз через 3с
		task.delay(3, function()
			if victim and autoStompDone[victim.UserId] then
				if victim.Character and not isAlreadyStomped(victim.Character) then
					autoStompDone[victim.UserId] = nil
				end
			end
		end)
	end)
end

task.spawn(function()
	while Screen.Parent do
		pcall(tryAutoStomp)
		task.wait(0.15)
	end
end)

-- ================= ANTI-AIM =================
function API.getAAOffset()
	if S.aaSpin then
		S.aaSpinOffset = (S.aaSpinOffset + S.aaSpinSpeed) % 360
		return S.aaSpinOffset
	elseif S.aaJitter then
		if tick() - S.lastJitterUpdate >= S.jitterInterval then
			S.lastJitterUpdate = tick()
			S.jitterValue = math.random(-S.aaJitterRange, S.aaJitterRange)
		end
		return 180 + math.clamp(S.jitterValue, -85, 85)
	elseif S.aaBackward then return 180
	elseif S.aaLeft then return 90
	elseif S.aaRight then return -90
	elseif S.aaRandom then
		if tick() - S.lastRandomUpdate > S.randomInterval then
			S.lastRandomUpdate = tick()
			S.randomOffset = math.random(-180, 180)
		end
		return S.randomOffset
	end
	return S.aaYaw
end

API.addConn(RunService.RenderStepped:Connect(function()
	if not getgenv().GameSenseActive then return end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not S.aaEnabled then
		if hum and not hum.AutoRotate then hum.AutoRotate = true end
		return
	end
	if not hum or not root or hum.Health <= 0 then return end
	if hum.AutoRotate then hum.AutoRotate = false end
	local pitch = math.clamp(S.aaPitch, -89, 89)
	local yaw = API.getCamYaw() + API.getAAOffset()
	if S.teleportAA then
		local offset = Vector3.new(math.random(-5, 5), math.random(0, 3), math.random(-5, 5))
		root.CFrame = CFrame.new(root.Position + offset) * CFrame.Angles(0, math.rad(yaw + math.random(-50, 50)), 0)
		task.defer(function()
			if root and root.Parent then
				root.CFrame = CFrame.new(root.Position - offset * 0.55) * CFrame.Angles(0, math.rad(yaw), 0) * CFrame.Angles(math.rad(pitch), 0, 0)
			end
		end)
	else
		root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, math.rad(yaw), 0) * CFrame.Angles(math.rad(pitch), 0, 0)
	end
end))

-- ================= ESP =================
function API.createDraw(class)
	local d = Drawing.new(class)
	d.Visible = false
	getgenv().GameSenseDrawings = getgenv().GameSenseDrawings or {}
	table.insert(getgenv().GameSenseDrawings, d)
	return d
end
bones = {
	{"Head","UpperTorso"},{"UpperTorso","LowerTorso"},
	{"UpperTorso","LeftUpperArm"},{"LeftUpperArm","LeftLowerArm"},{"LeftLowerArm","LeftHand"},
	{"UpperTorso","RightUpperArm"},{"RightUpperArm","RightLowerArm"},{"RightLowerArm","RightHand"},
	{"LowerTorso","LeftUpperLeg"},{"LeftUpperLeg","LeftLowerLeg"},{"LeftLowerLeg","LeftFoot"},
	{"LowerTorso","RightUpperLeg"},{"RightUpperLeg","RightLowerLeg"},{"RightLowerLeg","RightFoot"},
}
function initESP(plr)
	if espData[plr] then return end
	local box = API.createDraw("Square") box.Thickness = 1 box.Filled = false
	local name = API.createDraw("Text") name.Size = 14 name.Center = true name.Outline = true
	local hBg = API.createDraw("Line") hBg.Thickness = 3 hBg.Color = Color3.fromRGB(50,0,0)
	local hBar = API.createDraw("Line") hBar.Thickness = 3
	local aimL = API.createDraw("Line") aimL.Thickness = 2.5
	local lines = {}
	for i = 1, #bones do local l = API.createDraw("Line") l.Thickness = 1.5 lines[i] = l end
	espData[plr] = {box=box, name=name, hBg=hBg, hBar=hBar, aimL=aimL, lines=lines}
end
function API.hideESP(d)
	if not d then return end
	d.box.Visible = false d.name.Visible = false d.hBg.Visible = false d.hBar.Visible = false d.aimL.Visible = false
	for _, l in ipairs(d.lines) do l.Visible = false end
end
function API.removeESP(plr)
	local d = espData[plr]
	if not d then return end
	pcall(function() d.box:Remove() end) pcall(function() d.name:Remove() end)
	pcall(function() d.hBg:Remove() end) pcall(function() d.hBar:Remove() end)
	pcall(function() d.aimL:Remove() end)
	for _, l in ipairs(d.lines) do pcall(function() l:Remove() end) end
	espData[plr] = nil
end
function API.clearAllESP()
	for _, d in pairs(espData) do API.hideESP(d) end
end
function updateVisuals()
	if not getgenv().GameSenseActive then return end
	if not S.visualsEnabled then
		API.clearAllESP()
		if TargetHudGui then TargetHudGui.Visible = false end
		return
	end
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= player then
			local char = plr.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local head = char and char:FindFirstChild("Head")
			if hrp and hum and hum.Health > 0 then
				if not espData[plr] then initESP(plr) end
				local d = espData[plr]
				local fr = API.isFriend(plr)
				local col = fr and S.friendColor or S.visualsColor
				local skip = (not API.isEnemy(plr)) or ((hrp.Position - camera.CFrame.Position).Magnitude > S.maxDistance)
				if skip then API.hideESP(d)
				else
					local hp, hon = camera:WorldToViewportPoint(hrp.Position + Vector3.new(0, 1.5, 0))
					local lp, lon = camera:WorldToViewportPoint(hrp.Position - Vector3.new(0, 3, 0))
					if hon and lon then
						local h = math.abs(hp.Y - lp.Y)
						local w = h * 0.6
						local cx, top = hp.X, hp.Y
						if S.showBoxes then
							d.box.Visible = true d.box.Size = Vector2.new(w, h) d.box.Position = Vector2.new(cx - w/2, top)
							d.box.Color = col d.box.Thickness = S.boxThickness
						else d.box.Visible = false end
						if S.showNames then
							d.name.Visible = true d.name.Text = fr and ("[F] " .. plr.Name) or plr.Name
							d.name.Color = col d.name.Position = Vector2.new(cx, top - 18)
						else d.name.Visible = false end
						if S.showHealth then
							local hpct = math.clamp(hum.Health / math.max(hum.MaxHealth, 1), 0, 1)
							local bx = cx - w/2 - 6
							d.hBg.Visible = true d.hBg.From = Vector2.new(bx, top) d.hBg.To = Vector2.new(bx, top + h)
							d.hBar.Visible = true d.hBar.From = Vector2.new(bx, top + h - h * hpct) d.hBar.To = Vector2.new(bx, top + h)
							d.hBar.Color = Color3.fromRGB(255*(1-hpct), 255*hpct, 0)
						else d.hBg.Visible = false d.hBar.Visible = false end
						if S.showSkeleton then
							for i, bone in ipairs(bones) do
								local a = char:FindFirstChild(bone[1])
								local b = char:FindFirstChild(bone[2])
								local line = d.lines[i]
								if a and b then
									local p1, v1 = camera:WorldToViewportPoint(a.Position)
									local p2, v2 = camera:WorldToViewportPoint(b.Position)
									if v1 and v2 and p1.Z > 0 and p2.Z > 0 then
										line.From = Vector2.new(p1.X, p1.Y) line.To = Vector2.new(p2.X, p2.Y)
										line.Color = col line.Visible = true
									else line.Visible = false end
								else line.Visible = false end
							end
						else for _, l in ipairs(d.lines) do l.Visible = false end end
						if S.showAimView and head then
							local look = head.CFrame.LookVector
							local startPos = head.Position + look * 0.7
							local endPos = startPos + look * 38
							local p1, v1 = camera:WorldToViewportPoint(startPos)
							local p2, v2 = camera:WorldToViewportPoint(endPos)
							if v1 and v2 and p1.Z > 0 and p2.Z > 0 then
								d.aimL.From = Vector2.new(p1.X, p1.Y) d.aimL.To = Vector2.new(p2.X, p2.Y)
								d.aimL.Color = Color3.fromRGB(255, 50, 50) d.aimL.Thickness = 2.5 d.aimL.Visible = true
							else d.aimL.Visible = false end
						else d.aimL.Visible = false end
					else API.hideESP(d) end
				end
			else if espData[plr] then API.hideESP(espData[plr]) end end
		end
	end
end
API.addConn(RunService.RenderStepped:Connect(updateVisuals))
API.addConn(Players.PlayerRemoving:Connect(function(plr)
	API.removeESP(plr)
	if S.lockedUserId and plr.UserId == S.lockedUserId then
		S.lockedTarget = nil S.lockedUserId = nil S.isAiming = false
	end
end))

-- ================= TARGET HUD =================
TargetHudGui = Instance.new("Frame")
TargetHudGui.Name = "TargetHUD"
TargetHudGui.Parent = Screen
TargetHudGui.Size = UDim2.fromOffset(220, 60)
TargetHudGui.Position = UDim2.new(0.5, -110, 1, -90)
TargetHudGui.BackgroundColor3 = Color3.fromRGB(15,15,15)
TargetHudGui.BackgroundTransparency = 0.25
TargetHudGui.BorderSizePixel = 0
TargetHudGui.Visible = false
TargetHudGui.ZIndex = 100
TargetHudGui.Active = true
Instance.new("UIStroke", TargetHudGui).Color = C.green
Instance.new("UICorner", TargetHudGui).CornerRadius = UDim.new(0, 4)

avatar = Instance.new("ImageLabel", TargetHudGui)
avatar.Size = UDim2.fromOffset(48, 48)
avatar.Position = UDim2.fromOffset(6, 6)
avatar.BackgroundColor3 = Color3.fromRGB(30,30,30)
avatar.BorderSizePixel = 0
avatar.ZIndex = 101
Instance.new("UICorner", avatar).CornerRadius = UDim.new(0, 4)

tName = Instance.new("TextLabel", TargetHudGui)
tName.Size = UDim2.new(1, -65, 0, 20)
tName.Position = UDim2.fromOffset(60, 6)
tName.BackgroundTransparency = 1
tName.Text = "Target"
tName.Font = ActiveFont
tName.TextSize = 14
tName.TextColor3 = C.green
tName.TextXAlignment = Enum.TextXAlignment.Left
tName.ZIndex = 101

tInfo = Instance.new("TextLabel", TargetHudGui)
tInfo.Size = UDim2.new(1, -65, 0, 16)
tInfo.Position = UDim2.fromOffset(60, 36)
tInfo.BackgroundTransparency = 1
tInfo.Text = "Dist: 0"
tInfo.Font = ActiveFont
tInfo.TextSize = 12
tInfo.TextColor3 = C.text
tInfo.TextXAlignment = Enum.TextXAlignment.Left
tInfo.ZIndex = 101

hpBg = Instance.new("Frame", TargetHudGui)
hpBg.Size = UDim2.new(1, -65, 0, 4)
hpBg.Position = UDim2.fromOffset(60, 28)
hpBg.BackgroundColor3 = Color3.fromRGB(40,0,0)
hpBg.BorderSizePixel = 0
hpBg.ZIndex = 101
Instance.new("UICorner", hpBg).CornerRadius = UDim.new(1, 0)

hpFill = Instance.new("Frame", hpBg)
hpFill.Size = UDim2.fromScale(1, 1)
hpFill.BackgroundColor3 = Color3.fromRGB(0,255,0)
hpFill.BorderSizePixel = 0
hpFill.ZIndex = 102
Instance.new("UICorner", hpFill).CornerRadius = UDim.new(1, 0)

resizeHandle = Instance.new("TextButton", TargetHudGui)
resizeHandle.Size = UDim2.fromOffset(14, 14)
resizeHandle.Position = UDim2.new(1, -14, 1, -14)
resizeHandle.BackgroundColor3 = C.green
resizeHandle.BorderSizePixel = 0
resizeHandle.Text = ""
resizeHandle.ZIndex = 103
Instance.new("UICorner", resizeHandle).CornerRadius = UDim.new(0, 3)

hudDragging, hudDragStart, hudStartPos = false, nil, nil
hudResizing, hudResizeStart, hudStartSize = false, nil, nil
API.addConn(TargetHudGui.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 and not hudResizing then
		hudDragging = true hudDragStart = input.Position hudStartPos = TargetHudGui.Position
	end
end))
API.addConn(resizeHandle.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		hudResizing = true hudResizeStart = input.Position hudStartSize = TargetHudGui.AbsoluteSize
	end
end))
API.addConn(UIS.InputChanged:Connect(function(input)
	if input.UserInputType ~= Enum.UserInputType.MouseMovement then return end
	if hudDragging then
		local d = input.Position - hudDragStart
		TargetHudGui.Position = UDim2.new(hudStartPos.X.Scale, hudStartPos.X.Offset + d.X, hudStartPos.Y.Scale, hudStartPos.Y.Offset + d.Y)
	end
	if hudResizing then
		local d = input.Position - hudResizeStart
		local nx = math.clamp(hudStartSize.X + d.X, 160, 380)
		local ny = math.clamp(hudStartSize.Y + d.Y, 50, 120)
		TargetHudGui.Size = UDim2.fromOffset(nx, ny)
	end
end))
API.addConn(UIS.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then hudDragging = false hudResizing = false end
end))

lastTargetName = ""
function updateTargetHud()
	if not getgenv().GameSenseActive or not S.showTargetInfo or not S.aimbotEnabled or not S.lockedTarget then
		TargetHudGui.Visible = false return
	end
	local char = S.lockedTarget.Parent
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local plr = char and Players:GetPlayerFromCharacter(char)
	if not hum or not hrp or hum.Health <= 0 or not plr then TargetHudGui.Visible = false return end
	TargetHudGui.Visible = true
	if lastTargetName ~= plr.Name then
		lastTargetName = plr.Name
		tName.Text = plr.DisplayName .. " (" .. plr.Name .. ")"
		avatar.Image = "rbxthumb://type=AvatarHeadShot&id=" .. plr.UserId .. "&w=150&h=150"
	end
	local dist = math.floor((hrp.Position - camera.CFrame.Position).Magnitude)
	local tool = char:FindFirstChildOfClass("Tool")
	tInfo.Text = string.format("Dist: %d | %s", dist, tool and tool.Name or "Fists")
	local hpct = hum.Health / math.max(hum.MaxHealth, 1)
	hpFill.Size = UDim2.fromScale(hpct, 1)
	hpFill.BackgroundColor3 = Color3.fromRGB(255*(1-hpct), 255*hpct, 0)
end
API.addConn(RunService.RenderStepped:Connect(updateTargetHud))

-- ================= WATERMARK =================
UsersBanner = Instance.new("Frame")
UsersBanner.Name = "UsersBanner"
UsersBanner.Parent = Screen
UsersBanner.Size = UDim2.new(1, 0, 0, 22)
UsersBanner.Position = UDim2.new(0, 0, 0, 0)
UsersBanner.BackgroundColor3 = Color3.fromRGB(10, 10, 10)
UsersBanner.BackgroundTransparency = 0.3
UsersBanner.BorderSizePixel = 0
UsersBanner.ZIndex = 300
bannerText = Instance.new("TextLabel", UsersBanner)
bannerText.Size = UDim2.new(1, -20, 1, 0)
bannerText.Position = UDim2.fromOffset(10, 0)
bannerText.BackgroundTransparency = 1
bannerText.Font = ActiveFont
bannerText.TextSize = 13
bannerText.TextColor3 = C.green
bannerText.TextXAlignment = Enum.TextXAlignment.Left
bannerText.Text = "femboy feature: " .. player.Name
bannerText.ZIndex = 301

-- тег GameSense на персонаже + скан других (баннер сверху)
local GS_TAG = "GS_Tag"
local function tagGameSenseChar(char)
	if not char then return end
	pcall(function()
		local old = char:FindFirstChild(GS_TAG)
		if old then old:Destroy() end
		local v = Instance.new("StringValue")
		v.Name = GS_TAG
		v.Value = player.Name
		v.Parent = char
		-- дубль на HumanoidRootPart
		local root = char:FindFirstChild("HumanoidRootPart")
		if root then
			local o2 = root:FindFirstChild(GS_TAG)
			if o2 then o2:Destroy() end
			local v2 = Instance.new("StringValue")
			v2.Name = GS_TAG
			v2.Value = player.Name
			v2.Parent = root
		end
	end)
	pcall(function()
		char:SetAttribute("GameSense", true)
		char:SetAttribute("GameSenseUser", player.Name)
	end)
	pcall(function()
		player:SetAttribute("GameSense", true)
		player:SetAttribute("GameSenseUser", player.Name)
	end)
end

local function isGameSenseUser(plr)
	if not plr then return false end
	if plr == player then return true end
	-- attribute
	local ok, a = pcall(function() return plr:GetAttribute("GameSense") end)
	if ok and a then return true end
	local char = plr.Character
	if not char then return false end
	if char:FindFirstChild(GS_TAG) then return true end
	local root = char:FindFirstChild("HumanoidRootPart")
	if root and root:FindFirstChild(GS_TAG) then return true end
	local ok2, a2 = pcall(function() return char:GetAttribute("GameSense") end)
	if ok2 and a2 then return true end
	-- UI-имя (если вдруг видно)
	pcall(function()
		local pg = plr:FindFirstChild("PlayerGui")
		if pg and (pg:FindFirstChild("GameSenseUI") or pg:FindFirstChild("GameSense")) then
			return true
		end
	end)
	return false
end

local function refreshUsersBanner()
	local names = {}
	local seen = {}
	for _, plr in ipairs(Players:GetPlayers()) do
		if isGameSenseUser(plr) then
			local n = plr.DisplayName or plr.Name
			if not seen[plr.Name] then
				seen[plr.Name] = true
				table.insert(names, n)
			end
		end
	end
	table.sort(names)
	if #names == 0 then
		bannerText.Text = "femboy feature: " .. player.Name
	else
		bannerText.Text = "femboy feature: " .. table.concat(names, "  ·  ")
	end
end

if player.Character then tagGameSenseChar(player.Character) end
API.addConn(player.CharacterAdded:Connect(function(c)
	task.wait(0.3)
	tagGameSenseChar(c)
	refreshUsersBanner()
end))
API.addConn(Players.PlayerAdded:Connect(function()
	task.defer(refreshUsersBanner)
end))
API.addConn(Players.PlayerRemoving:Connect(function()
	task.defer(refreshUsersBanner)
end))
task.spawn(function()
	while Screen and Screen.Parent do
		pcall(function()
			if player.Character and not player.Character:FindFirstChild(GS_TAG) then
				tagGameSenseChar(player.Character)
			end
			refreshUsersBanner()
		end)
		task.wait(2)
	end
end)
task.defer(refreshUsersBanner)

Watermark = Instance.new("Frame")
Watermark.Name = "W"
Watermark.Parent = Screen
Watermark.Size = UDim2.fromOffset(180, 26)
Watermark.Position = UDim2.new(0, 12, 0, 28)
Watermark.BackgroundColor3 = Color3.fromRGB(12,12,12)
Watermark.BackgroundTransparency = 0.15
Watermark.BorderSizePixel = 0
Watermark.ZIndex = 200
Watermark.Active = true
wmStroke = Instance.new("UIStroke", Watermark)
wmStroke.Color = C.green
Instance.new("UICorner", Watermark).CornerRadius = UDim.new(0, 4)
wmText = Instance.new("TextLabel", Watermark)
wmText.Size = UDim2.new(1, -10, 1, 0)
wmText.Position = UDim2.fromOffset(6, 0)
wmText.BackgroundTransparency = 1
wmText.Font = ActiveFont
wmText.TextSize = 13
wmText.TextColor3 = C.green
wmText.TextXAlignment = Enum.TextXAlignment.Left
wmText.ZIndex = 201

KeybindsList = Instance.new("Frame")
KeybindsList.Name = "K"
KeybindsList.Parent = Screen
KeybindsList.Size = UDim2.fromOffset(170, 90)
KeybindsList.Position = UDim2.new(0, 12, 0, 62)
KeybindsList.BackgroundColor3 = Color3.fromRGB(12,12,12)
KeybindsList.BackgroundTransparency = 0.15
KeybindsList.BorderSizePixel = 0
KeybindsList.ZIndex = 200
KeybindsList.Active = true
kbStroke = Instance.new("UIStroke", KeybindsList)
kbStroke.Color = C.green
Instance.new("UICorner", KeybindsList).CornerRadius = UDim.new(0, 4)
kbTitle = Instance.new("TextLabel", KeybindsList)
kbTitle.Size = UDim2.new(1, 0, 0, 18)
kbTitle.BackgroundTransparency = 1
kbTitle.Font = ActiveFont
kbTitle.TextSize = 12
kbTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
kbTitle.TextXAlignment = Enum.TextXAlignment.Left
kbTitle.Text = "  binds"
kbTitle.ZIndex = 201
kbText = Instance.new("TextLabel", KeybindsList)
kbText.Size = UDim2.new(1, -8, 1, -20)
kbText.Position = UDim2.fromOffset(6, 18)
kbText.BackgroundTransparency = 1
kbText.Font = ActiveFont
kbText.TextSize = 12
kbText.TextColor3 = C.text
kbText.TextXAlignment = Enum.TextXAlignment.Left
kbText.TextYAlignment = Enum.TextYAlignment.Top
kbText.ZIndex = 201

wmDrag, wmStart, wmPos = false, nil, nil
kbDrag, kbStart, kbPos = false, nil, nil
API.addConn(Watermark.InputBegan:Connect(function(i)
	if i.UserInputType == Enum.UserInputType.MouseButton1 then wmDrag, wmStart, wmPos = true, i.Position, Watermark.Position end
end))
API.addConn(KeybindsList.InputBegan:Connect(function(i)
	if i.UserInputType == Enum.UserInputType.MouseButton1 then kbDrag, kbStart, kbPos = true, i.Position, KeybindsList.Position end
end))
API.addConn(UIS.InputChanged:Connect(function(i)
	if i.UserInputType ~= Enum.UserInputType.MouseMovement then return end
	if wmDrag then
		local d = i.Position - wmStart
		Watermark.Position = UDim2.new(wmPos.X.Scale, wmPos.X.Offset + d.X, wmPos.Y.Scale, wmPos.Y.Offset + d.Y)
	end
	if kbDrag then
		local d = i.Position - kbStart
		KeybindsList.Position = UDim2.new(kbPos.X.Scale, kbPos.X.Offset + d.X, kbPos.Y.Scale, kbPos.Y.Offset + d.Y)
	end
end))
API.addConn(UIS.InputEnded:Connect(function(i)
	if i.UserInputType == Enum.UserInputType.MouseButton1 then wmDrag = false kbDrag = false end
end))

fps, fpsTick, fpsCount = 0, tick(), 0
function API.getPing()
	local ok, v = pcall(function() return math.floor(Stats.Network.ServerStatsItem["Data Ping"]:GetValue()) end)
	return ok and v or 0
end
API.addConn(RunService.RenderStepped:Connect(function()
	fpsCount = fpsCount + 1
	if tick() - fpsTick >= 1 then fps = fpsCount fpsCount = 0 fpsTick = tick() end
	Watermark.Visible = S.watermarkEnabled
	if S.watermarkEnabled then
		local parts = {}
		if S.wmShowName then table.insert(parts, "femboy feature") end
		if S.wmShowFps then table.insert(parts, "fps: " .. fps) end
		if S.wmShowPing then table.insert(parts, "ping: " .. API.getPing()) end
		if S.wmShowTime then table.insert(parts, os.date("%H:%M")) end
		local t = table.concat(parts, "  |  ")
		wmText.Text = t wmText.TextColor3 = C.green wmStroke.Color = C.green
		Watermark.Size = UDim2.fromOffset(math.max(#t * 7.2 + 16, 80), 26)
	end
	KeybindsList.Visible = S.keybindsListVisible
	if S.keybindsListVisible then
		kbText.Text = "aim  " .. API.keyToString(S.aimbotKey) .. "\nmenu  " .. API.keyToString(S.scriptKey) .. "\nspeed  " .. API.keyToString(S.walkSpeedBind) .. "\njump  " .. API.keyToString(S.jumpLeaveBind)
		kbText.TextColor3 = C.text kbTitle.TextColor3 = C.green kbStroke.Color = C.green
		KeybindsList.Size = UDim2.fromOffset(168, 80)
	end
	-- FPS / Ping warning
	local ping = API.getPing()
	if fps > 0 and fps < (S.fpsWarn or 30) and tick() - State.lastFpsWarn > 8 then
		State.lastFpsWarn = tick()
		showAchievement(S.lang == "en" and "Low FPS" or "Низкий FPS", tostring(fps) .. " fps")
	end
	if ping > (S.pingWarn or 150) and tick() - State.lastPingWarn > 8 then
		State.lastPingWarn = tick()
		showAchievement(S.lang == "en" and "High Ping" or "Высокий пинг", tostring(ping) .. " ms")
	end
end))

FovGui = Instance.new("Frame")
FovGui.Name = "Fov"
FovGui.Parent = Screen
FovGui.BackgroundTransparency = 1
FovGui.Position = UDim2.new(0.5, 0, 0.5, 0)
FovGui.AnchorPoint = Vector2.new(0.5, 0.5)
FovGui.Size = UDim2.fromOffset(10, 10)
FovGui.Visible = false
FovGui.ZIndex = 5
fovC = Instance.new("Frame", FovGui)
fovC.Size = UDim2.new(1, 0, 1, 0)
fovC.BackgroundTransparency = 1
fovS = Instance.new("UIStroke", fovC)
fovS.Color = C.green
fovS.Thickness = 1.5
fovS.Transparency = 0.3
Instance.new("UICorner", fovC).CornerRadius = UDim.new(1, 0)
function API.updateFov()
	if not S.showFov then FovGui.Visible = false return end
	FovGui.Visible = true
	FovGui.Size = UDim2.fromOffset(math.max(S.aimFov * 2, 2), math.max(S.aimFov * 2, 2))
	fovS.Color = C.green
end

-- ================= MAIN UI =================
Main = Instance.new("Frame")
Main.Name = "Main"
Main.Parent = Screen
Main.Size = UDim2.fromOffset(720, 460)
Main.Position = UDim2.new(0.5, -360, 0.5, -230)
Main.BackgroundColor3 = C.bg
Main.BorderSizePixel = 0
Main.ClipsDescendants = true
Main.Active = true
Main.Visible = false
Main.AnchorPoint = Vector2.new(0.5, 0.5)
Main.ZIndex = 50
Instance.new("UIStroke", Main).Color = C.border

Rainbow = Instance.new("Frame", Main)
Rainbow.Size = UDim2.new(1, 0, 0, 3)
Rainbow.BackgroundColor3 = Color3.new(1,1,1)
Rainbow.BorderSizePixel = 0
Rainbow.ZIndex = 60
grad = Instance.new("UIGradient", Rainbow)
grad.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255,65,65)),
	ColorSequenceKeypoint.new(.17, Color3.fromRGB(255,190,55)),
	ColorSequenceKeypoint.new(.33, Color3.fromRGB(220,255,65)),
	ColorSequenceKeypoint.new(.5, Color3.fromRGB(65,255,120)),
	ColorSequenceKeypoint.new(.67, Color3.fromRGB(65,180,255)),
	ColorSequenceKeypoint.new(.83, Color3.fromRGB(180,80,255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(255,65,160))
})
task.spawn(function()
	while Screen.Parent do
		grad.Offset = Vector2.new(-1, 0)
		local t = TweenService:Create(grad, TweenInfo.new(3, Enum.EasingStyle.Linear), {Offset = Vector2.new(1, 0)})
		t:Play() t.Completed:Wait()
	end
end)

function API.toggleMenu()
	if Main.Visible then
		local tw = TweenService:Create(Main, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.In), {
			Size = UDim2.fromOffset(0, 0), BackgroundTransparency = 1
		})
		tw:Play() tw.Completed:Wait() Main.Visible = false
	else
		Main.Visible = true Main.Size = UDim2.fromOffset(0, 0) Main.BackgroundTransparency = 1
		TweenService:Create(Main, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Size = UDim2.fromOffset(720, 460), BackgroundTransparency = 0
		}):Play()
	end
end

function playIntro()
	local bs = Instance.new("Frame", Screen)
	bs.Name = "IntroOverlay"
	bs.Size = UDim2.fromScale(1, 1)
	bs.BackgroundColor3 = Color3.new(0, 0, 0)
	bs.BorderSizePixel = 0
	bs.BackgroundTransparency = 0
	bs.ZIndex = 2000

	-- Cinematic feature intro: разлёт букв -> сборка -> пауза -> разлёт.
	local introCamera = workspace.CurrentCamera or workspace:WaitForChild("Camera")
	local viewport = introCamera.ViewportSize
	local VW, VH = viewport.X, viewport.Y
	local TextService = game:GetService("TextService")
	local TITLE_TEXT = "Femboy Feature"
	local IMAGE_ID = "rbxassetid://84761665830289"
	local FONT = Enum.Font.GothamBlack
	local HOLD_TIME = 1.5
	local fontSize = math.clamp(math.floor(math.min(VH * 0.12, VW * 0.12)), 28, 110)
	local textY = VH * 0.5
	local textWidth = TextService:GetTextSize(TITLE_TEXT, fontSize, FONT, Vector2.new(2000, fontSize * 2)).X
	local cursorX = VW * 0.5 - textWidth * 0.5
	local imgSize = math.clamp(VH * 0.12, 30, 110) * 1.2
	local imgX, imgY = VW * 0.69, VH * 0.45
	local strokeColor = Color3.fromRGB(255, 182, 193)
	local letters = {}
	local function introRand(a, b) return a + math.random() * (b - a) end

	local logo = Instance.new("ImageLabel")
	logo.Name = "FeatureLogo"
	logo.AnchorPoint = Vector2.new(0.5, 0.5)
	logo.Size = UDim2.fromOffset(imgSize, imgSize)
	logo.Position = UDim2.fromOffset(math.random(0, math.max(VW, 1)), math.random(0, math.max(VH, 1)))
	logo.BackgroundTransparency = 1
	logo.Image = IMAGE_ID
	logo.ScaleType = Enum.ScaleType.Fit
	logo.ImageTransparency = 1
	logo.Rotation = -45
	logo.ZIndex = 2002
	logo.Parent = bs

	for i = 1, #TITLE_TEXT do
		local ch = TITLE_TEXT:sub(i, i)
		local w = TextService:GetTextSize(ch, fontSize, FONT, Vector2.new(2000, fontSize * 2)).X
		local cx = cursorX + w * 0.5
		if ch ~= " " then
			local lbl = Instance.new("TextLabel")
			lbl.Name = "IntroLetter_" .. i
			lbl.AnchorPoint = Vector2.new(0.5, 0.5)
			lbl.Size = UDim2.fromOffset(w + 10, fontSize * 1.4)
			lbl.Position = UDim2.fromOffset(introRand(-VW * 0.15, VW * 1.15), introRand(-VH * 0.15, VH * 1.15))
			lbl.BackgroundTransparency = 1
			lbl.Font = FONT
			lbl.Text = ch
			lbl.TextSize = fontSize
			lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
			lbl.TextTransparency = 1
			lbl.Rotation = math.random(-180, 180)
			lbl.ZIndex = 2003
			lbl.Parent = bs

			local stroke = Instance.new("UIStroke")
			stroke.Color = strokeColor
			stroke.Thickness = 2
			stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
			stroke.Transparency = 1
			stroke.Parent = lbl
			table.insert(letters, {label = lbl, stroke = stroke, x = cx, y = textY})
		end
		cursorX = cursorX + w
	end

	local function playTween(obj, info, props)
		local tween = TweenService:Create(obj, info, props)
		tween:Play()
		return tween
	end

	task.wait(0.45)

	-- Сборка: текст и контур проявляются синхронно.
	for i, item in ipairs(letters) do
		local info = TweenInfo.new(0.85, Enum.EasingStyle.Quint, Enum.EasingDirection.Out, 0, false, (i - 1) * 0.04)
		playTween(item.label, info, {
			Position = UDim2.fromOffset(item.x, item.y),
			Rotation = 0,
			TextTransparency = 0,
		})
		playTween(item.stroke, info, {Transparency = 0})
	end

	playTween(logo, TweenInfo.new(1.1, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
		Position = UDim2.fromOffset(imgX, imgY),
		Rotation = 15,
		ImageTransparency = 0.3,
	})
	task.wait(0.04 * #letters + 1)

	-- Небольшая пульсация логотипа во время паузы.
	local pulse = playTween(logo,
		TweenInfo.new(0.8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
		{Size = UDim2.fromOffset(imgSize * 1.08, imgSize * 1.08)}
	)
	task.wait(HOLD_TIME)
	pcall(function() pulse:Cancel() end)
	playTween(logo, TweenInfo.new(0.12), {Size = UDim2.fromOffset(imgSize, imgSize)})

	-- Разлёт за края экрана.
	for i, item in ipairs(letters) do
		local info = TweenInfo.new(0.8, Enum.EasingStyle.Quart, Enum.EasingDirection.In, 0, false, (i - 1) * 0.03)
		playTween(item.label, info, {
			Position = UDim2.fromOffset(introRand(-VW * 0.3, VW * 1.3), introRand(-VH * 0.3, VH * 1.3)),
			Rotation = math.random(-180, 180),
			TextTransparency = 1,
		})
		playTween(item.stroke, info, {Transparency = 1})
	end
	playTween(logo, TweenInfo.new(0.9, Enum.EasingStyle.Quart, Enum.EasingDirection.In), {
		Position = UDim2.fromOffset(VW * 1.3, VH * 0.5),
		Rotation = 90,
		ImageTransparency = 1,
	})
	task.wait(1.1)

	local skipDisc = false
	pcall(function()
		if isfile("GameSenseConfigs/skip_disclaimer.txt") then
			local c = readfile("GameSenseConfigs/skip_disclaimer.txt")
			if c and c ~= "" then skipDisc = true end
		end
	end)
	if S.skipIntro then skipDisc = true end
	if skipDisc then
		TweenService:Create(bs, TweenInfo.new(0.25), {BackgroundTransparency = 1}):Play()
		task.wait(0.12)
		Main.Visible = true
		Main.Size = UDim2.fromOffset(0, 0)
		Main.BackgroundTransparency = 1
		TweenService:Create(Main, TweenInfo.new(0.5, Enum.EasingStyle.Back), {
			Size = UDim2.fromOffset(720, 460), BackgroundTransparency = 0
		}):Play()
		task.wait(0.35)
		bs:Destroy()
		return
	end

	local langDone = false
	local pick = Instance.new("Frame", bs)
	pick.AnchorPoint = Vector2.new(0.5, 0.5)
	pick.Position = UDim2.fromScale(0.5, 0.5)
	pick.Size = UDim2.fromOffset(360, 160)
	pick.BackgroundColor3 = Color3.fromRGB(22, 22, 28)
	pick.BorderSizePixel = 0
	pick.ZIndex = 2002
	Instance.new("UICorner", pick).CornerRadius = UDim.new(0, 10)
	local pickStroke = Instance.new("UIStroke", pick)
	pickStroke.Color = C.green
	pickStroke.Thickness = 1.5
	local pickTitle = Instance.new("TextLabel", pick)
	pickTitle.Size = UDim2.new(1, -20, 0, 40)
	pickTitle.Position = UDim2.fromOffset(10, 12)
	pickTitle.BackgroundTransparency = 1
	pickTitle.Text = "Language / Язык"
	pickTitle.Font = ActiveFont
	pickTitle.TextSize = 18
	pickTitle.TextColor3 = C.text
	pickTitle.ZIndex = 2003
	local function langBtn(text, lang, x)
		local b = Instance.new("TextButton", pick)
		b.Size = UDim2.fromOffset(140, 40)
		b.Position = UDim2.fromOffset(x, 90)
		b.BackgroundColor3 = C.section
		b.BorderSizePixel = 0
		b.Text = text
		b.Font = ActiveFont
		b.TextSize = 16
		b.TextColor3 = C.text
		b.ZIndex = 2003
		b.AutoButtonColor = false
		Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
		b.MouseButton1Click:Connect(function()
			S.lang = lang
			langDone = true
		end)
		return b
	end
	langBtn("Русский", "ru", 30)
	langBtn("English", "en", 190)
	while not langDone do task.wait(0.05) end
	pick:Destroy()

	local texts = {
		ru = {
			title = "Важно",
			body = "Этот скрипт написан, чтобы посмотреть «что да как» и разобрать, как устроены такие меню.\n\nНе используй сторонние скрипты / читы в онлайн-играх — это нарушает правила, портит игру другим и может привести к бану.\n\nДальше — на твой страх и риск. Автор не призывает нарушать ToS.",
			btn = "Понял",
		},
		en = {
			title = "Important",
			body = "This script was written to explore how these menus work and to learn how things are put together.\n\nDo not use third-party scripts / cheats in online games — it breaks the rules, ruins the game for others, and can get you banned.\n\nContinue at your own risk. The author does not encourage breaking ToS.",
			btn = "I understand",
		},
	}
	local T = texts[S.lang] or texts.ru

	local box = Instance.new("Frame", bs)
	box.AnchorPoint = Vector2.new(0.5, 0.5)
	box.Position = UDim2.fromScale(0.5, 0.5)
	box.Size = UDim2.fromOffset(480, 320)
	box.BackgroundColor3 = Color3.fromRGB(18, 18, 24)
	box.BorderSizePixel = 0
	box.ZIndex = 2002
	Instance.new("UICorner", box).CornerRadius = UDim.new(0, 10)
	local st = Instance.new("UIStroke", box)
	st.Color = Color3.fromRGB(200, 180, 60)
	st.Thickness = 2

	local title = Instance.new("TextLabel", box)
	title.Size = UDim2.new(1, -24, 0, 36)
	title.Position = UDim2.fromOffset(12, 10)
	title.BackgroundTransparency = 1
	title.Text = T.title
	title.Font = ActiveFont
	title.TextSize = 20
	title.TextColor3 = Color3.fromRGB(255, 255, 255)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.ZIndex = 2003

	local body = Instance.new("TextLabel", box)
	body.Size = UDim2.new(1, -28, 0, 200)
	body.Position = UDim2.fromOffset(14, 50)
	body.BackgroundTransparency = 1
	body.Text = T.body
	body.Font = ActiveFont
	body.TextSize = 14
	body.TextColor3 = Color3.fromRGB(220, 220, 220)
	body.TextWrapped = true
	body.TextXAlignment = Enum.TextXAlignment.Left
	body.TextYAlignment = Enum.TextYAlignment.Top
	body.ZIndex = 2003

	local accepted = false
	local acc = Instance.new("TextButton", box)
	acc.Size = UDim2.fromOffset(150, 36)
	acc.Position = UDim2.fromOffset(40, 268)
	acc.BackgroundColor3 = C.green
	acc.BorderSizePixel = 0
	acc.Text = T.btn
	acc.Font = ActiveFont
	acc.TextSize = 15
	acc.TextColor3 = Color3.fromRGB(20, 20, 20)
	acc.ZIndex = 2003
	acc.AutoButtonColor = false
	Instance.new("UICorner", acc).CornerRadius = UDim.new(0, 6)
	acc.MouseButton1Click:Connect(function()
		accepted = true
	end)

	local never = Instance.new("TextButton", box)
	never.Size = UDim2.fromOffset(220, 36)
	never.Position = UDim2.fromOffset(210, 268)
	never.BackgroundColor3 = C.section
	never.BorderSizePixel = 0
	never.Text = (S.lang == "en") and "Don't show again" or "Больше не показывать"
	never.Font = ActiveFont
	never.TextSize = 13
	never.TextColor3 = C.text
	never.ZIndex = 2003
	never.AutoButtonColor = false
	Instance.new("UICorner", never).CornerRadius = UDim.new(0, 6)
	never.MouseButton1Click:Connect(function()
		S.skipIntro = true
		pcall(function()
			API.ensureFolder()
			writefile("GameSenseConfigs/skip_disclaimer.txt", "1")
		end)
		accepted = true
	end)

	while not accepted do task.wait(0.05) end

	TweenService:Create(bs, TweenInfo.new(0.35), {BackgroundTransparency = 1}):Play()
	task.wait(0.2)
	box:Destroy()
	Main.Visible = true
	Main.Size = UDim2.fromOffset(0, 0)
	Main.BackgroundTransparency = 1
	TweenService:Create(Main, TweenInfo.new(0.55, Enum.EasingStyle.Back), {
		Size = UDim2.fromOffset(720, 460), BackgroundTransparency = 0
	}):Play()
	task.wait(0.45)
	bs:Destroy()
end
playIntro()

Header = Instance.new("Frame", Main)
Header.Position = UDim2.fromOffset(0, 3)
Header.Size = UDim2.new(1, 0, 0, 38)
Header.BackgroundColor3 = C.panel
Header.BorderSizePixel = 0

local HeaderLogo = Instance.new("ImageLabel", Header)
HeaderLogo.Name = "FemboyFeatureIcon"
HeaderLogo.Position = UDim2.fromOffset(10, 4)
HeaderLogo.Size = UDim2.fromOffset(30, 30)
HeaderLogo.BackgroundTransparency = 1
HeaderLogo.Image = "rbxassetid://84761665830289"
HeaderLogo.ScaleType = Enum.ScaleType.Fit
HeaderLogo.ZIndex = 62

Title = Instance.new("TextLabel", Header)
Title.Position = UDim2.fromOffset(48, 0)
Title.Size = UDim2.new(1, -90, 1, 0)
Title.BackgroundTransparency = 1
Title.Text = "Femboy Feature"
Title.Font = ActiveFont
Title.TextSize = 19
Title.TextColor3 = C.green
Title.TextXAlignment = Enum.TextXAlignment.Left

function destroyScript()
	getgenv().GameSenseActive = false
	getgenv().GameSenseUser = nil
	pcall(function() API.clearAllESP() end)
	pcall(function() RunService:UnbindFromRenderStep("GSAim") end)
	if bhopConn then pcall(function() bhopConn:Disconnect() end) bhopConn = nil end
	if strafeConn then pcall(function() strafeConn:Disconnect() end) strafeConn = nil end
	if State.aHeld then pcall(function() VIM:SendKeyEvent(false, Enum.KeyCode.A, false, game) end) end
	if State.dHeld then pcall(function() VIM:SendKeyEvent(false, Enum.KeyCode.D, false, game) end) end
	for _, c in ipairs(connections) do pcall(function() c:Disconnect() end) end
	table.clear(connections)
	if getgenv().GameSenseConnections then
		for _, c in pairs(getgenv().GameSenseConnections) do pcall(function() c:Disconnect() end) end
		getgenv().GameSenseConnections = {}
	end
	for plr in pairs(espData) do pcall(function() API.removeESP(plr) end) end
	for _, d in pairs(getgenv().GameSenseDrawings or {}) do
		pcall(function() if d.Remove then d:Remove() elseif d.Destroy then d:Destroy() end end)
	end
	getgenv().GameSenseDrawings = {}
	if player.Character then
		local hum = player.Character:FindFirstChildOfClass("Humanoid")
		if hum then pcall(function() hum.AutoRotate = true hum.WalkSpeed = 16 end) end
	end
	if Screen then pcall(function() Screen:Destroy() end) end
	-- снести все GUI с этим именем
	pcall(function()
		for _, par in ipairs({parent, player.PlayerGui, game:GetService("CoreGui")}) do
			if par then
				local o = par:FindFirstChild("GameSenseUI")
				if o then o:Destroy() end
			end
		end
	end)
end
getgenv().GameSenseUnload = destroyScript

Close = Instance.new("TextButton", Header)
Close.Position = UDim2.new(1, -38, 0, 4)
Close.Size = UDim2.fromOffset(34, 30)
Close.BackgroundTransparency = 1
Close.Text = "×"
Close.Font = ActiveFont
Close.TextSize = 22
Close.TextColor3 = C.muted
Close.MouseButton1Click:Connect(destroyScript)

dragging, dragStart, startPos = false, nil, nil
Header.InputBegan:Connect(function(i)
	if i.UserInputType == Enum.UserInputType.MouseButton1 then dragging = true dragStart = i.Position startPos = Main.Position end
end)
UIS.InputChanged:Connect(function(i)
	if dragging and i.UserInputType == Enum.UserInputType.MouseMovement then
		local d = i.Position - dragStart
		Main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
	end
end)
UIS.InputEnded:Connect(function(i)
	if i.UserInputType == Enum.UserInputType.MouseButton1 then dragging = false end
end)

Sidebar = Instance.new("Frame", Main)
Sidebar.Position = UDim2.fromOffset(0, 41)
Sidebar.Size = UDim2.new(0, 145, 1, -41)
Sidebar.BackgroundColor3 = C.panel
Sidebar.BorderSizePixel = 0
sp = Instance.new("UIPadding", Sidebar)
sp.PaddingTop = UDim.new(0, 12) sp.PaddingLeft = UDim.new(0, 8) sp.PaddingRight = UDim.new(0, 8)
local sideLay = Instance.new("UIListLayout", Sidebar)
sideLay.Padding = UDim.new(0, 3)
sideLay.SortOrder = Enum.SortOrder.LayoutOrder

Content = Instance.new("Frame", Main)
Content.Position = UDim2.fromOffset(145, 41)
Content.Size = UDim2.new(1, -145, 1, -41)
Content.BackgroundColor3 = C.bg
Content.BorderSizePixel = 0
Content.ClipsDescendants = true

tabs = {"Rage", "Legit", "Anti-Aim", "Visuals", "Misc", "Pet", "Achieve", "Sounds", "Anims", "Emotes", "Config"}
buttons, pages, layouts = {}, {}, {}

function label(p, t, pos, size, col, ts)
	local l = Instance.new("TextLabel", p)
	l.Position = pos or UDim2.new()
	l.Size = size or UDim2.new(1, 0, 0, 18)
	l.BackgroundTransparency = 1
	l.Text = t
	l.Font = ActiveFont
	l.TextSize = ts or 13
	l.TextColor3 = col or C.text
	l.TextXAlignment = Enum.TextXAlignment.Left
	return l
end

function section(p, title)
	local box = Instance.new("Frame", p)
	box.BackgroundColor3 = C.bg
	box.BorderSizePixel = 1
	box.BorderColor3 = C.border
	local head = Instance.new("Frame", box)
	head.Size = UDim2.new(1, 0, 0, 27)
	head.BackgroundColor3 = C.section
	head.BorderSizePixel = 0
	label(head, title, UDim2.fromOffset(9, 0), UDim2.new(1, -18, 1, 0), C.green, 14)
	local body = Instance.new("ScrollingFrame", box)
	body.Position = UDim2.fromOffset(8, 32)
	body.Size = UDim2.new(1, -16, 1, -38)
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.ScrollBarThickness = 3
	body.ScrollBarImageColor3 = C.green
	body.AutomaticCanvasSize = Enum.AutomaticSize.Y
	body.CanvasSize = UDim2.new()
	Instance.new("UIListLayout", body).Padding = UDim.new(0, 5)
	Instance.new("UIPadding", body).PaddingBottom = UDim.new(0, 6)
	return box, body
end

function toggle(p, text, def, id)
	local row = Instance.new("Frame", p)
	row.Size = UDim2.new(1, -4, 0, 23)
	row.BackgroundTransparency = 1
	label(row, text, UDim2.new(), UDim2.new(1, -44, 1, 0), C.text, 13)
	local b = Instance.new("TextButton", row)
	b.Size = UDim2.fromOffset(34, 16)
	b.Position = UDim2.new(1, -36, 0.5, -8)
	b.BorderSizePixel = 0
	b.Text = ""
	b.AutoButtonColor = false
	local on = def == true
	local function paint() b.BackgroundColor3 = on and C.green or C.off end
	paint()
	b.MouseButton1Click:Connect(function()
		on = not on
		paint()
		if id and S[id] ~= nil then S[id] = on end
	end)
	local controller = {
		get = function() return on end,
		set = function(v)
			on = v and true or false
			paint()
			if id and S[id] ~= nil then S[id] = on end
		end
	}
	if id then toggleControllers[id] = controller end
	return controller.get
end

function slider(p, text, minV, maxV, def, id)
	local row = Instance.new("Frame", p)
	row.Size = UDim2.new(1, -4, 0, 43)
	row.BackgroundTransparency = 1
	label(row, text, UDim2.new(), UDim2.new(1, -42, 0, 18), C.text, 13)
	local val = label(row, tostring(def), UDim2.new(1, -40, 0, 0), UDim2.fromOffset(40, 18), C.green, 12)
	val.TextXAlignment = Enum.TextXAlignment.Right
	local bar = Instance.new("TextButton", row)
	bar.Position = UDim2.fromOffset(0, 25)
	bar.Size = UDim2.new(1, 0, 0, 6)
	bar.BackgroundColor3 = C.off
	bar.BorderSizePixel = 0
	bar.Text = ""
	bar.AutoButtonColor = false
	local fill = Instance.new("Frame", bar)
	fill.BorderSizePixel = 0
	fill.BackgroundColor3 = C.green
	local value = def
	local function setR(r)
		r = math.clamp(r, 0, 1)
		value = math.floor(minV + r * (maxV - minV) + 0.5)
		fill.Size = UDim2.new(r, 0, 1, 0)
		val.Text = tostring(value)
	end
	local function setValue(v)
		v = math.clamp(tonumber(v) or def, minV, maxV)
		value = math.floor(v + 0.5)
		local r = (value - minV) / math.max(maxV - minV, 1)
		fill.Size = UDim2.new(r, 0, 1, 0)
		val.Text = tostring(value)
	end
	setR((def - minV) / math.max(maxV - minV, 1))
	local ch = false
	bar.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 then
			ch = true
			setR((i.Position.X - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1))
		end
	end)
	UIS.InputChanged:Connect(function(i)
		if ch and i.UserInputType == Enum.UserInputType.MouseMovement then
			setR((i.Position.X - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1))
		end
	end)
	UIS.InputEnded:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 then ch = false end
	end)
	if id then
		sliderControllers[id] = { get = function() return value end, set = setValue }
	end
	return function() return value end
end

function makeBtn(p, text, cb)
	local b = Instance.new("TextButton", p)
	b.Size = UDim2.new(1, -4, 0, 26)
	b.BackgroundColor3 = C.section
	b.BorderSizePixel = 1
	b.BorderColor3 = C.border
	b.Text = text
	b.Font = ActiveFont
	b.TextSize = 13
	b.TextColor3 = C.text
	b.MouseButton1Click:Connect(cb or function() end)
	return b
end

function makeBox(p, ph)
	local box = Instance.new("TextBox", p)
	box.Size = UDim2.new(1, -4, 0, 26)
	box.BackgroundColor3 = C.section
	box.BorderSizePixel = 1
	box.BorderColor3 = C.border
	box.Text = ""
	box.PlaceholderText = ph or "Name..."
	box.Font = ActiveFont
	box.TextSize = 13
	box.TextColor3 = C.text
	box.PlaceholderColor3 = C.muted
	box.ClearTextOnFocus = false
	return box
end

function makeBind(p, text, getter, id)
	local row = Instance.new("Frame", p)
	row.Size = UDim2.new(1, -4, 0, 26)
	row.BackgroundTransparency = 1
	label(row, text, UDim2.new(), UDim2.new(1, -110, 1, 0), C.text, 13)
	local b = Instance.new("TextButton", row)
	b.Size = UDim2.fromOffset(100, 20)
	b.Position = UDim2.new(1, -104, 0.5, -10)
	b.BackgroundColor3 = C.section
	b.BorderSizePixel = 1
	b.BorderColor3 = C.border
	b.Font = ActiveFont
	b.TextSize = 12
	b.TextColor3 = C.green
	b.AutoButtonColor = false
	b.Text = API.keyToString(getter())
	b.ZIndex = 30
	b.MouseButton1Click:Connect(function()
		awaiting[id] = true
		b.Text = "..."
		b.TextColor3 = C.muted
	end)
	refreshBind[id] = function()
		b.Text = API.keyToString(getter())
		b.TextColor3 = C.green
	end
end

UIS.InputBegan:Connect(function(input, processed)
	if not getgenv().GameSenseActive then return end
	if awaiting.aim then
		if input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode ~= Enum.KeyCode.Unknown then
			awaiting.aim = false S.aimbotKey = input.KeyCode
			if refreshBind.aim then refreshBind.aim() end
		end
		return
	end
	if awaiting.menu then
		if input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode ~= Enum.KeyCode.Unknown then
			awaiting.menu = false S.scriptKey = input.KeyCode
			if refreshBind.menu then refreshBind.menu() end
		end
		return
	end
	if awaiting.speed then
		if input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode ~= Enum.KeyCode.Unknown then
			awaiting.speed = false S.walkSpeedBind = input.KeyCode
			if refreshBind.speed then refreshBind.speed() end
		end
		return
	end
	if awaiting.jump then
		if input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode ~= Enum.KeyCode.Unknown then
			awaiting.jump = false S.jumpLeaveBind = input.KeyCode
			if refreshBind.jump then refreshBind.jump() end
		end
		return
	end
	do
		local b = S.walkSpeedBind
		if type(b) == "string" and Enum.KeyCode[b] then b = Enum.KeyCode[b] S.walkSpeedBind = b end
		if b and input.KeyCode == b then S.walkSpeedHeld = true end
	end
	if input.KeyCode == S.jumpLeaveBind then
		S.jumpLeaveActive = not S.jumpLeaveActive
		if S.jumpLeaveActive and not jumpLeaveThread then
			jumpLeaveThread = task.spawn(function()
				while S.jumpLeaveActive do
					local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
					if hum and hum.Health > 0 then hum.Jump = true end
					pcall(function() VIM:SendKeyEvent(true, Enum.KeyCode.Space, false, game) end)
					task.wait(0.06)
					pcall(function() VIM:SendKeyEvent(false, Enum.KeyCode.Space, false, game) end)
					pcall(function() VIM:SendKeyEvent(true, Enum.KeyCode.Escape, false, game) end)
					task.wait(0.03)
					pcall(function() VIM:SendKeyEvent(false, Enum.KeyCode.Escape, false, game) end)
					pcall(function() VIM:SendKeyEvent(true, Enum.KeyCode.L, false, game) end)
					task.wait(0.03)
					pcall(function() VIM:SendKeyEvent(false, Enum.KeyCode.L, false, game) end)
					pcall(function() VIM:SendKeyEvent(true, Enum.KeyCode.Return, false, game) end)
					task.wait(0.03)
					pcall(function() VIM:SendKeyEvent(false, Enum.KeyCode.Return, false, game) end)
					task.wait(0.01)
				end
				jumpLeaveThread = nil
			end)
		end
		return
	end
	if processed then return end
	if input.KeyCode == S.scriptKey then
		API.toggleMenu()
	elseif input.KeyCode == S.aimbotKey and S.aimbotEnabled then
		if S.aimModeToggle then
			S.isAiming = not S.isAiming
			if S.isAiming then
				local part = getTarget()
				S.lockedTarget = part
				if part then
					local plr = Players:GetPlayerFromCharacter(part.Parent)
					S.lockedUserId = plr and plr.UserId or nil
				else S.isAiming = false S.lockedUserId = nil end
			else S.lockedTarget = nil S.lockedUserId = nil end
		else
			local part = getTarget()
			S.lockedTarget = part
			if part then
				local plr = Players:GetPlayerFromCharacter(part.Parent)
				S.lockedUserId = plr and plr.UserId or nil
				S.isAiming = true
			else S.isAiming = false S.lockedUserId = nil end
		end
	end
end)

UIS.InputEnded:Connect(function(input)
	if not getgenv().GameSenseActive then return end
	do
		local b = S.walkSpeedBind
		if type(b) == "string" and Enum.KeyCode[b] then b = Enum.KeyCode[b] S.walkSpeedBind = b end
		if b and input.KeyCode == b then S.walkSpeedHeld = false end
	end
	if input.KeyCode == S.aimbotKey and not S.aimModeToggle then
		S.isAiming = false S.lockedTarget = nil S.lockedUserId = nil
	end
end)


-- hit/kill: только твой урон (прицел по врагу в момент выстрела)
State.lastShotAt = 0
State.lastShotUid = nil
State.myDamageUids = {} -- [uid] = tick последнего твоего попадания

local function rayEnemyUid()
	local uid = nil
	pcall(function()
		local origin = camera.CFrame.Position
		local dir = camera.CFrame.LookVector * 500
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { player.Character }
		local hit = workspace:Raycast(origin, dir, params)
		if not hit or not hit.Instance then return end
		local model = hit.Instance:FindFirstAncestorOfClass("Model")
		if not model then return end
		local plr = Players:GetPlayerFromCharacter(model)
		if plr and plr ~= player then
			uid = plr.UserId
		end
	end)
	return uid
end

API.addConn(UIS.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		State.lastShotAt = tick()
		State.lastShotUid = rayEnemyUid()
	end
end))

local hitSoundCooldown = {}
local function hookHitSound(plr)
	if plr == player then return end
	local function bind(char)
		local hum = char:WaitForChild("Humanoid", 5)
		if not hum then return end
		local lastHp = hum.Health
		API.addConn(hum.HealthChanged:Connect(function(hp)
			if not getgenv().GameSenseActive then
				lastHp = hp
				return
			end
			local dropped = (tonumber(hp) or 0) < (tonumber(lastHp) or 0) - 0.5
			lastHp = hp
			if not dropped then return end

			local uid = plr.UserId
			-- только ТВОЙ выстрел по НЕМУ (не чужие попадания)
			local recentShot = tick() - (tonumber(State.lastShotAt) or 0) <= 0.35
			local aimedHim = State.lastShotUid == uid
			if not (recentShot and aimedHim) then return end

			State.myDamageUids[uid] = tick()

			if S.soundHitEnabled then
				if hitSoundCooldown[uid] and tick() - hitSoundCooldown[uid] < 0.07 then return end
				hitSoundCooldown[uid] = tick()
				playGSSound(S.soundHitId, S.soundVolume)
			end
		end))
	end
	if plr.Character then task.spawn(bind, plr.Character) end
	API.addConn(plr.CharacterAdded:Connect(function(c) task.spawn(bind, c) end))
end
for _, plr in ipairs(Players:GetPlayers()) do
	hookHitSound(plr)
end
API.addConn(Players.PlayerAdded:Connect(hookHitSound))

-- ================= CONFIG =================
function syncUIToS()
	for id, ctrl in pairs(toggleControllers) do
		if type(id) == "string" and ctrl and ctrl.get then
			local v = ctrl.get() and true or false
			S[id] = v
		end
	end
	for id, ctrl in pairs(sliderControllers) do
		if type(id) == "string" and ctrl and ctrl.get then
			local n = tonumber(ctrl.get())
			if n ~= nil then S[id] = n end
		end
	end
	if State.soundBoxes then
		for key, box in pairs(State.soundBoxes) do
			if box and box.Parent then
				S[key] = box.Text
			end
		end
	end
	if State.textBoxes then
		for key, box in pairs(State.textBoxes) do
			if box and box.Parent then
				S[key] = box.Text
			end
		end
	end
end

function syncSToUI()
	for id, ctrl in pairs(toggleControllers) do
		if type(id) == "string" and ctrl and ctrl.set then
			local v = S[id]
			if v ~= nil then
				pcall(function() ctrl.set(v and true or false) end)
			end
		end
	end
	for id, ctrl in pairs(sliderControllers) do
		if type(id) == "string" and ctrl and ctrl.set then
			local n = tonumber(S[id])
			if n ~= nil then
				pcall(function() ctrl.set(n) end)
			end
		end
	end
	for _, fn in pairs(refreshBind) do pcall(fn) end
	if State.soundBoxes then
		for key, box in pairs(State.soundBoxes) do
			if box and box.Parent and S[key] ~= nil then
				pcall(function() box.Text = tostring(S[key]) end)
			end
		end
	end
	if State.textBoxes then
		for key, box in pairs(State.textBoxes) do
			if box and box.Parent and S[key] ~= nil then
				pcall(function() box.Text = tostring(S[key]) end)
			end
		end
	end
end

function getSettings()
	syncUIToS()
	local out = {}
	for id, ctrl in pairs(toggleControllers) do
		if type(id) == "string" and ctrl and ctrl.get then
			local v = ctrl.get() and true or false
			out[id] = v
			S[id] = v
		end
	end
	for id, ctrl in pairs(sliderControllers) do
		if type(id) == "string" and ctrl and ctrl.get then
			local n = tonumber(ctrl.get())
			if n ~= nil then
				out[id] = n
				S[id] = n
			end
		end
	end
	for k, v in pairs(S) do
		if type(k) == "string" then
			local tv = type(v)
			if tv == "boolean" or tv == "number" or tv == "string" then
				out[k] = v
			end
		end
	end
	out.aimbotKey = API.keyToString(S.aimbotKey)
	out.scriptKey = API.keyToString(S.scriptKey)
	out.walkSpeedBind = API.keyToString(S.walkSpeedBind)
	out.jumpLeaveBind = API.keyToString(S.jumpLeaveBind)
	out.soundStompId = tostring(S.soundStompId or "")
	out.soundRespawnId = tostring(S.soundRespawnId or "")
	out.soundHitId = tostring(S.soundHitId or "")
	out.soundKillId = tostring(S.soundKillId or "")
	out.petName = tostring(S.petName or "Kitty")
	out.petGender = tostring(S.petGender or "Female")
	out.lang = tostring(S.lang or "ru")
	out.emoteId = tostring(S.emoteId or "")
	out.petAccessory = tostring(S.petAccessory or "None")
	out.petGrowth = tonumber(State.petGrowth) or 0
	out.petArousal = tonumber(State.petArousal) or 0
	out.stompCount = tonumber(State.stompCount) or 0
	out.lastSquirtTier = tonumber(State.lastSquirtTier) or 0
	out.petStats = {
		pats = petStats.pats or 0, feeds = petStats.feeds or 0,
		inserts = petStats.inserts or 0, kills = petStats.kills or 0, stomps = petStats.stomps or 0
	}
	local done = {}
	for _, a in ipairs(petAchievements) do if a.done then done[a.id] = true end end
	out.petAchDone = done
	pcall(function()
		out.visualsColor = {S.visualsColor.R, S.visualsColor.G, S.visualsColor.B}
		out.friendColor = {S.friendColor.R, S.friendColor.G, S.friendColor.B}
	end)
	if Watermark then
		out.wmPosX = Watermark.Position.X.Offset
		out.wmPosY = Watermark.Position.Y.Offset
	end
	if KeybindsList then
		out.kbPosX = KeybindsList.Position.X.Offset
		out.kbPosY = KeybindsList.Position.Y.Offset
	end
	out.currentTheme = currentTheme
	out.currentFont = currentFont
	out.ownerUserId = tostring(player.UserId)
	out.ownerName = tostring(player.Name)
	return out
end

function applySettings(cfg)
	if type(cfg) ~= "table" then return end
	for k, v in pairs(cfg) do
		if type(k) == "string" then
			local tv = type(v)
			if tv == "boolean" or tv == "number" or tv == "string" then
				S[k] = v
			end
		end
	end
	local function toKey(name)
		if type(name) == "string" and Enum.KeyCode[name] then return Enum.KeyCode[name] end
		return nil
	end
	local k
	k = toKey(cfg.aimbotKey); if k then S.aimbotKey = k end
	k = toKey(cfg.scriptKey); if k then S.scriptKey = k end
	k = toKey(cfg.walkSpeedBind); if k then S.walkSpeedBind = k end
	k = toKey(cfg.jumpLeaveBind); if k then S.jumpLeaveBind = k end
	S.walkSpeedValue = math.clamp(tonumber(S.walkSpeedValue) or 16, 16, 1000)
	S.walkRamp = math.clamp(tonumber(S.walkRamp) or 120, 20, 800)
	S.jumpDistance = math.clamp(tonumber(S.jumpDistance) or 8, 3, 25)
	S.aimFov = math.clamp(tonumber(S.aimFov) or 150, 1, 500)
	S.aimSmooth = math.clamp(tonumber(S.aimSmooth) or 1, 1, 20)
	S.autoStompRange = math.clamp(tonumber(S.autoStompRange) or 25, 5, 80)
	S.autoSaveInterval = math.clamp(tonumber(S.autoSaveInterval) or 10, 5, 300)
	S.soundVolume = math.clamp(tonumber(S.soundVolume) or 1, 0, 3)
	if type(cfg.visualsColor) == "table" then
		S.visualsColor = Color3.new(cfg.visualsColor[1] or 1, cfg.visualsColor[2] or 1, cfg.visualsColor[3] or 1)
	end
	if type(cfg.friendColor) == "table" then
		S.friendColor = Color3.new(cfg.friendColor[1] or 0.3, cfg.friendColor[2] or 1, cfg.friendColor[3] or 0.3)
	end
	syncSToUI()
	pcall(function()
		if S.bhopEnabled or S.rageBhop or S.autoStrafeEnabled then setupBhop() end
	end)
	pcall(function()
		if S.targetStrafeEnabled and setupStrafe then setupStrafe() end
	end)
	pcall(function()
		if cfg.currentTheme and themes[cfg.currentTheme] and applyTheme then applyTheme(cfg.currentTheme) end
	end)
	pcall(function()
		if cfg.currentFont and fonts[cfg.currentFont] then
			currentFont = cfg.currentFont
			ActiveFont = fonts[currentFont]
			applyFontToAll()
		end
	end)
	pcall(function()
		if Watermark and cfg.wmPosX then Watermark.Position = UDim2.new(0, cfg.wmPosX, 0, cfg.wmPosY or 28) end
		if KeybindsList and cfg.kbPosX then KeybindsList.Position = UDim2.new(0, cfg.kbPosX, 0, cfg.kbPosY or 62) end
	end)
	pcall(updatePetVisuals)
	if type(cfg.petName) == "string" and cfg.petName ~= "" then
		S.petName = cfg.petName
		if refreshPetNameBox then pcall(refreshPetNameBox, S.petName) end
	end
	if cfg.petGrowth ~= nil then
		State.petGrowth = math.clamp(tonumber(cfg.petGrowth) or 0, 0, 100)
		if applyPetScale then pcall(applyPetScale) end
	end
	if cfg.petArousal ~= nil then State.petArousal = math.clamp(tonumber(cfg.petArousal) or 0, 0, 100) end
	if cfg.relationship ~= nil then S.relationship = math.clamp(tonumber(cfg.relationship) or 0, 0, 100) end
	if cfg.lang == "en" or cfg.lang == "ru" then S.lang = cfg.lang end
	if cfg.stompCount ~= nil then State.stompCount = tonumber(cfg.stompCount) or 0 end
	if type(cfg.petStats) == "table" then
		for kk, vv in pairs(cfg.petStats) do
			if petStats[kk] ~= nil then petStats[kk] = tonumber(vv) or petStats[kk] end
		end
	end
	if type(cfg.petAchDone) == "table" then
		for _, a in ipairs(petAchievements) do
			if cfg.petAchDone[a.id] then a.done = true end
		end
		if refreshAchieveList then task.defer(refreshAchieveList) end
	end
	task.defer(function()
		task.wait(0.05)
		syncSToUI()
		task.wait(0.15)
		syncSToUI()
		pcall(function()
			if S.bhopEnabled or S.rageBhop or S.autoStrafeEnabled then setupBhop() end
			if S.targetStrafeEnabled and setupStrafe then setupStrafe() end
		end)
	end)
end

function saveCfg(name, silent)
	if not name or name == "" then return end
	name = tostring(name):gsub("[^%w%-%_]", "_")
	if name == "" then name = "config" end
	API.ensureFolder()
	pcall(function()
		API.setSavedOwner(tostring(player.UserId) .. "|" .. tostring(player.Name))
	end)
	local data = getSettings()
	if type(data) ~= "table" then
		if not silent then showAchievement("Save Failed", "no data") end
		return false
	end
	-- только JSON-safe
	local clean = {}
	for k, v in pairs(data) do
		local tk, tv = type(k), type(v)
		if tk == "string" or tk == "number" then
			if tv == "boolean" or tv == "number" or tv == "string" then
				clean[k] = v
			elseif tv == "table" then
				local ok2, sub = pcall(function() return HttpService:JSONEncode(v) end)
				if ok2 then clean[k] = v end
			end
		end
	end
	local nOn, nNum = 0, 0
	for k, v in pairs(clean) do
		if v == true then nOn = nOn + 1 end
		if type(v) == "number" then nNum = nNum + 1 end
	end
	local ok, enc = pcall(function() return HttpService:JSONEncode(clean) end)
	if not ok or not enc or #enc < 5 then
		if silent ~= true then showAchievement("Save Failed", "JSON error") end
		return false
	end
	-- пути: nested + flat (Real часто не любит вложенные папки)
	ensureCfgUserDir()
	local paths = {
		cfgPath(name),
		cfgFlatPath(name),
		"GameSenseConfigs/" .. GS_EXEC .. "_" .. tostring(player.UserId) .. "_" .. name .. ".json",
		"GameSenseConfigs/" .. name .. ".json",
	}
	local savedPath = nil
	for _, path in ipairs(paths) do
		if gsWriteFile(path, enc) then
			savedPath = path
			break
		end
	end
	if not savedPath then
		if silent ~= true then showAchievement("Save Failed", "writefile") end
		return false
	end
	-- cloud всегда
	pcall(gsCloudSave, name, enc)
	local msg = name .. " · on:" .. tostring(nOn) .. " · cloud"
	if silent == "auto" then
		showAchievement(S.lang == "en" and "Auto Save" or "Автосейв", msg)
	elseif not silent then
		showAchievement("Config Saved", msg)
		if refreshConfigList then pcall(refreshConfigList) end
	end
	return true
end

task.spawn(function()
	task.wait(3) 
	while Screen.Parent do
		local sec = math.clamp(tonumber(S.autoSaveInterval) or 10, 5, 300)
		task.wait(sec)
		if S.autoSaveEnabled ~= false and getgenv().GameSenseActive then
			local ok = pcall(function()
				saveCfg("AUTO_SAVE", "auto")
				local autoName = nil
				pcall(function() autoName = getAuto() end)
				if autoName and autoName ~= "" and autoName ~= "AUTO_SAVE" and autoName ~= "AUTO SAVE" and autoName ~= "autosave" then
					saveCfg(autoName, true)
				end
			end)
		end
	end
end)

-- cfg paths: см. gsDetectExecutor выше


function loadCfg(name)
	if not name or name == "" then return end
	ensureCfgUserDir()
	local content = gsCloudLoad(name)
		or gsReadFile(cfgPath(name))
		or gsReadFile(cfgFlatPath(name))
		or gsReadFile("GameSenseConfigs/" .. GS_EXEC .. "_" .. tostring(player.UserId) .. "_" .. name .. ".json")
		or gsReadFile("GameSenseConfigs/" .. name .. ".json")
	if not content then
		showAchievement("Load Failed", "Config not found")
		return
	end
	local ok = true
	local success, cfg = pcall(function() return HttpService:JSONDecode(content) end)
	if success and type(cfg) == "table" then
		applySettings(cfg)
		API.setSavedOwner(tostring(player.UserId) .. "|" .. tostring(player.Name))
		showAchievement("Config Loaded", "Loaded: " .. name)
	end
end

function setAuto(name)
	API.ensureFolder()
	ensureCfgUserDir()
	local path = "GameSenseConfigs/" .. tostring(player.UserId) .. "_autoload.txt"
	if name and name ~= "" then
		gsWriteFile(path, name)
		pcall(function() gsWriteFile(cfgUserDir() .. "/autoload.txt", name) end)
		showAchievement("Auto-Load Set", name)
	else
		pcall(function() if isfile and isfile(path) and delfile then delfile(path) end end)
		pcall(function() if isfile and isfile(cfgUserDir() .. "/autoload.txt") and delfile then delfile(cfgUserDir() .. "/autoload.txt") end end)
		showAchievement("Auto-Load Cleared", "No auto config")
	end
	if refreshConfigList then refreshConfigList() end
end

function getAuto()
	local c = gsReadFile("GameSenseConfigs/" .. tostring(player.UserId) .. "_autoload.txt")
		or gsReadFile(cfgUserDir() .. "/autoload.txt")
	return c and c ~= "" and c or nil
end

function getCfgs()
	local names = {}
	local seen = {}
	local function addName(n)
		if not n or n == "" or seen[n] then return end
		local uid = tostring(player.UserId)
		if n:sub(1, #uid + 1) == uid .. "_" then
			n = n:sub(#uid + 2)
		end
		if n == "" or seen[n] then return end
		seen[n] = true
		table.insert(names, n)
	end
	-- cloud (Real)
	pcall(function()
		for _, n in ipairs(gsCloudList()) do
			addName(n)
		end
	end)
	pcall(function()
		ensureCfgUserDir()
		local function scan(dir)
			if not listfiles then return end
			local ok, files = pcall(listfiles, dir)
			if not ok or not files then return end
			for _, f in ipairs(files) do
				local n = tostring(f):match("([^/\\]+)%.json$")
				if n then addName(n) end
			end
		end
		scan(cfgUserDir())
		scan(cfgExecDir())
		scan("GameSenseConfigs")
		-- getgenv store
		local store = getgenv().GameSenseCFGStore
		if type(store) == "table" then
			for path, _ in pairs(store) do
				local n = tostring(path):match("([^/\\]+)%.json$")
				if n then addName(n) end
			end
		end
	end)
	table.sort(names)
	return names
end
function delCfg(name)
	if not name or name == "" then return end
	pcall(function()
		ensureCfgUserDir()
		local path = cfgPath(name)
		if isfile(path) then delfile(path) end
	end)
	if getAuto() == name then setAuto(nil) end
	showAchievement("Config Deleted", name)
	if refreshConfigList then refreshConfigList() end
end



ExtraUI = { ChatGui = nil, SpecGui = nil }

-- ================= SPECTATE =================
State.spectateIndex = 1
State.spectateTarget = nil
State._specCamSubject = nil

local function getSpectateList()
	local list = {}
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= player then
			table.insert(list, plr)
		end
	end
	table.sort(list, function(a, b)
		return string.lower(a.Name) < string.lower(b.Name)
	end)
	return list
end

local function setSpectateCamera(plr)
	State.spectateTarget = plr
	pcall(function()
		if not plr or not S.spectateEnabled then
			local cam = workspace.CurrentCamera or camera
			local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
			cam.CameraType = Enum.CameraType.Custom
			if hum then cam.CameraSubject = hum end
			return
		end
		local char = plr.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local head = char and char:FindFirstChild("Head")
		-- Real executor: CurrentCamera
		local cam = workspace.CurrentCamera or camera
		cam.CameraType = Enum.CameraType.Custom
		if hum then
			cam.CameraSubject = hum
		elseif head then
			cam.CameraSubject = head
		elseif root then
			cam.CameraSubject = root
		end
	end)
end

local function refreshSpecPanel()
	local gui = ExtraUI.SpecGui
	if not gui or not gui.Parent then return end
	local list = getSpectateList()
	if #list == 0 then
		State.spectateIndex = 1
		State.spectateTarget = nil
		pcall(function()
			gui.NameLbl.Text = S.lang == "en" and "No players" or "Нет игроков"
			gui.Avatar.Image = ""
		end)
		if S.spectateEnabled then
			setSpectateCamera(nil)
		end
		return
	end
	if State.spectateIndex > #list then State.spectateIndex = 1 end
	if State.spectateIndex < 1 then State.spectateIndex = #list end
	local plr = list[State.spectateIndex]
	State.spectateTarget = plr
	pcall(function()
		gui.NameLbl.Text = (plr.DisplayName or plr.Name) .. "\n@" .. plr.Name
		gui.Avatar.Image = string.format(
			"https://www.roblox.com/headshot-thumbnail/image?userId=%d&width=150&height=150&format=png",
			plr.UserId
		)
		-- fallback rbxthumb
		if gui.Avatar.Image == "" then
			gui.Avatar.Image = "rbxthumb://type=AvatarHeadShot&id=" .. plr.UserId .. "&w=150&h=150"
		end
		gui.IndexLbl.Text = string.format("%d / %d", State.spectateIndex, #list)
	end)
	if S.spectateEnabled then
		setSpectateCamera(plr)
	end
end

local function spectateShift(dir)
	if not S.spectateEnabled then return end
	local list = getSpectateList()
	if #list == 0 then refreshSpecPanel() return end
	State.spectateIndex = State.spectateIndex + dir
	if State.spectateIndex > #list then State.spectateIndex = 1 end
	if State.spectateIndex < 1 then State.spectateIndex = #list end
	refreshSpecPanel()
end

local function buildSpectatePanel()
	if ExtraUI.SpecGui and ExtraUI.SpecGui.Parent then
		ExtraUI.SpecGui.Visible = S.spectateEnabled and true or false
		return ExtraUI.SpecGui
	end
	local frame = Instance.new("Frame")
	frame.Name = "GSSpectate"
	frame.Parent = Screen
	frame.Size = UDim2.fromOffset(260, 110)
	frame.Position = UDim2.new(0.5, -130, 0, 72)
	frame.BackgroundColor3 = C.panel or Color3.fromRGB(24, 24, 30)
	frame.BorderSizePixel = 0
	frame.ZIndex = 80
	frame.Visible = false
	Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 8)
	local st = Instance.new("UIStroke", frame)
	st.Color = C.green or Color3.fromRGB(145, 200, 60)
	st.Thickness = 1.5

	local avatar = Instance.new("ImageLabel", frame)
	avatar.Name = "Avatar"
	avatar.Size = UDim2.fromOffset(64, 64)
	avatar.Position = UDim2.fromOffset(12, 12)
	avatar.BackgroundColor3 = C.section or Color3.fromRGB(30, 30, 38)
	avatar.BorderSizePixel = 0
	avatar.ScaleType = Enum.ScaleType.Crop
	Instance.new("UICorner", avatar).CornerRadius = UDim.new(0, 8)

	local nameLbl = Instance.new("TextLabel", frame)
	nameLbl.Name = "NameLbl"
	nameLbl.Size = UDim2.fromOffset(120, 40)
	nameLbl.Position = UDim2.fromOffset(86, 10)
	nameLbl.BackgroundTransparency = 1
	nameLbl.Font = ActiveFont
	nameLbl.TextSize = 13
	nameLbl.TextColor3 = C.text or Color3.fromRGB(235, 235, 240)
	nameLbl.TextXAlignment = Enum.TextXAlignment.Left
	nameLbl.TextYAlignment = Enum.TextYAlignment.Top
	nameLbl.Text = "—"
	nameLbl.TextWrapped = true

	local indexLbl = Instance.new("TextLabel", frame)
	indexLbl.Name = "IndexLbl"
	indexLbl.Size = UDim2.fromOffset(120, 18)
	indexLbl.Position = UDim2.fromOffset(86, 52)
	indexLbl.BackgroundTransparency = 1
	indexLbl.Font = ActiveFont
	indexLbl.TextSize = 12
	indexLbl.TextColor3 = C.muted or Color3.fromRGB(140, 140, 150)
	indexLbl.TextXAlignment = Enum.TextXAlignment.Left
	indexLbl.Text = "0 / 0"

	local leftBtn = Instance.new("TextButton", frame)
	leftBtn.Name = "Left"
	leftBtn.Size = UDim2.fromOffset(36, 28)
	leftBtn.Position = UDim2.fromOffset(86, 72)
	leftBtn.BackgroundColor3 = C.section or Color3.fromRGB(30, 30, 38)
	leftBtn.BorderSizePixel = 0
	leftBtn.Text = "◀"
	leftBtn.Font = ActiveFont
	leftBtn.TextSize = 16
	leftBtn.TextColor3 = C.text
	leftBtn.AutoButtonColor = false
	Instance.new("UICorner", leftBtn).CornerRadius = UDim.new(0, 6)

	local rightBtn = Instance.new("TextButton", frame)
	rightBtn.Name = "Right"
	rightBtn.Size = UDim2.fromOffset(36, 28)
	rightBtn.Position = UDim2.fromOffset(128, 72)
	rightBtn.BackgroundColor3 = C.section or Color3.fromRGB(30, 30, 38)
	rightBtn.BorderSizePixel = 0
	rightBtn.Text = "▶"
	rightBtn.Font = ActiveFont
	rightBtn.TextSize = 16
	rightBtn.TextColor3 = C.text
	rightBtn.AutoButtonColor = false
	Instance.new("UICorner", rightBtn).CornerRadius = UDim.new(0, 6)

	local exitBtn = Instance.new("TextButton", frame)
	exitBtn.Name = "Exit"
	exitBtn.Size = UDim2.fromOffset(56, 28)
	exitBtn.Position = UDim2.fromOffset(192, 72)
	exitBtn.BackgroundColor3 = C.off or Color3.fromRGB(55, 55, 65)
	exitBtn.BorderSizePixel = 0
	exitBtn.Text = "OFF"
	exitBtn.Font = ActiveFont
	exitBtn.TextSize = 12
	exitBtn.TextColor3 = C.text
	exitBtn.AutoButtonColor = false
	Instance.new("UICorner", exitBtn).CornerRadius = UDim.new(0, 6)

	leftBtn.MouseButton1Click:Connect(function()
		spectateShift(-1)
	end)
	rightBtn.MouseButton1Click:Connect(function()
		spectateShift(1)
	end)
	exitBtn.MouseButton1Click:Connect(function()
		S.spectateEnabled = false
		if toggleControllers.spectateEnabled then
			pcall(function() toggleControllers.spectateEnabled.set(false) end)
		end
		frame.Visible = false
		setSpectateCamera(nil)
		showAchievement("Spectate", "OFF")
	end)

	-- drag panel
	local drag, d0, p0 = false, nil, nil
	frame.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			drag = true
			d0 = input.Position
			p0 = frame.Position
		end
	end)
	UIS.InputChanged:Connect(function(input)
		if drag and input.UserInputType == Enum.UserInputType.MouseMovement then
			local d = input.Position - d0
			frame.Position = UDim2.new(p0.X.Scale, p0.X.Offset + d.X, p0.Y.Scale, p0.Y.Offset + d.Y)
		end
	end)
	UIS.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then drag = false end
	end)

	ExtraUI.SpecGui = frame
	-- convenience refs
	frame.NameLbl = nameLbl
	frame.Avatar = avatar
	frame.IndexLbl = indexLbl
	return frame
end

function API.setSpectateEnabled(on)
	S.spectateEnabled = on and true or false
	local gui = buildSpectatePanel()
	if S.spectateEnabled then
		gui.Visible = true
		State.spectateIndex = State.spectateIndex or 1
		refreshSpecPanel()
		showAchievement("Spectate", "ON")
	else
		gui.Visible = false
		State.spectateTarget = nil
		setSpectateCamera(nil)
		showAchievement("Spectate", "OFF")
	end
end

-- клавиши [ ] листают спек
API.addConn(UIS.InputBegan:Connect(function(input, gp)
	if gp or not S.spectateEnabled then return end
	if input.KeyCode == Enum.KeyCode.LeftBracket or input.KeyCode == Enum.KeyCode.Q then
		-- Q занят аимботом часто — только скобки
	end
	if input.KeyCode == Enum.KeyCode.LeftBracket then
		spectateShift(-1)
	elseif input.KeyCode == Enum.KeyCode.RightBracket then
		spectateShift(1)
	end
end))

-- если цель ушла — обновить
API.addConn(Players.PlayerRemoving:Connect(function()
	if S.spectateEnabled then
		task.defer(refreshSpecPanel)
	end
end))
API.addConn(Players.PlayerAdded:Connect(function()
	if S.spectateEnabled then
		task.defer(refreshSpecPanel)
	end
end))

task.spawn(function()
	while Screen and Screen.Parent do
		if S.spectateEnabled and State.spectateTarget then
			local plr = State.spectateTarget
			if not plr.Parent then
				refreshSpecPanel()
			else
				-- держим камеру на цели
				local char = plr.Character
				local hum = char and char:FindFirstChildOfClass("Humanoid")
				if hum then
					pcall(function()
						local cam = workspace.CurrentCamera
						if cam and cam.CameraSubject ~= hum then
							cam.CameraType = Enum.CameraType.Custom
							cam.CameraSubject = hum
						end
					end)
				end
			end
		end
		task.wait(0.35)
	end
end)



function applyTheme(name)
	if not themes[name] then return end
	currentTheme = name
	C = themes[name]
	pcall(function()
		if Main then Main.BackgroundColor3 = C.bg end
		if Header then Header.BackgroundColor3 = C.panel end
		if Sidebar then Sidebar.BackgroundColor3 = C.panel end
		if Content then Content.BackgroundColor3 = C.bg end
		if TopBar then TopBar.BackgroundColor3 = C.panel end
		if Title then Title.TextColor3 = C.green end
	end)
	pcall(function()
		for _, data in pairs(buttons or {}) do
			if data.btn then
				if data.marker and data.marker.Visible then
					data.btn.BackgroundColor3 = C.section
					data.btn.TextColor3 = C.text
				else
					data.btn.BackgroundColor3 = C.panel
					data.btn.TextColor3 = C.muted
				end
				if data.marker then data.marker.BackgroundColor3 = C.green end
			end
		end
	end)
end
function initMenuPages()
PageBuild = {}

function _pageShell(page, titleLeft, titleRight)
	local left, leftB = section(page, titleLeft)
	local right, rightB = section(page, titleRight)
	return left, leftB, right, rightB
end

function PageBuild.Rage(leftB, rightB)
	local gFov = slider(leftB, "FOV", 1, 500, 150, "aimFov")
	local gSm = slider(leftB, "Smoothness", 1, 20, 1, "aimSmooth")
	local gSF = toggle(leftB, "Show FOV", false, "showFov")
	local gMP = toggle(leftB, "Multi-point", false, "multiPoint")
	local gTM = toggle(leftB, "Toggle Mode", false, "aimModeToggle")
	local gTS = toggle(leftB, "Target Strafe", false, "targetStrafeEnabled")
	local gTSS = slider(leftB, "TS Speed", 1, 30, 8, "targetStrafeSpeed")
	local gTSH = slider(leftB, "TS Height", 0, 20, 4)
	local gTSR = slider(leftB, "TS Radius", 3, 25, 9)
	local gTr = toggle(rightB, "Trigger Bot", false, "triggerBotEnabled")
	local gTD = slider(rightB, "Trigger Delay ms", 0, 200, 0)
	local gTH = slider(rightB, "Hold ms", 1, 50, 10)
	local gRes = toggle(rightB, "Resolver", false, "resolverEnabled")
	task.spawn(function()
		while Screen.Parent do
			S.aimFov = gFov() S.aimSmooth = gSm() S.showFov = gSF() S.multiPoint = gMP()
			S.aimModeToggle = gTM() S.triggerBotEnabled = gTr()
			S.triggerClickDelay = gTD() / 1000 S.triggerHoldTime = gTH() / 1000
			S.resolverEnabled = gRes() S.targetStrafeSpeed = gTSS()
			S.targetStrafeHeight = gTSH() S.targetStrafeRadius = gTSR()
			local en = gTS()
			if en ~= S.targetStrafeEnabled then
				S.targetStrafeEnabled = en
				if en then setupStrafe() else if strafeConn then pcall(function() strafeConn:Disconnect() end) strafeConn = nil end end
			end
			API.updateFov()
			task.wait(0.05)
		end
	end)
end

function PageBuild.Visuals(leftB, rightB)
	local g1 = toggle(leftB, "Enabled", false, "visualsEnabled")
	local g2 = toggle(leftB, "Boxes", false, "showBoxes")
	local g3 = toggle(leftB, "Names", false, "showNames")
	local g4 = toggle(leftB, "Health", false, "showHealth")
	local g5 = toggle(leftB, "Skeleton", false, "showSkeleton")
	local g6 = toggle(leftB, "Target HUD", false, "showTargetInfo")
	local g7 = toggle(leftB, "Aim View", false, "showAimView")
	local g9 = toggle(rightB, "Team check", false, "teamCheck")
	local g10 = toggle(rightB, "Friend immunity", true, "friendCheck")
	local g11 = slider(rightB, "Distance", 100, 3000, 1000, "maxDistance")
	makeBtn(rightB, "Who use cheat", function()
		local results = scanForCheats()
		if #results == 0 then
			showAchievement("No Scripters", "на этом сервере нету скриптеров")
		else
			for _, r in ipairs(results) do
				showAchievement(r.player, "использует " .. r.cheat)
			end
		end
	end)
	task.spawn(function()
		while Screen.Parent do
			S.visualsEnabled = g1() S.showBoxes = g2() S.showNames = g3()
			S.showHealth = g4() S.showSkeleton = g5() S.showTargetInfo = g6()
			S.showAimView = g7() S.teamCheck = g9() S.friendCheck = g10()
			S.maxDistance = g11()
			task.wait(0.1)
		end
	end)

end

function PageBuild.AntiAim(leftB, rightB)
	local a1 = toggle(leftB, "Enabled", false, "aaEnabled")
	local a2 = slider(leftB, "Yaw", -180, 180, 0)
	local a3 = slider(leftB, "Pitch", -89, 89, 0)
	local a4 = toggle(leftB, "Jitter", false, "aaJitter")
	local a5 = slider(leftB, "Jitter Range", 5, 90, 35)
	local a6 = slider(leftB, "Jitter Interval ms", 10, 200, 50)
	local a7 = toggle(rightB, "Spin", false, "aaSpin")
	local a8 = slider(rightB, "Spin Speed", 1, 30, 8)
	local a9 = toggle(rightB, "Backward", false, "aaBackward")
	local a10 = toggle(rightB, "Left", false, "aaLeft")
	local a11 = toggle(rightB, "Right", false, "aaRight")
	local a12 = toggle(rightB, "Random", false, "aaRandom")
	local a13 = toggle(rightB, "Teleport AA", false, "teleportAA")
	task.spawn(function()
		while Screen.Parent do
			S.aaEnabled = a1() S.aaYaw = a2() S.aaPitch = a3() S.aaJitter = a4()
			S.aaJitterRange = a5() S.jitterInterval = a6() / 1000
			S.aaSpin = a7() S.aaSpinSpeed = a8() S.aaBackward = a9()
			S.aaLeft = a10() S.aaRight = a11() S.aaRandom = a12() S.teleportAA = a13()
			task.wait(0.05)
		end
	end)
end



local function getPlayerCash()
	local cash = 0
	pcall(function()
		local df = player:FindFirstChild("DataFolder") or player:FindFirstChild("Data")
		if df then
			local c = df:FindFirstChild("Currency") or df:FindFirstChild("Cash") or df:FindFirstChild("Money")
			if c then cash = tonumber(c.Value) or 0 end
		end
	end)
	pcall(function()
		local ls = player:FindFirstChild("leaderstats")
		if ls then
			local c = ls:FindFirstChild("Cash") or ls:FindFirstChild("Money") or ls:FindFirstChild("Currency")
			if c then cash = tonumber(c.Value) or cash end
		end
	end)
	pcall(function()
		local be = player.Character and player.Character:FindFirstChild("BodyEffects")
		if be then
			local c = be:FindFirstChild("Cash") or be:FindFirstChild("Money")
			if c then cash = tonumber(c.Value) or cash end
		end
	end)
	return cash
end

local function parseShopPrice(inst)
	if not inst then return 0 end
	local n = tostring(inst.Name or "")
	local p = n:match("%$(%d+)") or n:match("(%d+)%s*%$")
	return tonumber(p) or 0
end

-- ================= AUTO ARMOR + HP SAFE (Da Hood) =================
local lastArmorBuy, lastHpSafe = 0, 0
local armorBusy = false
local MILL_POSITIONS = {
	CFrame.new(-16.5, 25.5, -282.5),
	CFrame.new(328.0, 49.0, -595.0),
	CFrame.new(-266.0, 22.0, -413.0),
	CFrame.new(-480.0, 21.0, -120.0),
}

local function getBodyArmor(char)
	if not char then return 0 end
	local be = char:FindFirstChild("BodyEffects")
	if not be then return 0 end
	local a = be:FindFirstChild("Armor") or be:FindFirstChild("Defence") or be:FindFirstChild("Defense")
	if a and type(a.Value) == "number" then return tonumber(a.Value) or 0 end
	return 0
end

local function findArmorShopPart()
	local shop = nil
	pcall(function()
		shop = workspace:FindFirstChild("Ignored") and workspace.Ignored:FindFirstChild("Shop")
	end)
	if not shop then
		pcall(function()
			for _, v in ipairs(workspace:GetDescendants()) do
				if v.Name == "Shop" and v:IsA("Folder") or v:IsA("Model") then
					local n = string.lower(tostring(v.Parent and v.Parent.Name or ""))
					if n:find("ignore") or true then
						shop = v
						break
					end
				end
			end
		end)
	end
	if not shop then return nil, nil end
	local best, bestCd, bestDist = nil, nil, math.huge
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local myPos = root and root.Position or Vector3.zero
	for _, v in ipairs(shop:GetChildren()) do
		local n = string.lower(v.Name or "")
		if n:find("armor") then
			local part = v:FindFirstChild("Head") or v:FindFirstChildWhichIsA("BasePart", true)
			local cd = v:FindFirstChildWhichIsA("ClickDetector", true)
			if part and cd then
				local d = (part.Position - myPos).Magnitude
				if d < bestDist then
					bestDist = d
					best = part
					bestCd = cd
				end
			end
		end
	end
	return best, bestCd
end

local function buyArmorDH(force)
	if armorBusy then return false end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then return false end
	local part, cd = findArmorShopPart()
	local price = 0
	if part then
		price = parseShopPrice(part.Parent) or parseShopPrice(part) or 0
	end
	if price <= 0 then price = 100 end -- типичная броня
	local cash = getPlayerCash()
	if cash < price then
		-- нет денег — без ТП
		return false
	end
	armorBusy = true
	local ok = false
	pcall(function()
		local saved = root.CFrame
		if part and cd then
			root.CFrame = part.CFrame + Vector3.new(0, 3.2, 0)
			root.AssemblyLinearVelocity = Vector3.zero
			task.wait(0.25)
			for i = 1, 4 do
				pcall(function() fireclickdetector(cd) end)
				pcall(function() fireclickdetector(cd, 1) end)
				task.wait(0.12)
			end
			pcall(function()
				local re = game:GetService("ReplicatedStorage"):FindFirstChild("MainEvent")
				if re then
					re:FireServer("BuyItem", "Armor")
					re:FireServer("BuyItem", "[Armor]")
				end
			end)
			task.wait(0.2)
			root.CFrame = saved
			root.AssemblyLinearVelocity = Vector3.zero
			ok = true
		else
			local re = game:GetService("ReplicatedStorage"):FindFirstChild("MainEvent")
			if re then
				pcall(function() re:FireServer("BuyItem", "Armor") end)
				ok = true
			end
		end
	end)
	armorBusy = false
	return ok
end

local function findMillCFrame()
	local best = nil
	pcall(function()
		for _, v in ipairs(workspace:GetDescendants()) do
			if v:IsA("BasePart") then
				local n = string.lower(v.Name or "")
				if n:find("mill") and not n:find("cam") then
					best = v.CFrame + Vector3.new(0, 4, 0)
					break
				end
			end
		end
	end)
	if best then return best end
	return MILL_POSITIONS[1]
end

local function tpToMill()
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then return false end
	pcall(function()
		root.CFrame = findMillCFrame()
		root.AssemblyLinearVelocity = Vector3.zero
	end)
	return true
end

-- сразу при включении Auto Armor
local lastArmorToggle = false
task.spawn(function()
	while Screen and Screen.Parent do
		pcall(function()
			if not getgenv().GameSenseActive then return end
			local char = player.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if not char or not hum or hum.Health <= 0 then return end

			local on = S.autoArmorEnabled == true
			-- включил только что → сразу купить
			if on and not lastArmorToggle then
				lastArmorBuy = tick()
				task.spawn(function()
					buyArmorDH(true)
					showAchievement("Auto Armor", "buy")
				end)
			end
			lastArmorToggle = on

			if on then
				local armor = getBodyArmor(char)
				local need = math.clamp(tonumber(S.autoArmorBelow) or 50, 0, 130)
				-- ниже ИЛИ равно порогу (при 0 — покупает когда броня 0)
				if armor <= need and tick() - lastArmorBuy > 3.5 and not armorBusy then
					lastArmorBuy = tick()
					task.spawn(function()
						buyArmorDH(true)
					end)
				end
			end

			if S.hpSafeEnabled then
				local th = math.clamp(tonumber(S.hpSafeThreshold) or 30, 1, 100)
				if hum.Health > 0 and hum.Health <= th and tick() - lastHpSafe > 4 then
					lastHpSafe = tick()
					tpToMill()
					showAchievement("HP Safe", "Mill Base")
				end
			end
		end)
		task.wait(0.35)
	end
end)


-- ================= AUTO HEAL (еда + stim) =================
local healBusy = false
local lastHealBuy = 0
local FOOD_NAMES = {
	"Pizza", "Taco", "Hamburger", "Chicken", "Donut", "Apple", "Chips", "Cranberry", "Lemonade", "Starblox Latte",
}
local STIM_NAMES = { "Stim", "Steroid", "[Stim]", "Medkit", "Bandage" }

local function findShopClick(sub)
	sub = string.lower(sub or "")
	local shop = nil
	pcall(function()
		shop = workspace:FindFirstChild("Ignored") and workspace.Ignored:FindFirstChild("Shop")
	end)
	if not shop then return nil, nil end
	local best, bestCd, bestDist = nil, nil, math.huge
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local myPos = root and root.Position or Vector3.zero
	for _, v in ipairs(shop:GetChildren()) do
		local n = string.lower(v.Name or "")
		if n:find(sub, 1, true) then
			local part = v:FindFirstChild("Head") or v:FindFirstChildWhichIsA("BasePart", true)
			local cd = v:FindFirstChildWhichIsA("ClickDetector", true)
			if part and cd then
				local d = (part.Position - myPos).Magnitude
				if d < bestDist then
					bestDist, best, bestCd = d, part, cd
				end
			end
		end
	end
	return best, bestCd
end

local function shopBuyByName(name)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then return false end
	local part, cd = findShopClick(name)
	local price = 0
	if part then
		price = parseShopPrice(part.Parent) or parseShopPrice(part) or 0
	end
	if price <= 0 then
		-- еда/stim обычно дешёвые
		if string.lower(name):find("stim") then price = 50 else price = 5 end
	end
	local cash = getPlayerCash()
	if cash < price then
		return false -- нет денег, без ТП
	end
	if not part or not cd then
		pcall(function()
			local re = game:GetService("ReplicatedStorage"):FindFirstChild("MainEvent")
			if re then
				re:FireServer("BuyItem", name)
				re:FireServer("BuyItem", "[" .. name .. "]")
			end
		end)
		return true
	end
	local saved = root.CFrame
	pcall(function()
		root.CFrame = part.CFrame + Vector3.new(0, 3.2, 0)
		root.AssemblyLinearVelocity = Vector3.zero
	end)
	task.wait(0.2)
	for _ = 1, 4 do
		pcall(function() fireclickdetector(cd) end)
		pcall(function() fireclickdetector(cd, 1) end)
		task.wait(0.1)
	end
	pcall(function()
		root.CFrame = saved
		root.AssemblyLinearVelocity = Vector3.zero
	end)
	return true
end

local function findToolByNames(names)
	local char = player.Character
	local bp = player:FindFirstChild("Backpack")
	for _, nm in ipairs(names) do
		local low = string.lower(nm)
		if char then
			for _, t in ipairs(char:GetChildren()) do
				if t:IsA("Tool") and string.lower(t.Name):find(low, 1, true) then
					return t
				end
			end
		end
		if bp then
			for _, t in ipairs(bp:GetChildren()) do
				if t:IsA("Tool") and string.lower(t.Name):find(low, 1, true) then
					return t
				end
			end
		end
	end
	return nil
end

local function useTool(tool)
	if not tool then return false end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum then return false end
	pcall(function()
		if tool.Parent ~= char then
			hum:EquipTool(tool)
		end
	end)
	task.wait(0.15)
	pcall(function() tool:Activate() end)
	-- ещё клики VIM на всякий
	pcall(function()
		if VIM then
			VIM:SendMouseButtonEvent(0, 0, 0, true, game, 0)
			task.wait(0.05)
			VIM:SendMouseButtonEvent(0, 0, 0, false, game, 0)
		end
	end)
	return true
end

local function doHealCycle()
	if healBusy then return end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not char or not hum or hum.Health <= 0 then return end
	local need = math.clamp(tonumber(S.autoHealBelow) or 50, 1, 100)
	if hum.Health >= hum.MaxHealth then return end
	if hum.Health >= need and not S.autoHealEnabled then return end
	healBusy = true
	pcall(function()
		if S.autoStimEnabled then
			local stim = findToolByNames(STIM_NAMES)
			if not stim then
				if not shopBuyByName("Stim") then
					-- нет денег
				else
					task.wait(0.35)
					stim = findToolByNames(STIM_NAMES)
				end
			end
			if stim then
				for _ = 1, 3 do
					useTool(stim)
					task.wait(0.25)
				end
			end
		end

		if not S.autoHealEnabled then return end
		local foodKey = tostring(S.autoHealFood or "Pizza")
		local foodNames = { foodKey, "[" .. foodKey .. "]" }
		local safety = 0
		-- жрём пока HP не восстановится (до макса или safety)
		while safety < 20 do
			safety = safety + 1
			hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
			if not hum or hum.Health <= 0 then break end
			if hum.Health >= hum.MaxHealth - 1 then break end

			local food = findToolByNames(foodNames)
			if not food then
				local bought = shopBuyByName(foodKey)
				if not bought then
					break -- нет денег — стоп, без бесконечного ТП
				end
				task.wait(0.35)
				food = findToolByNames(foodNames)
			end
			if food then
				-- жмём несколько раз, пока tool не кончится
				for click = 1, 6 do
					if not food.Parent then break end
					useTool(food)
					task.wait(0.2)
					hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
					if hum and hum.Health >= hum.MaxHealth - 1 then break end
					food = findToolByNames(foodNames)
					if not food then break end
				end
			else
				break
			end
			task.wait(0.15)
		end
	end)
	healBusy = false
end

task.spawn(function()
	while Screen and Screen.Parent do
		pcall(function()
			if not getgenv().GameSenseActive then return end
			if not S.autoHealEnabled and not S.autoStimEnabled then return end
			local char = player.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if not hum or hum.Health <= 0 then return end
			local need = math.clamp(tonumber(S.autoHealBelow) or 50, 1, 100)
			local low = hum.Health < need or (S.autoStimEnabled and hum.Health < hum.MaxHealth * 0.9)
			if low and tick() - lastHealBuy > 2.5 and not healBusy then
				lastHealBuy = tick()
				task.spawn(doHealCycle)
			end
		end)
		task.wait(0.4)
	end
end)

function PageBuild.Misc(leftB, rightB)


	local m1 = toggle(leftB, "B-Hop", false, "bhopEnabled")
	local mRage = toggle(leftB, "Rage Bhop (HVH)", false, "rageBhop")
	local mJumpDist = slider(leftB, "Jump Distance", 3, 25, 8, "jumpDistance")
	local m2 = toggle(leftB, "Auto Strafe", false, "autoStrafeEnabled")
	local m3 = toggle(leftB, "Walkspeed Rage", false, "walkSpeedEnabled")
	local m4 = slider(leftB, "Speed (max 1000)", 16, 1000, 16, "walkSpeedValue")
	local m5 = slider(leftB, "Ramp / sec", 20, 800, 120, "walkRamp")
	local mAF = toggle(leftB, S.lang == "en" and "Anti Fling" or "Anti Fling", false, "antiFlingEnabled")
	makeBind(leftB, "Speed hold", function() return S.walkSpeedBind end, "speed")
	makeBind(rightB, "Aimbot", function() return S.aimbotKey end, "aim")
	makeBind(rightB, "Menu", function() return S.scriptKey end, "menu")
	makeBind(rightB, "Jump Leave", function() return S.jumpLeaveBind end, "jump")
	local m6 = toggle(rightB, "Watermark", true, "watermarkEnabled")
	local m7 = toggle(rightB, "WM FPS", true, "wmShowFps")
	local m8 = toggle(rightB, "WM Ping", true, "wmShowPing")
	local m9 = toggle(rightB, "WM Time", true, "wmShowTime")
	local m10 = toggle(rightB, "WM Name", true, "wmShowName")
	local m11 = toggle(rightB, "Keybinds list", true, "keybindsListVisible")
	local mAS = toggle(rightB, "Auto Stomp", false, "autoStompEnabled")
	local mAR = slider(rightB, "Stomp Range", 5, 80, 25, "autoStompRange")
	local mArmor = toggle(leftB, S.lang == "en" and "Auto Armor" or "Auto Armor", false, "autoArmorEnabled")
	local mArmorSl = slider(leftB, S.lang == "en" and "Buy armor below" or "Броня ниже", 0, 130, 50, "autoArmorBelow")
	local mHpSafe = toggle(leftB, S.lang == "en" and "HP Safe (Mill)" or "HP Safe (Mill)", false, "hpSafeEnabled")
	local mHpSl = slider(leftB, S.lang == "en" and "HP Safe below" or "HP ниже", 1, 100, 30, "hpSafeThreshold")
	local mHeal = toggle(leftB, "Auto Heal", false, "autoHealEnabled")
	local mHealSl = slider(leftB, S.lang == "en" and "Heal HP below" or "Хил HP ниже", 1, 100, 50, "autoHealBelow")
	local mStim = toggle(leftB, "Auto Stim", false, "autoStimEnabled")
	label(leftB, S.lang == "en" and "Food:" or "Еда:", UDim2.new(), UDim2.new(1, 0, 0, 16), C.muted, 12)
	local foodLabel = label(leftB, tostring(S.autoHealFood or "Pizza"), UDim2.new(), UDim2.new(1, 0, 0, 18), C.green, 12)
	local foods = {"Pizza", "Taco", "Hamburger", "Chicken", "Donut", "Apple", "Chips"}
	for _, fn in ipairs(foods) do
		local nm = fn
		makeBtn(leftB, nm, function()
			S.autoHealFood = nm
			foodLabel.Text = nm
			showAchievement("Food", nm)
		end)
	end

	local mSpec = toggle(rightB, S.lang == "en" and "Spectate" or "Spectate", false, "spectateEnabled")
	label(rightB, S.lang == "en" and "Panel appears when ON" or "Панель появится при ВКЛ", UDim2.new(), UDim2.new(1, 0, 0, 18), C.muted, 11)

	task.spawn(function()
		local lastWalkUI = m3()
		local lastSpec = false
		while Screen.Parent do
			local bhop = m1() local rage = mRage() local astr = m2()
			if bhop ~= S.bhopEnabled or rage ~= S.rageBhop or astr ~= S.autoStrafeEnabled then
				S.bhopEnabled = bhop S.rageBhop = rage S.autoStrafeEnabled = astr
				setupBhop()
			end
			S.jumpDistance = mJumpDist()
			local walkOn = m3()
			S.walkSpeedValue = m4()
			S.walkRamp = m5()
			S.antiFlingEnabled = mAF()
			if walkOn and not lastWalkUI then
				S.liveSpeed = 16
				S.walkSpeedHeld = false
				local char = player.Character
				if char then
					local hum = char:FindFirstChildOfClass("Humanoid")
					if hum then pcall(function() hum.Health = 0 end) end
				end
			end
			lastWalkUI = walkOn
			S.walkSpeedEnabled = walkOn
			S.watermarkEnabled = m6() S.wmShowFps = m7() S.wmShowPing = m8()
			S.wmShowTime = m9() S.wmShowName = m10() S.keybindsListVisible = m11()
			S.autoStompEnabled = mAS()
			S.autoStompRange = mAR()
			S.autoArmorEnabled = mArmor()
			S.autoArmorBelow = mArmorSl()
			S.hpSafeEnabled = mHpSafe()
			S.hpSafeThreshold = mHpSl()
			S.autoHealEnabled = mHeal()
			S.autoHealBelow = mHealSl()
			S.autoStimEnabled = mStim()
			local sp = mSpec()
			if sp ~= lastSpec then
				lastSpec = sp
				API.setSpectateEnabled(sp)
			end
			S.spectateEnabled = sp
			task.wait(0.15)
		end
	end)

	-- Anti Fling: cancel extreme local character velocities without affecting normal movement.
	task.spawn(function()
		while Screen and Screen.Parent do
			if S.antiFlingEnabled and getgenv().GameSenseActive then
				pcall(function()
					local char = player.Character
					local root = char and (char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Torso"))
					local hum = char and char:FindFirstChildOfClass("Humanoid")
					if not root or not hum or hum.Health <= 0 then return end
					local linear = root.AssemblyLinearVelocity
					local angular = root.AssemblyAngularVelocity
					if linear.Magnitude > 120 then
						root.AssemblyLinearVelocity = Vector3.zero
					end
					if angular.Magnitude > 100 then
						root.AssemblyAngularVelocity = Vector3.zero
					end
				end)
			end
			task.wait(0.05)
		end
	end)

end


function PageBuild.Pet(leftB, rightB)
	local pEnable = toggle(leftB, S.lang == "en" and "Show Pet" or "Показать кота", true, "petEnabled")
	local pFreeze = toggle(leftB, S.lang == "en" and "Freeze (no run)" or "Freeze (не бегать)", false, "petFrozen")

	label(leftB, S.lang == "en" and "Pet name" or "Имя питомца", UDim2.new(), UDim2.new(1, 0, 0, 18), C.green, 13)
	local nameBox = makeBox(leftB, "Kitty")
	nameBox.Text = S.petName
	refreshPetNameBox = function(n)
		nameBox.Text = n or S.petName
	end
	nameBox.FocusLost:Connect(function()
		local n = nameBox.Text
		if n and n ~= "" then
			S.petName = n
			updatePetVisuals()
			local st = getSpeechStyle()
			petSay(st.name(n))
		end
	end)

	label(leftB, S.lang == "en" and "Gender (speech)" or "Пол (стиль речи)", UDim2.new(), UDim2.new(1, 0, 0, 18), C.green, 13)
	makeBtn(leftB, S.lang == "en" and "♀ Female" or "♀ Женский", function()
		S.petGender = "Female"
		petSay(S.lang == "en" and "hehe, im a girl now~" or "хихи, теперь я девочка~")
	end)
	makeBtn(leftB, S.lang == "en" and "♂ Male" or "♂ Мужской", function()
		S.petGender = "Male"
		petSay(S.lang == "en" and "ok, im a boy now" or "ок, теперь я пацан")
	end)
	makeBtn(leftB, S.lang == "en" and "◎ Other" or "◎ Другой", function()
		S.petGender = "Other"
		petSay(S.lang == "en" and "hehe~ im special" or "хихи~ я особенный")
	end)

	makeBtn(leftB, S.lang == "en" and "🍖 Take food" or "🍖 Взять еду", function()
		startHolding("food")
	end)
	makeBtn(leftB, S.lang == "en" and "🥛 Take milk" or "🥛 Взять молоко", function()
		startHolding("milk")
	end)
	makeBtn(leftB, S.lang == "en" and "🍆 Take eggplant" or "🍆 Взять баклажан", function()
		startHolding("eggplant")
	end)
	makeBtn(leftB, S.lang == "en" and "🍌 Take banana" or "🍌 Взять банан", function()
		startHolding("banana")
	end)
	makeBtn(leftB, S.lang == "en" and "Cancel item" or "Отменить предмет", function()
		clearHolding()
	end)

	label(leftB, S.lang == "en" and "Hunger / Thirst" or "Голод / Жажда", UDim2.new(), UDim2.new(1, 0, 0, 18), C.muted, 12)
	makeBtn(leftB, S.lang == "en" and "Fully feed" or "Полностью накормить", function()
		S.petHunger = 100
		S.petThirst = 100
		updatePetVisuals()
		petSay(S.lang == "en" and "full!" or "сытый!")
	end)

	label(rightB, S.lang == "en" and "Bond" or "Близость", UDim2.new(), UDim2.new(1, 0, 0, 18), C.green, 13)
	local relLbl = Instance.new("TextLabel", rightB)
	relLbl.Size = UDim2.new(1, -4, 0, 20)
	relLbl.BackgroundTransparency = 1
	relLbl.Font = ActiveFont
	relLbl.TextSize = 13
	relLbl.TextColor3 = C.text
	relLbl.TextXAlignment = Enum.TextXAlignment.Left
	relLbl.Text = "..."

	makeBtn(rightB, S.lang == "en" and "Sleep / Wake" or "Сон / Разбудить", function()
		State.petSleeping = not State.petSleeping
		if State.petSleeping then
			State.petSitting = true
			petFace.Text = "🐈"
			petSay(S.lang == "en" and "zzz..." or "хррр...")
		else
			State.petSitting = false
			petFace.Text = "🐱"
			petSay(S.lang == "en" and "huh? morning" or "а? уже утро?")
		end
	end)

	makeBtn(rightB, S.lang == "en" and "Minigame: catch" or "Мини-игра: поймай", function()
		startMiniGame()
	end)


	task.spawn(function()
		while Screen.Parent do
			S.petEnabled = pEnable()
			S.petFrozen = pFreeze()
			local r = math.floor(S.relationship or 0)
			local tier = r < 25 and (S.lang == "en" and "stranger" or "чужой")
				or r < 50 and (S.lang == "en" and "friend" or "друг")
				or r < 75 and (S.lang == "en" and "close" or "близкий")
				or (S.lang == "en" and "soulmate" or "пара")
			relLbl.Text = string.format("%s: %d/100 (%s)%s", S.lang == "en" and "Bond" or "Связь", r, tier, State.petSleeping and " 💤" or "")
			task.wait(0.15)
		end
	end)

end

function PageBuild.Achieve(leftB, rightB)
	label(leftB, S.lang == "en" and "Pet stats" or "Статы кота", UDim2.new(), UDim2.new(1, 0, 0, 18), C.green, 13)
	local statsLbl = Instance.new("TextLabel", leftB)
	statsLbl.Size = UDim2.new(1, -4, 0, 90)
	statsLbl.BackgroundTransparency = 1
	statsLbl.Font = ActiveFont
	statsLbl.TextSize = 13
	statsLbl.TextColor3 = C.text
	statsLbl.TextXAlignment = Enum.TextXAlignment.Left
	statsLbl.TextYAlignment = Enum.TextYAlignment.Top
	statsLbl.Text = "..."

	label(leftB, S.lang == "en" and "Growth" or "Рост", UDim2.new(), UDim2.new(1, 0, 0, 18), C.green, 13)
	local growthLbl = Instance.new("TextLabel", leftB)
	growthLbl.Size = UDim2.new(1, -4, 0, 22)
	growthLbl.BackgroundTransparency = 1
	growthLbl.Font = ActiveFont
	growthLbl.TextSize = 14
	growthLbl.TextColor3 = C.green
	growthLbl.TextXAlignment = Enum.TextXAlignment.Left
	growthLbl.Text = "0%"

	label(rightB, S.lang == "en" and "Achievements" or "Достижения", UDim2.new(), UDim2.new(1, 0, 0, 18), C.green, 13)
	local achScroll = Instance.new("ScrollingFrame", rightB)
	achScroll.Size = UDim2.new(1, -4, 0, 280)
	achScroll.BackgroundTransparency = 1
	achScroll.BorderSizePixel = 0
	achScroll.ScrollBarThickness = 3
	achScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	achScroll.CanvasSize = UDim2.new()
	Instance.new("UIListLayout", achScroll).Padding = UDim.new(0, 4)

	refreshAchieveList = function()
		for _, ch in ipairs(achScroll:GetChildren()) do
			if ch:IsA("TextLabel") then ch:Destroy() end
		end
		for _, a in ipairs(petAchievements) do
			local row = Instance.new("TextLabel", achScroll)
			row.Size = UDim2.new(1, 0, 0, 32)
			row.BackgroundColor3 = a.done and Color3.fromRGB(30, 45, 25) or C.section
			row.BorderSizePixel = 0
			row.Font = ActiveFont
			row.TextSize = 12
			row.TextColor3 = a.done and C.green or C.muted
			row.TextXAlignment = Enum.TextXAlignment.Left
			local nm = (S.lang == "en" and a.nameEn) or a.name
			local ds = (S.lang == "en" and a.descEn) or a.desc
			row.Text = (a.done and " ✓ " or " ○ ") .. nm .. " — " .. ds
			Instance.new("UICorner", row).CornerRadius = UDim.new(0, 4)
		end
	end
	refreshAchieveList()

	task.spawn(function()
		while Screen.Parent do
			if S.lang == "en" then
				statsLbl.Text = string.format(
					"pats: %d\nfeeds: %d\n🍆/🍌: %d\nkill lines: %d\nstomp: %d",
					petStats.pats, petStats.feeds, petStats.inserts, petStats.kills, petStats.stomps
				)
				growthLbl.Text = string.format("growth: %d%%  |  squirt: %d%%", math.floor(State.petGrowth), math.floor(State.petArousal))
			else
				statsLbl.Text = string.format(
					"паты: %d\nкормления: %d\n🍆/🍌: %d\nкилл-реплики: %d\nstomp: %d",
					petStats.pats, petStats.feeds, petStats.inserts, petStats.kills, petStats.stomps
				)
				growthLbl.Text = string.format("рост: %d%%  |  сквирт: %d%%", math.floor(State.petGrowth), math.floor(State.petArousal))
			end
			task.wait(0.4)
		end
	end)

end

function PageBuild.Sounds(leftB, rightB)
	local function soundLabel(parent, text)
		local l = Instance.new("TextLabel", parent)
		l.Size = UDim2.new(1, -4, 0, 18)
		l.BackgroundTransparency = 1
		l.Text = text
		l.Font = ActiveFont
		l.TextSize = 13
		l.TextColor3 = C.green
		l.TextXAlignment = Enum.TextXAlignment.Left
		return l
	end
	local function soundBox(parent, key, placeholder)
		local box = makeBox(parent, placeholder)
		box.Text = tostring(S[key] or "")
		State.soundBoxes = State.soundBoxes or {}
		State.soundBoxes[key] = box
		local function push()
			S[key] = box.Text
		end
		box:GetPropertyChangedSignal("Text"):Connect(push)
		box.FocusLost:Connect(push)
		return box
	end

	soundLabel(leftB, S.lang == "en" and "Events" or "События")
	local sSt = toggle(leftB, S.lang == "en" and "Stomp sound" or "Звук stomp", true, "soundStompEnabled")
	local sRe = toggle(leftB, S.lang == "en" and "Respawn sound" or "Звук респавна", true, "soundRespawnEnabled")
	local sHi = toggle(leftB, S.lang == "en" and "Hit sound" or "Звук попадания", true, "soundHitEnabled")
	local sKi = toggle(leftB, S.lang == "en" and "Kill sound" or "Звук килла", true, "soundKillEnabled")
	local sVol = slider(leftB, S.lang == "en" and "Volume" or "Громкость", 0, 2, 1, "soundVolume")

	soundLabel(rightB, S.lang == "en" and "Sound IDs (Roblox)" or "ID звуков (Roblox)")
	soundLabel(rightB, S.lang == "en" and "1) Stomp ID" or "1) Stomp ID")
	soundBox(rightB, "soundStompId", "rbxassetid://stomp")
	soundLabel(rightB, S.lang == "en" and "2) Respawn ID" or "2) Respawn ID")
	soundBox(rightB, "soundRespawnId", "rbxassetid://respawn")
	soundLabel(rightB, S.lang == "en" and "3) Hit ID" or "3) Hit ID (попадание)")
	soundBox(rightB, "soundHitId", "rbxassetid://hit")
	soundLabel(rightB, S.lang == "en" and "4) Kill ID" or "4) Kill ID")
	soundBox(rightB, "soundKillId", "rbxassetid://kill")

	makeBtn(rightB, S.lang == "en" and "Test stomp" or "Тест stomp", function()
		playGSSound(S.soundStompId, S.soundVolume)
	end)
	makeBtn(rightB, S.lang == "en" and "Test respawn" or "Тест респавн", function()
		playGSSound(S.soundRespawnId, S.soundVolume)
	end)
	makeBtn(rightB, S.lang == "en" and "Test hit" or "Тест попадание", function()
		playGSSound(S.soundHitId, S.soundVolume)
	end)
	makeBtn(rightB, S.lang == "en" and "Test kill" or "Тест килл", function()
		playGSSound(S.soundKillId, S.soundVolume)
	end)

	task.spawn(function()
		while Screen.Parent do
			S.soundStompEnabled = sSt()
			S.soundRespawnEnabled = sRe()
			S.soundHitEnabled = sHi()
			S.soundKillEnabled = sKi()
			S.soundVolume = sVol()
			task.wait(0.2)
		end
	end)
end

function PageBuild.Emotes(leftB, rightB)
	-- свои эмоции (ID) + сохранение рабочих. Дефолт Roblox убран.
	S.savedEmotes = S.savedEmotes or {} -- { {name=, id=}, ... }
	local EMOTES_FILE = cfgUserDir() .. "/saved_emotes.json"
	pcall(ensureCfgUserDir)

	local function loadSavedEmotes()
		pcall(function()
			if isfile(EMOTES_FILE) then
				local data = HttpService:JSONDecode(readfile(EMOTES_FILE))
				if type(data) == "table" then S.savedEmotes = data end
			end
		end)
	end
	local function persistEmotes()
		pcall(function()
			if not isfolder("GameSenseConfigs") then makefolder("GameSenseConfigs") end
			writefile(EMOTES_FILE, HttpService:JSONEncode(S.savedEmotes or {}))
		end)
	end
	loadSavedEmotes()

	local listFrame
	local function refreshEmoteList()
		if not listFrame then return end
		for _, ch in ipairs(listFrame:GetChildren()) do
			if ch:IsA("TextButton") or (ch:IsA("TextLabel") and ch.Name == "empty") then ch:Destroy() end
		end
		local arr = S.savedEmotes or {}
		if #arr == 0 then
			local e = Instance.new("TextLabel", listFrame)
			e.Name = "empty"
			e.Size = UDim2.new(1, 0, 0, 22)
			e.BackgroundTransparency = 1
			e.Text = S.lang == "en" and "  no saved emotes" or "  нет сохранённых"
			e.Font = ActiveFont
			e.TextSize = 12
			e.TextColor3 = C.muted
			e.TextXAlignment = Enum.TextXAlignment.Left
			return
		end
		for i, it in ipairs(arr) do
			local idx = i
			local btn = Instance.new("TextButton", listFrame)
			btn.Size = UDim2.new(1, 0, 0, 26)
			btn.BackgroundColor3 = C.section
			btn.BorderSizePixel = 0
			btn.Font = ActiveFont
			btn.TextSize = 12
			btn.TextColor3 = C.text
			btn.TextXAlignment = Enum.TextXAlignment.Left
			btn.AutoButtonColor = false
			btn.Text = "  " .. tostring(it.name or "?") .. "  ·  " .. tostring(it.id or "")
			Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 4)
			btn.MouseButton1Click:Connect(function()
				if playAnyAnimId then
					playAnyAnimId(tostring(it.id))
				end
			end)
		end
	end

	label(leftB, S.lang == "en" and "Emote ID" or "ID эмоции", UDim2.new(), UDim2.new(1, 0, 0, 18), C.green, 13)
	local idBox = makeBox(leftB, "rbxassetid://...")
	local nameBox = makeBox(leftB, S.lang == "en" and "Name" or "Название")
	makeBtn(leftB, S.lang == "en" and "Play" or "Играть", function()
		local id = idBox.Text
		if playAnyAnimId then playAnyAnimId(id) end
	end)
	makeBtn(leftB, S.lang == "en" and "Stop" or "Стоп", function()
		if stopAnyAnim then stopAnyAnim() end
	end)
	makeBtn(leftB, S.lang == "en" and "Save if works" or "Сохранить", function()
		local id = tostring(idBox.Text or ""):match("(%d+)")
		if not id then
			showAchievement("Emote", "bad id")
			return
		end
		local nm = nameBox.Text
		if not nm or nm == "" then nm = "emote_" .. id end
		S.savedEmotes = S.savedEmotes or {}
		-- не дублировать id
		for _, it in ipairs(S.savedEmotes) do
			if tostring(it.id) == id then
				it.name = nm
				persistEmotes()
				refreshEmoteList()
				showAchievement("Emote", "updated")
				return
			end
		end
		table.insert(S.savedEmotes, {name = nm, id = id})
		persistEmotes()
		refreshEmoteList()
		showAchievement("Emote", "saved")
	end)
	makeBtn(leftB, S.lang == "en" and "Delete selected name" or "Удалить по имени", function()
		local nm = nameBox.Text
		if not nm or nm == "" then return end
		local out = {}
		for _, it in ipairs(S.savedEmotes or {}) do
			if tostring(it.name) ~= nm then table.insert(out, it) end
		end
		S.savedEmotes = out
		persistEmotes()
		refreshEmoteList()
		showAchievement("Emote", "deleted")
	end)
	label(leftB, S.lang == "en" and "Private IDs may not work (Roblox)" or "Приватные ID могут не работать (Roblox)", UDim2.new(), UDim2.new(1, 0, 0, 40), C.muted, 11)

	label(rightB, S.lang == "en" and "Saved emotes" or "Сохранённые", UDim2.new(), UDim2.new(1, 0, 0, 18), C.green, 13)
	listFrame = Instance.new("ScrollingFrame", rightB)
	listFrame.Size = UDim2.new(1, -4, 0, 280)
	listFrame.BackgroundTransparency = 1
	listFrame.BorderSizePixel = 0
	listFrame.ScrollBarThickness = 3
	listFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
	listFrame.CanvasSize = UDim2.new()
	Instance.new("UIListLayout", listFrame).Padding = UDim.new(0, 4)
	refreshEmoteList()
end


-- ===== GLOBAL EMOTE / ANY ANIM (для вкладки Emotes и Anims) =====
State.emoteTrack = nil
function stopAnyAnim()
	State.emoteInfinite = false
	State.emoteIdKeep = nil
	pcall(function()
		if State.emoteStateConn then
			State.emoteStateConn:Disconnect()
			State.emoteStateConn = nil
		end
	end)
	pcall(function()
		if State.emoteLoopConn then
			State.emoteLoopConn:Disconnect()
			State.emoteLoopConn = nil
		end
	end)
	pcall(function()
		if State.emoteTrack then
			State.emoteTrack:Stop(0.15)
			State.emoteTrack:Destroy()
		end
	end)
	State.emoteTrack = nil
	-- вернуть Animate
	pcall(function()
		local ch = player.Character
		local animScript = ch and ch:FindFirstChild("Animate")
		if animScript then animScript.Disabled = false end
		if State._animScript then State._animScript.Disabled = false end
	end)
	-- если был пакет анимаций — накатить снова
	pcall(function()
		if S.animPackEnabled and S.animPack and player.Character then
			-- applyPackToChar может быть ещё не в scope при раннем вызове
		end
	end)
end

function playAnyAnimId(raw)
	local num = tostring(raw or ""):match("(%d+)")
	if not num then
		showAchievement("Anim", "bad id")
		return
	end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum then
		showAchievement("Anim", "no character")
		return
	end

	State.emoteInfinite = true
	State.emoteIdKeep = num

	local function setId(animObj, id)
		if not animObj then return end
		pcall(function()
			animObj.AnimationId = "http://www.roblox.com/asset/?id=" .. tostring(id)
		end)
		pcall(function()
			animObj.AnimationId = "rbxassetid://" .. tostring(id)
		end)
	end

	-- 1) Вшиваем ID во ВСЕ стейты Animate (idle/walk/run/jump/fall/…) — без T-pose при падении
	local function patchAnimate(c, id)
		local animate = c and c:FindFirstChild("Animate")
		if not animate then return end
		pcall(function() animate.Disabled = false end)
		local folders = {
			"idle", "walk", "run", "jump", "fall", "climb", "swim", "swimidle", "sit",
			"Idle", "Walk", "Run", "Jump", "Fall", "Climb", "Swim", "Sit",
		}
		for _, folderName in ipairs(folders) do
			local folder = animate:FindFirstChild(folderName)
			if folder then
				for _, ch in ipairs(folder:GetChildren()) do
					if ch:IsA("Animation") then
						setId(ch, id)
					end
				end
				if folder:IsA("Animation") then
					setId(folder, id)
				end
			end
		end
		-- всё подряд, чтобы ни один стейт не остался пустым
		for _, d in ipairs(animate:GetDescendants()) do
			if d:IsA("Animation") then
				setId(d, id)
			end
		end
	end

	-- 2) Параллельно Action4 трек (если idle не подхватил)
	local function playTrack(h, id)
		local ok, tr = pcall(function()
			local animator = h:FindFirstChildOfClass("Animator")
			if not animator then
				animator = Instance.new("Animator")
				animator.Parent = h
			end
			-- стоп чужих action
			for _, old in ipairs(animator:GetPlayingAnimationTracks()) do
				pcall(function()
					if old.Priority == Enum.AnimationPriority.Action4 or (old.Name and old.Name:find("GS")) then
						old:Stop(0)
					end
				end)
			end
			local anim = Instance.new("Animation")
			anim.Name = "GSInfinite"
			anim.AnimationId = "rbxassetid://" .. tostring(id)
			local track = animator:LoadAnimation(anim)
			track.Priority = Enum.AnimationPriority.Action4
			track.Looped = true
			track:Play(0.1)
			track:AdjustWeight(1, 0)
			return track
		end)
		return ok and tr or nil
	end

	patchAnimate(char, num)
	local track = playTrack(hum, num)
	State.emoteTrack = track

	-- перезапуск humanoid pose: лёгкий change state
	pcall(function()
		hum:ChangeState(Enum.HumanoidStateType.Freefall)
		task.defer(function()
			pcall(function() hum:ChangeState(Enum.HumanoidStateType.Running) end)
		end)
	end)

	showAchievement("Anim", "#" .. num .. " ∞")

	-- при падении/прыжке сразу поднимаем трек (анти T-pose)
	pcall(function()
		if State.emoteStateConn then State.emoteStateConn:Disconnect() end
		State.emoteStateConn = hum.StateChanged:Connect(function(_, newState)
			if not State.emoteInfinite then return end
			if newState == Enum.HumanoidStateType.Freefall
				or newState == Enum.HumanoidStateType.Jumping
				or newState == Enum.HumanoidStateType.Landed
				or newState == Enum.HumanoidStateType.Running then
				task.defer(function()
					local c = player.Character
					local h = c and c:FindFirstChildOfClass("Humanoid")
					if not h or not State.emoteIdKeep then return end
					patchAnimate(c, State.emoteIdKeep)
					local nt = playTrack(h, State.emoteIdKeep)
					if nt then State.emoteTrack = nt end
				end)
			end
		end)
	end)

	pcall(function()
		if State.emoteLoopConn then State.emoteLoopConn:Disconnect() end
	end)
	-- только поддерживаем трек; Animate не долбим каждые 0.5с
	State.emoteLoopConn = RunService.Heartbeat:Connect(function()
		if not getgenv().GameSenseActive or not State.emoteInfinite or not State.emoteIdKeep then return end
		local c = player.Character
		local h = c and c:FindFirstChildOfClass("Humanoid")
		if not c or not h then return end
		local tr = State.emoteTrack
		local alive = false
		pcall(function()
			if tr and tr.IsPlaying then alive = true end
		end)
		if not alive then
			local nt = playTrack(h, State.emoteIdKeep)
			if nt then State.emoteTrack = nt end
		end
	end)

	if not State.emoteCharHook then
		State.emoteCharHook = true
		API.addConn(player.CharacterAdded:Connect(function()
			if State.emoteInfinite and State.emoteIdKeep then
				task.wait(0.6)
				if State.emoteInfinite and State.emoteIdKeep then
					playAnyAnimId(State.emoteIdKeep)
				end
			end
		end))
	end
end

function PageBuild.Anims(leftB, rightB)
	-- Проигрыш любого ID (эмоция/анимация). Приватные ассеты Roblox всё равно режет.
		-- playAnyAnimId / stopAnyAnim → global (см. выше)
	-- Пакеты анимаций Roblox (ходьба/idle и т.д.) — меняют Animate, другие обычно видят
	local packs = {
		Default = {
			idle = {"507766666", "507766951", "507766388"},
			walk = {"507777826"},
			run = {"507767714"},
			jump = {"507765000"},
			fall = {"507767968"},
			climb = {"507765644"},
			swim = {"507784897"},
			swimidle = {"507785072"},
			sit = {"507768133"},
		},
		Zombie = {
			idle = {"616158929", "616160636"},
			walk = {"616168032"},
			run = {"616163682"},
			jump = {"616161997"},
			fall = {"616157476"},
			climb = {"616156119"},
			swim = {"616165109"},
			swimidle = {"616166655"},
			sit = {"507768133"},
		},
		Ninja = {
			idle = {"656117400", "656118341"},
			walk = {"656121766"},
			run = {"656118852"},
			jump = {"656117878"},
			fall = {"656115606"},
			climb = {"656114359"},
			swim = {"656119360"},
			swimidle = {"656119797"},
			sit = {"507768133"},
		},
		Robot = {
			idle = {"616088211", "616089559"},
			walk = {"616095330"},
			run = {"616091570"},
			jump = {"616090535"},
			fall = {"616087089"},
			climb = {"616086039"},
			swim = {"616093154"},
			swimidle = {"616094228"},
			sit = {"507768133"},
		},
		Superhero = {
			idle = {"616111295", "616113536"},
			walk = {"616122287"},
			run = {"616117076"},
			jump = {"616115533"},
			fall = {"616110087"},
			climb = {"616108514"},
			swim = {"616119360"},
			swimidle = {"616120861"},
			sit = {"507768133"},
		},
		Levitation = {
			idle = {"616006778", "616008087"},
			walk = {"616013216"},
			run = {"616010382"},
			jump = {"616008936"},
			fall = {"616005863"},
			climb = {"616003713"},
			swim = {"616011509"},
			swimidle = {"616012453"},
			sit = {"507768133"},
		},
		Stylish = {
			idle = {"616136790", "616138447"},
			walk = {"616146177"},
			run = {"616140816"},
			jump = {"616139451"},
			fall = {"616134816"},
			climb = {"616133594"},
			swim = {"616143202"},
			swimidle = {"616144772"},
			sit = {"507768133"},
		},
		Toy = {
			idle = {"782841498", "782845736"},
			walk = {"782843345"},
			run = {"782842708"},
			jump = {"782847020"},
			fall = {"782846423"},
			climb = {"782843869"},
			swim = {"782845186"},
			swimidle = {"782845942"},
			sit = {"507768133"},
		},
		Vampire = {
			idle = {"1083445855", "1083450166"},
			walk = {"1083473930"},
			run = {"1083463938"},
			jump = {"1083455352"},
			fall = {"1083443587"},
			climb = {"1083439238"},
			swim = {"1083467287"},
			swimidle = {"1083470200"},
			sit = {"507768133"},
		},
		Mage = {
			idle = {"707742142", "707855907"},
			walk = {"707897309"},
			run = {"707861613"},
			jump = {"707853694"},
			fall = {"707829716"},
			climb = {"707826056"},
			swim = {"707894699"},
			swimidle = {"707894699"},
			sit = {"507768133"},
		},
		Cartoony = {
			idle = {"742637544", "742638445"},
			walk = {"742640026"},
			run = {"742638842"},
			jump = {"742637942"},
			fall = {"742637151"},
			climb = {"742636889"},
			swim = {"742639380"},
			swimidle = {"742639548"},
			sit = {"507768133"},
		},
	}

	S.animPack = S.animPack or "Default"
	S.animFullPack = (S.animFullPack ~= false) -- default true
	S.animOverrides = S.animOverrides or {
		idle = true, walk = true, run = true, jump = true,
		fall = true, climb = true, swim = true, sit = true,
	}

	local function setAnimId(animObj, id)
		if not animObj or not id then return end
		pcall(function()
			animObj.AnimationId = "http://www.roblox.com/asset/?id=" .. tostring(id)
		end)
		pcall(function()
			animObj.AnimationId = "rbxassetid://" .. tostring(id)
		end)
	end

	local function applyPackToChar(char, packName)
		if not char then return end
		local pack = packs[packName] or packs.Default
		local hum = char:FindFirstChildOfClass("Humanoid")
		if not hum then return end

		local function usePart(key)
			if S.animFullPack ~= false then return true end
			return S.animOverrides and S.animOverrides[key] ~= false
		end

		local function firstId(list)
			if type(list) == "table" and list[1] then return tonumber(list[1]) or list[1] end
			return nil
		end

		-- 1) HumanoidDescription — так другие видят как «родной» пакет
		pcall(function()
			local desc = hum:GetAppliedDescription()
			if usePart("idle") then
				local id = firstId(pack.idle)
				if id then desc.IdleAnimation = id end
			end
			if usePart("walk") then
				local id = firstId(pack.walk)
				if id then desc.WalkAnimation = id end
			end
			if usePart("run") then
				local id = firstId(pack.run)
				if id then desc.RunAnimation = id end
			end
			if usePart("jump") then
				local id = firstId(pack.jump)
				if id then desc.JumpAnimation = id end
			end
			if usePart("fall") then
				local id = firstId(pack.fall)
				if id then desc.FallAnimation = id end
			end
			if usePart("climb") then
				local id = firstId(pack.climb)
				if id then desc.ClimbAnimation = id end
			end
			if usePart("swim") then
				local id = firstId(pack.swim)
				if id then desc.SwimAnimation = id end
			end
			-- ApplyDescription реплицирует анимации аватара
			pcall(function() hum:ApplyDescription(desc) end)
			pcall(function()
				if hum.ApplyDescriptionReset then
					hum:ApplyDescriptionReset(desc)
				end
			end)
		end)

		-- 2) Animate LocalScript — локально + часто подхватывается
		local function setAnimId(animObj, id)
			if not animObj or not id then return end
			local sid = tostring(id)
			pcall(function() animObj.AnimationId = "http://www.roblox.com/asset/?id=" .. sid end)
			pcall(function() animObj.AnimationId = "rbxassetid://" .. sid end)
		end

		local function applyFolder(animate, folderName, ids, partKey)
			if not ids then return end
			if not usePart(partKey or folderName) then return end
			local folder = animate:FindFirstChild(folderName)
			if not folder then return end
			local idx = 1
			for _, child in ipairs(folder:GetChildren()) do
				if child:IsA("Animation") then
					setAnimId(child, ids[((idx - 1) % #ids) + 1])
					idx = idx + 1
				end
			end
			if folder:IsA("Animation") then
				setAnimId(folder, ids[1])
			end
		end

		local function patchAnimate()
			local animate = char:FindFirstChild("Animate")
			if not animate then return end
			applyFolder(animate, "idle", pack.idle, "idle")
			applyFolder(animate, "walk", pack.walk, "walk")
			applyFolder(animate, "run", pack.run, "run")
			applyFolder(animate, "jump", pack.jump, "jump")
			applyFolder(animate, "fall", pack.fall, "fall")
			applyFolder(animate, "climb", pack.climb, "climb")
			applyFolder(animate, "swim", pack.swim, "swim")
			applyFolder(animate, "swimidle", pack.swimidle, "swim")
			applyFolder(animate, "sit", pack.sit, "sit")
			-- иногда имена с заглавной
			for _, pair in ipairs({
				{"Idle", pack.idle, "idle"}, {"Walk", pack.walk, "walk"},
				{"Run", pack.run, "run"}, {"Jump", pack.jump, "jump"},
				{"Fall", pack.fall, "fall"}, {"Climb", pack.climb, "climb"},
			}) do
				applyFolder(animate, pair[1], pair[2], pair[3])
			end
		end

		patchAnimate()
		-- один отложенный патч если Animate ещё не было
		task.defer(function()
			task.wait(0.4)
			if char.Parent and S.animPackEnabled then patchAnimate() end
		end)

		-- стоп текущих треков чтобы подтянуть новые
		pcall(function()
			local animator = hum:FindFirstChildOfClass("Animator")
			if animator then
				for _, tr in ipairs(animator:GetPlayingAnimationTracks()) do
					pcall(function() tr:Stop(0.05) end)
				end
			end
		end)
	end

	local function applyNow()
		if not S.animPackEnabled then
			showAchievement("Anims", S.lang == "en" and "Enable Anims first" or "Сначала включи Anims")
			return
		end
		applyPackToChar(player.Character, S.animPack)
		showAchievement("Anims", tostring(S.animPack) .. (S.animFullPack and " FULL" or " PART"))
	end

	API.addConn(player.CharacterAdded:Connect(function(char)
		if not S.animPackEnabled then return end
		task.wait(0.5)
		if S.animPackEnabled and S.animPack and char.Parent then
			applyPackToChar(char, S.animPack)
		end
		-- анти T-pose: при fall/jump подтянуть пакет ещё раз один раз
		local hum = char:WaitForChild("Humanoid", 5)
		if hum then
			API.addConn(hum.StateChanged:Connect(function(_, st)
				if not S.animPackEnabled then return end
				if st == Enum.HumanoidStateType.Freefall or st == Enum.HumanoidStateType.Jumping then
					task.defer(function()
						if S.animPackEnabled and char.Parent then
							applyPackToChar(char, S.animPack)
						end
					end)
				end
			end))
		end
	end))
	-- без авто-обновления пакета каждые 5с (ломало анимки)


	label(leftB, S.lang == "en" and "Avatar animations" or "Анимации аватара", UDim2.new(), UDim2.new(1, 0, 0, 20), C.green, 13)
	local enT = toggle(leftB, S.lang == "en" and "Anims ON" or "Анимации ВКЛ", false, "animPackEnabled")
	-- старт выкл
	S.animPackEnabled = false
	pcall(function() if toggleControllers.animPackEnabled then toggleControllers.animPackEnabled.set(false) end end)
	local fullT = toggle(leftB, S.lang == "en" and "Full pack" or "Полный пакет", true, "animFullPack")

	-- части: видны ТОЛЬКО когда Full выключен
	local partsHint = label(leftB, S.lang == "en" and "Parts (Full OFF):" or "Части (когда Full ВЫКЛ):", UDim2.new(), UDim2.new(1, 0, 0, 18), C.muted, 12)
	local partRows = {partsHint}
	local function partToggle(txt, def)
		local row = Instance.new("Frame", leftB)
		row.Size = UDim2.new(1, -4, 0, 23)
		row.BackgroundTransparency = 1
		label(row, txt, UDim2.new(), UDim2.new(1, -44, 1, 0), C.text, 13)
		local b = Instance.new("TextButton", row)
		b.Size = UDim2.fromOffset(34, 16)
		b.Position = UDim2.new(1, -36, 0.5, -8)
		b.BorderSizePixel = 0
		b.Text = ""
		b.AutoButtonColor = false
		local on = def == true
		local function paint() b.BackgroundColor3 = on and C.green or C.off end
		paint()
		b.MouseButton1Click:Connect(function() on = not on paint() end)
		table.insert(partRows, row)
		return function() return on end
	end
	local oIdle = partToggle("Idle", true)
	local oWalk = partToggle("Walk", true)
	local oRun = partToggle("Run", true)
	local oJump = partToggle("Jump", true)
	local oFall = partToggle("Fall", true)
	local oClimb = partToggle("Climb", true)
	local oSwim = partToggle("Swim", true)
	local oSit = partToggle("Sit", true)

	local function syncPartsVisible()
		local show = not fullT()
		for _, r in ipairs(partRows) do
			if r and r.Parent then r.Visible = show end
		end
	end
	syncPartsVisible()

	task.spawn(function()
		while Screen.Parent do
			S.animPackEnabled = enT()
			S.animFullPack = fullT()
			syncPartsVisible()
			S.animOverrides.idle = oIdle()
			S.animOverrides.walk = oWalk()
			S.animOverrides.run = oRun()
			S.animOverrides.jump = oJump()
			S.animOverrides.fall = oFall()
			S.animOverrides.climb = oClimb()
			S.animOverrides.swim = oSwim()
			S.animOverrides.sit = oSit()
			task.wait(0.2)
		end
	end)

	makeBtn(leftB, S.lang == "en" and "Apply current" or "Применить", function()
		applyNow()
		if refreshAnimPreview then pcall(refreshAnimPreview) end
	end)
	makeBtn(leftB, "Default (reset)", function()
		S.animPack = "Default"
		applyNow()
		if refreshAnimPreview then pcall(refreshAnimPreview) end
	end)

	label(leftB, S.lang == "en" and "Any animation ID" or "Любой ID анимации", UDim2.new(), UDim2.new(1, 0, 0, 18), C.green, 13)
	local anyBox = makeBox(leftB, "129137631307251")
	anyBox.Text = tostring(S.customAnimId or "")
	anyBox:GetPropertyChangedSignal("Text"):Connect(function()
		S.customAnimId = anyBox.Text
	end)
	makeBtn(leftB, S.lang == "en" and "Play ID" or "Играть ID", function()
		playAnyAnimId(anyBox.Text)
	end)
	makeBtn(leftB, S.lang == "en" and "Stop anim" or "Стоп аним", function()
		stopAnyAnim()
	end)

	-- ===== PREVIEW: твой аватар =====
	label(rightB, S.lang == "en" and "Preview (you)" or "Превью (ты)", UDim2.new(), UDim2.new(1, 0, 0, 18), C.green, 13)
	local vp = Instance.new("ViewportFrame", rightB)
	vp.Size = UDim2.new(1, -4, 0, 200)
	vp.BackgroundColor3 = Color3.fromRGB(25, 25, 30)
	vp.BorderSizePixel = 0
	Instance.new("UICorner", vp).CornerRadius = UDim.new(0, 6)
	local world = Instance.new("WorldModel", vp)
	local cam = Instance.new("Camera", vp)
	vp.CurrentCamera = cam
	local previewClone = nil
	local previewTrack = nil

	State.previewMode = State.previewMode or "walk" -- idle walk run jump fall
	State.previewToken = 0

	local function loadTrack(hum, id, looped)
		if not hum or not id then return nil end
		local ok, tr = pcall(function()
			local animator = hum:FindFirstChildOfClass("Animator")
			if not animator then animator = Instance.new("Animator", hum) end
			local anim = Instance.new("Animation")
			anim.AnimationId = "rbxassetid://" .. tostring(id)
			local track = animator:LoadAnimation(anim)
			track.Priority = Enum.AnimationPriority.Action4
			track.Looped = looped and true or false
			track:Play(0.12)
			if looped then
				-- если движок сбросил loop — сами крутим
				pcall(function()
					track.Ended:Connect(function()
						pcall(function()
							if track and track.Parent then
								track:Play(0.05)
							end
						end)
					end)
					track.Stopped:Connect(function()
						task.defer(function()
							pcall(function()
								if track and track.Parent and State.previewMode then
									track.Looped = true
									track:Play(0.05)
								end
							end)
						end)
					end)
				end)
			end
			return track
		end)
		return ok and tr or nil
	end

	function refreshAnimPreview(mode)
		mode = mode or State.previewMode or "walk"
		State.previewMode = mode
		State.previewToken = (State.previewToken or 0) + 1
		local token = State.previewToken
		pcall(function()
			if previewTrack then pcall(function() previewTrack:Stop(0.05) end) previewTrack = nil end
			if previewClone then previewClone:Destroy() previewClone = nil end
			local char = player.Character
			if not char then return end
			char.Archivable = true
			local cl = char:Clone()
			char.Archivable = false
			for _, d in ipairs(cl:GetDescendants()) do
				if d:IsA("BaseScript") or d:IsA("LocalScript") or d:IsA("Script") or d:IsA("ForceField") then
					pcall(function() d:Destroy() end)
				end
			end
			-- платформа
			local floor = Instance.new("Part")
			floor.Size = Vector3.new(12, 0.4, 12)
			floor.Anchored = true
			floor.Position = Vector3.new(0, -0.2, 0)
			floor.Color = Color3.fromRGB(40, 40, 48)
			floor.Material = Enum.Material.SmoothPlastic
			floor.Parent = world
			cl.Parent = world
			previewClone = cl
			local hrp = cl:FindFirstChild("HumanoidRootPart") or cl.PrimaryPart
			local hum = cl:FindFirstChildOfClass("Humanoid")
			if hum then
				pcall(function() hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None end)
			end
			if hrp then
				pcall(function() cl:PivotTo(CFrame.new(0, 3, 0)) end)
				-- камера как на витрине
				cam.FieldOfView = 40
				cam.CFrame = CFrame.new(Vector3.new(3.8, 4.2, 7.2), Vector3.new(0, 2.4, 0))
			end
			local pack = packs[S.animPack or "Default"] or packs.Default
			local map = {
				idle = pack.idle and pack.idle[1],
				walk = pack.walk and pack.walk[1],
				run = pack.run and pack.run[1],
				jump = pack.jump and pack.jump[1],
				fall = pack.fall and pack.fall[1],
				climb = pack.climb and pack.climb[1],
			}
			local id = map[mode] or map.walk
			local looped = true -- все режимы в превью крутятся бесконечно
			previewTrack = loadTrack(hum, id, looped)
			-- лёгкое вращение модели
			task.spawn(function()
				local ang = 0
				while token == State.previewToken and previewClone and previewClone.Parent do
					ang = ang + 0.012
					pcall(function()
						if previewClone and previewClone.Parent then
							previewClone:PivotTo(CFrame.new(0, 3, 0) * CFrame.Angles(0, ang, 0))
						end
					end)
					-- jump replay
					if mode == "jump" and previewTrack and not previewTrack.IsPlaying then
						pcall(function() previewTrack:Play(0.05) end)
					end
					task.wait(0.03)
				end
			end)
		end)
	end

	local prevModes = Instance.new("Frame", rightB)
	prevModes.Size = UDim2.new(1, -4, 0, 26)
	prevModes.BackgroundTransparency = 1
	local lay = Instance.new("UIListLayout", prevModes)
	lay.FillDirection = Enum.FillDirection.Horizontal
	lay.Padding = UDim.new(0, 4)
	for _, mode in ipairs({"idle", "walk", "run", "jump", "fall"}) do
		local m = mode
		local b = Instance.new("TextButton", prevModes)
		b.Size = UDim2.fromOffset(48, 24)
		b.BackgroundColor3 = C.section
		b.BorderSizePixel = 0
		b.Text = m
		b.Font = ActiveFont
		b.TextSize = 11
		b.TextColor3 = C.text
		b.AutoButtonColor = false
		Instance.new("UICorner", b).CornerRadius = UDim.new(0, 4)
		b.MouseButton1Click:Connect(function()
			refreshAnimPreview(m)
		end)
	end

	makeBtn(rightB, S.lang == "en" and "Refresh preview" or "Обновить превью", function()
		refreshAnimPreview(State.previewMode or "walk")
	end)

label(rightB, S.lang == "en" and "Packs" or "Пакеты", UDim2.new(), UDim2.new(1, 0, 0, 18), C.green, 13)
	local order = {"Default", "Zombie", "Ninja", "Robot", "Superhero", "Levitation", "Stylish", "Toy", "Vampire", "Mage", "Cartoony"}
	for _, name in ipairs(order) do
		local n = name
		makeBtn(rightB, n, function()
			S.animPack = n
			applyNow()
			refreshAnimPreview()
		end)
	end
	label(rightB, S.lang == "en" and "Full ON = all parts. Full OFF = only enabled." or "Full ВКЛ = всё. Full ВЫКЛ = только включённые.", UDim2.new(), UDim2.new(1, 0, 0, 40), C.muted, 11)
	task.defer(function()
		task.wait(0.3)
		refreshAnimPreview()
	end)
end

function PageBuild.Config(leftB, rightB)
	label(leftB, "Executor: " .. tostring(GS_EXEC or "?"), UDim2.new(), UDim2.new(1, 0, 0, 18), C.muted, 12)
	label(leftB, "Language / Язык", UDim2.new(), UDim2.new(1, 0, 0, 18), C.green, 13)
	makeBtn(leftB, "Русский", function()
		S.lang = "ru"
		pcall(applyLangLabels)
		if refreshAchieveList then pcall(refreshAchieveList) end
		showAchievement("Язык", "Русский")
	end)
	makeBtn(leftB, "English", function()
		S.lang = "en"
		pcall(applyLangLabels)
		if refreshAchieveList then pcall(refreshAchieveList) end
		showAchievement("Language", "English")
	end)
	label(leftB, S.lang == "en" and "Auto Save" or "Автосохранение", UDim2.new(), UDim2.new(1, 0, 0, 18), C.green, 13)
	local asOn = toggle(leftB, S.lang == "en" and "Auto Save ON" or "Автосейв ВКЛ", true, "autoSaveEnabled")
	local asInt = slider(leftB, S.lang == "en" and "Interval (sec)" or "Интервал (сек)", 5, 120, 10, "autoSaveInterval")
	task.spawn(function()
		while Screen.Parent do
			S.autoSaveEnabled = asOn()
			S.autoSaveInterval = asInt()
			task.wait(0.25)
		end
	end)
	makeBtn(leftB, S.lang == "en" and "Save now → AUTO_SAVE" or "Сохранить сейчас → AUTO_SAVE", function()
		saveCfg("AUTO_SAVE")
	end)
	label(leftB, "FPS / Ping warn", UDim2.new(), UDim2.new(1, 0, 0, 18), C.muted, 12)
	local fpsW = slider(leftB, "FPS warn below", 10, 60, S.fpsWarn or 30, "fpsWarn")
	local pingW = slider(leftB, "Ping warn above", 50, 400, S.pingWarn or 150, "pingWarn")
	task.spawn(function()
		while Screen.Parent do
			S.fpsWarn = fpsW()
			S.pingWarn = pingW()
			task.wait(0.2)
		end
	end)
	local nb = makeBox(leftB, "Config name...")
	makeBtn(leftB, "Save", function() saveCfg(nb.Text) end)
	makeBtn(leftB, "Load", function() loadCfg(nb.Text) end)
	makeBtn(leftB, "Set Auto-Load", function() setAuto(nb.Text) end)
	makeBtn(leftB, "Clear Auto-Load", function() setAuto(nil) end)
	makeBtn(leftB, "Delete", function() delCfg(nb.Text) end)
	label(rightB, "Fonts", UDim2.new(), UDim2.new(1, 0, 0, 20), C.green, 13)
	for fn in pairs(fonts) do
		makeBtn(rightB, fn, function()
			currentFont = fn
			ActiveFont = fonts[fn]
			applyFontToAll()
			showAchievement("Font Changed", fn)
		end)
	end
	label(rightB, "Saved:", UDim2.new(), UDim2.new(1, 0, 0, 20), C.green, 13)
	local lf = Instance.new("ScrollingFrame", rightB)
	lf.Size = UDim2.new(1, -4, 0, 120)
	lf.BackgroundTransparency = 1
	lf.BorderSizePixel = 0
	lf.ScrollBarThickness = 3
	lf.AutomaticCanvasSize = Enum.AutomaticSize.Y
	lf.CanvasSize = UDim2.new()
	Instance.new("UIListLayout", lf).Padding = UDim.new(0, 4)
	refreshConfigList = function()
		for _, ch in ipairs(lf:GetChildren()) do
			if ch:IsA("TextButton") or (ch:IsA("TextLabel") and ch.Text:find("no configs")) then ch:Destroy() end
		end
		local names = getCfgs()
		local auto = getAuto()
		if #names == 0 then
			local e = Instance.new("TextLabel", lf)
			e.Size = UDim2.new(1, 0, 0, 24)
			e.BackgroundTransparency = 1
			e.Font = ActiveFont
			e.TextSize = 12
			e.TextColor3 = C.muted
			e.Text = "  no configs yet"
			e.TextXAlignment = Enum.TextXAlignment.Left
		else
			for _, n in ipairs(names) do
				local btn = Instance.new("TextButton", lf)
				btn.Size = UDim2.new(1, 0, 0, 24)
				btn.BackgroundColor3 = C.section
				btn.BorderSizePixel = 1
				btn.BorderColor3 = C.border
				btn.Font = ActiveFont
				btn.TextSize = 12
				btn.TextColor3 = C.text
				btn.TextXAlignment = Enum.TextXAlignment.Left
				btn.AutoButtonColor = false
				btn.Text = "  " .. n .. (auto == n and " (auto)" or "")
				if auto == n then btn.TextColor3 = C.green end
				btn.MouseButton1Click:Connect(function() nb.Text = n end)
			end
		end
	end
	task.defer(refreshConfigList)
end

function buildPage(name, page)
	local left, leftB, right, rightB = _pageShell(page, name .. " settings", "Other")
	layouts[name] = {left, right}
	local key = name == "Anti-Aim" and "AntiAim" or name
	local fn = PageBuild[key]
	if fn then fn(leftB, rightB) end
end

searchBox = Instance.new("TextBox", Sidebar)
searchBox.LayoutOrder = 0
searchBox.Size = UDim2.new(1, 0, 0, 26)
searchBox.BackgroundColor3 = C.section
searchBox.BorderSizePixel = 0
searchBox.PlaceholderText = "search..."
searchBox.Text = ""
searchBox.Font = ActiveFont
searchBox.TextSize = 12
searchBox.TextColor3 = C.text
searchBox.PlaceholderColor3 = C.muted
searchBox.ClearTextOnFocus = false
Instance.new("UICorner", searchBox).CornerRadius = UDim.new(0, 4)
searchBox:GetPropertyChangedSignal("Text"):Connect(function()
	local q = string.lower(searchBox.Text or "")
	for tab, page in pairs(pages) do
		if page.Visible then
			for _, desc in ipairs(page:GetDescendants()) do
				if desc:IsA("TextLabel") or desc:IsA("TextButton") or desc:IsA("TextBox") then
					if q == "" then
						if desc:IsA("GuiObject") and desc ~= searchBox then
							local row = desc.Parent
							if row and row:IsA("Frame") and row.Parent and row.Parent:IsA("ScrollingFrame") then
								row.Visible = true
							end
						end
					else
						local row = desc.Parent
						if row and row:IsA("Frame") and row.Parent and (row.Parent:IsA("ScrollingFrame") or row.Parent.Name:find("Body")) then
							local hay = string.lower(tostring(desc.Text or ""))
							if desc:IsA("TextButton") or (desc:IsA("TextLabel") and #hay > 0) then
								if hay:find(q, 1, true) then
									row.Visible = true
								end
							end
						end
					end
				end
			end
			if q ~= "" then
				for _, row in ipairs(page:GetDescendants()) do
					if row:IsA("Frame") and row.Parent and (row.Parent:IsA("ScrollingFrame") or tostring(row.Parent.Name):find("Body")) then
						local show = false
						for _, c in ipairs(row:GetDescendants()) do
							if (c:IsA("TextLabel") or c:IsA("TextButton")) and string.lower(tostring(c.Text or "")):find(q, 1, true) then
								show = true
								break
							end
						end
						if row.Size and row.Size.Y.Offset >= 20 and row.Size.Y.Offset <= 60 then
							row.Visible = show
						end
					end
				end
			else
				for _, row in ipairs(page:GetDescendants()) do
					if row:IsA("Frame") and row.Size and row.Size.Y.Offset >= 20 and row.Size.Y.Offset <= 60 then
						row.Visible = true
					end
				end
			end
		end
	end
end)

for i, name in ipairs(tabs) do
	local b = Instance.new("TextButton", Sidebar)
	b.LayoutOrder = i
	b.Size = UDim2.new(1, 0, 0, 29)
	b.BackgroundColor3 = C.panel
	b.BorderSizePixel = 0
	b.Text = "   " .. name
	b.TextXAlignment = Enum.TextXAlignment.Left
	b.Font = ActiveFont
	b.TextSize = 14
	b.TextColor3 = C.muted
	b.AutoButtonColor = false
	local marker = Instance.new("Frame", b)
	marker.Position = UDim2.fromOffset(0, 4)
	marker.Size = UDim2.new(0, 2, 1, -8)
	marker.BackgroundColor3 = C.green
	marker.BorderSizePixel = 0
	marker.Visible = false
	local page = Instance.new("Frame", Content)
	page.Name = name .. "Page"
	page.Size = UDim2.new(1, 0, 1, 0)
	page.BackgroundTransparency = 1
	page.Visible = false
	buildPage(name, page)
	buttons[name] = {btn = b, marker = marker}
	pages[name] = page
	b.MouseButton1Click:Connect(function()
		for tab, data in pairs(buttons) do
			local on = tab == name
			data.btn.BackgroundColor3 = on and C.section or C.panel
			data.btn.TextColor3 = on and C.text or C.muted
			data.marker.Visible = on
			pages[tab].Visible = on
		end
	end)
end

buttons.Rage.btn.BackgroundColor3 = C.section
buttons.Rage.btn.TextColor3 = C.text
buttons.Rage.marker.Visible = true
pages.Rage.Visible = true
pcall(applyLangLabels)
end
initMenuPages()


function initResizeAndAutoload()
	function updateLayout()
		local w, h = Content.AbsoluteSize.X, Content.AbsoluteSize.Y
		for _, name in ipairs(tabs) do
			local pair = layouts[name]
			if pair then
				local gap, margin = 10, 11
				local avail = math.max(180, w - margin * 2 - gap)
				local col = math.floor(avail / 2)
				local ch = math.max(120, h - 24)
				pair[1].Position = UDim2.fromOffset(margin, 12)
				pair[1].Size = UDim2.fromOffset(col, ch)
				pair[2].Position = UDim2.fromOffset(margin + col + gap, 12)
				pair[2].Size = UDim2.fromOffset(col, ch)
			end
		end
	end
	Content:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateLayout)
	Main:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateLayout)

	Resize = Instance.new("TextButton", Main)
	Resize.Size = UDim2.fromOffset(18, 18)
	Resize.Position = UDim2.new(1, -18, 1, -18)
	Resize.BackgroundColor3 = C.green
	Resize.BorderSizePixel = 0
	Resize.Text = ""
	Resize.ZIndex = 70
	Resize.Active = true
	resizing, rMouse, rSize = false, nil, nil
	Resize.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 then
			resizing = true rMouse = i.Position rSize = Main.AbsoluteSize
		end
	end)
	UIS.InputChanged:Connect(function(i)
		if resizing and i.UserInputType == Enum.UserInputType.MouseMovement then
			local d = i.Position - rMouse
			local vp = camera.ViewportSize
			local nx = math.clamp(rSize.X + d.X, 520, math.min(1100, vp.X))
			local ny = math.clamp(rSize.Y + d.Y, 300, math.min(800, vp.Y))
			Main.Size = UDim2.fromOffset(nx, ny)
		end
	end)
	UIS.InputEnded:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 then resizing = false end
	end)

	task.defer(updateLayout)
	task.defer(function()
		task.wait(1.0)
		local same = true
		pcall(function() same = API.bindAccountOrReset() end)
		-- cfg только из папки этого UserId
		local auto = getAuto()
		if auto then pcall(loadCfg, auto) end
		pcall(function() API.setSavedOwner(tostring(player.UserId) .. "|" .. tostring(player.Name)) end)
	end)
end
initResizeAndAutoload()
