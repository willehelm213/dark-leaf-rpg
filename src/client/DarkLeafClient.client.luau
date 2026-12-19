--!strict
-- Cliente Dark Leaf: HUD estilo Black Clover, Menus (Grimório, Atributos, Patente & Loja, Portais),
-- Bússola 3D do Modo História, Diálogos, Pulo Duplo, Corrida, Dash e Efeitos Visuais de Magias (VFX)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local camera = Workspace.CurrentCamera

local Config = require(ReplicatedStorage:WaitForChild("DarkLeafShared"):WaitForChild("DarkLeafConfig"))
local remotes = ReplicatedStorage:WaitForChild("DarkLeafRemotes")
local combatRemote = remotes:WaitForChild("CombatInput") :: RemoteEvent
local menuActionRemote = remotes:WaitForChild("MenuAction") :: RemoteEvent
local stateRemote = remotes:WaitForChild("StateSync") :: RemoteEvent
local notifyRemote = remotes:WaitForChild("Notification") :: RemoteEvent
local vfxRemote = remotes:WaitForChild("SpellVFX") :: RemoteEvent
local openMenuRemote = remotes:WaitForChild("OpenMenu") :: RemoteEvent
local dialogueRemote = remotes:WaitForChild("Dialogue") :: RemoteEvent

-- Pasta local para efeitos visuais (ignorada pelo raycast de mira)
local vfxFolder = Workspace:FindFirstChild("DarkLeafClientVFX") :: Folder?
if not vfxFolder then
	vfxFolder = Instance.new("Folder")
	vfxFolder.Name = "DarkLeafClientVFX"
	vfxFolder.Parent = Workspace
end

-- Estado sincronizado com o servidor
local state: any = {
	Level = 1,
	XP = 0,
	MaxXP = 85,
	Yul = Config.StartingYul,
	Spins = Config.StartingSpins,
	MeritStars = 0,
	RankIndex = 1,
	StatPoints = 3,
	Stats = { STR = 1, MAG = 1, MANA = 1, VIT = 1, AGI = 1 },
	GrimoireId = nil,
	UnlockedGrimoires = {},
	EquippedArtifact = "wooden_staff",
	OwnedArtifacts = { wooden_staff = true },
	ChapterIndex = 1,
	StepIndex = 1,
	StepProgress = 0,
	StoryCompleted = false,
	Computed = {
		MaxHP = 115,
		MaxMana = 100,
		ManaRegen = 10,
		EffectiveSTR = 17,
		EffectiveMAG = 17,
		CritChance = 0.10,
		CritMult = 1.55,
		CooldownMult = 1.0,
		DefenseMult = 1.0,
		WalkSpeed = 17,
		VisualScale = 1.0,
		RankMult = 1.0,
	},
}

local cdEndTimes: { [string]: number } = {
	Z = 0,
	X = 0,
	C = 0,
	R = 0,
	V = 0,
	Dash = 0,
}

-- =========================================================
-- UTILITÁRIOS DE UI
-- =========================================================
local gui = Instance.new("ScreenGui")
gui.Name = "DarkLeafUI"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = playerGui

local function corner(inst: Instance, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = inst
end

local function border(inst: Instance, col: Color3, thick: number?)
	local s = Instance.new("UIStroke")
	s.Color = col
	s.Thickness = thick or 1.5
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = inst
	return s
end

-- =========================================================
-- 1. MARCADOR 3D DE OBJETIVO DO MODO HISTÓRIA (Bússola no Mundo)
-- =========================================================
local objectiveAnchor = Instance.new("Part")
objectiveAnchor.Name = "StoryObjectiveMarker"
objectiveAnchor.Anchored = true
objectiveAnchor.CanCollide = false
objectiveAnchor.CanQuery = false
objectiveAnchor.Transparency = 1
objectiveAnchor.Size = Vector3.new(1, 1, 1)
objectiveAnchor.Position = Vector3.new(-18, 6, 258)
objectiveAnchor.Parent = vfxFolder

local markerBill = Instance.new("BillboardGui")
markerBill.Size = UDim2.fromOffset(150, 52)
markerBill.AlwaysOnTop = true
markerBill.MaxDistance = 3000
markerBill.Parent = objectiveAnchor

local markerFrame = Instance.new("Frame")
markerFrame.Size = UDim2.fromScale(1, 1)
markerFrame.BackgroundColor3 = Color3.fromRGB(16, 15, 24)
markerFrame.BackgroundTransparency = 0.18
markerFrame.Parent = markerBill
corner(markerFrame, 10)
border(markerFrame, Color3.fromRGB(255, 210, 70), 2)

local markerTitle = Instance.new("TextLabel")
markerTitle.Size = UDim2.new(1, -8, 0.52, 0)
markerTitle.Position = UDim2.fromOffset(4, 2)
markerTitle.BackgroundTransparency = 1
markerTitle.Text = "✦ HISTÓRIA"
markerTitle.TextColor3 = Color3.fromRGB(255, 215, 75)
markerTitle.Font = Enum.Font.GothamBold
markerTitle.TextSize = 13
markerTitle.Parent = markerFrame

local markerDistLbl = Instance.new("TextLabel")
markerDistLbl.Size = UDim2.new(1, -8, 0.44, 0)
markerDistLbl.Position = UDim2.new(0, 4, 0.52, 0)
markerDistLbl.BackgroundTransparency = 1
markerDistLbl.Text = "0m"
markerDistLbl.TextColor3 = Color3.fromRGB(235, 240, 250)
markerDistLbl.Font = Enum.Font.GothamBold
markerDistLbl.TextSize = 13
markerDistLbl.Parent = markerFrame

-- =========================================================
-- 2. PAINEL DE STATUS (Inferior Esquerdo — Vida, Mana, XP, Patente)
-- =========================================================
local statusFrame = Instance.new("Frame")
statusFrame.Size = UDim2.fromOffset(315, 142)
statusFrame.Position = UDim2.new(0, 16, 1, -158)
statusFrame.BackgroundColor3 = Color3.fromRGB(15, 15, 22)
statusFrame.BackgroundTransparency = 0.12
statusFrame.Parent = gui
corner(statusFrame, 12)
local statusStroke = border(statusFrame, Color3.fromRGB(225, 180, 65), 1.8)

local rankHeader = Instance.new("TextLabel")
rankHeader.Size = UDim2.new(1, -20, 0, 20)
rankHeader.Position = UDim2.fromOffset(10, 6)
rankHeader.BackgroundTransparency = 1
rankHeader.Text = "♣ Aldeão de Hage"
rankHeader.TextColor3 = Color3.fromRGB(255, 215, 85)
rankHeader.Font = Enum.Font.GothamBold
rankHeader.TextSize = 14
rankHeader.TextXAlignment = Enum.TextXAlignment.Left
rankHeader.Parent = statusFrame

local currencyLine = Instance.new("TextLabel")
currencyLine.Size = UDim2.new(1, -20, 0, 18)
currencyLine.Position = UDim2.fromOffset(10, 25)
currencyLine.BackgroundTransparency = 1
currencyLine.Text = "Nv. 1   |   150 Yul   |   0★ Mérito   |   5 Giros"
currencyLine.TextColor3 = Color3.fromRGB(215, 220, 232)
currencyLine.Font = Enum.Font.GothamBold
currencyLine.TextSize = 12
currencyLine.TextXAlignment = Enum.TextXAlignment.Left
currencyLine.Parent = statusFrame

local function makeBar(yPos: number, height: number, bgCol: Color3, fillCol: Color3, initText: string)
	local bg = Instance.new("Frame")
	bg.Size = UDim2.new(1, -20, 0, height)
	bg.Position = UDim2.fromOffset(10, yPos)
	bg.BackgroundColor3 = bgCol
	bg.Parent = statusFrame
	corner(bg, 7)

	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = fillCol
	fill.Parent = bg
	corner(fill, 7)

	local txt = Instance.new("TextLabel")
	txt.Size = UDim2.fromScale(1, 1)
	txt.BackgroundTransparency = 1
	txt.Text = initText
	txt.TextColor3 = Color3.new(1, 1, 1)
	txt.TextStrokeTransparency = 0.45
	txt.Font = Enum.Font.GothamBold
	txt.TextSize = 12
	txt.Parent = bg
	return fill, txt
end

local hpFill, hpText = makeBar(49, 24, Color3.fromRGB(45, 18, 24), Color3.fromRGB(225, 50, 68), "VIDA: 115 / 115")
local manaFill, manaText = makeBar(78, 24, Color3.fromRGB(18, 28, 52), Color3.fromRGB(60, 155, 255), "MANA: 100 / 100")
local xpFill, xpText = makeBar(107, 18, Color3.fromRGB(34, 30, 18), Color3.fromRGB(235, 185, 55), "XP: 0 / 85")

local moveHint = Instance.new("TextLabel")
moveHint.Size = UDim2.new(1, -20, 0, 14)
moveHint.Position = UDim2.fromOffset(10, 126)
moveHint.BackgroundTransparency = 1
moveHint.Text = "[Shift] Correr  •  [2x Espaço] Pulo Duplo  •  [F] Interagir"
moveHint.TextColor3 = Color3.fromRGB(150, 158, 178)
moveHint.Font = Enum.Font.Gotham
moveHint.TextSize = 10
moveHint.TextXAlignment = Enum.TextXAlignment.Left
moveHint.Parent = statusFrame

-- =========================================================
-- 3. BARRA DE MAGIAS DO GRIMÓRIO (Inferior Central)
-- =========================================================
local hotbar = Instance.new("Frame")
hotbar.Size = UDim2.fromOffset(670, 78)
hotbar.Position = UDim2.new(0.5, -335, 1, -94)
hotbar.BackgroundColor3 = Color3.fromRGB(15, 15, 22)
hotbar.BackgroundTransparency = 0.14
hotbar.Parent = gui
corner(hotbar, 12)
local hotbarStroke = border(hotbar, Color3.fromRGB(145, 130, 95), 1.6)

type SlotUI = {
	Button: TextButton,
	Stroke: UIStroke,
	KeyLabel: TextLabel,
	NameLabel: TextLabel,
	SubLabel: TextLabel,
	CdOverlay: TextLabel,
}

local slots: { [string]: SlotUI } = {}
local slotOrder = {
	{ Id = "M1", Key = "[Clique]" },
	{ Id = "Z", Key = "[Z]" },
	{ Id = "X", Key = "[X]" },
	{ Id = "C", Key = "[C]" },
	{ Id = "R", Key = "[R] Ult" },
	{ Id = "V", Key = "[V] Modo" },
	{ Id = "Q", Key = "[Q] Def" },
	{ Id = "Dash", Key = "[E]" },
}

for idx, info in ipairs(slotOrder) do
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.fromOffset(76, 62)
	btn.Position = UDim2.fromOffset(10 + (idx - 1) * 82, 8)
	btn.BackgroundColor3 = Color3.fromRGB(26, 28, 38)
	btn.Text = ""
	btn.Parent = hotbar
	corner(btn, 9)
	local st = border(btn, Color3.fromRGB(190, 170, 110), 1.5)

	local kl = Instance.new("TextLabel")
	kl.Size = UDim2.new(1, -4, 0, 16)
	kl.Position = UDim2.fromOffset(2, 3)
	kl.BackgroundTransparency = 1
	kl.Text = info.Key
	kl.TextColor3 = Color3.fromRGB(255, 215, 95)
	kl.Font = Enum.Font.GothamBold
	kl.TextSize = 11
	kl.Parent = btn

	local nl = Instance.new("TextLabel")
	nl.Size = UDim2.new(1, -6, 0, 28)
	nl.Position = UDim2.fromOffset(3, 19)
	nl.BackgroundTransparency = 1
	nl.Text = "Bloqueado"
	nl.TextColor3 = Color3.new(1, 1, 1)
	nl.Font = Enum.Font.GothamBold
	nl.TextSize = 10
	nl.TextWrapped = true
	nl.Parent = btn

	local sl = Instance.new("TextLabel")
	sl.Size = UDim2.new(1, -4, 0, 13)
	sl.Position = UDim2.fromOffset(2, 47)
	sl.BackgroundTransparency = 1
	sl.Text = ""
	sl.TextColor3 = Color3.fromRGB(140, 195, 255)
	sl.Font = Enum.Font.Gotham
	sl.TextSize = 10
	sl.Parent = btn

	local cd = Instance.new("TextLabel")
	cd.Size = UDim2.fromScale(1, 1)
	cd.BackgroundColor3 = Color3.fromRGB(8, 8, 12)
	cd.BackgroundTransparency = 0.3
	cd.Text = ""
	cd.TextColor3 = Color3.new(1, 1, 1)
	cd.Font = Enum.Font.GothamBold
	cd.TextSize = 16
	cd.Visible = false
	cd.Parent = btn
	corner(cd, 9)

	slots[info.Id] = {
		Button = btn,
		Stroke = st,
		KeyLabel = kl,
		NameLabel = nl,
		SubLabel = sl,
		CdOverlay = cd,
	}
end

-- =========================================================
-- 4. RASTREADOR DO MODO HISTÓRIA (Superior Direito)
-- =========================================================
local storyPanel = Instance.new("Frame")
storyPanel.Size = UDim2.fromOffset(300, 108)
storyPanel.Position = UDim2.new(1, -316, 0, 16)
storyPanel.BackgroundColor3 = Color3.fromRGB(15, 15, 22)
storyPanel.BackgroundTransparency = 0.14
storyPanel.Parent = gui
corner(storyPanel, 12)
border(storyPanel, Color3.fromRGB(245, 200, 75), 1.8)

local storyHeader = Instance.new("TextLabel")
storyHeader.Size = UDim2.new(1, -18, 0, 22)
storyHeader.Position = UDim2.fromOffset(10, 6)
storyHeader.BackgroundTransparency = 1
storyHeader.Text = "MODO HISTÓRIA — DARK LEAF"
storyHeader.TextColor3 = Color3.fromRGB(255, 215, 80)
storyHeader.Font = Enum.Font.GothamBold
storyHeader.TextSize = 13
storyHeader.TextXAlignment = Enum.TextXAlignment.Left
storyHeader.Parent = storyPanel

local storyDesc = Instance.new("TextLabel")
storyDesc.Size = UDim2.new(1, -18, 0, 48)
storyDesc.Position = UDim2.fromOffset(10, 29)
storyDesc.BackgroundTransparency = 1
storyDesc.Text = "Carregando objetivo..."
storyDesc.TextColor3 = Color3.fromRGB(232, 235, 244)
storyDesc.Font = Enum.Font.Gotham
storyDesc.TextSize = 12
storyDesc.TextWrapped = true
storyDesc.TextXAlignment = Enum.TextXAlignment.Left
storyDesc.TextYAlignment = Enum.TextYAlignment.Top
storyDesc.Parent = storyPanel

local storyProg = Instance.new("TextLabel")
storyProg.Size = UDim2.new(1, -18, 0, 20)
storyProg.Position = UDim2.fromOffset(10, 81)
storyProg.BackgroundTransparency = 1
storyProg.Text = "Siga o marcador dourado ✦ na tela"
storyProg.TextColor3 = Color3.fromRGB(125, 225, 155)
storyProg.Font = Enum.Font.GothamBold
storyProg.TextSize = 12
storyProg.TextXAlignment = Enum.TextXAlignment.Left
storyProg.Parent = storyPanel

-- =========================================================
-- 5. NOTIFICAÇÕES E CAIXA DE DIÁLOGO DE HISTÓRIA
-- =========================================================
local notifyBanner = Instance.new("TextLabel")
notifyBanner.Size = UDim2.fromOffset(520, 40)
notifyBanner.Position = UDim2.new(0.5, -260, 0, 16)
notifyBanner.BackgroundColor3 = Color3.fromRGB(14, 14, 22)
notifyBanner.BackgroundTransparency = 1
notifyBanner.Text = ""
notifyBanner.TextColor3 = Color3.fromRGB(255, 220, 90)
notifyBanner.TextTransparency = 1
notifyBanner.Font = Enum.Font.GothamBold
notifyBanner.TextSize = 15
notifyBanner.TextWrapped = true
notifyBanner.Parent = gui
corner(notifyBanner, 10)

local notifyToken = 0
local function showNotification(msg: string, col: Color3?)
	notifyToken += 1
	local myToken = notifyToken
	notifyBanner.Text = msg
	notifyBanner.TextColor3 = col or Color3.fromRGB(255, 220, 90)
	notifyBanner.BackgroundTransparency = 0.16
	notifyBanner.TextTransparency = 0

	task.delay(3.4, function()
		if notifyToken == myToken then
			TweenService:Create(notifyBanner, TweenInfo.new(0.45), {
				BackgroundTransparency = 1,
				TextTransparency = 1,
			}):Play()
		end
	end)
end

local dialogueBox = Instance.new("Frame")
dialogueBox.Size = UDim2.fromOffset(520, 118)
dialogueBox.Position = UDim2.new(0.5, -260, 1, -225)
dialogueBox.BackgroundColor3 = Color3.fromRGB(14, 14, 22)
dialogueBox.BackgroundTransparency = 0.06
dialogueBox.Visible = false
dialogueBox.Parent = gui
corner(dialogueBox, 12)
border(dialogueBox, Color3.fromRGB(255, 210, 80), 2)

local dlgSpeaker = Instance.new("TextLabel")
dlgSpeaker.Size = UDim2.new(1, -110, 0, 24)
dlgSpeaker.Position = UDim2.fromOffset(14, 8)
dlgSpeaker.BackgroundTransparency = 1
dlgSpeaker.Text = "NPC"
dlgSpeaker.TextColor3 = Color3.fromRGB(255, 215, 85)
dlgSpeaker.Font = Enum.Font.GothamBold
dlgSpeaker.TextSize = 15
dlgSpeaker.TextXAlignment = Enum.TextXAlignment.Left
dlgSpeaker.Parent = dialogueBox

local dlgBody = Instance.new("TextLabel")
dlgBody.Size = UDim2.new(1, -28, 0, 62)
dlgBody.Position = UDim2.fromOffset(14, 34)
dlgBody.BackgroundTransparency = 1
dlgBody.Text = ""
dlgBody.TextColor3 = Color3.fromRGB(238, 240, 248)
dlgBody.Font = Enum.Font.Gotham
dlgBody.TextSize = 13
dlgBody.TextWrapped = true
dlgBody.TextXAlignment = Enum.TextXAlignment.Left
dlgBody.TextYAlignment = Enum.TextYAlignment.Top
dlgBody.Parent = dialogueBox

local dlgClose = Instance.new("TextButton")
dlgClose.Size = UDim2.fromOffset(82, 26)
dlgClose.Position = UDim2.new(1, -94, 0, 8)
dlgClose.BackgroundColor3 = Color3.fromRGB(215, 165, 45)
dlgClose.Text = "Fechar"
dlgClose.TextColor3 = Color3.fromRGB(15, 15, 20)
dlgClose.Font = Enum.Font.GothamBold
dlgClose.TextSize = 12
dlgClose.Parent = dialogueBox
corner(dlgClose, 7)
dlgClose.MouseButton1Click:Connect(function()
	dialogueBox.Visible = false
end)

-- =========================================================
-- 6. JANELAS DE MENU (Grimório, Atributos, Patente & Loja, Portais)
-- =========================================================
local modals: { [string]: Frame } = {}
local refreshCallbacks: { [string]: () -> () } = {}

local function toggleModal(name: string, forceOpen: boolean?)
	for k, frame in pairs(modals) do
		if k == name then
			frame.Visible = if forceOpen ~= nil then forceOpen else not frame.Visible
			if frame.Visible and refreshCallbacks[k] then
				refreshCallbacks[k]()
			end
		else
			frame.Visible = false
		end
	end
end

local function createModalBase(key: string, titleText: string, accent: Color3, w: number, h: number): Frame
	local f = Instance.new("Frame")
	f.Name = key .. "Modal"
	f.Size = UDim2.fromOffset(w, h)
	f.Position = UDim2.new(0.5, -math.floor(w / 2), 0.5, -math.floor(h / 2) - 10)
	f.BackgroundColor3 = Color3.fromRGB(18, 18, 28)
	f.Visible = false
	f.Parent = gui
	corner(f, 14)
	border(f, accent, 2)

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -55, 0, 40)
	title.Position = UDim2.fromOffset(16, 6)
	title.BackgroundTransparency = 1
	title.Text = titleText
	title.TextColor3 = accent
	title.Font = Enum.Font.GothamBold
	title.TextSize = 17
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = f

	local closeBtn = Instance.new("TextButton")
	closeBtn.Size = UDim2.fromOffset(32, 32)
	closeBtn.Position = UDim2.new(1, -42, 0, 10)
	closeBtn.BackgroundColor3 = Color3.fromRGB(180, 48, 58)
	closeBtn.Text = "X"
	closeBtn.TextColor3 = Color3.new(1, 1, 1)
	closeBtn.Font = Enum.Font.GothamBold
	closeBtn.TextSize = 15
	closeBtn.Parent = f
	corner(closeBtn, 8)
	closeBtn.MouseButton1Click:Connect(function()
		f.Visible = false
	end)

	local content = Instance.new("ScrollingFrame")
	content.Name = "Content"
	content.Size = UDim2.new(1, -24, 1, -58)
	content.Position = UDim2.fromOffset(12, 48)
	content.BackgroundTransparency = 1
	content.BorderSizePixel = 0
	content.ScrollBarThickness = 5
	content.AutomaticCanvasSize = Enum.AutomaticSize.Y
	content.CanvasSize = UDim2.new(0, 0, 0, 0)
	content.Parent = f

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = content

	modals[key] = f
	return content
