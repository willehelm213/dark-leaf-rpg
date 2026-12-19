--!strict
-- Orquestrador principal do servidor Dark Leaf: Mundo, Jogadores, Inimigos, Magias, Sorteio de Grimório, Atributos, Patentes e Portais

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("DarkLeafShared"):WaitForChild("DarkLeafConfig"))
local WorldBuilder = require(script.Parent:WaitForChild("WorldBuilder"))
local PlayerManager = require(script.Parent:WaitForChild("PlayerManager"))
local EnemyAI = require(script.Parent:WaitForChild("EnemyAI"))
local SpellSystem = require(script.Parent:WaitForChild("SpellSystem"))

-- 1. Cria pasta de RemoteEvents
local remotes = ReplicatedStorage:FindFirstChild("DarkLeafRemotes") :: Folder?
if not remotes then
	remotes = Instance.new("Folder")
	remotes.Name = "DarkLeafRemotes"
	remotes.Parent = ReplicatedStorage
end

local function makeRemote(name: string): RemoteEvent
	local ex = remotes:FindFirstChild(name)
	if ex and ex:IsA("RemoteEvent") then
		return ex
	end
	local re = Instance.new("RemoteEvent")
	re.Name = name
	re.Parent = remotes
	return re
end

local combatRemote = makeRemote("CombatInput")
local menuActionRemote = makeRemote("MenuAction")
local _stateRemote = makeRemote("StateSync")
local _notifyRemote = makeRemote("Notification")
local _vfxRemote = makeRemote("SpellVFX")
local openMenuRemote = makeRemote("OpenMenu")
local _dialogueRemote = makeRemote("Dialogue")

-- 2. Inicializa subsistemas
PlayerManager.Init(remotes)
EnemyAI.Init(remotes)
SpellSystem.Init(remotes)

local worldData = WorldBuilder.Build()

-- 3. Conecta NPCs do Mundo
worldData.Prompts.PadreOrsi.Triggered:Connect(function(player)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health > 0 then
		hum.Health = hum.MaxHealth
	end
	local live = PlayerManager.GetLive(player)
	local comp = PlayerManager.ComputeStats(player)
	if live then
		live.CurrentMana = comp.MaxMana
	end

	local advanced = PlayerManager.AdvanceStory(player, "TalkNPC", "PadreOrsi", 1)
	if not advanced then
		PlayerManager.ShowDialogue(
			player,
			"Padre Orsi",
			"Que a luz proteja você, meu filho! Sua Vida e sua Mana foram totalmente restauradas aqui na Igreja de Hage!"
		)
	end
end)

worldData.Prompts.MestreDrev.Triggered:Connect(function(player)
	openMenuRemote:FireClient(player, "Grimoire")
end)

worldData.Prompts.CapitaoYami.Triggered:Connect(function(player)
	local advanced = PlayerManager.AdvanceStory(player, "TalkNPC", "CapitaoYami", 1)
	if not advanced then
		PlayerManager.ShowDialogue(
			player,
			"Capitão Yami Sukehiro",
			"Não fique aí parado me encarando! Vá treinar, aumentar sua Patente e superar seus limites, garoto!"
		)
	end
end)

worldData.Prompts.Magna.Triggered:Connect(function(player)
	local advanced = PlayerManager.AdvanceStory(player, "TalkNPC", "Magna", 1)
	if not advanced then
		PlayerManager.ShowDialogue(
			player,
			"Magna Swing",
			"Hahaha! Essa Floresta de Saussy é um ótimo lugar pra esquentar os músculos com minha Magia de Fogo!"
		)
	end
end)

worldData.Prompts.Luck.Triggered:Connect(function(player)
	local advanced = PlayerManager.AdvanceStory(player, "TalkNPC", "Luck", 1)
	if not advanced then
		PlayerManager.ShowDialogue(
			player,
			"Luck Voltia",
			"Lá no fundo da Masmorra tem inimigos super fortes do Reino Diamond! Vai lá lutar com eles!"
		)
	end
end)

worldData.Prompts.MercadorReal.Triggered:Connect(function(player)
	openMenuRemote:FireClient(player, "RankShop")
end)

worldData.Prompts.Finral.Triggered:Connect(function(player)
	openMenuRemote:FireClient(player, "Portals")
end)

-- 4. Spawna todos os inimigos e vilões pelas 6 regiões
for enemyId, coords in pairs(worldData.EnemySpawns) do
	for _, pos in ipairs(coords) do
		EnemyAI.SpawnLoop(enemyId, pos)
	end
