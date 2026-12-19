--!strict
-- Dark Leaf: Sea of Clover (WorldBuilder v3 — Arquipélago Estilo Blox Fruits)
-- Constrói um oceano aberto (3.800 x 3.800 studs) com 6 grandes Ilhas temáticas, cais com barcos,
-- cavernas secretas, penhascos de treinadores (Ki, Mana Skin, Passo de Mana, Espada Demon-Dweller),
-- 30+ Baús de Tesouro colecionáveis e arenas de grind com mobs agrupados!

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Terrain = Workspace.Terrain

local Config = require(ReplicatedStorage:WaitForChild("DarkLeafShared"):WaitForChild("DarkLeafConfig"))

local WorldBuilder = {}

local C = {
	Stone = Color3.fromRGB(234, 228, 212),
	StoneWarm = Color3.fromRGB(216, 202, 176),
	StoneGrey = Color3.fromRGB(145, 142, 150),
	StoneDark = Color3.fromRGB(78, 74, 88),
	Gold = Color3.fromRGB(242, 196, 68),
	RoofBlue = Color3.fromRGB(48, 92, 168),
	RoofTeal = Color3.fromRGB(40, 130, 142),
	RoofRed = Color3.fromRGB(172, 62, 48),
	Wood = Color3.fromRGB(118, 80, 50),
	WoodDark = Color3.fromRGB(68, 45, 32),
	Clover = Color3.fromRGB(42, 138, 82),
	Glow = Color3.fromRGB(255, 216, 120),
	Mana = Color3.fromRGB(95, 215, 255),
	Crimson = Color3.fromRGB(215, 28, 58),
	Obsidian = Color3.fromRGB(24, 18, 32),
}

local DECOR = { CanCollide = false, CanTouch = false, CanQuery = false }

function WorldBuilder.IsInSafeZone(pos: Vector3): boolean
	for _, isl in ipairs(Config.Islands) do
		local dx = pos.X - isl.SpawnPos.X
		local dz = pos.Z - isl.SpawnPos.Z
		if (dx * dx + dz * dz) <= (isl.SafeRadius * isl.SafeRadius) then
			return true
		end
	end
	return false
end

-- =========================================================
-- HELPERS GEOMÉTRICOS
-- =========================================================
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

local function ball(pos: Vector3, d: number, color: Color3, mat: Enum.Material, parent: Instance, extra: { [string]: any }?): Part
	local props: { [string]: any } = {
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(d, d, d),
		Position = pos,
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

local function cone(base: Vector3, r: number, h: number, layers: number, color: Color3, mat: Enum.Material, parent: Instance)
	local lh = h / layers
	for i = 0, layers - 1 do
		local t = i / layers
		local rr = math.max(r * (1 - t), 0.35)
		cyl(base + Vector3.new(0, lh * (i + 0.5), 0), rr, lh + 0.08, color, mat, parent, { CanTouch = false })
	end
end

local function addLight(p: BasePart, color: Color3, range: number, brightness: number)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness
	l.Parent = p
end

local function addLabel(adorn: BasePart, title: string, subtitle: string, accent: Color3, offsetY: number?, maxDist: number?)
	local gui = Instance.new("BillboardGui")
	gui.Name = "WorldLabel"
	gui.Size = UDim2.fromOffset(230, 62)
	gui.StudsOffset = Vector3.new(0, offsetY or 4.5, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = maxDist or 140
	gui.Parent = adorn

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(12, 14, 22)
	bg.BackgroundTransparency = 0.16
	bg.Parent = gui

	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 8)
	c.Parent = bg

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
	s.Position = UDim2.new(0, 5, 0.55, 0)
	s.BackgroundTransparency = 1
	s.Text = subtitle
	s.TextColor3 = Color3.fromRGB(230, 235, 245)
	s.Font = Enum.Font.GothamBold
	s.TextScaled = true
	s.Parent = bg
end

-- Placa aérea gigante de Ilha visível de longe enquanto voa (igual Blox Fruits!)
local function buildIslandBeaconBanner(center: Vector3, title: string, levelText: string, accent: Color3, parent: Instance)
	local anchor = part({
		Name = "IslandBannerAnchor",
		Size = Vector3.new(1, 1, 1),
		Position = center + Vector3.new(0, 95, 0),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	}, parent)

	local gui = Instance.new("BillboardGui")
	gui.Name = "IslandSkyBanner"
	gui.Size = UDim2.fromOffset(320, 74)
	gui.AlwaysOnTop = false
	gui.MaxDistance = 1900
	gui.Parent = anchor

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(10, 12, 20)
	bg.BackgroundTransparency = 0.25
	bg.Parent = gui

	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 10)
	c.Parent = bg

	local st = Instance.new("UIStroke")
	st.Color = accent
	st.Thickness = 2
	st.Parent = bg

	local t = Instance.new("TextLabel")
	t.Size = UDim2.new(1, -12, 0.58, 0)
	t.Position = UDim2.fromOffset(6, 3)
	t.BackgroundTransparency = 1
	t.Text = "♣ " .. title
	t.TextColor3 = accent
	t.Font = Enum.Font.GothamBlack
	t.TextScaled = true
	t.Parent = bg

	local sub = Instance.new("TextLabel")
	sub.Size = UDim2.new(1, -12, 0.36, 0)
	sub.Position = UDim2.new(0, 6, 0.60, 0)
	sub.BackgroundTransparency = 1
	sub.Text = levelText
	sub.TextColor3 = Color3.fromRGB(240, 244, 255)
	sub.Font = Enum.Font.GothamBold
	sub.TextScaled = true
	sub.Parent = bg
end

-- =========================================================
-- CONSTRUTORES DE ARQUITETURA, CAIS, BARCOS, CASAS E NATUREZA
-- =========================================================
local function buildIslandFoundation(center: Vector3, radius: number, topY: number, topMat: Enum.Material, cliffMat: Enum.Material)
	-- Praia / Recife de areia na linha d'água
	Terrain:FillCylinder(CFrame.new(center.X, -3, center.Z), 10, radius + 24, Enum.Material.Sand)
	-- Rocha da falésia subindo da água até topY - 2
	Terrain:FillCylinder(CFrame.new(center.X, (topY - 6) * 0.5, center.Z), topY + 6, radius + 8, cliffMat)
	-- Topo plano perfeitamente jogável em Y = topY!
	Terrain:FillCylinder(CFrame.new(center.X, topY - 3, center.Z), 6, radius, topMat)
end

local function buildDockAndBoat(dockBase: Vector3, dirOut: Vector3, topY: number, parent: Instance)
	local m = Instance.new("Model")
	m.Name = "IslandHarbor"
	m.Parent = parent

	local flatDir = Vector3.new(dirOut.X, 0, dirOut.Z).Unit
	local dockPos = Vector3.new(dockBase.X, 3.2, dockBase.Z) + flatDir * 24
	local cf = CFrame.lookAt(dockPos, dockPos + flatDir)

	-- Píer de madeira
	block(cf, Vector3.new(18, 1.2, 42), C.Wood, Enum.Material.WoodPlanks, m)
	for _, sx in ipairs({ -7.5, 7.5 }) do
		for _, sz in ipairs({ -16, 0, 16 }) do
			cyl((cf * CFrame.new(sx, -4, sz)).Position, 1.1, 10, C.WoodDark, Enum.Material.Wood, m)
		end
	end

	-- Escadaria ligando o píer (Y=3.2) até o topo da ilha (Y=topY)
	local steps = 8
	for i = 1, steps do
		local t = i / steps
		local sy = 3.2 + (topY - 3.2) * t
		local sp = dockPos - flatDir * (18 + i * 3.4)
		block(CFrame.lookAt(Vector3.new(sp.X, sy * 0.5, sp.Z), Vector3.new(sp.X, sy * 0.5, sp.Z) + flatDir), Vector3.new(16, sy, 4.0), C.StoneGrey, Enum.Material.Cobblestone, m)
	end

	-- Veleiro / Barco Mágico ancorado ao lado do píer
	local boatCF = cf * CFrame.new(16, -0.6, 4)
	block(boatCF, Vector3.new(9, 3.2, 22), C.WoodDark, Enum.Material.WoodPlanks, m)
	block(boatCF * CFrame.new(0, 1.8, 0), Vector3.new(7.4, 0.8, 18), C.Wood, Enum.Material.WoodPlanks, m)
	cyl((boatCF * CFrame.new(0, 9, 0)).Position, 0.55, 16, C.WoodDark, Enum.Material.Wood, m)
	block(boatCF * CFrame.new(0, 10.5, 0), Vector3.new(10, 9, 0.5), C.Stone, Enum.Material.Fabric, m, DECOR)