end

-- Botões do Topo Esquerdo
local topButtons = {
	{ Key = "Grimoire", Label = "Grimório [G]", Color = Color3.fromRGB(255, 210, 75) },
	{ Key = "Stats", Label = "Atributos [K]", Color = Color3.fromRGB(105, 225, 145) },
	{ Key = "RankShop", Label = "Patente & Loja [P]", Color = Color3.fromRGB(110, 200, 255) },
	{ Key = "Portals", Label = "Portais [T]", Color = Color3.fromRGB(190, 130, 255) },
}

local statsTopBtn: TextButton? = nil
for i, tb in ipairs(topButtons) do
	local b = Instance.new("TextButton")
	b.Size = UDim2.fromOffset(122, 34)
	b.Position = UDim2.fromOffset(16 + (i - 1) * 128, 16)
	b.BackgroundColor3 = Color3.fromRGB(20, 20, 30)
	b.Text = tb.Label
	b.TextColor3 = tb.Color
	b.Font = Enum.Font.GothamBold
	b.TextSize = 12
	b.Parent = gui
	corner(b, 8)
	border(b, tb.Color, 1.5)
	b.MouseButton1Click:Connect(function()
		toggleModal(tb.Key, nil)
	end)
	if tb.Key == "Stats" then
		statsTopBtn = b
	end
end

-- ---------------------------------------------------------
-- MENU A: TORRE & COLEÇÃO DE GRIMÓRIOS
-- ---------------------------------------------------------
local grimoireContent = createModalBase("Grimoire", "♣ TORRE & COLEÇÃO DE GRIMÓRIOS", Color3.fromRGB(255, 215, 75), 500, 430)

refreshCallbacks.Grimoire = function()
	for _, c in ipairs(grimoireContent:GetChildren()) do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end

	-- Card do Grimório Atual + Botões de Giro
	local topCard = Instance.new("Frame")
	topCard.LayoutOrder = 1
	topCard.Size = UDim2.new(1, -8, 0, 132)
	topCard.BackgroundColor3 = Color3.fromRGB(28, 28, 42)
	topCard.Parent = grimoireContent
	corner(topCard, 10)

	local curGrim = if state.GrimoireId then Config.Grimoires[state.GrimoireId] else nil
	local curTitle = Instance.new("TextLabel")
	curTitle.Size = UDim2.new(1, -20, 0, 26)
	curTitle.Position = UDim2.fromOffset(10, 8)
	curTitle.BackgroundTransparency = 1
	curTitle.Text = if curGrim
		then string.format("ATUAL: %s (%d Folhas — %s)", curGrim.Name, curGrim.CloverLeaves, curGrim.Rarity)
		else "ATUAL: Nenhum Grimório Despertado!"
	curTitle.TextColor3 = if curGrim then curGrim.PrimaryColor else Color3.fromRGB(235, 195, 110)
	curTitle.Font = Enum.Font.GothamBold
	curTitle.TextSize = 14
	curTitle.TextXAlignment = Enum.TextXAlignment.Left
	curTitle.Parent = topCard

	local curDesc = Instance.new("TextLabel")
	curDesc.Size = UDim2.new(1, -20, 0, 38)
	curDesc.Position = UDim2.fromOffset(10, 34)
	curDesc.BackgroundTransparency = 1
	curDesc.Text = if curGrim
		then (curGrim.Description .. " | Modo [V]: " .. curGrim.TransformName)
		else "Clique em 'Despertar Grimório' abaixo! Todos os Grimórios que você tirar ficam salvos na sua Coleção!"
	curDesc.TextColor3 = Color3.fromRGB(210, 215, 228)
	curDesc.Font = Enum.Font.Gotham
	curDesc.TextSize = 12
	curDesc.TextWrapped = true
	curDesc.TextXAlignment = Enum.TextXAlignment.Left
	curDesc.Parent = topCard

	local spinBtn = Instance.new("TextButton")
	spinBtn.Size = UDim2.fromOffset(220, 40)
	spinBtn.Position = UDim2.fromOffset(10, 80)
	spinBtn.BackgroundColor3 = Color3.fromRGB(215, 160, 35)
	spinBtn.Text = string.format("Despertar / Girar (Giros: %d)", state.Spins)
	spinBtn.TextColor3 = Color3.fromRGB(16, 16, 20)
	spinBtn.Font = Enum.Font.GothamBold
	spinBtn.TextSize = 13
	spinBtn.Parent = topCard
	corner(spinBtn, 8)
	spinBtn.MouseButton1Click:Connect(function()
		menuActionRemote:FireServer("SpinGrimoire", false)
	end)

	local spinYulBtn = Instance.new("TextButton")
	spinYulBtn.Size = UDim2.fromOffset(215, 40)
	spinYulBtn.Position = UDim2.fromOffset(240, 80)
	spinYulBtn.BackgroundColor3 = Color3.fromRGB(65, 125, 215)
	spinYulBtn.Text = string.format("Girar com Yul (%d Yul)", Config.SpinCostYul)
	spinYulBtn.TextColor3 = Color3.new(1, 1, 1)
	spinYulBtn.Font = Enum.Font.GothamBold
	spinYulBtn.TextSize = 13
	spinYulBtn.Parent = topCard
	corner(spinYulBtn, 8)
	spinYulBtn.MouseButton1Click:Connect(function()
		menuActionRemote:FireServer("SpinGrimoire", true)
	end)

	-- Lista da Coleção (Troca livre entre os desbloqueados!)
	for idx, gId in ipairs(Config.GrimoireOrder) do
		local g = Config.Grimoires[gId]
		local unlocked = state.UnlockedGrimoires and state.UnlockedGrimoires[gId] == true
		local equipped = state.GrimoireId == gId

		local row = Instance.new("Frame")
		row.LayoutOrder = 10 + idx
		row.Size = UDim2.new(1, -8, 0, 74)
		row.BackgroundColor3 = Color3.fromRGB(26, 28, 38)
		row.Parent = grimoireContent
		corner(row, 9)

		local t = Instance.new("TextLabel")
		t.Size = UDim2.new(0.72, 0, 0, 22)
		t.Position = UDim2.fromOffset(10, 6)
		t.BackgroundTransparency = 1
		t.Text = string.format("%s [%s — %d%%]", g.Name, g.Rarity, g.Weight)
		t.TextColor3 = g.PrimaryColor
		t.Font = Enum.Font.GothamBold
		t.TextSize = 13
		t.TextXAlignment = Enum.TextXAlignment.Left
		t.Parent = row

		local spTxt = Instance.new("TextLabel")
		spTxt.Size = UDim2.new(0.72, 0, 0, 38)
		spTxt.Position = UDim2.fromOffset(10, 28)
		spTxt.BackgroundTransparency = 1
		spTxt.Text = string.format("[Z] %s  •  [X] %s  •  [C] %s", g.Spells.Z.Name, g.Spells.X.Name, g.Spells.C.Name)
		spTxt.TextColor3 = Color3.fromRGB(195, 200, 215)
		spTxt.Font = Enum.Font.Gotham
		spTxt.TextSize = 11
		spTxt.TextWrapped = true
		spTxt.TextXAlignment = Enum.TextXAlignment.Left
		spTxt.Parent = row

		local eqBtn = Instance.new("TextButton")
		eqBtn.Size = UDim2.fromOffset(108, 36)
		eqBtn.Position = UDim2.new(1, -118, 0.5, -18)
		eqBtn.Font = Enum.Font.GothamBold
		eqBtn.TextSize = 12
		eqBtn.TextColor3 = Color3.new(1, 1, 1)
		eqBtn.Parent = row
		corner(eqBtn, 8)

		if equipped then
			eqBtn.BackgroundColor3 = Color3.fromRGB(65, 70, 88)
			eqBtn.Text = "Equipado"
		elseif unlocked then
			eqBtn.BackgroundColor3 = Color3.fromRGB(50, 165, 95)
			eqBtn.Text = "Equipar"
			eqBtn.MouseButton1Click:Connect(function()
				menuActionRemote:FireServer("EquipUnlockedGrimoire", gId)
			end)
		else
			eqBtn.BackgroundColor3 = Color3.fromRGB(45, 45, 58)
			eqBtn.Text = "Bloqueado"
		end
	end