end

-- 5. Sorteio ponderado de Grimórios
local function rollGrimoireId(): string
	local totalWeight = 0
	for _, id in ipairs(Config.GrimoireOrder) do
		totalWeight += Config.Grimoires[id].Weight
	end
	local pick = math.random() * totalWeight
	local acc = 0
	for _, id in ipairs(Config.GrimoireOrder) do
		acc += Config.Grimoires[id].Weight
		if pick <= acc then
			return id
		end
	end
	return "Wind"
end

-- 6. Eventos de Combate e Movimento (Cliente -> Servidor)
combatRemote.OnServerEvent:Connect(function(player, action: string, arg1: any, arg2: any)
	if action == "BasicAttack" then
		SpellSystem.BasicAttack(player)
	elseif action == "CastSpell" and type(arg1) == "string" then
		local aimPos = if typeof(arg2) == "Vector3" then arg2 else nil
		SpellSystem.CastSpell(player, arg1, aimPos)
	elseif action == "Transform" then
		SpellSystem.ActivateTransform(player)
	elseif action == "Block" and type(arg1) == "boolean" then
		SpellSystem.SetBlocking(player, arg1)
	elseif action == "Sprint" and type(arg1) == "boolean" then
		local live = PlayerManager.GetLive(player)
		if live then
			live.IsSprinting = arg1
			PlayerManager.RefreshMovementSpeed(player)
		end
	end
end)