end

local function buildHouse(pos: Vector3, lookAt: Vector3, w: number, d: number, h: number, wallCol: Color3, roofCol: Color3, parent: Instance)
	local m = Instance.new("Model")
	m.Name = "CloverHouse"
	m.Parent = parent
	local cf = CFrame.lookAt(pos, Vector3.new(lookAt.X, pos.Y, lookAt.Z))

	block(cf * CFrame.new(0, 0.6, 0), Vector3.new(w + 1.2, 1.2, d + 1.2), C.StoneDark, Enum.Material.Cobblestone, m)
	block(cf * CFrame.new(0, 1.2 + h * 0.5, 0), Vector3.new(w, h, d), wallCol, Enum.Material.Plaster, m)
	block(cf * CFrame.new(0, 4.0, -d * 0.5 - 0.1), Vector3.new(3.6, 6.0, 0.5), C.Wood, Enum.Material.WoodPlanks, m)
	for _, sx in ipairs({ -w * 0.28, w * 0.28 }) do
		local win = block(cf * CFrame.new(sx, 1.2 + h * 0.62, -d * 0.5 - 0.12), Vector3.new(2.6, 2.8, 0.35), C.Glow, Enum.Material.Neon, m, DECOR)
		if sx > 0 then
			addLight(win, C.Glow, 16, 0.8)
		end
	end
	local half = w * 0.5 + 1.3
	local s = half * math.sqrt(2)
	block(cf * CFrame.new(0, 1.2 + h, 0) * CFrame.Angles(0, 0, math.rad(45)), Vector3.new(s, s, d - 0.2), roofCol, Enum.Material.Slate, m)
	block(cf * CFrame.new(0, 1.2 + h + half, 0), Vector3.new(0.8, 0.7, d + 0.8), C.Gold, Enum.Material.Metal, m, DECOR)
end

local function buildRoundTower(pos: Vector3, r: number, h: number, wallCol: Color3, roofCol: Color3, roofH: number, parent: Instance)
	local m = Instance.new("Model")
	m.Name = "CloverTower"
	m.Parent = parent
	cyl(pos + Vector3.new(0, h * 0.5, 0), r, h, wallCol, Enum.Material.Limestone, m)
	cyl(pos + Vector3.new(0, h, 0), r + 0.9, 1.2, C.Gold, Enum.Material.Metal, m, DECOR)
	cone(pos + Vector3.new(0, h + 0.6, 0), r + 1.8, roofH, 7, roofCol, Enum.Material.Slate, m)
	local tip = ball(pos + Vector3.new(0, h + roofH + 1.4, 0), 1.4, C.Gold, Enum.Material.Neon, m, DECOR)
	addLight(tip, C.Gold, 26, 1.1)
end

local function buildTree(pos: Vector3, scale: number, leafCol: Color3, isPine: boolean, parent: Instance)
	local m = Instance.new("Model")
	m.Name = "Tree"
	m.Parent = parent
	if isPine then
		cyl(pos + Vector3.new(0, 3 * scale, 0), 0.75 * scale, 6 * scale, C.WoodDark, Enum.Material.Wood, m)
		for i = 0, 2 do
			cone(pos + Vector3.new(0, (3.5 + i * 4.2) * scale, 0), (5.5 - i * 1.3) * scale, 6 * scale, 3, leafCol, Enum.Material.LeafyGrass, m)
		end
	else
		local h = 8.5 * scale
		cyl(pos + Vector3.new(0, h * 0.5, 0), 0.95 * scale, h, C.Wood, Enum.Material.Wood, m)
		ball(pos + Vector3.new(0, h + 2.6 * scale, 0), 10.5 * scale, leafCol, Enum.Material.LeafyGrass, m, DECOR)
		ball(pos + Vector3.new(2.8 * scale, h + 1.2 * scale, 1.8 * scale), 6.8 * scale, leafCol:Lerp(Color3.new(1, 1, 1), 0.1), Enum.Material.LeafyGrass, m, DECOR)
	end
end

local function buildCrystal(pos: Vector3, col: Color3, scale: number, parent: Instance)
	local m = Instance.new("Model")
	m.Name = "ManaCrystal"
	m.Parent = parent
	local rots = {
		CFrame.Angles(math.rad(14), 0, math.rad(-12)),
		CFrame.Angles(math.rad(-16), math.rad(68), math.rad(14)),
		CFrame.Angles(math.rad(10), math.rad(145), math.rad(18)),
	}
	for i, r in ipairs(rots) do
		local h = (8 + i * 2.5) * scale
		local sh = block(CFrame.new(pos + Vector3.new((i - 2) * 1.8 * scale, h * 0.42, 0)) * r, Vector3.new(2.3 * scale, h, 2.3 * scale), col, Enum.Material.Neon, m, { Transparency = 0.14 })
		if i == 2 then
			addLight(sh, col, 28 * scale, 1.4)
		end
	end
end

-- Arena circular marcada no chão para o jogador ver de longe onde ficam os grupos de grind e os Bosses!
local function buildGrindRing(pos: Vector3, radius: number, col: Color3, isBoss: boolean, titleText: string?, parent: Instance)
	local ring = cyl(pos + Vector3.new(0, 0.12, 0), radius, 0.22, col, Enum.Material.Neon, parent, {
		Transparency = if isBoss then 0.45 else 0.72,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	})
	cyl(pos + Vector3.new(0, 0.16, 0), radius - 1.2, 0.24, Color3.fromRGB(32, 34, 46), Enum.Material.Slate, parent, {
		Transparency = 0.35,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	})
	if isBoss and titleText then
		addLabel(ring, titleText, "Arena de Chefe — Drops Raros!", col, 14, 180)
	end
end

-- =========================================================
-- BAÚS DE TESOURO COLECIONÁVEIS (Silver / Gold / Arcane)
-- =========================================================
local CHEST_TIERS = {
	Silver = { Name = "Baú de Prata", Body = Color3.fromRGB(95, 70, 48), Trim = Color3.fromRGB(195, 205, 220), Yul = 950, XP = 240, Spins = 0 },
	Gold = { Name = "Baú Real de Ouro", Body = Color3.fromRGB(130, 55, 38), Trim = Color3.fromRGB(255, 205, 65), Yul = 3200, XP = 950, Spins = 0 },
	Arcane = { Name = "Baú Arcano de Trevo", Body = Color3.fromRGB(45, 30, 85), Trim = Color3.fromRGB(95, 235, 255), Yul = 8500, XP = 2800, Spins = 1 },
}