end

-- ---------------------------------------------------------
-- MENU B: ATRIBUTOS & ESCALONAMENTO DE PODER
-- ---------------------------------------------------------
local statsContent = createModalBase("Stats", "⚡ ATRIBUTOS & PODER DE MANA", Color3.fromRGB(105, 225, 145), 480, 420)

refreshCallbacks.Stats = function()
	for _, c in ipairs(statsContent:GetChildren()) do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end

	local comp = state.Computed or {}
	local summary = Instance.new("Frame")
	summary.LayoutOrder = 1
	summary.Size = UDim2.new(1, -8, 0, 84)
	summary.BackgroundColor3 = Color3.fromRGB(26, 30, 42)
	summary.Parent = statsContent
	corner(summary, 10)

	local ptsLbl = Instance.new("TextLabel")
	ptsLbl.Size = UDim2.new(0.65, 0, 0, 26)
	ptsLbl.Position = UDim2.fromOffset(12, 6)
	ptsLbl.BackgroundTransparency = 1
	ptsLbl.Text = "Pontos Disponíveis: " .. tostring(state.StatPoints)
	ptsLbl.TextColor3 = Color3.fromRGB(115, 245, 155)
	ptsLbl.Font = Enum.Font.GothamBold
	ptsLbl.TextSize = 15
	ptsLbl.TextXAlignment = Enum.TextXAlignment.Left
	ptsLbl.Parent = summary

	local resetBtn = Instance.new("TextButton")
	resetBtn.Size = UDim2.fromOffset(138, 28)
	resetBtn.Position = UDim2.new(1, -148, 0, 6)
	resetBtn.BackgroundColor3 = Color3.fromRGB(175, 60, 68)
	resetBtn.Text = string.format("Resetar (%d Yul)", Config.StatResetCostYul)
	resetBtn.TextColor3 = Color3.new(1, 1, 1)
	resetBtn.Font = Enum.Font.GothamBold
	resetBtn.TextSize = 11
	resetBtn.Parent = summary
	corner(resetBtn, 7)
	resetBtn.MouseButton1Click:Connect(function()
		menuActionRemote:FireServer("ResetStats")
	end)

	local powerInfo = Instance.new("TextLabel")
	powerInfo.Size = UDim2.new(1, -24, 0, 42)
	powerInfo.Position = UDim2.fromOffset(12, 36)
	powerInfo.BackgroundTransparency = 1
	powerInfo.Text = string.format(
		"Poder Físico: %d  |  Poder Mágico: %d  |  Patente: %.2fx\nCrítico: %d%% (%.2fx)  |  Redução de Dano: %d%%",
		comp.EffectiveSTR or 15,
		comp.EffectiveMAG or 15,
		comp.RankMult or 1.0,
		math.floor((comp.CritChance or 0.1) * 100),
		comp.CritMult or 1.55,
		math.floor((1 - (comp.DefenseMult or 1)) * 100)
	)
	powerInfo.TextColor3 = Color3.fromRGB(215, 222, 238)
	powerInfo.Font = Enum.Font.Gotham
	powerInfo.TextSize = 12
	powerInfo.TextXAlignment = Enum.TextXAlignment.Left
	powerInfo.Parent = summary

	local statDefs = {
		{ Key = "STR", Name = "Força Física (STR)", Desc = "Aumenta ataques de espada e Anti-Magia / Trevas.", Col = Color3.fromRGB(245, 95, 95) },
		{ Key = "MAG", Name = "Poder Mágico (MAG)", Desc = "Aumenta drasticamente o dano das Magias Z / X / C.", Col = Color3.fromRGB(105, 195, 255) },
		{ Key = "MANA", Name = "Reserva de Mana (MANA)", Desc = "Aumenta Mana Máxima, Regeneração e duração do Modo [V].", Col = Color3.fromRGB(165, 125, 255) },
		{ Key = "VIT", Name = "Vitalidade (VIT)", Desc = "Aumenta Vida Máxima e Redução de Dano recebido.", Col = Color3.fromRGB(95, 235, 145) },
		{ Key = "AGI", Name = "Agilidade (AGI)", Desc = "Aumenta Velocidade, Crítico e reduz Recargas (CDR).", Col = Color3.fromRGB(255, 215, 85) },
	}

	for idx, sd in ipairs(statDefs) do
		local row = Instance.new("Frame")
		row.LayoutOrder = 10 + idx
		row.Size = UDim2.new(1, -8, 0, 52)
		row.BackgroundColor3 = Color3.fromRGB(26, 28, 38)
		row.Parent = statsContent
		corner(row, 9)

		local val = (state.Stats and state.Stats[sd.Key]) or 1
		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(0.66, 0, 0, 22)
		lbl.Position = UDim2.fromOffset(10, 5)
		lbl.BackgroundTransparency = 1
		lbl.Text = string.format("%s:  %d", sd.Name, val)
		lbl.TextColor3 = sd.Col
		lbl.Font = Enum.Font.GothamBold
		lbl.TextSize = 13
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Parent = row

		local d = Instance.new("TextLabel")
		d.Size = UDim2.new(0.66, 0, 0, 18)
		d.Position = UDim2.fromOffset(10, 28)
		d.BackgroundTransparency = 1
		d.Text = sd.Desc
		d.TextColor3 = Color3.fromRGB(185, 190, 205)
		d.Font = Enum.Font.Gotham
		d.TextSize = 11
		d.TextXAlignment = Enum.TextXAlignment.Left
		d.Parent = row

		local add1 = Instance.new("TextButton")
		add1.Size = UDim2.fromOffset(56, 34)
		add1.Position = UDim2.new(1, -126, 0.5, -17)
		add1.BackgroundColor3 = Color3.fromRGB(48, 155, 88)
		add1.Text = "+1"
		add1.TextColor3 = Color3.new(1, 1, 1)
		add1.Font = Enum.Font.GothamBold
		add1.TextSize = 13
		add1.Parent = row
		corner(add1, 7)
		add1.MouseButton1Click:Connect(function()
			menuActionRemote:FireServer("AddStat", sd.Key, 1)
		end)

		local add5 = Instance.new("TextButton")
		add5.Size = UDim2.fromOffset(56, 34)
		add5.Position = UDim2.new(1, -64, 0.5, -17)
		add5.BackgroundColor3 = Color3.fromRGB(58, 125, 215)
		add5.Text = "+5"
		add5.TextColor3 = Color3.new(1, 1, 1)
		add5.Font = Enum.Font.GothamBold
		add5.TextSize = 13
		add5.Parent = row
		corner(add5, 7)
		add5.MouseButton1Click:Connect(function()
			menuActionRemote:FireServer("AddStat", sd.Key, 5)
		end)
	end
end

-- ---------------------------------------------------------
-- MENU C: PATENTE DE CAVALEIRO MÁGICO & LOJA REAL
-- ---------------------------------------------------------
local rankShopContent = createModalBase("RankShop", "👑 PATENTE DE CAVALEIRO MÁGICO & ARSENAL", Color3.fromRGB(110, 200, 255), 500, 430)

refreshCallbacks.RankShop = function()
	for _, c in ipairs(rankShopContent:GetChildren()) do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end

	local curRank = Config.Ranks[state.RankIndex] or Config.Ranks[1]
	local nextRank = Config.Ranks[state.RankIndex + 1]

	local rankCard = Instance.new("Frame")
	rankCard.LayoutOrder = 1
	rankCard.Size = UDim2.new(1, -8, 0, 96)
	rankCard.BackgroundColor3 = Color3.fromRGB(28, 30, 44)
	rankCard.Parent = rankShopContent
	corner(rankCard, 10)

	local rt = Instance.new("TextLabel")
	rt.Size = UDim2.new(0.66, 0, 0, 26)
	rt.Position = UDim2.fromOffset(12, 8)
	rt.BackgroundTransparency = 1
	rt.Text = string.format("Patente: %s (%.2fx Poder)", curRank.Name, curRank.PowerMult)
	rt.TextColor3 = curRank.Color
	rt.Font = Enum.Font.GothamBold
	rt.TextSize = 14
	rt.TextXAlignment = Enum.TextXAlignment.Left
	rt.Parent = rankCard

	local rd = Instance.new("TextLabel")
	rd.Size = UDim2.new(0.66, 0, 0, 48)
	rd.Position = UDim2.fromOffset(12, 36)
	rd.BackgroundTransparency = 1
	rd.Text = if nextRank
		then string.format(
			"Próxima: %s (%.2fx Poder, +%d HP)\nRequisitos: Nv. %d e %d★ Estrelas (Você tem %d★)",
			nextRank.Name,
			nextRank.PowerMult,
			nextRank.BonusHP,
			nextRank.MinLevel,
			nextRank.RequiredStars,
			state.MeritStars
		)
		else "Você alcançou o posto máximo de REI MAGO DE CLOVER!"
	rd.TextColor3 = Color3.fromRGB(215, 220, 235)
	rd.Font = Enum.Font.Gotham
	rd.TextSize = 12
	rd.TextWrapped = true
	rd.TextXAlignment = Enum.TextXAlignment.Left
	rd.Parent = rankCard

	if nextRank then
		local promBtn = Instance.new("TextButton")
		promBtn.Size = UDim2.fromOffset(126, 42)
		promBtn.Position = UDim2.new(1, -138, 0.5, -21)
		promBtn.BackgroundColor3 = Color3.fromRGB(220, 165, 40)
		promBtn.Text = "Promover!"
		promBtn.TextColor3 = Color3.fromRGB(16, 16, 22)
		promBtn.Font = Enum.Font.GothamBold
		promBtn.TextSize = 13
		promBtn.Parent = rankCard
		corner(promBtn, 8)
		promBtn.MouseButton1Click:Connect(function()
			menuActionRemote:FireServer("PromoteRank")
		end)
	end

	-- Lista de Armas & Artefatos Mágicos
	for idx, art in ipairs(Config.Artifacts) do
		local row = Instance.new("Frame")
		row.LayoutOrder = 10 + idx
		row.Size = UDim2.new(1, -8, 0, 68)
		row.BackgroundColor3 = Color3.fromRGB(25, 27, 38)
		row.Parent = rankShopContent
		corner(row, 9)

		local at = Instance.new("TextLabel")
		at.Size = UDim2.new(0.68, 0, 0, 24)
		at.Position = UDim2.fromOffset(10, 6)
		at.BackgroundTransparency = 1
		at.Text = string.format("%s (+%d FOR / +%d MAG)", art.Name, art.BonusSTR, art.BonusMAG)
		at.TextColor3 = art.Color
		at.Font = Enum.Font.GothamBold
		at.TextSize = 13
		at.TextXAlignment = Enum.TextXAlignment.Left
		at.Parent = row

		local ad = Instance.new("TextLabel")
		ad.Size = UDim2.new(0.68, 0, 0, 28)
		ad.Position = UDim2.fromOffset(10, 32)
		ad.BackgroundTransparency = 1
		ad.Text = art.Description
		ad.TextColor3 = Color3.fromRGB(190, 196, 212)
		ad.Font = Enum.Font.Gotham
		ad.TextSize = 11
		ad.TextWrapped = true
		ad.TextXAlignment = Enum.TextXAlignment.Left
		ad.Parent = row

		local owned = state.OwnedArtifacts and state.OwnedArtifacts[art.Id] == true
		local equipped = state.EquippedArtifact == art.Id

		local btn = Instance.new("TextButton")
		btn.Size = UDim2.fromOffset(115, 36)
		btn.Position = UDim2.new(1, -125, 0.5, -18)
		btn.TextColor3 = Color3.new(1, 1, 1)
		btn.Font = Enum.Font.GothamBold
		btn.TextSize = 12
		btn.Parent = row
		corner(btn, 8)

		if equipped then
			btn.BackgroundColor3 = Color3.fromRGB(65, 70, 86)
			btn.Text = "Equipado"
		elseif owned then
			btn.BackgroundColor3 = Color3.fromRGB(55, 130, 215)
			btn.Text = "Equipar"
		else
			btn.BackgroundColor3 = Color3.fromRGB(48, 160, 90)
			btn.Text = tostring(art.Price) .. " Yul"
		end

		btn.MouseButton1Click:Connect(function()
			menuActionRemote:FireServer("BuyOrEquipArtifact", art.Id)
		end)
	end
