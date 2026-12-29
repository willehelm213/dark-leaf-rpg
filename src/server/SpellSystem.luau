--!strict
-- Dark Leaf: Sea of Clover — SpellSystem (Combos M1 de 5 Golpes + Magias + Espadas + Estilos + Transformações [V])
-- • Combo M1 de 5 golpes adaptado ao Slot Ativo ([1] Estilo Marcial, [2] Grimório, [3] Espada):
--   Golpes 1-4 mantêm os mobs agrupados em hitstun; 5º Golpe é o Finisher explosivo!
-- • Validação de Nível de Maestria (Z, X, C, V, F) estilo Blox Fruits
-- • Dispara partículas flipbook reais de VFXPack1.Anime ("AnimeVFX") + Sons + Cutscene de Transformação!

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("DarkLeafShared"):WaitForChild("DarkLeafConfig"))
local PlayerManager = require(script.Parent:WaitForChild("PlayerManager"))
local EnemyAI = require(script.Parent:WaitForChild("EnemyAI"))

local SpellSystem = {}

local vfxRemote: RemoteEvent? = nil
local cooldowns: { [Player]: { [string]: number } } = {}

function SpellSystem.Init(remotes: Folder)
	vfxRemote = remotes:WaitForChild("SpellVFX") :: RemoteEvent
end

function SpellSystem.ClearPlayer(player: Player)
	cooldowns[player] = nil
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

local function clampAim(origin: Vector3, lookVec: Vector3, aimPos: Vector3?, maxDist: number): Vector3
	if typeof(aimPos) ~= "Vector3" then
		return origin + lookVec * (maxDist * 0.7)
	end
	local delta = (aimPos :: Vector3) - origin
	if delta.Magnitude < 1.5 then
		return origin + lookVec * 10
	end
	if delta.Magnitude > maxDist then
		return origin + delta.Unit * maxDist
	end
	return aimPos :: Vector3
end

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

local function getEnemiesInLine(startPos: Vector3, endPos: Vector3, halfWidth: number): { Model }
	local list = {}
	local seg = endPos - startPos
	local len = seg.Magnitude
	if len < 0.5 then
		return getEnemiesInRadius(startPos, halfWidth)
	end
	local dir = seg / len
	for _, m in ipairs(EnemyAI.GetEnemiesFolder():GetChildren()) do
		if m:IsA("Model") then
			local r = m:FindFirstChild("HumanoidRootPart") :: BasePart?
			local h = m:FindFirstChildOfClass("Humanoid")
			if r and h and h.Health > 0 then
				local proj = math.clamp((r.Position - startPos):Dot(dir), 0, len)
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
	local dmg = if isCrit then raw * comp.CritMult else raw
	return math.max(1, math.floor(dmg)), isCrit
end

local function getGrimoireStatPower(grim: any, comp: any): number
	if grim.ScalingStat == "AntiMagic" then
		return math.max(comp.GrimoirePower, comp.SwordPower, comp.MeleePower) * 1.08
	elseif grim.ScalingStat == "HybridSwordGrimoire" then
		return math.max(comp.GrimoirePower, comp.SwordPower) + math.min(comp.GrimoirePower, comp.SwordPower) * 0.25
	end
	return comp.GrimoirePower
end