local function createTreasureChest(chestId: string, tierKey: string, pos: Vector3, yawDeg: number, chestsFolder: Instance)
	local tier = (CHEST_TIERS :: any)[tierKey] or CHEST_TIERS.Silver
	local m = Instance.new("Model")
	m.Name = chestId
	m:SetAttribute("ChestTier", tierKey)
	m:SetAttribute("RewardYul", tier.Yul)
	m:SetAttribute("RewardXP", tier.XP)
	m:SetAttribute("RewardSpins", tier.Spins)
	m:SetAttribute("Available", true)
	m.Parent = chestsFolder

	local cf = CFrame.new(pos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	local base = block(cf * CFrame.new(0, 1.1, 0), Vector3.new(3.6, 2.2, 2.4), tier.Body, Enum.Material.WoodPlanks, m, { Name = "ChestBase" })
	block(cf * CFrame.new(0, 2.3, 0), Vector3.new(3.8, 0.9, 2.6), tier.Trim, Enum.Material.Metal, m, { Name = "ChestLid" })
	local lock = block(cf * CFrame.new(0, 1.8, -1.3), Vector3.new(0.8, 0.9, 0.35), tier.Trim, Enum.Material.Neon, m, { Name = "ChestLock" })
	addLight(lock, tier.Trim, 16, 1.2)

	local hl = Instance.new("Highlight")
	hl.Name = "ChestHighlight"
	hl.FillColor = tier.Trim
	hl.FillTransparency = 0.72
	hl.OutlineColor = tier.Trim
	hl.OutlineTransparency = 0.15
	hl.Parent = m

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "ChestPrompt"
	prompt.ObjectText = tier.Name
	prompt.ActionText = if tier.Spins > 0
		then string.format("Abrir (+%d Yul & +%d Giro!)", tier.Yul, tier.Spins)
		else string.format("Abrir (+%d Yul)", tier.Yul)
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 13
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.Parent = base

	m.PrimaryPart = base
	return m
end

-- =========================================================
-- NPCs COM VISUAL RÍGIDO ARTICULADO + MARCADOR DE FUNÇÃO
-- =========================================================
local function createNPC(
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
	parent: Instance
): ProximityPrompt
	local model = Instance.new("Model")
	model.Name = npcId
	model.Parent = parent

	local cf = CFrame.lookAt(pos, Vector3.new(lookAt.X, pos.Y, lookAt.Z))

	cyl(pos + Vector3.new(0, 0.12, 0), 3.4, 0.16, accentColor, Enum.Material.Neon, model, {
		Name = "InteractRing",
		Transparency = 0.45,
		CanCollide = false,
		CanQuery = false,
	})

	for _, side in ipairs({ -0.5, 0.5 }) do
		block(cf * CFrame.new(side, 1.1, 0), Vector3.new(0.84, 2.2, 0.9), Color3.fromRGB(30, 32, 40), Enum.Material.SmoothPlastic, model)
	end
	block(cf * CFrame.new(0, 3.3, 0), Vector3.new(2.05, 2.25, 1.05), outfitColor, Enum.Material.Fabric, model, { Name = "Torso" })
	block(cf * CFrame.new(0, 3.65, 0.14), Vector3.new(2.4, 1.7, 1.28), cloakColor, Enum.Material.Fabric, model, DECOR)
	for _, side in ipairs({ -1.42, 1.42 }) do
		block(cf * CFrame.new(side, 3.25, 0), Vector3.new(0.75, 2.05, 0.78), outfitColor, Enum.Material.SmoothPlastic, model)
	end

	local head = ball((cf * CFrame.new(0, 5.18, 0)).Position, 1.58, Color3.fromRGB(240, 202, 170), Enum.Material.SmoothPlastic, model, { Name = "Head" })
	block(cf * CFrame.new(0, 5.78, 0.06), Vector3.new(1.78, 0.85, 1.78), hairColor, Enum.Material.SmoothPlastic, model, DECOR)

	local hl = Instance.new("Highlight")
	hl.FillColor = accentColor
	hl.FillTransparency = 0.85
	hl.OutlineColor = accentColor
	hl.OutlineTransparency = 0.25
	hl.Parent = model

	addLabel(head, displayName, roleText, accentColor, 4.2, 165)

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "NPCPrompt"
	prompt.ActionText = actionText
	prompt.ObjectText = displayName
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 16
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	prompt.Parent = head

	return prompt
end

-- =========================================================
-- CONSTRUÇÃO COMPLETA DO MAR DE CLOVER (6 ILHAS + SEGREDOS)
-- =========================================================
function WorldBuilder.Build(forceRebuild: boolean?)
	-- Iluminação vibrante estilo Anime / Blox Fruits
	Lighting.ClockTime = 15.2
	Lighting.Brightness = 2.5
	Lighting.Ambient = Color3.fromRGB(78, 86, 108)
	Lighting.OutdoorAmbient = Color3.fromRGB(132, 140, 165)
	Lighting.GlobalShadows = true

	local atmo = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
	atmo.Density = 0.21 -- Neblina de horizonte suave: ilhas distantes parecem misteriosas!
	atmo.Offset = 0.18
	atmo.Color = Color3.fromRGB(185, 222, 255)
	atmo.Decay = Color3.fromRGB(110, 145, 195)
	atmo.Haze = 1.4
	atmo.Parent = Lighting

	local bloom = Lighting:FindFirstChildOfClass("BloomEffect") or Instance.new("BloomEffect")
	bloom.Intensity = 0.55
	bloom.Size = 26
	bloom.Threshold = 1.05
	bloom.Parent = Lighting

	local cc = Lighting:FindFirstChildOfClass("ColorCorrectionEffect") or Instance.new("ColorCorrectionEffect")
	cc.Brightness = 0.03
	cc.Contrast = 0.08
	cc.Saturation = 0.18
	cc.TintColor = Color3.fromRGB(255, 252, 246)
	cc.Parent = Lighting

	for _, oldName in ipairs({ "Baseplate", "EditModePreview" }) do
		local old = Workspace:FindFirstChild(oldName)
		if old then
			old:Destroy()
		end
	end

	local existing = Workspace:FindFirstChild("CloverKingdomWorld")
	if not forceRebuild and existing and existing:GetAttribute("WorldVersion") == 3 then
		local npcsFolder = existing:FindFirstChild("NPCs")
		local chestsFolder = existing:FindFirstChild("TreasureChests")
		if npcsFolder and chestsFolder then
			local foundPrompts: { [string]: ProximityPrompt } = {}
			for _, npc in ipairs(npcsFolder:GetChildren()) do
				local pr = npc:FindFirstChild("NPCPrompt", true)
				if pr and pr:IsA("ProximityPrompt") then
					foundPrompts[npc.Name] = pr
				end
			end
			return {
				Prompts = foundPrompts,
				ChestsFolder = chestsFolder,
				EnemySpawns = WorldBuilder.GetEnemySpawns(),
			}
		end
	end

	if existing then
		existing:Destroy()
	end

	local world = Instance.new("Folder")
	world.Name = "CloverKingdomWorld"
	world:SetAttribute("WorldVersion", 3)
	world.Parent = Workspace

	local npcsFolder = Instance.new("Folder")
	npcsFolder.Name = "NPCs"
	npcsFolder.Parent = world

	local chestsFolder = Instance.new("Folder")
	chestsFolder.Name = "TreasureChests"
	chestsFolder.Parent = world

	local prompts: { [string]: ProximityPrompt } = {}

	-- ---------------------------------------------------------
	-- 0. OCEANO ESMERALDA DO MAR DE CLOVER (3.800 x 3.800 studs)
	-- ---------------------------------------------------------
	Terrain:Clear()
	Terrain.WaterColor = Color3.fromRGB(34, 152, 215)
	Terrain.WaterTransparency = 0.35
	Terrain.WaterWaveSize = 0.18
	Terrain.WaterWaveSpeed = 12

	pcall(function()
		Terrain:SetMaterialColor(Enum.Material.Grass, Color3.fromRGB(76, 162, 74))
		Terrain:SetMaterialColor(Enum.Material.LeafyGrass, Color3.fromRGB(48, 124, 92))
	end)

	-- Fundo do mar e água oceânica até Y = 0
	Terrain:FillBlock(CFrame.new(0, -28, -900), Vector3.new(3800, 12, 3800), Enum.Material.Sand)
	Terrain:FillBlock(CFrame.new(0, -11, -900), Vector3.new(3800, 22, 3800), Enum.Material.Water)
	task.wait()

	-- =========================================================
	-- ILHA 1: ILHA DE HAGE & CRÂNIO GIGANTE (Centro: 0, 12, 0 | Nv. 1 - 75)
	-- =========================================================
	local hage = Instance.new("Folder")
	hage.Name = "HageIsland"
	hage.Parent = world

	buildIslandFoundation(Vector3.new(0, 0, -25), 245, 12, Enum.Material.Grass, Enum.Material.Rock)
	Terrain:FillCylinder(CFrame.new(0, 9, 45), 6, 62, Enum.Material.Cobblestone)
	buildDockAndBoat(Vector3.new(0, 0, 210), Vector3.new(0, 0, 1), 12, hage)
	buildIslandBeaconBanner(Vector3.new(0, 12, 0), "ILHA DE HAGE", "Nv. 1 – 75  •  Torre dos Grimórios", Color3.fromRGB(110, 235, 135), hage)

	local spawnLoc = Instance.new("SpawnLocation")
	spawnLoc.Name = "HageSpawn"
	spawnLoc.Anchored = true
	spawnLoc.Size = Vector3.new(12, 0.8, 12)
	spawnLoc.Position = Vector3.new(0, 12.4, 52)
	spawnLoc.Color = C.Gold
	spawnLoc.Material = Enum.Material.Neon
	spawnLoc.Transparency = 0.45
	spawnLoc.Neutral = true
	spawnLoc.Duration = 0
	spawnLoc.Parent = hage

	-- Igreja & Casas de Hage
	buildHouse(Vector3.new(-42, 12, 72), Vector3.new(0, 12, 45), 18, 24, 14, C.Stone, C.RoofTeal, hage)
	buildRoundTower(Vector3.new(-35, 12, 62), 4.5, 28, C.Stone, C.RoofBlue, 14, hage)
	buildHouse(Vector3.new(-58, 12, 26), Vector3.new(0, 12, 45), 14, 12, 10, C.StoneWarm, C.RoofRed, hage)
	buildHouse(Vector3.new(58, 12, 24), Vector3.new(0, 12, 45), 14, 12, 10, C.Stone, C.RoofBlue, hage)

	-- TORRE DOS GRIMÓRIOS ABERTA COM FAROL CELESTE (46, 12, 66)
	local towerPos = Vector3.new(46, 12, 66)
	cyl(towerPos + Vector3.new(0, 0.6, 0), 18, 1.2, C.StoneWarm, Enum.Material.Marble, hage)
	for i = 0, 7 do
		if i ~= 4 then
			local a = (i / 8) * math.pi * 2
			local pp = towerPos + Vector3.new(math.cos(a) * 14.5, 14, math.sin(a) * 14.5)
			block(CFrame.lookAt(pp, towerPos + Vector3.new(0, 14, 0)), Vector3.new(5.5, 28, 2.8), C.Stone, Enum.Material.Limestone, hage)
			block(CFrame.lookAt(pp, towerPos + Vector3.new(0, 14, 0)) * CFrame.new(0, 0, -1.5), Vector3.new(3.4, 18, 0.8), C.Glow, Enum.Material.Neon, hage, DECOR)
		end
	end
	cone(towerPos + Vector3.new(0, 28, 0), 19, 22, 8, C.RoofBlue, Enum.Material.Slate, hage)
	-- Farol de Mana visível de todo o oceano
	local beacon = cyl(towerPos + Vector3.new(0, 145, 0), 1.4, 210, C.Mana, Enum.Material.Neon, hage, {
		Transparency = 0.72,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	})
	addLabel(cyl(towerPos + Vector3.new(0, 28.5, 0), 18, 1, C.Gold, Enum.Material.Metal, hage, DECOR), "TORRE DOS GRIMÓRIOS", "Giro Gacha & Estoque de Grimórios!", C.Gold, 10, 220)
	beacon.Name = "GrimoireSkyBeacon"

	-- CRÂNIO GIGANTE DO DEMÔNIO COM CAVERNA SECRETA DENTRO DA MANDÍBULA! (0, 12, -198)
	local skullPos = Vector3.new(0, 12, -198)
	local cranium = ball(skullPos + Vector3.new(0, 26, -12), 62, Color3.fromRGB(228, 222, 206), Enum.Material.Limestone, hage)
	-- Entrada da Caverna Secreta na boca do Crânio!
	block(CFrame.new(skullPos + Vector3.new(-16, 8, 12)), Vector3.new(8, 16, 22), Color3.fromRGB(205, 198, 182), Enum.Material.Limestone, hage)
	block(CFrame.new(skullPos + Vector3.new(16, 8, 12)), Vector3.new(8, 16, 22), Color3.fromRGB(205, 198, 182), Enum.Material.Limestone, hage)
	block(CFrame.new(skullPos + Vector3.new(0, 18, 14)), Vector3.new(36, 6, 18), Color3.fromRGB(222, 216, 200), Enum.Material.Limestone, hage)
	-- Câmara interior secreta da boca do Crânio (0, 12, -196)
	block(CFrame.new(0, 12.3, -196), Vector3.new(24, 0.6, 24), C.StoneDark, Enum.Material.Slate, hage)
	-- Órbitas iluminadas e Chifres colossais
	for _, s in ipairs({ -1, 1 }) do
		local eye = ball(skullPos + Vector3.new(s * 14, 28, 16), 9, Color3.fromRGB(120, 255, 175), Enum.Material.Neon, hage, DECOR)
		addLight(eye, Color3.fromRGB(120, 255, 175), 42, 1.6)
		block(CFrame.new(skullPos + Vector3.new(s * 34, 46, -10)) * CFrame.Angles(0, 0, math.rad(-s * 34)), Vector3.new(9, 38, 9), Color3.fromRGB(205, 198, 182), Enum.Material.Limestone, hage)
	end
	-- Espada Monumental do 1º Rei Mago no topo do Crânio!
	block(CFrame.new(skullPos + Vector3.new(0, 68, -12)) * CFrame.Angles(0, 0, math.rad(7)), Vector3.new(5, 36, 1.6), C.Gold, Enum.Material.Neon, hage)
	addLabel(cranium, "CRÂNIO DO DEMÔNIO", "Segredo oculto dentro da mandíbula!", C.Gold, 36, 260)

	-- Arenas de Grind de Hage
	buildGrindRing(Vector3.new(-85, 12, -55), 34, Color3.fromRGB(120, 235, 140), false, nil, hage)
	buildGrindRing(Vector3.new(95, 12, -65), 34, Color3.fromRGB(185, 130, 255), false, nil, hage)
	buildGrindRing(Vector3.new(0, 12, -145), 28, Color3.fromRGB(165, 205, 255), true, "★ BOSS: REVCHI DAS CORRENTES [Nv. 65]", hage)

	for _, tp in ipairs({ Vector3.new(-145, 12, 10), Vector3.new(-135, 12, -110), Vector3.new(145, 12, -15), Vector3.new(135, 12, -120), Vector3.new(-95, 12, 95), Vector3.new(105, 12, 95) }) do
		buildTree(tp, 1.15, Color3.fromRGB(56, 148, 66), false, hage)
	end

	-- NPCs Ilha 1
	prompts.QuestHage = createNPC("QuestHage", "Irmã Lily & Padre Orsi", "Missões de Hage (Nv. 1 – 75)", Vector3.new(-16, 12, 38), Vector3.new(0, 12, 52), Color3.fromRGB(35, 42, 62), Color3.fromRGB(235, 238, 245), Color3.fromRGB(45, 48, 65), Color3.fromRGB(115, 245, 150), "Pegar Missão / Spawn", npcsFolder)
	prompts.MestreDrev = createNPC("MestreDrev", "Mestre Drev", "Gacha & Mercador de Grimórios", Vector3.new(46, 13.2, 66), Vector3.new(0, 13.2, 52), Color3.fromRGB(68, 48, 105), C.Gold, Color3.fromRGB(230, 230, 238), C.Gold, "Grimórios (Giro & Estoque)", npcsFolder)
	prompts.FinralHage = createNPC("FinralHage", "Portal de Finral", "Viagem entre Ilhas & Vassoura", Vector3.new(18, 12, 78), Vector3.new(0, 12, 52), Color3.fromRGB(42, 55, 46), Color3.fromRGB(22, 18, 28), Color3.fromRGB(108, 72, 48), Color3.fromRGB(185, 120, 255), "Viajar entre Ilhas", npcsFolder)
	prompts.TrainerManaStep = createNPC("TrainerManaStep", "Eremita do Crânio", "★ SECRETO: Passo de Mana (6 Pulos Aéreos)", Vector3.new(0, 12.6, -196), Vector3.new(0, 12.6, -150), Color3.fromRGB(48, 88, 72), Color3.fromRGB(215, 195, 125), Color3.fromRGB(215, 220, 225), Color3.fromRGB(120, 255, 185), "Aprender Passo de Mana ($8,000)", npcsFolder)

	-- Baús Ilha 1 (6 baús, incluindo caverna secreta e topo do campanário!)
	createTreasureChest("Chest_Hage_Dock", "Silver", Vector3.new(14, 3.8, 224), 180, chestsFolder)
	createTreasureChest("Chest_Hage_Tower", "Gold", Vector3.new(58, 13.2, 66), -90, chestsFolder)
	createTreasureChest("Chest_Hage_Belltower", "Gold", Vector3.new(-42, 27.5, 72), 0, chestsFolder)
	createTreasureChest("Chest_Hage_Cave1", "Gold", Vector3.new(-8, 12.6, -202), 45, chestsFolder)
	createTreasureChest("Chest_Hage_CaveArcane", "Arcane", Vector3.new(8, 12.6, -202), -45, chestsFolder)
	createTreasureChest("Chest_Hage_SkullTop", "Arcane", Vector3.new(12, 68, -210), 0, chestsFolder)
	task.wait()

	-- =========================================================
	-- ILHA 2: ILHA NEBULOSA DE SAUSSY (Centro: 980, 12, -260 | Nv. 75 - 175)
	-- =========================================================
	local saussy = Instance.new("Folder")
	saussy.Name = "SaussyIsland"
	saussy.Parent = world

	buildIslandFoundation(Vector3.new(980, 0, -260), 230, 12, Enum.Material.LeafyGrass, Enum.Material.Slate)
	Terrain:FillCylinder(CFrame.new(1080, 9, -260), 6, 75, Enum.Material.Snow)
	-- Penhasco Termal Elevado de Mereoleona (1065, 36, -135)
	Terrain:FillCylinder(CFrame.new(1065, 18, -135), 36, 42, Enum.Material.Basalt)
	Terrain:FillCylinder(CFrame.new(1065, 35, -135), 4, 36, Enum.Material.CrackedLava)
	Terrain:FillCylinder(CFrame.new(1065, 35.5, -135), 4, 28, Enum.Material.Slate)
	-- Escadaria de pedra subindo o Penhasco de Mereoleona
	for i = 1, 8 do
		block(CFrame.new(1018 + i * 3.5, 12 + i * 3.0, -135), Vector3.new(5, 3.2, 10), C.StoneDark, Enum.Material.Basalt, saussy)
	end

	buildDockAndBoat(Vector3.new(765, 0, -260), Vector3.new(-1, 0, 0), 12, saussy)
	buildIslandBeaconBanner(Vector3.new(980, 12, -260), "ILHA DE SAUSSY", "Nv. 75 – 175  •  Treinadora Mana Skin [J]", Color3.fromRGB(115, 225, 255), saussy)

	buildHouse(Vector3.new(865, 12, -310), Vector3.new(845, 12, -260), 14, 12, 10, Color3.fromRGB(195, 210, 225), C.RoofTeal, saussy)
	buildHouse(Vector3.new(1085, 12, -195), Vector3.new(1035, 12, -260), 14, 12, 10, Color3.fromRGB(195, 210, 225), C.RoofBlue, saussy)
	buildCrystal(Vector3.new(1145, 12, -260), Color3.fromRGB(140, 235, 255), 1.6, saussy)
	buildCrystal(Vector3.new(1085, 12, -355), Color3.fromRGB(140, 235, 255), 1.3, saussy)

	for _, pp in ipairs({ Vector3.new(885, 12, -145), Vector3.new(955, 12, -110), Vector3.new(965, 12, -395), Vector3.new(895, 12, -375), Vector3.new(1135, 12, -330) }) do
		buildTree(pp, 1.3, Color3.fromRGB(38, 112, 95), true, saussy)
	end

	buildGrindRing(Vector3.new(930, 12, -185), 34, Color3.fromRGB(255, 150, 65), false, nil, saussy)
	buildGrindRing(Vector3.new(1035, 12, -325), 34, Color3.fromRGB(120, 225, 255), false, nil, saussy)
	buildGrindRing(Vector3.new(1110, 12, -260), 30, Color3.fromRGB(145, 240, 255), true, "★ BOSS: HEATH GRICE [Nv. 170]", saussy)

	prompts.QuestSaussy = createNPC("QuestSaussy", "Magna Swing", "Missões de Saussy (Nv. 75 – 175)", Vector3.new(842, 12, -252), Vector3.new(810, 12, -260), Color3.fromRGB(38, 38, 48), Color3.fromRGB(20, 18, 25), Color3.fromRGB(185, 185, 198), Color3.fromRGB(255, 130, 40), "Pegar Missão", npcsFolder)
	prompts.TrainerMereoleona = createNPC("TrainerMereoleona", "Mestra Mereoleona Vermillion", "★ TREINADORA: Mana Skin [J] & Punhos Vermillion", Vector3.new(1068, 37.5, -135), Vector3.new(1030, 37.5, -135), Color3.fromRGB(185, 55, 28), Color3.fromRGB(245, 240, 230), Color3.fromRGB(245, 95, 35), Color3.fromRGB(255, 120, 35), "Treinar Mana Skin / Punhos", npcsFolder)

	createTreasureChest("Chest_Saussy_Dock", "Silver", Vector3.new(750, 3.8, -248), 90, chestsFolder)
	createTreasureChest("Chest_Saussy_Ice", "Gold", Vector3.new(1148, 12, -285), -90, chestsFolder)
	createTreasureChest("Chest_Saussy_Cliff", "Arcane", Vector3.new(1082, 37.5, -125), -120, chestsFolder)
	createTreasureChest("Chest_Saussy_Woods", "Gold", Vector3.new(950, 12, -390), 0, chestsFolder)
	task.wait()

	-- =========================================================
	-- ILHA 3: MASMORRA ANTIGA DE CRISTAL (Centro: 380, 14, -1180 | Nv. 175 - 300)
	-- =========================================================
	local dungeon = Instance.new("Folder")
	dungeon.Name = "DungeonIsland"
	dungeon.Parent = world

	buildIslandFoundation(Vector3.new(380, 0, -1180), 235, 14, Enum.Material.Slate, Enum.Material.Basalt)
	buildDockAndBoat(Vector3.new(380, 0, -955), Vector3.new(0, 0, 1), 14, dungeon)
	buildIslandBeaconBanner(Vector3.new(380, 14, -1180), "MASMORRA DE CRISTAL", "Nv. 175 – 300  •  Relíquia Demon-Dweller", Color3.fromRGB(80, 235, 255), dungeon)

	-- Portão Dourado Monumental da Masmorra
	block(CFrame.new(360, 28, -1010), Vector3.new(8, 28, 8), C.StoneDark, Enum.Material.Slate, dungeon)
	block(CFrame.new(400, 28, -1010), Vector3.new(8, 28, 8), C.StoneDark, Enum.Material.Slate, dungeon)
	block(CFrame.new(380, 44, -1010), Vector3.new(54, 6, 10), C.Gold, Enum.Material.Metal, dungeon)

	-- Pilares e Cristais Gigantes da Masmorra
	for i = 0, 4 do
		local zz = -1060 - i * 62
		for _, s in ipairs({ -1, 1 }) do
			local cx = 380 + s * 115
			block(CFrame.new(cx, 28, zz), Vector3.new(10, 28, 10), Color3.fromRGB(52, 62, 92), Enum.Material.Brick, dungeon)
			buildCrystal(Vector3.new(380 + s * 96, 14, zz + 18), if i % 2 == 0 then C.Mana else C.Gold, 1.8, dungeon)
		end
	end

	-- CÂMARA DO TESOURO SECRETA DA MASMORRA (235, 14, -1245) — Altar da Espada Demon-Dweller!
	local vaultCenter = Vector3.new(235, 14, -1245)
	cyl(vaultCenter + Vector3.new(0, 0.4, 0), 24, 0.8, C.Gold, Enum.Material.Marble, dungeon)
	local pedestal = block(CFrame.new(vaultCenter + Vector3.new(0, 2.2, 0)), Vector3.new(5, 3.6, 5), C.StoneDark, Enum.Material.Marble, dungeon)
	local relicSword = block(CFrame.new(vaultCenter + Vector3.new(0, 6.5, 0)) * CFrame.Angles(0, 0, math.rad(180)), Vector3.new(1.1, 6.2, 0.28), Color3.fromRGB(28, 22, 34), Enum.Material.Metal, dungeon)
	addLight(relicSword, C.Crimson, 28, 1.8)
	addLabel(relicSword, "★ RELÍQUIA: DEMON-DWELLER", "2ª Espada de Anti-Magia", C.Crimson, 5, 160)

	local swordPrompt = Instance.new("ProximityPrompt")
	swordPrompt.Name = "NPCPrompt"
	swordPrompt.ObjectText = "Espada Demon-Dweller"
	swordPrompt.ActionText = "Despertar Relíquia ($220,000 Yul)"
	swordPrompt.HoldDuration = 0
	swordPrompt.MaxActivationDistance = 15
	swordPrompt.RequiresLineOfSight = false
	swordPrompt.KeyboardKeyCode = Enum.KeyCode.F
	swordPrompt.Parent = pedestal
	prompts.DemonDwellerAltar = swordPrompt

	buildGrindRing(Vector3.new(315, 14, -1125), 34, C.Gold, false, nil, dungeon)
	buildGrindRing(Vector3.new(445, 14, -1220), 34, C.Mana, false, nil, dungeon)
	buildGrindRing(Vector3.new(380, 14, -1330), 34, C.Mana, true, "★ BOSS: MARS DE DIAMOND [Nv. 295]", dungeon)

	prompts.QuestDungeon = createNPC("QuestDungeon", "Luck Voltia", "Missões da Masmorra (Nv. 175 – 300)", Vector3.new(396, 14, -992), Vector3.new(380, 14, -965), Color3.fromRGB(45, 88, 145), Color3.fromRGB(20, 18, 25), Color3.fromRGB(245, 215, 85), C.Mana, "Pegar Missão", npcsFolder)

	createTreasureChest("Chest_Dungeon_Vault1", "Gold", vaultCenter + Vector3.new(-10, 0.8, -8), 30, chestsFolder)
	createTreasureChest("Chest_Dungeon_Vault2", "Gold", vaultCenter + Vector3.new(10, 0.8, -8), -30, chestsFolder)
	createTreasureChest("Chest_Dungeon_VaultArcane", "Arcane", vaultCenter + Vector3.new(0, 0.8, -14), 0, chestsFolder)
	createTreasureChest("Chest_Dungeon_Boss", "Gold", Vector3.new(380, 14, -1382), 0, chestsFolder)
	task.wait()

	-- =========================================================
	-- ILHA 4: CAPITAL REAL DE CLOVER & QG TOUROS NEGROS (Centro: -980, 14, -320 | Nv. 300 - 450 & HUB)
	-- =========================================================
	local capital = Instance.new("Folder")
	capital.Name = "CapitalIsland"
	capital.Parent = world

	buildIslandFoundation(Vector3.new(-980, 0, -320), 275, 14, Enum.Material.Pavement, Enum.Material.Limestone)
	-- Terraço elevado do Palácio Real (-930, 30, -490)
	Terrain:FillCylinder(CFrame.new(-930, 22, -490), 16, 78, Enum.Material.Marble)
	-- Bosque verde do QG dos Touros Negros (-885, 14, -155)
	Terrain:FillCylinder(CFrame.new(-885, 11, -155), 6, 75, Enum.Material.Grass)

	buildDockAndBoat(Vector3.new(-715, 0, -320), Vector3.new(1, 0, 0), 14, capital)
	buildIslandBeaconBanner(Vector3.new(-980, 14, -320), "CAPITAL DE CLOVER", "Hub Real & Nv. 300 – 450  •  QG Touros Negros (Ki)", C.Gold, capital)

	-- Fonte do Trevo Real (-915, 14, -320)
	cyl(Vector3.new(-915, 15.2, -320), 14, 2.4, C.Stone, Enum.Material.Marble, capital)
	cyl(Vector3.new(-915, 15.8, -320), 12, 1.6, C.Mana, Enum.Material.Neon, capital, { Transparency = 0.28, CanCollide = false })
	local capSpire = cyl(Vector3.new(-915, 24, -320), 1.4, 16, C.Gold, Enum.Material.Metal, capital)
	addLabel(capSpire, "PRAÇA REAL DE CLOVER", "Zona Segura — Mercador de Grimórios & Portais", C.Gold, 11, 200)

	-- Palácio Real de Torres Azuis no Terraço Norte (-930, 30, -505)
	block(CFrame.new(-930, 48, -505), Vector3.new(54, 36, 32), C.Stone, Enum.Material.Limestone, capital)
	buildRoundTower(Vector3.new(-930, 30, -510), 10, 62, C.Stone, C.RoofBlue, 26, capital)
	buildRoundTower(Vector3.new(-960, 30, -495), 6.5, 42, C.Stone, C.RoofTeal, 18, capital)
	buildRoundTower(Vector3.new(-900, 30, -495), 6.5, 42, C.Stone, C.RoofTeal, 18, capital)
	for i = 1, 8 do
		block(CFrame.new(-930, 14 + i * 2.0, -408 - i * 3.0), Vector3.new(20, 2.2, 4), C.Stone, Enum.Material.Marble, capital)
	end

	-- Casas nobres da Capital
	buildHouse(Vector3.new(-870, 14, -385), Vector3.new(-915, 14, -320), 16, 13, 15, C.Stone, C.RoofBlue, capital)
	buildHouse(Vector3.new(-965, 14, -385), Vector3.new(-915, 14, -320), 16, 13, 15, C.StoneWarm, C.RoofRed, capital)

	-- QG DOS TOUROS NEGROS (-885, 14, -145) — Torre Torta + Capitão Yami!
	local bullsPos = Vector3.new(-885, 14, -135)
	block(CFrame.new(bullsPos + Vector3.new(0, 9, 0)) * CFrame.Angles(0, math.rad(15), 0), Vector3.new(26, 18, 22), Color3.fromRGB(54, 48, 62), Enum.Material.Brick, capital)
	local crooked = block(CFrame.new(bullsPos + Vector3.new(-8, 26, 4)) * CFrame.Angles(math.rad(6), math.rad(12), math.rad(9)), Vector3.new(11, 26, 11), Color3.fromRGB(42, 38, 50), Enum.Material.Cobblestone, capital)
	addLabel(crooked, "QG DOS TOUROS NEGROS", "Capitão Yami: Sentido de Ki [H], Katana & Manto!", Color3.fromRGB(185, 110, 255), 16, 220)
	buildTree(Vector3.new(-835, 14, -145), 1.2, Color3.fromRGB(52, 142, 66), false, capital)
	buildTree(Vector3.new(-935, 14, -140), 1.25, Color3.fromRGB(52, 142, 66), false, capital)

	-- Distrito Oeste em Batalha (Invasão de Rades)
	buildGrindRing(Vector3.new(-1095, 14, -215), 35, Color3.fromRGB(185, 95, 255), false, nil, capital)
	buildGrindRing(Vector3.new(-1125, 14, -425), 35, C.Gold, false, nil, capital)
	buildGrindRing(Vector3.new(-1175, 14, -320), 32, Color3.fromRGB(195, 95, 255), true, "★ BOSS: RADES SPIRITO [Nv. 445]", capital)

	-- NPCs Ilha 4
	prompts.CapitaoYami = createNPC("CapitaoYami", "Capitão Yami Sukehiro", "★ TREINADOR: Ki [H], Artes de Ki, Katana & Manto", Vector3.new(-885, 14, -162), Vector3.new(-915, 14, -320), Color3.fromRGB(238, 238, 240), Color3.fromRGB(20, 18, 26), Color3.fromRGB(20, 20, 24), Color3.fromRGB(180, 95, 255), "Treinar Ki / Loja Touros Negros", npcsFolder)
	prompts.DealerCapital = createNPC("DealerCapital", "Julius & Marx (Estoque Real)", "Gacha & Estoque Direto de Grimórios", Vector3.new(-895, 14, -305), Vector3.new(-915, 14, -320), Color3.fromRGB(240, 236, 225), C.RoofBlue, C.Gold, C.Gold, "Grimórios (Giro & Estoque)", npcsFolder)
	prompts.QuestCapital = createNPC("QuestCapital", "Comandante Klaus", "Missões da Capital (Nv. 300 – 450)", Vector3.new(-955, 14, -320), Vector3.new(-915, 14, -320), Color3.fromRGB(48, 75, 135), C.Gold, Color3.fromRGB(75, 145, 215), C.Mana, "Pegar Missão", npcsFolder)
	prompts.FinralCapital = createNPC("FinralCapital", "Finral Roulacase", "Portais Espaciais entre Ilhas", Vector3.new(-860, 14, -320), Vector3.new(-915, 14, -320), Color3.fromRGB(45, 58, 48), Color3.fromRGB(20, 18, 26), Color3.fromRGB(108, 72, 48), Color3.fromRGB(185, 120, 255), "Viajar entre Ilhas", npcsFolder)

	createTreasureChest("Chest_Cap_Palace", "Arcane", Vector3.new(-930, 30, -475), 0, chestsFolder)
	createTreasureChest("Chest_Cap_Bulls", "Gold", Vector3.new(-862, 14, -125), -45, chestsFolder)
	createTreasureChest("Chest_Cap_Dock", "Silver", Vector3.new(-735, 14, -300), -90, chestsFolder)
	createTreasureChest("Chest_Cap_West", "Gold", Vector3.new(-1215, 14, -320), 90, chestsFolder)
	task.wait()

	-- =========================================================
	-- ILHA 5: SANTUÁRIO DE SEPHIRAH & RUÍNAS ÉLFICAS (Centro: -1120, 14, -1380 | Nv. 450 - 575)
	-- =========================================================
	local sephirah = Instance.new("Folder")
	sephirah.Name = "SephirahIsland"
	sephirah.Parent = world

	buildIslandFoundation(Vector3.new(-1120, 0, -1380), 225, 14, Enum.Material.Marble, Enum.Material.Limestone)
	buildDockAndBoat(Vector3.new(-910, 0, -1260), Vector3.new(1, 0, 1), 14, sephirah)
	buildIslandBeaconBanner(Vector3.new(-1120, 14, -1380), "SANTUÁRIO DE SEPHIRAH", "Nv. 450 – 575  •  Vetto & Patri (Magia de Luz)", Color3.fromRGB(255, 205, 85), sephirah)

	-- Altar Elevado de Sephirah (-1245, 24, -1455) + Olho Gigante Flutuante
	block(CFrame.new(-1245, 19, -1455), Vector3.new(68, 10, 68), Color3.fromRGB(238, 234, 220), Enum.Material.Marble, sephirah)
	for i = 1, 5 do
		block(CFrame.new(-1206 + i * 3, 14 + (6 - i) * 1.8, -1455), Vector3.new(4, 2, 16), C.Gold, Enum.Material.Marble, sephirah)
	end
	for i = 0, 5 do
		local a = (i / 6) * math.pi * 2
		buildCrystal(Vector3.new(-1245 + math.cos(a) * 34, 24, -1455 + math.sin(a) * 34), if i % 2 == 0 then C.Gold else C.Crimson, 1.35, sephirah)
	end
	local eyeBall = ball(Vector3.new(-1245, 84, -1455), 32, Color3.fromRGB(245, 236, 210), Enum.Material.Neon, sephirah, DECOR)
	ball(Vector3.new(-1230, 84, -1445), 13, C.Crimson, Enum.Material.Neon, sephirah, DECOR)
	addLight(eyeBall, C.Gold, 95, 1.8)

	buildGrindRing(Vector3.new(-1080, 14, -1375), 35, C.Crimson, false, nil, sephirah)
	buildGrindRing(Vector3.new(-1190, 14, -1350), 30, Color3.fromRGB(255, 130, 45), true, "★ BOSS: VETTO, O DESESPERO [Nv. 535]", sephirah)
	buildGrindRing(Vector3.new(-1245, 24, -1455), 30, C.Gold, true, "★ BOSS: PATRI (MAGIA DE LUZ) [Nv. 575]", sephirah)

	prompts.QuestSephirah = createNPC("QuestSephirah", "Noelle Silva", "Missões de Sephirah (Nv. 450 – 575)", Vector3.new(-990, 14, -1295), Vector3.new(-945, 14, -1275), Color3.fromRGB(235, 240, 255), Color3.fromRGB(22, 20, 30), Color3.fromRGB(225, 230, 242), Color3.fromRGB(80, 185, 255), "Pegar Missão", npcsFolder)

	createTreasureChest("Chest_Seph_1", "Gold", Vector3.new(-1040, 14, -1495), 0, chestsFolder)
	createTreasureChest("Chest_Seph_2", "Gold", Vector3.new(-1245, 24, -1485), 0, chestsFolder)
	createTreasureChest("Chest_Seph_Arcane", "Arcane", Vector3.new(-1285, 14, -1315), 45, chestsFolder)
	task.wait()

	-- =========================================================
	-- ILHA 6: PALÁCIO DAS SOMBRAS — CIDADELA FINAL (Centro: -180, 56, -2120 | Nv. 575 - 700 MAX)
	-- =========================================================
	local palace = Instance.new("Folder")
	palace.Name = "ShadowPalaceIsland"
	palace.Parent = world

	buildIslandFoundation(Vector3.new(-180, 0, -2120), 250, 12, Enum.Material.Basalt, Enum.Material.Basalt)
	Terrain:FillCylinder(CFrame.new(-180, 9, -2120), 6, 165, Enum.Material.CrackedLava)
	buildDockAndBoat(Vector3.new(-180, 0, -1865), Vector3.new(0, 0, 1), 12, palace)
	buildIslandBeaconBanner(Vector3.new(-180, 56, -2120), "PALÁCIO DAS SOMBRAS", "Nv. 575 – 700 MAX  •  ☠ RAID BOSS ZAGRED", C.Crimson, palace)

	-- Cidadela Suspensa de Obsidiana em Y = 56!
	block(CFrame.new(-180, 54, -2125), Vector3.new(290, 4, 380), C.Obsidian, Enum.Material.Basalt, palace)
	for _, px in ipairs({ -295, -180, -65 }) do
		for _, pz in ipairs({ -2280, -2120, -1965 }) do
			cyl(Vector3.new(px, 28, pz), 9, 52, Color3.fromRGB(32, 22, 42), Enum.Material.Basalt, palace)
		end
	end
	-- Escadaria colossal subindo da base vulcânica (Y=12) até a Cidadela (Y=56)
	for i = 1, 16 do
		local t = i / 16
		local sy = 12 + t * 44
		local sz = -1880 - t * 55
		block(CFrame.new(-180, sy * 0.5 + 6, sz), Vector3.new(26, sy - 10, 5), Color3.fromRGB(36, 24, 46), Enum.Material.Basalt, palace)
	end

	-- Monólitos carmesim e Trono de Zagred (-180, 56, -2235)
	for i = 0, 7 do
		local a = (i / 8) * math.pi * 2
		local mp = Vector3.new(-180 + math.cos(a) * 68, 76, -2235 + math.sin(a) * 68)
		local mono = block(CFrame.new(mp), Vector3.new(7, 40, 7), C.Obsidian, Enum.Material.Slate, palace)
		local rune = block(CFrame.new(mp + Vector3.new(0, 0, 3.6)), Vector3.new(1.2, 30, 0.4), C.Crimson, Enum.Material.Neon, palace, DECOR)
		if i % 2 == 0 then
			addLight(rune, C.Crimson, 36, 1.5)
		end
		mono.Name = "ShadowPillar"
	end
	-- Feixe abissal vermelho no céu
	cyl(Vector3.new(-180, 195, -2235), 2.5, 260, C.Crimson, Enum.Material.Neon, palace, {
		Transparency = 0.72,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	})

	buildGrindRing(Vector3.new(-180, 56, -2065), 38, C.Crimson, false, nil, palace)
	buildGrindRing(Vector3.new(-180, 56, -2235), 44, C.Crimson, true, "☠ RAID BOSS: ZAGRED (MAGIA DE PALAVRAS) [Nv. 700]", palace)

	prompts.QuestShadow = createNPC("QuestShadow", "Secre Swallowtail (Nero)", "Missões Finais (Nv. 575 – 700)", Vector3.new(-162, 56, -1952), Vector3.new(-180, 56, -1930), Color3.fromRGB(24, 22, 32), C.Crimson, Color3.fromRGB(22, 22, 30), C.Crimson, "Pegar Missão Final", npcsFolder)
	prompts.FinralShadow = createNPC("FinralShadow", "Portal de Retorno (Finral)", "Viagem entre Ilhas", Vector3.new(-198, 56, -1952), Vector3.new(-180, 56, -1930), Color3.fromRGB(45, 58, 48), Color3.fromRGB(20, 18, 26), Color3.fromRGB(108, 72, 48), Color3.fromRGB(185, 120, 255), "Viajar entre Ilhas", npcsFolder)

	createTreasureChest("Chest_Shadow_1", "Gold", Vector3.new(-285, 56, -2045), 90, chestsFolder)
	createTreasureChest("Chest_Shadow_2", "Gold", Vector3.new(-75, 56, -2045), -90, chestsFolder)
	createTreasureChest("Chest_Shadow_Throne1", "Arcane", Vector3.new(-215, 56, -2295), 25, chestsFolder)
	createTreasureChest("Chest_Shadow_Throne2", "Arcane", Vector3.new(-145, 56, -2295), -25, chestsFolder)

	return {
		Prompts = prompts,
		ChestsFolder = chestsFolder,
		EnemySpawns = WorldBuilder.GetEnemySpawns(),
	}
end

-- =========================================================
-- CLUSTERS DE MOBS AGRUPADOS PARA GRIND GOSTOSO ESTILO BLOX FRUITS!
-- =========================================================
local function cluster(center: Vector3, count: number, radius: number): { Vector3 }
	local pts = {}
	for i = 1, count do
		local a = ((i - 1) / count) * math.pi * 2
		table.insert(pts, center + Vector3.new(math.cos(a) * radius, 3, math.sin(a) * radius))
	end
	return pts
end

function WorldBuilder.GetEnemySpawns(): { [string]: { Vector3 } }
	return {
		-- Ilha 1: Hage
		HageBandit = cluster(Vector3.new(-85, 12, -55), 5, 16),
		GrimoireThief = cluster(Vector3.new(95, 12, -65), 5, 16),
		Revchi = { Vector3.new(0, 15, -145) },

		-- Ilha 2: Saussy
		ManaBoar = cluster(Vector3.new(930, 12, -185), 6, 17),
		IceCultist = cluster(Vector3.new(1035, 12, -325), 6, 17),
		HeathGrice = { Vector3.new(1110, 15, -260) },

		-- Ilha 3: Masmorra
		DungeonGolem = cluster(Vector3.new(315, 14, -1125), 6, 18),
		DiamondMage = cluster(Vector3.new(445, 14, -1220), 6, 18),
		Mars = { Vector3.new(380, 17, -1330) },

		-- Ilha 4: Capital
		CorpseKnight = cluster(Vector3.new(-1095, 14, -215), 6, 18),
		RogueRoyalKnight = cluster(Vector3.new(-1125, 14, -425), 6, 18),
		RadesBoss = { Vector3.new(-1175, 17, -320) },

		-- Ilha 5: Sephirah
		MidnightFanatic = cluster(Vector3.new(-1080, 14, -1375), 6, 18),
		Vetto = { Vector3.new(-1190, 17, -1350) },
		Patri = { Vector3.new(-1245, 27, -1455) },

		-- Ilha 6: Palácio das Sombras
		DarkDisciple = cluster(Vector3.new(-180, 56, -2065), 6, 19),
		Zagred = { Vector3.new(-180, 60, -2235) },
	}
end

return WorldBuilder