end

-- ---------------------------------------------------------
-- MENU D: MAGIA ESPACIAL DE FINRAL (Viagem Rápida)
-- ---------------------------------------------------------
local portalsContent = createModalBase("Portals", "🌀 MAGIA ESPACIAL DE FINRAL — PORTAIS", Color3.fromRGB(190, 130, 255), 460, 380)

refreshCallbacks.Portals = function()
	for _, c in ipairs(portalsContent:GetChildren()) do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end

	for idx, p in ipairs(Config.Portals) do
		local row = Instance.new("Frame")
		row.LayoutOrder = idx
		row.Size = UDim2.new(1, -8, 0, 52)
		row.BackgroundColor3 = Color3.fromRGB(26, 26, 38)
		row.Parent = portalsContent
		corner(row, 9)

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(0.7, 0, 1, 0)
		lbl.Position = UDim2.fromOffset(12, 0)
		lbl.BackgroundTransparency = 1
		lbl.Text = p.Name
		lbl.TextColor3 = Color3.fromRGB(225, 220, 245)
		lbl.Font = Enum.Font.GothamBold
		lbl.TextSize = 13
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Parent = row

		local unlocked = state.Level >= p.MinLevel
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.fromOffset(108, 34)
		btn.Position = UDim2.new(1, -118, 0.5, -17)
		btn.BackgroundColor3 = if unlocked then Color3.fromRGB(145, 75, 235) else Color3.fromRGB(55, 52, 68)
		btn.Text = if unlocked then "Viajar" else ("Nv. " .. tostring(p.MinLevel))
		btn.TextColor3 = Color3.new(1, 1, 1)
		btn.Font = Enum.Font.GothamBold
		btn.TextSize = 12
		btn.Parent = row
		corner(btn, 8)
		btn.MouseButton1Click:Connect(function()
			menuActionRemote:FireServer("TeleportPortal", p.Id)
			modals.Portals.Visible = false
		end)
	end
end

-- =========================================================
-- ATUALIZAÇÃO DA HUD QUANDO O ESTADO MUDA
-- =========================================================
local function refreshHUD()
	local rank = Config.Ranks[state.RankIndex] or Config.Ranks[1]
	rankHeader.Text = "♣ " .. rank.Name .. string.format("  (%.2fx Poder)", rank.PowerMult)
	rankHeader.TextColor3 = rank.Color

	currencyLine.Text = string.format(
		"Nv. %d   |   %d Yul   |   %d★ Mérito   |   %d Giros",
		state.Level,
		state.Yul,
		state.MeritStars,
		state.Spins
	)

	local xpRatio = math.clamp(state.XP / math.max(1, state.MaxXP), 0, 1)
	xpFill.Size = UDim2.fromScale(xpRatio, 1)
	xpText.Text = string.format("XP: %d / %d", state.XP, state.MaxXP)

	if statsTopBtn then
		statsTopBtn.Text = if state.StatPoints > 0
			then string.format("Atributos [K] (%d!)", state.StatPoints)
			else "Atributos [K]"
	end

	-- Atualiza Hotbar do Grimório
	local grim = if state.GrimoireId then Config.Grimoires[state.GrimoireId] else nil
	local accent = if grim then grim.PrimaryColor else Color3.fromRGB(210, 185, 115)
	statusStroke.Color = accent
	hotbarStroke.Color = accent

	slots.M1.NameLabel.Text = if state.GrimoireId == "AntiMagic5Leaf" then "Anti-Magia" else "Golpe Arma"
	slots.M1.SubLabel.Text = "Básico"
	slots.M1.Stroke.Color = accent

	slots.Dash.NameLabel.Text = "Impulso Mana"
	slots.Dash.SubLabel.Text = "Esquiva"
	slots.Dash.Stroke.Color = accent

	slots.Q.NameLabel.Text = "Barreira"
	slots.Q.SubLabel.Text = "Segurar"
	slots.Q.Stroke.Color = accent

	if grim then
		for _, k in ipairs({ "Z", "X", "C", "R" }) do
			local sp = (grim.Spells :: any)[k]
			slots[k].NameLabel.Text = sp.Name
			slots[k].SubLabel.Text = tostring(sp.ManaCost) .. (if grim.Id == "AntiMagic5Leaf" then " Anti" else " Mana")
			slots[k].Stroke.Color = accent
			slots[k].KeyLabel.TextColor3 = accent
		end
		slots.V.NameLabel.Text = grim.TransformName
		slots.V.SubLabel.Text = string.format("+%d%% Poder", math.floor((grim.TransformDamageMult - 1) * 100))
		slots.V.Stroke.Color = accent
	else
		for _, k in ipairs({ "Z", "X", "C", "R", "V" }) do
			slots[k].NameLabel.Text = "Sem Grimório"
			slots[k].SubLabel.Text = "Torre [G]"
		end
	end

	-- Barra de Mana / Energia Anti-Mágica muda de cor!
	if state.GrimoireId == "AntiMagic5Leaf" then
		manaFill.BackgroundColor3 = Color3.fromRGB(215, 28, 52)
	else
		manaFill.BackgroundColor3 = Color3.fromRGB(58, 155, 255)
	end

	-- Atualiza Modo História e Bússola 3D
	if state.StoryCompleted then
		storyHeader.Text = "HISTÓRIA COMPLETA — LENDA DE CLOVER"
		storyDesc.Text = "Você derrotou Zagred! Continue evoluindo até o Nv. 150, colecione os 6 Grimórios e alcance Rei Mago!"
		storyProg.Text = "Modo Livre Ativo"
		markerBill.Enabled = false
	else
		local chapter = Config.StoryChapters[state.ChapterIndex]
		local step = chapter and chapter.Steps[state.StepIndex]
		if chapter and step then
			storyHeader.Text = chapter.Title
			storyDesc.Text = step.Description
			storyProg.Text = string.format("Progresso: %d / %d", state.StepProgress, step.Required)
			objectiveAnchor.Position = step.MarkerPos
			markerBill.Enabled = true
		end
	end

	-- Atualiza qualquer modal aberto
	for k, frame in pairs(modals) do
		if frame.Visible and refreshCallbacks[k] then
			refreshCallbacks[k]()
		end
	end
end

-- Conecta Barra de Vida
local function bindCharacter(char: Model)
	local hum = char:WaitForChild("Humanoid", 5) :: Humanoid?
	if not hum then
		return
	end
	local function upd()
		local r = math.clamp(hum.Health / math.max(1, hum.MaxHealth), 0, 1)
		hpFill.Size = UDim2.fromScale(r, 1)
		hpText.Text = string.format("VIDA: %d / %d", math.max(0, math.ceil(hum.Health)), math.ceil(hum.MaxHealth))
	end
	upd()
	hum.HealthChanged:Connect(upd)
	hum:GetPropertyChangedSignal("MaxHealth"):Connect(upd)

	-- Reseta pulo duplo ao tocar o chão
	local canDoubleJump = false
	local doubleJumped = false
	hum.StateChanged:Connect(function(_, newState)
		if newState == Enum.HumanoidStateType.Landed or newState == Enum.HumanoidStateType.Running then
			canDoubleJump = false
			doubleJumped = false
		elseif newState == Enum.HumanoidStateType.Freefall then
			task.delay(0.08, function()
				if not doubleJumped then
					canDoubleJump = true
				end
			end)
		end
	end)

	local jumpConn: RBXScriptConnection? = nil
	jumpConn = UserInputService.JumpRequest:Connect(function()
		if not char.Parent then
			if jumpConn then
				jumpConn:Disconnect()
			end
			return
		end
		if canDoubleJump and not doubleJumped and hum.Health > 0 then
			doubleJumped = true
			canDoubleJump = false
			local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				root.AssemblyLinearVelocity = Vector3.new(root.AssemblyLinearVelocity.X, 54, root.AssemblyLinearVelocity.Z)
				local grim = if state.GrimoireId then Config.Grimoires[state.GrimoireId] else nil
				local ringCol = if grim then grim.PrimaryColor else Color3.fromRGB(160, 220, 255)

				local stepRing = Instance.new("Part")
				stepRing.Anchored = true
				stepRing.CanCollide = false
				stepRing.Shape = Enum.PartType.Cylinder
				stepRing.Material = Enum.Material.Neon
				stepRing.Color = ringCol
				stepRing.Size = Vector3.new(0.25, 4, 4)
				stepRing.CFrame = CFrame.new(root.Position - Vector3.new(0, 2.6, 0)) * CFrame.Angles(0, 0, math.rad(90))
				stepRing.Parent = vfxFolder
				local tw = TweenService:Create(stepRing, TweenInfo.new(0.35), {
					Size = Vector3.new(0.1, 9, 9),
					Transparency = 1,
				})
				tw:Play()
				tw.Completed:Connect(function()
					stepRing:Destroy()
				end)
			end
		end
	end)
end

if player.Character then
	task.spawn(bindCharacter, player.Character)
end
player.CharacterAdded:Connect(bindCharacter)

-- =========================================================
-- MIRA 3D & INPUTS DE COMBATE / MOVIMENTO
-- =========================================================
local function getMouseAimPosition(): Vector3?
	local cam = Workspace.CurrentCamera or camera
	if not cam then
		return nil
	end
	local mousePos = UserInputService:GetMouseLocation()
	local ray = cam:ViewportPointToRay(mousePos.X, mousePos.Y)

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local excludeList: { Instance } = { vfxFolder :: Instance }
	if player.Character then
		table.insert(excludeList, player.Character)
	end
	params.FilterDescendantsInstances = excludeList

	local hit = Workspace:Raycast(ray.Origin, ray.Direction * 350, params)
	if hit then
		return hit.Position
	end
	return ray.Origin + ray.Direction * 80
end

local function doBasicAttack()
	combatRemote:FireServer("BasicAttack")
end

local function doCastSpell(slotKey: string)
	if not state.GrimoireId then
		toggleModal("Grimoire", true)
		showNotification("Desperte seu Grimório primeiro!", Color3.fromRGB(255, 210, 80))
		return
	end
	local now = os.clock()
	if now < (cdEndTimes[slotKey] or 0) then
		return
	end
	local grim = Config.Grimoires[state.GrimoireId]
	local spell = grim and (grim.Spells :: any)[slotKey]
	if not spell then
		return
	end
	local curMana = tonumber(player:GetAttribute("CurrentMana")) or 100
	if curMana < spell.ManaCost then
		showNotification("Mana insuficiente!", Color3.fromRGB(110, 185, 255))
		return
	end
	local cdrMult = (state.Computed and state.Computed.CooldownMult) or 1.0
	cdEndTimes[slotKey] = now + spell.Cooldown * cdrMult
	combatRemote:FireServer("CastSpell", slotKey, getMouseAimPosition())
end

local function doTransform()
	if not state.GrimoireId then
		toggleModal("Grimoire", true)
		return
	end
	local now = os.clock()
	if player:GetAttribute("TransformActive") == true or now < (cdEndTimes.V or 0) then
		return
	end
	local grim = Config.Grimoires[state.GrimoireId]
	if grim then
		local cdrMult = (state.Computed and state.Computed.CooldownMult) or 1.0
		cdEndTimes.V = now + grim.TransformCooldown * cdrMult
		combatRemote:FireServer("Transform")
	end
