--!strict
-- Sistema de Magias, Ataque Básico e Transformação (V) para todos os 6 Grimórios de Dark Leaf

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("DarkLeafShared"):WaitForChild("DarkLeafConfig"))
local PlayerManager = require(script.Parent:WaitForChild("PlayerManager"))
local EnemyAI = require(script.Parent:WaitForChild("EnemyAI"))

local SpellSystem = {}

local vfxRemote: RemoteEvent? = nil
local cooldowns: { [Player]: { [string]: number } } = {}
local comboState: { [Player]: { Step: number, LastTime: number } } = {}

function SpellSystem.Init(remotes: Folder)
	vfxRemote = remotes:WaitForChild("SpellVFX") :: RemoteEvent
end

function SpellSystem.ClearPlayer(player: Player)
	cooldowns[player] = nil
	comboState[player] = nil
end

local function isReady(player: Player, key: string, cdSeconds: number): boolean
	cooldowns[player] = cooldowns[player] or {}
	local now = os.clock()
	local readyAt = cooldowns[player][key] or 0
	if now < readyAt then
		return false
	end
	cooldowns[player][key] = now + cdSeconds
	return true
end

local function clampAimTarget(origin: Vector3, lookVec: Vector3, aimPos: Vector3?, maxDist: number): Vector3
	if typeof(aimPos) ~= "Vector3" then
		return origin + lookVec * (maxDist * 0.65)
	end
	local delta = (aimPos :: Vector3) - origin
	if delta.Magnitude < 1 then
		return origin + lookVec * 8
	end
	if delta.Magnitude > maxDist then
		return origin + delta.Unit * maxDist
	end
	return aimPos :: Vector3
end

-- Encontra inimigos em uma esfera
local function getEnemiesInRadius(center: Vector3, radius: number): { Model }
	local list = {}
	for _, m in ipairs(EnemyAI.GetEnemiesFolder():GetChildren()) do
		if m:IsA("Model") then
			local r = m:FindFirstChild("HumanoidRootPart") :: BasePart?
			local h = m:FindFirstChildOfClass("Humanoid")
			if r and h and h.Health > 0 and (r.Position - center).Magnitude <= radius then
				table.insert(list, m)
			end
		end
	end
	return list
end

-- Encontra inimigos ao longo de um segmento/feixe linear
local function getEnemiesInLine(startPos: Vector3, endPos: Vector3, halfWidth: number): { Model }
	local list = {}
	local seg = endPos - startPos
	local segLen = seg.Magnitude
	if segLen < 0.5 then
		return getEnemiesInRadius(startPos, halfWidth)
	end
	local dir = seg / segLen

	for _, m in ipairs(EnemyAI.GetEnemiesFolder():GetChildren()) do
		if m:IsA("Model") then
			local r = m:FindFirstChild("HumanoidRootPart") :: BasePart?
			local h = m:FindFirstChildOfClass("Humanoid")
			if r and h and h.Health > 0 then
				local rel = r.Position - startPos
				local proj = math.clamp(rel:Dot(dir), 0, segLen)
				local closest = startPos + dir * proj
				if (r.Position - closest).Magnitude <= halfWidth then
					table.insert(list, m)
				end
			end
		end
	end
	return list
end

local function rollDamage(raw: number, comp: any): (number, boolean)
	local isCrit = math.random() < comp.CritChance
	local finalDmg = if isCrit then raw * comp.CritMult else raw
	return math.max(1, math.floor(finalDmg)), isCrit
end

