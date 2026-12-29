--!strict
-- Dark Leaf: Sea of Clover — EnemyAI (R15 Articulated Villains, Animations, Mob Grouping, Hitstun & Boss Drops!)
-- • Todos os inimigos e chefes usam Rigs R15 reais com animações publicadas (SwordCombo / SpellCast),
--   empunhando espadas 3D de VFXSwordPack e Asas Demoníacas 3D (Zagred)!
-- • Reflexo Elemental (Logia), Esquiva Automática de Ki [H], Hitstun para agrupar mobs e Drops % de Chefes!

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("DarkLeafShared"):WaitForChild("DarkLeafConfig"))
local WorldBuilder = require(script.Parent:WaitForChild("WorldBuilder"))
local PlayerManager = require(script.Parent:WaitForChild("PlayerManager"))

local EnemyAI = {}

local enemiesFolder: Folder
local vfxRemote: RemoteEvent? = nil
local damageRecords: { [Model]: { [Player]: { Damage: number, LastSlot: number } } } = {}
local stunUntil: { [Model]: number } = {}

local r15EnemyTemplate: Model? = nil

function EnemyAI.Init(remotes: Folder)
	vfxRemote = remotes:WaitForChild("SpellVFX") :: RemoteEvent

	local old = Workspace:FindFirstChild("DarkLeafEnemies")
	if old then
		old:Destroy()
	end
	enemiesFolder = Instance.new("Folder")
	enemiesFolder.Name = "DarkLeafEnemies"
	enemiesFolder.Parent = Workspace

	pcall(function()
		local desc = Instance.new("HumanoidDescription")
		r15EnemyTemplate = Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	end)
end

function EnemyAI.GetEnemiesFolder(): Folder
	return enemiesFolder
end

