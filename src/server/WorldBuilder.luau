--!strict
-- Dark Leaf — Continente Único do Reino de Clover (v5 — 100% Asset-Driven + Terreno Contínuo!)
-- Sem oceano/barcos de pirata: um continente inteiro e conectado do Reino de Clover, pronto para expandir
-- para os outros Reinos (Diamond, Heart e Spade) pelas fronteiras!
-- • Usa assets 3D reais em ReplicatedStorage.DarkLeafAssets:
--   MedievalHouse1/2, MedievalWell, FantasyTreesPack (12 árvores mágicas), LootChestMesh,
--   MagicGrimoireBook, DemonSkullMesh (IA 3D), NPCs R15 reais!
-- • Todas as regiões conectadas por estradas reais, rio com ponte e voo livre de Vassoura Mágica [F]/[4].

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Terrain = Workspace.Terrain

local Config = require(ReplicatedStorage:WaitForChild("DarkLeafShared"):WaitForChild("DarkLeafConfig"))

local WorldBuilder = {}

function WorldBuilder.IsInSafeZone(pos: Vector3): boolean
	for _, reg in ipairs(Config.Regions) do
		local dx = pos.X - reg.Center.X
		local dz = pos.Z - reg.Center.Z
		if (dx * dx + dz * dz) <= (reg.SafeRadius * reg.SafeRadius) then
			return true
		end
	end
	return false
end

-- =========================================================
-- SPAWNS DE INIMIGOS E CHEFES PELO CONTINENTE DE CLOVER
-- =========================================================
local ENEMY_SPAWNS: { [string]: { Vector3 } } = {
	-- REGIÃO 1: ESTRADA DE HAGE & CRÂNIO DO DEMÔNIO
	HageBandit = {
		Vector3.new(-28, 15, 315),
		Vector3.new(26, 15, 308),
		Vector3.new(-32, 15, 265),
		Vector3.new(30, 15, 258),
		Vector3.new(0, 15, 285),
	},
	GrimoireThief = {
		Vector3.new(62, 15, 345),
		Vector3.new(84, 15, 325),
		Vector3.new(72, 15, 295),
		Vector3.new(95, 15, 310),
	},
	Revchi = {
		Vector3.new(0, 16, 505),
	},

	-- REGIÃO 2: FLORESTA NEBULOSA & ALDEIA DE SAUSSY (LESTE)
	ManaBoar = {
		Vector3.new(315, 15, 65),
		Vector3.new(345, 15, 50),
		Vector3.new(330, 15, 25),
		Vector3.new(365, 15, 42),
	},
	IceCultist = {
		Vector3.new(395, 15, 165),
		Vector3.new(425, 15, 145),
		Vector3.new(435, 15, 185),
		Vector3.new(405, 15, 195),
	},
	HeathGrice = {
		Vector3.new(490, 16, 120),
	},

	-- REGIÃO 3: MASMORRA DE CRISTAL — FRONTEIRA DIAMOND (NORTE)
	DungeonGolem = {
		Vector3.new(-42, 15, -355),
		Vector3.new(42, 15, -355),
		Vector3.new(-48, 15, -395),
		Vector3.new(48, 15, -395),
	},
	DiamondMage = {
		Vector3.new(-36, 15, -445),
		Vector3.new(36, 15, -445),
		Vector3.new(-52, 15, -475),
		Vector3.new(52, 15, -475),
	},
	Mars = {
		Vector3.new(0, 16, -525),
	},

	-- REGIÃO 4: DISTRITO OESTE DA CAPITAL SOB CERCO
	CorpseKnight = {
		Vector3.new(-120, 15, -5),
		Vector3.new(-145, 15, -18),
		Vector3.new(-130, 15, -42),
		Vector3.new(-155, 15, -35),
	},
	RadesBoss = {
		Vector3.new(-165, 16, -60),
	},

	-- REGIÃO 5: SANTUÁRIO DE SEPHIRAH / OLHO DO SOL DA MEIA-NOITE (OESTE)
	MidnightFanatic = {
		Vector3.new(-395, 15, 45),
		Vector3.new(-425, 15, 20),
		Vector3.new(-440, 15, 55),
		Vector3.new(-410, 15, -15),
		Vector3.new(-455, 15, 10),
	},
	Vetto = {
		Vector3.new(-475, 16, 115),
	},
	Patri = {
		Vector3.new(-530, 18, -35),
	},

	-- REGIÃO 6: PALÁCIO DAS SOMBRAS (CIDADELA ELEVADA A NOROESTE — Y = 38)
	DarkDisciple = {
		Vector3.new(-335, 41, -335),
		Vector3.new(-365, 41, -325),
		Vector3.new(-330, 41, -375),
		Vector3.new(-380, 41, -365),
		Vector3.new(-365, 41, -395),
	},
	Zagred = {
		Vector3.new(-435, 43, -445),
	},
}

-- =========================================================
-- PALETA E HELPERS
-- =========================================================
local C = {
	Stone = Color3.fromRGB(232, 226, 210),
	StoneGrey = Color3.fromRGB(145, 142, 150),
	StoneDark = Color3.fromRGB(76, 74, 88),
	Gold = Color3.fromRGB(240, 195, 72),
	RoofBlue = Color3.fromRGB(48, 86, 154),
	Wood = Color3.fromRGB(116, 80, 52),
	WoodDark = Color3.fromRGB(68, 46, 34),
	Clover = Color3.fromRGB(38, 134, 80),
	Glow = Color3.fromRGB(255, 212, 120),
	Mana = Color3.fromRGB(110, 205, 255),
	Crimson = Color3.fromRGB(215, 32, 58),
}

local DECOR = { CanCollide = false, CanTouch = false, CanQuery = false }

local function part(props: { [string]: any }, parent: Instance): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do
		(p :: any)[k] = v
	end
	p.Parent = parent
	return p
end