-- =========================================================
-- DEFESA / BARREIRA DE MANA (Tecla Q — segurar)
-- =========================================================
function SpellSystem.SetBlocking(player: Player, active: boolean)
	local live = PlayerManager.GetLive(player)
	local prof = PlayerManager.GetProfile(player)
	local char = player.Character
	if not live or not prof or not char then
		return
	end
	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end

	live.IsBlocking = active
	if active then
		live.BlockStartedAt = os.clock()
	end
	PlayerManager.RefreshMovementSpeed(player)

	local old = char:FindFirstChild("ManaBarrierVisual")
	if old then
		old:Destroy()
	end

	if active then
		local grim = if prof.GrimoireId then Config.Grimoires[prof.GrimoireId] else nil
		local shield = Instance.new("Part")
		shield.Name = "ManaBarrierVisual"
		shield.Shape = Enum.PartType.Ball
		shield.Size = Vector3.new(7.2, 7.2, 7.2)
		shield.Color = if grim then grim.PrimaryColor else Color3.fromRGB(120, 195, 255)
		shield.Material = Enum.Material.ForceField
		shield.Transparency = 0.35
		shield.CanCollide = false
		shield.Massless = true
		shield.Parent = char

		local w = Instance.new("Weld")
		w.Part0 = root
		w.Part1 = shield
		w.Parent = shield
	end
end

-- =========================================================
-- ATAQUE BÁSICO — Combo de 4 golpes (Clique Esquerdo)
-- =========================================================
function SpellSystem.BasicAttack(player: Player)
	local prof = PlayerManager.GetProfile(player)
	local live = PlayerManager.GetLive(player)
	local char = player.Character
	if not prof or not live or not char or live.IsBlocking then
		return
	end
	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not root or not hum or hum.Health <= 0 then
		return
	end

	local comp = PlayerManager.ComputeStats(player)
	local now = os.clock()
	local st = comboState[player] or { Step = 0, LastTime = 0 }
	local nextStep = if (now - st.LastTime) > 1.35 then 1 else ((st.Step % 4) + 1)
	local cd = if nextStep == 4 then 0.52 else 0.27

	if not isReady(player, "M1", cd * comp.CooldownMult) then
		return
	end

	st.Step = nextStep
	st.LastTime = now
	comboState[player] = st

	local mults = { 1.0, 1.15, 1.30, 1.85 }
	local grim = if prof.GrimoireId then Config.Grimoires[prof.GrimoireId] else nil
	local slashColor = if grim then grim.PrimaryColor else Color3.fromRGB(240, 225, 175)

	local raw = (12 + comp.EffectiveSTR * 0.95 + comp.EffectiveMAG * 0.45) * mults[nextStep]
	local reach = (if prof.GrimoireId == "AntiMagic5Leaf" then 11.5 else 9.5) + (if nextStep == 4 then 4 else 0)
	local hitCenter = root.Position + root.CFrame.LookVector * 5.2

	if vfxRemote then
		if nextStep == 4 then
			vfxRemote:FireAllClients("ComboFinisher", root.CFrame, slashColor, comp.VisualScale)
		else
			vfxRemote:FireAllClients("Slash", root.CFrame, slashColor, comp.VisualScale, nextStep)
		end
	end

	for _, enemy in ipairs(getEnemiesInRadius(hitCenter, reach)) do
		local dmg, crit = rollDamage(raw, comp)
		local eRoot = enemy:FindFirstChild("HumanoidRootPart") :: BasePart?
		local kb: Vector3? = nil
		if eRoot then
			local push = Vector3.new(eRoot.Position.X - root.Position.X, 0, eRoot.Position.Z - root.Position.Z)
			if push.Magnitude > 0.1 then
				local force = if nextStep == 4 then 38 else 14
				kb = push.Unit * force + Vector3.new(0, if nextStep == 4 then 18 else 5, 0)
			end
		end
		EnemyAI.ApplyDamage(enemy, player, dmg, crit, slashColor, kb)
	end
end

