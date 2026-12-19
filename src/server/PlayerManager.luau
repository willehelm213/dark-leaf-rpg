--!strict
-- Gerencia perfil, escalonamento de atributos, Grimório 3D flutuante, Forma/Modo (V), Patentes e Modo História

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("DarkLeafShared"):WaitForChild("DarkLeafConfig"))

local PlayerManager = {}

export type StatBlock = {
	STR: number,
	MAG: number,
	MANA: number,
	VIT: number,
	AGI: number,
}

export type PlayerProfile = {
	Level: number,
	XP: number,
	Yul: number,
	Spins: number,
	MeritStars: number,
	RankIndex: number,
	StatPoints: number,
	Stats: StatBlock,
	GrimoireId: string?, -- nil até despertar na Torre dos Grimórios!
	UnlockedGrimoires: { [string]: boolean },
	EquippedArtifact: string,
	OwnedArtifacts: { [string]: boolean },
	ChapterIndex: number,
	StepIndex: number,
	StepProgress: number,
	StoryCompleted: boolean,
}

export type LiveSession = {
	CurrentMana: number,
	TransformActive: boolean,
	TransformEndsAt: number,
	TransformCooldownEndsAt: number,
	IsSprinting: boolean,
	IsBlocking: boolean,
	BlockStartedAt: number,
}

local store: DataStore? = nil
pcall(function()
	store = DataStoreService:GetDataStore("DarkLeaf_Profile_v1")
end)

local profiles: { [Player]: PlayerProfile } = {}
local liveSessions: { [Player]: LiveSession } = {}

local stateRemote: RemoteEvent? = nil
local notifyRemote: RemoteEvent? = nil
local vfxRemote: RemoteEvent? = nil
local dialogueRemote: RemoteEvent? = nil

function PlayerManager.Init(remotes: Folder)
	stateRemote = remotes:WaitForChild("StateSync") :: RemoteEvent
	notifyRemote = remotes:WaitForChild("Notification") :: RemoteEvent
	vfxRemote = remotes:WaitForChild("SpellVFX") :: RemoteEvent
	dialogueRemote = remotes:WaitForChild("Dialogue") :: RemoteEvent

	-- Loop de regeneração de Mana, Vida e controle de duração do Modo (V)
	task.spawn(function()
		while true do
			task.wait(0.5)
			local now = os.clock()
			for _, player in ipairs(Players:GetPlayers()) do
				local prof = profiles[player]
				local live = liveSessions[player]
				if prof and live then
					-- Verifica expiração da Transformação (V)
					if live.TransformActive and now >= live.TransformEndsAt then
						live.TransformActive = false
						PlayerManager.RefreshCharacterVisuals(player)
						PlayerManager.RefreshMovementSpeed(player)
						PlayerManager.Notify(player, "Sua transformação encerrou.", Color3.fromRGB(200, 205, 220))
					end

					local computed = PlayerManager.ComputeStats(player)
					-- Regeneração de Mana / Energia Anti-Mágica
					if live.CurrentMana < computed.MaxMana then
						live.CurrentMana = math.min(computed.MaxMana, live.CurrentMana + computed.ManaRegen * 0.5)
					end

					-- Regeneração leve de Vida fora da morte
					local char = player.Character
					local hum = char and char:FindFirstChildOfClass("Humanoid")
					if hum and hum.Health > 0 and hum.Health < hum.MaxHealth then
						local hpRegen = math.max(1, math.floor(computed.MaxHP * 0.012))
						hum.Health = math.min(hum.MaxHealth, hum.Health + hpRegen)
					end

					PlayerManager.SyncManaQuick(player, computed.MaxMana)
				end
			end
		end
	end)
end

local function defaultProfile(): PlayerProfile
	return {
		Level = 1,
		XP = 0,
		Yul = Config.StartingYul,
		Spins = Config.StartingSpins,
		MeritStars = 0,
		RankIndex = 1,
		StatPoints = 3,
		Stats = {
			STR = 1,
			MAG = 1,
			MANA = 1,
			VIT = 1,
			AGI = 1,
		},
		GrimoireId = nil,
		UnlockedGrimoires = {},
		EquippedArtifact = "wooden_staff",
		OwnedArtifacts = { wooden_staff = true },
		ChapterIndex = 1,
		StepIndex = 1,
		StepProgress = 0,
		StoryCompleted = false,
	}
end

function PlayerManager.GetProfile(player: Player): PlayerProfile?
	return profiles[player]
end