-- =========================================================
-- COMBO M1 DE 5 GOLPES (Estilo Blox Fruits — Agrupa Mobs!)
-- =========================================================
function SpellSystem.BasicAttack(player: Player, aimPos: Vector3?)
	local prof = PlayerManager.GetProfile(player)
	local live = PlayerManager.GetLive(player)
	local char = player.Character
	if not prof or not live or not char then
		return
	end
	if live.ActiveSlot == 4 then
		return -- Vassoura não bate M1
	end

	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not root or not hum or hum.Health <= 0 then
		return
	end

	local comp = PlayerManager.ComputeStats(player)
	local now = os.clock()
	local m1Cd = if (live.ComboCount == 5) then 0.58 else 0.30
	if not isReady(player, "M1", m1Cd * comp.CooldownMult) then
		return
	end

	if (now - live.LastM1Time) > 1.35 or live.ComboCount >= 5 then
		live.ComboCount = 1
	else
		live.ComboCount += 1
	end
	live.LastM1Time = now
	local hitIdx = live.ComboCount
	local isFinisher = (hitIdx == 5)

	local origin = root.Position
	local look = root.CFrame.LookVector

	-- SLOT 1: ESTILO DE LUTA MARCIAL
	if live.ActiveSlot == 1 then
		local style = Config.FightingStyles[prof.EquippedStyle] or Config.FightingStyles.hage_brawl
		local raw = (style.M1Base + comp.MeleePower * style.M1Scale) * (if isFinisher then 1.45 else 1.0)
		local hitPos = origin + look * 5.2
		local radius = if isFinisher then 12.5 else 9.0
		local vfxName = if isFinisher then "Crack-01" else ("Punch-0" .. tostring(((hitIdx - 1) % 3) + 1))

		if vfxRemote then
			vfxRemote:FireAllClients("M1ComboVFX", player, "Martial", hitIdx, hitPos, style.Color, vfxName)
		end

		for _, enemy in ipairs(getEnemiesInRadius(hitPos, radius)) do
			local dmg, crit = rollDamage(raw, comp)
			local kb = if isFinisher then (look * 34 + Vector3.new(0, 14, 0)) else (look * 4)
			EnemyAI.ApplyDamage(enemy, player, dmg, crit, style.Color, kb, if isFinisher then 0.3 else 0.48)
		end

	-- SLOT 2: GRIMÓRIO
	elseif live.ActiveSlot == 2 then
		if not prof.GrimoireId then
			return
		end
		local grim = Config.Grimoires[prof.GrimoireId]
		if not grim then
			return
		end
		local pwr = getGrimoireStatPower(grim, comp)
		local raw = (grim.M1Base + pwr * grim.M1Scale) * (if isFinisher then 1.45 else 1.0)

		if grim.M1Style == "Projectile" then
			local target = clampAim(origin, look, aimPos, 42)
			if vfxRemote then
				vfxRemote:FireAllClients("Projectile", origin + Vector3.new(0, 1.6, 0), target, grim.PrimaryColor, if isFinisher then 1.6 else 1.1)
				vfxRemote:FireAllClients("AnimeVFX", if grim.Id == "Fire" then "Fire-01" elseif grim.Id == "Water" then "Splash-01" else "Shiny-01", target, grim.PrimaryColor, if isFinisher then 1.3 else 0.9)
			end
			for _, enemy in ipairs(getEnemiesInRadius(target, if isFinisher then 13 else 9.5)) do
				local dmg, crit = rollDamage(raw, comp)
				EnemyAI.ApplyDamage(enemy, player, dmg, crit, grim.PrimaryColor, nil, 0.42)
			end
		else
			-- Anti-Magia (Demon-Slayer), Trevas (Katana), Vento (Lâmina), Relâmpago (Garras)
			local hitPos = origin + look * 6.0
			local radius = if isFinisher then 14.5 else 11.0
			local vfxName = if isFinisher then "Slashes-01" else "Slash-01"
			if grim.Id == "Lightning" then
				vfxName = "Lighting-01"
			elseif grim.Id == "Wind4Leaf" then
				vfxName = "Wind-01"
			end

			if vfxRemote then
				vfxRemote:FireAllClients("M1ComboVFX", player, "Sword", hitIdx, hitPos, grim.PrimaryColor, vfxName)
			end
			for _, enemy in ipairs(getEnemiesInRadius(hitPos, radius)) do
				local dmg, crit = rollDamage(raw, comp)
				local kb = if isFinisher then (look * 36 + Vector3.new(0, 16, 0)) else (look * 4)
				EnemyAI.ApplyDamage(enemy, player, dmg, crit, grim.PrimaryColor, kb, 0.48)
			end
		end

	-- SLOT 3: ESPADA 3D
	elseif live.ActiveSlot == 3 then
		local sw = Config.Swords[prof.EquippedSword] or Config.Swords.rusty_blade
		local raw = (sw.M1Base + comp.SwordPower * sw.M1Scale) * (if isFinisher then 1.48 else 1.0)
		local hitPos = origin + look * 5.8
		local radius = if isFinisher then 14.0 else 10.5
		local vfxName = if isFinisher then "Slashes-01" else "Slash-01"

		if vfxRemote then
			vfxRemote:FireAllClients("M1ComboVFX", player, "Sword", hitIdx, hitPos, sw.EdgeColor, vfxName)
		end
		for _, enemy in ipairs(getEnemiesInRadius(hitPos, radius)) do
			local dmg, crit = rollDamage(raw, comp)
			local kb = if isFinisher then (look * 36 + Vector3.new(0, 15, 0)) else (look * 4)
			EnemyAI.ApplyDamage(enemy, player, dmg, crit, sw.EdgeColor, kb, 0.48)
		end
	end