-- =========================================================
-- TRANSFORMAÇÃO / MODO (Tecla V)
-- =========================================================
function SpellSystem.ActivateTransform(player: Player)
	local prof = PlayerManager.GetProfile(player)
	local live = PlayerManager.GetLive(player)
	local char = player.Character
	if not prof or not live or not char then
		return
	end
	if not prof.GrimoireId then
		PlayerManager.Notify(player, "Desperte um Grimório primeiro na Torre de Hage!", Color3.fromRGB(255, 130, 110))
		return
	end

	local grim = Config.Grimoires[prof.GrimoireId]
	if not grim then
		return
	end

	local now = os.clock()
	if live.TransformActive then
		PlayerManager.Notify(player, grim.TransformName .. " já está ativo!", grim.PrimaryColor)
		return
	end
	if now < live.TransformCooldownEndsAt then
		local rem = math.ceil(live.TransformCooldownEndsAt - now)
		PlayerManager.Notify(player, string.format("Modo em recarga (%ds)", rem), Color3.fromRGB(220, 160, 120))
		return
	end

	local comp = PlayerManager.ComputeStats(player)
	local bonusDur = math.min(12, math.floor(prof.Stats.MANA * 0.25))
	local duration = grim.TransformDuration + bonusDur

	live.TransformActive = true
	live.TransformEndsAt = now + duration
	live.TransformCooldownEndsAt = now + grim.TransformCooldown * comp.CooldownMult
	live.CurrentMana = comp.MaxMana -- Restaura toda a Mana no despertar!

	PlayerManager.RefreshCharacterVisuals(player)
	PlayerManager.RefreshMovementSpeed(player)
	PlayerManager.SyncClient(player)

	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root and vfxRemote then
		vfxRemote:FireAllClients("TransformBurst", root.Position, grim.PrimaryColor, comp.VisualScale)
	end

	-- Onda de choque ao despertar: empurra e causa dano nos inimigos próximos
	if root then
		for _, enemy in ipairs(getEnemiesInRadius(root.Position, 18)) do
			local eRoot = enemy:FindFirstChild("HumanoidRootPart") :: BasePart?
			local push = if eRoot then (eRoot.Position - root.Position) else Vector3.new(0, 0, 1)
			local dir = if push.Magnitude > 0.1 then push.Unit else Vector3.new(0, 0, 1)
			EnemyAI.ApplyDamage(enemy, player, 40 + comp.EffectiveMAG * 1.4, true, grim.PrimaryColor, dir * 36 + Vector3.new(0, 18, 0))
		end
	end

	PlayerManager.Notify(
		player,
		string.format("%s ATIVADO! (%ds)", string.upper(grim.TransformName), duration),
		grim.PrimaryColor
	)
end