function PlayerManager.GetLive(player: Player): LiveSession?
	return liveSessions[player]
end

function PlayerManager.Notify(player: Player, msg: string, color: Color3?)
	if notifyRemote then
		notifyRemote:FireClient(player, msg, color or Color3.fromRGB(255, 220, 95))
	end
end

function PlayerManager.ShowDialogue(player: Player, speaker: string, text: string)
	if dialogueRemote then
		dialogueRemote:FireClient(player, speaker, text)
	end
end

-- =========================================================
-- FÓRMULAS DE ESCALONAMENTO DE PODER
-- =========================================================
function PlayerManager.ComputeStats(player: Player)
	local prof = profiles[player]
	local live = liveSessions[player]
	if not prof then
		return {
			MaxHP = 110,
			MaxMana = 100,
			ManaRegen = 10,
			EffectiveSTR = 12,
			EffectiveMAG = 12,
			CritChance = 0.10,
			CritMult = 1.55,
			CooldownMult = 1.0,
			DefenseMult = 1.0,
			WalkSpeed = 17,
			VisualScale = 1.0,
			RankMult = 1.0,
			TransformMult = 1.0,
		}
	end

	local rank = Config.Ranks[prof.RankIndex] or Config.Ranks[1]
	local art = Config.ArtifactsById[prof.EquippedArtifact] or Config.Artifacts[1]
	local grim = if prof.GrimoireId then Config.Grimoires[prof.GrimoireId] else nil

	local s = prof.Stats
	local lvl = prof.Level

	local rankMult = rank.PowerMult
	local transformMult = 1.0
	local transformSpeed = 0
	if live and live.TransformActive and grim then
		transformMult = grim.TransformDamageMult
		transformSpeed = grim.TransformSpeedBonus
	end

	local maxHP = math.floor((115 + (lvl - 1) * 20 + s.VIT * 26 + rank.BonusHP) * (1 + (prof.RankIndex - 1) * 0.08))
	local maxMana = math.floor(100 + (lvl - 1) * 9 + s.MANA * 24 + rank.BonusMana)
	local manaRegen = 9 + s.MANA * 1.5 + lvl * 0.4
	if prof.GrimoireId == "AntiMagic5Leaf" then
		manaRegen *= 1.5
	end
	if live and live.TransformActive then
		manaRegen *= 1.35
	end

	local effSTR = (11 + (lvl - 1) * 2.4 + s.STR * 4.5 + art.BonusSTR) * rankMult * transformMult
	local effMAG = (11 + (lvl - 1) * 2.4 + s.MAG * 4.8 + art.BonusMAG) * rankMult * transformMult

	local critChance = math.clamp(0.10 + s.AGI * 0.006, 0.10, 0.65)
	local critMult = 1.55 + math.min(0.70, s.AGI * 0.006)
	local cdr = math.clamp(s.AGI * 0.0035, 0, 0.30)
	local defenseReduction = math.clamp(s.VIT * 0.004, 0, 0.48)
	if live and live.TransformActive and prof.GrimoireId == "Darkness" then
		defenseReduction = math.clamp(defenseReduction + 0.15, 0, 0.60)
	end

	local sprintBonus = if (live and live.IsSprinting) then 9 else 0
	local walkSpeed = 17 + math.min(14, s.AGI * 0.18) + transformSpeed + sprintBonus
	if live and live.IsBlocking then
		walkSpeed = 8
	end
	local visualScale = 1.0 + math.min(0.75, (lvl / 170) + (prof.RankIndex - 1) * 0.07)

	return {
		MaxHP = maxHP,
		MaxMana = maxMana,
		ManaRegen = math.floor(manaRegen),
		EffectiveSTR = math.floor(effSTR),
		EffectiveMAG = math.floor(effMAG),
		CritChance = critChance,
		CritMult = critMult,
		CooldownMult = 1.0 - cdr,
		DefenseMult = 1.0 - defenseReduction,
		WalkSpeed = walkSpeed,
		VisualScale = visualScale,
		RankMult = rankMult,
		TransformMult = transformMult,
	}
end

function PlayerManager.SyncManaQuick(player: Player, maxMana: number)
	local live = liveSessions[player]
	if live then
		player:SetAttribute("CurrentMana", math.floor(live.CurrentMana))
		player:SetAttribute("MaxMana", maxMana)
		player:SetAttribute("TransformActive", live.TransformActive)
	end
end

function PlayerManager.RefreshMovementSpeed(player: Player)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health > 0 then
		local comp = PlayerManager.ComputeStats(player)
		hum.WalkSpeed = comp.WalkSpeed
	end
