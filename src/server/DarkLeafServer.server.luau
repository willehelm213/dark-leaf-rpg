--!strict
-- Dark Leaf: Sea of Clover — Orquestrador Principal do Servidor
-- Conecta Mundo 6-Ilhas, Baús de Tesouro 3D, Quadros de Quests Blox Fruits, Gacha & Estoque Direto de Grimórios,
-- Treinadores Secretos (Mana Skin [J], Sentido de Ki [H], Passo de Mana, Relíquia Demon-Dweller), Voo [F]/[4] e Combate!

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("DarkLeafShared"):WaitForChild("DarkLeafConfig"))
local WorldBuilder = require(script.Parent:WaitForChild("WorldBuilder"))
local PlayerManager = require(script.Parent:WaitForChild("PlayerManager"))
local EnemyAI = require(script.Parent:WaitForChild("EnemyAI"))
local SpellSystem = require(script.Parent:WaitForChild("SpellSystem"))

-- 1. RemoteEvents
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
local vfxRemote = makeRemote("SpellVFX")
local openMenuRemote = makeRemote("OpenMenu")

-- 2. Inicializa Subsistemas & Arquipélago
PlayerManager.Init(remotes)
EnemyAI.Init(remotes)
SpellSystem.Init(remotes)

local worldData = WorldBuilder.Build()

-- 3. Conecta Baús de Tesouro 3D (Respawn individual a cada 65s!)
if worldData.ChestsFolder then
	for _, chest in ipairs(worldData.ChestsFolder:GetChildren()) do
		local prompt = chest:FindFirstChild("ChestPrompt", true) :: ProximityPrompt?
		if prompt then
			prompt.Triggered:Connect(function(player)
				if chest:GetAttribute("Available") ~= true then
					return
				end
				chest:SetAttribute("Available", false)
				prompt.Enabled = false

				local hl = chest:FindFirstChild("ChestHighlight") :: Highlight?
				if hl then hl.Enabled = false end
				for _, p in ipairs(chest:GetDescendants()) do
					if p:IsA("BasePart") then
						p.Transparency = 0.75
					end
				end

				local yul = tonumber(chest:GetAttribute("RewardYul")) or 1000
				local xp = tonumber(chest:GetAttribute("RewardXP")) or 300
				local spins = tonumber(chest:GetAttribute("RewardSpins")) or 0
				local prof = PlayerManager.GetProfile(player)
				if prof and spins > 0 then
					prof.Spins += spins
				end
				PlayerManager.GrantCombatRewards(player, yul, xp, 0, nil, nil)
				PlayerManager.Notify(
					player,
					if spins > 0
						then string.format("★ BAÚ ARCANO ABERTO! +%d Yul | +%d XP | +%d Giro!", yul, xp, spins)
						else string.format("✦ Baú aberto! +%d Yul | +%d XP!", yul, xp),
					Color3.fromRGB(255, 215, 70)
				)

				local primary = chest.PrimaryPart or chest:FindFirstChildWhichIsA("BasePart", true)
				if primary then
					vfxRemote:FireAllClients("AnimeVFX", "Shiny-01", primary.Position, Color3.fromRGB(255, 220, 75), 1.3)
				end

				task.delay(65, function()
					if chest.Parent then
						chest:SetAttribute("Available", true)
						prompt.Enabled = true
						if hl then hl.Enabled = true end
						for _, p in ipairs(chest:GetDescendants()) do
							if p:IsA("BasePart") then
								p.Transparency = 0
							end
						end
					end
				end)
			end)
		end
	end
end

-- 4. Conecta NPCs de Contratos, Torre dos Grimórios, Portais Espaciais e Treinadores!
local questNPCRegionMap = {
	QuestHage = "HageVillage",
	QuestSaussy = "SaussyForest",
	QuestDungeon = "CrystalDungeon",
	QuestCapital = "CloverCapital",
}

for npcName, regionId in pairs(questNPCRegionMap) do
	local pr = worldData.Prompts[npcName]
	if pr then
		pr.Triggered:Connect(function(player)
			local prof = PlayerManager.GetProfile(player)
			if prof then
				prof.HomeRegion = regionId
			end
			openMenuRemote:FireClient(player, "QuestBoard", regionId)
		end)
	end
end

for _, dealerKey in ipairs({ "MestreDrev", "DealerCapital" }) do
	local pr = worldData.Prompts[dealerKey]
	if pr then
		pr.Triggered:Connect(function(player)
			openMenuRemote:FireClient(player, "Grimoire")
		end)
	end