local function block(cf: CFrame, size: Vector3, color: Color3, mat: Enum.Material, parent: Instance, extra: { [string]: any }?): Part
	local props: { [string]: any } = { CFrame = cf, Size = size, Color = color, Material = mat }
	if extra then
		for k, v in pairs(extra) do
			props[k] = v
		end
	end
	return part(props, parent)
end

local function cyl(pos: Vector3, r: number, h: number, color: Color3, mat: Enum.Material, parent: Instance, extra: { [string]: any }?): Part
	local props: { [string]: any } = {
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(h, r * 2, r * 2),
		CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)),
		Color = color,
		Material = mat,
	}
	if extra then
		for k, v in pairs(extra) do
			props[k] = v
		end
	end
	return part(props, parent)
end

local function addLight(p: BasePart, color: Color3, range: number, brightness: number)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness
	l.Shadows = false
	l.Parent = p
end

local function sanitizeAndAnchor(inst: Instance, keepCollide: boolean)
	for _, d in ipairs(inst:GetDescendants()) do
		if d:IsA("LuaSourceContainer") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = keepCollide
		end
	end
	if inst:IsA("BasePart") then
		inst.Anchored = true
		inst.CanCollide = keepCollide
	end
end

local function placeAssetOnGround(template: Instance?, groundPos: Vector3, yawDeg: number, scaleFactor: number?, parent: Instance, keepCollide: boolean?): Model?
	if not template then
		return nil
	end
	local clone = template:Clone()
	local m: Model
	if clone:IsA("Model") then
		m = clone
	else
		m = Instance.new("Model")
		m.Name = clone.Name
		clone.Parent = m
	end
	sanitizeAndAnchor(m, if keepCollide == nil then true else keepCollide)
	if scaleFactor and math.abs(scaleFactor - 1) > 0.01 then
		pcall(function()
			m:ScaleTo(m:GetScale() * scaleFactor)
		end)
	end
	m.Parent = parent
	local boxCF, boxSize = m:GetBoundingBox()
	local pivotCF = m:GetPivot()
	local bottomOffset = pivotCF.Position.Y - (boxCF.Position.Y - boxSize.Y * 0.5)
	m:PivotTo(CFrame.new(groundPos.X, groundPos.Y + bottomOffset - 0.15, groundPos.Z) * CFrame.Angles(0, math.rad(yawDeg), 0))
	return m
end

local function addLabel(adorn: BasePart, title: string, subtitle: string, accent: Color3, offsetY: number?, maxDist: number?)
	local gui = Instance.new("BillboardGui")
	gui.Name = "WorldLabel"
	gui.Size = UDim2.fromOffset(235, 60)
	gui.StudsOffset = Vector3.new(0, offsetY or 4.5, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = maxDist or 140
	gui.Parent = adorn

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(12, 14, 22)
	bg.BackgroundTransparency = 0.16
	bg.Parent = gui
	Instance.new("UICorner", bg).CornerRadius = UDim.new(0, 8)
	local st = Instance.new("UIStroke")
	st.Color = accent
	st.Thickness = 1.8
	st.Parent = bg

	local t = Instance.new("TextLabel")
	t.Size = UDim2.new(1, -10, 0.54, 0)
	t.Position = UDim2.fromOffset(5, 2)
	t.BackgroundTransparency = 1
	t.Text = title
	t.TextColor3 = accent
	t.Font = Enum.Font.GothamBold
	t.TextScaled = true
	t.Parent = bg

	local s = Instance.new("TextLabel")
	s.Size = UDim2.new(1, -10, 0.4, 0)
	s.Position = UDim2.new(0, 5, 0.56, 0)
	s.BackgroundTransparency = 1
	s.Text = subtitle
	s.TextColor3 = Color3.fromRGB(230, 235, 245)
	s.Font = Enum.Font.GothamBold
	s.TextScaled = true
	s.Parent = bg
end

local function buildRegionSkyBanner(center: Vector3, title: string, subText: string, accent: Color3, parent: Instance)
	local anchor = part({
		Name = "RegionBanner",
		Size = Vector3.new(1, 1, 1),
		Position = center + Vector3.new(0, 72, 0),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	}, parent)

	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(320, 70)
	gui.AlwaysOnTop = false
	gui.MaxDistance = 1200
	gui.Parent = anchor

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(10, 12, 20)
	bg.BackgroundTransparency = 0.22
	bg.Parent = gui
	Instance.new("UICorner", bg).CornerRadius = UDim.new(0, 10)
	local st = Instance.new("UIStroke")
	st.Color = accent
	st.Thickness = 2
	st.Parent = bg

	local t = Instance.new("TextLabel")
	t.Size = UDim2.new(1, -12, 0.56, 0)
	t.Position = UDim2.fromOffset(6, 3)
	t.BackgroundTransparency = 1
	t.Text = "♣ " .. title
	t.TextColor3 = accent
	t.Font = Enum.Font.GothamBlack
	t.TextScaled = true
	t.Parent = bg

	local s = Instance.new("TextLabel")
	s.Size = UDim2.new(1, -12, 0.36, 0)
	s.Position = UDim2.new(0, 6, 0.60, 0)
	s.BackgroundTransparency = 1
	s.Text = subText
	s.TextColor3 = Color3.fromRGB(240, 244, 255)
	s.Font = Enum.Font.GothamBold
	s.TextScaled = true
	s.Parent = bg
end

local function paintRoad(a: Vector3, b: Vector3, width: number, mat: Enum.Material)
	local dx = b.X - a.X
	local dz = b.Z - a.Z
	local len = math.sqrt(dx * dx + dz * dz)
	local yaw = math.atan2(dx, dz)
	local mid = Vector3.new((a.X + b.X) * 0.5, 9, (a.Z + b.Z) * 0.5)
	Terrain:FillBlock(CFrame.new(mid) * CFrame.Angles(0, yaw, 0), Vector3.new(width, 6, len), mat)
end

local function buildArenaRing(pos: Vector3, radius: number, col: Color3, isBoss: boolean, titleText: string?, parent: Instance)
	local ring = cyl(pos + Vector3.new(0, 0.14, 0), radius, 0.22, col, Enum.Material.Neon, parent, {
		Transparency = if isBoss then 0.42 else 0.72,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	})
	cyl(pos + Vector3.new(0, 0.18, 0), radius - 1.2, 0.24, Color3.fromRGB(30, 32, 44), Enum.Material.Slate, parent, {
		Transparency = 0.35,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	})
	if isBoss and titleText then
		addLabel(ring, titleText, "Arena de Chefe — Drops Raros!", col, 13, 180)
	end
end

-- =========================================================
-- BAÚS 3D REAIS (LootChestMesh)
-- =========================================================
local CHEST_TIERS = {
	Silver = { Name = "Baú de Prata", Trim = Color3.fromRGB(195, 210, 230), Yul = 450, XP = 140, Spins = 0 },
	Gold = { Name = "Baú Real de Ouro", Trim = Color3.fromRGB(255, 205, 65), Yul = 1400, XP = 450, Spins = 0 },
	Arcane = { Name = "Baú Arcano de Trevo", Trim = Color3.fromRGB(95, 235, 255), Yul = 3200, XP = 950, Spins = 1 },
}

local function createTreasureChest(chestId: string, tierKey: string, pos: Vector3, yawDeg: number, chestTemplate: Instance?, chestsFolder: Instance)
	local tier = (CHEST_TIERS :: any)[tierKey] or CHEST_TIERS.Silver
	local m = placeAssetOnGround(chestTemplate, pos, yawDeg, 1.05, chestsFolder, true)
	if not m then
		m = Instance.new("Model")
		block(CFrame.new(pos + Vector3.new(0, 1.2, 0)), Vector3.new(3.5, 2.4, 2.4), tier.Trim, Enum.Material.Metal, m)
		m.Parent = chestsFolder
	end
	m.Name = chestId
	m:SetAttribute("ChestTier", tierKey)
	m:SetAttribute("RewardYul", tier.Yul)
	m:SetAttribute("RewardXP", tier.XP)
	m:SetAttribute("RewardSpins", tier.Spins)
	m:SetAttribute("Available", true)

	local promptAdorn = (m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true)) :: BasePart
	m.PrimaryPart = promptAdorn

	local hl = Instance.new("Highlight")
	hl.Name = "ChestHighlight"
	hl.FillColor = tier.Trim
	hl.FillTransparency = 0.72
	hl.OutlineColor = tier.Trim
	hl.OutlineTransparency = 0.12
	hl.Parent = m

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "ChestPrompt"
	prompt.ObjectText = tier.Name
	prompt.ActionText = if tier.Spins > 0
		then string.format("Abrir (+%d Yul & +%d Giro!)", tier.Yul, tier.Spins)
		else string.format("Abrir (+%d Yul)", tier.Yul)
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.Parent = promptAdorn
end