end

-- =========================================================
-- VISUAL 3D: GRIMÓRIO FLUTUANTE, ESPADAS E FORMA/MODO (V)
-- =========================================================
function PlayerManager.BuildWeaponTool(prof: PlayerProfile): Tool
	local art = Config.ArtifactsById[prof.EquippedArtifact] or Config.Artifacts[1]
	local grim = if prof.GrimoireId then Config.Grimoires[prof.GrimoireId] else nil

	local toolName = art.Name
	local bladeColor = art.Color
	local bladeLength = 3.8
	local bladeWidth = 0.45
	local bladeMat = Enum.Material.Metal

	if prof.GrimoireId == "AntiMagic5Leaf" then
		toolName = "Espada Matadora de Demônios"
		bladeColor = Color3.fromRGB(22, 18, 24)
		bladeLength = 5.4
		bladeWidth = 1.25
		bladeMat = Enum.Material.Slate
	elseif prof.GrimoireId == "Darkness" then
		toolName = "Katana Envolta em Trevas"
		bladeColor = Color3.fromRGB(140, 55, 225)
		bladeLength = 4.6
		bladeWidth = 0.34
		bladeMat = Enum.Material.Neon
	elseif grim then
		bladeColor = grim.PrimaryColor
		bladeMat = Enum.Material.Neon
	end

	local tool = Instance.new("Tool")
	tool.Name = toolName
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	tool.GripPos = Vector3.new(0, -1.15, 0)

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.42, 1.6, 0.42)
	handle.Color = Color3.fromRGB(48, 34, 28)
	handle.Material = Enum.Material.Wood
	handle.CanCollide = false
	handle.Massless = true
	handle.Parent = tool

	local guard = Instance.new("Part")
	guard.Name = "Guard"
	guard.Size = Vector3.new(1.5, 0.32, 0.55)
	guard.Color = if prof.GrimoireId == "AntiMagic5Leaf" then Color3.fromRGB(35, 30, 38) else Color3.fromRGB(225, 185, 70)
	guard.Material = Enum.Material.Metal
	guard.CanCollide = false
	guard.Massless = true
	guard.Parent = tool

	local gw = Instance.new("Weld")
	gw.Part0 = handle
	gw.Part1 = guard
	gw.C0 = CFrame.new(0, 0.82, 0)
	gw.Parent = guard

	local blade = Instance.new("Part")
	blade.Name = "Blade"
	blade.Size = Vector3.new(bladeWidth, bladeLength, 0.18)
	blade.Color = bladeColor
	blade.Material = bladeMat
	blade.CanCollide = false
	blade.Massless = true
	blade.Parent = tool

	local bw = Instance.new("Weld")
	bw.Part0 = handle
	bw.Part1 = blade
	bw.C0 = CFrame.new(0, 0.95 + bladeLength * 0.5, 0)
	bw.Parent = blade

	-- Fio carmesim de Anti-Magia na Demon-Slayer!
	if prof.GrimoireId == "AntiMagic5Leaf" then
		local auraEdge = Instance.new("Part")
		auraEdge.Name = "AntiMagicEdge"
		auraEdge.Size = Vector3.new(bladeWidth + 0.12, bladeLength + 0.1, 0.08)
		auraEdge.Color = Color3.fromRGB(225, 25, 50)
		auraEdge.Material = Enum.Material.Neon
		auraEdge.Transparency = 0.3
		auraEdge.CanCollide = false
		auraEdge.Massless = true
		auraEdge.Parent = tool

		local ew = Instance.new("Weld")
		ew.Part0 = blade
		ew.Part1 = auraEdge
		ew.Parent = auraEdge
	end

	return tool
end