local function attachEnemyProp(template: Instance?, limb: BasePart, offsetCF: CFrame, scale: number, parent: Instance)
	if not template then
		return
	end
	local clone = template:Clone()
	for _, d in ipairs(clone:GetDescendants()) do
		if d:IsA("LuaSourceContainer") then
			d:Destroy()
		end
	end
	if not clone:IsA("Model") then
		if clone:IsA("BasePart") then
			local m = Instance.new("Model")
			clone.Parent = m
			clone = m
		else
			clone:Destroy()
			return
		end
	end
	if math.abs(scale - 1) > 0.01 then
		pcall(function()
			clone:ScaleTo(clone:GetScale() * scale)
		end)
	end
	clone:PivotTo(limb.CFrame * offsetCF)
	clone.Parent = parent
	for _, d in ipairs(clone:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = false
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Massless = true
			local wc = Instance.new("WeldConstraint")
			wc.Part0 = limb
			wc.Part1 = d
			wc.Parent = d
		end
	end
end

local function buildR15Enemy(enemyId: string, spawnPos: Vector3): Model
	local cfg = Config.Enemies[enemyId]
	local sc = cfg.Scale
	local assets = ReplicatedStorage:FindFirstChild("DarkLeafAssets")

	local model: Model
	if r15EnemyTemplate and cfg.AIStyle ~= "Beast" then
		model = r15EnemyTemplate:Clone()
		model.Name = cfg.DisplayName
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("LuaSourceContainer") then
				d:Destroy()
			elseif d:IsA("BasePart") then
				d.CanTouch = false
				if d.Name == "Head" or d.Name:find("Hand") then
					d.Color = if (enemyId == "Zagred" or enemyId == "DarkDisciple" or enemyId == "DungeonGolem" or enemyId == "CorpseKnight")
						then cfg.PrimaryColor
						else Color3.fromRGB(235, 198, 168)
				elseif d.Name:find("UpperTorso") or d.Name:find("Arm") then
					d.Color = cfg.PrimaryColor
				else
					d.Color = cfg.PrimaryColor:Lerp(Color3.new(0, 0, 0), 0.35)
				end
			end
		end

		if math.abs(sc - 1) > 0.02 then
			pcall(function()
				model:ScaleTo(sc)
			end)
		end
		model:PivotTo(CFrame.new(spawnPos))

		-- Equipa Espada 3D Real ou Asas Demoníacas 3D (Zagred)!
		local rHand = model:FindFirstChild("RightHand") :: BasePart?
		local uTorso = model:FindFirstChild("UpperTorso") :: BasePart?
		local swordPack = assets and assets:FindFirstChild("VFX") and assets.VFX:FindFirstChild("VFXSwordPack")
			and assets.VFX.VFXSwordPack:FindFirstChild("Sword")

		if rHand and swordPack and cfg.WeaponStyle ~= "None" then
			local swordName = "Iron_Sword"
			if enemyId == "HeathGrice" or enemyId == "IceCultist" then
				swordName = "Azure_Sovereign"
			elseif enemyId == "Mars" or enemyId == "DiamondMage" then
				swordName = "Aetherium_Edge"
			elseif enemyId == "Patri" or enemyId == "RogueRoyalKnight" then
				swordName = "Light_Sword"
			elseif enemyId == "Zagred" or enemyId == "DarkDisciple" then
				swordName = "Soul_Grasper"
			elseif enemyId == "Revchi" then
				swordName = "Ancient_Sword"
			end
			attachEnemyProp(swordPack:FindFirstChild(swordName), rHand, CFrame.new(0, -0.1 * sc, -1.6 * sc) * CFrame.Angles(math.rad(-90), 0, 0), sc * 0.9, model)
		end

		if enemyId == "Zagred" and uTorso and assets and assets:FindFirstChild("Wings") then
			local dWing = assets.Wings:FindFirstChild("DemonWing") or assets.Wings:FindFirstChild("SpiritWings")
			attachEnemyProp(dWing, uTorso, CFrame.new(0, 0.8, 1.1), sc * 1.1, model)
		end
	else
		-- Fera (Javali de Mana)
		model = Instance.new("Model")
		model.Name = cfg.DisplayName
		local root = Instance.new("Part")
		root.Name = "HumanoidRootPart"
		root.Size = Vector3.new(3.0 * sc, 2.6 * sc, 4.6 * sc)
		root.Position = spawnPos
		root.Color = cfg.PrimaryColor
		root.Material = Enum.Material.Slate
		root.Parent = model

		local hum = Instance.new("Humanoid")
		hum.Parent = model
		model.PrimaryPart = root
	end

	model:SetAttribute("EnemyId", enemyId)
	model:SetAttribute("EnemyLevel", cfg.Level)
	model:SetAttribute("IsBoss", cfg.IsBoss)

	local hum = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	hum.MaxHealth = cfg.MaxHP
	hum.Health = cfg.MaxHP
	hum.WalkSpeed = cfg.WalkSpeed
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	if not hum:FindFirstChildOfClass("Animator") then
		Instance.new("Animator", hum)
	end

	local root = (model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart) :: BasePart
	model.PrimaryPart = root

	if cfg.IsBoss then
		local hl = Instance.new("Highlight")
		hl.FillColor = cfg.AccentColor
		hl.FillTransparency = 0.82
		hl.OutlineColor = cfg.AccentColor
		hl.OutlineTransparency = 0.15
		hl.Parent = model
	end

	-- Barra de Vida Estilo Blox Fruits
	local gui = Instance.new("BillboardGui")
	gui.Name = "EnemyOverhead"
	gui.Size = if cfg.IsBoss then UDim2.fromOffset(240, 62) else UDim2.fromOffset(165, 46)
	gui.StudsOffset = Vector3.new(0, 3.8 * sc, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = if cfg.IsBoss then 165 else 95
	gui.Parent = root

	local nameLbl = Instance.new("TextLabel")
	nameLbl.Size = UDim2.new(1, 0, 0.44, 0)
	nameLbl.BackgroundTransparency = 1
	nameLbl.Text = string.format("%s [Nv. %d]", cfg.DisplayName, cfg.Level)
	nameLbl.TextColor3 = if cfg.IsBoss then cfg.AccentColor else Color3.new(1, 1, 1)
	nameLbl.TextStrokeTransparency = 0.2
	nameLbl.Font = Enum.Font.GothamBold
	nameLbl.TextScaled = true
	nameLbl.Parent = gui

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Size = UDim2.new(1, 0, 0.24, 0)
	titleLbl.Position = UDim2.new(0, 0, 0.42, 0)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Text = cfg.Title
	titleLbl.TextColor3 = Color3.fromRGB(215, 222, 235)
	titleLbl.Font = Enum.Font.Gotham
	titleLbl.TextScaled = true
	titleLbl.Parent = gui

	local barBg = Instance.new("Frame")
	barBg.Size = UDim2.new(1, 0, 0.28, 0)
	barBg.Position = UDim2.new(0, 0, 0.70, 0)
	barBg.BackgroundColor3 = Color3.fromRGB(20, 22, 30)
	barBg.Parent = gui
	Instance.new("UICorner", barBg).CornerRadius = UDim.new(0, 6)

	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = if cfg.IsBoss then Color3.fromRGB(235, 45, 72) else Color3.fromRGB(75, 225, 110)
	fill.Parent = barBg
	Instance.new("UICorner", fill).CornerRadius = UDim.new(0, 6)

	local hpTxt = Instance.new("TextLabel")
	hpTxt.Size = UDim2.fromScale(1, 1)
	hpTxt.BackgroundTransparency = 1
	hpTxt.Text = string.format("%d / %d", cfg.MaxHP, cfg.MaxHP)
	hpTxt.TextColor3 = Color3.new(1, 1, 1)
	hpTxt.TextStrokeTransparency = 0.35
	hpTxt.Font = Enum.Font.GothamBold
	hpTxt.TextScaled = true
	hpTxt.Parent = barBg

	hum.HealthChanged:Connect(function(hp)
		fill.Size = UDim2.fromScale(math.clamp(hp / math.max(1, hum.MaxHealth), 0, 1), 1)
		hpTxt.Text = string.format("%d / %d", math.max(0, math.ceil(hp)), math.ceil(hum.MaxHealth))
	end)

	model.Parent = enemiesFolder
	damageRecords[model] = {}
	return model
end

-- =========================================================
-- DANO NO JOGADOR (Com Reflexo Elemental Logia & Esquiva de Ki [H]!)
-- =========================================================
local function damagePlayerFromEnemy(player: Player, rawDamage: number, enemyCfg: any)
	local prof = PlayerManager.GetProfile(player)
	local live = PlayerManager.GetLive(player)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not prof or not live or not hum or hum.Health <= 0 or not root then
		return
	end

	-- SENTIDO DE KI [H]: esquiva automática com imagem residual!
	if live.KiActive and live.KiDodgesLeft > 0 then
		live.KiDodgesLeft -= 1
		live.LastKiRechargeAt = os.clock()
		PlayerManager.SyncQuickAttributes(player, PlayerManager.ComputeStats(player).MaxEnergy, PlayerManager.ComputeStats(player).AirJumps)
		if vfxRemote then
			vfxRemote:FireAllClients("KiDodge", root.CFrame)
			vfxRemote:FireAllClients("PopupText", root.Position + Vector3.new(0, 3.2, 0), string.format("ESQUIVA KI! (%d)", live.KiDodgesLeft), Color3.fromRGB(185, 115, 255))
		end
		return
	end

	local comp = PlayerManager.ComputeStats(player)
	local finalDmg = math.max(1, math.floor(rawDamage * comp.DefenseMult))
	hum:TakeDamage(finalDmg)
end

-- =========================================================
-- DANO NO INIMIGO (Com Hitstun para agrupar mobs + Dreno de Vida!)
-- =========================================================
function EnemyAI.ApplyDamage(
	enemy: Model,
	attacker: Player,
	baseAmount: number,
	isCrit: boolean,
	colorOverride: Color3?,
	knockbackVelocity: Vector3?,
	stunDuration: number?
)
	local hum = enemy:FindFirstChildOfClass("Humanoid")
	local root = enemy:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hum or hum.Health <= 0 or not root then
		return
	end

	local amount = math.max(1, math.floor(baseAmount))
	local live = PlayerManager.GetLive(attacker)
	local rec = damageRecords[enemy]
	if rec then
		local prev = rec[attacker]
		rec[attacker] = {
			Damage = (if prev then prev.Damage else 0) + amount,
			LastSlot = if live then live.ActiveSlot else 2,
		}
	end

	-- Hitstun curto mantém o grupo de mobs travado junto durante o combo M1!
	if stunDuration and stunDuration > 0 and enemy:GetAttribute("IsBoss") ~= true then
		stunUntil[enemy] = math.max(stunUntil[enemy] or 0, os.clock() + stunDuration)
	end

	hum:TakeDamage(amount)

	-- LifeSteal (Black Form / Acessórios Míticos)
	local comp = PlayerManager.ComputeStats(attacker)
	if comp.LifeSteal > 0 then
		local char = attacker.Character
		local pHum = char and char:FindFirstChildOfClass("Humanoid")
		if pHum and pHum.Health > 0 then
			pHum.Health = math.min(pHum.MaxHealth, pHum.Health + math.max(2, math.floor(amount * comp.LifeSteal)))
		end
	end

	if knockbackVelocity then
		root.AssemblyLinearVelocity = knockbackVelocity
	end

	if vfxRemote then
		vfxRemote:FireAllClients("DamageNumber", root.Position + Vector3.new(0, 2.8, 0), amount, isCrit, colorOverride)
	end
end

function EnemyAI.ApplyBurn(enemy: Model, attacker: Player, tickDamage: number, ticks: number)
	task.spawn(function()
		for _ = 1, ticks do
			task.wait(0.7)
			local hum = enemy:FindFirstChildOfClass("Humanoid")
			if not hum or hum.Health <= 0 or not enemy.Parent then
				break
			end
			EnemyAI.ApplyDamage(enemy, attacker, tickDamage, false, Color3.fromRGB(255, 120, 35), nil, 0)
		end
	end)
end

-- =========================================================
-- DROPS RAROS DE CHEFES (%)
-- =========================================================
local function rollBossDrops(plr: Player, cfg: any)
	if not cfg.Drops then
		return
	end
	local prof = PlayerManager.GetProfile(plr)
	if not prof then
		return
	end

	for _, drop in ipairs(cfg.Drops) do
		if math.random() <= drop.Chance then
			if drop.Type == "Sword" and drop.Id then
				if not prof.OwnedSwords[drop.Id] then
					prof.OwnedSwords[drop.Id] = true
					local sw = Config.Swords[drop.Id]
					PlayerManager.Notify(
						plr,
						string.format("🔥 DROP RARO DE BOSS: Espada '%s' [%s] obtida!", if sw then sw.Name else drop.Id, if sw then sw.Rarity else "Raro"),
						Color3.fromRGB(255, 195, 45)
					)
				end
			elseif drop.Type == "Accessory" and drop.Id then
				if not prof.OwnedAccessories[drop.Id] then
					prof.OwnedAccessories[drop.Id] = true
					if not prof.EquippedAccessory then
						prof.EquippedAccessory = drop.Id
					end
					local ac = Config.Accessories[drop.Id]
					PlayerManager.Notify(
						plr,
						string.format("🔥 DROP RARO DE BOSS: Acessório '%s' obtido!", if ac then ac.Name else drop.Id),
						Color3.fromRGB(190, 115, 255)
					)
				end
			elseif drop.Type == "Spins" and drop.Amount then
				prof.Spins += drop.Amount
				PlayerManager.Notify(
					plr,
					string.format("★ BÔNUS DE BOSS: +%d Giros de Grimório!", drop.Amount),
					Color3.fromRGB(105, 235, 255)
				)
			end
		end
	end
end

-- =========================================================
-- LOOP DE IA COM ANIMAÇÕES R15 REAIS
-- =========================================================
function EnemyAI.SpawnLoop(enemyId: string, spawnPos: Vector3)
	local cfg = Config.Enemies[enemyId]
	if not cfg then
		return
	end

	task.spawn(function()
		while true do
			local model = buildR15Enemy(enemyId, spawnPos)
			local hum = model:FindFirstChildOfClass("Humanoid") :: Humanoid
			local root = model.PrimaryPart :: BasePart
			local animator = hum:FindFirstChildOfClass("Animator")

			local attackTrack: AnimationTrack? = nil
			if animator and cfg.AIStyle ~= "Beast" then
				pcall(function()
					local anim = Instance.new("Animation")
					anim.AnimationId = if cfg.AIStyle == "Ranged" then Config.Animations.SpellCast else Config.Animations.SwordCombo
					attackTrack = animator:LoadAnimation(anim)
				end)
			end

			local lastBasic = 0
			local lastSpecial = os.clock()

			while hum.Health > 0 and model.Parent do
				local now = os.clock()

				-- Se estiver em Hitstun pelo combo do jogador, permanece parado!
				if (stunUntil[model] or 0) > now then
					hum:MoveTo(root.Position)
					task.wait(0.15)
					continue
				end

				local targetPlayer: Player? = nil
				local bestDist = cfg.AggroRange
				local targetPos: Vector3? = nil

				for _, plr in ipairs(Players:GetPlayers()) do
					local char = plr.Character
					local pRoot = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
					local pHum = char and char:FindFirstChildOfClass("Humanoid")
					if pRoot and pHum and pHum.Health > 0 and not WorldBuilder.IsInSafeZone(pRoot.Position) then
						local d = (pRoot.Position - root.Position).Magnitude
						if d < bestDist then
							bestDist = d
							targetPlayer = plr
							targetPos = pRoot.Position
						end
					end
				end

				local distHome = (root.Position - spawnPos).Magnitude

				if distHome > 95 then
					hum:MoveTo(spawnPos)
				elseif targetPlayer and targetPos then
					-- Ataque Especial em Área dos Chefes (Esquivável com Dash / Voo / Ki!)
					if cfg.AIStyle == "BossAoE" and (now - lastSpecial) >= 6.2 and bestDist <= 38 then
						lastSpecial = now
						local strikePos = targetPos
						local radius = cfg.AoERadius or 18
						local aoeCol = cfg.AoEColor or cfg.AccentColor

						if vfxRemote then
							vfxRemote:FireAllClients("BossTelegraph", strikePos, radius, aoeCol)
						end
						if attackTrack then
							pcall(function() attackTrack:Play(0.1, 1, 1.1) end)
						end

						task.delay(1.15, function()
							if hum.Health <= 0 or not model.Parent then
								return
							end
							if vfxRemote then
								vfxRemote:FireAllClients("AnimeVFX", "Realistic-Explosion-01", strikePos, aoeCol, 1.6)
							end
							for _, plr in ipairs(Players:GetPlayers()) do
								local c = plr.Character
								local pr = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
								if pr and (pr.Position - strikePos).Magnitude <= radius then
									damagePlayerFromEnemy(plr, math.floor(cfg.Damage * 1.45), cfg)
								end
							end
						end)
					end

					if cfg.AIStyle == "Ranged" and bestDist <= cfg.AttackRange then
						hum:MoveTo(root.Position)
						if (now - lastBasic) >= cfg.AttackCooldown then
							lastBasic = now
							if attackTrack then
								pcall(function() attackTrack:Play(0.1, 1, 1.35) end)
							end
							local shotTarget = targetPos
							local pCol = cfg.ProjectileColor or cfg.AccentColor
							if vfxRemote then
								vfxRemote:FireAllClients("Projectile", root.Position + Vector3.new(0, 1.8, 0), shotTarget, pCol, 1.1)
							end
							task.delay(0.26, function()
								if hum.Health <= 0 then
									return
								end
								local c = targetPlayer.Character
								local pr = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
								if pr and (pr.Position - shotTarget).Magnitude <= 8.5 then
									damagePlayerFromEnemy(targetPlayer, cfg.Damage, cfg)
								end
							end)
						end
					else
						hum:MoveTo(targetPos)
						if bestDist <= cfg.AttackRange and (now - lastBasic) >= cfg.AttackCooldown then
							lastBasic = now
							if attackTrack then
								pcall(function() attackTrack:Play(0.08, 1, 1.4) end)
							end
							damagePlayerFromEnemy(targetPlayer, cfg.Damage, cfg)
						end
					end
				else
					if distHome > 6 then
						hum:MoveTo(spawnPos)
					end
				end

				task.wait(0.22)
			end

			-- Inimigo derrotado! Distribui XP, Yul, Maestria e Drops Raros de Boss!
			local rec = damageRecords[model]
			if rec then
				for plr, info in pairs(rec) do
					if plr.Parent == Players then
						rollBossDrops(plr, cfg)
						PlayerManager.GrantCombatRewards(plr, cfg.RewardYul, cfg.RewardXP, cfg.RewardMastery, enemyId, info.LastSlot)
					end
				end
			end
			damageRecords[model] = nil
			stunUntil[model] = nil

			if root and vfxRemote then
				vfxRemote:FireAllClients("AnimeVFX", "Slash-Impact-01", root.Position, cfg.AccentColor, 1.3)
			end

			task.wait(0.3)
			if model.Parent then
				model:Destroy()
			end
			task.wait(cfg.RespawnTime)
		end
	end)
end

return EnemyAI