end

for _, portalKey in ipairs({ "FinralHage", "FinralCapital", "FinralShadow" }) do
	local pr = worldData.Prompts[portalKey]
	if pr then
		pr.Triggered:Connect(function(player)
			openMenuRemote:FireClient(player, "Islands")
		end)
	end
end

if worldData.Prompts.TrainerManaStep then
	worldData.Prompts.TrainerManaStep.Triggered:Connect(function(player)
		openMenuRemote:FireClient(player, "Trainer", "ManaStep")
	end)
end
if worldData.Prompts.TrainerMereoleona then
	worldData.Prompts.TrainerMereoleona.Triggered:Connect(function(player)
		openMenuRemote:FireClient(player, "Trainer", "Mereoleona")
	end)
end
if worldData.Prompts.CapitaoYami then
	worldData.Prompts.CapitaoYami.Triggered:Connect(function(player)
		local prof = PlayerManager.GetProfile(player)
		if prof and prof.StoryChapter == 3 then
			PlayerManager.AdvanceStoryChapter(player)
		end
		openMenuRemote:FireClient(player, "Trainer", "CapitaoYami")
	end)
end
if worldData.Prompts.DemonDwellerAltar then
	worldData.Prompts.DemonDwellerAltar.Triggered:Connect(function(player)
		openMenuRemote:FireClient(player, "Trainer", "DemonDweller")
	end)
end

-- 5. Spawna todos os Clusters de Inimigos e Raid Bosses!
for enemyId, coords in pairs(worldData.EnemySpawns) do
	for _, pos in ipairs(coords) do
		EnemyAI.SpawnLoop(enemyId, pos)
	end
end

-- 6. Inputs de Combate, Troca de Slot [1-4], Mana Skin [J], Ki [H] e Voo [F]
combatRemote.OnServerEvent:Connect(function(player, action: string, arg1: any, arg2: any)
	local prof = PlayerManager.GetProfile(player)
	local live = PlayerManager.GetLive(player)
	if not prof or not live then
		return
	end

	if action == "SelectSlot" and type(arg1) == "number" then
		local slot = math.clamp(math.floor(arg1), 1, 4)
		live.ActiveSlot = slot
		live.ComboCount = 0
		if slot == 4 then
			live.FlightActive = true
		elseif live.FlightActive and slot ~= 2 then
			live.FlightActive = false
		end
		PlayerManager.RefreshCharacterVisuals(player)
		PlayerManager.SyncClient(player)

	elseif action == "BasicAttack" then
		local aim = if typeof(arg1) == "Vector3" then arg1 else nil
		SpellSystem.BasicAttack(player, aim)

	elseif action == "CastSkill" and type(arg1) == "string" then
		local aim = if typeof(arg2) == "Vector3" then arg2 else nil
		SpellSystem.CastSkill(player, arg1, aim)

	elseif action == "Transform" then
		SpellSystem.ActivateTransform(player)

	elseif action == "ToggleManaSkin" then
		if not prof.HasManaSkin then
			PlayerManager.Notify(player, "Aprenda Mana Skin [J] com Mereoleona na Ilha de Saussy!", Color3.fromRGB(255, 140, 85))
			return
		end
		live.ManaSkinActive = not live.ManaSkinActive
		PlayerManager.RefreshCharacterVisuals(player)
		PlayerManager.Notify(
			player,
			if live.ManaSkinActive then "⚡ MANA SKIN ATIVADA! (+22% Dano & Defesa)" else "Mana Skin desativada.",
			Color3.fromRGB(95, 220, 255)
		)
		PlayerManager.SyncClient(player)

	elseif action == "ToggleKi" then
		if not prof.HasKiSensing then
			PlayerManager.Notify(player, "Aprenda Sentido de Ki [H] com o Capitão Yami no QG dos Touros Negros!", Color3.fromRGB(190, 120, 255))
			return
		end
		live.KiActive = not live.KiActive
		PlayerManager.Notify(
			player,
			if live.KiActive then string.format("👁 SENTIDO DE KI ATIVADO! (%d Esquivas)", live.KiDodgesLeft) else "Sentido de Ki desativado.",
			Color3.fromRGB(190, 120, 255)
		)
		PlayerManager.SyncClient(player)

	elseif action == "SetFlight" and type(arg1) == "boolean" then
		if arg1 and live.ActiveSlot == 2 and prof.GrimoireId then
			local grim = Config.Grimoires[prof.GrimoireId]
			local mast = PlayerManager.GetMastery(prof, "Grimoire", prof.GrimoireId).Level
			if grim and mast < grim.FlightMasteryReq then
				PlayerManager.Notify(player, string.format("Voo do Grimório requer Maestria %d! (Use [4] Vassoura Mágica grátis!)", grim.FlightMasteryReq), Color3.fromRGB(255, 150, 95))
				return
			end
		end
		live.FlightActive = arg1
		PlayerManager.RefreshCharacterVisuals(player)
		PlayerManager.SyncQuickAttributes(player, PlayerManager.ComputeStats(player).MaxEnergy, PlayerManager.ComputeStats(player).AirJumps)

	elseif action == "Sprint" and type(arg1) == "boolean" then
		live.IsSprinting = arg1
		PlayerManager.RefreshMovementSpeed(player)
	end
end)