function PlayerManager.RefreshCharacterVisuals(player: Player)
	local prof = profiles[player]
	local live = liveSessions[player]
	local char = player.Character
	if not prof or not char then
		return
	end

	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end

	-- Remove visuais anteriores
	for _, oldName in ipairs({ "FloatingGrimoire", "TransformVisuals" }) do
		local old = char:FindFirstChild(oldName)
		if old then
			old:Destroy()
		end
	end

	-- 1. Grimório 3D aberto flutuando ao lado do personagem!
	if prof.GrimoireId then
		local grim = Config.Grimoires[prof.GrimoireId]
		if grim then
			local bookModel = Instance.new("Model")
			bookModel.Name = "FloatingGrimoire"
			bookModel.Parent = char

			local cover = Instance.new("Part")
			cover.Name = "Cover"
			cover.Size = Vector3.new(1.5, 0.18, 1.9)
			cover.Color = if prof.GrimoireId == "AntiMagic5Leaf" then Color3.fromRGB(22, 16, 22) else grim.PrimaryColor
			cover.Material = Enum.Material.SmoothPlastic
			cover.CanCollide = false
			cover.Massless = true
			cover.Parent = bookModel

			local pages = Instance.new("Part")
			pages.Name = "Pages"
			pages.Size = Vector3.new(1.36, 0.14, 1.72)
			pages.Color = if prof.GrimoireId == "AntiMagic5Leaf" then Color3.fromRGB(175, 160, 145) else Color3.fromRGB(250, 245, 228)
			pages.Material = Enum.Material.SmoothPlastic
			pages.CanCollide = false
			pages.Massless = true
			pages.Parent = bookModel

			local pw = Instance.new("Weld")
			pw.Part0 = cover
			pw.Part1 = pages
			pw.C0 = CFrame.new(0, 0.12, 0)
			pw.Parent = pages

			local emblem = Instance.new("Part")
			emblem.Name = "CloverEmblem"
			emblem.Shape = Enum.PartType.Cylinder
			emblem.Size = Vector3.new(0.08, 0.75, 0.75)
			emblem.Color = grim.PrimaryColor
			emblem.Material = Enum.Material.Neon
			emblem.CanCollide = false
			emblem.Massless = true
			emblem.Parent = bookModel

			local ew = Instance.new("Weld")
			ew.Part0 = cover
			ew.Part1 = emblem
			ew.C0 = CFrame.new(0, -0.1, 0) * CFrame.Angles(0, 0, math.rad(90))
			ew.Parent = emblem

			local glow = Instance.new("PointLight")
			glow.Color = grim.PrimaryColor
			glow.Range = 11
			glow.Brightness = 1.4
			glow.Parent = cover

			local rootWeld = Instance.new("Weld")
			rootWeld.Part0 = root
			rootWeld.Part1 = cover
			rootWeld.C0 = CFrame.new(2.35, 1.35, -0.85) * CFrame.Angles(math.rad(-22), math.rad(-25), math.rad(10))
			rootWeld.Parent = cover
		end
	end

	-- Limpeza extra de aura/partículas antigas
	local oldHl = char:FindFirstChild("TransformHighlight")
	if oldHl then
		oldHl:Destroy()
	end
	local oldAura = root:FindFirstChild("TransformAuraParticles")
	if oldAura then
		oldAura:Destroy()
	end
	for _, extra in ipairs({ "TransformEmbers", "TransformLight" }) do
		local ex = root:FindFirstChild(extra)
		if ex then
			ex:Destroy()
		end
	end

	-- 2. Transformação completa [V]: Highlight, Partículas, Olhos, Círculo Mágico e Asas articuladas
	if live and live.TransformActive and prof.GrimoireId then
		local grim = Config.Grimoires[prof.GrimoireId]
		if grim then
			local isAnti = prof.GrimoireId == "AntiMagic5Leaf"

			local tfModel = Instance.new("Model")
			tfModel.Name = "TransformVisuals"
			tfModel.Parent = char

			local hl = Instance.new("Highlight")
			hl.Name = "TransformHighlight"
			hl.FillColor = grim.PrimaryColor
			hl.FillTransparency = if isAnti then 0.52 else 0.72
			hl.OutlineColor = grim.PrimaryColor
			hl.OutlineTransparency = 0.05
			hl.Parent = char

			local aura = Instance.new("ParticleEmitter")
			aura.Name = "TransformAuraParticles"
			aura.Color = ColorSequence.new(grim.PrimaryColor, grim.SecondaryColor)
			aura.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.9),
				NumberSequenceKeypoint.new(0.5, 0.45),
				NumberSequenceKeypoint.new(1, 0),
			})
			aura.Transparency = NumberSequence.new(0.15, 1)
			aura.Lifetime = NumberRange.new(0.45, 0.95)
			aura.Speed = NumberRange.new(4, 10)
			aura.SpreadAngle = Vector2.new(35, 35)
			aura.Acceleration = Vector3.new(0, 14, 0)
			aura.LightEmission = if isAnti then 0.35 else 0.9
			aura.Rate = 55
			aura.Parent = root

			-- Partículas temáticas por Grimório (brasas, faíscas, fumaça, motes de luz...)
			local style: { [string]: any } = {
				Wind = { speed = NumberRange.new(8, 16), accel = Vector3.new(0, 6, 0), spread = 180, size = 0.45, rate = 40, life = NumberRange.new(0.8, 1.4), emit = 0.5 },
				Fire = { speed = NumberRange.new(3, 8), accel = Vector3.new(0, 26, 0), spread = 25, size = 1.1, rate = 70, life = NumberRange.new(0.5, 1.0), emit = 0.8 },
				Lightning = { speed = NumberRange.new(14, 26), accel = Vector3.zero, spread = 180, size = 0.35, rate = 45, life = NumberRange.new(0.12, 0.3), emit = 1 },
				Darkness = { speed = NumberRange.new(2, 5), accel = Vector3.new(0, 6, 0), spread = 60, size = 1.6, rate = 25, life = NumberRange.new(1, 1.8), emit = 0 },
				Light4Leaf = { speed = NumberRange.new(2, 6), accel = Vector3.new(0, 10, 0), spread = 180, size = 0.6, rate = 35, life = NumberRange.new(1, 1.6), emit = 1 },
				AntiMagic5Leaf = { speed = NumberRange.new(3, 8), accel = Vector3.new(0, 12, 0), spread = 40, size = 1.4, rate = 60, life = NumberRange.new(0.7, 1.3), emit = 0 },
			}
			local st = style[prof.GrimoireId] or style.Wind
			local embers = Instance.new("ParticleEmitter")
			embers.Name = "TransformEmbers"
			embers.Color = ColorSequence.new(grim.SecondaryColor, if isAnti then Color3.fromRGB(12, 8, 14) else grim.PrimaryColor)
			embers.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, st.size),
				NumberSequenceKeypoint.new(1, 0),
			})
			embers.Transparency = NumberSequence.new(0.2, 1)
			embers.Lifetime = st.life
			embers.Speed = st.speed
			embers.Acceleration = st.accel
			embers.SpreadAngle = Vector2.new(st.spread, st.spread)
			embers.LightEmission = st.emit
			embers.Rate = st.rate
			embers.Parent = root

			local tfLight = Instance.new("PointLight")
			tfLight.Name = "TransformLight"
			tfLight.Color = grim.PrimaryColor
			tfLight.Range = 18
			tfLight.Brightness = if isAnti then 1.6 else 2.4
			tfLight.Parent = root

			-- Círculo mágico brilhando sob os pés
			local footRing = Instance.new("Part")
			footRing.Name = "TransformFootRing"
			footRing.Shape = Enum.PartType.Cylinder
			footRing.Size = Vector3.new(0.14, 8.5, 8.5)
			footRing.Color = grim.PrimaryColor
			footRing.Material = Enum.Material.Neon
			footRing.Transparency = 0.35
			footRing.CanCollide = false
			footRing.Massless = true
			footRing.Parent = tfModel

			local fw = Instance.new("Weld")
			fw.Part0 = root
			fw.Part1 = footRing
			fw.C0 = CFrame.new(0, -2.75, 0) * CFrame.Angles(0, 0, math.rad(90))
			fw.Parent = footRing

			-- Asas articuladas de 3 lâminas (Black Form = asa única negra+carmesim; demais = par elemental)
			local function makeArticulatedWing(side: number, antiMagic: boolean)
				local wingCol = if antiMagic then Color3.fromRGB(16, 12, 20) else grim.PrimaryColor
				local edgeCol = grim.PrimaryColor
				for i = 1, 3 do
					local feather = Instance.new("Part")
					feather.Name = "WingBlade" .. tostring(i)
					feather.Size = Vector3.new(0.22, 4.8 - (i - 1) * 0.7, 1.15)
					feather.Color = if i == 1 then wingCol else edgeCol
					feather.Material = if antiMagic and i == 1 then Enum.Material.Slate else Enum.Material.Neon
					feather.Transparency = if antiMagic then 0.08 else 0.2
					feather.CanCollide = false
					feather.Massless = true
					feather.Parent = tfModel

					local w = Instance.new("Weld")
					w.Part0 = root
					w.Part1 = feather
					w.C0 = CFrame.new(side * (1.2 + i * 0.55), 1.4 - (i - 1) * 0.45, 0.95 + i * 0.1)
						* CFrame.Angles(math.rad(12 + i * 6), math.rad(side * (-28 - i * 8)), math.rad(side * (-18 - i * 14)))
					w.Parent = feather
				end
			end

			makeArticulatedWing(1, isAnti)
			if not isAnti then
				makeArticulatedWing(-1, false)
			end

			-- Olhos brilhantes + Chifre Demoníaco (Anti-Magia) ou Coroa Espiritual (outros)
			local head = char:FindFirstChild("Head") :: BasePart?
			if head then
				for _, side in ipairs({ -0.25, 0.25 }) do
					local eye = Instance.new("Part")
					eye.Name = "GlowEye"
					eye.Size = Vector3.new(0.18, 0.14, 0.12)
					eye.Color = grim.PrimaryColor
					eye.Material = Enum.Material.Neon
					eye.CanCollide = false
					eye.Massless = true
					eye.Parent = tfModel

					local ew = Instance.new("Weld")
					ew.Part0 = head
					ew.Part1 = eye
					ew.C0 = CFrame.new(side, 0.12, -0.58)
					ew.Parent = eye
				end

				if isAnti then
					local horn = Instance.new("Part")
					horn.Name = "DemonHorn"
					horn.Size = Vector3.new(0.28, 1.55, 0.28)
					horn.Color = Color3.fromRGB(225, 25, 48)
					horn.Material = Enum.Material.Neon
					horn.CanCollide = false
					horn.Massless = true
					horn.Parent = tfModel

					local hw = Instance.new("Weld")
					hw.Part0 = head
					hw.Part1 = horn
					hw.C0 = CFrame.new(0.45, 0.92, -0.15) * CFrame.Angles(math.rad(18), 0, math.rad(-20))
					hw.Parent = horn
				else
					local halo = Instance.new("Part")
					halo.Name = "SpiritCrown"
					halo.Shape = Enum.PartType.Cylinder
					halo.Size = Vector3.new(0.14, 2.2, 2.2)
					halo.Color = grim.PrimaryColor
					halo.Material = Enum.Material.Neon
					halo.Transparency = 0.25
					halo.CanCollide = false
					halo.Massless = true
					halo.Parent = tfModel

					local hw = Instance.new("Weld")
					hw.Part0 = head
					hw.Part1 = halo
					hw.C0 = CFrame.new(0, 1.15, 0) * CFrame.Angles(0, 0, math.rad(90))
					hw.Parent = halo
				end
			end
		end
	end

	-- 3. Atualiza Espada / Arma equipada
	local backpack = player:FindFirstChildOfClass("Backpack")
	if backpack then
		for _, item in ipairs(backpack:GetChildren()) do
			if item:IsA("Tool") then
				item:Destroy()
			end
		end
	end
	for _, item in ipairs(char:GetChildren()) do
		if item:IsA("Tool") then
			item:Destroy()
		end
	end

	local weapon = PlayerManager.BuildWeaponTool(prof)
	weapon.Parent = char
