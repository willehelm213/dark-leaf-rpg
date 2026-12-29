--!strict
-- Dark Leaf: Sea of Clover — PlayerManager (Blox Fruits Progression + Real 3D Asset Loadout)
-- • Nível 1 -> 700, 4 Atributos (Melee, Defense, Sword, Grimoire), Yul, Giros, Spawn Island
-- • Maestria Individual (1 -> 300) por Estilo de Luta, Grimório e Espada (destrava Z, F, X, C, V)
-- • Hotbar 4 Slots: [1] Estilo de Luta, [2] Grimório, [3] Espada, [4] Vassoura Mágica 3D
-- • Conecta Meshes 3D reais da Creator Store / IA (VFXSwordPack, DemonSlayerGreatsword, MagicGrimoireBook,
--   SpiritWings, DemonWing, MagicBroomMesh e Auras completas de VFXPack1) via WeldConstraint (compatível com AnimationConstraint!)

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("DarkLeafShared"):WaitForChild("DarkLeafConfig"))

local PlayerManager = {}

export type StatBlock = {
	Melee: number,
	Defense: number,
	Sword: number,
	Grimoire: number,
}

export type MasteryTrack = {
	Level: number,
	XP: number,
}

export type PlayerProfile = {
	Level: number,
	XP: number,
	Yul: number,
	Spins: number,
	StatPoints: number,
	Stats: StatBlock,
	HomeRegion: string,
	StoryChapter: number,
	HasPickedStarter: boolean,

	EquippedStyle: string,
	OwnedStyles: { [string]: boolean },
	GrimoireId: string?,
	UnlockedGrimoires: { [string]: boolean },
	EquippedSword: string,
	OwnedSwords: { [string]: boolean },
	EquippedAccessory: string?,
	OwnedAccessories: { [string]: boolean },

	Mastery: { [string]: MasteryTrack },
	HasManaSkin: boolean,
	HasKiSensing: boolean,
	HasManaStep: boolean,

	ActiveQuestId: string?,
	QuestProgress: number,
}

export type LiveSession = {
	ActiveSlot: number, -- 1 = Estilo, 2 = Grimório, 3 = Espada, 4 = Vassoura
	CurrentEnergy: number,
	ManaSkinActive: boolean,
	KiActive: boolean,
	KiDodgesLeft: number,
	LastKiRechargeAt: number,
	TransformActive: boolean,
	TransformEndsAt: number,
	TransformCooldownEndsAt: number,
	FlightActive: boolean,
	IsSprinting: boolean,
	ComboCount: number,
	LastM1Time: number,
}

local store: DataStore? = nil
pcall(function()
	store = DataStoreService:GetDataStore("DarkLeaf_CloverContinent_v1")
end)

local profiles: { [Player]: PlayerProfile } = {}
local liveSessions: { [Player]: LiveSession } = {}

local stateRemote: RemoteEvent? = nil
local notifyRemote: RemoteEvent? = nil
local vfxRemote: RemoteEvent? = nil

