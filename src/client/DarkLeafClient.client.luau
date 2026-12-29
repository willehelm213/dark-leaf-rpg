--!strict
-- Dark Leaf — Cliente Principal (Animações R15, VFXPack1 de Anime, Sons, Voo 3D, Modo História & Menus)
-- Controles:
-- • [1] Combate Físico | [2] Grimório | [3] Espada | [4] Vassoura Mágica
-- • Clique Esquerdo (M1): Combo de 5 Golpes | [Z] [X] [C] Magias/Golpes | [V] Despertar / Transformação
-- • [F] Alternar Voo Livre (Vassoura / Grimório) | [Q] Dash | [Shift] Correr | [Espaço no ar] Passo de Mana
-- • [J] Mana Skin | [H] Sentido de Ki | [E] Interagir com NPCs e Baús 3D
-- • [M] Atributos | [B] Inventário | [N] Mapa & Portais

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local camera = Workspace.CurrentCamera

local Config = require(ReplicatedStorage:WaitForChild("DarkLeafShared"):WaitForChild("DarkLeafConfig"))
local remotes = ReplicatedStorage:WaitForChild("DarkLeafRemotes")
local combatRemote = remotes:WaitForChild("CombatInput") :: RemoteEvent
local menuActionRemote = remotes:WaitForChild("MenuAction") :: RemoteEvent
local stateRemote = remotes:WaitForChild("StateSync") :: RemoteEvent
local notifyRemote = remotes:WaitForChild("Notification") :: RemoteEvent
local vfxRemote = remotes:WaitForChild("SpellVFX") :: RemoteEvent
local openMenuRemote = remotes:WaitForChild("OpenMenu") :: RemoteEvent

-- Estado sincronizado do jogador
local state: any = {
	Level = 1,
	XP = 0,
	MaxXP = 100,
	Yul = 400,
	Spins = 3,
	StatPoints = 3,
	Stats = { Melee = 1, Defense = 1, Sword = 1, Grimoire = 1 },
	HomeRegion = "HageVillage",
	StoryChapter = 1,
	HasPickedStarter = false,
	ActiveSlot = 3,
	ActiveCategory = "Sword",
	ActiveItemId = "rusty_blade",
	ActiveMasteryLevel = 1,
	ActiveMasteryXP = 0,
	ActiveMasteryMaxXP = 50,
	EquippedStyle = "hage_brawl",
	OwnedStyles = { hage_brawl = true },
	GrimoireId = nil,
	UnlockedGrimoires = {},
	EquippedSword = "rusty_blade",
	OwnedSwords = { rusty_blade = true },
	EquippedAccessory = nil,
	OwnedAccessories = {},
	Mastery = {},
	HasManaSkin = false,
	HasKiSensing = false,
	HasManaStep = false,
	ActiveQuestId = nil,
	QuestProgress = 0,
	Computed = { MaxHP = 150, MaxEnergy = 120, AirJumps = 2 },
}

-- =========================================================
-- SONS VERIFICADOS & CAMERA JUICE
-- =========================================================
local function playSound(soundId: string, volume: number?, pitch: number?, pos: Vector3?)
	local s = Instance.new("Sound")
	s.SoundId = soundId
	s.Volume = volume or 0.55
	s.PlaybackSpeed = pitch or 1.0
	if pos then
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Transparency = 1
		p.Size = Vector3.new(0.5, 0.5, 0.5)
		p.Position = pos
		p.Parent = Workspace
		s.RollOffMaxDistance = 85
		s.Parent = p
		s:Play()
		task.delay(2.5, function()
			if p.Parent then p:Destroy() end
		end)
	else
		s.Parent = SoundService
		s:Play()
		task.delay(2.5, function()
			if s.Parent then s:Destroy() end
		end)
	end
end

local shakeIntensity = 0
local function addCameraShake(amount: number, fovPunch: number?)
	shakeIntensity = math.max(shakeIntensity, amount)
	if fovPunch and camera then
		local baseFov = 70
		camera.FieldOfView = baseFov + fovPunch
		TweenService:Create(camera, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { FieldOfView = baseFov }):Play()
	end
end

-- =========================================================
-- CONTROLADOR DE ANIMAÇÕES R15 PUBLICADAS
-- =========================================================
local animTracks: { [string]: AnimationTrack } = {}

local function bindCharacterAnimations(char: Model)
	table.clear(animTracks)
	local hum = char:WaitForChild("Humanoid", 6) :: Humanoid?
	if not hum then
		return
	end
	local animator = hum:FindFirstChildOfClass("Animator") or Instance.new("Animator", hum)
	for key, animId in pairs(Config.Animations) do
		pcall(function()
			local anim = Instance.new("Animation")
			anim.Name = "DLAnim_" .. key
			anim.AnimationId = animId
			local track = animator:LoadAnimation(anim)
			if key == "FlightLoop" then
				track.Looped = true
				track.Priority = Enum.AnimationPriority.Action
			else
				track.Looped = false
				track.Priority = Enum.AnimationPriority.Action2
			end
			animTracks[key] = track
		end)
	end
end

local function playAnim(key: string, speed: number?)
	local tr = animTracks[key]
	if tr then
		pcall(function()
			tr:Play(0.08, 1, speed or 1.25)
		end)
	end
end

local function stopAnim(key: string)
	local tr = animTracks[key]
	if tr and tr.IsPlaying then
		pcall(function()
			tr:Stop(0.15)
		end)
	end
end

player.CharacterAdded:Connect(bindCharacterAnimations)
if player.Character then
	task.spawn(bindCharacterAnimations, player.Character)
end

-- =========================================================
-- MOTOR DE VFX DE ANIME (VFXPack1.Anime + Efeitos 3D)
-- =========================================================
local vfxFolder = Workspace:FindFirstChild("DarkLeafClientVFX") or Instance.new("Folder")
vfxFolder.Name = "DarkLeafClientVFX"
vfxFolder.Parent = Workspace

local function spawnAnimeVFX(effectName: string, pos: Vector3, tintColor: Color3?, scale: number?)
	local assets = ReplicatedStorage:FindFirstChild("DarkLeafAssets")
	local vfxPack = assets and assets:FindFirstChild("VFX") and assets.VFX:FindFirstChild("VFXPack1")
	local animeFolder = vfxPack and vfxPack:FindFirstChild("Anime", true)
	local template = animeFolder and animeFolder:FindFirstChild(effectName)

	local holder = Instance.new("Part")
	holder.Name = "VFX_" .. effectName
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.new(1, 1, 1)
	holder.Position = pos
	holder.Parent = vfxFolder

	local sc = scale or 1.0
	if template then
		local clone = template:Clone()
		for _, d in ipairs(clone:GetDescendants()) do
			if d:IsA("LuaSourceContainer") then
				d:Destroy()
			elseif d:IsA("ParticleEmitter") then
				d.Parent = holder
				if tintColor then
					d.Color = ColorSequence.new(tintColor)
				end
				local cnt = tonumber(d:GetAttribute("EmitCount")) or math.clamp(math.floor(14 * sc), 8, 40)
				d:Emit(cnt)
			end
		end
		if clone:IsA("ParticleEmitter") then
			clone.Parent = holder
			if tintColor then clone.Color = ColorSequence.new(tintColor) end
			clone:Emit(16)
		else
			clone:Destroy()
		end
	else
		-- Fallback limpo caso o nome não exista
		local sphere = Instance.new("Part")
		sphere.Shape = Enum.PartType.Ball
		sphere.Anchored = true
		sphere.CanCollide = false
		sphere.CanQuery = false
		sphere.CanTouch = false
		sphere.Material = Enum.Material.Neon
		sphere.Color = tintColor or Color3.fromRGB(255, 200, 90)
		sphere.Size = Vector3.new(2, 2, 2) * sc
		sphere.Position = pos
		sphere.Parent = vfxFolder
		TweenService:Create(sphere, TweenInfo.new(0.32), { Size = Vector3.new(10, 10, 10) * sc, Transparency = 1 }):Play()
		task.delay(0.36, function() if sphere.Parent then sphere:Destroy() end end)
	end

	local pl = Instance.new("PointLight")
	pl.Color = tintColor or Color3.fromRGB(255, 210, 100)
	pl.Range = 20 * sc
	pl.Brightness = 2.0
	pl.Parent = holder
	TweenService:Create(pl, TweenInfo.new(0.45), { Brightness = 0 }):Play()

	task.delay(2.0, function()
		if holder.Parent then holder:Destroy() end
	end)