-- 7. Ações dos Menus (Grimório, Atributos, Patente, Loja e Portais)
menuActionRemote.OnServerEvent:Connect(function(player, action: string, arg1: any, arg2: any)
	local prof = PlayerManager.GetProfile(player)
	if not prof then
		return
	end

	-- GIRAR / DESPERTAR GRIMÓRIO
	if action == "SpinGrimoire" then
		local useYul = arg1 == true
		if not useYul then
			if prof.Spins <= 0 then
				PlayerManager.Notify(player, "Você não tem Giros! Ganhe na História ou gire com Yul.", Color3.fromRGB(255, 115, 115))
				return
			end
			prof.Spins -= 1
		else
			if prof.Yul < Config.SpinCostYul then
				PlayerManager.Notify(player, "Yul insuficiente para girar Grimório!", Color3.fromRGB(255, 115, 115))
				return
			end
			prof.Yul -= Config.SpinCostYul
		end

		local rolledId = rollGrimoireId()
		local grim = Config.Grimoires[rolledId]
		prof.GrimoireId = rolledId
		prof.UnlockedGrimoires[rolledId] = true

		local live = PlayerManager.GetLive(player)
		if live then
			live.TransformActive = false
		end

		PlayerManager.RefreshCharacterVisuals(player)
		PlayerManager.AdvanceStory(player, "AwakenGrimoire", rolledId, 1)
		PlayerManager.Notify(
			player,
			string.format("DESPERTOU: %s [%s — %d Folhas]!", grim.Name, grim.Rarity, grim.CloverLeaves),
			grim.PrimaryColor
		)
		PlayerManager.SyncClient(player)

	-- EQUIPAR UM GRIMÓRIO JÁ DESBLOQUEADO NA COLEÇÃO
	elseif action == "EquipUnlockedGrimoire" and type(arg1) == "string" then
		local grim = Config.Grimoires[arg1]
		if not grim or not prof.UnlockedGrimoires[arg1] then
			return
		end
		prof.GrimoireId = arg1
		local live = PlayerManager.GetLive(player)
		if live then
			live.TransformActive = false
		end
		PlayerManager.RefreshCharacterVisuals(player)
		PlayerManager.Notify(player, "Equipou da Coleção: " .. grim.Name, grim.PrimaryColor)
		PlayerManager.SyncClient(player)

	-- DISTRIBUIR PONTOS DE ATRIBUTO
	elseif action == "AddStat" and type(arg1) == "string" then
		local amount = if type(arg2) == "number" then math.floor(math.clamp(arg2, 1, 25)) else 1
		if (prof.Stats :: any)[arg1] == nil or prof.StatPoints <= 0 then
			return
		end
		local spend = math.min(prof.StatPoints, amount)
		prof.StatPoints -= spend
		local stats = prof.Stats :: any
		stats[arg1] += spend
		PlayerManager.SyncClient(player)

	-- RESETAR ATRIBUTOS
	elseif action == "ResetStats" then
		if prof.Yul < Config.StatResetCostYul then
			PlayerManager.Notify(player, "Precisa de " .. tostring(Config.StatResetCostYul) .. " Yul para resetar atributos!", Color3.fromRGB(255, 115, 115))
			return
		end
		prof.Yul -= Config.StatResetCostYul
		local totalInvested = (prof.Stats.STR - 1) + (prof.Stats.MAG - 1) + (prof.Stats.MANA - 1) + (prof.Stats.VIT - 1) + (prof.Stats.AGI - 1)
		prof.Stats = { STR = 1, MAG = 1, MANA = 1, VIT = 1, AGI = 1 }
		prof.StatPoints += math.max(0, totalInvested)
		PlayerManager.Notify(player, "Atributos resetados com sucesso!", Color3.fromRGB(130, 235, 255))
		PlayerManager.SyncClient(player)

	-- PROMOVER PATENTE DE CAVALEIRO MÁGICO
	elseif action == "PromoteRank" then
		local nextIdx = prof.RankIndex + 1
		local nextRank = Config.Ranks[nextIdx]
		if not nextRank then
			PlayerManager.Notify(player, "Você já alcançou o posto supremo de Rei Mago!", Color3.fromRGB(255, 220, 75))
			return
		end
		if prof.Level < nextRank.MinLevel or prof.MeritStars < nextRank.RequiredStars then
			PlayerManager.Notify(
				player,
				string.format("Requisitos: Nv. %d e %d★ Estrelas de Mérito!", nextRank.MinLevel, nextRank.RequiredStars),
				Color3.fromRGB(255, 125, 110)
			)
			return
		end
		prof.RankIndex = nextIdx
		PlayerManager.AdvanceStory(player, "ReachRank", tostring(nextIdx), 1)
		PlayerManager.Notify(
			player,
			string.format("PROMOVIDO A %s! (Poder %.2fx)", string.upper(nextRank.Name), nextRank.PowerMult),
			nextRank.Color
		)
		PlayerManager.SyncClient(player)

	-- COMPRAR / EQUIPAR ARMA OU ARTEFATO
	elseif action == "BuyOrEquipArtifact" and type(arg1) == "string" then
		local art = Config.ArtifactsById[arg1]
		if not art then
			return
		end
		if prof.OwnedArtifacts[arg1] then
			prof.EquippedArtifact = arg1
			PlayerManager.RefreshCharacterVisuals(player)
			PlayerManager.Notify(player, "Equipou: " .. art.Name, art.Color)
			PlayerManager.SyncClient(player)
			return
		end
		if prof.Yul < art.Price then
			PlayerManager.Notify(player, "Yul insuficiente para " .. art.Name, Color3.fromRGB(255, 115, 115))
			return
		end
		prof.Yul -= art.Price
		prof.OwnedArtifacts[arg1] = true
		prof.EquippedArtifact = arg1
		PlayerManager.RefreshCharacterVisuals(player)
		PlayerManager.Notify(player, "Comprou e equipou: " .. art.Name .. "!", art.Color)
		PlayerManager.SyncClient(player)

	-- PORTAL ESPACIAL DE FINRAL (Viagem Rápida)
	elseif action == "TeleportPortal" and type(arg1) == "string" then
		for _, p in ipairs(Config.Portals) do
			if p.Id == arg1 then
				if prof.Level < p.MinLevel then
					PlayerManager.Notify(player, "Nível mínimo para este portal: Nv. " .. tostring(p.MinLevel), Color3.fromRGB(255, 120, 110))
					return
				end
				local char = player.Character
				local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
				if root then
					root.CFrame = CFrame.new(p.Position)
					PlayerManager.Notify(player, "Magia Espacial de Finral → " .. p.Name, Color3.fromRGB(185, 125, 255))
				end
				return
			end
		end
	end
end)

-- 8. Ciclo de vida dos jogadores
Players.PlayerAdded:Connect(PlayerManager.LoadPlayer)
for _, plr in ipairs(Players:GetPlayers()) do
	task.spawn(PlayerManager.LoadPlayer, plr)
end

Players.PlayerRemoving:Connect(function(plr)
	SpellSystem.ClearPlayer(plr)
	PlayerManager.SavePlayer(plr)
end)

game:BindToClose(function()
	for _, plr in ipairs(Players:GetPlayers()) do
		PlayerManager.SavePlayer(plr)
	end
end)
