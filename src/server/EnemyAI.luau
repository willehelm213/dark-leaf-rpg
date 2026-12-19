--!strict
-- Gerencia spawn, visuais 3D, IA de combate (Melee, Ranged e Boss AoE com telégrafo!), queimadura, puxão e recompensas

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("DarkLeafShared"):WaitForChild("DarkLeafConfig"))
local WorldBuilder = require(script.Parent:WaitForChild("WorldBuilder"))
local PlayerManager = require(script.Parent:WaitForChild("PlayerManager"))

local EnemyAI = {}

local enemiesFolder: Folder
local vfxRemote: RemoteEvent? = nil
local damageRecords: { [Model]: { [Player]: number } } = {}

function EnemyAI.Init(remotes: Folder)
	vfxRemote = remotes:WaitForChild("SpellVFX") :: RemoteEvent

	local old = Workspace:FindFirstChild("DarkLeafEnemies")
	if old then
		old:Destroy()
	end
	enemiesFolder = Instance.new("Folder")
	enemiesFolder.Name = "DarkLeafEnemies"
	enemiesFolder.Parent = Workspace
end

function EnemyAI.GetEnemiesFolder(): Folder
	return enemiesFolder
end

local function weldPart(root: BasePart, props: { [string]: any }, offset: CFrame, parent: Instance): Part
	local p = Instance.new("Part")
	p.CanCollide = false
	p.Massless = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do
		(p :: any)[k] = v
	end
	p.Parent = parent

	local w = Instance.new("Weld")
	w.Part0 = root
	w.Part1 = p
	w.C0 = offset
	w.Parent = p
	return p
end