end

function PlayerManager.ApplyCharacterStats(player: Player, char: Model)
	local hum = char:WaitForChild("Humanoid", 5) :: Humanoid?
	local comp = PlayerManager.ComputeStats(player)
	if hum then
		hum.MaxHealth = comp.MaxHP
		hum.Health = comp.MaxHP
		hum.WalkSpeed = comp.WalkSpeed
	end
	local live = liveSessions[player]
	if live then
		live.CurrentMana = comp.MaxMana
		live.TransformActive = false
		live.IsBlocking = false
	end
	task.defer(function()
		PlayerManager.RefreshCharacterVisuals(player)
		PlayerManager.SyncClient(player)
	end)
end

-- =========================================================
-- SINCRONIZAÇÃO COMPLETA COM O CLIENTE
-- =========================================================
function PlayerManager.SyncClient(player: Player)
	local prof = profiles[player]
	local live = liveSessions[player]
	if not prof or not live then
		return
	end

	local comp = PlayerManager.ComputeStats(player)

	-- Atualiza leaderstats
	local ls = player:FindFirstChild("leaderstats")
	if ls then
		local lvl = ls:FindFirstChild("Nível") :: IntValue?
		local rankVal = ls:FindFirstChild("Patente") :: StringValue?
		local yul = ls:FindFirstChild("Yul") :: IntValue?
		if lvl then lvl.Value = prof.Level end
		if rankVal then
			local r = Config.Ranks[prof.RankIndex] or Config.Ranks[1]
			rankVal.Value = r.Name
		end
		if yul then yul.Value = prof.Yul end
	end

	-- Atualiza MaxHealth do Humanoid se aumentou VIT/Nível/Patente
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health > 0 then
		local ratio = hum.Health / math.max(1, hum.MaxHealth)
		hum.MaxHealth = comp.MaxHP
		hum.Health = math.clamp(math.floor(comp.MaxHP * ratio), 1, comp.MaxHP)
		hum.WalkSpeed = comp.WalkSpeed
	end

	PlayerManager.SyncManaQuick(player, comp.MaxMana)

	if stateRemote then
		stateRemote:FireClient(player, {
			Level = prof.Level,
			XP = prof.XP,
			MaxXP = Config.GetMaxXP(prof.Level),
			Yul = prof.Yul,
			Spins = prof.Spins,
			MeritStars = prof.MeritStars,
			RankIndex = prof.RankIndex,
			StatPoints = prof.StatPoints,
			Stats = prof.Stats,
			GrimoireId = prof.GrimoireId,
			UnlockedGrimoires = prof.UnlockedGrimoires,
			EquippedArtifact = prof.EquippedArtifact,
			OwnedArtifacts = prof.OwnedArtifacts,
			ChapterIndex = prof.ChapterIndex,
			StepIndex = prof.StepIndex,
			StepProgress = prof.StepProgress,
			StoryCompleted = prof.StoryCompleted,
			Computed = comp,
		})
	end