end

local function spawnFloatingText(pos: Vector3, text: string, color: Color3, big: boolean?)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.new(0.5, 0.5, 0.5)
	p.Position = pos + Vector3.new((math.random() - 0.5) * 2.4, 0.8, (math.random() - 0.5) * 2.4)
	p.Parent = vfxFolder

	local bg = Instance.new("BillboardGui")
	bg.Size = if big then UDim2.fromOffset(180, 48) else UDim2.fromOffset(130, 34)
	bg.AlwaysOnTop = true
	bg.MaxDistance = 120
	bg.Parent = p

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Text = text
	lbl.TextColor3 = color
	lbl.TextStrokeTransparency = 0.15
	lbl.Font = if big then Enum.Font.GothamBlack else Enum.Font.GothamBold
	lbl.TextScaled = true
	lbl.Parent = bg

	TweenService:Create(p, TweenInfo.new(0.85, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = p.Position + Vector3.new(0, 4.5, 0),
	}):Play()
	TweenService:Create(lbl, TweenInfo.new(0.85), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	task.delay(0.9, function()
		if p.Parent then p:Destroy() end
	end)
end

local function spawnBeam(startPos: Vector3, endPos: Vector3, color: Color3, width: number)
	local dist = (endPos - startPos).Magnitude
	if dist < 0.5 then return end
	local beam = Instance.new("Part")
	beam.Anchored = true
	beam.CanCollide = false
	beam.CanQuery = false
	beam.CanTouch = false
	beam.Material = Enum.Material.Neon
	beam.Color = color
	beam.Size = Vector3.new(width, width, dist)
	beam.CFrame = CFrame.lookAt((startPos + endPos) * 0.5, endPos)
	beam.Parent = vfxFolder
	TweenService:Create(beam, TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(width * 0.15, width * 0.15, dist),
		Transparency = 1,
	}):Play()
	task.delay(0.36, function() if beam.Parent then beam:Destroy() end end)
end

local function spawnProjectile(startPos: Vector3, endPos: Vector3, color: Color3, scale: number)
	local orb = Instance.new("Part")
	orb.Shape = Enum.PartType.Ball
	orb.Anchored = true
	orb.CanCollide = false
	orb.CanQuery = false
	orb.CanTouch = false
	orb.Material = Enum.Material.Neon
	orb.Color = color
	orb.Size = Vector3.new(2.2, 2.2, 2.2) * scale
	orb.Position = startPos
	orb.Parent = vfxFolder
	local pl = Instance.new("PointLight", orb)
	pl.Color = color
	pl.Range = 16
	pl.Brightness = 2
	TweenService:Create(orb, TweenInfo.new(0.24, Enum.EasingStyle.Linear), { Position = endPos }):Play()
	task.delay(0.25, function()
		if orb.Parent then
			TweenService:Create(orb, TweenInfo.new(0.18), { Size = orb.Size * 2.4, Transparency = 1 }):Play()
			task.delay(0.2, function() if orb.Parent then orb:Destroy() end end)
		end
	end)
end

-- =========================================================
-- INTERFACE PRINCIPAL (HUD BLACK CLOVER)
-- =========================================================
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "DarkLeafHUD"
screenGui.ResetOnSpawn = false
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = player:WaitForChild("PlayerGui")

-- Banner Cinemático de Transformação [V]
local cutsceneBanner = Instance.new("Frame")
cutsceneBanner.Size = UDim2.new(0.76, 0, 0, 74)
cutsceneBanner.Position = UDim2.new(0.12, 0, 0.14, 0)
cutsceneBanner.BackgroundColor3 = Color3.fromRGB(10, 10, 16)
cutsceneBanner.BackgroundTransparency = 1
cutsceneBanner.Visible = false
cutsceneBanner.Parent = screenGui
Instance.new("UICorner", cutsceneBanner).CornerRadius = UDim.new(0, 12)
local cutsceneStroke = Instance.new("UIStroke", cutsceneBanner)
cutsceneStroke.Thickness = 2.6
local cutsceneText = Instance.new("TextLabel")
cutsceneText.Size = UDim2.new(1, -20, 1, -10)
cutsceneText.Position = UDim2.fromOffset(10, 5)
cutsceneText.BackgroundTransparency = 1
cutsceneText.Font = Enum.Font.GothamBlack
cutsceneText.TextScaled = true
cutsceneText.TextStrokeTransparency = 0.2
cutsceneText.Parent = cutsceneBanner

local function showTransformCutscene(callout: string, color: Color3)
	cutsceneBanner.Visible = true
	cutsceneBanner.BackgroundTransparency = 0.14
	cutsceneStroke.Color = color
	cutsceneText.Text = "✦ " .. callout .. " ✦"
	cutsceneText.TextColor3 = color
	cutsceneText.TextTransparency = 0
	task.delay(2.4, function()
		TweenService:Create(cutsceneBanner, TweenInfo.new(0.5), { BackgroundTransparency = 1 }):Play()
		TweenService:Create(cutsceneText, TweenInfo.new(0.5), { TextTransparency = 1 }):Play()
		task.delay(0.55, function() cutsceneBanner.Visible = false end)
	end)
end

-- Toast de Notificações (Topo-Centro)
local toastHolder = Instance.new("Frame")
toastHolder.Size = UDim2.new(0.46, 0, 0, 130)
toastHolder.Position = UDim2.new(0.27, 0, 0, 14)
toastHolder.BackgroundTransparency = 1
toastHolder.Parent = screenGui
local toastLayout = Instance.new("UIListLayout", toastHolder)
toastLayout.Padding = UDim.new(0, 6)
toastLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center

local function pushToast(msg: string, color: Color3)
	local card = Instance.new("Frame")
	card.Size = UDim2.new(1, 0, 0, 34)
	card.BackgroundColor3 = Color3.fromRGB(14, 16, 26)
	card.BackgroundTransparency = 0.12
	card.Parent = toastHolder
	Instance.new("UICorner", card).CornerRadius = UDim.new(0, 8)
	local st = Instance.new("UIStroke", card)
	st.Color = color
	st.Thickness = 1.6

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -16, 1, 0)
	lbl.Position = UDim2.fromOffset(8, 0)
	lbl.BackgroundTransparency = 1
	lbl.Text = msg
	lbl.TextColor3 = color
	lbl.Font = Enum.Font.GothamBold
	lbl.TextScaled = true
	lbl.Parent = card

	task.delay(3.4, function()
		if card.Parent then
			TweenService:Create(card, TweenInfo.new(0.4), { BackgroundTransparency = 1 }):Play()
			TweenService:Create(lbl, TweenInfo.new(0.4), { TextTransparency = 1 }):Play()
			task.delay(0.45, function() if card.Parent then card:Destroy() end end)
		end
	end)
end

notifyRemote.OnClientEvent:Connect(function(msg: string, col: Color3?)
	pushToast(msg, col or Color3.fromRGB(255, 220, 85))
end)

-- ---------------------------------------------------------
-- PAINEL DE MODO HISTÓRIA & CONTRATO (Topo-Esquerdo)
-- ---------------------------------------------------------
local storyPanel = Instance.new("Frame")
storyPanel.Size = UDim2.fromOffset(325, 118)
storyPanel.Position = UDim2.fromOffset(16, 16)
storyPanel.BackgroundColor3 = Color3.fromRGB(13, 15, 24)
storyPanel.BackgroundTransparency = 0.14
storyPanel.Parent = screenGui
Instance.new("UICorner", storyPanel).CornerRadius = UDim.new(0, 10)
local storyStroke = Instance.new("UIStroke", storyPanel)
storyStroke.Color = Color3.fromRGB(240, 195, 72)
storyStroke.Thickness = 1.8

local storyTitle = Instance.new("TextLabel")
storyTitle.Size = UDim2.new(1, -16, 0, 24)
storyTitle.Position = UDim2.fromOffset(8, 6)
storyTitle.BackgroundTransparency = 1
storyTitle.TextXAlignment = Enum.TextXAlignment.Left
storyTitle.Font = Enum.Font.GothamBlack
storyTitle.TextColor3 = Color3.fromRGB(255, 220, 85)
storyTitle.TextSize = 15
storyTitle.Text = "MODO HISTÓRIA — REINO DE CLOVER"
storyTitle.Parent = storyPanel