-- =========================================================
-- MAGIAS DOS 6 GRIMÓRIOS (Teclas Z, X, C e Suprema R)
-- =========================================================
function SpellSystem.CastSpell(player: Player, slotKey: string, aimPos: Vector3?)
	if slotKey ~= "Z" and slotKey ~= "X" and slotKey ~= "C" and slotKey ~= "R" then
		return
	end

	local prof = PlayerManager.GetProfile(player)
	local live = PlayerManager.GetLive(player)
	local char = player.Character
	if not prof or not live or not char then
		return
	end
	if not prof.GrimoireId then
		PlayerManager.Notify(player, "Você ainda não despertou seu Grimório! Vá à Torre de Hage!", Color3.fromRGB(255, 140, 110))
		return
	end

	local grim = Config.Grimoires[prof.GrimoireId]
	local spell = grim and (grim.Spells :: any)[slotKey]
	if not grim or not spell then
		return
	end

	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not root or not hum or hum.Health <= 0 then
		return
	end

	local comp = PlayerManager.ComputeStats(player)
	if live.CurrentMana < spell.ManaCost then
		local resName = if prof.GrimoireId == "AntiMagic5Leaf" then "Energia Anti-Mágica" else "Mana"
		PlayerManager.Notify(player, resName .. " insuficiente!", Color3.fromRGB(130, 185, 255))
		return
	end

	local effectiveCD = spell.Cooldown * comp.CooldownMult
	if not isReady(player, "Spell_" .. slotKey, effectiveCD) then
		return
	end

	live.CurrentMana = math.max(0, live.CurrentMana - spell.ManaCost)
	PlayerManager.SyncManaQuick(player, comp.MaxMana)

	-- Poder base escalado pela afinidade do Grimório
	local scalingStatValue: number
	if grim.ScalingStat == "STR" then
		scalingStatValue = comp.EffectiveSTR * 1.18 + comp.EffectiveMAG * 0.22
	elseif grim.ScalingStat == "HYBRID" then
		scalingStatValue = comp.EffectiveSTR * 0.74 + comp.EffectiveMAG * 0.78
	else
		scalingStatValue = comp.EffectiveMAG * 1.12 + comp.EffectiveSTR * 0.20
	end

	local spellRaw = spell.BasePower + scalingStatValue * spell.ScaleMult
	local origin = root.Position
	local look = root.CFrame.LookVector
	local vScale = comp.VisualScale
	local col = grim.PrimaryColor

	-- Círculo mágico no chão ao conjurar
	if vfxRemote then
		vfxRemote:FireAllClients("MagicCircle", origin - Vector3.new(0, 2.5, 0), col, (if slotKey == "R" then 14 else 7) * vScale)
	end

	-- SUPREMA [R] (todos os 6 Grimórios, potencializada na Transformação [V])
	if slotKey == "R" then
		local tfMult = if live.TransformActive then 1.30 else 1.0
		local ultRaw = spellRaw * tfMult
		local dir = (clampAimTarget(origin, look, aimPos, 75) - origin)
		dir = if dir.Magnitude > 0.5 then dir.Unit else look
		local endPos = origin + dir * 75

		if vfxRemote then
			vfxRemote:FireAllClients("UltimateCharge", origin, col, vScale * tfMult, grim.Id)
		end

		task.spawn(function()
			task.wait(0.4) -- tempo de carga da Suprema
			if vfxRemote then
				vfxRemote:FireAllClients("UltimateSlash", origin, endPos, col, vScale * tfMult, grim.Id)
			end
			for _ = 1, 3 do
				for _, enemy in ipairs(getEnemiesInLine(origin, endPos, 13 * vScale * tfMult)) do
					local dmg, crit = rollDamage(ultRaw * 0.45, comp)
					EnemyAI.ApplyDamage(enemy, player, dmg, crit, col, dir * 28 + Vector3.new(0, 16, 0))
					if grim.Id == "Fire" then
						EnemyAI.ApplyBurn(enemy, player, ultRaw * 0.15, 4)
					end
				end
				task.wait(0.22)
			end
		end)
		return
	end

	-- ---------------------------------------------------------
	-- 1. GRIMÓRIO DE VENTO
	-- ---------------------------------------------------------
	if grim.Id == "Wind" then
		if slotKey == "Z" then
			local target = clampAimTarget(origin, look, aimPos, 42)
			if vfxRemote then
				vfxRemote:FireAllClients("CrescentWave", root.CFrame, target, col, vScale)
			end
			for _, enemy in ipairs(getEnemiesInLine(origin, target, 7 * vScale)) do
				local dmg, crit = rollDamage(spellRaw, comp)
				EnemyAI.ApplyDamage(enemy, player, dmg, crit, col, look * 22 + Vector3.new(0, 12, 0))
			end

		elseif slotKey == "X" then
			local target = clampAimTarget(origin, look, aimPos, 38)
			if vfxRemote then
				vfxRemote:FireAllClients("Tornado", target, 12 * vScale, col)
			end
			task.spawn(function()
				for i = 1, 3 do
					for _, enemy in ipairs(getEnemiesInRadius(target, 13 * vScale)) do
						local dmg, crit = rollDamage(spellRaw * 0.42, comp)
						local lift = if i == 1 then Vector3.new(0, 42, 0) else Vector3.new(0, 16, 0)
						EnemyAI.ApplyDamage(enemy, player, dmg, crit, col, lift)
					end
					task.wait(0.28)
				end
			end)

		elseif slotKey == "C" then
			local target = origin + (clampAimTarget(origin, look, aimPos, 64) - origin).Unit * 64
			if vfxRemote then
				vfxRemote:FireAllClients("Beam", origin, target, col, 3.6 * vScale)
			end
			for _, enemy in ipairs(getEnemiesInLine(origin, target, 6.5 * vScale)) do
				local dmg, crit = rollDamage(spellRaw, comp)
				EnemyAI.ApplyDamage(enemy, player, dmg, crit, col, look * 32 + Vector3.new(0, 14, 0))
			end
		end

	-- ---------------------------------------------------------
	-- 2. GRIMÓRIO DE FOGO
	-- ---------------------------------------------------------
	elseif grim.Id == "Fire" then
		if slotKey == "Z" then
			local target = clampAimTarget(origin, look, aimPos, 46)
			if vfxRemote then
				vfxRemote:FireAllClients("Bolt", origin + Vector3.new(0, 1.5, 0), target, col, 1.5 * vScale)
				vfxRemote:FireAllClients("Explosion", target, 11 * vScale, col)
			end
			for _, enemy in ipairs(getEnemiesInRadius(target, 12 * vScale)) do
				local dmg, crit = rollDamage(spellRaw, comp)
				EnemyAI.ApplyDamage(enemy, player, dmg, crit, col, nil)
				EnemyAI.ApplyBurn(enemy, player, spellRaw * 0.16, 3)
			end

		elseif slotKey == "X" then
			local coneCenter = origin + look * 14
			if vfxRemote then
				vfxRemote:FireAllClients("CrescentWave", root.CFrame, origin + look * 28, col, vScale * 1.35)
				vfxRemote:FireAllClients("Explosion", coneCenter, 14 * vScale, col)
			end
			for _, enemy in ipairs(getEnemiesInRadius(coneCenter, 16 * vScale)) do
				local dmg, crit = rollDamage(spellRaw, comp)
				EnemyAI.ApplyDamage(enemy, player, dmg, crit, col, look * 25 + Vector3.new(0, 10, 0))
				EnemyAI.ApplyBurn(enemy, player, spellRaw * 0.18, 4)
			end

		elseif slotKey == "C" then
			local target = clampAimTarget(origin, look, aimPos, 48)
			if vfxRemote then
				vfxRemote:FireAllClients("Pillar", target, 18 * vScale, col)
			end
			for _, enemy in ipairs(getEnemiesInRadius(target, 19 * vScale)) do
				local dmg, crit = rollDamage(spellRaw, comp)
				EnemyAI.ApplyDamage(enemy, player, dmg, crit, col, Vector3.new(0, 34, 0))
				EnemyAI.ApplyBurn(enemy, player, spellRaw * 0.22, 4)
			end
		end

	-- ---------------------------------------------------------
	-- 3. GRIMÓRIO DE RELÂMPAGO
	-- ---------------------------------------------------------
	elseif grim.Id == "Lightning" then
		if slotKey == "Z" then
			local target = clampAimTarget(origin, look, aimPos, 50)
			if vfxRemote then
				vfxRemote:FireAllClients("Beam", origin, target, col, 1.8 * vScale)
				vfxRemote:FireAllClients("Explosion", target, 9 * vScale, col)
			end
			for _, enemy in ipairs(getEnemiesInRadius(target, 11 * vScale)) do
				local dmg, crit = rollDamage(spellRaw, comp)
				EnemyAI.ApplyDamage(enemy, player, dmg, crit, col, nil)
			end

		elseif slotKey == "X" then
			local dashDir = Vector3.new(look.X, 0, look.Z)
			if dashDir.Magnitude < 0.1 then
				dashDir = Vector3.new(0, 0, -1)
			else
				dashDir = dashDir.Unit
			end
			local dest = origin + dashDir * 30
			if vfxRemote then
				vfxRemote:FireAllClients("Beam", origin, dest, col, 2.8 * vScale)
			end
			for _, enemy in ipairs(getEnemiesInLine(origin, dest, 7.5 * vScale)) do
				local dmg, crit = rollDamage(spellRaw, comp)
				EnemyAI.ApplyDamage(enemy, player, dmg, crit, col, Vector3.new(0, 15, 0))
			end
			root.CFrame = CFrame.lookAt(dest + Vector3.new(0, 1.5, 0), dest + Vector3.new(0, 1.5, 0) + dashDir)

		elseif slotKey == "C" then
			task.spawn(function()
				for _ = 1, 3 do
					local center = if root.Parent then root.Position else origin
					if vfxRemote then
						vfxRemote:FireAllClients("ThunderStorm", center, 21 * vScale, col)
					end
					for _, enemy in ipairs(getEnemiesInRadius(center, 22 * vScale)) do
						local dmg, crit = rollDamage(spellRaw * 0.42, comp)
						EnemyAI.ApplyDamage(enemy, player, dmg, crit, col, nil)
					end
					task.wait(0.24)
				end
			end)
		end

	-- ---------------------------------------------------------
	-- 4. GRIMÓRIO DE TREVAS
	-- ---------------------------------------------------------
	elseif grim.Id == "Darkness" then
		if slotKey == "Z" then
			local target = clampAimTarget(origin, look, aimPos, 44)
			if vfxRemote then
				vfxRemote:FireAllClients("CrescentWave", root.CFrame, target, col, vScale * 1.2)
			end
			for _, enemy in ipairs(getEnemiesInLine(origin, target, 7.5 * vScale)) do
				local dmg, crit = rollDamage(spellRaw, comp)
				EnemyAI.ApplyDamage(enemy, player, dmg, crit, col, nil)
			end

		elseif slotKey == "X" then
			local holePos = clampAimTarget(origin, look, aimPos, 34) + Vector3.new(0, 2.5, 0)
			if vfxRemote then
				vfxRemote:FireAllClients("BlackHole", holePos, 18 * vScale, col)
			end
			task.spawn(function()
				for _ = 1, 3 do
					for _, enemy in ipairs(getEnemiesInRadius(holePos, 23 * vScale)) do
						local eRoot = enemy:FindFirstChild("HumanoidRootPart") :: BasePart?
						local pullVel: Vector3? = nil
						if eRoot then
							local pull = holePos - eRoot.Position
							if pull.Magnitude > 1 then
								pullVel = pull.Unit * 34
							end
						end
						local dmg, crit = rollDamage(spellRaw * 0.40, comp)
						EnemyAI.ApplyDamage(enemy, player, dmg, crit, col, pullVel)
					end
					task.wait(0.32)
				end
			end)

		elseif slotKey == "C" then
			local dir = (clampAimTarget(origin, look, aimPos, 60) - origin)
			dir = if dir.Magnitude > 0.5 then dir.Unit else look
			local endPos = origin + dir * 60
			if vfxRemote then
				vfxRemote:FireAllClients("DimensionSlash", origin, endPos, col, vScale)
			end
			for _, enemy in ipairs(getEnemiesInLine(origin, endPos, 8.5 * vScale)) do
				local dmg, crit = rollDamage(spellRaw, comp)
				EnemyAI.ApplyDamage(enemy, player, dmg, crit, col, Vector3.new(0, 20, 0))
			end
		end

	-- ---------------------------------------------------------
	-- 5. GRIMÓRIO DE LUZ (4 FOLHAS)
	-- ---------------------------------------------------------
	elseif grim.Id == "Light4Leaf" then
		if slotKey == "Z" then
			local target = origin + (clampAimTarget(origin, look, aimPos, 68) - origin).Unit * 68
			if vfxRemote then
				vfxRemote:FireAllClients("Beam", origin, target, col, 2.4 * vScale)
			end
			for _, enemy in ipairs(getEnemiesInLine(origin, target, 6.0 * vScale)) do
				local dmg, crit = rollDamage(spellRaw, comp)
				EnemyAI.ApplyDamage(enemy, player, dmg, crit, col, nil)
			end

		elseif slotKey == "X" then
			local target = clampAimTarget(origin, look, aimPos, 48)
			if vfxRemote then
				vfxRemote:FireAllClients("SwordRain", origin + Vector3.new(0, 8, 0), target, col, 15 * vScale)
			end
			task.spawn(function()
				for _ = 1, 3 do
					for _, enemy in ipairs(getEnemiesInRadius(target, 16 * vScale)) do
						local dmg, crit = rollDamage(spellRaw * 0.42, comp)
						EnemyAI.ApplyDamage(enemy, player, dmg, crit, col, nil)
					end
					task.wait(0.2)
				end
			end)

		elseif slotKey == "C" then
			local target = clampAimTarget(origin, look, aimPos, 56)
			if vfxRemote then
				vfxRemote:FireAllClients("Pillar", target, 22 * vScale, col)
				vfxRemote:FireAllClients("Explosion", target, 22 * vScale, col)
			end
			for _, enemy in ipairs(getEnemiesInRadius(target, 23 * vScale)) do
				local dmg, crit = rollDamage(spellRaw, comp)
				EnemyAI.ApplyDamage(enemy, player, dmg, crit, col, Vector3.new(0, 28, 0))
			end
		end

	-- ---------------------------------------------------------
	-- 6. GRIMÓRIO DE ANTI-MAGIA (5 FOLHAS)
	-- ---------------------------------------------------------
	elseif grim.Id == "AntiMagic5Leaf" then
		if slotKey == "Z" then
			local target = clampAimTarget(origin, look, aimPos, 44)
			if vfxRemote then
				vfxRemote:FireAllClients("CrescentWave", root.CFrame, target, col, vScale * 1.3)
			end
			for _, enemy in ipairs(getEnemiesInLine(origin, target, 8.0 * vScale)) do
				local dmg, crit = rollDamage(spellRaw, comp)
				EnemyAI.ApplyDamage(enemy, player, dmg, crit, col, look * 24)
			end

		elseif slotKey == "X" then
			if vfxRemote then
				vfxRemote:FireAllClients("Tornado", origin, 17 * vScale, col)
			end
			task.spawn(function()
				for _ = 1, 3 do
					local center = if root.Parent then root.Position else origin
					for _, enemy in ipairs(getEnemiesInRadius(center, 18 * vScale)) do
						local dmg, crit = rollDamage(spellRaw * 0.42, comp)
						EnemyAI.ApplyDamage(enemy, player, dmg, crit, col, Vector3.new(0, 14, 0))
					end
					task.wait(0.2)
				end
			end)

		elseif slotKey == "C" then
			-- Meteorito Negro: voa até o inimigo mais próximo da mira!
			local searchPoint = clampAimTarget(origin, look, aimPos, 54)
			local bestTargetPos = searchPoint
			local bestDist = 28
			for _, enemy in ipairs(getEnemiesInRadius(searchPoint, 28)) do
				local er = enemy:FindFirstChild("HumanoidRootPart") :: BasePart?
				if er then
					local d = (er.Position - searchPoint).Magnitude
					if d < bestDist then
						bestDist = d
						bestTargetPos = er.Position
					end
				end
			end

			if vfxRemote then
				vfxRemote:FireAllClients("Beam", origin, bestTargetPos, col, 3.8 * vScale)
				vfxRemote:FireAllClients("Explosion", bestTargetPos, 19 * vScale, col)
			end

			root.CFrame = CFrame.new(bestTargetPos + Vector3.new(0, 2.5, 0)) * (root.CFrame - root.CFrame.Position)
			for _, enemy in ipairs(getEnemiesInRadius(bestTargetPos, 20 * vScale)) do
				local dmg, crit = rollDamage(spellRaw, comp)
				EnemyAI.ApplyDamage(enemy, player, dmg, crit, col, Vector3.new(0, 32, 0))
			end
		end
	end
end

return SpellSystem