end

-- =========================================================
-- RECOMPENSAS, LEVEL UP E PROGRESSÃO DO MODO HISTÓRIA
-- =========================================================
function PlayerManager.GrantRewards(player: Player, yul: number, xp: number, stars: number, spins: number?)
	local prof = profiles[player]
	if not prof then
		return
	end

	prof.Yul += yul
	prof.XP += xp
	prof.MeritStars += stars
	if spins and spins > 0 then
		prof.Spins += spins
	end

	local leveled = false
	while prof.Level < Config.MaxLevel and prof.XP >= Config.GetMaxXP(prof.Level) do
		prof.XP -= Config.GetMaxXP(prof.Level)
		prof.Level += 1
		prof.StatPoints += Config.PointsPerLevel
		leveled = true
	end

	if leveled then
		local comp = PlayerManager.ComputeStats(player)
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hum then
			hum.MaxHealth = comp.MaxHP
			hum.Health = comp.MaxHP
		end
		local live = liveSessions[player]
		if live then
			live.CurrentMana = comp.MaxMana
		end
		if root and vfxRemote then
			vfxRemote:FireAllClients("LevelUp", root.Position)
		end
		PlayerManager.Notify(
			player,
			string.format("NÍVEL %d ALCANÇADO! +%d Pontos de Atributo disponíveis!", prof.Level, Config.PointsPerLevel),
			Color3.fromRGB(255, 220, 70)
		)
	end

	PlayerManager.SyncClient(player)