local storyDesc = Instance.new("TextLabel")
storyDesc.Size = UDim2.new(1, -16, 0, 42)
storyDesc.Position = UDim2.fromOffset(8, 30)
storyDesc.BackgroundTransparency = 1
storyDesc.TextXAlignment = Enum.TextXAlignment.Left
storyDesc.TextYAlignment = Enum.TextYAlignment.Top
storyDesc.TextWrapped = true
storyDesc.Font = Enum.Font.Gotham
storyDesc.TextColor3 = Color3.fromRGB(232, 236, 246)
storyDesc.TextSize = 13
storyDesc.Parent = storyPanel

local storyDistLbl = Instance.new("TextLabel")
storyDistLbl.Size = UDim2.new(1, -16, 0, 18)
storyDistLbl.Position = UDim2.fromOffset(8, 72)
storyDistLbl.BackgroundTransparency = 1
storyDistLbl.TextXAlignment = Enum.TextXAlignment.Left
storyDistLbl.Font = Enum.Font.GothamBold
storyDistLbl.TextColor3 = Color3.fromRGB(115, 235, 160)
storyDistLbl.TextSize = 12
storyDistLbl.Parent = storyPanel

local bountyLbl = Instance.new("TextLabel")
bountyLbl.Size = UDim2.new(1, -16, 0, 20)
bountyLbl.Position = UDim2.fromOffset(8, 92)
bountyLbl.BackgroundTransparency = 1
bountyLbl.TextXAlignment = Enum.TextXAlignment.Left
bountyLbl.Font = Enum.Font.GothamBold
bountyLbl.TextColor3 = Color3.fromRGB(120, 215, 255)
bountyLbl.TextSize = 12
bountyLbl.Text = ""
bountyLbl.Parent = storyPanel

-- Marcador 3D no Mundo apontando para o objetivo do Modo História!
local storyBeacon = Instance.new("Part")
storyBeacon.Name = "StoryObjectiveBeacon"
storyBeacon.Anchored = true
storyBeacon.CanCollide = false
storyBeacon.CanQuery = false
storyBeacon.CanTouch = false
storyBeacon.Transparency = 1
storyBeacon.Size = Vector3.new(1, 1, 1)
storyBeacon.Parent = vfxFolder
local beaconGui = Instance.new("BillboardGui", storyBeacon)
beaconGui.Size = UDim2.fromOffset(175, 42)
beaconGui.AlwaysOnTop = true
beaconGui.MaxDistance = 2400
local beaconLbl = Instance.new("TextLabel", beaconGui)
beaconLbl.Size = UDim2.fromScale(1, 1)
beaconLbl.BackgroundColor3 = Color3.fromRGB(14, 16, 24)
beaconLbl.BackgroundTransparency = 0.25
beaconLbl.TextColor3 = Color3.fromRGB(255, 220, 75)
beaconLbl.Font = Enum.Font.GothamBlack
beaconLbl.TextScaled = true
Instance.new("UICorner", beaconLbl).CornerRadius = UDim.new(0, 8)
local beaconStroke = Instance.new("UIStroke", beaconLbl)
beaconStroke.Color = Color3.fromRGB(255, 215, 70)
beaconStroke.Thickness = 1.6

-- ---------------------------------------------------------
-- STATUS DO CAVALEIRO MÁGICO (Inferior-Esquerdo)
-- ---------------------------------------------------------
local statsPanel = Instance.new("Frame")
statsPanel.Size = UDim2.fromOffset(290, 126)
statsPanel.Position = UDim2.new(0, 16, 1, -142)
statsPanel.BackgroundColor3 = Color3.fromRGB(13, 15, 24)
statsPanel.BackgroundTransparency = 0.14
statsPanel.Parent = screenGui
Instance.new("UICorner", statsPanel).CornerRadius = UDim.new(0, 10)
local statsStroke = Instance.new("UIStroke", statsPanel)
statsStroke.Color = Color3.fromRGB(85, 110, 155)
statsStroke.Thickness = 1.6

local lvlLbl = Instance.new("TextLabel", statsPanel)
lvlLbl.Size = UDim2.new(1, -16, 0, 22)
lvlLbl.Position = UDim2.fromOffset(8, 6)
lvlLbl.BackgroundTransparency = 1
lvlLbl.TextXAlignment = Enum.TextXAlignment.Left
lvlLbl.Font = Enum.Font.GothamBlack
lvlLbl.TextColor3 = Color3.fromRGB(255, 220, 85)
lvlLbl.TextSize = 15

local function makeBar(yPos: number, barColor: Color3): (Frame, TextLabel)
	local bg = Instance.new("Frame", statsPanel)
	bg.Size = UDim2.new(1, -16, 0, 18)
	bg.Position = UDim2.fromOffset(8, yPos)
	bg.BackgroundColor3 = Color3.fromRGB(24, 28, 40)
	Instance.new("UICorner", bg).CornerRadius = UDim.new(0, 6)

	local fill = Instance.new("Frame", bg)
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = barColor
	Instance.new("UICorner", fill).CornerRadius = UDim.new(0, 6)

	local txt = Instance.new("TextLabel", bg)
	txt.Size = UDim2.fromScale(1, 1)
	txt.BackgroundTransparency = 1
	txt.Font = Enum.Font.GothamBold
	txt.TextColor3 = Color3.new(1, 1, 1)
	txt.TextStrokeTransparency = 0.35
	txt.TextSize = 12
	return fill, txt
end

local hpFill, hpTxt = makeBar(32, Color3.fromRGB(70, 215, 105))
local enFill, enTxt = makeBar(54, Color3.fromRGB(65, 175, 255))
local xpFill, xpTxt = makeBar(76, Color3.fromRGB(240, 195, 65))

local toggleStatusLbl = Instance.new("TextLabel", statsPanel)
toggleStatusLbl.Size = UDim2.new(1, -16, 0, 20)
toggleStatusLbl.Position = UDim2.fromOffset(8, 100)
toggleStatusLbl.BackgroundTransparency = 1
toggleStatusLbl.TextXAlignment = Enum.TextXAlignment.Left
toggleStatusLbl.Font = Enum.Font.GothamBold
toggleStatusLbl.TextColor3 = Color3.fromRGB(185, 205, 235)
toggleStatusLbl.TextSize = 12

-- ---------------------------------------------------------
-- HOTBAR [1-4] + BARRA DE SKILLS [Z X C V F] (Inferior-Centro)
-- ---------------------------------------------------------
local bottomCenter = Instance.new("Frame")
bottomCenter.Size = UDim2.fromOffset(520, 134)
bottomCenter.Position = UDim2.new(0.5, -260, 1, -148)
bottomCenter.BackgroundTransparency = 1
bottomCenter.Parent = screenGui

local masteryLbl = Instance.new("TextLabel", bottomCenter)
masteryLbl.Size = UDim2.new(1, 0, 0, 18)
masteryLbl.Position = UDim2.fromOffset(0, 0)
masteryLbl.BackgroundTransparency = 1
masteryLbl.Font = Enum.Font.GothamBold
masteryLbl.TextColor3 = Color3.fromRGB(130, 235, 255)
masteryLbl.TextStrokeTransparency = 0.3
masteryLbl.TextSize = 13

local skillRow = Instance.new("Frame", bottomCenter)
skillRow.Size = UDim2.new(1, 0, 0, 56)
skillRow.Position = UDim2.fromOffset(0, 22)
skillRow.BackgroundTransparency = 1
local skillLayout = Instance.new("UIListLayout", skillRow)
skillLayout.FillDirection = Enum.FillDirection.Horizontal
skillLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
skillLayout.Padding = UDim.new(0, 8)