end

local function doManaDash()
	local now = os.clock()
	if now < (cdEndTimes.Dash or 0) then
		return
	end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root or not hum or hum.Health <= 0 then
		return
	end

	cdEndTimes.Dash = now + 2.4
	local dir = hum.MoveDirection
	if dir.Magnitude < 0.1 then
		dir = root.CFrame.LookVector
	end
	dir = Vector3.new(dir.X, 0, dir.Z)
	dir = if dir.Magnitude > 0.05 then dir.Unit else Vector3.new(0, 0, -1)
	root.AssemblyLinearVelocity = dir * 78 + Vector3.new(0, 10, 0)

	local grim = if state.GrimoireId then Config.Grimoires[state.GrimoireId] else nil
	local col = if grim then grim.PrimaryColor else Color3.fromRGB(165, 215, 255)
	local trail = Instance.new("Part")
	trail.Anchored = true
	trail.CanCollide = false
	trail.Material = Enum.Material.Neon
	trail.Color = col
	trail.Size = Vector3.new(2.5, 2.5, 8)
	trail.CFrame = CFrame.lookAt(root.Position, root.Position + dir)
	trail.Transparency = 0.35
	trail.Parent = vfxFolder
	local tw = TweenService:Create(trail, TweenInfo.new(0.28), {
		Size = Vector3.new(0.4, 0.4, 14),
		Transparency = 1,
	})
	tw:Play()
	tw.Completed:Connect(function()
		trail:Destroy()
	end)
end

-- Cliques nos botões da Hotbar
slots.M1.Button.MouseButton1Click:Connect(doBasicAttack)
slots.Z.Button.MouseButton1Click:Connect(function() doCastSpell("Z") end)
slots.X.Button.MouseButton1Click:Connect(function() doCastSpell("X") end)
slots.C.Button.MouseButton1Click:Connect(function() doCastSpell("C") end)
slots.R.Button.MouseButton1Click:Connect(function() doCastSpell("R") end)
slots.V.Button.MouseButton1Click:Connect(doTransform)
slots.Dash.Button.MouseButton1Click:Connect(doManaDash)

UserInputService.InputBegan:Connect(function(input, gp)
	if gp then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		doBasicAttack()
	elseif input.KeyCode == Enum.KeyCode.Z then
		doCastSpell("Z")
	elseif input.KeyCode == Enum.KeyCode.X then
		doCastSpell("X")
	elseif input.KeyCode == Enum.KeyCode.C then
		doCastSpell("C")
	elseif input.KeyCode == Enum.KeyCode.R then
		doCastSpell("R")
	elseif input.KeyCode == Enum.KeyCode.Q then
		combatRemote:FireServer("Block", true)
	elseif input.KeyCode == Enum.KeyCode.V then
		doTransform()
	elseif input.KeyCode == Enum.KeyCode.E then
		doManaDash()
	elseif input.KeyCode == Enum.KeyCode.LeftShift then
		combatRemote:FireServer("Sprint", true)
	elseif input.KeyCode == Enum.KeyCode.G then
		toggleModal("Grimoire", nil)
	elseif input.KeyCode == Enum.KeyCode.K then
		toggleModal("Stats", nil)
	elseif input.KeyCode == Enum.KeyCode.P then
		toggleModal("RankShop", nil)
	elseif input.KeyCode == Enum.KeyCode.T then
		toggleModal("Portals", nil)
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.LeftShift then
		combatRemote:FireServer("Sprint", false)
	elseif input.KeyCode == Enum.KeyCode.Q then
		combatRemote:FireServer("Block", false)
	end
end)

-- Loop de atualização por frame (Mana, Cooldowns e Distância da Bússola 3D)
RunService.RenderStepped:Connect(function()
	local curMana = tonumber(player:GetAttribute("CurrentMana")) or 100
	local maxMana = tonumber(player:GetAttribute("MaxMana")) or 100
	local mr = math.clamp(curMana / math.max(1, maxMana), 0, 1)
	manaFill.Size = UDim2.fromScale(mr, 1)
	local resTitle = if state.GrimoireId == "AntiMagic5Leaf" then "ANTI-MAGIA" else "MANA"
	manaText.Text = string.format("%s: %d / %d", resTitle, math.floor(curMana), math.floor(maxMana))

	local now = os.clock()
	for _, key in ipairs({ "Z", "X", "C", "R", "Dash" }) do
		local rem = (cdEndTimes[key] or 0) - now
		local ui = slots[key]
		if rem > 0 then
			ui.CdOverlay.Visible = true
			ui.CdOverlay.Text = string.format("%.1f", rem)
		else
			ui.CdOverlay.Visible = false
		end
	end

	local tfActive = player:GetAttribute("TransformActive") == true
	local vRem = (cdEndTimes.V or 0) - now
	if tfActive then
		slots.V.CdOverlay.Visible = true
		slots.V.CdOverlay.Text = "ATIVO"
		slots.V.CdOverlay.TextColor3 = Color3.fromRGB(120, 255, 145)
	elseif vRem > 0 then
		slots.V.CdOverlay.Visible = true
		slots.V.CdOverlay.Text = string.format("%ds", math.ceil(vRem))
		slots.V.CdOverlay.TextColor3 = Color3.new(1, 1, 1)
	else
		slots.V.CdOverlay.Visible = false
	end

	if markerBill.Enabled then
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			local dist = math.floor((root.Position - objectiveAnchor.Position).Magnitude)
			markerDistLbl.Text = tostring(dist) .. "m"
		end
	end
end)

-- =========================================================
-- RENDERIZAÇÃO DE EFEITOS VISUAIS DAS MAGIAS (SpellVFX)
-- =========================================================
local function spawnPart(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.Material = Enum.Material.Neon
	for k, v in pairs(props) do
		(p :: any)[k] = v
	end
	p.Parent = vfxFolder
	return p
end

local function tweenDestroy(inst: Instance, duration: number, goal: { [string]: any })
	local tw = TweenService:Create(inst, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal)
	tw:Play()
	tw.Completed:Connect(function()
		inst:Destroy()
	end)
end

-- ---------------------------------------------------------
-- BIBLIOTECA DE EFEITOS (anéis, arcos de corte, relâmpagos, flashes, FOV)
-- ---------------------------------------------------------
local VFX = {}
local WHITE = Color3.new(1, 1, 1)
local fovBase: number? = nil

local function tw(inst: Instance, dur: number, goal: { [string]: any }, style: Enum.EasingStyle?, dir: Enum.EasingDirection?): Tween
	local t = TweenService:Create(
		inst,
		TweenInfo.new(dur, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out),
		goal
	)
	t:Play()
	return t
end

function VFX.shake(intensity: number, duration: number)
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not hum then
		return
	end
	task.spawn(function()
		local t0 = os.clock()
		while (os.clock() - t0) < duration and hum.Parent do
			local decay = 1 - ((os.clock() - t0) / duration)
			hum.CameraOffset = Vector3.new(
				(math.random() - 0.5) * 2 * intensity * decay,
				(math.random() - 0.5) * 2 * intensity * decay,
				0
			)
			RunService.RenderStepped:Wait()
		end
		if hum.Parent then
			hum.CameraOffset = Vector3.zero
		end
	end)
end

function VFX.fov(amount: number, dur: number)
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	if fovBase == nil then
		fovBase = cam.FieldOfView
	end
	local base = fovBase :: number
	cam.FieldOfView = base + amount
	tw(cam, dur, { FieldOfView = base })
end

function VFX.screenFlash(col: Color3, alpha: number, dur: number)
	local f = Instance.new("Frame")
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundColor3 = col
	f.BackgroundTransparency = alpha
	f.BorderSizePixel = 0
	f.Active = false
	f.Parent = gui
	tw(f, dur, { BackgroundTransparency = 1 }).Completed:Connect(function()
		f:Destroy()
	end)
end

function VFX.light(pos: Vector3, col: Color3, range: number, dur: number)
	local anchor = spawnPart({ Transparency = 1, Size = Vector3.new(1, 1, 1), Position = pos })
	local l = Instance.new("PointLight")
	l.Color = col
	l.Range = range
	l.Brightness = 7
	l.Parent = anchor
	tw(l, dur, { Brightness = 0, Range = range * 0.4 })
	task.delay(dur + 0.1, function()
		anchor:Destroy()
	end)
end

function VFX.burst(pos: Vector3, o: { [string]: any })
	local anchor = spawnPart({ Transparency = 1, Size = Vector3.new(1, 1, 1), Position = pos })
	local c0: Color3 = o.c0 or WHITE
	local c1: Color3 = o.c1 or WHITE
	local life1: number = o.life1 or 0.7
	local pe = Instance.new("ParticleEmitter")
	pe.Color = ColorSequence.new(c0, c1)
	pe.Size = NumberSequence.new(o.size or 1.2, 0)
	pe.Transparency = NumberSequence.new(0, 1)
	pe.Lifetime = NumberRange.new(o.life0 or 0.3, life1)
	pe.Speed = NumberRange.new(o.sp0 or 16, o.sp1 or 40)
	pe.SpreadAngle = Vector2.new(o.spread or 180, o.spread or 180)
	pe.Acceleration = o.accel or Vector3.zero
	pe.Drag = o.drag or 0
	pe.LightEmission = o.light or 0.9
	pe.Rate = 0
	pe.Parent = anchor
	pe:Emit(o.count or 20)
	task.delay(life1 + 0.2, function()
		anchor:Destroy()
	end)
end

-- Anel horizontal que se expande no chão
function VFX.ring(pos: Vector3, col: Color3, r0: number, r1: number, dur: number, thick: number?, delay: number?)
	local function go()
		local th = thick or 0.3
		local p = spawnPart({
			Shape = Enum.PartType.Cylinder,
			Color = col,
			Size = Vector3.new(th, r0 * 2, r0 * 2),
			CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)),
			Transparency = 0.1,
		})
		tweenDestroy(p, dur, { Size = Vector3.new(th * 0.3, r1 * 2, r1 * 2), Transparency = 1 })
	end
	if delay and delay > 0 then
		task.delay(delay, go)
	else
		go()
	end
end

-- Arco de corte em forma de crescente (usado nos golpes básicos e finalizadores)
function VFX.arc(cf: CFrame, col: Color3, radius: number, sweepDeg: number, thick: number, dur: number, travel: Vector3)
	local n = 9
	local half = math.rad(sweepDeg / 2)
	for i = 1, n do
		local theta = -half + (i - 1) / (n - 1) * (half * 2)
		local taper = 1 - math.abs(theta) / (half * 1.15)
		local segLen = radius * (half * 2 / n) * 1.5
		local pos = Vector3.new(math.sin(theta) * radius, -radius * (1 - math.cos(theta)) * 0.9, 0)
		local segCF = cf * CFrame.new(pos) * CFrame.Angles(0, 0, -theta)
		for layer = 1, 2 do
			local isCore = layer == 2
			local seg = spawnPart({
				Color = if isCore then WHITE else col,
				Size = Vector3.new(segLen, math.max(0.15, thick * taper * (if isCore then 0.4 else 1)), 0.25),
				CFrame = segCF,
				Transparency = if isCore then 0.05 else 0.2,
			})
			tweenDestroy(seg, dur, {
				CFrame = segCF + travel,
				Size = Vector3.new(segLen * 1.25, 0.05, 0.1),
				Transparency = 1,
			})
		end
	end
end

-- Relâmpago em zigue-zague com núcleo branco
function VFX.lightning(a: Vector3, b: Vector3, col: Color3, width: number, segs: number, jitter: number, life: number)
	local prev = a
	local dir = b - a
	for i = 1, segs do
		local pt = a + dir * (i / segs)
		if i < segs then
			pt += Vector3.new((math.random() - 0.5) * jitter, (math.random() - 0.5) * jitter * 0.35, (math.random() - 0.5) * jitter)
		end
		local len = (pt - prev).Magnitude
		if len > 0.05 then
			local mid = (prev + pt) * 0.5
			local seg = spawnPart({ Color = col, Size = Vector3.new(width, width, len), CFrame = CFrame.lookAt(mid, pt), Transparency = 0.1 })
			local core = spawnPart({ Color = WHITE, Size = Vector3.new(width * 0.4, width * 0.4, len), CFrame = CFrame.lookAt(mid, pt) })
			tweenDestroy(seg, life, { Size = Vector3.new(0.05, 0.05, len), Transparency = 1 })
			tweenDestroy(core, life * 0.8, { Size = Vector3.new(0.03, 0.03, len), Transparency = 1 })
		end
		prev = pt
	end
end

-- Orbes que convergem para um ponto (carga de suprema, buraco negro)
function VFX.converge(pos: Vector3, col: Color3, radius: number, count: number, dur: number)
	for i = 1, count do
		local ang = (i / count) * math.pi * 2 + math.random() * 0.4
		local h = (math.random() - 0.3) * radius * 0.6
		local start = pos + Vector3.new(math.cos(ang) * radius, h, math.sin(ang) * radius)
		local orb = spawnPart({
			Shape = Enum.PartType.Ball,
			Color = if i % 2 == 0 then col else WHITE,
			Size = Vector3.new(1.3, 1.3, 1.3),
			Position = start,
			Transparency = 0.1,
		})
		tweenDestroy(orb, dur, { Position = pos, Size = Vector3.new(0.3, 0.3, 0.3), Transparency = 0.8 })
	end