-- =========================================================
-- NPCs R15 REAIS (Tecla [E] — deixa [F] livre para Voo!)
-- =========================================================
local r15BaseTemplate: Model? = nil
local function getR15Template(): Model?
	if r15BaseTemplate then
		return r15BaseTemplate
	end
	local ok, rig = pcall(function()
		local desc = Instance.new("HumanoidDescription")
		return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	end)
	if ok and rig then
		r15BaseTemplate = rig
	end
	return r15BaseTemplate
end

local function createR15NPC(
	npcId: string,
	displayName: string,
	roleText: string,
	pos: Vector3,
	lookAt: Vector3,
	outfitColor: Color3,
	cloakColor: Color3,
	hairColor: Color3,
	accentColor: Color3,
	actionText: string,
	bookTemplate: Instance?,
	parent: Instance
): ProximityPrompt
	local template = getR15Template()
	local model: Model
	local cf = CFrame.lookAt(pos + Vector3.new(0, 3.0, 0), Vector3.new(lookAt.X, pos.Y + 3.0, lookAt.Z))

	if template then
		model = template:Clone()
		model.Name = npcId
		local hum = model:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			hum.PlatformStand = true
		end
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = (d.Name == "UpperTorso" or d.Name == "HumanoidRootPart")
				if d.Name == "Head" or d.Name:find("Hand") then
					d.Color = Color3.fromRGB(240, 204, 172)
				elseif d.Name:find("UpperTorso") or d.Name:find("Arm") then
					d.Color = outfitColor
				elseif d.Name:find("LowerTorso") or d.Name:find("Leg") or d.Name:find("Foot") then
					d.Color = cloakColor
				end
			elseif d:IsA("LuaSourceContainer") then
				d:Destroy()
			end
		end
		model:PivotTo(cf)
		local head = model:FindFirstChild("Head") :: BasePart?
		if head then
			block(head.CFrame * CFrame.new(0, 0.52, 0.08), Vector3.new(1.45, 0.65, 1.45), hairColor, Enum.Material.SmoothPlastic, model, DECOR)
		end
		local ut = model:FindFirstChild("UpperTorso") :: BasePart?
		if ut then
			block(ut.CFrame * CFrame.new(0, 0.35, 0.15), Vector3.new(2.35, 1.45, 1.28), cloakColor, Enum.Material.Fabric, model, DECOR)
		end
	else
		model = Instance.new("Model")
		model.Name = npcId
		block(cf, Vector3.new(2, 5, 1), outfitColor, Enum.Material.SmoothPlastic, model, { Name = "Head" })
	end

	model.Parent = parent

	cyl(pos + Vector3.new(0, 0.14, 0), 3.6, 0.16, accentColor, Enum.Material.Neon, model, {
		Transparency = 0.42,
		CanCollide = false,
		CanQuery = false,
	})

	if bookTemplate then
		placeAssetOnGround(bookTemplate, pos + Vector3.new(2.2, 3.4, -1.0), 25, 0.72, model, false)
	end

	local hl = Instance.new("Highlight")
	hl.FillColor = accentColor
	hl.FillTransparency = 0.86
	hl.OutlineColor = accentColor
	hl.OutlineTransparency = 0.25
	hl.Parent = model

	local headPart = (model:FindFirstChild("Head") or model:FindFirstChildWhichIsA("BasePart")) :: BasePart
	addLabel(headPart, displayName, roleText, accentColor, 3.8, 175)

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "NPCPrompt"
	prompt.ActionText = actionText
	prompt.ObjectText = displayName
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 16
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.Parent = headPart

	return prompt