local skillCards: { [string]: { Frame: Frame, KeyLbl: TextLabel, NameLbl: TextLabel, Stroke: UIStroke } } = {}
for _, k in ipairs({ "Z", "X", "C", "V", "F" }) do
	local f = Instance.new("Frame", skillRow)
	f.Size = UDim2.fromOffset(96, 54)
	f.BackgroundColor3 = Color3.fromRGB(15, 18, 28)
	f.BackgroundTransparency = 0.14
	Instance.new("UICorner", f).CornerRadius = UDim.new(0, 8)
	local st = Instance.new("UIStroke", f)
	st.Color = Color3.fromRGB(90, 105, 135)
	st.Thickness = 1.6

	local kl = Instance.new("TextLabel", f)
	kl.Size = UDim2.new(1, -6, 0, 20)
	kl.Position = UDim2.fromOffset(3, 2)
	kl.BackgroundTransparency = 1
	kl.Font = Enum.Font.GothamBlack
	kl.TextColor3 = Color3.fromRGB(255, 220, 85)
	kl.TextSize = 14
	kl.Text = "[" .. k .. "]"

	local nl = Instance.new("TextLabel", f)
	nl.Size = UDim2.new(1, -8, 0, 30)
	nl.Position = UDim2.fromOffset(4, 22)
	nl.BackgroundTransparency = 1
	nl.TextWrapped = true
	nl.Font = Enum.Font.GothamBold
	nl.TextColor3 = Color3.fromRGB(225, 232, 245)
	nl.TextSize = 10
	nl.Text = "—"

	skillCards[k] = { Frame = f, KeyLbl = kl, NameLbl = nl, Stroke = st }
end

local hotbarRow = Instance.new("Frame", bottomCenter)
hotbarRow.Size = UDim2.new(1, 0, 0, 48)
hotbarRow.Position = UDim2.fromOffset(0, 84)
hotbarRow.BackgroundTransparency = 1
local hbLayout = Instance.new("UIListLayout", hotbarRow)
hbLayout.FillDirection = Enum.FillDirection.Horizontal
hbLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
hbLayout.Padding = UDim.new(0, 8)

local slotBtns: { [number]: { Btn: TextButton, Stroke: UIStroke } } = {}
local slotDefaults = { "[1] Combate", "[2] Grimório", "[3] Espada", "[4] Vassoura" }
for i = 1, 4 do
	local b = Instance.new("TextButton", hotbarRow)
	b.Size = UDim2.fromOffset(120, 44)
	b.BackgroundColor3 = Color3.fromRGB(16, 19, 30)
	b.BackgroundTransparency = 0.1
	b.Font = Enum.Font.GothamBold
	b.TextColor3 = Color3.fromRGB(235, 240, 250)
	b.TextSize = 12
	b.TextWrapped = true
	b.Text = slotDefaults[i]
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 8)
	local st = Instance.new("UIStroke", b)
	st.Color = Color3.fromRGB(80, 95, 125)
	st.Thickness = 1.6
	b.MouseButton1Click:Connect(function()
		combatRemote:FireServer("SelectSlot", i)
	end)
	slotBtns[i] = { Btn = b, Stroke = st }
end

-- ---------------------------------------------------------
-- BOTÕES DE MENU (Direita) & MODAL UNIVERSAL
-- ---------------------------------------------------------
local menuBar = Instance.new("Frame", screenGui)
menuBar.Size = UDim2.fromOffset(152, 168)
menuBar.Position = UDim2.new(1, -168, 0.5, -84)
menuBar.BackgroundTransparency = 1
local mbLayout = Instance.new("UIListLayout", menuBar)
mbLayout.Padding = UDim.new(0, 8)

local modalFrame = Instance.new("Frame", screenGui)
modalFrame.Size = UDim2.fromOffset(580, 440)
modalFrame.Position = UDim2.new(0.5, -290, 0.5, -220)
modalFrame.BackgroundColor3 = Color3.fromRGB(14, 16, 26)
modalFrame.BackgroundTransparency = 0.05
modalFrame.Visible = false
Instance.new("UICorner", modalFrame).CornerRadius = UDim.new(0, 14)
local modalStroke = Instance.new("UIStroke", modalFrame)
modalStroke.Color = Color3.fromRGB(240, 195, 72)
modalStroke.Thickness = 2

local modalTitle = Instance.new("TextLabel", modalFrame)
modalTitle.Size = UDim2.new(1, -60, 0, 38)
modalTitle.Position = UDim2.fromOffset(16, 8)
modalTitle.BackgroundTransparency = 1
modalTitle.TextXAlignment = Enum.TextXAlignment.Left
modalTitle.Font = Enum.Font.GothamBlack
modalTitle.TextColor3 = Color3.fromRGB(255, 220, 85)
modalTitle.TextSize = 20

local closeBtn = Instance.new("TextButton", modalFrame)
closeBtn.Size = UDim2.fromOffset(34, 34)
closeBtn.Position = UDim2.new(1, -44, 0, 10)
closeBtn.BackgroundColor3 = Color3.fromRGB(185, 42, 58)
closeBtn.Font = Enum.Font.GothamBlack
closeBtn.TextColor3 = Color3.new(1, 1, 1)
closeBtn.Text = "X"
closeBtn.TextSize = 16
Instance.new("UICorner", closeBtn).CornerRadius = UDim.new(0, 8)

local modalBody = Instance.new("ScrollingFrame", modalFrame)
modalBody.Size = UDim2.new(1, -24, 1, -60)
modalBody.Position = UDim2.fromOffset(12, 50)
modalBody.BackgroundTransparency = 1
modalBody.ScrollBarThickness = 6
modalBody.AutomaticCanvasSize = Enum.AutomaticSize.Y
modalBody.CanvasSize = UDim2.new(0, 0, 0, 0)
local bodyLayout = Instance.new("UIListLayout", modalBody)
bodyLayout.Padding = UDim.new(0, 8)

local activeModalName: string? = nil
local activeModalContext: string? = nil

local function closeModal()
	modalFrame.Visible = false
	activeModalName = nil
	activeModalContext = nil
end
closeBtn.MouseButton1Click:Connect(closeModal)

local function clearModalBody()
	for _, ch in ipairs(modalBody:GetChildren()) do
		if not ch:IsA("UIListLayout") then
			ch:Destroy()
		end
	end
end

local function addModalRow(title: string, desc: string, accent: Color3, btnText: string?, btnColor: Color3?, onClick: (() -> ())?)
	local row = Instance.new("Frame", modalBody)
	row.Size = UDim2.new(1, -10, 0, 68)
	row.BackgroundColor3 = Color3.fromRGB(22, 25, 38)
	Instance.new("UICorner", row).CornerRadius = UDim.new(0, 9)
	local st = Instance.new("UIStroke", row)
	st.Color = accent
	st.Thickness = 1.4

	local tl = Instance.new("TextLabel", row)
	tl.Size = UDim2.new(1, -165, 0, 24)
	tl.Position = UDim2.fromOffset(10, 6)
	tl.BackgroundTransparency = 1
	tl.TextXAlignment = Enum.TextXAlignment.Left
	tl.Font = Enum.Font.GothamBold
	tl.TextColor3 = accent
	tl.TextSize = 15
	tl.Text = title

	local dl = Instance.new("TextLabel", row)
	dl.Size = UDim2.new(1, -165, 0, 34)
	dl.Position = UDim2.fromOffset(10, 30)
	dl.BackgroundTransparency = 1
	dl.TextXAlignment = Enum.TextXAlignment.Left
	dl.TextYAlignment = Enum.TextYAlignment.Top
	dl.TextWrapped = true
	dl.Font = Enum.Font.Gotham
	dl.TextColor3 = Color3.fromRGB(215, 222, 238)
	dl.TextSize = 12
	dl.Text = desc

	if btnText and onClick then
		local btn = Instance.new("TextButton", row)
		btn.Size = UDim2.fromOffset(142, 42)
		btn.Position = UDim2.new(1, -152, 0.5, -21)
		btn.BackgroundColor3 = btnColor or accent
		btn.Font = Enum.Font.GothamBold
		btn.TextColor3 = Color3.new(1, 1, 1)
		btn.TextWrapped = true
		btn.TextSize = 12
		btn.Text = btnText
		Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 8)
		btn.MouseButton1Click:Connect(onClick)
	end
end