end

-- Círculo mágico com runas girando e faíscas subindo
function VFX.magicCircle(pos: Vector3, col: Color3, rad: number, dur: number)
	VFX.ring(pos, col, rad * 0.25, rad, dur, 0.2)
	local inner = spawnPart({
		Shape = Enum.PartType.Cylinder,
		Color = col,
		Size = Vector3.new(0.12, rad * 1.3, rad * 1.3),
		CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)),
		Transparency = 0.55,
	})
	tweenDestroy(inner, dur, { Transparency = 1, Size = Vector3.new(0.05, rad * 1.7, rad * 1.7) })
	local runes = 8
	for i = 1, runes do
		local ang = (i / runes) * math.pi * 2
		local rp = pos + Vector3.new(math.cos(ang) * rad * 0.8, 0.2, math.sin(ang) * rad * 0.8)
		local startCF = CFrame.lookAt(rp, Vector3.new(pos.X, rp.Y, pos.Z))
		local rune = spawnPart({
			Color = if i % 2 == 0 then WHITE else col,
			Size = Vector3.new(rad * 0.1, 0.12, rad * 0.26),
			CFrame = startCF,
			Transparency = 0.1,
		})
		tweenDestroy(rune, dur, {
			CFrame = CFrame.new(pos) * CFrame.Angles(0, math.rad(50), 0) * CFrame.new(-pos) * startCF,
			Transparency = 1,
		})
	end
	VFX.burst(pos + Vector3.new(0, 0.5, 0), {
		c0 = col, c1 = WHITE, count = math.floor(rad * 2), size = 0.8, sp0 = 6, sp1 = 18,
		spread = 35, accel = Vector3.new(0, 10, 0), life0 = 0.5, life1 = 1.0,
	})
end

-- Explosão completa: esfera, núcleo, anéis, faíscas e luz
function VFX.explosion(pos: Vector3, radius: number, col: Color3)
	local sphere = spawnPart({ Shape = Enum.PartType.Ball, Color = col, Size = Vector3.new(3, 3, 3), Position = pos, Transparency = 0.15 })
	tweenDestroy(sphere, 0.45, { Size = Vector3.new(radius * 2, radius * 2, radius * 2), Transparency = 1 })
	local core = spawnPart({ Shape = Enum.PartType.Ball, Color = WHITE, Size = Vector3.new(2, 2, 2), Position = pos, Transparency = 0 })
	tweenDestroy(core, 0.28, { Size = Vector3.new(radius * 1.1, radius * 1.1, radius * 1.1), Transparency = 1 })
	VFX.ring(pos - Vector3.new(0, 1.8, 0), col, 2, radius * 1.5, 0.5, 0.35)
	VFX.ring(pos - Vector3.new(0, 1.8, 0), WHITE, 1, radius * 1.1, 0.35, 0.2, 0.05)
	VFX.burst(pos, { c0 = col, c1 = WHITE, count = 18 + math.floor(radius * 2), size = 1.3, sp0 = 18, sp1 = 46, accel = Vector3.new(0, -30, 0) })
	VFX.light(pos, col, radius * 3, 0.45)
	VFX.shake(math.clamp(radius / 14, 0.4, 1.2), 0.3)
end

-- Coluna de luz vertical
function VFX.column(pos: Vector3, col: Color3, width: number, height: number, dur: number)
	local outer = spawnPart({ Color = col, Size = Vector3.new(width, height, width), Position = pos + Vector3.new(0, height / 2, 0), Transparency = 0.25 })
	local inner = spawnPart({ Color = WHITE, Size = Vector3.new(width * 0.45, height, width * 0.45), Position = pos + Vector3.new(0, height / 2, 0), Transparency = 0.05 })
	tweenDestroy(outer, dur, { Size = Vector3.new(width * 1.6, height, width * 1.6), Transparency = 1 })
	tweenDestroy(inner, dur * 0.8, { Size = Vector3.new(0.1, height, 0.1), Transparency = 1 })
end

-- Anel cuja normal aponta ao longo de uma direção (para espirais ao longo de feixes)
function VFX.dirRing(pos: Vector3, dir: Vector3, col: Color3, r0: number, r1: number, dur: number, delay: number)
	task.delay(delay, function()
		local base = CFrame.lookAt(pos, pos + dir) * CFrame.Angles(0, math.rad(90), 0)
		local p = spawnPart({ Shape = Enum.PartType.Cylinder, Color = col, Size = Vector3.new(0.35, r0 * 2, r0 * 2), CFrame = base, Transparency = 0.15 })
		tweenDestroy(p, dur, { Size = Vector3.new(0.12, r1 * 2, r1 * 2), Transparency = 1 })
	end)
end

-- ---------------------------------------------------------
-- SUPREMAS [R]: uma identidade visual para cada Grimório
-- ---------------------------------------------------------
local function ultimateCharge(pos: Vector3, col: Color3, sc: number, id: string)
	VFX.fov(-7, 0.4)
	VFX.converge(pos + Vector3.new(0, 3, 0), col, 17 * sc, 18, 0.4)
	VFX.ring(pos - Vector3.new(0, 2.5, 0), col, 20 * sc, 3, 0.4, 0.3)
	VFX.light(pos, col, 30, 0.45)
	VFX.burst(pos + Vector3.new(0, 1, 0), {
		c0 = col, c1 = WHITE, count = 24, size = 0.9, sp0 = 6, sp1 = 16, spread = 30,
		accel = Vector3.new(0, 18, 0), life0 = 0.4, life1 = 0.8,
	})
	if id == "AntiMagic5Leaf" then
		VFX.screenFlash(Color3.fromRGB(10, 0, 4), 0.55, 0.45)
	end
end

local function ultimateSlash(a: Vector3, b: Vector3, col: Color3, sc: number, id: string)
	local delta = b - a
	local dist = delta.Magnitude
	if dist < 1 then
		return
	end
	local dir = delta.Unit
	local up = Vector3.new(0, 6, 0)
	local mid = (a + b) * 0.5
	local function along(t: number): Vector3
		return a + delta * t
	end

	-- Impacto de tela comum a todas as supremas
	VFX.shake(1.8, 0.55)
	VFX.fov(15, 0.5)
	VFX.screenFlash(if id == "AntiMagic5Leaf" then Color3.fromRGB(255, 30, 55) else col, 0.72, 0.4)
	VFX.light(a, col, 45, 0.6)
	VFX.ring(a - Vector3.new(0, 2.5, 0), col, 3, 26 * sc, 0.55, 0.5)
	VFX.ring(a - Vector3.new(0, 2.5, 0), WHITE, 2, 18 * sc, 0.4, 0.3, 0.05)

	if id == "Wind" then
		-- Lâminas de vento em sequência + espiral de anéis ao longo do caminho
		for i = 1, 6 do
			task.delay((i - 1) * 0.05, function()
				local h = Vector3.new(0, 1.5 + (i % 3) * 2.8, 0)
				local startCF = CFrame.lookAt(a + h, b + h)
				local p = spawnPart({
					Color = if i % 2 == 0 then Color3.fromRGB(215, 255, 230) else col,
					Size = Vector3.new(12 * sc, 0.9, 3.2),
					CFrame = startCF,
					Transparency = 0.15,
				})
				tweenDestroy(p, 0.5, {
					CFrame = startCF + dir * dist,
					Size = Vector3.new(19 * sc, 0.25, 4.5),
					Transparency = 1,
				})
			end)
		end
		for k = 1, 10 do
			VFX.dirRing(along(k / 10) + Vector3.new(0, 4, 0), dir, if k % 2 == 0 then WHITE else col, 3 * sc, 13 * sc, 0.5, k * 0.035)
		end
		VFX.burst(mid + up, { c0 = col, c1 = WHITE, count = 40, size = 0.9, sp0 = 20, sp1 = 50, spread = 90, life0 = 0.4, life1 = 0.9 })

	elseif id == "Fire" then
		-- Muralha de chamas: explosões encadeadas
		local carpet = spawnPart({
			Color = col,
			Size = Vector3.new(16 * sc, 0.4, dist),
			CFrame = CFrame.lookAt(mid - Vector3.new(0, 2.2, 0), b - Vector3.new(0, 2.2, 0)),
			Transparency = 0.2,
		})
		tweenDestroy(carpet, 0.9, { Size = Vector3.new(22 * sc, 0.1, dist), Transparency = 1 })
		for k = 1, 8 do
			task.delay((k - 1) * 0.05, function()
				local p = along(k / 8) + Vector3.new(0, 3, 0)
				local ball = spawnPart({
					Shape = Enum.PartType.Ball,
					Color = if k % 2 == 0 then col else Color3.fromRGB(255, 225, 90),
					Size = Vector3.new(5, 5, 5),
					Position = p,
					Transparency = 0.1,
				})
				tweenDestroy(ball, 0.55, { Size = Vector3.new(17 * sc, 17 * sc, 17 * sc), Transparency = 1 })
				VFX.burst(p, { c0 = Color3.fromRGB(255, 225, 90), c1 = col, count = 26, size = 1.8, sp0 = 6, sp1 = 22, spread = 70, accel = Vector3.new(0, 28, 0), life0 = 0.5, life1 = 1.1 })
				VFX.light(p, col, 26, 0.4)
			end)
		end

	elseif id == "Lightning" then
		-- Tempestade: raios do céu ao longo da trajetória + descarga horizontal
		VFX.lightning(a + Vector3.new(0, 4, 0), b + Vector3.new(0, 4, 0), Color3.fromRGB(255, 240, 110), 3, 16, 7, 0.45)
		VFX.lightning(a + Vector3.new(0, 7, 0), b + Vector3.new(0, 7, 0), col, 2, 14, 9, 0.4)
		for k = 1, 7 do
			task.delay((k - 1) * 0.06, function()
				local p = along(k / 7) + Vector3.new((math.random() - 0.5) * 12, 0, (math.random() - 0.5) * 12)
				VFX.lightning(p + Vector3.new(0, 70, 0), p, col, 3.2 * sc, 10, 9, 0.38)
				VFX.ring(p - Vector3.new(0, 2.5, 0), col, 1, 10 * sc, 0.35, 0.25)
				VFX.burst(p, { c0 = Color3.fromRGB(255, 240, 110), c1 = WHITE, count = 18, size = 0.7, sp0 = 18, sp1 = 40, life0 = 0.15, life1 = 0.4 })
				VFX.light(p, col, 30, 0.3)
			end)
		end
		VFX.screenFlash(WHITE, 0.6, 0.18)

	elseif id == "Darkness" then
		-- Fenda dimensional que termina em um buraco negro
		local ccf = CFrame.lookAt(mid + up, b + up)
		for i, ang in ipairs({ 28, -28 }) do
			local plane = spawnPart({ Color = Color3.fromRGB(8, 3, 14), Material = Enum.Material.SmoothPlastic, Size = Vector3.new(1.0, 24 * sc, dist), CFrame = ccf * CFrame.Angles(0, 0, math.rad(ang)), Transparency = 0.02 })
			local edge = spawnPart({ Color = col, Size = Vector3.new(2.6, 26 * sc, dist), CFrame = ccf * CFrame.Angles(0, 0, math.rad(ang)), Transparency = 0.35 })
			tweenDestroy(plane, 0.7, { Size = Vector3.new(0.1, 30 * sc, dist), Transparency = 1 })
			tweenDestroy(edge, 0.55 + i * 0.05, { Size = Vector3.new(0.2, 34 * sc, dist), Transparency = 1 })
		end
		local hole = spawnPart({ Shape = Enum.PartType.Ball, Color = Color3.fromRGB(6, 2, 10), Material = Enum.Material.SmoothPlastic, Size = Vector3.new(3, 3, 3), Position = b + up })
		local halo = spawnPart({ Shape = Enum.PartType.Ball, Color = col, Size = Vector3.new(30 * sc, 30 * sc, 30 * sc), Position = b + up, Transparency = 0.6 })
		tweenDestroy(hole, 0.9, { Size = Vector3.new(15 * sc, 15 * sc, 15 * sc), Transparency = 1 })
		tweenDestroy(halo, 0.9, { Size = Vector3.new(2, 2, 2), Transparency = 0.1 })
		VFX.converge(b + up, col, 24 * sc, 22, 0.8)
		VFX.ring(b - Vector3.new(0, 2.5, 0), col, 20 * sc, 3, 0.8, 0.3)

	elseif id == "Light4Leaf" then
		-- Julgamento: colunas sagradas descendo do céu + cruz de luz
		for k = 1, 7 do
			task.delay((k - 1) * 0.07, function()
				local p = along(k / 7)
				VFX.column(p - Vector3.new(0, 2.5, 0), col, 7 * sc, 95, 0.7)
				VFX.ring(p - Vector3.new(0, 2.5, 0), WHITE, 1, 12 * sc, 0.45, 0.25)
				VFX.burst(p, { c0 = col, c1 = WHITE, count = 22, size = 0.9, sp0 = 6, sp1 = 20, spread = 40, accel = Vector3.new(0, 16, 0), life0 = 0.6, life1 = 1.2 })
				VFX.light(p, col, 28, 0.5)
			end)
		end
		local crossCF = CFrame.lookAt(b + Vector3.new(0, 15, 0), b + Vector3.new(0, 15, 0) - dir)
		local v = spawnPart({ Color = col, Size = Vector3.new(2.4, 20 * sc, 0.7), CFrame = crossCF, Transparency = 0.1 })
		local h = spawnPart({ Color = WHITE, Size = Vector3.new(12 * sc, 2.4, 0.7), CFrame = crossCF * CFrame.new(0, 3, 0), Transparency = 0.1 })
		tweenDestroy(v, 0.9, { Size = Vector3.new(0.3, 32 * sc, 0.3), Transparency = 1 })
		tweenDestroy(h, 0.9, { Size = Vector3.new(20 * sc, 0.3, 0.3), Transparency = 1 })

	elseif id == "AntiMagic5Leaf" then
		-- Divisor Negro: corte em X gigante, lâminas negras com borda carmesim
		local ccf = CFrame.lookAt(mid + up, b + up)
		for i, ang in ipairs({ 42, -42 }) do
			local blade = spawnPart({ Color = Color3.fromRGB(10, 6, 12), Material = Enum.Material.SmoothPlastic, Size = Vector3.new(2.4, 36 * sc, dist), CFrame = ccf * CFrame.Angles(0, 0, math.rad(ang)), Transparency = 0 })
			local rim = spawnPart({ Color = col, Size = Vector3.new(5.2, 38 * sc, dist), CFrame = ccf * CFrame.Angles(0, 0, math.rad(ang)), Transparency = 0.3 })
			tweenDestroy(blade, 0.75, { Size = Vector3.new(0.2, 44 * sc, dist), Transparency = 1 })
			tweenDestroy(rim, 0.6 + i * 0.05, { Size = Vector3.new(0.4, 48 * sc, dist), Transparency = 1 })
		end
		for k = 1, 6 do
			local p = along(k / 6)
			VFX.burst(p + up, { c0 = col, c1 = Color3.fromRGB(10, 6, 12), count = 24, size = 1.6, sp0 = 10, sp1 = 34, spread = 120, light = 0.1, life0 = 0.5, life1 = 1.1 })
			VFX.ring(p - Vector3.new(0, 2.5, 0), col, 2, 16 * sc, 0.55, 0.3, k * 0.04)
		end
		VFX.explosion(b + up, 16 * sc, col)

	else
		local core = spawnPart({ Color = col, Size = Vector3.new(4.5 * sc, 20 * sc, dist), CFrame = CFrame.lookAt(mid + up, b + up), Transparency = 0.08 })
		local outer = spawnPart({ Color = WHITE, Size = Vector3.new(1.5 * sc, 12 * sc, dist), CFrame = CFrame.lookAt(mid + up, b + up), Transparency = 0.1 })
		tweenDestroy(core, 0.65, { Size = Vector3.new(0.2, 28 * sc, dist), Transparency = 1 })
		tweenDestroy(outer, 0.55, { Size = Vector3.new(0.1, 16 * sc, dist), Transparency = 1 })
	end

	VFX.burst(mid + up, { c0 = col, c1 = WHITE, count = 45, size = 1.2, sp0 = 16, sp1 = 44 })