end

-- =========================================================
-- CONSTRUÇÃO DO CONTINENTE DO REINO DE CLOVER (v5)
-- =========================================================
function WorldBuilder.Build(forceRebuild: boolean?)
	Lighting.ClockTime = 14.8
	Lighting.Brightness = 2.4
	Lighting.Ambient = Color3.fromRGB(78, 86, 108)
	Lighting.OutdoorAmbient = Color3.fromRGB(132, 142, 168)
	Lighting.GlobalShadows = true

	local atmo = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
	atmo.Density = 0.20
	atmo.Offset = 0.18
	atmo.Color = Color3.fromRGB(190, 226, 255)
	atmo.Decay = Color3.fromRGB(115, 148, 195)
	atmo.Haze = 1.3
	atmo.Parent = Lighting

	local bloom = Lighting:FindFirstChildOfClass("BloomEffect") or Instance.new("BloomEffect")
	bloom.Intensity = 0.5
	bloom.Size = 24
	bloom.Threshold = 1.05
	bloom.Parent = Lighting

	local existing = Workspace:FindFirstChild("CloverKingdomWorld") :: Folder?
	if existing and not forceRebuild and existing:GetAttribute("WorldVersion") == 5 then
		local prompts: { [string]: ProximityPrompt } = {}
		local npcsFolder = existing:FindFirstChild("NPCs")
		if npcsFolder then
			for _, m in ipairs(npcsFolder:GetChildren()) do
				local pr = m:FindFirstChild("NPCPrompt", true) :: ProximityPrompt?
				if pr then
					prompts[m.Name] = pr
				end
			end
		end
		return {
			World = existing,
			Prompts = prompts,
			ChestsFolder = existing:FindFirstChild("TreasureChests") :: Folder?,
			EnemySpawns = ENEMY_SPAWNS,
		}
	end

	if existing then
		existing:Destroy()
	end
	for _, child in ipairs(Workspace:GetChildren()) do
		if child:IsA("BasePart") and (child.Name == "Baseplate" or child.Name == "SpawnLocation") then
			child:Destroy()
		end
	end

	local assets = ReplicatedStorage:FindFirstChild("DarkLeafAssets")
	local buildings = assets and assets:FindFirstChild("Buildings")
	local house1 = buildings and buildings:FindFirstChild("MedievalHouse1")
	local house2 = buildings and buildings:FindFirstChild("MedievalHouse2")
	local props = assets and assets:FindFirstChild("Props")
	local wellAsset = props and props:FindFirstChild("MedievalWell")
	local demonSkullMesh = props and props:FindFirstChild("DemonSkullMesh")
	local chestsPack = assets and assets:FindFirstChild("Chests")
	local chestMesh = chestsPack and chestsPack:FindFirstChild("LootChestMesh")
	local books = assets and assets:FindFirstChild("Books")
	local bookMesh = books and books:FindFirstChild("MagicGrimoireBook")
	local treesFolder = assets and assets:FindFirstChild("Trees") and assets.Trees:FindFirstChild("FantasyTreesPack")
	local treeList: { Instance } = {}
	if treesFolder then
		for _, ch in ipairs(treesFolder:GetChildren()) do
			if ch:IsA("Model") or ch:IsA("BasePart") then
				table.insert(treeList, ch)
			end
		end
	end

	-- 1. TERRENO CONTÍNUO DO CONTINENTE DE CLOVER (1600 x 1600 studs, topo em Y = 12!)
	Terrain:Clear()
	Terrain.WaterColor = Color3.fromRGB(40, 145, 205)
	Terrain.WaterTransparency = 0.25
	Terrain.WaterWaveSize = 0.12

	-- Base continental verdejante do Reino de Clover (topo em Y = 12)
	Terrain:FillBlock(CFrame.new(0, 0, 0), Vector3.new(1550, 24, 1550), Enum.Material.Grass)

	-- Biomas pintados no continente (sempre preservando o plano jogável em Y = 12)
	-- Floresta de Saussy (Leste)
	Terrain:FillCylinder(CFrame.new(395, 9, 120), 6, 175, Enum.Material.LeafyGrass)
	Terrain:FillCylinder(CFrame.new(490, 9, 120), 6, 52, Enum.Material.Snow) -- Gelo do Heath Grice!
	-- Masmorra de Cristal / Fronteira Diamond (Norte)
	Terrain:FillCylinder(CFrame.new(0, 9, -415), 6, 155, Enum.Material.Basalt)
	Terrain:FillCylinder(CFrame.new(0, 9, -525), 6, 58, Enum.Material.Glacier)
	-- Santuário de Sephirah / Olho do Sol da Meia-Noite (Oeste)
	Terrain:FillCylinder(CFrame.new(-425, 9, 25), 6, 165, Enum.Material.CrackedLava)
	Terrain:FillCylinder(CFrame.new(-410, 9, 20), 6, 110, Enum.Material.Slate)
	-- Cidadela Elevada do Palácio das Sombras (Noroeste — Y = 38)
	Terrain:FillCylinder(CFrame.new(-370, 22, -370), 32, 138, Enum.Material.Basalt)
	Terrain:FillCylinder(CFrame.new(-370, 35, -370), 6, 128, Enum.Material.Slate)

	-- Rio do Reino de Clover cortando entre Hage e a Capital (com Ponte Real!)
	Terrain:FillBlock(CFrame.new(0, 8, 175), Vector3.new(1500, 10, 26), Enum.Material.Air)
	Terrain:FillBlock(CFrame.new(0, 5.5, 175), Vector3.new(1500, 7, 26), Enum.Material.Water)

	-- Montanhas de fronteira cercando o continente (sensação de reino imenso!)
	local mountainPoints = {
		Vector3.new(-680, 14, 520), Vector3.new(-450, 14, 640), Vector3.new(-190, 14, 680),
		Vector3.new(220, 14, 680), Vector3.new(520, 14, 610), Vector3.new(690, 14, 380),
		Vector3.new(710, 14, -80), Vector3.new(680, 14, -420), Vector3.new(440, 14, -660),
		Vector3.new(-580, 14, -640), Vector3.new(-710, 14, -220), Vector3.new(-700, 14, 240),
	}
	for i, mp in ipairs(mountainPoints) do
		local r = 95 + (i % 3) * 32
		Terrain:FillBall(mp + Vector3.new(0, r * 0.25, 0), r, Enum.Material.Rock)
		Terrain:FillBall(mp + Vector3.new(0, r * 0.72, 0), r * 0.48, Enum.Material.Snow)
	end

	-- Estradas Reais conectando TODAS as regiões!
	paintRoad(Vector3.new(0, 12, 495), Vector3.new(0, 12, 40), 18, Enum.Material.Ground) -- Hage -> Capital
	paintRoad(Vector3.new(0, 12, 40), Vector3.new(490, 12, 120), 16, Enum.Material.Ground) -- Capital -> Saussy
	paintRoad(Vector3.new(0, 12, 40), Vector3.new(0, 12, -525), 18, Enum.Material.Cobblestone) -- Capital -> Masmorra
	paintRoad(Vector3.new(0, 12, 40), Vector3.new(-530, 12, -35), 16, Enum.Material.Basalt) -- Capital -> Sephirah
	paintRoad(Vector3.new(0, 12, 40), Vector3.new(-260, 12, -260), 16, Enum.Material.Cobblestone) -- Capital -> Palácio das Sombras

	-- Praça da Capital & Vila Hage pavimentadas
	Terrain:FillCylinder(CFrame.new(0, 9, 420), 6, 62, Enum.Material.Cobblestone)
	Terrain:FillCylinder(CFrame.new(0, 9, 40), 6, 78, Enum.Material.Limestone)

	local world = Instance.new("Folder")
	world.Name = "CloverKingdomWorld"
	world:SetAttribute("WorldVersion", 5)
	world.Parent = Workspace

	local npcsFolder = Instance.new("Folder")
	npcsFolder.Name = "NPCs"
	npcsFolder.Parent = world

	local chestsFolder = Instance.new("Folder")
	chestsFolder.Name = "TreasureChests"
	chestsFolder.Parent = world

	local prompts: { [string]: ProximityPrompt } = {}

	-- Ponte Real sobre o Rio de Clover (Z = 175)
	local bridge = Instance.new("Model")
	bridge.Name = "RoyalCloverBridge"
	bridge.Parent = world
	block(CFrame.new(0, 12.2, 175), Vector3.new(22, 1.4, 38), C.Stone, Enum.Material.Limestone, bridge)
	for _, sx in ipairs({ -10.5, 10.5 }) do
		block(CFrame.new(sx, 14.5, 175), Vector3.new(1.4, 3.2, 38), C.StoneGrey, Enum.Material.Cobblestone, bridge)
		for _, sz in ipairs({ 158, 175, 192 }) do
			local lamp = block(CFrame.new(sx, 18.2, sz), Vector3.new(1.4, 1.8, 1.4), C.Glow, Enum.Material.Neon, bridge, DECOR)
			addLight(lamp, C.Glow, 24, 1.3)
		end
	end

	-- Escadaria Mágica ligando o continente ao Palácio das Sombras (Y = 12 -> Y = 38)
	local stairs = Instance.new("Model")
	stairs.Name = "ShadowPalaceStairs"
	stairs.Parent = world
	for i = 0, 18 do
		local t = i / 18
		local sp = Vector3.new(-225 - t * 65, 12.5 + t * 26, -225 - t * 65)
		block(CFrame.new(sp) * CFrame.Angles(0, math.rad(45), 0), Vector3.new(18, 1.5, 6), C.StoneDark, Enum.Material.Basalt, stairs)
	end

	-- =========================================================
	-- REGIÃO 1: VILA HAGE & CRÂNIO DO DEMÔNIO
	-- =========================================================
	local hage = Instance.new("Folder")
	hage.Name = "VilaHage"
	hage.Parent = world
	buildRegionSkyBanner(Vector3.new(0, 12, 420), "VILA HAGE (REGIÃO ESQUECIDA)", "Cap. 1–2 • Torre dos Grimórios & Crânio do Demônio", Color3.fromRGB(115, 235, 135), hage)

	local spawnLoc = Instance.new("SpawnLocation")
	spawnLoc.Name = "HageSpawn"
	spawnLoc.Anchored = true
	spawnLoc.Size = Vector3.new(12, 0.8, 12)
	spawnLoc.Position = Vector3.new(0, 12.4, 405)
	spawnLoc.Color = C.Gold
	spawnLoc.Material = Enum.Material.Neon
	spawnLoc.Transparency = 0.45
	spawnLoc.Neutral = true
	spawnLoc.Duration = 0
	spawnLoc.Parent = hage

	placeAssetOnGround(house1, Vector3.new(-42, 12, 392), 38, 1.15, hage, true)
	placeAssetOnGround(house2, Vector3.new(-48, 12, 438), 85, 1.15, hage, true)
	placeAssetOnGround(house1, Vector3.new(44, 12, 382), -45, 1.1, hage, true)
	placeAssetOnGround(house2, Vector3.new(-32, 12, 468), 145, 1.05, hage, true)
	placeAssetOnGround(wellAsset, Vector3.new(-18, 12, 418), 0, 1.1, hage, true)

	-- Torre dos Grimórios de Hage (com Farol de Mana!)
	local towerPos = Vector3.new(46, 12, 425)
	cyl(towerPos + Vector3.new(0, 16, 0), 13.5, 32, C.Stone, Enum.Material.Limestone, hage)
	local towerRing = cyl(towerPos + Vector3.new(0, 32.5, 0), 15.0, 1.4, C.Gold, Enum.Material.Metal, hage, DECOR)
	cyl(towerPos + Vector3.new(0, 44, 0), 12.0, 22, C.RoofBlue, Enum.Material.Slate, hage)
	cyl(towerPos + Vector3.new(0, 115, 0), 1.3, 130, C.Mana, Enum.Material.Neon, hage, { Transparency = 0.78, CanCollide = false, CanQuery = false, CanTouch = false })
	placeAssetOnGround(bookMesh, towerPos + Vector3.new(-15, 2.2, 0), -90, 1.25, hage, false)
	addLabel(towerRing, "TORRE DOS GRIMÓRIOS", "Desperte ou Escolha seu Grimório!", C.Gold, 10, 280)

	-- CRÂNIO DO DEMÔNIO 3D REAL (gerado por IA!) + Espada do 1º Rei Mago
	local skullPos = Vector3.new(0, 12, 545)
	local skullModel = placeAssetOnGround(demonSkullMesh, skullPos, 180, 2.15, hage, true)
	local monumentBlade = block(CFrame.new(0, 74, 545) * CFrame.Angles(0, 0, math.rad(7)), Vector3.new(4.2, 34, 1.4), Color3.fromRGB(245, 220, 110), Enum.Material.Neon, hage, DECOR)
	addLight(monumentBlade, Color3.fromRGB(255, 225, 120), 80, 2.2)
	if skullModel and skullModel.PrimaryPart then
		addLabel(skullModel.PrimaryPart, "CRÂNIO DO DEMÔNIO", "Monumento do 1º Rei Mago", Color3.fromRGB(255, 200, 95), 32, 380)
	end

	buildArenaRing(Vector3.new(0, 12, 505), 24, Color3.fromRGB(175, 200, 245), true, "★ REVCHI DAS CORRENTES (Cap. 2)", hage)

	prompts.MestreDrev = createR15NPC("MestreDrev", "Mestre Drev", "Torre dos Grimórios (Escolher / Sortear)", Vector3.new(28, 12, 425), Vector3.new(0, 12, 420), Color3.fromRGB(70, 52, 95), Color3.fromRGB(235, 195, 75), Color3.fromRGB(220, 225, 235), C.Gold, "Abrir Torre dos Grimórios", bookMesh, npcsFolder)
	prompts.QuestHage = createR15NPC("QuestHage", "Padre Orsi", "Contratos de Vila Hage", Vector3.new(-16, 12, 400), Vector3.new(0, 12, 420), Color3.fromRGB(230, 230, 238), Color3.fromRGB(58, 95, 145), Color3.fromRGB(175, 170, 165), Color3.fromRGB(115, 235, 145), "Ver Contratos", nil, npcsFolder)
	prompts.FinralHage = createR15NPC("FinralHage", "Finral Roulacase", "Portal Espacial (Viagem Rápida)", Vector3.new(18, 12, 392), Vector3.new(0, 12, 420), Color3.fromRGB(45, 155, 130), Color3.fromRGB(25, 22, 30), Color3.fromRGB(125, 85, 58), Color3.fromRGB(175, 110, 255), "Abrir Portal Espacial", nil, npcsFolder)
	prompts.TrainerManaStep = createR15NPC("TrainerManaStep", "Eremita do Crânio", "Treinador: Passo de Mana (5 Pulos)", Vector3.new(-36, 12, 522), Vector3.new(0, 12, 505), Color3.fromRGB(65, 95, 80), Color3.fromRGB(35, 45, 42), Color3.fromRGB(215, 220, 225), Color3.fromRGB(115, 255, 175), "Treinar Passo de Mana", nil, npcsFolder)

	-- =========================================================
	-- REGIÃO 2: CAPITAL REAL DE CLOVER & QG DOS TOUROS NEGROS
	-- =========================================================
	local cap = Instance.new("Folder")
	cap.Name = "CapitalClover"
	cap.Parent = world
	buildRegionSkyBanner(Vector3.new(0, 12, 40), "CAPITAL REAL DE CLOVER", "QG dos Touros Negros • Arena dos Cavaleiros Mágicos", C.Gold, cap)

	-- Fonte Central da Capital
	cyl(Vector3.new(0, 13.2, 40), 11, 2.4, C.Stone, Enum.Material.Marble, cap)
	cyl(Vector3.new(0, 13.8, 40), 9.5, 1.4, C.Mana, Enum.Material.Neon, cap, { Transparency = 0.25, CanCollide = false })
	local spire = cyl(Vector3.new(0, 19, 40), 1.4, 11, C.Gold, Enum.Material.Metal, cap)
	addLight(spire, C.Gold, 45, 1.8)

	placeAssetOnGround(house1, Vector3.new(48, 12, 12), -125, 1.35, cap, true)
	placeAssetOnGround(house2, Vector3.new(54, 12, 68), -55, 1.35, cap, true)
	placeAssetOnGround(house1, Vector3.new(-42, 12, 8), 135, 1.35, cap, true)
	placeAssetOnGround(house2, Vector3.new(-74, 12, 78), 42, 1.45, cap, true) -- QG dos Touros Negros!

	buildArenaRing(Vector3.new(-165, 12, -60), 24, Color3.fromRGB(190, 95, 255), true, "★ RADES SPIRITO (Cap. 6)", cap)

	prompts.CapitaoYami = createR15NPC("CapitaoYami", "Capitão Yami Sukehiro", "QG Touros Negros (Ki [H], Katana & Manto)", Vector3.new(-52, 12, 72), Vector3.new(0, 12, 40), Color3.fromRGB(22, 20, 28), Color3.fromRGB(32, 26, 40), Color3.fromRGB(16, 16, 20), Color3.fromRGB(180, 85, 255), "Falar com Capitão Yami", bookMesh, npcsFolder)
	prompts.DealerCapital = createR15NPC("DealerCapital", "Curador Real de Grimórios", "Grimórios & Coleção Real", Vector3.new(34, 12, 18), Vector3.new(0, 12, 40), Color3.fromRGB(45, 85, 155), Color3.fromRGB(235, 195, 72), Color3.fromRGB(235, 220, 185), C.Gold, "Abrir Grimórios", bookMesh, npcsFolder)
	prompts.QuestCapital = createR15NPC("QuestCapital", "Comandante Marx", "Quadro dos Cavaleiros Mágicos", Vector3.new(0, 12, 66), Vector3.new(0, 12, 40), Color3.fromRGB(235, 232, 224), Color3.fromRGB(45, 95, 165), Color3.fromRGB(110, 220, 175), Color3.fromRGB(120, 235, 255), "Ver Contratos", nil, npcsFolder)
	prompts.FinralCapital = createR15NPC("FinralCapital", "Finral (Capital)", "Portal Espacial do Reino", Vector3.new(28, 12, 62), Vector3.new(0, 12, 40), Color3.fromRGB(45, 155, 130), Color3.fromRGB(25, 22, 30), Color3.fromRGB(125, 85, 58), Color3.fromRGB(175, 110, 255), "Viajar pelo Reino", nil, npcsFolder)

	-- =========================================================
	-- REGIÃO 3: FLORESTA NEBULOSA & ALDEIA DE SAUSSY (LESTE)
	-- =========================================================
	local saussy = Instance.new("Folder")
	saussy.Name = "FlorestaSaussy"
	saussy.Parent = world
	buildRegionSkyBanner(Vector3.new(380, 12, 120), "FLORESTA & ALDEIA DE SAUSSY", "Cap. 4 • Heath Grice & Mestra Mereoleona", Color3.fromRGB(115, 225, 255), saussy)

	placeAssetOnGround(house1, Vector3.new(335, 12, 145), 115, 1.1, saussy, true)
	placeAssetOnGround(house2, Vector3.new(365, 12, 180), 165, 1.1, saussy, true)
	placeAssetOnGround(wellAsset, Vector3.new(348, 12, 162), 0, 1.0, saussy, true)

	buildArenaRing(Vector3.new(490, 12, 120), 25, Color3.fromRGB(120, 235, 255), true, "★ HEATH GRICE (Cap. 4)", saussy)

	prompts.TrainerMereoleona = createR15NPC("TrainerMereoleona", "Mestra Mereoleona", "Treinadora: Mana Skin [J] & Punhos Vermillion", Vector3.new(355, 12, 210), Vector3.new(380, 12, 120), Color3.fromRGB(220, 75, 28), Color3.fromRGB(245, 185, 55), Color3.fromRGB(255, 105, 35), Color3.fromRGB(255, 115, 35), "Treinar com Mereoleona", nil, npcsFolder)
	prompts.QuestSaussy = createR15NPC("QuestSaussy", "Ancião de Saussy", "Contratos de Saussy", Vector3.new(305, 12, 125), Vector3.new(380, 12, 120), Color3.fromRGB(115, 95, 78), Color3.fromRGB(65, 115, 135), Color3.fromRGB(225, 225, 230), Color3.fromRGB(115, 225, 255), "Ver Contratos", nil, npcsFolder)

	-- =========================================================
	-- REGIÃO 4: MASMORRA DE CRISTAL — FRONTEIRA DIAMOND (NORTE)
	-- =========================================================
	local dung = Instance.new("Folder")
	dung.Name = "MasmorraCristal"
	dung.Parent = world
	buildRegionSkyBanner(Vector3.new(0, 12, -415), "MASMORRA DE CRISTAL", "Cap. 5 • Fronteira com o Reino Diamond", Color3.fromRGB(80, 235, 255), dung)

	-- Cristais monumentais na Masmorra
	local crystalCoords = {
		Vector3.new(-78, 12, -375), Vector3.new(78, 12, -375),
		Vector3.new(-88, 12, -455), Vector3.new(88, 12, -455),
		Vector3.new(-65, 12, -535), Vector3.new(65, 12, -535),
	}
	for i, cp in ipairs(crystalCoords) do
		local cPart = block(CFrame.new(cp + Vector3.new(0, 16, 0)) * CFrame.Angles(math.rad(12), math.rad(i * 45), math.rad(-14)), Vector3.new(7, 34, 7), Color3.fromRGB(70, 225, 255), Enum.Material.Neon, dung, { Transparency = 0.16 })
		addLight(cPart, Color3.fromRGB(80, 235, 255), 42, 1.5)
	end

	buildArenaRing(Vector3.new(0, 12, -525), 26, Color3.fromRGB(80, 235, 255), true, "★ MARS DO REINO DIAMOND (Cap. 5)", dung)

	-- Portão de Fronteira dos Próximos Reinos (Spade / Diamond / Heart) no extremo norte!
	local borderGate = block(CFrame.new(0, 26, -615), Vector3.new(36, 28, 5), C.StoneDark, Enum.Material.Basalt, dung)
	addLabel(borderGate, "FRONTEIRA DOS REINOS", "Rumo ao Reino Diamond • Heart • Spade (Em breve!)", Color3.fromRGB(255, 195, 75), 18, 350)

	prompts.DemonDwellerAltar = createR15NPC("DemonDwellerAltar", "Altar da Relíquia", "Espada Habitante do Demônio (Demon-Dweller)", Vector3.new(95, 12, -460), Vector3.new(0, 12, -460), Color3.fromRGB(25, 20, 32), Color3.fromRGB(215, 32, 58), Color3.fromRGB(240, 240, 245), Color3.fromRGB(240, 40, 70), "Examinar Relíquia", bookMesh, npcsFolder)
	prompts.QuestDungeon = createR15NPC("QuestDungeon", "Explorador Klaus", "Contratos da Masmorra", Vector3.new(26, 12, -305), Vector3.new(0, 12, -390), Color3.fromRGB(220, 225, 240), Color3.fromRGB(55, 130, 190), Color3.fromRGB(95, 185, 240), Color3.fromRGB(95, 235, 255), "Ver Contratos", nil, npcsFolder)

	-- =========================================================
	-- REGIÃO 5: SANTUÁRIO DE SEPHIRAH (OLHO DO SOL DA MEIA-NOITE)
	-- =========================================================
	local seph = Instance.new("Folder")
	seph.Name = "SantuarioSephirah"
	seph.Parent = world
	buildRegionSkyBanner(Vector3.new(-420, 12, 20), "SANTUÁRIO DE SEPHIRAH", "Cap. 7 • Covil do Olho do Sol da Meia-Noite", Color3.fromRGB(255, 190, 90), seph)

	buildArenaRing(Vector3.new(-475, 12, 115), 25, Color3.fromRGB(255, 125, 40), true, "★ VETTO, O DESESPERO", seph)
	buildArenaRing(Vector3.new(-530, 12, -35), 27, Color3.fromRGB(255, 225, 85), true, "★ PATRI DESPERTO (Cap. 7)", seph)

	-- =========================================================
	-- REGIÃO 6: PALÁCIO DAS SOMBRAS (CIDADELA ELEVADA — Y = 38)
	-- =========================================================
	local shad = Instance.new("Folder")
	shad.Name = "PalacioSombras"
	shad.Parent = world
	buildRegionSkyBanner(Vector3.new(-370, 38, -370), "PALÁCIO DAS SOMBRAS", "Cap. 8 • Trono do Demônio Zagred", C.Crimson, shad)

	for i = 0, 7 do
		local a = i * (math.pi * 2 / 8)
		local pp = Vector3.new(-435 + math.cos(a) * 34, 38, -445 + math.sin(a) * 34)
		cyl(pp + Vector3.new(0, 15, 0), 2.8, 30, Color3.fromRGB(28, 22, 36), Enum.Material.Basalt, shad)
		local orb = block(CFrame.new(pp + Vector3.new(0, 31, 0)), Vector3.new(3.2, 3.2, 3.2), C.Crimson, Enum.Material.Neon, shad, DECOR)
		addLight(orb, C.Crimson, 36, 1.6)
	end
	buildArenaRing(Vector3.new(-435, 38, -445), 30, C.Crimson, true, "☠ ZAGRED — MAGIA DE KOTODAMA (Cap. 8)", shad)

	prompts.FinralShadow = createR15NPC("FinralShadow", "Portal de Retorno", "Voltar à Capital / Vila Hage", Vector3.new(-285, 38, -310), Vector3.new(-370, 38, -370), Color3.fromRGB(45, 155, 130), Color3.fromRGB(25, 22, 30), Color3.fromRGB(125, 85, 58), Color3.fromRGB(175, 110, 255), "Abrir Portal Espacial", nil, npcsFolder)

	-- =========================================================
	-- ÁRVORES MÁGICAS 3D REAIS (FantasyTreesPack) PELO CONTINENTE
	-- =========================================================
	local rng = Random.new(2026)
	if #treeList > 0 then
		local forestZones = {
			{ Center = Vector3.new(130, 12, 360), Count = 14, Spread = 120 },
			{ Center = Vector3.new(-155, 12, 355), Count = 14, Spread = 120 },
			{ Center = Vector3.new(370, 12, 120), Count = 24, Spread = 155 }, -- Floresta de Saussy!
			{ Center = Vector3.new(205, 12, -165), Count = 14, Spread = 135 },
			{ Center = Vector3.new(-225, 12, 200), Count = 12, Spread = 115 },
		}
		for _, z in ipairs(forestZones) do
			for _ = 1, z.Count do
				local rx = z.Center.X + rng:NextNumber(-z.Spread, z.Spread)
				local rz = z.Center.Z + rng:NextNumber(-z.Spread, z.Spread)
				-- Evita o rio (Z = 175) e estradas principais
				if math.abs(rz - 175) > 28 and math.abs(rx) > 36 and not WorldBuilder.IsInSafeZone(Vector3.new(rx, 12, rz)) then
					local tpl = treeList[rng:NextInteger(1, #treeList)]
					placeAssetOnGround(tpl, Vector3.new(rx, 12, rz), rng:NextNumber(0, 360), rng:NextNumber(0.95, 1.45), world, true)
				end
			end
		end
	end

	-- =========================================================
	-- 15 BAÚS DE TESOURO 3D ESCONDIDOS PELO REINO DE CLOVER
	-- =========================================================
	local chestSpots = {
		{ "Chest_Hage1", "Silver", Vector3.new(-54, 12, 412), 45 },
		{ "Chest_Hage2", "Gold", Vector3.new(26, 12, 542), 180 },
		{ "Chest_Hage3", "Silver", Vector3.new(75, 12, 268), -60 },
		{ "Chest_Cap1", "Gold", Vector3.new(-68, 12, 58), 90 },
		{ "Chest_Cap2", "Arcane", Vector3.new(64, 12, 42), -90 },
		{ "Chest_Cap3", "Silver", Vector3.new(-145, 12, -55), 30 },
		{ "Chest_Saussy1", "Silver", Vector3.new(335, 12, 90), 20 },
		{ "Chest_Saussy2", "Gold", Vector3.new(445, 12, 195), -140 },
		{ "Chest_Saussy3", "Arcane", Vector3.new(515, 12, 140), 180 },
		{ "Chest_Dung1", "Gold", Vector3.new(-72, 12, -385), 90 },
		{ "Chest_Dung2", "Arcane", Vector3.new(82, 12, -515), -90 },
		{ "Chest_Seph1", "Gold", Vector3.new(-455, 12, 95), 40 },
		{ "Chest_Seph2", "Arcane", Vector3.new(-545, 12, -15), 110 },
		{ "Chest_Shad1", "Gold", Vector3.new(-325, 38, -395), 25 },
		{ "Chest_Shad2", "Arcane", Vector3.new(-465, 38, -465), 135 },
	}
	for _, cs in ipairs(chestSpots) do
		createTreasureChest(cs[1] :: string, cs[2] :: string, cs[3] :: Vector3, cs[4] :: number, chestMesh, chestsFolder)
	end

	return {
		World = world,
		Prompts = prompts,
		ChestsFolder = chestsFolder,
		EnemySpawns = ENEMY_SPAWNS,
	}
end

return WorldBuilder