local function openModal(name: string, contextArg: string?)
	activeModalName = name
	activeModalContext = contextArg
	modalFrame.Visible = true
	clearModalBody()

	if name == "Grimoire" then
		modalTitle.Text = "♣ TORRE DOS GRIMÓRIOS"
		modalStroke.Color = Color3.fromRGB(240, 195, 72)

		local spinCost = Config.GetSpinCostYul(state.Level)
		addModalRow(
			string.format("Cerimônia de Sorteio (Giros: %d)", state.Spins),
			"Sortear um Grimório aleatório (inclui Trevas, Tempo Sem Capa e Anti-Magia 5 Folhas!).",
			Color3.fromRGB(255, 215, 75),
			if state.Spins > 0 then "Girar (1 Giro)" else ("Girar (" .. tostring(spinCost) .. " Yul)"),
			Color3.fromRGB(180, 125, 30),
			function()
				menuActionRemote:FireServer("SpinGrimoire", state.Spins <= 0)
			end
		)

		for _, gid in ipairs(Config.GrimoireOrder) do
			local g = Config.Grimoires[gid]
			local owned = state.UnlockedGrimoires[gid] == true
			local equipped = state.GrimoireId == gid
			local btnTxt: string
			local btnCol = g.PrimaryColor
			local actionFn: () -> ()

			if equipped then
				btnTxt = "Equipado ✓"
				btnCol = Color3.fromRGB(55, 130, 75)
				actionFn = function() end
			elseif owned then
				btnTxt = "Equipar"
				actionFn = function() menuActionRemote:FireServer("BuyOrEquipGrimoire", gid) end
			elseif (not state.HasPickedStarter) and g.StarterPick then
				btnTxt = "Escolher GRÁTIS!"
				btnCol = Color3.fromRGB(45, 165, 95)
				actionFn = function() menuActionRemote:FireServer("PickStarterGrimoire", gid) end
			else
				btnTxt = string.format("Desbloquear (%d Yul)", g.DealerPrice)
				btnCol = Color3.fromRGB(55, 78, 135)
				actionFn = function() menuActionRemote:FireServer("BuyOrEquipGrimoire", gid) end
			end

			addModalRow(
				string.format("%s [%s — %d Folhas]", g.Name, g.Rarity, g.CloverLeaves),
				g.Description .. " | Despertar: " .. g.TransformName,
				g.PrimaryColor,
				btnTxt,
				btnCol,
				actionFn
			)
		end

	elseif name == "Stats" then
		modalTitle.Text = string.format("★ ATRIBUTOS (Pontos Livres: %d)", state.StatPoints)
		modalStroke.Color = Color3.fromRGB(110, 220, 255)
		local defs = {
			{ Key = "Melee", Label = "Combate Físico & Energia", Col = Color3.fromRGB(255, 165, 75) },
			{ Key = "Defense", Label = "Defesa & Vida Máxima", Col = Color3.fromRGB(85, 225, 125) },
			{ Key = "Sword", Label = "Maestria de Espada", Col = Color3.fromRGB(190, 210, 245) },
			{ Key = "Grimoire", Label = "Poder do Grimório", Col = Color3.fromRGB(165, 115, 255) },
		}
		for _, d in ipairs(defs) do
			local val = (state.Stats :: any)[d.Key] or 1
			addModalRow(
				string.format("%s: %d / %d", d.Label, val, Config.MaxStatLevel),
				"Clique para investir +1 ponto (ou +5 se tiver 5+ pontos livres).",
				d.Col,
				if state.StatPoints >= 5 then "+5 Pontos" else "+1 Ponto",
				d.Col,
				function()
					menuActionRemote:FireServer("AddStat", d.Key, if state.StatPoints >= 5 then 5 else 1)
				end
			)
		end
		addModalRow(
			"Resetar Atributos",
			"Devolve todos os seus pontos para redistribuir.",
			Color3.fromRGB(235, 90, 105),
			string.format("Reset (%d Yul)", Config.StatResetCostYul),
			Color3.fromRGB(165, 45, 58),
			function() menuActionRemote:FireServer("ResetStats") end
		)

	elseif name == "Inventory" then
		modalTitle.Text = "⚔ INVENTÁRIO (ESPADAS, ESTILOS & MANTOS)"
		modalStroke.Color = Color3.fromRGB(190, 130, 255)
		for _, swId in ipairs(Config.SwordOrder) do
			local sw = Config.Swords[swId]
			local owned = state.OwnedSwords[swId] == true
			if owned or sw.Price > 0 then
				addModalRow(
					string.format("⚔ %s [%s]", sw.Name, sw.Rarity),
					sw.SourceText,
					sw.EdgeColor,
					if state.EquippedSword == swId then "Equipada ✓" elseif owned then "Equipar" else string.format("%d Yul", sw.Price),
					if state.EquippedSword == swId then Color3.fromRGB(55, 130, 75) else Color3.fromRGB(70, 95, 155),
					function() menuActionRemote:FireServer("EquipOrBuySword", swId) end
				)
			end
		end
		for _, stId in ipairs(Config.FightingStyleOrder) do
			local st = Config.FightingStyles[stId]
			local owned = state.OwnedStyles[stId] == true
			if owned then
				addModalRow(
					"🥊 " .. st.Name,
					st.Description,
					st.Color,
					if state.EquippedStyle == stId then "Equipado ✓" else "Equipar",
					if state.EquippedStyle == stId then Color3.fromRGB(55, 130, 75) else st.Color,
					function() menuActionRemote:FireServer("EquipOrBuyStyle", stId) end
				)
			end
		end
		for _, acId in ipairs(Config.AccessoryOrder) do
			local ac = Config.Accessories[acId]
			local owned = state.OwnedAccessories[acId] == true
			if owned then
				addModalRow(
					string.format("🧥 %s [%s]", ac.Name, ac.Rarity),
					string.format("+%d HP | +%d%% Dano | +%d Velocidade", ac.BonusHP, math.floor(ac.GrimoireMult * 100), ac.SpeedBonus),
					ac.Color,
					if state.EquippedAccessory == acId then "Remover" else "Equipar",
					ac.Color,
					function() menuActionRemote:FireServer("EquipOrBuyAccessory", acId) end
				)
			end
		end

	elseif name == "QuestBoard" then
		modalTitle.Text = "📜 CONTRATOS DOS CAVALEIROS MÁGICOS"
		modalStroke.Color = Color3.fromRGB(115, 235, 155)
		if state.ActiveQuestId then
			addModalRow("Abandonar Contrato Atual", "Cancela o contrato secundário ativo.", Color3.fromRGB(220, 85, 95), "Abandonar", Color3.fromRGB(165, 45, 58), function()
				menuActionRemote:FireServer("AbandonQuest")
			end)
		end
		for _, q in ipairs(Config.Quests) do
			local locked = state.Level < q.MinLevel
			addModalRow(
				string.format("%s (Nv. %d+)", q.Title, q.MinLevel),
				string.format("Objetivo: %d inimigos | Recompensa: +%d Yul e +%d XP", q.Required, q.RewardYul, q.RewardXP),
				if locked then Color3.fromRGB(120, 125, 140) else Color3.fromRGB(115, 235, 155),
				if state.ActiveQuestId == q.Id then "Ativo ✓" elseif locked then ("Nv. " .. tostring(q.MinLevel)) else "Aceitar",
				if locked then Color3.fromRGB(70, 72, 85) else Color3.fromRGB(45, 150, 85),
				function()
					if not locked then
						menuActionRemote:FireServer("AcceptQuest", q.Id)
						closeModal()
					end
				end
			)
		end

	elseif name == "Islands" or name == "Regions" then
		modalTitle.Text = "🌀 PORTAL ESPACIAL — CONTINENTE DE CLOVER"
		modalStroke.Color = Color3.fromRGB(175, 110, 255)
		for _, reg in ipairs(Config.Regions) do
			addModalRow(
				reg.Name,
				reg.LevelRange .. " — Viaje instantaneamente ou voe de Vassoura [F]/[4]!",
				reg.Color,
				"Teleportar",
				Color3.fromRGB(120, 68, 210),
				function()
					menuActionRemote:FireServer("TravelRegion", reg.Id)
					closeModal()
				end
			)
		end
		addModalRow(
			"★ Próximos Reinos: Diamond • Heart • Spade",
			"A fronteira ao extremo norte da Masmorra de Cristal já está marcada para as próximas expansões continentais!",
			Color3.fromRGB(255, 200, 80),
			nil,
			nil,
			nil
		)

	elseif name == "Trainer" then
		modalTitle.Text = "🔥 TREINAMENTO DE CAVALEIRO MÁGICO"
		modalStroke.Color = Color3.fromRGB(255, 150, 65)
		if contextArg == "Mereoleona" then
			local ms = Config.UniversalAbilities.ManaSkin
			addModalRow(ms.Name .. " [J]", ms.Description, Color3.fromRGB(95, 225, 255), if state.HasManaSkin then "Aprendido ✓" else string.format("Aprender (%d Yul)", ms.Price), Color3.fromRGB(45, 145, 210), function()
				menuActionRemote:FireServer("LearnUniversal", "ManaSkin")
			end)
			local vf = Config.FightingStyles.vermillion_fist
			addModalRow(vf.Name, vf.Description, vf.Color, if state.OwnedStyles.vermillion_fist then "Equipar" else string.format("Aprender (%d Yul)", vf.Price), vf.Color, function()
				menuActionRemote:FireServer("EquipOrBuyStyle", "vermillion_fist")
			end)
		elseif contextArg == "CapitaoYami" then
			local ki = Config.UniversalAbilities.KiSensing
			addModalRow(ki.Name .. " [H]", ki.Description, Color3.fromRGB(190, 120, 255), if state.HasKiSensing then "Aprendido ✓" else string.format("Aprender (%d Yul)", ki.Price), Color3.fromRGB(130, 65, 210), function()
				menuActionRemote:FireServer("LearnUniversal", "KiSensing")
			end)
			local km = Config.FightingStyles.ki_martial
			addModalRow(km.Name, km.Description, km.Color, if state.OwnedStyles.ki_martial then "Equipar" else string.format("Aprender (%d Yul)", km.Price), km.Color, function()
				menuActionRemote:FireServer("EquipOrBuyStyle", "ki_martial")
			end)
			local yk = Config.Swords.yami_katana
			addModalRow(yk.Name, yk.SourceText, yk.EdgeColor, if state.OwnedSwords.yami_katana then "Equipar" else string.format("Comprar (%d Yul)", yk.Price), Color3.fromRGB(120, 55, 195), function()
				menuActionRemote:FireServer("EquipOrBuySword", "yami_katana")
			end)
			local robe = Config.Accessories.black_bulls_robe
			addModalRow(robe.Name, robe.SourceText, Color3.fromRGB(240, 195, 65), if state.OwnedAccessories.black_bulls_robe then "Equipar" else string.format("Comprar (%d Yul)", robe.Price), Color3.fromRGB(190, 145, 45), function()
				menuActionRemote:FireServer("EquipOrBuyAccessory", "black_bulls_robe")
			end)
		elseif contextArg == "ManaStep" then
			local st = Config.UniversalAbilities.ManaStep
			addModalRow(st.Name, st.Description, Color3.fromRGB(115, 255, 175), if state.HasManaStep then "Aprendido ✓" else string.format("Aprender (%d Yul)", st.Price), Color3.fromRGB(45, 165, 95), function()
				menuActionRemote:FireServer("LearnUniversal", "ManaStep")
			end)
		elseif contextArg == "DemonDweller" then
			local dd = Config.Swords.demon_dweller
			addModalRow(dd.Name, dd.SourceText, dd.EdgeColor, if state.OwnedSwords.demon_dweller then "Equipar" else string.format("Despertar (%d Yul)", dd.Price), Color3.fromRGB(195, 32, 58), function()
				menuActionRemote:FireServer("EquipOrBuySword", "demon_dweller")
			end)
		end
	end