end

-- =========================================================
-- SKILLS ATIVAS [Z, X, C] (Grimório, Estilo de Luta ou Espada!)
-- =========================================================
function SpellSystem.CastSkill(player: Player, slotKey: string, aimPos: Vector3?)
	if slotKey ~= "Z" and slotKey ~= "X" and slotKey ~= "C" then
		return
	end
	local prof = PlayerManager.GetProfile(player)
	local live = PlayerManager.GetLive(player)
	local char = player.Character
	if not prof or not live or not char then
		return
	end
	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not root or not hum or hum.Health <= 0 then
		return
	end

	local comp = PlayerManager.ComputeStats(player)
	local origin = root.Position
	local look = root.CFrame.LookVector

	-- ---------------------------------------------------------
	-- SLOT 1: SKILLS DE ESTILO DE LUTA
	-- ---------------------------------------------------------
	if live.ActiveSlot == 1 then
		local style = Config.FightingStyles[prof.EquippedStyle]
		local sk = style and (style.Skills :: any)[slotKey]
		if not style or not sk then
			return
		end
		local mast = PlayerManager.GetMastery(prof, "Style", style.Id).Level
		if mast < sk.MasteryReq then
			PlayerManager.Notify(player, string.format("Requer Maestria %d em %s!", sk.MasteryReq, style.Name), Color3.fromRGB(255, 130, 110))
			return
		end
		if live.CurrentEnergy < sk.EnergyCost then
			PlayerManager.Notify(player, "Energia insuficiente!", Color3.fromRGB(120, 195, 255))
			return
		end
		if not isReady(player, "Style_" .. slotKey, sk.Cooldown * comp.CooldownMult) then
			return
		end

		live.CurrentEnergy -= sk.EnergyCost
		PlayerManager.SyncQuickAttributes(player, comp.MaxEnergy, comp.AirJumps)
		local raw = sk.BasePower + comp.MeleePower * sk.ScaleMult

		if slotKey == "Z" then
			local dest = clampAim(origin, look, aimPos, 28)
			if vfxRemote then
				vfxRemote:FireAllClients("Beam", origin, dest, style.Color, 3.0)
				vfxRemote:FireAllClients("AnimeVFX", if style.Id == "vermillion_fist" then "Fire-03" else "Punch-03", dest, style.Color, 1.5)
			end
			for _, enemy in ipairs(getEnemiesInLine(origin, dest, 9)) do
				local dmg, crit = rollDamage(raw, comp)
				EnemyAI.ApplyDamage(enemy, player, dmg, crit, style.Color, look * 26 + Vector3.new(0, 12, 0), 0.5)
			end
			root.CFrame = CFrame.lookAt(dest + Vector3.new(0, 1.5, 0), dest + Vector3.new(0, 1.5, 0) + look)
		else
			local center = clampAim(origin, look, aimPos, 32)
			if vfxRemote then
				vfxRemote:FireAllClients("AnimeVFX", if style.Id == "vermillion_fist" then "Realistic-Explosion-01" else "Crack-01", center, style.Color, 1.8)
			end
			for _, enemy in ipairs(getEnemiesInRadius(center, 18)) do
				local dmg, crit = rollDamage(raw, comp)
				EnemyAI.ApplyDamage(enemy, player, dmg, crit, style.Color, Vector3.new(0, 26, 0), 0.5)
			end
		end
		return
	end

	-- ---------------------------------------------------------
	-- SLOT 3: SKILLS DE ESPADA 3D
	-- ---------------------------------------------------------
	if live.ActiveSlot == 3 then
		local sw = Config.Swords[prof.EquippedSword]
		local sk = sw and (sw.Skills :: any)[slotKey]
		if not sw or not sk then
			return
		end
		local mast = PlayerManager.GetMastery(prof, "Sword", sw.Id).Level
		if mast < sk.MasteryReq then
			PlayerManager.Notify(player, string.format("Requer Maestria %d na espada %s!", sk.MasteryReq, sw.Name), Color3.fromRGB(255, 130, 110))
			return
		end
		if live.CurrentEnergy < sk.EnergyCost then
			PlayerManager.Notify(player, "Energia insuficiente!", Color3.fromRGB(120, 195, 255))
			return
		end
		if not isReady(player, "Sword_" .. slotKey, sk.Cooldown * comp.CooldownMult) then
			return
		end

		live.CurrentEnergy -= sk.EnergyCost
		PlayerManager.SyncQuickAttributes(player, comp.MaxEnergy, comp.AirJumps)
		local raw = sk.BasePower + comp.SwordPower * sk.ScaleMult

		local target = clampAim(origin, look, aimPos, 42)
		if slotKey == "Z" then
			if vfxRemote then
				vfxRemote:FireAllClients("SlashWave", root.CFrame, target, sw.EdgeColor, 1.35)
				vfxRemote:FireAllClients("AnimeVFX", "Slash-Impact-01", target, sw.EdgeColor, 1.4)
			end
			for _, enemy in ipairs(getEnemiesInLine(origin, target, 9.5)) do
				local dmg, crit = rollDamage(raw, comp)
				EnemyAI.ApplyDamage(enemy, player, dmg, crit, sw.EdgeColor, look * 24 + Vector3.new(0, 12, 0), 0.45)
			end
		else
			if vfxRemote then
				vfxRemote:FireAllClients("AnimeVFX", "Slashes-01", target, sw.EdgeColor, 2.0)
				vfxRemote:FireAllClients("AnimeVFX", "Crack-01", target, sw.Color, 1.5)
			end
			for _, enemy in ipairs(getEnemiesInRadius(target, 18)) do
				local dmg, crit = rollDamage(raw, comp)
				EnemyAI.ApplyDamage(enemy, player, dmg, crit, sw.EdgeColor, Vector3.new(0, 28, 0), 0.5)
			end
		end
		return
	end

	-- ---------------------------------------------------------
	-- SLOT 2: MAGIAS CANÔNICAS DOS 7 GRIMÓRIOS
	-- ---------------------------------------------------------
	if live.ActiveSlot ~= 2 or not prof.GrimoireId then
		return
	end
	local grim = Config.Grimoires[prof.GrimoireId]
	local sp = grim and (grim.Spells :: any)[slotKey]
	if not grim or not sp then
		return
	end

	local mast = PlayerManager.GetMastery(prof, "Grimoire", grim.Id).Level
	if mast < sp.MasteryReq then
		PlayerManager.Notify(player, string.format("Requer Maestria %d no %s!", sp.MasteryReq, grim.Name), Color3.fromRGB(255, 130, 110))
		return
	end
	if live.CurrentEnergy < sp.EnergyCost then
		PlayerManager.Notify(player, "Energia insuficiente!", Color3.fromRGB(120, 195, 255))
		return
	end
	if not isReady(player, "Grim_" .. slotKey, sp.Cooldown * comp.CooldownMult) then
		return
	end

	live.CurrentEnergy -= sp.EnergyCost
	PlayerManager.SyncQuickAttributes(player, comp.MaxEnergy, comp.AirJumps)

	local statPwr = getGrimoireStatPower(grim, comp)
	local raw = sp.BasePower + statPwr * sp.ScaleMult
	local col = grim.PrimaryColor
	local target = clampAim(origin, look, aimPos, 54)

	-- 1. FOGO (Salamandra)
	if grim.Id == "Fire" then
		if slotKey == "Z" then
			if vfxRemote then
				vfxRemote:FireAllClients("Projectile", origin + Vector3.new(0, 2, 0), target, col, 1.8)
				vfxRemote:FireAllClients("AnimeVFX", "Fire-Slash-01", target, col, 1.6)
				vfxRemote:FireAllClients("AnimeVFX", "Realistic-Explosion-01", target, col, 1.3)
			end
			for _, e in ipairs(getEnemiesInRadius(target, 15)) do
				local dmg, crit = rollDamage(raw, comp)
				EnemyAI.ApplyDamage(e, player, dmg, crit, col, nil, 0.4)
				EnemyAI.ApplyBurn(e, player, raw * 0.16, 3)
			end
		elseif slotKey == "X" then
			if vfxRemote then
				vfxRemote:FireAllClients("AnimeVFX", "Flamethrower-01", target, col, 1.8)
				vfxRemote:FireAllClients("Tornado", target, 15, col)
			end
			for _, e in ipairs(getEnemiesInRadius(target, 18)) do
				local dmg, crit = rollDamage(raw, comp)
				EnemyAI.ApplyDamage(e, player, dmg, crit, col, Vector3.new(0, 26, 0), 0.45)
				EnemyAI.ApplyBurn(e, player, raw * 0.18, 4)
			end
		else
			if vfxRemote then
				vfxRemote:FireAllClients("Beam", origin + Vector3.new(0, 2, 0), target, col, 5.5)
				vfxRemote:FireAllClients("AnimeVFX", "Realistic-Explosion-01", target, col, 2.4)
			end
			for _, e in ipairs(getEnemiesInRadius(target, 23)) do
				local dmg, crit = rollDamage(raw, comp)
				EnemyAI.ApplyDamage(e, player, dmg, crit, col, Vector3.new(0, 34, 0), 0.5)
				EnemyAI.ApplyBurn(e, player, raw * 0.22, 4)
			end
		end

	-- 2. RELÂMPAGO (Luck — Ceranos)
	elseif grim.Id == "Lightning" then
		if slotKey == "Z" then
			if vfxRemote then
				vfxRemote:FireAllClients("Beam", origin + Vector3.new(0, 1.5, 0), target, col, 2.2)
				vfxRemote:FireAllClients("AnimeVFX", "Lighting-02", target, col, 1.6)
			end
			for _, e in ipairs(getEnemiesInRadius(target, 14)) do
				local dmg, crit = rollDamage(raw, comp)
				EnemyAI.ApplyDamage(e, player, dmg, crit, col, nil, 0.45)
			end
		elseif slotKey == "X" then
			local dashEnd = clampAim(origin, look, aimPos, 38)
			if vfxRemote then
				vfxRemote:FireAllClients("Beam", origin, dashEnd, col, 3.6)
				vfxRemote:FireAllClients("AnimeVFX", "Lighting-03", dashEnd, col, 1.8)
			end
			for _, e in ipairs(getEnemiesInLine(origin, dashEnd, 9.5)) do
				local dmg, crit = rollDamage(raw, comp)
				EnemyAI.ApplyDamage(e, player, dmg, crit, col, Vector3.new(0, 18, 0), 0.5)
			end
			root.CFrame = CFrame.lookAt(dashEnd + Vector3.new(0, 1.5, 0), dashEnd + Vector3.new(0, 1.5, 0) + look)
		else
			task.spawn(function()
				for _ = 1, 3 do
					local cPos = if root.Parent then root.Position else origin
					if vfxRemote then
						vfxRemote:FireAllClients("ThunderStorm", cPos, 23, col)
						vfxRemote:FireAllClients("AnimeVFX", "Lighting-03", cPos, col, 2.1)
					end
					for _, e in ipairs(getEnemiesInRadius(cPos, 24)) do
						local dmg, crit = rollDamage(raw * 0.42, comp)
						EnemyAI.ApplyDamage(e, player, dmg, crit, col, nil, 0.35)
					end
					task.wait(0.22)
				end
			end)
		end

	-- 3. ÁGUA REAL (Noelle — Sea Dragon's Roar!)
	elseif grim.Id == "Water" then
		if slotKey == "Z" then
			if vfxRemote then
				vfxRemote:FireAllClients("Beam", origin + Vector3.new(0, 1.5, 0), target, col, 2.8)
				vfxRemote:FireAllClients("AnimeVFX", "Water-02", target, col, 1.6)
			end
			for _, e in ipairs(getEnemiesInLine(origin, target, 8.5)) do
				local dmg, crit = rollDamage(raw, comp)
				EnemyAI.ApplyDamage(e, player, dmg, crit, col, look * 20, 0.4)
			end
		elseif slotKey == "X" then
			if vfxRemote then
				vfxRemote:FireAllClients("Tornado", target, 16, col)
				vfxRemote:FireAllClients("AnimeVFX", "Splash-01", target, col, 1.9)
			end
			for _, e in ipairs(getEnemiesInRadius(target, 18)) do
				local dmg, crit = rollDamage(raw, comp)
				EnemyAI.ApplyDamage(e, player, dmg, crit, col, Vector3.new(0, 28, 0), 0.5)
			end
		else
			-- RUGIDO DO DRAGÃO DO MAR: serpente aquática colossal!
			local endPos = origin + (target - origin).Unit * 62
			if vfxRemote then
				vfxRemote:FireAllClients("SeaDragonRoar", origin + Vector3.new(0, 3, 0), endPos, col)
				vfxRemote:FireAllClients("AnimeVFX", "Splash-01", endPos, col, 2.5)
			end
			for _, e in ipairs(getEnemiesInLine(origin, endPos, 11.5)) do
				local dmg, crit = rollDamage(raw, comp)
				EnemyAI.ApplyDamage(e, player, dmg, crit, col, Vector3.new(0, 32, 0), 0.55)
			end
		end

	-- 4. VENTO 4 FOLHAS (Yuno — Spirit Storm!)
	elseif grim.Id == "Wind4Leaf" then
		if slotKey == "Z" then
			if vfxRemote then
				vfxRemote:FireAllClients("SlashWave", root.CFrame, target, col, 1.45)
				vfxRemote:FireAllClients("AnimeVFX", "Wind-01", target, col, 1.6)
			end
			for _, e in ipairs(getEnemiesInLine(origin, target, 9.5)) do
				local dmg, crit = rollDamage(raw, comp)
				EnemyAI.ApplyDamage(e, player, dmg, crit, col, look * 24 + Vector3.new(0, 14, 0), 0.45)
			end
		elseif slotKey == "X" then
			if vfxRemote then
				vfxRemote:FireAllClients("Tornado", target, 17, col)
				vfxRemote:FireAllClients("AnimeVFX", "Wind-02", target, col, 2.0)
			end
			task.spawn(function()
				for i = 1, 3 do
					for _, e in ipairs(getEnemiesInRadius(target, 18)) do
						local dmg, crit = rollDamage(raw * 0.42, comp)
						EnemyAI.ApplyDamage(e, player, dmg, crit, col, if i == 1 then Vector3.new(0, 42, 0) else Vector3.new(0, 14, 0), 0.4)
					end
					task.wait(0.24)
				end
			end)
		else
			-- SPIRIT STORM: feixe colossal esmeralda do Espírito Sylph!
			local beamEnd = origin + (target - origin).Unit * 72
			if vfxRemote then
				vfxRemote:FireAllClients("Beam", origin + Vector3.new(0, 2.5, 0), beamEnd, col, 7.5)
				vfxRemote:FireAllClients("AnimeVFX", "Wind-02", beamEnd, col, 2.6)
			end
			for _, e in ipairs(getEnemiesInLine(origin, beamEnd, 12)) do
				local dmg, crit = rollDamage(raw, comp)
				EnemyAI.ApplyDamage(e, player, dmg, crit, col, Vector3.new(0, 34, 0), 0.55)
			end
		end

	-- 5. TREVAS (Yami — Black Hole & Dimension Slash Equinox!)
	elseif grim.Id == "Darkness" then
		if slotKey == "Z" then
			if vfxRemote then
				vfxRemote:FireAllClients("SlashWave", root.CFrame, target, col, 1.5)
				vfxRemote:FireAllClients("AnimeVFX", "Slash-Impact-01", target, col, 1.6)
			end
			for _, e in ipairs(getEnemiesInLine(origin, target, 9.5)) do
				local dmg, crit = rollDamage(raw, comp)
				EnemyAI.ApplyDamage(e, player, dmg, crit, col, nil, 0.45)
			end
		elseif slotKey == "X" then
			-- BURACO NEGRO: Puxa todos os mobs da área para um único ponto (perfeito pra grindar!)
			local holePos = target + Vector3.new(0, 2.5, 0)
			if vfxRemote then
				vfxRemote:FireAllClients("BlackHole", holePos, 20, col)
			end
			task.spawn(function()
				for _ = 1, 3 do
					for _, e in ipairs(getEnemiesInRadius(holePos, 25)) do
						local er = e:FindFirstChild("HumanoidRootPart") :: BasePart?
						local pull: Vector3? = nil
						if er and (holePos - er.Position).Magnitude > 1.5 then
							pull = (holePos - er.Position).Unit * 38
						end
						local dmg, crit = rollDamage(raw * 0.42, comp)
						EnemyAI.ApplyDamage(e, player, dmg, crit, col, pull, 0.45)
					end
					task.wait(0.28)
				end
			end)
		else
			-- CORTE DIMENSIONAL: EQUINOX!
			local riftEnd = origin + (target - origin).Unit * 68
			if vfxRemote then
				vfxRemote:FireAllClients("DimensionSlash", origin, riftEnd, col, 1.5)
				vfxRemote:FireAllClients("AnimeVFX", "Crack-01", target, col, 2.4)
			end
			for _, e in ipairs(getEnemiesInLine(origin, riftEnd, 11.5)) do
				local dmg, crit = rollDamage(raw, comp)
				EnemyAI.ApplyDamage(e, player, dmg, crit, col, Vector3.new(0, 28, 0), 0.6)
			end
		end

	-- 6. TEMPO SEM CAPA (Julius — Chrono Stasis Grigora!)
	elseif grim.Id == "Time" then
		if slotKey == "Z" then
			if vfxRemote then
				vfxRemote:FireAllClients("TimeSphere", target, 14, col)
				vfxRemote:FireAllClients("AnimeVFX", "ForceField-01", target, col, 1.6)
			end
			for _, e in ipairs(getEnemiesInRadius(target, 16)) do
				local dmg, crit = rollDamage(raw, comp)
				-- Paralisa o inimigo no tempo por 1.8s!
				EnemyAI.ApplyDamage(e, player, dmg, crit, col, Vector3.zero, 1.8)
			end
		elseif slotKey == "X" then
			local endPos = origin + (target - origin).Unit * 66
			if vfxRemote then
				vfxRemote:FireAllClients("Beam", origin + Vector3.new(0, 2, 0), endPos, Config.Grimoires.Time.SecondaryColor, 4.2)
				vfxRemote:FireAllClients("AnimeVFX", "Stars-01", target, col, 1.9)
			end
			for _, e in ipairs(getEnemiesInLine(origin, endPos, 10)) do
				local dmg, crit = rollDamage(raw, comp)
				EnemyAI.ApplyDamage(e, player, dmg, crit, col, nil, 0.8)
			end
		else
			-- CHRONO STASIS GRIGORA: Domínio Temporal que congela e explode toda a área!
			if vfxRemote then
				vfxRemote:FireAllClients("TimeSphere", origin, 26, col)
				vfxRemote:FireAllClients("AnimeVFX", "Shield-Break-01", origin, Config.Grimoires.Time.SecondaryColor, 2.5)
			end
			for _, e in ipairs(getEnemiesInRadius(origin, 27)) do
				local dmg, crit = rollDamage(raw, comp)
				EnemyAI.ApplyDamage(e, player, dmg, crit, col, Vector3.zero, 2.5)
			end
		end

	-- 7. ANTI-MAGIA 5 FOLHAS (Asta — Black Slash, Black Hurricane, Black Meteorite!)
	elseif grim.Id == "AntiMagic5Leaf" then
		if slotKey == "Z" then
			if vfxRemote then
				vfxRemote:FireAllClients("SlashWave", root.CFrame, target, col, 1.6)
				vfxRemote:FireAllClients("AnimeVFX", "Slashes-01", target, col, 1.7)
			end
			for _, e in ipairs(getEnemiesInLine(origin, target, 10)) do
				local dmg, crit = rollDamage(raw, comp)
				EnemyAI.ApplyDamage(e, player, dmg, crit, col, look * 25, 0.45)
			end
		elseif slotKey == "X" then
			-- BLACK HURRICANE: Giro 360 com animação HeavySpinSlam!
			if vfxRemote then
				vfxRemote:FireAllClients("Tornado", origin, 19, col)
				vfxRemote:FireAllClients("AnimeVFX", "Slashes-01", origin, col, 2.2)
			end
			task.spawn(function()
				for _ = 1, 3 do
					local cPos = if root.Parent then root.Position else origin
					for _, e in ipairs(getEnemiesInRadius(cPos, 20)) do
						local dmg, crit = rollDamage(raw * 0.42, comp)
						EnemyAI.ApplyDamage(e, player, dmg, crit, col, Vector3.new(0, 16, 0), 0.45)
					end
					task.wait(0.2)
				end
			end)
		else
			-- BLACK METEORITE: Teleguiado no inimigo mais próximo da mira + impacto colossal!
			local lockPos = target
			local bestD = 34
			for _, e in ipairs(getEnemiesInRadius(target, 34)) do
				local er = e:FindFirstChild("HumanoidRootPart") :: BasePart?
				if er and (er.Position - target).Magnitude < bestD then
					bestD = (er.Position - target).Magnitude
					lockPos = er.Position
				end
			end
			if vfxRemote then
				vfxRemote:FireAllClients("Beam", origin, lockPos, col, 4.5)
				vfxRemote:FireAllClients("AnimeVFX", "Realistic-Explosion-01", lockPos, col, 2.4)
				vfxRemote:FireAllClients("AnimeVFX", "Crack-01", lockPos, col, 2.2)
			end
			root.CFrame = CFrame.new(lockPos + Vector3.new(0, 2.6, 0)) * (root.CFrame - root.CFrame.Position)
			for _, e in ipairs(getEnemiesInRadius(lockPos, 22)) do
				local dmg, crit = rollDamage(raw, comp)
				EnemyAI.ApplyDamage(e, player, dmg, crit, col, Vector3.new(0, 36, 0), 0.6)
			end
		end
	end
end

-- =========================================================
-- DESPERTAR / TRANSFORMAÇÃO DE ANIME [V] (Cutscene + Asas 3D + Aura!)
-- =========================================================
function SpellSystem.ActivateTransform(player: Player)
	local prof = PlayerManager.GetProfile(player)
	local live = PlayerManager.GetLive(player)
	local char = player.Character
	if not prof or not live or not char or not prof.GrimoireId then
		return
	end
	local grim = Config.Grimoires[prof.GrimoireId]
	if not grim then
		return
	end

	local mast = PlayerManager.GetMastery(prof, "Grimoire", grim.Id).Level
	if mast < grim.TransformMasteryReq then
		PlayerManager.Notify(
			player,
			string.format("Despertar [V] requer Maestria %d no %s! (Atual: %d)", grim.TransformMasteryReq, grim.Name, mast),
			Color3.fromRGB(255, 130, 105)
		)
		return
	end

	local now = os.clock()
	if live.TransformActive then
		return
	end
	if now < live.TransformCooldownEndsAt then
		PlayerManager.Notify(player, string.format("Despertar em recarga (%ds)", math.ceil(live.TransformCooldownEndsAt - now)), Color3.fromRGB(235, 175, 120))
		return
	end

	local comp = PlayerManager.ComputeStats(player)
	live.TransformActive = true
	live.TransformEndsAt = now + grim.TransformDuration
	live.TransformCooldownEndsAt = now + grim.TransformCooldown * comp.CooldownMult
	live.CurrentEnergy = comp.MaxEnergy

	PlayerManager.RefreshCharacterVisuals(player)
	PlayerManager.RefreshMovementSpeed(player)
	PlayerManager.SyncClient(player)

	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root and vfxRemote then
		vfxRemote:FireAllClients("TransformCutscene", player, root.Position, grim.PrimaryColor, grim.TransformCallout)
		-- Onda de choque do despertar empurra inimigos próximos!
		for _, e in ipairs(getEnemiesInRadius(root.Position, 22)) do
			EnemyAI.ApplyDamage(e, player, comp.GrimoirePower * 1.4, true, grim.PrimaryColor, Vector3.new(0, 26, 0), 0.7)
		end
	end
end

return SpellSystem