end

vfxRemote.OnClientEvent:Connect(function(kind: string, a: any, b: any, c: any, d: any, e: any)
	if kind == "Slash" and typeof(a) == "CFrame" then
		-- Golpes 1-3 do combo: arcos alternando diagonal / contra-diagonal / vertical
		local col = if typeof(b) == "Color3" then b else Color3.fromRGB(255, 225, 130)
		local sc = tonumber(c) or 1
		local step = tonumber(d) or 1
		local tilts = { -32, 32, 78 }
		local tilt = tilts[step] or 0
		local cf = a * CFrame.new(0, 0.6, -3.6) * CFrame.Angles(0, 0, math.rad(tilt))
		VFX.arc(cf, col, 6.2 * sc, 150, 1.5 * sc, 0.24, a.LookVector * 3.5)
		VFX.burst(a.Position + a.LookVector * 7 + Vector3.new(0, 1, 0), {
			c0 = col, c1 = WHITE, count = 7, size = 0.6, sp0 = 10, sp1 = 26, spread = 70, life0 = 0.15, life1 = 0.35,
		})

	elseif kind == "ComboFinisher" and typeof(a) == "CFrame" then
		-- Golpe 4: corte em X, onda de choque no chão e impacto de câmera
		local col = if typeof(b) == "Color3" then b else Color3.fromRGB(255, 220, 100)
		local sc = tonumber(c) or 1
		VFX.shake(0.85, 0.25)
		VFX.fov(6, 0.25)
		local hitPos = a.Position + a.LookVector * 6
		local base = a * CFrame.new(0, 0.8, -4.2)
		VFX.arc(base * CFrame.Angles(0, 0, math.rad(42)), col, 9 * sc, 160, 2.6 * sc, 0.32, a.LookVector * 5)
		VFX.arc(base * CFrame.Angles(0, 0, math.rad(-42)), col, 9 * sc, 160, 2.6 * sc, 0.32, a.LookVector * 5)
		VFX.ring(hitPos - Vector3.new(0, 2.6, 0), col, 2, 15 * sc, 0.4, 0.4)
		VFX.ring(hitPos - Vector3.new(0, 2.6, 0), WHITE, 1, 10 * sc, 0.28, 0.22, 0.04)
		VFX.burst(hitPos + Vector3.new(0, 1, 0), { c0 = col, c1 = WHITE, count = 26, size = 1.1, sp0 = 16, sp1 = 40 })
		VFX.light(hitPos, col, 22, 0.3)

	elseif kind == "CrescentWave" and typeof(a) == "CFrame" and typeof(b) == "Vector3" then
		-- Lâminas de vento crescentes lançadas em sequência
		local col = if typeof(c) == "Color3" then c else Color3.fromRGB(80, 235, 145)
		local sc = tonumber(d) or 1
		local startPos = a.Position + Vector3.new(0, 1.4, 0)
		local travel = b - startPos
		local cf = CFrame.lookAt(startPos, b) * CFrame.Angles(0, 0, math.rad(15))
		for i = 1, 3 do
			task.delay((i - 1) * 0.07, function()
				VFX.arc(cf, if i == 2 then WHITE else col, (7 + i) * sc, 140, 1.8 * sc, 0.4, travel)
			end)
		end
		VFX.burst(b, { c0 = col, c1 = WHITE, count = 16, size = 0.9, sp0 = 10, sp1 = 28, spread = 100 })

	elseif kind == "Beam" and typeof(a) == "Vector3" and typeof(b) == "Vector3" then
		local col = if typeof(c) == "Color3" then c else Color3.fromRGB(255, 225, 80)
		local width = tonumber(d) or 2.5
		local dist = (b - a).Magnitude
		local mid = (a + b) * 0.5
		local cf = CFrame.lookAt(mid, b)
		local glow = spawnPart({ Color = col, Size = Vector3.new(width * 2.2, width * 2.2, dist), CFrame = cf, Transparency = 0.65 })
		local beam = spawnPart({ Color = col, Size = Vector3.new(width, width, dist), CFrame = cf, Transparency = 0.1 })
		local core = spawnPart({ Color = WHITE, Size = Vector3.new(width * 0.45, width * 0.45, dist), CFrame = cf })
		tweenDestroy(glow, 0.42, { Size = Vector3.new(0.2, 0.2, dist), Transparency = 1 })
		tweenDestroy(beam, 0.36, { Size = Vector3.new(0.15, 0.15, dist), Transparency = 1 })
		tweenDestroy(core, 0.28, { Size = Vector3.new(0.05, 0.05, dist), Transparency = 1 })
		local dir = (b - a).Unit
		for k = 1, 4 do
			VFX.dirRing(a + dir * (dist * k / 5), dir, col, width * 0.8, width * 3.2, 0.4, k * 0.03)
		end
		VFX.burst(a, { c0 = col, c1 = WHITE, count = 12, size = 0.9, sp0 = 8, sp1 = 22, spread = 50 })
		VFX.burst(b, { c0 = col, c1 = WHITE, count = 24, size = 1.2, sp0 = 14, sp1 = 38 })
		VFX.light(b, col, 24, 0.35)
		VFX.shake(0.5, 0.2)

	elseif kind == "Bolt" and typeof(a) == "Vector3" and typeof(b) == "Vector3" then
		-- Projétil com rastro de partículas e luz, impacto ao chegar
		local col = if typeof(c) == "Color3" then c else Color3.fromRGB(255, 130, 40)
		local sz = (tonumber(d) or 1.2) * 2.2
		local orb = spawnPart({ Shape = Enum.PartType.Ball, Color = col, Size = Vector3.new(sz, sz, sz), Position = a })
		local coreOrb = spawnPart({ Shape = Enum.PartType.Ball, Color = WHITE, Size = Vector3.new(sz * 0.55, sz * 0.55, sz * 0.55), Position = a })
		local trail = Instance.new("ParticleEmitter")
		trail.Color = ColorSequence.new(col, WHITE)
		trail.Size = NumberSequence.new(sz * 0.8, 0)
		trail.Transparency = NumberSequence.new(0.1, 1)
		trail.Lifetime = NumberRange.new(0.25, 0.45)
		trail.Speed = NumberRange.new(0, 3)
		trail.LightEmission = 0.9
		trail.Rate = 120
		trail.Parent = orb
		local pl = Instance.new("PointLight")
		pl.Color = col
		pl.Range = 16
		pl.Brightness = 4
		pl.Parent = orb
		tweenDestroy(orb, 0.26, { Position = b, Transparency = 0.5 })
		tweenDestroy(coreOrb, 0.26, { Position = b, Transparency = 0.6 })
		task.delay(0.26, function()
			VFX.burst(b, { c0 = col, c1 = WHITE, count = 20, size = 1.1, sp0 = 14, sp1 = 34 })
			VFX.light(b, col, 20, 0.3)
		end)

	elseif kind == "Explosion" and typeof(a) == "Vector3" then
		local radius = tonumber(b) or 10
		local col = if typeof(c) == "Color3" then c else Color3.fromRGB(255, 120, 40)
		VFX.explosion(a, radius, col)

	elseif kind == "Pillar" and typeof(a) == "Vector3" then
		local radius = tonumber(b) or 15
		local col = if typeof(c) == "Color3" then c else Color3.fromRGB(255, 155, 45)
		VFX.column(a - Vector3.new(0, 2.5, 0), col, radius * 0.5, 70, 0.6)
		VFX.ring(a - Vector3.new(0, 2.5, 0), col, 2, radius * 1.4, 0.5, 0.35)
		VFX.burst(a, { c0 = col, c1 = WHITE, count = 40, size = 1.4, sp0 = 6, sp1 = 22, spread = 30, accel = Vector3.new(0, 26, 0), life0 = 0.6, life1 = 1.2 })
		VFX.light(a, col, radius * 2.2, 0.5)
		VFX.shake(0.7, 0.3)

	elseif kind == "Tornado" and typeof(a) == "Vector3" then
		-- Anéis giratórios empilhados, cada vez maiores, subindo em espiral
		local radius = tonumber(b) or 12
		local col = if typeof(c) == "Color3" then c else Color3.fromRGB(85, 240, 150)
		for i = 1, 6 do
			local startCF = CFrame.new(a + Vector3.new(0, i * 3.4, 0)) * CFrame.Angles(0, 0, math.rad(90))
			local ring = spawnPart({
				Shape = Enum.PartType.Cylinder,
				Color = if i % 2 == 0 then WHITE else col,
				Size = Vector3.new(0.9, 3 + i * 2, 3 + i * 2),
				CFrame = startCF,
				Transparency = 0.25,
			})
			tweenDestroy(ring, 0.95, {
				Size = Vector3.new(0.3, radius * (0.9 + i * 0.12), radius * (0.9 + i * 0.12)),
				CFrame = CFrame.new(a + Vector3.new(0, i * 5.5, 0)) * CFrame.Angles(math.rad(i * 22), 0, math.rad(90)),
				Transparency = 1,
			})
		end
		VFX.ring(a - Vector3.new(0, 2.5, 0), col, 3, radius * 1.3, 0.7, 0.3)
		VFX.burst(a, { c0 = col, c1 = WHITE, count = 50, size = 0.8, sp0 = 10, sp1 = 28, spread = 60, accel = Vector3.new(0, 24, 0), life0 = 0.7, life1 = 1.3 })
		VFX.shake(0.5, 0.4)

	elseif kind == "ThunderStorm" and typeof(a) == "Vector3" then
		local radius = tonumber(b) or 18
		local col = if typeof(c) == "Color3" then c else Color3.fromRGB(80, 205, 255)
		for k = 1, 6 do
			task.delay((k - 1) * 0.05, function()
				local p = a + Vector3.new((math.random() - 0.5) * radius * 1.6, 0, (math.random() - 0.5) * radius * 1.6)
				VFX.lightning(p + Vector3.new((math.random() - 0.5) * 10, 60, (math.random() - 0.5) * 10), p, col, 2.2, 9, 8, 0.3)
				VFX.ring(p - Vector3.new(0, 2.5, 0), col, 1, 7, 0.3, 0.2)
				VFX.burst(p, { c0 = Color3.fromRGB(255, 240, 110), c1 = col, count = 14, size = 0.6, sp0 = 16, sp1 = 36, life0 = 0.15, life1 = 0.35 })
			end)
		end
		VFX.light(a, col, 40, 0.4)
		VFX.shake(0.7, 0.3)

	elseif kind == "BlackHole" and typeof(a) == "Vector3" then
		local radius = tonumber(b) or 16
		local col = if typeof(c) == "Color3" then c else Color3.fromRGB(135, 50, 220)
		local core = spawnPart({ Shape = Enum.PartType.Ball, Color = Color3.fromRGB(6, 2, 10), Material = Enum.Material.SmoothPlastic, Size = Vector3.new(7, 7, 7), Position = a })
		local aura = spawnPart({ Shape = Enum.PartType.Ball, Color = col, Size = Vector3.new(radius * 1.8, radius * 1.8, radius * 1.8), Position = a, Transparency = 0.55 })
		tweenDestroy(aura, 1.0, { Size = Vector3.new(3, 3, 3), Transparency = 0.1 })
		tweenDestroy(core, 1.05, { Size = Vector3.new(0.5, 0.5, 0.5), Transparency = 1 })
		-- disco de acreção girando
		for i = 1, 3 do
			local disk = spawnPart({
				Shape = Enum.PartType.Cylinder, Color = if i == 2 then WHITE else col,
				Size = Vector3.new(0.25, radius * (1.1 + i * 0.3), radius * (1.1 + i * 0.3)),
				CFrame = CFrame.new(a) * CFrame.Angles(math.rad(i * 18), 0, math.rad(90)), Transparency = 0.35,
			})
			tweenDestroy(disk, 1.0, {
				Size = Vector3.new(0.1, 3, 3),
				CFrame = CFrame.new(a) * CFrame.Angles(math.rad(i * 18 + 200), 0, math.rad(90)),
				Transparency = 1,
			})
		end
		VFX.converge(a, col, radius * 1.1, 20, 0.9)
		VFX.light(a, col, radius * 2, 0.9)

	elseif kind == "DimensionSlash" and typeof(a) == "Vector3" and typeof(b) == "Vector3" then
		local col = if typeof(c) == "Color3" then c else Color3.fromRGB(145, 55, 235)
		local sc = tonumber(d) or 1
		local dist = (b - a).Magnitude
		local mid = (a + b) * 0.5
		local ccf = CFrame.lookAt(mid + Vector3.new(0, 5, 0), b + Vector3.new(0, 5, 0))
		for i, ang in ipairs({ 22, -22 }) do
			local dark = spawnPart({ Color = Color3.fromRGB(8, 3, 14), Material = Enum.Material.SmoothPlastic, Size = Vector3.new(0.7, 16 * sc, dist), CFrame = ccf * CFrame.Angles(0, 0, math.rad(ang)) })
			local rim = spawnPart({ Color = col, Size = Vector3.new(2.2, 17 * sc, dist), CFrame = ccf * CFrame.Angles(0, 0, math.rad(ang)), Transparency = 0.35 })
			tweenDestroy(dark, 0.55, { Size = Vector3.new(0.1, 24 * sc, dist), Transparency = 1 })
			tweenDestroy(rim, 0.45 + i * 0.05, { Size = Vector3.new(0.2, 26 * sc, dist), Transparency = 1 })
		end
		VFX.burst(mid + Vector3.new(0, 5, 0), { c0 = col, c1 = Color3.fromRGB(20, 8, 30), count = 30, size = 1.3, sp0 = 10, sp1 = 30, spread = 100, light = 0.3 })
		VFX.shake(0.7, 0.3)

	elseif kind == "SwordRain" and typeof(a) == "Vector3" and typeof(b) == "Vector3" then
		local col = if typeof(c) == "Color3" then c else Color3.fromRGB(255, 225, 80)
		local rad = tonumber(d) or 14
		for i = 1, 9 do
			task.delay((i - 1) * 0.04, function()
				local ang = (i / 9) * math.pi * 2
				local sOrigin = a + Vector3.new(math.cos(ang) * 5, 14, math.sin(ang) * 5)
				local sDest = b + Vector3.new((math.random() - 0.5) * rad, 0.5, (math.random() - 0.5) * rad)
				local startCF = CFrame.lookAt(sOrigin, sDest)
				local sword = spawnPart({ Color = col, Size = Vector3.new(0.7, 0.7, 7.5), CFrame = startCF })
				local swordCore = spawnPart({ Color = WHITE, Size = Vector3.new(0.25, 0.25, 7.5), CFrame = startCF })
				tweenDestroy(sword, 0.4, { CFrame = CFrame.lookAt(sDest, sDest + (sDest - sOrigin)), Transparency = 0.85 })
				tweenDestroy(swordCore, 0.4, { CFrame = CFrame.lookAt(sDest, sDest + (sDest - sOrigin)), Transparency = 0.85 })
				task.delay(0.38, function()
					VFX.ring(sDest - Vector3.new(0, 0.4, 0), col, 0.5, 6, 0.3, 0.2)
					VFX.burst(sDest, { c0 = col, c1 = WHITE, count = 8, size = 0.7, sp0 = 10, sp1 = 24, spread = 80, life0 = 0.15, life1 = 0.4 })
				end)
			end)
		end
		VFX.shake(0.5, 0.4)

	elseif kind == "TransformBurst" and typeof(a) == "Vector3" then
		-- Despertar: ondas de choque, pilar de luz, domo de mana e partículas ascendentes
		local col = if typeof(b) == "Color3" then b else Color3.fromRGB(255, 215, 75)
		local ground = a - Vector3.new(0, 2.8, 0)
		VFX.shake(1.3, 0.55)
		VFX.fov(11, 0.6)
		VFX.screenFlash(col, 0.62, 0.55)
		VFX.light(a, col, 60, 0.9)
		for i = 1, 3 do
			VFX.ring(ground, if i == 2 then WHITE else col, 2, 18 + i * 8, 0.55 + i * 0.1, 0.45, (i - 1) * 0.1)
		end
		VFX.column(ground, col, 7, 90, 0.9)
		local dome = spawnPart({ Shape = Enum.PartType.Ball, Color = col, Size = Vector3.new(6, 6, 6), Position = a, Transparency = 0.45 })
		tweenDestroy(dome, 0.7, { Size = Vector3.new(44, 44, 44), Transparency = 1 })
		for i = 1, 14 do
			task.delay(i * 0.025, function()
				local ang = (i / 14) * math.pi * 2
				local mote = spawnPart({
					Shape = Enum.PartType.Ball, Color = if i % 2 == 0 then WHITE else col, Size = Vector3.new(1.1, 1.1, 1.1),
					Position = ground + Vector3.new(math.cos(ang) * 6, 0.5, math.sin(ang) * 6),
				})
				tweenDestroy(mote, 0.9, {
					Position = ground + Vector3.new(math.cos(ang + 1.2) * 3, 22 + (i % 4) * 4, math.sin(ang + 1.2) * 3),
					Transparency = 1,
				})
			end)
		end
		VFX.burst(a, { c0 = col, c1 = WHITE, count = 70, size = 1.3, sp0 = 6, sp1 = 28, spread = 40, accel = Vector3.new(0, 30, 0), life0 = 0.7, life1 = 1.4 })

	elseif kind == "UltimateCharge" and typeof(a) == "Vector3" then
		local col = if typeof(b) == "Color3" then b else Color3.fromRGB(255, 220, 90)
		ultimateCharge(a, col, tonumber(c) or 1, tostring(d))

	elseif kind == "MagicCircle" and typeof(a) == "Vector3" then
		local col = if typeof(b) == "Color3" then b else Color3.fromRGB(255, 220, 90)
		local rad = tonumber(c) or 8
		VFX.magicCircle(a, col, rad, if rad > 12 then 1.0 else 0.7)

	elseif kind == "UltimateSlash" and typeof(a) == "Vector3" and typeof(b) == "Vector3" then
		local col = if typeof(c) == "Color3" then c else Color3.fromRGB(220, 45, 75)
		ultimateSlash(a, b, col, tonumber(d) or 1, tostring(e))

	elseif kind == "BossTelegraph" and typeof(a) == "Vector3" then
		local radius = tonumber(b) or 16
		local col = if typeof(c) == "Color3" then c else Color3.fromRGB(255, 55, 75)
		local warn = spawnPart({
			Shape = Enum.PartType.Cylinder,
			Color = col,
			Size = Vector3.new(0.35, 2, 2),
			CFrame = CFrame.new(Vector3.new(a.X, a.Y - 2.2, a.Z)) * CFrame.Angles(0, 0, math.rad(90)),
			Transparency = 0.45,
		})
		tweenDestroy(warn, 1.12, {
			Size = Vector3.new(0.35, radius * 2, radius * 2),
			Transparency = 0.2,
		})

	elseif kind == "LevelUp" and typeof(a) == "Vector3" then
		local p = spawnPart({
			Shape = Enum.PartType.Cylinder,
			Color = Color3.fromRGB(255, 220, 75),
			Size = Vector3.new(28, 5, 5),
			CFrame = CFrame.new(a + Vector3.new(0, 10, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Transparency = 0.25,
		})
		tweenDestroy(p, 0.8, { Size = Vector3.new(36, 16, 16), Transparency = 1 })

	elseif kind == "DamageNumber" and typeof(a) == "Vector3" then
		local val = tonumber(b) or 0
		local isCrit = c == true
		local customCol = if typeof(d) == "Color3" then d else nil
		VFX.burst(a, {
			c0 = customCol or Color3.fromRGB(255, 240, 200), c1 = WHITE, count = if isCrit then 16 else 6,
			size = if isCrit then 1.0 else 0.55, sp0 = 10, sp1 = 26, life0 = 0.15, life1 = 0.35,
		})

		local anchor = spawnPart({
			Transparency = 1,
			Size = Vector3.new(0.2, 0.2, 0.2),
			Position = a + Vector3.new((math.random() - 0.5) * 2.5, 0, (math.random() - 0.5) * 2.5),
		})

		local bgui = Instance.new("BillboardGui")
		bgui.Size = if isCrit then UDim2.fromOffset(130, 46) else UDim2.fromOffset(92, 34)
		bgui.AlwaysOnTop = true
		bgui.Parent = anchor

		local txt = Instance.new("TextLabel")
		txt.Size = UDim2.fromScale(1, 1)
		txt.BackgroundTransparency = 1
		txt.Text = if isCrit then ("CRIT " .. tostring(val) .. "!") else tostring(val)
		txt.TextColor3 = if isCrit
			then Color3.fromRGB(255, 220, 60)
			else (customCol or Color3.fromRGB(255, 255, 255))
		txt.TextStrokeTransparency = 0.2
		txt.Font = Enum.Font.GothamBold
		txt.TextScaled = true
		txt.Parent = bgui

		TweenService:Create(anchor, TweenInfo.new(0.78, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = anchor.Position + Vector3.new(0, 4.2, 0),
		}):Play()
		local fade = TweenService:Create(txt, TweenInfo.new(0.78), {
			TextTransparency = 1,
			TextStrokeTransparency = 1,
		})
		fade:Play()
		fade.Completed:Connect(function()
			anchor:Destroy()
		end)
	end
end)

-- ---------------------------------------------------------
-- ANIMAÇÃO DOS MODOS [V]: asas batendo, halo e círculo mágico girando
-- (roda só no cliente, nos Welds criados pelo servidor)
-- ---------------------------------------------------------
local baseC0: { [Instance]: CFrame } = setmetatable({}, { __mode = "k" }) :: any

RunService.Heartbeat:Connect(function()
	local t = os.clock()
	for _, plr in ipairs(Players:GetPlayers()) do
		local char = plr.Character
		local tf = char and char:FindFirstChild("TransformVisuals")
		if tf then
			for _, part in ipairs(tf:GetChildren()) do
				local weld = part:FindFirstChildOfClass("Weld")
				if weld then
					local base = baseC0[weld]
					if not base then
						base = weld.C0
						baseC0[weld] = base
					end
					local name = part.Name
					if string.sub(name, 1, 9) == "WingBlade" then
						local idx = tonumber(string.sub(name, 10)) or 1
						local side = if base.Position.X >= 0 then 1 else -1
						local pivot = CFrame.new(side * 0.8, 1.4, 0.5)
						local flap = math.sin(t * 2.6 - idx * 0.35) * (0.16 + idx * 0.04) * side
						weld.C0 = pivot * CFrame.Angles(0, flap, flap * 0.5) * pivot:Inverse() * base
					elseif name == "SpiritCrown" then
						weld.C0 = base * CFrame.Angles(t * 2.2, 0, 0)
					elseif name == "TransformFootRing" then
						weld.C0 = base * CFrame.Angles(-t * 1.4, 0, 0)
					elseif name == "GlowEye" then
						part.Transparency = 0.05 + (math.sin(t * 6) * 0.5 + 0.5) * 0.35
					end
				end
			end
		end
	end
end)

-- =========================================================
-- CONEXÕES DOS REMOTES DO SERVIDOR
-- =========================================================
stateRemote.OnClientEvent:Connect(function(newState)
	state = newState
	refreshHUD()
end)

notifyRemote.OnClientEvent:Connect(function(msg, col)
	showNotification(msg, col)
end)

openMenuRemote.OnClientEvent:Connect(function(menuKey: string)
	if modals[menuKey] then
		toggleModal(menuKey, true)
	end
end)

dialogueRemote.OnClientEvent:Connect(function(speaker: string, body: string)
	dlgSpeaker.Text = "♣ " .. speaker
	dlgBody.Text = body
	dialogueBox.Visible = true
end)

refreshHUD()