local function buildEnemyModel(enemyId: string, spawnPos: Vector3): Model
	local cfg = Config.Enemies[enemyId]
	local sc = cfg.Scale

	local model = Instance.new("Model")
	model.Name = cfg.DisplayName
	model:SetAttribute("EnemyId", enemyId)
	model:SetAttribute("IsBoss", cfg.IsBoss)

	local rootSize = if cfg.AIStyle == "Beast"
		then Vector3.new(2.8 * sc, 2.5 * sc, 4.4 * sc)
		else Vector3.new(2.3 * sc, 3.8 * sc, 1.5 * sc)

	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = rootSize
	root.Position = spawnPos
	root.Color = cfg.PrimaryColor
	root.Material = if enemyId == "Mars" then Enum.Material.Neon else Enum.Material.SmoothPlastic
	root.TopSurface = Enum.SurfaceType.Smooth
	root.BottomSurface = Enum.SurfaceType.Smooth
	root.Parent = model

	if cfg.AIStyle == "Beast" then
		-- Focinho e presas do Javali de Mana
		weldPart(root, {
			Name = "Head",
			Size = Vector3.new(2.2 * sc, 2.0 * sc, 2.0 * sc),
			Color = cfg.PrimaryColor,
			Material = Enum.Material.Slate,
		}, CFrame.new(0, 0.3 * sc, -2.3 * sc), model)
		weldPart(root, {
			Name = "TuskL",
			Size = Vector3.new(0.35 * sc, 1.2 * sc, 0.35 * sc),
			Color = cfg.AccentColor,
			Material = Enum.Material.Neon,
		}, CFrame.new(-0.85 * sc, 0.2 * sc, -3.2 * sc) * CFrame.Angles(math.rad(35), 0, 0), model)
		weldPart(root, {
			Name = "TuskR",
			Size = Vector3.new(0.35 * sc, 1.2 * sc, 0.35 * sc),
			Color = cfg.AccentColor,
			Material = Enum.Material.Neon,
		}, CFrame.new(0.85 * sc, 0.2 * sc, -3.2 * sc) * CFrame.Angles(math.rad(35), 0, 0), model)
	else
		-- Cabeça humanoide / demoníaca
		weldPart(root, {
			Name = "Head",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(1.55 * sc, 1.55 * sc, 1.55 * sc),
			Color = if enemyId == "Zagred" or enemyId == "DarkDisciple" or enemyId == "DungeonGolem"
				then cfg.PrimaryColor
				else Color3.fromRGB(235, 198, 168),
			Material = Enum.Material.SmoothPlastic,
		}, CFrame.new(0, 2.55 * sc, 0), model)

		-- Olhos brilhantes
		for _, side in ipairs({ -1, 1 }) do
			weldPart(root, {
				Name = "Eye",
				Size = Vector3.new(0.28 * sc, 0.22 * sc, 0.2 * sc),
				Color = if cfg.IsBoss then cfg.AccentColor else Color3.fromRGB(240, 65, 65),
				Material = Enum.Material.Neon,
			}, CFrame.new(side * 0.34 * sc, 2.62 * sc, -0.72 * sc), model)
		end

		-- Manto / Armadura nos ombros
		weldPart(root, {
			Name = "Mantle",
			Size = Vector3.new(2.9 * sc, 1.2 * sc, 1.8 * sc),
			Color = cfg.AccentColor,
			Material = if cfg.IsBoss then Enum.Material.Neon else Enum.Material.Fabric,
			Transparency = if cfg.IsBoss then 0.2 else 0,
		}, CFrame.new(0, 1.35 * sc, 0), model)

		-- Pernas e braços para não parecerem blocos flutuantes
		for _, side in ipairs({ -0.55, 0.55 }) do
			weldPart(root, {
				Name = "Leg",
				Size = Vector3.new(0.85 * sc, 2.1 * sc, 0.9 * sc),
				Color = cfg.PrimaryColor:Lerp(Color3.new(0, 0, 0), 0.35),
				Material = Enum.Material.SmoothPlastic,
			}, CFrame.new(side * sc, -2.5 * sc, 0), model)
		end
		for _, side in ipairs({ -1.55, 1.55 }) do
			weldPart(root, {
				Name = "Arm",
				Size = Vector3.new(0.75 * sc, 2.1 * sc, 0.8 * sc),
				Color = cfg.PrimaryColor,
				Material = Enum.Material.SmoothPlastic,
			}, CFrame.new(side * sc, 0.4 * sc, 0), model)
		end
		-- Arma / Cajado na mão direita
		weldPart(root, {
			Name = "EnemyWeapon",
			Size = Vector3.new(0.32 * sc, 4.4 * sc, 0.32 * sc),
			Color = cfg.AccentColor,
			Material = Enum.Material.Neon,
		}, CFrame.new(1.65 * sc, 0.8 * sc, -1.6 * sc) * CFrame.Angles(math.rad(-55), 0, 0), model)

		local hl = Instance.new("Highlight")
		hl.FillColor = cfg.AccentColor
		hl.FillTransparency = 0.88
		hl.OutlineColor = if cfg.IsBoss then cfg.AccentColor else Color3.fromRGB(20, 18, 26)
		hl.OutlineTransparency = if cfg.IsBoss then 0.1 else 0.45
		hl.Parent = model

		-- Detalhes especiais do Chefe Final Zagred (4 asas negras e chifres!)
		if enemyId == "Zagred" then
			for _, side in ipairs({ -1, 1 }) do
				weldPart(root, {
					Name = "UpperDevilWing",
					Size = Vector3.new(0.35, 8.5, 3.8),
					Color = Color3.fromRGB(16, 12, 22),
					Material = Enum.Material.Slate,
				}, CFrame.new(side * 2.8, 2.8, 1.4) * CFrame.Angles(math.rad(15), math.rad(side * -35), math.rad(side * -26)), model)

				weldPart(root, {
					Name = "DevilHorn",
					Size = Vector3.new(0.45, 2.8, 0.45),
					Color = Color3.fromRGB(235, 25, 55),
					Material = Enum.Material.Neon,
				}, CFrame.new(side * 0.9, 6.2, -0.2) * CFrame.Angles(math.rad(12), 0, math.rad(side * -20)), model)
			end
		end
	end

	if cfg.IsBoss then
		local auraLight = Instance.new("PointLight")
		auraLight.Color = cfg.AccentColor
		auraLight.Range = 24
		auraLight.Brightness = 1.8
		auraLight.Parent = root
	end

	local hum = Instance.new("Humanoid")
	hum.MaxHealth = cfg.MaxHP
	hum.Health = cfg.MaxHP
	hum.WalkSpeed = cfg.WalkSpeed
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.Parent = model

	-- HUD flutuante do Inimigo / Chefe
	local gui = Instance.new("BillboardGui")
	gui.Name = "EnemyOverhead"
	gui.Size = if cfg.IsBoss then UDim2.fromOffset(220, 60) else UDim2.fromOffset(155, 46)
	gui.StudsOffset = Vector3.new(0, rootSize.Y * 0.5 + (if cfg.IsBoss then 4.2 else 2.8), 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = if cfg.IsBoss then 130 else 80
	gui.Parent = root

	local nameLbl = Instance.new("TextLabel")
	nameLbl.Size = UDim2.new(1, 0, 0.44, 0)
	nameLbl.BackgroundTransparency = 1
	nameLbl.Text = string.format("%s [Nv.%d]", cfg.DisplayName, cfg.Level)
	nameLbl.TextColor3 = if cfg.IsBoss then cfg.AccentColor else Color3.new(1, 1, 1)
	nameLbl.TextStrokeTransparency = 0.25
	nameLbl.Font = Enum.Font.GothamBold
	nameLbl.TextScaled = true
	nameLbl.Parent = gui

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Size = UDim2.new(1, 0, 0.24, 0)
	titleLbl.Position = UDim2.new(0, 0, 0.42, 0)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Text = cfg.Title
	titleLbl.TextColor3 = Color3.fromRGB(215, 220, 230)
	titleLbl.Font = Enum.Font.Gotham
	titleLbl.TextScaled = true
	titleLbl.Parent = gui

	local barBg = Instance.new("Frame")
	barBg.Size = UDim2.new(1, 0, 0.28, 0)
	barBg.Position = UDim2.new(0, 0, 0.70, 0)
	barBg.BackgroundColor3 = Color3.fromRGB(24, 24, 32)
	barBg.Parent = gui

	local c1 = Instance.new("UICorner")
	c1.CornerRadius = UDim.new(0, 6)
	c1.Parent = barBg

	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = if cfg.IsBoss then Color3.fromRGB(235, 50, 75) else Color3.fromRGB(80, 220, 110)
	fill.Parent = barBg

	local c2 = Instance.new("UICorner")
	c2.CornerRadius = UDim.new(0, 6)
	c2.Parent = fill

	local hpNum = Instance.new("TextLabel")
	hpNum.Size = UDim2.fromScale(1, 1)
	hpNum.BackgroundTransparency = 1
	hpNum.Text = string.format("%d / %d", cfg.MaxHP, cfg.MaxHP)
	hpNum.TextColor3 = Color3.new(1, 1, 1)
	hpNum.TextStrokeTransparency = 0.4
	hpNum.Font = Enum.Font.GothamBold
	hpNum.TextScaled = true
	hpNum.Parent = barBg

	hum.HealthChanged:Connect(function(hp)
		local r = math.clamp(hp / math.max(1, hum.MaxHealth), 0, 1)
		fill.Size = UDim2.fromScale(r, 1)
		hpNum.Text = string.format("%d / %d", math.max(0, math.ceil(hp)), math.ceil(hum.MaxHealth))
	end)

	model.PrimaryPart = root
	model.Parent = enemiesFolder
	damageRecords[model] = {}
	return model
end

local function damagePlayerWithDefense(player: Player, rawDamage: number)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return
	end
	local comp = PlayerManager.ComputeStats(player)
	local live = PlayerManager.GetLive(player)
	local mult = comp.DefenseMult

	if live and live.IsBlocking then
		if (os.clock() - live.BlockStartedAt) <= 0.35 then
			-- Defesa Perfeita (Parry): anula quase todo o dano e recupera Mana!
			mult *= 0.05
			live.CurrentMana = math.min(comp.MaxMana, live.CurrentMana + 25)
			PlayerManager.SyncManaQuick(player, comp.MaxMana)
			PlayerManager.Notify(player, "DEFESA PERFEITA! (+25 Mana)", Color3.fromRGB(115, 245, 255))
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root and vfxRemote then
				vfxRemote:FireAllClients("Explosion", root.Position, 8, Color3.fromRGB(130, 235, 255))
			end
		else
			mult *= 0.30
		end
	end

	local finalDmg = math.max(1, math.floor(rawDamage * mult))
	hum:TakeDamage(finalDmg)
end

function EnemyAI.ApplyDamage(
	enemy: Model,
	attacker: Player,
	baseAmount: number,
	isCrit: boolean,
	colorOverride: Color3?,
	knockbackVelocity: Vector3?
)
	local hum = enemy:FindFirstChildOfClass("Humanoid")
	local root = enemy:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hum or hum.Health <= 0 or not root then
		return
	end

	local amount = math.max(1, math.floor(baseAmount))
	local rec = damageRecords[enemy]
	if rec then
		rec[attacker] = (rec[attacker] or 0) + amount
	end

	hum:TakeDamage(amount)

	-- Dreno de vida na Black Form (Grimório de Anti-Magia 5 Folhas)!
	local prof = PlayerManager.GetProfile(attacker)
	local live = PlayerManager.GetLive(attacker)
	if prof and live and prof.GrimoireId == "AntiMagic5Leaf" and live.TransformActive then
		local char = attacker.Character
		local pHum = char and char:FindFirstChildOfClass("Humanoid")
		if pHum and pHum.Health > 0 then
			pHum.Health = math.min(pHum.MaxHealth, pHum.Health + math.max(2, math.floor(amount * 0.08)))
		end
	end

	if knockbackVelocity then
		root.AssemblyLinearVelocity = knockbackVelocity
	end

	if vfxRemote then
		vfxRemote:FireAllClients("DamageNumber", root.Position + Vector3.new(0, 2.5, 0), amount, isCrit, colorOverride)
	end
end

function EnemyAI.ApplyBurn(enemy: Model, attacker: Player, tickDamage: number, ticks: number)
	task.spawn(function()
		for _ = 1, ticks do
			task.wait(0.75)
			local hum = enemy:FindFirstChildOfClass("Humanoid")
			if not hum or hum.Health <= 0 or not enemy.Parent then
				break
			end
			EnemyAI.ApplyDamage(enemy, attacker, tickDamage, false, Color3.fromRGB(255, 130, 40), nil)
		end
	end)
end

function EnemyAI.SpawnLoop(enemyId: string, spawnPos: Vector3)
	local cfg = Config.Enemies[enemyId]
	if not cfg then
		return
	end

	task.spawn(function()
		while true do
			local model = buildEnemyModel(enemyId, spawnPos)
			local hum = model:FindFirstChildOfClass("Humanoid") :: Humanoid
			local root = model:FindFirstChild("HumanoidRootPart") :: BasePart

			local lastBasic = 0
			local lastSpecial = os.clock()

			while hum.Health > 0 and model.Parent do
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
				local now = os.clock()

				if distHome > 85 then
					hum:MoveTo(spawnPos)
				elseif targetPlayer and targetPos then
					-- IA especial de Chefes: Ataque em área com aviso no chão (esquivável com E!)
					if cfg.AIStyle == "BossAoE" and (now - lastSpecial) >= 6.0 and bestDist <= 34 then
						lastSpecial = now
						local strikePos = targetPos
						local radius = cfg.AoERadius or 16
						local aoeColor = cfg.AoEColor or cfg.AccentColor

						if vfxRemote then
							vfxRemote:FireAllClients("BossTelegraph", strikePos, radius, aoeColor)
						end

						task.delay(1.15, function()
							if hum.Health <= 0 or not model.Parent then
								return
							end
							if vfxRemote then
								vfxRemote:FireAllClients("Explosion", strikePos, radius * 0.85, aoeColor)
							end
							for _, plr in ipairs(Players:GetPlayers()) do
								local c = plr.Character
								local pr = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
								if pr and (pr.Position - strikePos).Magnitude <= radius then
									damagePlayerWithDefense(plr, math.floor(cfg.Damage * 1.45))
								end
							end
						end)
					end

					if cfg.AIStyle == "Ranged" and bestDist <= cfg.AttackRange then
						-- Mantém distância e dispara projétil mágico
						hum:MoveTo(root.Position)
						if (now - lastBasic) >= cfg.AttackCooldown then
							lastBasic = now
							local shotTarget = targetPos
							local projColor = cfg.ProjectileColor or cfg.AccentColor
							if vfxRemote then
								vfxRemote:FireAllClients("Bolt", root.Position + Vector3.new(0, 1.5, 0), shotTarget, projColor, 1.0)
							end
							task.delay(0.28, function()
								if hum.Health <= 0 then
									return
								end
								local c = targetPlayer.Character
								local pr = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
								if pr and (pr.Position - shotTarget).Magnitude <= 8.5 then
									damagePlayerWithDefense(targetPlayer, cfg.Damage)
								end
							end)
						end
					else
						hum:MoveTo(targetPos)
						if bestDist <= cfg.AttackRange and (now - lastBasic) >= cfg.AttackCooldown then
							lastBasic = now
							damagePlayerWithDefense(targetPlayer, cfg.Damage)
						end
					end
				else
					if distHome > 8 then
						hum:MoveTo(spawnPos)
					end
				end

				task.wait(0.25)
			end

			-- Inimigo derrotado! Distribui recompensas e avança o Modo História
			local rec = damageRecords[model]
			if rec then
				for plr, _ in pairs(rec) do
					if plr.Parent == Players then
						PlayerManager.GrantRewards(plr, cfg.RewardYul, cfg.RewardXP, cfg.RewardStars, nil)
						PlayerManager.AdvanceStory(plr, "Kill", enemyId, 1)

						local starTxt = if cfg.RewardStars > 0 then string.format(" | +%d★", cfg.RewardStars) else ""
						PlayerManager.Notify(
							plr,
							string.format("+%d Yul | +%d XP%s (%s)", cfg.RewardYul, cfg.RewardXP, starTxt, cfg.DisplayName),
							if cfg.IsBoss then Color3.fromRGB(255, 215, 75) else Color3.fromRGB(130, 245, 155)
						)
					end
				end
			end
			damageRecords[model] = nil

			if root and vfxRemote then
				vfxRemote:FireAllClients("Explosion", root.Position, 6 * cfg.Scale, cfg.AccentColor)
			end

			task.wait(0.35)
			if model.Parent then
				model:Destroy()
			end

			task.wait(cfg.RespawnTime)
		end
	end)
end

return EnemyAI