end

function PlayerManager.AdvanceStory(player: Player, eventType: string, targetId: string, amount: number?)
	local prof = profiles[player]
	if not prof or prof.StoryCompleted then
		return false
	end

	local chapter = Config.StoryChapters[prof.ChapterIndex]
	if not chapter then
		prof.StoryCompleted = true
		PlayerManager.SyncClient(player)
		return false
	end

	local step = chapter.Steps[prof.StepIndex]
	if not step then
		return false
	end

	local matched = false
	if step.Type == eventType then
		if step.Type == "AwakenGrimoire" then
			matched = true
		elseif step.Type == "ReachRank" then
			if prof.RankIndex >= step.Required then
				prof.StepProgress = step.Required
				matched = true
			end
		elseif step.TargetId == targetId then
			matched = true
		end
	end

	if not matched then
		return false
	end

	if step.Type ~= "ReachRank" then
		prof.StepProgress = math.min(step.Required, prof.StepProgress + (amount or 1))
	end

	-- Se for TalkNPC com diálogo, exibe a fala do personagem!
	if step.Type == "TalkNPC" and step.DialogueSpeaker and step.DialogueText then
		PlayerManager.ShowDialogue(player, step.DialogueSpeaker, step.DialogueText)
	end

	if prof.StepProgress >= step.Required then
		-- Próxima etapa ou fim do capítulo!
		if prof.StepIndex < #chapter.Steps then
			prof.StepIndex += 1
			prof.StepProgress = 0
			-- Auto-verifica se a nova etapa já está cumprida (ex: já despertou grimório ou já tem patente)
			local nextStep = chapter.Steps[prof.StepIndex]
			if nextStep then
				if nextStep.Type == "AwakenGrimoire" and prof.GrimoireId ~= nil then
					task.defer(function()
						PlayerManager.AdvanceStory(player, "AwakenGrimoire", "Any", 1)
					end)
				elseif nextStep.Type == "ReachRank" and prof.RankIndex >= nextStep.Required then
					task.defer(function()
						PlayerManager.AdvanceStory(player, "ReachRank", tostring(prof.RankIndex), 1)
					end)
				end
			end
		else
			-- Capítulo concluído!
			local finishedTitle = chapter.Title
			PlayerManager.GrantRewards(player, chapter.RewardYul, chapter.RewardXP, chapter.RewardStars, chapter.RewardSpins)
			PlayerManager.Notify(
				player,
				string.format("%s CONCLUÍDO! +%d Yul | +%d Giros | +%d Estrelas!", finishedTitle, chapter.RewardYul, chapter.RewardSpins, chapter.RewardStars),
				Color3.fromRGB(255, 215, 75)
			)

			if prof.ChapterIndex < #Config.StoryChapters then
				prof.ChapterIndex += 1
				prof.StepIndex = 1
				prof.StepProgress = 0
			else
				prof.StoryCompleted = true
				PlayerManager.ShowDialogue(
					player,
					"Reino de Clover",
					"Parabéns! Você derrotou Zagred, salvou o Reino de Clover e gravou seu nome na história! Continue evoluindo até o Nv. 150, desbloqueie todos os Grimórios e alcance o posto de Rei Mago!"
				)
			end
		end
	end

	PlayerManager.SyncClient(player)
	return true