end

openMenuRemote.OnClientEvent:Connect(function(menuName: string, contextArg: string?)
	openModal(menuName, contextArg)
end)

local function makeSideBtn(label: string, accent: Color3, onClick: () -> ())
	local b = Instance.new("TextButton", menuBar)
	b.Size = UDim2.new(1, 0, 0, 36)
	b.BackgroundColor3 = Color3.fromRGB(16, 19, 30)
	b.BackgroundTransparency = 0.1
	b.Font = Enum.Font.GothamBold
	b.TextColor3 = accent
	b.TextSize = 13
	b.Text = label
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 8)
	local st = Instance.new("UIStroke", b)
	st.Color = accent
	st.Thickness = 1.5
	b.MouseButton1Click:Connect(onClick)
end

makeSideBtn("★ Atributos [M]", Color3.fromRGB(115, 220, 255), function() openModal("Stats") end)
makeSideBtn("⚔ Inventário [B]", Color3.fromRGB(195, 145, 255), function() openModal("Inventory") end)
makeSideBtn("🌀 Mapa / Portal [N]", Color3.fromRGB(255, 215, 85), function() openModal("Regions") end)
makeSideBtn("📜 Contratos", Color3.fromRGB(115, 240, 155), function() openModal("QuestBoard") end)

-- =========================================================
-- ATUALIZAÇÃO DO HUD
-- =========================================================
local function refreshHUD()
	lvlLbl.Text = string.format("Nv. %d  |  %d Yul  |  %d Giros", state.Level, state.Yul, state.Spins)

	local maxXP = math.max(1, state.MaxXP or 100)
	xpFill.Size = UDim2.fromScale(math.clamp((state.XP or 0) / maxXP, 0, 1), 1)
	xpTxt.Text = string.format("XP: %d / %d", state.XP or 0, maxXP)

	local msText = if not state.HasManaSkin then "[J] Mana Skin (Saussy)" elseif player:GetAttribute("ManaSkinActive") then "[J] Mana Skin: ON" else "[J] Mana Skin: OFF"
	local kiText = if not state.HasKiSensing then "[H] Ki (Yami)" elseif player:GetAttribute("KiActive") then string.format("[H] Ki: %d", tonumber(player:GetAttribute("KiDodgesLeft")) or 0) else "[H] Ki: OFF"
	toggleStatusLbl.Text = msText .. "  •  " .. kiText

	-- Modo História
	local ch = Config.StoryChapters[state.StoryChapter]
	if ch then
		storyTitle.Text = ch.Title
		storyDesc.Text = ch.ObjectiveText
		storyBeacon.Position = ch.MarkerPos
		beaconGui.Enabled = true
		beaconLbl.Text = "★ " .. ch.Title
	else
		storyTitle.Text = "★ REINO DE CLOVER SALVO!"
		storyDesc.Text = "Você derrotou Zagred! Continue explorando, coletando todos os 7 Grimórios e aguardando os próximos Reinos!"
		beaconGui.Enabled = false
	end

	if state.ActiveQuestId and Config.QuestsById[state.ActiveQuestId] then
		local q = Config.QuestsById[state.ActiveQuestId]
		bountyLbl.Text = string.format("Contrato: %s (%d / %d)", q.Title, state.QuestProgress or 0, q.Required)
	else
		bountyLbl.Text = "Controles: [F] Voo | [Q] Dash | [E] Interagir"
	end

	-- Hotbar Slots
	local styleCfg = Config.FightingStyles[state.EquippedStyle]
	local grimCfg = if state.GrimoireId then Config.Grimoires[state.GrimoireId] else nil
	local swCfg = Config.Swords[state.EquippedSword]

	slotBtns[1].Btn.Text = "[1] " .. (if styleCfg then styleCfg.Name else "Combate")
	slotBtns[2].Btn.Text = "[2] " .. (if grimCfg then grimCfg.Name:gsub("Grimório de ", ""):gsub("Grimório do ", "") else "Sem Grimório")
	slotBtns[3].Btn.Text = "[3] " .. (if swCfg then swCfg.Name:gsub("Espada de ", "") else "Espada")
	slotBtns[4].Btn.Text = "[4] Vassoura Mágica"

	for i = 1, 4 do
		local isSel = (state.ActiveSlot == i)
		slotBtns[i].Stroke.Color = if isSel then Color3.fromRGB(255, 220, 75) else Color3.fromRGB(75, 90, 120)
		slotBtns[i].Stroke.Thickness = if isSel then 2.6 else 1.4
	end

	-- Maestria & Barra de Skills [Z X C V F]
	local mast = state.ActiveMasteryLevel or 1
	masteryLbl.Text = string.format("Maestria Nv. %d (%d / %d XP)  —  Clique [M1] para Combo 5 Golpes", mast, state.ActiveMasteryXP or 0, state.ActiveMasteryMaxXP or 50)

	local function setCard(k: string, title: string, unlocked: boolean, accent: Color3)
		local c = skillCards[k]
		c.NameLbl.Text = title
		c.Stroke.Color = if unlocked then accent else Color3.fromRGB(58, 62, 78)
		c.NameLbl.TextColor3 = if unlocked then Color3.fromRGB(240, 244, 255) else Color3.fromRGB(130, 136, 155)
	end

	if state.ActiveSlot == 2 and grimCfg then
		for _, k in ipairs({ "Z", "X", "C" }) do
			local sp = (grimCfg.Spells :: any)[k]
			if sp then
				local ok = mast >= sp.MasteryReq
				setCard(k, if ok then sp.Name else string.format("Maestria %d", sp.MasteryReq), ok, grimCfg.PrimaryColor)
			else
				setCard(k, "—", false, Color3.fromRGB(70, 75, 90))
			end
		end
		local tfOk = mast >= grimCfg.TransformMasteryReq
		setCard("V", if tfOk then grimCfg.TransformName else string.format("Despertar (M.%d)", grimCfg.TransformMasteryReq), tfOk, grimCfg.PrimaryColor)
		local flOk = mast >= grimCfg.FlightMasteryReq
		setCard("F", if flOk then grimCfg.FlightName else string.format("Voo (M.%d)", grimCfg.FlightMasteryReq), flOk, Color3.fromRGB(115, 230, 255))
	elseif state.ActiveSlot == 1 and styleCfg then
		for _, k in ipairs({ "Z", "X", "C" }) do
			local sk = (styleCfg.Skills :: any)[k]
			if sk then
				local ok = mast >= sk.MasteryReq
				setCard(k, if ok then sk.Name else string.format("Maestria %d", sk.MasteryReq), ok, styleCfg.Color)
			else
				setCard(k, "—", false, Color3.fromRGB(70, 75, 90))
			end
		end
		setCard("V", "Despertar [2]", false, Color3.fromRGB(70, 75, 90))
		setCard("F", "Voo Vassoura", true, Color3.fromRGB(115, 230, 255))
	elseif state.ActiveSlot == 3 and swCfg then
		for _, k in ipairs({ "Z", "X", "C" }) do
			local sk = (swCfg.Skills :: any)[k]
			if sk then
				local ok = mast >= sk.MasteryReq
				setCard(k, if ok then sk.Name else string.format("Maestria %d", sk.MasteryReq), ok, swCfg.EdgeColor)
			else
				setCard(k, "—", false, Color3.fromRGB(70, 75, 90))
			end
		end
		setCard("V", "Despertar [2]", false, Color3.fromRGB(70, 75, 90))
		setCard("F", "Voo Vassoura", true, Color3.fromRGB(115, 230, 255))
	else
		setCard("Z", "—", false, Color3.fromRGB(70, 75, 90))
		setCard("X", "—", false, Color3.fromRGB(70, 75, 90))
		setCard("C", "—", false, Color3.fromRGB(70, 75, 90))
		setCard("V", "—", false, Color3.fromRGB(70, 75, 90))
		setCard("F", "Voo Vassoura ON", true, Color3.fromRGB(115, 230, 255))
	end

	if activeModalName then
		openModal(activeModalName, activeModalContext)
	end