local function defaultProfile(): PlayerProfile
	return {
		Level = 1,
		XP = 0,
		Yul = Config.StartingYul,
		Spins = Config.StartingSpins,
		StatPoints = 3,
		Stats = {
			Melee = 1,
			Defense = 1,
			Sword = 1,
			Grimoire = 1,
		},
		HomeRegion = "HageVillage",
		StoryChapter = 1,
		HasPickedStarter = false,

		EquippedStyle = "hage_brawl",
		OwnedStyles = { hage_brawl = true },
		GrimoireId = nil,
		UnlockedGrimoires = {},
		EquippedSword = "rusty_blade",
		OwnedSwords = { rusty_blade = true },
		EquippedAccessory = nil,
		OwnedAccessories = {},

		Mastery = {
			["Style_hage_brawl"] = { Level = 1, XP = 0 },
			["Sword_rusty_blade"] = { Level = 1, XP = 0 },
		},
		HasManaSkin = false,
		HasKiSensing = false,
		HasManaStep = false,

		ActiveQuestId = nil,
		QuestProgress = 0,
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
		notifyRemote:FireClient(player, msg, color or Color3.fromRGB(255, 220, 85))
	end
end

function PlayerManager.GetMastery(prof: PlayerProfile, category: string, itemId: string): MasteryTrack
	local key = category .. "_" .. itemId
	if not prof.Mastery[key] then
		prof.Mastery[key] = { Level = 1, XP = 0 }
	end
	return prof.Mastery[key]
end

function PlayerManager.GetActiveItemInfo(prof: PlayerProfile, slot: number): (string, string, number)
	if slot == 1 then
		local tr = PlayerManager.GetMastery(prof, "Style", prof.EquippedStyle)
		return "Style", prof.EquippedStyle, tr.Level
	elseif slot == 2 and prof.GrimoireId then
		local tr = PlayerManager.GetMastery(prof, "Grimoire", prof.GrimoireId)
		return "Grimoire", prof.GrimoireId, tr.Level
	elseif slot == 3 then
		local tr = PlayerManager.GetMastery(prof, "Sword", prof.EquippedSword)
		return "Sword", prof.EquippedSword, tr.Level
	end
	return "Broom", "magic_broom", 1
end

-- =========================================================
-- ESCALONAMENTO DE PODER ESTILO BLOX FRUITS (Nv. 1 -> 700)
-- =========================================================
function PlayerManager.ComputeStats(player: Player)
	local prof = profiles[player]
	local live = liveSessions[player]
	if not prof then
		return {
			MaxHP = 150,
			MaxEnergy = 120,
			EnergyRegen = 14,
			MeleePower = 18,
			SwordPower = 18,
			GrimoirePower = 18,
			CritChance = 0.12,
			CritMult = 1.60,
			CooldownMult = 1.0,
			DefenseMult = 1.0,
			LifeSteal = 0,
			WalkSpeed = 19,
			AirJumps = 2,
		}
	end

	local s = prof.Stats
	local acc = if prof.EquippedAccessory then Config.Accessories[prof.EquippedAccessory] else nil
	local grim = if prof.GrimoireId then Config.Grimoires[prof.GrimoireId] else nil

	local bonusHP = if acc then acc.BonusHP else 0
	local meleeMult = 1.0 + (if acc then acc.MeleeMult else 0)
	local swordMult = 1.0 + (if acc then acc.SwordMult else 0)
	local grimMult = 1.0 + (if acc then acc.GrimoireMult else 0)
	local cdr = if acc then acc.CooldownReduction else 0
	local lifeSteal = if acc then acc.LifeSteal else 0
	local accSpeed = if acc then acc.SpeedBonus else 0

	local manaSkinMult = if (live and live.ManaSkinActive) then (1.0 + Config.UniversalAbilities.ManaSkin.DamageBonus) else 1.0
	local transformMult = if (live and live.TransformActive and grim) then grim.TransformDamageMult else 1.0
	local transformSpeed = if (live and live.TransformActive and grim) then grim.TransformSpeedBonus else 0

	if live and live.TransformActive and prof.GrimoireId == "AntiMagic5Leaf" then
		lifeSteal += 0.10
	end

	local maxHP = math.floor(135 + prof.Level * 12 + s.Defense * 22 + bonusHP)
	local maxEnergy = math.floor(110 + prof.Level * 5 + s.Melee * 14 + s.Grimoire * 8)
	local energyRegen = math.floor(12 + s.Melee * 0.8 + prof.Level * 0.25)
	if prof.GrimoireId == "AntiMagic5Leaf" then
		energyRegen = math.floor(energyRegen * 1.55)
	end

	local meleePower = math.floor((14 + s.Melee * 4.2 + prof.Level * 1.1) * meleeMult * manaSkinMult * transformMult)
	local swordPower = math.floor((14 + s.Sword * 4.4 + prof.Level * 1.1) * swordMult * manaSkinMult * transformMult)
	local grimPower = math.floor((14 + s.Grimoire * 4.6 + prof.Level * 1.1) * grimMult * manaSkinMult * transformMult)

	local critChance = 0.12 + (if (live and live.KiActive) then Config.UniversalAbilities.KiSensing.CritBonus else 0)
	local defReduction = math.clamp(s.Defense * 0.0006, 0, 0.35)
	if live and live.ManaSkinActive then
		defReduction = math.clamp(defReduction + Config.UniversalAbilities.ManaSkin.DefenseBonus, 0, 0.60)
	end
	if prof.GrimoireId == "AntiMagic5Leaf" then
		defReduction = math.clamp(defReduction + 0.15, 0, 0.68)
	end

	local sprintBonus = if (live and live.IsSprinting) then 10 else 0
	local walkSpeed = 19 + accSpeed + transformSpeed + sprintBonus
	local airJumps = if prof.HasManaStep
		then Config.UniversalAbilities.ManaStep.UpgradedAirJumps
		else Config.UniversalAbilities.ManaStep.BaseAirJumps

	return {
		MaxHP = maxHP,
		MaxEnergy = maxEnergy,
		EnergyRegen = energyRegen,
		MeleePower = meleePower,
		SwordPower = swordPower,
		GrimoirePower = grimPower,
		CritChance = critChance,
		CritMult = 1.65,
		CooldownMult = math.clamp(1.0 - cdr, 0.65, 1.0),
		DefenseMult = 1.0 - defReduction,
		LifeSteal = lifeSteal,
		WalkSpeed = walkSpeed,
		AirJumps = airJumps,
	}
end

-- =========================================================
-- CONEXÃO DE ASSETS 3D REAIS NO AVATAR (WeldConstraint — R15 AnimationConstraint Safe!)
-- =========================================================
local function getAssetsRoot(): Folder?
	return ReplicatedStorage:FindFirstChild("DarkLeafAssets") :: Folder?
end

local function weldTemplateToLimb(
	template: Instance?,
	limb: BasePart,
	offsetCF: CFrame,
	scaleFactor: number?,
	tintColor: Color3?,
	container: Instance
): Instance?
	if not template then
		return nil
	end
	local clone = template:Clone()
	for _, d in ipairs(clone:GetDescendants()) do
		if d:IsA("LuaSourceContainer") then
			d:Destroy()
		end
	end

	if clone:IsA("Accessory") then
		local h = clone:FindFirstChild("Handle")
		if h and h:IsA("BasePart") then
			local m = Instance.new("Model")
			m.Name = clone.Name
			h.Parent = m
			clone:Destroy()
			clone = m
		else
			clone:Destroy()
			return nil
		end
	elseif clone:IsA("BasePart") then
		local m = Instance.new("Model")
		m.Name = clone.Name
		clone.Parent = m
		clone = m
	end

	if not clone:IsA("Model") then
		clone:Destroy()
		return nil
	end

	if scaleFactor and math.abs(scaleFactor - 1) > 0.01 then
		pcall(function()
			clone:ScaleTo(clone:GetScale() * scaleFactor)
		end)
	end

	clone:PivotTo(limb.CFrame * offsetCF)
	clone.Parent = container

	for _, d in ipairs(clone:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = false
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Massless = true
			if tintColor then
				d.Color = tintColor
			end
			local wc = Instance.new("WeldConstraint")
			wc.Part0 = limb
			wc.Part1 = d
			wc.Parent = d
		elseif d:IsA("ParticleEmitter") and tintColor then
			d.Color = ColorSequence.new(tintColor)
		end
	end
	return clone
end

local function attachAuraParticles(auraTemplate: Instance?, root: BasePart, tintColor: Color3?, container: Instance)
	if not auraTemplate then
		return
	end
	local holder = Instance.new("Part")
	holder.Name = "TransformationAuraCore"
	holder.Size = Vector3.new(1, 1, 1)
	holder.Transparency = 1
	holder.Anchored = false
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Massless = true
	holder.CFrame = root.CFrame
	holder.Parent = container

	local wc = Instance.new("WeldConstraint")
	wc.Part0 = root
	wc.Part1 = holder
	wc.Parent = holder

	for _, d in ipairs(auraTemplate:GetDescendants()) do
		if d:IsA("ParticleEmitter") then
			local pe = d:Clone()
			pe.Enabled = true
			if tintColor then
				pe.Color = ColorSequence.new(tintColor)
			end
			pe.Parent = holder
		elseif d:IsA("Attachment") then
			local att = d:Clone()
			for _, sub in ipairs(att:GetDescendants()) do
				if sub:IsA("ParticleEmitter") then
					sub.Enabled = true
					if tintColor then
						sub.Color = ColorSequence.new(tintColor)
					end
				end
			end
			att.Parent = holder
		end
	end

	local pl = Instance.new("PointLight")
	pl.Color = tintColor or Color3.fromRGB(255, 200, 90)
	pl.Range = 22
	pl.Brightness = 2.0
	pl.Parent = holder
end

function PlayerManager.RefreshCharacterVisuals(player: Player)
	local prof = profiles[player]
	local live = liveSessions[player]
	local char = player.Character
	if not prof or not live or not char then
		return
	end

	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local rightHand = (char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm") or root) :: BasePart?
	local upperTorso = (char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso") or root) :: BasePart?
	if not root or not rightHand or not upperTorso then
		return
	end

	local oldGear = char:FindFirstChild("DarkLeafVisualGear")
	if oldGear then
		oldGear:Destroy()
	end
	local oldHl = char:FindFirstChild("DarkLeafBodyAura")
	if oldHl then
		oldHl:Destroy()
	end

	local gear = Instance.new("Folder")
	gear.Name = "DarkLeafVisualGear"
	gear.Parent = char

	local assets = getAssetsRoot()
	local vfxSwordsFolder = assets and assets:FindFirstChild("VFX") and assets.VFX:FindFirstChild("VFXSwordPack")
		and assets.VFX.VFXSwordPack:FindFirstChild("Sword")
	local weaponsFolder = assets and assets:FindFirstChild("Weapons")
	local booksFolder = assets and assets:FindFirstChild("Books")
	local wingsFolder = assets and assets:FindFirstChild("Wings")
	local propsFolder = assets and assets:FindFirstChild("Props")
	local aurasFolder = assets and assets:FindFirstChild("VFX") and assets.VFX:FindFirstChild("VFXPack1")
		and assets.VFX.VFXPack1:FindFirstChild("Auras", true)

	local grim = if prof.GrimoireId then Config.Grimoires[prof.GrimoireId] else nil

	-- 1. Grimório 3D Real Flutuando Aberto ao lado do Jogador!
	if grim and booksFolder then
		local bookModel = booksFolder:FindFirstChild("MagicGrimoireBook")
		local scale = if grim.Coverless then 1.15 else 0.78
		local placedBook = weldTemplateToLimb(
			bookModel,
			root,
			CFrame.new(2.55, 1.35, -1.05) * CFrame.Angles(math.rad(-22), math.rad(-28), math.rad(8)),
			scale,
			nil,
			gear
		)
		if placedBook then
			local bhl = Instance.new("Highlight")
			bhl.FillColor = grim.PrimaryColor
			bhl.FillTransparency = 0.78
			bhl.OutlineColor = grim.PrimaryColor
			bhl.OutlineTransparency = 0.15
			bhl.Parent = placedBook
		end
	end

	-- 2. Arma 3D / Vassoura 3D de acordo com o Slot Ativo [1, 2, 3, 4]
	if live.ActiveSlot == 3 then
		local swordAssetName = Config.SwordAssetMap[prof.EquippedSword] or "Iron_Sword"
		local swordTemplate = vfxSwordsFolder and vfxSwordsFolder:FindFirstChild(swordAssetName)
		weldTemplateToLimb(
			swordTemplate,
			rightHand,
			CFrame.new(0, -0.15, -1.65) * CFrame.Angles(math.rad(-90), 0, 0),
			0.95,
			nil,
			gear
		)
	elseif live.ActiveSlot == 2 and prof.GrimoireId == "AntiMagic5Leaf" then
		-- Espada Matadora de Demônios (Demon-Slayer 3D Real!)
		local demonSlayer = weaponsFolder and weaponsFolder:FindFirstChild("DemonSlayerGreatsword")
		weldTemplateToLimb(
			demonSlayer,
			rightHand,
			CFrame.new(0, -0.1, -2.4) * CFrame.Angles(math.rad(-90), math.rad(90), 0),
			1.05,
			nil,
			gear
		)
	elseif live.ActiveSlot == 2 and prof.GrimoireId == "Darkness" then
		-- Katana Sombria do Yami com Cursed Energy Smoke!
		local darkKatana = vfxSwordsFolder and vfxSwordsFolder:FindFirstChild("Katana_Of_Deflection")
		weldTemplateToLimb(
			darkKatana,
			rightHand,
			CFrame.new(0, -0.15, -1.75) * CFrame.Angles(math.rad(-90), 0, 0),
			0.95,
			nil,
			gear
		)
	elseif live.ActiveSlot == 4 or (live.FlightActive and live.ActiveSlot ~= 2) then
		-- Vassoura Mágica 3D Real sob os pés do jogador!
		local broom = propsFolder and propsFolder:FindFirstChild("MagicBroomMesh")
		weldTemplateToLimb(
			broom,
			root,
			CFrame.new(0, -2.35, 0.2),
			2.45,
			nil,
			gear
		)
	end

	-- 3. Transformações Fieis ao Anime [V]: Asas 3D Reais + Auras de Partículas VFXPack1!
	if live.TransformActive and grim then
		local spiritWings = wingsFolder and wingsFolder:FindFirstChild("SpiritWings")
		local demonWing = wingsFolder and wingsFolder:FindFirstChild("DemonWing")

		if grim.Id == "AntiMagic5Leaf" then
			-- BLACK ASTA (Devil Union): Asa Demoníaca 3D Negra/Carmesim + Aura Flamejante Sombria!
			weldTemplateToLimb(
				demonWing or spiritWings,
				upperTorso,
				CFrame.new(1.35, 0.55, 0.85) * CFrame.Angles(0, math.rad(-25), math.rad(-12)),
				1.25,
				Color3.fromRGB(22, 12, 20),
				gear
			)
			attachAuraParticles(aurasFolder and aurasFolder:FindFirstChild("Fire-Aura-01"), root, Color3.fromRGB(225, 22, 50), gear)
		elseif grim.Id == "Wind4Leaf" then
			-- YUNO SPIRIT DIVE: Asa Espiritual 3D Esmeralda + Aura de Mana de Sylph!
			weldTemplateToLimb(
				spiritWings,
				upperTorso,
				CFrame.new(0, 0.65, 0.9),
				1.15,
				Color3.fromRGB(70, 250, 155),
				gear
			)
			attachAuraParticles(aurasFolder and aurasFolder:FindFirstChild("RNG-Aura-01"), root, Color3.fromRGB(70, 250, 155), gear)
		elseif grim.Id == "Water" then
			-- NOELLE VALKYRIE DRESS: Asas Aquáticas 3D + Aura de Água!
			weldTemplateToLimb(
				spiritWings,
				upperTorso,
				CFrame.new(0, 0.65, 0.9),
				1.1,
				Color3.fromRGB(65, 175, 255),
				gear
			)
			attachAuraParticles(aurasFolder and aurasFolder:FindFirstChild("Water-Aura-01"), root, Color3.fromRGB(75, 185, 255), gear)
		elseif grim.Id == "Fire" then
			-- ESPÍRITO DA SALAMANDRA: Asas Dracônicas de Fogo + Fire-Aura-01!
			weldTemplateToLimb(
				spiritWings,
				upperTorso,
				CFrame.new(0, 0.65, 0.9),
				1.2,
				Color3.fromRGB(255, 110, 30),
				gear
			)
			attachAuraParticles(aurasFolder and aurasFolder:FindFirstChild("Fire-Aura-01"), root, Color3.fromRGB(255, 115, 35), gear)
		else
			-- Ceranos (Relâmpago) / Zona de Mana (Trevas) / Chrono Anastasis (Tempo)
			attachAuraParticles(aurasFolder and aurasFolder:FindFirstChild("RNG-Aura-03"), root, grim.PrimaryColor, gear)
		end

		local tfHl = Instance.new("Highlight")
		tfHl.Name = "DarkLeafBodyAura"
		tfHl.FillColor = grim.PrimaryColor
		tfHl.FillTransparency = if grim.Id == "AntiMagic5Leaf" then 0.58 else 0.72
		tfHl.OutlineColor = grim.PrimaryColor
		tfHl.OutlineTransparency = 0.05
		tfHl.Parent = char
	elseif live.ManaSkinActive then
		-- Mana Skin [J] (Buso Haki): contorno energético de mana condensada!
		local msHl = Instance.new("Highlight")
		msHl.Name = "DarkLeafBodyAura"
		msHl.FillColor = if grim then grim.PrimaryColor else Color3.fromRGB(95, 215, 255)
		msHl.FillTransparency = 0.86
		msHl.OutlineColor = if grim then grim.PrimaryColor else Color3.fromRGB(95, 215, 255)
		msHl.OutlineTransparency = 0.15
		msHl.Parent = char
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

function PlayerManager.SyncQuickAttributes(player: Player, maxEnergy: number, airJumps: number)
	local live = liveSessions[player]
	local prof = profiles[player]
	if live and prof then
		player:SetAttribute("CurrentEnergy", math.floor(live.CurrentEnergy))
		player:SetAttribute("MaxEnergy", maxEnergy)
		player:SetAttribute("ActiveSlot", live.ActiveSlot)
		player:SetAttribute("TransformActive", live.TransformActive)
		player:SetAttribute("ManaSkinActive", live.ManaSkinActive)
		player:SetAttribute("KiActive", live.KiActive)
		player:SetAttribute("KiDodgesLeft", live.KiDodgesLeft)
		player:SetAttribute("FlightActive", live.FlightActive)
		player:SetAttribute("AirJumps", airJumps)
	end
end

function PlayerManager.SyncClient(player: Player)
	local prof = profiles[player]
	local live = liveSessions[player]
	if not prof or not live then
		return
	end

	local comp = PlayerManager.ComputeStats(player)

	local ls = player:FindFirstChild("leaderstats")
	if ls then
		local lvl = ls:FindFirstChild("Nível") :: IntValue?
		local yul = ls:FindFirstChild("Yul") :: IntValue?
		local grimVal = ls:FindFirstChild("Grimório") :: StringValue?
		if lvl then lvl.Value = prof.Level end
		if yul then yul.Value = prof.Yul end
		if grimVal then
			local g = if prof.GrimoireId then Config.Grimoires[prof.GrimoireId] else nil
			grimVal.Value = if g then g.Name:gsub("Grimório de ", ""):gsub("Grimório do ", "") else "Nenhum"
		end
	end

	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health > 0 then
		local ratio = hum.Health / math.max(1, hum.MaxHealth)
		hum.MaxHealth = comp.MaxHP
		hum.Health = math.clamp(math.floor(comp.MaxHP * ratio), 1, comp.MaxHP)
		hum.WalkSpeed = comp.WalkSpeed
	end

	PlayerManager.SyncQuickAttributes(player, comp.MaxEnergy, comp.AirJumps)

	local cat, activeId, mastLvl = PlayerManager.GetActiveItemInfo(prof, live.ActiveSlot)
	local mastTrack = if cat ~= "Broom" then PlayerManager.GetMastery(prof, cat, activeId) else { Level = 1, XP = 0 }

	if stateRemote then
		stateRemote:FireClient(player, {
			Level = prof.Level,
			XP = prof.XP,
			MaxXP = Config.GetMaxXP(prof.Level),
			Yul = prof.Yul,
			Spins = prof.Spins,
			StatPoints = prof.StatPoints,
			Stats = prof.Stats,
			HomeRegion = prof.HomeRegion,
			StoryChapter = prof.StoryChapter,
			HasPickedStarter = prof.HasPickedStarter,

			ActiveSlot = live.ActiveSlot,
			ActiveCategory = cat,
			ActiveItemId = activeId,
			ActiveMasteryLevel = mastLvl,
			ActiveMasteryXP = mastTrack.XP,
			ActiveMasteryMaxXP = Config.GetMaxMasteryXP(mastLvl),

			EquippedStyle = prof.EquippedStyle,
			OwnedStyles = prof.OwnedStyles,
			GrimoireId = prof.GrimoireId,
			UnlockedGrimoires = prof.UnlockedGrimoires,
			EquippedSword = prof.EquippedSword,
			OwnedSwords = prof.OwnedSwords,
			EquippedAccessory = prof.EquippedAccessory,
			OwnedAccessories = prof.OwnedAccessories,

			Mastery = prof.Mastery,
			HasManaSkin = prof.HasManaSkin,
			HasKiSensing = prof.HasKiSensing,
			HasManaStep = prof.HasManaStep,

			ActiveQuestId = prof.ActiveQuestId,
			QuestProgress = prof.QuestProgress,
			Computed = comp,
		})
	end
end

-- =========================================================
-- RECOMPENSAS DE COMBATE, MAESTRIA E QUESTS REPETÍVEIS
-- =========================================================
function PlayerManager.GrantCombatRewards(
	player: Player,
	yul: number,
	xp: number,
	masteryXP: number,
	enemyId: string?,
	usedSlot: number?
)
	local prof = profiles[player]
	local live = liveSessions[player]
	if not prof or not live then
		return
	end

	prof.Yul += yul
	prof.XP += xp

	-- Evolui Nível do Personagem (1 -> 700)
	local leveledUp = false
	while prof.Level < Config.MaxLevel and prof.XP >= Config.GetMaxXP(prof.Level) do
		prof.XP -= Config.GetMaxXP(prof.Level)
		prof.Level += 1
		prof.StatPoints += Config.PointsPerLevel
		leveledUp = true
	end

	if leveledUp then
		local comp = PlayerManager.ComputeStats(player)
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hum then
			hum.MaxHealth = comp.MaxHP
			hum.Health = comp.MaxHP
		end
		live.CurrentEnergy = comp.MaxEnergy
		if root and vfxRemote then
			vfxRemote:FireAllClients("LevelUp", root.Position)
		end
		PlayerManager.Notify(
			player,
			string.format("⬆ NÍVEL %d! (+%d Pontos de Atributo!)", prof.Level, Config.PointsPerLevel),
			Color3.fromRGB(255, 220, 65)
		)
	end

	-- Evolui MAESTRIA da Arma / Grimório / Estilo usado! (1 -> 300)
	if masteryXP > 0 then
		local slot = usedSlot or live.ActiveSlot
		local cat, itemId, _ = PlayerManager.GetActiveItemInfo(prof, slot)
		if cat ~= "Broom" then
			local track = PlayerManager.GetMastery(prof, cat, itemId)
			local oldMast = track.Level
			track.XP += masteryXP
			while track.Level < Config.MaxMastery and track.XP >= Config.GetMaxMasteryXP(track.Level) do
				track.XP -= Config.GetMaxMasteryXP(track.Level)
				track.Level += 1
			end
			if track.Level > oldMast then
				PlayerManager.Notify(
					player,
					string.format("✦ MAESTRIA Nv. %d alcançada! Verifique novas habilidades!", track.Level),
					Color3.fromRGB(110, 240, 255)
				)
			end
		end
	end

	-- Progresso do Modo História (8 Capítulos Canônicos!)
	if enemyId then
		local ch = Config.StoryChapters[prof.StoryChapter]
		if ch and ch.Type == "Kill" and ch.Target == enemyId then
			PlayerManager.AdvanceStoryChapter(player)
			return
		end
	end

	-- Progresso de Contrato Opcional dos Cavaleiros Mágicos
	if enemyId and prof.ActiveQuestId then
		local q = Config.QuestsById[prof.ActiveQuestId]
		if q and q.TargetEnemy == enemyId then
			prof.QuestProgress += 1
			if prof.QuestProgress >= q.Required then
				prof.ActiveQuestId = nil
				prof.QuestProgress = 0
				-- Bônus generoso da Quest!
				PlayerManager.Notify(
					player,
					string.format("★ MISSÃO '%s' CONCLUÍDA! +%d Yul | +%d XP!", q.Title, q.RewardYul, q.RewardXP),
					Color3.fromRGB(110, 255, 145)
				)
				PlayerManager.GrantCombatRewards(player, q.RewardYul, q.RewardXP, 0, nil, nil)
				return
			end
		end
	end

	PlayerManager.SyncClient(player)
end

-- =========================================================
-- CICLO DE VIDA & REGENERAÇÃO
-- =========================================================
function PlayerManager.Init(remotes: Folder)
	stateRemote = remotes:WaitForChild("StateSync") :: RemoteEvent
	notifyRemote = remotes:WaitForChild("Notification") :: RemoteEvent
	vfxRemote = remotes:WaitForChild("SpellVFX") :: RemoteEvent

	task.spawn(function()
		while true do
			task.wait(0.5)
			local now = os.clock()
			for _, player in ipairs(Players:GetPlayers()) do
				local prof = profiles[player]
				local live = liveSessions[player]
				if prof and live then
					if live.TransformActive and now >= live.TransformEndsAt then
						live.TransformActive = false
						PlayerManager.RefreshCharacterVisuals(player)
						PlayerManager.RefreshMovementSpeed(player)
						PlayerManager.Notify(player, "Sua transformação encerrou.", Color3.fromRGB(200, 205, 220))
					end

					-- Recarrega esquivas do Sentido de Ki [H]
					if prof.HasKiSensing and live.KiDodgesLeft < Config.UniversalAbilities.KiSensing.MaxDodges then
						if (now - live.LastKiRechargeAt) >= Config.UniversalAbilities.KiSensing.DodgeRechargeSec then
							live.KiDodgesLeft += 1
							live.LastKiRechargeAt = now
						end
					end

					local comp = PlayerManager.ComputeStats(player)
					if live.CurrentEnergy < comp.MaxEnergy then
						live.CurrentEnergy = math.min(comp.MaxEnergy, live.CurrentEnergy + comp.EnergyRegen * 0.5)
					end

					local char = player.Character
					local hum = char and char:FindFirstChildOfClass("Humanoid")
					if hum and hum.Health > 0 and hum.Health < hum.MaxHealth then
						hum.Health = math.min(hum.MaxHealth, hum.Health + math.max(2, math.floor(comp.MaxHP * 0.014)))
					end

					PlayerManager.SyncQuickAttributes(player, comp.MaxEnergy, comp.AirJumps)
				end
			end
		end
	end)
end

local function spawnOnHomeRegion(player: Player, char: Model)
	local prof = profiles[player]
	if not prof then
		return
	end
	for _, reg in ipairs(Config.Regions) do
		if reg.Id == prof.HomeRegion then
			local root = char:WaitForChild("HumanoidRootPart", 5) :: BasePart?
			if root then
				task.defer(function()
					root.CFrame = CFrame.new(reg.SpawnPos + Vector3.new(0, 3, 0))
				end)
			end
			break
		end
	end
end

function PlayerManager.AdvanceStoryChapter(player: Player)
	local prof = profiles[player]
	if not prof then
		return
	end
	local ch = Config.StoryChapters[prof.StoryChapter]
	if not ch then
		return
	end
	prof.StoryChapter += 1
	if ch.RewardSpins and ch.RewardSpins > 0 then
		prof.Spins += ch.RewardSpins
	end
	PlayerManager.Notify(
		player,
		string.format("★ %s CONCLUÍDO! +%d Yul | +%d XP%s", ch.Title, ch.RewardYul, ch.RewardXP, if ch.RewardSpins > 0 then (" | +" .. tostring(ch.RewardSpins) .. " Giro!") else ""),
		Color3.fromRGB(255, 220, 70)
	)
	PlayerManager.GrantCombatRewards(player, ch.RewardYul, ch.RewardXP, 0, nil, nil)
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
		live.CurrentEnergy = comp.MaxEnergy
		live.TransformActive = false
		live.FlightActive = false
		live.KiDodgesLeft = Config.UniversalAbilities.KiSensing.MaxDodges
	end
	spawnOnHomeRegion(player, char)
	task.defer(function()
		PlayerManager.RefreshCharacterVisuals(player)
		PlayerManager.SyncClient(player)
	end)
end

function PlayerManager.LoadPlayer(player: Player)
	local prof = defaultProfile()
	if store then
		local ok, saved = pcall(function()
			return store:GetAsync("DL_SeaUser_" .. tostring(player.UserId))
		end)
		if ok and type(saved) == "table" then
			prof.Level = saved.Level or prof.Level
			prof.XP = saved.XP or prof.XP
			prof.Yul = saved.Yul or prof.Yul
			prof.Spins = saved.Spins or prof.Spins
			prof.StatPoints = saved.StatPoints or prof.StatPoints
			if type(saved.Stats) == "table" then
				prof.Stats.Melee = saved.Stats.Melee or 1
				prof.Stats.Defense = saved.Stats.Defense or 1
				prof.Stats.Sword = saved.Stats.Sword or 1
				prof.Stats.Grimoire = saved.Stats.Grimoire or 1
			end
			prof.HomeRegion = saved.HomeRegion or prof.HomeRegion
			prof.StoryChapter = saved.StoryChapter or prof.StoryChapter
			prof.HasPickedStarter = saved.HasPickedStarter == true
			prof.EquippedStyle = saved.EquippedStyle or prof.EquippedStyle
			if type(saved.OwnedStyles) == "table" then prof.OwnedStyles = saved.OwnedStyles end
			if saved.GrimoireId and Config.Grimoires[saved.GrimoireId] then
				prof.GrimoireId = saved.GrimoireId
			end
			if type(saved.UnlockedGrimoires) == "table" then prof.UnlockedGrimoires = saved.UnlockedGrimoires end
			prof.EquippedSword = saved.EquippedSword or prof.EquippedSword
			if type(saved.OwnedSwords) == "table" then prof.OwnedSwords = saved.OwnedSwords end
			prof.EquippedAccessory = saved.EquippedAccessory
			if type(saved.OwnedAccessories) == "table" then prof.OwnedAccessories = saved.OwnedAccessories end
			if type(saved.Mastery) == "table" then prof.Mastery = saved.Mastery end
			prof.HasManaSkin = saved.HasManaSkin == true
			prof.HasKiSensing = saved.HasKiSensing == true
			prof.HasManaStep = saved.HasManaStep == true
			prof.ActiveQuestId = saved.ActiveQuestId
			prof.QuestProgress = saved.QuestProgress or 0
		end
	end

	profiles[player] = prof
	liveSessions[player] = {
		ActiveSlot = if prof.GrimoireId then 2 else 3,
		CurrentEnergy = 120,
		ManaSkinActive = false,
		KiActive = false,
		KiDodgesLeft = Config.UniversalAbilities.KiSensing.MaxDodges,
		LastKiRechargeAt = os.clock(),
		TransformActive = false,
		TransformEndsAt = 0,
		TransformCooldownEndsAt = 0,
		FlightActive = false,
		IsSprinting = false,
		ComboCount = 0,
		LastM1Time = 0,
	}

	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	ls.Parent = player

	local lvl = Instance.new("IntValue")
	lvl.Name = "Nível"
	lvl.Value = prof.Level
	lvl.Parent = ls

	local grimVal = Instance.new("StringValue")
	grimVal.Name = "Grimório"
	grimVal.Value = "Fogo"
	grimVal.Parent = ls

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
			store:SetAsync("DL_SeaUser_" .. tostring(player.UserId), prof)
		end)
	end
	profiles[player] = nil
	liveSessions[player] = nil
end

return PlayerManager