end

-- =========================================================
-- LOAD & SAVE (DataStore)
-- =========================================================
function PlayerManager.LoadPlayer(player: Player)
	local prof = defaultProfile()

	if store then
		local ok, saved = pcall(function()
			return store:GetAsync("DL_User_" .. tostring(player.UserId))
		end)
		if ok and type(saved) == "table" then
			prof.Level = saved.Level or prof.Level
			prof.XP = saved.XP or prof.XP
			prof.Yul = saved.Yul or prof.Yul
			prof.Spins = saved.Spins or prof.Spins
			prof.MeritStars = saved.MeritStars or prof.MeritStars
			prof.RankIndex = saved.RankIndex or prof.RankIndex
			prof.StatPoints = saved.StatPoints or prof.StatPoints
			if type(saved.Stats) == "table" then
				for k, v in pairs(saved.Stats) do
					if (prof.Stats :: any)[k] ~= nil and type(v) == "number" then
						(prof.Stats :: any)[k] = v
					end
				end
			end
			prof.GrimoireId = saved.GrimoireId
			if type(saved.UnlockedGrimoires) == "table" then
				prof.UnlockedGrimoires = saved.UnlockedGrimoires
			end
			prof.EquippedArtifact = saved.EquippedArtifact or prof.EquippedArtifact
			if type(saved.OwnedArtifacts) == "table" then
				prof.OwnedArtifacts = saved.OwnedArtifacts
			end
			prof.ChapterIndex = saved.ChapterIndex or prof.ChapterIndex
			prof.StepIndex = saved.StepIndex or prof.StepIndex
			prof.StepProgress = saved.StepProgress or prof.StepProgress
			prof.StoryCompleted = saved.StoryCompleted == true
		end
	end

	profiles[player] = prof
	liveSessions[player] = {
		CurrentMana = 100,
		TransformActive = false,
		TransformEndsAt = 0,
		TransformCooldownEndsAt = 0,
		IsSprinting = false,
		IsBlocking = false,
		BlockStartedAt = 0,
	}

	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	ls.Parent = player

	local lvl = Instance.new("IntValue")
	lvl.Name = "Nível"
	lvl.Value = prof.Level
	lvl.Parent = ls

	local rankVal = Instance.new("StringValue")
	rankVal.Name = "Patente"
	rankVal.Value = (Config.Ranks[prof.RankIndex] or Config.Ranks[1]).Name
	rankVal.Parent = ls

	local yul = Instance.new("IntValue")
	yul.Name = "Yul"
	yul.Value = prof.Yul
	yul.Parent = ls

	player.CharacterAdded:Connect(function(char)
		PlayerManager.ApplyCharacterStats(player, char)
	end)

	if player.Character then
		task.spawn(PlayerManager.ApplyCharacterStats, player, player.Character)
	end

	PlayerManager.SyncClient(player)
end

function PlayerManager.SavePlayer(player: Player)
	local prof = profiles[player]
	if not prof then
		return
	end
	if store then
		pcall(function()
			store:SetAsync("DL_User_" .. tostring(player.UserId), prof)
		end)
	end
	profiles[player] = nil
	liveSessions[player] = nil
end

return PlayerManager