end

stateRemote.OnClientEvent:Connect(function(newState)
	state = newState
	refreshHUD()
end)

-- =========================================================
-- RECEPTOR DE VFX DO SERVIDOR
-- =========================================================
vfxRemote.OnClientEvent:Connect(function(kind: string, a1: any, a2: any, a3: any, a4: any, a5: any)
	if kind == "AnimeVFX" then
		spawnAnimeVFX(a1, a2, a3, a4)
	elseif kind == "M1ComboVFX" then
		local attacker, animKind, hitIdx, hitPos, col, vfxName = a1, a2, a3, a4, a5, nil
		if attacker == player then
			if hitIdx == 5 then
				playAnim("HeavySpinSlam", 1.35)
				addCameraShake(0.65, 5)
			else
				playAnim(if animKind == "Martial" then "MartialCombo" else "SwordCombo", 1.45)
				addCameraShake(0.22, 1.5)
			end
		end
		playSound(if hitIdx == 5 then Config.Sounds.HeavyLunge else Config.Sounds.SwordSlash, 0.45, 0.92 + hitIdx * 0.05, hitPos)
		spawnAnimeVFX(if type(vfxName) == "string" then vfxName else "Slash-01", hitPos, col, if hitIdx == 5 then 1.5 else 0.95)
	elseif kind == "TransformCutscene" then
		local who, pos, col, callout = a1, a2, a3, a4
		if who == player then
			playAnim("TransformRoar", 1.0)
			addCameraShake(1.2, 10)
			showTransformCutscene(callout, col)
		end
		playSound(Config.Sounds.Explosion, 0.75, 0.85, pos)
		spawnAnimeVFX("Charge-01", pos, col, 2.2)
		spawnAnimeVFX("Realistic-Explosion-01", pos, col, 1.8)
	elseif kind == "Projectile" then
		playSound(Config.Sounds.EnergyBlast, 0.45, 1.15, a1)
		spawnProjectile(a1, a2, a3, a4 or 1.2)
	elseif kind == "Beam" or kind == "SeaDragonRoar" or kind == "DimensionSlash" then
		playSound(Config.Sounds.EnergyBlast, 0.65, 0.85, a1)
		spawnBeam(a1, a2, a3, if kind == "Beam" then (a4 or 3.5) else 5.0)
		addCameraShake(0.55, 4)
	elseif kind == "SlashWave" then
		local cf: CFrame = a1
		playSound(Config.Sounds.SwordSlash, 0.6, 0.9, cf.Position)
		spawnProjectile(cf.Position + Vector3.new(0, 1.5, 0), a2, a3, a4 or 1.5)
	elseif kind == "Tornado" or kind == "BlackHole" or kind == "TimeSphere" or kind == "ThunderStorm" then
		playSound(if kind == "ThunderStorm" then Config.Sounds.ElectricSurge else Config.Sounds.FireBurst, 0.6, 0.95, a1)
		spawnAnimeVFX(if kind == "ThunderStorm" then "Lighting-03" elseif kind == "TimeSphere" then "ForceField-01" else "Wind-02", a1, a3, 2.0)
	elseif kind == "BossTelegraph" then
		local ring = Instance.new("Part")
		ring.Shape = Enum.PartType.Cylinder
		ring.Anchored = true
		ring.CanCollide = false
		ring.CanQuery = false
		ring.CanTouch = false
		ring.Material = Enum.Material.Neon
		ring.Color = a3 or Color3.fromRGB(255, 55, 75)
		ring.Transparency = 0.55
		ring.Size = Vector3.new(0.25, a2 * 2, a2 * 2)
		ring.CFrame = CFrame.new(a1 + Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, 0, math.rad(90))
		ring.Parent = vfxFolder
		TweenService:Create(ring, TweenInfo.new(1.1), { Transparency = 0.15 }):Play()
		task.delay(1.15, function() if ring.Parent then ring:Destroy() end end)
	elseif kind == "KiDodge" then
		playSound(Config.Sounds.DashWhoosh, 0.55, 1.4, (a1 :: CFrame).Position)
		spawnAnimeVFX("Wind-01", (a1 :: CFrame).Position, Color3.fromRGB(185, 115, 255), 1.1)
	elseif kind == "PopupText" then
		spawnFloatingText(a1, a2, a3, true)
	elseif kind == "DamageNumber" then
		playSound(Config.Sounds.SwordHit, 0.3, if a2 then 1.25 else 1.0, a1)
		spawnFloatingText(a1, if a3 then ("✦ " .. tostring(a2) .. "!") else tostring(a2), a4 or Color3.fromRGB(255, 235, 120), a3)
	elseif kind == "LevelUp" then
		playSound(Config.Sounds.LevelUp, 0.7, 1.0, a1)
		spawnAnimeVFX("Stars-01", a1, Color3.fromRGB(255, 225, 80), 2.2)
	end
end)

-- =========================================================
-- VOO LIVRE 3D ([F] / [4]), PASSO DE MANA & DASH [Q]
-- =========================================================
local flightVel: LinearVelocity? = nil
local flightAlign: AlignOrientation? = nil
local flightAtt: Attachment? = nil
local isFlyingLocal = false
local airJumpsUsed = 0
local lastDashAt = 0

local function cleanupFlight()
	isFlyingLocal = false
	stopAnim("FlightLoop")
	if flightVel then flightVel:Destroy() flightVel = nil end
	if flightAlign then flightAlign:Destroy() flightAlign = nil end
	if flightAtt then flightAtt:Destroy() flightAtt = nil end
end