-- 7. Sorteio Gacha Ponderado
local function rollGrimoireId(): string
	local total = 0
	for _, id in ipairs(Config.GrimoireOrder) do
		total += Config.Grimoires[id].Weight
	end
	local pick = math.random() * total
	local acc = 0
	for _, id in ipairs(Config.GrimoireOrder) do
		acc += Config.Grimoires[id].Weight
		if pick <= acc then
			return id
		end
	end
	return "Fire"
end

-- 8. Ações de Menu (Gacha, Estoque Direto, Quests, Atributos, Treinadores, Inventário e Ilhas)
menuActionRemote.OnServerEvent:Connect(function(player, action: string, arg1: any, arg2: any)
	local prof = PlayerManager.GetProfile(player)
	local live = PlayerManager.GetLive(player)
	if not prof or not live then
		return
	end

	if action == "SpinGrimoire" then
		local useYul = arg1 == true
		local spinCost = Config.GetSpinCostYul(prof.Level)
		if not useYul then
			if prof.Spins <= 0 then
				PlayerManager.Notify(player, "Sem Giros! Abra Baús Arcanos, derrote Bosses ou gire com Yul!", Color3.fromRGB(255, 115, 115))
				return
			end
			prof.Spins -= 1
		else
			if prof.Yul < spinCost then
				PlayerManager.Notify(player, string.format("Precisa de %d Yul para girar!", spinCost), Color3.fromRGB(255, 115, 115))
				return
			end
			prof.Yul -= spinCost
		end

		local rolled = rollGrimoireId()
		local grim = Config.Grimoires[rolled]
		prof.GrimoireId = rolled
		prof.UnlockedGrimoires[rolled] = true
		prof.HasPickedStarter = true
		PlayerManager.GetMastery(prof, "Grimoire", rolled)
		live.TransformActive = false
		live.ActiveSlot = 2

		PlayerManager.RefreshCharacterVisuals(player)
		PlayerManager.Notify(
			player,
			string.format("♣ CERIMÔNIA DOS GRIMÓRIOS: Despertou %s [%s — %d Folhas]!", grim.Name, grim.Rarity, grim.CloverLeaves),
			grim.PrimaryColor
		)
		if prof.StoryChapter == 1 then
			PlayerManager.AdvanceStoryChapter(player)
		else
			PlayerManager.SyncClient(player)
		end

	elseif action == "PickStarterGrimoire" and type(arg1) == "string" then
		local grim = Config.Grimoires[arg1]
		if not grim or not grim.StarterPick or prof.HasPickedStarter then
			return
		end
		prof.HasPickedStarter = true
		prof.GrimoireId = arg1
		prof.UnlockedGrimoires[arg1] = true
		PlayerManager.GetMastery(prof, "Grimoire", arg1)
		live.TransformActive = false
		live.ActiveSlot = 2
		PlayerManager.RefreshCharacterVisuals(player)
		PlayerManager.Notify(
			player,
			string.format("♣ GRIMÓRIO DESPERTADO: %s [%d Folhas]!", grim.Name, grim.CloverLeaves),
			grim.PrimaryColor
		)
		if prof.StoryChapter == 1 then
			PlayerManager.AdvanceStoryChapter(player)
		else
			PlayerManager.SyncClient(player)
		end

	elseif action == "BuyOrEquipGrimoire" and type(arg1) == "string" then
		local grim = Config.Grimoires[arg1]
		if not grim then
			return
		end
		if not prof.UnlockedGrimoires[arg1] then
			if prof.Yul < grim.DealerPrice then
				PlayerManager.Notify(player, string.format("Yul insuficiente! Custa %d Yul no Estoque.", grim.DealerPrice), Color3.fromRGB(255, 115, 115))
				return
			end
			prof.Yul -= grim.DealerPrice
			prof.UnlockedGrimoires[arg1] = true
			PlayerManager.Notify(player, "★ Comprou no Estoque Real: " .. grim.Name .. "!", grim.PrimaryColor)
		else
			PlayerManager.Notify(player, "Equipou da Coleção: " .. grim.Name, grim.PrimaryColor)
		end
		prof.GrimoireId = arg1
		PlayerManager.GetMastery(prof, "Grimoire", arg1)
		live.TransformActive = false
		live.ActiveSlot = 2
		PlayerManager.RefreshCharacterVisuals(player)
		PlayerManager.SyncClient(player)

	elseif action == "AcceptQuest" and type(arg1) == "string" then
		local q = Config.QuestsById[arg1]
		if not q then
			return
		end
		if prof.Level < q.MinLevel then
			PlayerManager.Notify(player, string.format("Requer Nível %d para esta missão!", q.MinLevel), Color3.fromRGB(255, 120, 105))
			return
		end
		prof.ActiveQuestId = q.Id
		prof.QuestProgress = 0
		PlayerManager.Notify(player, "📜 Missão Aceita: " .. q.Title, Color3.fromRGB(115, 245, 155))
		PlayerManager.SyncClient(player)

	elseif action == "AbandonQuest" then
		prof.ActiveQuestId = nil
		prof.QuestProgress = 0
		PlayerManager.SyncClient(player)

	elseif action == "AddStat" and type(arg1) == "string" then
		local amt = if type(arg2) == "number" then math.clamp(math.floor(arg2), 1, 100) else 1
		local st = prof.Stats :: any
		if st[arg1] == nil or prof.StatPoints <= 0 or st[arg1] >= Config.MaxStatLevel then
			return
		end
		local spend = math.min(prof.StatPoints, amt, Config.MaxStatLevel - st[arg1])
		prof.StatPoints -= spend
		st[arg1] += spend
		PlayerManager.SyncClient(player)

	elseif action == "ResetStats" then
		if prof.Yul < Config.StatResetCostYul then
			PlayerManager.Notify(player, string.format("Precisa de %d Yul para resetar atributos!", Config.StatResetCostYul), Color3.fromRGB(255, 115, 115))
			return
		end
		prof.Yul -= Config.StatResetCostYul
		local total = (prof.Stats.Melee - 1) + (prof.Stats.Defense - 1) + (prof.Stats.Sword - 1) + (prof.Stats.Grimoire - 1)
		prof.Stats = { Melee = 1, Defense = 1, Sword = 1, Grimoire = 1 }
		prof.StatPoints += math.max(0, total)
		PlayerManager.Notify(player, "Atributos resetados!", Color3.fromRGB(120, 235, 255))
		PlayerManager.SyncClient(player)

	elseif action == "EquipOrBuySword" and type(arg1) == "string" then
		local sw = Config.Swords[arg1]
		if not sw then
			return
		end
		if not prof.OwnedSwords[arg1] then
			if sw.Price <= 0 then
				PlayerManager.Notify(player, "Obtido por Drop: " .. sw.SourceText, Color3.fromRGB(255, 185, 85))
				return
			end
			if prof.Yul < sw.Price then
				PlayerManager.Notify(player, string.format("Precisa de %d Yul!", sw.Price), Color3.fromRGB(255, 115, 115))
				return
			end
			prof.Yul -= sw.Price
			prof.OwnedSwords[arg1] = true
		end
		prof.EquippedSword = arg1
		PlayerManager.GetMastery(prof, "Sword", arg1)
		live.ActiveSlot = 3
		PlayerManager.RefreshCharacterVisuals(player)
		PlayerManager.Notify(player, "⚔ Espada Equipada: " .. sw.Name, sw.EdgeColor)
		PlayerManager.SyncClient(player)

	elseif action == "EquipOrBuyStyle" and type(arg1) == "string" then
		local st = Config.FightingStyles[arg1]
		if not st then
			return
		end
		if not prof.OwnedStyles[arg1] then
			if prof.Yul < st.Price then
				PlayerManager.Notify(player, string.format("Precisa de %d Yul para aprender %s!", st.Price, st.Name), Color3.fromRGB(255, 115, 115))
				return
			end
			prof.Yul -= st.Price
			prof.OwnedStyles[arg1] = true
		end
		prof.EquippedStyle = arg1
		PlayerManager.GetMastery(prof, "Style", arg1)
		live.ActiveSlot = 1
		PlayerManager.RefreshCharacterVisuals(player)
		PlayerManager.Notify(player, "🥊 Estilo de Luta Equipado: " .. st.Name, st.Color)
		PlayerManager.SyncClient(player)

	elseif action == "EquipOrBuyAccessory" and type(arg1) == "string" then
		local ac = Config.Accessories[arg1]
		if not ac then
			return
		end
		if not prof.OwnedAccessories[arg1] then
			if not ac.Price or ac.Price <= 0 then
				PlayerManager.Notify(player, "Obtido por Drop: " .. ac.SourceText, Color3.fromRGB(255, 185, 85))
				return
			end
			if prof.Yul < ac.Price then
				PlayerManager.Notify(player, string.format("Precisa de %d Yul!", ac.Price), Color3.fromRGB(255, 115, 115))
				return
			end
			prof.Yul -= ac.Price
			prof.OwnedAccessories[arg1] = true
		end
		prof.EquippedAccessory = if prof.EquippedAccessory == arg1 then nil else arg1
		PlayerManager.Notify(
			player,
			if prof.EquippedAccessory then ("🧥 Manto Equipado: " .. ac.Name) else "Acessório removido.",
			ac.Color
		)
		PlayerManager.SyncClient(player)

	elseif action == "LearnUniversal" and type(arg1) == "string" then
		if arg1 == "ManaSkin" then
			if prof.HasManaSkin then
				PlayerManager.Notify(player, "Você já domina Mana Skin! Aperte [J]!", Color3.fromRGB(100, 230, 255))
				return
			end
			local cost = Config.UniversalAbilities.ManaSkin.Price
			if prof.Yul < cost then
				PlayerManager.Notify(player, string.format("Precisa de %d Yul!", cost), Color3.fromRGB(255, 115, 115))
				return
			end
			prof.Yul -= cost
			prof.HasManaSkin = true
			live.ManaSkinActive = true
			PlayerManager.RefreshCharacterVisuals(player)
			PlayerManager.Notify(player, "🔥 APRENDEU MANA SKIN! Ative/desative com [J]!", Color3.fromRGB(95, 225, 255))
		elseif arg1 == "KiSensing" then
			if prof.HasKiSensing then
				PlayerManager.Notify(player, "Você já domina Sentido de Ki! Aperte [H]!", Color3.fromRGB(190, 120, 255))
				return
			end
			local cost = Config.UniversalAbilities.KiSensing.Price
			if prof.Yul < cost then
				PlayerManager.Notify(player, string.format("Precisa de %d Yul!", cost), Color3.fromRGB(255, 115, 115))
				return
			end
			prof.Yul -= cost
			prof.HasKiSensing = true
			live.KiActive = true
			live.KiDodgesLeft = Config.UniversalAbilities.KiSensing.MaxDodges
			PlayerManager.Notify(player, "👁 APRENDEU SENTIDO DE KI! Esquiva automática [H] ativada!", Color3.fromRGB(190, 120, 255))
		elseif arg1 == "ManaStep" then
			if prof.HasManaStep then
				PlayerManager.Notify(player, "Você já domina os 6 Passos de Mana no ar!", Color3.fromRGB(120, 255, 175))
				return
			end
			local cost = Config.UniversalAbilities.ManaStep.Price
			if prof.Yul < cost then
				PlayerManager.Notify(player, string.format("Precisa de %d Yul!", cost), Color3.fromRGB(255, 115, 115))
				return
			end
			prof.Yul -= cost
			prof.HasManaStep = true
			PlayerManager.Notify(player, "✦ APRENDEU PASSO DE MANA! Agora você tem 6 pulos no ar!", Color3.fromRGB(120, 255, 175))
		end
		PlayerManager.SyncClient(player)

	elseif action == "TravelRegion" and type(arg1) == "string" then
		for _, reg in ipairs(Config.Regions) do
			if reg.Id == arg1 then
				local char = player.Character
				local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
				if root then
					prof.HomeRegion = reg.Id
					root.CFrame = CFrame.new(reg.SpawnPos + Vector3.new(0, 3, 0))
					vfxRemote:FireAllClients("AnimeVFX", "Portal-01", reg.SpawnPos, Color3.fromRGB(185, 120, 255), 1.6)
					PlayerManager.Notify(player, "🌀 Portal de Finral → " .. reg.Name, reg.Color)
					PlayerManager.SyncClient(player)
				end
				return
			end
		end
	end
end)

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