local function ensureFlightRig(root: BasePart)
	if flightVel and flightVel.Parent then
		return
	end
	local att = Instance.new("Attachment")
	att.Name = "DarkLeafFlightAtt"
	att.Parent = root
	flightAtt = att

	local lv = Instance.new("LinearVelocity")
	lv.Attachment0 = att
	lv.MaxForce = 95000
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.VectorVelocity = Vector3.zero
	lv.Parent = root
	flightVel = lv

	local ao = Instance.new("AlignOrientation")
	ao.Attachment0 = att
	ao.Mode = Enum.OrientationAlignmentMode.OneAttachment
	ao.MaxTorque = 85000
	ao.Responsiveness = 18
	ao.Parent = root
	flightAlign = ao

	isFlyingLocal = true
	playAnim("FlightLoop", 1.0)
end

local function getAimPosition(): Vector3
	local mouseLoc = UserInputService:GetMouseLocation()
	local ray = camera:ViewportPointToRay(mouseLoc.X, mouseLoc.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = if player.Character then { player.Character, vfxFolder } else { vfxFolder }
	local hit = Workspace:Raycast(ray.Origin, ray.Direction * 180, params)
	return if hit then hit.Position else (ray.Origin + ray.Direction * 70)
end

-- =========================================================
-- INPUTS DO TECLADO & MOUSE
-- =========================================================
UserInputService.InputBegan:Connect(function(input, gp)
	if gp then
		return
	end

	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		if modalFrame.Visible then return end
		combatRemote:FireServer("BasicAttack", getAimPosition())
		return
	end

	local kc = input.KeyCode
	if kc == Enum.KeyCode.One then
		combatRemote:FireServer("SelectSlot", 1)
	elseif kc == Enum.KeyCode.Two then
		combatRemote:FireServer("SelectSlot", 2)
	elseif kc == Enum.KeyCode.Three then
		combatRemote:FireServer("SelectSlot", 3)
	elseif kc == Enum.KeyCode.Four then
		combatRemote:FireServer("SelectSlot", 4)
	elseif kc == Enum.KeyCode.Z or kc == Enum.KeyCode.X or kc == Enum.KeyCode.C then
		local keyStr = if kc == Enum.KeyCode.Z then "Z" elseif kc == Enum.KeyCode.X then "X" else "C"
		playAnim("SpellCast", 1.25)
		combatRemote:FireServer("CastSkill", keyStr, getAimPosition())
	elseif kc == Enum.KeyCode.V then
		combatRemote:FireServer("Transform")
	elseif kc == Enum.KeyCode.J then
		combatRemote:FireServer("ToggleManaSkin")
	elseif kc == Enum.KeyCode.H then
		combatRemote:FireServer("ToggleKi")
	elseif kc == Enum.KeyCode.F then
		local currentlyFlying = player:GetAttribute("FlightActive") == true
		combatRemote:FireServer("SetFlight", not currentlyFlying)
	elseif kc == Enum.KeyCode.LeftShift then
		combatRemote:FireServer("Sprint", true)
	elseif kc == Enum.KeyCode.M then
		if activeModalName == "Stats" then closeModal() else openModal("Stats") end
	elseif kc == Enum.KeyCode.B then
		if activeModalName == "Inventory" then closeModal() else openModal("Inventory") end
	elseif kc == Enum.KeyCode.N then
		if activeModalName == "Regions" then closeModal() else openModal("Regions") end
	elseif kc == Enum.KeyCode.Escape then
		closeModal()
	elseif kc == Enum.KeyCode.Q then
		-- Dash rápido na direção da câmera!
		local now = os.clock()
		if now - lastDashAt < 1.0 then return end
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			lastDashAt = now
			local look = Vector3.new(camera.CFrame.LookVector.X, 0, camera.CFrame.LookVector.Z)
			if look.Magnitude > 0.05 then
				root.AssemblyLinearVelocity = look.Unit * 72 + Vector3.new(0, 12, 0)
				playSound(Config.Sounds.DashWhoosh, 0.5, 1.3)
				spawnAnimeVFX("Wind-01", root.Position, Color3.fromRGB(165, 235, 255), 0.9)
			end
		end
	elseif kc == Enum.KeyCode.Space then
		-- Passo de Mana (pulos extras no ar!)
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hum and root and not isFlyingLocal then
			local st = hum:GetState()
			if st == Enum.HumanoidStateType.Freefall or st == Enum.HumanoidStateType.Jumping then
				local maxJumps = tonumber(player:GetAttribute("AirJumps")) or 2
				if airJumpsUsed < maxJumps then
					airJumpsUsed += 1
					root.AssemblyLinearVelocity = Vector3.new(root.AssemblyLinearVelocity.X, 58, root.AssemblyLinearVelocity.Z)
					playSound(Config.Sounds.DashWhoosh, 0.4, 1.1 + airJumpsUsed * 0.08)
					spawnAnimeVFX("Wind-01", root.Position - Vector3.new(0, 2.8, 0), Color3.fromRGB(115, 255, 185), 0.85)
				end
			end
		end
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.LeftShift then
		combatRemote:FireServer("Sprint", false)
	end
end)

-- =========================================================
-- LOOP DE RENDER (HUD em tempo real, Voo 3D, Camera Shake & Distância da História)
-- =========================================================
RunService.RenderStepped:Connect(function(dt)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?

	if hum and hum.Health > 0 then
		hpFill.Size = UDim2.fromScale(math.clamp(hum.Health / math.max(1, hum.MaxHealth), 0, 1), 1)
		hpTxt.Text = string.format("Vida: %d / %d", math.ceil(hum.Health), math.ceil(hum.MaxHealth))
		if hum.FloorMaterial ~= Enum.Material.Air then
			airJumpsUsed = 0
		end
	end

	local curE = tonumber(player:GetAttribute("CurrentEnergy")) or 0
	local maxE = math.max(1, tonumber(player:GetAttribute("MaxEnergy")) or 120)
	enFill.Size = UDim2.fromScale(math.clamp(curE / maxE, 0, 1), 1)
	enTxt.Text = string.format("Mana: %d / %d", curE, maxE)

	if root then
		local ch = Config.StoryChapters[state.StoryChapter]
		if ch then
			local dist = math.floor((ch.MarkerPos - root.Position).Magnitude)
			storyDistLbl.Text = string.format("📍 Distância até o objetivo: %dm", dist)
		else
			storyDistLbl.Text = "★ Modo Livre — Explore o Reino de Clover!"
		end
	end

	-- Voo Livre 3D
	local wantFly = player:GetAttribute("FlightActive") == true
	if wantFly and root and hum and hum.Health > 0 then
		ensureFlightRig(root)
		local speed = 82
		if state.ActiveSlot == 2 and state.GrimoireId and Config.Grimoires[state.GrimoireId] then
			speed = Config.Grimoires[state.GrimoireId].FlightSpeed or 85
		end
		local dir = Vector3.zero
		if UserInputService:IsKeyDown(Enum.KeyCode.W) then dir += camera.CFrame.LookVector end
		if UserInputService:IsKeyDown(Enum.KeyCode.S) then dir -= camera.CFrame.LookVector end
		if UserInputService:IsKeyDown(Enum.KeyCode.D) then dir += camera.CFrame.RightVector end
		if UserInputService:IsKeyDown(Enum.KeyCode.A) then dir -= camera.CFrame.RightVector end
		if UserInputService:IsKeyDown(Enum.KeyCode.Space) then dir += Vector3.new(0, 1, 0) end
		if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then dir -= Vector3.new(0, 1, 0) end
		if flightVel then
			flightVel.VectorVelocity = if dir.Magnitude > 0.05 then dir.Unit * speed else Vector3.new(0, 0.8, 0)
		end
		if flightAlign then
			flightAlign.CFrame = CFrame.lookAt(Vector3.zero, camera.CFrame.LookVector)
		end
	elseif isFlyingLocal then
		cleanupFlight()
	end

	-- Camera Shake
	if shakeIntensity > 0.02 and hum then
		hum.CameraOffset = Vector3.new(
			(math.random() - 0.5) * shakeIntensity,
			(math.random() - 0.5) * shakeIntensity,
			0
		)
		shakeIntensity = math.max(0, shakeIntensity - dt * 3.8)
	elseif hum and hum.CameraOffset.Magnitude > 0.001 then
		hum.CameraOffset = Vector3.zero
	end
end)

refreshHUD()
